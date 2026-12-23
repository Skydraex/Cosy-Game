extends Node
## Village interiors lab (DESIGN v13): the real VillageInteriors sites + InteriorsManager on a lawn, no full world.
## Logic checks print "[interiors] PASS/FAIL ..."; with a display it also saves review shots.
##   headless logic:  tools/godot.sh --headless res://tests/interiors_lab.tscn
##   shots (xvfb):    ... res://tests/interiors_lab.tscn -- --shots [--only=smithy,tavern] [--out=/tmp/int]
## The stand-in player is the real CharacterModel (1.86 m build) in group local_player.

var mgr: Node
var cam: Camera3D
var me: Node3D
var wr: Node3D
var fails := 0
var checks := 0
var out_dir := "/tmp/int"

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("[interiors] FAIL ", what)

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="): return a.get_slice("=", 1)
	return def

func _ready() -> void:
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.in_game = false
	out_dir = _arg("out", out_dir)
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	wr = Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	_env()
	VillageInteriors.reset()
	var village := Node3D.new()
	village.name = "Village"
	wr.add_child(village)
	var only_sites := _arg("only", "")
	for b in WorldVillage.RING:
		if VillageInteriors.handles(b[2]):
			if only_sites != "" and not VillageInteriors.site_for_model(b[2]) in only_sites.split(","): continue   # shots: less memory
			VillageInteriors.build_site(b[2], deg_to_rad(b[0]), village)
	mgr = load("res://src/interiors/interiors_manager.gd").new()
	mgr.name = "Interiors"
	wr.add_child(mgr)
	cam = Camera3D.new()
	cam.fov = 55
	wr.add_child(cam)
	cam.current = true
	me = _stand_in()
	wr.add_child(me)
	await get_tree().process_frame
	await get_tree().process_frame
	if only_sites == "": await _logic()
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--shots"):
		await _shots()
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--extras"):
		await _extras()
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--probe-roof"):
		await _probe_roof()
	print("[interiors] %s %d/%d checks" % ["PASS" if fails == 0 else "FAILED", checks - fails, checks])
	get_tree().quit(1 if fails > 0 else 0)

func _stand_in() -> Node3D:
	var holder: Node3D = load("res://tests/interiors_standin.gd").new()
	holder.name = "StandIn"
	holder.add_to_group("local_player")
	holder.add_to_group("player")
	var m := CharacterModel.new()
	holder.add_child(m)
	holder.set("model", m)
	m.set_appearance(CharacterModel.default_appearance())
	m.play("Idle", true)
	return holder

func _env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sun_angle_max = 0.0          # no sun disc: at dusk it reads as a floating orange light in a lab frame
	sm.sky_top_color = Color(0.45, 0.65, 0.95)
	sm.sky_horizon_color = Color(0.95, 0.85, 0.75)
	sm.ground_horizon_color = Color(0.7, 0.75, 0.6)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	we.environment = e
	if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		var ld: Script = load("res://src/lookdev/lookdev.gd")
		if ld.get_script_method_list().any(func(m): return m.name == "environment"):
			we.environment = ld.call("environment")
	wr.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40, -35, 0)
	wr.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.62, 0.3)
	g.material_override = gm
	wr.add_child(g)

