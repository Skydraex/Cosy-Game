class_name NpcVillager
extends Node3D
## One villager: CharacterModel body, path following with eased turns and speed-matched gait,
## activities (work / sit / eat / fish / idle / chat / stroll / sleep / cheer), speech bubble,
## name tag, quest marker, interactable ("Talk to Mara").
##
## Host simulates (NpcManager drives it); clients only interpolate the replicated net_* fields.
## Facing convention: yaw 0 = looking along +Z (CharacterModel's forward).

const WALK_SPEED := 1.85
const STROLL_SPEED := 1.25
const RUN_SPEED := 4.4
const WALK_REF := 2.2              # speed at which Walking_A's feet don't slide (Player team's tuning)
const RUN_REF := 5.2
const ACCEL := 3.2
const DECEL := 4.5
const TURN_RATE := 6.5
const LOOKAHEAD := 1.5
const ARRIVE_DIST := 0.3
const TALK_RADIUS := 2.8
const NAME_TAG_DIST := 9.0
const LOD_NEAR := 40.0
const LOD_FAR := 75.0
const LOD_CULL := 130.0
const HAMMER := "res://assets/custom/tools/hammer.glb"
const CAN := "res://assets/custom/tools/watering_can.glb"
const ROD := "res://assets/custom/tools/fishing_rod.glb"
## Narrative's richer activity verbs -> [preferred clip (Animation team "hv/"), KayKit fallback, held model]
const VERB_ANIMS := {
	"forge": ["hv/hammer_tap", "1H_Melee_Attack_Chop", HAMMER], "tinker": ["hv/hammer_tap", "1H_Melee_Attack_Chop", HAMMER],
	"fix_fence": ["hv/hammer_tap", "1H_Melee_Attack_Chop", HAMMER], "fix_swing": ["hv/hammer_tap", "1H_Melee_Attack_Chop", HAMMER],
	"build_own_house": ["hv/hammer_tap", "1H_Melee_Attack_Chop", HAMMER],
	"bake": ["hv/cook_stir", "Interact", ""], "cook": ["hv/cook_stir", "Interact", ""], "stoke": ["hv/cook_stir", "Interact", ""],
	"bank_fire": ["hv/cook_stir", "Interact", ""], "build_fire": ["hv/cook_stir", "Interact", ""],
	"sell": ["hv/craft_bench", "Interact", ""], "serve": ["hv/craft_bench", "Interact", ""], "set_up": ["hv/craft_bench", "Interact", ""],
	"close_up": ["hv/craft_bench", "Interact", ""], "haggle": ["hv/talk_4", "Interact", ""],
	"sew": ["hv/craft_bench", "Interact", ""], "sketch": ["hv/craft_bench", "Interact", ""], "sketch_plans": ["hv/craft_bench", "Interact", ""],
	"write_letters": ["hv/craft_bench", "Interact", ""], "write_songs": ["hv/craft_bench", "Interact", ""],
	"take_notes": ["hv/craft_bench", "Interact", ""], "catalogue": ["hv/craft_bench", "Interact", ""],
	"press_flowers": ["hv/craft_bench", "Interact", ""], "saw": ["hv/craft_bench", "Interact", ""], "plane": ["hv/craft_bench", "Interact", ""],
	"sand": ["hv/craft_bench", "Interact", ""], "repot": ["hv/craft_bench", "Interact", ""],
	"read": ["hv/emote_think", "Idle", ""], "read_notices": ["hv/emote_think", "Idle", ""], "check_compass": ["hv/emote_think", "Idle", ""],
	"trade_maps": ["hv/talk_2", "Interact", ""], "stargaze": ["hv/emote_think", "Idle", ""], "watch": ["hv/emote_think", "Idle", ""],
	"watch_lake": ["hv/emote_think", "Idle", ""], "watch_bees": ["hv/emote_think", "Idle", ""], "count_boats": ["hv/emote_think", "Idle", ""],
	"survey_ore": ["hv/emote_think", "Idle", ""], "survey_ruin": ["hv/emote_think", "Idle", ""],
	"survey_pavilion_site": ["hv/emote_think", "Idle", ""], "inspect_bridge": ["hv/emote_think", "Idle", ""],
	"check_roofs": ["hv/emote_think", "Idle", ""], "worried": ["hv/emote_think", "Idle", ""],
	"garden": ["hv/harvest_pull", "PickUp", ""], "forage": ["hv/harvest_pull", "PickUp", ""], "collect_colours": ["hv/harvest_pull", "PickUp", ""],
	"cover_plants": ["hv/harvest_pull", "PickUp", ""], "water": ["hv/water_pour", "Use_Item", CAN],
	"sweep": ["Use_Item", "Use_Item", ""],
	"play": ["hv/emote_dance", "Cheer", ""], "play_games": ["hv/emote_dance", "Cheer", ""], "kite": ["Cheer", "Cheer", ""],
	"kite_test": ["Cheer", "Cheer", ""], "puddle_jump": ["hv/emote_dance", "Cheer", ""], "dance_in_rain": ["hv/emote_dance", "Cheer", ""],
	"catch_frogs": ["PickUp", "PickUp", ""], "skip_stones": ["Throw", "Throw", ""], "feed_ducks": ["Throw", "Throw", ""],
	"drink": ["hv/drink", "Use_Item", ""], "tea": ["hv/drink", "Use_Item", ""],
	"sing": ["hv/talk_2", "Interact", ""], "tell_tales": ["hv/talk_2", "Interact", ""], "lessons": ["hv/talk_1", "Interact", ""],
	"gossip": ["hv/talk_4", "Interact", ""], "gossip_round": ["hv/talk_4", "Interact", ""], "trade_stories": ["hv/talk_2", "Interact", ""],
}
const TALK_CLIPS := ["hv/talk_1", "hv/talk_2", "hv/talk_3", "hv/talk_4"]

