extends Node
## INTEGRATION playtest smoke test (Integration team). One solo session that walks through every system the
## owner will try in the playtest build, asserting each step. Headless:
##   tools/godot.sh --headless res://tests/integration_playtest.tscn [-- --only=farm,gather ...] [--keep]
## Prints "[integ] PASS/FAIL/SKIP <step>: <what>" lines, the engine errors caught per step, and a summary line
## "[integ] RESULT pass=N fail=N skip=N errors=N". Steps never abort the run: a failing step is reported and the
## next one starts. Team scripts are reached by node path + has_method so one broken part never hides the others.

var passes := 0
var fails := 0
var skips := 0
var step_name := ""
var results: Array = []            # [step, status, what]
var logger: IntegLogger
var main: Node
var me: Node3D
var only: PackedStringArray = []
const WORLD_NAME := "IntegPlaytest"
const CHAR_NAME := "Integra"

class IntegLogger extends Logger:
	var mutex := Mutex.new()
	var errors: Array = []         # [step, text]
	var step := "boot"
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array) -> void:
		if error_type == ERROR_TYPE_WARNING: return
		var txt := "%s:%d %s %s" % [file, line, rationale if rationale != "" else code, function]
		mutex.lock()
		errors.append([step, txt])
		mutex.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

# ------------------------------------------------------------------ helpers
func check(cond: bool, what: String) -> bool:
	if cond:
		passes += 1
		print("[integ] PASS %s: %s" % [step_name, what])
	else:
		fails += 1
		print("[integ] FAIL %s: %s" % [step_name, what])
	results.append([step_name, "PASS" if cond else "FAIL", what])
	return cond

func skip(what: String) -> void:
	skips += 1
	print("[integ] SKIP %s: %s" % [step_name, what])
	results.append([step_name, "SKIP", what])

func note(what: String) -> void:
	print("[integ] NOTE %s: %s" % [step_name, what])

func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

## Runs an awaitable callable but gives up after `secs` (a coroutine that never returns can't hang the run).
func run_for(c: Callable, secs: float) -> bool:
	var st := {"done": false}
	var runner := func():
		await c.call()
		st.done = true
	runner.call()
	var t := 0.0
	while not st.done and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
	return st.done

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func put_player(p: Vector3) -> void:
	me = Net.local_player()
	if me == null: return
	var w := part("World")
	var y := p.y
	if w and w.has_method("height_at"): y = maxf(y, w.height_at(p.x, p.z))
	me.global_position = Vector3(p.x, y + 0.3, p.z)
	if "velocity" in me: me.velocity = Vector3.ZERO

func wanted(s: String) -> bool:
	return only.is_empty() or s in only

# ------------------------------------------------------------------ run
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7).split(",")
	logger = IntegLogger.new()
	OS.add_logger(logger)
	_run.call_deferred()

func begin(n: String) -> void:
	step_name = n
	logger.step = n
	print("[integ] ---- ", n)

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	if "--phase=reload" in OS.get_cmdline_user_args():
		await _fresh_reload()
		_finish()
		return
	await _boot()
	if me == null:
		_finish()
		return
	var steps := ["quest_start", "plot", "soil_build", "farming", "gather", "fishing", "bugs", "craft_cook",
		"shop", "storage", "villager", "bundle", "event_weather", "social", "housing", "save_reload"]
	for s in steps:
		if not wanted(s): continue
		begin(s)
		var ok := await run_for(Callable(self, "_step_" + s), 120.0)
		if not ok: check(false, "step finished within 120 s")
	print("[integ] total %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_finish()

func _finish() -> void:
	begin("summary")
	var by_step := {}
	for e in logger.errors:
		by_step[e[0]] = by_step.get(e[0], 0) + 1
	var seen := {}
	for e in logger.errors:
		if seen.has(e[1]): continue
		seen[e[1]] = true
		print("[integ] ERROR in %s: %s" % [e[0], e[1]])
	print("[integ] errors by step: ", by_step)
	print("[integ] RESULT pass=%d fail=%d skip=%d errors=%d" % [passes, fails, skips, logger.errors.size()])
	var f := FileAccess.open("user://integ_results.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"pass": passes, "fail": fails, "skip": skips, "results": results,
		"errors": logger.errors}, "\t"))
	get_tree().quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ boot: create a character like the menu does
