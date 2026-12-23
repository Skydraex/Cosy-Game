extends RefCounted
## Full-world check of the walk-in village buildings (DESIGN v13). Prints "[interiors_world] ..." lines.
##   headless: tools/godot.sh --headless res://tests/smoke_test.tscn -- --autostart --secs=3 --script=res://tests/interiors_steps.gd
##   shots:    tools/godot.sh --shot /tmp/iw.png 6 --script=res://tests/interiors_steps.gd --iw-shots [--iw-out=/tmp/iw]
## Checks: buildings exist on flat ground and clear of other buildings, indoor markers, outdoor stations gone, the player
## walks in through the smithy door (real physics), stations prompt from inside only, keepers and the evening tavern crowd
## stand inside on the floor.

static var fails := 0
static var checks := 0

static func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("[interiors_world] FAIL ", what)

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="): return a.get_slice("=", 1)
	return def

static func run(tree: SceneTree) -> void:
	var wr := tree.root.get_node_or_null("Main/WorldRoot")
	var world = wr.get_node_or_null("World") if wr else null
	var mgr = wr.get_node_or_null("Interiors") if wr else null
	var npcs = wr.get_node_or_null("NPCs") if wr else null
	print("[interiors_world] world=", world != null, " interiors=", mgr != null, " npcs=", npcs != null, " buildings=", VillageInteriors.buildings.size())
	if world == null or mgr == null:
		print("[interiors_world] FAILED no world")
		return
	ok(VillageInteriors.buildings.size() == 5, "five interior buildings")
	# flat ground under every room corner, inside the map
	for b in VillageInteriors.buildings:
		for c in b.footprint_corners():
			for p in c:
				ok(absf(world.height_at(p.x, p.z)) < 0.05, "%s ground is flat at (%.1f, %.1f): %.2f" % [b.site_id, p.x, p.z, world.height_at(p.x, p.z)])
	# markers resolve to points inside the buildings
	var want := {"smithy_anvil": "smithy", "smithy_forge": "smithy", "workbench": "smithy", "tavern_bar": "tavern", "tavern_hearth": "tavern",
		"tavern_dice_1": "tavern", "cooking_station": "tavern", "kitchen_pass": "tavern", "market_stall": "store", "shop": "store", "wardrobe": "tailor"}
	for k in want:
		var p: Vector3 = world.get_marker(k)
		ok(mgr.site_at(p) == want[k], "marker %s is inside the %s (got '%s' at %s)" % [k, want[k], mgr.site_at(p), p])
	for k in ["smithy_door", "tavern_door", "market_door", "home_1_door", "home_5_door", "home_brann", "home_marigold", "home_fennick", "home_posy", "work_brann", "work_fennick"]:
		ok(world.markers().has(k), "marker %s exists" % k)
	ok(not mgr.is_inside(world.get_marker("smithy_door")), "smithy_door is outside")
	# outdoor stations are gone, the notice board stays
	var outdoor := 0
	var notice := 0
	for s in tree.get_nodes_in_group("station"):
		if s.is_in_group("interior_station"): continue
		if String(s.panel) == "notice": notice += 1
		else: outdoor += 1
	ok(outdoor == 0, "no outdoor stall / booth / workbench / stove (found %d)" % outdoor)
	ok(notice == 1, "the notice board is still there")
	ok(tree.get_nodes_in_group("interior_station").size() >= 9, "interior stations exist")
	# other ring buildings do not overlap ours
	var village = world.get("scenery").village if world.get("scenery") else null
	if village:
		for e in village.buildings:
			if e.has("interior"): continue
			var p2: Vector3 = e.pos
			ok(VillageInteriors.building_at(Vector3(p2.x, 1.0, p2.z), 1.5) == null, "ring building %s is clear of the interiors" % e.role)
	# the real player walks in through the smithy door
	var me: Node3D = Net.local_player()
	var sm: Node3D = VillageInteriors.building("smithy")
	if me and sm:
		# the doorway is clear for the player's body from the step outside to the middle of the room
		var start: Vector3 = sm.door_out_world() + Vector3(0, 0.3, 0)
		var target: Vector3 = sm.to_global(Vector3(0, 0.3, -1.6))
		me.global_position = start
		await tree.physics_frame
		ok(not me.test_move(Transform3D(me.global_transform.basis, start), target - start), "the smithy doorway is clear for the player")
		var into_wall: Vector3 = sm.to_global(Vector3(2.2, 0.3, -1.6))
		ok(me.test_move(Transform3D(me.global_transform.basis, start), into_wall - start), "the wall beside the door is solid")
		# standing inside: the floor holds the player at +0.2
		me.global_position = sm.to_global(Vector3(0, 0.7, -2.0))
		me.velocity = Vector3.ZERO
		await tree.create_timer(0.8, true).timeout
		ok(sm.contains(me.global_position), "player is inside the smithy")
		ok(absf(me.global_position.y - 0.2) < 0.08, "player stands on the floor (y=%.2f)" % me.global_position.y)
		await tree.create_timer(0.5, true).timeout
		ok(mgr.current == sm and sm.inside, "manager knows the player is in the smithy")
		# station prompts from inside
		var labels: Array = []
		for s in sm.stations: labels.append(s.get_interact_text(me))
		ok(labels.has("Smelt at the Forge") and labels.has("Make Tools at the Anvil") and labels.has("Tool Repairs and Manuals"), "smithy stations prompt inside: %s" % [labels])
		me.global_position = sm.door_out_world() + Vector3(0, 0.3, 0) + (sm.door_out_world() - sm.door_in_world()).normalized() * 3.0
		await tree.create_timer(0.3, true).timeout
		var none := true
		for s in sm.stations:
			if s.get_interact_text(me) != "": none = false
		ok(none and mgr.current == null, "no station prompts from outside")
		# panels open
		var hud = wr.get_node_or_null("HUD")
		if hud and hud.has_method("supports_panel"):
			for pn in ["smith", "chef", "dice"]:
				ok(hud.supports_panel(pn), "HUD knows panel " + pn)
			Events.open_panel.emit("smith", {})
			await tree.create_timer(0.3, true).timeout
			ok(String(hud.current_panel) == "smith", "smith panel opens")
			Events.open_panel.emit("chef", {})
			await tree.create_timer(0.3, true).timeout
			ok(String(hud.current_panel) == "chef", "chef panel opens")
			Events.open_panel.emit("dice", {})
			await tree.create_timer(0.3, true).timeout
			ok(String(hud.current_panel) == "dice", "dice panel opens")
			Events.open_panel.emit("crafting", {"station": "workbench", "groups": ["Smelting"], "title": "Forge"})
			await tree.create_timer(0.3, true).timeout
			ok(String(hud.current_panel) == "crafting", "forge crafting opens")
			hud.close_panel()
	# keepers at work (11:00) and the evening crowd (19:30) are inside, standing on the floor
	if npcs and npcs.has_method("resync"):
		for step in [[11.0, {"brann": "smithy", "fennick": "store", "posy": "tailor", "marigold": "tavern", "tansy": "tavern"}],
				[19.6, {"rowan": "tavern", "posy": "tavern", "fennick": "tavern", "brann": "tavern", "marigold": "tavern", "barnaby": "tavern"}]]:
			GameState.set_time(4, int(float(step[0]) * 60.0))   # day 4 = Hearthday: nobody here has a rest day
			npcs.resync()
			await tree.create_timer(1.2, true).timeout
			var places := {}
			for id in step[1]:
				var v: Node3D = npcs.get_npc(id)
				if v == null:
					ok(false, "villager %s exists" % id)
					continue
				places[id] = mgr.site_at(v.global_position)
				ok(places[id] == step[1][id], "%.1fh: %s is in the %s (got '%s' at %s, hidden=%s)" % [step[0], id, step[1][id], places[id], v.global_position, v.get("net_hidden")])
				ok(absf(v.global_position.y - 0.2) < 0.12, "%.1fh: %s stands on the floor (y=%.2f)" % [step[0], id, v.global_position.y])
			print("[interiors_world] %.1fh " % step[0], places)
		ok(mgr.dice_opponents().size() >= 2, "villagers are at the dice table in the evening (%d)" % mgr.dice_opponents().size())
		ok(mgr.chef_id() == "tansy", "the chef is Tansy (got '%s')" % mgr.chef_id())
	# P51 seats (Housing's rules) with the REAL Player: dice stool and the pairs bench. Hips on the anchor within 5 cm (flat),
	# facing the table within 5 deg, no drift while seated (move input can't move the body), clean stand-up.
	var tav0: Node3D = VillageInteriors.building("tavern")
	if tav0 and me and me.has_method("sit_on_seat"):
		var wm0: Dictionary = tav0.world_markers()
		var dice_t: Vector3 = (wm0["tavern_dice_1"][0] + wm0["tavern_dice_2"][0] + wm0["tavern_dice_3"][0]) / 3.0
		for sc in [["dice stool", "dice", wm0["tavern_dice_seat"][0], dice_t],
				["pairs bench", "pairs", wm0["tavern_seat_6"][0], ((wm0["tavern_seat_5"][0] as Vector3) + (wm0["tavern_seat_6"][0] as Vector3)) * 0.5]]:
			var anchor: Vector3 = sc[2]
			me.global_position = anchor + ((anchor - (sc[3] as Vector3)) * Vector3(1, 0, 1)).normalized() * 1.0
			await tree.create_timer(0.3, true).timeout
			if sc[1] == "dice": mgr.dice_sit(true)
			else: mgr.pairs_sit(true)
			await tree.create_timer(2.0, true).timeout
			var hp: Variant = FarmManager.hips_of(me)
			ok(hp != null, "%s: hips bone found" % sc[0])
			if hp != null:
				var off := Vector2((hp as Vector3).x - anchor.x, (hp as Vector3).z - anchor.z).length()
				ok(off <= 0.05, "%s: hips on the seat anchor (%.3f m)" % [sc[0], off])
			var fwd: Vector3 = -me.global_transform.basis.z
			if me.has_method("facing"): fwd = me.facing()
			var model = me.get("model")
			if model is Node3D: fwd = (model as Node3D).global_transform.basis.z
			var want_dir := ((sc[3] as Vector3) - anchor) * Vector3(1, 0, 1)
			var ang := rad_to_deg(Vector3(fwd.x, 0, fwd.z).normalized().angle_to(want_dir.normalized()))
			ok(ang <= 5.0, "%s: facing the table (%.1f deg)" % [sc[0], ang])
			var p0: Vector3 = me.global_position
			await tree.create_timer(1.0, true).timeout
			ok(me.global_position.distance_to(p0) < 0.01, "%s: no drift while seated (%.3f m)" % [sc[0], me.global_position.distance_to(p0)])
			if sc[1] == "dice": mgr.dice_sit(false)
			else: mgr.pairs_sit(false)
			await tree.create_timer(1.2, true).timeout
			ok(not me.is_sitting(), "%s: stands up cleanly" % sc[0])
	if OS.get_cmdline_user_args().has("--iw-shots"):
		await _shots(tree, mgr, me)
	print("[interiors_world] %s %d/%d checks" % ["PASS" if fails == 0 else "FAILED", checks - fails, checks])

