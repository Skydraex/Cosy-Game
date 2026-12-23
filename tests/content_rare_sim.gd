extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
const _CM = preload("res://src/content/content_manager.gd")
## SPEC v19.1 + v31 pacing simulation (pure data, no world): one rare family on the 800 m map 1 with 1, 10 and 100
## players. Uses the real rules: ContentManager.pick_spot, ContentDefs target_live / live_cap, respawn delay, spacing,
## player clearance, recent spots, the floor rule and the tonic assist. Reports finds per 15-min tonic (p10, median)
## for focused tonic players and finds per hour without a tonic.
##   runs at the end of tests/content_v19_test.gd, or alone: smoke_test.tscn -- --script=res://tests/content_rare_sim.gd [--hours=3]
## Player model: wander between random points, running 5.5 m/s with a 15 s gathering stop every 30 m (about 1.9 m/s
## effective); a rare inside DETECT m is walked to and harvested (12 s). DETECT = tonic range with a tonic (the compass
## shows it), 25 m without (sees the glow). Tonic players chain 15-min tonics. Map: 780 m square, a big lake and a pond,
## village (110 m radius) kept clear.

const HALF := 390.0
const RUN := 5.5
const STOP_EVERY := 30.0
const STOP_S := 15.0
const HARVEST_S := 12.0
const SIGHT := 25.0
const LAKES := [[Vector3(-250, 0, 240), 80.0], [Vector3(200, 0, -260), 40.0]]

var rng := RandomNumberGenerator.new()

static func run(_tree = null) -> void:
	var inst = (load("res://tests/content_rare_sim.gd") as GDScript).new()
	inst.main()

func main() -> void:
	var hours := 3.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.substr(8))
	rng.seed = 20261223
	var spots := _spots()
	var T: Dictionary = _CD.TUNING
	print("[sim] 800 m map: %d curated spots | tonic %d min / %d m | respawn %d-%d s | spacing %d m | clear %d m | assist after %d s, %d-%d m ahead"
		% [spots.size(), int(T.tonic_seconds / 60.0), int(T.tonic_range), int(T.respawn_min_s), int(T.respawn_max_s),
		int(T.family_spacing), int(T.player_clear), int(T.assist_after_s), int(T.assist_min), int(T.assist_max)])
	for sc in [[1, 1.0], [1, 0.0], [10, 0.5], [100, 0.3]]:
		_run(spots, int(sc[0]), float(sc[1]), hours if int(sc[0]) > 1 else hours * 3.0)

func _land(p: Vector3) -> bool:
	for l in LAKES:
		if _d(p, l[0]) < float(l[1]):
			return false
	return true

func _spots() -> Array:
	var out: Array = []
	var tries := 0
	while out.size() < 260 and tries < 100000:
		tries += 1
		var p := Vector3(rng.randf_range(-HALF, HALF), 0, rng.randf_range(-HALF, HALF))
		if p.length() < 110.0 or not _land(p):
			continue
		var bad := false
		for o in out:
			if _d(o, p) < 22.0:
				bad = true
				break
		if not bad:
			out.append(p)
	return out

func _rand_point() -> Vector3:
	while true:
		var p := Vector3(rng.randf_range(-HALF, HALF), 0, rng.randf_range(-HALF, HALF))
		if _land(p):
			return p
	return Vector3.ZERO

