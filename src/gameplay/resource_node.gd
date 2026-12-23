class_name ResourceNode
extends Node3D
## Base class for every gatherable in the valley (trees, rocks, ore, bushes, forage).
## Implements the interaction contract (SPEC): group "interactable", get_interact_text, interact.
##
## Flow (host-authoritative, see SPEC "Networking"):
##   interact() -> local swing loop; at each impact: local juice + manager.request_hit(id, dmg)
##   host: accumulates damage -> apply_hit (others' juice) -> when hp<=0 apply_deplete(id, respawn, contributors)
##   every peer: set_state(GRACE) — felled log / cracked rock stays ~60 s; contributors grant themselves drops + XP
##   others may take one harvest each during GRACE (send_grace_harvest) -> then host apply_despawn -> GONE
##   host: at respawn time, when no player stands on it -> apply_respawn(id) -> READY (grow-in)
## Subclasses override _build_visual(), _on_hit_fx(), _on_deplete_fx(), _on_respawn_fx().

var node_id := ""
var kind := ""
var def: Dictionary = {}
var manager: Node = null
enum { READY, GRACE, GONE }
var state := READY
var depleted := false          # == state != READY (kept for older callers)
var harvested_by: Array = []   # peers that already took their harvest this cycle
var _cue: CPUParticles3D       # subtle glint telling players "this one can be gathered"
var visual: Node3D            # main model (pivot at base)
var body: StaticBody3D        # blocks the player (trees/rocks/bushes)
var _working := false         # local player is in a gather loop on this node
var _radius := 0.6            # collision radius estimate (m)
var _flash_mat: StandardMaterial3D
const NodeHealthBar := preload("res://src/gameplay/node_health_bar.gd")
var last_hitter := 0          # peer id of the most recent hit (set before hp_changed / the hit reaction)
var hp_frac := 1.0            # last health fraction the host told us (1 = untouched); drives the health bar
var _hp_ms := 0               # when hp_frac last changed (the host heals a node left alone, see TUNING.hit_heal_ms)

func setup(id: String, k: String, d: Dictionary, mgr: Node) -> void:
	node_id = id
	kind = k
	def = d
	manager = mgr
	name = id

func _ready() -> void:
	# SPEC v21: trees and rocks are not "Press E" interactables any more; they are struck by left-click tool swings
	# (gather_swing.gd). Forage keeps its simple pick (E or left click).
	if String(def.get("tool", "")) == "":
		add_to_group("interactable")
	add_to_group("resource_node")
	_build_visual()
	var gr: Dictionary = GameState.world.get("node_grace", {})
	if gr.has(node_id):
		harvested_by = Array(gr[node_id].get("who", []))
		set_state(GRACE, true)
	elif GameState.world.get("nodes", {}).has(node_id):
		set_state(GONE, true)

# ------------------------------------------------------------------ interaction contract
func display_name() -> String:
	return def.get("name", kind.capitalize())

func get_interact_text(_player) -> String:
	if state == GONE:
		return ""
	if state == GRACE:
		if Net.my_id() in harvested_by:
			return ""
		var why_g := blocked_requirement()
		if why_g != "":
			return "%s  ·  needs %s" % [grace_label(), why_g]
		return grace_label()
	var why := blocked_requirement()
	if why != "":
		return "%s  ·  needs %s" % [display_name(), why]
	return "%s %s" % [def.get("verb", "Gather"), display_name()]

## Prompt while the node is in its shared harvest window.
func grace_label() -> String:
	return "%s %s" % [def.get("verb", "Gather"), display_name()]

func can_grace_harvest() -> bool:
	return state == GRACE and not (Net.my_id() in harvested_by) and blocked_requirement() == ""

## "" when the local player can gather this; otherwise e.g. "Copper Axe (Woodcutting 3)".
func blocked_requirement() -> String:
	var tool: String = def.get("tool", "")
	var tier: int = int(def.get("tier", 1))
	var lvl: int = int(def.get("level", 1))
	if tool != "":
		if GameplayTiers.usable_tier(tool) < tier or Skills.level(def.skill) < lvl:
			return GameplayTiers.requirement_text(tool, tier)
	elif Skills.level(def.skill) < lvl:
		return "%s %d" % [Skills.SKILLS[def.skill].name, lvl]
	return ""

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)

func interact_radius() -> float:
	return _radius + 2.2

