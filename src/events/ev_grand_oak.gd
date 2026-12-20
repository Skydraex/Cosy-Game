extends "res://src/events/event_base.gd"
## The Grand Old Oak: an ancient, glowing tree rises at the forest's edge. Anyone with an axe can
## chop (any tier). Its health scales with the number of players online so it's a group effort.
## Chips drop the odd Elder Log; when it falls every helper gets Elder Logs, Starwood and (in co-op,
## or with luck) an Elder Acorn, scaled by participants.

const EvBar = preload("res://src/events/ev_bar.gd")
const TREE_PATHS := ["res://assets/custom/environment/trees/elder.glb", "res://assets/custom/environment/trees/oak.glb",
	"res://assets/kaykit/medieval/decoration/nature/tree_single_A.gltf"]
const STUMP_PATHS := ["res://assets/custom/environment/trees/elder_stump.glb", "res://assets/custom/environment/trees/oak_stump.glb"]
const TREE_H := 15.0
const LEAF := Color("b5e37a")
const GOLD := Color("ffe28a")

var _tree: Node3D
var _pivot: Node3D
var _bar: Node3D
var _title: Label3D
var _leaves: CPUParticles3D
var _felled := false
var _hits_by: Dictionary = {}     # host: peer -> hits (for chip drops)

static func pick(rng: RandomNumberGenerator, _mgr) -> Dictionary:
	var f: Vector3 = Layout.FOREST.center
	var toward := (Layout.VILLAGE - f).normalized()
	var edge := f + toward * float(Layout.FOREST.radius) * 0.62
	edge = EvFx.marker("grand_oak_glade", edge)
	var p := EvFx.find_land(rng, edge, 10.0, true)
	var hp := 26.0 + 16.0 * maxi(1, Net.players.size())
	return {"pos": p, "data": {"hp": hp, "max_hp": hp, "felled": false}}

func build() -> void:
	linger = 9.0
	# soft magical glade under the tree
	add_child(EvFx.ground_glow(9.0, Color(0.6, 0.85, 0.4, 0.35), null, 1.0))
	var runes := EvFx.ground_glow(6.5, Color(1.0, 0.88, 0.5, 0.55), EvFx.ring_tex(), 1.0)
	runes.name = "Runes"
	add_child(runes)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	_tree = EvFx.model_any(TREE_PATHS, "nature")
	if _tree == null:
		_tree = _fallback_tree()
	_pivot.add_child(_tree)
	EvFx.fit_height(_tree, TREE_H)
	_tree.scale *= Vector3(1.15, 1.0, 1.15)
	EvFx.overlay(_tree, Color(1.0, 0.9, 0.55), 0.25, 0.18)
	# floating golden motes and drifting leaves
	var m := EvFx.motes(GOLD, 40, 6.0, 4.0, 0.22)
	add_child(m)
	_leaves = EvFx.falling(LEAF, 26, Vector3(5, 0.5, 5), 0.3)
	_leaves.position = Vector3(0, TREE_H * 0.7, 0)
	add_child(_leaves)
	add_child(EvFx.omni(Color(1.0, 0.85, 0.5), 2.0, 16.0, Vector3(0, 6, 0)))
	# collision so you walk around the trunk
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 6.0
	cs.shape = cyl
	cs.position.y = 3.0
	body.add_child(cs)
	body.name = "Body"
	add_child(body)
	_bar = EvBar.new()
	_bar.width = 3.2
	_bar.color = Color("8fd06a")
	_bar.position = Vector3(0, 5.6, 0)
	add_child(_bar)
	_title = EvFx.title_label("The Grand Old Oak")
	_title.position = Vector3(0, 6.3, 0)
	add_child(_title)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		spawn_interact(Vector3(cos(a), 0, sin(a)) * 1.6, _text, _chop, 2.9, "oak")
	if fresh():
		_rise()

