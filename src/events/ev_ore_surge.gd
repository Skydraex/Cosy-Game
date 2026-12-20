extends "res://src/events/event_base.gd"
## Ore Vein Surge: the quarry rumbles and glowing fissures split the ground; rich veins (iron, gold,
## crystal, and a rare starstone heart) heave up out of the earth. Anyone with a pickaxe can mine
## them (4 hits each, any tier). When the last vein is mined everyone who helped gets a co-op bonus.

const GLOW := Color("ffcf7a")
const VEINS := [
	["iron", "res://assets/custom/nodes/ore_iron.glb", "iron_ore", Color("c9d6ff")],
	["gold", "res://assets/custom/nodes/ore_gold.glb", "gold_ore", Color("ffd25e")],
	["crystal", "res://assets/custom/nodes/ore_crystal.glb", "crystal", Color("b59bff")],
]
const HP := 4

var _veins: Array = []     # {root, model, light, inter, mined, kind}

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var c := EvFx.marker("quarry_floor", Layout.QUARRY.center)
	c = EvFx.find_land(rng, c, 18.0, true)
	var pts := []
	var tries := 0
	var n := 5 + mini(3, maxi(1, Net.players.size()) - 1)
	while pts.size() < n and tries < 200:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(2.5, 9.0)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		if not EvFx.is_open_land(x, z): continue
		var ok := true
		for q in pts:
			if Vector2(q[0] - x, q[2] - z).length() < 3.2:
				ok = false
				break
		if ok:
			var kind: String = "crystal" if pts.size() == 0 else ["iron", "gold", "iron", "gold", "crystal"][rng.randi() % 5]
			if pts.size() == 1: kind = "star"
			pts.append([x, EvFx.ground(x, z), z, kind])
	if pts.size() < 3: return {}
	return {"pos": c, "data": {"veins": pts, "hp": {}, "mined": []}}

func build() -> void:
	linger = 5.0
	_fissures()
	var vs: Array = data("veins", [])
	for i in vs.size():
		var v: Array = vs[i]
		var root := Node3D.new()
		root.name = "Vein%d" % i
		add_child(root)
		root.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		var kind := String(v[3])
		var col := _col(kind)
		var m: Node3D
		if kind == "star":
			m = Node3D.new()
			var gem := EvFx.gem(Color("7f95ff"), 0.7)
			for k in 5:
				var c := EvFx.crystal(randf_range(0.8, 1.5), randf_range(0.16, 0.26), gem)
				var a := TAU * k / 5.0
				c.position = Vector3(cos(a) * 0.25, 0, sin(a) * 0.25)
				c.rotation = Vector3(sin(a) * 0.45, randf() * TAU, -cos(a) * 0.45)
				m.add_child(c)
			m.add_child(EvFx.sphere(0.55, EvFx.toon(Color("5d557a")), Vector3(0, 0.1, 0), Vector3(1.3, 0.5, 1.2)))
		else:
			m = EvFx.model_any([_path(kind)], "nature")
			if m == null:
				m = Node3D.new()
				m.add_child(EvFx.sphere(0.7, EvFx.toon(Color("8b8378")), Vector3(0, 0.4, 0), Vector3(1.2, 0.9, 1.0)))
			EvFx.fit_height(m, 1.5)
			EvFx.overlay(m, col, 0.45, 0.22)
		m.name = "Model"
		root.add_child(m)
		root.add_child(EvFx.ground_glow(1.6, Color(col.r, col.g, col.b, 0.4), null, 1.0))
		var l := EvFx.omni(col, 0.9, 6.0, Vector3(0, 1.4, 0))
		root.add_child(l)
		var sp := EvFx.sparkles(col, 10, Vector3(0.6, 0.6, 0.6), 0.2, 0.6)
		sp.position = Vector3(0, 1.1, 0)
		root.add_child(sp)
		var inter := spawn_interact(root.position, _text.bind(i), _mine.bind(i), 2.8, "vein:%d" % i)
		_veins.append({"root": root, "model": m, "light": l, "inter": inter, "mined": false, "kind": kind, "sparkles": sp})
		if fresh():
			m.position.y = -1.6
			var tw := m.create_tween()
			tw.tween_interval(0.25 * i + 0.4)
			tw.tween_callback(func():
				EvFx.burst(self, root.global_position + Vector3(0, 0.3, 0), Color("b59c7c"), 24, 4.0, 0.5)
				EvFx.sfx("rock_break", root.global_position))
			tw.tween_property(m, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := EvFx.title_label("Ore Vein Surge", Color("ffe9b8"), 44)
	t.position = Vector3(0, 4.0, 0)
	add_child(t)
	var steam := EvFx.motes(Color(1.0, 0.85, 0.55, 0.8), 40, 8.0, 0.4, 0.25)
	add_child(steam)
	if fresh():
		EvFx.play("thud", global_position, 6.0, 0.5)
		_rumble()

func _rumble() -> void:
	var cam := get_viewport().get_camera_3d()
	var me := local_player()
	if cam == null or me == null or me.global_position.distance_to(global_position) > 40.0: return
	var tw := cam.create_tween()
	for k in 10:
		tw.tween_property(cam, "v_offset", randf_range(-0.08, 0.08), 0.05)
	tw.tween_property(cam, "v_offset", 0.0, 0.05)

func _fissures() -> void:
	# glowing zig-zag cracks radiating from the centre
	var mat := EvFx.glow(GLOW, 3.0)
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed)
	for k in 6:
		var a := TAU * k / 6.0 + r.randf_range(-0.3, 0.3)
		var p := Vector3.ZERO
		var dir := Vector3(cos(a), 0, sin(a))
		for s in 6:
			var seg := r.randf_range(1.0, 1.8)
			var d := dir.rotated(Vector3.UP, r.randf_range(-0.6, 0.6))
			var q := p + d * seg
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.14 * (1.0 - s / 7.0), 0.05, seg)
			mi.mesh = bm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var mid := (p + q) * 0.5
			var gy := EvFx.ground(global_position.x + mid.x, global_position.z + mid.z, global_position.y) - global_position.y
			mi.position = Vector3(mid.x, gy + 0.03, mid.z)
			mi.rotation.y = atan2(d.x, d.z)
			p = q
	add_child(EvFx.ground_glow(5.0, Color(1.0, 0.7, 0.35, 0.3), null, 1.0))

