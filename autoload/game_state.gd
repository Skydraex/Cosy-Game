extends Node
## Session + persistence.
##  - profile: the local character (name, appearance). Saved per character on this machine.
##  - world: the shared valley state. The HOST owns it, saves it, and sends a snapshot to joiners.
##
## World dictionary layout (all keys JSON-safe):
##   time:   {"day": int, "minute": int}            minute 0..1439
##   nodes:  {node_id: respawn_total_minute}        depleted resource nodes (trees, rocks, bushes...)
##   plots:  {plot_id(str): {"owner": String, "tiles": {"x,z": tile}, "buildings": {uid: building}}}
##   drops:  {}                                     reserved
##   flags:  {}                                     misc world flags
## Subsystems mutate world ONLY on the host, then broadcast the change by RPC (see SPEC.md).

signal world_loaded   # fired on host after load/new and on clients after snapshot arrives
signal character_saving   # just before the character file is written (systems copy per-character data into profile)

const MINUTES_PER_DAY := 1440
const REAL_SECONDS_PER_GAME_MINUTE := 1.0   # 24 real minutes per day
const START_MINUTE := 6 * 60 + 30

var profile: Dictionary = {"name": "", "appearance": {}}
var world_name: String = "My Valley"
var world: Dictionary = {}
var last_position := Vector3.ZERO           # restored on load if non-zero
var _minute_accum := 0.0
var _autosave_accum := 0.0
var in_game := false

func _ready() -> void:
	new_world()

# ---------------------------------------------------------------- time
func _process(delta: float) -> void:
	if not in_game: return
	_minute_accum += delta / REAL_SECONDS_PER_GAME_MINUTE
	while _minute_accum >= 1.0:
		_minute_accum -= 1.0
		_advance_minute()
	_autosave_accum += delta
	if Net.is_host():
		if _autosave_accum > 120.0:
			_autosave_accum = 0.0
			save_world()
			save_character()
	elif _autosave_accum > 300.0:   # co-op clients: keep the character safe if the game or host crashes
		_autosave_accum = 0.0
		save_character()

func _advance_minute() -> void:
	var t: Dictionary = world.time
	t.minute += 1
	if t.minute >= MINUTES_PER_DAY:
		t.minute = 0
		t.day += 1
		Events.new_day.emit(t.day)
	Events.time_changed.emit(t.day, t.minute)

## Host broadcasts authoritative time occasionally; clients snap to it.
func set_time(day: int, minute: int) -> void:
	var old_day: int = world.time.day
	world.time = {"day": day, "minute": minute}
	if day > old_day:
		Events.new_day.emit(day)
	Events.time_changed.emit(day, minute)

func day() -> int: return world.time.day
func minute() -> int: return world.time.minute
func total_minutes() -> int: return world.time.day * MINUTES_PER_DAY + world.time.minute
func hour_float() -> float: return world.time.minute / 60.0 + _minute_accum / 60.0
func clock_text() -> String:
	var m: int = world.time.minute
	var h := m / 60
	var ampm := "am" if h < 12 else "pm"
	var h12 := h % 12
	if h12 == 0: h12 = 12
	return "%d:%02d %s" % [h12, m % 60, ampm]     # SPEC v17: days are never numbered or shown

## SPEC v17: a soft name for the time of day (shown where "Day N" used to be).
func part_of_day() -> String:
	var h: int = world.time.minute / 60
	if h >= 5 and h < 12: return "Morning"
	if h >= 12 and h < 17: return "Afternoon"
	if h >= 17 and h < 21: return "Evening"
	return "Night"

# ---------------------------------------------------------------- world
func new_world(name: String = "My Valley") -> void:
	world_name = name
	world = {
		"time": {"day": 1, "minute": START_MINUTE},
		"nodes": {},
		"plots": {},
		"drops": {},
		"flags": {},
	}

func load_world_snapshot(d: Dictionary) -> void:
	world = d
	for k in ["nodes", "plots", "drops", "flags"]:
		if not world.has(k): world[k] = {}
	if not world.has("time"): world.time = {"day": 1, "minute": START_MINUTE}
	world_loaded.emit()

# ---------------------------------------------------------------- persistence
func _world_path(name: String) -> String:
	return "user://worlds/%s.json" % name.validate_filename()

func _char_path(name: String) -> String:
	return "user://characters/%s.json" % name.validate_filename()

func list_worlds() -> PackedStringArray:
	return _list("user://worlds")

func list_characters() -> PackedStringArray:
	return _list("user://characters")

func _list(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null: return out
	for f in d.get_files():
		if f.ends_with(".json"): out.append(f.get_basename())
	return out

func save_world() -> void:
	if not Net.is_host(): return
	DirAccess.make_dir_recursive_absolute("user://worlds")
	_write_json(_world_path(world_name), {"name": world_name, "world": world, "version": 1})

func load_world(name: String) -> bool:
	var d = _read_json(_world_path(name))
	if d == null: return false
	world_name = d.get("name", name)
	load_world_snapshot(d.get("world", {}))
	return true

func save_character() -> void:
	if profile.name == "": return
	character_saving.emit()
	DirAccess.make_dir_recursive_absolute("user://characters")
	var pos := last_position
	var me := Net.local_player()
	if me: pos = me.global_position
	_write_json(_char_path(profile.name), {
		"profile": profile,
		"inventory": Inventory.to_dict(),
		"skills": Skills.to_dict(),
		"position": [pos.x, pos.y, pos.z],
		"version": 1,
	})

func load_character(name: String) -> bool:
	var d = _read_json(_char_path(name))
	if d == null: return false
	profile = d.get("profile", profile)
	# facecustom (owner, SPEC v15): no child player body. Old saves migrate to slim; hair, outfit and face stay as they were.
	if profile.get("appearance") is Dictionary and String((profile.appearance as Dictionary).get("body", "")) == "child":
		profile.appearance["body"] = "slim"
	Inventory.from_dict(d.get("inventory", {}))
	Skills.from_dict(d.get("skills", {}))
	var p: Array = d.get("position", [0, 0, 0])
	last_position = Vector3(p[0], p[1], p[2])
	return true

func delete_character(name: String) -> void:
	DirAccess.remove_absolute(_char_path(name))
	DirAccess.remove_absolute(_char_path(name) + ".bak")

## SPEC v27: atomic save. Write a temp file, flush, keep the previous save as .bak, then rename over the real file,
## so a crash or kill mid-write can never leave a half-written (or empty) world / character.
func _write_json(path: String, data) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

func _read_json(path: String):
	for p in [path, path + ".bak"]:   # a missing or corrupt save falls back to the previous good one
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null: continue
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary: return d
	return null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and in_game:
		save_character()
		save_world()
