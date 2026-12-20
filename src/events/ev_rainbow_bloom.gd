extends "res://src/events/event_base.gd"
## Rainbow Bloom: after rain (Weather "weather_changed" hook, or a lucky morning) a rainbow arches
## over Sunpatch Meadow and rainbow flowers bloom under it, with butterflies dancing between them.
## Each bloom can be picked once (by anyone): Rainbow Petals, a chance of a Rainbow Rose, Foraging XP.
## Everyone who joined gets a co-op bonus when the rainbow fades (a guaranteed Rose with 2+ players).

const HUES := [Color("ff7a8a"), Color("ffad5c"), Color("ffe066"), Color("8fe08a"), Color("6fcfff"), Color("9f8cff"), Color("e88cff")]
const COUNT := 14
const BUTTERFLY := "res://assets/custom/bugs/butterfly.glb"

var _flowers: Array = []      # {root, inter, picked}
var _flies: Array = []
var _arc: MeshInstance3D

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var c := EvFx.marker("meadow_hill", Layout.MEADOW.center)
	c = EvFx.find_land(rng, c, 10.0, true)
	var pts := []
	var tries := 0
	while pts.size() < COUNT and tries < 300:
		tries += 1
		var p := EvFx.find_land(rng, c, 20.0, true, 4)
		var ok := true
		for q in pts:
			if Vector2(q[0] - p.x, q[2] - p.z).length() < 2.6:
				ok = false
				break
		if ok: pts.append([p.x, p.y, p.z])
	if pts.size() < 5: return {}
	return {"pos": c, "data": {"flowers": pts, "picked": []}}

func build() -> void:
	linger = 4.0
	_build_rainbow()
	var pts: Array = data("flowers", [])
	for i in pts.size():
		var p: Array = pts[i]
		var root := _flower(i)
		add_child(root)
		root.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		pop_in(root, 0.08 * i, 0.7)
		var gl := EvFx.ground_glow(0.9, Color(HUES[i % HUES.size()].r, HUES[i % HUES.size()].g, HUES[i % HUES.size()].b, 0.45))
		root.add_child(gl)
		var inter := spawn_interact(root.position, _text.bind(i), _pick.bind(i), 2.2, "bloom:%d" % i)
		inter.aim_offset = Vector3(0, 0.4, 0)
		_flowers.append({"root": root, "inter": inter, "picked": false})
	# butterflies
	for k in 9:
		var b := EvFx.model_any([BUTTERFLY], "soft")
		if b == null:
			b = _paper_butterfly(HUES[k % HUES.size()])
		else:
			EvFx.fit_height(b, 0.28)
			EvFx.overlay(b, HUES[k % HUES.size()], 0.35, 0.3)
		add_child(b)
		b.set_meta("phase", randf() * TAU)
		b.set_meta("home", randi() % maxi(1, pts.size()))
		b.set_meta("speed", randf_range(0.6, 1.1))
		_flies.append(b)
	var mo := EvFx.motes(Color(1.0, 0.9, 0.95), 30, 14.0, 1.5, 0.2)
	add_child(mo)
	add_child(EvFx.omni(Color(1.0, 0.92, 0.85), 1.0, 22.0, Vector3(0, 4, 0)))

## Where the arc stands (for cameras/tests): far side of the meadow as seen from the village.
func arc_centre() -> Vector3:
	return _arc.global_position if _arc else global_position