func _boot() -> void:
	begin("boot")
	# fresh saves for a deterministic run
	for p in ["user://worlds/%s.json" % WORLD_NAME, "user://characters/%s.json" % CHAR_NAME]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await frames()
	# == UiMainMenu._on_created
	GameState.profile = {"name": CHAR_NAME, "appearance": {}}
	var cm = load("res://src/player/character_model.gd")
	if cm and cm.has_method("random_appearance"): GameState.profile.appearance = cm.random_appearance()
	GameState.last_position = Vector3.ZERO
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	GameState.save_character()
	check(CHAR_NAME in GameState.list_characters(), "character saved")
	check(Inventory.count("axe") >= 1 and Inventory.count("seed_carrot") >= 10, "starting kit given")
	main.start_host(false, WORLD_NAME, false)
	var t := 0.0
	while Net.local_player() == null and t < 90.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	check(me != null, "local player spawned (%.1f s)" % t)
	for n in ["World", "Resources", "Farm", "Housing", "Weather", "Fishing", "Wildlife", "NPCs", "Quests", "Events",
			"Social", "Audio", "Players", "HUD"]:
		check(part(n) != null, "WorldRoot/%s present" % n)
	await wait(3.0)

# ------------------------------------------------------------------ quests chapter 1 (mq1_1, accept mq1_2)
func _step_quest_start() -> void:
	var q := part("Quests")
	if q == null: return skip("no Quests node")
	check(q.is_active("mq1_1"), "chapter 1 first quest auto-started (active: %s)" % [q.active_ids()])
	var m = q.marker_position("hearth_shrine")
	check(m is Vector3, "hearth_shrine marker resolves")
	if m is Vector3:
		put_player(m + Vector3(1.0, 0, 1.0))
		await wait(1.5)
	check(q.objective_done("mq1_1", 0), "visit hearth_shrine ticks")
	var r: Dictionary = q.npc_interact("orrin")
	note("orrin -> %s" % r.get("action", ""))
	check(q.is_done("mq1_1"), "talking to Orrin completes mq1_1")
	r = q.npc_interact("orrin")
	check(q.is_active("mq1_2"), "Orrin offers + accepts mq1_2 (%s)" % r.get("action", ""))
	m = q.marker_position("home_gate")
	check(m is Vector3 and not Layout.in_home_space(m.x, m.z), "mq1_2 points at the Home Gate in the valley (%s)" % [m])

# ------------------------------------------------------------------ claim a plot, starter house
func _step_plot() -> void:
	var farm := part("Farm")
	if farm == null: return skip("no Farm")
	var pid := -1
	# SPEC v12: no claiming. The Home Gate takes you to your own instanced plot (created on the first trip).
	var home := part("Home")
	if home == null: return skip("no Home part")
	home.go_home()
	var t := 0.0
	while (int(home.current_pid()) < 0 or home.is_travelling()) and t < 15.0:
		await wait(0.25)
		t += 0.25
	pid = int(farm.my_plot_id())
	check(pid >= 0 and int(home.current_pid()) == pid, "went through the Home Gate to my own plot %d" % pid)
	if pid < 0: return
	var q := part("Quests")
	if q: check(q.objective_done("mq1_2", 0), "quest objective 'go through the Home Gate' ticks")
	put_player(Layout.plot_center(pid) + Vector3(0, 0, 10))
	await wait(2.5)
	check(me.global_position.distance_to(Layout.plot_center(pid) + Vector3(0, 0, 10)) < 3.0 and int(home.current_pid()) == pid,
		"player stays on the plot (no safety teleport back to the valley): %s" % me.global_position)
	var h := part("Housing")
	if h:
		var hd: Dictionary = h.house_data(pid)
		check(hd.get("rooms", {}).size() >= 1, "starter house created (%d rooms)" % hd.get("rooms", {}).size())
		check(h.view(pid) != null, "starter house view built")
		check(h.get_house_door(pid) != Vector3.ZERO, "house has a front door")

func _place(farm: Node, id: String, pos: Vector3) -> bool:
	var bm = farm.build_mode
	var n0: int = farm.plot_data(farm.my_plot_id()).buildings.size()
	if not farm.enter_build_mode(id):
		note("enter_build_mode(%s) refused" % id)
		return false
	bm.cursor_override = pos
	bm._update(1.0)
	if not bm.valid: note("place %s invalid: %s" % [id, bm.reason])
	await bm.try_place()
	await wait(0.4)
	farm.exit_build_mode()
	return farm.plot_data(farm.my_plot_id()).buildings.size() > n0