## Preferred clip if THIS model's AnimationTree has it (CharacterModel registers only the library that matches
## the body's rig — KayKit or humanoid v2 — so a clip whose tracks don't fit the skeleton is never played).
func A(pref: String, fallback: String) -> String:
	return pref if NpcVillager.model_has(model, pref) else fallback

func anim_or(pref: String, fallback: String) -> String:
	return A(pref, fallback)

static func model_has(m: CharacterModel, anim: String) -> bool:
	if anim == "" or m == null or m.anim_tree == null: return false
	if "/" in anim:
		return m.anim_tree.has_animation(anim)
	return CharacterModel.has_animation(anim)

var id := ""
var npc_id := ""                      # same as id (Quests team looks nodes up by this property)
var _scale := 1.0
var _voice_left := 0.0
var _voice_t := 0.0
var data: Dictionary = {}
var index := 0
var manager: Node                     # NpcManager

var body: Node3D                      # yaw pivot
var model: CharacterModel
var bubble: NpcBubble
var _tag: Label3D
var _tag_title: Label3D
var _marker: Label3D
var _marker_kind := ""
var _umbrella: Node3D
var _collider: AnimatableBody3D
var _height := 2.0

# ---- replicated (host writes, MultiplayerSynchronizer carries to clients)
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_speed := 0.0
var net_anim := "loco"                # "loco" | "Anim" (looped) | "!Anim" (once, holds last frame)
var net_hidden := false
var net_held := ""
var net_umbrella := false
var net_gesture := ""                 # "Anim#n": upper-body overlay, n bumps each time

# ---- host simulation
var entry: Dictionary = {}            # the schedule entry being followed (or an override)
var place = ""                        # marker name / Vector3 of the entry
var dest := Vector3.ZERO
var dest_yaw := NAN
var state := "idle"                   # travel | settle | act | hidden | standup
var holders: Dictionary = {}          # peer_id -> Vector3 (players talking to us)
var in_convo := false
var convo_face := NAN
var _path := PackedVector3Array()
var _path_i := 0
var _prev_pt := Vector3.ZERO
var _speed := 0.0
var _max_speed := WALK_SPEED
var _yaw := 0.0
var _act_t := 0.0
var _act_phase := 0
var _gesture_n := 0
var _stroll: Array = []
var _stroll_i := 0
var _stroll_centre := Vector3.ZERO
var _pending: Array = []              # [entry, place, dest, yaw, hurry] queued behind a stand-up
var _sitting := false

# ---- presentation (all peers)
var _applied_anim := ""
var _applied_gesture := ""
var _applied_hidden := false
var _shown := true
var _lod_stride := 1
var _lod_frame := 0
var _anim_accum := 0.0
var _vis_speed := 0.0

func setup(p_id: String, p_data: Dictionary, p_index: int, p_manager: Node) -> void:
	id = p_id
	npc_id = p_id
	data = p_data
	index = p_index
	manager = p_manager
	name = p_id
	_lod_frame = p_index

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	model = CharacterModel.new()
	model.allow_child = true      # facecustom (SPEC v15): child villagers keep the child build; players never get it
	model.name = "Model"
	body.add_child(model)
	model.set_appearance(data.get("appearance", {}))
	if String(data.get("age_group", "")) == "child" and String(model.get_appearance().get("body", "")) != "child":
		_scale = 0.72      # wardrobe: only for bodies without a child build (the v2 child body is already child-sized)
		model.scale = Vector3.ONE * _scale
	model.anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.play_locomotion()
	model.set_locomotion(0.0, 1.0)
	# Audio (P39): soft, spatialised steps on the real foot plants, only near the camera
	FootstepTracker.attach(self, model, false, func() -> float: return _vis_speed if (net_anim == "loco" or net_anim == "") and not net_hidden else 0.0)
	_build_collider()
	bubble = NpcBubble.new()
	bubble.name = "Bubble"
	add_child(bubble)
	_build_tag()
	_build_marker()
	_place_overhead()

