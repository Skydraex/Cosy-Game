extends "res://src/events/event_base.gd"
## The Wandering Wagon: Madame Saffi Lanternwick's painted wagon rolls in along the Old Trade Road for the day with a rotating
## stock of rare seeds, baits, blueprints, materials and curiosities. Stock is rolled by the host
## (same for everyone); each player may buy up to the listed quantity. Co-op: Pip gives 5% off per
## extra visitor (up to 25%) - "friends who shop together".
## Shop UI: if the UI's shop panel understands {"merchant": true, "stock": [...]} it is used via
## Events.open_panel("shop", ...); otherwise our own ev_merchant_panel.gd opens.

const EvPanel = preload("res://src/events/ev_merchant_panel.gd")
const MERCHANT := "Madame Saffi"
const PINK := Color("e98bb5")
const TEAL := Color("5fb8b0")
const CREAM := Color("fff1d8")
const WOOD := Color("a0683f")
const KK := "res://assets/kaykit/medieval/decoration/props/"
const MED_SCALE := 5.0

## [item id, qty per player, price multiplier vs normal shop/sell value]
const CANDIDATES := [
	["seed_strawberry", 10, 0.8], ["seed_corn", 10, 0.8], ["seed_pumpkin", 8, 0.8], ["seed_tomato", 10, 0.8],
	["bait_glow_grub", 10, 0.9], ["bait_star_lure", 5, 0.9], ["bait_moonbait", 3, 0.9],
	["blueprint_room_5x5", 1, 0.85], ["blueprint_room_10x10", 1, 0.85],
	["crystal", 5, 1.0], ["gold_bar", 3, 1.0], ["starsteel_ore", 2, 1.0], ["elder_log", 5, 1.0], ["maple_sap", 5, 1.0],
	["rainbow_petal", 5, 1.0], ["stardust", 10, 1.0], ["glowcap", 5, 1.0], ["sky_lantern", 5, 1.0], ["golden_scale", 3, 1.0],
	["lamp", 1, 0.9], ["potted_plant", 2, 0.9], ["flag", 2, 0.9], ["rug", 1, 0.9],
]

var _merchant: Node3D
var _anim: AnimationPlayer
var _panel: Control
var _wave_t := 4.0

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var p := EvFx.marker("caravan_spot", Vector3(18, 0, 15))
	p = EvFx.grounded(p)
	var stock := []
	var pool := CANDIDATES.filter(func(c): return ItemDB.has(c[0]))
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	for c in pool.slice(0, mini(8, pool.size())):
		var it := ItemDB.get_item(c[0])
		var base := int(it.get("buy", 0))
		if base <= 0: base = maxi(5, int(it.get("sell", 5)) * 3)
		stock.append({"id": c[0], "qty": int(c[1]), "price": maxi(1, int(round(base * float(c[2]))))})
	if stock.is_empty():
		return {}
	var face := atan2(-p.x, -p.z)   # wagon front looks toward the plaza centre
	return {"pos": p, "data": {"stock": stock, "face": face}}

