class_name FishingSpot
extends Node3D
## A rippling patch of water with the occasional jumping fish. Interact with a rod equipped to fish:
## cast (bobber arcs out) -> wait (nibbles) -> bite (dip + splash) -> reel minigame -> catch card.
## Fishing is local to the fishing player (inventory/XP are client-owned); others just see the
## player's synced animations.

var spot_id := ""
var where := "lake"
var _busy := false
var _ripple_t := 0.0
var _jump_t := 0.0
var _bobber: Node3D
var _line: MeshInstance3D
var _line_mesh: ImmediateMesh
var _line_from: Node3D
var _active := false        # local player close enough to bother animating

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("fish_spot")
	var lake: Dictionary = Layout.LAKE
	var c: Vector3 = lake.center
	where = "lake" if Vector2(global_position.x - c.x, global_position.z - c.z).length() < lake.radius + 12.0 else "river"
	_ripple_t = randf() * 1.5
	_jump_t = randf_range(3.0, 10.0)
	# A few lily pads / reeds make spots readable from the shore.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot_id) ^ Layout.SEED
	for i in 2:
		var lily := GameplayAssets.instance(GameplayAssets.KK_NATURE + ("waterlily_A.gltf" if i == 0 else "waterlily_B.gltf"))
		if lily:
			var a := rng.randf() * TAU
			lily.position = Vector3(cos(a), 0.02, sin(a)) * rng.randf_range(1.6, 2.6)
			lily.scale = Vector3.ONE * GameplayAssets.MED_SCALE * 0.8
			lily.rotation.y = rng.randf() * TAU
			add_child(lily)
			GameplayAssets.set_visibility_range(lily, 120.0)

func get_interact_text(_player) -> String:
	if _busy:
		return ""
	if Inventory.best_tool("rod").is_empty():
		return "Fish  (needs a Fishing Rod)"
	return "Fish in the %s" % ("Lake" if where == "lake" else "River")

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 9.0

func _process(delta: float) -> void:
	var me := Net.local_player()
	_active = me != null and me.global_position.distance_to(global_position) < 70.0
	if not _active and me != null:
		return
	_ripple_t -= delta
	if _ripple_t <= 0.0:
		_ripple_t = randf_range(0.9, 1.8)
		var off := Vector3(randf_range(-0.9, 0.9), 0.03, randf_range(-0.9, 0.9))
		GameplayFx.ripple(global_position + off, randf_range(0.9, 1.6), randf_range(1.4, 2.0), 0.45)
	_jump_t -= delta
	if _jump_t <= 0.0:
		_jump_t = randf_range(7.0, 16.0)
		_jump_fish()
	if _line and _bobber and _line_from:
		_draw_line()

## Ambient: a fish leaps out of the water and splashes back.
func _jump_fish() -> void:
	var pick: Dictionary = FishingData.candidates(where, GameplayAssets.is_night(), 50).pick_random()
	var fish := _fish_model(pick.id, pick.color)
	add_child(fish)
	var start := Vector3(randf_range(-1, 1), -0.2, randf_range(-1, 1))
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var length := randf_range(1.2, 2.0)
	var height := randf_range(0.7, 1.2)
	fish.position = start
	fish.look_at(global_position + start + dir, Vector3.UP)
	GameplayFx.burst(global_position + start + Vector3(0, 0.2, 0), "splash", Color(0.85, 0.95, 1.0, 0.85), 8, 0.6)
	var tw := fish.create_tween()
	tw.tween_method(func(t: float) -> void:
		fish.position = start + dir * length * t + Vector3(0, 4.0 * height * t * (1.0 - t), 0)
		fish.rotation.x = lerpf(0.9, -0.9, t), 0.0, 1.0, 0.9)
	tw.tween_callback(func() -> void:
		var p := fish.global_position
		GameplayFx.burst(p + Vector3(0, 0.1, 0), "splash", Color(0.85, 0.95, 1.0, 0.85), 10, 0.7)
		GameplayFx.ripple(p + Vector3(0, 0.25, 0), 1.3, 1.3, 0.6)
		if _active:
			Sfx.play("splash", p, -8.0)
		fish.queue_free())

func _fish_model(id: String, color: Color) -> Node3D:
	var it := ItemDB.get_item(id)
	var m := GameplayAssets.instance(it.get("model", ""))
	if m == null:
		m = GameplayAssets.build_fish(color, 0.55)
	var holder := Node3D.new()
	holder.add_child(m)
	return holder

