extends "res://src/events/event_base.gd"
## Fairy Ring (evening/night, Whisperwood): a ring of glowing mushrooms appears with tiny fairy lights
## circling it. Step inside and dance! Each dance fills the ring's magic; dancing at the same time as
## friends fills it much faster (the bonus grows with simultaneous dancers). When it's full the
## fairies bless everyone who joined: Fairy Dust, Glowcaps and Foraging XP. Little glowcaps around
## the ring can also be picked any time.

const EvBar = preload("res://src/events/ev_bar.gd")
const CAPS := [Color("b07cf0"), Color("6fd6ff"), Color("ff8fd0"), Color("9ff0c8")]
const R := 4.2
const PICKS := 6

var _ring: Node3D
var _fairies: Array = []
var _bar: Node3D
var _glow: MeshInstance3D
var _picks: Array = []     # {node, inter, picked}
var _blessed := false
var _dancing_until: Dictionary = {}   # host: peer -> msec

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var f: Vector3 = Layout.FOREST.center
	var toward := (Layout.VILLAGE - f).normalized()
	var c := EvFx.marker("fairy_glade", f + toward * float(Layout.FOREST.radius) * 0.4)
	# the whole ring and every pickable mushroom must be on walkable dry ground
	var p := EvFx.find_land(rng, c, 16.0, true)
	var picks := []
	for attempt in 12:
		picks = []
		var all_ok := true
		for i in PICKS:
			var a := TAU * i / PICKS + rng.randf_range(-0.2, 0.2)
			var rr := R + rng.randf_range(1.2, 2.6)
			picks.append([cos(a) * rr, sin(a) * rr])
			if not EvFx.is_dry(p.x + cos(a) * rr, p.z + sin(a) * rr, 1.5): all_ok = false
		if all_ok: break
		p = EvFx.find_land(rng, c, 16.0 + attempt * 4.0, true)
	return {"pos": p, "data": {"magic": 0.0, "blessed": false, "picked": [], "picks": picks}}

func build() -> void:
	linger = 7.0
	_glow = EvFx.ground_glow(R + 0.6, Color(0.55, 0.4, 0.95, 0.22), null, 1.0, true)
	add_child(_glow)
	var ring_line := EvFx.ground_glow(R + 0.3, Color(0.75, 0.6, 1.0, 0.45), EvFx.ring_tex(), 1.0, true)
	ring_line.name = "RingLine"
	add_child(ring_line)
	_ring = Node3D.new()
	_ring.name = "Ring"
	add_child(_ring)
	var n := 14
	for i in n:
		var a := TAU * i / n
		var p := Vector3(cos(a) * R, 0, sin(a) * R)
		p.y = EvFx.ground(global_position.x + p.x, global_position.z + p.z, global_position.y) - global_position.y
		var m := _mushroom(CAPS[i % CAPS.size()], randf_range(0.55, 1.0))
		m.position = p
		m.rotation.y = randf() * TAU
		_ring.add_child(m)
		pop_in(m, 0.05 * i, 0.5)
	# fairies: little glowing motes orbiting with tiny trails
	for k in 7:
		var fa := Node3D.new()
		fa.add_child(EvFx.sphere(0.06, EvFx.glow(Color(1, 0.95, 1.0), 4.0)))
		fa.add_child(EvFx.halo(0.6, CAPS[k % CAPS.size()]))
		var tr := EvFx.trail(CAPS[k % CAPS.size()], 24, 0.14, 0.7)
		fa.add_child(tr)
		fa.set_meta("ph", randf() * TAU)
		fa.set_meta("sp", randf_range(0.5, 1.0) * (1 if k % 2 else -1))
		fa.set_meta("r", randf_range(R * 0.4, R * 1.1))
		add_child(fa)
		_fairies.append(fa)
	add_child(EvFx.motes(Color(0.85, 0.7, 1.0), 30, R, 0.8, 0.16))
	add_child(EvFx.omni(Color(0.75, 0.55, 1.0), 2.0, 12.0, Vector3(0, 2.5, 0)))
	_bar = EvBar.new()
	_bar.width = 2.8
	_bar.color = Color("c59bff")
	_bar.position = Vector3(0, 3.2, 0)
	_bar.value = 0.0
	_bar.visible = false
	add_child(_bar)
	var t := EvFx.title_label("Fairy Ring", Color("f3e6ff"), 44)
	t.position = Vector3(0, 3.8, 0)
	add_child(t)
	spawn_interact(Vector3.ZERO, _dance_text, _dance, R + 0.5, "dance")
	var picks: Array = data("picks", [])
	for i in picks.size():
		var pp := Vector3(float(picks[i][0]), 0, float(picks[i][1]))
		pp.y = EvFx.ground(global_position.x + pp.x, global_position.z + pp.z, global_position.y) - global_position.y
		var cap := _mushroom(CAPS[(i + 1) % CAPS.size()], 0.38)
		cap.position = pp
		add_child(cap)
		var inter := spawn_interact(pp, _pick_text.bind(i), _pick.bind(i), 1.9, "glowcap:%d" % i)
		inter.aim_offset = Vector3(0, 0.2, 0)
		_picks.append({"node": cap, "inter": inter, "picked": false})
	if fresh():
		EvFx.play("chime", global_position, -4.0, 1.5)