# ------------------------------------------------------------------ logic
func _logic() -> void:
	for i in 3: await get_tree().physics_frame
	var bs: Array = VillageInteriors.buildings
	ok(bs.size() == 5, "five sites built (got %d)" % bs.size())
	# no two buildings overlap (rooms + 0.6 m eave margin, world space)
	var polys: Array = []
	for b in bs:
		for c in b.footprint_corners():
			polys.append([b.site_id, PackedVector2Array([Vector2(c[0].x, c[0].z), Vector2(c[1].x, c[1].z), Vector2(c[2].x, c[2].z), Vector2(c[3].x, c[3].z)])])
	for i in polys.size():
		for j in range(i + 1, polys.size()):
			if polys[i][0] == polys[j][0]: continue
			ok(Geometry2D.intersect_polygons(polys[i][1], polys[j][1]).is_empty(), "footprints %s / %s do not overlap" % [polys[i][0], polys[j][0]])
	for b in bs:
		var id: String = b.site_id
		for c in b.footprint_corners():
			for p in c:
				ok(Vector2(p.x, p.z).length() < TerrainGen.VILLAGE_FLAT, "%s corner inside the flat village pad (%.1f m)" % [id, Vector2(p.x, p.z).length()])
		# scale rules: door clear >= 1.2 x 2.3, ceiling >= 3.2
		ok(HouseKit.OPEN_HALF * 2.0 >= 1.2 and HouseKit.ARCH_SPRING + HouseKit.OPEN_HALF >= 2.3, "door size")
		ok(HouseKit.WALL_H - 0.25 >= 3.2, "ceiling height")
		# door: just inside is inside, just outside is not (locked boutique: never inside)
		if b.locked:
			ok(not b.contains(b.door_in_world()), "%s is locked" % id)
		else:
			ok(b.contains(b.door_in_world()), "%s door_in is inside" % id)
			ok(not b.contains(b.door_out_world()), "%s door_out is outside" % id)
			ok(VillageInteriors.building_at(b.door_in_world()) == b, "%s building_at" % id)
			ok(absf(VillageInteriors.floor_y(b.door_in_world().x, b.door_in_world().z) - HouseKit.FLOOR_Y) < 0.01, "%s floor height" % id)
		# every marker is inside its building (or just outside for *_door) and not inside a fixture collider
		var wm: Dictionary = b.world_markers()
		for k in wm:
			var p: Vector3 = wm[k][0]
			if b.locked: continue
			ok(b.contains(p), "%s marker %s inside" % [id, k])
			var seat: bool = k.contains("seat") or k.contains("stool") or k.contains("dice") or k == "tavern_hearth"
			if not seat:     # seats sit on their chair / stool / bench on purpose
				ok(not _in_collider(b, p), "%s marker %s is clear of furniture" % [id, k])
		# stations: reachable (a free standing spot within the station radius) and labelled
		for st in b.stations:
			ok(st.label != "" and st.panel != "", "%s station has label + panel" % id)
			ok(_reachable(b, st), "%s station '%s' reachable" % [id, st.label])
		# entrances lead inside
		if not b.locked:
			for k in wm:
				var e: Array = b.entry_points(wm[k][0])
				ok(b.contains(e[1]) and not b.contains(e[0]), "%s entry for %s" % [id, k])
	# required markers exist
	var all := {}
	for b in bs: all.merge(b.world_markers())
	for k in ["smithy_anvil", "smithy_forge", "smithy_counter", "workbench", "tavern_bar", "tavern_hearth", "tavern_dice_1", "tavern_dice_2",
			"tavern_dice_3", "tavern_seat_1", "tavern_seat_8", "tavern_stage", "kitchen_range", "kitchen_pass", "cooking_station",
			"market_stall", "shop", "store_counter", "wardrobe", "tailor_mirror", "boutique_door"]:
		ok(all.has(k), "marker " + k)
	# required stations
	var panels := {}
	for b in bs:
		for st in b.stations: panels["%s/%s/%s" % [b.site_id, st.panel, ",".join(PackedStringArray(st.panel_data.get("groups", [])))]] = true
	for k in ["smithy/crafting/Smelting", "smithy/crafting/Tools", "smithy/smith/", "smithy/crafting/", "tavern/dice/", "tavern/pairs/", "tavern/crafting/", "tavern/chef/", "store/shop/", "tailor/wardrobe/"]:
		ok(panels.has(k), "station " + k)
	# NPC door routing
	var sm: Node3D = VillageInteriors.building("smithy")
	var route: PackedVector3Array = mgr._portal(Vector3(0, 0, 0), sm.world_markers()["smithy_anvil"][0])
	ok(route.size() == 3 and not sm.contains(route[0]) and sm.contains(route[1]), "route into the smithy goes through the door")
	route = mgr._portal(sm.world_markers()["smithy_anvil"][0], Vector3(0, 0, 0))
	ok(route.size() == 3 and sm.contains(route[0]) and not sm.contains(route[1]), "route out of the smithy goes through the door")
	ok(mgr._portal(Vector3(0, 0, 0), Vector3(5, 0, 5)).is_empty(), "outdoor routes are untouched")
	# inside detection drives the cut-away
	me.global_position = sm.door_in_world()
	mgr._process(0.1)
	ok(mgr.current == sm and sm.inside, "standing inside sets the current building")
	me.global_position = Vector3(0, 0, 0)
	mgr._process(0.1)
	ok(mgr.current == null and not sm.inside, "leaving clears it")
	await _logic_doors()
	await _logic_wall_props()
	_logic_wear()
	_logic_dice()

# ------------------------------------------------------------------ P47: every doorway is walkable and clear
## For each building: the front door, every archway open to the street and every archway between two rooms. A 1.86 m
## player capsule (r 0.35) must sweep straight through from 1.6 m on one side to 1.8 m on the other, and no fixture
## collider may sit in the walkway box (1.4 m wide, 1.8 m deep on each side of the opening), which also covers the
## inward door swing.
## QA's prop_in_collider test (tests/qa_overlap_sweep.gd), on every fixture against the rooms' wall colliders: the prop's
## mesh box shrunk by 10 cm a side (and 10 cm off the bottom) must touch no wall. The wall collider stands 5 cm proud of the
## plaster, so a shelf that looks flush can still fail (QA v2 S2, PantryShelf73).
func _logic_wall_props() -> void:
	await get_tree().physics_frame
	var space := get_viewport().get_world_3d().direct_space_state
	for b in VillageInteriors.buildings:
		var fx: Node = b.get_node_or_null("Fixtures")
		if fx == null: continue
		var bad: Array = []
		for n in fx.get_children():
			if not (n is Node3D): continue
			var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
			var lb := AABB()
			var have := false
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var bx: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
				lb = bx if not have else lb.merge(bx)
				have = true
			if not have: continue
			var sc: Vector3 = (n as Node3D).global_transform.basis.get_scale()
			var size := Vector3(lb.size.x * sc.x, lb.size.y * sc.y, lb.size.z * sc.z) - Vector3.ONE * 0.2
			if size.x <= 0.04 or size.y <= 0.04 or size.z <= 0.04: continue
			size.y = maxf(size.y - 0.1, 0.04)
			var box := BoxShape3D.new()
			box.size = size
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D((n as Node3D).global_transform.basis.orthonormalized(), (n as Node3D).global_transform * lb.get_center() + Vector3(0, 0.05, 0))
			for hit in space.intersect_shape(q, 8):
				var col: Node = hit.collider
				if col and String(col.get_path()).contains("/Room_") and col.name == "Body":
					bad.append("%s x %s" % [n.name, col.get_parent().name])
		ok(bad.is_empty(), "%s: no fixture sits >10 cm inside a wall collider %s" % [b.site_id, bad])

