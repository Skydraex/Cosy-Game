extends SceneTree
## Rendering & Lighting review frames (SPEC v26): World-only boot + the real CharacterModel as the 1.86 m scale figure.
## One view per engine start is safest on the studio box (Forward+ on lavapipe is memory-hungry):
##   xvfb-run ... godot --rendering-method forward_plus -s res://tests/render_shots.gd -- --rviews=plaza_golden --no-nav
##       [--render-legacy]  (BEFORE: the v0.2.1 look)    [--render-preset=0..3]  (default High)   [--rprefix=after]
## Views: plaza_golden, plaza_night, street, meadow, lake, lake_under, smithy, tavern, home, face  -> /tmp/render_out/<prefix>_<view>.png
## Also prints draw calls / objects per view (occlusion culling A/B) and the VoxelGI bake time for interiors.

var w: Node3D
var cam: Camera3D
var fig: Node3D
var frames := 8
var prefix := "after"
var legacy := false
# loaded at run time: these scripts reference autoloads, which a -s SceneTree script cannot see at compile time
var VI: GDScript
var HK: GDScript
var HR: GDScript
var HV: GDScript

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rviews="): only = a.substr(9).split(",")
		if a.begins_with("--frames="): frames = int(a.substr(9))
		if a.begins_with("--rprefix="): prefix = a.substr(10)
	legacy = OS.get_cmdline_user_args().has("--render-legacy")
	if legacy:
		root.msaa_3d = Viewport.MSAA_2X          # what the v0.2.1 build ran with (project setting)
	VI = load("res://src/interiors/village_interiors.gd")
	HK = load("res://src/housing/house_kit.gd")
	HR = load("res://src/housing/house_room.gd")
	HV = load("res://src/housing/house_view.gd")
	w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	cam = Camera3D.new()
	cam.far = 2000.0
	cam.fov = 60.0
	root.add_child(cam)
	cam.current = true
	fig = load("res://src/player/character_model.gd").new()
	root.add_child(fig)
	if fig.has_method("play"): fig.play("idle")
	await process_frame
	var rd: Node = root.get_node_or_null("RenderDirector")
	if rd and not legacy:
		# converge GI and temporal effects in a handful of frames for stills (the game uses 30 frames)
		RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_5_FRAMES)
		RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_1_FRAME)
		if not " ".join(OS.get_cmdline_user_args()).contains("--frames="): frames = maxi(frames, 18)
	if rd and OS.get_cmdline_user_args().has("--no-sdfgi") and rd.get("env"):
		# the software renderer here has a 6 GB limit: High with SDFGI does not fit, so frames say "SDFGI off"
		(rd.get("env") as Environment).sdfgi_enabled = false
		print("[render_shots] SDFGI off for this run (memory)")
	DirAccess.make_dir_recursive_absolute("/tmp/render_out")
	var GP := {
		"plaza_day": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 12.5],
		"plaza_golden": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 17.3],
		"plaza_night": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 21.5],
		"south_night": [Vector3(0.0, 0, 24.0), Vector3(0, 0, 0), 21.5],
		"street": [Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0), 16.8],
		"meadow": [Vector3(66, 0, 38), Vector3(100, 0, 90), 7.0],
		"meadow_noon": [Vector3(66, 0, 38), Vector3(100, 0, 90), 12.0],
		"lake": [Vector3(-90, 0, 86), Vector3(-125, 0, 115), 16.5],
	}
	for key in GP:
		if only.size() > 0 and not only.has(key): continue
		var gv: Array = GP[key]
		_gameplay_cam(gv[0], gv[1])
		await _shoot(key, gv[2])
	for key in ["smithy", "tavern"]:
		if only.size() > 0 and not only.has(key): continue
		await _interior(key)
	if only.has("home"): await _home()
	if only.has("lake_under"): await _lake_under()
	if only.has("face"): await _face()
	quit()

