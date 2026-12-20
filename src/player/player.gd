class_name Player
extends CharacterBody3D
## A player character (local or remote). Spawned by PlayerManager through a MultiplayerSpawner;
## authority = owning peer. See src/player/README.md and SPEC.md "Player API".

signal action_ended
## Emitted on every peer at the impact frame of play_tool_swing (gatherables react to this, not to timers).
signal tool_impact(kind: String, target_pos: Vector3)
## Emitted on every peer each stride while walking/running on the ground (audio: footsteps).
signal footstep(pos: Vector3, sprinting: bool)

# ---------------------------------------------------------------- tuning
const MODEL_SCALE := 1.0
const RUN_SPEED := 5.2           # default jog (Palia-style: you run by default)
const SPRINT_SPEED := 8.0
const WADE_FACTOR := 0.5
const ACCEL := 32.0
const DECEL := 26.0
const AIR_CONTROL := 0.45
const TURN_SPEED := 12.0         # rad/s-ish smoothing for body yaw
const JUMP_VELOCITY := 7.2
const GRAVITY := 22.0
const STEP_HEIGHT := 0.45
const DEEP_WATER := 0.9          # metres below the water surface that you can't walk into
const INTERACT_DEFAULT_RADIUS := 2.6
const NAME_TAG_HEIGHT := 2.75
const SYNC_INTERVAL := 0.05
const HIT_STOP := 0.065

## Tool swing per kind: Animation-team clip if delivered (first that exists), else the KayKit clip.
## impact = normalized time of the hit (sidecar metadata overrides).
const SWINGS := {
	"axe": {"clips": ["hv/axe_chop_2h", "hv/axe_chop_1h"], "kaykit": "1H_Melee_Attack_Chop", "impact": 0.6},
	"pickaxe": {"clips": ["hv/pickaxe_strike"], "kaykit": "2H_Melee_Attack_Chop", "impact": 0.55},
	"hoe": {"clips": ["hv/hoe_till"], "kaykit": "2H_Melee_Attack_Chop", "impact": 0.55},
	"hammer": {"clips": ["hv/hammer_tap"], "kaykit": "1H_Melee_Attack_Chop", "impact": 0.6},
	"bug_net": {"clips": ["hv/net_swoop"], "kaykit": "1H_Melee_Attack_Slice_Horizontal", "impact": 0.3},
	"watering_can": {"clips": ["hv/water_pour"], "kaykit": "Use_Item", "impact": 0.45},
	"fishing_rod": {"clips": ["hv/fish_cast"], "kaykit": "1H_Ranged_Shoot", "impact": 0.8},
}
const ITEM_TOOL_KIND := {"fishing_rod": "rod", "bug_net": "net"}   # ItemDB "tool" field per swing kind
const KIND_ALIASES := {"net": "bug_net", "rod": "fishing_rod", "can": "watering_can", "watering": "watering_can"}

# ---------------------------------------------------------------- public state
var peer_id: int = 1
var display_name: String = "Traveller"
var model: CharacterModel
var camera: PlayerCamera

# Replicated (see PlayerManager._make_synchronizer)
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_speed := 0.0             # horizontal speed, drives the locomotion blend on remotes
var net_air := 0                 # 0 grounded, 1 airborne, 2 sitting
var net_appearance := "":        # JSON of the appearance dictionary (on-change, reliable)
	set(v):
		if v == net_appearance: return
		net_appearance = v
		if model and v != "":
			var d = JSON.parse_string(v)
			if d is Dictionary:
				model.set_appearance(d)
				_loco_nat = {}

# ---------------------------------------------------------------- internals
var _input_locked := false
var _yaw := 0.0
var _target_yaw := 0.0
var _busy := false
var _action_token := 0
var _action_lock_move := false
var _action_upper := false
var _sitting := false
var _was_air := false
var _air_time := 0.0
var _land_timer := 0.0
var _focus: Node = null
var _focus_text := ""
var _scan_accum := 0.0
var _name_tag: Label3D
var _world: Node = null
var _spawn_pos := Vector3.ZERO
var _sprinting := false
var _loco_nat: Dictionary = {}
var _build_mode := false
var _tag_height := NAME_TAG_HEIGHT
var _pivot_height := 1.85
var _stride_accum := 0.0
var _night_light: OmniLight3D

