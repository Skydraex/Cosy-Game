class_name FishingSession
extends Node
const FishingPoolTypes := preload("res://src/fishing/fishing_pool_types.gd")
## One local fishing attempt, start to finish:
##   cast (rod whips, bobber arcs) -> wait (bobbing, 1-3 nibbles) -> BITE (dip, splash, "!")
##   -> hook it (click/E within the window) -> reel minigame -> catch reveal  (or it gets away)
## Move, jump, Esc or right-click while waiting to reel back in. Created and owned by FishingManager.

signal ended(result: String)      # "caught" | "escaped" | "cancelled" | "missed" | "early"

var manager: Node
var player: Node3D
var target := Vector3.ZERO
var pool_id := ""
var water := "lake"
var at_spot := false
var rod_id := "fishing_rod"
var rod_tier := 1
var bait_id := ""
var bait_tier := 0
var auto_hook := false          # tests / accessibility: hook automatically on the bite
var state := "idle"             # cast, wait, bite, reel, landed, done
var reel: FishingReel
var line: FishingLine
var fish: Dictionary = {}
var _hook_pressed := false
var _cancel := false
var _locked := false
var showcase = null             # catch showcase while state == "showcase"
var catch_info: Dictionary = {} # prepared catch; granted by the showcase (or by _finish if it never got to run)
# ---- SPEC v23
var from_aim := false            # the aimed cast already wound up (FishingManager.begin_aim); play only the strike
var pool_type := ""              # FishingPoolTypes id of the pool the bobber landed in
var cast_seq := 0
var validated := false           # the host answered (offline/host: at once)
var valid := true                # host says the landing point is fair
var find: Dictionary = {}        # a find on the line instead of a fish (FishingFinds.roll_find)
var _find_landed := false        # the find's reel succeeded: it is the player's however the showcase ends
const FishingShowcase := preload("res://src/fishing/fishing_showcase.gd")

func rod_model() -> String:
	return FishingModels.rod_model(rod_id)

func _input(e: InputEvent) -> void:
	if state in ["wait", "bite"]:
		var hook := false
		if e is InputEventMouseButton and e.pressed:
			if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT: hook = true
			elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT: _cancel = true
		elif e.is_action_pressed("interact") or e.is_action_pressed("use_tool"):
			hook = true
		elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_ESCAPE:
			_cancel = true
			get_viewport().set_input_as_handled()
		if hook:
			_hook_pressed = true
			get_viewport().set_input_as_handled()

## While reeling, the water shows what the meter shows: fish position, strain, darts, progress.
func _process(_delta: float) -> void:
	if state == "reel" and reel and is_instance_valid(reel) and line and is_instance_valid(line):
		var sim: FishingReelSim = reel.sim
		line.fight_side = (sim.fish_pos() - 0.5) * 2.0
		line.fight_tension = sim.tension()
		line.fight_dart = sim.darting
		line.fight_progress = sim.progress

func _wants_cancel() -> bool:
	if _cancel: return true
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump"]:
		if InputMap.has_action(a) and Input.is_action_pressed(a): return true
	return false