# ------------------------------------------------------------------ buy + place soil (grid / Z)
func _step_soil_build() -> void:
	var farm := part("Farm")
	if farm == null or farm.my_plot_id() < 0: return skip("no plot")
	var pid: int = farm.my_plot_id()
	var c0 := Inventory.coins
	check(Shop.buy("garden_plot", 4), "bought 4 garden plots")
	check(Inventory.coins < c0, "coins spent (%d -> %d)" % [c0, Inventory.coins])
	Inventory.add_coins(400)
	check(Shop.buy("garden_bed", 1), "bought a garden bed")
	put_player(Layout.tile_center(pid, 4, 12) + Vector3(0, 0, 3))
	await frames()
	check(await _place(farm, "garden_plot", Layout.tile_center(pid, 2, 12)), "placed garden_plot #1 (build mode)")
	# Z toggles free placement
	var was: bool = BuildMode.free_mode
	farm.enter_build_mode("garden_plot")
	farm.build_mode.toggle_free()
	check(BuildMode.free_mode != was, "Z toggles grid/free placement")
	farm.build_mode.toggle_free()
	farm.exit_build_mode()
	check(await _place(farm, "garden_plot", Layout.tile_center(pid, 4, 12)), "placed garden_plot #2")
	check(await _place(farm, "garden_plot", Layout.tile_center(pid, 6, 12)), "placed garden_plot #3")
	check(await _place(farm, "garden_plot", Layout.tile_center(pid, 2, 14)), "placed garden_plot #4")
	check(await _place(farm, "garden_bed", Layout.tile_center(pid, 9, 12)), "placed garden_bed (3x3)")
	check(farm.plot_data(pid).tiles.size() >= 13, "soil tiles exist (%d)" % farm.plot_data(pid).tiles.size())
	var q := part("Quests")
	if q:
		await wait(1.0)
		check(q.is_done("mq1_2"), "mq1_2 (Home Gate + 4 soil plots) completes")
		var r: Dictionary = q.npc_interact("maple")
		check(q.is_active("mq1_3") or q.is_done("mq1_3"), "Maple gives mq1_3 (%s)" % r.get("action", ""))

# ------------------------------------------------------------------ till, plant, water, grow, harvest
func _step_farming() -> void:
	var farm := part("Farm")
	if farm == null or farm.my_plot_id() < 0: return skip("no plot")
	var pid: int = farm.my_plot_id()
	var tiles: Array = farm.plot_data(pid).tiles.keys()
	tiles.sort()
	# one tile through the real tool flow (player swing + aim)
	var k0: PackedStringArray = String(tiles[0]).split(",")
	var c0 := Layout.tile_center(pid, int(k0[0]), int(k0[1]))
	put_player(c0 + Vector3(0, 0, 1.6))
	if me.has_method("face_towards"): me.face_towards(c0)
	# the turn is smoothed in physics: wait until the player really faces the tile
	var want := Vector2i(int(k0[0]), int(k0[1]))
	var tt: Dictionary = {}
	for f in 120:
		await get_tree().physics_frame
		tt = farm.target_tile(me)
		if f >= 10 and tt.get("tile") == want: break
	note("aimed tile %s" % [tt])
	if Inventory.has("hoe"):
		await run_for(func(): await farm.use_tool_with(me, "hoe", false), 8.0)
		await wait(0.5)
	check(bool(farm.get_tile(pid, int(k0[0]), int(k0[1])).get("tilled", false)), "hoe swing tills the aimed tile (real tool flow)")
	var planted := 0
	for k in tiles:
		var xz: PackedStringArray = String(k).split(",")
		var tx := int(xz[0]); var tz := int(xz[1])
		_near_tile(pid, tx, tz)   # Authority (SPEC v27) range-checks farm actions: stand next to each tile
		if not bool(farm.get_tile(pid, tx, tz).get("tilled", false)): farm.till(pid, tx, tz)
		await frames()
		if planted < 8:
			farm.plant(pid, tx, tz, "carrot")
			planted += 1
		await frames()
	await wait(0.3)
	var n := 0
	for k in tiles:
		var xz: PackedStringArray = String(k).split(",")
		if farm.get_tile(pid, int(xz[0]), int(xz[1])).get("crop", "") == "carrot": n += 1
	check(n >= 6, "planted %d carrots" % n)
	var q := part("Quests")
	if q:
		await wait(0.5)
		if not q.is_done("mq1_3"): q.npc_interact("maple")          # objective 1: say hello to Maple
		check(q.is_done("mq1_3"), "mq1_3 (talk to Maple, plant 4 carrots) completes")
		var r: Dictionary = q.npc_interact("maple")
		check(q.is_active("mq1_4"), "Maple gives mq1_4 (%s)" % r.get("action", ""))
	for day in 2:
		for k in tiles:
			var xz: PackedStringArray = String(k).split(",")
			_near_tile(pid, int(xz[0]), int(xz[1]))
			farm.water(pid, int(xz[0]), int(xz[1]))
		await frames(3)
		check(bool(farm.get_tile(pid, int(k0[0]), int(k0[1])).get("watered", false)), "watered (day %d)" % (day + 1))
		GameState.set_time(GameState.day() + 1, 360)   # advance a day (morning growth)
		await wait(0.5)
	var ripe := 0
	for k in tiles:
		var xz: PackedStringArray = String(k).split(",")
		var t: Dictionary = farm.get_tile(pid, int(xz[0]), int(xz[1]))
		if t.get("crop", "") == "carrot" and CropData.is_ripe("carrot", int(float(t.get("days", 0)))): ripe += 1
	check(ripe >= 6, "carrots grew ripe after 2 watered days (%d)" % ripe)
	var before := Inventory.count("carrot")
	for k in tiles:
		var xz: PackedStringArray = String(k).split(",")
		_near_tile(pid, int(xz[0]), int(xz[1]))
		farm.harvest(pid, int(xz[0]), int(xz[1]))
		await frames()
	await wait(0.5)
	check(Inventory.count("carrot") > before, "harvested %d carrots" % (Inventory.count("carrot") - before))
	check(Skills.xp.get("farming", 0) > 0, "farming XP gained")
	if q and q.is_active("mq1_4"):
		if Inventory.count("carrot") < 3: Inventory.add("carrot", 3)
		var r2: Dictionary = q.npc_interact("maple")
		check(q.is_done("mq1_4"), "deliver 3 carrots to Maple completes mq1_4 (%s)" % r2.get("action", ""))