func _build_rainbow() -> void:
	var w := EvFx.part("Weather")
	if w and w.has_method("rainbow_visible") and bool(w.rainbow_visible()):
		return   # Weather is already drawing its own arc
	var to_village := (Layout.VILLAGE - global_position)
	to_village.y = 0
	to_village = to_village.normalized() if to_village.length() > 1.0 else Vector3.BACK
	var centre := global_position - to_village * 55.0
	centre.y = global_position.y - 12.0
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var R := 80.0
	var W := 12.0
	var N := 64
	for i in N:
		var a0 := PI * float(i) / N
		var a1 := PI * float(i + 1) / N
		var e0 := _end_fade(float(i) / N)
		var e1 := _end_fade(float(i + 1) / N)
		var v := [
			[Vector3(cos(a0) * (R - W * 0.5), sin(a0) * (R - W * 0.5), 0), Vector2(0, 0), e0],
			[Vector3(cos(a0) * (R + W * 0.5), sin(a0) * (R + W * 0.5), 0), Vector2(1, 0), e0],
			[Vector3(cos(a1) * (R + W * 0.5), sin(a1) * (R + W * 0.5), 0), Vector2(1, 1), e1],
			[Vector3(cos(a1) * (R - W * 0.5), sin(a1) * (R - W * 0.5), 0), Vector2(0, 1), e1],
		]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 1, 1, v[idx][2]))
			st.set_uv(v[idx][1])
			st.add_vertex(v[idx][0])
	st.commit(am)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = EvFx.rainbow_tex()
	m.albedo_color = Color(1, 1, 1, 0.8)
	m.disable_receive_shadows = true
	m.disable_fog = true
	_arc = MeshInstance3D.new()
	_arc.name = "Rainbow"
	_arc.mesh = am
	_arc.material_override = m
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arc)
	_arc.global_position = centre
	_arc.rotation.y = atan2(to_village.x, to_village.z)
	if fresh():
		_arc.scale = Vector3(1, 0.01, 1)
		_arc.create_tween().tween_property(_arc, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static func _end_fade(k: float) -> float:
	return clampf(minf(k, 1.0 - k) * 6.0, 0.0, 1.0)

func _flower(i: int) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) + i * 17
	var root := Node3D.new()
	root.name = "Bloom%d" % i
	var hue: Color = HUES[i % HUES.size()]
	var stem_m := EvFx.toon(Color("5fa847"))
	var h := r.randf_range(0.55, 0.85)
	var stem := EvFx.cylinder(0.025, 0.035, h, stem_m, Vector3(0, h * 0.5, 0), 6)
	stem.rotation.z = r.randf_range(-0.1, 0.1)
	root.add_child(stem)
	for s in [-1.0, 1.0]:
		var leaf := EvFx.sphere(0.12, stem_m, Vector3(0.09 * s, h * 0.35, 0), Vector3(1.3, 0.25, 0.6))
		leaf.rotation.z = -0.5 * s
		root.add_child(leaf)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, h, 0)
	root.add_child(head)
	var petal_m := EvFx.toon(hue.lightened(0.1), hue, 0.35)
	var inner_m := EvFx.toon(hue.lightened(0.45), hue, 0.25)
	for k in 6:
		var a := TAU * k / 6.0
		var p := EvFx.sphere(0.11, petal_m, Vector3(cos(a) * 0.11, 0.02, sin(a) * 0.11), Vector3(1.0, 0.45, 0.7))
		p.rotation = Vector3(0, -a, 0.5)
		head.add_child(p)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var p2 := EvFx.sphere(0.08, inner_m, Vector3(cos(a) * 0.05, 0.08, sin(a) * 0.05), Vector3(0.9, 0.6, 0.6))
		p2.rotation = Vector3(0, -a, 0.9)
		head.add_child(p2)
	head.add_child(EvFx.sphere(0.05, EvFx.glow(Color("fff3b0"), 1.5), Vector3(0, 0.1, 0)))
	var halo := EvFx.halo(0.9, Color(hue.r, hue.g, hue.b, 0.45))
	halo.position = Vector3(0, 0.1, 0)
	head.add_child(halo)
	var sp := EvFx.sparkles(hue.lightened(0.4), 4, Vector3(0.25, 0.25, 0.25), 0.12, 0.3)
	sp.position = Vector3(0, 0.2, 0)
	head.add_child(sp)
	root.rotation.y = r.randf() * TAU
	root.scale = Vector3.ONE * r.randf_range(1.5, 1.9)
	return root

func _paper_butterfly(col: Color) -> Node3D:
	var b := Node3D.new()
	var m := EvFx.toon(col)
	for s in [-1.0, 1.0]:
		var w := Node3D.new()
		w.name = "WingL" if s < 0 else "WingR"
		b.add_child(w)
		w.add_child(EvFx.sphere(0.08, m, Vector3(0.08 * s, 0, 0), Vector3(1.0, 0.1, 1.2)))
	b.add_child(EvFx.capsule(0.015, 0.12, EvFx.toon(Color("4a3426")), Vector3.ZERO))
	return b

