extends "res://tests/skillfeel_lab.gd"
## P64 / P65 review lab (Content Systems): before/after frames of the gatherable scale pass with the real Player for
## scale, and before/after top-down maps of rock/ore placement (SPEC v33 "rock where rock belongs" on the current map).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" /home/claude/tools/godot.bin \
##     --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/scale_lab.tscn -- --out=/tmp/scale_lab [--only=scale,map]
## Prints "[scale] ..." measurements and "[place] ..." placement stats.

const NodeScale := preload("res://src/gameplay/node_scale.gd")
const OLD_BUG_SCALE := 1.6
const ROCKS := ["rock_stone", "rock_copper", "rock_iron", "rock_gold", "rock_crystal", "rock_starstone"]
const BUGS := ["ladybug", "butterfly", "beetle", "dragonfly", "moth", "firefly", "jewel_beetle", "starwing"]

func _run() -> void:
	var out := String(args.get("out", "/tmp/scale_lab"))
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = String(args.get("only", "scale,map")).split(",")
	if "map" in only:
		_placement(out)
	if "scale" in only:
		await _scale(out)
	print("[lab] done")
	get_tree().quit()

# ---------------------------------------------------------------------------------------------- scale (P64)
func _scale(out: String) -> void:
	GameState.new_world("ScaleLab")
	GameState.profile = {"name": "Lab", "appearance": CharacterModel.default_appearance()}
	mgr = LabManager.new()
	add_child(mgr)
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Lab", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 2.2)})
	add_child(player)
	await wait(1.0)
	var ph := GameplayAssets.local_aabb(player).size.y
	print("[scale] player height %.2f m" % ph)
	var before := Node3D.new()
	var after := Node3D.new()
	add_child(before)
	add_child(after)
	var x := -4.5
	for kind in ROCKS:
		var def: Dictionary = GameplayNodeDefs.DEFS[kind]
		# before: the model at its old size (old per-node jitter 0.9-1.15, mid value)
		var m := GameplayAssets.instance([def.get("model", ""), def.get("fallback", "")])
		var old_h := 0.0
		if m:
			m.scale *= 1.02
			m.position = Vector3(x, 0, 0)
			before.add_child(m)
			GameplayAssets.lookdev(m)
			old_h = GameplayAssets.local_aabb(m).end.y * 1.0
		# after: the real node (node_rock.gd + NodeScale)
		var n: ResourceNode = (load(def.script) as Script).new()
		n.setup(kind + "_lab", kind, def, mgr)
		n.position = Vector3(x, 0, 0)
		after.add_child(n)
		await get_tree().process_frame
		var new_h := GameplayAssets.local_aabb(n.visual).end.y
		print("[scale] %-15s before %.2f m (%.0f%% of player)  after %.2f m (%.0f%%)  footprint r %.2f m" % [kind, old_h, 100.0 * old_h / ph, new_h, 100.0 * new_h / ph, n.footprint_radius()])
		x += 1.8
	# P74 forage: the flower patch / mushrooms with (before) and without (after) the baked grass card
	var fx := 6.4
	for fk in ["flower", "mushroom"]:
		var fdef: Dictionary = GameplayNodeDefs.DEFS[fk]
		var fb := GameplayAssets.instance(fdef.model)
		if fb:
			fb.position = Vector3(fx, 0, 0.6)
			before.add_child(fb)
		var fa := GameplayAssets.instance(fdef.model)
		if fa:
			load("res://src/gameplay/node_forage.gd").strip_ground_cards(fa)
			fa.position = Vector3(fx, -0.02, 0.6)
			after.add_child(fa)
		fx += 1.3
	# road-mouth lamp post (Lookdev asset, footing cleaned up): after only
	var lp = load("res://assets/custom/environment/buildings/lamp_post.glb")
	if lp:
		var lamp: Node3D = lp.instantiate()
		lamp.position = Vector3(3.2, 0, 1.6)
		after.add_child(lamp)
		GameplayAssets.lookdev(lamp)
	# bugs hover in a row in front of the rocks, at chest height
	var bx := -2.2
	for sp in BUGS:
		var spec: Dictionary = BugCritter.SPECIES[sp]
		var it := ItemDB.get_item(sp)
		for which in [0, 1]:
			var bm := GameplayAssets.instance(it.get("model", ""))
			if bm == null:
				bm = GameplayAssets.build_bug(spec.color, spec.wing)
			var holder := Node3D.new()
			holder.position = Vector3(bx, 1.25, 1.4)
			holder.add_child(bm)
			if which == 0:
				bm.scale *= OLD_BUG_SCALE
				before.add_child(holder)
				var bb := GameplayAssets.local_aabb(holder)
				print("[scale] %-13s before %.3f m" % [sp, maxf(bb.size.x, maxf(bb.size.y, bb.size.z))], "  after %.3f m" % float(NodeScale.BUG_SIZE.get(sp, NodeScale.BUG_DEFAULT)))
			else:
				var s := NodeScale.fit_bug(bm, sp)
				NodeScale.add_glint(holder, Color(spec.get("glow", spec.color)).lightened(0.15), s)
				after.add_child(holder)
		bx += 0.55
	await _place_player(Vector3(1.0, 0.05, 1.0), Vector3(1.0, 0, 10))
	await wait(0.8)
	for pass_i in [0, 1]:
		before.visible = pass_i == 0
		after.visible = pass_i == 1
		var tag := "before" if pass_i == 0 else "after"
		caption.text = "P64 scale pass: %s   (player %.2f m)" % [tag.to_upper(), ph]
		_view(Vector3(1.8, 1.7, 9.0), Vector3(0.8, 0.6, 0.0), 54.0)
		await wait(0.6)
		await _save(out + "/p64_scale_%s_wide.png" % tag)
		_view(Vector3(-0.6, 1.45, 3.4), Vector3(-0.6, 1.2, 1.4), 45.0)
		caption.text = "P64 bugs at gameplay-ish distance: %s" % tag.to_upper()
		await wait(0.6)
		await _save(out + "/p64_scale_%s_bugs.png" % tag)
	# gameplay camera framing (pitch about -9 deg, 5.5 m behind)
	before.visible = false
	after.visible = true
	caption.text = "P64 AFTER from the gameplay camera"
	_view(Vector3(1.0, 2.1, 7.5), Vector3(-0.5, 0.9, 0.0), 58.0)
	await wait(0.6)
	await _save(out + "/p64_scale_after_gameplay_cam.png")

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[lab] saved ", path)

