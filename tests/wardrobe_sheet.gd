extends Node3D
const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")
## Wardrobe contact sheet (wardrobe): default outfit + apron dress in run / jump / tool swing from front and behind,
## the same two outfits on the other body builds, and the hats on hat-variant hair. In-engine, CharacterModel path.
##   xvfb-run ... --fixed-fps 30 res://tests/wardrobe_sheet.tscn -- --out=/tmp/wardrobe_frames
## Every build x (default outfit, apron dress): idle + mid-run, front + behind; slim jump + tool swing; hats; then every offered part on every build.
## Prints "WARDROBE ..." lines; ends with "WARDROBE ok" or "WARDROBE FAIL".
var args := {}
var cam: Camera3D
var fails := 0
var shot := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.80, 0.86, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.70, 0.86)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.60, 0.74, 0.47)
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 24
	cam.current = true
	_run()

func _look(a: Dictionary) -> CharacterModel:
	var m := CharacterModel.new()
	add_child(m)
	var ap := CharacterModel.default_appearance()
	for k in a: ap[k] = a[k]
	m.secondary_motion = true
	if String(ap.get("body", "")) == "child" and "allow_child" in m:
		m.set("allow_child", true)          # SPEC v15: the child build is for NPC villagers only
	m.set_appearance(ap)
	var got := m.get_appearance()
	for k in a:
		if k != "face" and String(got.get(k, "")) != String(a[k]):
			print("WARDROBE FAIL option not offered: ", k, "=", a[k], " (got ", got.get(k), ")")
			fails += 1
	return m

func _snap(label: String, m: CharacterModel, back: bool, head := false, dist := 0.0, view := "") -> void:
	var h := m.head_position().y
	var tgt := Vector3(0, h - 0.12, 0) if head else Vector3(0, h * 0.52, 0)
	var d := 1.9 if head else 6.4
	var fov0 := cam.fov
	if dist > 0.0:
		d = dist
		tgt = Vector3(0, h * 0.5, 0)
		cam.fov = 50.0          # roughly the game camera's field of view, so "3 m" reads as in play
	var dir := Vector3(-0.45, 0.12, -1.0).normalized() if back else Vector3(0.5, 0.1, 1.0).normalized()
	match view:                     # creator-view sweep (owner P49): straight front, 3/4, straight back
		"front": dir = Vector3(0, 0.08, 1).normalized()
		"q34": dir = Vector3(0.7, 0.08, 0.7).normalized()
		"back": dir = Vector3(0, 0.08, -1).normalized()
	cam.global_position = tgt + dir * d
	cam.look_at(tgt)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if args.has("out"):
		get_viewport().get_texture().get_image().save_png("%s/f_%02d_%s.png" % [args.out, shot, label])
	shot += 1
	cam.fov = fov0

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _poses(tag: String, a: Dictionary) -> void:
	var m := _look(a)
	_report(tag, m)
	m.play_air()
	await _wait(0.4)
	await _snap(tag + "_jump_front", m, false)
	await _snap(tag + "_jump_back", m, true)
	m.play_locomotion()
	m.set_locomotion(0.0)
	await _wait(0.3)
	for clip in ["hv/axe_chop_2h", "hv/axe_chop_1h", "1H_Melee_Attack_Chop"]:
		if CharacterModel.has_animation(clip):
			m.play(clip, false)
			print("WARDROBE ", tag, " swing clip ", clip)
			break
	await _wait(0.42)
	await _snap(tag + "_swing_front", m, false)
	await _wait(0.12)
	await _snap(tag + "_swing_back", m, true)
	m.queue_free()
	await get_tree().process_frame

