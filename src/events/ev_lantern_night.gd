extends "res://src/events/event_base.gd"
## Lantern Night (every 7th day, evening): the plaza is strung with warm lights and paper lanterns,
## villagers gather (NPC team: listen for event_started("lantern_night") and route villagers to the
## "lantern_gathering" spot), sky lanterns drift up all evening.
##  * "Release a Sky Lantern" (once each): your own lantern rises with a little wish - everyone sees it.
##  * "Gift Exchange" basket (once each): the more friends bring gifts, the better everyone's gift.
## At the end every participant gets Lantern Charms + coins scaled by co-op.

const WARM := Color("ffb35c")
const PAPER := [Color("ff9d5c"), Color("ffcf6a"), Color("ff8fa3"), Color("ffe8a3"), Color("f7a6ff")]
const POLES := 8
const RING_R := 11.0
const WISHES := ["a gentle harvest", "good friends", "a rare fish", "sunny mornings", "a cosy home", "a starry night",
	"sweet strawberries", "a lucky year", "warm bread", "new adventures"]

var _sky: Array = []          # ambient rising lanterns
var _spawn_t := 0.0
var _basket: Node3D
var _released_local := false
var _gifted_local := false

static func pick(_rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var p := EvFx.marker("lantern_gathering", EvFx.marker("great_hearth", EvFx.marker("plaza_centre", Vector3(0, 0, 2))))
	return {"pos": EvFx.grounded(p), "data": {"released": 0, "gifts": {}, "wishes": []}}

func build() -> void:
	linger = 4.0
	var wood := EvFx.toon(Color("8a5a35"))
	var trim := EvFx.toon(Color("f3c35a"))
	var tops := []
	for i in POLES:
		var a := TAU * i / POLES + PI / POLES
		var base := Vector3(cos(a) * RING_R, 0, sin(a) * RING_R)
		var gy := EvFx.ground(global_position.x + base.x, global_position.z + base.z, global_position.y) - global_position.y
		var pole := Node3D.new()
		pole.position = base + Vector3(0, gy, 0)
		add_child(pole)
		pole.add_child(EvFx.cylinder(0.07, 0.1, 4.2, wood, Vector3(0, 2.1, 0), 8))
		pole.add_child(EvFx.sphere(0.14, trim, Vector3(0, 4.25, 0)))
		# a hanging paper lantern on each pole
		var hang := _paper_lantern(PAPER[i % PAPER.size()], 0.32)
		hang.position = Vector3(0.0, 3.55, 0.0)
		pole.add_child(hang)
		pop_in(pole, 0.06 * i, 0.5)
		tops.append(pole.position + Vector3(0, 4.1, 0))
	# strings of fairy lights between poles and up to a centre mast
	for i in POLES:
		_string(tops[i], tops[(i + 1) % POLES], 9, 0.9)
	var mast_top := Vector3(0, 6.2, 0)
	add_child(EvFx.cylinder(0.09, 0.12, 6.3, wood, Vector3(0, 3.15, 0), 8))
	add_child(EvFx.sphere(0.2, EvFx.glow(Color("ffe39a"), 3.0), mast_top + Vector3(0, 0.15, 0)))
	for i in POLES:
		_string(mast_top, tops[i], 10, 1.3)
	# warm pools of light
	add_child(EvFx.omni(WARM, 2.2, 20.0, Vector3(0, 5.0, 0)))
	for i in 4:
		var a := TAU * i / 4.0
		add_child(EvFx.omni(Color("ffc07a"), 1.2, 10.0, Vector3(cos(a) * 8.0, 3.5, sin(a) * 8.0)))
	add_child(EvFx.ground_glow(RING_R + 2.0, Color(1.0, 0.7, 0.35, 0.22), null, 1.0, true))
	add_child(EvFx.motes(Color(1.0, 0.8, 0.45), 30, RING_R * 0.8, 2.0, 0.16))
	_build_basket()
	spawn_interact(Vector3(2.2, 0, 0), _release_text, _release, 6.0, "release")
	var t := EvFx.title_label("Lantern Night", Color("ffe9c2"), 56)
	t.position = Vector3(0, 7.2, 0)
	add_child(t)
	# start the sky already sprinkled with lanterns
	for k in 18:
		_spawn_sky_lantern(randf_range(0.0, 0.9))

func _paper_lantern(col: Color, r: float) -> Node3D:
	var n := Node3D.new()
	var paper := EvFx.glow(col, 1.8)
	n.add_child(EvFx.sphere(r, paper, Vector3.ZERO, Vector3(1.0, 1.15, 1.0)))
	var cap := EvFx.toon(Color("7a4a2a"))
	n.add_child(EvFx.cylinder(r * 0.45, r * 0.55, r * 0.18, cap, Vector3(0, r * 1.12, 0)))
	n.add_child(EvFx.cylinder(r * 0.5, r * 0.4, r * 0.14, cap, Vector3(0, -r * 1.1, 0)))
	for k in 4:
		var rib := EvFx.torus(r * 0.97, r * 1.02, EvFx.toon(col.darkened(0.25)))
		rib.rotation = Vector3(PI / 2, TAU * k / 8.0, 0)
		rib.scale = Vector3(1, 1, 1.15)
		n.add_child(rib)
	n.add_child(EvFx.halo(r * 5.0, Color(col.r, col.g * 0.85, col.b * 0.6, 0.55)))
	return n

func _string(a: Vector3, b: Vector3, bulbs: int, sag: float) -> void:
	var wire := EvFx.toon(Color("4a3426"))
	var prev := a
	var steps := bulbs + 1
	for i in range(1, steps + 1):
		var k := float(i) / steps
		var p := a.lerp(b, k) + Vector3(0, -sin(k * PI) * sag, 0)
		var seg := prev.distance_to(p)
		var w := EvFx.cylinder(0.012, 0.012, seg, wire, (prev + p) * 0.5, 4)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
		var dir := (p - prev).normalized()
		if absf(dir.dot(Vector3.UP)) < 0.999:
			w.look_at(global_position + (prev + p) * 0.5 + dir, Vector3.UP)
			w.rotate_object_local(Vector3.RIGHT, PI / 2)
		if i < steps:
			var col: Color = PAPER[(i + bulbs) % PAPER.size()]
			var bulb := EvFx.sphere(0.07, EvFx.glow(col.lightened(0.3), 3.0), p + Vector3(0, -0.08, 0))
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bulb)
			var h := EvFx.halo(0.5, Color(col.r, col.g, col.b, 0.5))
			h.position = p + Vector3(0, -0.08, 0)
			add_child(h)
		prev = p