# ---------------------------------------------------------------------------------------------- placement (P65)
func _placement(out: String) -> void:
	var gen := TerrainGen.new()
	gen.generate()
	var imgs := []
	var stats := {}
	for rules in [false, true]:
		var sp := WorldSpawns.new(gen)
		sp.rock_rules = rules
		sp.generate()
		var tag := "after" if rules else "before"
		var img := _base_map(gen)
		var total := 0
		var good := 0
		var cells := {}
		for kind in ROCKS:
			var pts: Array = sp.get_points(kind)
			var col: Color = {"rock_stone": Color(0.55, 0.55, 0.55), "rock_copper": Color("e08a4a"), "rock_iron": Color("6f86c9"),
				"rock_gold": Color("f2c94c"), "rock_crystal": Color("7fd6ff"), "rock_starstone": Color("c060e0")}[kind]
			var ok_n := 0
			for p in pts:
				total += 1
				if sp.rock_ok(p.x, p.z, kind):
					ok_n += 1
					good += 1
				var c := Vector2i(int(floor((p.x + 400.0) / 100.0)), int(floor((p.z + 400.0) / 100.0)))
				cells[c] = int(cells.get(c, 0)) + 1
				_dot(img, p, col)
			print("[place] %s %-15s %2d nodes, %2d where rock belongs" % [tag, kind, pts.size(), ok_n])
		var top := 0
		for c in cells: top = maxi(top, int(cells[c]))
		print("[place] %s total %d rock/ore, %d (%.0f%%) where rock belongs, busiest 100 m cell %.1f%%" % [tag, total, good, 100.0 * good / maxf(1, total), 100.0 * top / maxf(1, total)])
		img.save_png(out + "/p65_rocks_%s.png" % tag)
		imgs.append(img)
	var both := Image.create(1610, 800, false, Image.FORMAT_RGB8)
	both.fill(Color.WHITE)
	both.blit_rect(imgs[0], Rect2i(0, 0, 800, 800), Vector2i(0, 0))
	both.blit_rect(imgs[1], Rect2i(0, 0, 800, 800), Vector2i(810, 0))
	both.save_png(out + "/p65_rocks_before_after.png")
	print("[lab] saved %s/p65_rocks_before_after.png (left before, right after)" % out)

## 1 px = 1 m top-down: water blue, climbable cliff dark brown, rocky ground grey, grass green by height, paths tan.
func _base_map(gen: TerrainGen) -> Image:
	var img := Image.create(800, 800, false, Image.FORMAT_RGB8)
	for iz in 800:
		for ix in 800:
			var x := ix - 400.0
			var z := iz - 400.0
			var c: Color
			if gen.is_water(x, z):
				c = Color("5d9ec7")
			elif gen.climbable_at(x, z):
				c = Color("6b4a35")
			elif gen.mask_at(x, z).a > 0.4:
				c = Color("a49d92")
			elif gen.path_dist_at(x, z) < 2.0:
				c = Color("d8c08e")
			else:
				var h := clampf((gen.height_at(x, z) + 2.0) / 30.0, 0.0, 1.0)
				c = Color("7fae5a").lerp(Color("c9d6a0"), h)
			img.set_pixel(ix, iz, c)
	return img

func _dot(img: Image, p: Vector3, col: Color) -> void:
	var cx := int(p.x + 400.0)
	var cz := int(p.z + 400.0)
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var d := dx * dx + dz * dz
			if d > 16: continue
			var x := cx + dx
			var z := cz + dz
			if x < 0 or z < 0 or x >= 800 or z >= 800: continue
			img.set_pixel(x, z, Color.BLACK if d > 9 else col)