func _mushroom(col: Color, s: float) -> Node3D:
	var m := Node3D.new()
	var stem := EvFx.toon(Color("fff1dc"), Color("fff1dc"), 0.15)
	m.add_child(EvFx.cylinder(0.11 * s, 0.16 * s, 0.6 * s, stem, Vector3(0, 0.3 * s, 0), 10))
	var cap := EvFx.sphere(0.38 * s, EvFx.toon(col, col, 0.9), Vector3(0, 0.62 * s, 0), Vector3(1.0, 0.62, 1.0))
	m.add_child(cap)
	# glowing gills underneath + white spots on top
	m.add_child(EvFx.cylinder(0.33 * s, 0.33 * s, 0.03, EvFx.glow(col.lightened(0.3), 2.2), Vector3(0, 0.55 * s, 0), 16))
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var sp := EvFx.sphere(0.055 * s, EvFx.glow(Color(1, 1, 1), 1.2), Vector3(cos(a) * 0.22 * s, 0.76 * s, sin(a) * 0.22 * s), Vector3(1, 0.5, 1))
		m.add_child(sp)
	var h := EvFx.halo(1.6 * s, Color(col.r, col.g, col.b, 0.5))
	h.position = Vector3(0, 0.55 * s, 0)
	m.add_child(h)
	return m

func participation_centre() -> Vector3:
	return global_position

func _process(dt: float) -> void:
	if is_ending: return
	var t := Time.get_ticks_msec() * 0.001
	var magic := float(data("magic", 0.0))
	var speed := 1.0 + magic * 2.5 + (4.0 if _blessed else 0.0)
	for f in _fairies:
		var ph: float = float(f.get_meta("ph")) + t * float(f.get_meta("sp")) * speed
		var r: float = f.get_meta("r")
		f.position = Vector3(cos(ph) * r, 1.0 + sin(ph * 2.3) * 0.5 + magic * 1.2, sin(ph) * r)
	var rl := get_node_or_null("RingLine")
	if rl: rl.rotation.y += dt * (0.2 + magic)
	_glow.transparency = 0.35 - magic * 0.35 + sin(t * 2.0) * 0.08
	for c in _ring.get_children():
		c.scale = Vector3.ONE * (1.0 + sin(t * 3.0 + c.position.x) * 0.03 * (1.0 + magic * 3.0))

# ------------------------------------------------------------------ dancing
func _dance_text(player) -> String:
	if _blessed: return ""
	if not near(player, global_position, R): return ""
	return "Dance in the Fairy Ring"