# =================================================================== host API (NpcManager)
## Walk to a new activity. `hurry` = run (late for something far away).
func go(p_entry: Dictionary, p_place, p_dest: Vector3, p_yaw: float, hurry := false) -> void:
	if _sitting and state != "standup":
		_pending = [p_entry, p_place, p_dest, p_yaw, hurry]
		_stand_up()
		return
	entry = p_entry
	place = p_place
	dest = p_dest
	dest_yaw = p_yaw
	_stroll = []
	_stroll_centre = p_dest
	_set_held("")
	net_umbrella = manager.raining() and _has_umbrella() and not _is_indoor_entry()
	if net_hidden:
		_unhide()
	_path = manager.places.route(global_position, dest)
	_path_i = 0
	_prev_pt = global_position
	_max_speed = RUN_SPEED if hurry else (STROLL_SPEED if entry.get("do", "") == "stroll" else WALK_SPEED)
	_max_speed *= float(data.get("walk_speed", 1.0))
	state = "travel"
	net_anim = "loco"

## Appear directly at an activity (world load, time skip).
func place_at(p_entry: Dictionary, p_place, p_dest: Vector3, p_yaw: float) -> void:
	entry = p_entry
	place = p_place
	dest = p_dest
	dest_yaw = p_yaw
	_stroll = []
	_stroll_centre = p_dest
	_pending = []
	_sitting = false
	_speed = 0.0
	# P54: never trust a stored y (markers from before the map stretch / terrain smoothing): stand on what is really there
	global_position = Vector3(p_dest.x, manager.places.support_y(p_dest), p_dest.z) if manager and manager.places else p_dest
	if not is_nan(p_yaw): _yaw = p_yaw
	body.rotation.y = _yaw
	net_hidden = false
	_applied_hidden = false
	_set_visible_body(true)
	_begin_activity()

func is_settled() -> bool:
	return state == "act" and not net_hidden

func is_available_for_chat() -> bool:
	return is_settled() and not in_convo and holders.is_empty()

func activity() -> String:
	return String(entry.get("do", "idle"))

## Upper-body gesture (talk, wave, laugh) on every peer.
func gesture(anim: String) -> void:
	_gesture_n += 1
	net_gesture = "%s#%d" % [anim, _gesture_n]

func head_point() -> Vector3:
	return global_position + Vector3(0, _height - 0.3, 0)

func face_yaw(y: float) -> void:
	convo_face = y

# =================================================================== frame
func _process(delta: float) -> void:
	if Net.is_host():
		_host_tick(delta)
		net_pos = global_position
		net_yaw = _yaw
		net_speed = _speed
	else:
		_client_tick(delta)
	_present(delta)

func _host_tick(delta: float) -> void:
	if not holders.is_empty() and state != "hidden":
		# someone is talking to us: stop and turn towards them
		_speed = move_toward(_speed, 0.0, DECEL * delta * 2.0)
		var p: Vector3 = holders.values()[0]
		_turn_towards(atan2(p.x - global_position.x, p.z - global_position.z), delta, 0.8)
		if state == "travel" and net_anim != "loco": net_anim = "loco"
		if _speed > 0.01: global_position += _fwd() * _speed * delta
		return
	if state == "hidden":
		# Indoors / asleep: answer the door while a player is knocking (talking to us), go back in afterwards.
		var answering := not holders.is_empty()
		if answering == net_hidden:
			net_hidden = not answering
			net_anim = "loco"
		if answering:
			var hp: Vector3 = holders.values()[0]
			_turn_towards(atan2(hp.x - global_position.x, hp.z - global_position.z), delta, 0.8)
		return
	match state:
		"travel": _follow(delta)
		"settle": _settle(delta)
		"standup":
			_act_t -= delta
			if _act_t <= 0.0:
				_sitting = false
				state = "idle"
				if not _pending.is_empty():
					var q := _pending
					_pending = []
					go(q[0], q[1], q[2], q[3], q[4])
		"act": _activity(delta)
		_: pass

func _follow(delta: float) -> void:
	if _path.is_empty():
		state = "settle"
		return
	var pos := global_position
	# pure pursuit: aim at the first path point further than LOOKAHEAD
	while _path_i < _path.size() - 1 and _flat(_path[_path_i] - pos).length() < LOOKAHEAD:
		_prev_pt = _path[_path_i]
		_path_i += 1
	var target := _path[_path_i]
	var to := _flat(target - pos)
	var final_d := _flat(_path[_path.size() - 1] - pos).length()
	var at_last := _path_i == _path.size() - 1
	if at_last and final_d < ARRIVE_DIST + _speed * 0.05:
		_speed = 0.0
		state = "settle"
		return
	var want := atan2(to.x, to.z)
	var diff := absf(wrapf(want - _yaw, -PI, PI))
	_turn_towards(want, delta, 1.0)
	# slow into sharp turns and the final stop; ease out of starts
	var target_speed := _max_speed * clampf(cos(diff) * 1.25, 0.15, 1.0)
	if at_last: target_speed = minf(target_speed, 0.35 + final_d * 1.1)
	var rate := ACCEL if target_speed > _speed else DECEL
	_speed = move_toward(_speed, target_speed, rate * delta)
	# move along our facing (turns become arcs, feet never slide sideways)
	var step := _fwd() * _speed * delta
	if at_last and step.length() > final_d: step = step.normalized() * final_d
	pos += step
	pos.y = _ground_y(pos)
	global_position = pos

