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
const BOOTH_RADIUS := 8.0            # 4 full-size stalls (6.5 m wide at file scale) round the lantern
const LAMP_HEIGHT := 3.4             # STYLE_GUIDE 12a: lamp posts 3.2-3.8 m
const UNLOCK_MODELS := {
	"plaza_flower_tubs": [DEC + "planter.glb", DEC + "flowers_pink.glb", DEC + "flower_pot_yellow.glb"],
	"plaza_lantern_arch": [DEC + "garden_arch.glb", DEC + "lantern.glb"],
	"plaza_harvest_cart": [DEC + "cart.glb", DEC + "pumpkin_pile.glb", DEC + "basket_apples.glb"],
	"plaza_bunting": [DEC + "bunting.glb"],
	"plaza_fountain_lights": [DEC + "string_lights.glb", DEC + "lantern_post.glb"],
}
## SPEC v35 / P84: where each piece of an unlock stands (local x, metres; front -Z), so no two pieces intersect.
## World gives every unlock its own spot sized for it (marker "plaza_unlock_<id>").
const UNLOCK_LAYOUT := {
	"plaza_flower_tubs": [0.0, -1.25, 1.2],
	"plaza_lantern_arch": [0.0, 1.75],
	"plaza_harvest_cart": [-0.5, 2.9, -2.2],
	"plaza_bunting": [0.0],
	"plaza_fountain_lights": [0.0, 3.8],
}

var mgr: Node
var world: Node
var board_root: Node3D
var notes_root: Node3D
var board_face := AABB()
var cboard_root: Node3D
var goal_fills: Array = []            # progress bars on the Community Board face (one per running goal)
var goal_bars: Array = []
var post_root: Node3D
var booth_nodes: Dictionary = {}      # i -> {root, lamp: MeshInstance3D (state light), mat}
var unlock_root: Node3D
var _shown_unlocks: Dictionary = {}
var _bob_t := 0.0
var box_flag: Node3D                  # mailbox flag: raised while something waits in your Collection Box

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

## No floating world text (playtest P18): sites carry a small wooden plaque with a painted icon instead, and the
## name appears only in the HUD interact prompt when you are near.
func _plaque(parent: Node3D, icon: String, pos: Vector3, size := 0.5, yaw := 0.0) -> Node3D:
	var pl: Node3D = GameplayAssets.icon_plaque(icon, size)
	parent.add_child(pl)
	pl.position = pos
	pl.rotation.y = yaw
	return pl