func build() -> void:
	linger = 3.0
	rotation.y = float(data("face", 0.0))
	var root := Node3D.new()
	root.name = "Caravan"
	add_child(root)
	_build_wagon(root)
	_build_stall(root)
	_build_merchant(root)
	add_child(EvFx.ground_glow(6.0, Color(1.0, 0.75, 0.85, 0.25), null, 1.0))
	var sp := EvFx.sparkles(Color(1.0, 0.85, 0.95), 14, Vector3(3, 1.5, 2), 0.2, 0.3)
	sp.position = Vector3(0, 2.0, 0)
	add_child(sp)
	var title := EvFx.title_label("The Wandering Wagon", Color("ffe6f2"), 44)
	title.position = Vector3(0, 5.3, -0.5)
	add_child(title)
	spawn_interact(Vector3(0, 0, 1.6), _text, _browse, 3.2, "merchant")
	if fresh():
		# roll in from the road
		var dest := root.position
		var wag := root.get_node_or_null("Wagon")
		var kit_wagon: bool = wag != null and wag.has_meta("kit")   # kit wagon rolls along its length (axles along Z)
		root.position = dest + (Vector3(-14, 0, 0) if kit_wagon else Vector3(0, 0, -14))
		var tw := root.create_tween()
		tw.tween_property(root, "position", dest, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		for w in root.find_children("Wheel*", "", true, false):
			var tw2 := w.create_tween()
			if kit_wagon:
				tw2.tween_property(w, "rotation:z", w.rotation.z - 14.0 / 0.72, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			else:
				tw2.tween_property(w, "rotation:x", w.rotation.x + TAU * 2.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		EvFx.play("chime", global_position, -6.0, 0.85)

func _kk(name_: String, pos: Vector3, rot := 0.0, s := 1.0) -> Node3D:
	var n := EvFx.model(KK + name_ + ".gltf")
	if n == null: return null
	EvFx.stylise(n, "kaykit")
	n.scale = Vector3.ONE * MED_SCALE * s
	n.position = pos
	n.rotation.y = rot
	return n

func _build_wagon(root: Node3D) -> void:
	# Props&Housing textured vardo (assets/custom/housing/prop_merchant_wagon.glb); the primitive build below is the fallback
	var kit: Node3D = HouseKit.furniture("prop_merchant_wagon", Color("4f8f96"))
	if kit:
		kit.name = "Wagon"
		kit.position = Vector3(0, 0, -2.2)
		kit.set_meta("kit", true)
		root.add_child(kit)
		var kl := Node3D.new()
		kl.position = Vector3(1.75, 2.2, 1.45)
		kit.add_child(kl)
		kl.add_child(EvFx.halo(1.4, Color(1.0, 0.75, 0.4, 0.7)))
		kl.add_child(EvFx.omni(Color("ffc274"), 1.4, 7.0))
		_bunting(root, Vector3(-2.2, 3.4, -1.2), Vector3(-2.0, 2.8, 2.0))
		_bunting(root, Vector3(2.2, 3.4, -1.2), Vector3(2.0, 2.8, 2.0))
		return
	# a storybook "vardo": rounded wooden body, pink barrel roof, big spoked wheels, round window
	var w := Node3D.new()
	w.name = "Wagon"
	w.position = Vector3(0, 0, -2.2)
	root.add_child(w)
	var wood := EvFx.toon(WOOD)
	var wood_d := EvFx.toon(Color("7a4a2a"))
	var trim := EvFx.toon(Color("f3c35a"))
	# wooden body (rounded corner posts) with a striped barrel roof whose lower half sits inside it
	var box := MeshInstance3D.new()
	var bxm := BoxMesh.new()
	bxm.size = Vector3(4.0, 1.5, 2.36)
	box.mesh = bxm
	box.material_override = wood
	box.position = Vector3(0, 1.72, 0)
	w.add_child(box)
	for cx in [-2.0, 2.0]:
		for cz in [-1.18, 1.18]:
			w.add_child(EvFx.cylinder(0.1, 0.1, 1.6, trim, Vector3(cx, 1.75, cz), 10))
	for k in 5:
		var plank := EvFx.cylinder(0.03, 0.03, 4.0, wood_d, Vector3(0, 1.1 + k * 0.3, 1.19), 6)
		plank.rotation.z = PI / 2
		w.add_child(plank)
	var chassis := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.4, 0.18, 2.5)
	chassis.mesh = bm
	chassis.material_override = wood_d
	chassis.position = Vector3(0, 0.92, 0)
	w.add_child(chassis)
	for k in 7:
		var stripe := EvFx.cylinder(1.17, 1.17, 0.6, EvFx.toon(PINK if k % 2 == 0 else CREAM), Vector3(-1.8 + k * 0.6, 2.45, 0), 28)
		stripe.rotation.z = PI / 2
		w.add_child(stripe)
	var ridge := EvFx.cylinder(0.07, 0.07, 4.4, trim, Vector3(0, 3.62, 0))
	ridge.rotation.z = PI / 2
	w.add_child(ridge)
	# round window with warm light
	var win := EvFx.torus(0.32, 0.42, trim, Vector3(0, 1.85, 1.22))
	win.rotation.x = PI / 2
	w.add_child(win)
	var glass := EvFx.cylinder(0.33, 0.33, 0.04, EvFx.glow(Color("ffd98a"), 1.2), Vector3(0, 1.85, 1.2))
	glass.rotation.x = PI / 2
	w.add_child(glass)
	# wheels
	for sx in [-1.45, 1.45]:
		for sz in [-1.2, 1.2]:
			var wheel := Node3D.new()
			wheel.name = "Wheel"
			wheel.position = Vector3(sx, 0.72, sz)
			w.add_child(wheel)
			var rim := EvFx.torus(0.6, 0.72, wood_d)
			rim.rotation.z = PI / 2
			wheel.add_child(rim)
			var hub := EvFx.cylinder(0.14, 0.14, 0.2, trim)
			hub.rotation.z = PI / 2
			wheel.add_child(hub)
			for k in 6:
				var sp := EvFx.cylinder(0.04, 0.04, 1.25, wood)
				sp.rotation.x = k * PI / 6.0
				wheel.add_child(sp)
	# hanging lantern by the door
	var lan := Node3D.new()
	lan.position = Vector3(1.9, 2.6, 1.1)
	w.add_child(lan)
	lan.add_child(EvFx.sphere(0.2, EvFx.glow(Color("ffc86a"), 2.5), Vector3.ZERO, Vector3(1, 1.25, 1)))
	lan.add_child(EvFx.cylinder(0.12, 0.2, 0.1, wood_d, Vector3(0, 0.27, 0)))
	lan.add_child(EvFx.halo(1.4, Color(1.0, 0.75, 0.4, 0.7)))
	lan.add_child(EvFx.omni(Color("ffc274"), 1.4, 7.0))
	# bunting from the roof to the stall posts
	_bunting(root, Vector3(-2.2, 3.4, -1.2), Vector3(-2.0, 2.8, 2.0))
	_bunting(root, Vector3(2.2, 3.4, -1.2), Vector3(2.0, 2.8, 2.0))

func _bunting(root: Node3D, a: Vector3, b: Vector3) -> void:
	var cols := [PINK, Color("ffd25e"), TEAL, CREAM, Color("b59bff")]
	var n := 7
	for i in n:
		var k := float(i + 0.5) / n
		var p := a.lerp(b, k) + Vector3(0, -sin(k * PI) * 0.45, 0)
		var flag := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.32, 0.36, 0.02)
		flag.mesh = pm
		flag.material_override = EvFx.toon(cols[i % cols.size()])
		flag.position = p
		flag.rotation = Vector3(0, PI / 2, PI)
		root.add_child(flag)

func _build_stall(root: Node3D) -> void:
	var stall := Node3D.new()
	stall.name = "Stall"
	stall.position = Vector3(0, 0, 1.0)
	root.add_child(stall)
	var wood := EvFx.toon(WOOD)
	for sx in [-2.0, 2.0]:
		stall.add_child(EvFx.cylinder(0.09, 0.11, 2.9, wood, Vector3(sx, 1.45, 1.0)))
		stall.add_child(EvFx.sphere(0.13, EvFx.toon(Color("f3c35a")), Vector3(sx, 2.95, 1.0)))
	# scalloped striped awning: slanted stripes + round scallops on the front edge
	for k in 8:
		var x := -1.875 + k * 0.536
		var s := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.54, 0.06, 2.4)
		s.mesh = bm
		s.material_override = EvFx.toon(PINK if k % 2 == 0 else CREAM)
		s.position = Vector3(x, 3.05, 0.0)
		s.rotation.x = -0.32
		stall.add_child(s)
		var sc := EvFx.sphere(0.27, EvFx.toon(PINK if k % 2 == 0 else CREAM), Vector3(x, 2.66, 1.16), Vector3(1, 0.75, 0.25))
		stall.add_child(sc)
	# counter with goods
	var counter := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(3.6, 0.95, 0.9)
	counter.mesh = cb
	counter.material_override = wood
	counter.position = Vector3(0, 0.48, 0.7)
	stall.add_child(counter)
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(3.8, 0.1, 1.05)
	top.mesh = tb
	top.material_override = EvFx.toon(Color("c48a55"))
	top.position = Vector3(0, 1.0, 0.7)
	stall.add_child(top)
	var cloth := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(3.0, 0.5, 0.02)
	cloth.mesh = clm
	cloth.material_override = EvFx.toon(TEAL)
	cloth.position = Vector3(0, 0.7, 1.16)
	stall.add_child(cloth)
	# wares on the counter (stock models where available, else little jars)
	var stock: Array = data("stock", [])
	for i in mini(stock.size(), 6):
		var it := ItemDB.get_item(String(stock[i].id))
		var m: Node3D = EvFx.model_any([String(it.get("model", ""))], "soft") if String(it.get("model", "")) != "" else null
		if m == null:
			m = Node3D.new()
			var jar_col: Color = [Color("ffd25e"), Color("9fe08a"), Color("b59bff"), Color("8fd6ff"), PINK][i % 5]
			m.add_child(EvFx.sphere(0.16, EvFx.gem(jar_col, 0.5), Vector3(0, 0.16, 0), Vector3(1, 1.2, 1)))
			m.add_child(EvFx.cylinder(0.08, 0.1, 0.08, EvFx.toon(WOOD), Vector3(0, 0.38, 0)))
		else:
			var b := EvFx.aabb_of(m)
			var big := maxf(b.size.x, maxf(b.size.y, b.size.z))
			if big > 0.01: m.scale = Vector3.ONE * (0.42 / big)
		m.position = Vector3(-1.5 + i * 0.6, 1.06, 0.72)
		m.rotation.y = randf() * TAU
		stall.add_child(m)
	# props around
	for e in [["barrel", Vector3(-2.7, 0, 0.4), 0.0, 1.0], ["crate_A_big", Vector3(2.8, 0, 0.2), 0.4, 0.9], ["sack", Vector3(2.4, 0, 1.4), 1.0, 1.0],
			["crate_A_small", Vector3(-2.6, 0, 1.6), 0.8, 1.0], ["bucket_water", Vector3(-3.2, 0, -1.0), 0.0, 1.0]]:
		var n := _kk(e[0], e[1], e[2], e[3])
		if n: root.add_child(n)

