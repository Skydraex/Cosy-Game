extends Node
## Two-process co-op test (headless):
##   godot --headless --path . res://tests/player_coop.tscn -- --role=host
##   godot --headless --path . res://tests/player_coop.tscn -- --role=client
## The client walks forward; both sides print every player's position a few times, then quit.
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
	GameState.profile = {"name": "Host" if role == "host" else "Client", "appearance": CharacterModel.random_appearance()}
	if role == "host":
		GameState.new_world("CoopTest")
		Net.host(true, PORT)
	else:
		await get_tree().create_timer(4.0).timeout
		Net.join("127.0.0.1", PORT)
	Events.player_spawned.connect(func(id, p): print("[coop:%s] spawned peer %d '%s' local=%s at %s" % [role, id, p.display_name, p.is_local(), p.global_position]))
	Net.peer_ready.connect(func(id): print("[coop:%s] peer_ready %d t=%d" % [role, id, Time.get_ticks_msec()]))
	Events.world_ready.connect(func(): print("[coop:%s] world_ready t=%d" % [role, Time.get_ticks_msec()]))
	Events.player_despawned.connect(func(id): print("[coop:%s] despawned %d" % [role, id]))
	await get_tree().create_timer(30.0 if role == "client" else 34.0).timeout
	_dump("before move")
	print("[coop:%s] Net.players=%s" % [role, Net.players])
	if role == "client":
		Input.action_press("move_forward")
		await get_tree().create_timer(1.5).timeout
		Input.action_release("move_forward")
		var me = Net.local_player()
		if me: me.play_tool_swing("axe", me.global_position + me.get_forward() * 1.5)
		me.set_appearance(CharacterModel.random_appearance())
	else:
		await get_tree().create_timer(1.5).timeout
	await get_tree().create_timer(2.5).timeout
	_dump("after move")
	await get_tree().create_timer(2.0 if role == "client" else 4.0).timeout
	_dump("end")
	get_tree().quit()

func _dump(tag: String) -> void:
	var s := "[coop:%s] %s:" % [role, tag]
	for id in Net.player_nodes:
		var p = Net.player_nodes[id]
		if is_instance_valid(p):
			s += " | %d %s pos=%s busy=%s app.top=%s" % [id, p.display_name, p.global_position.snapped(Vector3.ONE * 0.01), p.is_busy(), p.get_appearance().top_color]
	print(s)
