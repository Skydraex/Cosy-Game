class_name FishingManager
extends Node3D
## Fishing entry point: node "Fishing" under /root/Main/WorldRoot (see scenes/world_root.gd).
##
## - Fish anywhere along the water: an invisible interactable (FishingCastTarget) sits on the water
##   in front of the local player while a rod is selected (or on a rare pool they face) -> "[E] Cast Line".
## - Rods 1-5 cap the fish tier and strengthen the reel; baits (worm..moonbait) are equipped from the
##   inventory (use the item, or Q while holding a rod) and consumed per catch.
## - Rare bubbling pools: host-authoritative, stored in GameState.world.fishing.pools, drift slowly and
##   relocate every 1-2 in-game hours or after a few catches; casting into one = higher-tier fish.
## - Hooks: signal fish_caught(item_id, size_cm) for Quests, spawn_special_pool(params) for Events.
## - Ambient fish jumps + spot ripples, a bait HUD chip, and the Fishing Journal (F).

signal fish_caught(item_id: String, size_cm: float)
signal fish_landed(info: Dictionary)
signal quest_fish_caught(fish_id: String, from_pool: bool, bait_id: String)   # Quests' requested shape          # full detail: {id, size, xp, stars, tier, pool, water, new_species, new_best}
signal pools_changed
signal pool_spawned(pool_id: String, kind: String, pos: Vector3)
signal pool_removed(pool_id: String)

## Set false once Gameplay has removed its legacy fishing (see team/inbox/gameplay.md).
const DISABLE_LEGACY_GAMEPLAY_FISHING := true
## Read by Gameplay's resource_manager to skip its own fish spots / rod handling.
const OWNS_FISHING := true
const POOL_COUNT := 4
const POOL_RADIUS := 1.8
const POOL_MIN_MINUTES := 60.0
const POOL_MAX_MINUTES := 120.0
const POOL_CHARGES := 5
const POOL_SPACING := 16.0
## DESIGN v5: an exhausted pool lingers (fading) for this many game minutes (= real seconds, 1 s = 1 min)
## so every OTHER player who hasn't fished it yet can still land one pool catch; then it despawns and a
## new pool appears elsewhere after RESPAWN_MIN..MAX game minutes (queued in GameState.world.fishing.respawn_at).
const POOL_GRACE_MINUTES := 60.0
const POOL_RESPAWN_MIN := 60.0
const POOL_RESPAWN_MAX := 120.0
const ANIMS := {
	"cast": ["hv/fish_cast", "hv/Fishing_Cast", "Fishing_Cast", "1H_Ranged_Shoot"],
	"wait": ["hv/fish_wait", "hv/Fishing_Idle", "Fishing_Idle", "1H_Ranged_Aiming"],
	"reel": ["hv/fish_reel", "hv/Fishing_Reel", "Fishing_Reel", "1H_Ranged_Aiming"],
	"land": ["hv/fish_catch", "hv/Fishing_Land", "Fishing_Land", "1H_Ranged_Reload"],
	"show": ["hv/fish_show", "hv/Fishing_Show", "Fishing_Show", "Cheer"],
	# catch showcase (DESIGN v14): gather the fish in, turn and present it in both hands, hold, tuck it away
	"lift": ["hv/fish_lift", "hv/fish_show", "Cheer"],
	"present": ["hv/fish_present", "hv/fish_show", "Cheer"],
	"hold": ["hv/fish_present_hold", "hv/fish_show", "Cheer"],
	"tuck": ["hv/fish_tuck", "Interact", "Idle"],
}   # (the showcase keeps its own copy of the last four in FishingShowcase.CLIPS)
const FishingShowcase := preload("res://src/fishing/fishing_showcase.gd")

var session: FishingSession
var cast_target: FishingCastTarget
var ambience: FishingAmbience
var hud: Node
var journal_ui: Node
var debug_fast := false                 # tests: short waits
var spots: Array = []                   # fish_spot Vector3s
var pool_nodes: Dictionary = {}         # pool_id -> FishingPoolVisual
var _ready_peers: Dictionary = {}       # host: peers whose world is built
var _remote_lines: Dictionary = {}      # peer_id -> FishingLine (friends' casts)
var _rng := RandomNumberGenerator.new()
var _last_rod_warn := ""
var _anim_cache: Dictionary = {}
var _scan_t := 0.0
var _world: Node