func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)

func setup(data: Dictionary) -> void:
	peer_id = int(data.get("peer_id", 1))
	display_name = String(data.get("name", "Traveller"))
	name = str(peer_id)
	_spawn_pos = data.get("position", Vector3.ZERO)
	position = _spawn_pos
	net_pos = _spawn_pos
	var app: Dictionary = data.get("appearance", {})
	net_appearance = JSON.stringify(CharacterModel.sanitize(app))
	_yaw = float(data.get("yaw", 0.0))
	_target_yaw = _yaw

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2           # players don't block each other
	collision_mask = 1            # world, scenery, buildings
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.7
	floor_constant_speed = true
	floor_stop_on_slope = true
	safe_margin = 0.02
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 1.0
	add_child(cs)

	model = CharacterModel.new()
	model.name = "Model"
	model.rotation.y = PI       # KayKit faces +Z, Godot forward is -Z
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	# rig-dependent framing: KayKit chibi (big head, 2.35 m) vs humanoid storybook body (~1.85 m)
	var head_y := _head_rest_height()
	if model.rig_kind == "humanoid":
		_tag_height = head_y + 0.55
		_pivot_height = head_y + 0.12
		shape.height = clampf(head_y + 0.3, 1.4, 2.2)
		shape.radius = 0.34
		cs.position.y = shape.height * 0.5
	if net_appearance != "":
		var d = JSON.parse_string(net_appearance)
		if d is Dictionary: model.set_appearance(d)
	rotation.y = _yaw
	_world = get_node_or_null("/root/Main/WorldRoot/World")

	Net.register_player_node(peer_id, self)
	if is_local():
		add_to_group("local_player")
		camera = PlayerCamera.new()
		camera.name = "Camera"
		add_child(camera)
		camera.pivot_height = _pivot_height
		camera.attach(self)
		Events.ui_panel_toggled.connect(_on_ui_panel_toggled)
		Events.build_mode_changed.connect(func(on): _build_mode = on)
		_restore_position.call_deferred()
		_make_night_light()
	else:
		_make_name_tag()
	Events.player_spawned.emit(peer_id, self)
	if is_local():
		Events.local_player_spawned.emit(self)

func _exit_tree() -> void:
	if Net.player_nodes.get(peer_id) == self:
		Net.unregister_player_node(peer_id)
	if is_local():
		GameState.last_position = global_position
		if _focus: Events.interact_prompt.emit("")
	Events.player_despawned.emit(peer_id)

# ================================================================= Player API (SPEC)
func is_local() -> bool:
	return is_multiplayer_authority()

## Plays a KayKit animation on all peers, optionally with a model in the right hand.
## Awaitable: returns when the action ends (duration elapsed, cancelled, or replaced by another action).
## duration -1 = clip length; loops the clip when duration is longer than the clip.
func play_action(anim: String, duration: float = -1.0, held_model: String = "", lock_move := true) -> void:
	# Animation-team clips authored to replace this KayKit clip for this tool are used automatically
	if held_model != "" and not ("/" in anim):
		var held_kind := held_model.get_file().get_basename()
		for t in ["_copper", "_iron", "_gold", "_starsteel"]: held_kind = held_kind.trim_suffix(t)
		var rep := CharacterModel.find_replacement(anim, held_kind)
		if rep != "": anim = rep
	var clip_len := CharacterModel.anim_length(anim)
	if duration <= 0.0: duration = clip_len
	var loop := duration > clip_len + 0.05
	var token := _start_action(anim, loop, held_model, lock_move)
	if is_local() and _net_active():
		_rpc_action.rpc(anim, loop, held_model, lock_move)
	get_tree().create_timer(duration).timeout.connect(func():
		if _action_token == token: _end_action(), CONNECT_ONE_SHOT)
	while _busy and _action_token == token:
		await action_ended

