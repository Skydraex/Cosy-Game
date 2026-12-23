extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
const _CM = preload("res://src/content/content_manager.gd")
## SPEC v19.1 pacing simulation (pure data, no world): one rare family on a map-1-sized valley with 1, 10 and 100
## players wandering. Uses the real placement rule (ContentManager.pick_spot), population target, respawn delay,
## recent-spot rule, relax steps and soft pity from ContentDefs. Reports the time between finds per player and the
## live-population stats.
##   runs at the end of tests/content_v19_test.gd, or alone: smoke_test.tscn -- --script=res://tests/content_rare_sim.gd [--hours=4]
## Player model (tunable below): wander between random points, running 5.5 m/s with a 15 s gathering stop every
## 30 m (≈1.9 m/s effective, "normal gathering"); a rare inside DETECT m is walked to and harvested (12 s).
## DETECT = tonic range (50 m) for players with a tonic, 25 m (sees the glow) without.

const HALF := 190.0
const RUN := 5.5
const STOP_EVERY := 30.0
const STOP_S := 15.0
const HARVEST_S := 12.0
const SIGHT := 25.0
const LAKE := Vector3(-120, 0, 115)
const LAKE_R := 42.0

var rng := RandomNumberGenerator.new()

static func run(_tree = null) -> void:
	var inst = (load("res://tests/content_rare_sim.gd") as GDScript).new()
	inst.main()

func main() -> void:
	var hours := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.substr(8))
	rng.seed = 20261223
	var spots := _spots()
	print("[sim] curated spots: %d (spacing %.0f m, village clear %.0f m)" % [spots.size(), _CD.TUNING.spot_spacing, _CD.TUNING.village_clear])
	for sc in [[1, 1.0], [1, 0.0], [10, 0.5], [100, 0.3]]:
		_run(spots, int(sc[0]), float(sc[1]), hours)

func _spots() -> Array:
	var out: Array = []
	var tries := 0
	while out.size() < int(_CD.TUNING.candidates) and tries < 20000:
		tries += 1
		var p := Vector3(rng.randf_range(-HALF, HALF), 0, rng.randf_range(-HALF, HALF))
		if p.length() < float(_CD.TUNING.village_clear) or p.distance_to(LAKE) < LAKE_R:
			continue
		var bad := false
		for o in out:
			if o.distance_to(p) < 30.0:   # curated list is spread out across the valley
				bad = true
				break
		if not bad:
			out.append(p)
	return out