func _settle(delta: float) -> void:
	_speed = move_toward(_speed, 0.0, DECEL * delta)
	# glide the last few centimetres onto the spot
	var pos := global_position.lerp(dest, 1.0 - exp(-8.0 * delta))
	pos.y = _ground_y(pos) if not _is_elevated(dest) else manager.places.support_y(dest)
	global_position = pos
	var aligned := true
	if not is_nan(dest_yaw):
		_turn_towards(dest_yaw, delta, 1.0)
		aligned = absf(wrapf(dest_yaw - _yaw, -PI, PI)) < 0.12
	if aligned and _flat(dest - global_position).length() < 0.06:
		_begin_activity()

func _begin_activity() -> void:
	state = "act"
	_act_t = 0.0
	_act_phase = 0
	_speed = 0.0
	var d := activity()
	if d == "sleep" or d == "inside" or manager.places.is_indoor_place(place):
		_hide()
		return
	net_umbrella = manager.raining() and _has_umbrella()
	var bub := String(entry.get("bubble", ""))
	if bub != "" and manager.has_method("say"):
		manager.say(id, bub)
	match d:
		"sit", "eat":
			# P61: sit only on a real seat. No seat under the hips here (bench moved / never placed): sit on the ground
			# with the ground clip if the rig has it, else just stand. Never sit on air.
			if not has_seat_at(global_position, _yaw):
				_sitting = false
				_ground_sit = NpcVillager.model_has(model, "hv/sit_ground_idle") and _ground_flat(global_position)
				net_anim = "hv/sit_ground_idle" if _ground_sit else _idle_anim()
				_act_t = randf_range(8.0, 14.0)
				if d == "eat": _set_held(String(entry.get("held", "")))
				return
			_sitting = true
			var down := A("hv/sit_bench_down", "Sit_Chair_Down")
			net_anim = "!" + down
			_act_t = CharacterModel.anim_length(down)
			if d == "eat":
				_set_held(String(entry.get("held", "")))
		"work", "sweep":
			_set_held(_work_held())
			net_anim = _work_anim()
			_act_t = randf_range(6.0, 11.0)
		"fish":
			_set_held(ROD)
			var cast := A("hv/fish_cast", "1H_Ranged_Shoot")
			net_anim = "!" + cast
			_act_t = CharacterModel.anim_length(cast)
		"cheer":
			net_anim = "Cheer"
			_act_t = randf_range(3.0, 6.0)
		"stroll":
			_build_stroll()
			net_anim = "Idle"
			_act_t = randf_range(2.0, 4.0)
		_:
			net_anim = _idle_anim()
			_act_t = randf_range(5.0, 12.0)

var _ground_sit := false

## P61: a seat surface (bench, stool, ledge) 0.3-0.7 m above the ground under the hips of someone standing at `feet`
## facing `yaw` (the hips land a little behind the feet when sitting down).
func has_seat_at(feet: Vector3, yaw: float) -> bool:
	var back := -Vector3(sin(yaw), 0, cos(yaw))
	for off in [0.25, 0.1, 0.4]:
		var h: Vector3 = feet + back * float(off)
		var g: float = manager.places.ground_y(h.x, h.z, feet.y)
		var top: float = manager.places.surface_above_ground(Vector3(h.x, g + 0.75, h.z))
		if top > -INF and top - g >= 0.3 and top - g <= 0.75: return true
	return false

