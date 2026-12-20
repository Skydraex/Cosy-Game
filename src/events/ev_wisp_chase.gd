extends "res://src/events/event_base.gd"
## Wisp Chase: a giggling wisp of light waits near the village. Whenever someone gets close it zips
## off to the next spot, leaving a sparkling trail, leading players toward a hidden corner of the
## valley (a secret_* marker when World provides them). At the end it dives into the ground and a
## Wisp Cache appears: every participant may open it once. The cache's haul grows with the number
## of friends who followed the wisp together.

const CYAN := Color("8ff3ff")
const HOPS := 7
const NEAR := 6.5

var _wisp: Node3D
var _core: MeshInstance3D
var _trail: CPUParticles3D
var _light: OmniLight3D
var _cache: Node3D
var _hop_shown := -1
var _moving := false
var _giggle_t := 2.0
var _opened_local := false

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var a := rng.randf() * TAU
	var start := Vector3(cos(a), 0, sin(a)) * (Layout.VILLAGE_RADIUS + 4.0)
	start = EvFx.find_land(rng, start, 5.0, true)
	# destination: a secret place if World has named ones, else somewhere quiet 60-95 m away
	var dest := Vector3.ZERO
	var secrets := ["secret_glade", "secret_waterfall_cave", "secret_sunken_garden", "secret_tunnel_exit", "secret_grove"]
	_shuffle(secrets, rng)
	for s in secrets:
		if EvFx.has_marker(s):
			dest = EvFx.marker(s, Vector3.ZERO)
			break
	if dest == Vector3.ZERO:
		var dir := Vector3(start.x, 0, start.z).normalized()
		dir = dir.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		dest = EvFx.find_land(rng, dir * rng.randf_range(60.0, 95.0), 14.0, true)
	var pts := []
	for i in HOPS:
		var k := float(i) / float(HOPS - 1)
		var p := start.lerp(dest, k)
		if i > 0 and i < HOPS - 1:
			var side := Vector3(-(dest - start).z, 0, (dest - start).x).normalized()
			p += side * rng.randf_range(-9.0, 9.0)
			p = EvFx.find_land(rng, p, 5.0, false, 12)
		else:
			p = EvFx.grounded(p)
		pts.append([p.x, p.y, p.z])
	return {"pos": start, "data": {"path": pts, "hop": 0, "found": false, "opened": {}}}

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _hop_pos(i: int) -> Vector3:
	var path: Array = data("path", [])
	if path.is_empty(): return global_position
	var p: Array = path[clampi(i, 0, path.size() - 1)]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func participation_centre() -> Vector3:
	return _hop_pos(int(data("hop", 0)))

func tracker_pos() -> Vector3:
	if _wisp and is_instance_valid(_wisp) and _wisp.visible:
		return _wisp.global_position
	return _hop_pos(HOPS - 1)