func _run(spots: Array, n: int, tonic_share: float, hours: float) -> void:
	var T: Dictionary = _CD.TUNING
	var target: int = _CD.target_live(n)
	var cap: int = _CD.live_cap(n)
	var players: Array = []
	for i in n:
		players.append({"pos": Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), "goal": _rand_point(), "busy": 0.0,
			"walked": 0.0, "tonic": rng.randf() < tonic_share, "finds": 0, "win_start": 0.0, "win_finds": 0, "wins": [], "last_find": 0.0})
	var rares: Array = []      # {pos, live (1 ready, 2 window), grace, who}
	var pending: Array = []    # replacement due times
	var recent: Array = []
	var assists := 0
	var t := 0.0
	var end := hours * 3600.0
	for k in target:
		_spawn(rares, spots, players, recent, {})
	while t < end:
		for r in rares:
			if r.live == 2 and t >= r.grace:
				r.live = 0
				pending.append(t + rng.randf_range(float(T.respawn_min_s), float(T.respawn_max_s)))
		rares = rares.filter(func(r): return r.live > 0)
		pending.sort()
		while not pending.is_empty() and (pending[0] <= t or rares.is_empty()):
			if rares.size() >= target:
				pending.pop_front()
				continue
			if _spawn(rares, spots, players, recent, {}):
				pending.pop_front()
			else:
				break
		while rares.size() + pending.size() < target:
			if not _spawn(rares, spots, players, recent, {}):
				break
		for pi in players.size():
			var p: Dictionary = players[pi]
			if p.tonic and t - p.win_start >= float(T.tonic_seconds):
				p.wins.append(p.win_finds)
				p.win_start = t
				p.win_finds = 0
			if p.busy > 0.0:
				p.busy -= 1.0
				continue
			var det: float = float(T.tonic_range) if p.tonic else SIGHT
			var best := -1
			var bd := det
			for i in rares.size():
				if not (pi in rares[i].who):
					var dd := _d(p.pos, rares[i].pos)
					if dd < bd:
						bd = dd
						best = i
			var dest: Vector3 = p.goal if best < 0 else rares[best].pos
			var dv: Vector3 = dest - p.pos
			dv.y = 0.0
			if dv.length() <= RUN:
				p.pos = dest
				if best >= 0:
					var r: Dictionary = rares[best]
					if r.live == 1:
						r.live = 2
						r.grace = t + 60.0
					r.who.append(pi)
					p.finds += 1
					p.win_finds += 1
					p.last_find = t
					p.busy = HARVEST_S
				else:
					p.goal = _rand_point()
			else:
				p.pos += dv.normalized() * RUN
				p.walked += RUN
				if p.walked >= STOP_EVERY and best < 0:
					p.walked = 0.0
					p.busy = STOP_S
			# tonic assist (same rule as ContentManager._assist_poll / host_assist)
			if p.tonic and int(t) % int(T.assist_poll_s) == 0 and p.win_finds < int(T.assist_min_finds) \
					and t - maxf(p.win_start, p.last_find) >= float(T.assist_after_s) and rares.size() < cap:
				var near_one := false
				for r2 in rares:
					if r2.live == 1 and not (pi in r2.who) and _d(r2.pos, p.pos) <= float(T.assist_max):
						near_one = true
				if not near_one:
					var g: Vector3 = p.goal - p.pos
					var near := {"pos": p.pos, "min": float(T.assist_min), "max": float(T.assist_max), "dir": g,
						"cone": float(T.assist_cone_deg), "spacing": float(T.assist_spacing)}
					if _spawn(rares, spots, players, recent, near):
						assists += 1
		t += 1.0
	var wins: Array = []
	var plain: Array = []
	for p in players:
		if p.tonic:
			wins.append_array(p.wins)
		else:
			plain.append(float(p.finds) / hours)
	wins.sort()
	plain.sort()
	print("[sim] players=%d tonic=%.0f%% hours=%.0f target=%d cap=%d assists=%d" % [n, tonic_share * 100.0, hours, target, cap, assists])
	if not wins.is_empty():
		print("[sim]   finds per 15-min tonic: p10=%d median=%d max=%d (windows=%d)" % [_q(wins, 0.1), _q(wins, 0.5), int(wins[-1]), wins.size()])
	if not plain.is_empty():
		print("[sim]   finds per hour without a tonic: p10=%.2f median=%.2f" % [_qf(plain, 0.1), _qf(plain, 0.5)])

func _spawn(rares: Array, spots: Array, players: Array, recent: Array, near: Dictionary) -> bool:
	var T: Dictionary = _CD.TUNING
	var others: Array = []
	for r in rares:
		others.append(r.pos)
	var pp: Array = []
	for p in players:
		pp.append(p.pos)
	var spacing := float(near.get("spacing", T.family_spacing))
	var i: int = _CM.pick_spot(spots, others, pp, recent, spacing, float(T.player_clear), rng, near)
	if i < 0:
		i = _CM.pick_spot(spots, others, pp, [], spacing * 0.5, float(T.player_clear_min), rng, near)
	if i < 0 and not near.is_empty():
		i = _CM.pick_spot(spots, [], pp, [], 0.0, float(T.player_clear_min), rng, near)
	if i < 0 and near.has("dir"):
		var n2 := near.duplicate()
		n2.erase("dir")
		i = _CM.pick_spot(spots, [], pp, [], 0.0, float(T.player_clear_min), rng, n2)
	if i < 0:
		return false
	recent.append(i)
	while recent.size() > 6:
		recent.pop_front()
	rares.append({"pos": spots[i], "live": 1, "grace": 0.0, "who": []})
	return true

static func _d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _q(v: Array, f: float) -> int:
	return int(v[clampi(int(round(f * (v.size() - 1))), 0, v.size() - 1)])

static func _qf(v: Array, f: float) -> float:
	return float(v[clampi(int(round(f * (v.size() - 1))), 0, v.size() - 1)])
