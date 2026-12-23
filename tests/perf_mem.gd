extends SceneTree
## World-only boot cost (Performance, v0.2.2): build time and process memory, with or without WorldPerf.
##   godot --headless -s res://tests/perf_mem.gd [-- --no-world-perf]
func _rss(key: String) -> float:
	var out := []
	OS.execute("grep", [key, "/proc/%d/status" % OS.get_process_id()], out)
	for line in (String(out[0]) if out.size() > 0 else "").split("\n"):
		if line.begins_with(key):
			return float(line.split(":")[1].strip_edges().split(" ")[0]) / 1024.0
	return -1.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var r0 := _rss("VmRSS")
	var t0 := Time.get_ticks_msec()
	var w: Node = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	var t1 := Time.get_ticks_msec()
	for i in 3:
		await process_frame
	var wp = w.get_node_or_null("WorldPerf")
	print("[perf_mem] %s display=%s world build %.1f s (WorldPerf tune %s ms) | RSS before %.0f MB, after %.0f MB, peak %.0f MB | static %.0f MB | stats %s" % [
		"OFF" if OS.get_cmdline_user_args().has("--no-world-perf") else "ON", DisplayServer.get_name(), (t1 - t0) / 1000.0,
		str(wp.stats.get("ms", "-")) if wp else "-", r0, _rss("VmRSS"), _rss("VmHWM"), OS.get_static_memory_usage() / 1048576.0,
		str(wp.stats) if wp else "{}"])
	var tc = load("res://src/perf/terrain_cache.gd")
	print("[perf_mem] terrain: %s ms via %s" % [str(tc.get("last_ms")), str(tc.get("last_source"))])
	quit()
