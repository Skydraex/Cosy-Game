extends "res://src/events/event_base.gd"
## Lost Pup: Biscuit, Pip's fluffy golden dog, has followed his nose somewhere out in the valley.
## Follow the happy barks (the tracker points to the search area, not the exact spot), pick Biscuit
## up and carry him home to Pip. Everyone who helped search is thanked: coins, a Little Silver Bell
## (always for the carrier; for everyone in co-op) and friendship with Pip.
## NPC hooks: Pip's villager node (NPCs.get_npc("pip")) is the owner when it exists; we call
## NPCs.add_friendship("pip", points) for the local player and NPCs.say("pip", line) on the reunion.

const OWNER := "pip"
const OWNER_NAME := "Pip"
const PET_NAME := "Biscuit"
const FUR := Color("e9a94f")
const FUR_LIGHT := Color("fff3df")
const HIDE_SPOTS := ["pet_hide_1", "pet_hide_2", "pet_hide_3", "pet_hide_4"]

var _pet: Node3D
var _tail: Node3D
var _head: Node3D
var _owner_node: Node3D
var _owner_fallback: Node3D
var _bark_t := 1.5
var _carried_by := 0
var _returned := false
var _hint: Label3D
var _bush: Node3D
var _owner_inter: Node3D

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var home := EvFx.marker("home_" + OWNER, EvFx.marker("plaza_bench_1", Vector3(-7, 0, 15)))
	var pip := EvFx.villager(OWNER)
	if pip: home = pip.global_position
	home = EvFx.grounded(home)
	var hide := Vector3.ZERO
	var named := HIDE_SPOTS.filter(func(s): return EvFx.has_marker(s))
	if not named.is_empty():
		hide = EvFx.marker(named[rng.randi() % named.size()], Vector3.ZERO)
	else:
		var a := rng.randf() * TAU
		hide = EvFx.find_land(rng, Vector3(cos(a), 0, sin(a)) * rng.randf_range(40.0, 65.0), 12.0, true)
	hide = EvFx.safe_point(hide)      # never in water or on a cliff, even when a named hide spot is by the shore
	# the search circle is offset so you still have to listen for the barks
	var off := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(4.0, 9.0)
	return {"pos": home, "data": {"hide": [hide.x, hide.y, hide.z], "search": [hide.x + off.x, hide.z + off.z],
		"carrier": 0, "kpos": [hide.x, hide.y, hide.z], "returned": false}}

func _hide_pos() -> Vector3:
	var h: Array = data("kpos", data("hide", [0, 0, 0]))
	return _free_ground(Vector3(float(h[0]), float(h[1]), float(h[2])))

## P59: Biscuit stands on open walkable ground: the terrain, never on top of a planter / rock / fence (a stale marker y
## or a prop at the hide spot). Spirals out up to 3 m for a spot with nothing solid where he stands.
func _free_ground(p: Vector3) -> Vector3:
	var best := EvFx.grounded(p)
	if not is_inside_tree(): return best
	var space := get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.32
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	for ring in 7:
		var r := ring * 0.5
		var n := 1 if ring == 0 else 8
		for i in n:
			var a := TAU * float(i) / float(n)
			var c := EvFx.grounded(p + Vector3(cos(a), 0, sin(a)) * r)
			q.transform = Transform3D(Basis(), c + Vector3(0, 0.45, 0))
			var hits := space.intersect_shape(q, 4)
			var blocked := false
			for h in hits:
				if not (PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(h.rid, h.shape)) == PhysicsServer3D.SHAPE_HEIGHTMAP): blocked = true
			if not blocked: return c
	return best

func participation_centre() -> Vector3:
	if _pet and is_instance_valid(_pet): return _pet.global_position
	return global_position

func tracker_pos() -> Vector3:
	if _returned: return _owner_pos()
	if _carried_by == Net.my_id(): return _owner_pos()
	if _carried_by != 0:
		var p := player_of(_carried_by)
		if p: return p.global_position
	var s: Array = data("search", [0, 0])
	return Vector3(float(s[0]), 0, float(s[1]))

func pet_pos() -> Vector3:
	return _pet.global_position if _pet else global_position

func _owner_pos() -> Vector3:
	if _owner_node and is_instance_valid(_owner_node): return _owner_node.global_position
	return global_position