func _fallback_tree() -> Node3D:
	var t := Node3D.new()
	var bark := EvFx.toon(Color("7a5236"))
	t.add_child(EvFx.cylinder(0.7, 1.2, 7.0, bark, Vector3(0, 3.5, 0), 12))
	var leaf := EvFx.toon(Color("6fae4a"))
	for o in [Vector3(0, 9, 0), Vector3(2.4, 7.5, 0.5), Vector3(-2.2, 7.8, -0.6), Vector3(0.3, 8, 2.3), Vector3(-0.4, 7.6, -2.3)]:
		t.add_child(EvFx.sphere(2.8, leaf, o))
	return t

func _rise() -> void:
	_pivot.scale = Vector3(0.6, 0.02, 0.6)
	EvFx.burst(self, global_position + Vector3(0, 0.5, 0), Color("c9a77a"), 40, 5.0, 0.6)
	EvFx.play("whoosh", global_position, 2.0, 0.6)
	var tw := _pivot.create_tween()
	tw.tween_property(_pivot, "scale", Vector3(1.05, 1.08, 1.05), 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pivot, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): EvFx.burst(self, global_position + Vector3(0, 9, 0), GOLD, 50, 5.0, 0.4))

func participation_centre() -> Vector3:
	return global_position

func on_started() -> void:
	EvFx.gather_villagers(global_position + Vector3(6, 0, 5), ["juniper", "rowan"], 2.0, "cheer")

func on_finished() -> void:
	EvFx.release_villagers(["juniper", "rowan"])

func _process(dt: float) -> void:
	if _felled or _tree == null: return
	# gentle breathing sway
	var t := Time.get_ticks_msec() * 0.001
	_tree.rotation.z = sin(t * 0.7) * 0.012
	_tree.rotation.x = sin(t * 0.53) * 0.01
	var r := get_node_or_null("Runes")
	if r: r.rotation.y += dt * 0.15

# ------------------------------------------------------------------ data
func on_data(key: String, value) -> void:
	match key:
		"hp":
			var mx := float(data("max_hp", 1.0))
			if _bar: _bar.set_value(float(value) / maxf(mx, 1.0))
		"felled":
			if bool(value) and not _felled:
				_fell(fresh())

func _text(_player) -> String:
	if _felled: return ""
	if Inventory.best_tool("axe").is_empty():
		return "Chop the Grand Old Oak  (needs an Axe)"
	return "Chop the Grand Old Oak"

func _chop(player) -> void:
	if Inventory.best_tool("axe").is_empty():
		Events.toast.emit("You need an Axe to help chop the Grand Old Oak.", "warn")
		EvFx.sfx("fail")
		return
	var held := best_tool_model("axe", "res://assets/custom/tools/axe.glb")
	var guard := 0
	while guard < 60 and not _felled and is_instance_valid(player) and not is_ending:
		guard += 1
		var target := global_position + Vector3(0, 1.2, 0)
		var ok := await swing(player, "axe", target, "1H_Melee_Attack_Chop", held, 0.45, func():
			_hit_fx(player.global_position)
			request("hit", [maxi(1, tool_tier("axe"))]))
		if not ok or not near(player, global_position, 4.6):
			break