## Faces target_pos and plays the swing for a tool kind (axe, pickaxe, hoe, hammer, bug_net/net,
## watering_can, fishing_rod) with anticipation → fast strike → hit-stop → follow-through, holding the
## best tool of that kind from the bag (or held_model). Emits tool_impact at the impact frame. Awaitable.
func play_tool_swing(kind: String, target_pos: Vector3, held_model: String = "") -> void:
	kind = KIND_ALIASES.get(kind, kind)
	var speed := 1.0
	if held_model == "":
		var it: Dictionary = Inventory.best_tool(ITEM_TOOL_KIND.get(kind, kind)) if is_local() else {}
		held_model = String(it.get("model", ""))
		speed = 1.0 + 0.08 * (int(it.get("tier", 1)) - 1)
		if held_model == "" or not ResourceLoader.exists(held_model):
			held_model = "res://assets/custom/tools/%s.glb" % kind
	if target_pos != Vector3.INF:
		face_towards(target_pos)
		_yaw = lerp_angle(_yaw, _target_yaw, 0.6)
	if is_local() and _net_active():
		_rpc_swing.rpc(kind, target_pos, held_model, speed)
	await _run_swing(kind, target_pos, held_model, speed)

@rpc("authority", "call_remote", "reliable")
func _rpc_swing(kind: String, target_pos: Vector3, held_model: String, speed: float) -> void:
	_run_swing(kind, target_pos, held_model, speed)

static func swing_clip(kind: String) -> String:
	var sw: Dictionary = SWINGS.get(KIND_ALIASES.get(kind, kind), SWINGS.axe)
	for c in sw.clips:
		if CharacterModel.has_animation(c): return c
	return sw.kaykit

func _run_swing(kind: String, target_pos: Vector3, held_model: String, speed: float) -> void:
	var sw: Dictionary = SWINGS.get(kind, SWINGS.axe)
	var clip := swing_clip(kind)
	var length := CharacterModel.anim_length(clip)
	var impact_n: float = float(CharacterModel.anim_meta(clip).get("impact", sw.impact if clip == sw.kaykit else 0.45))
	var t_imp := length * impact_n
	var strike := minf(0.16, t_imp * 0.45)
	var windup_spd := 0.8 * speed
	var strike_spd := 1.6 * speed
	var follow_spd := 1.05 * speed
	var token := _start_action(clip, false, held_model, true)
	var still := func() -> bool: return _busy and _action_token == token and is_inside_tree()
	model.set_action_speed(windup_spd)
	if target_pos != Vector3.INF: model.look_at_point(target_pos)
	await get_tree().create_timer(maxf(0.0, t_imp - strike) / windup_spd).timeout
	if not still.call():
		_swing_cleanup()
		return
	model.set_action_speed(strike_spd)
	model.trail(true)
	await get_tree().create_timer(strike / strike_spd).timeout
	if not still.call():
		_swing_cleanup()
		return
	# impact: hit-stop, camera kick, signal
	model.set_action_speed(0.02)
	tool_impact.emit(kind, target_pos)
	if camera: camera.kick(0.14 if kind in ["axe", "pickaxe", "hammer", "hoe"] else 0.07)
	if kind in ["fishing_rod", "bug_net"]: model.whip_held(30.0 if kind == "fishing_rod" else 18.0)
	elif kind == "watering_can": model.tilt_held(55.0, 0.5)
	await get_tree().create_timer(HIT_STOP).timeout
	if not still.call():
		_swing_cleanup()
		return
	model.trail(false)
	model.set_action_speed(follow_spd)
	await get_tree().create_timer(maxf(0.05, length * 0.94 - t_imp) / follow_spd).timeout
	_swing_cleanup()
	if _action_token == token: _end_action(false)

func _swing_cleanup() -> void:
	if model:
		model.trail(false)
		model.set_action_speed(1.0)
		model.look_at_point(null)

func is_busy() -> bool:
	return _busy

func cancel_action() -> void:
	if not _busy: return
	_end_action()

## Smoothly turn to face a world position (horizontal only).
func face_towards(world_pos: Vector3) -> void:
	var d := world_pos - global_position
	d.y = 0
	if d.length_squared() < 0.0001: return
	_target_yaw = atan2(-d.x, -d.z)

## Applies the appearance locally, syncs it to everyone and saves it into the profile.
func set_appearance(appearance: Dictionary) -> void:
	var a := CharacterModel.sanitize(appearance)
	if model: model.set_appearance(a)
	_loco_nat = {}
	net_appearance = JSON.stringify(a)
	if is_local():
		GameState.profile["appearance"] = a
		if Net.players.has(peer_id):
			Net.players[peer_id]["appearance"] = a
		if _net_active():
			_rpc_appearance.rpc(net_appearance)

