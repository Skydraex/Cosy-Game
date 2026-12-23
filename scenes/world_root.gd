extends Node3D
## Assembles the play session from each team's entry-point script, in dependency order.
## Each entry point is a Node script that builds its own children in _ready().
##   World     (src/world/world_builder.gd)       terrain, water, sky, lighting, scenery, POIs
##   Resources (src/gameplay/resource_manager.gd) gatherable nodes, fishing, bugs, shop, wardrobe
##   Farm      (src/farm/farm_manager.gd)         plots, tiles, crops, building placement
##   Players   (src/player/player_manager.gd)     MultiplayerSpawner + player characters
##   HUD       (src/ui/hud.gd)                    CanvasLayer with all in-game UI
## Build from GameState.world in _ready(): it is already populated on host AND clients.
## Node names matter: other modules find each other via get_node("/root/Main/WorldRoot/<Name>")
## or the groups listed in SPEC.md.

const PARTS := [
	["World", "res://src/world/world_builder.gd"],
	["Resources", "res://src/gameplay/resource_manager.gd"],
	["Home", "res://src/home/home_plots.gd"],        # instanced home plots (v12): before Farm + Housing
	["Farm", "res://src/farm/farm_manager.gd"],
	["Housing", "res://src/housing/housing_manager.gd"],
	["Interiors", "res://src/interiors/interiors_manager.gd"],   # walk-in village buildings (v13): before NPCs
	["Weather", "res://src/weather/weather_manager.gd"],
	["Fishing", "res://src/fishing/fishing_manager.gd"],
	["Wildlife", "res://src/wildlife/wildlife_manager.gd"],
	["NPCs", "res://src/npc/npc_manager.gd"],
	["Quests", "res://src/quests/quest_manager.gd"],
	["Events", "res://src/events/event_manager.gd"],
	["Social", "res://src/social/social_manager.gd"],
	["Progression", "res://src/progression/progression_manager.gd"],   # SPEC v24 codex + accomplishments (Progression team)
	["Audio", "res://src/audio/audio_manager.gd"],
	["Players", "res://src/player/player_manager.gd"],
	["HUD", "res://src/ui/hud.gd"],
	["Emotes", "res://src/emotes/emote_manager.gd"],     # SPEC v30 emote wheel, emotes, stickers (Emotes team)
]

var _time_sync_accum := 0.0

## Emitted once every part is in the tree (after Events.world_ready). main.gd waits for it before world_loaded.
signal built
var is_built := false
## Loading screen text per part (P32: the load used to be one frozen frame; now one part per frame behind a moving bar).
const PART_LABELS := {"World": "Growing the valley", "Resources": "Scattering stones and blossoms", "Home": "Fencing your plot",
	"Farm": "Tilling the fields", "Housing": "Raising the cottages", "Interiors": "Lighting the shops",
	"NPCs": "Waking the villagers", "Quests": "Writing the notice board", "Players": "Finding you a spot", "HUD": "Almost there"}

func _ready() -> void:
	_build.call_deferred()