## Torso twist: how far each trunk bone is rotated in world space away from its own rest pose. A slim-baked clip on a build
## with other bone rolls turns the chest back to front (about 180 deg) = the knotted waist. Idle / run stay well under 60.
func _twist(tag: String, m: CharacterModel) -> void:
	var sk := m.skeleton
	var worst := 0.0
	var who := ""
	for bn in ["Spine", "Chest", "UpperChest", "Neck"]:
		var i := sk.find_bone(bn)
		if i < 0: continue
		var d: Basis = sk.get_bone_global_pose(i).basis.orthonormalized() * sk.get_bone_global_rest(i).basis.orthonormalized().inverse()
		var ang: float = rad_to_deg(d.get_rotation_quaternion().get_angle())
		if ang > 180.0: ang = 360.0 - ang
		if ang > worst:
			worst = ang
			who = bn
	print("WARDROBE twist %s: %.0f deg (%s)" % [tag, worst, who])
	if worst > 60.0:
		print("WARDROBE FAIL torso twisted on ", tag)
		fails += 1

## Counts what is on the skeleton: part meshes, masked body meshes, anything fitted to another build.
func _report(tag: String, m: CharacterModel) -> void:
	var masked := 0
	var tris := 0
	var names: Array = []
	for n in m.skeleton.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null: continue
		if mi.has_meta("wr_src_mesh"): masked += 1
		names.append(String(mi.name))
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var ap := m.get_appearance()
	print("WARDROBE %s body=%s top=%s legs=%s shoes=%s hat=%s masked_body_meshes=%d tris=%d meshes=%s" % [tag, ap.get("body"),
		ap.get("top"), ap.get("legs"), ap.get("shoes"), ap.get("hat"), masked, tris, ",".join(names)])
	if masked == 0:
		print("WARDROBE FAIL no body mask applied for ", tag)
		fails += 1

