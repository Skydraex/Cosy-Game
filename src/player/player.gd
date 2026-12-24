class_name Player
extends CharacterBody3D
## A player character (local or remote). Spawned by PlayerManager through a MultiplayerSpawner;
## authority = owning peer. See src/player/README.md and SPEC.md "Player API".

signal action_ended
## Emitted on every peer at the impact frame of play_tool_swing (gatherables react to this, not to timers).
signal tool_impact(kind: String, target_pos: Vector3)
## Emitted on every peer each stride while walking/running on the ground (audio: footsteps).
signal footstep(pos: Vector3, sprinting: bool)
## Local only: move / jump input arrived while a movement-locking pose plays (lying on a bed, sitting on a chair).
## The pose owner (Farm / Housing) should start its get-up; the body never moves while the pose is held.
signal move_intent_while_posed
## Local only: the player was put back on safe ground (reason: "water", "stuck", "fell", "unstuck").
signal rescued(reason: String)

# ---------------------------------------------------------------- tuning
## Every movement / camera / animation-feel number lives in src/player/movement_tuning.gd (see MOVEMENT_BRIEF.md).
## The constants below are kept only as the defaults other code and tests may still read.
const MT := preload("res://src/player/movement_tuning.gd")
const MODEL_SCALE := 1.0
const RUN_SPEED := 4.8           # default jog (Palia-style: you run by default) — live value: tune.run_speed
const SPRINT_SPEED := 6.5        # modest sprint — live value: tune.sprint_speed
const STEP_HEIGHT := 0.42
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
const SWING_TOOLS := ["axe", "pickaxe", "net"]   # SPEC v21: left click swings these (ItemDB "tool"), never a prompt
const KIND_ALIASES := {"net": "bug_net", "rod": "fishing_rod", "can": "watering_can", "watering": "watering_can"}

# ---------------------------------------------------------------- public state
var peer_id: int = 1
var display_name: String = "Traveller"
var model: CharacterModel
var camera: PlayerCamera

# Replicated (see PlayerManager._make_synchronizer)
var net_pos := Vector3.ZERO:
	set(v):
		net_pos = v
		_net_dirty = true
var net_yaw := 0.0
var net_speed := 0.0             # horizontal speed, drives the locomotion blend on remotes
var net_air := 0                 # 0 grounded, 1 airborne, 2 sitting, 3 swimming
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
var _steps: FootstepTracker = null   # Audio team: footsteps on the foot plants
var _night_light: OmniLight3D
var tune: Resource = MT.current()
var _capsule: CapsuleShape3D
var _vis_prev := Vector3.ZERO     # body position at the previous / latest physics tick (drawn in between)
var _vis_cur := Vector3.ZERO
var _vis_pos := Vector3.ZERO      # where the body is drawn this frame
var _vis_off_y := 0.0             # eases step-ups: the drawn body lags the collider vertically for a moment
var _coyote := 0.0
var _jump_buf := 0.0
var _jumped := false
var _anim_speed := 0.0            # smoothed speed that drives the idle/walk/run blend (the blend time)
var _turn_rate := 0.0             # rad/s, + = turning left
var _fwd_accel := 0.0             # m/s², along the travel direction
var _getup_lock := 0.0            # seconds left of a stand-up: no movement until it has played
var _pose_ping := 0.0
var _net_dirty := false
var _net_clock := 0.0
var _snaps: Array = []            # remote: [[time, pos, yaw]] received states, drawn slightly in the past
var _rescue_busy := false
var _embedded_t := 0.0
var _water_stall_t := 0.0
var _water_stall_from := Vector3.INF
var _safety_accum := 0.0
var _crumbs: Array = []           # recent places we were running about freely (newest last) — Unstuck goes back there
var _fade_rect: ColorRect
var _swimming := false            # afloat in deep water (only when swimming is available, see _can_swim)
var _swim_anim := ""
var _swim_exit_t := 0.0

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
	floor_max_angle = deg_to_rad(float(tune.floor_max_angle_deg))
	floor_snap_length = float(tune.floor_snap)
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
	_capsule = shape

	model = CharacterModel.new()
	model.name = "Model"
	model.rotation.y = PI       # KayKit faces +Z, Godot forward is -Z
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	_steps = FootstepTracker.attach(self, model, false, _step_speed)
	_steps.run_from = float(tune.run_speed) + 0.5
	_steps.planted.connect(func(p: Vector3, run: bool, _foot: int): footstep.emit(p, run))
	# rig-dependent framing: KayKit chibi (big head, 2.35 m) vs humanoid storybook body (~1.85 m)
	var head_y := _head_rest_height()
	if model.rig_kind == "humanoid":
		_tag_height = head_y + 0.55
		_pivot_height = head_y - float(tune.cam_pivot_below_head)
		shape.height = clampf(head_y + 0.3, 1.4, 2.2)
		shape.radius = 0.34
		cs.position.y = shape.height * 0.5
	if net_appearance != "":
		var d = JSON.parse_string(net_appearance)
		if d is Dictionary: model.set_appearance(d)
	rotation.y = _yaw
	_world = get_node_or_null("/root/Main/WorldRoot/World")
	_sync_visual()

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
		Events.level_up.connect(func(_s, _l): if model and model.has_method("react_face"): model.react_face("level_up"))   # Animation Polish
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
	_swing_whiff = false
	tool_impact.emit(kind, target_pos)     # listeners call mark_whiff() when the contact met nothing (SPEC v21)
	model.set_action_speed(strike_spd if _swing_whiff else 0.02)
	if camera and not _swing_whiff: camera.kick(0.14 if kind in ["axe", "pickaxe", "hammer", "hoe"] else 0.07)
	if kind in ["fishing_rod", "bug_net"]: model.whip_held(30.0 if kind == "fishing_rod" else 18.0)
	elif kind == "watering_can": model.tilt_held(55.0, 0.5)
	await get_tree().create_timer(0.001 if _swing_whiff else HIT_STOP).timeout
	if not still.call():
		_swing_cleanup()
		return
	model.trail(false)
	model.set_action_speed(follow_spd)
	await get_tree().create_timer(maxf(0.05, length * 0.94 - t_imp) / follow_spd).timeout
	_swing_cleanup()
	if _action_token == token: _end_action(false)

