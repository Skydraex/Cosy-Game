class_name ProgressionManager
extends Node
## Node "Progression" under WorldRoot (SPEC v24). Listens to the other teams' existing signals and turns them
## into accomplishment counters (Accomplishments.report). Nothing here runs per frame: hooks are signal
## counters, the save is batched (counters ride the normal character autosave; a completed accomplishment
## asks for one debounced save), and timestamps are real unix times (SPEC v17).
## Co-op: every machine counts only its own player's actions into its own profile.
##
## Public: report(stat, qty) for any team; on_loot(result, with_xp) is called by ContentLoot.grant;
##         open_codex(), open_accomplishments().

const PANEL_SCRIPT := "res://src/progression/ui/progression_panel.gd"
const SAVE_DELAY := 15.0
const HOOKS := [
	# [node under WorldRoot, signal, handler]
	["Fishing", "fish_landed", "_on_fish_landed"],
	["Resources", "bug_caught", "_on_bug_caught"],
	["Resources", "crafted", "_on_crafted"],
	["Farm", "crop_harvested", "_on_crop_harvested"],
	["Farm", "crop_planted", "_on_crop_planted"],
	["Farm", "building_placed", "_on_building_placed"],
	["Housing", "room_built", "_on_room_built"],
	["Social", "request_fulfilled", "_on_request_fulfilled"],
	["Home", "travel_finished", "_on_travel_finished"],
	["Interiors", "dice_game_finished", "_on_table_game"],
	["Events", "event_attended", "_on_event_attended"],
	["NPCs", "gift_given", "_on_gift_given"],
	["Social", "goal_contributed", "_on_goal_contributed"],
	["Social", "trade_completed", "_on_trade_completed"],
	["Social/Profiles", "profile_changed", "_on_profile_changed"],
	["Quests/Bundles", "bundle_completed", "_on_bundle_completed"],
]
const MIDNIGHT_END_MIN := 4 * 60     # "after midnight" = in-game 00:00-03:59
const GATHER_STATS := {"woodcutting": "trees_cut", "mining": "ore_mined", "foraging": "forage_picked"}
const EPIC := ["epic", "legendary"]
const CONTENT_LOOT := "res://src/content/content_loot.gd"

var _hooked: Dictionary = {}
var _retry := 0.0
var _retries := 0
var _save_in := -1.0
var _panels_registered := false
var _photo_n := -1     # private gallery size last seen (photos_taken counter)

func _ready() -> void:
	add_to_group("progression")
	Codex.ensure_loaded()
	Accomplishments.data()
	Accomplishments.bus().completed.connect(_on_completed)
	_hook_all()
	if not ResourceLoader.exists(CONTENT_LOOT):
		Events.xp_gained.connect(_on_xp_fallback)    # builds without Content Systems: count gathers by their XP grant
	_register_panels.call_deferred()
	if Accomplishments.value("midnight_outings") == 0:
		Events.time_changed.connect(_on_time_changed)
	set_process(true)

func _process(delta: float) -> void:
	if _save_in > 0.0:
		_save_in -= delta
		if _save_in <= 0.0:
			_save_in = -1.0
			GameState.save_character()
	if _retries < 20:
		_retry += delta
		if _retry > 3.0:
			_retry = 0.0
			_retries += 1
			_hook_all()
			if not _panels_registered: _register_panels()
			Codex.deliver_owed()

func _hook_all() -> void:
	var root := get_parent()
	if root == null: return
	for h in HOOKS:
		var key := "%s.%s" % [h[0], h[1]]
		if _hooked.has(key): continue
		var n := root.get_node_or_null(String(h[0]))
		if n and n.has_signal(String(h[1])):
			n.connect(String(h[1]), Callable(self, String(h[2])))
			_hooked[key] = true
			if String(h[2]) == "_on_profile_changed": _photo_n = _photo_count()

func _register_panels() -> void:
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud == null or not hud.has_method("register_panel"): return
	hud.register_panel("codex", PANEL_SCRIPT)
	hud.register_panel("accomplishments", PANEL_SCRIPT)
	_panels_registered = true

# ------------------------------------------------------------------ public
func report(stat: String, qty := 1) -> Array:
	return Accomplishments.report(stat, qty)

func open_codex(category := "") -> void:
	Events.open_panel.emit("codex", {"tab": "codex", "category": category})

func open_accomplishments() -> void:
	Events.open_panel.emit("accomplishments", {"tab": "accomplishments"})