func _build_basket() -> void:
	_basket = Node3D.new()
	_basket.name = "Basket"
	_basket.position = Vector3(-2.4, 0, 0.6)
	add_child(_basket)
	var wicker := EvFx.toon(Color("c99a5b"))
	var wick_d := EvFx.toon(Color("a8783f"))
	_basket.add_child(EvFx.cylinder(0.75, 0.55, 0.6, wicker, Vector3(0, 0.3, 0), 18))
	_basket.add_child(EvFx.torus(0.68, 0.8, wick_d, Vector3(0, 0.6, 0)))
	var handle := EvFx.torus(0.66, 0.73, wick_d, Vector3(0, 0.62, 0))
	handle.rotation.x = PI / 2
	handle.scale = Vector3(1, 1, 1.3)
	_basket.add_child(handle)
	# wrapped gifts with ribbons peeking out
	var cols := [Color("e2725b"), Color("6fb6dc"), Color("9fd36a"), Color("b59bff"), Color("ffd25e")]
	for k in 5:
		var g := Node3D.new()
		var a := TAU * k / 5.0
		g.position = Vector3(cos(a) * 0.32, 0.62 + (0.1 if k % 2 else 0.0), sin(a) * 0.32)
		g.rotation = Vector3(0.2 * sin(a), a, 0.2 * cos(a))
		_basket.add_child(g)
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.34, 0.3, 0.34)
		box.mesh = bm
		box.material_override = EvFx.toon(cols[k])
		g.add_child(box)
		var rib := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.36, 0.32, 0.07)
		rib.mesh = rm
		rib.material_override = EvFx.toon(Color("fff1d8"))
		g.add_child(rib)
		g.add_child(EvFx.sphere(0.07, EvFx.toon(Color("fff1d8")), Vector3(0, 0.17, 0), Vector3(1.4, 0.7, 1.0)))
	var sp := EvFx.sparkles(Color(1.0, 0.85, 0.5), 10, Vector3(0.6, 0.4, 0.6), 0.18, 0.4)
	sp.position = Vector3(0, 1.0, 0)
	_basket.add_child(sp)
	var lbl := EvFx.title_label("Gift Exchange", Color("fff3d9"), 30)
	lbl.position = Vector3(0, 1.7, 0)
	_basket.add_child(lbl)
	spawn_interact(_basket.position, _gift_text, _gift, 2.6, "gift")

func _process(dt: float) -> void:
	if is_ending: return
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(0.8, 1.8)
		_spawn_sky_lantern(0.0)
	var t := Time.get_ticks_msec() * 0.001
	for l in _sky.duplicate():
		if not is_instance_valid(l):
			_sky.erase(l)
			continue
		var sp: float = l.get_meta("v")
		l.position.y += sp * dt
		l.position.x += sin(t * 0.4 + float(l.get_meta("ph"))) * dt * 0.35
		l.position.z += dt * 0.25
		l.rotation.z = sin(t * 0.8 + float(l.get_meta("ph"))) * 0.08
		if l.position.y > 70.0:
			_sky.erase(l)
			l.queue_free()

