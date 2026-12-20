class_name ResourceNode
extends Node3D
## Base class for every gatherable in the valley (trees, rocks, ore, bushes, forage).
## Implements the interaction contract (SPEC): group "interactable", get_interact_text, interact.
##
## Flow (host-authoritative, see SPEC "Networking"):
##   interact() -> local swing loop; at each impact: local juice + manager.request_hit(id, dmg)
##   host: accumulates damage -> apply_hit (others' juice) -> when hp<=0 apply_deplete(id, respawn, contributors)
##   every peer: set_depleted(true); contributors grant themselves drops + XP (client-owned inventory)
##   host: at respawn time -> apply_respawn(id) -> set_depleted(false)
## Subclasses override _build_visual(), _on_hit_fx(), _on_deplete_fx(), _on_respawn_fx().

var node_id := ""
var kind := ""
var def: Dictionary = {}
var manager: Node = null
var depleted := false
var visual: Node3D            # main model (pivot at base)
var body: StaticBody3D        # blocks the player (trees/rocks/bushes)
var _working := false         # local player is in a gather loop on this node
var _radius := 0.6            # collision radius estimate (m)
var _flash_mat: StandardMaterial3D

func setup(id: String, k: String, d: Dictionary, mgr: Node) -> void:
	node_id = id
	kind = k
	def = d
	manager = mgr
	name = id

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("resource_node")
	_build_visual()
	if GameState.world.get("nodes", {}).has(node_id):
		set_depleted(true, true)

# ------------------------------------------------------------------ interaction contract
func display_name() -> String:
	return def.get("name", kind.capitalize())

func get_interact_text(_player) -> String:
	if depleted:
		return ""
	var why := blocked_requirement()
	if why != "":
		return "%s  ·  needs %s" % [display_name(), why]
	return "%s %s" % [def.get("verb", "Gather"), display_name()]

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
	if depleted or _working:
		return
	if not _check_requirements(true):
		Sfx.play("fail")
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
	if token != _swing_token or depleted or not is_inside_tree():
		return
	_swing_token += 1    # one impact per swing
	_on_hit_fx(player, true)
	if manager:
		manager.send_hit(node_id, hit_damage())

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
	var tool: String = def.get("tool", "")
	if tool != "":
		tier = maxi(1, GameplayTiers.usable_tier(tool))
	var lvl := Skills.level(def.skill)
	return (1.0 + (tier - 1) * 0.6) * (1.0 + (lvl - 1) * 0.03) * GameplayBuffs.gather_mult()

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

## Called on the peers that contributed when the node is depleted.
func grant_rewards() -> void:
	var drops := roll_drops()
	var i := 0
	for d in drops:
		var left := Inventory.add(d[0], d[1])
		var got: int = d[1] - left
		if got > 0:
			GameplayFx.popup(global_position + Vector3(0, 1.6 + i * 0.45, 0), "+%d %s" % [got, ItemDB.display_name(d[0])])
			i += 1
	Skills.add_xp(def.skill, int(def.get("xp", 5)))
	Sfx.play("pickup", global_position)

# ------------------------------------------------------------------ state (called by manager)
func remote_hit(frac: float, peer_id: int) -> void:
	if peer_id != Net.my_id():
		_on_hit_fx(Net.player_nodes.get(peer_id), false)

func set_depleted(v: bool, instant := false, finisher_peer := 0) -> void:
	if v == depleted:
		return
	depleted = v
	if v:
		_on_deplete_fx(instant, finisher_peer)
	else:
		_on_respawn_fx(instant)

# ------------------------------------------------------------------ visuals (override)
func _build_visual() -> void:
	pass

func _on_hit_fx(_player, _local: bool) -> void:
	_flash()

func _on_deplete_fx(_instant: bool, _peer: int) -> void:
	if visual: visual.visible = false
	_set_collision(false)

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
	tw.tween_property(n, "scale", target, secs).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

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