func get_appearance() -> Dictionary:
	return model.get_appearance() if model else CharacterModel.default_appearance()

## Point ~1.6 m in front of the feet, on the ground (farm tile targeting).
func get_aim_point() -> Vector3:
	var p := global_position + _forward() * 1.6
	p.y = _ground_height(p, global_position.y)
	return p

func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if camera: camera.set_locked(locked)
	if locked:
		_set_focus(null, "")

func is_input_locked() -> bool:
	return _input_locked

## "wave" (Cheer) or "sit" (Sit_Floor_Down → Sit_Floor_Idle until you move).
func emote(emote_name: String) -> void:
	match emote_name:
		"wave", "cheer":
			if not _sitting: play_action("Cheer", -1.0, "", true)
		"sit":
			if _sitting: _stand_up()
			elif is_on_floor() and not _busy: _sit_down()

## The held tool/item node (or null).
func get_held_node() -> Node3D:
	return model.get_held_node() if model else null

func get_forward() -> Vector3:
	return _forward()

# ================================================================= networking
func _net_active() -> bool:
	return multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

@rpc("authority", "call_remote", "reliable")
func _rpc_action(anim: String, loop: bool, held_model: String, lock_move: bool) -> void:
	_start_action(anim, loop, held_model, lock_move)

@rpc("authority", "call_remote", "reliable")
func _rpc_end_action() -> void:
	_end_action(false)

@rpc("authority", "call_remote", "reliable")
func _rpc_appearance(json: String) -> void:
	net_appearance = json

func _start_action(anim: String, loop: bool, held_model: String, lock_move: bool) -> int:
	if _busy:
		_action_token += 1
		action_ended.emit()
	_action_token += 1
	_busy = true
	_action_lock_move = lock_move
	if model:
		model.set_held(held_model)
		var moving := net_speed > 0.5 and not lock_move
		_action_upper = moving or (not lock_move and anim in ["Use_Item", "Interact", "Throw", "Cheer"])
		if _action_upper:
			model.play_upper(anim, loop)
		else:
			model.play(anim, loop)
	return _action_token

func _end_action(broadcast := true) -> void:
	if not _busy: return
	_busy = false
	_action_token += 1
	if model:
		model.set_held("")
		model.stop_upper()
		if not _sitting:
			model.play_locomotion()
	if broadcast and is_local() and _net_active():
		_rpc_end_action.rpc()
	action_ended.emit()

# ================================================================= per-frame
func _physics_process(delta: float) -> void:
	if is_local():
		_local_physics(delta)
		_scan_accum += delta
		if _scan_accum >= 0.1:
			_scan_accum = 0.0
			_scan_interactables()
	else:
		_remote_update(delta)
	_update_animation(delta)

