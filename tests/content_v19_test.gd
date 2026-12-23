extends RefCounted
const _CM = preload("res://src/content/content_manager.gd")
const _CD = preload("res://src/content/content_defs.gd")
const _CT = preload("res://src/content/content_tonics.gd")
const _UC = preload("res://src/ui/hud/ui_compass.gd")
const _CP = preload("res://src/content/content_party.gd")
const _CL = preload("res://src/content/content_loot.gd")
## Content Systems: SPEC v19 / v19.1 / v21 headless test (rare nodes, tonics, compass, loot, party, hunting hook, pity).
##   tools/godot.sh --headless res://tests/smoke_test.tscn -- --autostart --secs=1 --shot=/tmp/content_v19.png --script=res://tests/content_v19_test.gd
## Prints "[content] PASS/FAIL ..." lines and "[content] done fails=N".

static var fails := 0

static func ok(cond: bool, what: String) -> void:
	print("[content] %s %s" % ["PASS" if cond else "FAIL", what])
	if not cond:
		fails += 1

static func run(tree: SceneTree) -> void:
	var mgr = null
	for i in 120:
		mgr = _CM.instance()
		if mgr and mgr._setup_done:
			break
		await tree.process_frame
	ok(mgr != null and mgr._setup_done, "_CM is up")
	if mgr == null:
		print("[content] done fails=%d" % fails)
		return
	var res = mgr.res
	var me := Net.local_player()
	for i in 240:              # staged world build: the local player can arrive a minute or more after the manager
		if me: break
		await tree.create_timer(0.5).timeout
		me = Net.local_player()
	ok(me != null, "local player is in the world (needed for tonic, compass, assist and pity checks)")
	# ---------------------------------------------------------------- items / recipes / bundles data
	for id in ["wishwood", "skyglass_ore", "moonscale", "glimmerwing_dust", "silverfleece", "woodsense_tonic", "oreseeker_tonic",
			"anglers_brew", "buzzseeker_tonic", "hunters_draught", "greater_woodsense_tonic"]:
		ok(ItemDB.has(id), "item %s registered" % id)
	ok(Recipes.get_recipe("woodsense_tonic").get("station", "") == "cooking", "Woodsense Tonic brewed at the stove")
	ok(Recipes.get_recipe("hunters_draught").is_empty(), "Hunter's Draught not craftable while hunting is pending")
	ok(not Recipes.get_recipe("rare_star_globe").is_empty(), "rare craft: star globe from Skyglass Ore")
	# ---------------------------------------------------------------- population (SPEC v19.1)
	mgr.target_override = 3      # a 10-player server's population (solo is 1: see ContentDefs.MAPS)
	mgr.host_tick()
	await tree.process_frame
	var tgt = mgr.target("woodcutting")
	ok(_CD.target_live(1) == 3 and _CD.target_live(10) == 3 and _CD.target_live(100) == 9, "population: always 3 on map 1, 9 on a 100-player server")
	for fam in _CD.FAMILIES:
		if not _CD.enabled(fam):
			continue
		var spots = mgr.spots_for(fam)
		print("[content] %s: %d curated spots, live %d / target %d" % [fam, spots.size(), mgr.live_count(fam), tgt])
		ok(mgr.live_count(fam) >= 1, "%s has >= 1 live rare" % fam)
		if String(_CD.FAMILIES[fam].kind) != "pool":
			ok(mgr.live_count(fam) == tgt, "%s live population == target %d" % [fam, tgt])
		ok(_spacing_ok(mgr, fam), "%s live rares keep their family spacing" % fam)
	# ---------------------------------------------------------------- harvest -> respawn elsewhere (time-scaled)
	var tree_id := ""
	for id in mgr.ready_slots("woodcutting"):
		tree_id = id
		break
	ok(tree_id != "" and res.nodes.has(tree_id), "rare tree is a Gameplay ResourceNode")
	if tree_id != "":
		var old_spot := int(mgr.slots()[tree_id].spot)
		var n: ResourceNode = res.nodes[tree_id]
		_fell(res, tree_id)
		ok(n.state == ResourceNode.GRACE, "rare tree enters the SPEC v5 shared harvest window")
		mgr.host_tick()
		ok(int(mgr.slots()[tree_id].live) == 2, "slot marked as in its harvest window")
		res.tick_grace(Time.get_ticks_msec() + 61000)
		mgr.host_tick()
		ok(int(mgr.slots()[tree_id].live) == 0, "after the window the slot waits to respawn")
		ok(mgr.live_count("woodcutting") >= 1, "family still has a live rare while one waits")
		var wait := float(mgr.slots()[tree_id].at) - _CM.now_s()
		ok(wait >= float(_CD.TUNING.respawn_min_s) - 1.0 and wait <= float(_CD.TUNING.respawn_max_s) + 1.0,
			"respawn delay %.0f s inside %d-%d s" % [wait, _CD.TUNING.respawn_min_s, _CD.TUNING.respawn_max_s])
		_CM.clock_offset += float(_CD.TUNING.respawn_max_s) + 2.0
		mgr.host_tick()
		await tree.process_frame
		var s: Dictionary = mgr.slots()[tree_id]
		ok(int(s.live) == 1, "rare tree respawned after the delay")
		ok(int(s.spot) != old_spot, "respawned at a DIFFERENT spot (%d -> %d)" % [old_spot, int(s.spot)])
		ok(n.state == ResourceNode.READY and n.position.distance_to(_CM.slot_pos(s)) < 0.1, "node moved there and is ready")
		var dmin := INF
		for pid in Net.player_nodes:
			dmin = minf(dmin, _CM._flat_d(_CM.slot_pos(s), (Net.player_nodes[pid] as Node3D).global_position))
		ok(dmin >= float(_CD.TUNING.player_clear) - 0.01, "appeared >= %d m from every player (%.0f m)" % [_CD.TUNING.player_clear, dmin])
		ok(_spacing_ok(mgr, "woodcutting"), "spacing still holds after the respawn")
	# floor rule: empty a whole family at once
	for id in mgr.slots():
		var s2: Dictionary = mgr.slots()[id]
		if String(s2.fam) == "bug_catching" and int(s2.live) == 1:
			mgr._host_spot_harvest(id, Net.my_id())
	_CM.clock_offset += 61.0
	mgr.host_tick()
	ok(mgr.live_count("bug_catching") >= 1, "floor rule: bug family never sits at zero (live %d)" % mgr.live_count("bug_catching"))
	# ---------------------------------------------------------------- tonic + compass range
	_CT.clear()
	var base_markers := _rare_markers(mgr)
	ok(base_markers.is_empty(), "no rare markers without a tonic")
	var tid := ""
	for id in mgr.ready_slots("woodcutting"):
		tid = id
	if me and tid != "":
		var tp: Vector3 = mgr.slot_world_pos(tid)
		me.global_position = tp + Vector3(30, 0, 0)
		Inventory.add("woodsense_tonic", 1)
		ok(mgr.drink("woodsense_tonic", null), "drinking Woodsense Tonic works")
		ok(_CT.is_active("woodcutting") and absf(_CT.seconds_left("woodcutting") - 900.0) < 2.0, "15-minute buff active")
		var ids := _rare_markers(mgr).map(func(m): return m.id)
		ok(tid in ids, "rare tree within 30 m is offered to the compass")
		var comp = mgr.compass
		if comp:
			var near := []
			var far := []
			for m in mgr.compass_markers():
				if String(m.id) == tid: near.append(m)
			comp.debug_set(me.global_position, near)
			ok(comp.visible_markers().size() == 1, "compass draws it in range")
			me.global_position = tp + Vector3(200, 0, 0)
			for m in mgr.compass_markers():
				if String(m.id) == tid: far.append(m)
			comp.debug_set(me.global_position, far)
			ok(comp.visible_markers().is_empty(), "out of range (200 m > 110 m): not drawn")
		_CT.clock_offset += 901.0
		ok(not _CT.is_active("woodcutting") and _rare_markers(mgr).is_empty(), "buff expires after 15 min and markers go")
		_CT.clock_offset = 0.0
		_CT.clear()
	# ---------------------------------------------------------------- compass heading == camera yaw
	var probe := Node3D.new()
	tree.root.add_child(probe)
	for yaw in [0.0, 90.0, -90.0, 180.0, 37.0]:
		probe.rotation_degrees = Vector3(0, yaw, 0)
		var h := _UC.heading_from_camera(probe)
		ok(absf(wrapf(h - fposmod(-yaw, 360.0), -180.0, 180.0)) < 0.01, "heading for yaw %.0f° is %.0f°" % [yaw, h])
	probe.queue_free()
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam and mgr.compass:
		await tree.process_frame
		await tree.process_frame
		ok(absf(wrapf(mgr.compass.heading - _UC.heading_from_camera(cam), -180.0, 180.0)) < 0.5, "compass follows the live camera yaw")
		var c = mgr.compass
		c.heading = 0.0
		c.debug_set(Vector3.ZERO, [{"id": "a", "kind": "tree", "pos": Vector3(0, 0, -20), "range": 60.0},
			{"id": "b", "kind": "quest", "pos": Vector3(0, 0, 20), "range": 1000.0}])
		var vm := {}
		for v in c.visible_markers(): vm[v.id] = v
		ok(vm.has("a") and absf(float(vm.a.x) - c.size.x * 0.5) < 1.0 and not bool(vm.a.clamped), "marker straight ahead sits at the centre")
		ok(vm.has("b") and bool(vm.b.clamped), "marker behind clamps to the edge")
	# ---------------------------------------------------------------- loot rules (SPEC v21)
	_CP.parties.clear()
	ok(_CL.roller(1, [1, 2]) == 1 and _CL.roller(2, [1, 2]) == 2, "non-party contributors each roll their own")
	_CP.parties = {1: [1, 2]}
	ok(_CL.roller(2, [1, 2]) == 1, "party: one member rolls for the party")
	var pos := Vector3(10, 0, 10)
	var rc := _CL.recipients(1, [1, 2, 3], pos, {2: pos + Vector3(60, 0, 0), 3: pos})
	ok(rc.size() == 1 and int(rc[0][0]) == 2 and bool(rc[0][1]), "party contributor gets the identical copy (+XP); non-party peer 3 doesn't")
	ok(_CL.roller(3, [1, 2, 3]) == 3, "third non-party player rolls independently")
	_CP.parties = {1: [1, 4]}
	ok(_CL.recipients(1, [1], pos, {4: pos + Vector3(10, 0, 0)}) == [[4, false]], "party member standing near gets the copy (no XP)")
	ok(_CL.recipients(1, [1], pos, {4: pos + Vector3(200, 0, 0)}).is_empty(), "party member far away gets nothing")
	# identical duplicate actually lands in the bag: a real harvest by party mate 77 (sharer must be in the window)
	var sid := ""
	for id in mgr.ready_slots("woodcutting"):
		sid = id
	if sid != "":
		_CP.parties = {1: [Net.my_id(), 77]}
		_fell(res, sid, [77, Net.my_id()])
		var before = Inventory.count("wishwood")
		var r := {"items": [["wishwood", 2]], "rares": [], "skill": "woodcutting", "xp": 0}
		var got = mgr.host_share(77, sid, JSON.stringify(r), [77, Net.my_id()], mgr.slot_world_pos(sid))
		ok(got.size() == 1 and Inventory.count("wishwood") == before + 2, "party copy is identical (2 Wishwood Heart, nothing halved)")
		got = mgr.host_share(77, sid, JSON.stringify(r), [77, Net.my_id()], mgr.slot_world_pos(sid))
		ok(got.is_empty(), "the same harvest can't be shared twice (SPEC v27 check)")
	_CP.parties.clear()
	# ---------------------------------------------------------------- hunting near-miss (hook; hunting pending)
	ok(_CM.is_contributing_shot(Vector3.ZERO, Vector3(2.0, 0, 0), 2.5, false), "near miss inside 2.5 m counts")
	ok(not _CM.is_contributing_shot(Vector3.ZERO, Vector3(4.0, 0, 0), 2.5, false), "a wide miss does not")
	var hp := Vector3(150, 0, 150)
	mgr.slots()["rare_hunting_test"] = {"fam": "hunting", "live": 1, "x": hp.x, "y": 0.0, "z": hp.z, "spot": -1, "hp": 2.0}
	mgr.host_shot("rare_hunting_test", 7, hp + Vector3(1.8, 0, 0.5), false)
	var dropped = mgr.host_shot("rare_hunting_test", Net.my_id(), hp, true, 5.0)
	var hs: Dictionary = mgr.slots()["rare_hunting_test"]
	ok(dropped and 7 in Array(hs.get("who", [])), "near-miss shooter is a contributor when the creature drops (who=%s)" % str(hs.get("who", [])))
	mgr.slots().erase("rare_hunting_test")
	# ---------------------------------------------------------------- soft pity
	if me:
		me.global_position = Vector3(0, GameplayAssets.ground_y(0, 0), 0)
		ok(_CM.pity_chance(0.0) == 0.0 and _CM.pity_chance(3600.0) > 0.4, "pity chance grows with active time")
		var before_pos := {}
		for id in mgr.slots():
			before_pos[id] = _CM.slot_pos(mgr.slots()[id])
		var fired = mgr.host_pity(Net.my_id(), "mining", 99999.0, true)
		ok(fired, "pity spawn placed a rare in the player's wider area")
		if fired:
			var best := INF
			for id in mgr.ready_slots("mining"):
				if _CM.slot_pos(mgr.slots()[id]).distance_to(before_pos.get(id, Vector3.INF)) > 0.1:
					best = _CM._flat_d(mgr.slot_world_pos(id), me.global_position)
			ok(best >= float(_CD.TUNING.player_clear) - 0.01 and best <= float(_CD.TUNING.pity_near_max) + 0.01,
				"pity rare is %.0f m away (never in view, within the wider area)" % best)
	# ---------------------------------------------------------------- solo population: the only rare -> replaced at once (floor)
	mgr.target_override = 1
	for id in mgr.slots():
		var so: Dictionary = mgr.slots()[id]
		if String(so.fam) == "bug_catching" and int(so.live) > 0:
			so.live = 0
			so.at = _CM.now_s() + 9999.0
	mgr.host_tick()
	var only = mgr.ready_slots("bug_catching")
	ok(only.size() == 1, "solo: one Glimmerwing Swarm up")
	if only.size() == 1:
		mgr._host_spot_harvest(only[0], Net.my_id())
		_CM.clock_offset += 61.0
		mgr.host_tick()
		ok(mgr.ready_slots("bug_catching").size() == 1, "solo: after its harvest window a replacement is up at once (floor rule)")
	mgr.target_override = -1
	# ---------------------------------------------------------------- tonic assist (SPEC v31: >= 2 finds per tonic)
	if me:
		mgr.target_override = 3
		var far_pos := Vector3(0, 0, 0)
		var best_far := -1.0
		for cand in mgr.spots_for("mining"):
			var dmin := INF
			for id in mgr.ready_slots("mining"):
				dmin = minf(dmin, _CM._flat_d(cand, mgr.slot_world_pos(id)))
			if dmin > best_far:
				best_far = dmin
				far_pos = cand
		me.global_position = far_pos + Vector3(0, 0.5, 0)
		var placed = mgr.host_assist(Net.my_id(), "mining")
		var dnew := INF
		for id in mgr.ready_slots("mining"):
			dnew = minf(dnew, _CM._flat_d(mgr.slot_world_pos(id), me.global_position))
		if best_far > float(_CD.TUNING.assist_max):
			ok(placed and dnew >= float(_CD.TUNING.assist_min) - 0.01 and dnew <= float(_CD.TUNING.assist_max) + 0.01,
				"tonic assist puts a Skyglass Vein %.0f m away (90-140 m, outside view)" % dnew)
			ok(not mgr.host_assist(Net.my_id(), "mining"), "no second assist while one is in reach")
		mgr.target_override = -1
	# ---------------------------------------------------------------- P73 forage pops out for the picker
	var fid := ""
	for id in res.nodes:
		if String(res.nodes[id].kind) == "flower" and res.nodes[id].state == ResourceNode.READY:
			fid = id
			break
	if fid != "":
		var fnode = res.nodes[fid]
		_fell(res, fid)
		await tree.create_timer(0.3).timeout
		ok(fnode.state == ResourceNode.GRACE and not fnode.visual.visible, "P73: picked wildflowers vanish for the picker (pluck + pop), no shrink")
		var cards := 0
		for c in fnode.visual.get_children():
			if c is Node3D:
				for mi in c.find_children("*", "MeshInstance3D", true, false):
					cards += 0 if (mi as MeshInstance3D).mesh.get_surface_count() < 3 else 1
		ok(cards == 0, "P74: wildflower patch has no baked grass card (2 surfaces left)")
	# ---------------------------------------------------------------- P64 sizes in the world
	for id in res.nodes:
		var rn = res.nodes[id]
		if String(rn.kind).begins_with("rock_") and rn.visual:
			var h := GameplayAssets.local_aabb(rn.visual).end.y
			ok(h <= 1.0, "P64: %s is knee-to-hip (%.2f m)" % [rn.kind, h])
			break
	# ---------------------------------------------------------------- HUD: compass + buff strip don't overlap others
	_CT.drink("woodsense_tonic")
	await tree.create_timer(0.4).timeout
	var hud := tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud and mgr.compass and mgr.buffs:
		var cr: Rect2 = mgr.compass.get_global_rect()
		var br: Rect2 = mgr.buffs.get_global_rect()
		print("[content] compass rect %s  buffs rect %s" % [cr, br])
		ok(cr.position.y < 60.0, "compass sits at the very top")
		for nm in ["clock", "minimap", "players", "chat", "water_meter", "hotbar"]:
			var w = hud.get(nm)
			if w is Control and (w as Control).is_visible_in_tree():
				var wr := (w as Control).get_global_rect()
				ok(not cr.intersects(wr), "compass clear of %s" % nm)
				if nm != "hotbar":
					ok(not br.intersects(wr), "tonic buffs clear of %s" % nm)
		var kh: Control = hud.find_child("KeyHints", true, false)
		if kh: ok(not br.intersects(kh.get_global_rect()), "tonic buffs clear of key hints")
		var panel: Control = null
		for ch in hud.hotbar.get_children():
			if ch is PanelContainer: panel = ch
		if panel: ok(not br.intersects(panel.get_global_rect()), "tonic buffs sit above the hotbar slots")
	_CT.clear()
	_CM.clock_offset = 0.0
	print("[content] done fails=%d" % fails)
	if not ("--no-sim" in OS.get_cmdline_user_args()):
		load("res://tests/content_rare_sim.gd").run(tree)