static func _path(kind: String) -> String:
	for v in VEINS:
		if v[0] == kind: return v[1]
	return ""

static func _col(kind: String) -> Color:
	if kind == "star": return Color("a9b8ff")
	for v in VEINS:
		if v[0] == kind: return v[3]
	return GLOW

func participation_centre() -> Vector3:
	return global_position

func _process(_dt: float) -> void:
	if is_ending: return
	var t := Time.get_ticks_msec() * 0.001
	for v in _veins:
		if v.mined: continue
		v.light.light_energy = 0.8 + sin(t * 2.0 + v.root.position.x) * 0.3

func _text(_player, i: int) -> String:
	if _veins[i].mined: return ""
	var names := {"iron": "Iron Vein", "gold": "Gold Vein", "crystal": "Crystal Vein", "star": "Starstone Heart"}
	if Inventory.best_tool("pickaxe").is_empty():
		return "Mine %s  (needs a Pickaxe)" % names.get(_veins[i].kind, "Vein")
	return "Mine %s" % names.get(_veins[i].kind, "Vein")

func _mine(player, i: int) -> void:
	if Inventory.best_tool("pickaxe").is_empty():
		Events.toast.emit("You need a Pickaxe to mine the surging veins.", "warn")
		EvFx.sfx("fail")
		return
	var held := best_tool_model("pickaxe", "res://assets/custom/tools/pickaxe.glb")
	var guard := 0
	while guard < 16 and not _veins[i].mined and is_instance_valid(player) and not is_ending:
		guard += 1
		var target: Vector3 = _veins[i].root.global_position
		var ok := await swing(player, "pickaxe", target, "2H_Melee_Attack_Chop", held, 0.55, func():
			_hit_fx(i)
			request("hit", [i, maxi(1, tool_tier("pickaxe"))]))
		if not ok or not near(player, target, 4.5):
			break

func _hit_fx(i: int) -> void:
	var v: Dictionary = _veins[i]
	if v.mined: return
	var m: Node3D = v.model
	EvFx.sfx("mine", v.root.global_position)
	EvFx.burst(self, v.root.global_position + Vector3(0, 0.8, 0), _col(v.kind), 14, 3.5, 0.25)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", m.scale * Vector3(1.08, 0.92, 1.08), 0.06)
	tw.tween_property(m, "scale", m.scale, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func on_fx(fx_name: String, args: Array) -> void:
	if fx_name == "hit" and int(args[1]) != Net.my_id():
		_hit_fx(int(args[0]))

func host_request(peer: int, action: String, args: Array) -> void:
	if action != "hit": return
	var i := int(args[0])
	var mined: Array = data("mined", [])
	if i < 0 or i >= _veins.size() or mined.has(i): return
	var hp: Dictionary = data("hp", {}).duplicate()
	var dmg := 1 + (1 if int(args[1]) >= 3 else 0)
	var left := int(hp.get(str(i), HP)) - dmg
	hp[str(i)] = left
	fx("hit", [i, peer])
	if left > 0:
		set_data("hp", hp)
		return
	var m := mined.duplicate()
	m.append(i)
	set_data("mined", m)
	var kind: String = _veins[i].kind
	var items := {}
	match kind:
		"iron": items = {"iron_ore": randi_range(3, 5), "stone": 2}
		"gold": items = {"gold_ore": randi_range(2, 4), "stone": 2}
		"crystal": items = {"crystal": randi_range(2, 3)}
		"star": items = {"starstone_shard": 2, "starsteel_ore": 1}
	grant(peer, {"items": items, "xp": {"mining": 35}})
	if m.size() >= _veins.size():
		complete()

func on_data(key: String, value) -> void:
	if key != "mined": return
	for x in value:
		var i := int(x)
		if i < 0 or i >= _veins.size() or _veins[i].mined: continue
		var v: Dictionary = _veins[i]
		v.mined = true
		v.inter.disable()
		var m: Node3D = v.model
		v.sparkles.emitting = false
		if fresh() and is_inside_tree():
			EvFx.burst(self, v.root.global_position + Vector3(0, 0.8, 0), _col(v.kind), 40, 5.0, 0.35)
			EvFx.sfx("rock_break", v.root.global_position)
			var tw := m.create_tween()
			tw.tween_property(m, "scale", Vector3(0.01, 0.01, 0.01), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(m.queue_free)
			v.light.create_tween().tween_property(v.light, "light_energy", 0.0, 0.8)
		else:
			m.visible = false
			v.light.visible = false

func host_rewards(_peer: int, n: int) -> Dictionary:
	var mult := EvDefs.coop_mult(n)
	var items := {"gold_ore": int(round(2 * mult)), "crystal": 1 + (1 if n >= 3 else 0)}
	return {"items": items, "xp": {"mining": int(40 * mult)}, "note": "The surge settles." if n <= 1 else "Ore Surge bonus - %d miners!" % n, "big": n >= 2}
