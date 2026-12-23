extends Node3D
## Skill-feel lab (DESIGN v14): a small scene (ground, lake edge, sky, one real Player) that plays a chop, a mine
## and a full fishing catch with the real gameplay code and saves frame-sequence contact sheets.
## Forward+ (software Vulkan), fixed step so the sequences are deterministic:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot.bin \
##     --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 \
##     --fixed-fps 30 res://tests/skillfeel_lab.tscn -- --out=/tmp/skillfeel [--only=chop,mine,fish] [--tree=tree_oak] [--rock=rock_gold]

const CELL := Vector2i(640, 360)

class LabWorld extends Node3D:
	func height_at(_x: float, z: float) -> float:
		return 0.0 if z > -4.0 else -3.0
	func is_water(_x: float, z: float) -> bool:
		return z < -4.0
	func get_spawn_points(_kind: String) -> Array:
		return []
	func water_kind_at(_x: float, _z: float) -> String:
		return "lake"
	func water_surface_at(_x: float, _z: float) -> float:
		return Layout.WATER_Y

## Host-side stand-in for ResourceManager (same calls the nodes make).
class LabManager extends Node:
	var nodes := {}
	var hp := {}
	func send_hit(id: String, dmg: float) -> void:
		var n = nodes[id]
		var max_hp := float(n.def.get("hp", 1.0))
		hp[id] = float(hp.get(id, max_hp)) - dmg
		n.last_hitter = Net.my_id()
		if hp[id] <= 0.001:
			n.hp_changed(0.0)
			n.harvested_by = [Net.my_id()]
			n.set_state(ResourceNode.GRACE, false, Net.my_id())
			n.grant_rewards()
		else:
			n.hp_changed(hp[id] / max_hp)
			n.remote_hit(hp[id] / max_hp, Net.my_id())
	func send_grace_harvest(_id: String) -> void:
		pass

var args := {}
var player: Player
var cam: Camera3D
var mgr: LabManager
var caption: Label
var frames: Array = []       # [{img, t, tag}]
var rec := false
var rec_t := 0.0
var rec_every := 2
var _fc := 0
var tag := ""
var marks: Array = []        # [[t, name]]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_build_world()
	# a stand-in for /root/Main/WorldRoot/World so the Player's water logic (wading, swimming) works in the lab
	var main := Node.new()
	main.name = "Main"
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	var lw := LabWorld.new()
	lw.name = "World"
	wr.add_child(lw)
	main.add_child(wr)
	get_tree().root.add_child.call_deferred(main)
	_run.call_deferred()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("6fb1e6")
	sm.sky_horizon_color = Color("e9d9c0")
	sm.ground_horizon_color = Color("cfd8b8")
	sm.ground_bottom_color = Color("9db27a")
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.1
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color("fff0d2")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	# meadow with a lake edge at z = -4
	_box(Vector3(0, -1.5, 26), Vector3(120, 3, 60), Color("7fae5a"))
	_box(Vector3(0, -3.5, -40), Vector3(120, 1, 80), Color("6c7a5a"))
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 80)
	water.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.25, 0.55, 0.68, 0.82)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.08
	wm.metallic = 0.2
	water.material_override = wm
	water.position = Vector3(0, Layout.WATER_Y, -44)
	add_child(water)
	caption = Label.new()
	caption.position = Vector2(14, 10)
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color.WHITE)
	caption.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.05))
	caption.add_theme_constant_override("outline_size", 8)
	var cl := CanvasLayer.new()
	cl.layer = 90
	cl.add_child(caption)
	add_child(cl)