## In-world review shots with the real player and camera rig bypassed (fixed camera), evening.
static func _shots(tree: SceneTree, mgr, me: Node3D) -> void:
	var out := _arg("iw-out", "/tmp/iw")
	DirAccess.make_dir_recursive_absolute(out)
	var cam := Camera3D.new()
	tree.root.get_node("Main/WorldRoot").add_child(cam)
	cam.current = true
	var only := _arg("iw-only", "")
	var plan := [
		["tavern", "hall", Vector3(-1.5, 0, 4.6), 180, Vector3(-2.2, 2.15, 7.0), Vector3(0.5, 1.3, -1.5), 72],
		["tavern", "hall", Vector3(1.9, 0, 2.2), 200, Vector3(3.3, 2.1, 4.4), Vector3(0.5, 1.1, -0.4), 66],
		["tavern", "hall", Vector3(-3.2, 0, -1.2), 100, Vector3(-0.2, 2.1, 0.6), Vector3(-6.0, 1.3, -2.6), 68],
		["smithy", "forge", Vector3(-0.9, 0, 2.0), 200, Vector3(-1.9, 2.15, 3.3), Vector3(0.4, 1.3, -0.6), 72],
		["tavern", "kitchen", Vector3(-0.3, 0, -0.9), 160, Vector3(-2.9, 2.7, 3.0), Vector3(0.9, 1.0, -1.2), 66],
		["store", "shop", Vector3(0.3, 0, 0.2), 180, Vector3(-2.2, 2.8, 3.2), Vector3(0.3, 1.1, -1.6), 64],
		["tailor", "shop", Vector3(-1.5, 0, 0.0), 270, Vector3(1.7, 2.4, 2.4), Vector3(-2.6, 1.1, -0.2), 62],
	]
	var n := 0
	for f in plan:
		var b: Node3D = VillageInteriors.building(f[0])
		if b == null or (only != "" and not String(f[0]) in only.split(",")): continue
		n += 1
		var c: Vector3 = b.room_centre(f[1])
		if me:
			me.global_position = b.to_global(c + Vector3(f[2].x, 0.25, f[2].z))
			me.global_rotation.y = b.global_rotation.y + deg_to_rad(f[3])
		cam.fov = f[6]
		cam.global_position = b.to_global(c + f[4])
		cam.look_at(b.to_global(c + f[5]), Vector3.UP)
		await tree.create_timer(1.6, true).timeout
		cam.current = true
		await RenderingServer.frame_post_draw
		tree.root.get_viewport().get_texture().get_image().save_png("%s/world_%d_%s.png" % [out, n, f[0]])
		print("[interiors_world] saved %s/world_%d_%s.png" % [out, n, f[0]])
	# exteriors from the plaza
	# the player seated at the dice table (seat-sit pose), then the Lantern Dice and Lantern Pairs panels over the scene
	var tav: Node3D = VillageInteriors.building("tavern")
	if tav and me and (only == "" or "tavern" in only.split(",")):
		var c2: Vector3 = tav.room_centre("hall")
		mgr.dice_sit(true)
		cam.fov = 60
		cam.global_position = tav.to_global(c2 + Vector3(2.9, 1.9, 3.3))
		cam.look_at(tav.to_global(c2 + Vector3(0.6, 1.0, 0.4)), Vector3.UP)
		await tree.create_timer(2.5, true).timeout
		print("[interiors_world] seated=", me.has_method("is_sitting") and me.is_sitting(), " at ", me.global_position)
		await RenderingServer.frame_post_draw
		tree.root.get_viewport().get_texture().get_image().save_png("%s/world_dice_seated.png" % out)
		for pn in ["dice", "pairs", "smith", "chef"]:
			Events.open_panel.emit(pn, {})
			await tree.create_timer(1.2, true).timeout
			await RenderingServer.frame_post_draw
			tree.root.get_viewport().get_texture().get_image().save_png("%s/world_panel_%s.png" % [out, pn])
			print("[interiors_world] saved panel ", pn)
		var hud = tree.root.get_node_or_null("Main/WorldRoot/HUD")
		if hud and hud.has_method("close_panel"): hud.close_panel()
		mgr.dice_sit(false)
		await tree.create_timer(0.8, true).timeout
	GameState.set_time(4, int(17.4 * 60.0))      # golden hour for the exteriors
	await tree.create_timer(1.5, true).timeout
	for id in ["smithy", "tavern", "store", "tailor", "boutique"]:
		var b2: Node3D = VillageInteriors.building(id)
		if b2 == null or (only != "" and not id in only.split(",")): continue
		if me:
			me.global_position = b2.to_global(Vector3(1.0, 0.1, 2.4))
			me.global_rotation.y = b2.global_rotation.y + PI
		var back: float = 24.0 if id == "tavern" else 14.0
		cam.fov = 60
		cam.global_position = b2.to_global(Vector3(8.0 if id == "tavern" else 4.0, 1.9, back))
		cam.look_at(b2.to_global(Vector3(4.5 if id == "tavern" else 0.6, 5.2, -2.0)), Vector3.UP)
		await tree.create_timer(1.2, true).timeout
		await RenderingServer.frame_post_draw
		tree.root.get_viewport().get_texture().get_image().save_png("%s/world_ext_%s.png" % [out, id])
		print("[interiors_world] saved %s/world_ext_%s.png" % [out, id])
