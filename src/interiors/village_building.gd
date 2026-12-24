class_name VillageBuilding
extends HouseView
## One walk-in village building (DESIGN v13): rooms from the Housing kit (HouseRoom), furnished from a
## VillageInteriors.SITES entry. Reuses HouseView's cut-away (roof off, camera-side walls dithered) and adds: inside test in
## the building's own frame (buildings face the plaza at any angle), fixtures with colliders, stations, warm lights,
## animated forge / range / steam, the hanging sign and named markers.
## Local frame: origin = front-door threshold on the ground, +Z = out of the door (toward the plaza), -Z = into the building.

var site_id := ""
var site: Dictionary = {}
var display_name := ""
var locked := false
var fixtures_root: Node3D
var stations: Array = []                 # InteriorStation
var fixture_nodes: Dictionary = {}       # "model#n" -> Node3D
var markers_local: Dictionary = {}       # name -> [Vector3 local pos, Vector2 local facing (x, z)]
var door_out := Vector3(0, 0, 1.6)       # local: a step outside the front door
var door_in := Vector3(0, 0.2, -1.1)     # local: a step inside
var _origin := Vector3.ZERO
var _lights: Array = []                  # [OmniLight3D, base energy, flicker]
var _fx_time := 0.0
var _extra_bodies: Array = []
var _pulse: Array = []                   # [Node3D, speed, amount] gently scaled (fire tongues, bellows lung)
var _open_arches: Array = []             # local points of open exterior archways (extra entrances)

func origin() -> Vector3:
	return _origin

## Build from a site entry. Call after the node is in the tree and placed.
func build_site(id: String, s: Dictionary) -> void:
	site_id = id
	site = s
	display_name = String(s.get("name", id))
	locked = bool(s.get("locked", false))
	var rooms_d := {}
	for rid in s.rooms:
		var rd: Dictionary = (s.rooms[rid] as Dictionary).duplicate()
		rd["rot"] = 0
		if not rd.has("style"): rd["style"] = int(s.get("style", 0))
		rooms_d[rid] = rd
	var fr: Array = s.front
	var fe: Dictionary = HouseRoom.segment_edge(rooms_d[fr[0]], String(fr[1]), int(fr[2]))
	var doors: Array = []
	for a in s.get("arches", []):
		doors.append(String(HouseRoom.segment_edge(rooms_d[a[0]], String(a[1]), int(a[2])).key))
	# put the front door threshold at the local origin
	var mid: Vector2 = fe.mid
	_origin = Vector3(-mid.x * HouseKit.U, 0.0, -mid.y * HouseKit.U)
	rebuild({"rooms": rooms_d, "doors": doors, "front": String(fe.key)})
	for a in s.get("arches", []):      # open archways to the street (no room beyond): extra entrances
		var e: Dictionary = HouseRoom.segment_edge(rooms_d[a[0]], String(a[1]), int(a[2]))
		var beyond: Vector2 = e.beyond
		if HouseRoom.room_at_cell(rooms_d, int(floor(beyond.x)), int(floor(beyond.y)), "") == "":
			var m: Vector2 = e.mid
			_open_arches.append([_origin + Vector3(m.x * HouseKit.U, 0, m.y * HouseKit.U), Vector3(e.out.x, 0, e.out.y)])
	var roof_c: Color = s.get("roof", Color("#4ea6a3"))
	var plaster_c: Color = s.get("plaster", Color("#fff6e4"))
	for rid2 in rooms:
		_village_roof(rooms[rid2])
		_shadow_shell(rooms[rid2])
		if bool((s.rooms[rid2] as Dictionary).get("upper", false)):
			_add_upper(rooms[rid2], rooms_d)
	var room_plaster: Dictionary = s.get("room_plaster", {})
	for rid3 in rooms:
		var r3: HouseRoom = rooms[rid3]
		_shop_door(r3)
		_shell_materials(r3, roof_c, room_plaster.get(rid3, plaster_c))
	for r in rooms.values():
		if r.fireplace: _fix_special_meshes(r.fireplace)     # warm flame instead of the kit's white-hot one
		if r.door and r.door.has_method("set"):
			r.door.set("npc_opens", true)
	fixtures_root = Node3D.new()
	fixtures_root.name = "Fixtures"
	add_child(fixtures_root)
	var n := 0
	for f in s.get("fixtures", []):
		_add_fixture(f, n, roof_c, plaster_c)
		n += 1
	for l in s.get("lights", []):
		_add_room_light(l)
	for mk in s.get("markers", {}):
		var md: Array = s.markers[mk]
		var c: Vector3 = room_centre(String(md[0]))
		var lift: float = float(md[4]) if md.size() > 4 else 0.0
		markers_local[mk] = [c + Vector3(float(md[1]), HouseKit.FLOOR_Y + lift, float(md[2])), md[3]]
	_add_sign(String(s.get("sign", "")), String(fr[0]), float(s.get("sign_dx", 1.55)))   # shops with awnings hang it at the corner
	if s.has("sign2"):
		for arch in _open_arches:
			_hang_sign(String(s.sign2[1]), (arch[0] as Vector3) + (arch[1] as Vector3) * 0.02 + Vector3(1.45, 3.0, 0), arch[1])
	if locked:
		_lock_front()
	set_night(0.0)

## Room centre in building-local space (on the ground).
func room_centre(rid: String) -> Vector3:
	var r: HouseRoom = rooms.get(rid)
	return r.position if r else Vector3.ZERO

func room_half(rid: String) -> float:
	var r: HouseRoom = rooms.get(rid)
	return HouseKit.half(r.size) - HouseKit.T if r else 1.0

# ------------------------------------------------------------------ per-room wood palettes (AD r62: not one orange wood)
## A palette maps a part ("floor", "ceil", "walls", "furn") to {kit surface key: [albedo Color, saturation]}.
## Kit meshes share their materials, so the variants go on as per-instance surface overrides (same shader, so the tint,
## fade and cut-away instance uniforms keep working).
static var _pal_mats: Dictionary = {}
static var _key_of: Dictionary = {}       # Material -> kit surface key

