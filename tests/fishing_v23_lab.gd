extends "res://tests/skillfeel_lab.gd"
## SPEC v23 review frames on the REAL v2 player (AD round 76: never the KayKit knight), Forward+:
##   aim indicator (open water / inside a pool / on land), the three pool types (round sparkles), and finds landed through
##   the real session (forced find -> easy reel -> the approved catch showcase pose).
## Reuses the Skill-feel lab scene (world, sky, Player, helpers); this file only changes _run.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot.bin \
##     --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 \
##     --fixed-fps 30 res://tests/fishing_v23_lab.tscn -- --out=/tmp/fishing_v23 [--only=aim,pools,finds]

const FishingFinds := preload("res://src/fishing/fishing_finds.gd")

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[v23lab] saved ", path)

func _run() -> void:
	var out := String(args.get("out", "/tmp/fishing_v23"))
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = String(args.get("only", "aim,pools,finds")).split(",")
	GameState.new_world("FishV23Lab")
	GameState.world.time.minute = 16 * 60
	GameState.profile = {"name": "Lab", "appearance": CharacterModel.default_appearance()}
	Inventory.clear()
	Skills.reset()
	Skills.add_xp("fishing", Skills.xp_for_level(8))
	Inventory.add("fishing_rod_iron", 1)
	Inventory.select(0)
	mgr = LabManager.new()
	add_child(mgr)
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Lab", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 6)})
	add_child(player)
	Net.player_nodes[Net.my_id()] = player
	await wait(1.0)
	var holder := Node3D.new()
	holder.name = "FishHolder"
	add_child(holder)
	var w := LabWorld.new()
	w.name = "World"
	holder.add_child(w)
	var fm := FishingManager.new()
	fm.name = "Fishing"
	holder.add_child(fm)
	fm.debug_fast = true
	await wait(0.3)
	var ph := fm.spawn_special_pool({"kind": "shimmer", "pos": Vector3(0.6, 0, -10.5), "radius": 2.1, "ptype": "heavy", "minutes": 999})
	var pd := fm.spawn_special_pool({"kind": "shimmer", "pos": Vector3(-6.5, 0, -9.5), "radius": 1.7, "ptype": "darting", "minutes": 999})
	var pg := fm.spawn_special_pool({"kind": "shimmer", "pos": Vector3(7.0, 0, -9.5), "radius": 1.9, "ptype": "glimmer", "minutes": 999})
	for id in [ph, pd, pg]:     # pin them for framing (no drift)
		var d: Dictionary = GameState.world.fishing.pools[id]
		d.ax = float(d.get("ax", 0.0))
		d.bx = d.ax
		d.bz = d.az
	await _place_player(Vector3(0, 0.05, -2.6), Vector3(0, 0, -20))
	if player.camera:
		player.camera.get_camera().make_current()
		player.camera.snap()
	await wait(1.5)
	if "pools" in only:
		for pair in [[pd, "darting"], [ph, "heavy"], [pg, "glimmer"]]:
			var c := fm.pool_pos(String(pair[0]))
			_view(c + Vector3(1.8, 2.8, 3.6), c, 50.0)
			await wait(0.8)
			await _snap(out + "/fishing_v23_pool_%s.png" % pair[1])
		if player.camera: player.camera.get_camera().make_current()
	if "aim" in only:
		var to_pool := fm.pool_pos(ph) - player.global_position
		to_pool.y = 0.0
		for c in [["open", Vector3(-0.55, 0, -1), 0.55], ["pool", to_pool, 0.0], ["land", Vector3(-1.0, 0, 0.3), 0.0]]:
			fm.debug_aim_dir = (c[1] as Vector3).normalized()
			fm.begin_aim()
			fm.aim_hold = float(c[2])
			if c[0] == "pool":     # just long enough for the ring to sit in the middle of the heavy pool
				var lo := 0.0
				var hi := 4.0
				for k in 30:
					fm.aim_hold = (lo + hi) * 0.5
					var p := fm.aim_point_now()
					if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() < to_pool.length(): lo = fm.aim_hold
					else: hi = fm.aim_hold
			var hold := fm.aim_hold
			await wait(0.9)                     # wind-up settles, the character turns, the rod bows back
			fm.aim_hold = hold                  # (the hold kept growing while we waited)
			fm._update_aim(0.0)
			await wait(0.05)
			fm.aim_hold = hold
			await _snap(out + "/fishing_v23_aim_%s.png" % c[0])
			fm.cancel_aim()
			await wait(0.6)
		fm.debug_aim_dir = Vector3.ZERO
	if "finds" in only:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var bottle := FishingFinds.roll_bottle({"recipes_open": [], "notes_unseen": ["note_boathouse"]}, rng)
		var lost: Dictionary = FishingFinds._base("lost", [["lost_pips_sailboat", 1]])
		lost.id = "lost_pips_sailboat"
		lost.cat = "lost"
		lost.name = "Pip's Toy Sailboat"
		lost.model = "lost"
		lost.pose = {"badge": "Lost Property", "line": "This belongs to someone...", "times": {"lift": 0.4, "present": 0.6, "hold": 1.2, "tuck": 0.45}}
		var finds := [FishingFinds.roll_chest(rng), FishingFinds._base("worn_boot", [["worn_boot", 1]]), bottle]
		if args.has("all_finds"):
			for j in ["tangled_line", "driftwood", "rusty_can", "old_bottle"]:
				finds.append(FishingFinds._base(j, [[j, 1]]))
			finds.append(lost)
		if args.has("finds"):      # --finds=old_bottle,lost_pips_sailboat : only these
			var keep: PackedStringArray = String(args.finds).split(",")
			finds = finds.filter(func(f): return String(f.id) in keep)
		for f in finds:
			fm.debug_force_find = f
			var s: FishingSession = fm.start_fishing(player, {"pos": Vector3(0.4, Layout.WATER_Y, -8.5), "pool_id": "", "water": "lake"})
			if s == null:
				print("[v23lab] FAIL: no session")
				break
			s.auto_hook = true
			var res := [""]
			s.ended.connect(func(r): res[0] = r)
			var shot := false
			var t := 0.0
			while res[0] == "" and t < 40.0:
				await get_tree().process_frame
				t += get_process_delta_time()
				if not is_instance_valid(s): break
				if s.state == "reel" and s.reel and is_instance_valid(s.reel):
					var sim: FishingReelSim = s.reel.sim
					s.reel._force_hold = 1 if sim.fish_pos() > sim.zone_x + sim.zone_w * 0.5 + sim.zone_v * 0.15 else 0
				if not shot and s.state == "showcase" and s.showcase and is_instance_valid(s.showcase) and String(s.showcase.phase) == "hold":
					await wait(0.35)
					await _snap(out + "/fishing_v23_find_%s.png" % String(f.id))
					shot = true
			print("[v23lab] find ", f.id, " -> ", res[0], "  shot ", shot)
			await wait(0.8)
		print("[v23lab] bag: pouches ", Inventory.count("old_coin_pouch"), " boots ", Inventory.count("worn_boot"),
			" notes ", Inventory.count("bottle_note_boathouse"))
	print("[v23lab] done")
	get_tree().quit()
