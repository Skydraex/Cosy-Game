extends "res://src/events/event_base.gd"
## Starfall Shower (night): shooting stars streak across the sky; some land around the valley as
## glowing starstone clusters. Anyone with a pickaxe mines them (3 hits). Each cluster mined gives
## Starstone Shards + Stardust + Mining XP to the miner; everyone who joined gets a Stardust bonus
## scaled by how many friends took part (and Starsteel Ore with 2+).

const SHARD_HP := 3
const STAR_COL := Color("a9b8ff")
const GOLD := Color("ffe39a")

var _shards: Array = []        # per index: {root, crystal, light, inter, landed, mined}
var _streak_t := 0.0
var _land_t := 3.0

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	# a band between the village and Sunpatch Meadow, plus the plots' outskirts
	var centres := [Vector3(45, 0, 40), Layout.MEADOW.center, Vector3(-40, 0, 40), Vector3(30, 0, -40)]
	var c: Vector3 = centres[rng.randi() % centres.size()]
	c = EvFx.marker("starfall_field", c)
	var pts := []
	var tries := 0
	while pts.size() < 14 and tries < 400:
		tries += 1
		var p := EvFx.find_land(rng, c, 48.0, true, 6)
		var ok := true
		for q in pts:
			if Vector2(q[0] - p.x, q[2] - p.z).length() < 7.0:
				ok = false
				break
		if ok: pts.append([p.x, p.y, p.z])
	if pts.size() < 4:
		return {}
	var w := EvFx.part("Weather")
	if w and w.has_method("force_weather"):
		w.force_weather("clear", 170, false)   # a meteor shower needs a clear night
	return {"pos": EvFx.grounded(c), "data": {"shards": pts, "landed": 0, "hp": {}, "mined": []}}

func build() -> void:
	linger = 4.0
	var shards: Array = data("shards", [])
	for i in shards.size():
		_shards.append({"landed": false, "mined": false})

func participation_centre() -> Vector3:
	return global_position

func on_started() -> void:
	if EvFx.has_marker("observatory"):
		EvFx.gather_villagers("observatory", ["orrin"], 2.5, "idle")
	var fl := EvFx.flavour(id)
	var tips: Array = fl.get("tips", [])
	if not tips.is_empty():
		Events.toast.emit(String(tips[randi() % tips.size()]), "info")

func tracker_pos() -> Vector3:
	# point at the nearest unmined landed starstone
	var me := local_player()
	var best := global_position
	var bd := INF
	for i in _shards.size():
		var s: Dictionary = _shards[i]
		if s.landed and not s.mined and s.has("root"):
			var d: float = me.global_position.distance_to(s.root.global_position) if me else 0.0
			if d < bd:
				bd = d
				best = s.root.global_position
	return best

# ------------------------------------------------------------------ data
func on_data(key: String, value) -> void:
	match key:
		"landed":
			var n := int(value)
			for i in mini(n, _shards.size()):
				if not _shards[i].landed:
					_land(i, fresh() and is_inside_tree() and i >= n - 1 and _was_built)
		"mined":
			for i in value:
				_set_mined(int(i))

var _was_built := false
func _process(dt: float) -> void:
	_was_built = true
	if is_ending: return
	# ambient shooting stars around the local player
	_streak_t -= dt
	if _streak_t <= 0.0:
		_streak_t = randf_range(0.25, 0.9)
		_ambient_streak()
	for s in _shards:
		if s.has("crystal") and not s.mined:
			var c: Node3D = s.crystal
			c.rotation.y += dt * 0.25
			var l: OmniLight3D = s.light
			l.light_energy = 1.6 + sin(Time.get_ticks_msec() * 0.003 + c.get_instance_id()) * 0.35

func host_tick(dt: float) -> void:
	var landed := int(data("landed", 0))
	var shards: Array = data("shards", [])
	var target := mini(shards.size(), 6 + 2 * maxi(1, Net.players.size()))
	if landed >= target: return
	_land_t -= dt
	if _land_t <= 0.0:
		_land_t = randf_range(7.0, 14.0) if landed >= 3 else 2.2
		set_data("landed", landed + 1)

# ------------------------------------------------------------------ visuals
func _ambient_streak() -> void:
	var me := local_player()
	var c := me.global_position if me else global_position
	var start := c + Vector3(randf_range(-90, 90), randf_range(55, 85), randf_range(-90, 40))
	var dir := Vector3(randf_range(-1, 1), -0.35, randf_range(0.2, 1)).normalized()
	var head := Node3D.new()
	add_child(head)
	head.global_position = start
	var core := EvFx.halo(1.1, Color(0.85, 0.9, 1.0), EvFx.star_tex(), 1.4)
	head.add_child(core)
	var tr := EvFx.trail(Color(0.75, 0.82, 1.0, 0.9), 26, 0.55, 0.7)
	head.add_child(tr)
	var tw := head.create_tween()
	tw.tween_property(head, "global_position", start + dir * randf_range(35, 60), randf_range(0.9, 1.4))
	tw.parallel().tween_property(core, "scale", Vector3(0.1, 0.1, 0.1), 1.2).set_delay(0.3)
	tw.tween_callback(func(): tr.emitting = false)
	tw.tween_interval(0.8)
	tw.tween_callback(head.queue_free)

