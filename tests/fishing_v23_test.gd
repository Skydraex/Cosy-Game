extends Node
## SPEC v23 fishing rework: aimed cast, strict pool rings, pool types + fight flavour, finds, depleted pools move,
## host validation. Headless.
##   tools/godot.sh --headless res://tests/fishing_v23_test.tscn
## Prints "FISHING V23 TESTS: N checks, M failed".

const FishingAim := preload("res://src/fishing/fishing_aim.gd")
const FishingFinds := preload("res://src/fishing/fishing_finds.gd")
const FishingPoolTypes := preload("res://src/fishing/fishing_pool_types.gd")

var fails := 0
var checks := 0

class FakeWorld extends Node3D:
	## A round lake (r=30, deepest in the middle) at the origin; land (0.5 m) outside.
	func height_at(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return -4.0 + d * 0.08 if d < 30.0 else 0.5
	func is_water(x: float, z: float) -> bool:
		return height_at(x, z) < Layout.WATER_Y
	func get_spawn_points(kind: String) -> Array[Vector3]:
		var out: Array[Vector3] = []
		if kind == "fish_spot":
			for i in 8:
				var a := i * TAU / 8.0
				out.append(Vector3(cos(a) * 21.0, Layout.WATER_Y, sin(a) * 21.0))
			for i in 4:
				var a := i * TAU / 4.0 + 0.4
				out.append(Vector3(cos(a) * 6.0, Layout.WATER_Y, sin(a) * 6.0))
		return out
	func water_kind_at(_x: float, _z: float) -> String:
		return "lake"

class FakePlayer extends Node3D:
	func get_forward() -> Vector3: return Vector3(-1, 0, 0)

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func _ready() -> void:
	_run.call_deferred()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	printerr("[v23] start")
	FishingItems.ensure_registered()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2312
	# ------------------------------------------------------------------ aim maths
	printerr("[v23] step 1")
	ok(is_equal_approx(FishingAim.distance_for(0.0, 1), FishingAim.range_for(1).x), "hold starts at min range")
	ok(is_equal_approx(FishingAim.distance_for(99.0, 1), FishingAim.range_for(1).y), "long hold caps at the tier's max range")
	ok(FishingAim.distance_for(0.5, 1) > FishingAim.distance_for(0.2, 1), "ring moves out the longer you hold")
	ok(FishingAim.range_for(5).y > FishingAim.range_for(1).y, "better rods cast further (%.1f vs %.1f m)" % [FishingAim.range_for(5).y, FishingAim.range_for(1).y])
	ok(FishingAim.scatter_radius(5) < FishingAim.scatter_radius(1), "better rods scatter less")
	var aimed := FishingAim.aim_point(Vector3(34, 0.5, 0), Vector3(-1, 0, 0), 8.0)
	ok(is_equal_approx(aimed.x, 26.0) and is_equal_approx(aimed.z, 0.0) and is_equal_approx(aimed.y, Layout.WATER_Y), "aim point = origin + facing * distance, on the water surface")
	var worst := 0.0
	for i in 3000:
		worst = maxf(worst, _flat(FishingAim.scatter(aimed, 1, rng), aimed))
	ok(worst <= FishingAim.scatter_radius(1) + 0.0001 and worst > FishingAim.scatter_radius(1) * 0.8, "scatter stays inside the tier radius (max %.3f m)" % worst)

	# ------------------------------------------------------------------ world + manager
	printerr("[v23] step 2")
	var root := Node3D.new()
	root.name = "FakeWorldRoot"
	get_tree().root.add_child(root)
	var fw := FakeWorld.new()
	fw.name = "World"
	root.add_child(fw)
	GameState.new_world("FishV23")
	GameState.profile = {"name": "Angler", "appearance": {}}
	Inventory.clear()
	Skills.reset()
	var m := FishingManager.new()
	m.name = "Fishing"
	root.add_child(m)
	await get_tree().process_frame
	ok(m.can_land(Vector3(26, Layout.WATER_Y, 0)), "deep water takes a bobber")
	ok(not m.can_land(Vector3(31.5, Layout.WATER_Y, 0)), "land does not (can't-cast styling)")

	# ------------------------------------------------------------------ a real aimed cast lands at the aimed point
	printerr("[v23] step 3")
	var me := FakePlayer.new()
	me.name = "Me"
	root.add_child(me)
	me.global_position = Vector3(34, 0.5, 0)
	Net.player_nodes[Net.my_id()] = me
	Inventory.add("fishing_rod", 1)
	m.debug_fast = true
	m.debug_no_scatter = true
	m.begin_aim()
	ok(m.aim != null, "holding left mouse shows the indicator")
	m.aim_dir = Vector3(-1, 0, 0)
	m.aim_hold = 0.0
	ok(not m.can_land(m.aim_point_now()), "a short hold from the shore aims at land: can't cast")
	m.aim_hold = 5.0
	var want := m.aim_point_now()
	var s: FishingSession = m.release_aim()
	ok(s != null and _flat(s.target, want) < 0.001, "release casts exactly where the ring was (%s vs %s)" % [s.target if s else "none", want])
	ok(m.aim == null, "indicator gone after release")
	if s: s.abort()
	await get_tree().process_frame
	# with scatter: within the tier radius, never snapped
	m.debug_no_scatter = false
	m.begin_aim()
	m.aim_dir = Vector3(-1, 0, 0)
	m.aim_hold = 5.0
	want = m.aim_point_now()
	s = m.release_aim()
	ok(s != null and _flat(s.target, want) <= FishingAim.scatter_radius(1) + 0.001, "scattered landing within %.2f m of the aim" % FishingAim.scatter_radius(1))
	if s: s.abort()
	await get_tree().process_frame
	# releasing over land casts nothing
	m.begin_aim()
	m.aim_dir = Vector3(1, 0, 0)    # facing away from the lake
	m.aim_hold = 5.0
	ok(m.release_aim() == null and m.session == null, "release over land: no cast")
	m.begin_aim()
	m.cancel_aim()
	ok(m.aim == null and m.session == null, "right click cancels the aim")

	# ------------------------------------------------------------------ pools: strict ring
	printerr("[v23] step 4")
	var pid := m.spawn_special_pool({"kind": "shimmer", "pos": Vector3(22, 0, 0), "radius": 2.0, "minutes": 999, "charges": 3, "bonus": 1, "ptype": "darting"})
	ok(pid != "", "pool spawned")
	var pd: Dictionary = GameState.world.fishing.pools[pid]
	pd.bx = pd.ax
	pd.bz = pd.az            # pin it (no drift) for exact edge checks
	var c := m.pool_pos(pid)
	ok(m.pool_type(pid) == "darting", "pool keeps its type")
	ok(m.pool_at(c + Vector3(1.8, 0, 0)) == pid, "landing inside the ring fishes the pool")
	ok(m.pool_at(c + Vector3(2.0 + FishingManager.POOL_BOBBER_SLACK + 0.25, 0, 0)) == "", "landing just outside the ring is ordinary water")
	ok(m.pool_at(c + Vector3(0, 0, 2.6)) == "", "0.6 m outside: ordinary water (no snap)")
	# the session takes the host's verdict
	me.global_position = c + Vector3(6, 0, 0)
	m.debug_no_scatter = true
	for case in [[1.5, pid], [2.5, ""]]:
		m.begin_aim()
		m.aim_dir = Vector3(-1, 0, 0)
		var dist := 6.0 - float(case[0])
		var lo := 0.0
		var hi := 5.0
		for k in 40:     # find the hold that puts the ring at `dist`
			m.aim_hold = (lo + hi) * 0.5
			if _flat(m.aim_point_now(), me.global_position) < dist: lo = m.aim_hold
			else: hi = m.aim_hold
		s = m.release_aim()
		ok(s != null and s.validated and s.pool_id == String(case[1]), "cast %.1f m from the pool centre -> pool '%s' (got '%s')" % [case[0], case[1], s.pool_id if s else "no session"])
		if s: s.abort()
		await get_tree().process_frame
	# host validation
	var hv := m.host_validate_cast(c + Vector3(6, 0, 0), c + Vector3(0.5, 0, 0), 1, "Angler")
	ok(bool(hv.ok) and String(hv.pool_id) == pid, "host accepts a fair cast into the pool")
	hv = m.host_validate_cast(c + Vector3(40, 0, 0), c, 1, "Angler")
	ok(not bool(hv.ok) and String(hv.pool_id) == "", "host rejects a cast beyond the rod's reach")
	hv = m.host_validate_cast(Vector3(34, 0.5, 0), Vector3(31, 0, 0), 1, "Angler")
	ok(not bool(hv.ok), "host rejects a landing on land")

	# ------------------------------------------------------------------ pool types: catch bias + fight flavour
	printerr("[v23] step 5")
	# within the reachable top tier (lake, rod 4, bait 3, pool +1 -> koi vs sturgeon) a heavy pool favours the heavy fish
	var base_ctx := {"water": "lake", "hour": 12.0, "weather": "clear", "rod_tier": 4, "bait_tier": 3, "pool_bonus": 1}
	var heavy_ctx := base_ctx.duplicate()
	heavy_ctx["species_mult"] = FishingPoolTypes.species_mult("heavy")
	var glim_ctx := base_ctx.duplicate()
	glim_ctx["species_mult"] = FishingPoolTypes.species_mult("glimmer")
	var cnt := {"b": {}, "h": {}, "g": {}}
	for i in 6000:
		for k in [["b", base_ctx], ["h", heavy_ctx], ["g", glim_ctx]]:
			var id: String = FishingSpecies.roll(k[1], rng).id
			cnt[k[0]][id] = int(cnt[k[0]].get(id, 0)) + 1
	var r_b := float(cnt.b.get("sturgeon", 0)) / maxf(1.0, cnt.b.get("koi", 0))
	var r_h := float(cnt.h.get("sturgeon", 0)) / maxf(1.0, cnt.h.get("koi", 0))
	var r_g := float(cnt.g.get("sturgeon", 0)) / maxf(1.0, cnt.g.get("koi", 0))
	ok(r_h > r_b * 1.8, "heavy pool: more sturgeon per koi (%.2f vs %.2f)" % [r_h, r_b])
	ok(r_g < r_b * 0.6, "glimmer pool: more koi per sturgeon (%.2f vs %.2f)" % [r_g, r_b])
	var turns := {}
	for pt in ["", "darting", "heavy"]:
		var sim := FishingReelSim.new()
		sim.setup(0.4, 2, 1, false, 99)
		sim.pattern = "plain"
		FishingSession.apply_pool_fight(sim, pt)
		var n := 0
		var last := sim.fish_target
		for k in 900:
			sim.step(1.0 / 30.0, k % 20 < 10)
			if sim.fish_target != last:
				n += 1
				last = sim.fish_target
		turns[pt] = n
	ok(int(turns.darting) > int(turns[""]), "darting pool fish change direction more often (%d vs %d)" % [turns.darting, turns[""]])
	ok(int(turns.heavy) < int(turns.darting), "heavy pool fish turn less than darting ones (%d vs %d)" % [turns.heavy, turns.darting])
	ok(FishingReelSim.bot_success_rate(0.3, 2, 120) > 0.5, "plain fight balance unchanged by the new knobs")

	# ------------------------------------------------------------------ finds: configured rates (statistical)
	printerr("[v23] step 6")
	var all_lost: Array = FishingFinds.LOST_ITEMS.map(func(l): return String(l[0]))
	var all_rec: Array = FishingFinds.BOTTLE_RECIPES.map(func(r): return String(r[0]))
	var fctx := {"in_pool": false, "bait_tier": 1, "seasons": ["winter"], "lost_open": all_lost, "recipes_open": all_rec, "notes_unseen": []}
	var N := 200000
	var finds := 0
	var cats := {}
	var ids := {}
	rng.seed = 77
	for i in N:
		var f := FishingFinds.roll(fctx, rng)
		if f.is_empty(): continue
		finds += 1
		cats[f.cat] = int(cats.get(f.cat, 0)) + 1
		ids[f.id] = int(ids.get(f.id, 0)) + 1
	var rate := float(finds) / N
	ok(absf(rate - FishingFinds.FIND_CHANCE.water) < 0.003, "open-water find rate %.4f ~ %.3f" % [rate, FishingFinds.FIND_CHANCE.water])
	var wsum := 0.0
	for k in FishingFinds.CATEGORIES: wsum += float(FishingFinds.CATEGORIES[k])
	for k in FishingFinds.CATEGORIES:
		var want_share := float(FishingFinds.CATEGORIES[k]) / wsum
		var got_share := float(cats.get(k, 0)) / maxf(1.0, finds)
		ok(absf(got_share - want_share) < 0.015, "category %s share %.3f ~ %.3f" % [k, got_share, want_share])
	var jsum := 0.0
	for id in FishingFinds.FINDS:
		if String(FishingFinds.FINDS[id].cat) == "junk": jsum += float(FishingFinds.FINDS[id].weight)
	var boot_share := float(ids.get("worn_boot", 0)) / maxf(1.0, float(cats.get("junk", 0)))
	ok(absf(boot_share - float(FishingFinds.FINDS.worn_boot.weight) / jsum) < 0.02, "worn boot share of junk %.3f" % boot_share)
	ok(ids.has("frostlight_bauble"), "winter seasonal find appears in its window")
	print("[v23] finds per 1000 open-water bites: %.1f  categories: %s" % [rate * 1000.0, cats])
	# pool rate + no-season / nothing-lost renormalisation
	var pctx := {"in_pool": true, "finds_mult": 1.0, "bait_tier": 1, "seasons": [], "lost_open": [], "recipes_open": [], "notes_unseen": []}
	finds = 0
	var bad := 0
	for i in N:
		var f := FishingFinds.roll(pctx, rng)
		if f.is_empty(): continue
		finds += 1
		if String(f.cat) in ["seasonal", "lost"]: bad += 1
	ok(absf(float(finds) / N - FishingFinds.FIND_CHANCE.pool) < 0.0025, "pool find rate %.4f ~ %.3f" % [float(finds) / N, FishingFinds.FIND_CHANCE.pool])
	ok(bad == 0, "no seasonal finds outside their window, no lost items once all are returned")
	ok(FishingFinds.active_seasons({"year": 2026, "month": 12, "day": 23}).has("winter"), "23 Dec is in the winter window (real calendar)")
	ok(not FishingFinds.active_seasons({"year": 2026, "month": 8, "day": 1}).has("winter"), "August is not")
	# every find item exists, has an icon path and a showcase
	var missing := []
	for it in FishingFinds.items():
		if not ItemDB.has(String(it.id)): missing.append(it.id)
		if String(it.get("icon", "")) == "": missing.append(String(it.id) + ":icon")
	ok(missing.is_empty(), "every find item registered with an icon path %s" % [missing])
	var f_boot := FishingFinds.roll_find({"seasons": [], "lost_open": [], "recipes_open": []}, rng)
	var info := m.find_showcase_info(f_boot)
	ok(bool(info.custom) and info.model is Node3D and String(info.name) != "" and String(info.badge) != "", "find showcase info: own model, name, badge")
	(info.model as Node3D).free()
	ok(FishingManager.register_find_recipes() >= 0 and not Recipes.get_recipe("recycle_worn_boot").is_empty(), "boot recyclable at the workbench")
	ok(not Recipes.get_recipe("herb_grilled_trout").is_empty() and Recipes.get_recipe("herb_grilled_trout").get("unlock", "") == "quest", "bottle recipe registered, locked until learned")

	# ------------------------------------------------------------------ grant: items, recipe card, lost item favour
	printerr("[v23] step 7")
	var chest := FishingFinds.roll_chest(rng)
	var coins0 := Inventory.coins
	m.grant_find(chest, Vector3.ZERO)
	m.grant_find(chest, Vector3.ZERO)     # idempotent
	ok(Inventory.count("old_coin_pouch") == int(chest.items[0][1]), "chest pouches granted once")
	m.use_find_item("old_coin_pouch")
	ok(Inventory.coins == coins0 + 60, "a coin pouch counts out 60 coins")
	var card := {"id": "message_bottle", "cat": "bottle", "items": [["recipe_card_herb_grilled_trout", 1]], "recipe": "herb_grilled_trout"}
	m.grant_find(card)
	ok(not Recipes.is_learned("herb_grilled_trout"), "not learned until the card is used")
	m.use_find_item("recipe_card_herb_grilled_trout")
	ok(Recipes.is_learned("herb_grilled_trout") and Inventory.count("recipe_card_herb_grilled_trout") == 0, "using the card teaches the recipe")
	var fctx2 := m.finds_context(false, "", 1)
	ok(not ("herb_grilled_trout" in fctx2.recipes_open), "a learned recipe never comes up again")
	m.grant_find({"id": "lost_posys_thimble", "cat": "lost", "items": [["lost_posys_thimble", 1]]})
	ok(not ("lost_posys_thimble" in m.finds_context(false, "", 1).lost_open), "a lost item you carry doesn't turn up twice")
	ok(not m.return_lost_item("rowan", "lost_posys_thimble"), "giving it to the wrong villager isn't a return")
	var c0 := Inventory.coins
	ok(m.return_lost_item("posy", "lost_posys_thimble"), "returning it to Posy")
	ok(Inventory.count("lost_posys_thimble") == 0 and Inventory.coins == c0 + 40, "favour: item handed over, 40 coins")
	ok(not ("lost_posys_thimble" in m.finds_context(false, "", 1).lost_open), "a returned item never turns up again")
	ok(int(GameState.profile.fishing.finds.count.get("small_treasure_chest", 0)) == 1, "journal counts finds")

	# ------------------------------------------------------------------ a depleted pool moves
	printerr("[v23] step 8")
	m.remove_pool(pid)
	GameState.world.fishing.pools = {}
	GameState.world.fishing.respawn_at = []
	GameState.world.fishing.next_spawn = 0.0
	m._host_tick()
	var pools: Dictionary = GameState.world.fishing.pools
	ok(pools.size() >= 1, "normal pools spawn")
	var types_ok := true
	for id in pools:
		if not FishingPoolTypes.has(m.pool_type(id)): types_ok = false
	ok(types_ok, "every normal pool has a type")
	# P67c: small rings fitted to the water, spaced apart
	var sizes_ok := true
	var spaced := true
	var pids: Array = pools.keys()
	for i in pids.size():
		var ri := float(pools[pids[i]].radius)
		if ri < FishingManager.POOL_RADIUS_MIN - 0.001 or ri > FishingManager.POOL_RADIUS_MAX + 0.001: sizes_ok = false
		for j in range(i + 1, pids.size()):
			if _flat(m.pool_pos(pids[i]), m.pool_pos(pids[j])) < FishingManager.POOL_SPACING - 6.0: spaced = false
	ok(sizes_ok, "pool radii stay within %.1f-%.1f m" % [FishingManager.POOL_RADIUS_MIN, FishingManager.POOL_RADIUS_MAX])
	ok(spaced, "pools keep their spacing")
	ok(float(GameState.world.fishing.pools[m.spawn_special_pool({"kind": "golden", "pos": Vector3(-20, 0, 0), "radius": 6.0})].radius) <= FishingManager.POOL_RADIUS_MAX, "even a big special pool request is clamped small")
	# P67a: per-player depletion + host claim rules (exploits)
	var pp: String = pids[0]
	for k in pools: pools[k].until = 1.0e12
	ok(not m.host_claim_pool_catch(7, pp, "Mallory"), "exploit: claiming a pool catch with no validated cast is refused")
	m.host_note_cast(7, pids[1] if pids.size() > 1 else "")
	ok(not m.host_claim_pool_catch(7, pp, "Mallory"), "exploit: claiming a DIFFERENT pool than the cast landed in is refused")
	m.host_note_cast(7, pp)
	ok(m.host_claim_pool_catch(7, pp, "Mallory"), "a validated cast into the pool claims one catch")
	ok(not m.host_claim_pool_catch(7, pp, "Mallory"), "exploit: replaying the same cast for a second catch is refused")
	for i in FishingManager.POOL_PER_PLAYER:
		m.host_note_cast(7, pp)
		m.host_claim_pool_catch(7, pp, "Mallory")
	m.host_note_cast(7, pp)
	ok(not m.host_claim_pool_catch(7, pp, "Mallory"), "exploit: no more than %d catches per player per pool" % FishingManager.POOL_PER_PLAYER)
	ok(m._can_fish_pool_as(pp, "Trent") and not m._can_fish_pool_as(pp, "Mallory"), "the pool is gone for Mallory only")
	var hv2 := m.host_validate_cast(m.pool_pos(pp) + Vector3(4, 0, 0), m.pool_pos(pp), 3, "Mallory")
	ok(String(hv2.pool_id) == "", "host validation: casting into a pool you fished out is ordinary water")
	var depleted := []
	m.pool_depleted.connect(func(id): depleted.append(id))
	var old_id: String = pools.keys()[0]
	var od: Dictionary = pools[old_id]
	var old_mid := Vector3((float(od.ax) + float(od.bx)) * 0.5, 0, (float(od.az) + float(od.bz)) * 0.5)
	for k in pools: pools[k].until = 1.0e12
	var nn := 0
	while not bool(pools[old_id].get("exhausted", false)) and nn < 60:
		m._host_pool_catch(old_id, "P%d" % (nn / FishingManager.POOL_PER_PLAYER))
		nn += 1
	ok(depleted.has(old_id), "pool_depleted fires when the charges run out")
	GameState.world.time.minute += int(FishingManager.POOL_GRACE_MINUTES) + 1
	m._host_tick()
	ok(not GameState.world.fishing.pools.has(old_id), "depleted pool leaves after its grace window")
	GameState.world.time.minute += int(FishingManager.POOL_RESPAWN_MAX) + 1
	m._host_tick()
	var moved := true
	var newcount := 0
	for id in GameState.world.fishing.pools:
		if id == old_id: continue
		var nd: Dictionary = GameState.world.fishing.pools[id]
		if float(nd.born) < m._now() - 1.0: continue      # only the replacement
		newcount += 1
		var mid := Vector3((float(nd.ax) + float(nd.bx)) * 0.5, 0, (float(nd.az) + float(nd.bz)) * 0.5)
		if _flat(mid, old_mid) < FishingManager.POOL_MOVE_MIN: moved = false
	ok(newcount >= 1 and moved, "the replacement pool appears somewhere else (>= %.0f m away)" % FishingManager.POOL_MOVE_MIN)

	Net.player_nodes.erase(Net.my_id())
	root.queue_free()
	print("FISHING V23 TESTS: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
