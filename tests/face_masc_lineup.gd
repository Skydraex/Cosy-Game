extends Node3D
## Face Artist (SPEC v25, AD round 77): masculine face kit lineup, Forward+.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 520x640 \
##     res://tests/face_masc_lineup.tscn -- --out=/tmp/fm/r78
## Writes <out>_masc.png      rows: short hair / long hair / options (stubble, makeup); cols: slim, sturdy, elder x front, 3/4
##        <out>_vs_fem.png    rows: feminine / masculine; cols: slim, sturdy, elder (front + 3/4), same hair colour per build
##        <out>_villagers.png Brann, Fennick, Barnaby (their villagers.json looks, masculine bodies): front + 3/4 close-ups
##        <out>_gameplay.png  8 m gameplay distance: masculine slim / sturdy / elder + the three villagers (front, then 3/4)
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
var out := "/tmp/fm/r78"
var cam: Camera3D
var slot := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	get_tree().create_timer(1500.0).timeout.connect(get_tree().quit)      # watchdog: never hold a queue slot
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("cfdde6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 28, 0)
	key.light_color = Color("ffe2b8")
	key.light_energy = 1.2
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, -150, 0)
	fill.light_color = Color("b7a9d6")
	fill.light_energy = 0.45
	add_child(fill)
	cam = Camera3D.new()
	cam.fov = 24
	add_child(cam)
	var builds := ["slim", "sturdy", "elder"]
	var hair_col := {"slim": "#4b3024", "sturdy": "#2a2321", "elder": "#9a9a9e"}
	var short := {"slim": "ca_hk_tousled_crop", "sturdy": "ca_hk_side_part", "elder": "ca_hk_swept_undercut"}
	var skins := {"slim": "#f2cca8", "sturdy": "#c08b62", "elder": "#e2b08f"}
	# ---- masculine sheet
	var rows: Array = []
	for row in 3:
		var tiles: Array = []
		for b in builds:
			var a := _masc(b, skins[b], hair_col[b])
			a.hair = short[b] if row != 1 else "ca_hk_long_waves"
			if row == 2:
				var opt: Dictionary = {"slim": {"stubble": "shadow", "stubble_amt": 0.7}, "sturdy": {"stubble": "full", "stubble_amt": 0.6},
					"elder": {"liner": "classic", "lip_amt": 0.45, "lip_color": "#b87462", "shadow": "soft", "shadow_color": "#8e6a5a", "shadow_amt": 0.6}}[b]
				for k in opt: a.face[k] = opt[k]
				a.face = FaceStyle.sanitize(a.face)
			tiles += await _shots(a)
		rows.append(tiles)
	_sheet(rows, out + "_masc.png")
	# ---- feminine vs masculine
	var cmp: Array = []
	for fem in [true, false]:
		var tiles: Array = []
		for b in builds:
			var a: Dictionary
			if fem:
				a = CharacterModel.default_appearance()
				a.body = b
				a.skin = skins[b]
				a.hair_color = hair_col[b]
				a.hair = {"slim": "ca_hk_long_waves", "sturdy": "ca_hk_messy_bun", "elder": "ca_hk_bob_fringe"}[b]
			else:
				a = _masc(b, skins[b], hair_col[b])
				a.hair = short[b]
			tiles += await _shots(a)
		cmp.append(tiles)
	_sheet(cmp, out + "_vs_fem.png")
	# ---- male villagers (their own looks from villagers.json; no face{} -> the masculine default face)
	var vil: Array = []
	var vtiles: Array = []
	var looks := _villager_looks(["brann", "fennick", "barnaby"])
	for v in looks: vtiles += await _shots(v)
	vil.append(vtiles)
	_sheet(vil, out + "_villagers.png")
	# ---- gameplay distance (8 m, slightly above, like the follow camera)
	var gp: Array = []
	for ang in [0.0, 35.0]:
		var row: Array = []
		for b in builds:
			var a := _masc(b, skins[b], hair_col[b])
			a.hair = short[b]
			row.append(await _far(a, ang))
		for v in looks: row.append(await _far(v, ang))
		gp.append(row)
	_sheet(gp, out + "_gameplay.png")
	get_tree().quit()

func _villager_looks(ids: Array) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://src/story/data/villagers.json"))
	var vs: Array = d.get("villagers", []) if d is Dictionary else d
	var res: Array = []
	for id in ids:
		for v in vs:
			if v is Dictionary and String(v.get("id", "")) == id:
				res.append((v.get("look", {}) as Dictionary).get("appearance", {}).duplicate(true))
	return res

func _far(a: Dictionary, ang: float) -> Image:
	var m := CharacterModel.new()
	m.secondary_motion = false
	add_child(m)
	slot += 1
	m.position = Vector3(slot * 6.0, 0, 0)
	m.set_appearance(a)
	await get_tree().create_timer(0.9).timeout
	m.set("_blink_t", 4.0)
	var tgt := m.global_position + Vector3(0, 1.1, 0)
	var dir := Vector3(sin(deg_to_rad(ang)), 0.35, cos(deg_to_rad(ang))).normalized()
	cam.look_at_from_position(tgt + dir * 8.0, tgt)
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	m.queue_free()
	return img

func _masc(b: String, skin: String, hc: String) -> Dictionary:
	var a := CharacterModel.default_appearance()
	a.body = b
	a = BodyTypes.switch_type(a, BodyTypes.MASC)         # what the creator does: untouched face -> masculine default (Cedar face)
	a.skin = skin
	a.hair_color = hc
	a.hat = "none"
	return a

## front + 3/4 head shots of one look (each character gets its own spot so nothing else is in frame)
func _shots(a: Dictionary) -> Array:
	var m := CharacterModel.new()
	m.secondary_motion = false
	add_child(m)
	slot += 1
	m.position = Vector3(slot * 4.0, 0, 0)
	m.set_appearance(a)
	await get_tree().create_timer(0.9).timeout
	m.set("_blink_t", 4.0)
	var sk: Skeleton3D = m.skeleton
	var hp := m.global_position + Vector3(0, 1.62, 0)
	if sk:
		var hi := sk.find_bone("Head")
		if hi >= 0: hp = sk.global_transform * sk.get_bone_global_pose(hi).origin + Vector3(0, 0.07, 0)
	var out_imgs: Array = []
	for ang in [0.0, 35.0]:
		var dir := Vector3(sin(deg_to_rad(ang)), 0.05, cos(deg_to_rad(ang))).normalized()
		cam.look_at_from_position(hp + dir * 1.25, hp)
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		out_imgs.append(get_viewport().get_texture().get_image())
	m.queue_free()
	print("[facemasc] ", a.body, " ", a.hair, " ", JSON.stringify(a.face).left(160))
	return out_imgs

func _sheet(rows: Array, path: String) -> void:
	var w: int = rows[0][0].get_width()
	var h: int = rows[0][0].get_height()
	var cols := 0
	for r in rows: cols = maxi(cols, r.size())
	var sheet := Image.create(w * cols, h * rows.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("f3e6d2"))
	for ri in rows.size():
		for ci in rows[ri].size():
			var im: Image = rows[ri][ci]
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(ci * w, ri * h))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	sheet.save_png(path)
	print("[facemasc] wrote ", path)
