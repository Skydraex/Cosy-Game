extends "res://src/events/event_base.gd"
## Golden Shoal: a big bubbling school of golden fish surfaces in Mirror Lake. Casting into it
## (any rod, no bait needed) always bites quickly and rolls from a higher-tier pool, often with a
## Golden Scale. The shoal thins as it's fished (more players = more fish in it); when it's fished
## out everyone who joined gets a co-op bonus.
## Fishing integration: the host asks Fishing.spawn_special_pool({kind:"golden", bonus:2, charges...})
## so Fishing's own cast/bait/minigame runs it (tiers above your bait); we add the golden spectacle,
## Golden Scales per catch and the co-op bonus. Without the Fishing team's API we fall back to a
## self-contained cast -> bite -> reel interaction.

const GOLD := Color("ffd25e")
const GOLD_DEEP := Color("f0a02a")
const FISH_PATHS := ["res://assets/custom/fish/sunscale.glb", "res://assets/custom/fish/koi.glb", "res://assets/custom/fish/carp.glb"]
const POOL := [["trout", 3.0], ["bass", 3.0], ["salmon", 3.0], ["catfish", 2.5], ["koi", 2.0], ["sturgeon", 1.2], ["sunscale", 0.6]]
const RADIUS := 4.2

var _leap_t := 0.5
var _ripple_t := 0.0
var _fish_models: Array = []
var _glow: MeshInstance3D
var _bubbles: CPUParticles3D
var _inter: Node3D
var _hotspot := false

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var c: Vector3 = EvFx.marker("golden_shoal", Layout.LAKE.center)
	var p := EvFx.find_water(rng, c, float(Layout.LAKE.radius) * 0.55)
	if EvFx.world() and EvFx.world().has_method("is_water") and not EvFx.is_water(p.x, p.z):
		return {}
	var wy := _water_y()
	var mx := 8 + 5 * maxi(1, Net.players.size())
	var dd := {"left": mx, "max": mx, "pool_id": ""}
	# let the Fishing team's pool system run the actual fishing (bait, rod caps, minigame)
	var fishing := EvFx.part("Fishing")
	if fishing and fishing.has_method("spawn_special_pool"):
		var pid := String(fishing.spawn_special_pool({"kind": "golden", "pos": Vector3(p.x, wy, p.z), "radius": RADIUS,
			"minutes": int(EvDefs.get_def("golden_shoal").duration), "charges": mx, "bonus": 2, "label": "Golden Shoal"}))
		if pid != "":
			dd.pool_id = pid
			if fishing.has_method("get_pools"):
				for pl in fishing.get_pools():
					if String(pl.get("id", "")) == pid and pl.get("pos") is Vector3:
						p = pl.pos
	return {"pos": Vector3(p.x, wy, p.z), "data": dd}

static func _water_y() -> float:
	var w := EvFx.world()
	if w and w.has_method("water_level"):
		return float(w.water_level())
	return Layout.WATER_Y