func _land(i: int, animate: bool) -> void:
	var s: Dictionary = _shards[i]
	s.landed = true
	var p: Array = data("shards", [])[i]
	var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
	var root := Node3D.new()
	root.name = "Shard%d" % i
	add_child(root)
	root.global_position = at
	s.root = root
	if animate:
		_fall_into(root, at)
	else:
		_make_cluster(root, i, false)

func _fall_into(root: Node3D, at: Vector3) -> void:
	var from := at + Vector3(randf_range(-40, 40), 70, randf_range(-50, -20))
	var head := Node3D.new()
	add_child(head)
	head.global_position = from
	head.add_child(EvFx.halo(3.2, Color(0.9, 0.93, 1.0), EvFx.star_tex(), 1.6))
	head.add_child(EvFx.halo(6.0, Color(0.5, 0.6, 1.0, 0.6), null, 1.0))
	var tr := EvFx.trail(Color(0.7, 0.8, 1.0, 1.0), 90, 1.1, 1.2)
	tr.emission_sphere_radius = 0.4
	head.add_child(tr)
	var gold := EvFx.trail(Color(1.0, 0.85, 0.5, 0.9), 40, 0.6, 0.8)
	head.add_child(gold)
	var light := EvFx.omni(STAR_COL, 3.0, 30.0)
	head.add_child(light)
	EvFx.play("fall", at, -2.0)
	var tw := head.create_tween()
	tw.tween_property(head, "global_position", at + Vector3(0, 0.4, 0), 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_instance_valid(root): return
	tr.emitting = false
	gold.emitting = false
	EvFx.play("thud", at, 0.0)
	EvFx.burst(self, at + Vector3(0, 0.5, 0), STAR_COL, 70, 7.0, 0.45)
	EvFx.burst(self, at + Vector3(0, 0.3, 0), GOLD, 30, 4.0, 0.3)
	var idx := int(String(root.name).substr(5))
	_make_cluster(root, idx, true)
	var l2 := light
	var tw2 := head.create_tween()
	tw2.tween_property(l2, "light_energy", 0.0, 0.8)
	tw2.tween_callback(head.queue_free)
	_shake_camera(at)

func _shake_camera(at: Vector3) -> void:
	var me := local_player()
	if me == null or me.global_position.distance_to(at) > 25.0: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var base := cam.h_offset
	var tw := cam.create_tween()
	for k in 6:
		tw.tween_property(cam, "v_offset", randf_range(-0.12, 0.12) * (1.0 - k / 6.0), 0.04)
	tw.tween_property(cam, "v_offset", 0.0, 0.05)
	cam.h_offset = base

func _make_cluster(root: Node3D, i: int, pop: bool) -> void:
	var s: Dictionary = _shards[i]
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) + i * 31
	# scorched crater + soft glow on the ground
	var crater := EvFx.ground_glow(2.2, Color(0.35, 0.45, 1.0, 0.5), EvFx.ring_tex(), 1.0, true)
	root.add_child(crater)
	var glow := EvFx.ground_glow(3.5, Color(0.45, 0.55, 1.0, 0.3), null, 1.0, true)
	root.add_child(glow)
	# meteorite rock bed (rounded, dusky violet stone)
	var stone := EvFx.toon(Color("4d4863"))
	for k in 5:
		var a := TAU * k / 5.0 + r.randf() * 0.5
		var rr := r.randf_range(0.5, 0.8)
		var b := EvFx.sphere(r.randf_range(0.3, 0.5), stone, Vector3(cos(a) * rr, 0.08, sin(a) * rr), Vector3(1.2, 0.55, 1.0))
		root.add_child(b)
	# crystals
	var cluster := Node3D.new()
	cluster.name = "Crystal"
	root.add_child(cluster)
	var gem := EvFx.gem(Color("7f95ff"), 0.75)
	var gem2 := EvFx.gem(Color("b49cff"), 0.6)
	var main := EvFx.crystal(r.randf_range(1.5, 1.9), 0.3, gem)
	cluster.add_child(main)
	main.rotation = Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.12, 0.12))
	for k in 5:
		var a := TAU * k / 5.0 + r.randf() * 0.6
		var c := EvFx.crystal(r.randf_range(0.6, 1.15), r.randf_range(0.14, 0.22), gem2 if k % 2 else gem)
		c.position = Vector3(cos(a) * 0.38, 0, sin(a) * 0.38)
		c.rotation = Vector3(sin(a) * 0.55, r.randf() * TAU, -cos(a) * 0.55)
		cluster.add_child(c)
	var core := EvFx.halo(1.3, Color(1.0, 0.85, 0.55, 0.45), null, 1.0)
	core.position = Vector3(0, 0.9, 0)
	cluster.add_child(core)
	var light := EvFx.omni(STAR_COL, 1.8, 9.0, Vector3(0, 1.2, 0))
	root.add_child(light)
	var sp := EvFx.sparkles(Color(0.85, 0.88, 1.0), 14, Vector3(0.8, 0.9, 0.8), 0.2, 0.5)
	sp.position = Vector3(0, 1.0, 0)
	root.add_child(sp)
	s.crystal = cluster
	s.light = light
	s.sparkles = sp
	s.glow = glow
	if pop:
		cluster.scale = Vector3(0.05, 0.05, 0.05)
		var tw := cluster.create_tween()
		tw.tween_property(cluster, "scale", Vector3(1.15, 1.15, 1.15), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(cluster, "scale", Vector3.ONE, 0.25)
	var inter := spawn_interact(root.position, _text.bind(i), _mine.bind(i), 2.8, "shard:%d" % i)
	s.inter = inter

func _set_mined(i: int) -> void:
	if i < 0 or i >= _shards.size(): return
	var s: Dictionary = _shards[i]
	if s.mined: return
	s.mined = true
	if s.has("inter"): s.inter.disable()
	if s.has("crystal"):
		var c: Node3D = s.crystal
		var at := c.global_position
		EvFx.burst(self, at + Vector3(0, 0.8, 0), STAR_COL, 50, 5.0, 0.35)
		EvFx.sfx("rock_break", at)
		EvFx.play("twinkle", at)
		var tw := c.create_tween()
		tw.tween_property(c, "scale", Vector3(0.01, 0.01, 0.01), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(c.queue_free)
		s.erase("crystal")
		var l: OmniLight3D = s.light
		l.create_tween().tween_property(l, "light_energy", 0.25, 1.0)
		s.sparkles.amount = 4
		s.glow.create_tween().tween_property(s.glow, "transparency", 0.7, 2.0)

# ------------------------------------------------------------------ interaction
func _text(_player, i: int) -> String:
	var s: Dictionary = _shards[i]
	if s.mined or not s.has("crystal"): return ""
	if Inventory.best_tool("pickaxe").is_empty():
		return "Mine Starstone  (needs a Pickaxe)"
	return "Mine Starstone"

func _mine(player, i: int) -> void:
	if Inventory.best_tool("pickaxe").is_empty():
		Events.toast.emit("You need a Pickaxe to mine starstone.", "warn")
		EvFx.sfx("fail")
		return
	var held := best_tool_model("pickaxe", "res://assets/custom/tools/pickaxe.glb")
	var guard := 0
	while guard < 12 and not _shards[i].mined and is_instance_valid(player) and not is_ending:
		guard += 1
		var target: Vector3 = _shards[i].root.global_position
		var ok := await swing(player, "pickaxe", target, "2H_Melee_Attack_Chop", held, 0.55, func():
			_hit_fx(i)
			request("hit", [i, maxi(1, tool_tier("pickaxe"))]))
		if not ok or not near(player, target, 4.5):
			break

func _hit_fx(i: int) -> void:
	var s: Dictionary = _shards[i]
	if not s.has("crystal"): return
	var c: Node3D = s.crystal
	EvFx.sfx("mine", c.global_position)
	EvFx.burst(self, c.global_position + Vector3(0, 0.9, 0), STAR_COL, 16, 3.5, 0.25)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector3(1.12, 0.88, 1.12), 0.06)
	tw.tween_property(c, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func on_fx(fx_name: String, args: Array) -> void:
	if fx_name == "hit" and int(args[1]) != Net.my_id():
		_hit_fx(int(args[0]))

func host_request(peer: int, action: String, args: Array) -> void:
	if action != "hit": return
	var i := int(args[0])
	var mined: Array = data("mined", [])
	if i < 0 or i >= _shards.size() or mined.has(i) or i >= int(data("landed", 0)): return
	var hp: Dictionary = data("hp", {}).duplicate()
	var dmg := 1 + (1 if int(args[1]) >= 3 else 0)
	var left := int(hp.get(str(i), SHARD_HP)) - dmg
	hp[str(i)] = left
	fx("hit", [i, peer])
	if left > 0:
		set_data("hp", hp)
		return
	var m := mined.duplicate()
	m.append(i)
	set_data("mined", m)
	var shards := 1 + (1 if randf() < 0.35 else 0)
	grant(peer, {"items": {"starstone_shard": shards, "stardust": randi_range(2, 4)}, "xp": {"mining": 30}})

func host_rewards(_peer: int, n: int) -> Dictionary:
	var mult := EvDefs.coop_mult(n)
	var items := {"stardust": int(round(3 * mult))}
	if n >= 2 and ItemDB.has("starsteel_ore"):
		items["starsteel_ore"] = 1 + (1 if n >= 4 else 0)
	var note := "Starfall bonus!" if n <= 1 else "Starfall bonus - %d stargazers together!" % n
	return {"items": items, "xp": {"mining": int(20 * mult)}, "note": note, "big": n >= 2}

func ending() -> void:
	for s in _shards:
		if s.has("root"):
			var r: Node3D = s.root
			r.create_tween().tween_property(r, "scale", Vector3(0.01, 0.01, 0.01), 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(1.1).timeout
