extends Node3D
## Face customisation review sheets + logic checks (facecustom). Run (renders need a display):
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##     res://tests/face_custom_sheet.tscn -- --out=/tmp/facecustom
## Writes <out>_presets.png (8 presets), <out>_makeup.png (15 makeup/eye variants), <out>_close.png (3 close-ups).

const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")   # facecustom (preload: no class-cache dependency)
var out := "/tmp/facecustom"
var cam: Camera3D
var holder: Node3D
var fails := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	_logic_checks()
	_stage()
	await _sheet_presets()
	await _sheet_makeup()
	await _sheet_close()
	print("[facecustom] done, fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		push_error("[facecustom] FAIL " + what)
	else:
		print("[facecustom] ok ", what)

func _logic_checks() -> void:
	var old := {"body": "slim", "skin": "#efbb92"}                     # a pre-face save
	var s := CharacterModel.sanitize(old)
	_check(s.has("face") and s.face.eye_shape == "almond", "old save gets default face")
	var bad := CharacterModel.sanitize({"face": {"eye_shape": "alien", "pupil": 7.0, "lip_color": "nope", "eye_color2": "", "brow": "thin"}})
	_check(bad.face.eye_shape == "almond" and is_equal_approx(bad.face.pupil, 1.0) and bad.face.lip_color == "#d8647e" and bad.face.brow == "thin", "sanitize clamps/validates")
	var j: Dictionary = JSON.parse_string(JSON.stringify(CharacterModel.sanitize(FaceStyle.with_preset(CharacterModel.default_appearance(), "maple"))))
	_check(CharacterModel.sanitize(j).face.preset == "maple" and CharacterModel.sanitize(j).skin == "#7a4a30", "JSON round trip (save/net) keeps the face")
	_check(FaceStyle.SKIN_TONES.size() >= 30 and FaceStyle.EYE_COLOURS.size() >= 24 and FaceStyle.LIP_COLOURS.size() >= 24, "palettes")

func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("f3e6d2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2b0")
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-28, 30, 0)
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("8a86c0")
	fill.light_energy = 0.45
	fill.rotation_degrees = Vector3(-10, -50, 0)
	add_child(fill)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	cam.current = true

func _hairs() -> Array:
	for c in CharacterModel.get_options().categories:
		if c.id == "hair": return c.options.map(func(o): return o.id)
	return []

## Lay out looks in a grid of heads; returns after the shot is saved.
func _grid(looks: Array, labels: Array, cols: int, cell: float, path: String, size: float) -> void:
	if holder: holder.queue_free()
	holder = Node3D.new()
	add_child(holder)
	var rows := int(ceil(looks.size() / float(cols)))
	var models := []
	for i in looks.size():
		var m := CharacterModel.new()
		m.secondary_motion = false
		holder.add_child(m)
		m.set_appearance(looks[i])
		var r := i / cols
		var c := i % cols
		m.position = Vector3((c - (cols - 1) / 2.0) * cell, -r * cell, r * 0.7)
		models.append(m)
	await get_tree().create_timer(0.3).timeout
	var eye_y: float = models[0].head_position().y - models[0].position.y + 0.09
	for i in models.size():
		var l := Label3D.new()
		l.text = labels[i]
		l.font_size = 40
		l.pixel_size = 0.0012
		l.modulate = Color("4a3426")
		l.outline_size = 0
		l.position = Vector3(models[i].position.x, models[i].position.y + eye_y - cell * 0.48, models[i].position.z + 0.3)
		holder.add_child(l)
	cam.size = size
	cam.position = Vector3(0, eye_y - (rows - 1) * cell * 0.5 - 0.03, 6)
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[facecustom] saved ", path)

func _look(base: Dictionary, preset: String, face: Dictionary, hair: String) -> Dictionary:
	var a := FaceStyle.with_preset(base, preset) if preset != "" else base.duplicate(true)
	if not a.has("face"): a.face = FaceStyle.default_face()
	for k in face: a.face[k] = face[k]
	if hair != "": a.hair = hair
	a.hat = "none"
	return a