func build() -> void:
	linger = 5.0
	_glow = EvFx.ground_glow(RADIUS * 1.6, Color(1.0, 0.7, 0.15, 0.8), null, 1.0)
	_glow.position.y = 0.05
	add_child(_glow)
	var ring := EvFx.ground_glow(RADIUS * 1.15, Color(1.0, 0.92, 0.6, 0.85), EvFx.ring_tex(), 1.0)
	ring.name = "Ring"
	ring.position.y = 0.07
	add_child(ring)
	_bubbles = EvFx.bubbles(Color(1.0, 0.95, 0.75, 0.9), 50, RADIUS * 0.9, 0.22)
	add_child(_bubbles)
	var sp := EvFx.sparkles(GOLD, 30, Vector3(RADIUS, 0.6, RADIUS), 0.3, 0.6)
	sp.position.y = 0.8
	add_child(sp)
	add_child(EvFx.omni(Color(1.0, 0.82, 0.45), 2.2, 14.0, Vector3(0, 1.5, 0)))
	# a few golden fish circling just under the surface
	for k in 6:
		var f := _fish()
		f.set_meta("a", TAU * k / 6.0)
		f.set_meta("r", randf_range(1.2, RADIUS * 0.8))
		f.set_meta("s", randf_range(0.5, 0.9) * (1 if k % 2 else -1))
		add_child(f)
		_fish_models.append(f)
	var t := EvFx.title_label("Golden Shoal", Color("fff0b0"))
	t.position = Vector3(0, 3.2, 0)
	add_child(t)
	var fishing := EvFx.part("Fishing")
	if fishing and String(data("pool_id", "")) != "":
		_hotspot = true
		if fishing.has_signal("fish_landed"):
			fishing.fish_landed.connect(_on_fish_landed)
		if is_host() and fishing.has_signal("pool_removed"):
			fishing.pool_removed.connect(_on_pool_removed)
	if not _hotspot:
		_inter = spawn_interact(Vector3.ZERO, _text, _cast, 15.0, "shoal")
		_inter.aim_offset = Vector3.ZERO
	if fresh():
		_glow.scale = Vector3(0.05, 1, 0.05)
		_glow.create_tween().tween_property(_glow, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		EvFx.sfx("splash", global_position)

func _fish() -> Node3D:
	var f := EvFx.model_any(FISH_PATHS, "soft")
	if f == null:
		f = Node3D.new()
		f.add_child(EvFx.sphere(0.25, EvFx.toon(GOLD), Vector3.ZERO, Vector3(0.6, 0.7, 1.4)))
		var tail := EvFx.cylinder(0.0, 0.22, 0.3, EvFx.toon(GOLD_DEEP), Vector3(0, 0, 0.42))
		tail.rotation.x = PI / 2
		f.add_child(tail)
	else:
		EvFx.fit_height(f, 0.45)
	EvFx.overlay(f, GOLD, 0.9, 0.55)
	return f

func participation_centre() -> Vector3:
	return global_position

func _process(dt: float) -> void:
	if is_ending: return
	var t := Time.get_ticks_msec() * 0.001
	for f in _fish_models:
		if not is_instance_valid(f) or f.get_meta("leaping", false): continue
		var a: float = float(f.get_meta("a")) + t * float(f.get_meta("s"))
		var r: float = f.get_meta("r")
		f.position = Vector3(cos(a) * r, 0.02 + sin(t * 3.0 + r) * 0.06, sin(a) * r)
		f.rotation.y = -a + (PI if float(f.get_meta("s")) > 0 else 0.0)
	var ring := get_node_or_null("Ring")
	if ring: ring.rotation.y += dt * 0.3
	_glow.transparency = 0.15 + sin(t * 1.7) * 0.12
	_leap_t -= dt
	if _leap_t <= 0.0:
		_leap_t = randf_range(0.6, 1.6)
		_leap()
	_ripple_t -= dt
	if _ripple_t <= 0.0:
		_ripple_t = 0.5
		_ripple(global_position + Vector3(randf_range(-RADIUS, RADIUS) * 0.7, 0.06, randf_range(-RADIUS, RADIUS) * 0.7), randf_range(0.8, 1.6))

func _ripple(at: Vector3, r: float) -> void:
	var m := EvFx.ground_glow(0.5, Color(1.0, 0.95, 0.8, 0.6), EvFx.ring_tex(), 1.0)
	add_child(m)
	m.global_position = at
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3(r * 2.0, 1, r * 2.0), 1.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "transparency", 1.0, 1.3).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(m.queue_free)