func _spawn_sky_lantern(progress: float, from := Vector3.INF) -> Node3D:
	var l := _paper_lantern(PAPER[randi() % PAPER.size()], randf_range(0.26, 0.36))
	add_child_glow(l)
	if from == Vector3.INF:
		var a := randf() * TAU
		var r := randf_range(2.0, RING_R + 14.0)
		l.position = Vector3(cos(a) * r, 2.5 + progress * 60.0, sin(a) * r)
	else:
		l.global_position = from
	l.set_meta("v", randf_range(0.9, 1.5))
	l.set_meta("ph", randf() * TAU)
	_sky.append(l)
	return l

func on_started() -> void:
	EvFx.gather_villagers(global_position, [], 4.5, "cheer")
	EvFx.music("festival")

func on_finished() -> void:
	EvFx.release_villagers([])
	EvFx.music_auto()

# ------------------------------------------------------------------ interactions
func _release_text(_player) -> String:
	return "" if _released_local else "Release a Sky Lantern"

func _release(player) -> void:
	if _released_local: return
	_released_local = true
	await act(player, "Spellcast_Raise", "", 1.2)
	request("release")

func _gift_text(_player) -> String:
	return "" if _gifted_local else "Join the Gift Exchange"

func _gift(player) -> void:
	if _gifted_local: return
	_gifted_local = true
	if player.has_method("face_towards"): player.face_towards(_basket.global_position)
	await act(player, "Interact", "", 1.0)
	request("gift")

func host_request(peer: int, action: String, _args: Array) -> void:
	match action:
		"release":
			var wish: String = WISHES[randi() % WISHES.size()]
			fx("lantern", [peer, wish])
			set_data("released", int(data("released", 0)) + 1)
			grant(peer, {"coins": 10})
		"gift":
			var gifts: Dictionary = data("gifts", {}).duplicate()
			if gifts.has(str(peer)): return
			gifts[str(peer)] = true
			set_data("gifts", gifts)
			var n := maxi(participants(), gifts.size())
			var mult := EvDefs.coop_mult(n)
			var pool := EvDefs.existing(["berry_pie", "pumpkin_soup", "veggie_stew", "sky_lantern", "rainbow_petal", "golden_scale", "crystal", "stardust", "glowcap", "seed_strawberry", "seed_pumpkin"])
			var items := {"lantern_charm": 1}
			for k in clampi(n, 1, 4):
				var it: String = pool[randi() % pool.size()]
				items[it] = int(items.get(it, 0)) + 1
			grant(peer, {"items": items, "coins": int(25 * mult), "note": "A gift from the basket!" if n <= 1 else "Gift Exchange with %d friends - lovely gifts!" % n, "big": true})
			fx("gift", [peer])

func on_fx(fx_name: String, args: Array) -> void:
	var p := player_of(int(args[0]))
	match fx_name:
		"lantern":
			var from := (p.global_position if p else global_position) + Vector3(0, 2.2, 0)
			var l := _spawn_sky_lantern(0.0, from)
			l.scale = Vector3(1.6, 1.6, 1.6)
			l.set_meta("v", 1.1)
			var who := Net.player_name(int(args[0])) if Net.players.has(int(args[0])) else "You"
			var lbl := EvFx.title_label("%s wished for %s" % [who, String(args[1])], Color("fff3d9"), 26)
			lbl.position = Vector3(0, 0.9, 0)
			l.add_child(lbl)
			var tw := lbl.create_tween()
			tw.tween_interval(4.0)
			tw.tween_property(lbl, "modulate:a", 0.0, 1.5)
			EvFx.burst(self, from, WARM, 24, 2.5, 0.25)
			EvFx.play("chime", from, -8.0, 1.2)
		"gift":
			EvFx.burst(self, _basket.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.55), 40, 3.5, 0.3)
			EvFx.play("pop", _basket.global_position)
			var tw2 := _basket.create_tween()
			tw2.tween_property(_basket, "scale", Vector3(1.12, 0.9, 1.12), 0.08)
			tw2.tween_property(_basket, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func host_rewards(_peer: int, n: int) -> Dictionary:
	var mult := EvDefs.coop_mult(n)
	return {"items": {"lantern_charm": 1 + (1 if n >= 3 else 0), "sky_lantern": 1}, "coins": int(40 * mult),
		"note": "What a lovely Lantern Night." if n <= 1 else "Lantern Night with %d friends - magical!" % n, "big": n >= 2}

func ending() -> void:
	for l in _sky:
		if is_instance_valid(l): l.set_meta("v", 3.0)
	await get_tree().create_timer(1.0).timeout
	await super.ending()