static func _surface_key(m: Material) -> String:
	if m == null: return ""
	m = VillageInteriors.source_of(m)
	if _key_of.is_empty() or not _key_of.has(m):
		for k in HouseKit._mats: _key_of[HouseKit._mats[k]] = k
	return String(_key_of.get(m, ""))

static func _pal_material(key: String, spec: Array) -> ShaderMaterial:
	var col: Color = spec[0]
	var sat: float = float(spec[1]) if spec.size() > 1 else 0.8
	var from: String = String(spec[2]) if spec.size() > 2 else key      # optional: take the texture of another surface
	var id := "%s>%s/%s/%.2f" % [key, from, col.to_html(), sat]
	if _pal_mats.has(id): return _pal_mats[id]
	var m: ShaderMaterial = HouseKit.surface_material(from).duplicate()
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("saturation", sat)
	m.set_shader_parameter("tint_mode", 0)
	_pal_mats[id] = m
	return m

func _apply_palette(n: Node, pal: Dictionary, fixed := false) -> void:
	if n == null or pal.is_empty(): return
	for g in HouseKit.geoms(n):
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var key := _surface_key(mi.mesh.surface_get_material(si))
			if key != "" and pal.has(key):
				var pm: Material = _pal_material(key, pal[key])
				if fixed: pm = VillageInteriors.static_material(pm, Color.WHITE, Color.WHITE)    # fixtures: no instance uniforms
				mi.set_surface_override_material(si, pm)

# ------------------------------------------------------------------ shell materials + cut-away without instance uniforms
## Every shell part gets group-private twins of the kit materials with plain uniforms (VillageInteriors.static_material):
## one group per wall side, ceiling, roof and upper storey of each room. The cut-away then sets `fade` / `cut_y` on a
## group's few materials instead of on every mesh instance, so the buildings use no shader instance uniforms at all
## (the engine's instance-uniform buffer overflowed at world boot). Tints and the room's wood palette are baked in.
var _groups: Dictionary = {}      # key -> {mats: Array, fade: float, init: bool}

func _group_static(n: Node, key: String, roof: Color, plaster: Color, pal: Dictionary = {}) -> void:
	if n == null: return
	if not _groups.has(key): _groups[key] = {"mats": [], "fade": 0.0, "init": false}
	var g: Dictionary = _groups[key]
	var gid := "%s/%s" % [name, key]
	for geo in HouseKit.geoms(n):
		var mi := geo as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(si)
			var k := _surface_key(src)
			if k != "" and pal.has(k): src = _pal_material(k, pal[k])
			var st := VillageInteriors.static_material(src, roof, plaster, gid)
			if st is ShaderMaterial and VillageInteriors.source_of(st) != st:
				mi.set_surface_override_material(si, st)
				if not (st in g.mats): g.mats.append(st)

func _shell_materials(rm: HouseRoom, roof: Color, plaster: Color) -> void:
	var pal: Dictionary = _room_palette(rm.rid)
	_group_static(rm.floor_node, rm.rid + "/floor", roof, plaster, pal.get("floor", {}))
	_group_static(rm.ceiling, rm.rid + "/ceil", roof, plaster, pal.get("ceil", {}))
	for side in rm.sides: _group_static(rm.sides[side], rm.rid + "/" + String(side), roof, plaster, pal.get("walls", {}))
	_group_static(rm.roof, rm.rid + "/roof", roof, plaster)
	if _uppers.has(rm.rid): _group_static(_uppers[rm.rid], rm.rid + "/upper", roof, plaster)

func _gfade(key: String, target: float, delta: float, cut: float) -> void:
	var g = _groups.get(key)
	if g == null: return
	if g.init and is_equal_approx(g.fade, target): return
	g.fade = move_toward(g.fade, target, delta * FADE_SPEED) if g.init else target
	g.init = true
	for m in g.mats:
		(m as ShaderMaterial).set_shader_parameter("fade", g.fade)
		(m as ShaderMaterial).set_shader_parameter("cut_y", cut)

## Same rules as HouseView.update_cutaway (roof and upper storey off when you are inside, ceiling off for a camera above
## it, walls dithered above the stone base when they stand between the camera and you), driven per material group.
func update_cutaway(delta: float, cam: Camera3D, focus: Vector3) -> void:
	if rooms.is_empty(): return
	var cpos := cam.global_position if cam else focus + Vector3(0, 8, 8)
	var cut: float = global_position.y + HouseKit.CUT_KEEP
	for rid in rooms:
		var rm: HouseRoom = rooms[rid]
		var open_top := 1.0 if inside else 0.0
		_gfade(rid + "/roof", open_top, delta, -1000.0)
		_gfade(rid + "/upper", open_top, delta, -1000.0)
		var above: bool = cpos.y > rm.global_position.y + 3.3
		_gfade(rid + "/ceil", 1.0 if (inside and above) else 0.0, delta, -1000.0)
		var h: float = HouseKit.half(rm.size)
		for side in HouseKit.SIDES:
			var target := 0.0
			if inside:
				var sn: Node3D = rm.sides[side]
				var out: Vector3 = (sn.global_transform.basis * Vector3(0, 0, -1)).normalized()
				var wall_pt: Vector3 = rm.global_position + out * h
				var dc: float = (cpos - wall_pt).dot(out)
				var dp: float = (focus - wall_pt).dot(out)
				if dc > 0.0 or signf(dc) != signf(dp): target = 1.0
			_gfade(rid + "/" + String(side), target, delta, cut)

func _room_palette(rid: String) -> Dictionary:
	var per: Dictionary = site.get("room_palette", {})
	return per.get(rid, site.get("palette", {}))

func _palette_room(rm: HouseRoom) -> void:
	var pal: Dictionary = _room_palette(rm.rid)
	if pal.is_empty(): return
	_apply_palette(rm.floor_node, pal.get("floor", {}))
	_apply_palette(rm.ceiling, pal.get("ceil", {}))
	for side in rm.sides.values(): _apply_palette(side, pal.get("walls", {}))
	if rm.fireplace: _apply_palette(rm.fireplace, pal.get("walls", {}))