func _run() -> void:
	await _wait(0.2)
	var d := CharacterModel.default_appearance()
	print("WARDROBE creator default: top=%s legs=%s shoes=%s hat=%s acc=%s hair=%s" % [d.get("top"), d.get("legs"), d.get("shoes"), d.get("hat"),
		d.get("acc"), d.get("hair")])
	if String(d.get("acc", "none")) != "none" or String(d.get("hat", "none")) != "none":
		print("WARDROBE FAIL creator default wears an accessory or hat (beard / hat must only appear when chosen)")
		fails += 1
	var opts := CharacterModel.get_options()
	for c in opts.categories:
		if String(c.id) in ["top", "legs", "shoes", "hat", "acc"]:
			print("WARDROBE offered ", c.id, ": ", (c.options as Array).map(func(o): return o.id))
	if args.has("show_hidden"):
		Wardrobe.show_hidden = true          # review shots of a piece that is hidden in the creator while it is redesigned
	if args.has("combos"):
		await _combos(String(args.combos))
		print("WARDROBE ok" if fails == 0 else "WARDROBE FAIL (%d)" % fails)
		get_tree().quit(0 if fails == 0 else 1)
		return
	if args.has("regrow"):
		var d0 := CharacterModel.default_appearance()
		print("WARDROBE creator default: acc=%s hat=%s" % [d0.get("acc"), d0.get("hat")])
		if String(d0.get("acc", "none")) != "none": fails += 1
		await _regrow()
		print("WARDROBE ok" if fails == 0 else "WARDROBE FAIL (%d)" % fails)
		get_tree().quit(0 if fails == 0 else 1)
		return
	var BR = load("res://assets/custom/characters/v2/build_retarget.gd")
	for b in ["sturdy", "elder", "child"]:
		var wr: Dictionary = BR.worst_roll(CharacterModel._build_rest("slim"), CharacterModel._build_rest(b))
		print("WARDROBE rest of %s differs from slim by up to %.0f deg (%s): clips are re-expressed per build" % [b, wr.deg, wr.bone])
	var dress := {"top": "ca_apron_dress", "shoes": "ca_ankle_boots", "top_color": "#7fa37a", "top_color2": "#f4ecd8", "hair": "ca_hk_long_curls"}
	# every build x (default, dress): idle and mid-run, front and behind  (owner P2: no knotted waist on any build)
	for b in (["slim", "sturdy", "elder", "child"] if not args.has("quick") else ["sturdy"]):
		for pair in [["default", {}], ["dress", dress]]:
			var a: Dictionary = (pair[1] as Dictionary).duplicate()
			a["body"] = b
			var m := _look(a)
			var tag := "%s_%s" % [b, pair[0]]
			_report(tag, m)
			m.play_locomotion()
			m.set_locomotion(0.0)
			await _wait(0.5)
			_twist(tag + " idle", m)
			await _snap(tag + "_idle_front", m, false)
			await _snap(tag + "_idle_back", m, true)
			m.set_locomotion(2.0)
			await _wait(0.72)
			_twist(tag + " run", m)
			await _snap(tag + "_run_front", m, false)
			await _wait(0.2)
			await _snap(tag + "_run_back", m, true)
			m.queue_free()
			await get_tree().process_frame
	if not args.has("quick"):
		await _poses("default", {})
		await _poses("dress", dress)
	# fabric read at 3 m (AD round 56 #4 / round 65 #5): the camera the game uses around villagers
	for look in [{"body": "elder", "top": "ca_sweater", "legs": "ca_long_skirt", "top_color": "#2f4170", "legs_color": "#3d3d5a"},
			{"top": "ca_cardigan", "legs": "ca_work_trousers", "top_color": "#c4622d", "legs_color": "#4a6a9a"},
			{"top": "ca_apron_dress", "top_color": "#7fa37a", "top_color2": "#f4ecd8"},
			{"top": "ca_blouse", "legs": "ca_skirt", "top_color": "#e8b33a", "legs_color": "#a83a32", "hat": "ca_straw_hat", "hat_color": "#c4622d"},
			{"top": "ca_tunic", "legs": "ca_trousers", "top_color": "#8fb07a", "legs_color": "#6b4632"},
			{"top": "ca_overalls", "shoes": "ca_wellies", "top_color": "#4a6a9a", "top_color2": "#f2e6c8"},
			{"top": "ca_tshirt", "legs": "ca_shorts", "top_color": "#e07a8a", "legs_color": "#6fa8dc", "hat": "ca_cap"},
			{"top": "ca_work_apron", "legs": "ca_work_trousers", "body": "sturdy", "top_color2": "#6b4632"}]:
		var m := _look(look)
		m.play_locomotion()
		m.set_locomotion(0.0)
		await _wait(0.4)
		await _snap("fabric3m_%s" % String(look.top).trim_prefix("ca_"), m, false, false, 3.0)
		m.queue_free()
		await get_tree().process_frame
	# villagers (src/story/data/villagers.json), front, mid-stride
	var vf := FileAccess.open("res://src/story/data/villagers.json", FileAccess.READ)
	var vd = JSON.parse_string(vf.get_as_text()) if vf else {}
	for v in (vd.get("villagers", []) if vd is Dictionary else []):
		var ap: Dictionary = (v.get("look", {}) as Dictionary).get("appearance", {})
		var m := _look(ap)
		_report("villager_" + String(v.id), m)
		m.play_locomotion()
		m.set_locomotion(0.0)
		await _wait(0.45)
		await _snap("villager_%s" % v.id, m, false)
		m.queue_free()
		await get_tree().process_frame
	# new pieces, slim, idle + run (front), and sway amount on the hanging ones
	for look in [{"top": "ca_work_apron", "legs": "ca_work_trousers", "body": "sturdy"},
			{"top": "ca_overalls", "shoes": "ca_wellies"}, {"top": "ca_cardigan", "legs": "ca_long_skirt"},
			{"top": "ca_tunic", "legs": "ca_trousers", "hat": "ca_beret"}, {"top": "ca_apron_dress"}]:
		var m := _look(look)
		var tag := String(look.top).trim_prefix("ca_")
		_report("new_" + tag, m)
		m.play_locomotion()
		m.set_locomotion(0.0)
		await _wait(0.45)
		await _snap("new_%s_idle" % tag, m, false)
		m.set_locomotion(2.0)
		var sw := 0.0
		for _i in 22:
			await get_tree().process_frame
			var cs = m.skeleton.get_node_or_null("ClothSpring")
			if cs: sw = maxf(sw, float(cs.swing_deg))
		await _snap("new_%s_run" % tag, m, false)
		print("WARDROBE sway %s: cloth spring %s, max swing %.1f deg" % [tag, "on" if m.skeleton.get_node_or_null("ClothSpring") else "off", sw])
		m.queue_free()
		await get_tree().process_frame
	# hats on hat-variant hair, on the Eye&Face kit head
	CharArtV2.use_face_kit = true
	for pair in [["beanie", "long_waves"], ["cap", "bob_fringe"], ["straw_hat", "long_waves"], ["beret", "shoulder_straight"]]:
		var m := _look({"hat": "ca_" + pair[0], "hair": "ca_hk_" + pair[1], "hat_color": "#e2c17a" if pair[0] == "straw_hat" else "#d9836a"})
		m.play_locomotion()
		m.set_locomotion(0.0)
		await _wait(0.4)
		await _snap("hat_%s_%s_front" % pair, m, false, true)
		await _snap("hat_%s_%s_back" % pair, m, true, true)
		m.queue_free()
		await get_tree().process_frame
	CharArtV2.use_face_kit = false
	# every offered top x bottom on every build: instantiate once so missing files / wrong-build fits are reported
	for b in ["slim", "sturdy", "elder", "child"]:
		for c in opts.categories:
			if not (String(c.id) in ["top", "legs", "shoes", "hat"]): continue
			for o in c.options:
				if String(o.id) == "none": continue
				var m := _look({"body": b, String(c.id): String(o.id)})
				var found := false
				for n in m._part_nodes.get(String(c.id), []):
					if n is MeshInstance3D: found = true
				if not found:
					print("WARDROBE FAIL no mesh for ", c.id, "=", o.id, " on ", b)
					fails += 1
				m.free()
	print("WARDROBE ok" if fails == 0 else "WARDROBE FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)


## Regrown pieces (wardrobe_4): vest, raincoat, cloak, bloomers, rain hat, pointed hat on every body build (child = NPC
## children only), idle front, mid-run front and behind; the cloth spring's swing is printed for the swaying ones.
func _regrow() -> void:
	var looks := [
		["vest", {"top": "ca_vest_shirt", "legs": "ca_trousers", "top_color": "#6b4632", "top_color2": "#f2e6c8", "legs_color": "#3d3d44"}],
		["raincoat", {"top": "ca_raincoat", "legs": "ca_trousers", "shoes": "ca_wellies", "hat": "ca_rain_hat", "top_color": "#cfa53f",
			"top_color2": "#6b4632", "hat_color": "#cfa53f", "shoes_color": "#2f5e3a"}],
		["cloak", {"top": "ca_hooded_cloak", "legs": "ca_bloomers", "top_color": "#7a5596", "top_color2": "#f2e6c8", "legs_color": "#8a5a3c",
			"legs_color2": "#f2e6c8"}],
		["bloomers", {"top": "ca_blouse", "legs": "ca_bloomers", "hat": "ca_witch_hat", "top_color": "#c8b4ec", "legs_color": "#5f3c7a",
			"hat_color": "#3d3d5a"}]]
	if args.has("tweak"):          # AD r72 tweaks: cloak + raincoat only, slim and sturdy
		looks = looks.filter(func(l): return l[0] in ["cloak", "raincoat"])
	for b in (["slim", "sturdy"] if args.has("tweak") else ["slim", "sturdy", "elder", "child"]):
		for l in looks:
			var a: Dictionary = (l[1] as Dictionary).duplicate()
			a["body"] = b
			var m := _look(a)
			var tag := "%s_%s" % [b, l[0]]
			_report(tag, m)
			m.play_locomotion()
			m.set_locomotion(0.0)
			await _wait(0.45)
			await _snap(tag + "_idle", m, false)
			m.set_locomotion(2.0)
			var sw := 0.0
			for _i in 22:
				await get_tree().process_frame
				var cs = m.skeleton.get_node_or_null("ClothSpring")
				if cs: sw = maxf(sw, float(cs.swing_deg))
			await _snap(tag + "_run", m, false)
			await _wait(0.2)
			await _snap(tag + "_run_back", m, true)
			print("WARDROBE sway %s: %s, max swing %.1f deg" % [tag, "cloth spring on" if m.skeleton.get_node_or_null("ClothSpring") else "no spring", sw])
			m.queue_free()
			await get_tree().process_frame


## Owner P34: the worst creator combinations from tools/charart/wardrobe_sweep.py (JSON list of looks with a "tag").
## Per look: idle front, mid-run front, mid-run behind, tool swing front.
func _combos(path: String) -> void:
	var motion_all := args.has("motion")
	var fa := FileAccess.open(path, FileAccess.READ)
	var list = JSON.parse_string(fa.get_as_text()) if fa else []
	for look in list:
		var a: Dictionary = (look as Dictionary).duplicate()
		var tag := String(a.get("tag", "combo"))
		a.erase("tag")
		var creator := bool(a.get("creator", false))
		var is_motion := bool(a.get("motion", false))
		var side := bool(a.get("sideshot", false))
		a.erase("sideshot")
		a.erase("creator")
		a.erase("motion")
		var m := _look(a)
		_report(tag, m)
		if side:                         # AD r97: side-saddle sit (sitting down, then held), front 3/4 and side
			m.play("hv/sit_side_down", false)
			await _wait(0.55)
			await _snap(tag + "_sitting_down", m, false, false, 3.0)
			m.play("hv/sit_side_idle", true)
			await _wait(1.2)
			await _snap(tag + "_side_sit", m, false, false, 3.0)
			await _snap(tag + "_side_sit_side", m, false, false, 3.0, "q34")
			m.queue_free()
			await get_tree().process_frame
			continue
		if is_motion or motion_all:      # motion sheet: run (front + back), jump, sit
			m.play_locomotion()
			m.set_locomotion(2.0)
			await _wait(0.72)
			await _snap(tag + "_run", m, false)
			await _wait(0.2)
			await _snap(tag + "_run_back", m, true)
			m.play_air()
			await _wait(0.4)
			await _snap(tag + "_jump", m, false)
			for clip in ["Sit_Floor_Idle", "hv/sit_bench_idle", "Sit_Chair_Idle", "Sit_Floor_Down", "hv/sit_bench_down"]:
				if CharacterModel.has_animation(clip):
					m.play(clip, false)
					break
			await _wait(0.9)
			await _snap(tag + "_sit", m, false)
			m.queue_free()
			await get_tree().process_frame
			continue
		if creator:                     # creator idle, close camera, three views
			m.play_locomotion()
			m.set_locomotion(0.0)
			await _wait(0.6)
			for v in ["front", "q34", "back"]:
				await _snap(tag + "_" + v, m, false, false, 2.6, v)
			m.queue_free()
			await get_tree().process_frame
			continue
		m.play_locomotion()
		m.set_locomotion(0.0)
		await _wait(0.45)
		await _snap(tag + "_idle", m, false)
		m.set_locomotion(2.0)
		await _wait(0.72)
		await _snap(tag + "_run", m, false)
		await _wait(0.2)
		await _snap(tag + "_run_back", m, true)
		m.set_locomotion(0.0)
		await _wait(0.3)
		for clip in ["hv/axe_chop_2h", "hv/axe_chop_1h", "1H_Melee_Attack_Chop"]:
			if CharacterModel.has_animation(clip):
				m.play(clip, false)
				break
		await _wait(0.42)
		await _snap(tag + "_swing", m, false)
		m.queue_free()
		await get_tree().process_frame

