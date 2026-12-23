class_name HouseRoom
extends Node3D
## One room of a house, assembled from kit pieces:
##   Floor, Side_N/E/S/W (wall segments, one per grid unit, + Door_<side>_<i> Marker3D connectors),
##   Corners, Roof (+ Chimney), optional front door (HouseDoor) + porch light, interior light, furniture.
## Wall segments pick wall / window / arch / door from the house context (neighbours + doorways).
## Positioned at the room centre; rotation = -rot * 90°.

const FURN := {
	# Textured starter set (tools/housing/build_decor.py); "path" = KayKit fallback if the kit GLB is missing.
	"bed": {"kit": "furn_bed", "path": "res://assets/kaykit/furniture/bed_single_A.gltf", "scale": 0.72, "box": Vector3(1.15, 0.75, 2.5), "use": "sleep"},
	"table": {"kit": "furn_table", "path": "res://assets/kaykit/furniture/table_small.gltf", "scale": 0.8, "box": Vector3(0.9, 0.8, 0.9)},
	"chair": {"kit": "furn_chair", "path": "res://assets/kaykit/furniture/chair_A_wood.gltf", "scale": 0.85, "box": Vector3(0.5, 0.6, 0.5)},
	"dresser": {"kit": "furn_dresser", "box": Vector3(1.0, 0.95, 0.5)},
	"armchair": {"kit": "furn_armchair", "path": "res://assets/kaykit/furniture/armchair_pillows.gltf", "scale": 0.8, "box": Vector3(0.95, 0.7, 0.85)},
	"rug": {"path": "res://assets/kaykit/furniture/rug_oval_A.gltf", "scale": 0.78},
	"lamp": {"kit": "furn_lamp", "path": "res://assets/kaykit/furniture/lamp_standing.gltf", "scale": 0.72, "box": Vector3(0.45, 1.8, 0.45), "light": 1.5},
	"shelf": {"path": "res://assets/kaykit/furniture/shelf_B_large_decorated.gltf", "scale": 0.7},
	"plant": {"path": "res://assets/kaykit/furniture/cactus_medium_A.gltf", "scale": 0.7},
	"books": {"path": "res://assets/kaykit/furniture/book_set.gltf", "scale": 0.6},
	# Housing decor kit (tools/housing/build_decor.py) — textured through HouseKit like the walls
	"shelf_books": {"kit": "decor_shelf_books", "light": Vector3(0.3, 1.72, -0.12)},
	"herbs": {"kit": "decor_herbs"},
	"frame_a": {"kit": "decor_frame_a"},
	"frame_b": {"kit": "decor_frame_b"},
	"rug_pattern": {"kit": "decor_rug"},
	"curtains": {"kit": "decor_curtains"},
	"plant_floor": {"kit": "decor_plant", "box": Vector3(0.4, 0.5, 0.4)},
	"basket": {"kit": "decor_basket", "box": Vector3(0.5, 0.35, 0.5)},
	"clock": {"kit": "decor_clock"},
	"bedside": {"kit": "decor_bedside", "box": Vector3(0.5, 0.55, 0.5), "light": Vector3(0.08, 0.72, -0.07)},
	"hydrangea_blue": {"kit": "decor_hydrangea_blue", "box": Vector3(0.9, 0.7, 0.9), "ground": true},
	"hydrangea_pink": {"kit": "decor_hydrangea_pink", "box": Vector3(0.9, 0.7, 0.9), "ground": true},
}

var rid := ""
var size := 3
var data: Dictionary = {}
var style_i := 0
var ghost := false
var sides: Dictionary = {}        # side -> Node3D
var segment_kind: Dictionary = {} # "S1" -> kind
var corners: Array = []           # corner k (0..3) Node3D; corner k sits between side k-1 and side k
var roof: Node3D = null
var floor_node: Node3D = null
var door: Node3D = null
var porch_light: Light3D = null
var interior_light: OmniLight3D = null
var body: StaticBody3D = null
var furniture: Node3D = null
var fireplace: Node3D = null
var ceiling: Node3D = null
var fire_light: OmniLight3D = null
var _fire_t := 0.0
var _parts_in_order: Array = []

