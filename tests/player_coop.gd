extends Node
## Two-process co-op test (headless), event-driven so slow machines still work:
##   godot --headless --path . res://tests/player_coop.tscn -- --autostart --role=host
##   godot --headless --path . res://tests/player_coop.tscn -- --autostart --role=client
## Host waits for the client's player, client walks + swings + changes outfit; both print every
## player's position/appearance; client quits, host reports the despawn and quits.
const PORT := 24777
var role := "host"
var main: Node

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.substr(7)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Events.player_spawned.connect(func(id, p): print("[coop:%s] spawned peer %d '%s' local=%s at %s" % [role, id, p.display_name, p.is_local(), p.global_position.snapped(Vector3.ONE * 0.01)]))
	Events.player_despawned.connect(func(id): print("[coop:%s] despawned %d" % [role, id]))
	Net.session_ended.connect(func(r): print("[coop:%s] session ended t=%d: %s" % [role, Time.get_ticks_msec(), r]))
	Net.connection_failed.connect(func(r): print("[coop:%s] connection failed: %s" % [role, r]))
	Net.peer_ready.connect(func(id): print("[coop:%s] peer_ready %d t=%d" % [role, id, Time.get_ticks_msec()]))
	Net.connected_ok.connect(func(): print("[coop:%s] connected_ok t=%d" % [role, Time.get_ticks_msec()]))
	Events.world_ready.connect(func(): print("[coop:%s] world_ready t=%d" % [role, Time.get_ticks_msec()]))
	GameState.profile = {"name": "Host" if role == "host" else "Client", "appearance": CharacterModel.random_appearance()}
	if role == "host":
		GameState.new_world("CoopTest")
		Net.host(true, PORT)
		multiplayer.peer_connected.connect(func(id):
			var ep := multiplayer.multiplayer_peer as ENetMultiplayerPeer
			if ep and ep.get_peer(id): ep.get_peer(id).set_timeout(0, 120000, 240000))
		await _wait(func(): return Net.player_nodes.size() >= 2, 1500.0)
		_dump("both spawned")
		var cid := 0
		for id in Net.player_nodes: if id != 1: cid = id
		var start: Vector3 = Net.player_nodes[cid].global_position if cid else Vector3.ZERO
		await _wait(func(): return cid != 0 and Net.player_nodes.has(cid) and Net.player_nodes[cid].global_position.distance_to(start) > 2.0, 120.0)
		_dump("client moved")
		await _wait(func(): return cid != 0 and Net.player_nodes.has(cid) and Net.player_nodes[cid].is_busy(), 30.0)
		print("[coop:host] client busy (swing replicated) = ", cid != 0 and Net.player_nodes.has(cid) and Net.player_nodes[cid].is_busy())
		await _wait(func(): return not Net.player_nodes.has(cid), 120.0)
		_dump("client left")
	else:
		await get_tree().create_timer(3.0).timeout
		Net.join("127.0.0.1", PORT)
		# Slow shared test machine: the client's world build blocks for a long time, so widen ENet timeouts
		# (core request: do this in Net while a joiner loads).
		multiplayer.connected_to_server.connect(func():
			var ep := multiplayer.multiplayer_peer as ENetMultiplayerPeer
			if ep: ep.get_peer(1).set_timeout(0, 120000, 240000))
		await _wait(func(): return Net.local_player() != null and Net.player_nodes.size() >= 2, 300.0)
		await get_tree().create_timer(2.0).timeout
		_dump("both spawned")
		Input.action_press("move_forward")
		await get_tree().create_timer(1.5).timeout
		Input.action_release("move_forward")
		await get_tree().create_timer(1.0).timeout
		var me = Net.local_player()
		me.set_appearance(CharacterModel.random_appearance())
		await me.play_tool_swing("axe", me.global_position + me.get_forward() * 1.5)
		await get_tree().create_timer(1.5).timeout
		_dump("after move")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()

func _wait(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().create_timer(0.25).timeout
		t += 0.25

func _dump(tag: String) -> void:
	var s := "[coop:%s] t=%d keys=%s %s:" % [role, Time.get_ticks_msec(), Net.player_nodes.keys(), tag]
	for id in Net.player_nodes:
		var p = Net.player_nodes[id]
		if is_instance_valid(p):
			s += " | %d %s local=%s pos=%s top=%s" % [id, p.display_name, p.is_local(), p.global_position.snapped(Vector3.ONE * 0.01), p.get_appearance().top_color]
	print(s)