func _ready() -> void:
	add_to_group("fishing")
	_rng.randomize()
	_world = get_node_or_null("../World")
	FishingItems.ensure_registered()
	_ensure_inputs()
	_disable_legacy()
	spots = _spawn_points("fish_spot")
	if not GameState.world.has("fishing") or not (GameState.world.fishing is Dictionary):
		GameState.world["fishing"] = {"pools": {}, "seq": 0, "next_spawn": 0.0, "respawn_at": []}
	cast_target = FishingCastTarget.new()
	cast_target.name = "CastTarget"
	cast_target.manager = self
	add_child(cast_target)
	ambience = FishingAmbience.new()
	ambience.name = "Ambience"
	ambience.manager = self
	ambience.spots = spots
	add_child(ambience)
	hud = load("res://src/fishing/fishing_hud.gd").new()
	hud.name = "FishingHud"
	hud.manager = self
	add_child(hud)
	_sync_pool_visuals()
	Events.time_changed.connect(_on_time_changed)
	Events.use_item.connect(_on_use_item)
	Events.ui_panel_toggled.connect(_on_panel_toggled)
	GameState.world_loaded.connect(_sync_pool_visuals)
	Net.peer_ready.connect(_on_peer_ready)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	if Net.is_host():
		_host_tick.call_deferred()

func _ensure_inputs() -> void:
	for a in [["fishing_journal", KEY_F], ["fishing_bait", KEY_Q]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)

## Transitional: Gameplay still spawns its own fish spots + handles the rod. Until their copy is
## removed (inbox: gameplay.md) we hide theirs so spots aren't doubled and only one fishing runs.
func _disable_legacy() -> void:
	if not DISABLE_LEGACY_GAMEPLAY_FISHING: return
	var res := get_node_or_null("../Resources")
	if res == null: return
	var holder := res.get_node_or_null("FishSpots")
	if holder:
		for c in holder.get_children():
			c.remove_from_group("interactable")
			c.remove_from_group("fish_spot")
		holder.queue_free()
	if "fish_spots" in res:
		res.fish_spots = []

func _spawn_points(kind: String) -> Array:
	if _world and _world.has_method("get_spawn_points"):
		return Array(_world.get_spawn_points(kind))
	return []

# ======================================================================================== world queries
func world_height(x: float, z: float) -> float:
	if _world and _world.has_method("height_at"): return _world.height_at(x, z)
	return 0.0

func is_water(x: float, z: float) -> bool:
	if _world and _world.has_method("is_water"): return _world.is_water(x, z)
	return false

## Water at least `depth` m deep (castable, bobber floats).
func is_deep_water(x: float, z: float, depth := 0.35) -> bool:
	return is_water(x, z) and world_height(x, z) < Layout.WATER_Y - depth

## "lake" | "river" | "pond" | "waterfall"
func water_kind_at(x: float, z: float) -> String:
	if _world and _world.has_method("water_kind_at"):
		var k := String(_world.water_kind_at(x, z))
		if k != "": return k
	if _world and _world.has_method("markers"):
		var ms: Dictionary = _world.markers()
		for n in ms:
			var p: Vector3 = ms[n]
			var d := Vector2(p.x - x, p.z - z).length()
			if "waterfall" in String(n) and d < 16.0: return "waterfall"
			if "pond" in String(n) and d < 14.0: return "pond"
	var L: Dictionary = Layout.LAKE
	if Vector2(x - L.center.x, z - L.center.z).length() < L.radius * 1.25: return "lake"
	var best := INF
	var poly: Array = Layout.RIVER
	var gen = _world.get("gen") if _world else null
	if gen and "river_polyline" in gen:
		poly = Array(gen.river_polyline).map(func(v): return Vector3(v.x, 0, v.y))
	for i in poly.size() - 1:
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(x - a.x, z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, Vector2(x - a.x, z - a.z).distance_to(ab * t))
	return "river" if best < 16.0 else "pond"

func current_weather() -> String:
	var w := get_node_or_null("../Weather")
	if w:
		for m in ["current", "get_weather", "current_weather", "get_state"]:
			if w.has_method(m): return FishingSpecies.normalize_weather(String(w.call(m)))
		if "state" in w and w.state is String: return FishingSpecies.normalize_weather(w.state)
	var gw = GameState.world.get("weather", null)
	if gw is String: return FishingSpecies.normalize_weather(gw)
	if gw is Dictionary: return FishingSpecies.normalize_weather(String(gw.get("state", gw.get("current", "clear"))))
	return "clear"

## Weather team's spawn multipliers: "fish_bite", "rare_pools" (1.0 when there is no Weather node).
func weather_mult(kind: String) -> float:
	var w := get_node_or_null("../Weather")
	if w and w.has_method("spawn_mult"): return float(w.spawn_mult(kind))
	return 1.0