func _logic_doors() -> void:
	var body := CharacterBody3D.new()
	body.collision_mask = 1
	body.collision_layer = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.86
	cs.shape = cap
	cs.position.y = 0.93
	body.add_child(cs)
	wr.add_child(body)
	await get_tree().physics_frame
	var space := body.get_world_3d().direct_space_state
	for b in VillageInteriors.buildings:
		if b.locked:
			# closed shop: the barrier still blocks the door, but sits behind the facade so a wall-hugging capsule outside is clear
			var y0 := HouseKit.FLOOR_Y + 0.06
			var oa: Vector3 = b.to_global(Vector3(0, y0, 1.6))
			body.global_position = oa
			ok(body.test_move(body.global_transform, b.to_global(Vector3(0, y0, -1.8)) - oa), "%s locked door: the barrier blocks entry" % b.site_id)
			var qc := PhysicsShapeQueryParameters3D.new()
			qc.shape = cap
			qc.transform = Transform3D(Basis(), b.to_global(Vector3(0, y0 + 0.93, 0.37)))
			qc.collision_mask = 1
			var proud: Array = []
			for r in space.intersect_shape(qc, 8):
				var par: Node = (r.collider as Node).get_parent()
				if par != null and par.has_method("set_open"): proud.append(String((r.collider as Node).name))
			ok(proud.is_empty(), "%s locked door: barrier does not stand proud of the facade %s" % [b.site_id, proud])
			continue
		var id: String = b.site_id
		var passages: Array = []    # [label, a (local), b (local)] across the opening, both on the floor
		passages.append(["front door", Vector3(0, 0, 1.6), Vector3(0, 0, -1.8)])
		for a in b._open_arches:
			var m: Vector3 = a[0]
			var o: Vector3 = a[1]
			passages.append(["street arch", m + o * 1.6, m - o * 1.8])
		for k in b.house.get("doors", []):
			var parts := String(k).split(",")
			var mid: Vector3 = b.origin() + Vector3(float(parts[0]) * 0.5 * HouseKit.U, 0, float(parts[1]) * 0.5 * HouseKit.U)
			for axis in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
				var pa: Vector3 = mid + axis * 1.4
				var pb: Vector3 = mid - axis * 1.4
				if b.contains(b.to_global(pa + Vector3(0, 0.3, 0))) and b.contains(b.to_global(pb + Vector3(0, 0.3, 0))):
					passages.append(["arch " + String(k), pa, pb])
		for pz in passages:
			var la: Vector3 = pz[1]
			var lb: Vector3 = pz[2]
			var y := HouseKit.FLOOR_Y + 0.06
			var wa: Vector3 = b.to_global(Vector3(la.x, y, la.z))
			var wb: Vector3 = b.to_global(Vector3(lb.x, y, lb.z))
			body.global_position = wa
			var hit: bool = body.test_move(body.global_transform, wb - wa)
			ok(not hit, "%s %s: the player capsule walks straight through" % [id, pz[0]])
			# fixture footprints in the walkway / door swing
			var dir: Vector3 = wb - wa
			dir.y = 0
			var mid_w: Vector3 = (wa + wb) * 0.5
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.4, 1.6, dir.length())
			q.shape = box
			q.transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), mid_w + Vector3(0, 0.95, 0))
			q.collision_mask = 1
			var blockers: Array = []
			for r in space.intersect_shape(q, 16):
				if r.collider in b._extra_bodies: blockers.append(String((r.collider as Node).get_parent().name))
			ok(blockers.is_empty(), "%s %s: walkway and door swing clear of props %s" % [id, pz[0], blockers])
	body.queue_free()

func _in_collider(b: Node3D, p: Vector3) -> bool:
	for body in b._extra_bodies:
		var cs: CollisionShape3D = body.get_child(0)
		var bs: BoxShape3D = cs.shape
		var l: Vector3 = cs.global_transform.affine_inverse() * (p + Vector3(0, 0.5, 0))
		if absf(l.x) < bs.size.x * 0.5 - 0.02 and absf(l.z) < bs.size.z * 0.5 - 0.02 and absf(l.y) < bs.size.y * 0.5: return true
	return false

