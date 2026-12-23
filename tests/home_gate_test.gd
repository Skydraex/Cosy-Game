extends Node
## SPEC v34 / P83 acceptance: the village archway never sends you home.
##  - run straight through the arch 10 times each way (real input): no teleport, no travel
##  - [E] at the garden Home Gate goes home; [E] at the plot's gate returns to the village (in front of the garden gate)
##  - "Go home" (map / pause channel, 1.5 s) works standing still, and cancels when you move
##   tools/godot.sh --headless res://tests/home_gate_test.tscn

var fails := 0
var checks := 0
var me: CharacterBody3D
var home: Node

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[homegate] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await wait(0.25)
		t += 0.25
	return cond.call()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "Homebody", "appearance": {}}
	main.start_host(false, "HomeGateTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	home = get_tree().get_first_node_in_group("home_plots")
	var world: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(me != null and home != null and world != null, "world booted")
	if me == null or home == null or world == null: return _finish()
	await wait(2.0)
	var m: Dictionary = world.markers()
	ok(m.has("home_gate"), "the archway marker exists")
	var arch: Vector3 = m.get("home_gate", Vector3.ZERO)
	var ayaw: float = world.get_marker_yaw("home_gate")
	var out := Vector3(-sin(ayaw), 0, -cos(ayaw))
	# ---------------------------------------------------------------- through the arch, both ways, 10 times
	var teleports := 0
	var travels := [0]
	home.travel_finished.connect(func(_p): travels[0] += 1)
	for i in 10:
		for dir_sign in [1.0, -1.0]:
			var d: Vector3 = out * dir_sign
			var start: Vector3 = arch - d * 8.0
			start.y = world.height_at(start.x, start.z) + 0.1
			me.global_position = start
			me.velocity = Vector3.ZERO
			var yaw := atan2(-d.x, -d.z)
			me.camera.yaw = yaw
			me._yaw = yaw
			me._target_yaw = yaw
			await get_tree().physics_frame
			Input.action_press("move_forward")
			Input.action_press("sprint")
			var last := me.global_position
			var jumped := false
			for f in 150:
				me.camera.yaw = yaw
				await get_tree().physics_frame
				if me.global_position.distance_to(last) > 2.0: jumped = true
				last = me.global_position
			Input.action_release("move_forward")
			Input.action_release("sprint")
			await wait(0.2)
			var crossed := (me.global_position - arch).dot(d) > 3.0
			if jumped or int(home.current_pid()) >= 0 or home.is_travelling() or not crossed:
				teleports += 1
				print("[homegate] NOTE run %d %s: jumped=%s pid=%d crossed=%s at %s" % [i, "out" if dir_sign > 0 else "in", jumped, int(home.current_pid()), crossed, me.global_position])
	ok(teleports == 0 and travels[0] == 0, "20 runs straight through the archway: never sent home (%d problems, %d travels)" % [teleports, travels[0]])
	# ---------------------------------------------------------------- [E] at the garden gate
	var gate: Node3D = home.valley_gate()
	ok(gate != null and gate.get_interact_text(me) == "Go home", "the garden gate offers 'Go home'")
	var gp: Vector3 = home.valley_gate_position()
	ok(gp.distance_to(arch) > 4.0, "the Home Gate stands beside the road, away from the archway (%.1f m)" % gp.distance_to(arch))
	me.global_position = gate.arrive_point()
	gate.interact(me)
	var mine := int(home.plot_of(home.my_name()))
	ok(await _until(func(): return int(home.current_pid()) >= 0 and not home.is_travelling(), 8.0), "[E] at the gate goes home (pid %d)" % int(home.current_pid()))
	await wait(1.5)
	# ---------------------------------------------------------------- [E] at the plot gate
	var pg: Node3D = home.instances[int(home.current_pid())].gate if home.instances.has(int(home.current_pid())) else null
	ok(pg != null and pg.get_interact_text(me) == "Return to village", "the plot gate offers 'Return to village'")
	if pg:
		pg.interact(me)
		ok(await _until(func(): return int(home.current_pid()) < 0 and not home.is_travelling(), 8.0), "[E] at the plot gate returns to the village")
		ok(me.global_position.distance_to(gp) < 5.0 and me.global_position.distance_to(arch) > 3.0, "arrive by the garden gate, not in the archway (%.1f m from the gate)" % me.global_position.distance_to(gp))
	await wait(1.5)
	# ---------------------------------------------------------------- Go home channel
	ok(home.channel_label() == "Go home", "map/pause button reads 'Go home' in the valley")
	var n0: int = travels[0]
	mine = int(home.plot_of(home.my_name()))      # the plot exists now (created on the first trip)
	ok(home.start_channel(), "channel starts")
	ok(await _until(func(): return travels[0] > n0 and int(home.current_pid()) == mine and not home.is_travelling(), 20.0), "standing still for 1.5 s: home")
	await wait(1.5)
	ok(home.channel_label() == "Return to village", "on the plot it reads 'Return to village'")
	var n1: int = travels[0]
	var started: bool = home.start_channel()
	ok(await _until(func(): return travels[0] > n1 and int(home.current_pid()) < 0 and not home.is_travelling(), 20.0), "channel back to the village (started=%s)" % started)
	await wait(1.5)
	# cancel on move
	home.start_channel()
	await wait(0.4)
	Input.action_press("move_forward")
	await wait(0.6)
	Input.action_release("move_forward")
	ok(not home.is_channeling(), "moving cancels the channel")
	await wait(2.0)
	ok(int(home.current_pid()) < 0, "...and you stay in the village")
	_finish()

func _finish() -> void:
	print("[homegate] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/Homebody.json")
	DirAccess.remove_absolute("user://worlds/HomeGateTest.json")
	get_tree().quit(1 if fails else 0)