func run() -> void:
	state = "cast"
	if player.has_method("face_towards"): player.face_towards(target)
	line = FishingLine.new()
	line.setup(player)
	manager.add_child(line)
	FishingFx.sound("cast", player.global_position)
	manager.cosmetic("cast", [target.x, target.y, target.z])
	if from_aim and player.get("model") and player.get("model").has_method("set_action_speed"):
		# SPEC v23: the wind-up is already held; snap through the strike, whip the rod, release the line.
		var model = player.get("model")
		model.set_action_speed(1.8)
		await get_tree().create_timer(0.12).timeout
		if _alive() and is_instance_valid(model):
			model.set_action_speed(0.05)
			if model.has_method("whip_held"): model.whip_held(30.0)
			var cam = player.get("camera")
			if cam and cam.has_method("kick"): cam.kick(0.06)
			get_tree().create_timer(0.07).timeout.connect(func() -> void:
				if is_instance_valid(model): model.set_action_speed(1.05))
	elif player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		# Player's swing: wind-up -> whip (rod flick) -> tool_impact at the release frame.
		var released := [false]
		var on_imp := func(_k, _p): released[0] = true
		player.tool_impact.connect(on_imp)
		player.play_tool_swing("fishing_rod", target, rod_model())
		var tw := 0.0
		while not released[0] and tw < 1.6 and _alive():
			await get_tree().process_frame
			tw += get_process_delta_time()
		if is_instance_valid(player) and player.tool_impact.is_connected(on_imp):
			player.tool_impact.disconnect(on_imp)
	else:
		_play(manager.anim("cast"), -1.0)
		await get_tree().create_timer(0.42).timeout
	if not _alive():
		_finish("cancelled")
		return
	await line.cast_to(target, 0.45 + player.global_position.distance_to(target) * 0.03)
	if not _alive():
		_finish("cancelled")
		return
	if validated and not valid:
		Events.toast.emit("The line didn't quite reach the water.", "info")
		await _reel_back("cancelled")
		return
	# ------------------------------------------------------------------ wait for a bite
	state = "wait"
	_hook_pressed = false
	_cancel = false
	_play(manager.anim("wait"), 600.0)
	var in_pool := pool_id != ""
	var wait := randf_range(2.6, 6.5) * FishingSpecies.bite_multiplier(rod_tier, bait_tier, in_pool, at_spot)
	if GameplayBuffs.well_fed(): wait *= 0.85
	wait /= maxf(0.5, manager.weather_mult("fish_bite"))
	if in_pool and manager.pool_is_special(pool_id): wait *= 0.7    # event fish are eager
	if manager.debug_fast: wait = 1.2
	var nibbles: Array = []
	for i in randi_range(1, 3):
		nibbles.append(wait * randf_range(0.25, 0.85))
	var t := 0.0
	while t < wait:
		await get_tree().process_frame
		if not _alive():
			_finish("cancelled")
			return
		t += get_process_delta_time()
		for i in nibbles.size():
			if nibbles[i] > 0.0 and t >= nibbles[i]:
				nibbles[i] = -1.0
				line.nibble()
		if t > 0.35 and _wants_cancel():
			await _reel_back("cancelled")
			return
		if _hook_pressed:
			Events.toast.emit("Too early! Wait for the bobber to dip.", "info")
			await _reel_back("early")
			return
	# ------------------------------------------------------------------ bite!
	state = "bite"
	_hook_pressed = false
	line.bite()
	manager.cosmetic("bite", [])
	FishingFx.sound("bite", null, -3.0)
	FishingFx.popup(player.global_position + Vector3(0, 2.9, 0), "!", Color("ffd36b"), 150, 0.35)
	Events.interact_prompt.emit("[E] Hook it!")
	var window := 1.15 + rod_tier * 0.1
	t = 0.0
	while t < window and not (_hook_pressed or auto_hook):
		await get_tree().process_frame
		if not _alive():
			_finish("cancelled")
			return
		t += get_process_delta_time()
		if _cancel: break
	Events.interact_prompt.emit("")
	if not (_hook_pressed or auto_hook):
		Events.toast.emit("It nibbled the bait and slipped away...", "info")
		await _reel_back("missed")
		return
	# ------------------------------------------------------------------ hooked: roll + reel
	# SPEC v23: pool membership was decided where the bobber LANDED (host-validated), never snapped.
	var wv := 0.0
	while not validated and wv < 2.0 and _alive():
		await get_tree().process_frame
		wv += get_process_delta_time()
	if not _alive():
		_finish("cancelled")
		return
	in_pool = validated and pool_id != "" and manager.can_fish_pool(pool_id)
	if not in_pool:
		pool_id = ""
		pool_type = ""
	find = manager.roll_find(in_pool, pool_id, bait_tier)
	if find.is_empty():
		fish = manager.roll_fish(water, rod_tier, bait_tier, manager.pool_bonus(pool_id) if in_pool else 0, pool_type,
			manager.pool_table(pool_id) if in_pool else {})
	else:
		# a boot doesn't fight back: an easy, heavy, lazy reel
		fish = {"id": String(find.id), "tier": 1, "diff": 0.05, "stars": 1}
	state = "reel"
	line.fight()
	manager.cosmetic("fight", [])
	FishingFx.sound("splash", line.bobber.global_position, -4.0)
	_play(manager.anim("reel"), 600.0)
	if player.has_method("set_input_locked"):
		player.set_input_locked(true)
		_locked = true
	reel = FishingReel.new()
	reel.configure(0.04 if not find.is_empty() else FishingSpecies.reel_difficulty(fish), int(fish.tier), rod_tier, Skills.level("fishing"),
		GameplayBuffs.well_fed(), in_pool, manager.pool_color(pool_id))
	reel.sim.pattern = "lazy" if not find.is_empty() else FishingReelSim.pattern_for(String(fish.id))
	if in_pool and find.is_empty():
		apply_pool_fight(reel.sim, pool_type)
	get_tree().root.add_child(reel)
	line.fight_driven = true
	line.fight_tier = int(fish.tier)
	var success: bool = await reel.finished
	reel = null
	if _locked and is_instance_valid(player):
		player.set_input_locked(false)
		_locked = false
	if not _alive():
		_finish("cancelled")
		return
	if not success:
		Events.toast.emit("It got away...", "info")
		FishingFx.sound("fail")
		await _reel_back("escaped")
		return
	# ------------------------------------------------------------------ landed!
	state = "landed"
	if not find.is_empty():
		_find_landed = true
		await _land_find()
		return
	# The catch is decided here; it is granted when the showcase ends, or by _finish if anything interrupts.
	catch_info = manager.prepare_catch(String(fish.id), bait_id, pool_id, water)
	var from := line.bobber.global_position
	manager.cosmetic("catch", [String(fish.id)])
	_play(manager.anim("land"), -1.0)
	line.reel_in(0.5)
	await manager.leap_fish_to(player, from, String(fish.id))
	if not is_inside_tree() or state == "done":
		return
	if not is_instance_valid(player):
		_finish("caught")
		return
	# DESIGN v14: no card. Turn to the camera, hold the fish up, then it goes into the bag.
	state = "showcase"
	if line and is_instance_valid(line):
		line.queue_free()
		line = null
	manager.cosmetic("show", [String(fish.id), float(catch_info["size"])])
	showcase = FishingShowcase.start(manager, player, catch_info)
	if showcase:
		await showcase.finished
	_finish("caught")