# ------------------------------------------------------------------ village roof, shop door, shadow shell
## Straight-pitched village roof (shingle or thatch by the room's style) instead of the cottage kit's bell-cast roof.
func _village_roof(rm: HouseRoom) -> void:
	var st: Dictionary = HouseKit.style(rm.style_i)
	var nr: Node3D = VillageInteriors.fixture("roof_%d_village_%s" % [rm.size, String(st.kind)])
	if nr == null or rm.roof == null: return
	var old := rm.roof
	nr.name = "Roof"
	rm.add_child(nr)
	var ch: Node = nr.find_child("Chimney*", true, false)
	if ch and ch is Node3D: (ch as Node3D).visible = bool(st.chimney)
	# Lookdev's hand-laid shingle tiles over the deck (shingle roofs only): real tile silhouettes at the eaves and ridge
	var tiles_path := "res://assets/custom/environment/roofs/roof_%d_village_tiles.glb" % rm.size
	if String(st.kind) == "shingle" and ResourceLoader.exists(tiles_path) and rm.size <= int(site.get("tiles_max", 5)):
		var tiles: Node3D = (load(tiles_path) as PackedScene).instantiate()
		VillageInteriors._bind(tiles)
		tiles.name = "Tiles"
		nr.add_child(tiles)
	rm.roof = nr
	old.queue_free()

## The kit door leaf has a cottage flower wreath: shops get the plain studded leaf.
func _shop_door(rm: HouseRoom) -> void:
	if rm.door == null or not ("leaf" in rm.door): return
	var nl: Node3D = VillageInteriors.fixture("shop_door")
	if nl == null: return
	var old: Node3D = rm.door.leaf
	nl.name = "Leaf"
	rm.door.add_child(nl)
	if old:
		nl.transform = old.transform
		old.queue_free()
	rm.door.leaf = nl
	_bell_doors.append([rm.door, bool(rm.door.get("is_open"))])

var _bell_doors: Array = []     # [HouseDoor, was_open]: shop doors ring the brass bell as they open (Audio "door_bell")

