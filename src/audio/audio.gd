class_name Audio
extends RefCounted
## Static audio facade — call from anywhere, any time (menu or world). Safe before the director exists
## (calls are queued) and in headless runs. See src/audio/README.md for every sound name.
##
##   Audio.play("chop_oak", global_position)       # positional one-shot (Vector3 or Node3D), random variant + pitch
##   Audio.play("coin")                             # 2D one-shot
##   Audio.play_ui("ui_click")                      # UI bus, never positional
##   Audio.footstep("grass", pos)                   # surface: grass/dirt/stone/wood/sand/water, "" = auto-detect
##   Audio.stinger("level_up")                      # jingle that ducks the music
##   Audio.music("menu") / Audio.music_auto()       # explicit track or let the world pick by time + weather
##   Audio.emitter("fire", hearth_node)             # looping positional bed parented to a node
##   Audio.thunder(delay, strength)                 # rolling thunder after a delay
##   Audio.set_indoors(true)                        # muffles outdoor ambience, small-room reverb

const Director := preload("res://src/audio/audio_director.gd")
const SURFACES := ["grass", "dirt", "stone", "wood", "sand", "water"]

static func _d() -> AudioDirector:
	return AudioDirector.get_instance()

static func _ready_or_queue(c: Callable) -> bool:
	var d := _d()
	if d == null:
		return false
	if not d.is_inside_tree():
		AudioDirector.queue(c)
		return false
	return true

## Plays a one-shot. `pos`: Vector3 / Node3D for 3D, null for 2D. Returns the player node (or null).
static func play(sound: String, pos = null, volume_db := 0.0, pitch := 1.0) -> Node:
	if not _ready_or_queue(func(): Audio.play(sound, pos, volume_db, pitch)):
		return null
	return _d().play(sound, pos, volume_db, pitch)

static func play_ui(sound: String, volume_db := 0.0) -> void:
	if not _ready_or_queue(func(): Audio.play_ui(sound, volume_db)):
		return
	_d().play(sound, null, volume_db, 1.0, "UI")

static func stinger(sound: String, volume_db := 0.0) -> void:
	if not _ready_or_queue(func(): Audio.stinger(sound, volume_db)):
		return
	_d().stinger(sound, volume_db)

static func has_sound(sound: String) -> bool:
	var d := _d()
	return d != null and d.has_sound(sound)

## A random variant's stream (e.g. for a node that wants its own AudioStreamPlayer3D).
static func stream(sound: String) -> AudioStream:
	var d := _d()
	return d.pick_stream(sound) if d != null else null

static func sound_names() -> PackedStringArray:
	return PackedStringArray(Director.Bank.SFX.keys())

# ------------------------------------------------------------------ footsteps
## surface: "grass" | "dirt" | "stone" | "wood" | "sand" | "water" ("" or "auto" = detect from the ground).
## Aliases accepted: path/soil/farm -> dirt, cobble/rock/plaza -> stone, plank/floor/bridge/indoor -> wood.
static func footstep(surface: String, pos: Vector3, volume_db := 0.0) -> void:
	if not _ready_or_queue(func(): Audio.footstep(surface, pos, volume_db)):
		return
	var s := normalize_surface(surface)
	if s == "":
		s = detect_surface(pos)
	_d().play("step_" + s, pos, volume_db)

static func normalize_surface(surface: String) -> String:
	var s := surface.to_lower()
	match s:
		"", "auto": return ""
		"path", "soil", "farm", "mud", "earth", "tilled": return "dirt"
		"cobble", "rock", "plaza", "brick", "cave": return "stone"
		"plank", "floor", "bridge", "indoor", "pier", "dock": return "wood"
		"beach": return "sand"
		"shallow", "puddle": return "water"
	return s if s in SURFACES else "grass"

