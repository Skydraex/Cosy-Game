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
	var verb: String = def.get("verb", "Gather")
	var tool: String = def.get("tool", "")
	if tool != "" and Inventory.best_tool(tool).is_empty():
		return "%s %s  (needs %s)" % [verb, display_name(), def.get("tool_name", tool.capitalize())]
	var lvl: int = def.get("level", 1)
	if Skills.level(def.skill) < lvl:
		return "%s %s  (%s %d)" % [verb, display_name(), Skills.SKILLS[def.skill].name, lvl]
	return "%s %s" % [verb, display_name()]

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
	if player and player.has_method("face_towards"):
		player.face_towards(global_position)
	var anim: String = def.get("anim", "PickUp")
	var held := _held_model()
	var impact: float = def.get("impact", 0.5)
	var swings := 0
	while not depleted and is_instance_valid(player) and swings < 40:
		swings += 1
		var t0 := Time.get_ticks_msec()
		_impact_after(impact, player)
		await _act(player, anim, held)
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		if took < impact + 0.05:     # action was cancelled (player moved away / opened a panel)
			break
		if def.get("hp", 1.0) <= 1.0:  # single-pick nodes
			break
		if is_instance_valid(player) and player.global_position.distance_to(global_position) > interact_radius() + 1.5:
			break
	_working = false

func _impact_after(delay: float, player) -> void:
	await get_tree().create_timer(delay).timeout
	if depleted or not is_inside_tree():
		return
	var dmg := hit_damage()
	_on_hit_fx(player, true)
	if manager:
		manager.send_hit(node_id, dmg)

func _act(player, anim: String, held: String) -> void:
	if player and player.has_method("play_action"):
		await player.play_action(anim, -1, held)
	else:
		await get_tree().create_timer(1.0).timeout

func _held_model() -> String:
	var tool: String = def.get("tool", "")
	if tool != "":
		var t := Inventory.best_tool(tool)
		if t.get("model", "") != "":
			return t.model
	return def.get("held", "")

func _check_requirements(notify: bool) -> bool:
	var tool: String = def.get("tool", "")
	if tool != "" and Inventory.best_tool(tool).is_empty():
		if notify: Events.toast.emit("You need %s to do that." % _a(def.get("tool_name", tool)), "warn")
		return false
	var lvl: int = def.get("level", 1)
	if Skills.level(def.skill) < lvl:
		if notify: Events.toast.emit("Requires %s level %d." % [Skills.SKILLS[def.skill].name, lvl], "warn")
		return false
	return true

static func _a(noun: String) -> String:
	return ("an " if noun.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + noun

# ------------------------------------------------------------------ balancing
func hit_damage() -> float:
	var tier := 1
	var tool: String = def.get("tool", "")
	if tool != "":
		tier = int(Inventory.best_tool(tool).get("tier", 1))
	var lvl := Skills.level(def.skill)
	return (1.0 + (tier - 1) * 0.5) * (1.0 + (lvl - 1) * 0.04) * GameplayBuffs.gather_mult()

## Rolls drops for the local player. Skill level adds a chance of +1 on guaranteed drops.
func roll_drops() -> Array:
	var out := []
	var lvl := Skills.level(def.skill)
	for d in def.get("drops", []):
		if randf() > float(d[3]):
			continue
		var q := randi_range(int(d[1]), int(d[2]))
		if float(d[3]) >= 1.0 and randf() < (lvl - 1) * 0.03:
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