## SPEC v21: the swing's contact met nothing: no hit-stop, no camera kick (the swing just carries through).
var _swing_whiff := false
func mark_whiff() -> void:
	_swing_whiff = true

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
			elif is_on_floor() and not _busy and _getup_lock <= 0.0: _sit_down()

## The held tool/item node (or null).
func get_held_node() -> Node3D:
	return model.get_held_node() if model else null

func get_forward() -> Vector3:
	return _forward()

## Where the body is drawn this frame (smoothed between physics ticks and over step-ups). Cameras follow this.
func visual_position() -> Vector3:
	return _vis_pos if is_local() else global_position

func is_airborne() -> bool:
	return net_air == 1

## How far below the surface the feet float. The tuning value is for the slim adult (water line at the upper chest);
## shorter builds float higher by their hip-height ratio, or the child would swim with its face under water.
func _float_depth() -> float:
	var k := 1.0
	if model and model.skeleton:
		k = clampf(model.skeleton.motion_scale, 0.5, 1.1)
	return float(tune.swim_float_depth) * k

func is_swimming() -> bool:
	return net_air == 3

## Swimming is on when MovementTuning.swim_mode says so: "on", "off", or "auto" = only once the swim clips exist
## (hv/swim_idle + hv/swim_forward). Without it, deep water puts you back on the shore.
func _can_swim() -> bool:
	var mode := String(tune.swim_mode)
	if mode == "on": return true
	if mode == "off": return false
	return CharacterModel.has_animation("hv/swim_idle") and CharacterModel.has_animation("hv/swim_forward")

func _water_surface(p: Vector3) -> float:
	if _world and _world.has_method("water_surface_at"): return float(_world.water_surface_at(p.x, p.z))
	return Layout.WATER_Y

## True while a movement-locking pose or action holds the body (lying, sitting, tool swing, getting up).
func is_posed() -> bool:
	return _sitting or _getup_lock > 0.0 or (_busy and _action_lock_move)

## Instantly move the player (no easing trail; camera and hair are reset).
func teleport_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	net_pos = pos
	_sync_visual()
	if camera: camera.snap()
	if model and model.has_method("reset_hair"): model.reset_hair()

## Esc menu "Unstuck": short fade, then back to the closest place you can actually stand (works anywhere).
func unstuck() -> void:
	_rescue("unstuck")

## Closest dry, level, collision-free spot to `from` (shore points from the Water team are used when they exist).
func nearest_standable(from: Vector3, min_radius := 0.0) -> Vector3:
	if _world == null:
		return Vector3(from.x, 0.0, from.z)
	# Water team's shore finder (terrain-aware, a step back from the waterline); we add our own capsule test
	if min_radius <= 0.0 and _world.has_method("nearest_standable_shore_point") and _world.has_method("is_water") and _world.is_water(from.x, from.z):
		var sp = _world.nearest_standable_shore_point(from, 0.0, Callable(self, "_capsule_free_at"))
		if sp is Vector3 and _standable(sp):
			return Vector3(sp.x, _ground_height(sp, sp.y) + 0.05, sp.z)
	var r := min_radius
	while r <= 120.0:
		var n := 1 if r < 0.01 else clampi(int(r * 5.0), 8, 48)
		for i in n:
			var a := TAU * float(i) / float(n) + r * 0.37
			var c := Vector3(from.x + cos(a) * r, 0.0, from.z + sin(a) * r)
			if _standable(c):
				return Vector3(c.x, _ground_height(c, 0.0) + 0.05, c.z)
		r += 0.75 if r < 12.0 else 2.0
	return _safe_spawn()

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
	if not is_local(): return
	_local_physics(delta)
	_scan_accum += delta
	if _scan_accum >= 0.1:
		_scan_accum = 0.0
		_scan_interactables()

func _process(delta: float) -> void:
	if is_local():
		_update_visual(delta)
	else:
		_remote_frame(delta)
	_update_animation(delta)
	_update_swim_fx()

var _swim_fx: Node3D
var _swim_fx_on := false

## Water team's swim effects (wake rings while moving, idle rings when still, a splash going in and coming out).
## Runs on every peer from the synced state (net_air 3 = swimming), so friends see your wake too.
func _update_swim_fx() -> void:
	var swim := net_air == 3
	if not swim and _swim_fx == null:
		return
	if _swim_fx == null or not is_instance_valid(_swim_fx):
		_swim_fx = WorldWater.attach_swim_fx(self)
		if _swim_fx == null:
			return
	_swim_fx.call("set_state", 2 if swim else 0, net_speed > 0.4)     # WaterSwimFx.SWIM / DRY
	if swim != _swim_fx_on:
		_swim_fx_on = swim
		_swim_fx.call("splash", 1.0 if swim else 0.5)

