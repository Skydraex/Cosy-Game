extends Node
## Per-frame CPU cost of the running game by script (Performance, v0.2.2, owner P33). Boots a solo world like
## integration_playtest, lets it settle, then for every script whose nodes process each frame: switches those nodes'
## _process / _physics_process off for a window, and reports how much process + physics time per frame that saved.
##   tools/godot.sh --headless res://tests/perf_cpu.tscn [-- --frames=90]
var main: Node
var frames_n := 90
var only: PackedStringArray = []      # --only=a.gd,b.gd: measure just these scripts (substring match), --reps=N times each
var reps := 1

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="): frames_n = int(a.substr(9))
		if a.begins_with("--only="): only = a.substr(7).split(",", false)
		if a.begins_with("--reps="): reps = maxi(1, int(a.substr(7)))
	_run.call_deferred()

func _ms() -> float:
	return (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0

func _window(n: int) -> float:
	var s := 0.0
	for i in n:
		await get_tree().process_frame
		s += _ms()
	return s / n

func _run() -> void:
	var p := "user://worlds/perfcpu.json"
	if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.profile = {"name": "PerfCpu", "appearance": {}}
	GameState.last_position = Vector3.ZERO
	load("res://src/gameplay/starting_kit.gd").give()
	var t0 := Time.get_ticks_msec()
	main.start_host(false, "perfcpu", false)
	while Net.local_player() == null and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().create_timer(0.5).timeout
	print("[perf_cpu] world + player ready in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for i in 120:
		await get_tree().process_frame
	var groups := {}       # script path -> Array[Node]
	for n in get_tree().root.find_children("*", "", true, false):
		if n == self or not (n.is_processing() or n.is_physics_processing()):
			continue
		var sc: Script = n.get_script()
		var key: String = sc.resource_path if sc else "<%s>" % n.get_class()
		if key == "": key = "<inline %s>" % n.get_class()
		if not only.is_empty() and not Array(only).any(func(o): return key.contains(o)):
			continue
		if not groups.has(key): groups[key] = []
		groups[key].append(n)
	var base: float = await _window(frames_n)
	print("[perf_cpu] baseline process+physics %.2f ms/frame, %d processing nodes in %d scripts, fps %.0f" % [
		base, groups.values().reduce(func(a, b): return a + b.size(), 0), groups.size(), Performance.get_monitor(Performance.TIME_FPS)])
	var res := []
	var keys: Array = []
	for r in reps:
		keys.append_array(groups.keys())
	for key in keys:
		var nodes: Array = groups[key]
		var st := []
		for n in nodes:
			st.append([n.is_processing(), n.is_physics_processing()])
			n.set_process(false)
			n.set_physics_process(false)
		var m: float = await _window(frames_n)
		for i in nodes.size():
			if is_instance_valid(nodes[i]):
				nodes[i].set_process(st[i][0])
				nodes[i].set_physics_process(st[i][1])
		var b2: float = await _window(maxi(20, frames_n / 3))      # fresh baseline next to it (drift)
		res.append([((base + b2) * 0.5) - m, key, nodes.size()])
		print("[perf_cpu] - %6.2f ms/frame  %s  (%d nodes)" % [((base + b2) * 0.5) - m, key, nodes.size()])
		base = (base * 0.7 + b2 * 0.3)
	res.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(15, res.size()):
		print("[perf_cpu] #%d %6.2f ms/frame  %s  (%d nodes)" % [i + 1, res[i][0], res[i][1], res[i][2]])
	get_tree().quit()