func _box_mesh(size: Vector3, col: Color, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	mi.material_override = m
	return mi

## A string_lights / bunting garland standing on its own two posts. The models are 6.2 m wide and 3.4 m tall WITH posts
## from the ground, so they must sit ON the ground (P12: they used to be lifted 2.4 m and floated).
func _garland(parent: Node3D, path: String, local: Vector3, yaw: float, height := 3.0) -> Node3D:
	var n := _model(path, 0.0, maxf(height, 0.0))      # 0 = file size; never smaller than the file
	if n == null: return null
	if n.scale.x < 1.0: n.scale = Vector3.ONE
	parent.add_child(n)
	n.position = local
	n.rotation.y = yaw
	var gp: Vector3 = parent.position + local.rotated(Vector3.UP, parent.rotation.y)    # parents are direct children of the site
	n.position.y = _ground(gp.x, gp.z) - parent.position.y - _aabb(n).position.y * n.scale.y
	return n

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

## A lantern post scaled UP to lamp-post height (never below file size) with its light AT the lantern head.
func _lamp(parent: Node3D, pos: Vector3, energy := 0.8) -> Node3D:
	var n := _model(DEC + "lantern_post.glb", 0.0, LAMP_HEIGHT)
	if n == null: return null
	_place(parent, n, pos)
	var bb := _aabb(n)
	_soft_light(parent, pos + Vector3(bb.end.x * 0.8, bb.end.y * 0.85, 0) * n.scale.x, energy)
	return n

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
	var board := _model(BLD + "help_board.glb") if ResourceLoader.exists(BLD + "help_board.glb") else _model(BLD + "notice_board.glb")    # file size: 3.4 m wide, 3.3 m tall
	if board == null:
		board = _fallback_board()
	_place(board_root, board, Vector3.ZERO)
	var bb := _aabb(board)
	bb = Transform3D(Basis.from_scale(board.scale), Vector3.ZERO) * bb
	board_face = bb
	# icon plaque on the roof beam (front and back)
	_plaque(board_root, "neighbour_mailbox", Vector3(0, bb.end.y + 0.02, bb.position.z + bb.size.z * 0.5), 0.42)
	notes_root = Node3D.new()
	notes_root.name = "Notes"
	board_root.add_child(notes_root)
	# Collection Box (mailbox) on the left, Token Stall on the right (−Z is the front)
	var half: float = max(1.4, bb.size.x * 0.5)
	var mb := _place(board_root, _model(DEC + "mailbox.glb"), Vector3(-half - 0.7, 0, -0.2), 0.0)
	box_flag = Node3D.new()            # little red flag on the mailbox, up when something is waiting
	box_flag.position = Vector3(-half - 0.7 + 0.24, 1.3, -0.2)
	var pole := _box_mesh(Vector3(0.03, 0.34, 0.03), Color("7a5232"))
	pole.position.y = 0.17
	box_flag.add_child(pole)
	var flag := _box_mesh(Vector3(0.03, 0.14, 0.2), Color("e0523f"), 0.6)
	flag.position = Vector3(0, 0.29, -0.1)
	box_flag.add_child(flag)
	box_flag.visible = false
	board_root.add_child(box_flag)
	var shrub := _place(board_root, _model(DEC + "bush_flowering.glb"), Vector3(-half - 0.15, 0, -0.75))   # AD r87: no potted cacti
	if shrub: shrub.scale = Vector3.ONE * 0.45
	_place(board_root, _model(DEC + "flowers_wild.glb"), Vector3(half * 0.3, 0, -0.9))
	var stall := Node3D.new()
	stall.name = "TokenStall"
	board_root.add_child(stall)
	stall.position = Vector3(half + 1.3, 0, -0.1)
	# everything at file size (scale audit P19): no shrunken display copies of full-size props on the table
	var table := _place(stall, _model(DEC + "patio_table.glb"), Vector3.ZERO)
	var top: float = (_aabb(table).end.y if table else 0.75)
	_place(stall, _model(DEC + "mushrooms_glow.glb"), Vector3(0.22, top, -0.05))
	_place(stall, _model(DEC + "flower_pot_yellow.glb"), Vector3(-0.28, top, 0.05))
	_place(stall, _model(DEC + "birdhouse.glb"), Vector3(-0.95, 0, 0.95))          # on its own pole behind the stall, clear of the board post (P84)
	_lamp(stall, Vector3(1.25, 0, 0.35), 0.7)
	_plaque(stall, "hearth_token", Vector3(0, top + 0.24, 0.32), 0.32)   # propped on the table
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
			sp.double_sided = false   # P18: no mirrored icon from behind the board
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
		l.double_sided = false   # P18: no mirrored count from behind the board
		notes_root.add_child(l)

# ------------------------------------------------------------------ Community Board
func _build_community_board() -> void:
	var m := _marker("community_board")
	cboard_root = Node3D.new()
	cboard_root.name = "CommunityBoard"
	add_child(cboard_root)
	cboard_root.position = m[0]
	cboard_root.rotation.y = m[1]
	var board := _model(BLD + "community_board.glb") if ResourceLoader.exists(BLD + "community_board.glb") else _model(BLD + "notice_board.glb")
	if board == null: board = _fallback_board()
	_place(cboard_root, board, Vector3.ZERO)
	var bb := Transform3D(Basis.from_scale(board.scale), Vector3.ZERO) * _aabb(board)
	# SPEC v35 / P84: the board's own wedge of the square is 6 m wide: a flower pot each side, clear of its posts (the old
	# flower beds poked through the board and the 6 m bunting garland crowded both walking lines)
	for sx in [-1.0, 1.0]:      # AD r87: flowering shrubs, not the cactus-looking pots
		var sh := _place(cboard_root, _model(DEC + ("bush_hydrangea.glb" if sx < 0.0 else "bush_flowering.glb")), Vector3(sx * (bb.size.x * 0.5 + 0.5), 0, -0.25))
		if sh: sh.scale = Vector3.ONE * 0.5
	# the board's back faces the arrival street (AD r87: "a blank wooden board"): the same painted map icon on the back
	_plaque(cboard_root, "trade_road_map", Vector3(0, bb.position.y + bb.size.y * 0.55, bb.end.z + 0.03), 0.7, PI)
	_plaque(cboard_root, "trade_road_map", Vector3(0, bb.end.y + 0.02, bb.position.z + bb.size.z * 0.5), 0.42)
	# two painted progress bars pinned to the board face (one per running goal); details are in the panel
	var bw: float = bb.size.x * 0.56
	for i in 2:
		var by: float = bb.position.y + bb.size.y * (0.62 - 0.14 * i)
		var back := _box_mesh(Vector3(bw, 0.1, 0.02), Color("6b4529"))
		back.position = Vector3(0, by, bb.position.z - 0.02)
		cboard_root.add_child(back)
		var fill := _box_mesh(Vector3(bw - 0.04, 0.065, 0.02), Color("f0b84a") if i == 0 else Color("8fc46a"), 0.25)
		fill.position = Vector3(0, by, bb.position.z - 0.035)
		cboard_root.add_child(fill)
		goal_fills.append({"node": fill, "w": bw - 0.04})
	_soft_light(cboard_root, Vector3(0, bb.end.y - 0.3, bb.position.z - 0.6), 0.5)
	_spot(cboard_root, Vector3(0, 1.2, -0.4), func(_p): return "Read the Community Board",
		_open_tab.bind(cboard_root, "community"), 2.9)

func _refresh_goal_label() -> void:
	var gs: Array = mgr.goals()
	for i in goal_fills.size():
		var f: MeshInstance3D = goal_fills[i].node
		var w: float = goal_fills[i].w
		var pct := 0.0
		if i < gs.size():
			pct = clampf(float(gs[i].progress) / maxf(1.0, float(gs[i].target)), 0.0, 1.0)
		f.visible = i < gs.size() and pct > 0.005
		f.scale.x = maxf(pct, 0.01)
		f.position.x = w * 0.5 * (1.0 - pct)      # grows from the board's left as seen from the front (front is -Z)

# ------------------------------------------------------------------ Trading Post
func _build_trading_post() -> void:
	var m := _marker("trading_post")
	post_root = Node3D.new()
	post_root.name = "TradingPost"
	add_child(post_root)
	post_root.position = m[0]
	_lamp(post_root, Vector3.ZERO, 1.0)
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
			var flat := Vector3(bp.x, 0, bp.z)
			if flat.length() < BOOTH_RADIUS - 0.5:      # markers were laid out for the old shrunken booths
				flat = (flat.normalized() if flat.length() > 0.1 else Vector3(sin(ang), 0, cos(ang))) * BOOTH_RADIUS
				bp = flat
				wp = post_root.position + bp
		bp.y = _ground(wp.x, wp.z) - post_root.position.y
		var root := Node3D.new()
		root.name = "Booth%d" % (i + 1)
		post_root.add_child(root)
		root.position = bp
		var to_c := -Vector3(bp.x, 0, bp.z).normalized()
		root.rotation.y = atan2(-to_c.x, -to_c.z)     # front (−Z) faces the pavilion centre
		var tint_variant := BLD + ("trade_booth_rose.glb" if i % 2 == 0 else "trade_booth_teal.glb")
		# file size: the stall is 6.5 m wide and 4.2 m tall, so its awning is above the player's head (it was shrunk to 1.7 m)
		var model := _model(tint_variant) if ResourceLoader.exists(tint_variant) else (_model(booth_path) if booth_path != "" else null)
		if model == null: model = _fallback_board()
		_place(root, model, Vector3.ZERO)
		_place(root, _model(DEC + "crate_produce.glb"), Vector3(3.6, 0, 0.3), 0.3)
		# state lamp on the counter front: green = free, warm gold (pulsing) = someone is waiting to trade, rose = trading.
		var mbb := Transform3D(Basis.from_scale(model.scale), Vector3.ZERO) * _aabb(model)
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		lamp.mesh = sm
		var lm := StandardMaterial3D.new()
		lm.emission_enabled = true
		lamp.material_override = lm
		lamp.position = Vector3(1.4, 1.2, mbb.position.z + 0.12)
		root.add_child(lamp)
		_plaque(root, "hearth_token", Vector3(-1.4, 1.45, mbb.position.z + 0.1), 0.4)
		booth_nodes[i] = {"root": root, "lamp": lamp, "mat": lm, "front": mbb.position.z - 0.9}
		_spot(root, Vector3(0, 1.0, mbb.position.z - 0.6), _booth_text.bind(i), _booth_act.bind(i), 2.8)
	# string lights round the back of the pavilion, standing on their own posts ON the ground (P12)
	for i in SocialCore.BOOTH_COUNT:
		var ang := TAU * float(i) / SocialCore.BOOTH_COUNT
		var p := Vector3(sin(ang), 0, cos(ang)) * (BOOTH_RADIUS + 1.0)
		_garland(post_root, DEC + "string_lights.glb", p, ang, 0.0)      # file size: 6.2 m wide, 3.4 m tall, between the stalls

func booth_position(i: int) -> Vector3:
	if not booth_nodes.has(i): return Vector3.INF
	var root: Node3D = booth_nodes[i].root
	return root.to_global(Vector3(0, 0, float(booth_nodes[i].get("front", -1.4)))) if root.is_inside_tree() else Vector3.INF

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
		var a := String(b.get("a", ""))
		var c := String(b.get("b", ""))
		var col := Color("8fd46a") if a == "" else (Color("ffc65a") if c == "" else Color("f08a8a"))
		var m: StandardMaterial3D = booth_nodes[i].mat
		m.albedo_color = col
		m.emission = col
		booth_nodes[i]["waiting"] = a != "" and c == ""

func _process(delta: float) -> void:
	_bob_t += delta
	for i in booth_nodes:
		var m: StandardMaterial3D = booth_nodes[i].mat
		m.emission_energy_multiplier = (1.6 + sin(_bob_t * 3.0 + i) * 1.0) if booth_nodes[i].get("waiting", false) else 0.9

# ------------------------------------------------------------------ refresh from the replicated view
func refresh() -> void:
	if mgr == null: return
	_refresh_notes()
	_refresh_goal_label()
	if box_flag:
		box_flag.visible = mgr.box_count() > 0
	_refresh_unlocks()

func _refresh_unlocks() -> void:
	var ul: Array = mgr.view.get("unlocked", [])
	var idx := 0
	for id in ul:
		idx += 1
		if _shown_unlocks.has(id) or not UNLOCK_MODELS.has(id):
			continue
		var spot := "plaza_unlock_%d" % idx
		if world and world.has_method("markers") and world.markers().has("plaza_unlock_" + String(id)):
			spot = "plaza_unlock_" + String(id)      # its own spot (SPEC v35)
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
		var lay: Array = UNLOCK_LAYOUT.get(id, [])
		for j in paths.size():
			var off := Vector3(float(lay[j]) if j < lay.size() else (j - (paths.size() - 1) * 0.5) * 1.3, 0, 0)
			_place(root, _model(paths[j], 0.0 if j > 0 else 0.0), off)
		if id in ["plaza_lantern_arch", "plaza_fountain_lights"]:
			_soft_light(root, Vector3(0, 2.4, 0), 0.9)
		root.scale = Vector3.ONE * 0.01
		var tw := create_tween()
		tw.tween_property(root, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_shown_unlocks[id] = true