func _leap() -> void:
	var f := _fish()
	add_child(f)
	var a := randf() * TAU
	var r := randf_range(0.5, RADIUS * 0.8)
	var from := Vector3(cos(a) * r, -0.2, sin(a) * r)
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.2, 2.2)
	var h := randf_range(1.0, 1.9)
	f.position = from
	f.look_at(global_position + from + dir, Vector3.UP)
	EvFx.sfx("splash", global_position + from, -10.0, randf_range(1.1, 1.4))
	_ripple(global_position + from + Vector3(0, 0.25, 0), 1.0)
	var tw := f.create_tween()
	var dur := 0.75
	tw.tween_method(func(k: float):
		f.position = from + dir * k + Vector3(0, sin(k * PI) * h, 0)
		f.rotation.x = lerpf(-0.9, 0.9, k), 0.0, 1.0, dur)
	tw.tween_callback(func():
		_ripple(f.global_position + Vector3(0, 0.25, 0), 0.9)
		EvFx.burst(self, f.global_position + Vector3(0, 0.2, 0), GOLD, 8, 2.0, 0.2)
		f.queue_free())

# ------------------------------------------------------------------ fishing
func _text(_player) -> String:
	if int(data("left", 1)) <= 0: return ""
	if Inventory.best_tool("rod").is_empty():
		return "Cast into the Golden Shoal  (needs a Fishing Rod)"
	return "Cast into the Golden Shoal"

func _cast(player) -> void:
	if Inventory.best_tool("rod").is_empty():
		Events.toast.emit("You need a Fishing Rod to fish the Golden Shoal.", "warn")
		EvFx.sfx("fail")
		return
	var rod := best_tool_model("rod", "res://assets/custom/tools/fishing_rod.glb")
	var spot := global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * RADIUS * 0.6
	if player.has_method("face_towards"): player.face_towards(spot)
	EvFx.sfx("cast", player.global_position)
	await act(player, "1H_Ranged_Shoot", rod)
	if not is_instance_valid(player) or is_ending: return
	var bob := _bobber(player, spot)
	EvFx.sfx("splash", spot, -6.0)
	_ripple(spot + Vector3(0, 0.08, 0), 0.8)
	# golden fish bite fast
	var wait := randf_range(0.8, 1.8)
	var t0 := Time.get_ticks_msec()
	await act(player, "1H_Ranged_Aiming", rod, wait)
	if (Time.get_ticks_msec() - t0) / 1000.0 < wait - 0.1 or is_ending:
		if is_instance_valid(bob): bob.queue_free()
		return
	EvFx.sfx("bite", spot)
	if is_instance_valid(bob):
		var tw := bob.create_tween()
		tw.tween_property(bob, "position:y", bob.position.y - 0.25, 0.08)
		tw.tween_property(bob, "position:y", bob.position.y, 0.2)
	EvFx.burst(self, spot + Vector3(0, 0.3, 0), GOLD, 18, 3.0, 0.25)
	EvFx.sfx("reel", player.global_position)
	await act(player, "1H_Ranged_Reload", rod)
	if is_instance_valid(bob): bob.queue_free()
	if not is_instance_valid(player) or is_ending: return
	_leap_to(spot, player)
	request("catch", [maxi(1, tool_tier("rod"))])

func _bobber(_player, spot: Vector3) -> Node3D:
	var b := EvFx.model_any(["res://assets/custom/fish/bobber.glb"], "soft")
	if b == null:
		b = Node3D.new()
		b.add_child(EvFx.sphere(0.09, EvFx.toon(Color("e2574c")), Vector3(0, 0.05, 0)))
		b.add_child(EvFx.sphere(0.09, EvFx.toon(Color.WHITE), Vector3(0, -0.03, 0), Vector3(1, 0.6, 1)))
	add_child(b)
	b.global_position = spot + Vector3(0, 0.05, 0)
	return b

func _leap_to(from: Vector3, player) -> void:
	var f := _fish()
	add_child(f)
	f.global_position = from
	var to: Vector3 = player.global_position + Vector3(0, 1.4, 0)
	var tw := f.create_tween()
	tw.tween_method(func(k: float):
		f.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 2.5, 0)
		f.rotation.z = k * TAU, 0.0, 1.0, 0.6)
	tw.tween_callback(func():
		EvFx.burst(self, to, GOLD, 20, 3.0, 0.3)
		EvFx.sfx("catch", to)
		f.queue_free())

