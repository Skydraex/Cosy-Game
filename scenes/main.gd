extends Node
## App flow: menu -> (character select/create) -> host/join -> world -> back to menu.
## The UI owns the menu screens; it calls these functions on /root/Main.

const MENU_SCENE := "res://src/ui/main_menu.tscn"
const WORLD_SCENE := "res://scenes/world.tscn"

var _menu: Node = null
var _world: Node = null
var _pending_world_name := ""
var _pending_load := false

func _ready() -> void:
	Net.connected_ok.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	Net.session_ended.connect(_on_session_ended)
	# Tests can skip the menu with:  -- --autostart
	if "--autostart" in OS.get_cmdline_user_args() or has_meta("autostart"):
		return
	show_menu()

func show_menu(message: String = "") -> void:
	if _world:
		_world.queue_free()
		_world = null
	GameState.in_game = false
	if _menu == null and ResourceLoader.exists(MENU_SCENE):
		_menu = load(MENU_SCENE).instantiate()
		add_child(_menu)
	if _menu and message != "" and _menu.has_method("show_message"):
		_menu.show_message(message)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ResourceLoader.exists("res://src/audio/audio.gd"):
		var audio = load("res://src/audio/audio.gd")
		if audio and audio.can_instantiate(): audio.music_auto()

## Solo or hosted play. world_name: existing save to load, or a new world name.
func start_host(open_to_friends: bool, world_name: String, load_existing: bool) -> void:
	_pending_world_name = world_name
	_pending_load = load_existing
	if load_existing and GameState.load_world(world_name):
		pass
	else:
		GameState.new_world(world_name)
	Net.host(open_to_friends)

func start_join(address: String) -> void:
	Net.join(address)

func leave_to_menu(reason: String = "") -> void:
	if GameState.in_game:
		GameState.save_character()
		GameState.save_world()
	Net.end_session(reason)

func _on_connected() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	_world = load(WORLD_SCENE).instantiate()
	add_child(_world)
	# P32: WorldRoot builds its parts over several frames behind a loading screen; in_game and world_loaded wait until
	# every part exists (they used to follow add_child at once, when the build was one frozen frame).
	if _world.has_signal("built") and not bool(_world.get("is_built")):
		await _world.built
	if not is_instance_valid(_world): return
	GameState.in_game = true
	if Net.is_host():
		GameState.world_loaded.emit()

func _on_failed(reason: String) -> void:
	show_menu(reason)

func _on_session_ended(reason: String) -> void:
	show_menu(reason)
