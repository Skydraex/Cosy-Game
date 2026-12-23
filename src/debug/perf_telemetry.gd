extends Node
## PerfTelemetry (autoload, Integration). A local performance log for playtests. Nothing is ever sent over the network.
##  - Exported builds: ON by default, writing to <game folder>/perf_logs/ (falls back to user://perf_logs/).
##    Editor / test runs: OFF unless started with `-- --perf-log` (then user://perf_logs/). `-- --no-perf-log` turns it off.
##  - Every 2 s one CSV "sample" row: fps, frame time avg/p95/max, process/physics ms, draw calls, primitives, objects,
##    static/video/texture memory, area, position, time of day, weather, players/NPCs nearby, indoors, swimming, last action.
##  - Every frame over 50 ms: a "hitch" row with the same context.
##  - Once per session: perf_<stamp>.json with hardware, OS, display and render settings, version and build commit.
##  - Flushed every 10 s and on quit. Each CSV stops at ~20 MB. The newest 10 sessions are kept.
##  - F3 toggles a small overlay (fps, frame-time graph, draw calls, primitives, memory, area). Off by default.
##  - No personal data: no player or character names, no file paths, no addresses.
## Analyse a session with tools/perf_report.py.

const SAMPLE_SECS := 2.0
const FLUSH_SECS := 10.0
const HITCH_MS := 50.0
const MAX_BYTES := 20 * 1024 * 1024
const KEEP_SESSIONS := 10
const NEAR_RADIUS := 30.0
const COLUMNS := ["kind", "t_s", "clock", "fps", "ft_avg_ms", "ft_p95_ms", "ft_max_ms", "process_ms", "physics_ms",
	"draw_calls", "primitives", "objects", "static_mb", "video_mb", "texture_mb", "area", "near", "x", "y", "z",
	"time_of_day", "weather", "players_near", "npcs_near", "indoors", "swimming", "last_action", "gpu_ms", "render_preset",
	"systems"]
const HITCH_GAP_MS := 500          # at most one hitch row per 0.5 s (a burst of slow frames is one row with its worst frame)
const PerfSpans = preload("res://src/debug/perf_spans.gd")

var enabled := false
var dir := ""
var csv_path := ""
var _f: FileAccess = null
var _t0 := 0
var _sample_acc := 0.0
var _flush_acc := 0.0
var _frames: PackedFloat32Array = PackedFloat32Array()
var _graph: PackedFloat32Array = PackedFloat32Array()
var _last_action := ""
var _hooked := {}
var _markers: Dictionary = {}
var _full := false
var _overlay: CanvasLayer = null
var _overlay_label: Label = null
var _overlay_graph: Control = null
var _last_ctx := {}
var _last_hitch_ms := -100000
var _hitch_worst := 0.0
var _span_frames := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000                      # run after gameplay, read the finished frame
	var args := OS.get_cmdline_user_args()
	var exported := OS.has_feature("template")
	enabled = (exported or "--perf-log" in args) and not ("--no-perf-log" in args)
	if not enabled: return
	_open()
	if _f == null:
		enabled = false
		return
	Events.world_ready.connect(_on_world_ready)
	for s in [["ui_panel_toggled", "panel"], ["use_item", "use"], ["item_gained", "gain"], ["level_up", "level_up"],
			["build_mode_changed", "build_mode"]]:
		_hook(Events, s[0], s[1])

# ------------------------------------------------------------------ files
func _open() -> void:
	var stamp := Time.get_datetime_string_from_system(false, true).replace("-", "").replace(":", "").replace(" ", "_")
	var cands: Array = []
	if OS.has_feature("template"): cands.append(OS.get_executable_path().get_base_dir().path_join("perf_logs"))
	cands.append("user://perf_logs")
	for d in cands:
		if DirAccess.make_dir_recursive_absolute(d) != OK and not DirAccess.dir_exists_absolute(d): continue
		var p: String = d.path_join("perf_%s.csv" % stamp)
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f == null: continue
		dir = d
		csv_path = p
		_f = f
		break
	if _f == null: return
	_t0 = Time.get_ticks_msec()
	_f.store_line(",".join(COLUMNS))
	_write_header(csv_path.get_basename() + ".json")
	_prune()