## ctx: {origin: Vector3, rooms: Dictionary rid->data, doors: Dictionary key->true, front: String, ghost: bool}
func build(room_id: String, d: Dictionary, ctx: Dictionary) -> void:
	rid = room_id
	data = d
	size = int(d.get("size", 3))
	style_i = int(d.get("style", 0))
	ghost = bool(ctx.get("ghost", false))
	name = ("Ghost_" if ghost else "Room_") + rid
	var n := size
	var h: float = HouseKit.half(n)
	var origin: Vector3 = ctx.origin
	position = origin + Vector3((int(d.gx) + n * 0.5) * HouseKit.U, 0.0, (int(d.gz) + n * 0.5) * HouseKit.U)
	rotation.y = -int(d.get("rot", 0)) * PI * 0.5
	var st: Dictionary = HouseKit.style(style_i)

	floor_node = HouseKit.piece("floor_%d" % n)
	if floor_node:
		floor_node.name = "Floor"
		add_child(floor_node)
		_parts_in_order.append(floor_node)

	if not ghost:
		body = StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surface", "wood")
		body.add_to_group("surface_wood")
		add_child(body)
		_box(Vector3(n * HouseKit.U, 0.36, n * HouseKit.U), Vector3(0, HouseKit.FLOOR_Y - 0.18, 0), Basis.IDENTITY)

	for si in 4:
		var side: String = HouseKit.SIDES[si]
		var sn := Node3D.new()
		sn.name = "Side_" + side
		sn.rotation.y = HouseKit.SIDE_YAW[side]
		add_child(sn)
		sides[side] = sn
		for i in n:
			var lx: float = -h + HouseKit.U * (i + 0.5)
			var info: Dictionary = edge_info(side, i, ctx)
			var kind: String = info.kind
			segment_kind[side + str(i)] = kind
			var piece_name := "wall_" + ("plain_a" if kind == "plain" and (i + si) % 2 == 0 else ("plain_b" if kind == "plain" else kind))
			var seg: Node3D = HouseKit.piece(piece_name)
			if seg:
				seg.name = "Seg%d" % i
				seg.position = Vector3(lx, 0, -h)
				sn.add_child(seg)
				_parts_in_order.append(seg)
			if i >= 1 and i <= n - 2:
				var mk := Marker3D.new()
				mk.name = "Door_%s_%d" % [side, i - 1]
				mk.position = Vector3(lx, HouseKit.FLOOR_Y, -h)
				mk.set_meta("edge", info.key)
				mk.set_meta("free", info.free)
				sn.add_child(mk)
			if body:
				_segment_collision(sn, lx, h, kind)
			if kind == "door":
				_add_front_door(sn, lx, h)
		var cp: Node3D = HouseKit.piece("corner")
		if cp:
			cp.name = "Corner"
			cp.position = Vector3(-h, 0, -h)
			sn.add_child(cp)
			corners.append(cp)

	if n >= 5 and bool(d.get("fireplace", true)):   # v13 interiors hook: village rooms can opt out (forge, kitchen)
		_add_fireplace(n, h)

	if not ghost:
		ceiling = HouseKit.piece("ceil_%d" % n)   # plank ceiling + beams; cut away only when the camera is above it
		if ceiling:
			ceiling.name = "Ceiling"
			add_child(ceiling)
			_parts_in_order.append(ceiling)
	roof = HouseKit.piece("roof_%d_%s" % [n, st.kind])
	if roof:
		roof.name = "Roof"
		add_child(roof)
		var ch: Node = roof.find_child("Chimney*", true, false)
		if ch: ch.visible = bool(st.chimney)
		_parts_in_order.append(roof)
	HouseKit.set_tints(self, st.roof, st.plaster)

	if not ghost:
		interior_light = OmniLight3D.new()
		interior_light.name = "InteriorLight"
		interior_light.light_color = Color(1.0, 0.74, 0.46)
		interior_light.light_energy = 0.0
		interior_light.omni_range = n * HouseKit.U * 0.62 + 1.5
		interior_light.omni_attenuation = 0.8
		interior_light.position = Vector3(0, 2.7, 0)
		interior_light.shadow_enabled = false
		add_child(interior_light)
		_build_furniture(d.get("furn", []))
		_build_finishes()
		_build_shadow_shell(n, h)