## SPEC v23: a pool's fish fights in its own way (FishingPoolTypes.fight). Same rules, different movement.
static func apply_pool_fight(sim: FishingReelSim, ptype: String) -> void:
	if ptype == "" or not FishingPoolTypes.has(ptype): return
	var f := FishingPoolTypes.fight(ptype)
	if String(f.get("pattern", "")) != "": sim.pattern = String(f.pattern)
	sim.turn_mult = float(f.get("turn_mult", 1.0))
	sim.dart_mult = float(f.get("dart_mult", 1.0))

## A find comes up on the line: lift it out, show it off (custom showcase, grants nothing), then it goes in the bag.
func _land_find() -> void:
	find["bait"] = ""   # finds don't eat bait
	var from := line.bobber.global_position
	_play(manager.anim("land"), -1.0)
	line.reel_in(0.5)
	FishingFx.splash(from + Vector3(0, 0.2, 0), 12, 0.8)
	FishingFx.sound("splash", from)
	await get_tree().create_timer(0.45).timeout
	if not _alive():
		_finish("caught")
		return
	state = "showcase"
	if line and is_instance_valid(line):
		line.queue_free()
		line = null
	manager.cosmetic("find", [String(find.get("model", "")), String(find.get("id", ""))])
	showcase = FishingShowcase.start(manager, player, manager.find_showcase_info(find))
	if showcase:
		await showcase.finished
	_finish("caught")

func _play(anim: String, dur: float, held := "") -> void:
	if is_instance_valid(player) and player.has_method("play_action"):
		player.play_action(anim, dur, held if held != "" else rod_model())

func _alive() -> bool:
	return is_inside_tree() and is_instance_valid(player) and state != "done"

## The catch is the player's from the moment the reel succeeds: whatever interrupts the showcase, it is granted.
func _settle_catch() -> void:
	if showcase and is_instance_valid(showcase) and not showcase.done:
		showcase.finish_now()
	if not catch_info.is_empty() and not bool(catch_info.get("granted", false)):
		manager.grant_catch(catch_info)
	if _find_landed and not bool(find.get("granted", false)):
		manager.grant_find(find, player.global_position if is_instance_valid(player) else target)

func _reel_back(result: String) -> void:
	if is_instance_valid(player) and player.has_method("cancel_action"):
		player.cancel_action()
	if line and is_instance_valid(line):
		_play(manager.anim("land"), -1.0)
		await line.reel_in(0.45)
	_finish(result)

func _finish(result: String) -> void:
	if state == "done": return
	state = "done"
	_settle_catch()
	Events.interact_prompt.emit("")
	if reel and is_instance_valid(reel):
		reel.queue_free()
	if _locked and is_instance_valid(player):
		player.set_input_locked(false)
		_locked = false
	if line and is_instance_valid(line):
		line.queue_free()
	manager.cosmetic("end", [])
	ended.emit(result)
	queue_free()

## Abort from outside (panel opened, player despawned...).
func abort() -> void:
	if is_instance_valid(player) and player.has_method("cancel_action"):
		player.cancel_action()
	_finish("cancelled")
