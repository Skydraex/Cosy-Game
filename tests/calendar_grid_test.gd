extends Node
## SPEC v16 (P38) + SPEC v17 in the real world:
##  v17  no "Day N" text in the HUD clock or the quest journal (old saves with day numbers too); SeasonCalendar date windows;
##       a NEW player joining an OLD world (in-game day 300) still gets their first event soon after arriving (once).
##  v16  events are not announced (no banner / pill / toast / minimap pin when Starfall starts); the map grid names cells
##       ("AA".."TT"), M opens the world map, chat /where prints your cell.
##   tools/godot.sh --headless res://tests/calendar_grid_test.tscn

const SeasonCalendar = preload("res://src/events/season_calendar.gd")
const MapGrid = preload("res://src/ui/ui_map_grid.gd")

var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[calgrid] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

static func _d(y: int, m: int, dd: int) -> Dictionary:
	return SeasonCalendar.date(y, m, dd)

static func _texts(root: Node) -> Array:
	var out: Array = []
	for n in root.find_children("*", "", true, false):
		if n is Label or n is Button: out.append(String(n.text))
		elif n is RichTextLabel: out.append((n as RichTextLabel).get_parsed_text())
	return out

static func _day_texts(root: Node) -> Array:
	var re := RegEx.create_from_string("\\bDay\\s*\\d+")
	return _texts(root).filter(func(t): return re.search(String(t)) != null)

