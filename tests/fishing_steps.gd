extends RefCounted
## Fishing screenshot tour (real World/Player):
##   tools/godot.sh --shot /tmp/fishing_end.png 6 --script=res://tests/fishing_steps.gd [--only=pool|cast|night|journal]
## Saves /tmp/fishing_*.png: pool close-up, cast at a pool, mid-minigame, catch reveal, HUD chip,
## journal, and a night pool.

static func _shore_near(m: Node, water: Vector3, _dist: float) -> Dictionary:
	# March out from the water point; the nearest walkable bank 3-9 m away wins.
	var best := {}
	var best_r := INF
	for i in 24:
		var a := i * TAU / 24.0
		var d := Vector3(cos(a), 0, sin(a))
		var r := 1.0
		while r < 10.0:
			var p: Vector3 = water + d * r
			if not m.is_water(p.x, p.z) and m.world_height(p.x, p.z) > Layout.WATER_Y + 0.05:
				break
			r += 0.5
		if r < 3.0 or r >= 9.5: continue
		var q: Vector3 = water + d * (r + 0.8)
		var h: float = m.world_height(q.x, q.z)
		if h > Layout.WATER_Y + 3.0 or m.is_water(q.x, q.z): continue
		if r < best_r:
			best_r = r
			q.y = h
			best = {"pos": q, "dir": -d}
	return best

static func _aim_camera(me: Node3D, to: Vector3, side := 0.35, pitch_deg := -16.0, zoom := 6.5) -> void:
	var cam = me.get("camera")
	if cam == null: return
	var d := to - me.global_position
	cam.yaw = atan2(-d.x, -d.z) + side
	cam.pitch = deg_to_rad(pitch_deg)
	cam._zoom_target = zoom
	cam.zoom = zoom

static func _free_cam(tree: SceneTree, target: Vector3, offset: Vector3) -> Camera3D:
	var c := tree.root.get_node_or_null("FishTestCam") as Camera3D
	if c == null:
		c = Camera3D.new()
		c.name = "FishTestCam"
		c.fov = 50
		tree.root.add_child(c)
	c.global_position = target + offset
	c.look_at(target, Vector3.UP)
	c.make_current()
	return c

static func _player_cam(tree: SceneTree, me: Node3D) -> void:
	var c := tree.root.get_node_or_null("FishTestCam")
	if c: c.queue_free()
	var cam = me.get("camera")
	if cam and cam.get_camera(): cam.get_camera().make_current()