func _local_physics(delta: float) -> void:
	var t := tune
	if _rescue_busy:
		velocity = Vector3.ZERO
		_publish_state(false)
		return
	var input := Vector2.ZERO
	var wants_jump := false
	if not _input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wants_jump = Input.is_action_just_pressed("jump")
	var wants_move := input.length() > 0.2 or wants_jump
	# poses: any move / jump input first gets you up; the body never travels in a sitting or lying pose
	if _getup_lock > 0.0: _getup_lock -= delta
	if _sitting and wants_move:
		_stand_up()
		wants_jump = false
	var posed := _busy and _action_lock_move
	_pose_ping -= delta
	if posed and wants_move and _pose_ping <= 0.0:
		_pose_ping = 0.25
		move_intent_while_posed.emit()
	var can_move := not _input_locked and not posed and not _sitting and _getup_lock <= 0.0

	var cam_yaw := camera.get_yaw() if camera else _yaw
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)
	if not can_move: dir = Vector3.ZERO
	var amount := minf(1.0, dir.length())
	dir = dir.normalized() if amount > 0.01 else Vector3.ZERO
	_sprinting = can_move and amount > 0.1 and Input.is_action_pressed("sprint")
	_update_sprint_fatigue(delta, t)
	var speed: float = lerpf(float(t.run_speed), float(t.sprint_speed), sprint_factor()) * amount if _sprinting else float(t.run_speed) * amount

	# shallow water: wade. Deep water: you cannot walk in (and if you end up in it you are put back on the shore).
	var wading := _is_wading(global_position)
	var can_swim := _can_swim()
	_update_swim_state(can_swim)
	if _swimming:
		speed = (float(t.swim_sprint_speed) if _sprinting else float(t.swim_speed)) * amount
	elif wading: speed *= float(t.wade_factor)

	var hv := Vector3(velocity.x, 0, velocity.z)
	var hs := hv.length()
	var move_dir := dir
	if dir != Vector3.ZERO:
		_target_yaw = atan2(-dir.x, -dir.z)
		# at speed the body carries you through a turn in a short arc instead of snapping sideways
		var fwd := _forward()
		var ang := fwd.signed_angle_to(dir, Vector3.UP)
		var slip := lerpf(1.0, float(t.strafe_slip), clampf((hs - 1.0) / 2.0, 0.0, 1.0))
		move_dir = fwd.rotated(Vector3.UP, ang * slip)
		speed *= lerpf(1.0, 0.7, clampf(absf(ang) / PI, 0.0, 1.0))
	var target_h := move_dir * speed
	if not can_swim and dir != Vector3.ZERO and not _in_deep_water(global_position) and _is_deep_water(global_position + move_dir * 0.8):
		target_h = Vector3.ZERO

	# speed changes: quick to respond, eased into the final speed / into the stop
	if posed or _sitting:
		hv = Vector3.ZERO
	else:
		var speeding := target_h.length() > hs + 0.01
		var top: float = float(t.accel) if speeding else float(t.decel)
		var ease_k: float = float(t.accel_ease) if speeding else float(t.decel_ease)
		if _swimming:
			top = float(t.swim_accel)          # water: slow to get going, long glide
			ease_k = float(t.swim_ease)
		elif not is_on_floor():
			top *= float(t.air_control)
			ease_k *= float(t.air_control)
		var diff := target_h - hv
		var dl := diff.length()
		if dl > 0.0001:
			var step := minf(dl, minf(top * delta, maxf(dl * (1.0 - exp(-ease_k * delta)), 1.5 * delta)))
			hv += diff / dl * step
	_fwd_accel = (hv.length() - hs) / maxf(delta, 0.0001)
	velocity.x = hv.x
	velocity.z = hv.z

	# jump: low and soft, with a little forgiveness either side of the edge / the landing
	var on_floor := is_on_floor()
	_coyote = float(t.coyote_time) if on_floor else _coyote - delta
	_jump_buf = float(t.jump_buffer) if (wants_jump and can_move) else _jump_buf - delta
	if on_floor: _jumped = false
	if _swimming:
		# afloat: no gravity, the body eases to the float line with a slow bob; no jumping
		var float_y := _water_surface(global_position) - _float_depth() + sin(Time.get_ticks_msec() * 0.0021) * 0.025
		velocity.y = clampf((float_y - global_position.y) * 5.0, -3.0, 2.0)
		_jump_buf = 0.0
		_jumped = false
		floor_snap_length = 0.0
		# climbing out: pushing against a bank that you could stand on hops you up onto it
		if dir != Vector3.ZERO and is_on_wall():
			var ahead := global_position + dir * 0.9
			var gh := _ground_height(ahead, -INF)
			if gh > -INF and gh - global_position.y < float(t.swim_climb_height) and not _is_deep_water(ahead) and _capsule_free_at(Vector3(ahead.x, gh, ahead.z)):
				_swimming = false
				_vis_off_y -= (gh + 0.05) - global_position.y
				global_position = Vector3(ahead.x, gh + 0.05, ahead.z)
				velocity = dir * 1.5
	elif _jump_buf > 0.0 and _coyote > 0.0 and can_move and not _jumped:
		velocity.y = t.jump_velocity() * (0.8 if wading else 1.0)
		_jump_buf = 0.0
		_coyote = 0.0
		_jumped = true
		floor_snap_length = 0.0
		if model and float(t.takeoff_stretch) > 0.0: model.squash(-float(t.takeoff_stretch))
		var au = _audio()
		if au: au.play("jump", global_position)
		if _busy and not _action_lock_move: cancel_action()
	elif not on_floor:
		var g: float = float(t.gravity_up) if velocity.y > 0.0 else float(t.gravity_down)
		velocity.y = maxf(velocity.y - g * delta, -float(t.max_fall_speed))

	var pre_vel := velocity
	var pre_pos := global_position
	move_and_slide()
	if is_on_floor():
		floor_snap_length = float(t.floor_snap)
	# step up small ledges (fences' bases, rocks, stairs)
	# P36: the step-up REPLACES this frame's slide (it starts again from where the frame began and moves exactly this
	# frame's run motion). It used to add twice the run velocity on top of the slide whenever you grazed a wall or plinth,
	# so sprinting along any house went ~3x sprint speed (owner's "speed boost along buildings").
	if is_on_floor() and is_on_wall() and target_h.length() > 0.5:
		var wn := get_wall_normal()
		wn.y = 0.0
		if wn.length() > 0.01 and -wn.normalized().dot(Vector3(pre_vel.x, 0, pre_vel.z)) > 0.5:
			_try_step(Vector3(pre_vel.x, 0, pre_vel.z) * delta, pre_pos)
	# a sudden change of height while grounded (step up, snap down a kerb) is eased for the drawn body and the camera;
	# anything a walkable slope explains is left alone
	if on_floor and is_on_floor():
		var moved := global_position - pre_pos
		var fn := get_floor_normal()
		var slope_dy := -(moved.x * fn.x + moved.z * fn.z) / maxf(fn.y, 0.3)     # height change the slope itself explains
		var pop := moved.y - slope_dy
		if absf(pop) > 0.03:
			_vis_off_y -= pop
	_ground_safety()
	_safety_watch(delta, dir != Vector3.ZERO)

	# body turn: smoothed and rate-limited
	var want := lerp_angle(_yaw, _target_yaw, 1.0 - exp(-float(t.turn_sharpness) * delta))
	var max_step := deg_to_rad(float(t.turn_max_deg)) * delta
	var dyaw := clampf(angle_difference(_yaw, want), -max_step, max_step)
	_yaw = wrapf(_yaw + dyaw, -PI, PI)
	_turn_rate = dyaw / maxf(delta, 0.0001)
	rotation.y = _yaw

	var air := not is_on_floor()
	_air_time = _air_time + delta if air else 0.0
	_was_air = air
	_publish_state(air)

