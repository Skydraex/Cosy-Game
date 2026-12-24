extends Node3D
## SPEC v30 review frames (Emotes team), Forward+:
##   xvfb-run -a tools/godot.sh --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus \
##       --resolution 1280x720 --fixed-fps 30 res://tests/emote_shots.tscn -- --out=/tmp/emoteshots [--only=emote_point,...]
## Writes: strip_<clip>.png (4 moments x the builds side by side), stickers_a/b.png (pop, bob, fade), wheel_1/2.png,
## editor.png, and contact sheets emotes_sheet_1/2.png. Quits by itself.

const EmoteDB := preload("res://src/emotes/emote_db.gd")
const Sticker := preload("res://src/emotes/emote_sticker.gd")
const WheelUi := preload("res://src/emotes/ui/emote_wheel_ui.gd")
const EditorView := preload("res://src/emotes/ui/emote_editor_view.gd")
const Manager := preload("res://src/emotes/emote_manager.gd")

const AT := [0.3, 0.55]
const SPACING := 9.0
var out := "/tmp/emoteshots"
var only: Array = []
var models: Array = []
var BUILDS_USED: Array = []
var heart_checked: Dictionary = {}
var cam: Camera3D
var strips: Array = []
var gifs := false            # --gifs: every 2nd frame of every clip on each body -> <out>/gif/<clip>/<build>_f###.png

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		if a == "--gifs": gifs = true
	DirAccess.make_dir_recursive_absolute(out)
	GameState.profile = {"name": "", "appearance": CharacterModel.default_appearance()}
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("cfe3ef")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.84, 0.8)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("9fbf7c")
	g.material_override = gm
	add_child(g)
	cam = Camera3D.new()
	cam.fov = 32
	add_child(cam)
	var builds := ["slim", "sturdy", "elder"]
	if gifs: builds = ["slim"]
	if "slim_m" in CharacterModel.V2_BUILDS: builds.append("slim_m")
	var BT = load("res://assets/custom/characters/v2/body_types.gd") if ResourceLoader.exists("res://assets/custom/characters/v2/body_types.gd") else null
	for i in builds.size():
		var m := CharacterModel.new()
		add_child(m)
		var app := CharacterModel.default_appearance()
		if app.has("body"): app["body"] = builds[i]
		if String(builds[i]).ends_with("_m"):
			# AD round 81: a visibly masculine figure - short hair, masculine face preset, a plain top
			app["hair"] = "ca_hk_tousled_crop"
			if BT: app = BT.with_face_preset(app, "m_cedar")
			app["body"] = builds[i]
		m.set_appearance(app)
		m.position = Vector3(i * SPACING, 0, 0)          # one figure per tile: far apart, the camera visits each
		BUILDS_USED.append(builds[i])
		m.rotation_degrees.y = -14.0
		models.append(m)
	_frame_cam(false)
	await _frames(20)
	if gifs:
		await _gif_frames()
		print("[emoteshots] done -> ", out)
		get_tree().quit(0)
		return
	for em in EmoteDB.all("anim"):
		var clip := EmoteDB.clip_for(String(em.id))
		if String(em.id) == "sit": clip = "hv/sit_ground_idle"
		if clip == "" or (not only.is_empty() and not clip.get_file() in only): continue
		await _strip(String(em.id), clip, bool(em.loop))
	if only.is_empty():
		_sheet(strips.slice(0, 8), "emotes_sheet_1")
		_sheet(strips.slice(8), "emotes_sheet_2")
		await _sticker_shots()
		await _ui_shots()
	print("[emoteshots] done -> ", out)
	get_tree().quit(0)