## ContentLoot.grant (every gathering node, normal and rare). with_xp false = a party copy for standing nearby.
func on_loot(result: Dictionary, with_xp: bool) -> void:
	if not with_xp: return
	var stat := String(GATHER_STATS.get(String(result.get("skill", "")), ""))
	if stat != "": report(stat, 1)
	var rare := (result.get("rares", []) as Array).size()
	for it in result.get("items", []):
		if bool(ItemDB.get_item(String(it[0])).get("rare_material", false)): rare += 1
	if rare > 0: report("rare_resources", rare)

# ------------------------------------------------------------------ hooks
func _on_xp_fallback(skill: String, _amount: int, _total: int) -> void:
	var stat := String(GATHER_STATS.get(skill, ""))
	if stat != "": report(stat, 1)

func _on_fish_landed(info: Dictionary) -> void:
	report("fish_caught", 1)
	if bool(info.get("in_pool", false)): report("pool_fish", 1)
	if int(info.get("stars", 0)) >= 4 or String(ItemDB.get_item(String(info.get("id", ""))).get("rarity", "")) in EPIC:
		report("epic_fish", 1)

func _on_bug_caught(bug_id: String) -> void:
	report("bugs_caught", 1)
	if String(ItemDB.get_item(bug_id).get("rarity", "")) in EPIC: report("epic_bugs", 1)

func _on_crafted(recipe_id: String, _item_id: String, _qty: int) -> void:
	var r := Recipes.get_recipe(recipe_id)
	report("dishes_cooked" if String(r.get("station", "")) == "cooking" else "items_crafted", 1)

func _on_crop_harvested(_crop_id: String, qty: int) -> void:
	report("crops_harvested", maxi(1, qty))

func _on_crop_planted(_crop_id: String) -> void:
	report("seeds_planted", 1)

func _on_building_placed(_id: String) -> void:
	report("decor_placed", 1)

func _on_room_built(_bp: String, owner_name: String) -> void:
	if owner_name == "" or owner_name == String(GameState.profile.get("name", "")):
		report("rooms_built", 1)

func _on_request_fulfilled(_info: Dictionary) -> void:
	report("help_requests", 1)

func _on_travel_finished(pid: int) -> void:
	if pid < 0: return
	var home := get_parent().get_node_or_null("Home")
	if home == null or not home.has_method("current_plot_owner"): return
	var owner_name := String(home.current_plot_owner())
	if owner_name != "" and owner_name != String(GameState.profile.get("name", "")):
		report("friend_visits", 1)

func _on_table_game(won: bool) -> void:
	if won: report("table_wins", 1)

func _on_event_attended(id: String) -> void:
	report("events_joined", 1)
	var ev := get_parent().get_node_or_null("Events")
	if id.contains("festival") or (ev and ev.has_method("_festival_day") and bool(ev.call("_festival_day"))):
		report("festivals_joined", 1)

func _on_gift_given(_npc: String, _item: String, _reaction: String) -> void:
	report("gifts_given", 1)

func _on_goal_contributed(_info: Dictionary) -> void:
	report("goals_helped", 1)

func _on_trade_completed(_info: Dictionary) -> void:
	report("trades_done", 1)

func _on_bundle_completed(_id: String) -> void:
	report("bundles_done", 1)

## Photos: the gallery has no "taken" signal, so count growth of the private gallery (a delete lowers the baseline).
func _photo_count() -> int:
	var prof := get_parent().get_node_or_null("Social/Profiles") if get_parent() else null
	if prof == null or not ("store" in prof) or prof.store == null or not prof.store.has_method("photo_count"): return -1
	return int(prof.store.photo_count())

func _on_profile_changed() -> void:
	var n := _photo_count()
	if n < 0: return
	if _photo_n >= 0 and n > _photo_n: report("photos_taken", n - _photo_n)
	_photo_n = n

func _on_time_changed(_day: int, minute: int) -> void:
	if minute >= MIDNIGHT_END_MIN or not GameState.in_game or Net.local_player() == null: return
	report("midnight_outings", 1)
	if Events.time_changed.is_connected(_on_time_changed): Events.time_changed.disconnect(_on_time_changed)

# ------------------------------------------------------------------ completion
func _on_completed(id: String) -> void:
	var a := Accomplishments.get_acc(id)
	var rw := Accomplishments.reward_text(id)
	Events.toast.emit("Accomplishment: %s%s" % [String(a.get("name", id)), "  ·  " + rw if rw != "" else ""], "good")
	_save_in = SAVE_DELAY if _save_in < 0.0 else _save_in    # batched: one save per burst
