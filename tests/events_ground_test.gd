extends Node
## Events: every spot, pickup and path of every event must be on walkable DRY ground (playtest P24: Wisp Chase led
## the owner into the lake).   tools/godot.sh --headless res://tests/events_ground_test.tscn
## Rolls each event's pick() many times with different seeds in the real world and checks: start position, every data
## point (wisp path, veins, flowers, shards, hide spot, mushroom ring) and, for Wisp Chase, every leg between hops.

const EvFx = preload("res://src/events/event_fx.gd")
const EvDefs = preload("res://src/events/event_defs.gd")
const ROLLS := 40
const WATER_EVENTS := ["golden_shoal"]
const FIXED := ["giant_crop", "lantern_night", "merchant"]

var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[events-ground] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _dry(x: float, z: float) -> bool:
	var w: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	return not w.is_water(x, z) and float(w.height_at(x, z)) >= Layout.WATER_Y + 0.25

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "EventWalker", "appearance": {}}
	Inventory.clear()
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "EventsGroundTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var ev: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Events")
	var w: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(ev != null and w != null and w.has_method("is_water"), "world booted with Events + World.is_water")
	if ev == null or w == null: return _finish()
	# the helper itself: a point in the middle of the lake is never accepted
	var lake: Vector3 = Layout.LAKE.center
	ok(w.is_water(lake.x, lake.z), "lake centre is water (sanity)")
	var sp: Vector3 = EvFx.safe_point(lake)
	ok(_dry(sp.x, sp.z) and EvFx.is_walkable(sp.x, sp.z), "safe_point(lake centre) lands on walkable shore %.0f m away" % Vector2(sp.x - lake.x, sp.z - lake.z).length())
	var rng0 := RandomNumberGenerator.new()
	rng0.seed = 7
	var fl: Vector3 = EvFx.find_land(rng0, lake, 6.0, false, 12)
	ok(_dry(fl.x, fl.z), "find_land centred in the lake never returns water")
	var ids: Array = ev.all_event_ids()
	ok(ids.size() >= 11, "all events known (%d: %s)" % [ids.size(), ", ".join(ids)])
	for id in ids:
		var d: Dictionary = EvDefs.get_def(id)
		var script: Script = load(String(d.get("script", "res://src/events/ev_%s.gd" % id)))
		if script == null or not script.has_method("pick"):
			ok(false, "%s: has a pick()" % id)
			continue
		var bad: Array = []
		var rolled := 0
		var worst_leg := 0.0
		for r in ROLLS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 1000 + r * 7919
			var picked: Dictionary = script.pick(rng, ev)
			if picked.is_empty(): continue
			rolled += 1
			var pos: Vector3 = picked.get("pos", Vector3.ZERO)
			var data: Dictionary = picked.get("data", {})
			if id in WATER_EVENTS:
				if not w.is_water(pos.x, pos.z): bad.append("seed %d: shoal not on water" % r)
				continue
			if not id in FIXED and not EvFx.is_walkable(pos.x, pos.z):
				pos = EvFx.safe_point(pos)         # what the manager does before starting
			if not _dry(pos.x, pos.z): bad.append("seed %d: start in water %s" % [r, pos])
			for key in ["path", "veins", "flowers", "shards"]:
				for p in data.get(key, []):
					if not _dry(float(p[0]), float(p[2])): bad.append("seed %d: %s point in water (%.0f, %.0f)" % [r, key, p[0], p[2]])
			if data.has("hide") and not _dry(float(data.hide[0]), float(data.hide[2])): bad.append("seed %d: hide spot in water" % r)
			for p in data.get("picks", []):       # mushroom ring: offsets from the centre
				if not _dry(pos.x + float(p[0]), pos.z + float(p[1])): bad.append("seed %d: ring mushroom in water" % r)
			if id == "wisp_chase":
				var path: Array = data.get("path", [])
				for i in range(1, path.size()):
					var a := Vector3(path[i - 1][0], path[i - 1][1], path[i - 1][2])
					var b := Vector3(path[i][0], path[i][1], path[i][2])
					worst_leg = maxf(worst_leg, a.distance_to(b))
					var n := maxi(1, int(a.distance_to(b)))
					for k in n + 1:
						var q := a.lerp(b, float(k) / n)
						if not _dry(q.x, q.z):
							bad.append("seed %d: leg %d crosses water at (%.0f, %.0f)" % [r, i, q.x, q.z])
							break
		var extra := ("  longest leg %.0f m" % worst_leg) if id == "wisp_chase" else ""
		ok(bad.is_empty(), "%s: %d rolls on walkable dry ground%s %s" % [id, rolled, extra, str(bad.slice(0, 3)) if not bad.is_empty() else ""])
	# and the real thing: a forced Wisp Chase starts on dry ground
	if ev.has_method("force_event"):
		var uid: String = ev.force_event("wisp_chase")
		await wait(1.0)
		var st: Dictionary = GameState.world.get("events", {}).get("active", {}).get(uid, {})
		if not st.is_empty():
			ok(_dry(float(st.pos[0]), float(st.pos[2])), "forced Wisp Chase starts on dry ground")
	_finish()

func _finish() -> void:
	print("[events-ground] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/EventWalker.json")
	DirAccess.remove_absolute("user://worlds/EventsGroundTest.json")
	get_tree().quit(1 if fails else 0)