func _gameplay_cam(fpos: Vector3, toward: Vector3) -> void:
	fpos.y = w.height_at(fpos.x, fpos.z)
	var fwd: Vector3 = toward - fpos
	fwd.y = 0.0
	fwd = fwd.normalized()
	fig.position = fpos
	fig.rotation.y = atan2(fwd.x, fwd.z)
	var right := fwd.cross(Vector3.UP)
	var cpos := fpos - fwd * 5.2 + right * 1.1
	cam.global_position = Vector3(cpos.x, maxf(w.height_at(cpos.x, cpos.z), fpos.y) + 2.1, cpos.z)
	cam.look_at(fpos + fwd * 9.0 + Vector3(0, 3.0, 0), Vector3.UP)

## --rpresets=2,1,0,3: shoot the same view once per preset in this one engine start (prefixes high/medium/low/ultra)
func _shoot(key: String, hour: float) -> void:
	var presets: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rpresets="):
			for t in a.substr(11).split(","): presets.append(int(t))
	var rd: Node = root.get_node_or_null("RenderDirector")
	if presets.is_empty() or legacy or rd == null:
		await _shoot_one(key, hour)
		return
	var keep := prefix
	for p in presets:
		rd.call("set_preset", p)
		RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_5_FRAMES)
		RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_1_FRAME)
		prefix = ["low", "medium", "high", "ultra"][p]
		if rd.get("interiors"):
			for i in 3: await process_frame          # re-dress after the preset change, then prewarm GI (P63 path)
			rd.get("interiors").call("prebake_all")
		await _shoot_one(key, hour)
	prefix = keep

func _shoot_one(key: String, hour: float) -> void:
	w.sky.force_hour(hour)
	if w.scenery.grass: w.scenery.grass.fill_now(cam.global_position)
	for i in frames:
		await process_frame
		print("[render_shots] %s %s frame %d static=%dMB" % [prefix, key, i, OS.get_static_memory_usage() / 1048576])
	await RenderingServer.frame_post_draw
	var path := "/tmp/render_out/%s_%s.png" % [prefix, key]
	root.get_texture().get_image().save_png(path)
	print("[render_shots] saved %s  draw_calls=%d objects=%d prims=%dk  %s" % [path,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		"legacy" if legacy else str(_rd_effects())])

func _rd_effects() -> String:
	var rd: Node = root.get_node_or_null("RenderDirector")
	if rd == null: return ""
	var interiors: Node = rd.get("interiors")
	return "preset=%s bake_ms=%s" % [rd.call("preset_name"), str(interiors.get("bake_ms")) if interiors else "{}"]

func _interior(site: String) -> void:
	var b: Node3D = null
	for n in VI.buildings:
		if is_instance_valid(n) and String(n.site_id) == site: b = n
	if b == null:
		print("[render_shots] no building ", site)
		return
	# the largest room: camera in one corner at eye height, the figure in the middle, looking across the room
	var best = null
	for r in (b.get("rooms") as Dictionary).values():
		if best == null or r.size > best.size: best = r
	var c: Vector3 = b.to_global(best.position as Vector3)
	var half: float = float(HK.half(best.size)) - float(HK.T)
	var floor_y: float = c.y + float(HK.FLOOR_Y)
	var corner: Vector3 = b.to_global(best.position + Vector3(half * 0.8, 0, half * 0.8))
	fig.position = Vector3(c.x, floor_y, c.z)
	var fwd := (c - corner)
	fwd.y = 0
	fwd = fwd.normalized()
	fig.rotation.y = atan2(-fwd.x, -fwd.z)       # facing the camera
	cam.global_position = Vector3(corner.x, floor_y + 1.75, corner.z)
	cam.look_at(Vector3(c.x, floor_y + 1.1, c.z) + fwd * half * 0.6, Vector3.UP)
	b.set("inside", true)
	if b.has_method("set_night"): b.set_night(0.0)
	var rd: Node = root.get_node_or_null("RenderDirector")
	if rd and rd.get("interiors"):
		for i in 3: await process_frame              # let the dressing tick register the building
		print("[render_shots] prebaked ", rd.get("interiors").call("prebake_all"))
	await _shoot(site, 16.5)
	b.set("inside", false)