func _build_merchant(root: Node3D) -> void:
	_merchant = EvFx.model_any(["res://assets/custom/characters/merchant.glb", "res://assets/kaykit/characters/Mage.glb"], "soft")
	if _merchant == null: return
	for n in ["Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff"]:
		var c := _merchant.find_child(n, true, false)
		if c: c.visible = false
	_merchant.position = Vector3(0.6, 0, 0.95)
	_merchant.rotation.y = 0.0
	root.add_child(_merchant)
	_anim = _merchant.find_child("AnimationPlayer", true, false)
	if _anim and _anim.has_animation("Idle"):
		_anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		_anim.play("Idle")
	var nm := EvFx.title_label(MERCHANT, Color("fff6df"), 30)
	nm.position = Vector3(0.6, 2.75, 0.95)
	root.add_child(nm)

func _process(dt: float) -> void:
	if is_ending or _anim == null: return
	_wave_t -= dt
	if _wave_t <= 0.0:
		_wave_t = randf_range(6.0, 11.0)
		var me := local_player()
		if me and me.global_position.distance_to(global_position) < 12.0 and _anim.has_animation("Cheer"):
			_anim.play("Cheer", 0.2)
			_anim.queue("Idle")
			_bark_line()

func participation_centre() -> Vector3:
	return global_position