func _publish_state(air: bool) -> void:
	if (global_position - _vis_cur).length() > 3.0:
		_vis_cur = global_position       # teleported: nothing to draw in between
		_vis_off_y = 0.0
	_vis_prev = _vis_cur
	_vis_cur = global_position
	net_pos = global_position
	net_yaw = _yaw
	net_speed = Vector2(velocity.x, velocity.z).length()
	net_air = 2 if _sitting else (3 if _swimming else (1 if (air and (_jumped or _air_time > float(tune.air_pose_delay))) else 0))

func _sync_visual() -> void:
	_vis_prev = global_position
	_vis_cur = global_position
	_vis_pos = global_position
	_vis_off_y = 0.0
	if model: model.position = Vector3.ZERO

## Draw the body between the last two physics ticks (smooth at any frame rate) and ease out step-ups.
func _update_visual(delta: float) -> void:
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	_vis_off_y = clampf(_vis_off_y, -0.6, 0.6) * exp(-3.0 * delta / maxf(float(tune.step_smooth_time), 0.01))
	if absf(_vis_off_y) < 0.001: _vis_off_y = 0.0
	_vis_pos = _vis_prev.lerp(_vis_cur, f) + Vector3.UP * _vis_off_y
	if model: model.global_position = _vis_pos

func _try_step(motion: Vector3, from := Vector3.INF) -> void:
	if motion.length() < 0.01: return
	var xf := global_transform
	if from != Vector3.INF: xf.origin = from
	var start_y := xf.origin.y
	var step_h := float(tune.step_height)
	var up := Vector3.UP * step_h
	if test_move(xf, up): return
	xf.origin += up
	var m := motion.normalized() * maxf(motion.length(), 0.12)
	if test_move(xf, m): return
	xf.origin += m
	var col := KinematicCollision3D.new()
	if test_move(xf, Vector3.DOWN * step_h * 1.5, col):
		if col.get_normal().y > 0.7:
			var dest := xf.origin + col.get_travel()
			# P36: a real step only (the ground there is higher); never a free horizontal shove at the same height
			if dest.y - start_y < 0.04: return
			global_position = dest

