extends Node3D
## Face customisation review sheets + logic checks (facecustom). Run (renders need a display):
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##     res://tests/face_custom_sheet.tscn -- --out=/tmp/facecustom
## Writes <out>_presets.png (8 presets), _mk_eyes / _mk_lips / _shapes / _skin / _hair (variant sheets), _close (3 close-ups), _ui_face / _ui_makeup.

const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")   # facecustom (preload: no class-cache dependency)
var out := "/tmp/facecustom"
var cam: Camera3D
var holder: Node3D
var fails := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	_logic_checks()
	if "--build-only" in OS.get_cmdline_user_args():      # headless-safe: build characters, count nothing but engine errors in the log
		for b in ["slim", "soft"]:
			var m := CharacterModel.new()
			add_child(m)
			var a := FaceStyle.with_preset(CharacterModel.default_appearance(), "maple")
			a.body = b
			a.face.hair_pattern = "ombre"
			m.set_appearance(a)
		await get_tree().create_timer(0.5).timeout
		print("[facecustom] build-only done, fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
		return
	_stage()
	await _check_binding()
	if "--bind-only" in OS.get_cmdline_user_args():
		print("[facecustom] bind-only done, fails=%d" % fails)
		get_tree().quit(1 if fails > 0 else 0)
		return
	await _sheet_presets()
	# _sheet_kit(): bare kit head, superseded now that CharacterModel loads the kit head itself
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

## P1 guard (owner playtest: face on the floor): after styling, every head-region mesh must still be skinned to the character's
## skeleton with every bind resolving to a real bone, keep its surfaces, and sit at head height. Also renders all bodies.
func _check_binding() -> void:
	var CharArt = load("res://assets/custom/characters/v2/charart_v2.gd")
	for kit in [false, true]:                     # old body head, then the eye/face kit head (P1: face fell to the floor)
		CharArt.use_face_kit = kit
		await _bodies(kit)
	CharArt.use_face_kit = false                  # leave the switch as main has it

func _bodies(kit: bool) -> void:
	var looks := []
	var labels := []
	for b in ["slim", "sturdy", "elder", "child"]:
		var a := FaceStyle.with_preset(CharacterModel.default_appearance(), "rosebud")
		a.body = b
		a.hat = "none"
		looks.append(a)
		labels.append(b)
	await _grid(looks, labels, 4, 0.34, out + ("_bodies_kit.png" if kit else "_bodies.png"), 0.80)
	for m in holder.get_children():
		if not (m is CharacterModel): continue
		var body := String(m.get_appearance().get("body", "?"))
		var heads := 0
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var nm := String(mi.name)
			var is_head: bool = nm == "Head" or nm == "HeadKit" or nm == "Body_Head"
			if not (is_head or nm.begins_with("Lips") or nm.begins_with("Brow") or nm.begins_with("Lid") or nm.begins_with("Eye")): continue
			if is_head: heads += 1
			var ok := mi.mesh != null and mi.mesh.get_surface_count() > 0 and mi.skin != null and not mi.skeleton.is_empty()
			var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
			ok = ok and sk != null
			var bad := ""
			if ok:
				for i in mi.skin.get_bind_count():
					var bn := String(mi.skin.get_bind_name(i))
					if bn != "" and sk.find_bone(bn) < 0: bad = bn
			# P1: the head must also still sit at head height, not collapsed to the origin at the feet
			var at_head := false
			if ok:
				var aabb := mi.get_aabb()
				at_head = (mi.global_transform * aabb.get_center()).y - m.global_position.y > 0.8
			_check(ok and bad == "" and at_head, "%s %s/%s skinned, surfaces > 0, binds resolve, at head height%s" % ["kit" if kit else "old", body, nm, "" if bad == "" else " (missing bone " + bad + ")"])
		_check(heads == 1, "%s %s has exactly one head mesh" % ["kit" if kit else "old", body])

func _hairs() -> Array:
	for c in CharacterModel.get_options().categories:
		if c.id == "hair": return c.options.map(func(o): return o.id)
	return []

## Lay out looks in a grid of heads; returns after the shot is saved.
func _grid(looks: Array, labels: Array, cols: int, cell: float, path: String, size: float, row_h: float = 0.0) -> void:
	if row_h <= 0.0: row_h = cell
	if holder: holder.queue_free()
	holder = Node3D.new()
	add_child(holder)
	var rows := int(ceil(looks.size() / float(cols)))
	var models := []
	for i in looks.size():
		var m := CharacterModel.new()
		m.secondary_motion = false
		m.allow_child = true          # sheet heads use the villager path, so the child build stays covered (players: no child)
		holder.add_child(m)
		m.set_appearance(looks[i])
		var r := i / cols
		var c := i % cols
		m.position = Vector3((c - (cols - 1) / 2.0) * cell, -r * row_h, r * 0.7)
		models.append(m)
	await get_tree().create_timer(0.3).timeout
	var eye_y: float = models[0].head_position().y - models[0].position.y + 0.09
	for i in models.size():
		var l := Label3D.new()
		l.text = labels[i]
		l.font_size = 40
		l.pixel_size = 0.0023 * cell * minf(1.0, 17.0 / maxf(String(labels[i]).length(), 1.0))
		l.no_depth_test = true
		l.modulate = Color("4a3426")
		l.outline_size = 14
		l.outline_modulate = Color("fff6e6")
		l.render_priority = 10
		l.position = Vector3(models[i].position.x, models[i].position.y + eye_y - maxf(cell * 0.56, 0.165) - 0.06, 3.0)
		holder.add_child(l)
	cam.size = size
	cam.position = Vector3(0, eye_y - (rows - 1) * row_h * 0.5 - 0.03, 6)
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
	await _grid(looks, labels, 4, 0.34, out + "_presets.png", 0.97, 0.42)

## The same 8 presets on the eye/face KIT head (kits/face + kits/eyes GLBs, kit hair), i.e. the path the new head uses.
func _sheet_kit() -> void:
	var fp := "res://assets/custom/characters/v2/kits/face/face_soft.glb"
	var ep := "res://assets/custom/characters/v2/kits/eyes/eyes_soft.glb"
	if not (ResourceLoader.exists(fp) and ResourceLoader.exists(ep)):
		print("[facecustom] kit head not found, skipped")
		return
	if holder: holder.queue_free()
	holder = Node3D.new()
	add_child(holder)
	var HairKit = load("res://assets/custom/characters/v2/kits/hair/hair_kit.gd")
	var styles := ["long_waves", "long_curls", "messy_bun", "bob_fringe", "braided_pigtails", "shoulder_straight", "curly_crop", "long_waves"]
	var hc := ["#7a4a2c", "#2a2321", "#3a2a24", "#2a2321", "#a0472a", "#4b3024", "#2a2321", "#c8c8cc"]
	var base := CharacterModel.default_appearance()
	var cell := 0.34
	var row_h := 0.42
	for i in FaceStyle.PRESETS.size():
		var p: Dictionary = FaceStyle.PRESETS[i]
		var root := Node3D.new()
		holder.add_child(root)
		root.add_child((load(fp) as PackedScene).instantiate())
		root.add_child((load(ep) as PackedScene).instantiate())
		var a := _look(base, p.id, {}, "")
		a.hair_color = hc[i]
		var hp: String = HairKit.path_for(styles[i], "soft", false) if HairKit else ""
		if hp != "" and ResourceLoader.exists(hp):
			var hn: Node = (load(hp) as PackedScene).instantiate()
			root.add_child(hn)
			HairKit.apply(hn, Color.html(hc[i]))
		FaceStyle.apply(root, a)
		var r := i / 4
		var c := i % 4
		root.position = Vector3((c - 1.5) * cell, -r * row_h, r * 0.7)
		var l := Label3D.new()
		l.text = p.label
		l.font_size = 40
		l.pixel_size = 0.0023 * cell
		l.modulate = Color("4a3426")
		l.outline_size = 14
		l.outline_modulate = Color("fff6e6")
		l.no_depth_test = true
		l.render_priority = 10
		l.position = Vector3(root.position.x, root.position.y + 1.64 - 0.215, 3.0)
		holder.add_child(l)
	cam.size = 0.97
	cam.position = Vector3(0, 1.64 - row_h * 0.5 - 0.03, 6)
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "_kit.png")
	print("[facecustom] saved ", out + "_kit.png")