## What a wall segment should be. Returns {kind, key, free (connector with nothing attached)}.
func edge_info(side: String, i: int, ctx: Dictionary) -> Dictionary:
	var e: Dictionary = HouseRoom.segment_edge(data, side, i)
	var key: String = e.key
	var beyond: Vector2 = e.beyond
	var neighbour: bool = HouseRoom.room_at_cell(ctx.rooms, int(floor(beyond.x)), int(floor(beyond.y)), rid) != ""
	var kind := "plain"
	if ctx.doors.has(key):
		kind = "arch"
	elif key == String(ctx.get("front", "")) and not neighbour:
		kind = "door"
	elif not neighbour and HouseRoom.window_at(size, i):
		kind = "window"
	return {"kind": kind, "key": key, "free": not neighbour and not ctx.doors.has(key) and key != String(ctx.get("front", "")),
		"neighbour": neighbour}

static func window_at(n: int, i: int) -> bool:
	match n:
		3: return i == 1
		5: return i == 1 or i == 3
		_: return i in [1, 3, 6, 8]

## Grid geometry of segment i on local side `side` of room data d:
## {key, mid: Vector2 (grid units), out: Vector2i (outward), beyond: Vector2 (centre of the cell outside)}
static func segment_edge(d: Dictionary, side: String, i: int) -> Dictionary:
	var n := int(d.size)
	var c := Vector2(int(d.gx) + n * 0.5, int(d.gz) + n * 0.5)
	var local := Vector2(-n * 0.5 + i + 0.5, -n * 0.5)
	var yaw: float = HouseKit.SIDE_YAW[side] - int(d.get("rot", 0)) * PI * 0.5
	var p: Vector2 = _rot(local, yaw)
	var o: Vector2 = _rot(Vector2(0, -1), yaw)
	var out := Vector2i(roundi(o.x), roundi(o.y))
	var mid := c + p
	return {"key": "%d,%d" % [roundi(mid.x * 2.0), roundi(mid.y * 2.0)], "mid": mid, "out": out,
		"beyond": mid + Vector2(out) * 0.5}

static func _rot(v: Vector2, yaw: float) -> Vector2:
	return Vector2(v.x * cos(yaw) + v.y * sin(yaw), -v.x * sin(yaw) + v.y * cos(yaw))

static func room_at_cell(rooms: Dictionary, cx: int, cz: int, ignore := "") -> String:
	for r in rooms:
		if r == ignore: continue
		var d: Dictionary = rooms[r]
		var n := int(d.size)
		if cx >= int(d.gx) and cx < int(d.gx) + n and cz >= int(d.gz) and cz < int(d.gz) + n:
			return r
	return ""

# ------------------------------------------------------------------ collision
func _box(sz: Vector3, pos: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	cs.transform = Transform3D(basis, pos)
	body.add_child(cs)

func _segment_collision(sn: Node3D, lx: float, h: float, kind: String) -> void:
	var B := Basis(Vector3.UP, sn.rotation.y)
	var zc: float = -h + HouseKit.T * 0.5
	var H: float = HouseKit.WALL_H
	if kind == "arch" or kind == "door":
		var jw: float = 0.75 - HouseKit.OPEN_HALF
		for s in [-1.0, 1.0]:
			_box(Vector3(jw, H, HouseKit.T + 0.1), B * Vector3(lx + s * (HouseKit.OPEN_HALF + jw * 0.5), H * 0.5, zc), B)
		var ly: float = HouseKit.ARCH_SPRING + 0.4
		_box(Vector3(HouseKit.U, H - ly, HouseKit.T + 0.1), B * Vector3(lx, (ly + H) * 0.5, zc), B)
	else:
		_box(Vector3(HouseKit.U, H + 0.3, HouseKit.T + 0.1), B * Vector3(lx, H * 0.5 - 0.15, zc), B)

# ------------------------------------------------------------------ front door + lights
func _add_front_door(sn: Node3D, lx: float, h: float) -> void:
	if ghost:
		var leaf: Node3D = HouseKit.piece("door_leaf")
		if leaf:
			leaf.position = Vector3(lx - HouseKit.OPEN_HALF + 0.025, 0, -h + HouseKit.T * 0.5)
			sn.add_child(leaf)
		return
	door = HouseDoor.new()
	door.name = "FrontDoor"
	door.position = Vector3(lx - HouseKit.OPEN_HALF + 0.025, 0, -h + HouseKit.T * 0.5)
	sn.add_child(door)
	var lamp: Node3D = HouseKit.piece("porch_light")
	if lamp:
		lamp.name = "PorchLight"
		lamp.position = Vector3(lx - 0.75, 0, -h - 0.05)
		sn.add_child(lamp)
		# P71: a spot aimed out and down over the step. The old 6.5 m omni (no shadows) shone straight through the front
		# wall and lit the whole room at night: with every lamp off the room stayed as bright as with them on.
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.72, 0.4)
		spot.light_energy = 0.0
		spot.spot_range = 6.0
		spot.spot_angle = 62.0
		spot.spot_attenuation = 0.9
		spot.position = Vector3(0, 2.42, -0.55)
		spot.rotation.x = deg_to_rad(-62.0)   # -Z (outward) tipped down toward the step
		porch_light = spot
		lamp.add_child(porch_light)