## Never fall through or below the terrain; put back on safe ground if we somehow left the world.
func _ground_safety() -> void:
	var p := global_position
	# home-plot instances (SPEC v12) live far outside the valley on purpose: only their own clearing counts as "in bounds" there
	var out_of_bounds := absf(p.x) > Layout.WORLD_HALF + 30.0 or absf(p.z) > Layout.WORLD_HALF + 30.0
	if Layout.in_home_space(p.x, p.z):
		out_of_bounds = _home_offset(p).length() > Layout.HOME_WALK_RADIUS + 6.0
	if p.y < float(tune.fall_out_y) or (_world != null and out_of_bounds):
		velocity = Vector3.ZERO
		_rescue("fell")
		return
	var h := _ground_height(p, INF)
	if h != INF and p.y < h - 0.6:
		global_position.y = h + 0.05
		velocity.y = maxf(velocity.y, 0.0)
	elif h == INF and p.y < 0.0 and _world == null:
		# No world (tests / stub): treat y=0 as the floor.
		global_position.y = 0.0
		velocity.y = 0.0

## Watches for the three ways a player can be trapped and gets them out without being asked:
##  - in deep water (no swimming yet): back to the nearest shore at once
##  - wading but making no headway for a few seconds (bank too steep): back to the nearest shore
##  - wedged inside geometry (cannot move a step in any direction): to the nearest free spot
func _safety_watch(delta: float, trying: bool) -> void:
	if _rescue_busy: return
	var p := global_position
	if _swimming: return
	if _in_deep_water(p) and not _can_swim():
		_rescue("water")
		return
	var limit := float(tune.stuck_seconds)
	if trying and _is_wading(p):
		if _water_stall_from == Vector3.INF or p.distance_to(_water_stall_from) > 0.6:
			_water_stall_from = p
			_water_stall_t = 0.0
		_water_stall_t += delta
		if _water_stall_t > limit:
			_water_stall_t = 0.0
			_water_stall_from = Vector3.INF
			_rescue("water")
			return
	else:
		_water_stall_from = Vector3.INF
		_water_stall_t = 0.0
	_safety_accum += delta
	if _safety_accum < 0.5: return
	var dt := _safety_accum
	_safety_accum = 0.0
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	# breadcrumbs: places where we were moving about freely on dry ground
	if is_on_floor() and flat_speed > 2.0 and not _is_wading(p) and (_crumbs.is_empty() or p.distance_to(_crumbs[-1]) > 2.0):
		_crumbs.append(p)
		if _crumbs.size() > 24: _crumbs.pop_front()
	if trying and flat_speed < 0.3 and _is_embedded():
		_embedded_t += dt
		if _embedded_t > limit:
			_embedded_t = 0.0
			_rescue("stuck")
	else:
		_embedded_t = 0.0

## True when the capsule cannot move a short step in any direction (boxed in / inside a collider).
func _is_embedded() -> bool:
	var xf := global_transform
	for i in 8:
		var a := TAU * float(i) / 8.0
		if not test_move(xf, Vector3(cos(a), 0, sin(a)) * 0.3): return false
	return true

func _standable(c: Vector3) -> bool:
	if _world == null: return true
	if not _is_land(c): return false
	var h := _ground_height(c, 0.0)
	if h < Layout.WATER_Y + 0.05: return false
	for o in [Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
		var q: Vector3 = c + o
		if absf(_ground_height(q, h) - h) > 0.45: return false       # too steep to stand on
		if _world.has_method("is_water") and _world.is_water(q.x, q.z): return false
	return _capsule_free_at(Vector3(c.x, h, c.z))

## True if the body would fit standing with its feet at `feet` (nothing solid in the way).
func _capsule_free_at(feet: Vector3) -> bool:
	if _capsule == null or not is_inside_tree(): return true
	var prm := PhysicsShapeQueryParameters3D.new()
	prm.shape = _capsule
	prm.transform = Transform3D(Basis.IDENTITY, Vector3(feet.x, feet.y + _capsule.height * 0.5 + 0.12, feet.z))
	prm.collision_mask = collision_mask
	prm.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(prm, 1).is_empty()

func _rescue(reason: String) -> void:
	if _rescue_busy or not is_local(): return
	_rescue_busy = true
	velocity = Vector3.ZERO
	if _busy: cancel_action()
	if _sitting:
		_sitting = false
		if model: model.play_locomotion()
	await _fade_to(1.0)
	if not is_inside_tree(): return
	var dest := Vector3.INF
	if reason == "unstuck" or reason == "stuck":
		# back to where we were last running about freely (newest first), else the nearest free spot a few steps away
		for i in range(_crumbs.size() - 1, -1, -1):
			var c: Vector3 = _crumbs[i]
			if c.distance_to(global_position) > 2.5 and _standable(c):
				dest = Vector3(c.x, _ground_height(c, c.y) + 0.05, c.z)
				break
		if dest == Vector3.INF: dest = nearest_standable(global_position, 2.5 if _standable(global_position) else 0.0)
	else:
		var from := global_position
		if Layout.in_home_space(from.x, from.z):
			# in a home plot: back to its entrance, never to the valley
			from = Layout.plot_center(Layout.home_cell_at(from)) + Layout.HOME_ARRIVE
		elif absf(from.x) > Layout.WORLD_HALF or absf(from.z) > Layout.WORLD_HALF or from.y < float(tune.fall_out_y):
			from = Vector3(clampf(from.x, -Layout.WORLD_HALF + 10.0, Layout.WORLD_HALF - 10.0), 0.0, clampf(from.z, -Layout.WORLD_HALF + 10.0, Layout.WORLD_HALF - 10.0))
		dest = nearest_standable(from)
	teleport_to(dest)
	_target_yaw = _yaw
	rescued.emit(reason)
	match reason:
		"water": Events.toast.emit("The water is too deep here. You're back on the shore.", "info")
		"unstuck": Events.toast.emit("Moved you to the nearest safe spot.", "info")
		_: Events.toast.emit("Whoops! Set you back on safe ground.", "info")
	await _fade_to(0.0)
	_rescue_busy = false

func _fade_to(alpha: float) -> void:
	if _fade_rect == null:
		var layer := CanvasLayer.new()
		layer.name = "RescueFade"
		layer.layer = 90
		add_child(layer)
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0.06, 0.05, 0.04, 0.0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_fade_rect)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade_rect, "color:a", alpha, maxf(float(tune.rescue_fade), 0.01))
	await tw.finished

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
	return _world.height_at(p.x, p.z) < Layout.WATER_Y - float(tune.deep_water)