func interact(player) -> void:
	if _working or state == GONE:
		return
	if not _check_requirements(false):
		if state == READY and can_weak_swing():
			_working = true
			await _swing_once(player)   # v14: a too-weak tool may still swing: thunk, tiny chip, bar hint, no damage
			_working = false
			return
		_check_requirements(true)
		Sfx.play("fail")
		return
	if state == GRACE:
		if Net.my_id() in harvested_by:
			return
		_working = true
		await _swing_once(player)     # one swing/pick takes your share
		_working = false
		return
	_working = true
	var swings := 0
	while not depleted and is_instance_valid(player) and swings < 40:
		swings += 1
		var t0 := Time.get_ticks_msec()
		await _swing_once(player)
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		if took < float(def.get("impact", 0.5)) + 0.05:   # cancelled (player moved / opened a panel)
			break
		if def.get("hp", 1.0) <= 1.0:  # single-pick nodes
			break
		if not _check_requirements(false):
			break
		if is_instance_valid(player) and player.global_position.distance_to(global_position) > interact_radius() + 1.5:
			break
	_working = false

var _swing_token := 0

## One swing/pick. Uses Player.play_tool_swing + its tool_impact signal when the player has them
## (impact lands exactly on the animation's hit frame), else play_action + a timed impact.
func _swing_once(player) -> void:
	var tool: String = def.get("tool", "")
	_swing_token += 1
	var token := _swing_token
	if tool != "" and player and player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		var nargs := 0
		for sig in player.get_signal_list():
			if sig.name == "tool_impact":
				nargs = sig.args.size()
		var cb := Callable(self, "_on_tool_impact").bind(player, token).unbind(nargs)
		player.connect("tool_impact", cb, CONNECT_ONE_SHOT)
		await player.play_tool_swing(tool, get_interact_position())
		if player.is_connected("tool_impact", cb):
			player.disconnect("tool_impact", cb)
		return
	if player and player.has_method("face_towards"):
		player.face_towards(global_position)
	var delay: float = def.get("impact", 0.5)
	get_tree().create_timer(delay).timeout.connect(_on_tool_impact.bind(player, token))
	await _act(player, def.get("anim", "PickUp"), _held_model())

func _on_tool_impact(player, token: int) -> void:
	if token != _swing_token or state == GONE or not is_inside_tree():
		return
	_swing_token += 1    # one impact per swing
	if String(def.get("tool", "")) != "":
		ToolWear.use_kind(String(def.get("tool", "")))   # v13 interiors hook: each landed swing wears the tool
	last_hitter = Net.my_id()
	if state == GRACE:
		if Net.my_id() in harvested_by:
			return
		_on_grace_hit_fx(player)
		if manager:
			manager.send_grace_harvest(node_id)
		return
	if blocked_requirement() != "":
		_on_weak_hit_fx(player)
		show_health_bar(current_frac(), "Needs " + blocked_requirement())
		if float(GameplayNodeDefs.TUNING.weak_tool_damage) > 0.0 and manager:
			manager.send_hit(node_id, float(GameplayNodeDefs.TUNING.weak_tool_damage))
		return
	_on_hit_fx(player, true)
	# the bar lands with the chips and the camera kick: a client shows its own hit at once (the host's value then
	# settles it, normally to the same number); the host applies it in send_hit on this same frame
	if not Net.is_host() and float(def.get("hp", 1.0)) > 1.0:
		show_health_bar(maxf(0.02, current_frac() - chunk_fraction()))
	if manager:
		manager.send_hit(node_id, hit_damage())

## SPEC v21: a left-click swing's contact arc met this node (gather_swing.gd). Same outcome as a landed swing.
func tool_hit(player) -> void:
	_on_tool_impact(player, _swing_token)

## v14: the player holds a tool of the right kind, just not a good enough one (or lacks the skill level).
func can_weak_swing() -> bool:
	var tool: String = def.get("tool", "")
	return tool != "" and not Inventory.best_tool(tool).is_empty()

# ------------------------------------------------------------------ health bar (DESIGN v14)
## Health fraction as last reported by the host, reset once the host's idle-heal has passed.
func current_frac() -> float:
	if hp_frac < 1.0 and Time.get_ticks_msec() - _hp_ms > int(GameplayNodeDefs.TUNING.hit_heal_ms):
		hp_frac = 1.0
	return hp_frac

## Called on every peer when the host applies a hit (ResourceManager.apply_hit / apply_deplete).
func hp_changed(frac: float) -> void:
	hp_frac = clampf(frac, 0.0, 1.0)
	_hp_ms = Time.get_ticks_msec()
	if float(def.get("hp", 1.0)) > 1.0:
		show_health_bar(hp_frac)

func bar_height() -> float:
	return 2.2

## Fraction of the bar one hit of the local player's tool removes.
func chunk_fraction() -> float:
	return clampf(hit_damage() / maxf(0.001, float(def.get("hp", 1.0))), 0.0, 1.0)

func show_health_bar(frac: float, hint := "") -> void:
	if not is_inside_tree():
		return
	var bar = NodeHealthBar.show_for(self, bar_height(), frac, 0.0 if hint != "" else chunk_fraction(), hint)
	if bar and hint != "":
		bar.hint_icon = String(ItemDB.get_item(String(def.get("tool", ""))).get("icon", ""))

