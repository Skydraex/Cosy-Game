extends RefCounted
## Events team screenshot tour: forces each world event, frames it and saves PNGs.
##   tools/godot.sh --shot /tmp/ev_end.png 6 --script=res://tests/events_steps.gd --ev=starfall,grand_oak --out=/tmp/ev
## --ev: comma list or "all" (default). --out: file prefix. --act=1 also plays the interaction.
## Adds a test-only light/sky if the World part has none (other teams may be mid-rewrite).

const ALL := ["starfall", "grand_oak", "golden_shoal", "wisp_chase", "merchant", "rainbow_bloom",
	"lantern_night", "giant_crop", "ore_surge", "mushroom_ring", "lost_pet"]
const HOURS := {"starfall": 22.5, "grand_oak": 10.0, "golden_shoal": 7.0, "wisp_chase": 18.5, "merchant": 9.5,
	"rainbow_bloom": 10.5, "lantern_night": 20.5, "giant_crop": 6.5, "ore_surge": 13.0, "mushroom_ring": 21.0, "lost_pet": 15.0}

static func run(tree: SceneTree) -> void:
	var st: Node = tree.root.get_node("SmokeTest")
	var mgr: Node = tree.root.get_node_or_null("Main/WorldRoot/Events")
	if mgr == null or not mgr.has_method("force_event"):
		print("[ev] no event manager!")
		return
	var out := String(st.args.get("out", "/tmp/ev"))
	var list: Array = ALL if String(st.args.get("ev", "all")) == "all" else Array(String(st.args.get("ev")).split(","))
	var do_act := String(st.args.get("act", "0")) == "1"
	_ensure_light(tree)
	var me: Node3D = Net.local_player()
	print("[ev] local player: ", me)
	mgr.event_started.connect(func(id): print("[ev] started ", id))
	mgr.event_ended.connect(func(id, p): print("[ev] ended ", id, " ", p))
	mgr.event_attended.connect(func(id): print("[ev] attended ", id))
	print("[ev] plan: ", mgr.plan_today())
	for id in list:
		GameState.world.time.minute = int(HOURS.get(id, 12.0) * 60.0) % 1440
		GameState.set_time(GameState.day(), GameState.world.time.minute)
		_mood(tree, float(HOURS.get(id, 12.0)))
		if id == "giant_crop":
			_plant_test_crops(tree)
		await tree.create_timer(0.6).timeout
		var u: String = mgr.force_event(id)
		print("[ev] force ", id, " -> ", u)
		if u == "":
			continue
		var n: Node3D = mgr.event_node(u)
		await tree.create_timer(0.4).timeout
		var at: Vector3 = n.global_position
		if n.has_method("tracker_pos"):
			at = n.tracker_pos()
		if n.has_method("pet_pos"):
			at = n.pet_pos()
		if me:
			_place(me, at + Vector3(0, 0, 7.0))
		var shot := _framing(id)
		await tree.create_timer(float(shot.get("wait", 2.5))).timeout
		if n.has_method("tracker_pos") and id in ["starfall"]:
			at = n.tracker_pos()
			if me: _place(me, at + Vector3(2.5, 0, 4.0))
		var look_at: Vector3 = at + shot.get("target", Vector3(0, 1.5, 0))
		_look(tree, look_at, shot.get("offset", Vector3(0, 6, 14)))
		await tree.create_timer(0.3).timeout
		await st.snap("%s_%s.png" % [out, id])
		if id == "rainbow_bloom" and n.has_method("arc_centre"):
			var tv := (Layout.VILLAGE - at)
			tv.y = 0
			tv = tv.normalized()
			shot["offset2"] = tv * 95.0 + Vector3(0, -17.0, 0)
			shot["target2"] = (n.arc_centre() - at) * 0.6 + Vector3(0, 22, 0)
		if shot.has("offset2"):
			_look(tree, at + shot.get("target2", Vector3(0, 1.5, 0)), shot.offset2)
			await tree.create_timer(0.3).timeout
			await st.snap("%s_%s_b.png" % [out, id])
		if do_act and me:
			await _act(tree, st, mgr, n, id, me, out)
		_release_cam(tree)
		mgr.end_event(u)
		await tree.create_timer(1.6).timeout
	print("[ev] active after: ", mgr.active_events())

static func _framing(id: String) -> Dictionary:
	match id:
		"starfall": return {"wait": 9.0, "offset": Vector3(-6, 5, 10), "target": Vector3(0, 1.2, 0), "offset2": Vector3(-20, 14, 30), "target2": Vector3(0, 10, -20)}
		"grand_oak": return {"wait": 3.5, "offset": Vector3(4, 6, 22), "target": Vector3(0, 6, 0)}
		"golden_shoal": return {"wait": 3.0, "offset": Vector3(0, 7, 14), "target": Vector3(0, 0.5, 0)}
		"wisp_chase": return {"wait": 2.0, "offset": Vector3(2, 3, 7), "target": Vector3(0, 1.4, 0)}
		"merchant": return {"wait": 3.0, "offset": Vector3(3, 4, 11), "target": Vector3(0, 1.6, 0)}
		"rainbow_bloom": return {"wait": 3.0, "offset": Vector3(0, 5, 12), "target": Vector3(0, 1, 0), "offset2": Vector3(0, 3, 30), "target2": Vector3(0, 12, -40)}
		"lantern_night": return {"wait": 6.0, "offset": Vector3(0, 6, 18), "target": Vector3(0, 4, 0)}
		"giant_crop": return {"wait": 2.5, "offset": Vector3(3, 4, 9), "target": Vector3(0, 1.8, 0)}
		"ore_surge": return {"wait": 3.0, "offset": Vector3(0, 7, 14), "target": Vector3(0, 1, 0)}
		"mushroom_ring": return {"wait": 2.5, "offset": Vector3(0, 5, 10), "target": Vector3(0, 0.6, 0)}
		"lost_pet": return {"wait": 2.0, "offset": Vector3(1.5, 1.6, 3.5), "target": Vector3(0, 0.4, 0)}
	return {}