## Ground surface under a world position. Order: collider meta "surface" / group "surface_<kind>" (raycast),
## World.surface_at(x, z) if World implements it, then layout heuristics (water, village plaza, plots).
static func detect_surface(pos: Vector3) -> String:
	var d := _d()
	if d == null or not d.is_inside_tree():
		return "grass"
	var w3d := d.get_viewport().find_world_3d()
	if w3d:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.4, pos + Vector3.DOWN * 1.0)
		var hit := w3d.direct_space_state.intersect_ray(q)
		if hit and hit.collider:
			var c: Object = hit.collider
			if c.has_meta("surface"):
				return normalize_surface(String(c.get_meta("surface")))
			if c is Node:
				for s in SURFACES:
					if (c as Node).is_in_group("surface_" + s):
						return s
	var world := d.get_node_or_null("/root/Main/WorldRoot/World")
	if world:
		if world.has_method("surface_at"):
			var r := normalize_surface(str(world.surface_at(pos.x, pos.z)))
			if r != "":
				return r
		if world.has_method("is_water") and world.is_water(pos.x, pos.z) and pos.y < 0.0:
			return "water"
	var flat := Vector2(pos.x - Layout.VILLAGE.x, pos.z - Layout.VILLAGE.z).length()
	if flat < Layout.VILLAGE_RADIUS * 0.55:
		return "stone"
	if Layout.plot_at(pos) >= 0:
		return "grass"
	if flat < Layout.VILLAGE_RADIUS:
		return "dirt"
	return "grass"

# ------------------------------------------------------------------ music
## Explicit track: "morning","day","evening","night","rain","menu" or "" for silence. Overrides auto selection
## until music_auto() is called.
static func music(track: String, fade := 4.0) -> void:
	if not _ready_or_queue(func(): Audio.music(track, fade)):
		return
	_d().set_music_override(track)
	_d().music(track, fade)

## Return to automatic selection (time of day + weather in the world; menu theme outside it).
static func music_auto() -> void:
	if not _ready_or_queue(func(): Audio.music_auto()):
		return
	_d().set_music_override("")

static func stop_music(fade := 3.0) -> void:
	music("", fade)

static func duck_music(db := -9.0, secs := 2.0) -> void:
	var d := _d()
	if d and d.is_inside_tree():
		d.duck_music(db, secs)

# ------------------------------------------------------------------ ambience / world
## Manually drive a 2D bed (0..1). The world's Audio node already drives birds, crickets, rain, wind, village...
static func ambience(name: String, level: float, fade_per_sec := 0.35) -> void:
	if not _ready_or_queue(func(): Audio.ambience(name, level, fade_per_sec)):
		return
	_d().bed(name, level, fade_per_sec)

## Looping positional sound ("fire", "waterfall", "river", "lake", "tavern", "cave" or any SFX name).
static func emitter(name: String, parent: Node = null, pos := Vector3.ZERO, volume_db := 0.0, max_distance := 35.0) -> AudioStreamPlayer3D:
	var d := _d()
	if d == null or not d.is_inside_tree():
		return null
	return d.emitter(name, parent, pos, volume_db, max_distance)

static func set_indoors(on: bool) -> void:
	if not _ready_or_queue(func(): Audio.set_indoors(on)):
		return
	_d().set_indoors(on)

## "outdoor" | "indoor" | "cave" (reverb character).
static func set_space(s: String) -> void:
	if not _ready_or_queue(func(): Audio.set_space(s)):
		return
	_d().set_space(s)

## Distant rolling thunder after `delay` seconds; strength 0..1 (louder/closer).
static func thunder(delay := 0.0, strength := 0.6) -> void:
	var d := _d()
	if d == null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if delay > 0.0 and tree:
		tree.create_timer(delay).timeout.connect(func(): Audio.thunder(0.0, strength))
		return
	var near := strength > 0.8
	Audio.play("thunder", null, lerpf(-14.0, -2.0, clampf(strength, 0.0, 1.0)), randf_range(0.85, 1.0) if not near else 1.0)
	Audio.duck_music(-4.0, 3.0)

static func reload_settings() -> void:
	var d := _d()
	if d and d.is_inside_tree():
		d.apply_settings()

# ------------------------------------------------------------------ UI helper
## Gives every BaseButton under `root` a soft hover tick and click (call once after building a panel).
static func wire_buttons(root: Node) -> void:
	if root == null:
		return
	for n in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.has_meta("audio_wired"):
			continue
		b.set_meta("audio_wired", true)
		b.mouse_entered.connect(_on_hover.bind(b))
		b.pressed.connect(_on_press)

static func _on_hover(b: BaseButton) -> void:
	if is_instance_valid(b) and not b.disabled:
		play_ui("ui_hover")

static func _on_press() -> void:
	play_ui("ui_click")