func _home() -> void:
	var room := {"size": 3, "gx": 0, "gz": 0, "rot": 0, "style": 0, "furn": [
		{"m": "rug_pattern", "x": 0.25, "z": 0.45, "r": 0.0}, {"m": "bed", "x": -1.28, "z": -0.68, "r": 0.0},
		{"m": "bedside", "x": -0.4, "z": -1.55, "r": 0.0}, {"m": "dresser", "x": 0.72, "z": -1.66, "r": 0.0},
		{"m": "table", "x": 1.2, "z": -0.35, "r": 0.0}, {"m": "chair", "x": 1.2, "z": 0.4, "r": 180.0},
		{"m": "lamp", "x": 1.62, "z": -1.62, "r": 0.0}, {"m": "armchair", "x": -1.3, "z": 1.2, "r": 135.0},
		{"m": "plant_floor", "x": 1.62, "z": 1.6, "r": 0.0}, {"m": "curtains", "x": 0.0, "z": -1.95, "r": 180.0},
		{"m": "curtains", "x": 1.95, "z": 0.0, "r": 90.0}, {"m": "shelf_books", "x": 1.95, "z": 1.25, "r": 90.0},
		{"m": "frame_a", "x": -1.28, "z": -1.95, "r": 180.0}, {"m": "chest", "x": 1.0, "z": 1.62, "r": 180.0}]}
	var front: String = HR.segment_edge(room, "S", 1).key
	var hv = HV.new()
	hv.setup(0)
	root.add_child(hv)
	hv.rebuild({"rooms": {"r1": room}, "doors": [], "front": front, "next": 2})
	hv.set_night(0.0)
	await process_frame
	var r = (hv.get("rooms") as Dictionary).values()[0]
	var c: Vector3 = hv.to_global(r.position)
	var half: float = float(HK.half(r.size)) - float(HK.T)
	var floor_y: float = c.y + float(HK.FLOOR_Y)
	fig.position = Vector3(c.x + 0.3, floor_y, c.z + 0.4)
	fig.rotation.y = PI * 0.75
	cam.global_position = Vector3(c.x + half * 0.85, floor_y + 1.7, c.z + half * 0.85)
	cam.look_at(Vector3(c.x - 0.4, floor_y + 0.9, c.z - 0.6), Vector3.UP)
	hv.set("inside", true)
	await _shoot("home", 10.5)

func _lake_under() -> void:
	var water: Node = w.water
	var lake: Dictionary = Layout.LAKE
	var lc: Vector3 = lake.center
	# walk from the lake centre toward the viewing shore until the water is ~2.2 m deep: camera there, looking at the bank
	var dir := (Vector3(-90, 0, 86) - lc)
	dir.y = 0
	dir = dir.normalized()
	var p := lc
	for i in 200:
		var q := lc + dir * float(i)
		if float(water.depth_at(q.x, q.z)) < 2.4:
			break
		p = q
	var wy: float = water.surface_height_at(p.x, p.z)
	var bank := p + dir * 12.0
	cam.global_position = Vector3(p.x, wy - 0.9, p.z)
	cam.look_at(Vector3(bank.x, wy - 1.6, bank.z), Vector3.UP)
	var fp := p + dir * 5.0
	fig.position = Vector3(fp.x, w.height_at(fp.x, fp.z), fp.z)
	fig.rotation.y = atan2(-dir.x, -dir.z)
	await _shoot("lake_under", 13.0)

func _face() -> void:
	var fpos := Vector3(3.0, 0, 10.0)
	fpos.y = w.height_at(fpos.x, fpos.z)
	fig.position = fpos
	var to_sun := Vector3(-0.8, 0, -0.6).normalized()
	fig.rotation.y = atan2(to_sun.x, to_sun.z)
	var fwd := Vector3(sin(fig.rotation.y), 0, cos(fig.rotation.y))
	var right := fwd.cross(Vector3.UP)
	cam.fov = 30.0
	cam.global_position = fpos + fwd * 2.4 + right * 0.5 + Vector3(0, 1.62, 0)
	cam.look_at(fpos + Vector3(0, 1.52, 0), Vector3.UP)
	await _shoot("face", 17.0)
	cam.fov = 60.0
