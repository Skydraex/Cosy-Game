extends Node
## Integration: PerfTelemetry writes a session in a real solo world.
##   tools/godot.sh --headless res://tests/perf_telemetry_test.tscn -- --perf-log
## Boots, plays ~10 s (enters the lake to change area), then checks the CSV header and rows, the session .json, the
## F3 overlay toggle and that no personal data (character name) is in the files. Prints "[perf-test] PASS|FAIL ..." + RESULT.
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("[perf-test] %s %s" % ["PASS" if ok else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var pt := get_tree().root.get_node_or_null("PerfTelemetry")
	check(pt != null, "PerfTelemetry autoload exists")
	if pt == null: return _end()
	check(pt.enabled, "enabled with --perf-log (dir %s)" % pt.dir)
	if not pt.enabled: return _end()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "SecretTesterName", "appearance": {}}
	Inventory.clear(); Skills.reset()
	main.start_host(false, "PerfTelemetryTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5); t += 0.5
	var me := Net.local_player()
	check(me != null, "player spawned")
	await wait(5.0)
	if me:
		me.global_position = Vector3(Layout.LAKE.center.x, Layout.WATER_Y - 0.6, Layout.LAKE.center.z)
	Events.ui_panel_toggled.emit("inventory", true)
	await wait(5.0)
	pt._toggle_overlay()
	await wait(2.5)
	pt._toggle_overlay()
	pt._f.flush()
	var lines := FileAccess.get_file_as_string(pt.csv_path).split("\n", false)
	check(lines.size() > 0 and lines[0] == ",".join(pt.COLUMNS), "CSV header row (%d columns)" % pt.COLUMNS.size())
	var samples := 0
	var areas := {}
	var actions := {}
	var bad_width := 0
	var i_area: int = pt.COLUMNS.find("area")
	var i_act: int = pt.COLUMNS.find("last_action")
	for i in range(1, lines.size()):
		var cols: PackedStringArray = lines[i].split(",")
		if cols[0] == "sample" or cols[0] == "hitch":
			if cols.size() != pt.COLUMNS.size(): bad_width += 1
			if cols[0] == "sample": samples += 1
			areas[cols[i_area]] = true
			actions[cols[i_act]] = true
	check(samples >= 5, "%d sample rows in ~12 s" % samples)
	check(bad_width == 0, "every row has %d fields (%d bad)" % [pt.COLUMNS.size(), bad_width])
	check(areas.size() >= 2 and ("water" in areas or "lake" in areas), "area column changes with the player (%s)" % [areas.keys()])
	check("panel" in actions, "last action recorded (%s)" % [actions.keys()])
	var jp: String = pt.csv_path.get_basename() + ".json"
	var j = JSON.parse_string(FileAccess.get_file_as_string(jp)) if FileAccess.file_exists(jp) else null
	check(j is Dictionary and j.has("gpu") and j.has("cpu_threads") and j.has("rendering_method") and j.has("game_version"),
		"session header json (%s)" % [j.keys().slice(0, 8) if j is Dictionary else "missing"])
	var all := FileAccess.get_file_as_string(pt.csv_path) + FileAccess.get_file_as_string(jp)
	check(not ("SecretTesterName" in all) and not (OS.get_environment("HOME") != "" and OS.get_environment("HOME") in all),
		"no character name or home path in the logs")
	check(pt._overlay != null and not pt._overlay.visible, "F3 overlay toggles on and off")
	_end()

func _end() -> void:
	print("[perf-test] RESULT fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