## AD rounds 78 + 81: one figure per tile; waist-up for the hand emotes, full body for the ground sit.
func _frame_cam(full: bool, i := 0) -> void:
	var x := float(i) * SPACING
	if full:
		cam.fov = 30
		cam.position = Vector3(x + 0.5, 1.1, 3.4)
		cam.look_at(Vector3(x, 0.55, 0))
	else:
		cam.fov = 30
		cam.position = Vector3(x + 0.3, 1.45, 2.6)
		cam.look_at(Vector3(x, 1.2, 0))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _strip(id: String, clip: String, loop: bool) -> void:
	var length := CharacterModel.anim_length(clip)
	var clips: Array = []
	for i in models.size():
		var c := clip
		if id != "sit" and i == models.size() - 1 and "slim_m" in CharacterModel.V2_BUILDS: c = EmoteDB.clip_for(id, true)
		clips.append(c)
		models[i].play(c, loop)
	var shots: Array = []
	var t := 0.0
	var speed := 2.0
	for m in models: m.set_action_speed(speed)
	for f in AT:
		var target: float = float(f) * length
		while t + speed / 30.0 <= target:
			await get_tree().process_frame
			t += speed / 30.0
			for i in models.size(): Manager.apply_face(models[i], String(clips[i]), t, length, loop)
		for m in models: m.set_action_speed(0.0)          # freeze while the camera visits each figure
		for i in models.size():
			_frame_cam(id == "sit", i)
			Manager.apply_face(models[i], String(clips[i]), t, length, loop)
			await _frames(2)
			var img: Image = await _grab()
			var w := img.get_width()
			var h := img.get_height()
			var crop := img.get_region(Rect2i(int(w * 0.25), 0, int(w * 0.5), h))
			crop.resize(int(crop.get_width() * 0.5), int(crop.get_height() * 0.5), Image.INTERPOLATE_LANCZOS)
			shots.append(crop)
		for m in models: m.set_action_speed(speed)
	for m in models: m.set_action_speed(1.0)
	var sw: int = shots[0].get_width()
	var sh: int = shots[0].get_height()
	var strip := Image.create(sw * shots.size() + 6 * (shots.size() - 1), sh + 30, false, Image.FORMAT_RGB8)
	strip.fill(Color("3f2d21"))
	for i in shots.size():
		strip.blit_rect(shots[i], Rect2i(0, 0, sw, sh), Vector2i(i * (sw + 6), 30))
	_label(strip, "%s  (%s, %.1f s%s)" % [String(EmoteDB.get_emote(id).get("name", id)), clip, length, ", loop" if loop else ""])
	strip.save_png("%s/strip_%s.png" % [out, id])
	strips.append(strip)
	for m in models: m.play_locomotion()
	await _frames(8)

## P69 review: motion frames on the dressed in-game characters with the face kit on (Forward+). Every 2nd frame of each
## clip, one figure per tile (waist-up; full body for the sit), for GIFs assembled outside the engine.
func _gif_frames() -> void:
	# AD round 85: ONE character per clip (slim; the masculine "_m" variants on masculine slim), each frame = a close-up
	# panel (waist-up, full body for the sit) + a gameplay-camera panel (about 7 m away, above, 3/4), 540 x 720 each.
	var clips: Array = []
	for em in EmoteDB.all("anim"):
		var id := String(em.id)
		if id == "sit":
			clips.append(["sit_down", "hv/sit_ground_down", false, 0])
			clips.append(["sit_idle", "hv/sit_ground_idle", true, 0])
		else:
			clips.append([id, EmoteDB.clip_for(id), bool(em.loop), 0])
			var mc := EmoteDB.clip_for(id, true)
			if models.size() > 1 and mc != EmoteDB.clip_for(id): clips.append([id + "_m", mc, bool(em.loop), 1])
	for cdef in clips:
		var id: String = cdef[0]
		if not only.is_empty() and not id in only: continue
		var m = models[int(cdef[3])]
		m.rotation_degrees.y = 0.0 if id.begins_with("heart") else -14.0
		var x: float = m.position.x
		var full := id.begins_with("sit")
		m.play(String(cdef[1]), bool(cdef[2]))
		m.set_action_speed(0.0)
		var length := CharacterModel.anim_length(String(cdef[1]))
		if bool(cdef[2]): length = minf(length, 3.2)
		DirAccess.make_dir_recursive_absolute("%s/gif/%s" % [out, id])
		var t := 0.0
		var k := 0
		while t <= length + 0.001:
			Manager.apply_face(m, String(cdef[1]), t, length, bool(cdef[2]))
			var panels: Array = []
			for view in 2:
				if view == 0:
					cam.fov = 30
					if full:
						cam.position = Vector3(x + 0.7, 1.25, 4.8)
						cam.look_at(Vector3(x, 0.8, 0))
					else:
						# AD r89: raised-hand emotes pulled back ~15 % so the hands stay in frame
						var back := 1.15 if id in ["cheer", "heart", "heart_m", "yawn"] else 1.0
						cam.position = Vector3(x + 0.35 * back, 1.45 + 0.08 * (back - 1.0) * 6.0, 2.3 * back)
						cam.look_at(Vector3(x, 1.18 + 0.12 * (back - 1.0) * 6.0, 0))
						if id.begins_with("heart"):   # r96: square to the heart - straight in front of her, chest height
							cam.position = Vector3(x, 1.32, 2.4)
							cam.look_at(Vector3(x, 1.22, 0))
						if id == "point":      # AD r91: wide enough that the pointing hand (to her right = screen left) stays in frame
							cam.position = Vector3(x - 0.15, 1.40, 3.2)
							cam.look_at(Vector3(x - 0.28, 1.15, 0))
				else:
					cam.fov = 50
					cam.position = Vector3(x + 3.6, 3.4, 5.8)
					cam.look_at(Vector3(x, 1.0, 0))
				await _frames(1)
				var img: Image = await _grab()
				panels.append(img.get_region(Rect2i(int((img.get_width() - 540) / 2), 0, 540, mini(720, img.get_height()))))
				if view == 0 and id.begins_with("heart") and t >= 0.6 and t <= 1.0 and not heart_checked.has(id):
					heart_checked[id] = true
					_heart_pixel_check(id, m, img)
			var o := Image.create(1084, panels[0].get_height(), false, Image.FORMAT_RGB8)
			o.fill(Color("3f2d21"))
			o.blit_rect(panels[0], Rect2i(0, 0, 540, panels[0].get_height()), Vector2i(0, 0))
			o.blit_rect(panels[1], Rect2i(0, 0, 540, panels[1].get_height()), Vector2i(544, 0))
			o.save_jpg("%s/gif/%s/f%03d.jpg" % [out, id, k], 0.9)
			m.set_action_speed(1.0)
			await _frames(3)
			m.set_action_speed(0.0)
			t += 3.0 / 30.0
			k += 1
		m.set_action_speed(1.0)
		m.play_locomotion()
		await _frames(8)

