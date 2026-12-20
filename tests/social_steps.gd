extends RefCounted
## Social visual test: Help Board (3D + panel), Trading Post (3D) and the trade window.
## tools/godot.sh --shot /tmp/s_end.png 5 --script=res://tests/social_steps.gd
## Saves /tmp/s_board3d.png, /tmp/s_board_ui.png, /tmp/s_community.png, /tmp/s_post3d.png, /tmp/s_trade_ui.png.
## Also writes the social markers it used to /tmp/social_markers.txt.

static func run(tree: SceneTree) -> void:
	var social = tree.get_first_node_in_group("social")
	var world = tree.get_first_node_in_group("world")
	if social == null:
		push_error("social_steps: no Social node")
		return
	var snap = tree.root.get_node("SmokeTest")
	var f := FileAccess.open("/tmp/social_markers.txt", FileAccess.WRITE)
	for n in ["help_board", "community_board", "trading_post", "notice_board", "market", "market_stall", "plaza_centre", "spawn"]:
		var has: bool = world != null and world.markers().has(n)
		f.store_line("%s %s %s" % [n, has, world.get_marker(n) if has else "fallback"])
	f.close()
	# --- seed some requests + goal progress from "neighbours"
	var core: SocialCore = social.core
	var me: String = social.my_name()
	var who := ["Juniper", "Rowan", "Posy"]
	var asks := [["carrot", 12, 60], ["oak_log", 20, 120], ["trout", 3, 45], ["wild_berries", 10, 0], ["veggie_stew", 2, 80]]
	for i in asks.size():
		core.deposit(who[i % 3], "seed%d" % i, "post", {"item": asks[i][0], "qty": asks[i][1]}, {}, asks[i][2])
	core.deposit("Rowan", "seed_f1", "fulfil", {"rid": core.s.requests.keys()[0]}, {"carrot": 5}, 0)
	core.handle("Juniper", "goal_progress", {"acts": {"crop_planted": 37, "fish_caught": 22}})
	core.handle("Rowan", "goal_progress", {"acts": {"crop_planted": 14, "fish_caught": 9}})
	core._box_add(me, {"potato": 6, "wild_berries": 4}, 35, "Posy brought you 6 Potatoes.")
	core.rep(me).tokens = 34
	core.rep(me).neigh = 23
	social._flush()
	Inventory.add("trout", 4)
	Inventory.add("wild_berries", 12)
	Inventory.add("oak_log", 8)
	if world and world.sky: world.sky.force_hour(16.8)
	var player = Net.local_player()
	var cam := Camera3D.new()
	cam.far = 1500.0
	cam.fov = 55.0
	tree.root.add_child(cam)
	# --- 3D Help Board
	var hb: Node3D = social.site.board_root
	var fwd := -hb.global_transform.basis.z
	cam.current = true
	cam.global_position = hb.global_position + fwd * 5.5 + Vector3(1.2, 2.3, 0)
	cam.look_at(hb.global_position + Vector3(0, 1.4, 0), Vector3.UP)
	if player: player.global_position = hb.global_position + fwd * 2.0 + Vector3(-0.6, 0, 0)
	for i in 20: await tree.process_frame
	await snap.snap("/tmp/s_board3d.png")
	# --- Board panel (requests)
	cam.current = false
	if player: player.global_position = hb.global_position + fwd * 2.2
	for i in 4: await tree.process_frame
	social.open_board("requests")
	for i in 12: await tree.process_frame
	await snap.snap("/tmp/s_board_ui.png")
	social.open_board("community")
	for i in 10: await tree.process_frame
	await snap.snap("/tmp/s_community.png")
	social.open_board("tokens")
	for i in 10: await tree.process_frame
	await snap.snap("/tmp/s_tokens.png")
	var hud = tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud: hud.close_panel()
	# --- Trading Post 3D, with Juniper waiting at booth 2
	core.booth_join("Juniper", 1)
	social._flush()
	var tp: Node3D = social.site.post_root
	cam.current = true
	cam.global_position = tp.global_position + Vector3(7.5, 4.2, 7.5)
	cam.look_at(tp.global_position + Vector3(0, 1.3, 0), Vector3.UP)
	for i in 20: await tree.process_frame
	await snap.snap("/tmp/s_post3d.png")
	# --- trade window: I join Juniper; she offers, I offer
	cam.current = false
	if player: player.global_position = social.site.booth_position(1)
	social.booth_join(1)
	for i in 6: await tree.process_frame
	core.trade_offer("Juniper", {"strawberry": 0, "glowcap": 3, "maple_log": 6}, 40)
	social._flush()
	social.trade_offer({"trout": 2, "wild_berries": 8}, 0)
	core.trade_lock("Juniper", int(core.booths[1].rev), true)
	social._flush()
	for i in 12: await tree.process_frame
	await snap.snap("/tmp/s_trade_ui.png")
	if world and world.sky: world.sky.force_hour(-1.0)