func _ground_flat(p: Vector3) -> bool:
	var g: float = manager.places.ground_y(p.x, p.z, p.y)
	for o in [Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
		if absf(manager.places.ground_y(p.x + o.x, p.z + o.z, p.y) - g) > 0.12: return false
	return true

func _idle_anim() -> String:
	var v := String(entry.get("activity", ""))
	if VERB_ANIMS.has(v): return A(VERB_ANIMS[v][0], VERB_ANIMS[v][1])
	return "Idle"

## Conversation body language on the host: "talk" (speaking), "listen", "" (done).
func convo_role(role: String) -> void:
	if state != "act" or _sitting or net_hidden: return
	var d := activity()
	if d in ["work", "fish", "sweep"]: return          # keep working; the manager adds an upper-body gesture
	match role:
		"talk":
			var avail: Array = []
			for c in TALK_CLIPS:
				if NpcVillager.model_has(model, c): avail.append(c)
			net_anim = avail[randi() % avail.size()] if not avail.is_empty() else "Idle"
		"listen":
			net_anim = A("hv/listen", "Idle")
		_:
			net_anim = "Cheer" if d == "cheer" else _idle_anim()

func talks_with_body() -> bool:
	return state == "act" and not _sitting and not (activity() in ["work", "fish", "sweep"])

func _activity(delta: float) -> void:
	var d := activity()
	_act_t -= delta
	if not is_nan(convo_face) and in_convo:
		_turn_towards(convo_face, delta, 0.7)
	elif not is_nan(dest_yaw) and not _sitting:
		_turn_towards(dest_yaw, delta, 0.5)
	match d:
		"sit", "eat":
			if not _sitting:
				if _act_t <= 0.0:
					_act_t = randf_range(8.0, 14.0)
					if d == "eat" and not in_convo: gesture(A("hv/eat", "Use_Item"))
				return
			if _act_phase == 0 and _act_t <= 0.0:
				_act_phase = 1
				net_anim = A("hv/sit_bench_idle", "Sit_Chair_Idle")
				_act_t = randf_range(6.0, 12.0)
			elif _act_phase == 1 and _act_t <= 0.0:
				_act_t = randf_range(7.0, 14.0)
				if d == "eat" and not in_convo: gesture(A("hv/eat", "Use_Item"))
		"work", "sweep":
			if _act_t <= 0.0:
				# alternate busy stretches with a breather (stretch, look around)
				if net_anim == "Idle" or in_convo:
					net_anim = _work_anim()
					_act_t = randf_range(7.0, 12.0)
				else:
					net_anim = "Idle"
					_act_t = randf_range(2.0, 3.5)
					if randf() < 0.35: gesture("Cheer" if randf() < 0.3 else "Interact")
		"fish":
			if _act_t <= 0.0:
				match _act_phase:
					0:
						_act_phase = 1
						net_anim = A("hv/fish_wait", "1H_Ranged_Aiming")
						_act_t = randf_range(12.0, 26.0)
					1:
						_act_phase = 2
						var reel := A("hv/fish_catch", "1H_Ranged_Reload")
						net_anim = "!" + reel
						_act_t = CharacterModel.anim_length(reel)
					2:
						if randf() < 0.45:
							_act_phase = 3
							var show := A("hv/fish_show", "Cheer")
							net_anim = "!" + show
							_act_t = CharacterModel.anim_length(show)
						else:
							_act_phase = 0
							var c1 := A("hv/fish_cast", "1H_Ranged_Shoot")
							net_anim = "!" + c1
							_act_t = CharacterModel.anim_length(c1)
					_:
						_act_phase = 0
						var c2 := A("hv/fish_cast", "1H_Ranged_Shoot")
						net_anim = "!" + c2
						_act_t = CharacterModel.anim_length(c2)
		"stroll":
			if _act_t <= 0.0 and not in_convo and not _stroll.is_empty():
				_stroll_i = (_stroll_i + 1) % _stroll.size()
				dest = _stroll[_stroll_i]
				dest_yaw = NAN
				_path = manager.places.route(global_position, dest)
				_path_i = 0
				_prev_pt = global_position
				_max_speed = STROLL_SPEED * float(data.get("walk_speed", 1.0))
				state = "travel"
				net_anim = "loco"
		"cheer":
			if _act_t <= 0.0:
				net_anim = "Idle" if net_anim == "Cheer" else "Cheer"
				_act_t = randf_range(2.0, 5.0)
		_:
			if _act_t <= 0.0 and not in_convo:
				# idle life: glance around now and then
				_act_t = randf_range(6.0, 14.0)
				if is_nan(dest_yaw) or randf() < 0.5:
					dest_yaw = _yaw + randf_range(-0.9, 0.9)
				if randf() < 0.2: gesture("Interact")

func _build_stroll() -> void:
	if not _stroll.is_empty(): return
	var c := _stroll_centre
	for i in 4:
		var a := TAU * (float(i) / 4.0) + index
		var r := 3.0 + float((index + i) % 3)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _ground_y(p)
		if manager.world and manager.world.has_method("is_water") and manager.world.is_water(p.x, p.z):
			continue
		_stroll.append(p)
	if _stroll.is_empty(): _stroll.append(c)

func _stand_up() -> void:
	state = "standup"
	var up := A("hv/sit_bench_up", "Sit_Chair_StandUp")
	net_anim = "!" + up
	_act_t = CharacterModel.anim_length(up) * 0.85
	_set_held("")

func _hide() -> void:
	state = "hidden"
	net_hidden = true
	_set_held("")
	net_umbrella = false

func _unhide() -> void:
	net_hidden = false
	state = "idle"

func _work_anim() -> String:
	# P58: no station at this spot (tavern porch, benches...): never mime hammering/kneading on thin air
	if manager and manager.places and manager.places.station_free.has(str(place)):
		return A("hv/emote_think", "Idle")
	var a := String(entry.get("anim", ""))
	if a != "" and NpcVillager.model_has(model, a): return a
	var v := String(entry.get("activity", ""))
	if VERB_ANIMS.has(v): return A(VERB_ANIMS[v][0], VERB_ANIMS[v][1])
	return "Interact"

func _work_held() -> String:
	if manager and manager.places and manager.places.station_free.has(str(place)): return ""
	var h := String(entry.get("held", ""))
	if h != "": return h
	var v := String(entry.get("activity", ""))
	if VERB_ANIMS.has(v): return String(VERB_ANIMS[v][2])
	return ""

func _set_held(path: String) -> void:
	net_held = path

func _has_umbrella() -> bool:
	return String(data.get("umbrella", data.get("portrait_color", ""))) != ""

func _is_indoor_entry() -> bool:
	var d := activity()
	return d == "sleep" or d == "inside" or manager.places.is_indoor_place(place)

func _turn_towards(want: float, delta: float, rate_mul: float) -> void:
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-TURN_RATE * rate_mul * delta))