func set_night(v: float) -> void:
	_night = v
	if interior_light:
		# P71: no warm floodlight at night any more: a faint cool "moonlight through the windows" fill, so a room with
		# every lamp switched off is dim and moody but navigable. Lamps (Farm buildings) bring the warm pools.
		interior_light.light_color = Color(0.5, 0.6, 1.0).lerp(Color(1.0, 0.74, 0.46), 1.0 - v)
		interior_light.light_energy = 0.26 * v
		interior_light.visible = v > 0.01
	if porch_light:
		porch_light.light_energy = 2.2 * v
		porch_light.visible = v > 0.01
	if furniture:
		for c in furniture.get_children():
			var l := c.get_node_or_null("Glow") as OmniLight3D
			if l:
				l.light_energy = 1.3 * v
				l.visible = v > 0.01

# ------------------------------------------------------------------ fireplace
## A stone hearth against the first plain inner wall segment near the middle of a side (N, W, E, S order).
func _add_fireplace(n: int, h: float) -> void:
	var mid := n / 2
	for side in ["N", "W", "E", "S"]:
		for off in [0, -1, 1, -2, 2]:
			var i: int = mid + off
			if i < 1 or i > n - 2: continue
			if segment_kind.get(side + str(i), "") != "plain": continue
			if segment_kind.get(side + str(i - 1), "") == "door" or segment_kind.get(side + str(i + 1), "") == "door": continue
			var fp: Node3D = HouseKit.piece("fireplace")
			if fp == null: return
			var sn: Node3D = sides[side]
			var lx: float = -h + HouseKit.U * (i + 0.5)
			fp.name = "Fireplace"
			fp.position = Vector3(lx, 0, -h)
			sn.add_child(fp)
			fireplace = fp
			_parts_in_order.append(fp)
			if ghost: return
			var B := Basis(Vector3.UP, sn.rotation.y)
			_box(Vector3(1.6, HouseKit.WALL_H, 0.62), B * Vector3(lx, HouseKit.WALL_H * 0.5, -h + HouseKit.T + 0.31), B)
			fire_light = OmniLight3D.new()
			fire_light.name = "FireLight"
			fire_light.light_color = Color(1.0, 0.6, 0.3)
			fire_light.light_energy = 1.4
			fire_light.omni_range = 5.5
			fire_light.position = Vector3(0, 0.6, HouseKit.T + 0.75)
			fp.add_child(fire_light)
			HouseFx.audio("emitter", ["fire", fp, Vector3(0, 0.5, HouseKit.T + 0.4), -6.0, 18.0])
			set_process(true)
			return

func _process(delta: float) -> void:
	if fire_light == null: return
	_fire_t += delta
	var f := 0.85 + 0.15 * sin(_fire_t * 11.0) * sin(_fire_t * 6.3 + 1.7) + randf_range(-0.04, 0.04)
	fire_light.light_energy = (1.1 + _night * 1.2) * f
	var fire := fireplace.find_child("Fire", true, false) as Node3D
	if fire:
		fire.scale = Vector3(1.0, 0.9 + 0.15 * sin(_fire_t * 9.0) * sin(_fire_t * 4.1), 1.0)