func on_started() -> void:
	EvFx.gather_villagers(global_position + global_transform.basis.z * 6.0, ["fennick"], 3.0, "chat")

func on_finished() -> void:
	EvFx.release_villagers(["fennick"])

## Saffi calls out to passers-by (lines from Narrative's flavour file).
func _bark_line() -> void:
	var lines: Array = EvFx.flavour(id).get("merchant_lines", [])
	if lines.is_empty() or _merchant == null: return
	var l := EvFx.title_label("\"%s\"" % String(lines[randi() % lines.size()]), Color("4a3426"), 26)
	l.outline_modulate = Color(1, 0.97, 0.9, 0.95)
	l.modulate = Color("4a3426")
	l.pixel_size = 0.006
	l.width = 700
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector3(0.6, 3.25, 0.95)
	get_node("Caravan").add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func _text(_player) -> String:
	return "Browse %s's Wares" % MERCHANT

func discount() -> float:
	return minf(0.25, 0.05 * float(participants() - 1))

func _browse(player) -> void:
	if player.has_method("face_towards"): player.face_towards(global_position)
	request("visit")
	if _anim and _anim.has_animation("Cheer"):
		_anim.play("Cheer", 0.2)
		_anim.queue("Idle")
	EvFx.play("chime", global_position, -10.0, 1.4)
	var stock: Array = data("stock", [])
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud and hud.has_method("supports_panel") and hud.supports_panel("merchant_shop"):
		Events.open_panel.emit("merchant_shop", {"title": "The Wandering Wagon", "stock": stock, "discount": discount(), "uid": uid})
		return
	if _panel and is_instance_valid(_panel): return
	_panel = EvPanel.new()
	_panel.setup(self, stock)
	get_node("/root/Main/WorldRoot/Events/EventHud").add_child(_panel)

func host_request(_peer: int, _action: String, _args: Array) -> void:
	pass  # visiting only marks participation (done by the manager)

func host_rewards(_peer: int, _n: int) -> Dictionary:
	return {}

func ending() -> void:
	if _panel and is_instance_valid(_panel): _panel.close()
	var root := get_node_or_null("Caravan")
	if root and fresh():
		var tw := root.create_tween()
		tw.tween_property(root, "position", root.position + Vector3(0, 0, -16), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(root, "scale", Vector3(0.01, 0.01, 0.01), 0.6).set_delay(1.8)
		await tw.finished
	else:
		await super.ending()