func _local_physics(delta: float) -> void:
	var input := Vector2.ZERO
	var can_move := not _input_locked and not (_busy and _action_lock_move)
	if not _input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _sitting and input.length() > 0.2:
		_stand_up()
	if _sitting: can_move = false
	_sprinting = can_move and Input.is_action_pressed("sprint") and not _input_locked

	var cam_yaw := camera.get_yaw() if camera else _yaw
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)
	if not can_move: dir = Vector3.ZERO
	var speed := SPRINT_SPEED if _sprinting else RUN_SPEED
	speed *= minf(1.0, dir.length())
	if dir.length() > 0.01: dir = dir.normalized()

	# shallow water: wade; deep water: blocked
	var wading := _is_wading(global_position)
	if wading: speed *= WADE_FACTOR
	var target_h := dir * speed
	if dir != Vector3.ZERO and _is_deep_water(global_position + dir * 0.8):
		target_h = Vector3.ZERO

	var hv := Vector3(velocity.x, 0, velocity.z)
	var rate := (ACCEL if target_h.length() > hv.length() else DECEL) * (1.0 if is_on_floor() else AIR_CONTROL)
	hv = hv.move_toward(target_h, rate * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	if is_on_floor():
		if can_move and not _input_locked and Input.is_action_just_pressed("jump") and not wading:
			velocity.y = JUMP_VELOCITY
			floor_snap_length = 0.0
			if model: model.squash(-0.1)
			var au = _audio()
			if au: au.play("jump", global_position)
			if _busy and not _action_lock_move: cancel_action()
	else:
		velocity.y -= GRAVITY * delta
		velocity.y = maxf(velocity.y, -40.0)

	if dir != Vector3.ZERO:
		_target_yaw = atan2(-dir.x, -dir.z)

	var pre_vel := velocity
	move_and_slide()
	if is_on_floor():
		floor_snap_length = 0.7
	# step up small ledges (fences' bases, rocks, stairs)
	if is_on_floor() and is_on_wall() and target_h.length() > 0.5:
		_try_step(Vector3(pre_vel.x, 0, pre_vel.z) * delta * 2.0)
	_ground_safety()

	_yaw = lerp_angle(_yaw, _target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	rotation.y = _yaw

	# air state + landing
	var air := not is_on_floor()
	if air: _air_time += delta
	_was_air = air
	if not air: _air_time = 0.0

	net_pos = global_position
	net_yaw = _yaw
	net_speed = Vector2(velocity.x, velocity.z).length()
	net_air = 2 if _sitting else (1 if (air and (velocity.y > 0.5 or _air_time > 0.18)) else 0)

func _try_step(motion: Vector3) -> void:
	if motion.length() < 0.01: return
	var xf := global_transform
	var up := Vector3.UP * STEP_HEIGHT
	if test_move(xf, up): return
	xf.origin += up
	var m := motion.normalized() * maxf(motion.length(), 0.12)
	if test_move(xf, m): return
	xf.origin += m
	var col := KinematicCollision3D.new()
	if test_move(xf, Vector3.DOWN * STEP_HEIGHT * 1.5, col):
		if col.get_normal().y > 0.7:
			global_position = xf.origin + col.get_travel()

## Never fall through or below the terrain; respawn if we somehow left the world.
func _ground_safety() -> void:
	var p := global_position
	if p.y < -60.0:
		global_position = _safe_spawn()
		velocity = Vector3.ZERO
		return
	var h := _ground_height(p, INF)
	if h != INF and p.y < h - 0.6:
		global_position.y = h + 0.05
		velocity.y = maxf(velocity.y, 0.0)
	elif h == INF and p.y < 0.0 and _world == null:
		# No world (tests / stub): treat y=0 as the floor.
		global_position.y = 0.0
		velocity.y = 0.0

func _ground_height(p: Vector3, fallback: float) -> float:
	if _world and _world.has_method("height_at"):
		return _world.height_at(p.x, p.z)
	return fallback if fallback != INF else 0.0

func _is_wading(p: Vector3) -> bool:
	if _world == null or not _world.has_method("is_water"): return false
	return _world.is_water(p.x, p.z) and p.y < Layout.WATER_Y + 0.4

func _is_deep_water(p: Vector3) -> bool:
	if _world == null or not _world.has_method("is_water") or not _world.has_method("height_at"): return false
	if not _world.is_water(p.x, p.z): return false
	return _world.height_at(p.x, p.z) < Layout.WATER_Y - DEEP_WATER

func _remote_update(delta: float) -> void:
	var d := net_pos - global_position
	if d.length() > 6.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-14.0 * delta))
	_yaw = lerp_angle(_yaw, net_yaw, 1.0 - exp(-14.0 * delta))
	rotation.y = _yaw