func _weather_fish_mults() -> Dictionary:
	var w := get_node_or_null("../Weather")
	if w == null or not w.has_method("fish_weight"): return {}
	var out := {}
	for id in FishingSpecies.ids(): out[id] = float(w.fish_weight(id))
	return out

func anim(kind: String) -> String:
	var list: Array = ANIMS.get(kind, ["Idle"])
	if not _anim_cache.has(kind):
		_anim_cache[kind] = list[list.size() - 1]
		for a in list:
			if CharacterModel.has_animation(a):
				_anim_cache[kind] = a
				break
	return _anim_cache[kind]

# ======================================================================================== rods + bait
## Best rod in the bag that your Fishing level allows. {} if none.
func usable_rod() -> Dictionary:
	var lvl := Skills.level("fishing")
	var best := {}
	var blocked := {}
	for s in Inventory.slots:
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if it.get("tool", "") != "rod": continue
		var tier := FishingSpecies.rod_tier(s.id)
		if tier == 0: tier = int(it.get("tier", 1))
		if lvl < int(FishingSpecies.ROD_LEVEL.get(tier, 1)):
			if tier > int(blocked.get("tier", 0)): blocked = {"id": s.id, "tier": tier}
			continue
		if tier > int(best.get("tier", 0)): best = {"id": String(s.id), "tier": tier, "name": it.get("name", s.id)}
	if not blocked.is_empty() and int(blocked.tier) > int(best.get("tier", 0)) and _last_rod_warn != blocked.id:
		_last_rod_warn = blocked.id
		Events.toast.emit("Your %s needs Fishing %d." % [ItemDB.display_name(blocked.id), FishingSpecies.ROD_LEVEL[int(blocked.tier)]], "warn")
	return best

func has_any_rod() -> bool:
	return not Inventory.best_tool("rod").is_empty()

func holding_rod() -> bool:
	return ItemDB.get_item(Inventory.selected_id()).get("tool", "") == "rod"

## Equipped bait id if you still have some, else "".
func equipped_bait() -> String:
	var b := FishingJournal.equipped_bait()
	if b != "" and Inventory.count(b) > 0: return b
	return ""

func equip_bait(id: String, announce := true) -> void:
	if id != "" and not FishingItems.is_bait(id): return
	FishingJournal.set_bait(id)
	if announce:
		if id == "": Events.toast.emit("Fishing without bait.", "info")
		else: Events.toast.emit("Bait: %s (%d)" % [ItemDB.display_name(id), Inventory.count(id)], "good")
	if hud: hud.refresh()

## Q while holding a rod: none -> worm -> cricket -> ... (only baits you own).
func cycle_bait() -> void:
	var owned: Array = [""]
	for b in FishingSpecies.bait_ids():
		if Inventory.count(b) > 0: owned.append(b)
	if owned.size() == 1:
		Events.toast.emit("You have no bait. The shop sells worms and crickets.", "info")
		return
	var i := owned.find(equipped_bait())
	equip_bait(owned[(i + 1) % owned.size()])
	FishingFx.sound("ui_click")

# ======================================================================================== casting
func cast_range(rod_tier: int) -> float:
	return 7.0 + (rod_tier - 1) * 1.0