## Puts the player 1.5 m south of a tile (host Authority range checks farm actions, SPEC v27).
func _near_tile(pid: int, tx: int, tz: int) -> void:
	put_player(Layout.tile_center(pid, tx, tz) + Vector3(0, 0, 1.5))

# ------------------------------------------------------------------ chop / mine (tiers, shared harvest window)
func _nearest_node(prefix: String, near: Vector3) -> Node:
	var res := part("Resources")
	var best = null
	var bd := INF
	for id in res.nodes:
		if not String(id).begins_with(prefix): continue
		var n = res.nodes[id]
		if n.state != 0: continue
		var d: float = n.global_position.distance_to(near)
		if d < bd:
			bd = d
			best = n
	return best

func _gather(prefix: String, item: String, label: String) -> void:
	var n := _nearest_node(prefix, Vector3.ZERO)
	if n == null: return skip("no %s node spawned" % prefix)
	var stand: Vector3 = n.global_position + (Vector3.ZERO - n.global_position).normalized() * (n.interact_radius() - 0.6)
	stand.y = n.global_position.y
	put_player(stand)
	await frames(3)
	check(n.get_interact_text(me) != "", "%s prompt: '%s'" % [label, n.get_interact_text(me)])
	var before := Inventory.count(item)
	var done := await run_for(func(): await n.interact(me), 45.0)
	await wait(0.6)
	check(done, "%s swing loop finished" % label)
	check(n.state != 0, "%s depleted (state %d)" % [label, n.state])
	check(Inventory.count(item) > before, "%s gave %s x%d" % [label, item, Inventory.count(item) - before])
	var gr: Dictionary = GameState.world.get("node_grace", {})
	check(gr.has(n.node_id) or GameState.world.nodes.has(n.node_id), "%s entered shared harvest window / respawn table" % label)

func _step_gather() -> void:
	var res := part("Resources")
	if res == null: return skip("no Resources")
	await _gather("tree_birch", "log", "chop birch")
	await _gather("rock_stone", "stone", "mine stone")
	await _gather("rock_copper", "copper_ore", "mine copper")
	var oak := _nearest_node("tree_oak", Vector3.ZERO)
	if oak:
		check(oak.blocked_requirement() != "", "oak needs a higher-tier axe: '%s'" % oak.blocked_requirement())
		check("needs" in oak.get_interact_text(me), "oak prompt shows the requirement")
	var iron := _nearest_node("rock_iron", Vector3.ZERO)
	if iron: check(iron.blocked_requirement() != "", "iron needs a copper pickaxe: '%s'" % iron.blocked_requirement())
	for f in [["mushroom", "mushroom"], ["herb", "sweet_herb"]]:
		await _gather(f[0], f[1], "forage " + f[0])

