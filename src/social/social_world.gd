class_name SocialWorld
extends Node3D
## The village props for Social: Help Board (+ Collection Box mailbox + Token Stall), Community Board, the Trading
## Post pavilion with 4 booths, and permanent plaza decorations unlocked by Community Goals.
## Positions come from World markers (help_board, trading_post, trading_booth_1..4, community_board, plaza_unlock_1..5)
## with fallbacks. Models: Lookdev's dedicated help_board / trade_booth when they exist, else assembled from Lookdev decor.

const BLD := "res://assets/custom/environment/buildings/"
const DEC := "res://assets/custom/environment/decor/"
const FALLBACK := {
	"help_board": [Vector3(11, 0, 15), 0.0],
	"community_board": [Vector3(-11, 0, 14), 0.0],
	"trading_post": [Vector3(-17, 0, -20), 0.0],
}
const BOOTH_RADIUS := 4.4
const UNLOCK_MODELS := {
	"plaza_flower_tubs": [DEC + "planter.glb", DEC + "flowers_pink.glb", DEC + "flower_pot_yellow.glb"],
	"plaza_lantern_arch": [DEC + "garden_arch.glb", DEC + "lantern.glb"],
	"plaza_harvest_cart": [DEC + "cart.glb", DEC + "pumpkin_pile.glb", DEC + "basket_apples.glb"],
	"plaza_bunting": [DEC + "bunting.glb"],
	"plaza_fountain_lights": [DEC + "string_lights.glb", DEC + "lantern_post.glb"],
}

var mgr: Node
var world: Node
var board_root: Node3D
var notes_root: Node3D
var board_face := AABB()
var cboard_root: Node3D
var goal_label: Label3D
var goal_bars: Array = []
var post_root: Node3D
var booth_nodes: Dictionary = {}      # i -> {root, label, bubble, stand: Vector3}
var unlock_root: Node3D
var _shown_unlocks: Dictionary = {}
var _bob_t := 0.0
var box_label: Label3D

func build(p_mgr: Node) -> void:
	mgr = p_mgr
	world = mgr.get_parent().get_node_or_null("World") if mgr.get_parent() else null
	_build_help_board()
	_build_community_board()
	_build_trading_post()
	unlock_root = Node3D.new()
	unlock_root.name = "PlazaUnlocks"
	add_child(unlock_root)
	refresh()
	refresh_booths()

# ------------------------------------------------------------------ helpers
func _marker(n: String) -> Array:
	if world and world.has_method("markers") and world.markers().has(n):
		var yaw := 0.0
		if world.has_method("get_marker_yaw"):
			yaw = float(world.get_marker_yaw(n))
		return [world.get_marker(n), yaw]
	if FALLBACK.has(n):
		var p: Vector3 = FALLBACK[n][0]
		return [Vector3(p.x, _ground(p.x, p.z), p.z), _face_plaza(p)]
	return []

func _face_plaza(p: Vector3) -> float:
	# yaw so the model's front (−Z) looks at the plaza centre
	var d := Vector3(-p.x, 0, -p.z)
	return atan2(-d.x, -d.z) if d.length() > 0.1 else 0.0

func _ground(x: float, z: float) -> float:
	if world and world.has_method("height_at"):
		return float(world.height_at(x, z))
	return 0.0

