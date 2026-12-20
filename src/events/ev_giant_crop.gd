extends "res://src/events/event_base.gd"
## Giant Crop (dawn): one planted crop on somebody's farm grew ENORMOUS overnight. Anyone can help
## heave it out (several pulls; more pulls needed with more players online, but everyone shares the
## haul). When it pops, a shower of produce flies out: every helper gets a big stack of that crop and
## its seeds; the plot owner and co-op helpers get a Prize Ribbon.
## Farm: GameState.world.events.giant = {"<pid>:<x,z>": uid} marks the tile so Farm may hide the
## normal crop under the giant one (optional; the giant model covers it anyway).

const CROP_DIR := "res://assets/custom/crops/"
const SIZE := 3.2

var _giant: Node3D
var _bar: Node3D
var _popped := false

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var cands := []
	var plots: Dictionary = GameState.world.get("plots", {})
	for pid in plots:
		var p: Dictionary = plots[pid]
		if String(p.get("owner", "")) == "": continue
		for k in p.get("tiles", {}):
			var t: Dictionary = p.tiles[k]
			if String(t.get("crop", "")) != "":
				cands.append([int(pid), String(k), String(t.crop), String(p.owner)])
	if cands.is_empty(): return {}
	var c: Array = cands[rng.randi() % cands.size()]
	var xz := String(c[1]).split(",")
	var pos := Layout.tile_center(int(c[0]), int(xz[0]), int(xz[1]))
	pos = EvFx.grounded(pos)
	var hp := 5 + 3 * maxi(1, Net.players.size())
	return {"pos": pos, "data": {"pid": c[0], "tile": c[1], "crop": c[2], "owner": c[3], "hp": hp, "max_hp": hp, "popped": false}}

func build() -> void:
	linger = 6.0
	var evs: Dictionary = GameState.world.get("events", {})
	if not evs.has("giant"): evs["giant"] = {}
	evs.giant["%d:%s" % [int(data("pid", 0)), String(data("tile", ""))]] = uid
	var crop := String(data("crop", "pumpkin"))
	_giant = Node3D.new()
	_giant.name = "Giant"
	add_child(_giant)
	var m := EvFx.model_any([CROP_DIR + crop + "_stage3.glb", CROP_DIR + crop + "_item.glb"], "soft")
	if m == null:
		m = Node3D.new()
		m.add_child(EvFx.sphere(0.45, EvFx.toon(Color("f29a3a")), Vector3(0, 0.4, 0), Vector3(1.2, 0.85, 1.2)))
	_giant.add_child(m)
	var b := EvFx.aabb_of(m)
	# giant = about 2.8 m tall, but never wider than ~5.5 m (leafy crops)
	var k := 2.8 / maxf(b.size.y, 0.05)
	k = minf(k, 5.5 / maxf(maxf(b.size.x, b.size.z), 0.05))
	m.scale = Vector3.ONE * k
	EvFx.overlay(m, Color(1.0, 0.95, 0.75), 0.12, 0.08)
	# blue-ribbon rosette staked in front + glowy soil mound
	add_child(EvFx.sphere(1.3, EvFx.toon(Color("6b4a33")), Vector3(0, -0.15, 0), Vector3(1.4, 0.3, 1.4)))
	add_child(EvFx.ground_glow(3.2, Color(0.85, 1.0, 0.5, 0.4), null, 1.0))
	var ring := EvFx.ground_glow(2.6, Color(1.0, 0.95, 0.6, 0.5), EvFx.ring_tex(), 1.0)
	ring.name = "Ring"
	add_child(ring)
	_rosette(Vector3(1.6, 0, 1.4))
	var sp := EvFx.sparkles(Color(1.0, 0.95, 0.6), 22, Vector3(1.6, 1.4, 1.6), 0.25, 0.5)
	sp.position = Vector3(0, 1.6, 0)
	add_child(sp)
	add_child(EvFx.omni(Color(1.0, 0.92, 0.6), 1.4, 9.0, Vector3(0, 3.0, 0)))
	_bar = preload("res://src/events/ev_bar.gd").new()
	_bar.width = 2.4
	_bar.color = Color("f3bb45")
	_bar.position = Vector3(0, SIZE + 0.6, 0)
	_bar.value = 0.0
	_bar.visible = false
	add_child(_bar)
	var name_ := ItemDB.display_name(crop) if ItemDB.has(crop) else crop.capitalize()
	var t := EvFx.title_label("Giant %s!" % name_, Color("fff3c9"), 44)
	t.position = Vector3(0, SIZE + 1.3, 0)
	add_child(t)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = SIZE * 0.4
	cs.shape = sph
	cs.position.y = SIZE * 0.35
	body.add_child(cs)
	body.name = "Body"
	add_child(body)
	for i in 3:
		var a := TAU * i / 3.0 + 0.3
		spawn_interact(Vector3(cos(a), 0, sin(a)) * 1.5, _text, _heave, 2.8, "giant")
	if fresh():
		_giant.scale = Vector3(0.3, 0.3, 0.3)
		var tw := _giant.create_tween()
		tw.tween_property(_giant, "scale", Vector3(1.1, 0.92, 1.1), 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_giant, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _rosette(at: Vector3) -> void:
	var r := Node3D.new()
	r.position = at
	add_child(r)
	r.add_child(EvFx.cylinder(0.03, 0.03, 1.0, EvFx.toon(Color("8a5a35")), Vector3(0, 0.5, 0)))
	var face := Node3D.new()
	face.position = Vector3(0, 1.05, 0)
	face.rotation.x = PI / 2
	r.add_child(face)
	face.add_child(EvFx.cylinder(0.2, 0.2, 0.04, EvFx.toon(Color("3f88b4"))))
	face.add_child(EvFx.cylinder(0.12, 0.12, 0.06, EvFx.toon(Color("f3bb45"))))
	for s in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.32, 0.02)
		tail.mesh = bm
		tail.material_override = EvFx.toon(Color("3f88b4"))
		tail.position = Vector3(0.06 * s, 0.82, 0.03)
		tail.rotation.z = 0.25 * s
		r.add_child(tail)

