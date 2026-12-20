class_name FarmPlot
extends Node3D
## Visuals for one home plot (SPEC v12: instanced, never claimed): owner sign, boundary, tilled tiles/crops, placed buildings.
## Pure view of GameState.world.plots[str(id)] — all changes come through Farm's apply_* RPCs.
## Positioned at the world origin so children use world coordinates directly.

var farm: FarmManager = null
var plot_id := -1
var tiles: Dictionary = {}      # "x,z" -> CropTile
var buildings: Dictionary = {}  # uid -> FarmBuilding
var sign_node: FarmSign = null
var _boundary: Node3D = null
var _tiles_root: Node3D = null
var _build_root: Node3D = null

func setup(f: FarmManager, pid: int) -> void:
	farm = f
	plot_id = pid
	name = "Plot%d" % pid
	_tiles_root = Node3D.new()
	_tiles_root.name = "Tiles"
	add_child(_tiles_root)
	_build_root = Node3D.new()
	_build_root.name = "Buildings"
	add_child(_build_root)
	_place_sign()
	rebuild()

func center() -> Vector3:
	return FarmManager.plot_center(plot_id)

func rect() -> Rect2:
	return FarmManager.plot_rect(plot_id)

## Unit vector from the plot centre towards the edge with the entrance. Instanced home plots (SPEC v12): the provider
## says where (south, towards the return gate); default south.
func _facing_dir() -> Vector3:
	var p := FarmManager._provider()
	if p and p.has_method("plot_gate_dir"): return p.plot_gate_dir(plot_id)
	return Vector3(0, 0, 1)

func _place_sign() -> void:
	sign_node = FarmSign.new()
	add_child(sign_node)
	sign_node.setup(farm, plot_id)
	var out := _facing_dir()
	var side := Vector3(-out.z, 0, out.x)
	var p := center() + out * (Layout.PLOT_SIZE * 0.5 + 0.9) + side * 6.5
	p.y = farm.ground_height(p.x, p.z)
	sign_node.position = p
	# model faces -Z: point its front outwards (towards visitors)
	sign_node.rotation.y = atan2(-out.x, -out.z) + PI

func rebuild() -> void:
	var pd: Dictionary = farm.plot_data(plot_id)
	for k in tiles.keys():
		tiles[k].queue_free()
	tiles.clear()
	for k in pd.get("tiles", {}):
		set_tile(k, pd.tiles[k], "")
	for u in buildings.keys():
		buildings[u].queue_free()
	buildings.clear()
	for u in pd.get("buildings", {}):
		set_building(u, pd.buildings[u], "")
	refresh_owner()

func refresh_owner() -> void:
	if sign_node: sign_node.refresh()
	if _boundary:
		_boundary.queue_free()
	_boundary = _make_boundary(farm.plot_owner(plot_id) != "")
	add_child(_boundary)

# ---------------------------------------------------------------- tiles
func set_tile(key: String, d: Dictionary, fx: String) -> void:
	if d.is_empty():
		if tiles.has(key):
			var t: CropTile = tiles[key]
			tiles.erase(key)
			FarmFx.dust(_tiles_root, t.global_position, 0.6, Color(0.6, 0.5, 0.35, 0.5))
			t.queue_free()
		return
	var t: CropTile = tiles.get(key, null)
	var is_new := t == null
	if is_new:
		var xz := key.split(",")
		t = CropTile.new()
		t.setup(farm, plot_id, int(xz[0]), int(xz[1]))
		t.position = FarmManager.tile_center(plot_id, t.tx, t.tz) + Vector3(0, 0.005, 0)
		_tiles_root.add_child(t)
		tiles[key] = t
		if fx == "soil":
			t.scale = Vector3(0.6, 0.2, 0.6)
			var tw := t.create_tween()
			tw.tween_property(t, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.apply(d, fx != "")
	match fx:
		"till":
			FarmFx.dirt_puff(_tiles_root, t.global_position)
		"soil":
			FarmFx.dust(_tiles_root, t.global_position, 0.7, Color(0.7, 0.55, 0.4, 0.5))
		"plant":
			FarmFx.pop(_tiles_root, t.global_position, Color(0.55, 0.85, 0.35))
		"harvest":
			FarmFx.pop(_tiles_root, t.global_position, Color(1.0, 0.85, 0.35))

## Replace all tiles (new-day growth). Animates stage changes.
func sync_tiles(all_tiles: Dictionary) -> void:
	for k in tiles.keys():
		if not all_tiles.has(k):
			set_tile(k, {}, "")
	for k in all_tiles:
		set_tile(k, all_tiles[k], "grow" if tiles.has(k) else "")

# ---------------------------------------------------------------- buildings
func set_building(uid: String, d: Dictionary, fx: String) -> void:
	if d.is_empty():
		if buildings.has(uid):
			var b: FarmBuilding = buildings[uid]
			buildings.erase(uid)
			if fx == "remove": b.pop_out()
			else: b.queue_free()
		return
	if buildings.has(uid):
		buildings[uid].queue_free()
	var nb := FarmBuilding.new()
	_build_root.add_child(nb)
	nb.setup(farm, plot_id, uid, d)
	buildings[uid] = nb
	if fx == "place":
		nb.pop_in()

func update_lights() -> void:
	for u in buildings:
		buildings[u].update_light()

# ---------------------------------------------------------------- boundary
func _make_boundary(owned: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Boundary"
	var r := rect()
	var post_mat := FarmModels.mat("post", Color(0.55, 0.38, 0.22))
	var rope_mat := FarmModels.mat("rope", Color(0.86, 0.76, 0.55))
	var flag_mat := FarmModels.mat("ribbon", Color(0.95, 0.75, 0.3) if not owned else Color(0.48, 0.72, 0.42))
	var corners := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.08
	post_mesh.bottom_radius = 0.1
	post_mesh.height = 0.6
	post_mesh.radial_segments = 6
	post_mesh.rings = 1
	var posts: Array[Vector2] = []
	if owned:
		var step := 4.0
		for i in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			var n := int(round(a.distance_to(b) / step))
			for j in n:
				posts.append(a.lerp(b, float(j) / n))
	else:
		posts.assign(corners)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post_mesh
	mm.instance_count = posts.size()
	for i in posts.size():
		var p := posts[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.rotated(Vector3.UP, i * 0.7), Vector3(p.x, farm.ground_height(p.x, p.y) + 0.28, p.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = post_mat
	root.add_child(mmi)
	if owned:
		# low rope between posts, leaving a gap at the middle of the village-facing edge (entrance)
		var out := _facing_dir()
		var gate_mid := center() + out * Layout.PLOT_SIZE * 0.5
		for i in posts.size():
			var a := posts[i]
			var b := posts[(i + 1) % posts.size()]
			var mid := (a + b) * 0.5
			if Vector2(gate_mid.x, gate_mid.z).distance_to(mid) < 2.5:
				continue
			var seg_len := a.distance_to(b)
			var seg := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.025
			cm.height = seg_len
			cm.radial_segments = 4
			cm.rings = 1
			seg.mesh = cm
			seg.material_override = rope_mat
			seg.position = Vector3(mid.x, 0.42, mid.y)
			var d := (b - a).normalized()
			seg.basis = Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, -atan2(d.y, d.x))
			root.add_child(seg)
	# little ribbon flags on the corners
	for c in corners:
		var f := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.18, 0.02)
		f.mesh = bm
		f.material_override = flag_mat
		f.position = Vector3(c.x + 0.16, 0.5, c.y)
		root.add_child(f)
	return root