## Invisible shadow casters over the ceiling and along the walls: when the roof and camera-side walls fade for the
## cut-away, the sun must still not pour into the room, or every interior is lit like a garden (AD round 47).
func _shadow_shell(rm: HouseRoom) -> void:
	var w: float = rm.size * HouseKit.U
	var shell := Node3D.new()
	shell.name = "ShadowShell"
	rm.add_child(shell)
	var parts := [[Vector3(w + 1.0, 0.1, w + 1.0), Vector3(0, HouseKit.WALL_H + 0.25, 0)]]
	for sgn in [-1.0, 1.0]:
		parts.append([Vector3(w, HouseKit.WALL_H, 0.1), Vector3(0, HouseKit.WALL_H * 0.5, sgn * (w * 0.5 - 0.15))])
		parts.append([Vector3(0.1, HouseKit.WALL_H, w), Vector3(sgn * (w * 0.5 - 0.15), HouseKit.WALL_H * 0.5, 0)])
	for pr in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pr[0]
		mi.mesh = bm
		mi.position = pr[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shell.add_child(mi)

## How much of the outdoor ambient light this spot keeps (1 = as outside). Rooms can differ (bright kitchen, dim hall).
func ambient_at(pos: Vector3) -> float:
	var base := float(site.get("ambient", 1.0))
	var per: Dictionary = site.get("room_ambient", {})
	if per.is_empty(): return base
	var p := to_local(pos)
	for rid in rooms:
		var r: HouseRoom = rooms[rid]
		var h: float = HouseKit.half(r.size)
		if absf(p.x - r.position.x) <= h and absf(p.z - r.position.z) <= h:
			return float(per.get(rid, base))
	return base

# ------------------------------------------------------------------ upper storey (exterior only)
const UPPER_Y := 3.55          # the stacked upper walls start here; eaves end up at 7.15 m (ENV_BRIEF: shops 6.4-7.2 m)
var _uppers: Dictionary = {}   # rid -> Node3D

## Village shops are two storeys outside (ENV_BRIEF): a second ring of kit walls with windows on a jetty band, and the
## room's roof lifted on top. There is no upper floor inside: the ceiling stays at 3.35 m and the upper shell fades with
## the roof when you walk in. Sides that touch another two-storey room are left open (nobody can see them).
func _add_upper(rm: HouseRoom, rooms_d: Dictionary) -> void:
	var up := Node3D.new()
	up.name = "Upper"
	up.position.y = UPPER_Y
	rm.add_child(up)
	var n := rm.size
	var h: float = HouseKit.half(n)
	for si in 4:
		var side: String = HouseKit.SIDES[si]
		var sn := Node3D.new()
		sn.name = "Up_" + side
		sn.rotation.y = HouseKit.SIDE_YAW[side]
		up.add_child(sn)
		for i in n:
			var e: Dictionary = HouseRoom.segment_edge(rooms_d[rm.rid], side, i)
			var beyond: Vector2 = e.beyond
			var nb: String = HouseRoom.room_at_cell(rooms_d, int(floor(beyond.x)), int(floor(beyond.y)), rm.rid)
			if nb != "" and bool((site.rooms[nb] as Dictionary).get("upper", false)): continue
			var lx: float = -h + HouseKit.U * (i + 0.5)
			var kind := "window" if (nb == "" and HouseRoom.window_at(n, i)) else ("plain_a" if (i + si) % 2 == 0 else "plain_b")
			var seg: Node3D = HouseKit.piece("wall_" + kind)
			if seg:
				seg.position = Vector3(lx, 0, -h)
				sn.add_child(seg)
			var j: Node3D = VillageInteriors.fixture("jetty_seg")
			if j:
				j.position = Vector3(lx, -0.16, -h)
				sn.add_child(j)
		var cp: Node3D = HouseKit.piece("corner")
		if cp:
			cp.position = Vector3(-h, 0, -h)
			sn.add_child(cp)
		var jc: Node3D = VillageInteriors.fixture("jetty_corner")
		if jc:
			jc.position = Vector3(-h, -0.16, -h)
			sn.add_child(jc)
	if rm.roof:
		rm.roof.position.y += UPPER_Y
	_uppers[rm.rid] = up

# ------------------------------------------------------------------ inside test (building-local)
func contains(pos: Vector3, grow := 0.0) -> bool:
	if locked or not is_inside_tree(): return false
	var p := to_local(pos)
	if p.y < -0.8 or p.y > HouseKit.WALL_H + 0.5: return false
	for r in rooms.values():
		var h: float = HouseKit.half(r.size) - HouseKit.T + grow
		var c: Vector3 = r.position
		if absf(p.x - c.x) <= h and absf(p.z - c.z) <= h: return true
	return false

func footprint_corners() -> Array:
	var out: Array = []
	for r in rooms.values():
		var h: float = HouseKit.half(r.size) + 0.6
		var c: Vector3 = r.position
		out.append([to_global(c + Vector3(-h, 0, -h)), to_global(c + Vector3(h, 0, -h)), to_global(c + Vector3(h, 0, h)), to_global(c + Vector3(-h, 0, h))])
	return out

## Footprint radius around the building centre (for World's spawn keep-outs).
func centre_and_radius() -> Array:
	var mn := Vector3(INF, 0, INF)
	var mx := Vector3(-INF, 0, -INF)
	for r in rooms.values():
		var h: float = HouseKit.half(r.size) + 0.6
		mn.x = minf(mn.x, r.position.x - h); mn.z = minf(mn.z, r.position.z - h)
		mx.x = maxf(mx.x, r.position.x + h); mx.z = maxf(mx.z, r.position.z + h)
	var c := (mn + mx) * 0.5
	return [to_global(c), (mx - mn).length() * 0.5, mx.z - mn.z]

func bodies() -> Array:
	var out: Array = super()
	out.append_array(_extra_bodies)
	return out

## World positions + facing yaw (NPC convention: forward = (sin yaw, cos yaw)) of this building's markers.
func world_markers() -> Dictionary:
	var out := {}
	for k in markers_local:
		var e: Array = markers_local[k]
		var d: Vector3 = global_transform.basis * Vector3((e[1] as Vector2).x, 0, (e[1] as Vector2).y)
		out[k] = [to_global(e[0]), atan2(d.x, d.z)]
	return out

func door_out_world() -> Vector3:
	return to_global(door_out)

func door_in_world() -> Vector3:
	return to_global(door_in)

## World-space thresholds of every way in: the front door step and each archway open to the street (for WorldPerf's
## furniture culling and anything else that needs "is the camera near a door").
func entrances_world() -> Array:
	var out: Array = [door_out_world()]
	for a in _open_arches:
		out.append(to_global(a[0] as Vector3))
	return out

## Door waypoints to walk from outside to `inside_pos` (world): [outside the nearest entrance, just inside it].
func entry_points(inside_pos: Vector3) -> Array:
	var best_out := door_out_world()
	var best_in := door_in_world()
	var bd := best_in.distance_to(inside_pos)
	for a in _open_arches:
		var o: Vector3 = to_global((a[0] as Vector3) + (a[1] as Vector3) * 1.6)
		var i: Vector3 = to_global((a[0] as Vector3) - (a[1] as Vector3) * 1.1 + Vector3(0, HouseKit.FLOOR_Y, 0))
		if i.distance_to(inside_pos) < bd:
			bd = i.distance_to(inside_pos)
			best_out = o
			best_in = i
	return [best_out, best_in]

# ------------------------------------------------------------------ walking inside (villager routes, Systems QA v2)
## A 0.25 m walk grid over the rooms, built once from the building's real static colliders (walls, counters, tables,
## benches): a cell is free when a villager capsule (r 0.3, from knee to head) fits there. Routes inside go round the
## furniture instead of across it (tavern seat 3 and 7 to the door crossed table and bench tops).
const WALK_CELL := 0.25
var _walk: Dictionary = {}       # {"o": Vector2 local min corner, "w": int, "h": int, "free": PackedByteArray}

func _walk_grid() -> Dictionary:
	if not _walk.is_empty() or not is_inside_tree(): return _walk
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for r in rooms.values():
		var h: float = HouseKit.half(r.size)
		var c: Vector3 = r.position
		mn = Vector2(minf(mn.x, c.x - h), minf(mn.y, c.z - h))
		mx = Vector2(maxf(mx.x, c.x + h), maxf(mx.y, c.z + h))
	if mn.x == INF: return _walk
	var w := int(ceil((mx.x - mn.x) / WALK_CELL))
	var hh := int(ceil((mx.y - mn.y) / WALK_CELL))
	var free := PackedByteArray()
	free.resize(w * hh)
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collide_with_areas = false
	for j in hh:
		for i in w:
			var lp := Vector3(mn.x + (i + 0.5) * WALK_CELL, HouseKit.FLOOR_Y, mn.y + (j + 0.5) * WALK_CELL)
			var ok := false
			for r in rooms.values():
				var h2: float = HouseKit.half(r.size) - 0.02     # walls block through their colliders; doorways between rooms stay open
				if absf(lp.x - r.position.x) <= h2 and absf(lp.z - r.position.z) <= h2: ok = true
			if ok:
				q.transform = Transform3D(Basis(), to_global(lp + Vector3(0, 0.95, 0)))     # capsule 0.3 .. 1.6 m
				for hit in space.intersect_shape(q, 4):
					if hit.collider is StaticBody3D: ok = false
			free[j * w + i] = 1 if ok else 0
	_walk = {"o": mn, "w": w, "h": hh, "free": free}
	return _walk

func _cell_of(g: Dictionary, lp: Vector3) -> Vector2i:
	return Vector2i(clampi(int((lp.x - g.o.x) / WALK_CELL), 0, int(g.w) - 1), clampi(int((lp.z - g.o.y) / WALK_CELL), 0, int(g.h) - 1))

func _cell_pos(g: Dictionary, c: Vector2i) -> Vector3:
	return Vector3(g.o.x + (c.x + 0.5) * WALK_CELL, HouseKit.FLOOR_Y, g.o.y + (c.y + 0.5) * WALK_CELL)

func _is_free(g: Dictionary, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= int(g.w) or c.y >= int(g.h): return false
	return (g.free as PackedByteArray)[c.y * int(g.w) + c.x] == 1

func _nearest_free(g: Dictionary, c: Vector2i) -> Vector2i:
	if _is_free(g, c): return c
	for rad in range(1, 10):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if maxi(absi(dx), absi(dy)) != rad: continue
				var n := c + Vector2i(dx, dy)
				if _is_free(g, n) and Vector2(dx, dy).length() < bd:
					bd = Vector2(dx, dy).length()
					best = n
		if best.x >= 0: return best
	return c

func _clear_line(g: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var d := Vector2(b - a)
	var n := int(ceil(d.length() * 2.0)) + 1
	for k in n + 1:
		var p := Vector2(a) + d * (float(k) / float(n))
		if not _is_free(g, Vector2i(roundi(p.x), roundi(p.y))): return false
	return true

## World waypoints from `from_w` to `to_w`, both inside this building, round the furniture (string-pulled A*). The last
## point is `to_w`. Empty if there's no grid; a straight line if no path is found.
func inside_path(from_w: Vector3, to_w: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g := _walk_grid()
	if g.is_empty():
		out.append(to_w)
		return out
	var a := _nearest_free(g, _cell_of(g, to_local(from_w)))
	var b := _nearest_free(g, _cell_of(g, to_local(to_w)))
	var cells: Array = _astar(g, a, b)
	if cells.is_empty():
		out.append(to_w)
		return out
	# string-pull: keep only the corners the straight line can't skip
	var keep: Array = [cells[0]]
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not _clear_line(g, cells[i], cells[j]): j -= 1
		keep.append(cells[j])
		i = j
	var sa := _cell_of(g, to_local(from_w))
	if sa != a: out.append(to_global(_cell_pos(g, a)))      # step off the seat onto the aisle first
	for k in range(1, keep.size()):
		out.append(to_global(_cell_pos(g, keep[k])))
	out.append(to_w)
	return out

func _astar(g: Dictionary, a: Vector2i, b: Vector2i) -> Array:
	if not _is_free(g, a) or not _is_free(g, b): return []
	var ag: AStarGrid2D = g.get("astar")
	if ag == null:
		ag = AStarGrid2D.new()
		ag.region = Rect2i(0, 0, int(g.w), int(g.h))
		ag.cell_size = Vector2.ONE
		ag.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		ag.update()
		for j in int(g.h):
			for i in int(g.w):
				if not _is_free(g, Vector2i(i, j)): ag.set_point_solid(Vector2i(i, j), true)
		g["astar"] = ag
	return Array(ag.get_id_path(a, b))

# ------------------------------------------------------------------ fixtures
func _add_fixture(f: Dictionary, idx: int, roof_c: Color, plaster_c: Color) -> void:
	var rid := String(f.get("room", ""))
	var c := room_centre(rid)
	var hi := room_half(rid)
	var model := String(f.get("m", ""))
	var n: Node3D = VillageInteriors.fixture(model) if model != "" else HouseKit.piece(String(f.get("k", "")))
	if n == null:
		return
	var holder := Node3D.new()
	holder.name = (model if model != "" else String(f.get("k", ""))).capitalize().replace(" ", "") + str(idx)
	var pos := Vector3(float(f.get("x", 0.0)), float(f.get("y", HouseKit.FLOOR_Y)), float(f.get("z", 0.0)))
	var rot := float(f.get("r", 0.0))
	if f.has("wall"):
		var t := float(f.get("t", 0.0))
		var dd := float(f.get("d", 0.0))     # inward from the wall line: the wall collider stands 5 cm proud of the plaster
		match String(f.wall):
			"N": pos = Vector3(t, pos.y, -hi + dd); rot = 180.0
			"S": pos = Vector3(t, pos.y, hi - dd); rot = 0.0
			"W": pos = Vector3(-hi + dd, pos.y, t); rot = -90.0
			"E": pos = Vector3(hi - dd, pos.y, t); rot = 90.0
	if bool(f.get("outside", false)): pos.y = 0.0
	if f.has("outwall"):                 # stands outside against that wall of the room, facing away from the building
		var ho: float = hi + HouseKit.T + 0.02 + float(f.get("out", 0.0))
		var to: float = float(f.get("t", 0.0))
		match String(f.outwall):
			"N": pos = Vector3(to, 0.0, -ho); rot = 0.0
			"S": pos = Vector3(to, 0.0, ho); rot = 180.0
			"W": pos = Vector3(-ho, 0.0, to); rot = 90.0
			"E": pos = Vector3(ho, 0.0, to); rot = -90.0
	holder.position = c + pos
	holder.rotation.y = deg_to_rad(rot)
	if f.has("s"): n.scale = Vector3.ONE * float(f.s)
	holder.add_child(n)
	fixtures_root.add_child(holder)
	fixture_nodes["%s#%d" % [model if model != "" else String(f.get("k", "")), idx]] = holder
	_tint_painted(n, f.get("paint", Color("#7fb3ad")) if model != "" else roof_c, plaster_c)
	var fpal: Dictionary = (_room_palette(rid).get("furn", {}) as Dictionary).duplicate()
	if f.has("pal"): fpal.merge(f.pal, true)       # per-fixture overrides, e.g. painted shelving or a recoloured armchair
	_apply_palette(n, fpal, true)
	_fix_special_meshes(n)
	var hanging := pos.y > 2.0
	var default_solid := not hanging
	if f.has("wall") and (model == "" or model == "tool_rack"): default_solid = false   # frames, shelves of books, racks
	if bool(f.get("solid", default_solid)):
		_add_collider(holder, n, f.get("box", Vector3.ZERO))
	if f.has("light"):
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = Color(1.0, 0.74, 0.44)
		l.omni_range = 5.5 if hanging else 4.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		var bulb := n.find_child("Bulb*", true, false) as Node3D
		l.position = (bulb.position + Vector3(0, -0.45 if hanging else 0.5, 0)) if bulb and hanging else Vector3(0, -0.5 if hanging else 1.2, 0)
		holder.add_child(l)
		_lights.append([l, float(f.light), 0.06])
	match String(f.get("fx", "")):
		"forge": _fx_forge(holder, n)
		"bellows": _fx_bellows(n)
		"steam": _fx_steam(holder, Vector3(0, 0.55, 0), 6, 0.5)
		"chimney": _fx_chimney(holder)
		"range": _fx_range(holder, n)
		"mirror": holder.set_meta("mirror", true)
		"soon": _fx_soon_board(n)
		"dice": holder.set_meta("dice_table", true)
	if f.has("awn"):
		_awning_cloth(n, (f.awn as Array)[0], (f.awn as Array)[1])
	if f.has("station"):
		var sd: Dictionary = f.station
		var st := InteriorStation.new()
		st.label = String(sd.get("label", "Use"))
		st.panel = String(sd.get("panel", ""))
		st.panel_data = (sd.get("data", {}) as Dictionary).duplicate(true)
		st.radius = float(sd.get("radius", 2.0))
		st.focus_offset = sd.get("focus", Vector3(0, 1.0, 0))
		st.building = self
		st.name = "Station_" + holder.name
		holder.add_child(st)
		stations.append(st)

## Fixtures get instance-uniform-free twins of the kit materials as surface overrides, with the paint / plaster tint
## baked in (see VillageInteriors.static_material). Only the shells (walls, roofs, jetty) keep the fading shader.
func _make_static(n: Node, paint: Color, plaster: Color) -> void:
	for g in HouseKit.geoms(n):
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(si)
			var st := VillageInteriors.static_material(base, paint, plaster)
			# always as an override: kit meshes get their per-instance materials back after the building is assembled
			if VillageInteriors.source_of(st) != st: mi.set_surface_override_material(si, st)

func _tint_painted(n: Node, paint: Color, plaster: Color) -> void:
	_make_static(n, paint, plaster)

## Water and mirror glass must not use the window-glow glass material.
func _fix_special_meshes(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Water"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.2, 0.36, 0.44, 0.92)
			m.roughness = 0.08
			m.metallic = 0.3
			(mi as MeshInstance3D).material_override = m
		elif nm.begins_with("Glass"):
			var m2 := StandardMaterial3D.new()
			m2.albedo_color = Color(0.74, 0.86, 0.92)
			m2.roughness = 0.06
			m2.metallic = 0.85
			(mi as MeshInstance3D).material_override = m2
		elif nm.begins_with("Bulb") or nm.begins_with("Flame") or nm.begins_with("Coals") or nm.begins_with("Fire"):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# warm, saturated glow that survives the tonemapper (the kit's fire material clips to white under Forward+)
			var col := Color(1.0, 0.36, 0.07) if nm.begins_with("Coals") else (Color(1.0, 0.58, 0.14) if nm.begins_with("Fire") else Color(1.0, 0.78, 0.42))
			(mi as MeshInstance3D).material_override = _glow_material(col, 1.25 if nm.begins_with("Bulb") or nm.begins_with("Flame") else 1.5)

static var _glow_mats: Dictionary = {}

static func _glow_material(col: Color, energy: float) -> ShaderMaterial:
	var key := "%s/%.2f" % [col.to_html(), energy]
	if _glow_mats.has(key): return _glow_mats[key]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 glow : source_color = vec3(1.0, 0.5, 0.1);
uniform float energy = 1.4;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float f = 0.82 + 0.18 * sin(TIME * 11.0 + wp.x * 9.0) * sin(TIME * 6.3 + wp.z * 5.0);
	// vertex green carries the painted hot/cool variation of the coals and flame tips
	ALBEDO = glow * mix(0.75, 1.2, COLOR.g) * energy * f;
}"""
	m.shader = sh
	m.set_shader_parameter("glow", col)
	m.set_shader_parameter("energy", energy)
	_glow_mats[key] = m
	return m

func _add_collider(holder: Node3D, n: Node3D, box := Vector3.ZERO) -> void:
	var bb := GameplayAssets.local_aabb(n)
	if box != Vector3.ZERO:      # explicit footprint (centred on the origin), e.g. the low stage platform
		bb = AABB(Vector3(-box.x * 0.5, 0, -box.z * 0.5), box)
	if bb.size.x <= 0.01 or bb.size.z <= 0.01: return
	bb.position *= n.scale
	bb.size *= n.scale
	var h := minf(bb.size.y, 2.2)
	if bb.position.y > 1.6: return           # hanging things never block
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.set_meta("surface", "wood")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(0.2, bb.size.x - 0.12), h, maxf(0.2, bb.size.z - 0.12))
	cs.shape = bs
	cs.position = Vector3(bb.position.x + bb.size.x * 0.5, maxf(bb.position.y, 0.0) + h * 0.5, bb.position.z + bb.size.z * 0.5)
	sb.add_child(cs)
	holder.add_child(sb)
	_extra_bodies.append(sb)

func _add_room_light(l: Array) -> void:
	var o := OmniLight3D.new()
	o.name = "RoomLight"
	o.light_color = Color(1.0, 0.8, 0.56)
	o.omni_range = float(l[5])
	o.omni_attenuation = 0.9
	o.shadow_enabled = false
	o.position = room_centre(String(l[0])) + Vector3(float(l[1]), float(l[2]), float(l[3]))
	if l.size() > 6: o.light_color = l[6]
	add_child(o)
	_lights.append([o, float(l[4]), 0.0])

# ------------------------------------------------------------------ night / lights
func set_night(v: float) -> void:
	super(v)
	if not is_equal_approx(v, _night_v) or v == 0.0:
		for g in _groups.values():
			for m in g.mats: (m as ShaderMaterial).set_shader_parameter("night", v)
	_night_v = v
	_apply_lights()

var _night_v := 0.0

func _apply_lights() -> void:
	for e in _lights:
		var l: OmniLight3D = e[0]
		if not is_instance_valid(l): continue
		# interiors are lit all day (lamps are burning); a little brighter after dark
		l.light_energy = float(e[1]) * (0.75 + 0.55 * _night_v) * (1.0 + float(e[2]) * sin(_fx_time * 7.0 + l.position.x * 3.0))

func _process(delta: float) -> void:
	_fx_time += delta
	if not _pulse.is_empty():
		for e in _pulse:
			var nd: Node3D = e[0]
			if not is_instance_valid(nd): continue
			var k: float = sin(_fx_time * float(e[1])) * sin(_fx_time * float(e[1]) * 0.43 + 1.3)
			if String(e[3]) == "y": nd.scale = Vector3(1.0, 1.0 + float(e[2]) * k, 1.0)
			else: nd.scale = Vector3.ONE * (1.0 + float(e[2]) * k)
	if Engine.get_process_frames() % 3 == 0:
		_apply_lights()
		for e in _bell_doors:
			var d: Node3D = e[0]
			if not is_instance_valid(d): continue
			var open_now := bool(d.get("is_open"))
			if open_now and not bool(e[1]) and not locked:
				HouseFx.sound("door_bell", d.global_position + Vector3(0, 2.1, 0))
			e[1] = open_now

# ------------------------------------------------------------------ effects
func _soft_particles(amount: int, life: float, col_a: Color, col_b: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	p.material_override = m
	p.direction = Vector3.UP
	var g := Gradient.new()
	g.set_color(0, Color(col_a, 0.0))
	g.add_point(0.15, col_a)
	g.set_color(g.get_point_count() - 1, Color(col_b, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _fx_forge(holder: Node3D, model: Node3D) -> void:
	var fire := model.find_child("Fire*", true, false) as Node3D
	if fire: _pulse.append([fire, 7.0, 0.12, "all"])
	var coals := model.find_child("Coals*", true, false) as Node3D
	if coals: _pulse.append([coals, 3.1, 0.03, "all"])
	# the forge is the key light of the room: deep orange, flickering, with shadows so the hood posts and anvil read
	var l := OmniLight3D.new()
	l.name = "ForgeLight"
	l.light_color = Color("#FFB04A")
	l.omni_range = 6.2            # real falloff: the pool reaches the anvil and counter, the corners stay dim and cool (AD r65)
	l.omni_attenuation = 2.2
	l.shadow_enabled = true
	l.shadow_bias = 0.08
	l.light_specular = 0.4
	l.position = Vector3(0, 1.45, 0)
	holder.add_child(l)
	_lights.append([l, 5.0, 0.2])
	var under := OmniLight3D.new()      # glow thrown up into the hood
	under.light_color = Color(1.0, 0.5, 0.18)
	under.omni_range = 2.4
	under.shadow_enabled = false
	under.position = Vector3(0, 1.7, 0)
	holder.add_child(under)
	_lights.append([under, 2.2, 0.3])
	# layered flame: soft additive tongues (wide and red at the base, narrow and yellow above)
	for layer in [[26, 0.75, 0.34, Color(1.0, 0.36, 0.06, 0.55), Color(0.85, 0.12, 0.02), 0.26, 0.55],
			[18, 0.6, 0.24, Color(1.0, 0.62, 0.14, 0.7), Color(1.0, 0.3, 0.04), 0.16, 0.8],
			[10, 0.45, 0.14, Color(1.0, 0.9, 0.5, 0.8), Color(1.0, 0.55, 0.1), 0.08, 1.0]]:
		var f := _soft_particles(int(layer[0]), float(layer[1]), layer[3], layer[4], float(layer[2]))
		(f.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		f.position = Vector3(0, 0.98, 0)
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		f.emission_sphere_radius = float(layer[5])
		f.spread = 8.0
		f.gravity = Vector3(0, 0.9, 0)
		f.initial_velocity_min = 0.35 * float(layer[6])
		f.initial_velocity_max = 0.8 * float(layer[6])
		f.scale_amount_min = 0.7
		f.scale_amount_max = 1.3
		var sc := Curve.new()
		sc.add_point(Vector2(0, 1.0))
		sc.add_point(Vector2(1, 0.25))
		f.scale_amount_curve = sc
		holder.add_child(f)
	# sparks: small bright embers thrown up and drifting into the hood
	var e := _soft_particles(34, 1.5, Color(1.0, 0.8, 0.35, 1.0), Color(1.0, 0.3, 0.05), 0.045)
	(e.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	e.position = Vector3(0, 1.05, 0)
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.3
	e.spread = 24.0
	e.gravity = Vector3(0, 0.5, 0)
	e.initial_velocity_min = 0.6
	e.initial_velocity_max = 1.5
	e.scale_amount_min = 0.5
	e.scale_amount_max = 1.4
	holder.add_child(e)
	# smoke drawn up into the hood
	var s := _soft_particles(14, 2.0, Color(0.34, 0.31, 0.3, 0.42), Color(0.3, 0.28, 0.27), 0.7)
	s.position = Vector3(0, 1.35, 0)
	s.spread = 5.0
	s.gravity = Vector3(0, 0.2, 0)
	s.initial_velocity_min = 0.4
	s.initial_velocity_max = 0.6
	holder.add_child(s)
	# soot on the ceiling above the hood and on the flags round the hearth
	for sd in [[Vector3(0, 3.32, 0), 3.6, 0.5, true], [Vector3(0, 0.035, 0), 3.4, 0.42, false]]:
		var q := MeshInstance3D.new()
		q.name = "FxSoot%d" % (0 if bool(sd[3]) else 1)     # a decal, not part of the forge's footprint (QA skips Fx*)
		var qm := QuadMesh.new()
		qm.size = Vector2(float(sd[1]), float(sd[1]))
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = GameplayFx.soft_texture()
		m.albedo_color = Color(0.07, 0.05, 0.05, float(sd[2]))
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material_override = m
		q.position = sd[0]
		q.rotation.x = PI * 0.5 if bool(sd[3]) else -PI * 0.5
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(q)
	HouseFx.audio("emitter", ["fire", holder, Vector3(0, 1.0, 0), -4.0, 16.0])

## Smoke from the top of the smithy's outdoor chimney stack.
func _fx_chimney(holder: Node3D) -> void:
	var top := _soft_particles(16, 5.0, Color(0.62, 0.6, 0.6, 0.4), Color(0.72, 0.7, 0.7), 1.3)
	top.position = Vector3(0, 12.9, -0.62)
	top.spread = 9.0
	top.gravity = Vector3(0.14, 0.22, 0.05)
	top.initial_velocity_min = 0.5
	top.initial_velocity_max = 0.9
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 1.8))
	top.scale_amount_curve = sc
	top.add_to_group("hv_night_smoke")      # Rendering: darkens and hides at night (no white ribbon in the night sky)
	holder.add_child(top)

## Striped canvas: vertex red picks between the shop's two awning colours.
func _awning_cloth(model: Node3D, a: Color, b: Color) -> void:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 col_a : source_color = vec3(0.85, 0.3, 0.25);
uniform vec3 col_b : source_color = vec3(0.98, 0.95, 0.87);
void fragment() {
	ALBEDO = mix(col_b, col_a, step(0.5, COLOR.r));
	ROUGHNESS = 0.9;
}"""
	m.shader = sh
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	for mi in model.find_children("Canvas*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m

func _fx_bellows(model: Node3D) -> void:
	var lung := model.find_child("Lung*", true, false) as Node3D
	if lung: _pulse.append([lung, 1.6, 0.05, "y"])

func _fx_steam(holder: Node3D, at: Vector3, amount: int, size: float) -> void:
	var s := _soft_particles(amount, 2.4, Color(1, 1, 1, 0.22), Color(1, 1, 1), size)
	s.position = at
	s.spread = 12.0
	s.gravity = Vector3(0, 0.2, 0)
	s.initial_velocity_min = 0.2
	s.initial_velocity_max = 0.45
	holder.add_child(s)

func _fx_range(holder: Node3D, model: Node3D) -> void:
	var fire := model.find_child("Fire*", true, false) as Node3D
	if fire: _pulse.append([fire, 6.0, 0.04, "all"])
	_fx_steam(holder, Vector3(-0.4, 1.3, -0.42), 7, 0.45)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.25)
	l.omni_range = 2.6
	l.shadow_enabled = false
	l.position = Vector3(-0.4, 0.4, -1.1)
	holder.add_child(l)
	_lights.append([l, 0.9, 0.18])

## "Opening soon" is painted onto the easel board as a texture (a sign you read, not floating text).
func _fx_soon_board(model: Node3D) -> void:
	var board := model.find_child("Board*", true, false) as MeshInstance3D
	if board == null: return
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 340)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var bg := ColorRect.new()
	bg.color = Color("#f6efe0")
	bg.size = Vector2(256, 340)
	vp.add_child(bg)
	var l := Label.new()
	l.text = "Opening\nsoon"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(256, 340)
	l.add_theme_font_size_override("font_size", 58)
	l.add_theme_color_override("font_color", Color("#7a5a86"))
	var f := GameplayAssets.ui_font()
	if f: l.add_theme_font_override("font", f)
	vp.add_child(l)
	add_child(vp)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.66)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = vp.get_texture()
	m.roughness = 0.9
	q.material_override = m
	q.position = Vector3(0, 0.72, -0.062)
	q.rotation = Vector3(deg_to_rad(8), PI, 0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(q)

# ------------------------------------------------------------------ signs / locked door
## Hanging painted sign on the front wall beside the door of room `rid` (dx metres along the wall from the door).
func _add_sign(icon: String, _rid: String, dx: float) -> void:
	if icon == "": return
	_hang_sign(icon, Vector3(dx, 3.0, 0.02), Vector3(0, 0, 1))

## at: local point on the wall face; out: local outward direction of that wall.
func _hang_sign(icon: String, at: Vector3, out: Vector3) -> void:
	var s := VillageInteriors.fixture("hanging_sign")
	if s == null: return
	s.name = "Sign_" + icon
	s.position = at
	s.rotation.y = atan2(-out.x, -out.z)      # the bracket reaches along the model's -Z
	add_child(s)
	_tint_painted(s, Color("#f3e8cf"), Color.WHITE)
	var board := s.find_child("Board*", true, false) as Node3D
	var host: Node3D = board if board else s
	for side in [1.0, -1.0]:
		var q := GameplayAssets.icon_quad(icon, 0.46)
		q.position = Vector3(0.028 * side, -0.55, -0.65)
		q.rotation.y = PI * 0.5 * side
		host.add_child(q)

func _lock_front() -> void:
	for rid in rooms.keys():
		var r = rooms[rid]
		if r.door:
			r.door.set_process(false)
			if r.door.has_method("set_open"): r.door.set_open(false, true)
			var sb := StaticBody3D.new()
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			# 0.15 m thick and wholly behind the wall line (inside), so nothing stands proud of the facade
			bs.size = Vector3(HouseKit.OPEN_HALF * 2.0 + 0.2, 3.2, 0.15)
			cs.shape = bs
			var dxf := Transform3D.IDENTITY
			var n: Node = r.door
			while n != null and n != self:
				if n is Node3D: dxf = (n as Node3D).transform * dxf
				n = n.get_parent()
			var inward: float = signf((dxf.affine_inverse() * room_centre(String(rid))).z)
			if inward == 0.0: inward = -1.0
			cs.position = Vector3(HouseKit.OPEN_HALF, 1.6, inward * 0.09)
			sb.add_child(cs)
			r.door.add_child(sb)