## Enter the swim state once the water carries you (bed too deep to stand, body down to the float line); leave it when
## the bed comes up enough to stand on. A short hold stops flicker on the boundary.
func _update_swim_state(can_swim: bool) -> void:
	if not can_swim or _world == null or _sitting:
		_swimming = false
		return
	var p := global_position
	var surface := _water_surface(p)
	var deep := _is_deep_water(p)
	if not _swimming:
		if deep and p.y <= surface - _float_depth() + 0.12:
			_swimming = true
			_swim_exit_t = 0.0
			if _busy: cancel_action()
	else:
		var bed := _ground_height(p, -INF)
		if not deep or (bed > -INF and bed >= surface - _float_depth() - 0.05):
			_swim_exit_t += get_physics_process_delta_time()
			if _swim_exit_t > 0.12: _swimming = false
		else:
			_swim_exit_t = 0.0

## Actually in deep water: over a deep bed and sunk below the surface (jumping across above it does not count).
func _in_deep_water(p: Vector3) -> bool:
	return p.y < Layout.WATER_Y - 0.35 and _is_deep_water(p)

## Remote players: drawn a moment in the past, interpolated between the states we received (even speed, no
## 20 Hz pulsing), coasting briefly on the last velocity if a packet is late. Runs every rendered frame.
func _remote_frame(delta: float) -> void:
	_net_clock += delta
	var now := _net_clock
	if _net_dirty:
		_net_dirty = false
		if _snaps.is_empty() or net_pos.distance_to(_snaps[-1][1]) > float(tune.net_snap_distance):
			_snaps = [[now, net_pos, net_yaw]]
			global_position = net_pos
			_yaw = net_yaw
		elif now - float(_snaps[-1][0]) > 0.001:
			_snaps.append([now, net_pos, net_yaw])
			if _snaps.size() > 24: _snaps.pop_front()
	if _snaps.is_empty(): return
	var rt := now - float(tune.net_delay)
	var pos: Vector3 = _snaps[-1][1]
	var yaw: float = _snaps[-1][2]
	var last: Array = _snaps[-1]
	if rt >= float(last[0]):
		if _snaps.size() >= 2:
			var prev: Array = _snaps[-2]
			var span := maxf(float(last[0]) - float(prev[0]), 0.001)
			var vel: Vector3 = ((last[1] as Vector3) - (prev[1] as Vector3)) / span
			var ext := maxf(float(tune.net_extrapolate), 0.001)
			var e := rt - float(last[0])
			# coast on the last velocity, then ease back onto the last known spot if nothing more arrives
			pos += vel * (minf(e, ext) * clampf(1.0 - (e - ext) / ext, 0.0, 1.0))
	elif rt <= float(_snaps[0][0]):
		pos = _snaps[0][1]
		yaw = _snaps[0][2]
	else:
		for i in range(_snaps.size() - 1, 0, -1):
			var a: Array = _snaps[i - 1]
			if rt >= float(a[0]):
				var b: Array = _snaps[i]
				var f := clampf((rt - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
				pos = (a[1] as Vector3).lerp(b[1], f)
				yaw = lerp_angle(a[2], b[2], f)
				break
	var k := 1.0 - exp(-28.0 * delta)
	global_position = pos if global_position.distance_to(pos) > float(tune.net_snap_distance) else global_position.lerp(pos, k)
	var prev_yaw := _yaw
	_yaw = lerp_angle(_yaw, yaw, k)
	_turn_rate = lerpf(_turn_rate, angle_difference(prev_yaw, _yaw) / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))
	rotation.y = _yaw

# ------------------------------------------------------------------ SPEC v31: sprint eases back to a jog (no UI)
var _sprint_held := 0.0      # seconds of (recent) unbroken sprint; recovers while not sprinting
var _sprint_cue_done := false

func _update_sprint_fatigue(delta: float, t) -> void:
	var full := float(t.sprint_full_seconds)
	var ease_s := maxf(0.01, float(t.sprint_ease_seconds))
	var moving := Vector2(velocity.x, velocity.z).length() > float(t.run_speed) * 0.8
	if _sprinting and not _swimming and moving:
		_sprint_held = minf(full + ease_s, _sprint_held + delta)
	elif not _sprinting:
		_sprint_held = maxf(0.0, _sprint_held - delta * (full + ease_s) / maxf(0.1, float(t.sprint_recover_seconds)))
	# one soft breath as the pace starts to ease; Audio may map "sprint_breath" to a sound (silent if unmapped)
	if _sprint_held >= full and not _sprint_cue_done:
		_sprint_cue_done = true
		Sfx.play("sprint_breath", global_position + Vector3(0, 1.5, 0), -10.0)
	elif _sprint_held < full * 0.5:
		_sprint_cue_done = false

## 1 = full sprint, 0 = eased all the way back to the jog. Also a posture cue for the animator (tired lean).
func sprint_factor() -> float:
	var t = tune
	var full := float(t.sprint_full_seconds)
	var x := clampf((_sprint_held - full) / maxf(0.01, float(t.sprint_ease_seconds)), 0.0, 1.0)
	return 1.0 - x * x * (3.0 - 2.0 * x)

## Ground speed for footsteps: 0 in the air, sitting, swimming or while an action holds the legs.
func _step_speed() -> float:
	if net_air != 0 or (_busy and not _action_upper): return 0.0
	return _anim_speed

func _update_animation(delta: float) -> void:
	if model == null: return
	var t := tune
	var air := net_air == 1
	var sitting := net_air == 2
	var swim := net_air == 3
	if swim or _swim_anim != "":
		# swim clips (Animation team): tread water when still, stroke when moving; back to locomotion on leaving
		var want := ""
		if swim: want = "hv/swim_forward" if net_speed > 0.4 else "hv/swim_idle"
		if want != _swim_anim and not _busy:
			_swim_anim = want
			if want == "": model.play_locomotion()
			elif CharacterModel.has_animation(want): model.play(want, true)
	if _land_timer > 0.0:
		_land_timer -= delta
		if _land_timer <= 0.0 and not _busy and not sitting:
			model.play_locomotion()
	# idle / walk / run blend follows a smoothed speed (that smoothing IS the blend time between gaits);
	# playback speed follows ground speed so the planted foot does not slide
	var prev_speed := _anim_speed
	_anim_speed = lerpf(_anim_speed, net_speed, 1.0 - exp(-float(t.blend_sharpness) * delta))
	if net_speed < 0.05 and _anim_speed < 0.05: _anim_speed = 0.0
	if not is_local(): _fwd_accel = lerpf(_fwd_accel, (_anim_speed - prev_speed) / maxf(delta, 0.0001), 1.0 - exp(-8.0 * delta))
	var speed := _anim_speed
	# Animation Polish (P69): the model phase-syncs walk / jog / sprint and takes its cadence from the REAL ground speed
	# (no lag, so feet never keep running after the body stops); gait weights ease on their own. Sitting / swimming /
	# actions don't use the locomotion branch, so it's driven every frame.
	model.drive_locomotion(net_speed if not (sitting or swim) else 0.0, delta, "player")
	# lean into turns and (a little) into speeding up / braking; upright in the air, in poses and during actions
	if air or sitting or swim or (_busy and not _action_upper) or _getup_lock > 0.0:
		model.set_lean(0.0, seat_lean if sitting else 0.0)     # v13 interiors hook: seated reactions at table games
	else:
		var frac := clampf(speed / maxf(float(t.run_speed), 0.1), 0.0, 1.3)
		var roll := clampf(-rad_to_deg(_turn_rate) * float(t.lean_turn_gain) * frac, -float(t.lean_turn_deg), float(t.lean_turn_deg))
		var pitch := clampf(_fwd_accel / maxf(float(t.accel), 1.0), -1.0, 1.0) * float(t.lean_accel_deg)
		model.set_lean(deg_to_rad(roll), deg_to_rad(pitch))
	# footsteps: FootstepTracker (Audio, P39) plays them on the real foot plants and re-emits `footstep`
	if _night_light: _update_night_light(delta)

	if sitting or swim or (_busy and not _action_upper):
		_was_air_vis = air
		return
	if air and not _was_air_vis:
		model.play_air()
	elif not air and _was_air_vis:
		if float(t.land_squash) > 0.0: model.squash(float(t.land_squash))
		var au = _audio()
		if au: au.play("land", global_position)
		if model.has_method("react_face"): model.react_face("land")     # Animation Polish: squeeze on impact, then a pleased smile
		if speed < 1.0:
			model.play("Jump_Land", false)
			_land_timer = 0.25
		else:
			model.play_locomotion()
	_was_air_vis = air

var _was_air_vis := false

# ================================================================= sitting
func _sit_down() -> void:
	# wardrobe (Producer r96): a skirt-type outfit never uses the knees-apart floor sit. It sits side-saddle (legs
	# folded to one side, the skirt drapes over them); until that clip exists, skirt outfits sit on benches only.
	if _wears_drape() and not (Wardrobe.skirt_side_sit_enabled() and CharacterModel.has_animation(SIDE_SIT[1])): return
	_seat_clips = false
	_sitting = true
	_start_sit_anim()
	if _net_active(): _rpc_sit.rpc(true)

## v13 interiors hook: sit on a stool / chair / bench at a world spot, facing `look_at_pos` (bench-sit clips instead of the
## floor sit). Moving or pressing the sit key stands you up like the floor sit. Returns false when busy.
var _seat_clips := false
var seat_lean := 0.0     # v13 interiors hook: forward lean (radians) while seated, set by table-game reactions

func sit_on_seat(at: Vector3, look_at_pos: Vector3) -> bool:
	if _sitting or _busy: return false
	global_position = at
	velocity = Vector3.ZERO
	face_now(look_at_pos)   # P51: seated facing is exact at once (a lerped turn sat you down diagonally, off the seat)
	_seat_clips = true
	_sitting = true
	_start_sit_anim()
	if _net_active(): _rpc_seat.rpc(at, look_at_pos)
	return true

## Face a point instantly (no turn lerp): seats and beds (P51/P52).
func face_now(world_pos: Vector3) -> void:
	face_towards(world_pos)
	_yaw = _target_yaw
	rotation.y = _yaw

func is_sitting() -> bool:
	return _sitting

@rpc("authority", "call_remote", "reliable")
func _rpc_seat(at: Vector3, look_at_pos: Vector3) -> void:
	global_position = at
	face_now(look_at_pos)
	_seat_clips = true
	_sitting = true
	_start_sit_anim()

const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")
## side-saddle floor sit for skirt outfits: [down, idle, up] (Animation Polish Lead, hv library)
const SIDE_SIT := ["hv/sit_side_down", "hv/sit_side_idle", "hv/sit_side_up"]

func _wears_drape() -> bool:
	if model == null: return false
	var ap: Dictionary = model.get_appearance()
	return Wardrobe.drapes(ap, String(ap.get("body", "slim")))

func _sit_clip(floor_clip: String, seat_clip: String, seat_fallback: String) -> String:
	if not _seat_clips and _wears_drape() and Wardrobe.skirt_side_sit_enabled():
		var i := ["Sit_Floor_Down", "Sit_Floor_Idle", "Sit_Floor_StandUp"].find(floor_clip)
		if i >= 0 and CharacterModel.has_animation(SIDE_SIT[i]): return SIDE_SIT[i]
	if not _seat_clips or model == null: return floor_clip
	if model.anim_tree and model.anim_tree.has_animation(seat_clip): return seat_clip
	return seat_fallback if CharacterModel.has_animation(seat_fallback) else floor_clip

func _stand_up() -> void:
	_sitting = false
	if model: model.play(_sit_clip("Sit_Floor_StandUp", "hv/sit_bench_up", "Sit_Chair_StandUp"), false)
	_seat_clips = false
	_land_timer = 0.55
	_getup_lock = 0.55        # stand up first, then move (no sliding out of the sitting pose)
	if _net_active() and is_local(): _rpc_sit.rpc(false)

func _start_sit_anim() -> void:
	if model == null: return
	var down := _sit_clip("Sit_Floor_Down", "hv/sit_bench_down", "Sit_Chair_Down")
	model.play(down, false)
	var tok := _action_token
	get_tree().create_timer(maxf(0.3, CharacterModel.anim_length(down)) * 0.9).timeout.connect(func():
		if _sitting and _action_token == tok and model: model.play(_sit_clip("Sit_Floor_Idle", "hv/sit_bench_idle", "Sit_Chair_Idle"), true))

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
		if (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			# First click back into the world just recaptures the mouse. If a panel id was left behind as "open" while
			# nothing is on screen (P31), the camera drops it and captures anyway.
			if camera and (camera.try_capture() or camera.recover_capture()):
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
	# SPEC v21: a left click with an axe, pickaxe or net in hand always swings it (the swing itself decides hit or
	# whiff); E keeps talking, doors, stations and forage
	if from_click and String(ItemDB.get_item(Inventory.selected_id()).get("tool", "")) in SWING_TOOLS:
		Events.use_item.emit(Inventory.selected_id(), self)
		return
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
	var font_path := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
	if ResourceLoader.exists(font_path): _name_tag.font = load(font_path)
	add_child(_name_tag)

func set_display_name(n: String) -> void:
	display_name = n
	if _name_tag: _name_tag.text = n

## The owning client moves itself to its saved position (if valid), otherwise stays at the host's spawn.
func _restore_position() -> void:
	var p := GameState.last_position
	if p != Vector3.ZERO and Layout.in_home_space(p.x, p.z):
		# logged out inside a home plot (SPEC v12): every session starts in the valley, in front of the Home Gate
		p = Vector3.ZERO
		if _world and _world.has_method("markers") and _world.markers().has("home_gate_arrive"):
			p = _world.get_marker("home_gate_arrive")
	if p != Vector3.ZERO and _is_land(p):
		p.y = _ground_height(p, p.y) + 0.05
		global_position = p
	else:
		global_position = _safe_spawn_near(global_position)
	net_pos = global_position
	_sync_visual()
	if camera: camera.snap()

## Offset of a point from the centre of the home-plot instance it lies in (SPEC v12).
func _home_offset(p: Vector3) -> Vector3:
	var c := Layout.plot_center(Layout.home_cell_at(p))
	return Vector3(p.x - c.x, 0.0, p.z - c.z)

func _is_land(p: Vector3) -> bool:
	if Layout.in_home_space(p.x, p.z):
		return Layout.home_cell_at(p) >= 0 and _home_offset(p).length() < Layout.HOME_WALK_RADIUS - 1.0
	if absf(p.x) > Layout.WORLD_HALF - 8 or absf(p.z) > Layout.WORLD_HALF - 8: return false
	if _world and _world.has_method("is_water") and _world.is_water(p.x, p.z): return false
	return true

func _safe_spawn() -> Vector3:
	return _safe_spawn_near(Layout.SPAWN)

func _safe_spawn_near(p: Vector3) -> Vector3:
	p.y = _ground_height(p, 0.0) + 0.05
	return p
