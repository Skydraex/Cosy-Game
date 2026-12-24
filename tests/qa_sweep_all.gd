extends "res://tests/qa_sweep_base.gd"
## Runs the four QA sweeps after ONE world boot (the box has 2 CPUs; a boot costs about a minute):
##   tools/godot.sh --headless res://tests/qa_sweep_all.tscn [-- --qa-out=DIR --qa-only=floating,scale]
## Writes <out>/<sweep>.json per sweep; tools/qa/qa_report.py builds the markdown report from them.

const SWEEPS := [["floating", "res://tests/qa_floating_sweep.gd"], ["overlap", "res://tests/qa_overlap_sweep.gd"],
	["reachability", "res://tests/qa_reachability_sweep.gd"], ["scale", "res://tests/qa_scale_sweep.gd"], ["rules", "res://tests/qa_rules_sweep.gd"]]

func _ready() -> void:
	_run_all.call_deferred()

func _run_all() -> void:
	get_tree().create_timer(3000.0).timeout.connect(func():
		print("[qa] watchdog: 50 min, quitting")
		get_tree().quit(2))
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa-only="): only = a.substr(10)
	await boot()
	var t0 := Time.get_ticks_msec()
	objects()
	print("[qa] object index: %d objects in %d ms" % [_objects.size(), Time.get_ticks_msec() - t0])
	for s in SWEEPS:
		if only != "" and not (String(s[0]) in only.split(",")): continue
		var scr = load(s[1])
		if scr == null or not (scr is Script) or not scr.can_instantiate():
			print("[qa] sweep %s FAILED TO LOAD (parse error?)" % s[0])
			continue
		var n: Node = scr.new()
		add_child(n)
		for k in ["world", "wroot", "space", "player", "booted"]: n.set(k, get(k))
		n.set("_objects", _objects)
		n.set("_vert_cache", _vert_cache)
		var t1 := Time.get_ticks_msec()
		await n.sweep()
		n.call("write_out")
		print("[qa] sweep %s done in %d ms" % [s[0], Time.get_ticks_msec() - t1])
	cleanup_saves()
	print("[qa] ALL DONE")
	get_tree().quit(0)