## r96: the heart must have an OPEN centre. Project the point midway between the meeting index tips and the meeting
## thumb tips into the close-up frame and sample a small patch: it must not be skin (the hands), i.e. something
## behind the heart shows through. Prints [heartcheck] PASS/FAIL (+ saves the patch location).
func _heart_pixel_check(id: String, m, img: Image) -> void:
	var sk: Skeleton3D = m.skeleton
	var gp := func(n: String) -> Vector3:
		var i := sk.find_bone(n)
		return sk.global_transform * sk.get_bone_global_pose(i).origin
	var tip := func(fin: String, side: String) -> Vector3:
		var d: Vector3 = gp.call(side + fin + "Distal")
		var q: Vector3 = gp.call(side + fin + ("Proximal" if fin == "Thumb" else "Intermediate"))
		return d + (d - q) * 0.8
	var top: Vector3 = (tip.call("Index", "Left") + tip.call("Index", "Right")) * 0.5
	var bot: Vector3 = (tip.call("Thumb", "Left") + tip.call("Thumb", "Right")) * 0.5
	# calibrate against the head attachment (a BoneAttachment3D, always where the head is drawn): the raw skeleton pose
	# maths came out ~0.25 m off in r96's first run
	var hb := sk.find_bone("Head")
	var corr: Vector3 = m.head_position() - sk.global_transform * sk.get_bone_global_pose(hb).origin
	top += corr
	bot += corr
	var c := (top + bot) * 0.5
	# unproject_position works in the viewport's own size (project window 1600x900), the grabbed image is the render
	# size (1280x720): scale between them
	var vp := get_viewport().get_visible_rect().size
	var k := Vector2(img.get_width() / vp.x, img.get_height() / vp.y)
	var px := cam.unproject_position(c) * k
	var skin := Color(String(m.get_appearance().get("skin", "#efbb92")))
	var skin_n := 0
	var n := 0
	for dy in range(-4, 5, 2):
		for dx in range(-4, 5, 2):
			var x := clampi(int(px.x) + dx, 0, img.get_width() - 1)
			var y := clampi(int(px.y) + dy, 0, img.get_height() - 1)
			var col := img.get_pixel(x, y)
			n += 1
			# skin under the scene lighting: same hue family, close in chroma; count near-matches
			if absf(col.h - skin.h) < 0.05 and absf(col.s - skin.s) < 0.18 and col.v > 0.35: skin_n += 1
	var ok := skin_n <= n / 4
	print("[heartcheck] %s %s centre pixel (%d,%d): %d/%d skin samples | index tips at %s, thumbs at %s, image %dx%d" % ["PASS" if ok else "FAIL", id, int(px.x), int(px.y), skin_n, n,
		str(cam.unproject_position(top) * k), str(cam.unproject_position(bot) * k), img.get_width(), img.get_height()])
	img.save_png("%s/heartcheck_%s.png" % [out, id])