var _night := 0.0

# ------------------------------------------------------------------ furniture
func _build_furniture(list: Array) -> void:
	if list.is_empty(): return
	furniture = Node3D.new()
	furniture.name = "Furniture"
	add_child(furniture)
	for f in list:
		var id := String(f.get("m", ""))
		var def: Dictionary = FURN.get(id, {})
		if def.is_empty(): continue
		var kit := String(def.get("kit", ""))
		if kit != "" and def.has("path") and not HouseKit.has_piece(kit):
			kit = ""   # kit model missing -> KayKit fallback
		if kit == "" and not ResourceLoader.exists(String(def.get("path", ""))): continue
		var holder: Node3D = HouseBed.new() if def.get("use", "") == "sleep" else Node3D.new()
		holder.name = id.capitalize()
		holder.position = Vector3(float(f.x), 0.0 if def.get("ground", false) else HouseKit.FLOOR_Y, float(f.z))
		holder.rotation.y = deg_to_rad(float(f.get("r", 0.0)))
		var m: Node3D = HouseKit.piece(kit) if kit != "" else load(def.path).instantiate()
		if m == null: continue
		if kit == "":
			m.scale = Vector3.ONE * float(def.scale)
		holder.add_child(m)
		if kit == "":
			HouseRoom._lookdev(m)
		else:
			HouseKit.set_tints(m, HouseKit.style(style_i).roof, HouseKit.style(style_i).plaster)
		if def.has("box"):
			var sb := StaticBody3D.new()
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = def.box
			cs.shape = bs
			cs.position.y = def.box.y * 0.5
			sb.add_child(cs)
			holder.add_child(sb)
		if def.has("light"):
			var l := OmniLight3D.new()
			l.name = "Glow"
			l.light_color = Color(1.0, 0.75, 0.45)
			l.omni_range = 4.5
			l.light_energy = 0.0
			if def.light is Vector3:
				l.position = def.light
				l.omni_range = 2.6
			else:
				l.position.y = float(def.light)
			holder.add_child(l)
		furniture.add_child(holder)

# ------------------------------------------------------------------ P71: shadow shell
## The roof and the camera-side walls dither away while you're inside (cut-away), and a cut-away piece casts no shadow, so
## the sun / moon used to pour straight into the room ("lit like an afternoon at 21:30"). An invisible shadows-only shell
## (ceiling slab + the four walls above the stone base) keeps the room shaded whatever the camera cuts away.
static var _shell_mat: StandardMaterial3D = null

func _build_shadow_shell(n: int, h: float) -> void:
	if _shell_mat == null:
		_shell_mat = StandardMaterial3D.new()
		_shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var root := Node3D.new()
	root.name = "ShadowShell"
	add_child(root)
	var t := 0.12
	var top := HouseKit.WALL_H
	_shell_box(root, Vector3(n * HouseKit.U, t, n * HouseKit.U), Vector3(0, top + t * 0.5, 0), 0.0)
	# walls, per segment, in each side's frame: plain = solid; window = solid with the pane left open (so sun and moon
	# still come in through the glass); door / arch = open below the lintel
	var y0 := HouseKit.CUT_KEEP
	for side in HouseKit.SIDES:
		var yaw: float = HouseKit.SIDE_YAW[side]
		for i in n:
			var lx: float = -h + HouseKit.U * (i + 0.5)
			var kind := String(segment_kind.get(side + str(i), "plain"))
			var z := -h + t * 0.5
			if kind.begins_with("plain"):
				_shell_box(root, Vector3(HouseKit.U, top - y0, t), _side_pt(yaw, lx, (y0 + top) * 0.5, z), yaw)
			elif kind == "window":
				var w0 := WIN_SILL_Y
				var w1 := WIN_HEAD_Y
				_shell_box(root, Vector3(HouseKit.U, w0 - y0, t), _side_pt(yaw, lx, (y0 + w0) * 0.5, z), yaw)
				_shell_box(root, Vector3(HouseKit.U, top - w1, t), _side_pt(yaw, lx, (w1 + top) * 0.5, z), yaw)
				var side_w := (HouseKit.U - WIN_W) * 0.5
				for sx in [-1.0, 1.0]:
					_shell_box(root, Vector3(side_w, w1 - w0, t), _side_pt(yaw, lx + sx * (WIN_W + side_w) * 0.5, (w0 + w1) * 0.5, z), yaw)
			else:
				_shell_box(root, Vector3(HouseKit.U, top - DOOR_HEAD_Y, t), _side_pt(yaw, lx, (DOOR_HEAD_Y + top) * 0.5, z), yaw)