func _prune() -> void:
	var files: Array = []
	for n in DirAccess.get_files_at(dir):
		if n.begins_with("perf_") and n.ends_with(".csv"): files.append(n)
	files.sort()
	while files.size() > KEEP_SESSIONS:
		var old: String = files.pop_front()
		DirAccess.remove_absolute(dir.path_join(old))
		DirAccess.remove_absolute(dir.path_join(old.get_basename() + ".json"))

func _write_header(path: String) -> void:
	var mem := OS.get_memory_info()
	var vp := get_viewport()
	var drv := OS.get_video_adapter_driver_info()
	var h := {
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"build_commit": _build_commit(),
		"exported": OS.has_feature("template"),
		"started": Time.get_datetime_string_from_system(false, true),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"cpu": OS.get_processor_name(),
		"cpu_threads": OS.get_processor_count(),
		"ram_gb": snappedf(float(mem.get("physical", 0)) / 1073741824.0, 0.1),
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_type": RenderingServer.get_video_adapter_type(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(),
		"gpu_driver": " ".join(drv) if drv.size() > 0 else "",
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"screen": str(DisplayServer.screen_get_size()),
		"window": str(DisplayServer.window_get_size()),
		"window_mode": DisplayServer.window_get_mode(),
		"vsync": DisplayServer.window_get_vsync_mode(),
		"msaa_3d": vp.msaa_3d if vp else -1,
		"scaling_3d_mode": vp.scaling_3d_mode if vp else -1,
		"scaling_3d_scale": vp.scaling_3d_scale if vp else -1.0,
		"directional_shadow_size": ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 0),
		"soft_shadow_quality": ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 0),
		"max_fps": Engine.max_fps,
		"physics_ticks": Engine.physics_ticks_per_second,
		"columns": COLUMNS,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(h, "\t"))

## Commit written into res://build_info.txt by the export step (line "commit=<hash>"), else "".
func _build_commit() -> String:
	if not FileAccess.file_exists("res://build_info.txt"): return ""
	for line in FileAccess.get_file_as_string("res://build_info.txt").split("\n"):
		if line.begins_with("commit="): return line.substr(7).strip_edges()
	return ""

