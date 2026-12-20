extends RefCounted
## Gameplay screenshot tour. Works with or without the real Player/World (uses tests/gameplay_fallback.gd).
##   tools/godot.sh --shot /tmp/g_end.png 5 --script=res://tests/gameplay_steps.gd
## Saves /tmp/g_*.png along the way.

const FB := preload("res://tests/gameplay_fallback.gd")

static func run(tree: SceneTree) -> void:
	var st: Node = tree.root.get_node("SmokeTest")
	var res: Node = tree.root.get_node_or_null("Main/WorldRoot/Resources")
	if res == null:
		print("[gp] no Resources node!")
		return
	var me: Node3D = FB.ensure(tree)
	GameState.world.time.minute = 10 * 60
	await tree.create_timer(0.5).timeout
	var only := String(st.args.get("only", ""))

	# ---------------------------------------------------------- village stations
	if only == "" or only == "village":
		FB.place_near(me, Layout.SPAWN, 0.0)
		FB.look(tree, Vector3(0, 1, -4), Vector3(0, 13, 24))
		await tree.create_timer(0.3).timeout
		await st.snap("/tmp/g_village.png")
		for s in res.stations.get_children():
			if s is GameplayStation:
				var p: Vector3 = s.global_position
				var fwd: Vector3 = -s.global_transform.basis.z
				FB.look(tree, p + Vector3(0, 1.2, 0), fwd * 8.0 + Vector3(0, 3.5, 0) + s.global_transform.basis.x * 2.0)
				await tree.create_timer(0.2).timeout
				await st.snap("/tmp/g_station_%s.png" % s.name)

	# ---------------------------------------------------------- tree chop
	if only == "" or only == "tree":
		var t: Node3D = res.nodes.get("tree_birch_3")
		FB.place_near(me, t.global_position, 1.6, Vector3(1, 0, 0.3))
		await tree.create_timer(0.3).timeout
		FB.look(tree, t.global_position + Vector3(0, 2, 0), Vector3(-3, 4, 9))
		t.interact(me)
		await tree.create_timer(0.48).timeout
		await st.snap("/tmp/g_tree_hit.png")
		# CPU-bound test machines run at a few fps: finish the tree directly instead of waiting for 4 swings
		while not t.depleted:
			res.send_hit(t.node_id, 2.0)
		await tree.create_timer(0.5).timeout
		await st.snap("/tmp/g_tree_fall.png")
		await tree.create_timer(1.2).timeout
		await st.snap("/tmp/g_tree_land.png")
		await tree.create_timer(2.0).timeout
		await st.snap("/tmp/g_tree_stump.png")
		print("[gp] logs: ", Inventory.count("log"), " depleted: ", t.depleted)

	# ---------------------------------------------------------- rocks + ore
	if only == "" or only == "rock":
		var r: Node3D = res.nodes.get("rock_copper_1")
		FB.place_near(me, r.global_position, 2.0, Vector3(1, 0, 0))
		await tree.create_timer(0.3).timeout
		FB.look(tree, r.global_position + Vector3(0, 1, 0), Vector3(-2, 3.5, 7))
		await st.snap("/tmp/g_ore.png")
		r.interact(me)
		await tree.create_timer(0.85).timeout
		await st.snap("/tmp/g_ore_hit.png")
		while not r.depleted:
			res.send_hit(r.node_id, 2.0)
		await tree.create_timer(0.25).timeout
		await st.snap("/tmp/g_ore_shatter.png")
		await tree.create_timer(1.5).timeout
		await st.snap("/tmp/g_ore_rubble.png")
		print("[gp] copper: ", Inventory.count("copper_ore"))
		# gallery of all node kinds
		var kinds := ["rock_stone_0", "rock_iron_0", "rock_gold_0", "rock_crystal_0", "rock_starstone_0", "tree_oak_0", "tree_maple_0",
			"tree_elder_0", "tree_starwood_0", "berry_bush_0", "mushroom_0", "flower_0", "herb_0", "fiber_0"]
		for id in kinds:
			var n: Node3D = res.nodes.get(id)
			if n == null: continue
			var big: bool = id.begins_with("tree")
			FB.look(tree, n.global_position + Vector3(0, 3.0 if big else 0.5, 0), Vector3(0, 3.0, 13.0) if big else Vector3(0, 2.2, 4.5))
			await tree.create_timer(0.15).timeout
			await st.snap("/tmp/g_node_%s.png" % id)

	# ---------------------------------------------------------- forage
	if only == "" or only == "forage":
		var b: Node3D = res.nodes.get("berry_bush_2")
		FB.place_near(me, b.global_position, 1.5, Vector3(0, 0, 1))
		FB.look(tree, b.global_position + Vector3(0, 0.8, 0), Vector3(2.5, 3, 6))
		await tree.create_timer(0.3).timeout
		b.interact(me)
		await tree.create_timer(0.75).timeout
		await st.snap("/tmp/g_bush_pick.png")
		await tree.create_timer(1.0).timeout
		await st.snap("/tmp/g_bush_empty.png")

	# ---------------------------------------------------------- fishing
	if only == "" or only == "fish":
		var spot: Node3D = res.fish_spots[0]
		var w := GameplayAssets.world()
		var shore := spot.global_position
		# walk out from the spot until we find dry ground
		var dir := Vector3(1, 0, 0)
		for a in 16:
			var d := Vector3(cos(a * TAU / 16), 0, sin(a * TAU / 16))
			var p := spot.global_position + d * 6.0
			if w == null or not w.has_method("is_water") or not w.is_water(p.x, p.z):
				dir = d
				break
		shore = spot.global_position + dir * 6.0
		shore.y = GameplayAssets.ground_y(shore.x, shore.z, 0.0)
		me.global_position = shore
		me.face_towards(spot.global_position)
		FB.look(tree, (shore + spot.global_position) * 0.5 + Vector3(0, 1, 0), dir.cross(Vector3.UP) * 9.0 + Vector3(0, 4, 0))
		await tree.create_timer(0.3).timeout
		spot.interact(me)
		await tree.create_timer(0.8).timeout
		await st.snap("/tmp/g_fish_cast.png")
		await tree.create_timer(1.5).timeout
		await st.snap("/tmp/g_fish_wait.png")
		var game: Node = null
		for i in 120:
			await tree.create_timer(0.1).timeout
			for c in tree.root.get_children():
				if c is FishingMinigame: game = c
			if game: break
		if game:
			await tree.create_timer(0.6).timeout
			await st.snap("/tmp/g_fish_game.png")
			game.progress = 0.99
			await tree.create_timer(1.8).timeout
			await st.snap("/tmp/g_fish_catch.png")
		await tree.create_timer(2.0).timeout
		print("[gp] fish in bag: ", Inventory.count("minnow") + Inventory.count("trout") + Inventory.count("carp") + Inventory.count("bass") + Inventory.count("salmon") + Inventory.count("koi"))

	# ---------------------------------------------------------- bugs
	if only == "" or only == "bugs":
		var pts: Array = res.bugs.points
		var p0: Vector3 = pts[0]
		me.global_position = p0 + Vector3(4, 0, 0)
		me.global_position.y = GameplayAssets.ground_y(me.global_position.x, me.global_position.z, 0.0)
		await tree.create_timer(1.6).timeout
		var bug: Node3D = res.bugs.nearest_bug(me.global_position, 30.0)
		if bug:
			FB.look(tree, bug.global_position, Vector3(1.2, 0.6, 2.2))
			await tree.create_timer(0.2).timeout
			await st.snap("/tmp/g_bug.png")
			me.global_position = bug.global_position - Vector3(1.2, bug.global_position.y - GameplayAssets.ground_y(bug.global_position.x, bug.global_position.z), 0)
			FB.look(tree, me.global_position + Vector3(0, 1, 0), Vector3(2, 2.5, 5))
			res.bugs.player_speed = 0.0
			res.bugs.swing(me, bug)
			await tree.create_timer(0.5).timeout
			await st.snap("/tmp/g_bug_swing.png")
			await tree.create_timer(1.5).timeout
			print("[gp] bugs caught: ", Inventory.count(bug.species) if is_instance_valid(bug) else -1)
		# night bugs
		GameState.world.time.minute = 22 * 60
		await tree.create_timer(2.5).timeout
		var nb: Node3D = res.bugs.nearest_bug(me.global_position, 40.0)
		if nb:
			FB.look(tree, nb.global_position, Vector3(2, 1, 3.5))
			await tree.create_timer(0.2).timeout
			await st.snap("/tmp/g_bug_night.png")
		GameState.world.time.minute = 10 * 60

	# ---------------------------------------------------------- eat + craft
	if only == "" or only == "eat":
		Inventory.add("berry_pie", 1)
		FB.look(tree, me.global_position + Vector3(0, 1.2, 0), Vector3(0, 1.5, 4.5))
		res.eat("berry_pie", me)
		await tree.create_timer(1.8).timeout
		await st.snap("/tmp/g_eat.png")
		print("[gp] well fed: ", GameplayBuffs.well_fed())