# ------------------------------------------------------------------ fishing
func _step_fishing() -> void:
	var fm := part("Fishing")
	var w := part("World")
	if fm == null or w == null: return skip("no Fishing/World")
	var spots: Array = w.get_spawn_points("fish_spot") if w.has_method("get_spawn_points") else []
	check(spots.size() > 0, "world has fish spots (%d)" % spots.size())
	# open water only offers a cast while the rod is the selected hotbar item (as in play): select it
	for i in Inventory.slots.size():
		var sl = Inventory.slots[i]
		if sl is Dictionary and ItemDB.get_item(String(sl.get("id", ""))).get("tool", "") == "rod":
			if i >= Inventory.HOTBAR:
				Inventory.slots[i] = Inventory.slots[0]
				Inventory.slots[0] = sl
				i = 0
			Inventory.select(i)
			break
	check(fm.holding_rod(), "fishing rod selected on the hotbar")
	var cast := {}
	for sp in spots.slice(0, 12):
		# walk from the spot toward the village until we're on land, then face the water
		var dir: Vector3 = (Vector3.ZERO - sp); dir.y = 0; dir = dir.normalized()
		var p: Vector3 = sp
		for i in 40:
			p += dir * 0.75
			if not w.is_water(p.x, p.z): break
		p += dir * 0.6
		put_player(p)
		await frames(2)
		me.face_towards(sp)
		# the turn is smoothed in physics frames (same timing trap as the hoe step)
		for f in 45:
			await get_tree().physics_frame
			cast = fm.find_cast(me)
			if f >= 6 and not cast.is_empty(): break
		if not cast.is_empty(): break
	check(not cast.is_empty(), "find_cast finds water in front of the player (%s)" % [cast.keys()])
	if not cast.is_empty() and fm.has_any_rod():
		var s = fm.start_fishing(me, cast)
		await wait(4.0)
		check(s != null and String(s.state) in ["cast", "wait", "bite", "reel"], "cast -> %s" % (s.state if s else "null"))
		if s and is_instance_valid(s): s.abort()
		await wait(1.0)
	var before := Inventory.count("minnow") + Inventory.count("carp") + Inventory.count("perch")
	var fish: Dictionary = fm.roll_fish(String(cast.get("water", "lake")), 1, 1, 0)
	check(fish.has("id"), "roll_fish -> %s" % fish.get("id", "?"))
	for i in 3:
		fm.complete_catch(String(fish.get("id", "minnow")), "worm" if Inventory.has("worm") else "", "", "lake")
	check(Inventory.count("minnow") + Inventory.count("carp") + Inventory.count("perch") > before or Inventory.count(String(fish.get("id", ""))) > 0, "catch granted to the bag")
	check(Skills.xp.get("fishing", 0) > 0, "fishing XP")