func _fwd() -> Vector3:
	return Vector3(sin(_yaw), 0, cos(_yaw))

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

## P54/P61: elevated only when a real surface holds it up (deck, bridge, steps, seat); a stale marker / nav y never lifts us.
func _is_elevated(p: Vector3) -> bool:
	if p.y <= manager.places.ground_y(p.x, p.z, p.y) + 0.25: return false
	return manager.places.support_y(p) > manager.places.ground_y(p.x, p.z, p.y) + 0.1

## Ground height, following raised walkways (pier deck, bridge) between path points.
func _ground_y(p: Vector3) -> float:
	var g: float = manager.places.ground_y(p.x, p.z, p.y)
	if state == "travel" and not _path.is_empty():
		var a := _prev_pt
		var b := _path[_path_i]
		if _is_elevated(b) or _is_elevated(a):
			var ab := _flat(b - a)
			var t := clampf(_flat(p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			# P54: follow the walkway only where something solid is under us; otherwise the terrain
			var walk: float = manager.places.surface_above_ground(Vector3(p.x, lerpf(a.y, b.y, t), p.z))
			if walk > -INF: g = maxf(g, walk)
	elif state != "travel" and _is_elevated(dest) and _flat(dest - p).length() < 1.5:
		g = maxf(g, manager.places.support_y(dest))
	return g

# =================================================================== clients
func _client_tick(delta: float) -> void:
	var k := 1.0 - exp(-7.0 * delta)
	if global_position.distance_to(net_pos) > 12.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, k)
	_yaw = lerp_angle(_yaw, net_yaw, k)
	_speed = lerpf(_speed, net_speed, k)

# =================================================================== presentation (every peer)
func _present(delta: float) -> void:
	body.rotation.y = _yaw
	# visibility (sleeping indoors) with a little poof
	if net_hidden != _applied_hidden:
		_applied_hidden = net_hidden
		_set_visible_body(not net_hidden)
	# animations
	if net_anim != _applied_anim:
		_applied_anim = net_anim
		var clip := net_anim.trim_prefix("!")
		if net_anim == "loco" or not NpcVillager.model_has(model, clip):
			model.play_locomotion()
		elif net_anim.begins_with("!"):
			model.play(clip, false)
		else:
			model.play(clip, true)
	if net_gesture != _applied_gesture:
		_applied_gesture = net_gesture
		if net_gesture != "" and NpcVillager.model_has(model, net_gesture.get_slice("#", 0)):
			model.play_upper(net_gesture.get_slice("#", 0), false)
			_gesture_left = CharacterModel.anim_length(net_gesture.get_slice("#", 0))
	if _gesture_left > 0.0:
		_gesture_left -= delta
		if _gesture_left <= 0.0: model.stop_upper()
	if model.get_held() != net_held:
		model.set_held(net_held)
	if (_umbrella != null and _umbrella.visible) != net_umbrella:
		_show_umbrella(net_umbrella)
	# locomotion blend from actual speed (0 idle, 1 walk, 2 run) with gait speed matched to ground speed
	_vis_speed = lerpf(_vis_speed, _speed, 1.0 - exp(-12.0 * delta))
	var s := _vis_speed / _scale            # a child's shorter legs cycle faster for the same ground speed
	model.set_move_speed(s)
	var blend := 0.0
	var scale_t := 1.0
	if s > 0.03:
		if s <= WALK_REF:
			blend = clampf(s / 0.9, 0.0, 1.0)          # reach the full walk cycle quickly...
			scale_t = clampf(s / WALK_REF, 0.45, 1.0)  # ...and slow its playback to match the ground
		else:
			blend = 1.0 + clampf((s - WALK_REF) / (RUN_REF - WALK_REF), 0.0, 1.0)
			scale_t = lerpf(1.0, s / RUN_REF, clampf((s - WALK_REF) / (RUN_REF - WALK_REF), 0.0, 1.0)) if s < RUN_REF else s / RUN_REF
	model.set_locomotion(blend, scale_t)
	_update_lod(delta)
	_update_overhead(delta)
	_update_voice(delta)
	if _collider:
		_collider.global_position = global_position + Vector3(0, 0.9, 0)

var _gesture_left := 0.0

## Little "talk" blips while a speech bubble is fresh (Audio team's villager voice), pitched per villager.
func speak_voice(text: String) -> void:
	_voice_left = clampf(text.length() * 0.035, 0.4, 1.6)
	_voice_t = 0.0

func _update_voice(delta: float) -> void:
	if _voice_left <= 0.0: return
	_voice_left -= delta
	_voice_t -= delta
	if _voice_t <= 0.0:
		_voice_t = randf_range(0.075, 0.11)
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) < 22.0:
			Audio.play("talk", global_position + Vector3(0, _height, 0), -4.0, float(data.get("voice_pitch", 1.0)) * randf_range(0.95, 1.05))