func _box(pos: Vector3, size: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	mi.material_override = m
	body.add_child(mi)
	add_child(body)

func _process(delta: float) -> void:
	if not rec:
		return
	rec_t += delta
	_fc += 1
	if _fc % rec_every == 0:
		_grab()

func _grab() -> void:
	caption.text = "%s   t=%.2f s" % [tag, rec_t]
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
	frames.append({"img": img, "t": rec_t, "tag": tag})

func mark(n: String) -> void:
	marks.append([rec_t, n])
	print("[lab] %.2f %s" % [rec_t, n])

func wait(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()

func start_rec() -> void:
	frames.clear()
	marks.clear()
	rec_t = 0.0
	_fc = 0
	rec = true

## Frame recorded nearest to time t.
func at(t: float) -> Dictionary:
	var best: Dictionary = frames[0]
	for f in frames:
		if absf(float(f.t) - t) < absf(float(best.t) - t):
			best = f
	return best

func mark_t(n: String, index := 0) -> float:
	var k := 0
	for m in marks:
		if m[1] == n:
			if k == index:
				return float(m[0])
			k += 1
	return -1.0

func save_sheet(times: Array, path: String, cols := 4) -> void:
	rec = false
	var picks := []
	for t in times:
		if float(t) >= 0.0 and not frames.is_empty():
			picks.append(at(float(t)))
	var rows := int(ceil(picks.size() / float(cols)))
	var sheet := Image.create(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.09, 0.08))
	for i in picks.size():
		var img: Image = picks[i].img
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
	sheet.save_png(path)
	print("[lab] saved %s (%d frames of %d recorded)" % [path, picks.size(), frames.size()])

func _make_node(kind: String, pos: Vector3) -> ResourceNode:
	var def: Dictionary = GameplayNodeDefs.DEFS[kind]
	var n: ResourceNode = (load(def.script) as Script).new()
	var id := kind + "_lab"
	n.setup(id, kind, def, mgr)
	n.position = pos
	add_child(n)
	mgr.nodes[id] = n
	return n

func _view(pos: Vector3, look: Vector3, fov := 50.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		add_child(cam)
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(look)
	cam.make_current()

func _place_player(pos: Vector3, face: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.face_towards(face)
	await wait(0.6)

func _run() -> void:
	var out := String(args.get("out", "/tmp/skillfeel"))
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = String(args.get("only", "chop,mine,fish")).split(",")
	GameState.new_world("SkillFeelLab")
	GameState.profile = {"name": "Lab", "appearance": CharacterModel.default_appearance()}
	Inventory.clear()
	Skills.reset()
	StartingKit.give()
	for sk in ["woodcutting", "mining", "fishing"]:
		Skills.add_xp(sk, Skills.xp_for_level(int(args.get("level", "1"))))
	mgr = LabManager.new()
	add_child(mgr)
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Lab", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 6)})
	add_child(player)
	await wait(1.0)
	if "chop" in only:
		await _chop(out)
	if "mine" in only:
		await _mine(out)
	if "fish" in only:
		await _fish(out)
	if "swim" in only:
		await _swim(out)
	if "notch" in only:
		await _notch(out)
	if "bars" in only:
		await _bars(out)
	print("[lab] done")
	get_tree().quit()

# ------------------------------------------------------------------ chopping
func _chop(out: String) -> void:
	var kind := String(args.get("tree", "tree_birch"))
	if args.has("axe"):
		Inventory.add(String(args.axe), 1)
	var tree := _make_node(kind, Vector3(0, 0, 4))
	await _place_player(Vector3(0, 0.05, 4.0 + float(tree.def.get("trunk_r", 0.4)) + 1.25), tree.global_position)
	_view(Vector3(1.9, 1.9, 8.0), Vector3(0.0, 1.05, 4.0), 46.0)      # over the shoulder, like the gameplay camera: the notch faces us
	await wait(0.4)
	var hits := [0]
	var ccb := func(_k, _p):
		hits[0] += 1
		tag = "chop  hit %d" % hits[0]
		mark("impact")
	player.tool_impact.connect(ccb)
	tag = "chop  wind-up"
	start_rec()
	tree.interact(player)
	while tree.state == ResourceNode.READY and rec_t < 30.0:
		await get_tree().process_frame
	mark("felled")
	player.tool_impact.disconnect(ccb)
	tag = "chop  timber!"
	_view(Vector3(6.5, 3.2, 9.5), Vector3(-1.5, 1.2, 3.0), 58.0)
	await wait(3.2)
	var n: int = hits[0]
	var tf := mark_t("felled")
	var times := [mark_t("impact", 0) - 0.3, mark_t("impact", 0) + 0.07, mark_t("impact", 0) + 0.2]
	if n >= 2: times.append(mark_t("impact", 1) + 0.1)
	if n >= 3: times.append(mark_t("impact", n - 2) + 0.1)
	times.append_array([tf + 0.05, tf + 0.4, tf + 0.9, tf + 1.2, tf + 1.45, tf + 1.65, tf + 3.0])
	save_sheet(times, out + "/skillfeel_chop.png")
	tree.queue_free()

# ------------------------------------------------------------------ mining
func _mine(out: String) -> void:
	var kind := String(args.get("rock", "rock_copper"))
	if args.has("pick"):
		Inventory.add(String(args.pick), 1)
	var rock := _make_node(kind, Vector3(10, 0, 4))
	await _place_player(Vector3(10, 0.05, 4.0 + rock.footprint_radius() + 1.0), rock.global_position)
	_view(Vector3(13.4, 1.9, 7.4), Vector3(10.1, 0.9, 4.4), 50.0)
	await wait(0.4)
	var hits := [0]
	var cb := func(_k, _p):
		hits[0] += 1
		tag = "mine  hit %d" % hits[0]
		mark("impact")
	player.tool_impact.connect(cb)
	tag = "mine  wind-up"
	start_rec()
	rock.interact(player)
	while rock.state == ResourceNode.READY and rec_t < 30.0:
		await get_tree().process_frame
	mark("broken")
	tag = "mine  broken"
	await wait(2.6)
	player.tool_impact.disconnect(cb)
	var n: int = hits[0]
	var tb := mark_t("broken")
	var times := [mark_t("impact", 0) - 0.3, mark_t("impact", 0) + 0.07]
	for i in range(1, n - 1):
		if times.size() < 6:
			times.append(mark_t("impact", i) + 0.12)
	times.append_array([tb + 0.05, tb + 0.25, tb + 0.55, tb + 0.9, tb + 1.4, tb + 2.4])
	save_sheet(times, out + "/skillfeel_mine.png")
	rock.queue_free()

# ------------------------------------------------------------------ fishing: fight, catch showcase
func _fish(out: String) -> void:
	var holder := Node3D.new()
	holder.name = "FishHolder"
	add_child(holder)
	var w := LabWorld.new()
	w.name = "World"
	holder.add_child(w)
	var fm := FishingManager.new()
	fm.name = "Fishing"
	holder.add_child(fm)
	await wait(0.2)
	Inventory.add("fishing_rod_starsteel", 1)
	Skills.add_xp("fishing", Skills.xp_for_level(15))
	fm.debug_fast = true
	if cam:
		cam.current = false
	await _place_player(Vector3(0, 0.05, -2.6), Vector3(0, 0, -20))
	if player.camera:
		player.camera.get_camera().make_current()
		player.camera.snap()
	await wait(0.5)
	if args.has("rarity_only"):
		await _rarity(out, fm)
		return
	var fish_id := String(args.get("fish", "koi"))
	var slot := Inventory.slots.find_custom(func(s): return not s.is_empty() and String(s.id) == "fishing_rod_starsteel")
	if slot >= 0 and Inventory.has_method("select"):
		Inventory.select(slot)
	tag = "fish  cast"
	start_rec()
	var s: FishingSession = fm.start_fishing(player, {"pos": Vector3(0.5, Layout.WATER_Y, -9.5), "pool_id": "", "text": "Cast Line", "water": "lake"})
	if s == null:
		print("[lab] FAIL: no fishing session")
		return
	s.auto_hook = true
	var last_state := ""
	var res := [""]
	s.ended.connect(func(r): res[0] = r)
	while res[0] == "" and rec_t < 60.0:
		await get_tree().process_frame
		if not is_instance_valid(s):
			break
		if s.state != last_state:
			last_state = s.state
			mark(s.state)
			tag = "fish  " + s.state
			if s.state == "reel":
				s.fish = FishingSpecies.get_fish(fish_id)
				_view(Vector3(5.5, 1.6, -3.2), Vector3(0.6, -0.2, -6.2), 52.0)     # side view of the fight in the water
			if s.state == "landed" and player.camera:
				player.camera.get_camera().make_current()
		if s.state == "reel" and s.reel and is_instance_valid(s.reel):
			var sim: FishingReelSim = s.reel.sim
			s.reel._force_hold = 1 if sim.fish_pos() > sim.zone_x + sim.zone_w * 0.5 + sim.zone_v * 0.15 else 0
		if s.state == "showcase" and s.showcase and is_instance_valid(s.showcase):
			tag = "catch  " + String(s.showcase.phase)
	mark("ended")
	print("[lab] session result: ", res[0], "  ", fish_id, " in bag: ", Inventory.count(fish_id))
	tag = "catch  in the bag"
	await wait(0.8)
	var tr := mark_t("reel")
	var tl := mark_t("landed")
	var ts := mark_t("showcase")
	var te := mark_t("ended")
	var times := [tr + (tl - tr) * 0.25, tr + (tl - tr) * 0.55, tr + (tl - tr) * 0.85, tl + 0.45,
		ts + 0.15, ts + 0.5, ts + 0.85, ts + 1.2, ts + 1.7, ts + 2.3, te - 0.2, te + 0.6]
	# every recorded frame from the yank to the bag, for a gif of the catch (15 fps)
	DirAccess.make_dir_recursive_absolute(out + "/catch_frames")
	var fi := 0
	for f in frames:
		if float(f.t) >= tl - 0.1 and float(f.t) <= te + 0.7:
			(f.img as Image).save_png(out + "/catch_frames/f%03d.png" % fi)
			fi += 1
	save_sheet(times, out + "/skillfeel_fish_catch.png")
	await _rarity(out, fm)

## Rarity effects side by side: straight to the showcase for each fish, one frame from the hold.
func _rarity(out: String, fm: FishingManager) -> void:
	var Showcase: Script = load("res://src/fishing/fishing_showcase.gd")
	var sheet2 := []
	for id in String(args.get("rarity", "trout,sunscale")).split(","):
		tag = "showcase  " + id
		start_rec()
		var info: Dictionary = fm.prepare_catch(id, "", "", "lake")
		var sc = Showcase.start(fm, player, info)
		while is_instance_valid(sc) and not sc.done:
			await get_tree().process_frame
			if is_instance_valid(sc) and rec_t > 1.9 and sheet2.size() < 16 and rec:
				rec = false
				sheet2.append(at(1.85))
		await wait(0.3)
	frames = sheet2
	var sheet := Image.create(CELL.x * maxi(1, sheet2.size()), CELL.y, false, Image.FORMAT_RGBA8)
	for i in mini(4, sheet2.size()):
		var img: Image = sheet2[i].img
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
	sheet.save_png(out + "/skillfeel_fish_rarity.png")
	print("[lab] saved rarity sheet (%d)" % sheet2.size())

# ------------------------------------------------------------------ swimming: treading water, then breaststroke
func _swim(out: String) -> void:
	print("[lab] swim clips: ", CharacterModel.has_animation("hv/swim_idle"), " ", CharacterModel.has_animation("hv/swim_forward"), "  can_swim=", player.call("_can_swim"))
	if args.has("body"):
		var ap := CharacterModel.default_appearance()
		ap["body"] = String(args.body)
		player.set_appearance(ap)
		await wait(0.5)
	player.global_position = Vector3(0, 0.05, -3.0)
	player.velocity = Vector3.ZERO
	player.face_towards(Vector3(0, 0, -30))
	await wait(0.6)
	tag = "swim  walking in"
	start_rec()
	var got_in := -1.0
	var go := -1.0
	Input.action_press("move_forward")
	while rec_t < 16.0:
		await get_tree().process_frame
		var p := player.global_position
		_view(p + Vector3(4.4, Layout.WATER_Y - p.y + 1.5, -1.2), Vector3(p.x, Layout.WATER_Y + 0.1, p.z), 46.0)
		var swimming: bool = player.is_swimming()
		if swimming and got_in < 0.0:
			got_in = rec_t
			mark("in")
			Input.action_release("move_forward")
			tag = "swim  treading water"
		if got_in >= 0.0 and go < 0.0 and rec_t > got_in + 3.0:
			go = rec_t
			mark("go")
			Input.action_press("move_forward")
			tag = "swim  breaststroke"
		if go >= 0.0 and rec_t > go + 4.2:
			break
	Input.action_release("move_forward")
	print("[lab] swim: in=%.2f go=%.2f swimming=%s speed=%.2f y=%.2f fx=%s" % [got_in, go, player.is_swimming(), float(player.net_speed), player.global_position.y, player.get_node_or_null("WaterSwimFx") != null])
	if got_in < 0.0:
		print("[lab] FAIL: never entered the swim state")
		return
	DirAccess.make_dir_recursive_absolute(out + "/swim_frames")
	var fi := 0
	for f in frames:
		if float(f.t) >= got_in - 0.8:
			(f.img as Image).save_png(out + "/swim_frames/f%03d.png" % fi)
			fi += 1
	save_sheet([got_in - 0.5, got_in + 0.1, got_in + 0.9, got_in + 1.7, got_in + 2.5, go + 0.5, go + 1.0, go + 1.5, go + 2.0, go + 2.5, go + 3.2, go + 4.0], out + "/skillfeel_swim.png")

# ------------------------------------------------------------------ notch close-up: no player in the way
func _notch(out: String) -> void:
	var shots: Array = []
	var x := 20.0
	for kind in ["tree_birch", "tree_oak"]:
		var tree := _make_node(kind, Vector3(x, 0, 4))
		await wait(0.3)
		# the chopper stands on +Z; hit it twice (about half its health)
		player.global_position = Vector3(x, 0.05, 6.5)
		await wait(0.1)
		var dmg := float(tree.def.hp) * 0.3
		mgr.send_hit(tree.node_id, dmg)
		await wait(0.2)
		mgr.send_hit(tree.node_id, dmg)
		player.global_position = Vector3(x + 30, 0.05, 30)     # out of the shot
		await wait(0.4)
		var r := float(tree.get("_trunk_r"))
		print("[lab] notch %s: y=%.2f trunk r=%.2f decal=%s" % [kind, float(tree.get("_notch_y")), r, str(tree.get("_notch"))])
		var aim: Vector3 = tree.global_position + Vector3(0, float(tree.get("_notch_y")), 0)
		_view(aim + Vector3(0.9, 0.35, 2.4 + r), aim, 40.0)
		await wait(0.2)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		img.convert(Image.FORMAT_RGBA8)
		shots.append(img)
		x += 12.0
	var sheet := Image.create(CELL.x * shots.size(), CELL.y, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
	sheet.save_png(out + "/skillfeel_notch.png")
	print("[lab] saved notch sheet")

# ------------------------------------------------------------------ health bar v2 variants (for the AD)
## --only=bars [--styles=node,strike,player] [--tree=tree_birch]: chops a tree per bar placement with a still camera and saves a strip
## (first hit: before / contact / easing / landed, a later hit, almost done, felled) plus a weak-tool hint frame,
## and every recorded frame as PNG under out/bar_<style>/ for a GIF.
func _bars(out: String) -> void:
	const Bar := preload("res://src/gameplay/node_health_bar.gd")
	rec_every = 1
	for st in String(args.get("styles", "node,strike,player")).split(","):
		Bar.style_override = st
		mgr.hp.clear()      # each variant chops a fresh tree (the lab ids repeat)
		var tree := _make_node(String(args.get("tree", "tree_birch")), Vector3(0, 0, 4))
		await _place_player(Vector3(0, 0.05, 4.0 + float(tree.def.get("trunk_r", 0.4)) + 1.25), tree.global_position)
		_view(Vector3(1.7, 2.1, 8.3), Vector3(0.0, 1.45, 4.6), 44.0)
		await wait(0.3)
		var hits := [0]
		var ccb := func(_k, _p):
			hits[0] += 1
			tag = "bar %s  hit %d" % [st, hits[0]]
			mark("impact")
		player.tool_impact.connect(ccb)
		tag = "bar %s" % st
		start_rec()
		tree.interact(player)
		while tree.state == ResourceNode.READY and rec_t < 40.0:
			await get_tree().process_frame
		mark("felled")
		await wait(0.6)
		player.tool_impact.disconnect(ccb)
		var n: int = hits[0]
		var i0 := mark_t("impact", 0)
		var times := [i0 - 0.05, i0 + 0.03, i0 + 0.12, i0 + 0.32, i0 + 0.7]
		if n >= 2: times.append(mark_t("impact", 1) + 0.06)
		if n >= 3: times.append(mark_t("impact", n - 2) + 0.4)
		times.append(mark_t("felled") + 0.05)
		rec = false
		var dir := out + "/bar_" + st
		DirAccess.make_dir_recursive_absolute(dir)
		var k := 0
		for f in frames:
			if float(f.t) >= i0 - 0.3 and float(f.t) <= i0 + 2.4:
				(f.img as Image).save_png(dir + "/f%04d.png" % k)
				k += 1
		save_sheet(times, out + "/skillfeel_bar_%s.png" % st)
		tree.queue_free()
		await wait(0.3)
		# weak tool: an elder tree with a worn axe shows the hint line
		mgr.hp.clear()
		var elder := _make_node("tree_elder", Vector3(0, 0, 4))
		await _place_player(Vector3(0, 0.05, 4.0 + float(elder.def.get("trunk_r", 0.4)) + 1.25), elder.global_position)
		_view(Vector3(3.5, 3.4, 13.5), Vector3(0.0, 1.8, 4.6), 48.0)
		tag = "bar %s  weak tool" % st
		start_rec()
		player.tool_impact.connect(ccb)
		elder.interact(player)
		while mark_t("impact", 0) < 0.0 and rec_t < 4.0:
			await get_tree().process_frame
		await wait(0.2)
		await RenderingServer.frame_post_draw
		var full := get_viewport().get_texture().get_image()     # full resolution, cropped round the bar for the AD
		var bar_node = elder.get_meta("health_bar") if elder.has_meta("health_bar") else null
		if bar_node and is_instance_valid(bar_node):
			var c: Vector2 = (bar_node as Control).position + Vector2(52, 14)
			var r := Rect2i(Vector2i(int(c.x) - 160, int(c.y) - 45), Vector2i(320, 90)).intersection(Rect2i(Vector2i.ZERO, full.get_size()))
			var crop := full.get_region(r)
			crop.resize(r.size.x * 3, r.size.y * 3, Image.INTERPOLATE_NEAREST)
			crop.save_png(out + "/skillfeel_bar_%s_hint_zoom.png" % st)
		await wait(1.2)
		player.tool_impact.disconnect(ccb)
		save_sheet([mark_t("impact", 0) + 0.15], out + "/skillfeel_bar_%s_hint.png" % st, 1)
		elder.queue_free()
		await wait(0.3)
	Bar.style_override = ""
	rec_every = 2