## Tiny caption bar (no font rendering into Images: draw it as a cream band; the file name carries the clip name).
func _label(img: Image, _text: String) -> void:
	img.fill_rect(Rect2i(0, 0, img.get_width(), 30), Color("f3e7d0"))

func _sheet(list: Array, name: String) -> void:
	if list.is_empty(): return
	var w: int = (list[0] as Image).get_width()
	var h: int = (list[0] as Image).get_height()
	var sheet := Image.create(w, (h + 8) * list.size(), false, Image.FORMAT_RGB8)
	sheet.fill(Color("3f2d21"))
	for i in list.size():
		sheet.blit_rect(list[i], Rect2i(0, 0, w, h), Vector2i(0, i * (h + 8)))
	sheet.save_png("%s/%s.png" % [out, name])

func _sticker_shots() -> void:
	var ids: Array = []
	for e in EmoteDB.all("sticker"): ids.append(String(e.id))
	for half in 2:
		var group: Array = ids.slice(half * 5, half * 5 + 5)
		var anchors: Array = []
		for i in group.size():
			var a := Node3D.new()
			add_child(a)
			a.position = Vector3((i - 2) * 1.0, 0, -0.3)
			anchors.append(a)
			add_child(Sticker.make(a, String(group[i]), EmoteDB.sticker_texture(String(group[i]))))
		for m in models: m.visible = false
		cam.position = Vector3(0, 2.2, 5.0)
		cam.look_at(Vector3(0, 2.2, 0))
		var row: Array = []
		for t in [0.18, 0.9, 1.6, 2.2]:
			var n := int(round(t * 30.0)) - (0 if row.is_empty() else int(round([0.18, 0.9, 1.6, 2.2][row.size() - 1] * 30.0)))
			await _frames(maxi(1, n))
			var img: Image = await _grab()
			var crop := img.get_region(Rect2i(0, int(img.get_height() * 0.2), img.get_width(), int(img.get_height() * 0.6)))
			crop.resize(crop.get_width() / 2, crop.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			row.append(crop)
		var sw: int = row[0].get_width()
		var sh: int = row[0].get_height()
		var o := Image.create(sw, (sh + 6) * row.size(), false, Image.FORMAT_RGB8)
		o.fill(Color("3f2d21"))
		for i in row.size(): o.blit_rect(row[i], Rect2i(0, 0, sw, sh), Vector2i(0, i * (sh + 6)))
		o.save_png("%s/stickers_%s.png" % [out, "ab"[half]])
		for a in anchors: a.queue_free()
		await _frames(4)
	# in context: one sticker over a character, gameplay distance
	for m in models: m.visible = true
	cam.position = Vector3(1.5, 2.6, 6.5)
	cam.look_at(Vector3(0, 1.4, 0))
	var who := Node3D.new()
	add_child(who)
	who.position = models[0].position
	add_child(Sticker.make(who, "st_heart", EmoteDB.sticker_texture("st_heart")))
	var who2 := Node3D.new()
	add_child(who2)
	who2.position = models[0].position + Vector3(1.4, 0, -0.4)
	add_child(Sticker.make(who2, "st_come_here", EmoteDB.sticker_texture("st_come_here")))
	await _frames(24)
	(await _grab()).save_png("%s/stickers_context.png" % out)

func _ui_shots() -> void:
	cam.position = Vector3(0, 1.6, 6.0)
	cam.look_at(Vector3(0, 1.1, 0))
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	var w = WheelUi.new()
	layer.add_child(w)
	for wi in 2:
		w.show_wheel(wi)
		w.test_hover = 2 if wi == 0 else 0
		await _frames(14)
		(await _grab()).save_png("%s/wheel_%d.png" % [out, wi + 1])
	w.hide_wheel()
	var bg := PanelContainer.new()
	bg.theme = load("res://src/ui/theme/hearthvale_theme.tres") if ResourceLoader.exists("res://src/ui/theme/hearthvale_theme.tres") else null
	bg.add_theme_stylebox_override("panel", UiStyle.window_box())
	bg.position = Vector2(100, 60)
	bg.size = Vector2(1080, 600)
	layer.add_child(bg)
	var v: Control = EditorView.new()
	bg.add_child(v)
	await _frames(14)
	(await _grab()).save_png("%s/editor.png" % out)