func _update_animation(delta: float) -> void:
	if model == null: return
	var speed := net_speed
	var air := net_air == 1
	var sitting := net_air == 2
	if _land_timer > 0.0:
		_land_timer -= delta
		if _land_timer <= 0.0 and not _busy and not sitting:
			model.play_locomotion()
	# locomotion blend: 0 idle, 1 walk, 2 run; playback speed keeps the planted foot locked to the ground
	if _loco_nat.is_empty(): _loco_nat = model.loco_speeds()
	var w: float = _loco_nat.walk
	var r: float = maxf(_loco_nat.run, w + 0.1)
	var blend := 0.0
	var scale_t := 1.0
	if speed > 0.05:
		if speed < w:
			blend = speed / w
			scale_t = lerpf(0.75, 1.0, blend)
		else:
			var f := clampf((speed - w) / (r - w), 0.0, 1.0)
			blend = 1.0 + f
			scale_t = clampf(speed / lerpf(w, r, f), 0.6, 1.8)
	model.set_locomotion(blend, scale_t)
	model._idle_weight_target = 1.0 if speed < 0.1 else 0.0
	# footsteps
	if not air and not sitting and speed > 0.6:
		_stride_accum += speed * delta
		var stride := 1.05 if speed < 3.0 else 1.45
		if _stride_accum >= stride:
			_stride_accum = 0.0
			footstep.emit(global_position, speed > RUN_SPEED + 0.5)
			var au = _audio()
			if au: au.footstep("", global_position, 0.0 if is_local() else -4.0)
	else:
		_stride_accum = 0.6
	if _night_light: _update_night_light(delta)

	if sitting or (_busy and not _action_upper):
		_was_air_vis = air
		return
	if air and not _was_air_vis:
		model.play_air()
	elif not air and _was_air_vis:
		model.squash(0.16)
		var au = _audio()
		if au: au.play("land", global_position)
		if speed < 1.0:
			model.play("Jump_Land", false)
			_land_timer = 0.25
		else:
			model.play_locomotion()
	_was_air_vis = air

var _was_air_vis := false

# ================================================================= sitting
func _sit_down() -> void:
	_sitting = true
	_start_sit_anim()
	if _net_active(): _rpc_sit.rpc(true)

func _stand_up() -> void:
	_sitting = false
	if model: model.play("Sit_Floor_StandUp", false)
	_land_timer = 0.55
	if _net_active() and is_local(): _rpc_sit.rpc(false)

func _start_sit_anim() -> void:
	if model == null: return
	model.play("Sit_Floor_Down", false)
	var tok := _action_token
	get_tree().create_timer(CharacterModel.anim_length("Sit_Floor_Down") * 0.9).timeout.connect(func():
		if _sitting and _action_token == tok and model: model.play("Sit_Floor_Idle", true))

@rpc("authority", "call_remote", "reliable")
func _rpc_sit(on: bool) -> void:
	if on:
		_sitting = true
		_start_sit_anim()
	else:
		_stand_up()

# ================================================================= input (local only)
func _unhandled_input(event: InputEvent) -> void:
	if not is_local(): return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_9 and not _input_locked:
			Inventory.select(k - KEY_1)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN) and not mb.ctrl_pressed:
			if _input_locked: return
			var step := -1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			Inventory.select(posmod(Inventory.selected + step, Inventory.HOTBAR))
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			# First click back into the world just recaptures the mouse.
			if camera and camera.try_capture():
				get_viewport().set_input_as_handled()
				return
	if _input_locked: return
	if _build_mode:
		return     # Farm/Housing build modes own clicks, X, emotes while active
	if event.is_action_pressed("interact"):
		_do_interact(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use_tool"):
		_do_interact(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("emote_wave"):
		emote("wave")
	elif event.is_action_pressed("sit"):
		emote("sit")

func _do_interact(from_click: bool) -> void:
	if _busy or _sitting: return
	_scan_interactables()
	if _focus and is_instance_valid(_focus):
		var target := _focus
		face_towards(_interact_pos(target))
		target.interact(self)
	elif from_click:
		Events.use_item.emit(Inventory.selected_id(), self)

# ================================================================= interaction
func _scan_interactables() -> void:
	if _input_locked or _sitting:
		_set_focus(null, "")
		return
	var best: Node = null
	var best_text := ""
	var best_score := INF
	var me := global_position
	var fwd := _forward()
	for n in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(n) or not n.is_inside_tree() or not n.has_method("get_interact_text"): continue
		if n is Node3D and not (n as Node3D).is_visible_in_tree(): continue
		var p := _interact_pos(n)
		var radius: float = n.interact_radius() if n.has_method("interact_radius") else INTERACT_DEFAULT_RADIUS
		var to := p - me
		if absf(to.y) > 3.0: continue
		to.y = 0
		var dist := to.length()
		if dist > radius: continue
		var facing := fwd.dot(to / dist) if dist > 0.01 else 1.0
		if facing < -0.1 and dist > 1.1: continue       # behind us
		var score := dist * (1.6 - 0.6 * facing)
		if score >= best_score: continue
		var text: String = n.get_interact_text(self)
		if text == "": continue
		best = n
		best_text = text
		best_score = score
	_set_focus(best, best_text)

func _set_focus(n: Node, text: String) -> void:
	if n != _focus:
		_focus = n
		Events.interact_focus_changed.emit(n)
	var prompt := ("[E] " + text) if n != null and text != "" else ""
	if prompt != _focus_text:
		_focus_text = prompt
		Events.interact_prompt.emit(prompt)

func _interact_pos(n: Node) -> Vector3:
	if n.has_method("get_interact_position"): return n.get_interact_position()
	if n is Node3D: return (n as Node3D).global_position
	return global_position

func get_focus() -> Node:
	return _focus

# ================================================================= misc
func _forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))