# ------------------------------------------------------------------ bugs
func _step_bugs() -> void:
	var res := part("Resources")
	if res == null or res.bugs == null: return skip("no bug spawner")
	var caught := []
	res.bug_caught.connect(func(id): caught.append(id))
	var start := me.global_position
	for attempt in 12:
		var bugs: Array = res.bugs.active_bugs()
		if bugs.is_empty():
			# bugs spawn near the player: go to the meadow
			note("attempt %d: no bugs near %s" % [attempt, me.global_position])
			put_player(Layout.MEADOW.center + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
			await wait(2.0)
			continue
		var target = null
		for b in bugs:
			if int(b.SPECIES[b.species].get("tier", 1)) <= 1:
				target = b
				break
		if target == null:
			note("attempt %d: %d bugs, none tier 1 (%s)" % [attempt, bugs.size(), bugs.map(func(b): return b.species)])
			# only higher-tier bugs here (dragonflies by the water after the fishing step): go to the meadow
			put_player(Layout.MEADOW.center + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
			await wait(2.0)
			continue
		put_player(target.global_position - Vector3(0, target.global_position.y, 0) + Vector3(0.6, 0, 0))
		res.bugs.player_speed = 0.0
		var fin := await run_for(func(): await res.bugs.swing(me, target), 4.0)
		await wait(0.5)
		if caught.is_empty():
			note("attempt %d: %s swing_finished=%s night=%s bug_valid=%s dist=%.1f" % [attempt, target.species if is_instance_valid(target) else "?", fin,
				GameplayAssets.is_night(), is_instance_valid(target), me.global_position.distance_to(target.global_position) if is_instance_valid(target) else -1.0])
		if not caught.is_empty(): break
	check(not caught.is_empty(), "caught a bug with the net (%s)" % [caught])
	if not caught.is_empty(): check(Inventory.count(caught[0]) > 0, "bug in bag")

# ------------------------------------------------------------------ craft + cook
func _step_craft_cook() -> void:
	var hud := part("HUD")
	put_player(Layout.WORKBENCH + Vector3(0, 0, 2))
	await frames()
	if Inventory.count("log") < 2: Inventory.add("log", 2)
	var p0 := Inventory.count("plank")
	check(Crafting.craft("plank"), "craft plank at the workbench")
	await wait(2.5)
	check(Inventory.count("plank") > p0, "plank in bag")
	Events.open_panel.emit("crafting", {"station": "workbench"})
	await wait(0.4)
	if hud: check(hud.is_panel_open(), "crafting panel opens")
	if hud: hud.close_panel()
	await frames()
	if Inventory.count("mushroom") < 3:
		note("topping up mushrooms (%d foraged)" % Inventory.count("mushroom"))
		Inventory.add("mushroom", 3 - Inventory.count("mushroom"))
	if Inventory.count("sweet_herb") < 1: Inventory.add("sweet_herb", 1)
	check(Crafting.craft("mushroom_soup"), "cook mushroom soup")
	await wait(2.5)
	check(Inventory.count("mushroom_soup") > 0, "soup in bag")
	var res := part("Resources")
	if res and Inventory.count("mushroom_soup") > 1:
		await run_for(func(): await res.eat("mushroom_soup", me), 5.0)

# ------------------------------------------------------------------ buy + sell
func _step_shop() -> void:
	var c0 := Inventory.coins
	check(Shop.buy("seed_potato", 2), "buy potato seeds")
	check(Inventory.coins < c0, "coins went down")
	var c1 := Inventory.coins
	var sell := ""
	for id in ["stone", "log", "copper_ore", "carrot"]:
		if Inventory.count(id) > 0 and Shop.sell_price(id) > 0:
			sell = id
			break
	check(sell != "" and Shop.sell_item(sell, 1), "sell 1 %s" % sell)
	check(Inventory.coins > c1, "coins went up (%d -> %d)" % [c1, Inventory.coins])
	Events.open_panel.emit("shop", {})
	await wait(0.4)
	var hud := part("HUD")
	if hud:
		check(hud.is_panel_open(), "shop panel opens")
		hud.close_panel()

# ------------------------------------------------------------------ storage (chest = access point)
func _step_storage() -> void:
	var farm := part("Farm")
	if farm == null or farm.my_plot_id() < 0: return skip("no plot")
	var pid: int = farm.my_plot_id()
	if not Inventory.has("chest"):
		Inventory.add("plank", 8); Inventory.add("log", 2)
		if not Crafting.craft("chest"):
			note("couldn't craft chest (%s), adding one" % Crafting.lock_reason("chest"))
			Inventory.add("chest", 1)
		await wait(2.5)
	put_player(Layout.tile_center(pid, 12, 6) + Vector3(0, 0, 3))
	check(await _place(farm, "chest", Layout.tile_center(pid, 12, 6)), "placed a chest")
	check(farm.storage_capacity() > 0, "storage capacity %d" % farm.storage_capacity())
	var slot := -1
	for i in Inventory.slots.size():
		var s = Inventory.slots[i]
		if s is Dictionary and s.get("id", "") == "stone":
			slot = i
	if slot < 0:
		Inventory.add("stone", 5)
		for i in Inventory.slots.size():
			var s = Inventory.slots[i]
			if s is Dictionary and s.get("id", "") == "stone": slot = i
	var n0 := Inventory.count("stone")
	check(farm.storage_put(slot), "put stone into storage")
	await wait(0.5)
	var has := false
	for e in farm.get_storage():
		if e is Dictionary and e.get("id", "") == "stone": has = true
	check(has and Inventory.count("stone") < n0, "stone is in the personal storage pool")
	check(farm.storage_take("stone", 1), "take 1 stone back")
	await wait(0.5)
	var uid := ""
	for u in farm.plot_data(pid).buildings:
		if String(farm.plot_data(pid).buildings[u].id).begins_with("chest"): uid = u
	Events.open_panel.emit("chest", {"chest_uid": uid, "plot_id": pid})
	await wait(0.4)
	var hud := part("HUD")
	if hud:
		check(hud.is_panel_open(), "chest panel opens")
		hud.close_panel()

# ------------------------------------------------------------------ talk to a villager
func _step_villager() -> void:
	var npcs := part("NPCs")
	if npcs == null: return skip("no NPCs")
	var ids: Array = npcs.npc_ids()
	check(ids.size() >= 6, "villagers spawned (%d)" % ids.size())
	var id: String = "orrin" if "orrin" in ids else String(ids[0])
	var v: Node3D = npcs.get_npc(id)
	put_player(v.global_position + Vector3(1.5, 0, 0))
	await frames(3)
	check(v.get_interact_text(me) != "", "prompt '%s'" % v.get_interact_text(me))
	var f0: int = npcs.friendship(id)
	npcs.open_talk(id, me)
	await wait(1.5)
	check(npcs.is_dialogue_open(), "dialogue box open")
	for i in 8:
		if not npcs.is_dialogue_open(): break
		npcs._box_result.emit(-1)
		await wait(0.3)
	if npcs.is_dialogue_open(): npcs._box_result.emit(-2)
	await wait(0.8)
	check(not npcs.is_dialogue_open(), "dialogue closes")
	check(npcs.friendship(id) >= f0, "friendship %d -> %d" % [f0, npcs.friendship(id)])

# ------------------------------------------------------------------ bundles (per character)
func _step_bundle() -> void:
	var b = get_tree().get_first_node_in_group("bundles")
	if b == null: return skip("no Bundles node")
	check(b.is_group_unlocked("g1"), "bundle group 1 unlocked after mq1_1")
	check(QuestBundles.needed("carrot"), "carrot shows the bundle badge")
	if Inventory.count("carrot") < 5: Inventory.add("carrot", 5 - Inventory.count("carrot"))
	var n: int = b.donate("b1_furrows", 0, "carrot")
	check(n > 0, "donated %d carrots" % n)
	check(b.is_slot_filled("b1_furrows", 0), "carrot slot filled")
	check(not QuestBundles.needed("carrot"), "carrot badge gone once its slot is filled")
	Events.open_panel.emit("ledger", {})
	await wait(0.5)
	var hud := part("HUD")
	if hud and hud.is_panel_open(): hud.close_panel()

# ------------------------------------------------------------------ world event + weather
func _step_event_weather() -> void:
	var ev := part("Events")
	if ev:
		var uid: String = ev.force_event("merchant")
		await wait(1.5)
		check(uid != "" and ev.is_active("merchant"), "forced Wandering Wagon event (%s)" % uid)
		ev.end_event(uid)
		await wait(1.0)
		var uid2: String = ev.force_event("mushroom_ring")
		await wait(1.0)
		check(uid2 != "", "second event (fairy ring) starts")
		if uid2 != "": ev.end_event(uid2)
	else:
		skip("no Events")
	var wx := part("Weather")
	if wx:
		wx.force_weather("rain", 60, true)
		await wait(1.5)
		check(wx.current() == "rain", "weather forced to rain (now %s)" % wx.current())
		var farm := part("Farm")
		if farm and farm.my_plot_id() >= 0:
			var any_watered := false
			var tiles: Dictionary = farm.plot_data(farm.my_plot_id()).tiles
			for k in tiles:
				if bool(tiles[k].get("watered", false)): any_watered = true
			note("rain watered soil: %s" % any_watered)
		wx.force_weather("clear", 60, true)
		await wait(1.0)
		check(wx.current() == "clear", "weather back to clear")
	else:
		skip("no Weather")

# ------------------------------------------------------------------ Help Board + Trading Post
func _step_social() -> void:
	var so := part("Social")
	if so == null: return skip("no Social node")
	var methods := []
	for m in so.get_method_list(): methods.append(m.name)
	if not ("post_request" in methods or "open_board" in methods):
		return skip("Social manager not integrated yet (stub) — Help Board / Trading Post untestable")
	if "post_request" in methods:
		if Inventory.count("log") < 1: Inventory.add("log", 1)
		var r = so.post_request("log", 5, 0)
		await wait(1.0)
		check(r != false, "posted a Help Board request")
	Events.open_panel.emit("help_board", {})
	await wait(0.5)
	var hud := part("HUD")
	if hud and hud.is_panel_open():
		check(true, "help board panel opens")
		hud.close_panel()
	if "booth_join" in methods or "join_booth" in methods:
		check(true, "trading booth API present")

# ------------------------------------------------------------------ housing: attach a room
func _step_housing() -> void:
	var h := part("Housing")
	var farm := part("Farm")
	if h == null or farm == null or farm.my_plot_id() < 0: return skip("no Housing / plot")
	var pid: int = farm.my_plot_id()
	var rooms0: int = h.house_data(pid).rooms.size()
	Inventory.add_coins(2000)
	var bought := Shop.buy("blueprint_room_3x3", 1)
	check(bought, "bought a 3x3 room blueprint")
	if not bought: Inventory.add("blueprint_room_3x3", 1)
	for k in {"plank": 120, "stone": 120, "log": 60, "oak_log": 40, "copper_bar": 10, "iron_bar": 10}:
		Inventory.add(k, {"plank": 120, "stone": 120, "log": 60, "oak_log": 40, "copper_bar": 10, "iron_bar": 10}[k])
	var o: Vector3 = HouseView.origin_of(pid)
	put_player(o + Vector3(8, 0, 8))
	check(h.enter_attach_mode("blueprint_room_3x3"), "enter attach mode")
	var built := false
	for off in [Vector3(-3.0, 0, 2.2), Vector3(7.5, 0, 2.2), Vector3(2.25, 0, -3.0), Vector3(-2.5, 0, 6)]:
		h.attach.cursor_override = o + off
		h.attach._update(1.0)
		if h.attach.cand.get("valid", false):
			await run_for(func(): await h.attach.try_build(), 8.0)
			await wait(1.5)
			built = h.house_data(pid).rooms.size() > rooms0
			if built: break
		else:
			note("candidate at %s: %s" % [off, h.attach.cand.get("reason", "?")])
	h.exit_attach_mode()
	check(built, "attached a room (%d -> %d rooms)" % [rooms0, h.house_data(pid).rooms.size()])
	# go inside: cut-away
	var bounds: Array = h.get_house_bounds(pid)
	if bounds.size() > 0:
		put_player(bounds[0].get_center())
		await wait(1.0)
		check(h.is_inside(me.global_position), "player is inside the house")

# ------------------------------------------------------------------ save, quit, reload
func _step_save_reload() -> void:
	var farm := part("Farm")
	var pid: int = farm.my_plot_id() if farm else -1
	var h := part("Housing")
	var rooms: int = h.house_data(pid).rooms.size() if h and pid >= 0 else 0
	var tiles: int = farm.plot_data(pid).tiles.size() if farm and pid >= 0 else 0
	var q := part("Quests")
	var done_q: int = q.state().done.size() if q else 0
	var coins := Inventory.coins
	var carrots := Inventory.count("carrot")
	var day := GameState.day()
	var bag := {}
	for sl in Inventory.slots:
		if sl is Dictionary and sl.get("id", "") != "": bag[sl.id] = int(bag.get(sl.id, 0)) + int(sl.qty)
	var fe := FileAccess.open("user://integ_expect.json", FileAccess.WRITE)
	if fe: fe.store_string(JSON.stringify({"coins": coins, "bag": bag, "pid": pid, "tiles": tiles, "rooms": rooms, "done_q": done_q, "day": day}))
	main.leave_to_menu()
	await wait(3.0)
	check(get_tree().root.get_node_or_null("Main/WorldRoot") == null, "left to menu (world freed)")
	check(FileAccess.file_exists("user://worlds/%s.json" % WORLD_NAME), "world saved")
	# reload like the menu: pick the character, then the world
	Inventory.clear()
	check(GameState.load_character(CHAR_NAME), "character loads")
	check(Inventory.coins == coins and Inventory.count("carrot") == carrots, "bag + coins restored (%d coins)" % Inventory.coins)
	main.start_host(false, WORLD_NAME, true)
	var t := 0.0
	while Net.local_player() == null and t < 90.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	check(me != null, "world reloaded, player spawned")
	await wait(3.0)
	farm = part("Farm")
	h = part("Housing")
	q = part("Quests")
	if farm: check(farm.my_plot_id() == pid, "plot ownership persisted")
	if farm and pid >= 0: check(farm.plot_data(pid).tiles.size() == tiles, "soil persisted (%d tiles)" % tiles)
	if h and pid >= 0: check(h.house_data(pid).rooms.size() == rooms, "house rooms persisted (%d)" % rooms)
	if q: check(q.state().done.size() == done_q, "quest progress persisted (%d done)" % done_q)
	check(GameState.day() == day, "day persisted (%d)" % day)

# ------------------------------------------------------------------ second process: relaunch, load like the menu does
## tools/godot.sh --headless res://tests/integration_playtest.tscn -- --phase=reload   (run after a full pass)
func _fresh_reload() -> void:
	begin("fresh_reload")
	var exp = JSON.parse_string(FileAccess.get_file_as_string("user://integ_expect.json")) if FileAccess.file_exists("user://integ_expect.json") else null
	if not (exp is Dictionary): return skip("no user://integ_expect.json (run the full test first)")
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await frames()
	# the menu loads the character BEFORE any world part exists
	check(GameState.load_character(CHAR_NAME), "character loads in a fresh process")
	check(Inventory.coins == int(exp.coins), "coins %d (expected %d)" % [Inventory.coins, int(exp.coins)])
	var lost := []
	for id in exp.bag:
		if Inventory.count(id) != int(exp.bag[id]): lost.append("%s %d/%d" % [id, Inventory.count(id), int(exp.bag[id])])
	check(lost.is_empty(), "every bag item survives a relaunch %s" % [lost])
	main.start_host(false, WORLD_NAME, true)
	var t := 0.0
	while Net.local_player() == null and t < 90.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	check(me != null, "world loads, player spawned")
	await wait(3.0)
	var farm := part("Farm")
	var h := part("Housing")
	var q := part("Quests")
	var pid := int(exp.pid)
	if farm: check(farm.my_plot_id() == pid, "plot ownership persisted")
	if farm and pid >= 0: check(farm.plot_data(pid).tiles.size() == int(exp.tiles), "soil persisted")
	if h and pid >= 0: check(h.house_data(pid).rooms.size() == int(exp.rooms), "house rooms persisted")
	if q: check(q.state().done.size() == int(exp.done_q), "quest progress persisted")
	check(GameState.day() == int(exp.day), "day persisted")