func _update_lod(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := 0.0
	if cam: d = cam.global_position.distance_to(global_position)
	var cull := d > LOD_CULL or net_hidden
	if model.visible == cull and not net_hidden:
		model.visible = not cull
	_lod_stride = 1 if d < LOD_NEAR else (2 if d < LOD_FAR else 4)
	_anim_accum += delta
	_lod_frame += 1
	if model.visible and _lod_frame % _lod_stride == 0:
		model.anim_tree.advance(_anim_accum)
		_anim_accum = 0.0
	elif not model.visible:
		_anim_accum = 0.0

func _set_visible_body(on: bool) -> void:
	if _collider:
		_collider.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		(_collider.get_child(0) as CollisionShape3D).disabled = not on
	var tw := create_tween()
	if on:
		body.visible = true
		body.scale = Vector3(0.7, 0.7, 0.7)
		tw.tween_property(body, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		bubble.hide_now()
		tw.tween_property(body, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
		tw.tween_property(body, "scale", Vector3(0.01, 0.01, 0.01), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): body.visible = false)

# =================================================================== overhead: bubble, name tag, quest marker
func _build_tag() -> void:
	_tag = Label3D.new()
	_tag.name = "NameTag"
	_tag.text = String(data.get("name", id))
	_tag.font = UiStyle.font("head")
	_tag.font_size = 40
	_tag.pixel_size = 0.0045
	_tag.modulate = UiStyle.CREAM
	_tag.outline_modulate = UiStyle.WOOD_DARK
	_tag.outline_size = 12
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true          # P61: names stay readable in front of signposts/props (as speech bubbles do)
	_tag.render_priority = 3
	_tag.outline_render_priority = 2
	_tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tag)
	_tag_title = Label3D.new()
	_tag_title.name = "Title"
	_tag_title.text = String(data.get("title", ""))
	_tag_title.font = UiStyle.font("body")
	_tag_title.font_size = 28
	_tag_title.pixel_size = 0.0045
	_tag_title.modulate = Color(UiStyle.CREAM_2, 1.0)
	_tag_title.outline_modulate = UiStyle.WOOD_DARK
	_tag_title.outline_size = 10
	_tag_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag_title.no_depth_test = true
	_tag_title.render_priority = 3
	_tag_title.outline_render_priority = 2
	_tag_title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tag_title)
	_tag.modulate.a = 0.0
	_tag.outline_modulate.a = 0.0
	_tag_title.modulate.a = 0.0
	_tag_title.outline_modulate.a = 0.0

func _build_marker() -> void:
	_marker = Label3D.new()
	_marker.name = "QuestMarker"
	_marker.font = UiStyle.font("bold")
	_marker.font_size = 110
	_marker.pixel_size = 0.005
	_marker.outline_size = 22
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.render_priority = 4
	_marker.outline_render_priority = 3
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)

## kind: "" (none) | "available" | "progress" | "turn_in" | "main"
func set_quest_marker(kind: String) -> void:
	_marker_kind = kind
	match kind:
		"available":
			_marker.text = "!"
			_marker.modulate = UiStyle.GOLD
			_marker.outline_modulate = UiStyle.WOOD_DARK
		"turn_in":
			_marker.text = "?"
			_marker.modulate = UiStyle.GOLD
			_marker.outline_modulate = UiStyle.WOOD_DARK
		"progress":
			_marker.text = "?"
			_marker.modulate = Color("d8d2c8")
			_marker.outline_modulate = Color("6d6359")
		"main":
			_marker.text = "!"
			_marker.modulate = Color("c8a6ff")
			_marker.outline_modulate = Color("4b2f7a")
		_:
			_marker.visible = false
			return
	_marker.visible = true

func _place_overhead() -> void:
	_tag.position = Vector3(0, _height + 0.55, 0)
	_tag_title.position = Vector3(0, _height + 0.33, 0)
	bubble.position = Vector3(0, _height + 0.62, 0)
	_marker.position = Vector3(0, _height + 1.05, 0)

var _bob_t := 0.0
var _height_known := false