func build() -> void:
	linger = 6.0
	_find_owner()
	if _owner_node == null:
		_build_owner_fallback()
	# Biscuit + the bush they're hiding in
	_bush = EvFx.model_any(["res://assets/custom/nodes/berry_bush_empty.glb", "res://assets/custom/nodes/berry_bush.glb"], "nature")
	if _bush:
		add_child(_bush)
		EvFx.fit_height(_bush, 1.2)
		_bush.global_position = _hide_pos() + Vector3(0.6, 0, -0.4)
	_pet = _make_dog()
	add_child(_pet)
	_true_size()
	_pet.global_position = _hide_pos()
	_resident_pet(false)      # P62: one Biscuit only - Pip's everyday dog is away while he's lost
	_hint = EvFx.title_label("woof?", Color("fff3e6"), 30)
	_hint.pixel_size = 0.005
	_hint.position = Vector3(0, 1.0, 0)
	_hint.visible = false
	_pet.add_child(_hint)
	var ki := spawn_interact(Vector3.ZERO, _pet_text, _pet_act, 2.4, "pet")
	ki.reparent(_pet, false)
	ki.position = Vector3.ZERO
	ki.aim_offset = Vector3(0, 0.3, 0)
	var ow := spawn_interact(Vector3.ZERO, _owner_text, _owner_act, 3.0, "owner")
	ow.reparent(_owner_node if _owner_node else _owner_fallback, false)
	ow.position = Vector3.ZERO
	_owner_inter = ow
	ow.aim_offset = Vector3(0, 1.0, 0)

func _find_owner() -> void:
	_owner_node = EvFx.villager(OWNER)

func _build_owner_fallback() -> void:
	_owner_fallback = Node3D.new()
	_owner_fallback.name = "Owner"
	add_child(_owner_fallback)
	var m := EvFx.model_any(["res://assets/custom/characters/villager_pip.glb", "res://assets/kaykit/characters/Rogue_Hooded.glb"], "soft")
	if m:
		for n in ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]:
			var c := m.find_child(n, true, false)
			if c: c.visible = false
		_owner_fallback.add_child(m)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		if ap and ap.has_animation("Idle"):
			ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle")
		_owner_fallback.set_meta("anim", ap)
	var l := EvFx.title_label("%s  (worried)" % OWNER_NAME, Color("fff6df"), 30)
	l.position = Vector3(0, 2.8, 0)
	l.name = "Label"
	_owner_fallback.add_child(l)

## A chunky, fluffy storybook pup (golden corgi-ish, red neckerchief) built from soft primitives.
func _make_dog() -> Node3D:
	var k := Node3D.new()
	k.name = "Biscuit"
	var fur := EvFx.toon(FUR)
	var light := EvFx.toon(FUR_LIGHT)
	var dark := EvFx.toon(Color("3a2a22"))
	var pink := EvFx.toon(Color("ff8f9f"))
	# long, low loaf of a body with a fluffy white chest
	var body := EvFx.capsule(0.19, 0.72, fur, Vector3(0, 0.3, -0.02))
	body.rotation.x = PI / 2
	body.scale = Vector3(1.0, 1.0, 0.95)
	k.add_child(body)
	k.add_child(EvFx.sphere(0.17, light, Vector3(0, 0.27, 0.24), Vector3(0.95, 1.0, 0.8)))
	k.add_child(EvFx.sphere(0.15, light, Vector3(0, 0.22, -0.05), Vector3(1.05, 0.6, 1.9)))
	# stubby legs with white socks
	for sx in [-0.11, 0.11]:
		for sz in [-0.24, 0.22]:
			k.add_child(EvFx.capsule(0.055, 0.2, fur, Vector3(sx, 0.11, sz)))
			k.add_child(EvFx.sphere(0.06, light, Vector3(sx, 0.04, sz + 0.02), Vector3(1, 0.7, 1.25)))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.55, 0.32)
	k.add_child(_head)
	_head.add_child(EvFx.sphere(0.17, fur, Vector3.ZERO, Vector3(1.1, 1.0, 1.0)))
	# white blaze + muzzle
	_head.add_child(EvFx.sphere(0.1, light, Vector3(0, -0.04, 0.12), Vector3(1.0, 0.75, 1.3)))
	_head.add_child(EvFx.sphere(0.04, light, Vector3(0, 0.1, 0.13), Vector3(0.8, 1.6, 0.6)))
	_head.add_child(EvFx.sphere(0.035, dark, Vector3(0, -0.01, 0.25), Vector3(1.2, 0.9, 1.0)))
	var tongue := EvFx.sphere(0.03, pink, Vector3(0.02, -0.1, 0.2), Vector3(0.9, 0.4, 1.3))
	tongue.name = "Tongue"
	_head.add_child(tongue)
	for sx in [-1.0, 1.0]:
		# big perky ears
		var ear := EvFx.cylinder(0.0, 0.085, 0.2, fur, Vector3(0.1 * sx, 0.2, -0.02), 6)
		ear.rotation.z = -0.3 * sx
		ear.scale = Vector3(1.0, 1.0, 0.55)
		_head.add_child(ear)
		var inner := EvFx.cylinder(0.0, 0.05, 0.13, pink, Vector3(0.1 * sx, 0.19, 0.01), 6)
		inner.rotation.z = -0.3 * sx
		inner.scale = Vector3(1.0, 1.0, 0.4)
		_head.add_child(inner)
		_head.add_child(EvFx.sphere(0.032, dark, Vector3(0.075 * sx, 0.05, 0.135), Vector3(1, 1.15, 0.6)))
		_head.add_child(EvFx.sphere(0.011, EvFx.glow(Color.WHITE, 1.0), Vector3(0.082 * sx, 0.065, 0.158)))
	# fluffy tail
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.38, -0.42)
	k.add_child(_tail)
	_tail.add_child(EvFx.sphere(0.09, fur, Vector3(0, 0.05, -0.04), Vector3(0.9, 1.3, 0.9)))
	_tail.add_child(EvFx.sphere(0.06, light, Vector3(0, 0.15, -0.06)))
	# red neckerchief
	var scarf := EvFx.torus(0.12, 0.15, EvFx.toon(Color("e2574c")), Vector3(0, 0.47, 0.25))
	scarf.rotation.x = 0.9
	k.add_child(scarf)
	var tri := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.2, 0.15, 0.03)
	tri.mesh = pm
	tri.material_override = EvFx.toon(Color("e2574c"))
	tri.position = Vector3(0, 0.38, 0.34)
	tri.rotation = Vector3(0.35, 0, PI)
	k.add_child(tri)
	k.add_child(EvFx.sphere(0.025, EvFx.gem(Color("f3d27a"), 0.6), Vector3(0, 0.43, 0.37)))
	return k

