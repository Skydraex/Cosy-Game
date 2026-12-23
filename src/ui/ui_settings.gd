class_name UiSettings
extends RefCounted
## Player settings stored in user://settings.cfg and applied at startup (main menu / HUD call apply_all()).
##   [audio]    master, music, sfx            0..1 linear
##   [controls] mouse_sensitivity             0.1..3.0  (read by the Player team's camera)
##   [video]    fullscreen, vsync, render_scale (0.5..1.0), shadows (0 off,1 low,2 medium,3 high),
##              quality (-1 auto, 0 Low .. 3 Ultra: Rendering's RenderQuality presets, applied by the RenderDirector autoload)
##   [ui]       seen_controls                 first-play controls hint shown
##              scale                         UI scale (one of UI_SCALES); Window.content_scale_factor on top of the
##                                            canvas_items stretch, so 1.25 at 1920x1080 lays the UI out on 1280x720

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"audio": {"master": 0.8, "music": 0.7, "sfx": 0.8, "ambience": 0.8},
	"controls": {"mouse_sensitivity": 1.0, "invert_y": false},
	"video": {"fullscreen": false, "vsync": true, "render_scale": 1.0, "shadows": 2, "quality": -1},
	"ui": {"seen_controls": false, "scale": 1.0},
}
## UI scale steps offered in Settings > Video (the overlap test checks the largest one at every screen size).
const UI_SCALES := [0.8, 0.9, 1.0, 1.1, 1.25]

static var _cfg: ConfigFile

static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg

static func get_value(section: String, key: String):
	return cfg().get_value(section, key, DEFAULTS.get(section, {}).get(key))

static func set_value(section: String, key: String, value, apply := true) -> void:
	cfg().set_value(section, key, value)
	if apply: apply_one(section, key)

static func save() -> void:
	cfg().save(PATH)

static func ensure_buses() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")

static func apply_all() -> void:
	ensure_buses()
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			apply_one(section, key)

static func apply_one(section: String, key: String) -> void:
	var v = get_value(section, key)
	match section + "/" + key:
		"audio/master": _set_bus("Master", v)
		"audio/music": _set_bus("Music", v)
		"audio/sfx": _set_bus("SFX", v)
		"audio/ambience": _set_bus("Ambience", v)
		"video/fullscreen":
			if DisplayServer.get_name() == "headless": return
			var want := DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED
			if DisplayServer.window_get_mode() != want and not (not v and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
				DisplayServer.window_set_mode(want)
		"video/vsync":
			if DisplayServer.get_name() == "headless": return
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
		"video/render_scale":
			var tree := Engine.get_main_loop() as SceneTree
			var rd: Node = tree.root.get_node_or_null("RenderDirector") if tree and tree.root else null
			if rd and not bool(rd.get("legacy")):
				rd.call("refresh_scaling")       # the quality preset picks FSR 1 / FSR 2 and the base scale
			elif tree and tree.root:
				tree.root.scaling_3d_scale = clampf(float(v), 0.5, 1.0)
				tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if float(v) >= 0.99 else Viewport.SCALING_3D_MODE_FSR
		"ui/scale":
			var tree := Engine.get_main_loop() as SceneTree
			if tree and tree.root:
				tree.root.content_scale_factor = clampf(float(v), UI_SCALES[0], UI_SCALES[UI_SCALES.size() - 1])
		"video/quality":
			var tree := Engine.get_main_loop() as SceneTree
			var rd: Node = tree.root.get_node_or_null("RenderDirector") if tree and tree.root else null
			if rd: rd.call("set_preset", int(v))
		"video/shadows":
			var q := int(v)
			var sizes := [512, 2048, 4096, 8192]
			RenderingServer.directional_shadow_atlas_set_size(sizes[clampi(q, 0, 3)], q >= 2)
			var filters := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
				RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH]
			RenderingServer.directional_soft_shadow_filter_set_quality(filters[clampi(q, 0, 3)])
			RenderingServer.positional_soft_shadow_filter_set_quality(filters[clampi(q, 0, 3)])
			var tree := Engine.get_main_loop() as SceneTree
			if tree and tree.root:
				for l in tree.root.find_children("*", "DirectionalLight3D", true, false):
					if q == 0 and l.shadow_enabled:
						l.set_meta("ui_shadow_off", true)
						l.shadow_enabled = false
					elif q > 0 and l.has_meta("ui_shadow_off"):
						l.remove_meta("ui_shadow_off")
						l.shadow_enabled = true

static func _set_bus(bus: String, v) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1: return
	var lin := clampf(float(v), 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lin, 0.0001)))
	AudioServer.set_bus_mute(i, lin <= 0.001)