func _row(kind: String, ft: Array) -> void:
	if _f == null or _full: return
	if _f.get_position() > MAX_BYTES:
		_full = true
		_f.store_line("note,%.1f,file size cap reached; logging stopped" % ((Time.get_ticks_msec() - _t0) / 1000.0))
		_f.flush()
		return
	var c := _context()
	var vals := [kind, "%.2f" % ((Time.get_ticks_msec() - _t0) / 1000.0), c.clock,
		"%.1f" % Engine.get_frames_per_second(), "%.2f" % ft[0], "%.2f" % ft[1], "%.2f" % ft[2],
		"%.2f" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"%.2f" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"%.1f" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"%.1f" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"%.1f" % (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		c.area, c.near, "%.1f" % c.pos.x, "%.1f" % c.pos.y, "%.1f" % c.pos.z, "%.2f" % c.tod, c.weather,
		c.players, c.npcs, int(c.indoors), int(c.swimming), _last_action] + _render_cols() + [_systems_col(kind)]
	var s := PackedStringArray()
	for v in vals: s.append(str(v).replace(",", ";"))
	_f.store_line(",".join(s))

## Per-system script time (ms per frame) since the last sample, largest first: "npc:0.42|world_perf:0.05|...".
## Systems report through PerfSpans.add(); hitch rows leave the column empty (spans are per sample window).
func _systems_col(kind: String) -> String:
	if kind != "sample": return ""
	var sp: Dictionary = PerfSpans.take()
	var fr: float = maxf(1.0, float(_span_frames))
	_span_frames = 0
	var ks := sp.keys()
	ks.sort_custom(func(a, b): return sp[a] > sp[b])
	var parts := PackedStringArray()
	for k in ks.slice(0, 8):
		parts.append("%s:%.2f" % [k, float(sp[k]) / 1000.0 / fr])
	return "|".join(parts)

# ------------------------------------------------------------------ rendering (RenderDirector, SPEC v26)
## GPU frame time (ms, measured by the viewport) and the graphics preset, appended to every CSV row.
func _render_cols() -> Array:
	var rd := get_tree().root.get_node_or_null("RenderDirector")
	if rd == null: return ["", ""]
	var g: float = rd.call("gpu_ms")
	return ["%.2f" % g if g > 0.0 else "", rd.call("preset_name")]

## Rendering log: which preset and effects are on (with GPU-cost estimates), and measured benchmark results.
## Written as perf_<stamp>_render.json beside the CSV (a list of {t_s, kind, data}); a "render" row marks it in the CSV.
var _render_log: Array = []
func log_render(kind: String, data: Dictionary) -> void:
	if not enabled or csv_path == "": return
	_render_log.append({"t_s": snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.01), "kind": kind, "data": data})
	var f := FileAccess.open(csv_path.get_basename() + "_render.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_render_log, "\t"))
	var keep := _last_action
	_last_action = "render:" + kind
	_row("render", _frame_stats())
	_last_action = keep

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if not enabled and _overlay == null: return
	var ms := delta * 1000.0
	_frames.append(ms)
	if _overlay and _overlay.visible:
		_graph.append(ms)
		if _graph.size() > 180: _graph = _graph.slice(_graph.size() - 180)
	_span_frames += 1
	if enabled and ms > HITCH_MS and Time.get_ticks_msec() - _t0 > 3000:
		_hitch_worst = maxf(_hitch_worst, ms)
		var now := Time.get_ticks_msec()
		if now - _last_hitch_ms >= HITCH_GAP_MS:
			_last_hitch_ms = now
			_row("hitch", [_hitch_worst, _hitch_worst, _hitch_worst])
			_hitch_worst = 0.0
	_sample_acc += delta
	if _sample_acc >= SAMPLE_SECS:
		_sample_acc = 0.0
		var ft := _frame_stats()
		_frames.clear()
		if enabled: _row("sample", ft)
		if _overlay and _overlay.visible: _update_overlay(ft)
	_flush_acc += delta
	if _flush_acc >= FLUSH_SECS:
		_flush_acc = 0.0
		if _f: _f.flush()

func _frame_stats() -> Array:
	if _frames.is_empty(): return [0.0, 0.0, 0.0]
	var a := _frames.duplicate()
	a.sort()
	var sum := 0.0
	for v in a: sum += v
	return [sum / a.size(), a[mini(a.size() - 1, int(a.size() * 0.95))], a[a.size() - 1]]

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE or what == NOTIFICATION_CRASH:
		if _f:
			_f.flush()
			if what != NOTIFICATION_CRASH:
				_f.close()
				_f = null

# ------------------------------------------------------------------ context (area, place, weather …)
func _part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _context() -> Dictionary:
	var c := {"area": "menu", "near": "", "pos": Vector3.ZERO, "clock": "", "tod": -1.0, "weather": "", "players": 0,
		"npcs": 0, "indoors": false, "swimming": false}
	var me: Node3D = Net.local_player()
	if me == null or not is_instance_valid(me):
		_last_ctx = c
		return c
	var p: Vector3 = me.global_position
	c.pos = p
	if GameState.in_game:
		c.clock = GameState.clock_text()
		c.tod = GameState.hour_float()
	var w := _part("Weather")
	if w and w.has_method("current"): c.weather = str(w.current())
	c.swimming = me.has_method("is_swimming") and me.is_swimming()
	var site := ""
	var it := _part("Interiors")
	if it and it.has_method("site_at"): site = String(it.site_at(p))
	c.indoors = site != ""
	var home := _part("Home")
	var pid: int = int(home.current_pid()) if home and home.has_method("current_pid") else -1
	if c.indoors: c.area = "interior:" + site
	elif pid >= 0: c.area = "home_plot"
	else: c.area = _region(p, c.swimming)
	c.near = _nearest_marker(p)
	for id in Net.player_nodes:
		var n = Net.player_nodes[id]
		if n != me and is_instance_valid(n) and n.global_position.distance_to(p) < NEAR_RADIUS: c.players += 1
	for n in get_tree().get_nodes_in_group("npc"):
		if n is Node3D and n.global_position.distance_to(p) < NEAR_RADIUS: c.npcs += 1
	_last_ctx = c
	return c

func _region(p: Vector3, swimming: bool) -> String:
	var flat := Vector2(p.x, p.z)
	var r := flat.length()
	if swimming: return "water"
	if r < WorldVillage.PLAZA_R + 1.0: return "plaza"
	if r < 55.0: return "village"
	for a in [["lake", Layout.LAKE], ["forest", Layout.FOREST], ["quarry", Layout.QUARRY], ["meadow", Layout.MEADOW]]:
		var cen: Vector3 = a[1].center
		if flat.distance_to(Vector2(cen.x, cen.z)) < float(a[1].radius) + 8.0: return a[0]
	return "valley"

func _nearest_marker(p: Vector3) -> String:
	var best := ""
	var bd := 12.0
	for k in _markers:
		var v = _markers[k]
		if v is Vector3:
			var d := Vector2(v.x - p.x, v.z - p.z).length()
			if d < bd:
				bd = d
				best = String(k)
	return best

func _on_world_ready() -> void:
	var world := _part("World")
	if world and world.has_method("markers"): _markers = world.markers()
	var it := _part("Interiors")
	if it:
		_hook(it, "entered_building", "enter")
		_hook(it, "left_building", "leave")
	var home := _part("Home")
	if home: _hook(home, "travel_finished", "travel")

func _hook(obj: Object, sig: String, label: String) -> void:
	if obj == null or not obj.has_signal(sig): return
	var key := "%d:%s" % [obj.get_instance_id(), sig]
	if _hooked.has(key): return
	_hooked[key] = true
	var argc := 0
	for s in obj.get_signal_list():
		if s.name == sig: argc = s.args.size()
	obj.connect(sig, _on_action.bind(label, argc).unbind(argc) if argc > 0 else _on_action.bind(label, 0))

func _on_action(label: String, _argc: int) -> void:
	_last_action = label

# ------------------------------------------------------------------ F3 overlay
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		_toggle_overlay()

func _toggle_overlay() -> void:
	if _overlay == null:
		_overlay = CanvasLayer.new()
		_overlay.layer = 120
		var panel := PanelContainer.new()
		panel.position = Vector2(8, 8)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.55)
		sb.set_content_margin_all(6)
		panel.add_theme_stylebox_override("panel", sb)
		var box := VBoxContainer.new()
		_overlay_label = Label.new()
		_overlay_label.add_theme_font_size_override("font_size", 13)
		_overlay_graph = Control.new()
		_overlay_graph.custom_minimum_size = Vector2(240, 60)
		_overlay_graph.draw.connect(_draw_graph)
		box.add_child(_overlay_label)
		box.add_child(_overlay_graph)
		panel.add_child(box)
		_overlay.add_child(panel)
		add_child(_overlay)
		_overlay.visible = false
	_overlay.visible = not _overlay.visible
	_graph.clear()
	if _overlay.visible: _update_overlay(_frame_stats())