func _process(dt: float) -> void:
	if is_ending: return
	var t := Time.get_ticks_msec() * 0.001
	for f in _flowers:
		if f.picked: continue
		var head: Node3D = f.root.get_node("Head")
		head.rotation.z = sin(t * 1.4 + f.root.position.x) * 0.12
		head.rotation.x = cos(t * 1.1 + f.root.position.z) * 0.08
	for b in _flies:
		var home_i: int = b.get_meta("home")
		if home_i >= _flowers.size(): continue
		var home: Vector3 = (_flowers[home_i].root as Node3D).position
		var ph: float = b.get_meta("phase") + t * float(b.get_meta("speed"))
		var pos := home + Vector3(sin(ph) * 1.4, 0.9 + sin(ph * 2.3) * 0.35, sin(ph * 2.0) * 0.8)
		var prev: Vector3 = b.position
		b.position = pos
		var d: Vector3 = pos - prev
		if d.length() > 0.0001:
			b.rotation.y = atan2(d.x, d.z)
		var flap := sin(t * 22.0 + ph) * 0.9
		var wl: Node = b.find_child("WingL", true, false)
		var wr: Node = b.find_child("WingR", true, false)
		if wl: wl.rotation.z = flap
		if wr: wr.rotation.z = -flap
		if randf() < dt * 0.08:
			b.set_meta("home", randi() % _flowers.size())

func _text(_player, i: int) -> String:
	if _flowers[i].picked: return ""
	return "Pick Rainbow Bloom"

func _pick(player, i: int) -> void:
	if _flowers[i].picked: return
	if player.has_method("face_towards"): player.face_towards(_flowers[i].root.global_position)
	await act(player, "PickUp")
	if is_ending: return
	request("pick", [i])

func host_request(peer: int, action: String, args: Array) -> void:
	if action != "pick": return
	var i := int(args[0])
	var picked: Array = data("picked", []).duplicate()
	if i < 0 or i >= _flowers.size() or picked.has(i): return
	picked.append(i)
	set_data("picked", picked)
	var items := {"rainbow_petal": randi_range(2, 3)}
	if randf() < 0.22: items["rainbow_rose"] = 1
	grant(peer, {"items": items, "xp": {"foraging": 18}})
	if picked.size() >= _flowers.size():
		complete()

func on_data(key: String, value) -> void:
	if key != "picked": return
	for i in value:
		var k := int(i)
		if k < 0 or k >= _flowers.size() or _flowers[k].picked: continue
		_flowers[k].picked = true
		_flowers[k].inter.disable()
		var r: Node3D = _flowers[k].root
		if fresh() and is_inside_tree():
			EvFx.burst(self, r.global_position + Vector3(0, 0.7, 0), HUES[k % HUES.size()], 26, 3.0, 0.25)
			EvFx.sfx("pickup", r.global_position)
			EvFx.play("twinkle", r.global_position, -8.0)
			var tw := r.create_tween()
			tw.tween_property(r, "scale", Vector3(0.01, 0.01, 0.01), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(func(): r.visible = false)
		else:
			r.visible = false

func host_rewards(_peer: int, n: int) -> Dictionary:
	var mult := EvDefs.coop_mult(n)
	var items := {"rainbow_petal": int(round(2 * mult))}
	if n >= 2: items["rainbow_rose"] = 1
	return {"items": items, "xp": {"foraging": int(30 * mult)}, "note": "The rainbow fades..." if n <= 1 else "Rainbow Bloom bonus - %d friends under the rainbow!" % n, "big": n >= 2}

func ending() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	if _arc:
		tw.tween_property(_arc, "transparency", 1.0, 2.0)
	tw.tween_interval(0.1)
	for f in _flowers:
		if not f.picked:
			tw.tween_property(f.root, "scale", Vector3(0.01, 0.01, 0.01), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	for b in _flies:
		tw.tween_property(b, "position", b.position + Vector3(randf_range(-6, 6), 8, randf_range(-6, 6)), 2.0)
	await tw.finished