func _on_ui_panel_toggled(_panel: String, _open: bool) -> void:
	if camera: camera.on_panel_toggled(_panel, _open)

## A soft warm light around the local player at night so you can always see (fades with the world's night factor).
func _head_rest_height() -> float:
	var sk := model.skeleton
	var hb := sk.find_bone("Head" if model.rig_kind == "humanoid" else "head")
	return sk.get_bone_global_rest(hb).origin.y * MODEL_SCALE if hb >= 0 else 1.24

func _make_night_light() -> void:
	_night_light = OmniLight3D.new()
	_night_light.name = "NightGlow"
	_night_light.position = Vector3(0, 2.6, 0.4)
	_night_light.omni_range = 9.0
	_night_light.omni_attenuation = 1.2
	_night_light.light_color = Color(1.0, 0.86, 0.62)
	_night_light.light_energy = 0.0
	_night_light.shadow_enabled = false
	_night_light.light_specular = 0.1
	_night_light.visible = false
	add_child(_night_light)

func _update_night_light(delta: float) -> void:
	var f := 0.0
	if _world and _world.has_method("night_factor"): f = float(_world.night_factor())
	elif _world and _world.has_method("is_night"): f = 1.0 if _world.is_night() else 0.0
	var target := f * 0.9
	_night_light.light_energy = move_toward(_night_light.light_energy, target, delta * 0.5)
	_night_light.visible = _night_light.light_energy > 0.01

static var _audio_script = null
static var _audio_checked := false
## Audio team's static Audio class (src/audio/audio.gd), or null if absent.
static func _audio():
	if not _audio_checked:
		_audio_checked = true
		if ResourceLoader.exists("res://src/audio/audio.gd"): _audio_script = load("res://src/audio/audio.gd")
	return _audio_script

func _make_name_tag() -> void:
	_name_tag = Label3D.new()
	_name_tag.name = "NameTag"
	_name_tag.text = display_name
	_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_tag.no_depth_test = false
	_name_tag.fixed_size = false
	_name_tag.pixel_size = 0.0045
	_name_tag.font_size = 64
	_name_tag.outline_size = 18
	_name_tag.modulate = Color(1.0, 0.98, 0.92)
	_name_tag.outline_modulate = Color(0.22, 0.16, 0.1, 0.85)
	_name_tag.position = Vector3(0, _tag_height * MODEL_SCALE, 0)
	var font_path := "res://src/ui/fonts/Fredoka-SemiBold.ttf"
	if ResourceLoader.exists(font_path): _name_tag.font = load(font_path)
	add_child(_name_tag)

func set_display_name(n: String) -> void:
	display_name = n
	if _name_tag: _name_tag.text = n

## The owning client moves itself to its saved position (if valid), otherwise stays at the host's spawn.
func _restore_position() -> void:
	var p := GameState.last_position
	if p != Vector3.ZERO and _is_land(p):
		p.y = _ground_height(p, p.y) + 0.05
		global_position = p
	else:
		global_position = _safe_spawn_near(global_position)
	net_pos = global_position
	if camera: camera.snap()

func _is_land(p: Vector3) -> bool:
	if absf(p.x) > Layout.WORLD_HALF - 8 or absf(p.z) > Layout.WORLD_HALF - 8: return false
	if _world and _world.has_method("is_water") and _world.is_water(p.x, p.z): return false
	return true

func _safe_spawn() -> Vector3:
	return _safe_spawn_near(Layout.SPAWN)

func _safe_spawn_near(p: Vector3) -> Vector3:
	p.y = _ground_height(p, 0.0) + 0.05
	return p