# ====================================================================== fishing session (local)
func interact(player) -> void:
	if _busy or player == null:
		return
	var rod := Inventory.best_tool("rod")
	if rod.is_empty():
		Events.toast.emit("You need a Fishing Rod to fish here.", "warn")
		Sfx.play("fail")
		return
	_busy = true
	var rod_model: String = rod.get("model", "")
	var tier: int = int(rod.get("tier", 1))
	var lvl := Skills.level("fishing")
	var target := global_position + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
	if player.has_method("face_towards"):
		player.face_towards(target)
	# --- cast
	Sfx.play("cast", player.global_position)
	get_tree().create_timer(0.45).timeout.connect(_throw_bobber.bind(player, target))
	await _act(player, "1H_Ranged_Shoot", rod_model, 1.07)
	if not is_instance_valid(player):
		_cleanup()
		return
	# --- wait for a bite (looping aim pose)
	var wait := randf_range(2.5, 6.5) * (1.0 - (tier - 1) * 0.12) * (0.8 if GameplayBuffs.well_fed() else 1.0)
	if player.has_method("play_action"):
		player.play_action("1H_Ranged_Aiming", wait + 60.0, rod_model)
	var nibbles := [wait * randf_range(0.3, 0.5), wait * randf_range(0.6, 0.8)]
	var t := 0.0
	var cancelled := false
	while t < wait:
		await get_tree().process_frame
		if not is_instance_valid(player) or _bobber == null:
			cancelled = true
			break
		var dt := get_process_delta_time()
		t += dt
		if _bobber:
			_bobber.position.y = target.y + sin(t * 2.4) * 0.03
		for i in nibbles.size():
			if nibbles[i] > 0.0 and t >= nibbles[i]:
				nibbles[i] = -1.0
				_nibble()
		if Input.is_key_pressed(KEY_ESCAPE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			cancelled = true
			break
	if cancelled:
		await _reel_in(player, rod_model)
		_cleanup()
		return
	# --- bite!
	var fish := FishingData.roll(where, GameplayAssets.is_night(), lvl)
	_bite(player)
	if player.has_method("set_input_locked"):
		player.set_input_locked(true)
	var game := FishingMinigame.new()
	game.configure(fish.difficulty, 0.22 + (tier - 1) * 0.035 + (lvl - 1) * 0.005, fish.color)
	get_tree().root.add_child(game)
	var fight := create_tween().set_loops()
	fight.tween_callback(func() -> void:
		if _bobber:
			var j := Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
			var tw2 := _bobber.create_tween()
			tw2.tween_property(_bobber, "position", target + j + Vector3(0, -0.12, 0), 0.2)
			GameplayFx.ripple(_bobber.global_position, 0.7, 0.6, 0.5)).set_delay(0.35)
	var success: bool = await game.finished
	fight.kill()
	if is_instance_valid(player) and player.has_method("set_input_locked"):
		player.set_input_locked(false)
	await _reel_in(player, rod_model, success, fish)
	if success:
		_grant(fish, player)
	else:
		Events.toast.emit("It got away...", "info")
		Sfx.play("fail")
	_cleanup()

func _act(player, anim: String, held: String, fallback: float) -> void:
	if player.has_method("play_action"):
		await player.play_action(anim, -1, held)
	else:
		await get_tree().create_timer(fallback).timeout

func _throw_bobber(player, target: Vector3) -> void:
	if not is_instance_valid(player) or not _busy:
		return
	_bobber = GameplayAssets.instance("res://assets/custom/fish/bobber.glb")
	if _bobber == null:
		_bobber = GameplayAssets.build_bobber()
	add_child(_bobber)
	_bobber.top_level = true
	var dir: Vector3 = (target - player.global_position)
	dir.y = 0
	dir = dir.normalized()
	var from: Vector3 = player.global_position + dir * 0.9 + Vector3(0, 2.6, 0)
	_bobber.global_position = from
	_line_from = player
	_make_line()
	var peak := maxf(from.y, target.y) + 2.0
	var tw := _bobber.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(target, t)
		p.y = lerpf(from.y, target.y, t) + 4.0 * (peak - maxf(from.y, target.y)) * t * (1.0 - t)
		_bobber.global_position = p, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		Sfx.play("bite", target, -8.0)
		GameplayFx.burst(target + Vector3(0, 0.05, 0), "splash", Color(0.85, 0.95, 1.0, 0.8), 6, 0.4)
		GameplayFx.ripple(target + Vector3(0, 0.03, 0), 1.0, 1.2, 0.6))