## Felling exactly like resource_manager._host_hit does at hp 0 (no rate / reach checks: those belong to Skill-feel's tests).
static func _fell(res, id: String, who: Array = []) -> void:
	var me := Net.my_id()
	if who.is_empty(): who = [me]
	var secs: float = float(GameplayNodeDefs.TUNING.grace_seconds)
	var until: int = GameState.total_minutes() + int(ceil(secs / GameState.REAL_SECONDS_PER_GAME_MINUTE))
	res.grace()[id] = {"until": until, "who": who.duplicate()}
	res._grace_end_ms[id] = Time.get_ticks_msec() + int(secs * 1000.0)
	res.apply_deplete(id, until, who.duplicate(), me)

static func _rare_markers(mgr: _CM) -> Array:
	return mgr.compass_markers().filter(func(m): return String(m.id).begins_with("rare_"))

static func _spacing_ok(mgr: _CM, fam: String) -> bool:
	var pts: Array = []
	for id in mgr.slots():
		var s: Dictionary = mgr.slots()[id]
		if String(s.fam) == fam and int(s.live) > 0:
			pts.append(_CM.slot_pos(s))
	var sp := float(_CD.FAMILIES[fam].get("spacing", _CD.TUNING.family_spacing))
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			if _CM._flat_d(pts[i], pts[j]) < sp - 0.01:
				return false
	return true