func _hit_fx(from: Vector3) -> void:
	if _tree == null: return
	var dir := (from - global_position)
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var at := global_position + dir * 1.1 + Vector3(0, 1.3, 0)
	EvFx.sfx("chop", at)
	EvFx.burst(self, at, GOLD, 12, 3.0, 0.22)
	EvFx.burst(self, global_position + Vector3(0, TREE_H * 0.65, 0), LEAF, 10, 2.0, 0.35)
	var tw := _tree.create_tween()
	var base := _tree.rotation
	tw.tween_property(_tree, "rotation", base + Vector3(-dir.z * 0.025, 0, dir.x * 0.025), 0.07)
	tw.tween_property(_tree, "rotation", base, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func on_fx(fx_name: String, args: Array) -> void:
	if fx_name == "hit" and int(args[0]) != Net.my_id():
		var p := player_of(int(args[0]))
		_hit_fx(p.global_position if p else global_position + Vector3.FORWARD)

func host_request(peer: int, action: String, args: Array) -> void:
	if action != "hit" or bool(data("felled", false)): return
	var tier := int(args[0]) if args.size() > 0 else 1
	var dmg := 1.0 + 0.5 * float(clampi(tier, 1, 5) - 1)
	var hp := float(data("hp", 1.0)) - dmg
	fx("hit", [peer])
	_hits_by[peer] = int(_hits_by.get(peer, 0)) + 1
	if int(_hits_by[peer]) % 4 == 0:
		grant(peer, {"items": {"elder_log": 1}, "xp": {"woodcutting": 15}})
	else:
		grant(peer, {"xp": {"woodcutting": 6}})
	if hp <= 0.0:
		set_data("hp", 0.0)
		set_data("felled", true)
		complete()
	else:
		set_data("hp", hp)

func _fell(animate: bool) -> void:
	_felled = true
	for n in find_children("*", "", true, false):
		if n.has_method("disable"): n.disable()
	if _bar: _bar.visible = false
	if _title: _title.text = "Timber!"
	var body := get_node_or_null("Body")
	if body: body.queue_free()
	_leaves.emitting = false
	if not animate:
		_pivot.visible = false
		_stump()
		return
	var me := local_player()
	var away := Vector3(1, 0, 0)
	if me:
		away = global_position - me.global_position
		away.y = 0
		away = away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
	var axis := Vector3.UP.cross(away).normalized()
	EvFx.sfx("tree_fall", global_position)
	EvFx.play("whoosh", global_position, 3.0, 0.5)
	var tw := _pivot.create_tween()
	var target := Basis(axis, PI * 0.46)
	tw.tween_method(func(f: float): _pivot.basis = Basis(axis, f * PI * 0.46), 0.0, 1.0, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_instance_valid(self): return
	_pivot.basis = target
	var land := global_position + away * TREE_H * 0.6
	EvFx.play("thud", land, 4.0, 0.7)
	EvFx.burst(self, land + Vector3(0, 1, 0), LEAF, 70, 7.0, 0.5)
	EvFx.burst(self, land + Vector3(0, 1.5, 0), GOLD, 60, 6.0, 0.4)
	_stump()
	await get_tree().create_timer(0.9).timeout
	if not is_instance_valid(self): return
	var tw2 := _pivot.create_tween()
	tw2.tween_property(_pivot, "scale", Vector3(0.01, 0.01, 0.01), 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw2.tween_callback(func():
		EvFx.burst(self, land + Vector3(0, 1, 0), GOLD, 80, 5.0, 0.45)
		EvFx.play("twinkle", land))

func _stump() -> void:
	var s := EvFx.model_any(STUMP_PATHS, "nature")
	if s == null:
		s = Node3D.new()
		s.add_child(EvFx.cylinder(1.3, 1.6, 1.2, EvFx.toon(Color("7a5236")), Vector3(0, 0.6, 0), 14))
	add_child(s)
	var b := EvFx.aabb_of(s)
	var w := maxf(b.size.x, b.size.z)
	if w > 0.01: s.scale = Vector3.ONE * (3.2 / w)
	pop_in(s, 0.0, 0.5)
	var sp := EvFx.sparkles(GOLD, 22, Vector3(1.5, 0.8, 1.5), 0.25, 0.6)
	sp.position = Vector3(0, 1.2, 0)
	add_child(sp)

func host_rewards(_peer: int, n: int) -> Dictionary:
	if not bool(data("felled", false)):
		return {}     # it wandered back into the forest: no completion bonus
	var mult := EvDefs.coop_mult(n)
	var items := {"elder_log": int(round(3 * mult)), "starwood_log": 1 + (1 if n >= 3 else 0)}
	if n >= 2 or randf() < 0.25:
		items["elder_acorn"] = 1
	var note := "The Grand Old Oak falls!" if n <= 1 else "The Grand Old Oak falls - %d lumberjacks!" % n
	return {"items": items, "xp": {"woodcutting": int(60 * mult)}, "note": note, "big": true}

func reward_on_timeout() -> bool:
	return false

func ending() -> void:
	if not _felled:
		# it sinks back into the earth
		EvFx.burst(self, global_position + Vector3(0, 1, 0), Color("c9a77a"), 40, 4.0, 0.5)
		var tw := _pivot.create_tween()
		tw.tween_property(_pivot, "scale", Vector3(0.6, 0.02, 0.6), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await tw.finished
	else:
		await super.ending()