## Feedback for a swing with a tool that is too weak: no flash, one small chip, a dull knock.
func _on_weak_hit_fx(player) -> void:
	var hit := get_interact_position() - dir_from(player) * _radius * 0.8
	GameplayFx.burst(hit, "dust", Color(0.85, 0.8, 0.7, 0.5), 3, 0.5)
	Sfx.play("fail", hit, -8.0)

func _act(player, anim: String, held: String) -> void:
	if player and player.has_method("play_action"):
		await player.play_action(anim, -1, held)
	else:
		await get_tree().create_timer(1.0).timeout

func _held_model() -> String:
	var tool: String = def.get("tool", "")
	if tool != "":
		var t := GameplayTiers.best_usable(tool)
		if t.get("model", "") != "":
			return t.model
	return def.get("held", "")

func _check_requirements(notify: bool) -> bool:
	var why := blocked_requirement()
	if why == "":
		return true
	if notify:
		var tool: String = def.get("tool", "")
		if tool != "":
			Events.toast.emit("You need %s for %s." % [_a(why), def.get("species", display_name()).capitalize()], "warn")
		else:
			Events.toast.emit("Requires %s." % why, "warn")
	return false

static func _a(noun: String) -> String:
	return ("an " if noun.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + noun

# ------------------------------------------------------------------ balancing
func hit_damage() -> float:
	var tier := 1
	var node_tier := 1
	var tool: String = def.get("tool", "")
	if tool != "":
		tier = maxi(1, GameplayTiers.usable_tier(tool))
		node_tier = int(def.get("tier", 1))
	# v13 interiors hook: worn tools hit weaker (never break); see ToolWear
	return GameplayNodeDefs.hit_damage(tier, node_tier, Skills.level(def.skill), GameplayBuffs.gather_mult()) * (ToolWear.power_for_kind(tool) if tool != "" else 1.0)

## Rolls drops for the local player. Skill level and every tool tier above the node's tier add
## chances of +1 on the main drop.
func roll_drops() -> Array:
	var out := []
	var lvl := Skills.level(def.skill)
	var over := 0
	var tool: String = def.get("tool", "")
	if tool != "":
		over = maxi(0, GameplayTiers.usable_tier(tool) - int(def.get("tier", 1)))
	for d in def.get("drops", []):
		if randf() > float(d[3]):
			continue
		var q := randi_range(int(d[1]), int(d[2]))
		if float(d[3]) >= 1.0:
			if randf() < (lvl - 1) * 0.02:
				q += 1
			for i in over:
				if randf() < 0.35:
					q += 1
		if q > 0:
			out.append([d[0], q])
	return out

## Independent rare-find roll for the local player (DESIGN v7.3). rng optional for tests.
func roll_rare(rng: RandomNumberGenerator = null) -> Array:
	var out := []
	var lvl := Skills.level(def.skill)
	var over := 0
	var tool: String = def.get("tool", "")
	if tool != "":
		over = maxi(0, GameplayTiers.usable_tier(tool) - int(def.get("tier", 1)))
	for r in GameplayNodeDefs.RARE.get(kind, []):
		var roll := rng.randf() if rng else randf()
		if roll < GameplayNodeDefs.rare_chance(float(r[1]), lvl, over):
			out.append(r[0])
	return out

## Called on each peer that harvests (contributors when felled/broken, and each grace-window share).
func grant_rewards() -> void:
	for rare in roll_rare():
		if Inventory.add(rare, 1) == 0:
			GameplayFx.burst(global_position + Vector3(0, 1.6, 0), "sparkle", Color("ffe08a"), 18, 1.2)
			Sfx.play("sparkle", global_position)
			Events.toast.emit("Rare find! You got %s." % _a(ItemDB.display_name(rare)), "good")
	# No floating world text (owner P18): Inventory.add raises Events.item_gained and the HUD shows an icon toast.
	for d in roll_drops():
		Inventory.add(d[0], d[1])
	Skills.add_xp(def.skill, int(def.get("xp", 5)))
	Sfx.play("pickup", global_position)

# ------------------------------------------------------------------ state (called by manager)
func remote_hit(frac: float, peer_id: int) -> void:
	if peer_id != Net.my_id():
		_on_hit_fx(Net.player_nodes.get(peer_id), false)

## State machine driven by the manager's RPCs (and by _ready for saved/late-join state).
func set_state(new_state: int, instant := false, finisher_peer := 0) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	depleted = state != READY
	_set_cue(false)
	if state != READY:
		hp_frac = 0.0
	else:
		hp_frac = 1.0
		NodeHealthBar.hide_for(self)
	match state:
		GRACE:
			_on_grace_fx(instant, finisher_peer)
		GONE:
			if old == READY:
				_on_grace_fx(true, finisher_peer)
			_on_despawn_fx(instant)
		READY:
			_on_respawn_fx(instant)

## Compatibility: true -> GRACE (or GONE if instant), false -> READY.
func set_depleted(v: bool, instant := false, finisher_peer := 0) -> void:
	if not v:
		set_state(READY, instant)
	else:
		set_state(GONE if instant else GRACE, instant, finisher_peer)

## Another player (or we) took a share during the grace window.
func grace_taken(peer: int) -> void:
	if peer != Net.my_id():
		_on_grace_hit_fx(Net.player_nodes.get(peer))

## Direction from the most recent hitter to this node (XZ), Vector3.ZERO if unknown.
func hitter_dir() -> Vector3:
	var p = Net.player_nodes.get(last_hitter)
	if p == null and last_hitter == Net.my_id():
		p = Net.local_player()
	if p is Node3D and is_instance_valid(p):
		return dir_from(p)
	return Vector3.ZERO

func footprint_radius() -> float:
	return _radius

## Subtle glint shown on gatherable nodes near the local player (DESIGN v5: readable cue).
func set_cue(on: bool) -> void:
	_set_cue(on and state == READY)

func _set_cue(on: bool) -> void:
	if on and _cue == null:
		_cue = CPUParticles3D.new()
		_cue.amount = 3
		_cue.lifetime = 1.8
		_cue.preprocess = 1.0
		_cue.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_cue.emission_box_extents = Vector3(_radius + 0.2, 0.5, _radius + 0.2)
		_cue.position = Vector3(0, cue_height(), 0)
		_cue.direction = Vector3.UP
		_cue.spread = 10.0
		_cue.gravity = Vector3(0, 0.25, 0)
		_cue.initial_velocity_min = 0.1
		_cue.initial_velocity_max = 0.3
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.14)
		_cue.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = GameplayFx.soft_texture()
		_cue.material_override = m
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.95, 0.75, 0.0))
		g.add_point(0.4, Color(1, 0.95, 0.75, 0.55))
		g.set_color(g.get_point_count() - 1, Color(1, 0.95, 0.75, 0.0))
		_cue.color_ramp = g
		add_child(_cue)
	if _cue:
		_cue.emitting = on
		_cue.visible = on