func _update_overlay(ft: Array) -> void:
	var c := _context()
	var rc := _render_cols()
	_overlay_label.text = "FPS %.0f   frame %.1f ms (p95 %.1f, max %.1f)\ndraw calls %d   primitives %dk\nmemory %.0f MB   video %.0f MB\nGPU %s ms   graphics %s\narea %s%s" % [
		Engine.get_frames_per_second(), ft[0], ft[1], ft[2],
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		rc[0] if rc[0] != "" else "-", rc[1], c.area, ("  (" + c.near + ")") if c.near != "" else ""]
	_overlay_graph.queue_redraw()

func _draw_graph() -> void:
	var g := _overlay_graph
	var sz := g.size
	g.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.06))
	for line_ms in [16.7, 33.3]:
		var y: float = sz.y - clampf(line_ms / 50.0, 0.0, 1.0) * sz.y
		g.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(1, 1, 1, 0.25))
	if _graph.size() < 2: return
	var step := sz.x / 180.0
	for i in _graph.size():
		var v: float = _graph[i]
		var h := clampf(v / 50.0, 0.0, 1.0) * sz.y
		var col := Color(0.4, 0.9, 0.5) if v <= 17.0 else (Color(1.0, 0.8, 0.3) if v <= 34.0 else Color(1.0, 0.35, 0.3))
		g.draw_line(Vector2(i * step, sz.y), Vector2(i * step, sz.y - h), col)