func _run() -> void:
	# ------------------------------------------------ SeasonCalendar windows (no world needed)
	ok(SeasonCalendar.is_active("winter", _d(2026, 12, 1)) and SeasonCalendar.is_active("winter", _d(2026, 12, 25)), "winter on 1 and 25 Dec")
	ok(SeasonCalendar.is_active("winter", _d(2027, 1, 6)) and not SeasonCalendar.is_active("winter", _d(2027, 1, 7)), "winter wraps the new year: on 6 Jan, off 7 Jan")
	ok(not SeasonCalendar.is_active("winter", _d(2026, 11, 30)), "winter off 30 Nov")
	ok(SeasonCalendar.is_active("halloween", _d(2026, 10, 31)) and not SeasonCalendar.is_active("halloween", _d(2026, 11, 3)), "halloween on 31 Oct, off 3 Nov")
	ok(SeasonCalendar.is_active("spring_blossom", _d(2027, 4, 10)) and not SeasonCalendar.is_active("spring_blossom", _d(2027, 5, 1)), "spring blossom 10 Apr on, 1 May off")
	ok(SeasonCalendar.is_active("summer_festival", _d(2027, 7, 1)) and SeasonCalendar.is_active("harvest_fair", _d(2027, 10, 1)), "summer festival 1 Jul, harvest fair 1 Oct")
	ok(SeasonCalendar.active(_d(2027, 2, 14)).is_empty(), "nothing on 14 Feb")
	ok(SeasonCalendar.active(_d(2026, 10, 25)) == ["halloween"], "25 Oct: only halloween (%s)" % [SeasonCalendar.active(_d(2026, 10, 25))])
	ok(not SeasonCalendar.is_active("nonsense"), "unknown season never active")
	ok(SeasonCalendar.date_label(1798000000.0) != "" and not SeasonCalendar.date_label(1798000000.0).contains("Day"), "date label reads like '%s'" % SeasonCalendar.date_label(1798000000.0))
	# ------------------------------------------------ grid maths
	var half := Layout.WORLD_HALF
	ok(MapGrid.cell_name(Vector3(-half, 0, -half)) == "A1", "north-west corner is A1 (letters across, numbers down - AD r97)")
	var last := MapGrid.letter(MapGrid.CELLS - 1) + str(MapGrid.CELLS)
	ok(MapGrid.cell_name(Vector3(half - 0.1, 0, half - 0.1)) == last, "south-east corner is %s (%d x %d cells)" % [last, MapGrid.CELLS, MapGrid.CELLS])
	ok(MapGrid.CELLS <= 26 and MapGrid.cell_m() <= 35.0, "at most 26 x 26 cells, a short walk across (%.0f m)" % MapGrid.cell_m())
	var cc := MapGrid.cell_center("k11")
	ok(cc != Vector3.INF and MapGrid.cell_name(cc) == "K11", "cell_center('k11') round-trips to K11")
	ok(MapGrid.cell_center("KK") == Vector3.INF and MapGrid.cell_center("K0") == Vector3.INF and MapGrid.cell_center("K27") == Vector3.INF, "two-letter / out-of-range names are rejected")
	var re := RegEx.create_from_string("^[A-Z][0-9]{1,2}$")
	ok(re.search(MapGrid.cell_name(Vector3(37, 0, -112))) != null, "cell names read like K11 (%s)" % MapGrid.cell_name(Vector3(37, 0, -112)))

	# ------------------------------------------------ real world
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "LateJoiner", "appearance": {}}
	main.start_host(false, "CalendarGridTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var me := Net.local_player()
	var hud: Node = get_tree().root.get_node_or_null("Main/WorldRoot/HUD")
	var evm: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Events")
	var q: Node = get_tree().get_first_node_in_group("quests")
	ok(me != null and hud != null and evm != null and q != null, "world booted (player, HUD, Events, Quests)")
	if me == null or hud == null or evm == null or q == null: return _finish()
	await wait(1.5)

	# v17: an old world, a brand-new character: they still get a first event soon
	var st: Dictionary = GameState.world.events
	for u in st.active.keys(): evm.end_event(u)
	await wait(0.5)
	st.plan = []
	st["welcomed"] = {}
	GameState.set_time(300, 10 * 60)
	await wait(1.5)
	var now := GameState.total_minutes()
	var welcome: Array = st.plan.filter(func(e): return bool(e.get("welcome", false)))
	ok(welcome.size() == 1 and int(welcome[0].at) - now <= 25, "new player on in-game day 300 gets a first event within ~20 min (%s)" % [welcome])
	ok(evm.welcomed_names().has("LateJoiner"), "the host remembers they were welcomed")
	GameState.set_time(300, 10 * 60 + 5)
	await wait(0.5)
	ok(st.plan.filter(func(e): return bool(e.get("welcome", false))).size() == 1, "only once per character")

	# v17: no "Day N" in the HUD clock
	GameState.set_time(300, 14 * 60 + 5)
	await wait(0.5)
	var bad := _day_texts(hud)
	ok(bad.is_empty(), "HUD shows no 'Day N' (found %s)" % [bad])
	ok(not GameState.clock_text().contains("Day"), "clock text is just the time: '%s'" % GameState.clock_text())
	# v17: journal with an old-save day number and a new timestamp
	q.state().done["mq1_1"] = 3
	q.state().done["mq1_2"] = int(Time.get_unix_time_from_system())
	q.open_journal()
	await wait(0.6)
	var journal: Node = hud.get("_panels").get("journal") if hud.get("_panels") is Dictionary else null
	if journal == null: journal = hud
	for tb in ["main", "side", "done"]:
		if journal.has_method("_set_tab"):
			journal._set_tab(tb)
			await wait(0.3)
		var jb := _day_texts(journal)
		ok(jb.is_empty(), "journal tab '%s' shows no 'Day N' (found %s)" % [tb, jb])
	if journal.has_method("_subtitle"):
		ok(String(journal._subtitle("mq1_1")) == "Completed", "old-save completion reads 'Completed' (%s)" % journal._subtitle("mq1_1"))
		ok(String(journal._subtitle("mq1_2")).begins_with("Completed · ") and not String(journal._subtitle("mq1_2")).contains("Day"), "new completion shows a real date (%s)" % journal._subtitle("mq1_2"))
	q.close_journal()
	if hud.has_method("close_panel"): hud.close_panel()
	await wait(0.3)

	# v16: an event starts with no announcement
	var toasts: Array = []
	Events.toast.connect(func(m, _k = ""): toasts.append(String(m)))
	var mm = hud.get("minimap")
	var pins_before: int = (mm.get("_waypoints") as Dictionary).size() if mm else 0
	for u in st.active.keys(): evm.end_event(u)
	await wait(0.3)
	toasts.clear()
	var uid := String(evm.force_event("starfall"))
	if uid == "": uid = String(evm.force_event("wisp_chase"))
	await wait(2.0)
	ok(uid != "", "a world event started (%s)" % uid)
	var eh: Node = evm.get_node_or_null("EventHud")
	ok(eh != null and (eh.get("_pills") as Dictionary).is_empty() and not bool(eh.get("_showing")), "no event banner or tracker pill")
	var pins_after: int = (mm.get("_waypoints") as Dictionary).size() if mm else 0
	var event_pins := 0
	if mm:
		for k in (mm.get("_waypoints") as Dictionary): if String(k).begins_with("event_"): event_pins += 1
	ok(event_pins == 0, "no minimap pin for the event (%d -> %d waypoints)" % [pins_before, pins_after])
	ok(toasts.is_empty(), "no toast when it starts (%s)" % [toasts])

	# v16: M opens the map; /where prints the cell
	var mev := InputEventKey.new()
	mev.physical_keycode = KEY_M
	mev.keycode = KEY_M
	mev.pressed = true
	Input.parse_input_event(mev)
	await wait(0.4)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_M
	up.keycode = KEY_M
	up.pressed = false
	Input.parse_input_event(up)
	await wait(0.4)
	ok(String(hud.get("current_panel")) == "map", "M opens the world map (current panel '%s')" % hud.get("current_panel"))
	var mp: Node = (hud.get("_panels") as Dictionary).get("map")
	var cell := MapGrid.cell_name(me.global_position)
	if mp:
		var txt := _texts(mp)
		ok(txt.has(cell), "map shows your cell %s" % cell)
	hud.close_panel()
	var lines: Array = []
	Events.chat_message.connect(func(a, b): lines.append("%s: %s" % [a, b]))
	var chat: Node = hud.get("chat")
	chat.add_line("x", "y")   # warm
	chat._send("/where")
	await wait(0.2)
	var log_txt := _texts(chat)
	ok(log_txt.any(func(s): return String(s).contains("You are at " + cell)), "/where prints 'You are at %s'" % cell)
	_finish()

func _finish() -> void:
	print("[calgrid] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/LateJoiner.json")
	DirAccess.remove_absolute("user://worlds/CalendarGridTest.json")
	get_tree().quit(1 if fails else 0)