## Where the local player would cast right now. {} = nowhere.
## {pos: Vector3 on the water surface, pool_id, text, water}
func find_cast(player: Node3D) -> Dictionary:
	if player == null: return {}
	var rod := usable_rod()
	var have_rod := not rod.is_empty()
	var rng := cast_range(int(rod.get("tier", 1)))
	var origin := player.global_position
	var fwd: Vector3 = player.get_forward() if player.has_method("get_forward") else -player.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	# 1) a rare pool in front of you
	var best_pool := ""
	var best_d := INF
	var best_pos := Vector3.ZERO
	for id in GameState.world.fishing.pools:
		if not can_fish_pool(id): continue
		var p := pool_pos(id)
		var to := Vector3(p.x - origin.x, 0, p.z - origin.z)
		var d := to.length()
		if d < 1.5 or d > rng + POOL_RADIUS + 1.0: continue
		if fwd.dot(to / d) < 0.55: continue
		if d < best_d:
			best_d = d
			best_pool = id
			best_pos = p
	if best_pool != "":
		var pd: Dictionary = GameState.world.fishing.pools[best_pool]
		var title := "Golden Shoal" if pd.get("kind", "") == "golden" else String(pd.get("label", "Shimmering Pool"))
		if pd.get("exhausted", false): title = "fading " + title
		var text := ("Cast into the %s" % title) if have_rod else ("%s  (needs a Fishing Rod)" % title)
		var pos := Vector3(best_pos.x, Layout.WATER_Y, best_pos.z)
		if best_d > rng:       # pool edge within reach: aim at its near rim
			pos = origin + (best_pos - origin).normalized() * rng
			pos.y = Layout.WATER_Y
		return {"pos": pos, "pool_id": best_pool, "text": text, "water": water_kind_at(pos.x, pos.z)}
	# 2) open water ahead (only while holding a rod)
	if not (have_rod and holding_rod()): return {}
	for ang in [0.0, 0.3, -0.3, 0.55, -0.55]:
		var dir := fwd.rotated(Vector3.UP, ang)
		var first := -1.0
		var d := 1.5
		while d <= rng:
			var q := origin + dir * d
			if is_deep_water(q.x, q.z, 0.3):
				first = d
				break
			d += 0.5
		if first < 0.0: continue
		var want := minf(first + 3.0, rng)
		while want > first:
			var q2 := origin + dir * want
			if is_deep_water(q2.x, q2.z, 0.35): break
			want -= 0.5
		var pos := origin + dir * want
		pos.y = Layout.WATER_Y
		return {"pos": pos, "pool_id": "", "text": "Cast Line", "water": water_kind_at(pos.x, pos.z)}
	return {}

func _physics_process(delta: float) -> void:
	_scan_t -= delta
	if _scan_t > 0.0: return
	_scan_t = 0.08
	var me := Net.local_player()
	if me == null or session != null or (me.has_method("is_busy") and me.is_busy()) \
			or (me.has_method("is_input_locked") and me.is_input_locked()):
		cast_target.info = {}
		return
	var info := find_cast(me)
	cast_target.info = info
	if not info.is_empty():
		cast_target.global_position = info.pos

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("fishing_journal") and not e.is_echo():
		var me := Net.local_player()
		if journal_ui == null or not is_instance_valid(journal_ui):
			if me and me.has_method("is_input_locked") and me.is_input_locked(): return
			journal_ui = load("res://src/fishing/fishing_journal_ui.gd").new()
			get_tree().root.add_child(journal_ui)
		else:
			journal_ui.close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("fishing_bait") and not e.is_echo() and holding_rod() and session == null:
		var me2 := Net.local_player()
		if me2 and me2.has_method("is_input_locked") and me2.is_input_locked(): return
		cycle_bait()
		get_viewport().set_input_as_handled()

## Starts the cast flow for the local player. `info` from find_cast (or {} to look it up now).
func start_fishing(player: Node3D, info: Dictionary = {}) -> FishingSession:
	if session != null or player == null: return null
	if info.is_empty(): info = find_cast(player)
	if info.is_empty():
		Events.toast.emit("Face open water to cast your line.", "info")
		return null
	var rod := usable_rod()
	if rod.is_empty():
		Events.toast.emit("You need a Fishing Rod. The market stall sells them.", "warn")
		FishingFx.sound("fail")
		return null
	var s := FishingSession.new()
	s.manager = self
	s.player = player
	s.target = info.pos
	s.pool_id = String(info.get("pool_id", ""))
	s.water = String(info.get("water", water_kind_at(info.pos.x, info.pos.z)))
	s.at_spot = _near_spot(info.pos)
	s.rod_id = rod.id
	s.rod_tier = int(rod.tier)
	ToolWear.use(String(rod.id))   # v13 interiors hook: each cast wears the rod a little (Brann mends it; never breaks)
	s.bait_id = equipped_bait()
	s.bait_tier = FishingSpecies.bait_tier(s.bait_id)
	session = s
	s.ended.connect(_on_session_ended.bind(s))
	add_child(s)
	s.run()
	if hud: hud.refresh()
	return s

func _on_session_ended(_result: String, s: FishingSession) -> void:
	if session == s: session = null
	if hud: hud.refresh()

func _near_spot(p: Vector3) -> bool:
	for s in spots:
		if Vector2(s.x - p.x, s.z - p.z).length() < 4.0: return true
	return false

func roll_fish(water: String, rod_tier: int, bait_tier: int, pool_bonus: int) -> Dictionary:
	return FishingSpecies.roll({"water": water, "hour": GameState.hour_float(), "weather": current_weather(),
		"rod_tier": rod_tier, "bait_tier": bait_tier, "pool_bonus": pool_bonus, "weather_mult": _weather_fish_mults()}, _rng)