## Plays each event's main interaction so we can see the reactions.
static func _act(tree: SceneTree, st: Node, mgr: Node, n: Node3D, id: String, me: Node3D, out: String) -> void:
	var inters: Array = n.find_children("*", "", true, false).filter(func(c): return c.is_in_group("interactable"))
	if inters.is_empty():
		return
	var t: Node3D = inters[0]
	if id == "lost_pet" and inters.size() > 1:
		t = inters.filter(func(c): return String(c.get("tag")) == "pet")[0]
	_place(me, t.global_position + Vector3(0, 0, 1.6))
	print("[ev] act ", id, ": ", t.get_interact_text(me))
	t.interact(me)
	await tree.create_timer(1.4).timeout
	_look(tree, t.global_position + Vector3(0, 1.2, 0), Vector3(3, 3, 6))
	await tree.create_timer(0.1).timeout
	await st.snap("%s_%s_act.png" % [out, id])
	await tree.create_timer(4.0).timeout

static func _place(me: Node3D, p: Vector3) -> void:
	var y := 0.0
	var w := me.get_tree().root.get_node_or_null("Main/WorldRoot/World")
	if w and w.has_method("height_at"): y = w.height_at(p.x, p.z)
	me.global_position = Vector3(p.x, y + 0.1, p.z)
	if me is CharacterBody3D: me.velocity = Vector3.ZERO

static func _look(tree: SceneTree, target: Vector3, offset: Vector3) -> void:
	var cam: Camera3D = tree.root.get_node_or_null("EventsShotCam")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "EventsShotCam"
		cam.fov = 58
		cam.far = 600
		tree.root.add_child(cam)
	cam.make_current()
	cam.global_position = target + offset
	cam.look_at(target, Vector3.UP)

static func _release_cam(tree: SceneTree) -> void:
	var cam: Camera3D = tree.root.get_node_or_null("EventsShotCam")
	if cam: cam.clear_current(true)

static func _ensure_light(tree: SceneTree) -> void:
	var has_sun := tree.root.find_children("*", "DirectionalLight3D", true, false).size() > 0
	var has_env := tree.root.find_children("*", "WorldEnvironment", true, false).size() > 0
	print("[ev] world sun=", has_sun, " env=", has_env)
	if has_sun and has_env: return
	var env := Node3D.new()
	env.name = "EventsTestEnv"
	tree.root.get_node("Main/WorldRoot").add_child(env)
	if not has_sun:
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.8, 0.6, 0)
		sun.light_energy = 0.9
		sun.shadow_enabled = true
		env.add_child(sun)
	if not has_env:
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("1d2a4a")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("8090c0")
		e.ambient_light_energy = 0.6
		e.glow_enabled = true
		e.glow_intensity = 0.9
		e.glow_bloom = 0.15
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = e
		env.add_child(we)

static func _plant_test_crops(tree: SceneTree) -> void:
	var farm: Node = tree.root.get_node_or_null("Main/WorldRoot/Farm")
	var plots: Dictionary = GameState.world.get("plots", {})
	if not plots.has("0"): plots["0"] = {"owner": "", "help": true, "tiles": {}, "buildings": {}}
	var p: Dictionary = plots["0"]
	p.owner = String(GameState.profile.get("name", "Tester"))
	if not p.has("tiles"): p["tiles"] = {}
	for x in range(6, 10):
		for z in range(6, 9):
			p.tiles["%d,%d" % [x, z]] = {"crop": "pumpkin", "days": 9, "watered": true}
	if farm and farm.has_method("_apply_tiles"):
		farm._apply_tiles(0, p.tiles)

## In the lab (test-only fallback env) tint light/sky by hour so night events are judged at night.
static func _mood(tree: SceneTree, h: float) -> void:
	var env_node := tree.root.find_child("GameplayFallbackEnv", true, false)
	if env_node == null: return
	var night := h >= 20.0 or h < 5.5
	var dusk := (h >= 17.5 and h < 20.0) or (h >= 5.5 and h < 7.5)
	for c in env_node.get_children():
		if c is DirectionalLight3D:
			c.light_energy = 0.25 if night else (0.6 if dusk else 0.85)
			c.light_color = Color("8fa6ff") if night else (Color("ffc08a") if dusk else Color("fff1d6"))
		elif c is WorldEnvironment:
			var e: Environment = c.environment
			e.glow_enabled = true
			e.glow_intensity = 0.8
			e.glow_bloom = 0.1
			var psm: ProceduralSkyMaterial = e.sky.sky_material
			psm.sky_top_color = Color("101a3a") if night else (Color("6b6fb0") if dusk else Color("5aa7e0"))
			psm.sky_horizon_color = Color("2a3566") if night else (Color("f2a27a") if dusk else Color("cfe6f2"))
			psm.ground_horizon_color = psm.sky_horizon_color
			e.ambient_light_energy = 0.35 if night else 0.55