## Builds the parts in order, one per frame, so the loading screen can draw and its bar keeps moving.
## Same order and same dependency rules as before: a part's _ready still sees every part listed above it.
func _build() -> void:
	var ui := _loading_ui()
	var i := 0
	var t_all := Time.get_ticks_msec()
	for p in PARTS:
		i += 1
		_loading_step(ui, i, String(PART_LABELS.get(p[0], "Preparing %s" % String(p[0]).to_lower())))
		await get_tree().process_frame               # let the bar draw before the part's (possibly long) build
		await get_tree().process_frame
		if not is_inside_tree(): return              # left to the menu while loading
		var script = load(p[1]) if ResourceLoader.exists(p[1]) else null
		if script == null or not (script is Script) or not script.can_instantiate():
			# A team's work-in-progress must never take the whole session down.
			push_warning("World part unavailable (missing or failing to parse): %s" % p[1])
			continue
		var t0 := Time.get_ticks_msec()
		var n: Node = script.new()
		n.name = p[0]
		# P32: World builds its heavy stages one per frame (World's opt-in), so the bar keeps moving through the world build
		var staged := "async_build" in n and n.has_signal("built")
		if staged:
			n.set("async_build", true)
			if n.has_signal("build_progress") and ui:
				n.connect("build_progress", func(f: float, stage: String): _loading_sub(ui, i, f, stage))
		add_child(n)
		if staged and not bool(n.get("is_built")):
			await n.built
			if not is_inside_tree(): return
		_part_ms[p[0]] = Time.get_ticks_msec() - t0
	# Parts can warm up heavy things here, still behind the loading screen (P72 panels, P63 interiors): `func prewarm()`
	# is awaited if present (spread it over frames with `await get_tree().process_frame`).
	for c in get_children():
		if c.has_method("prewarm"):
			_loading_step(ui, PARTS.size(), "Unpacking your bag")
			var t1 := Time.get_ticks_msec()
			await c.prewarm()
			_part_ms["prewarm " + String(c.name)] = Time.get_ticks_msec() - t1
			if not is_inside_tree(): return
	# P63: indoor light (VoxelGI) for every walk-in building is baked here, one building per frame, never at a door.
	var rd := get_tree().root.get_node_or_null("RenderDirector")
	var ri = rd.get("interiors") if rd else null
	if ri is Node and (ri as Node).has_method("prebake_next"):
		_loading_step(ui, PARTS.size(), "Lighting the shops")
		var t2 := Time.get_ticks_msec()
		var nb := 0
		while ri.prebake_next() and nb < 32:
			nb += 1
			await get_tree().process_frame
			if not is_inside_tree(): return
		_part_ms["prebake interiors (%d)" % nb] = Time.get_ticks_msec() - t2
	_loading_step(ui, PARTS.size() + 1, "Welcome to Hearthvale")
	await get_tree().process_frame
	if ui: ui.queue_free()
	print("[world_root] built in %d ms: %s" % [Time.get_ticks_msec() - t_all, str(_part_ms)])
	is_built = true
	Events.world_ready.emit()
	Net.notify_world_ready()
	built.emit()

var _part_ms := {}

## A plain full-screen loading card (UI can restyle it: node "WorldLoading", children "Title" Label and "Bar" ProgressBar).
func _loading_ui() -> CanvasLayer:
	if DisplayServer.get_name() == "headless": return null
	var cl := CanvasLayer.new()
	cl.name = "WorldLoading"
	cl.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.16, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position = Vector2(-260, -30)
	box.add_theme_constant_override("separation", 14)
	bg.add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	box.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(520, 14)
	bar.max_value = PARTS.size() + 1
	box.add_child(bar)
	add_child(cl)
	return cl

## Progress inside one part (World's stages): the bar moves between step i-1 and i.
func _loading_sub(ui: CanvasLayer, i: int, f: float, stage: String) -> void:
	if ui == null or not is_instance_valid(ui): return
	var b := ui.find_child("Bar", true, false) as ProgressBar
	if b: b.value = (i - 1) + clampf(f, 0.0, 1.0)
	var t := ui.find_child("Title", true, false) as Label
	if t and stage != "" and stage != "done": t.text = "Growing the valley: %s…" % stage.trim_prefix("_stage_")

func _loading_step(ui: CanvasLayer, i: int, text: String) -> void:
	if ui == null: return
	var t := ui.find_child("Title", true, false) as Label
	var b := ui.find_child("Bar", true, false) as ProgressBar
	if t: t.text = text + "…"
	if b: b.value = i - 1

func _process(delta: float) -> void:
	if not is_built: return
	_time_sync_accum += delta
	if _time_sync_accum > 5.0:
		_time_sync_accum = 0.0
		Net.broadcast_time()