## Rolls the catch (size, XP, new species / personal best) WITHOUT granting anything. The catch showcase shows
## this, then grant_catch(info) puts it in the bag when the showcase ends (also when skipped or interrupted).
func prepare_catch(id: String, bait_id: String, pool_id: String, water: String) -> Dictionary:
	var sp := FishingSpecies.get_fish(id)
	var in_pool := pool_id != ""
	var size := FishingSpecies.roll_size(sp, FishingSpecies.bait_tier(bait_id), in_pool, _rng)
	var xp := FishingSpecies.xp_for(sp, size, in_pool)
	var prev := FishingJournal.best(id)
	var new_species := FishingJournal.count(id) == 0
	return {"id": id, "size": size, "xp": xp, "stars": int(sp.stars), "tier": int(sp.tier), "in_pool": in_pool,
		"pool_id": pool_id, "water": water, "new_species": new_species, "new_best": size > prev and not new_species,
		"previous_best": prev, "bait": bait_id, "granted": false}

## Puts a prepared catch into the local player's bag: item, bait use, XP, journal, pool charge, signals.
## Idempotent per info dictionary (info.granted). Returns the info.
func grant_catch(info: Dictionary) -> Dictionary:
	if bool(info.get("granted", false)):
		return info
	info["granted"] = true
	var id := String(info.id)
	var bait_id := String(info.get("bait", ""))
	var pool_id := String(info.get("pool_id", ""))
	var in_pool := bool(info.get("in_pool", false))
	Inventory.add(id, 1)
	if bait_id != "": Inventory.remove(bait_id, 1)
	Skills.add_xp("fishing", int(info.xp))
	var rec := FishingJournal.record(id, float(info["size"]))
	info["new_species"] = rec.new_species
	info["new_best"] = rec.new_best
	info["previous_best"] = rec.previous_best
	if in_pool:
		if Net.is_host(): _host_pool_catch(pool_id)
		elif _net_active(): _req_pool_catch.rpc_id(1, pool_id)
	if bait_id != "" and Inventory.count(bait_id) == 0:
		Events.toast.emit("That was your last %s." % ItemDB.display_name(bait_id), "warn")
	fish_caught.emit(id, float(info["size"]))
	quest_fish_caught.emit(id, in_pool, bait_id)
	fish_landed.emit(info)
	if hud: hud.refresh()
	return info

## Rolls and grants in one go (no showcase): tests and scripted catches. Returns the info.
func complete_catch(id: String, bait_id: String, pool_id: String, water: String) -> Dictionary:
	var info := prepare_catch(id, bait_id, pool_id, water)
	FishingFx.sound("catch_rare" if (bool(info.in_pool) or int(info.stars) >= 3) else "catch")
	return grant_catch(info)

## The hooked fish leaps from the water into the player's arms. Awaitable.
func leap_fish_to(player: Node3D, from: Vector3, id: String) -> void:
	var sp := FishingSpecies.get_fish(id)
	var length := clampf(lerpf(float(sp.size[0]), float(sp.size[1]), 0.5) / 100.0 * 1.2, 0.3, 1.1)
	var m := FishingModels.fish(id, length)
	add_child(m)
	m.global_position = from
	FishingFx.splash(from + Vector3(0, 0.2, 0), 16, 1.0)
	FishingFx.sound("splash", from)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(player) or not is_instance_valid(m): return
		var fwd: Vector3 = player.get_forward() if player.has_method("get_forward") else Vector3.ZERO
		var to := player.global_position + Vector3(0, 1.15, 0) + fwd * 0.35      # into the waiting hands
		var p := from.lerp(to, t)
		p.y += 1.9 * 4.0 * t * (1.0 - t)
		m.global_position = p
		m.rotation.y += 0.16 * (1.0 - t)
		m.rotation.z = sin(t * 20.0) * 0.3 * (1.0 - t * 0.6), 0.0, 1.0, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(m.queue_free)      # the catch showcase shows the fish from here on
	await tw.finished
	if is_instance_valid(player):
		FishingFx.splash(player.global_position + Vector3(0, 1.15, 0), 6, 0.5)

# ======================================================================================== items used
func _on_use_item(item_id: String, player: Node3D) -> void:
	if player == null or player != Net.local_player(): return
	if FishingItems.is_bait(item_id):
		equip_bait(item_id)
	# Rod with nothing in focus: Gameplay toasts "look for water" (legacy) — once they hand over,
	# we answer here instead.
	elif ItemDB.get_item(item_id).get("tool", "") == "rod" and not DISABLE_LEGACY_GAMEPLAY_FISHING:
		Events.toast.emit("Face open water to cast your line.", "info")