## P59: a real corgi-sized dog, about 0.42 m at the shoulder (his back top is 0.49 m in model units), whatever the
## parents' scale (the event root can be scaled by pop-ins).
const DOG_SCALE := 0.86
func _true_size() -> void:
	if _pet == null or not is_instance_valid(_pet) or not _pet.is_inside_tree(): return
	var ps: float = _pet.get_parent().global_transform.basis.get_scale().x if _pet.get_parent() is Node3D else 1.0
	var want := DOG_SCALE / maxf(ps, 0.01)
	if absf(_pet.scale.x - want) > 0.01: _pet.scale = Vector3.ONE * want

func _process(dt: float) -> void:
	if is_ending or _pet == null: return
	var t := Time.get_ticks_msec() * 0.001
	_tail.rotation.z = sin(t * (9.0 if _carried_by != 0 or _returned else 3.0)) * 0.6
	_head.rotation.y = sin(t * 0.7) * 0.4
	if not _returned: _true_size()
	if _carried_by != 0:
		var p := player_of(_carried_by)
		if p:
			# P60: cradled in the arms at chest height, lying across them, head on the carrier's left
			var target := chest_socket(p)
			_pet.global_position = _pet.global_position.lerp(target, clampf(dt * 18.0, 0, 1))
			_pet.rotation = Vector3(0, p.rotation.y + PI * 0.5, 0)
	if _returned: return
	_bark_t -= dt
	if _bark_t <= 0.0:
		_bark_t = randf_range(3.0, 5.5) if _carried_by == 0 else randf_range(7.0, 11.0)
		EvFx.play("bark", _pet.global_position, 3.0 if _carried_by == 0 else -6.0, randf_range(0.95, 1.15))
		_hint.text = ["woof!", "arf arf!", "boof?", "*sniff sniff*"][randi() % 4]
		_hint.visible = true
		_hint.modulate.a = 1.0
		var tw := _hint.create_tween()
		tw.tween_interval(1.4)
		tw.tween_property(_hint, "modulate:a", 0.0, 0.5)
		_head.create_tween().tween_property(_head, "rotation:x", -0.25, 0.15).set_trans(Tween.TRANS_SINE)
		var tw2 := _head.create_tween()
		tw2.tween_interval(0.5)
		tw2.tween_property(_head, "rotation:x", 0.0, 0.3)
	if _owner_fallback:
		var me := local_player()
		if me:
			var d := me.global_position - _owner_fallback.global_position
			_owner_fallback.rotation.y = lerp_angle(_owner_fallback.rotation.y, atan2(d.x, d.z), dt * 3.0)