func _run(spots: Array, n: int, tonic_share: float, hours: float) -> void:
	var T := _CD.TUNING
	var target := _CD.target_live(n)
	var players: Array = []
	for i in n:
		players.append({"pos": Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), "goal": Vector3.ZERO, "busy": 0.0,
			"walked": 0.0, "tonic": rng.randf() < tonic_share, "last": 0.0, "active": 0.0, "finds": [], "cool": 0.0, "chase": -1})
		players[i].goal = _rand_point()
	var slots: Array = []
	for i in _CD.hard_max():
		slots.append({"live": 0, "at": 1.0e18, "spot": -1, "pos": Vector3.INF, "fail": -1.0, "grace": 0.0, "strict_failed": false})
	var recent: Array = []
	var t := 0.0
	var end := hours * 3600.0
	var live_hist := {}
	var min_live := 99
	var pity_spawns := 0
	var floor_hits := 0
	while t < end:
		# ---- population (host tick)
		var live := 0
		for s in slots:
			if s.live == 2 and t >= s.grace:
				s.live = 0
				s.at = t + rng.randf_range(float(T.respawn_min_s), float(T.respawn_max_s))
			if s.live > 0: live += 1
		var queued := 0
		for s0 in slots:
			if s0.live == 0 and s0.at < 1.0e18: queued += 1
		for s0 in slots:
			if live + queued >= target: break
			if s0.live == 0 and s0.at >= 1.0e18:
				s0.at = t
				queued += 1
		var order := range(slots.size())
		order.sort_custom(func(a, b): return slots[a].at < slots[b].at)
		for i in order:
			var s: Dictionary = slots[i]
			if s.live != 0 or live >= target: continue
			if t >= s.at or live == 0:
				if live == 0: floor_hits += 1
				if _spawn(s, slots, spots, players, recent, t, {}):
					live += 1
		live_hist[live] = int(live_hist.get(live, 0)) + 1
		if t > 60.0: min_live = mini(min_live, live)
		# ---- players
		for pi in players.size():
			var p: Dictionary = players[pi]
			if p.busy > 0.0:
				p.busy -= 1.0
				continue
			var det := float(T.tonic_range) if p.tonic else SIGHT
			var best := -1
			var bd := det
			for i in slots.size():
				var s: Dictionary = slots[i]
				if s.live == 1 or (s.live == 2 and not (pi in s.get("who", []))):
					var d: float = _d(p.pos, s.pos)
					if d < bd:
						bd = d
						best = i
			var dest: Vector3 = p.goal if best < 0 else slots[best].pos
			var step := RUN
			var dv: Vector3 = dest - p.pos
			if dv.length() <= step:
				p.pos = dest
				if best >= 0:
					var s2: Dictionary = slots[best]
					if s2.live == 1:
						s2.live = 2
						s2.grace = t + float(T.grace_s)
						s2.who = []
					s2.who.append(pi)
					p.finds.append(t - p.last)
					p.last = t
					p.active = 0.0
					p.busy = HARVEST_S
				else:
					p.goal = _rand_point()
			else:
				p.pos += dv.normalized() * step
				p.walked += step
				p.active += 1.0
				if p.walked >= STOP_EVERY and best < 0:
					p.walked = 0.0
					p.busy = STOP_S
					p.active += STOP_S
			# soft pity once a minute
			if int(t) % 60 == 0 and t >= p.cool and p.active >= float(T.pity_start_s):
				if rng.randf() < _CM.pity_chance(p.active):
					var near := {"pos": p.pos, "min": float(T.pity_near_min), "max": float(T.pity_near_max)}
					var slot := {}
					for s3 in slots:
						if s3.live == 0:
							slot = s3
							break
					if slot.is_empty():
						var far := -1.0
						for s4 in slots:
							if s4.live != 1: continue
							var dm := INF
							for q in players: dm = minf(dm, _d(s4.pos, q.pos))
							if dm >= 150.0 and dm > far:
								far = dm
								slot = s4
					if not slot.is_empty() and _spawn(slot, slots, spots, players, recent, t, near):
						pity_spawns += 1
						p.cool = t + 600.0
		t += 1.0
	# ---- report
	var all: Array = []
	var tonic_iv: Array = []
	var plain_iv: Array = []
	var zero := 0
	for p in players:
		if p.finds.is_empty():
			zero += 1
		for iv in p.finds:
			all.append(iv)
			(tonic_iv if p.tonic else plain_iv).append(iv)
	var lh := []
	for k in [0, 1, 2, 3, 4, 5, 6]:
		if live_hist.has(k): lh.append("%d:%.0f%%" % [k, 100.0 * live_hist[k] / maxf(1.0, end)])
	print("[sim] players=%d tonic=%.0f%% hours=%.0f target=%d | live %s min=%d floor=%d pity_spawns=%d | finds/player/h=%.2f, players with 0 finds=%d"
		% [n, tonic_share * 100.0, hours, target, " ".join(lh), min_live, floor_hits, pity_spawns, all.size() / maxf(1.0, n * hours), zero])
	print("[sim]   with tonic:    %s" % _stats(tonic_iv))
	print("[sim]   without tonic: %s" % _stats(plain_iv))

func _spawn(s: Dictionary, slots: Array, spots: Array, players: Array, recent: Array, t: float, near: Dictionary) -> bool:
	var T := _CD.TUNING
	var others: Array = []
	for o in slots:
		if o != s and o.live > 0: others.append(o.pos)
	var pp: Array = []
	for p in players: pp.append(p.pos)
	if s.fail < 0.0: s.fail = t
	var waited: float = t - s.fail
	var rec: Array = recent.duplicate()
	var clear := float(T.player_clear)
	var zero := true
	for o in slots:
		if o.live > 0: zero = false
	var floor_relax: bool = zero and bool(s.get("strict_failed", false))
	if waited >= float(T.relax_after_s) or floor_relax: rec = [s.spot]
	if waited >= 2.0 * float(T.relax_after_s) or floor_relax: clear = float(T.player_clear_min)
	var i := _CM.pick_spot(spots, others, pp, rec, float(T.family_spacing), clear, rng, near)
	if i < 0:
		if not near.is_empty(): s.fail = -1.0
		s.strict_failed = true
		return false
	s.strict_failed = false
	recent.append(i)
	while recent.size() > int(T.recent_spots): recent.pop_front()
	s.spot = i
	s.pos = spots[i]
	s.live = 1
	s.fail = -1.0
	s.who = []
	return true

func _rand_point() -> Vector3:
	while true:
		var p := Vector3(rng.randf_range(-HALF, HALF), 0, rng.randf_range(-HALF, HALF))
		if p.distance_to(LAKE) > LAKE_R: return p
	return Vector3.ZERO

static func _d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _stats(v: Array) -> String:
	if v.is_empty(): return "no finds"
	var s := v.duplicate()
	s.sort()
	var q := func(f): return float(s[clampi(int(round(f * (s.size() - 1))), 0, s.size() - 1)]) / 60.0
	return "n=%d  p10=%.1f  median=%.1f  p90=%.1f  max=%.1f min between finds" % [s.size(), q.call(0.1), q.call(0.5), q.call(0.9), q.call(1.0)]