func _on_panel_toggled(_panel: String, open: bool) -> void:
	if open and session != null and session.state in ["cast", "wait", "bite"]:
		session.abort()

# ======================================================================================== rare pools (host-authoritative)
func _pools() -> Dictionary:
	return GameState.world.fishing.pools

func _now() -> float:
	return GameState.day() * 1440.0 + GameState.hour_float() * 60.0

## Current (drifting) position of a pool. Deterministic from shared state, same on every peer.
func pool_pos(id: String) -> Vector3:
	var d: Dictionary = _pools().get(id, {})
	if d.is_empty(): return Vector3.ZERO
	var a := Vector3(float(d.ax), Layout.WATER_Y, float(d.az))
	var b := Vector3(float(d.bx), Layout.WATER_Y, float(d.bz))
	var t := (_now() - float(d.born)) / maxf(1.0, float(d.period))
	return a.lerp(b, 0.5 - 0.5 * cos(t * TAU))

func pool_contains(id: String, p: Vector3) -> bool:
	if not _pools().has(id): return false
	var c := pool_pos(id)
	return Vector2(p.x - c.x, p.z - c.z).length() <= float(_pools()[id].get("radius", POOL_RADIUS)) + 0.9

func pool_bonus(id: String) -> int:
	return int(_pools().get(id, {}).get("bonus", 1)) if _pools().has(id) else 0

func pool_is_special(id: String) -> bool:
	return bool(_pools().get(id, {}).get("special", false))

func pool_color(id: String) -> Color:
	var k := String(_pools().get(id, {}).get("kind", "shimmer"))
	return FishingPoolVisual.KIND_COLORS.get(k, FishingPoolVisual.KIND_COLORS.shimmer)

## Public: [{id, pos, kind, label, special}] for minimap/quests/events.
func get_pools() -> Array:
	var out := []
	for id in _pools():
		var d: Dictionary = _pools()[id]
		out.append({"id": id, "pos": pool_pos(id), "kind": d.get("kind", "shimmer"), "label": d.get("label", ""), "special": d.get("special", false)})
	return out

## EVENTS HOOK (host only). params (all optional):
##   kind "golden"|"shimmer"|"moon", pos Vector3 (snapped to water), radius 2.6, minutes 90,
##   charges 12, bonus 2 (tiers above bait), label "Golden Shoal", water "lake"|"river"|... (pick spot there)
## Returns the pool id ("" if not host or no water found).
func spawn_special_pool(params: Dictionary = {}) -> String:
	if not Net.is_host(): return ""
	var kind := String(params.get("kind", "golden"))
	var anchor = params.get("pos", null)
	var d := _make_pool(anchor, float(params.get("radius", 2.6)), String(params.get("water", "")))
	if d.is_empty(): return ""
	d.kind = kind
	d.special = true
	d.bonus = int(params.get("bonus", 2))
	d.charges = int(params.get("charges", 12))
	d.until = _now() + float(params.get("minutes", 90.0))
	d.label = String(params.get("label", "Golden Shoal" if kind == "golden" else "Shimmering Pool"))
	_pools()[d.id] = d
	_broadcast_pools()
	return d.id

## Events: end a special pool early (host only).
func remove_pool(id: String) -> void:
	if not Net.is_host() or not _pools().has(id): return
	_pools().erase(id)
	_broadcast_pools()

func _make_pool(anchor, radius: float, water := "") -> Dictionary:
	var fs: Dictionary = GameState.world.fishing
	var candidates: Array = []
	if anchor is Vector3:
		candidates = [anchor]
	else:
		candidates = spots.duplicate()
		candidates.shuffle()
	for c in candidates:
		if water != "" and water_kind_at(c.x, c.z) != water: continue
		var clash := false
		for id in _pools():
			var p := pool_pos(id)
			if Vector2(p.x - c.x, p.z - c.z).length() < POOL_SPACING: clash = true
		if clash and not (anchor is Vector3): continue
		for attempt in 14:
			var a: Vector3 = c + Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-3.0, 3.0))
			if attempt == 13: a = c
			if not is_deep_water(a.x, a.z, 0.5): continue
			var dir := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
			var b := a + dir * _rng.randf_range(2.5, 5.0)
			var mid := (a + b) * 0.5
			if not (is_deep_water(b.x, b.z, 0.5) and is_deep_water(mid.x, mid.z, 0.5)):
				b = a
			fs.seq = int(fs.get("seq", 0)) + 1
			return {"id": "pool_%d" % fs.seq, "ax": a.x, "az": a.z, "bx": b.x, "bz": b.z, "born": _now(),
				"period": _rng.randf_range(40.0, 80.0), "until": _now() + _rng.randf_range(POOL_MIN_MINUTES, POOL_MAX_MINUTES),
				"kind": "shimmer", "bonus": 1, "charges": POOL_CHARGES, "radius": radius, "special": false,
				"label": "Shimmering Pool"}
	return {}