func _reachable(b: Node3D, st: Node3D) -> bool:
	var c: Vector3 = st.get_interact_position()
	for i in 16:
		var a := TAU * i / 16.0
		for r in [0.9, 1.3, st.radius - 0.2]:
			var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * r
			p.y = b.global_position.y + HouseKit.FLOOR_Y
			if b.contains(p, -0.3) and not _in_collider(b, p): return true
	return false

func _logic_wear() -> void:
	GameState.profile = {"name": "Tester", "appearance": {}}
	Inventory.clear()
	Skills.reset()
	Inventory.add("axe", 1)
	Inventory.add_coins(5000)
	ok(ToolWear.wears("axe") and not ToolWear.wears("carrot"), "is_tool")
	ok(is_equal_approx(ToolWear.condition("axe"), 1.0) and ToolWear.power("axe") == 1.0, "new tool is perfect")
	ok(int(ToolWear.repair_cost("axe").coins) == 0 and not ToolWear.can_repair("axe"), "nothing to repair on a new tool")
	ToolWear.use("axe", 70)
	ok(ToolWear.state_name("axe") == "Worn" and is_equal_approx(ToolWear.power("axe"), 0.85), "worn below 50%")
	ToolWear.use("axe", 30)
	ok(ToolWear.state_name("axe") == "Badly worn" and is_equal_approx(ToolWear.power("axe"), 0.7), "badly worn below 20%")
	ToolWear.use("axe", 500)
	ok(ToolWear.condition("axe") == 0.0 and is_equal_approx(ToolWear.power("axe"), 0.55), "blunt at 0% but still works")
	ok(Inventory.has("axe"), "a blunt tool is never lost")
	ok(is_equal_approx(ToolWear.power_for_kind("axe"), 0.55), "power_for_kind follows the tool in the bag")
	var cost: Dictionary = ToolWear.repair_cost("axe")
	ok(int(cost.coins) == 20 and String(cost.item) == "stone", "full repair of a tier-1 tool costs 20 coins + 1 stone")
	ok(not ToolWear.can_repair("axe"), "cannot repair without the material")
	Inventory.add("stone", 2)
	var coins0 := Inventory.coins
	ok(ToolWear.repair("axe") and ToolWear.uses("axe") == 0 and Inventory.coins == coins0 - 20 and Inventory.count("stone") == 1, "repair restores the tool and charges")
	# saved with the character profile
	ToolWear.use("axe", 10)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.profile))
	ok(int(saved.get("tool_wear", {}).get("axe", 0)) == 10, "wear is in the saved profile")
	# manuals gate tool tiers
	Skills.add_xp("woodcutting", 100000)
	ok(not Recipes.is_learned("axe_copper"), "copper axe recipe needs the manual")
	ok(Crafting.lock_reason("axe_copper").contains("Copper Toolmaking"), "lock reason names the manual")
	ok(ToolWear.manual_block(3) != "", "iron manual needs copper first")
	ok(ToolWear.buy_manual(2) and Recipes.is_learned("axe_copper") and Recipes.is_learned("pickaxe_copper"), "buying the copper manual unlocks copper tools")
	ok(not Recipes.is_learned("axe_iron"), "iron still locked")
	ok(Recipes.is_learned("copper_bar") and Recipes.is_learned("plank"), "bars and planks need no manual")
	# crafting a tool gives a fresh one
	Inventory.add("copper_bar", 3); Inventory.add("log", 6)
	ok(Crafting.craft("axe_copper") and ToolWear.uses("axe_copper") == 0, "a crafted tool is new")
	# chef recipes
	Skills.reset()
	ok(not Recipes.is_learned("berry_pie") and Recipes.is_learned("baked_potato"), "berry pie is taught by the chef, baked potato is a starter")
	ok(ToolWear.chef_block("berry_pie", 5).begins_with("Cooking"), "chef recipe needs the Cooking level")
	Skills.add_xp("cooking", 100000)
	ok(ToolWear.chef_block("veggie_stew", 1).begins_with("Friendship"), "chef recipe needs friendship")
	ok(ToolWear.learn_recipe("berry_pie", 1) and Recipes.is_learned("berry_pie"), "learning from the chef unlocks the recipe")
	ok(ToolWear.chef_block("berry_pie", 1) == "Known", "known recipes are not sold twice")