const WIN_W := 0.8            # window opening (tools/housing/hkit.py: WIN_W 0.72 + a little)
const WIN_SILL_Y := 1.4
const WIN_HEAD_Y := 2.75
const DOOR_HEAD_Y := 3.1

func _side_pt(yaw: float, lx: float, y: float, z: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(lx, y, z)

func _shell_box(root: Node3D, size: Vector3, pos: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _shell_mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(mi)

# ------------------------------------------------------------------ SPEC v24 wallpaper + floors
static var _finish_mats: Dictionary = {}

## Material for a wallpaper / floor id (HousingCatalogue.FINISHES), shared by every room that uses it.
static func finish_material(id: String) -> ShaderMaterial:
	if _finish_mats.has(id): return _finish_mats[id]
	var d: Dictionary = HousingCatalogue.FINISHES.get(id, {})
	if d.is_empty():
		# a wallpaper / floor another team registered (ItemDB: category, swatch "#hex", pattern name)
		var it := ItemDB.get_item(id)
		var cat := String(it.get("category", ""))
		if not cat in ["wallpaper", "floor"]: return null
		var sw := Color.from_string(String(it.get("swatch", "#d8c8a8")), Color("d8c8a8"))
		var pat := {"stripe": 0, "reeds": 0, "dots": 1, "lanterns": 1, "check": 2, "gingham": 2, "floral": 3, "fern": 3,
			"fish": 4, "wings": 5, "honeycomb": 5, "planks": 0, "tile": 1, "slate": 1, "parquet": 3, "pebble": 4, "moss": 4}
		d = {"kind": "floor" if cat == "floor" else "wallpaper", "pattern": int(pat.get(String(it.get("pattern", "")), 0)),
			"a": sw.lightened(0.25), "b": sw.darkened(0.15)}
	var m := ShaderMaterial.new()
	m.shader = load("res://src/housing/house_finish.gdshader")
	m.set_shader_parameter("is_floor", String(d.kind) == "floor")
	m.set_shader_parameter("pattern", int(d.pattern))
	m.set_shader_parameter("color_a", d.a)
	m.set_shader_parameter("color_b", d.b)
	_finish_mats[id] = m
	return m

const PAPER_Y0 := 1.09      # top of the timber wainscot cap
const PAPER_Y1 := 3.30      # under the ceiling beams
const PAPER_HALF := 0.64    # between the posts of a 1.5 m segment

## Wallpaper over the plaster of every plain wall segment (windows, arches and doors keep their frames), and a floor
## covering inside the walls. Room data keys: "wallpaper", "flooring" (ids), set by HousingManager.apply_finish.
func _build_finishes() -> void:
	var wid := String(data.get("wallpaper", ""))
	var fid := String(data.get("flooring", ""))
	var wm := HouseRoom.finish_material(wid) if wid != "" else null
	var fm := HouseRoom.finish_material(fid) if fid != "" else null
	var h: float = HouseKit.half(size)
	if fm:
		var mi := MeshInstance3D.new()
		mi.name = "Flooring"
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * (h - HouseKit.T) * 2.0
		mi.mesh = pm
		mi.material_override = fm
		mi.position.y = HouseKit.FLOOR_Y + 0.004
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	if wm == null: return
	for side in HouseKit.SIDES:
		var sn: Node3D = sides.get(side)
		if sn == null: continue
		for i in size:
			if not String(segment_kind.get(side + str(i), "")).begins_with("plain"): continue
			var lx: float = -h + HouseKit.U * (i + 0.5)
			var x0 := maxf(lx - PAPER_HALF, -h + HouseKit.T)
			var x1 := minf(lx + PAPER_HALF, h - HouseKit.T)
			if x1 - x0 < 0.2: continue
			var q := MeshInstance3D.new()
			q.name = "Wallpaper%d" % i
			var qm := QuadMesh.new()
			qm.size = Vector2(x1 - x0, PAPER_Y1 - PAPER_Y0)
			q.mesh = qm
			q.material_override = wm
			q.position = Vector3((x0 + x1) * 0.5, (PAPER_Y0 + PAPER_Y1) * 0.5, -h + HouseKit.T + 0.008)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sn.add_child(q)   # child of the side: fades with it in the cut-away

static var _ld = null

## Lookdev's stylised conversion for KayKit furniture (textures by material name), if Lookdev is present.
static func _lookdev(n: Node) -> void:
	if _ld == null:
		_ld = false
		var path := "res://src/lookdev/lookdev.gd"
		if ResourceLoader.exists(path):
			var s: Script = load(path)
			if s and s.get_script_method_list().any(func(m): return m.name == "apply"):
				_ld = s
	if _ld is Script:
		_ld.call("apply", n, "kaykit")

# ------------------------------------------------------------------ cut-away / ghost / fx
## All geometry belonging to a side (its segments + the two corners touching it).
func side_geoms(side: String) -> Array:
	var out: Array = HouseKit.geoms(sides[side])
	var si: int = HouseKit.SIDES.find(side)
	# corner of the next side sits at this side's +X end
	var nxt: Node3D = corners[(si + 1) % 4] if corners.size() == 4 else null
	if nxt: HouseKit.geoms(nxt, out)
	return out

func ceil_geoms() -> Array:
	return HouseKit.geoms(ceiling) if ceiling else []

func roof_geoms() -> Array:
	return HouseKit.geoms(roof) if roof else []

func apply_ghost(mat: Material) -> void:
	for g in HouseKit.geoms(self):
		g.material_override = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_overlay(mat: Material) -> void:
	for g in HouseKit.geoms(self):
		g.material_overlay = mat

## Satisfying assemble animation: floor, then walls pop up piece by piece, then the roof drops on.
func play_build_anim() -> void:
	var delay := 0.0
	for p in _parts_in_order:
		if not is_instance_valid(p): continue
		var node: Node3D = p
		if node == roof:
			var final_y := node.position.y
			node.position.y = final_y + 4.0
			node.scale = Vector3(0.9, 1.2, 0.9)
			node.visible = false
			var tw := node.create_tween()
			tw.tween_interval(delay + 0.15)
			tw.tween_callback(func(): node.visible = true)
			tw.tween_property(node, "position:y", final_y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "scale", Vector3.ONE, 0.45)
			tw.tween_property(node, "scale", Vector3(1.06, 0.9, 1.06), 0.08)
			tw.tween_property(node, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var land := delay + 0.6
			get_tree().create_timer(land).timeout.connect(func():
				if is_inside_tree():
					HouseFx.dust(get_parent(), global_position, size * HouseKit.U * 0.55)
					HouseFx.sound("build_pop", global_position))
		else:
			var target := node.scale
			node.scale = Vector3(target.x * 0.05, target.y * 0.05, target.z * 0.05)
			var tw := node.create_tween()
			tw.tween_interval(delay)
			tw.tween_property(node, "scale", target * 1.08, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(node, "scale", target, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			delay += 0.035 if node != floor_node else 0.2
	for c in corners:
		var t: Vector3 = c.scale
		c.scale = Vector3(1, 0.05, 1)
		c.create_tween().tween_property(c, "scale", t, 0.35).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Interior footprint (world AABB) — inside the walls, floor to wall top.
func interior_aabb() -> AABB:
	var h: float = HouseKit.half(size) - HouseKit.T
	var c := global_position
	return AABB(Vector3(c.x - h, c.y + HouseKit.FLOOR_Y, c.z - h), Vector3(h * 2.0, HouseKit.WALL_H - HouseKit.FLOOR_Y, h * 2.0))

## Full footprint rect on the ground (XZ, world), boundary to boundary.
func footprint() -> Rect2:
	var h: float = HouseKit.half(size)
	return Rect2(global_position.x - h, global_position.z - h, h * 2.0, h * 2.0)