func _host_tick() -> void:
	if not Net.is_host(): return
	var fs: Dictionary = GameState.world.fishing
	var now := _now()
	var changed := false
	if not fs.has("respawn_at") or not (fs.respawn_at is Array): fs["respawn_at"] = []
	for id in _pools().keys():
		var pd: Dictionary = _pools()[id]
		if pd.get("exhausted", false):
			if float(pd.get("grace_until", 0.0)) <= now:
				_pools().erase(id)
				if not pd.get("special", false):
					fs.respawn_at.append(now + _rng.randf_range(POOL_RESPAWN_MIN, POOL_RESPAWN_MAX))
				changed = true
		elif float(pd.get("until", 0.0)) <= now:
			_pools().erase(id)
			changed = true
	# respawn timers that are still running hold their slot empty
	var pending: Array = fs.respawn_at.filter(func(t): return float(t) > now)
	if pending.size() != fs.respawn_at.size():
		fs.respawn_at = pending
	var normal := pending.size()
	for id in _pools():
		if not _pools()[id].get("special", false): normal += 1
	var first_fill := normal == 0 and float(fs.get("next_spawn", 0.0)) == 0.0
	var rate := weather_mult("rare_pools")
	var want := mini(POOL_COUNT + (1 if rate >= 1.5 else 0), spots.size())
	while normal < want and now >= float(fs.get("next_spawn", 0.0)):
		var d := _make_pool(null, POOL_RADIUS)
		if d.is_empty(): break
		if first_fill:   # stagger lifetimes so they don't all move at once
			d.until = now + _rng.randf_range(20.0, POOL_MAX_MINUTES)
		_pools()[d.id] = d
		normal += 1
		changed = true
		if not first_fill:
			fs.next_spawn = now + _rng.randf_range(3.0, 12.0) / maxf(0.5, rate)
	if first_fill: fs.next_spawn = now
	if changed: _broadcast_pools()

## Host: someone (`who` = character name) landed a fish in pool `id`. Returns false if the catch
## doesn't count as a pool catch (pool gone, or exhausted and `who` already fished it).
func _host_pool_catch(id: String, who: String = "") -> bool:
	if not _pools().has(id): return false
	if who == "": who = String(GameState.profile.get("name", "host"))
	var d: Dictionary = _pools()[id]
	if not (d.get("fishers", null) is Dictionary): d["fishers"] = {}
	if d.get("exhausted", false):
		if d.fishers.has(who): return false
		d.fishers[who] = true           # their one grace catch
		_broadcast_pools(id)
		return true
	d.fishers[who] = true
	d.charges = int(d.get("charges", 1)) - 1
	if int(d.charges) <= 0:
		d.exhausted = true
		d.grace_until = _now() + POOL_GRACE_MINUTES
	_broadcast_pools(id)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _req_pool_catch(id: String) -> void:
	if Net.is_host():
		_host_pool_catch(id, Net.player_name(multiplayer.get_remote_sender_id()))

## Local view: would a fish landed in this pool right now count as a pool catch for me?
func can_fish_pool(id: String) -> bool:
	if not _pools().has(id): return false
	var d: Dictionary = _pools()[id]
	if not d.get("exhausted", false): return true
	var me := String(GameState.profile.get("name", ""))
	return not (d.get("fishers", {}) as Dictionary).has(me)

func pool_is_exhausted(id: String) -> bool:
	return bool(_pools().get(id, {}).get("exhausted", false))