## P60: where a carried pet sits: in front of the chest, at the forearms (the carry pose's arm cradle).
static func chest_socket(p: Node3D) -> Vector3:
	var base: Vector3 = p.visual_position() if p.has_method("visual_position") else p.global_position
	var h := float(p.get("_pivot_height")) if p.get("_pivot_height") != null else 1.85
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, p.rotation.y)
	return base + Vector3.UP * maxf(h * 0.5, 0.85) + fwd * 0.32     # his paws/belly rest on the forearms at about waist-chest height

## P60: the carrier's arms hold him (upper-body carry pose over whatever the legs are doing).
func _carry_pose(peer: int, on: bool) -> void:
	var p := player_of(peer)
	if p == null: return
	var m = p.get("model")
	if m == null: return
	if on and m.has_method("play_upper"): m.play_upper("hv/walk_carry", true)
	elif not on and m.has_method("stop_upper"): m.stop_upper()

## P62: Pip's resident dog (NpcPet) hides while Biscuit is lost and comes back exactly where the event dog is handed over.
func _resident_pet(on: bool, at := Vector3.INF) -> void:
	var npcs := EvFx.part("NPCs")
	var rp = npcs.get("pet") if npcs else null
	if rp == null or not is_instance_valid(rp) or String(rp.get("owner_id")) != OWNER: return
	if on and at != Vector3.INF: rp.global_position = at
	rp.set_hidden(not on)

## Number of Biscuits visible in the world right now (test hook, P62).
func biscuits_visible() -> int:
	var n := 0
	if _pet and is_instance_valid(_pet) and _pet.is_visible_in_tree() and _pet.scale.x > 0.05: n += 1
	var npcs := EvFx.part("NPCs")
	var rp = npcs.get("pet") if npcs else null
	if rp and is_instance_valid(rp) and String(rp.get("owner_id")) == OWNER and rp.is_visible_in_tree(): n += 1
	return n

func host_tick(_dt: float) -> void:
	var c := int(data("carrier", 0))
	if c != 0 and not Net.player_nodes.has(c):
		# carrier left the game: Biscuit hops down where they were
		var p := _pet.global_position if _pet else global_position
		p.y = EvFx.ground(p.x, p.z, p.y)
		set_data("kpos", [p.x, p.y, p.z])
		set_data("carrier", 0)

func on_data(key: String, value) -> void:
	match key:
		"carrier":
			var c := int(value)
			var was := _carried_by
			_carried_by = c
			if c != 0:
				if fresh() and is_inside_tree():
					EvFx.play("bark", _pet.global_position, 0.0, 1.2)
					EvFx.burst(self, _pet.global_position + Vector3(0, 0.5, 0), Color("ffb0c8"), 14, 2.0, 0.25)
				if c == Net.my_id():
					Events.toast.emit("You picked up %s! Carry him home to %s." % [PET_NAME, OWNER_NAME], "info")
				# P60: small bubble over him so nobody wonders whose dog this is
				_hint.text = "%s belongs to %s!" % [PET_NAME, OWNER_NAME]
				_hint.visible = true
				_hint.modulate.a = 1.0
				var bt := _hint.create_tween()
				bt.tween_interval(2.6)
				bt.tween_property(_hint, "modulate:a", 0.0, 0.5)
				_bark_t = maxf(_bark_t, 3.5)
				_carry_pose(c, true)
			if was != 0 and was != c: _carry_pose(was, false)
			if c == 0 and was != 0:
				_pet.global_position = _hide_pos()
		"kpos":
			if _carried_by == 0 and _pet:
				_pet.global_position = _hide_pos()
		"returned":
			if bool(value) and not _returned:
				var carrier := _carried_by
				_returned = true
				_carried_by = 0
				if carrier != 0: _carry_pose(carrier, false)
				_reunite()