static func run(tree: SceneTree) -> void:
	var st: Node = tree.root.get_node("SmokeTest")
	var only := String(st.args.get("only", ""))
	var m: Node = tree.root.get_node_or_null("Main/WorldRoot/Fishing")
	var me := Net.local_player()
	if m == null or me == null:
		print("[fish] missing Fishing or player")
		return
	GameState.world.time.minute = 10 * 60
	Skills.add_xp("fishing", Skills.xp_for_level(16))
	for id in ["fishing_rod_starsteel", "worm", "cricket", "glow_grub", "star_lure", "moonbait"]:
		Inventory.add(id, 1 if id.begins_with("fishing") else 12)
	# select the starsteel rod on the hotbar
	for i in Inventory.HOTBAR:
		if Inventory.slots[i].get("id", "") == "fishing_rod":
			Inventory.slots[i] = {"id": "fishing_rod_starsteel", "qty": 1}
			Inventory.select(i)
	Inventory.emit_signal("inventory_changed")
	m.equip_bait("star_lure", false)
	m.debug_fast = true
	await tree.create_timer(0.5).timeout
	var pools: Array = m.get_pools()
	print("[fish] pools: ", pools.size(), " spots: ", m.spots.size())
	if pools.is_empty():
		print("[fish] no pools!")
		return
	# choose a lake pool if possible
	var pool: Dictionary = {}
	var shore := {}
	for p in pools:
		var sh := _shore_near(m, p.pos, 5.0)
		if not sh.is_empty() and (shore.is_empty() or m.water_kind_at(p.pos.x, p.pos.z) == "lake"):
			pool = p
			shore = sh
	if shore.is_empty():
		# no pool near a bank: make one right off the nearest fish spot's shore
		for sp in m.spots:
			var sh2 := _shore_near(m, sp, 5.0)
			if not sh2.is_empty():
				var id: String = m.spawn_special_pool({"kind": "shimmer", "pos": sp, "radius": 1.8, "bonus": 1, "charges": 5, "label": "Shimmering Pool"})
				await tree.create_timer(0.3).timeout
				for p in m.get_pools():
					if p.id == id: pool = p
				shore = _shore_near(m, pool.pos, 5.0) if not pool.is_empty() else {}
				if not shore.is_empty(): break
	print("[fish] pool ", pool.id, " at ", pool.pos, " (", m.water_kind_at(pool.pos.x, pool.pos.z), ") shore ", shore)
	if shore.is_empty():
		return
	me.global_position = shore.pos + Vector3(0, 0.1, 0)
	me.face_towards(pool.pos)
	me.set("_yaw", atan2(-shore.dir.x, -shore.dir.z))
	_aim_camera(me, pool.pos, 0.5, -18.0, 7.0)
	await tree.create_timer(1.0).timeout

	# ------------------------------------------------------------- pool close-up + HUD chip
	if only == "" or only == "pool":
		await st.snap("/tmp/fishing_hud.png")
		_free_cam(tree, pool.pos, Vector3(2.5, 3.2, 4.0))
		await tree.create_timer(0.6).timeout
		await st.snap("/tmp/fishing_pool.png")
		_player_cam(tree, me)

	# ------------------------------------------------------------- cast -> wait -> reel -> reveal
	if only == "" or only == "cast":
		var info: Dictionary = m.find_cast(me)
		print("[fish] cast info: ", info)
		var s: FishingSession = m.start_fishing(me, info)
		if s == null:
			print("[fish] could not start fishing")
			return
		s.auto_hook = true
		await tree.create_timer(0.62).timeout
		await st.snap("/tmp/fishing_cast.png")
		await tree.create_timer(0.9).timeout
		await st.snap("/tmp/fishing_wait.png")
		var t := 0.0
		while is_instance_valid(s) and s.state != "reel" and t < 15.0:
			await tree.create_timer(0.1).timeout
			t += 0.1
		if not is_instance_valid(s) or s.reel == null:
			print("[fish] never reached the reel")
			return
		s.reel._force_hold = 1
		await tree.create_timer(0.9).timeout
		await st.snap("/tmp/fishing_reel.png")
		print("[fish] hooked: ", s.fish.id, " tier ", s.fish.tier, " pool ", s.pool_id)
		s.reel.sim.progress = 0.995
		s.reel._force_hold = -1
		s.reel.sim.zone_x = clampf(s.reel.sim.fish_pos() - s.reel.sim.zone_w / 2.0, 0.0, 1.0 - s.reel.sim.zone_w)
		await tree.create_timer(0.45).timeout
		await st.snap("/tmp/fishing_land.png")
		await tree.create_timer(1.4).timeout
		await st.snap("/tmp/fishing_reveal.png")
		await tree.create_timer(2.5).timeout
		print("[fish] journal: ", FishingJournal.species_caught(), "/", FishingJournal.species_total(), " star_lure left: ", Inventory.count("star_lure"))

	# ------------------------------------------------------------- journal panel
	if only == "" or only == "journal":
		for id in ["minnow", "perch", "trout", "salmon", "koi", "moonfish"]:
			FishingJournal.record(id, FishingSpecies.roll_size(FishingSpecies.get_fish(id), 3, false))
		var ev := InputEventAction.new()
		ev.action = "fishing_journal"
		ev.pressed = true
		Input.parse_input_event(ev)
		await tree.create_timer(0.6).timeout
		await st.snap("/tmp/fishing_journal.png")
		if m.journal_ui and is_instance_valid(m.journal_ui): m.journal_ui.close()
		await tree.create_timer(0.4).timeout

	# ------------------------------------------------------------- night pool
	if only == "" or only == "night":
		GameState.world.time.minute = 22 * 60 + 30
		await tree.create_timer(1.5).timeout
		_aim_camera(me, pool.pos, 0.5, -18.0, 7.0)
		await tree.create_timer(0.5).timeout
		await st.snap("/tmp/fishing_night.png")
		var gid: String = m.spawn_special_pool({"kind": "golden", "pos": pool.pos + Vector3(4, 0, 4)})
		print("[fish] golden pool: ", gid)
		await tree.create_timer(1.2).timeout
		_free_cam(tree, pool.pos, Vector3(5.0, 5.0, 8.0))
		await tree.create_timer(0.4).timeout
		await st.snap("/tmp/fishing_night_pools.png")