func _broadcast_pools(flash_id := "") -> void:
	var json := JSON.stringify(_pools())
	_apply_pools(json, flash_id)
	if _net_active():
		for pid in _ready_peers:
			_rpc_pools.rpc_id(pid, json, flash_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_pools(json: String, flash_id: String) -> void:
	_apply_pools(json, flash_id)

func _apply_pools(json: String, flash_id := "") -> void:
	var d = JSON.parse_string(json)
	if d is Dictionary:
		GameState.world.fishing.pools = d
	_sync_pool_visuals()
	if flash_id != "" and pool_nodes.has(flash_id):
		pool_nodes[flash_id].flash()
	pools_changed.emit()

func _sync_pool_visuals() -> void:
	if not GameState.world.has("fishing"):
		GameState.world["fishing"] = {"pools": {}, "seq": 0, "next_spawn": 0.0}
	var pools := _pools()
	for id in pool_nodes.keys():
		if not pools.has(id):
			if is_instance_valid(pool_nodes[id]): pool_nodes[id].vanish()
			pool_nodes.erase(id)
			pool_removed.emit(id)
	for id in pools:
		if pool_nodes.has(id) and is_instance_valid(pool_nodes[id]):
			pool_nodes[id].set_exhausted(bool(pools[id].get("exhausted", false)))
		if not pool_nodes.has(id):
			var d: Dictionary = pools[id]
			var v := FishingPoolVisual.new()
			v.setup(id, String(d.get("kind", "shimmer")), float(d.get("radius", POOL_RADIUS)))
			v.name = id
			add_child(v)
			v.set_exhausted(bool(d.get("exhausted", false)))
			v.global_position = pool_pos(id) + Vector3(0, 0.0, 0)
			pool_nodes[id] = v
			pool_spawned.emit(id, String(d.get("kind", "shimmer")), v.global_position)

func _process(_delta: float) -> void:
	for id in pool_nodes:
		var v: Node3D = pool_nodes[id]
		if is_instance_valid(v): v.global_position = pool_pos(id)

func _on_time_changed(_day: int, _minute: int) -> void:
	if Net.is_host(): _host_tick()

func _on_peer_ready(peer_id: int) -> void:
	if peer_id == Net.my_id() or peer_id == multiplayer.get_unique_id(): return
	_ready_peers[peer_id] = true
	_rpc_pools.rpc_id(peer_id, JSON.stringify(_pools()), "")

func _on_peer_gone(peer_id: int) -> void:
	_ready_peers.erase(peer_id)
	if _remote_lines.has(peer_id):
		if is_instance_valid(_remote_lines[peer_id]): _remote_lines[peer_id].queue_free()
		_remote_lines.erase(peer_id)

func _net_active() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and not (mp is OfflineMultiplayerPeer) and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# ======================================================================================== co-op cosmetics
## Lets friends see your bobber, line, bite splash and the fish leaping out. Relayed by the host.
func cosmetic(kind: String, args: Array) -> void:
	if not _net_active(): return
	if Net.is_host():
		for pid in _ready_peers:
			_rpc_cosmetic_down.rpc_id(pid, Net.my_id(), kind, args)
	else:
		_rpc_cosmetic_up.rpc_id(1, kind, args)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_cosmetic_up(kind: String, args: Array) -> void:
	if not Net.is_host(): return
	var sender := multiplayer.get_remote_sender_id()
	_show_cosmetic(sender, kind, args)
	for pid in _ready_peers:
		if pid != sender: _rpc_cosmetic_down.rpc_id(pid, sender, kind, args)

@rpc("authority", "call_remote", "reliable")
func _rpc_cosmetic_down(peer_id: int, kind: String, args: Array) -> void:
	_show_cosmetic(peer_id, kind, args)

func _show_cosmetic(peer_id: int, kind: String, args: Array) -> void:
	if peer_id == Net.my_id(): return
	var p: Node3D = Net.player_nodes.get(peer_id, null)
	if p == null or not is_instance_valid(p): return
	var line: FishingLine = _remote_lines.get(peer_id, null)
	match kind:
		"cast":
			if line and is_instance_valid(line): line.queue_free()
			line = FishingLine.new()
			line.setup(p)
			add_child(line)
			_remote_lines[peer_id] = line
			var to := Vector3(float(args[0]), float(args[1]), float(args[2]))
			get_tree().create_timer(0.42).timeout.connect(func() -> void:
				if is_instance_valid(line): line.cast_to(to, 0.5))
		"bite":
			if line and is_instance_valid(line): line.bite()
		"fight":
			if line and is_instance_valid(line): line.fight()
		"catch":
			if line and is_instance_valid(line):
				var from := line.bobber.global_position
				line.reel_in(0.5)
				leap_fish_to(p, from, String(args[0]))
		"show":   # a friend presents their catch: the fish in their hands with its effects, no camera or caption for us
			FishingShowcase.start(self, p, {"id": String(args[0]), "size": float(args[1])}, true)
		"end":
			if line and is_instance_valid(line):
				var l := line
				_remote_lines.erase(peer_id)
				if l.state in ["float", "fight", "fly"]:
					await l.reel_in(0.45)
				if is_instance_valid(l): l.queue_free()
