extends Node3D
## facecustom GATE for CharArtV2.use_face_kit (AD-approved kit head): creator on all four creator builds + the head in motion.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/face_kit_gate.tscn -- --out=/tmp/fc/gate
## Keys sheet tiles: neutral / blink / smile (CharacterModel + face layer) / blink on the raw kit GLBs (control).
## Writes <out>_creator_<build>.png (Face tab, preset applied), <out>_creator_makeup.png, <out>_motion_<n>.png, <out>_keys.png.
## Asserts: one skinned HeadKit per character, every head-region bind resolves, eye bones stay put relative to the Head bone while
## walking / running / turning, blink + smile keys exist and take a weight. Exit code 1 on any failure.
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
const BUILDS := ["slim", "sturdy", "elder"]          # player builds (owner, SPEC v15: no child player; children are NPCs)
const PRESETS := ["rosebud", "maple", "clover"]
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")
const MASC_BUILDS := ["slim_m", "sturdy_m", "elder_m"]   # SPEC v25 masculine bodies: masculine face kit (Face Artist)
var out := "/tmp/fc/gate"
var fails := 0
var cam: Camera3D

func _check(ok: bool, what: String) -> void:
	if ok: print("[gate] ok ", what)
	else:
		fails += 1
		push_error("[gate] FAIL " + what)