func _sheet_presets() -> void:
	var base := CharacterModel.default_appearance()
	var hairs := _hairs()
	var looks := []
	var labels := []
	var hc := ["#7a4a2c", "#2a2321", "#3a2a24", "#2a2321", "#a0472a", "#4b3024", "#2a2321", "#c8c8cc"]
	for i in FaceStyle.PRESETS.size():
		var p: Dictionary = FaceStyle.PRESETS[i]
		var a := _look(base, p.id, {}, hairs[i % hairs.size()] if not hairs.is_empty() else "")
		a.hair_color = hc[i]
		looks.append(a)
		labels.append(p.label)
	await _grid(looks, labels, 4, 0.5, out + "_presets.png", 1.12)

func _sheet_makeup() -> void:
	var base := CharacterModel.default_appearance()
	base.hair_color = "#4b3024"
	var hair: String = _hairs()[0] if not _hairs().is_empty() else ""
	var V := [
		["Soft wash", {"shadow": "soft", "shadow_color": "#c98a8e"}],
		["Smoky", {"shadow": "smoky", "shadow_color": "#4a4a5e", "liner": "classic"}],
		["Cut crease", {"shadow": "cut_crease", "shadow_color": "#7a5aa8", "shadow_color2": "#e0c090"}],
		["Halo + shimmer", {"shadow": "halo", "shadow_color": "#b88a6a", "shadow_color2": "#e0c090", "shimmer": 0.8}],
		["Outer V", {"shadow": "outer_v", "shadow_color": "#8a4a5a"}],
		["Gradient", {"shadow": "gradient", "shadow_color": "#a07ab8", "shadow_color2": "#e8a0c0"}],
		["Cat liner", {"liner": "cat", "lashes": "winged", "liner_thick": 0.8}],
		["Puppy liner", {"liner": "puppy", "lashes": "doll", "eye_shape": "downturned"}],
		["Red gloss", {"lip_color": "#d03a3a", "lip_amt": 0.9, "lip_gloss": 0.95}],
		["Berry ombré", {"lip_color": "#9e3f5e", "lip_amt": 0.8, "lip_style": "ombre", "lip_gloss": 0.4}],
		["Sun-kissed", {"blush": "sunkissed", "blush_amt": 0.9, "freckles": "nose", "freckle_amt": 0.8}],
		["Freckles + draped", {"freckles": "full", "blush": "draped", "blush_amt": 0.8}],
		["Hearts", {"paint": "hearts", "paint_color": "#e88aa0"}],
		["Star pupils", {"pupil_style": "star", "eye_color2": "#3d72b8", "pupil": 0.7}],
		["Sparkle", {"paint": "sparkle", "paint_color": "#f0c83a", "shadow": "soft", "shimmer": 1.0}],
	]
	var looks := []
	var labels := []
	for v in V:
		var a := _look(base, "rosebud", v[1], hair)
		a.face.shadow = v[1].get("shadow", "none")
		looks.append(a)
		labels.append(v[0])
	await _grid(looks, labels, 5, 0.46, out + "_makeup.png", 1.32)
	# eye shapes + brows sheet
	looks = []
	labels = []
	var shapes := FaceStyle.option_ids("eye_shape")
	var brows := FaceStyle.option_ids("brow")
	for i in 8:
		looks.append(_look(base, "clover", {"eye_shape": shapes[i], "brow": brows[i], "freckles": "none"}, hair))
		labels.append("%s / %s brow" % [shapes[i], brows[i]])
	await _grid(looks, labels, 4, 0.5, out + "_eyes.png", 1.12)

func _sheet_close() -> void:
	var base := CharacterModel.default_appearance()
	var hairs := _hairs()
	var looks := [_look(base, "rosebud", {}, hairs[0] if hairs.size() > 0 else ""), _look(base, "maple", {}, hairs[1 % maxi(hairs.size(), 1)] if hairs.size() > 0 else ""),
		_look(base, "willow", {}, hairs[2 % maxi(hairs.size(), 1)] if hairs.size() > 0 else "")]
	looks[1].hair_color = "#2a2321"
	looks[2].hair_color = "#2a2321"
	await _grid(looks, ["Rosebud", "Maple", "Willow"], 3, 0.36, out + "_close.png", 0.42)
