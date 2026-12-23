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

func _ready() -> void:
	for p in PARTS:
		var script = load(p[1]) if ResourceLoader.exists(p[1]) else null
		if script == null or not (script is Script) or not script.can_instantiate():
			# A team's work-in-progress must never take the whole session down.
			push_warning("World part unavailable (missing or failing to parse): %s" % p[1])
			continue
		var n: Node = script.new()
		n.name = p[0]
		add_child(n)
	Events.world_ready.emit()
	Net.notify_world_ready()

func _process(delta: float) -> void:
	_time_sync_accum += delta
	if _time_sync_accum > 5.0:
		_time_sync_accum = 0.0
		Net.broadcast_time()