func cue_height() -> float:
	return 1.2

# ------------------------------------------------------------------ visuals (override)
func _build_visual() -> void:
	pass

func _on_hit_fx(_player, _local: bool) -> void:
	_flash()

## READY -> GRACE: felled / cracked / picked-over look (still harvestable by others).
func _on_grace_fx(_instant: bool, _peer: int) -> void:
	pass

## GRACE -> GONE: remove the remains.
func _on_despawn_fx(_instant: bool) -> void:
	if visual: visual.visible = false
	_set_collision(false)

## Small feedback when someone takes a share during the grace window.
func _on_grace_hit_fx(_player) -> void:
	_on_hit_fx(_player, false)

func _on_respawn_fx(instant: bool) -> void:
	if visual:
		visual.visible = true
		if not instant:
			grow_in(visual)
	_set_collision(true)

# ------------------------------------------------------------------ helpers
func add_collision(radius: float, height: float, offset := Vector3.ZERO) -> void:
	_radius = radius
	body = StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = offset + Vector3(0, height / 2.0, 0)
	body.add_child(cs)
	add_child(body)

func _set_collision(on: bool) -> void:
	if body:
		body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		for c in body.get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", not on)

## White hit flash via material_overlay on every mesh of `visual`.
func _flash(strength := 0.45) -> void:
	if visual == null: return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 0.97, 0.88, 0.0)
		_apply_overlay(visual, _flash_mat)
	_flash_mat.albedo_color.a = strength
	var tw := create_tween()
	tw.tween_property(_flash_mat, "albedo_color:a", 0.0, 0.18)

func _apply_overlay(n: Node, m: Material) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_overlay = m
	for c in n.get_children():
		_apply_overlay(c, m)

func grow_in(n: Node3D, secs := 0.9) -> void:
	var target := n.scale
	n.scale = target * 0.05
	var tw := n.create_tween()
	tw.tween_property(n, "scale", target, secs * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Returns the facing direction from a player to this node on the XZ plane.
func dir_from(player) -> Vector3:
	var d := Vector3.FORWARD
	if player is Node3D and is_instance_valid(player):
		d = global_position - (player as Node3D).global_position
		d.y = 0
		if d.length() < 0.01: d = Vector3.FORWARD
	return d.normalized()

## Deterministic per-node random.
func node_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(node_id) ^ Layout.SEED
	return r