func _look(build: String, preset: String) -> Dictionary:
	var a := CharacterModel.default_appearance()
	a.body = build
	a.hair = "ca_hk_long_waves"
	a.hat = "none"
	a.eye_color = "#2e8049"
	if preset != "": a = BodyTypes.with_face_preset(a, preset) if preset.begins_with("m_") else FaceStyle.with_preset(a, preset)
	a.body = build
	if build == "child": a.face = FaceStyle.sanitize(a.face, true)
	return a

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	_check(load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit == true, "use_face_kit is ON by default")
	_check(String(CharacterModel.default_appearance().get("body", "")) == "slim", "new characters default to the slim build")
	var rnd_ok := true
	for i in 30:
		var ra := CharacterModel.random_appearance()
		if not String(ra.get("body", "")) in ["slim", "slim_m"] or CharacterModel.creator_hidden("hat", String(ra.get("hat", ""))): rnd_ok = false
	_check(rnd_ok, "random looks stay slim (feminine or masculine, SPEC v25) and never pick a hidden creator option")
	_no_child_player()
	_child_rules()
	await _lids()
	await _masc()
	await _creator()
	await _motion()
	print("[gate] done, fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ AD round 65: children, lid cover
## A villager-style model (NPC path: allow_child = true), e.g. a child villager like Pip.
func _npc(look: Dictionary) -> CharacterModel:
	var m := CharacterModel.new()
	m.secondary_motion = false
	m.allow_child = true
	add_child(m)
	m.set_appearance(look)
	return m

func _no_child_player() -> void:
	var offered := false
	for c in CharacterModel.get_options().categories:
		if c.id == "body":
			for o in c.options:
				if String(o.id) == "child": offered = true
	_check(not offered, "player body options offer no child build")
	var rnd := true
	for i in 40:
		if String(CharacterModel.random_appearance().get("body", "")) == "child": rnd = false
	_check(rnd, "random player looks are never a child")
	# an old save with a child player: migrates to slim, keeps hair / outfit / face where they exist on slim
	var opts := {}
	for c in CharacterModel.get_options().categories: opts[c.id] = c.options.map(func(o): return String(o.id))
	var old := CharacterModel.default_appearance()
	old.body = "child"
	if (opts.get("hair", []) as Array).size() > 1: old.hair = opts.hair[1]
	if (opts.get("top", []) as Array).size() > 1: old.top = opts.top[1]
	old.face = FaceStyle.default_face()
	old.face.eye_shape = "doe"
	old.face.brow = "rounded"
	var mig := CharacterModel.sanitize(old)
	_check(String(mig.body) == "slim" and String(mig.hair) == String(old.hair) and String(mig.top) == String(old.top) \
		and String(mig.face.eye_shape) == "doe" and String(mig.face.brow) == "rounded", "old child save migrates to slim, keeps hair / top / face")
	var pm := CharacterModel.new()                         # a player model (no allow_child) given a child look
	add_child(pm)
	pm.set_appearance(old)
	_check(String(pm.get_appearance().body) == "slim", "a player model never shows the child build")
	pm.queue_free()

func _no_makeup(f: Dictionary) -> bool:
	return f.shadow == "none" and float(f.shimmer) == 0.0 and f.liner == "none" and float(f.lip_amt) == 0.0 and f.paint == "none"

func _child_rules() -> void:
	_check(FaceStyle.EYE_KEYS.has("fc_low_lid") and float(FaceStyle.CHILD_EYE.fc_low_lid) > 0.0, "child lower-lid key is part of the face layer")
	var d := CharacterModel.default_appearance()
	d.body = "child"
	_check(_no_makeup(CharacterModel.sanitize(d, true).face), "NPC child default: no makeup")
	var all_ok := true
	for p in FaceStyle.PRESETS:
		var a := d.duplicate(true)
		a = FaceStyle.with_preset(a, p.id)
		if not _no_makeup(CharacterModel.sanitize(a, true).face): all_ok = false
	_check(all_ok, "every preset on an NPC child: no makeup")
	all_ok = true
	for i in 20:
		var a := d.duplicate(true)
		a.face = FaceStyle.random_face()
		if not _no_makeup(CharacterModel.sanitize(a, true).face): all_ok = false
	_check(all_ok, "random faces on an NPC child: no makeup")
	var v := {"body": "child", "face": FaceStyle.preset("maple").face}      # villager-style data with an adult face block
	_check(_no_makeup(CharacterModel.sanitize(v, true).face), "villager child data: no makeup")
	var own := d.duplicate(true)
	own.face = FaceStyle.default_face()
	own.face.child_makeup = true
	own.face.lip_amt = 0.5
	_check(float(CharacterModel.sanitize(own, true).face.lip_amt) == 0.5, "makeup set explicitly on an NPC child is kept")

## Upper-lid cover of the iris on every preset and every build (and the plain default).
func _lids() -> void:
	var worst := [1.0, 0.0]
	var bad := []
	for b in BUILDS + MASC_BUILDS + ["child"]:
		var pids: Array = [""] + (BodyTypes.MASC_PRESETS.map(func(p): return p.id) if String(b).ends_with("_m") else FaceStyle.PRESETS.map(func(p): return p.id))
		for pid in pids:
			var m := _npc(_look(b, pid))                       # child = villager (NPC) path; adults behave the same either way
			var c := FaceStyle.lid_cover(m, {"blink": float(m.get_meta("fc_blink_rest", 0.0))})
			worst = [minf(worst[0], c), maxf(worst[1], c)]
			var kid: bool = String(b) == "child"
			var lo: float = (FaceStyle.LID_COVER.child_lo if kid else FaceStyle.LID_COVER.lo) - 0.005
			var hi: float = (FaceStyle.LID_COVER.child_hi if kid else FaceStyle.LID_COVER.hi) + 0.005
			if c < lo or c > hi: bad.append("%s/%s %.0f%%" % [b, pid if pid != "" else "default", c * 100.0])
			m.queue_free()
		await get_tree().process_frame
	_check(bad.is_empty(), "upper lid covers 20-30 %% of the iris (child 20-25 %%) on every preset and build, seen straight on (range %.0f-%.0f %%) %s" % [worst[0] * 100.0, worst[1] * 100.0, str(bad)])

# ------------------------------------------------------------------ SPEC v25 masculine faces (Face Artist, AD round 77)
## Every masculine body wears its own masculine kit (face_<b>_m.glb / eyes_<b>_m.glb), bound, with the same keys; bare matte lips and no
## makeup by default; stubble and the elder age cues reach the skin shader; makeup can still be added.
func _masc() -> void:
	for b in MASC_BUILDS:
		var m := _npc(_look(b, "m_cedar"))
		await get_tree().process_frame
		_check(_kit_ok(m, "masc " + b), "%s wears a bound kit head" % b)
		var head: MeshInstance3D = null
		var lips: MeshInstance3D = null
		var lash: MeshInstance3D = null
		for n in m.find_children("*", "MeshInstance3D", true, false):
			match String(n.name):
				"HeadKit": head = n
				"Lips": lips = n
				"LashesLeft": lash = n
		var kit_mesh: Mesh = null
		var ks := load(CharArtV2.face_kit_paths(b)[0]) as PackedScene
		if ks:
			var ki := ks.instantiate()
			var kh := ki.find_child("HeadKit", true, false) as MeshInstance3D
			if kh: kit_mesh = kh.mesh
			ki.free()
		var src_mesh: Mesh = (head.get_meta("fc_src") if head.has_meta("fc_src") else head.mesh) if head else null
		_check(kit_mesh != null and src_mesh == kit_mesh, "%s wears the masculine face kit face_%s.glb" % [b, b])
		var keys_ok := head != null and lash != null
		if keys_ok:
			for k in ["smile", "soft_smile", "open", "O", "E", "sad", "wink", "smirk", "fs_soft_square", "ns_wide_soft", "ms_wide_smile"]:
				if head.find_blend_shape_by_name(k) < 0: keys_ok = false
			if lash.find_blend_shape_by_name("blink") < 0: keys_ok = false
		_check(keys_ok, "%s masculine kit carries the expression / creator / blink keys" % b)
		var f: Dictionary = m.get_appearance().get("face", {})
		_check(float(f.lip_amt) == 0.0 and String(f.shadow) == "none" and String(f.liner) in ["tight", "none"], "%s default face has no makeup" % b)
		var lm := lips.get_surface_override_material(0) as ShaderMaterial if lips else null
		_check(lm != null and float(lm.get_shader_parameter("masc_bare")) == 1.0, "%s bare lips are the matte masculine lip" % b)
		var hm := head.get_surface_override_material(0) as ShaderMaterial if head else null
		var age := float(hm.get_shader_parameter("age_lines")) if hm else -1.0
		_check(hm != null and (age > 0.0) == (b == "elder_m"), "%s age cues only on the elder (%.2f)" % [b, age])
		var a2 := _look(b, "m_cedar")
		a2.face.stubble = "shadow"
		a2.face.lip_amt = 0.6
		a2.face.lip_color = "#c98472"
		m.set_appearance(a2)
		await get_tree().process_frame
		hm = head.get_surface_override_material(0) as ShaderMaterial if is_instance_valid(head) else null
		if hm == null:
			for n in m.find_children("HeadKit", "MeshInstance3D", true, false): hm = (n as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		_check(hm != null and int(hm.get_shader_parameter("stubble_style")) == 2, "%s stubble toggles on the skin layer" % b)
		var lm2: ShaderMaterial = null
		for n in m.find_children("Lips", "MeshInstance3D", true, false): lm2 = (n as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		_check(lm2 != null and float(lm2.get_shader_parameter("masc_bare")) == 0.0 and float(lm2.get_shader_parameter("lip_amt")) > 0.5, "%s lipstick can still be added" % b)
		m.queue_free()
		await get_tree().process_frame
	var fem := _npc(_look("slim", ""))
	await get_tree().process_frame
	var fl: ShaderMaterial = null
	for n in fem.find_children("Lips", "MeshInstance3D", true, false): fl = (n as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(fl != null and float(fl.get_shader_parameter("masc_bare")) == 0.0, "feminine lips unchanged (no masculine lip)")
	fem.queue_free()

# ------------------------------------------------------------------ creator
func _creator() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("f3e6d2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	for i in BUILDS.size():
		var ed := UiCharacterEditor.new("wardrobe")
		ed.appearance = _look(BUILDS[i], PRESETS[i])
		ed.set_anchors_preset(Control.PRESET_FULL_RECT)
		ed.offset_left = 40; ed.offset_top = 30; ed.offset_right = -40; ed.offset_bottom = -30
		layer.add_child(ed)
		await get_tree().create_timer(0.5).timeout
		if i == 0:
			var shown_hidden := false               # options listed in CharacterModel.CREATOR_HIDDEN stay out of the creator
			for p in ed._parts:
				for o in p.options:
					if CharacterModel.creator_hidden(p.key, String(o.id)): shown_hidden = true
			_check(not shown_hidden, "creator hides every option in CREATOR_HIDDEN (%s)" % str(CharacterModel.CREATOR_HIDDEN))
			var body_child := false
			for p in ed._parts:
				if p.key == "body":
					for o in p.options:
						if String(o.id) == "child": body_child = true
			_check(not body_child, "creator Body tab offers no child")
			var plain := UiCharacterEditor.new("create")          # a brand-new character: default look, what the owner sees first
			plain.set_anchors_preset(Control.PRESET_FULL_RECT)
			plain.offset_left = 40; plain.offset_top = 30; plain.offset_right = -40; plain.offset_bottom = -30
			ed.visible = false
			layer.add_child(plain)
			await get_tree().create_timer(0.5).timeout
			plain._select_tab("face")
			await get_tree().create_timer(1.3).timeout
			if plain.preview.model: plain.preview.model.set("_blink_t", 4.0)      # no blink in the still
			await get_tree().create_timer(0.3).timeout
			await _save(out + "_creator_default.png")
			_check(String(plain.appearance.get("body", "")) == "slim", "creator starts on slim")
			plain.queue_free()
			ed.visible = true
			await get_tree().process_frame
		ed._select_tab("face")
		await get_tree().create_timer(1.3).timeout
		if ed.preview.model: ed.preview.model.set("_blink_t", 4.0)
		await get_tree().create_timer(0.3).timeout
		await _save(out + "_creator_%s.png" % BUILDS[i])
		var m: Node = ed.preview.model
		_check(m != null and _kit_ok(m, "creator " + BUILDS[i]), "creator %s shows a bound kit head" % BUILDS[i])
		if m: print("[gate] creator %s lid cover %.0f %%" % [BUILDS[i], FaceStyle.lid_cover(m, {"blink": float(m.get_meta("fc_blink_rest", 0.0))}) * 100.0])
		if i == 0:
			ed._select_tab("makeup")
			ed._set_face("shadow", "smoky")
			ed._set_face("lip_amt", 0.8)
			ed._set_face("liner", "soft_wing")
			await get_tree().create_timer(1.0).timeout
			await _save(out + "_creator_makeup.png")
			_check(String(ed.appearance.face.shadow) == "smoky" and ed._current_tab == "makeup", "Makeup tab edits the kit head")
			ed._set_face("shadow", "outer_v")              # AD round 67: Outer V had not been shown in any frame
			ed._set_face("shadow_color", "#8a4a5a")
			ed._set_face("shadow_amt", 0.85)
			ed._set_face("shimmer", 0.0)
			ed._set_face("liner", "classic")
			ed._set_face("lip_amt", 0.5)
			await get_tree().create_timer(1.0).timeout
			await _save(out + "_creator_outer_v.png")
			_check(String(ed.appearance.face.shadow) == "outer_v", "Outer V applies on the kit head")
		ed.queue_free()
		await get_tree().process_frame
	layer.queue_free()

## One HeadKit, skinned, surfaces, every bind of every head-region mesh resolves.
func _kit_ok(m: Node, tag: String) -> bool:
	var heads := 0
	var ok := true
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		var face_part := false
		for p in ["HeadKit", "Lid", "Lash", "Liner", "Brow", "Lips", "Eye", "Teeth", "FacePaint"]:
			if nm.begins_with(p): face_part = true
		if nm == "Body_Head" and mi.visible: ok = false       # the old head must be gone
		if not face_part: continue
		if nm == "HeadKit": heads += 1
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0 or mi.skin == null or sk == null:
			push_error("[gate] %s: %s not skinned / empty" % [tag, nm]); ok = false; continue
		for i in mi.skin.get_bind_count():
			var bn := String(mi.skin.get_bind_name(i))
			if bn != "" and sk.find_bone(bn) < 0:
				push_error("[gate] %s: %s bind %s has no bone" % [tag, nm, bn]); ok = false
	return ok and heads == 1

# ------------------------------------------------------------------ motion
func _motion() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9d4e6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe6c0")
	key.light_energy = 1.0
	key.rotation_degrees = Vector3(-35, 30, 0)
	add_child(key)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.45, 0.6, 0.36)
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 28
	add_child(cam)
	cam.current = true
	# player + two "villagers" (same CharacterModel class the NPCs use), different builds and looks
	var looks := [_look("slim", ""), _look("sturdy", "maple"), _look("elder", "dove"), _look("child", "sunny")]
	var models := []
	var rel0 := []
	for i in looks.size():
		var m := CharacterModel.new()
		m.allow_child = String(looks[i].body) == "child"          # the child here is a villager (NPC path)
		add_child(m)
		m.set_appearance(looks[i])
		m.position = Vector3((i - 1.5) * 1.1, 0, 0)
		models.append(m)
	await get_tree().create_timer(0.5).timeout
	for m in models:
		_check(_kit_ok(m, "motion"), "motion %s has a bound kit head" % String(m.get_appearance().body))
		rel0.append(_eye_rel(m))
	var kid: CharacterModel = models[3]
	_check(String(kid.get_appearance().body) == "child" and _no_makeup(kid.get_appearance().face), "NPC child keeps the child build, kit head and no makeup")
	cam.position = Vector3(0, 1.45, 6.2)
	cam.look_at(Vector3(0, 1.15, 0))
	var worst := 0.0
	var phases := [["walk", 1.6, 0.0], ["run", 4.5, 0.0], ["turn", 1.6, 2.2], ["run_turn", 4.5, -3.0]]
	var shot := 0
	for ph in phases:
		for m in models:
			m.play_locomotion()
			m.set_move_speed(ph[1])
		var t := 0.0
		while t < 1.5:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			t += dt
			for i in models.size():
				models[i].rotation.y += float(ph[2]) * dt
				var r := _eye_rel(models[i])
				for k in r.size(): worst = maxf(worst, (r[k] - rel0[i][k]).length())
			if t > 0.9 and shot < phases.find(ph) + 1:
				shot += 1
				await _save(out + "_motion_%d_%s.png" % [shot, ph[0]])
	_check(worst < 0.004, "eye bones stay within 4 mm of their place on the head while walking/running/turning (worst %.1f mm)" % (worst * 1000.0))
	# blink + smile keys, close on the player
	for m in models:
		m.set_move_speed(0.0)
		m.rotation.y = 0.0
	var CharArt = load("res://assets/custom/characters/v2/charart_v2.gd")
	for key_name in ["blink", "smile"]:
		var n := 0
		for mi in models[0].find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).find_blend_shape_by_name(key_name) >= 0: n += 1
		_check(n >= 2, "key '%s' present on %d kit meshes" % [key_name, n])
	var hy: float = models[0].head_position().y + 0.08
	cam.fov = 12
	cam.position = Vector3(models[0].position.x, hy, 3.0)
	cam.look_at(Vector3(models[0].position.x, hy - 0.02, 0))
	models[0].set_process(false)                       # stop the model's own blink timer for the stills
	var tiles := []
	for st in [{}, {"blink": 1.0}, {"smile": 1.0}]:
		for k in ["blink", "smile"]: CharArt.set_expression(models[0], k, float(st.get(k, 0.0)))
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		tiles.append(get_viewport().get_texture().get_image())
	# control: the raw kit scenes (no CharacterModel, no face layer) with blink = 1, to tell kit behaviour from layer behaviour
	models[0].visible = false
	var raw := Node3D.new()
	add_child(raw)
	raw.position = models[0].position
	for pth in CharArt.face_kit_paths("slim"):
		raw.add_child((load(pth) as PackedScene).instantiate())
	CharArt.set_expression(raw, "blink", 1.0)
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	tiles.append(get_viewport().get_texture().get_image())
	var sheet := Image.create(800 * tiles.size(), 450, false, tiles[0].get_format())
	for i in tiles.size():
		var im: Image = tiles[i]
		im.resize(800, 450)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(i * 800, 0))
	sheet.save_png(out + "_keys.png")
	print("[gate] saved ", out + "_keys.png")
	_check(tiles[0].get_pixel(400, 225) != Color(0, 0, 0, 0), "key stills rendered")

## Eye bone origins relative to the Head bone (skeleton space, rotation removed), per eye.
func _eye_rel(m: Node) -> Array:
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var h := sk.find_bone("Head")
	var res := []
	if h < 0: return res
	var hp := sk.get_bone_global_pose(h)
	for bn in ["LeftEye", "RightEye"]:
		var b := sk.find_bone(bn)
		if b >= 0: res.append(hp.affine_inverse() * sk.get_bone_global_pose(b).origin)
	return res

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[gate] saved ", path)