func build() -> void:
	linger = 4.0
	_wisp = Node3D.new()
	_wisp.name = "Wisp"
	add_child(_wisp)
	_core = EvFx.sphere(0.22, EvFx.glow(Color(0.75, 0.98, 1.0), 1.6))
	_wisp.add_child(_core)
	_wisp.add_child(EvFx.halo(0.95, Color(0.45, 0.9, 1.0, 0.6), null, 1.0))
	_wisp.add_child(EvFx.halo(2.0, Color(0.25, 0.6, 1.0, 0.25), null, 1.0))
	# two tiny eyes so it reads as a character
	for sx in [-0.07, 0.07]:
		var eye := EvFx.sphere(0.04, EvFx.toon(Color(0.1, 0.2, 0.3)))
		eye.position = Vector3(sx, 0.04, 0.205)
		eye.scale = Vector3(1, 1.3, 0.6)
		eye.name = "Eye"
		_wisp.add_child(eye)
	# orbiting sparks
	for k in 3:
		var o := Node3D.new()
		o.name = "Orbit%d" % k
		_wisp.add_child(o)
		var s := EvFx.sphere(0.05, EvFx.glow(Color(1, 1, 1), 3.0))
		s.position = Vector3(0.45, 0, 0)
		o.add_child(s)
		o.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	_trail = EvFx.trail(Color(0.6, 1.0, 1.0, 0.95), 50, 0.22, 0.9)
	_trail.emitting = false
	_wisp.add_child(_trail)
	_light = EvFx.omni(CYAN, 1.2, 8.0)
	_wisp.add_child(_light)
	_wisp.global_position = _hop_pos(int(data("hop", 0))) + Vector3(0, 1.5, 0)
	_hop_shown = int(data("hop", 0))
	if fresh():
		_wisp.scale = Vector3(0.01, 0.01, 0.01)
		var tw := _wisp.create_tween()
		tw.tween_property(_wisp, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		EvFx.play("twinkle", _wisp.global_position)

func _process(dt: float) -> void:
	if is_ending or _wisp == null: return
	var t := Time.get_ticks_msec() * 0.001
	for k in 3:
		var o := _wisp.get_node_or_null("Orbit%d" % k)
		if o: o.rotate_object_local(Vector3.UP, dt * (3.0 + k))
	if not _moving and _wisp.visible:
		var base := _hop_pos(_hop_shown) + Vector3(0, 1.5, 0)
		_wisp.global_position = base + Vector3(sin(t * 1.3) * 0.35, sin(t * 2.1) * 0.25, cos(t * 1.7) * 0.35)
		# face the nearest player
		var me := local_player()
		if me:
			var d := me.global_position - _wisp.global_position
			d.y = 0
			if d.length() > 0.1:
				_wisp.rotation.y = lerp_angle(_wisp.rotation.y, atan2(d.x, d.z), dt * 4.0)
		_core.scale = Vector3.ONE * (1.0 + sin(t * 6.0) * 0.08)
		_giggle_t -= dt
		if _giggle_t <= 0.0:
			_giggle_t = randf_range(2.5, 5.0)
			EvFx.play("twinkle", _wisp.global_position, -6.0, randf_range(1.1, 1.5))

func host_tick(_dt: float) -> void:
	if bool(data("found", false)) or _moving: return
	var hop := int(data("hop", 0))
	var at := _hop_pos(hop)
	for pid in Net.player_nodes:
		var p: Node3D = Net.player_nodes[pid]
		if is_instance_valid(p) and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < NEAR:
			add_participant(int(pid))
			if hop + 1 >= HOPS - 1:
				set_data("hop", HOPS - 1)
				set_data("found", true)
				set_remaining(45)
			else:
				set_data("hop", hop + 1)
			return

func on_data(key: String, value) -> void:
	match key:
		"hop":
			var h := int(value)
			if h != _hop_shown:
				_zip_to(h)
		"found":
			if bool(value) and _cache == null:
				_reveal_cache()
		"opened":
			if value is Dictionary and (value as Dictionary).has(str(Net.my_id())):
				_opened_local = true

func _zip_to(h: int) -> void:
	_hop_shown = h
	if not fresh() or not is_inside_tree():
		_wisp.global_position = _hop_pos(h) + Vector3(0, 1.5, 0)
		return
	_moving = true
	_trail.emitting = true
	var from := _wisp.global_position
	var to := _hop_pos(h) + Vector3(0, 1.5, 0)
	var mid := from.lerp(to, 0.5) + Vector3(0, 3.5, 0)
	EvFx.play("whoosh", from, -4.0, 1.6)
	EvFx.play("twinkle", from, -2.0, 1.3)
	EvFx.burst(self, from, CYAN, 16, 2.5, 0.22)
	var tw := _wisp.create_tween()
	var dur := clampf(from.distance_to(to) / 14.0, 0.6, 1.6)
	tw.tween_method(func(k: float):
		var a := from.lerp(mid, k)
		var b := mid.lerp(to, k)
		_wisp.global_position = a.lerp(b, k), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_moving = false
	if is_instance_valid(_trail): _trail.emitting = false

func _reveal_cache() -> void:
	var at := _hop_pos(HOPS - 1)
	_cache = Node3D.new()
	_cache.name = "Cache"
	add_child(_cache)
	_cache.global_position = at
	var chest := EvFx.model_any(["res://assets/custom/farm/chest.glb", "res://assets/kaykit/medieval/decoration/props/crate_open.gltf"], "soft")
	if chest == null:
		chest = Node3D.new()
		chest.add_child(EvFx.capsule(0.4, 1.0, EvFx.toon(Color("b9784a")), Vector3(0, 0.4, 0)))
	EvFx.fit_height(chest, 0.9)
	chest.name = "Chest"
	_cache.add_child(chest)
	EvFx.overlay(chest, CYAN, 0.5, 0.25)
	_cache.add_child(EvFx.ground_glow(2.2, Color(0.5, 0.95, 1.0, 0.6), EvFx.ring_tex(), 1.0, true))
	var sp := EvFx.sparkles(CYAN, 20, Vector3(0.8, 0.8, 0.8), 0.22, 0.8)
	sp.position.y = 0.8
	_cache.add_child(sp)
	var beam := EvFx.beacon(CYAN, 12.0, 1.6)
	_cache.add_child(beam)
	_cache.add_child(EvFx.omni(CYAN, 2.0, 8.0, Vector3(0, 1.2, 0)))
	EvFx.unshadow_glow(_cache)
	spawn_interact(_cache.position, _cache_text, _open_cache, 2.6, "cache")
	if fresh() and is_inside_tree():
		# the wisp dives into the ground and the cache pops up
		var tw := _wisp.create_tween()
		tw.tween_interval(1.6)
		tw.tween_property(_wisp, "global_position", at + Vector3(0, 0.3, 0), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			EvFx.burst(self, at + Vector3(0, 0.6, 0), CYAN, 60, 5.0, 0.35)
			EvFx.play("chime", at, -4.0, 1.25)
			_wisp.visible = false)
		_cache.scale = Vector3(0.01, 0.01, 0.01)
		var tw2 := _cache.create_tween()
		tw2.tween_interval(2.1)
		tw2.tween_property(_cache, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_wisp.visible = false

func _cache_text(_player) -> String:
	if _opened_local: return ""
	return "Open the Wisp Cache"

func _open_cache(player) -> void:
	if _opened_local: return
	_opened_local = true
	if player.has_method("face_towards"): player.face_towards(_cache.global_position)
	await act(player, "Interact", "", 0.9)
	EvFx.burst(self, _cache.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.55), 40, 4.0, 0.3)
	EvFx.sfx("level", _cache.global_position)
	request("open")

func host_request(peer: int, action: String, _args: Array) -> void:
	if action != "open" or not bool(data("found", false)): return
	var opened: Dictionary = data("opened", {}).duplicate()
	if opened.has(str(peer)): return
	opened[str(peer)] = true
	set_data("opened", opened)
	var n := participants()
	var mult := EvDefs.coop_mult(n)
	var items := {"stardust": int(round(2 * mult))}
	var extra := ["crystal", "gold_ore", "golden_scale", "glowcap", "rainbow_petal"]
	items[extra[randi() % extra.size()]] = int(round(1.0 * mult))
	if randf() < 0.3 + 0.15 * float(n - 1):
		items["bottled_wisplight"] = 1
	grant(peer, {"items": items, "coins": int(40 * mult), "xp": {"foraging": int(30 * mult)},
		"note": "The wisp's hidden treasure!" if n <= 1 else "Wisp Cache - shared by %d friends!" % n, "big": true})
	# everyone who chased it has opened it -> wrap up
	var all_open := true
	for k in state.get("participants", {}):
		if not opened.has(k):
			all_open = false
	if all_open:
		complete()

func reward_on_timeout() -> bool:
	return false

func ending() -> void:
	var tw := create_tween()
	if _wisp and _wisp.visible:
		tw.tween_property(_wisp, "scale", Vector3(0.01, 0.01, 0.01), 0.6)
	if _cache:
		tw.tween_property(_cache, "scale", Vector3(0.01, 0.01, 0.01), 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.1)
	await tw.finished