func _process(dt: float) -> void:
	if is_ending or _popped: return
	var t := Time.get_ticks_msec() * 0.001
	_giant.rotation.z = sin(t * 1.2) * 0.02
	var ring := get_node_or_null("Ring")
	if ring: ring.rotation.y += dt * 0.4

func participation_centre() -> Vector3:
	return global_position

func _text(_player) -> String:
	if _popped: return ""
	return "Heave the Giant %s" % (ItemDB.display_name(String(data("crop", ""))) if ItemDB.has(String(data("crop", ""))) else "Crop")

func _heave(player) -> void:
	var guard := 0
	while guard < 30 and not _popped and is_instance_valid(player) and not is_ending:
		guard += 1
		if player.has_method("face_towards"): player.face_towards(global_position)
		var t0 := Time.get_ticks_msec()
		get_tree().create_timer(0.55).timeout.connect(func():
			if not _popped and is_instance_valid(self):
				_wobble()
				request("pull"))
		await act(player, "2H_Melee_Attack_Slice", "")
		if (Time.get_ticks_msec() - t0) / 1000.0 < 0.5 or not near(player, global_position, 4.5):
			break

func _wobble() -> void:
	EvFx.sfx("rustle", global_position)
	EvFx.burst(self, global_position + Vector3(0, 0.3, 0), Color("a57a52"), 14, 3.0, 0.3)
	var tw := _giant.create_tween()
	tw.tween_property(_giant, "scale", Vector3(0.92, 1.12, 0.92), 0.08)
	tw.tween_property(_giant, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func on_fx(fx_name: String, args: Array) -> void:
	if fx_name == "pull" and int(args[0]) != Net.my_id():
		_wobble()

func host_request(peer: int, action: String, _args: Array) -> void:
	if action != "pull" or bool(data("popped", false)): return
	var hp := int(data("hp", 1)) - 1
	fx("pull", [peer])
	if hp <= 0:
		set_data("hp", 0)
		set_data("popped", true)
		complete()
	else:
		set_data("hp", hp)

func on_data(key: String, value) -> void:
	match key:
		"hp":
			if _bar:
				var f := 1.0 - float(value) / maxf(1.0, float(data("max_hp", 1)))
				_bar.set_value(f)
				_bar.visible = f > 0.0 and not _popped
		"popped":
			if bool(value) and not _popped:
				_pop(fresh() and is_inside_tree())

func _pop(animate: bool) -> void:
	_popped = true
	for n in find_children("*", "", true, false):
		if n.has_method("disable"): n.disable()
	var body := get_node_or_null("Body")
	if body: body.queue_free()
	if _bar: _bar.visible = false
	if not animate:
		_giant.visible = false
		return
	var at := global_position + Vector3(0, SIZE * 0.4, 0)
	var tw := _giant.create_tween()
	tw.tween_property(_giant, "position:y", 1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_giant, "scale", Vector3(1.25, 0.8, 1.25), 0.12)
	tw.tween_property(_giant, "scale", Vector3(0.01, 0.01, 0.01), 0.18)
	await tw.finished
	EvFx.play("pop", at, 4.0, 0.6)
	EvFx.sfx("level", at)
	EvFx.burst(self, at, Color(1.0, 0.85, 0.4), 70, 7.0, 0.4)
	EvFx.burst(self, at, Color("9fe08a"), 40, 5.0, 0.35)
	# a fountain of produce
	var crop := String(data("crop", "pumpkin"))
	for i in 14:
		var it := EvFx.model_any([CROP_DIR + crop + "_item.glb"], "soft")
		if it == null:
			it = EvFx.sphere(0.2, EvFx.toon(Color("f29a3a")))
		else:
			EvFx.fit_height(it, 0.45)
		add_child(it)
		it.global_position = at
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.5, 4.0)
		var h := randf_range(2.0, 4.0)
		var land_y := 0.0
		var tw2 := it.create_tween()
		tw2.tween_method(func(k: float):
			it.position = Vector3(dir.x * k, lerpf(SIZE * 0.4, land_y, k) + sin(k * PI) * h, dir.z * k)
			it.rotation = Vector3(k * 6.0, k * 3.0, 0), 0.0, 1.0, randf_range(0.8, 1.2))
		tw2.tween_interval(1.5)
		tw2.tween_property(it, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
		tw2.tween_callback(it.queue_free)

func host_rewards(peer: int, n: int) -> Dictionary:
	if not bool(data("popped", false)): return {}
	var mult := EvDefs.coop_mult(n)
	var crop := String(data("crop", ""))
	var items := {}
	if ItemDB.has(crop): items[crop] = int(round(8 * mult))
	if ItemDB.has("seed_" + crop): items["seed_" + crop] = 3
	var owner := String(data("owner", ""))
	if n >= 2 or Net.player_name(peer) == owner or (peer == Net.my_id() and String(GameState.profile.get("name", "")) == owner):
		items["prize_ribbon"] = 1
	return {"items": items, "xp": {"farming": int(50 * mult)}, "note": "What a whopper!" if n <= 1 else "Giant harvest shared by %d farmers!" % n, "big": true}

func reward_on_timeout() -> bool:
	return false

func ending() -> void:
	var evs: Dictionary = GameState.world.get("events", {})
	if evs.has("giant"):
		evs.giant.erase("%d:%s" % [int(data("pid", 0)), String(data("tile", ""))])
	await super.ending()