func _variants(V: Array, preset: String, hair: String, cols: int, cell: float, size: float, path: String, row_h: float = 0.0) -> void:
	var base := CharacterModel.default_appearance()
	base.hair_color = "#4b3024"
	var looks := []
	var labels := []
	for v in V:
		var a := _look(base, preset, v[1], hair)
		for k in ["skin", "eye_color", "hair_color"]:
			if v[1].has("_" + k): a[k] = v[1]["_" + k]
		a.face.erase("_skin"); a.face.erase("_eye_color"); a.face.erase("_hair_color")
		looks.append(a)
		labels.append(v[0])
	await _grid(looks, labels, cols, cell, path, size, row_h)

func _sheet_makeup() -> void:
	var hairs := _hairs()
	var hair: String = hairs[0] if not hairs.is_empty() else ""
	var off := {"shadow": "none", "liner": "tight", "lip_amt": 0.0, "lashes": "natural", "shimmer": 0.0, "shadow_amt": 0.7, "blush_amt": 0.6}
	var E := [   # eyes: shadow styles, liner, lashes
		["Soft wash", {"shadow": "soft", "shadow_color": "#c98a8e", "shadow_amt": 0.7}],
		["Winged (outer V)", {"shadow": "outer_v", "shadow_color": "#8a4a5a", "shadow_amt": 0.7, "liner": "soft_wing"}],
		["Smoky", {"shadow": "smoky", "shadow_color": "#4a4a5e", "shadow_amt": 0.7, "liner": "classic"}],
		["Sparkle", {"shadow": "halo", "shadow_color": "#b88a6a", "shadow_color2": "#e0c090", "shimmer": 1.0, "shadow_amt": 0.7}],
		["Gradient", {"shadow": "gradient", "shadow_color": "#a07ab8", "shadow_color2": "#e8a0c0", "shadow_amt": 0.7}],
		["Liner: none", {"liner": "none", "lashes": "none"}],
		["Liner: thin", {"liner": "tight"}],
		["Liner: wing", {"liner": "soft_wing", "lashes": "winged"}],
		["Liner: cat + bold lash", {"liner": "cat", "lashes": "bold", "liner_thick": 0.8}],
		["Doll lash, navy liner", {"liner": "classic", "liner_color": "#2e3a5e", "lashes": "doll"}],
	]
	var L := [   # lips, blush, freckles, marks, eyes
		["Petal gloss", {"lip_color": "#f2a0b8", "lip_amt": 0.8, "lip_gloss": 0.95}],
		["Poppy red satin", {"lip_color": "#d03a3a", "lip_amt": 0.9, "lip_gloss": 0.5}],
		["Berry matte", {"lip_color": "#9e3f5e", "lip_amt": 0.85, "lip_gloss": 0.05}],
		["Coral blotted", {"lip_color": "#f08070", "lip_amt": 0.8, "lip_style": "blotted", "lip_gloss": 0.6}],
		["Draped blush", {"blush": "draped", "blush_color": "#e07a70", "blush_amt": 0.9}],
		["Sun-kissed + freckles", {"blush": "sunkissed", "blush_amt": 0.9, "freckles": "cheeks", "freckle_amt": 0.9}],
		["Full freckles", {"freckles": "full", "freckle_amt": 1.0}],
		["Beauty mark", {"mark": "cheek", "lip_color": "#c98472", "lip_amt": 0.6}],
		["Heterochromia", {"eye_color2": "#3f8a4e", "pupil": 0.35}],
		["Lined clay + draped", {"lip_color": "#a2604e", "lip_amt": 0.85, "lip_style": "lined", "blush": "draped", "blush_amt": 0.8}],
	]
	for v in E + L:
		for k in off:
			if not v[1].has(k): v[1][k] = off[k]
	await _variants(E, "rosebud", hair, 5, 0.29, 0.84, out + "_mk_eyes.png", 0.41)
	await _variants(L, "rosebud", hair, 5, 0.29, 0.84, out + "_mk_lips.png", 0.41)
	# eye shapes + brows
	var S := []
	var shapes := FaceStyle.option_ids("eye_shape")
	var brows := FaceStyle.option_ids("brow")
	var lashes := FaceStyle.option_ids("lashes")
	for i in 10:
		S.append(["%s eye / %s brow / %s lash" % [shapes[i % shapes.size()], brows[i], lashes[i % 7]],
			{"eye_shape": shapes[i % shapes.size()], "brow": brows[i], "lashes": lashes[i % 7], "freckles": "none", "liner": "tight"}])
	await _variants(S, "clover", hair, 5, 0.29, 0.84, out + "_shapes.png", 0.41)
	# skin tones under the warm key / lavender fill (every 2nd of the 30 + last) and two-tone hair
	var T := []
	for i in range(0, FaceStyle.SKIN_TONES.size(), 2):
		T.append([FaceStyle.SKIN_TONES[i][1], {"_skin": FaceStyle.SKIN_TONES[i][0], "blush_color": "", "lip_amt": 0.0, "shadow": "none"}])
	T.append([FaceStyle.SKIN_TONES[29][1], {"_skin": FaceStyle.SKIN_TONES[29][0], "blush_color": "", "lip_amt": 0.0, "shadow": "none"}])
	await _variants(T, "clover", hair, 8, 0.215, 0.98, out + "_skin.png", 0.40)
	var long_hair: String = hair
	var H := [
		["Ombré tips", {"hair_pattern": "ombre", "hair_color2": "#f4b8c8", "_hair_color": "#5e3a26"}],
		["Dark roots", {"hair_pattern": "roots", "hair_color2": "#3a2a24", "_hair_color": "#f0d898"}],
		["Ombré soft", {"hair_pattern": "ombre", "hair_color2": "#a8e0d8", "_hair_color": "#2f4170", "hair_blend": 1.0}],
		["One colour", {"hair_pattern": "none", "_hair_color": "#b8502a"}],
	]
	await _variants(H, "sunny", long_hair, 4, 0.42, 0.95, out + "_hair.png")