func _update_overhead(delta: float) -> void:
	if not _height_known and model.is_inside_tree() and body.visible and body.scale.y > 0.99:
		var h := model.head_position().y - global_position.y
		if h > 0.6 and h < 4.0:
			_height = h + 0.35
			_height_known = true
			_place_overhead()
	# name tag fades in near the local player (hidden while a bubble is up)
	var me := Net.local_player()
	var near := false
	if me and not net_hidden:
		near = me.global_position.distance_to(global_position) < NAME_TAG_DIST
	var a_target := 1.0 if near and not bubble.visible else 0.0
	var a := move_toward(_tag.modulate.a, a_target, delta * 4.0)
	_tag.modulate.a = a
	_tag.outline_modulate.a = a
	_tag_title.modulate.a = a * 0.95
	_tag_title.outline_modulate.a = a * 0.95
	_tag.visible = a > 0.01
	_tag_title.visible = a > 0.01 and _tag_title.text != ""
	if _marker.visible or _marker_kind != "":
		_marker.visible = _marker_kind != ""   # also while indoors: the marker shows where to knock
		_bob_t += delta
		var lift := 0.0 if not bubble.visible else 0.45
		_marker.position.y = _height + 0.95 + lift + sin(_bob_t * 2.6) * 0.09
		var sq := 1.0 + sin(_bob_t * 5.2) * 0.04
		_marker.scale = Vector3(sq, 2.0 - sq, 1.0)

func _build_collider() -> void:
	_collider = AnimatableBody3D.new()
	_collider.name = "Collider"
	_collider.top_level = true
	_collider.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	_collider.add_child(cs)
	add_child(_collider)

func _show_umbrella(on: bool) -> void:
	if on and _umbrella == null:
		_umbrella = _make_umbrella(Color(String(data.get("umbrella", data.get("portrait_color", "#e07a8a")))).lightened(0.15))
		body.add_child(_umbrella)
	if _umbrella:
		_umbrella.visible = on
		if on:
			_umbrella.scale = Vector3(0.3, 0.3, 0.3)
			create_tween().tween_property(_umbrella, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A soft, scalloped umbrella (canopy + ribs + handle) held just over the shoulder.
func _make_umbrella(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Umbrella"
	root.position = Vector3(0.22, 0, 0.05)
	root.rotation_degrees = Vector3(-6, 0, -8)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = col
	cloth.roughness = 0.8
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim := StandardMaterial3D.new()
	trim.albedo_color = col.lightened(0.45)
	trim.roughness = 0.8
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("6b4529")
	var top := _height + 0.35
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.022
	cyl.bottom_radius = 0.022
	cyl.height = top - 1.05
	cyl.radial_segments = 8
	pole.mesh = cyl
	pole.material_override = wood
	pole.position = Vector3(0, 1.05 + cyl.height * 0.5, 0)
	root.add_child(pole)
	var canopy := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.78
	dome.height = 0.78
	dome.is_hemisphere = true
	dome.radial_segments = 16
	dome.rings = 6
	canopy.mesh = dome
	canopy.material_override = cloth
	canopy.scale = Vector3(1.0, 0.62, 1.0)
	canopy.position = Vector3(0, top, 0)
	root.add_child(canopy)
	# scalloped rim: little puffs around the edge
	for i in 8:
		var a := TAU * i / 8.0
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.16
		sm.radial_segments = 8
		sm.rings = 4
		puff.mesh = sm
		puff.material_override = trim if i % 2 == 0 else cloth
		puff.position = Vector3(cos(a) * 0.72, top + 0.02, sin(a) * 0.72)
		root.add_child(puff)
	var knob := MeshInstance3D.new()
	var ks := SphereMesh.new()
	ks.radius = 0.06
	ks.height = 0.12
	knob.mesh = ks
	knob.material_override = trim
	knob.position = Vector3(0, top + 0.5, 0)
	root.add_child(knob)
	var hook := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.04
	tor.outer_radius = 0.075
	hook.mesh = tor
	hook.material_override = wood
	hook.rotation_degrees = Vector3(0, 0, 90)
	hook.position = Vector3(0, 1.02, 0.05)
	root.add_child(hook)
	return root

# =================================================================== interactable contract
func get_interact_text(_player) -> String:
	if manager and manager.has_method("can_talk") and not manager.can_talk(id): return ""
	# v0.1 playtest (QA): a villager who is indoors/asleep stays reachable, so talk_to/deliver quest steps never dead-end.
	if net_hidden:
		# Housemates share a door: the one with a quest marker must win the prompt, so step aside for them.
		if _marker_kind == "" and manager and "villagers" in manager:
			for oid in manager.villagers:
				var o = manager.villagers[oid]
				if o != self and is_instance_valid(o) and o.net_hidden and o._marker_kind != "" \
						and o.global_position.distance_to(global_position) < 3.0:
					return ""
		return "Knock for %s" % String(data.get("name", id))
	if not body.visible: return ""
	# A villager with nothing for you steps back from the prompt when someone right here has a quest for you
	# (playtest: Pip stood beside Orrin and took the [E], so the story could not be handed in).
	if _marker_kind == "" and manager and "villagers" in manager and _player is Node3D:
		var pp: Vector3 = (_player as Node3D).global_position
		for oid in manager.villagers:
			var o = manager.villagers[oid]
			if o != self and is_instance_valid(o) and not o.net_hidden and o._marker_kind in ["available", "main", "turn_in"] \
					and o.global_position.distance_to(pp) < TALK_RADIUS + 0.4:
				return ""
	return "Talk to %s" % String(data.get("name", id))

func interact(player) -> void:
	if manager: manager.open_talk(id, player)

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return TALK_RADIUS