func _nibble() -> void:
	if _bobber == null: return
	var base := _bobber.position
	var tw := _bobber.create_tween()
	tw.tween_property(_bobber, "position", base + Vector3(0, -0.07, 0), 0.07)
	tw.tween_property(_bobber, "position", base, 0.15)
	GameplayFx.ripple(_bobber.global_position, 0.5, 0.7, 0.5)
	Sfx.play("bite", _bobber.global_position, -14.0, 1.4)

func _bite(player) -> void:
	if _bobber:
		var base := _bobber.position
		var tw := _bobber.create_tween()
		tw.tween_property(_bobber, "position", base + Vector3(0, -0.3, 0), 0.08)
		tw.tween_property(_bobber, "position", base + Vector3(0, -0.12, 0), 0.25)
		GameplayFx.burst(_bobber.global_position + Vector3(0, 0.1, 0), "splash", Color(0.85, 0.95, 1.0, 0.9), 14, 0.9)
		GameplayFx.ripple(_bobber.global_position, 1.6, 1.0, 0.7)
		Sfx.play("splash", _bobber.global_position)
	Sfx.play("bite", null, -4.0)
	if is_instance_valid(player):
		GameplayFx.popup(player.global_position + Vector3(0, 2.9, 0), "!", Color("ffd36b"), 120, 0.4)

func _reel_in(player, rod_model: String, success := false, fish: Dictionary = {}) -> void:
	if is_instance_valid(player) and player.has_method("cancel_action"):
		player.cancel_action()
	var from := _bobber.global_position if _bobber else global_position
	if _bobber and is_instance_valid(player):
		var dest: Vector3 = player.global_position + Vector3(0, 2.0, 0)
		var tw := _bobber.create_tween()
		tw.tween_property(_bobber, "global_position", dest, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if _bobber: _bobber.visible = false)
	if success and is_instance_valid(player):
		_leap_to_player(player, from, fish)
	if is_instance_valid(player):
		await _act(player, "1H_Ranged_Reload", rod_model, 1.17)

func _leap_to_player(player, from: Vector3, fish: Dictionary) -> void:
	var m := _fish_model(fish.id, fish.color)
	get_parent().add_child(m)
	m.global_position = from
	GameplayFx.burst(from + Vector3(0, 0.2, 0), "splash", Color(0.85, 0.95, 1.0, 0.9), 16, 1.0)
	Sfx.play("splash", from)
	var to: Vector3 = player.global_position + Vector3(0, 2.4, 0)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t)
		p.y += 3.0 * t * (1.0 - t) * 2.0
		m.global_position = p
		m.rotation.y += 0.25, 0.0, 1.0, 0.75)
	tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)

func _grant(fish: Dictionary, player) -> void:
	var left := Inventory.add(fish.id, 1)
	var xp: int = fish.xp
	Skills.add_xp("fishing", xp)
	Sfx.play("catch")
	if left == 0:
		FishingCatchCard.show_item(fish.id, xp, "fishing", fish.color)
		if is_instance_valid(player):
			GameplayFx.burst(player.global_position + Vector3(0, 2.2, 0), "sparkle", Color("ffe08a"), 12, 1.0)

func _cleanup() -> void:
	if _bobber:
		_bobber.queue_free()
		_bobber = null
	if _line:
		_line.queue_free()
		_line = null
	_line_from = null
	_busy = false

# ------------------------------------------------------------------ fishing line
func _make_line() -> void:
	_line_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.95, 0.95, 0.9, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = m
	add_child(_line)
	_line.global_transform = Transform3D.IDENTITY

func _draw_line() -> void:
	if not is_instance_valid(_line_from):
		return
	var dir := _bobber.global_position - _line_from.global_position
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var a: Vector3 = _line_from.global_position + dir * 1.3 + Vector3(0, 2.75, 0)
	var b := _bobber.global_position + Vector3(0, 0.08, 0)
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var sag := minf(1.2, a.distance_to(b) * 0.12)
	for i in 17:
		var t := i / 16.0
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		_line_mesh.surface_add_vertex(p)
	_line_mesh.surface_end()