func _dance(player) -> void:
	if _blessed: return
	request("dance")
	var anim := "Dance" if player.has_method("has_animation") and player.has_animation("Dance") else "Cheer"
	await act(player, anim, "", 2.4)

func host_request(peer: int, action: String, args: Array) -> void:
	match action:
		"dance":
			if bool(data("blessed", false)): return
			var now := Time.get_ticks_msec()
			_dancing_until[peer] = now + 3500
			var together := 0
			for k in _dancing_until:
				if int(_dancing_until[k]) > now: together += 1
			# solo: ~7 dances; together the magic swells much faster
			var gain := 0.15 * pow(float(together), 1.35)
			var m := minf(1.0, float(data("magic", 0.0)) + gain)
			fx("dance", [peer, together])
			set_data("magic", m)
			if m >= 1.0:
				set_data("blessed", true)
				complete()
		"pick":
			var i := int(args[0])
			var picked: Array = data("picked", []).duplicate()
			if i < 0 or i >= _picks.size() or picked.has(i): return
			picked.append(i)
			set_data("picked", picked)
			grant(peer, {"items": {"glowcap": randi_range(1, 2)}, "xp": {"foraging": 14}})

func on_fx(fx_name: String, args: Array) -> void:
	if fx_name != "dance": return
	var p := player_of(int(args[0]))
	var at := (p.global_position if p else global_position) + Vector3(0, 1.2, 0)
	var together := int(args[1])
	EvFx.burst(self, at, CAPS[randi() % CAPS.size()], 16 + 8 * together, 2.5, 0.22)
	EvFx.play("twinkle", at, -6.0, 0.9 + 0.1 * together)
	if together >= 2:
		var l := EvFx.title_label("x%d together!" % together, Color("f6e2ff"), 34)
		add_child(l)
		l.global_position = at + Vector3(0, 1.4, 0)
		var tw := l.create_tween()
		tw.tween_property(l, "global_position", l.global_position + Vector3(0, 1.0, 0), 1.2)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 1.2)
		tw.tween_callback(l.queue_free)

func on_data(key: String, value) -> void:
	match key:
		"magic":
			if _bar:
				_bar.set_value(float(value))
				_bar.visible = float(value) > 0.0 and not _blessed
		"blessed":
			if bool(value) and not _blessed:
				_blessed = true
				if _bar: _bar.visible = false
				if fresh() and is_inside_tree():
					EvFx.burst(self, global_position + Vector3(0, 1.5, 0), Color("e6ccff"), 120, 8.0, 0.4)
					EvFx.play("chime", global_position, 0.0, 1.1)
					var beam := EvFx.beacon(Color("c59bff"), 30.0, 4.0)
					add_child(beam)
		"picked":
			for x in value:
				var i := int(x)
				if i < 0 or i >= _picks.size() or _picks[i].picked: continue
				_picks[i].picked = true
				_picks[i].inter.disable()
				var nd: Node3D = _picks[i].node
				if fresh() and is_inside_tree():
					EvFx.burst(self, nd.global_position + Vector3(0, 0.3, 0), CAPS[(i + 1) % CAPS.size()], 14, 2.0, 0.2)
					EvFx.sfx("pickup", nd.global_position)
				nd.visible = false

func _pick_text(_player, i: int) -> String:
	return "" if _picks[i].picked else "Pick Glowcap"

func _pick(player, i: int) -> void:
	if _picks[i].picked: return
	if player.has_method("face_towards"): player.face_towards(_picks[i].node.global_position)
	await act(player, "PickUp")
	request("pick", [i])

func host_rewards(_peer: int, n: int) -> Dictionary:
	if not bool(data("blessed", false)): return {}
	var mult := EvDefs.coop_mult(n)
	return {"items": {"fairy_dust": 1 + (1 if n >= 3 else 0), "glowcap": int(round(2 * mult))}, "xp": {"foraging": int(45 * mult)},
		"note": "The fairies bless you!" if n <= 1 else "The fairies bless all %d dancers!" % n, "big": true}

func reward_on_timeout() -> bool:
	return false