func _model(path: String, width := 0.0, height := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var n: Node3D = ps.instantiate()
	var ld = load("res://src/lookdev/lookdev.gd") if ResourceLoader.exists("res://src/lookdev/lookdev.gd") else null
	if ld:
		ld.apply(n)
	if width > 0.0 or height > 0.0:
		var bb := _aabb(n)
		var s := 1.0
		if width > 0.0 and bb.size.x > 0.01:
			s = width / max(bb.size.x, bb.size.z)
		elif height > 0.0 and bb.size.y > 0.01:
			s = height / bb.size.y
		n.scale = Vector3.ONE * s
	return n

static func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p and p != n:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var bb := xf * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

func _place(parent: Node3D, n: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	if n == null: return null
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n

func _label(text: String, size := 64, color := Color("fff7e8"), outline := Color("6b4529")) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiStyle.font("bold")
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_modulate = outline
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.fixed_size = false
	l.double_sided = true
	return l

func _spot(parent: Node3D, pos: Vector3, text_fn: Callable, act_fn: Callable, radius := 2.8) -> SocialSpot:
	var s := SocialSpot.new()
	s.text_fn = text_fn
	s.act_fn = act_fn
	s.radius = radius
	parent.add_child(s)
	s.position = pos
	return s

func _soft_light(parent: Node3D, pos: Vector3, energy := 0.8, color := Color("ffcf8a")) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 4.5
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 10.0
	parent.add_child(l)
	l.position = pos

func _player_face(player, target: Vector3) -> void:
	if player and player.has_method("face_towards"):
		player.face_towards(target)

# ------------------------------------------------------------------ Help Board
func _build_help_board() -> void:
	var m := _marker("help_board")
	board_root = Node3D.new()
	board_root.name = "HelpBoard"
	add_child(board_root)
	board_root.position = m[0]
	board_root.rotation.y = m[1]
	var board := _model(BLD + "help_board.glb") if ResourceLoader.exists(BLD + "help_board.glb") else _model(BLD + "notice_board.glb", 2.6)
	if board == null:
		board = _fallback_board()
	_place(board_root, board, Vector3.ZERO)
	var bb := _aabb(board)
	bb = Transform3D(Basis.from_scale(board.scale), Vector3.ZERO) * bb
	board_face = bb
	# little roof sign
	var title := _label("Help Board", 56, Color("fff1cc"))
	title.position = Vector3(0, bb.end.y + 0.35, 0)
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	board_root.add_child(title)
	notes_root = Node3D.new()
	notes_root.name = "Notes"
	board_root.add_child(notes_root)
	# Collection Box (mailbox) on the left, Token Stall on the right (−Z is the front)
	var half: float = max(1.4, bb.size.x * 0.5)
	var mb := _place(board_root, _model(DEC + "mailbox.glb", 0.0, 1.25), Vector3(-half - 0.7, 0, -0.2), 0.0)
	box_label = _label("", 40, Color("fff7e8"))
	box_label.position = Vector3(-half - 0.7, 1.75, -0.2)
	board_root.add_child(box_label)
	_place(board_root, _model(DEC + "flower_pot.glb", 0.0, 0.7), Vector3(-half - 0.1, 0, -0.55))
	_place(board_root, _model(DEC + "flowers_wild.glb", 1.4), Vector3(half * 0.3, 0, -0.65))
	var stall := Node3D.new()
	stall.name = "TokenStall"
	board_root.add_child(stall)
	stall.position = Vector3(half + 1.3, 0, -0.1)
	_place(stall, _model(DEC + "patio_table.glb", 1.3), Vector3.ZERO)
	_place(stall, _model(DEC + "birdhouse.glb", 0.0, 0.45), Vector3(-0.3, 0.78, 0.05))
	_place(stall, _model(DEC + "mushrooms_glow.glb", 0.0, 0.28), Vector3(0.3, 0.78, -0.05))
	_place(stall, _model(DEC + "lantern_post.glb", 0.0, 2.3), Vector3(0.95, 0, 0.35))
	_soft_light(stall, Vector3(0.9, 2.1, 0.1), 0.7)
	var st_label := _label("Token Stall", 40, Color("ffe6a8"))
	st_label.position = Vector3(0, 1.7, 0)
	stall.add_child(st_label)
	_spot(board_root, Vector3(0, 1.2, -0.4), func(_p): return "Read the Help Board",
		_open_tab.bind(board_root, "requests"), 2.9)
	if mb:
		_spot(board_root, Vector3(-half - 0.7, 1.0, -0.2), _box_text, _open_tab.bind(board_root, "box"), 2.2)
	_spot(stall, Vector3(0, 1.0, 0), func(_p): return "Browse the Token Stall",
		_open_tab.bind(stall, "tokens"), 2.3)

func _open_tab(player, at: Node3D, tab: String) -> void:
	_player_face(player, at.global_position)
	mgr.open_board(tab)

func _box_text(_p) -> String:
	var n: int = mgr.box_count()
	return "Open Collection Box (%d)" % n if n > 0 else "Open Collection Box"

func _fallback_board() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.4, 1.5, 0.12)
	mi.mesh = bm
	mi.position = Vector3(0, 1.4, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c4925f")
	mi.material_override = mat
	n.add_child(mi)
	return n

## Pinned notes: one parchment card per open request (max 8) with the item icon.
func _refresh_notes() -> void:
	if notes_root == null: return
	for c in notes_root.get_children(): c.queue_free()
	var reqs: Array = mgr.requests()
	var n: int = min(reqs.size(), 8)
	if n == 0: return
	var w: float = board_face.size.x * 0.62
	var y0: float = board_face.position.y + board_face.size.y * 0.42
	var y1: float = board_face.position.y + board_face.size.y * 0.72
	var z: float = board_face.position.z - 0.03
	var cols: int = min(4, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var r: Dictionary = reqs[i]
		var col := i % cols
		var row := i / cols
		var x: float = -w * 0.5 + w * (col + 0.5) / cols
		var y: float = y1 - row * (y1 - y0)
		var card := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.36, 0.42)
		card.mesh = q
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color("fdf3dc"), Color("fbe7c6"), Color("f6efe0")][i % 3]
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		card.material_override = mat
		card.position = Vector3(x, y, z)
		card.rotation = Vector3(0, PI, rng.randf_range(-0.12, 0.12))
		notes_root.add_child(card)
		var pin := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.025
		sm.height = 0.05
		pin.mesh = sm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = [UiStyle.BERRY, UiStyle.SKY, UiStyle.LEAF, UiStyle.GOLD][i % 4]
		pin.material_override = pm
		pin.position = Vector3(x, y + 0.17, z - 0.02)
		notes_root.add_child(pin)
		var tex: Texture2D = UiItemIcon.icon_for(String(r.item))
		if tex:
			var sp := Sprite3D.new()
			sp.texture = tex
			sp.pixel_size = 0.24 / max(1, tex.get_width())
			sp.position = Vector3(x, y + 0.03, z - 0.012)
			sp.rotation = Vector3(0, PI, card.rotation.z)
			sp.double_sided = true
			notes_root.add_child(sp)
		var l := Label3D.new()
		l.text = "%d/%d" % [int(r.got), int(r.qty)]
		l.font = UiStyle.font("bold")
		l.font_size = 30
		l.pixel_size = 0.004
		l.modulate = UiStyle.INK
		l.outline_size = 0
		l.position = Vector3(x, y - 0.14, z - 0.012)
		l.rotation = Vector3(0, PI, card.rotation.z)
		notes_root.add_child(l)

# ------------------------------------------------------------------ Community Board
func _build_community_board() -> void:
	var m := _marker("community_board")
	cboard_root = Node3D.new()
	cboard_root.name = "CommunityBoard"
	add_child(cboard_root)
	cboard_root.position = m[0]
	cboard_root.rotation.y = m[1]
	var board := _model(BLD + "community_board.glb") if ResourceLoader.exists(BLD + "community_board.glb") else _model(BLD + "notice_board.glb", 2.4)
	if board == null: board = _fallback_board()
	_place(cboard_root, board, Vector3.ZERO)
	var bb := Transform3D(Basis.from_scale(board.scale), Vector3.ZERO) * _aabb(board)
	_place(cboard_root, _model(DEC + "bunting.glb", 3.2), Vector3(0, bb.end.y - 0.2, -0.15))
	_place(cboard_root, _model(DEC + "flower_bed.glb", 1.2), Vector3(-1.6, 0, -0.4))
	_place(cboard_root, _model(DEC + "flower_bed.glb", 1.2), Vector3(1.6, 0, -0.4))
	var title := _label("Community Goals", 56, Color("fff1cc"))
	title.position = Vector3(0, bb.end.y + 0.4, 0)
	title.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	cboard_root.add_child(title)
	goal_label = _label("", 34, Color("fff7e8"))
	goal_label.position = Vector3(0, bb.end.y + 0.0, -0.2)
	goal_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	cboard_root.add_child(goal_label)
	_soft_light(cboard_root, Vector3(0, bb.end.y + 0.3, -0.8), 0.6)
	_spot(cboard_root, Vector3(0, 1.2, -0.4), func(_p): return "Read the Community Board",
		_open_tab.bind(cboard_root, "community"), 2.9)

func _refresh_goal_label() -> void:
	if goal_label == null: return
	var lines := []
	for g in mgr.goals():
		var pct := int(100.0 * float(g.progress) / max(1.0, float(g.target)))
		lines.append("%s  %d%%" % [g.title, pct])
	goal_label.text = "\n".join(lines)

# ------------------------------------------------------------------ Trading Post
func _build_trading_post() -> void:
	var m := _marker("trading_post")
	post_root = Node3D.new()
	post_root.name = "TradingPost"
	add_child(post_root)
	post_root.position = m[0]
	_place(post_root, _model(DEC + "lantern_post.glb", 0.0, 2.8), Vector3.ZERO)
	_soft_light(post_root, Vector3(0, 2.6, 0), 1.0)
	var sign_l := _label("Trading Post", 64, Color("fff1cc"))
	sign_l.position = Vector3(0, 3.4, 0)
	post_root.add_child(sign_l)
	var booth_path := ""
	for p in [BLD + "trade_booth.glb", BLD + "market_stall.glb"]:
		if ResourceLoader.exists(p):
			booth_path = p
			break
	for i in SocialCore.BOOTH_COUNT:
		var ang := TAU * (float(i) + 0.5) / SocialCore.BOOTH_COUNT
		var bp := Vector3(sin(ang), 0, cos(ang)) * BOOTH_RADIUS
		var custom := "trading_booth_%d" % (i + 1)
		var wp: Vector3 = post_root.position + bp
		if world and world.has_method("markers") and world.markers().has(custom):
			wp = world.get_marker(custom)
			bp = wp - post_root.position
		bp.y = _ground(wp.x, wp.z) - post_root.position.y
		var root := Node3D.new()
		root.name = "Booth%d" % (i + 1)
		post_root.add_child(root)
		root.position = bp
		var to_c := -Vector3(bp.x, 0, bp.z).normalized()
		root.rotation.y = atan2(-to_c.x, -to_c.z)     # front (−Z) faces the pavilion centre
		var tint_variant := BLD + ("trade_booth_rose.glb" if i % 2 == 0 else "trade_booth_teal.glb")
		var model := _model(tint_variant, 2.4) if ResourceLoader.exists(tint_variant) else (_model(booth_path, 2.6) if booth_path != "" else null)
		if model == null: model = _fallback_board()
		_place(root, model, Vector3.ZERO)
		_place(root, _model(DEC + "crate_produce.glb", 0.0, 0.6), Vector3(1.35, 0, 0.3), 0.3)
		var lbl := _label("", 44)
		lbl.position = Vector3(0, 3.1, 0)
		root.add_child(lbl)
		var bubble := _label("", 40, Color("4a3426"), Color("fff7e8"))
		bubble.position = Vector3(0, 3.65, 0)
		root.add_child(bubble)
		booth_nodes[i] = {"root": root, "label": lbl, "bubble": bubble}
		_spot(root, Vector3(0, 1.0, -1.3), _booth_text.bind(i), _booth_act.bind(i), 2.4)
	# bunting between booths
	for i in SocialCore.BOOTH_COUNT:
		var ang := TAU * float(i) / SocialCore.BOOTH_COUNT
		var p := Vector3(sin(ang), 0, cos(ang)) * (BOOTH_RADIUS + 0.4)
		var bn := _model(DEC + "string_lights.glb", 3.0)
		if bn:
			_place(post_root, bn, Vector3(p.x, 2.4, p.z), ang + PI * 0.5)

func booth_position(i: int) -> Vector3:
	if not booth_nodes.has(i): return Vector3.INF
	var root: Node3D = booth_nodes[i].root
	return root.to_global(Vector3(0, 0, -1.4)) if root.is_inside_tree() else Vector3.INF

func _booth_text(_player, i: int) -> String:
	var b: Dictionary = mgr.booths.get(i, {})
	var me: String = mgr.my_name()
	if b.is_empty() or String(b.get("a", "")) == "":
		return "Open a trading booth"
	if b.a == me or b.b == me:
		return "Open trade window"
	if String(b.get("b", "")) == "":
		return "Trade with %s" % b.a
	return ""

func _booth_act(player, i: int) -> void:
	_player_face(player, booth_nodes[i].root.global_position)
	var b: Dictionary = mgr.booths.get(i, {})
	var me: String = mgr.my_name()
	if not b.is_empty() and (b.a == me or b.b == me):
		Events.open_panel.emit("trade", {"booth": i})
		return
	mgr.booth_join(i)

func refresh_booths() -> void:
	for i in booth_nodes:
		var b: Dictionary = mgr.booths.get(i, {})
		var lbl: Label3D = booth_nodes[i].label
		var bub: Label3D = booth_nodes[i].bubble
		var a := String(b.get("a", ""))
		var c := String(b.get("b", ""))
		if a == "":
			lbl.text = "Booth %d · free" % (i + 1)
			lbl.modulate = Color("e9f6dd")
			bub.text = ""
		elif c == "":
			lbl.text = "Occupied by %s" % a
			lbl.modulate = Color("fff1cc")
			bub.text = "Come trade with me!"
		else:
			lbl.text = "%s & %s trading" % [a, c]
			lbl.modulate = Color("ffd9cf")
			bub.text = ""
		bub.visible = bub.text != ""

func _process(delta: float) -> void:
	_bob_t += delta
	for i in booth_nodes:
		var bub: Label3D = booth_nodes[i].bubble
		if bub.visible:
			bub.position.y = 3.65 + sin(_bob_t * 2.2 + i) * 0.08

# ------------------------------------------------------------------ refresh from the replicated view
func refresh() -> void:
	if mgr == null: return
	_refresh_notes()
	_refresh_goal_label()
	if box_label:
		var n: int = mgr.box_count()
		box_label.text = "%d waiting" % n if n > 0 else ""
		box_label.visible = n > 0
	_refresh_unlocks()

func _refresh_unlocks() -> void:
	var ul: Array = mgr.view.get("unlocked", [])
	var idx := 0
	for id in ul:
		idx += 1
		if _shown_unlocks.has(id) or not UNLOCK_MODELS.has(id):
			continue
		var spot := "plaza_unlock_%d" % idx
		var pos: Vector3
		var yaw := 0.0
		if world and world.has_method("markers") and world.markers().has(spot):
			pos = world.get_marker(spot)
			if world.has_method("get_marker_yaw"): yaw = world.get_marker_yaw(spot)
		else:
			var ang := 0.6 + idx * 1.25
			pos = Vector3(cos(ang) * 17.0, 0, sin(ang) * 17.0)
			pos.y = _ground(pos.x, pos.z)
			yaw = _face_plaza(pos)
		var root := Node3D.new()
		root.name = id
		unlock_root.add_child(root)
		root.position = pos
		root.rotation.y = yaw
		var paths: Array = UNLOCK_MODELS[id]
		for j in paths.size():
			var off := Vector3((j - (paths.size() - 1) * 0.5) * 1.3, 0, 0)
			_place(root, _model(paths[j], 0.0 if j > 0 else 0.0), off)
		if id in ["plaza_lantern_arch", "plaza_fountain_lights"]:
			_soft_light(root, Vector3(0, 2.4, 0), 0.9)
		root.scale = Vector3.ONE * 0.01
		var tw := create_tween()
		tw.tween_property(root, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_shown_unlocks[id] = true