func _logic_dice() -> void:
	var g := LanternDice.new(7)
	g.add_player("a", "A", false)
	g.add_player("b", "B", true, 14)
	ok(g.roll(Vector2i(3, 4)) == "roll" and g.pot == 7 and g.turn == 0, "a roll feeds the pot")
	ok(g.roll(Vector2i(6, 6)) == "roll" and g.pot == 19, "rolling again adds")
	ok(g.bank() == "bank" and int(g.players[0].score) == 19 and g.turn == 1 and g.pot == 0, "bank keeps the pot and passes the turn")
	ok(g.roll(Vector2i(1, 5)) == "gust" and g.pot == 0 and g.turn == 0 and int(g.players[1].score) == 0, "a single 1 loses the pot")
	ok(g.roll(Vector2i(1, 1)) == "lights_out" and int(g.players[0].score) == 0 and g.turn == 1, "double 1 clears the bank")
	g.players[1].score = 45
	g.roll(Vector2i(2, 3))
	ok(not g.ai_wants_roll(), "the AI banks when it can win")
	ok(g.bank() == "win" and g.winner == 1 and g.is_over(), "reaching the target wins")
	# Lantern Pairs
	var pg := LanternPairs.new(8, 5)
	pg.add_player("a", "A", false)
	pg.add_player("b", "B", true, 0.7)
	ok(pg.cards.size() == 16 and pg.left() == 16, "pairs: 16 cards dealt")
	var counts := {}
	for c in pg.cards: counts[c] = int(counts.get(c, 0)) + 1
	ok(counts.values().all(func(n): return n == 2), "pairs: every face appears exactly twice")
	var a0 := 0
	var a1: int = pg.cards.find(pg.cards[0], 1)
	var other := 1 if a1 != 1 else 2
	ok(pg.flip(a0) == "first" and pg.flip(a0) == "", "pairs: the same card cannot be flipped twice")
	ok(pg.flip(other) == "miss" and pg.turn == 0 and not pg.can_flip(3), "pairs: a miss shows both cards and blocks flips")
	pg.clear_miss()
	ok(pg.turn == 1 and not pg.is_face_up(a0), "pairs: cards turn back and the turn passes")
	pg.turn = 0
	ok(pg.flip(a0) == "first" and pg.flip(a1) == "match" and int(pg.players[0].pairs) == 1 and pg.turn == 0, "pairs: a match scores and keeps the turn")
	var guard := 0
	while not pg.is_over() and guard < 2000:
		guard += 1
		if pg.second != -1:
			pg.clear_miss()
			continue
		pg.flip(pg.ai_pick())
	ok(pg.is_over() and int(pg.players[0].pairs) + int(pg.players[1].pairs) == 8, "pairs: a game finishes with all 8 pairs taken (%d steps)" % guard)
	# a full AI-vs-AI game always ends
	var g2 := LanternDice.new(11)
	g2.add_player("a", "A", true, 12)
	g2.add_player("b", "B", true, 20)
	var steps := 0
	while not g2.is_over() and steps < 5000:
		steps += 1
		if g2.ai_wants_roll(): g2.roll()
		else: g2.bank()
	ok(g2.is_over(), "an AI game finishes (%d steps)" % steps)
	# producer r80 bug: the side-card dice must never be blank. Every face 1..6 draws its pips, the card always shows two
	# faces in 1..6 (before the first roll too), and the table dice report real faces.
	var dps: Script = load("res://src/interiors/ui/ui_dice_panel.gd")
	for fv in range(1, 7):
		ok(dps.call("_pips", fv).size() == fv, "dice face %d draws %d pips" % [fv, fv])
	var dpn: Control = dps.new()
	dpn.set("game", LanternDice.new(3))
	var f0: Array = dpn.call("faces_to_draw")
	ok(f0.size() == 2 and int(f0[0]) >= 1 and int(f0[0]) <= 6 and int(f0[1]) >= 1 and int(f0[1]) <= 6, "side-card dice show faces before the first roll %s" % [f0])
	(dpn.get("game") as LanternDice).add_player("player", "You", false)
	(dpn.get("game") as LanternDice).add_player("", "Old Wick", true, 15)
	(dpn.get("game") as LanternDice).roll()
	var f1: Array = dpn.call("faces_to_draw")
	var lr: Vector2i = (dpn.get("game") as LanternDice).last_roll
	ok(f1 == [lr.x, lr.y], "side-card dice show the last roll %s" % [f1])
	dpn.free()
	# the table dice: rotating by _face_up(v) puts the face painted v on top (atlas cells read from BoxMesh UVs)
	var order: Array = mgr.call("atlas_order")
	ok(order.size() == 6 and not order.has(""), "dice atlas covers six faces %s" % [order])
	var face_of: Dictionary = mgr.FACE_OF
	var axes := {"px": Vector3.RIGHT, "nx": Vector3.LEFT, "py": Vector3.UP, "ny": Vector3.DOWN, "pz": Vector3.BACK, "nz": Vector3.FORWARD}
	for fv2 in range(1, 7):
		var bas := Basis.from_euler(mgr.call("_face_up", fv2) + Vector3(0, 1.1, 0))
		var top := ""
		for key in axes:
			if (bas * (axes[key] as Vector3)).y > 0.9: top = key
		ok(top != "" and int(face_of.get(top, -1)) == fv2, "table die shows %d on top (face %s)" % [fv2, top])
	var tf: Array = mgr.call("dice_faces")
	ok(tf.size() == 2 and int(tf[0]) in range(1, 7) and int(tf[1]) in range(1, 7), "table dice report their faces %s" % [tf])
	# AD r80: the seated table cameras look back across the table at the player's face, and reactions drive the seat lean
	var seat := Vector3(0.7, 0, 1.35)
	var tbl := Vector3(0.7, 0, 0.3)
	for v in mgr.TABLE_CAMS.size():
		var cx: Array = mgr.table_cam_xf(tbl, seat, v)
		var xf: Transform3D = cx[0]
		var to_face := (seat + Vector3(0, 1.1, 0)) - xf.origin
		var fwd := -xf.basis.z
		ok(xf.origin.distance_to(seat) > tbl.distance_to(seat) + 0.5, "table cam %d sits across the table from the player" % v)
		ok(rad_to_deg(fwd.angle_to(to_face)) < 26.0, "table cam %d has the player's face in view" % v)
	var old_pos := me.global_position
	var old_rot := me.global_rotation
	me.call("sit_on_seat", old_pos, old_pos + Vector3(0, 0, -1))
	mgr.player_table_react("roll")
	ok(float(me.get("seat_lean")) > 0.05, "seated player leans in on a roll")
	mgr.player_table_react("gust")
	ok(float(me.get("seat_lean")) > 0.03, "seated player slumps on a gust")
	mgr._end_table_pose(me)
	me.call("_stand_up")
	ok(float(me.get("seat_lean")) == 0.0 and not bool(me.call("is_sitting")), "standing up clears the table pose")
	me.global_position = old_pos
	me.global_rotation = old_rot