func _sheet_close() -> void:
	var base := CharacterModel.default_appearance()
	var hairs := _hairs()
	var looks := [_look(base, "rosebud", {}, hairs[0] if hairs.size() > 0 else ""), _look(base, "maple", {}, hairs[1 % maxi(hairs.size(), 1)] if hairs.size() > 0 else ""),
		_look(base, "willow", {}, hairs[2 % maxi(hairs.size(), 1)] if hairs.size() > 0 else "")]
	looks[1].hair_color = "#2a2321"
	looks[2].hair_color = "#2a2321"
	await _grid(looks, ["Rosebud", "Maple", "Willow"], 3, 0.36, out + "_close.png", 0.42)
	await _ui_check()

## Creator smoke test: build the editor, open the Face / Makeup tabs, screenshot one.
func _ui_check() -> void:
	if holder: holder.queue_free()
	holder = null
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("f3e6d2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var ed := UiCharacterEditor.new("wardrobe")
	ed.appearance = FaceStyle.with_preset(CharacterModel.default_appearance(), "rosebud")
	ed.set_anchors_preset(Control.PRESET_FULL_RECT)
	ed.offset_left = 40; ed.offset_top = 30; ed.offset_right = -40; ed.offset_bottom = -30
	layer.add_child(ed)
	await get_tree().create_timer(0.5).timeout
	for tab in ["makeup", "face"]:
		ed._select_tab(tab)
		await get_tree().create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "_ui_" + tab + ".png")
		print("[facecustom] saved ui ", tab)
	_check(ed.appearance.has("face") and ed._current_tab == "face", "creator Face/Makeup tabs build")
