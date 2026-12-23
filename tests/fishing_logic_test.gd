extends Node
## Headless logic tests for src/fishing (tiers, bait, pool odds, reel balance, catch grant, pools).
##   tools/godot.sh --headless res://tests/fishing_logic_test.tscn
## Prints a summary + "FISHING TESTS: N checks, M failed".

var fails := 0
var checks := 0

class FakeWorld extends Node3D:
	## A round lake (r=30, deep in the middle) at the origin for pool tests.
	func height_at(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return -4.0 + d * 0.08 if d < 30.0 else 0.5
	func is_water(x: float, z: float) -> bool:
		return height_at(x, z) < Layout.WATER_Y
	func get_spawn_points(kind: String) -> Array[Vector3]:
		var out: Array[Vector3] = []
		if kind == "fish_spot":
			for i in 6:
				var a := i * TAU / 6.0
				out.append(Vector3(cos(a) * 20.0, Layout.WATER_Y, sin(a) * 20.0))
		return out
	func water_kind_at(_x: float, _z: float) -> String:
		return "lake"

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func _ready() -> void:
	_run.call_deferred()

func _dist(ctx: Dictionary, n := 4000, seed_v := 7) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var tiers := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var ids := {}
	for i in n:
		var f := FishingSpecies.roll(ctx, rng)
		tiers[int(f.tier)] += 1
		ids[f.id] = int(ids.get(f.id, 0)) + 1
	var mean := 0.0
	for t in tiers: mean += t * tiers[t]
	return {"tiers": tiers, "ids": ids, "mean": mean / n, "max": tiers.keys().filter(func(t): return tiers[t] > 0).max(),
		"min": tiers.keys().filter(func(t): return tiers[t] > 0).min()}

func _run() -> void:
	FishingItems.ensure_registered()
	# ------------------------------------------------------------------ items
	for id in FishingSpecies.ids() + FishingSpecies.bait_ids() + FishingSpecies.RODS.keys():
		ok(ItemDB.has(id), "item registered: " + id)
	ok(ItemDB.get_item("glow_grub").category == "bait", "bait category")
	ok(FishingSpecies.FISH.size() == 11, "11 species")

	# ------------------------------------------------------------------ tier cap: rod x bait x pool
	print("[fish-test] tier distribution (lake, noon, clear), 4000 rolls each")
	print("   rod bait pool |  t1    t2    t3    t4    t5  | mean")
	for rod in [1, 3, 5]:
		for bait in [0, 1, 2, 3, 4, 5]:
			for pool in [0, 1]:
				var water := "lake" if rod < 5 else "lake"
				var d := _dist({"water": water, "hour": 12.0, "weather": "clear", "rod_tier": rod, "bait_tier": bait, "pool_bonus": pool})
				var cap := FishingSpecies.tier_cap(rod, bait, pool)
				ok(int(d.max) <= cap, "rod %d bait %d pool %d: max tier %d <= cap %d" % [rod, bait, pool, d.max, cap])
				if pool > 0:
					ok(int(d.min) >= maxi(1, cap - 1), "pool floor: rod %d bait %d min tier %d >= %d" % [rod, bait, d.min, cap - 1])
				if bait in [0, 2, 5]:
					var t: Dictionary = d.tiers
					print("    %d   %d    %d   | %5d %5d %5d %5d %5d | %.2f" % [rod, bait, pool, t[1], t[2], t[3], t[4], t[5], d.mean])
	# no bait = tier 1 only, even with the best rod
	var nb := _dist({"water": "river", "hour": 12.0, "rod_tier": 5, "bait_tier": 0, "pool_bonus": 0})
	ok(int(nb.max) == 1, "no bait -> only tier 1 (got %d)" % nb.max)
	# bait without the rod: the rod still caps
	var lowrod := _dist({"water": "river", "hour": 6.5, "rod_tier": 2, "bait_tier": 5, "pool_bonus": 1})
	ok(int(lowrod.max) <= 2, "rod 2 caps moonbait + pool at tier 2")
	# pools: higher mean tier than open water with the same gear
	var open := _dist({"water": "lake", "hour": 12.0, "rod_tier": 5, "bait_tier": 3, "pool_bonus": 0})
	var pool := _dist({"water": "lake", "hour": 12.0, "rod_tier": 5, "bait_tier": 3, "pool_bonus": 1})
	ok(pool.mean > open.mean + 0.5, "pool mean tier %.2f > open %.2f + 0.5" % [pool.mean, open.mean])
	ok(int(pool.tiers[4]) > 0, "pool lets tier-3 bait hook tier-4 fish")
	var golden := _dist({"water": "lake", "hour": 12.0, "rod_tier": 5, "bait_tier": 1, "pool_bonus": 2})
	ok(int(golden.max) == 3 and golden.mean > 2.4, "golden shoal (+2) with worms reaches tier 3 by default (mean %.2f)" % golden.mean)
	# higher bait shifts odds upward with the same rod
	var b2 := _dist({"water": "lake", "hour": 12.0, "rod_tier": 5, "bait_tier": 2})
	var b4 := _dist({"water": "lake", "hour": 12.0, "rod_tier": 5, "bait_tier": 4})
	ok(b4.mean > b2.mean, "star lure mean %.2f > cricket %.2f" % [b4.mean, b2.mean])

	# ------------------------------------------------------------------ time / weather / water
	var night := _dist({"water": "lake", "hour": 23.0, "weather": "clear", "rod_tier": 5, "bait_tier": 5})
	var day := _dist({"water": "lake", "hour": 12.0, "weather": "clear", "rod_tier": 5, "bait_tier": 5})
	ok(night.ids.has("moonfish") and not day.ids.has("moonfish"), "moonfish only at night")
	ok(day.ids.has("sunscale") and not night.ids.has("sunscale"), "sunscale only by day")
	var rainy := _dist({"water": "lake", "hour": 12.0, "weather": "rain", "rod_tier": 5, "bait_tier": 5})
	ok(not rainy.ids.has("sunscale"), "no sunscale in the rain")
	var dry_cat := _dist({"water": "lake", "hour": 22.0, "weather": "clear", "rod_tier": 3, "bait_tier": 3})
	var wet_cat := _dist({"water": "lake", "hour": 22.0, "weather": "rain", "rod_tier": 3, "bait_tier": 3})
	ok(int(wet_cat.ids.get("catfish", 0)) > int(dry_cat.ids.get("catfish", 0)) * 1.4, "rain boosts catfish (%d vs %d)" % [wet_cat.ids.get("catfish", 0), dry_cat.ids.get("catfish", 0)])
	var river := _dist({"water": "river", "hour": 12.0, "rod_tier": 5, "bait_tier": 5})
	ok(not river.ids.has("koi") and not river.ids.has("carp"), "no koi/carp in the river")
	var pond := _dist({"water": "pond", "hour": 12.0, "rod_tier": 5, "bait_tier": 5})
	ok(not pond.ids.has("salmon") and pond.ids.has("koi"), "pond has koi, no salmon")
	ok(FishingSpecies.time_bucket(6.0) == "dawn" and FishingSpecies.time_bucket(19.0) == "dusk" and FishingSpecies.time_bucket(2.0) == "night", "time buckets")
	ok(FishingSpecies.normalize_weather("Thunderstorm") == "storm" and FishingSpecies.normalize_weather("drizzle") == "rain", "weather names")

	# ------------------------------------------------------------------ sizes + xp
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var trout := FishingSpecies.get_fish("trout")
	var sum0 := 0.0
	var sum5 := 0.0
	var in_range := true
	for i in 3000:
		var a := FishingSpecies.roll_size(trout, 0, false, rng)
		var b := FishingSpecies.roll_size(trout, 5, true, rng)
		sum0 += a
		sum5 += b
		if a < trout.size[0] or a > trout.size[1] or b < trout.size[0] or b > trout.size[1]: in_range = false
	ok(in_range, "sizes stay inside the species range")
	ok(sum5 > sum0 * 1.1, "moonbait + pool give bigger fish (avg %.1f vs %.1f cm)" % [sum5 / 3000.0, sum0 / 3000.0])
	ok(FishingSpecies.xp_for(trout, 60.0, true) > FishingSpecies.xp_for(trout, 25.0, false), "trophy pool fish give more XP")

	# ------------------------------------------------------------------ bite speed
	ok(FishingSpecies.bite_multiplier(1, 0, false, false) > FishingSpecies.bite_multiplier(1, 1, false, false), "bait = quicker bites")
	ok(FishingSpecies.bite_multiplier(3, 3, true, false) < FishingSpecies.bite_multiplier(3, 3, false, false), "pools bite quicker")

	# ------------------------------------------------------------------ reel balance (bot player)
	print("[fish-test] reel bot success rate (200 fights each)")
	var rates := {}
	for ft in [1, 3, 5]:
		for rt in [1, 3, 5]:
			var f: Dictionary = FishingSpecies.FISH.filter(func(x): return int(x.tier) == ft).back()
			var r := FishingReelSim.bot_success_rate(FishingSpecies.reel_difficulty(f), rt, 200)
			rates["%d_%d" % [ft, rt]] = r
			print("   fish tier %d (%s, diff %.2f) rod %d: %.0f%%" % [ft, f.id, FishingSpecies.reel_difficulty(f), rt, r * 100.0])
	ok(rates["1_1"] >= 0.9, "tier-1 fish with the starter rod is easy (%.2f)" % rates["1_1"])
	ok(rates["5_1"] < rates["5_5"], "starsteel rod eases legendary fights (%.2f < %.2f)" % [rates["5_1"], rates["5_5"]])
	ok(rates["5_5"] < rates["1_5"], "legendary fish still harder than minnows")
	ok(rates["3_1"] < rates["1_1"], "tier 3 harder than tier 1 on the same rod")
	ok(rates["5_5"] >= 0.35, "legendary fish are catchable with the best rod (%.2f)" % rates["5_5"])

	# ------------------------------------------------------------------ manager: catch grant, bait use, journal, pools
	var root := Node3D.new()
	root.name = "FakeWorldRoot"
	get_tree().root.add_child(root)
	var fw := FakeWorld.new()
	fw.name = "World"
	root.add_child(fw)
	GameState.new_world("FishTest")
	GameState.profile = {"name": "FishTester", "appearance": {}}
	Inventory.clear()
	Skills.reset()
	var m := FishingManager.new()
	m.name = "Fishing"
	root.add_child(m)
	await get_tree().process_frame
	Inventory.add("fishing_rod_iron", 1)
	Inventory.add("worm", 3)
	ok(m.usable_rod().is_empty(), "iron rod (Fishing 6) not usable at level 1")
	Inventory.add("fishing_rod", 1)
	ok(m.usable_rod().get("id", "") == "fishing_rod", "falls back to the starter rod")
	Skills.add_xp("fishing", Skills.xp_for_level(6))
	ok(int(m.usable_rod().get("tier", 0)) == 3, "iron rod usable at level 6")
	m.equip_bait("worm", false)
	ok(m.equipped_bait() == "worm", "worm equipped")
	var got := []
	m.fish_caught.connect(func(id, size): got.append([id, size]))
	var xp0: int = Skills.xp.fishing
	var info: Dictionary = m.complete_catch("perch", "worm", "", "lake")
	ok(Inventory.count("perch") == 1, "fish granted")
	ok(Inventory.count("worm") == 2, "one worm consumed per catch")
	ok(Skills.xp.fishing > xp0, "fishing xp granted")
	ok(got.size() == 1 and got[0][0] == "perch" and float(got[0][1]) > 0.0, "fish_caught(item_id, size) emitted")
	ok(info.new_species and FishingJournal.count("perch") == 1 and FishingJournal.best("perch") == info.size, "journal recorded + PB")
	m.complete_catch("perch", "worm", "", "lake")
	m.complete_catch("perch", "worm", "", "lake")
	ok(Inventory.count("worm") == 0 and m.equipped_bait() == "", "bait runs out -> fishing without bait")
	ok(FishingJournal.count("perch") == 3 and FishingJournal.total_caught() == 3, "journal counts")
	ok(GameState.profile.fishing.fish.perch.count == 3, "journal saved inside the character profile")
	# pools
	m._host_tick()
	var pools: Dictionary = GameState.world.fishing.pools
	ok(pools.size() == FishingManager.POOL_COUNT, "host spawns %d pools (got %d)" % [FishingManager.POOL_COUNT, pools.size()])
	var all_water := true
	for id in pools:
		var p: Vector3 = m.pool_pos(id)
		if not m.is_deep_water(p.x, p.z, 0.4): all_water = false
	ok(all_water, "pools sit on deep water")
	ok(m.pool_nodes.size() == pools.size(), "pool visuals built")
	# drift is deterministic + bounded
	var pid: String = pools.keys()[0]
	var p0 := m.pool_pos(pid)
	GameState.world.time.minute += 20
	var p1 := m.pool_pos(pid)
	var d: Dictionary = pools[pid]
	var span := Vector2(float(d.ax) - float(d.bx), float(d.az) - float(d.bz)).length()
	ok(p0.distance_to(p1) <= span + 0.01, "pool drifts within its path")
	# cast into a pool
	ok(m.pool_contains(pid, m.pool_pos(pid)) and m.pool_bonus(pid) == 1, "pool contains its centre, bonus 1")
	# P67a: depletion is per player. Each player gets per_player pool catches, then the pool is gone for them only.
	for k in GameState.world.fishing.pools: GameState.world.fishing.pools[k].until = 1.0e12
	var per := int(d.get("per_player", FishingManager.POOL_PER_PLAYER))
	var got_all := true
	for i in per:
		if not m._host_pool_catch(pid): got_all = false
	ok(got_all, "a player lands %d pool catches" % per)
	ok(not m.can_fish_pool(pid), "then the pool is gone for them")
	ok(not m.pool_nodes.has(pid), "...and hidden on their screen")
	ok(not m._host_pool_catch(pid), "host refuses one more from the same player")
	ok(GameState.world.fishing.pools.has(pid) and m._can_fish_pool_as(pid, "Friend"), "others still see and fish it")
	var n := 0
	while not bool(GameState.world.fishing.pools[pid].get("exhausted", false)) and n < 40:
		m._host_pool_catch(pid, "Friend%d" % (n / per))
		n += 1
	var pools_now: Dictionary = GameState.world.fishing.pools
	ok(pools_now.has(pid) and pools_now[pid].exhausted, "when the total runs dry it lingers in its grace window")
	ok(m._host_pool_catch(pid, "Late"), "someone who never fished it still lands one in the grace window")
	ok(not m._host_pool_catch(pid, "Late"), "...but only one")
	var spot_count := m.get_pools().size()
	GameState.world.time.minute += 30
	m._host_tick()
	ok(GameState.world.fishing.pools.has(pid), "still there 30 min (s) into the grace window")
	GameState.world.time.minute += 31
	m._host_tick()
	ok(not GameState.world.fishing.pools.has(pid), "despawns after the ~60 s grace window")
	var ra: Array = GameState.world.fishing.respawn_at
	ok(ra.size() == 1 and float(ra[0]) - m._now() >= 59.0 and float(ra[0]) - m._now() <= 120.0, "respawn timer 1-2 in-game hours, saved in world.fishing.respawn_at")
	ok(m.get_pools().size() == spot_count - 1, "no instant relocation while the respawn timer runs")
	GameState.world.time.minute += 121
	m._host_tick()
	ok(m.get_pools().size() == spot_count and GameState.world.fishing.respawn_at.is_empty(), "pool re-appears elsewhere after the timer")
	# P67b: an expired pool also goes through a respawn timer, then reappears elsewhere (like a node)
	for k in GameState.world.fishing.pools: GameState.world.fishing.pools[k].until = 0.0
	var before: Array = GameState.world.fishing.pools.keys()
	GameState.world.time.minute += 1
	m._host_tick()
	ok(GameState.world.fishing.pools.is_empty() and GameState.world.fishing.respawn_at.size() == before.size(), "expired pools leave and start respawn timers")
	GameState.world.time.minute += int(FishingManager.POOL_RESPAWN_MAX) + 1
	m._host_tick()
	var after: Array = GameState.world.fishing.pools.keys()
	var renewed := true
	for id in before:
		if after.has(id): renewed = false
	ok(renewed and after.size() >= 1, "expired pools relocate (new ids) after their timers")
	# events hook
	var sid := m.spawn_special_pool({"kind": "golden", "pos": Vector3(0, 0, 0), "minutes": 30, "charges": 3})
	ok(sid != "" and GameState.world.fishing.pools[sid].bonus == 2 and GameState.world.fishing.pools[sid].kind == "golden", "spawn_special_pool golden +2")
	ok(m.get_pools().any(func(p): return p.id == sid and p.special), "get_pools lists the special pool")
	m.remove_pool(sid)
	ok(not GameState.world.fishing.pools.has(sid), "remove_pool")
	ok(m.water_kind_at(0, 0) == "lake", "water_kind_at uses World.water_kind_at")
	root.queue_free()
	print("FISHING TESTS: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