# ------------------------------------------------------------------ shots
func snap(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("[interiors] saved %s/%s.png" % [out_dir, name])

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

## Place the stand-in at a building-local point (relative to a room centre) and the camera at another, like the
## in-game third-person camera would sit (inside the room, looking down a little).
func frame(b: Node3D, room: String, player_at: Vector3, yaw_deg: float, cam_at: Vector3, look_at_: Vector3) -> void:
	var c: Vector3 = b.room_centre(room)
	me.global_position = b.to_global(c + Vector3(player_at.x, HouseKit.FLOOR_Y + player_at.y, player_at.z))
	me.global_rotation.y = b.global_rotation.y + deg_to_rad(yaw_deg)
	# gameplay camera: shoulder height behind the player, a slight downward pitch (ENV_BRIEF 2.1), never from the ceiling
	cam.global_position = b.to_global(c + Vector3(cam_at.x, minf(cam_at.y, 2.15), cam_at.z))
	cam.look_at(b.to_global(c + Vector3(look_at_.x, look_at_.y + 0.35, look_at_.z)), Vector3.UP)

func _shots() -> void:
	var only := _arg("only", "")
	var hour := float(_arg("hour", "19.5"))
	GameState.set_time(GameState.day(), int(hour * 60.0))
	var sun := wr.get_node("Sun") as DirectionalLight3D
	if hour >= 18.0 or hour < 7.0:
		sun.light_energy = 0.35
		sun.light_color = Color(1.0, 0.72, 0.5)
		sun.rotation_degrees = Vector3(-16, -120, 0)
	mgr._night_cd = 0.0
	var plan := {
		"smithy": [
			["forge", Vector3(-0.4, 0, 1.5), 200, Vector3(-2.2, 3.0, 2.6), Vector3(0.6, 1.0, -0.6), 64],   # door kept behind the camera (AD r73)
			["forge", Vector3(2.6, 0, 0.6), 110, Vector3(3.0, 2.6, 3.0), Vector3(0.5, 1.0, 0.0), 62],
			["store", Vector3(0.2, 0, 0.3), 270, Vector3(-1.6, 2.5, 1.7), Vector3(1.2, 1.0, -0.2), 66],
		],
		"tavern": [
			["hall", Vector3(-1.5, 0, 4.6), 180, Vector3(-2.2, 3.6, 7.0), Vector3(0.5, 1.0, -1.5), 66],
			["hall", Vector3(-3.4, 0, -2.5), 90, Vector3(0.3, 2.6, -3.2), Vector3(-6.0, 1.1, -2.5), 62],
			["hall", Vector3(1.5, 0, -2.6), 20, Vector3(-2.2, 2.7, -1.2), Vector3(3.6, 1.0, -5.2), 62],
			["hall", Vector3(0.7, 0, 1.9), 180, Vector3(1.6, 2.4, 3.6), Vector3(0.6, 0.9, 0.0), 60],
			["dining", Vector3(0.0, 0, 0.6), 30, Vector3(-2.6, 2.6, 3.0), Vector3(1.2, 0.9, -0.6), 66],
			["kitchen", Vector3(-0.3, 0, -0.9), 160, Vector3(-2.9, 2.7, 3.0), Vector3(0.9, 1.0, -1.2), 66],
		],
		"store": [
			["shop", Vector3(0.3, 0, 0.2), 180, Vector3(-2.2, 2.8, 3.2), Vector3(0.3, 1.1, -1.6), 64],
			["shop", Vector3(-0.8, 0, 0.9), 250, Vector3(2.9, 2.5, 2.9), Vector3(-1.5, 1.0, -0.6), 64],
		],
		"tailor": [
			["shop", Vector3(-1.5, 0, 0.0), 270, Vector3(1.7, 2.4, 2.4), Vector3(-2.6, 1.1, -0.2), 62],
			["shop", Vector3(0.6, 0, 0.9), 150, Vector3(-2.9, 2.1, 1.2), Vector3(1.6, 1.0, -0.9), 66],
		],
	}
	var ext_only := OS.get_cmdline_user_args().has("--ext-only")
	for id in plan:
		if ext_only or (only != "" and not id in only.split(",")): continue
		var b: Node3D = VillageInteriors.building(id)
		if b == null: continue
		var n := 0
		for f in plan[id]:
			n += 1
			cam.fov = float(f[5]) + 6.0
			frame(b, f[0], f[1], f[2], f[3], f[4])
			for i in 22:      # let the cut-away settle and particles start
				mgr._process(0.05)
				await get_tree().process_frame
			await snap("interiors_%s_%d" % [id, n])
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.rotation_degrees = Vector3(-24, 150, 0)
	# exteriors: player at each front door, camera on the plaza side at eye height (ENV_BRIEF: eaves above the horizon)
	for b in VillageInteriors.buildings:
		if only != "" and not String(b.site_id) in only.split(","): continue
		me.global_position = b.to_global(Vector3(0.9, 0, 2.2))
		me.global_rotation.y = b.global_rotation.y + PI
		cam.fov = 60
		var tav: bool = b.site_id == "tavern"
		cam.global_position = b.to_global(Vector3(9.0 if tav else 4.5, 1.9, 26.0 if tav else 15.0))
		cam.look_at(b.to_global(Vector3(4.5 if tav else 0.6, 5.4, -2.0)), Vector3.UP)
		for i in 20:
			mgr._process(0.05)
			await get_tree().process_frame
		await snap("interiors_%s_ext" % b.site_id)

# ------------------------------------------------------------------ extras: seated player, villagers at the table, game panels
## The full world does not fit in memory on the shared box, so these frames are taken in the lab: the stand-in plays the same
## seat clips Player.sit_on_seat() uses (hv/sit_bench_*, fallback Sit_Chair_*), two villagers (their own looks from
## villagers.json) sit at the dice table, and the real UI panels are opened over the scene.
func _seat_clip(m: CharacterModel) -> String:
	if m.anim_tree and m.anim_tree.has_animation("hv/sit_bench_idle"): return "hv/sit_bench_idle"
	return "Sit_Chair_Idle" if CharacterModel.has_animation("Sit_Chair_Idle") else "Sit_Floor_Idle"

func _villager(id: String) -> CharacterModel:
	var m := CharacterModel.new()
	wr.add_child(m)
	var vs = JSON.parse_string(FileAccess.get_file_as_string("res://src/story/data/villagers.json"))
	for v in vs.get("villagers", []):
		if String(v.get("id", "")) == id:
			m.set_appearance(v.get("look", {}).get("appearance", {}))
	return m

func _sit_at(m: Node3D, model: CharacterModel, at: Array, table: Vector3) -> void:
	m.global_position = (at[0] as Vector3) + Vector3(0, 0.0, 0)
	var d := table - m.global_position
	m.global_rotation.y = atan2(d.x, d.z)
	model.play(_seat_clip(model), true)

func _extras() -> void:
	var tav: Node3D = VillageInteriors.building("tavern")
	if tav == null: return
	GameState.set_time(GameState.day(), int(19.5 * 60.0))
	mgr._night_cd = 0.0
	var wm: Dictionary = tav.world_markers()
	var table: Vector3 = (wm["tavern_dice_1"][0] + wm["tavern_dice_2"][0] + wm["tavern_dice_3"][0] + wm["tavern_dice_seat"][0]) * 0.25
	var me_model: CharacterModel = me.get_child(0)
	_sit_at(me, me_model, wm["tavern_dice_seat"], table)
	for e in [["rowan", "tavern_dice_1"], ["posy", "tavern_dice_2"], ["fennick", "tavern_dice_3"]]:
		var v := _villager(String(e[0]))
		_sit_at(v, v, wm[e[1]], table)
	var c: Vector3 = tav.room_centre("hall")
	cam.fov = 60
	cam.global_position = tav.to_global(c + Vector3(2.9, 2.1, 3.6))
	cam.look_at(table + Vector3(0, 0.6, 0), Vector3.UP)
	for i in 30:
		mgr._process(0.05)
		await get_tree().process_frame
	await snap("interiors_tavern_dice_seated")
	# P30: the game panels docked at the bottom over the seated table camera
	var layer := CanvasLayer.new()
	layer.layer = 20
	wr.add_child(layer)
	# AD r80: the seated player seen from across the table (three candidate camera angles, suffix _v0.._v2), forearms on
	# the table, reacting: lean in on a roll, shrug and slump on a Gust, cheer on the win. Game states are set so every
	# frame shows the same thing (lit pot with the bank preview, a gust puff, the win flourish).
	for variant in [0]:     # r80 pick: 0 (1 put a villager's shoulder in the corner; 2 sat higher and flatter)
		mgr.table_cam_variant = variant
		var sfx := ""
		var dp: Control = load("res://src/interiors/ui/ui_dice_panel.gd").new()
		dp.panel_name = "dice"
		layer.add_child(dp)
		dp.open({})
		await _settle(1.6)
		await snap("interiors_table_dice_start" + sfx)
		dp.game.turn = 0
		dp.game.players[0].score = 18
		dp.game.players[1].score = 27
		dp.game.pot = 22
		dp._flame_h = 22.0
		dp._update()
		dp._callout("Your turn!", TableUi.EMBER)
		mgr.player_table_react("roll")
		await _settle(0.3)
		await snap("interiors_table_dice_flame" + sfx)
		dp.game.pot = 0
		dp._flame_h = 0.0
		dp._update()
		mgr.player_table_react("gust")
		await _settle(0.15)
		dp._puff_level = 0.75
		dp._puff = 0.7
		dp._callout("Gust!", TableUi.GUST)
		await _settle(0.05)
		await snap("interiors_table_dice_gust" + sfx)
		dp._puff = 0.0
		dp.game.players[0].score = 42
		dp.game.pot = 9
		dp._flame_h = 9.0
		dp._update()
		dp._do_bank()
		await _settle(0.3)
		await snap("interiors_table_dice_win" + sfx)
		dp.queue_free()
		mgr.dice_sit(false)
		await _settle(0.9)
	# Lantern Pairs at the west trestle table: the player on one bench, Juniper opposite
	var s5: Array = wm["tavern_seat_5"]
	var s6: Array = wm["tavern_seat_6"]
	var ptable: Vector3 = ((s5[0] as Vector3) + (s6[0] as Vector3)) * 0.5
	_sit_at(me, me_model, s6, ptable)
	var jv := _villager("juniper")
	_sit_at(jv, jv, s5, ptable)
	var pp: Control = load("res://src/interiors/ui/ui_pairs_panel.gd").new()
	pp.panel_name = "pairs"
	layer.add_child(pp)
	pp.open({})
	await _settle(1.6)
	pp._on_card(0)
	await _settle(0.3)
	var twin: int = pp.game.cards.find(pp.game.cards[0], 1)
	pp._on_card(twin)
	await _settle(0.4)
	pp._on_card(1 if twin != 1 else 2)
	await _settle(0.35)
	await snap("interiors_table_pairs")
	pp.queue_free()
	mgr.pairs_sit(false)
	await _settle(0.6)
	# P46: a speech bubble from a villager standing at the bar, seen from inside the hall
	var bar: Array = wm["tavern_bar"]
	var mv := _villager("marigold")
	mv.global_position = bar[0]
	var bub := NpcBubble.new()
	mv.add_child(bub)
	bub.position = Vector3(0, 2.45, 0)
	bub.show_text("Kitchen's open! Tansy's stew is nearly there, love.", 30.0)
	cam.fov = 64
	cam.global_position = tav.to_global(c + Vector3(-2.2, 2.1, -0.6))
	cam.look_at(bar[0] + Vector3(0, 1.8, 0), Vector3.UP)
	await _settle(1.4)
	await snap("interiors_bubble_indoors")

func _settle(secs: float) -> void:
	var n := mini(int(secs / 0.05), 10)     # few real frames: software rendering on the shared box is very slow
	var t0 := Time.get_ticks_msec()
	for i in n:
		mgr._process(secs / float(n))
		await get_tree().process_frame
	print("[interiors] settle %.1fs took %d ms" % [secs, Time.get_ticks_msec() - t0])

## Roof colour probe: the smithy's forge-room roof renders white in gl_compatibility only. Same camera, three frames:
## as built, forge lights hidden, forge particles hidden.
func _probe_roof() -> void:
	var b: Node3D = VillageInteriors.building("smithy")
	if b == null: return
	# same light as the exterior shots, where the roof turned white: evening clock + low golden sun
	GameState.set_time(GameState.day(), int(19.5 * 60.0))
	mgr._night_cd = 0.0
	var sun := wr.get_node("Sun") as DirectionalLight3D
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.rotation_degrees = Vector3(-24, 150, 0)
	me.global_position = b.to_global(Vector3(0.9, 0, 2.2))
	cam.fov = 60
	cam.global_position = b.to_global(Vector3(4.5, 1.9, 15.0))
	cam.look_at(b.to_global(Vector3(0.6, 5.4, -2.0)), Vector3.UP)
	var forge: Node = b.fixtures_root.find_child("Forge*", false, false)
	for step in ["asis", "noforgelights", "noparticles", "nolights", "nosun"]:
		if step == "noforgelights":
			for l in forge.find_children("*", "OmniLight3D", true, false): (l as Light3D).visible = false
		if step == "noparticles":
			for l in forge.find_children("*", "OmniLight3D", true, false): (l as Light3D).visible = true
			for pr in b.find_children("*", "CPUParticles3D", true, false): (pr as Node3D).visible = false
		if step == "nolights":
			for l in b.find_children("*", "Light3D", true, false): (l as Light3D).visible = false
		if step == "nosun":
			sun.visible = false
		for i in 12:
			mgr._process(0.05)
			await get_tree().process_frame
		await snap("probe_roof_" + step)