func _reunite() -> void:
	if state.get("participants", {}).has(str(Net.my_id())):
		var npcs := EvFx.part("NPCs")
		if npcs and npcs.has_method("add_friendship"):
			npcs.add_friendship(OWNER, 60)
	var at := _owner_pos()
	var front := at + Vector3(0, 0, 0.9)
	if _owner_fallback: front = _owner_fallback.global_position + _owner_fallback.global_transform.basis.z * 0.9
	front.y = EvFx.ground(front.x, front.z, at.y)
	if fresh() and is_inside_tree():
		# P60: a gentle put-down (lowered to the ground, a little hop off the arms), then P62: he IS Pip's dog again
		var tw := _pet.create_tween()
		var from := _pet.global_position
		tw.tween_method(func(k: float): _pet.global_position = from.lerp(front, k) + Vector3(0, sin(k * PI) * 0.12, 0), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(1.6)
		tw.tween_callback(func():
			_resident_pet(true, _pet.global_position)
			_pet.visible = false)
		EvFx.play("bark", at, 2.0, 1.25)
		EvFx.villager_say(OWNER, "BISCUIT! You found him! Thank you thank you thank you!")
		EvFx.burst(self, at + Vector3(0, 1.5, 0), Color("ffb0c8"), 40, 3.5, 0.35)
		if _owner_fallback:
			var ap: AnimationPlayer = _owner_fallback.get_meta("anim", null)
			if ap and ap.has_animation("Cheer"):
				ap.play("Cheer", 0.2)
				ap.queue("Idle")
			var l: Label3D = _owner_fallback.get_node_or_null("Label")
			if l: l.text = "%s  (overjoyed!)" % OWNER_NAME
		_hearts(at + Vector3(0, 2.2, 0))
	else:
		_pet.global_position = front
		_resident_pet(true, front)
		_pet.visible = false

func _hearts(at: Vector3) -> void:
	for i in 6:
		var h := EvFx.title_label("<3", Color("ff8fb1"), 40)
		add_child(h)
		h.global_position = at + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.3, 0.3))
		var tw := h.create_tween()
		tw.tween_interval(i * 0.15)
		tw.tween_property(h, "global_position", h.global_position + Vector3(randf_range(-0.4, 0.4), 1.6, 0), 1.4)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 1.4)
		tw.tween_callback(h.queue_free)

# ------------------------------------------------------------------ interactions
func _pet_text(_player) -> String:
	if _returned or _carried_by != 0: return ""
	return "Pick up %s" % PET_NAME

func _pet_act(player) -> void:
	if _carried_by != 0 or _returned: return
	if player.has_method("face_towards"): player.face_towards(_pet.global_position)
	await act(player, "PickUp")
	request("carry")

func _owner_text(_player) -> String:
	if _returned: return ""
	if _carried_by == Net.my_id(): return "Return %s to %s" % [PET_NAME, OWNER_NAME]
	if _carried_by == 0: return "Talk to %s" % OWNER_NAME
	return ""

func _owner_act(player) -> void:
	if _carried_by == Net.my_id():
		if player.has_method("face_towards"): player.face_towards(_owner_pos())
		await act(player, "Interact", "", 0.8)
		request("return")
	else:
		Events.toast.emit("%s: \"Have you seen %s? He followed a smell and didn't come back! I heard barking out past the village...\"" % [OWNER_NAME, PET_NAME], "info")

func host_request(peer: int, action: String, _args: Array) -> void:
	match action:
		"carry":
			if int(data("carrier", 0)) == 0 and not bool(data("returned", false)):
				set_data("carrier", peer)
		"return":
			if int(data("carrier", 0)) == peer and not bool(data("returned", false)):
				set_data("returned", true)
				set_data("carrier", 0)
				set_data("hero", peer)
				complete()

func host_rewards(peer: int, n: int) -> Dictionary:
	if not bool(data("returned", false)): return {}
	var mult := EvDefs.coop_mult(n)
	var items := {}
	if peer == int(data("hero", 0)) or n >= 2:
		items["silver_bell"] = 1
	return {"items": items, "coins": int(50 * mult), "note": "%s is home safe - thank you!" % PET_NAME if n <= 1 else "%s is home - %d friends helped search!" % [PET_NAME, n], "big": true}

func reward_on_timeout() -> bool:
	return false

func ending() -> void:
	if _owner_inter and is_instance_valid(_owner_inter) and _owner_node:
		_owner_inter.queue_free()
	if _carried_by != 0: _carry_pose(_carried_by, false)
	if not _returned and _pet:
		# Biscuit trots home on his own: the event dog fades out, Pip's dog is back by his side (P62: still one dog)
		var tw := _pet.create_tween()
		tw.tween_property(_pet, "scale", Vector3(0.01, 0.01, 0.01), 0.6)
		tw.tween_callback(func(): _resident_pet(true))
	elif _returned and _pet:
		_resident_pet(true)
		_pet.visible = false
	await get_tree().create_timer(0.7).timeout
	await super.ending()

## P62: however the event ends (even freed without its outro), Pip's own dog is never left hidden.
func _exit_tree() -> void:
	if _carried_by != 0: _carry_pose(_carried_by, false)
	_resident_pet(true)