## Fishing-team pool path: our catches in the golden pool count toward the shoal + bonus scales.
func _on_fish_landed(info: Dictionary) -> void:
	if is_ending or String(info.get("pool_id", "")) != String(data("pool_id", "")): return
	request("caught", [String(info.get("id", ""))])
	_leap()

func _on_pool_removed(pool_id: String) -> void:
	if pool_id == String(data("pool_id", "")) and not is_done() and not is_ending:
		complete()

func host_request(peer: int, action: String, args: Array) -> void:
	if action == "caught":
		# the fish itself came from Fishing; we add a golden scale now and then
		if randf() < 0.5:
			grant(peer, {"items": {"golden_scale": 1}})
		set_data("left", maxi(0, int(data("left", 0)) - 1))
		return
	if action != "catch": return
	var left := int(data("left", 0))
	if left <= 0: return
	var tier := int(args[0]) if args.size() > 0 else 1
	var fish := _roll(tier)
	var items := {}
	if fish != "": items[fish] = 1
	if randf() < 0.55: items["golden_scale"] = 1
	grant(peer, {"items": items, "xp": {"fishing": 30 + 8 * tier}, "note": "Golden catch: %s!" % ItemDB.display_name(fish) if fish != "" else ""})
	set_data("left", left - 1)
	if left - 1 <= 0:
		complete()

func _roll(rod_tier: int) -> String:
	var ids := []
	var w := []
	for e in POOL:
		if ItemDB.has(e[0]):
			ids.append(e[0])
			# better rods tilt the odds toward the rarer fish
			var idx := POOL.find(e)
			w.append(float(e[1]) * (1.0 + 0.12 * float(rod_tier - 1) * idx))
	if ids.is_empty():
		for f in ["salmon", "koi", "trout", "bass"]:
			if ItemDB.has(f): return f
		return ""
	var total := 0.0
	for x in w: total += x
	var r := randf() * total
	for i in ids.size():
		r -= w[i]
		if r <= 0.0: return ids[i]
	return ids[-1]

func on_data(key: String, value) -> void:
	if key == "left" and _bubbles:
		var f := clampf(float(value) / maxf(1.0, float(data("max", 1))), 0.15, 1.0)
		_bubbles.amount = maxi(8, int(50 * f))
		if _glow: _glow.scale = Vector3(lerpf(0.5, 1.0, f), 1, lerpf(0.5, 1.0, f))

func on_done() -> void:
	EvFx.burst(self, global_position + Vector3(0, 1, 0), GOLD, 80, 6.0, 0.4)
	EvFx.play("twinkle", global_position)

func host_rewards(_peer: int, n: int) -> Dictionary:
	var mult := EvDefs.coop_mult(n)
	var items := {"golden_scale": int(round(2 * mult))}
	if n >= 3 and ItemDB.has("sunscale"):
		items["sunscale"] = 1
	return {"items": items, "xp": {"fishing": int(40 * mult)}, "note": "The Golden Shoal swims away happy!" if n <= 1 else "Golden Shoal bonus - %d anglers!" % n, "big": n >= 2}

func ending() -> void:
	var fishing := EvFx.part("Fishing")
	if _hotspot and fishing:
		if fishing.has_signal("fish_landed") and fishing.fish_landed.is_connected(_on_fish_landed):
			fishing.fish_landed.disconnect(_on_fish_landed)
		if fishing.has_signal("pool_removed") and fishing.pool_removed.is_connected(_on_pool_removed):
			fishing.pool_removed.disconnect(_on_pool_removed)
		if is_host() and fishing.has_method("remove_pool"):
			fishing.remove_pool(String(data("pool_id", "")))
	var tw := create_tween()
	tw.tween_property(_glow, "transparency", 1.0, 1.2)
	_bubbles.emitting = false
	for f in _fish_models:
		if is_instance_valid(f): f.create_tween().tween_property(f, "position:y", -1.5, 1.2)
	await tw.finished
