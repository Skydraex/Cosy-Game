class_name WorldScenery
extends Node3D
## Decorative scenery: forests & groves, boulders, distant mountains, village (buildings, well,
## windmill, props, flags, lamp posts), lake dock, river bridge, water plants, MultiMesh foliage
## (grass, flowers, bushes, pebbles) and drifting clouds. Nothing here is interactive; it all keeps
## clear of the spawn points handed out by WorldSpawns and of the village stations / plots.

const NAT := "res://assets/kaykit/medieval/decoration/nature/"
const PROPS := "res://assets/kaykit/medieval/decoration/props/"
const BLD := "res://assets/kaykit/medieval/buildings/"

const SWAY_SHADER := preload("res://src/world/shaders/kaykit_sway.gdshader")
const GRASS_SHADER := preload("res://src/world/shaders/grass.gdshader")
const FLOWER_SHADER := preload("res://src/world/shaders/flower.gdshader")
const BUSH_SHADER := preload("res://src/world/shaders/bush.gdshader")
const CLOUD_SHADER := preload("res://src/world/shaders/cloud.gdshader")

const BATCH_CELL := 64.0
const PLAY_LIMIT := 398.0

var gen: TerrainGen
var spawns: WorldSpawns
var sky: SkyCycle
var _rng := RandomNumberGenerator.new()
var _mesh_cache := {}            # path -> [Mesh, Transform3D, AABB]
var _sway_mats := {}             # path -> ShaderMaterial
var _batches := {}               # key -> {mesh, mat, xf: [], custom: [], shadow, vis}
var _bodies := {}                # Vector2i -> StaticBody3D
var _lamps: Array = []           # [{light: OmniLight3D, mat: StandardMaterial3D}]
var _lantern_mat: StandardMaterial3D
var _clouds: Array = []          # Node3D
var _cloud_mat: ShaderMaterial
var _fans: Array = []            # windmill fan nodes
var _water: WorldWater
var features: WorldFeatures
var village: WorldVillage
var grass: Node3D                 # near-camera grass mat (world_grass.gd)
var wind := 0.35
## Village/outlying buildings: [{role, model, pos: Vector3, face: float, depth: float}]
var buildings: Array = []
## Named places contributed by scenery (bench seats, patio spots...)
var extra_markers := {}

func build(g: TerrainGen, s: WorldSpawns, sk: SkyCycle) -> void:
	name = "Scenery"
	gen = g
	spawns = s
	sky = sk
	_rng.seed = Layout.SEED + 101
	var tm := TerrainGen.BootTimer.new()
	village = WorldVillage.new()
	village.build(self, self)
	buildings = village.buildings
	tm.lap("scenery.village")
	_build_bridge()
	_build_old_plot_land()
	tm.lap("scenery.bridge+plots")
	_build_trees()
	tm.lap("scenery.trees")
	_build_boulders()
	tm.lap("scenery.boulders")
	var cliffs = preload("res://src/world/world_cliffs.gd").new()        # AD r84: cliff kit v3 skins the landform faces
	cliffs.build(self)
	tm.lap("scenery.cliffs (%d pieces)" % cliffs.placed)
	_build_mountains()
	_build_water_plants()
	tm.lap("scenery.mountains+water_plants")
	_build_foliage()
	tm.lap("scenery.foliage")
	features = WorldFeatures.new()
	add_child(features)
	features.build(gen, self)
	_build_plot_surrounds()
	var pois = preload("res://src/world/world_pois.gd").new()     # SPEC v33/v35: points of interest, stables pad, garden Home Gate
	pois.build(self)
	tm.lap("scenery.pois (%d)" % pois.built.size())
	tm.lap("scenery.features+surrounds")
	_flush_batches()
	tm.lap("scenery.flush_batches")
	grass = preload("res://src/world/world_grass.gd").new()
	add_child(grass)
	grass.setup(self)
	_water = get_parent().get_node_or_null("Water") as WorldWater

func _process(delta: float) -> void:
	if sky == null:
		return
	var nf := sky.night_factor
	# lamps glow at night
	var lamp_on := smoothstep(0.25, 0.75, nf)
	for l in _lamps:
		(l as OmniLight3D).light_energy = lamp_on * 3.0
		(l as OmniLight3D).visible = lamp_on > 0.01
	if _lantern_mat:
		_lantern_mat.emission_energy_multiplier = 0.4 + lamp_on * 3.0
	if _pool_mat:
		_pool_mat.albedo_color = Color(1.5 * lamp_on, 1.0 * lamp_on, 0.5 * lamp_on, 1.0)     # stronger warm pools (AD r63)
		_pools_root.visible = lamp_on > 0.01
	# clouds drift and follow the sky colours
	if _cloud_mat:
		var c := sky.cloud_tint
		_cloud_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		var sh := c.lerp(sky.horizon, 0.4).darkened(0.15)
		_cloud_mat.set_shader_parameter("shade", Vector3(sh.r, sh.g, sh.b))
	for cl in _clouds:
		var n := cl as Node3D
		n.position.x += delta * n.get_meta("speed", 1.0)
		if n.position.x > 720.0:
			n.position.x = -720.0
	if village:
		village.update(nf, delta, wind)
	if _water:
		_water.set_look(sky.horizon, nf)
	if features:
		features.set_night(nf)

# ================================================================================ model helpers
func _load_mesh(path: String) -> Array:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var out := []
	var ps: PackedScene = load(path)
	if ps:
		var n := ps.instantiate()
		var mis := n.find_children("*", "MeshInstance3D", true, false)
		if mis.size() > 0:
			var mi := mis[0] as MeshInstance3D
			var xf := Transform3D.IDENTITY
			var p: Node = mi
			while p != n and p is Node3D:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			out = [mi.mesh, xf, xf * mi.mesh.get_aabb()]
		n.free()
	_mesh_cache[path] = out
	return out

func _sway_mat(path: String, sway_start: float, amount: float) -> Material:
	var key := "%s|%s|%s" % [path, sway_start, amount]
	if _sway_mats.has(key):
		return _sway_mats[key]
	var m := ShaderMaterial.new()
	m.shader = SWAY_SHADER
	var md := _load_mesh(path)
	if md.size() > 0:
		var src = (md[0] as Mesh).surface_get_material(0)
		if src is StandardMaterial3D and src.albedo_texture:
			m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("sway_start", sway_start)
	m.set_shader_parameter("sway_amount", amount)
	_sway_mats[key] = m
	return m

## Queue one MultiMesh instance (batched per mesh+material per 64 m cell).
func _add_inst(tag: String, mesh: Mesh, mat: Material, xf: Transform3D, custom := Color(1, 1, 1, 1),
		vis_end := 0.0, shadow := true, cell := BATCH_CELL) -> void:
	var c := Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell))
	var key := "%s|%d|%d" % [tag, c.x, c.y]
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "mat": mat, "xf": [], "custom": [], "shadow": shadow, "vis": vis_end}
	_batches[key].xf.append(xf)
	_batches[key].custom.append(custom)

func _flush_batches() -> void:
	var root := Node3D.new()
	root.name = "Batches"
	add_child(root)
	for key in _batches:
		var b: Dictionary = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = false      # Performance (memory): every instance colour was white; 16 bytes less per instance
		mm.mesh = b.mesh
		var cnt: int = b.xf.size()
		mm.instance_count = cnt
		for i in cnt:
			mm.set_instance_transform(i, b.xf[i])
			mm.set_instance_custom_data(i, b.custom[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = b.mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if b.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if b.vis > 0.0:
			mmi.visibility_range_end = b.vis
			mmi.visibility_range_end_margin = b.vis * 0.15
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(mmi)
	_batches.clear()

func _body_for(x: float, z: float) -> StaticBody3D:
	var c := Vector2i(floori(x / BATCH_CELL), floori(z / BATCH_CELL))
	if _bodies.has(c):
		return _bodies[c]
	var b := StaticBody3D.new()
	b.name = "Collide_%d_%d" % [c.x, c.y]
	b.collision_mask = 0
	add_child(b)
	_bodies[c] = b
	return b

func _add_cylinder(pos: Vector3, radius: float, height: float) -> void:
	if absf(pos.x) > PLAY_LIMIT or absf(pos.z) > PLAY_LIMIT:
		return
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	cs.position = pos + Vector3(0, height * 0.5, 0)
	_body_for(pos.x, pos.z).add_child(cs)

func _add_box(xf: Transform3D, aabb: AABB, shrink := 0.9) -> void:
	if absf(xf.origin.x) > PLAY_LIMIT or absf(xf.origin.z) > PLAY_LIMIT:
		return
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var sc := xf.basis.get_scale()
	sh.size = Vector3(aabb.size.x * sc.x * shrink, aabb.size.y * sc.y, aabb.size.z * sc.z * shrink)
	cs.shape = sh
	var centre := xf * aabb.get_center()
	cs.transform = Transform3D(xf.basis.orthonormalized(), centre)
	_body_for(xf.origin.x, xf.origin.z).add_child(cs)

## Instantiate a KayKit scene as real nodes (village pieces). Returns the node.
func _place(path: String, pos: Vector3, rot_y: float, scale: float, collide := true, parent: Node = null) -> Node3D:
	var ps: PackedScene = load(path)
	if ps == null:
		push_warning("World: missing model %s" % path)
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale
	(parent if parent else self).add_child(n)
	if collide:
		var md := _load_mesh(path)
		if md.size() > 0:
			_add_box(n.transform, md[2])
	return n

func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, gen.height_at(x, z), z)

# ================================================================================ village
## Outlying cottages: [role, position, model, colour]
const COTTAGES := [["forest_cabin", Vector3(-81.5, 0, -135.9), "cottage_tall", "green"]]

## Lookdev models override KayKit ones when present: assets/custom/environment/buildings/<role|model>.glb
const ENV_DIR := "res://assets/custom/environment/"

static func env_model(sub: String, names: Array) -> String:
	for n in names:
		for ext in [".glb", ".gltf", ".tscn"]:
			var p := "%s%s/%s%s" % [ENV_DIR, sub, n, ext]
			if ResourceLoader.exists(p):
				return p
	return ""

## Gate (road-facing edge midpoint) of each plot.
static func plot_gate(i: int) -> Vector3:
	var c: Vector3 = Layout.PLOTS[i]
	var h := Layout.PLOT_SIZE * 0.5
	match i:
		0: return Vector3(c.x, 0, c.z - h)
		1: return Vector3(c.x, 0, c.z + h)
		2: return Vector3(c.x + h, 0, c.z)
		_: return Vector3(c.x - h, 0, c.z)

## Plots area dressing: lanterns at each gate, flower borders and hedges just outside the plot edge.
func _build_plot_surrounds() -> void:
	var root := Node3D.new()
	root.name = "PlotSurrounds"
	add_child(root)
	var fm := _flower_mat()
	var fl := WorldMeshes.flower()
	var bushes := [WorldMeshes.bush(0), WorldMeshes.bush(1), WorldMeshes.bush(2)]
	for i in Layout.PLOTS.size():
		var c: Vector3 = Layout.PLOTS[i]
		var gate := plot_gate(i)
		var out := (gate - c).normalized()
		var along := Vector3(-out.z, 0, out.x)
		extra_markers["plot_%d_gate" % i] = gate + out * 2.0
		for s: float in [-1.0, 1.0]:
			village.lamp(gate + out * 1.2 + along * 4.5 * s, s > 0.0, root)
		# storybook entrance: garden arch over the gate, a mailbox, and picket fence along the road edge
		var gy := WorldVillage.face_yaw(gate, gate + out)
		village.decor("garden_arch", gate + out * 1.0, gy, false, root)
		village.decor("mailbox", gate + out * 1.6 + along * 3.2, gy, true, root)
		var fe := Layout.PLOT_SIZE * 0.5 + 1.0
		var x := -fe + 1.0
		while x < fe - 0.5:
			if absf(x) > 2.6:
				var fp := gate + out * 1.0 + along * x
				village.decor("fence_picket", fp, atan2(along.x, along.z) + PI * 0.5, false, root)
			x += 2.0
		var fbody_len := fe * 2.0
		for side_s: float in [-1.0, 1.0]:
			var seg_c := gate + out * 1.0 + along * side_s * (fe * 0.5 + 1.3)
			_add_box(Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)), seg_c), AABB(Vector3(-0.1, 0, -(fbody_len * 0.5 - 2.6) * 0.5), Vector3(0.2, 1.0, fbody_len * 0.5 - 2.6)), 1.0)
		# flower border along all four edges (outside the plot), with a gap at the gate
		var h := Layout.PLOT_SIZE * 0.5 + 1.4
		for e in 4:
			var n := Vector3([0, 0, 1, -1][e], 0, [1, -1, 0, 0][e])
			var t := Vector3(-n.z, 0, n.x)
			for k in 46:
				var u := _rng.randf_range(-h, h)
				var p := c + n * (h + _rng.randf_range(-0.4, 0.6)) + t * u
				if p.distance_to(gate) < 6.0:
					continue
				var y := gen.height_at(p.x, p.z)
				if n.dot(out) < -0.5 and k % 3 == 0:
					# hedge along the back edge
					if k % 6 == 0 and village.decor("hedge", Vector3(p.x, y, p.z) + n * 0.8, atan2(t.x, t.z) + PI * 0.5, false, root):
						continue
					var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.3, 1.0, 1.3)), Vector3(p.x, y - 0.1, p.z) + n * 0.8)
					_add_inst("bush%d" % (k % 3), bushes[k % 3], _bush_material(), xf, Color(1, 1, 1, 1), 160.0, true)
				else:
					var fxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 1.5)), Vector3(p.x, y - 0.02, p.z))
					_add_inst("flower", fl, fm, fxf, _flower_colour(), 80.0, false, 32.0)

func _register_clear(pos: Vector3, r: float) -> void:
	spawns.occupy(pos.x, pos.y, pos.z, r)

func _lamp_post(pos: Vector3, with_light: bool, parent: Node) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var wood := WorldMeshes.mat(Color(0.36, 0.24, 0.15))
	var iron := WorldMeshes.mat(Color(0.2, 0.19, 0.2), 0.5)
	var stone := _stone_mat(0.5)
	_round_part(root, _cyl(0.32, 0.4, 0.4, 12), stone, Vector3(0, 0.2, 0))
	_round_part(root, _cyl(0.09, 0.12, 3.3, 10), wood, Vector3(0, 1.85, 0))
	var arm := _round_part(root, _cyl(0.05, 0.05, 0.85, 8), wood, Vector3(0.35, 3.35, 0))
	arm.rotation.z = PI * 0.5
	_round_part(root, _cyl(0.03, 0.22, 0.16, 10), iron, Vector3(0.72, 3.06, 0))
	var glass := SphereMesh.new()
	glass.radius = 0.17
	glass.height = 0.38
	glass.radial_segments = 12
	glass.rings = 6
	_round_part(root, glass, _lantern_mat, Vector3(0.72, 2.8, 0))
	_round_part(root, _cyl(0.14, 0.05, 0.08, 10), iron, Vector3(0.72, 2.58, 0))
	var finial := SphereMesh.new()
	finial.radius = 0.1
	finial.height = 0.2
	_round_part(root, finial, wood, Vector3(0, 3.55, 0))
	root.rotation.y = atan2(pos.x, pos.z) + PI * 0.5
	_add_cylinder(pos, 0.3, 3.5)
	_register_clear(pos, 1.0)
	if with_light:
		var l := OmniLight3D.new()
		l.position = Vector3(0.7, 2.6, 0)
		l.light_color = Color(1.0, 0.74, 0.45)
		l.omni_range = 13.0
		l.omni_attenuation = 1.2
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 20.0
		root.add_child(l)
		_lamps.append(l)

var _pool_mat: StandardMaterial3D
var _pool_mesh: QuadMesh
var _pools_root: Node3D

## Warm pool of light on the ground under a lamp (additive disc, fades in with the lamps at night). Works on every
## renderer and is not limited by the per-object light count on the big terrain chunks.
func light_pool(pos: Vector3, radius := 3.6) -> void:
	if _pool_mat == null:
		_pool_mat = StandardMaterial3D.new()
		_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_pool_mat.disable_receive_shadows = true
		_pool_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_pool_mat.no_depth_test = false
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.45, 0.45, 0.45, 1), Color(0, 0, 0, 1)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_pool_mat.albedo_texture = gt
		_pool_mat.albedo_color = Color(0, 0, 0, 1)
		_pool_mesh = QuadMesh.new()
		_pool_mesh.size = Vector2(2.0, 2.0)
		_pool_mesh.orientation = PlaneMesh.FACE_Y
		_pools_root = Node3D.new()
		_pools_root.name = "LightPools"
		_pools_root.visible = false
		add_child(_pools_root)
	var mi := MeshInstance3D.new()
	mi.mesh = _pool_mesh
	mi.material_override = _pool_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, gen.height_at(pos.x, pos.z) + 0.05, pos.z)
	mi.scale = Vector3(radius, 1.0, radius)
	_pools_root.add_child(mi)

func _cyl(top: float, bottom: float, h: float, segs: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

func _round_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _bench(pos: Vector3, rot: float, parent: Node) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	parent.add_child(root)
	var wood := WorldMeshes.mat(Color(0.6, 0.41, 0.25))
	var dark := WorldMeshes.mat(Color(0.4, 0.27, 0.17))
	var seat := _round_part(root, _cyl(0.2, 0.2, 2.1, 12), wood, Vector3(0, 0.52, 0))
	seat.rotation.z = PI * 0.5
	seat.scale = Vector3(1.0, 1.0, 1.4)
	var back := _round_part(root, _cyl(0.12, 0.12, 2.0, 10), wood, Vector3(0, 0.95, -0.28))
	back.rotation.z = PI * 0.5
	for x: float in [-0.8, 0.8]:
		_round_part(root, _cyl(0.08, 0.1, 0.5, 8), dark, Vector3(x, 0.25, 0.08))
		_round_part(root, _cyl(0.06, 0.07, 0.75, 8), dark, Vector3(x, 0.62, -0.28))
	_add_box(root.transform, AABB(Vector3(-1.0, 0, -0.35), Vector3(2.0, 0.7, 0.7)), 1.0)

func _planter(pos: Vector3, parent: Node) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	_round_part(holder, _cyl(0.75, 0.6, 0.55, 16), WorldMeshes.mat(Color(0.62, 0.42, 0.26)), Vector3(0, 0.27, 0))
	_round_part(holder, _cyl(0.78, 0.78, 0.08, 16), WorldMeshes.mat(Color(0.45, 0.3, 0.18)), Vector3(0, 0.52, 0))
	_round_part(holder, _cyl(0.68, 0.68, 0.04, 16), WorldMeshes.mat(Color(0.3, 0.2, 0.12)), Vector3(0, 0.54, 0))
	var fm := _flower_mat()
	for k in 7:
		var p := pos + Vector3(_rng.randf_range(-0.45, 0.45), 0.5, _rng.randf_range(-0.45, 0.45))
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.2, 1.6)), p)
		_add_inst("flower", WorldMeshes.flower(), fm, xf, _flower_colour(), 90.0, false)
	_add_box(Transform3D(Basis(), pos), AABB(Vector3(-0.7, 0, -0.7), Vector3(1.4, 0.8, 1.4)), 1.0)

# ================================================================================ dock & bridge
func _wood_plank(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = WorldMeshes.box(size, WorldMeshes.mat(col))
	mi.position = pos
	parent.add_child(mi)

func _build_dock() -> void:
	var pts: Array = TerrainGen.PATHS["west"]
	var end2: Vector2 = pts[pts.size() - 1]
	var lc := Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z)
	var dir := (lc - end2).normalized()
	# march to the shoreline
	var p := end2
	for i in 60:
		if gen.water_sd_at(p.x, p.y) < 0.0:
			break
		p += dir
	var start := p - dir * 2.5
	var length := 13.0
	var deck_y := Layout.WATER_Y + 0.62
	var root := Node3D.new()
	root.name = "Dock"
	root.position = Vector3(start.x, deck_y, start.y)
	root.rotation.y = atan2(dir.x, dir.y)
	add_child(root)
	var cols := [Color(0.58, 0.41, 0.25), Color(0.53, 0.37, 0.22), Color(0.62, 0.45, 0.28)]
	var n := int(length / 0.62)
	for i in n:
		_wood_plank(root, Vector3(2.8, 0.12, 0.56), Vector3(0, 0, i * 0.62), cols[i % 3])
	for i in range(0, n + 1, 4):
		for s: float in [-1.3, 1.3]:
			_wood_plank(root, Vector3(0.22, 2.2, 0.22), Vector3(s, -0.95, i * 0.62), Color(0.38, 0.26, 0.16))
	_wood_plank(root, Vector3(0.14, 0.14, length), Vector3(-1.3, 0.55, length * 0.5 - 0.3), Color(0.42, 0.29, 0.18))
	_wood_plank(root, Vector3(0.14, 0.14, length), Vector3(1.3, 0.55, length * 0.5 - 0.3), Color(0.42, 0.29, 0.18))
	for i in range(0, n + 1, 4):
		for s: float in [-1.3, 1.3]:
			_wood_plank(root, Vector3(0.14, 0.6, 0.14), Vector3(s, 0.3, i * 0.62), Color(0.38, 0.26, 0.16))
	var body := StaticBody3D.new()
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.8, 0.4, length)
	cs.shape = sh
	cs.position = Vector3(0, -0.14, length * 0.5 - 0.3)
	body.add_child(cs)
	for s: float in [-1.36, 1.36]:
		var rc := CollisionShape3D.new()
		var rs := BoxShape3D.new()
		rs.size = Vector3(0.12, 1.2, length)
		rc.shape = rs
		rc.position = Vector3(s, 0.5, length * 0.5 - 0.3)
		body.add_child(rc)
	# a few barrels & a lantern at the end
	_place(PROPS + "barrel.gltf", root.to_global(Vector3(0.8, 0.06, length - 1.2)), 0.3, 5.0, false)
	_place(PROPS + "bucket_empty.gltf", root.to_global(Vector3(-0.8, 0.06, length - 1.6)), 0.3, 5.0, false)
	spawns.occupy(start.x + dir.x * length * 0.5, deck_y, start.y + dir.y * length * 0.5, length * 0.5)

func _build_bridge() -> void:
	var pts: Array = TerrainGen.PATHS["south"]
	var e: Vector2 = pts[pts.size() - 1]
	# find the river crossing heading south from the path end
	var p := e
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var found := false
	for i in 80:
		p += Vector2(0, 0.5)
		if not found and gen.water_sd_at(p.x, p.y) < 0.0:
			a = p
			found = true
		elif found and gen.water_sd_at(p.x, p.y) > 0.0:
			b = p
			break
	if not found or b == Vector2.ZERO:
		return
	a -= Vector2(0, 3.0)
	b += Vector2(0, 3.0)
	var ha := gen.height_at(a.x, a.y)
	var hb := gen.height_at(b.x, b.y)
	var length := a.distance_to(b)
	var root := Node3D.new()
	root.name = "Bridge"
	root.position = Vector3(a.x, ha, a.y)
	root.rotation.y = atan2((b - a).x, (b - a).y)
	add_child(root)
	var body := StaticBody3D.new()
	root.add_child(body)
	var n := int(length / 0.55)
	var arch := 1.6
	var prev := Vector3(0, 0.1, 0)
	var cols := [Color(0.6, 0.43, 0.27), Color(0.55, 0.39, 0.24), Color(0.64, 0.47, 0.3)]
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(0.0, hb - ha, t) + sin(t * PI) * arch + 0.12
		var z := t * length
		_wood_plank(root, Vector3(3.2, 0.14, 0.5), Vector3(0, y, z), cols[i % 3])
		if i % 5 == 0:
			for s: float in [-1.55, 1.55]:
				_wood_plank(root, Vector3(0.2, 1.0, 0.2), Vector3(s, y + 0.5, z), Color(0.4, 0.27, 0.17))
			# piers down to the bed (QA: up to 3.4 m of air under the deck)
			var gp := root.transform * Vector3(0, 0, z)
			var bed := gen.height_at(gp.x, gp.z) - root.position.y - 0.4
			if y - 0.4 - bed > 0.3:
				for s: float in [-1.15, 1.15]:
					_wood_plank(root, Vector3(0.26, y - 0.4 - bed, 0.26), Vector3(s, (y - 0.4 + bed) * 0.5, z), Color(0.36, 0.25, 0.15))
		var cur := Vector3(0, y, z)
		if i > 0:
			var mid := (prev + cur) * 0.5
			var seg := cur - prev
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(3.2, 0.3, seg.length() + 0.05)
			cs.shape = sh
			cs.position = mid - Vector3(0, 0.08, 0)
			cs.rotation.x = -atan2(seg.y, seg.z)
			body.add_child(cs)
			for s: float in [-1.6, 1.6]:
				var rc := CollisionShape3D.new()
				var rs := BoxShape3D.new()
				rs.size = Vector3(0.15, 1.4, seg.length() + 0.05)
				rc.shape = rs
				rc.position = mid + Vector3(s, 0.6, 0)
				rc.rotation.x = -atan2(seg.y, seg.z)
				body.add_child(rc)
			# QA: stringers under the planks so the deck is carried, not floating treads
			for sx: float in [-1.15, 1.15]:
				var beam := MeshInstance3D.new()
				beam.mesh = WorldMeshes.box(Vector3(0.24, 0.32, seg.length() + 0.06), WorldMeshes.mat(Color(0.38, 0.26, 0.16)))
				beam.position = mid + Vector3(sx, -0.24, 0)
				beam.rotation.x = -atan2(seg.y, seg.z)
				root.add_child(beam)
			# railing
			var rail := MeshInstance3D.new()
			rail.mesh = WorldMeshes.box(Vector3(0.12, 0.12, seg.length() + 0.04), WorldMeshes.mat(Color(0.45, 0.31, 0.19)))
			for s: float in [-1.55, 1.55]:
				var r2 := rail.duplicate() as MeshInstance3D
				r2.position = mid + Vector3(s, 1.0, 0)
				r2.rotation.x = -atan2(seg.y, seg.z)
				root.add_child(r2)
			rail.queue_free()
		prev = cur
	spawns.occupy((a.x + b.x) * 0.5, ha, (a.y + b.y) * 0.5, length * 0.5 + 2.0)

# ================================================================================ former plot land (design v12)
## The four shared-map plots are retired (homes are instanced now). Their land becomes scenery: a blossom orchard, a
## wildflower meadow, a pond garden and a village green with a pumpkin patch. Positions come from Layout.LEGACY_PLOTS.
func _build_old_plot_land() -> void:
	var spots: Array = Layout.LEGACY_PLOTS
	if spots.size() < 4:
		return
	var root := Node3D.new()
	root.name = "OldPlotLand"
	add_child(root)
	_orchard(spots[0], root)
	_flower_meadow(spots[1], root)
	_pond_garden(spots[2], root)
	_village_green(spots[3], root)

func _land_ok(x: float, z: float, clear := 1.0) -> bool:
	return gen.water_sd_at(x, z) > 1.0 + clear and gen.path_dist_at(x, z) > 2.6 + clear and gen.normal_at(x, z).y > 0.8 \
		and not spawns.is_occupied(x, z, clear)

func _prop(item: String, x: float, z: float, yaw: float, parent: Node3D, scale := 1.0, collide := true, clear := 0.8) -> bool:
	if not _land_ok(x, z, clear * 0.5):
		return false
	if village.decor(item, Vector3(x, gen.height_at(x, z) - 0.02, z), yaw, collide, parent, scale) == null:
		return false
	spawns.occupy(x, 0, z, clear)
	return true

## Rows of blossom trees with a picnic table, ladders of crates and a low picket fence along the road side.
func _orchard(c: Vector3, root: Node3D) -> void:
	for ix in 4:
		for iz in 4:
			var x := c.x + (ix - 1.5) * 7.5 + _rng.randf_range(-0.8, 0.8)
			var z := c.z + (iz - 1.5) * 7.5 + _rng.randf_range(-0.8, 0.8)
			if ix in [1, 2] and iz in [1, 2] and (ix + iz) % 2 == 0:
				continue          # a clearing in the middle
			if _land_ok(x, z, 2.0):
				_decor_tree(x, z, "blossom_tree" if (ix + iz) % 3 != 0 else "scenery_broadleaf_c", 0.75)
	_prop("picnic_table", c.x, c.z, 0.4, root, 1.0, true, 2.0)
	_prop("picnic_blanket", c.x + 3.2, c.z + 2.4, 1.1, root, 1.0, false)
	for it in [["crate_produce", -2.6, 1.4], ["basket_apples", -2.0, 2.3], ["basket_apples", 2.4, -2.2], ["crate_stack", -3.4, -1.8],
			["barrel", 3.6, -1.0], ["birdhouse", -4.6, 4.0], ["hay_bale", 5.0, 3.6], ["sack_pile", 4.2, 4.6]]:
		_prop(it[0], c.x + float(it[1]), c.z + float(it[2]), _rng.randf() * TAU, root)
	for k in 7:
		_prop("fence_picket", c.x - 6.0 + k * 1.75, c.z - 15.5, 0.0, root, 1.0, false, 0.5)
	for k in 40:
		var fx := c.x + _rng.randf_range(-15, 15)
		var fz := c.z + _rng.randf_range(-15, 15)
		if _land_ok(fx, fz, 0.2):
			_flower_cluster(fx, fz, false)

## Drifts of lupins and small flowers, hay rolls, a bench under a big tree and bird houses.
func _flower_meadow(c: Vector3, root: Node3D) -> void:
	for k in 150:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 17.0
		var fx := c.x + cos(a) * r
		var fz := c.z + sin(a) * r
		if _land_ok(fx, fz, 0.2):
			_flower_cluster(fx, fz, k % 3 != 0)
	if _land_ok(c.x - 3.0, c.z + 2.0, 2.0):
		_decor_tree(c.x - 3.0, c.z + 2.0, "scenery_broadleaf_a", 1.5)
	_prop("bench", c.x - 0.6, c.z + 3.2, 2.2, root)
	for it in [["hay_round", 7.0, -5.0], ["hay_round", 9.2, -3.4], ["hay_round", -8.5, -7.0], ["birdhouse", 4.0, 7.5], ["birdhouse", -9.0, 5.0],
			["bush_flowering", 10.5, 6.0], ["bush_hydrangea", -6.5, 10.5], ["bush_flowering", -11.0, -2.0], ["rock_cluster", 2.5, -10.0],
			["flowers_wild", 1.5, 5.0], ["flowers_wild", -5.0, -4.0], ["flowers_tulips", 6.0, 1.5], ["flowers_tulips", -2.0, -8.0]]:
		_prop(it[0], c.x + float(it[1]), c.z + float(it[2]), _rng.randf() * TAU, root, _rng.randf_range(0.9, 1.3), String(it[0]) != "flowers_wild")

## A garden around the lily pond (WorldFeatures.PONDS): benches facing the water, stepping stones, arch, hydrangeas.
func _pond_garden(c: Vector3, root: Node3D) -> void:
	for k in 6:
		var a := TAU * k / 6.0 + 0.5
		var r := 13.5
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		if k % 3 == 0:
			_prop("bench", x, z, WorldVillage.face_yaw(Vector3(x, 0, z), c), root, 1.0, true, 1.4)
		elif _land_ok(x, z, 2.0):
			_decor_tree(x, z, "scenery_broadleaf_b" if k % 2 == 0 else "scenery_autumn", 0.9)
	for k in 14:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(10.0, 16.0)
		var kinds := ["bush_hydrangea", "bush_flowering", "flowers_blue", "flowers_white", "flowers_pink", "rock_small", "rock_cluster"]
		_prop(kinds[k % kinds.size()], c.x + cos(a) * r, c.z + sin(a) * r, _rng.randf() * TAU, root, _rng.randf_range(0.9, 1.3), false, 0.7)
	_prop("garden_arch", c.x + 12.0, c.z - 9.5, 0.9, root, 1.3, false, 1.5)
	_prop("stepping_stones", c.x + 10.0, c.z - 7.8, 0.9, root, 1.2, false, 0.3)
	_prop("lantern_post", c.x + 9.0, c.z + 9.5, 0.0, root, 1.0, true, 0.6)

## A green with a ring of big trees, a pumpkin patch with a cart, hay bales to sit on and bunting between two poles.
func _village_green(c: Vector3, root: Node3D) -> void:
	for k in 7:
		var a := TAU * k / 7.0 + 0.2
		var x := c.x + cos(a) * 14.0
		var z := c.z + sin(a) * 14.0
		if _land_ok(x, z, 2.0):
			_decor_tree(x, z, ["scenery_broadleaf_a", "scenery_autumn", "scenery_broadleaf_b"][k % 3], 1.1)
	_prop("cart", c.x + 4.5, c.z - 3.0, 0.7, root, 1.0, true, 3.0)   # QA v2: the 2.6 m cart needs 1.5 m clear (the orchard crate stack sat 0.33 m inside it)
	for k in 9:
		var px := c.x + 1.0 + (k % 3) * 1.9 + _rng.randf_range(-0.4, 0.4)
		var pz := c.z + 1.0 + (k / 3) * 1.9 + _rng.randf_range(-0.4, 0.4)
		_prop("pumpkin_pile" if k % 4 == 0 else "pumpkin", px, pz, _rng.randf() * TAU, root, _rng.randf_range(0.9, 1.4), false, 0.5)
	for it in [["hay_bale", -4.0, 2.0], ["hay_bale", -5.4, 0.4], ["hay_bale", -3.2, -1.4], ["picnic_table", -7.5, -5.0], ["barrel", 6.6, -1.0],
			["crate_stack", 6.0, -5.0], ["signpost", -9.5, 3.0], ["bunting", -1.0, -7.5], ["bush_round", 8.5, 6.5], ["bush_flowering", -9.0, 8.0]]:
		_prop(it[0], c.x + float(it[1]), c.z + float(it[2]), _rng.randf() * TAU if it[0] != "bunting" else 0.3, root, 1.0, it[0] != "bunting", 1.0)
	for k in 30:
		var fx := c.x + _rng.randf_range(-15, 15)
		var fz := c.z + _rng.randf_range(-15, 15)
		if _land_ok(fx, fz, 0.2):
			_flower_cluster(fx, fz, k % 4 == 0)

# ================================================================================ trees & rocks
const SINGLES := ["tree_single_A", "tree_single_B"]
const CLUMPS := ["trees_A_large", "trees_B_large", "trees_A_medium", "trees_B_medium"]

func _tree_ok(x: float, z: float, clear: float) -> bool:
	if absf(x) > 436.0 or absf(z) > 436.0:
		return false
	if WorldFeatures.in_reserved(x, z, clear):
		return false
	if WorldLandforms.climbable_at(x, z) or WorldLandforms.in_glide_lane(x, z, clear):     # v32: bare cliff slabs, clear glide lines
		return false
	# QA re-run: trees at a drop hung 2-5 m over it (footprint half over the edge): keep 3.5 m back from any steep ground
	for k in 6:
		var aa := k * TAU / 6.0
		if gen.climbable_at(x + cos(aa) * 5.0, z + sin(aa) * 5.0):      # 5 m: the kit stands 1.2 m proud of the face
			return false
	if WorldLandforms.outcrop_h(x, z) > 0.3:
		return false
	if Vector2(x, z).length() < 58.0:
		return false
	var half := Layout.PLOT_SIZE * 0.5 + 8.0
	for c in Layout.PLOTS:
		if absf(x - c.x) < half and absf(z - c.z) < half:
			return false
	if gen.path_dist_at(x, z) < 4.5 + clear * 0.5:
		return false
	if gen.water_sd_at(x, z) < 2.0 + clear * 0.4:
		return false
	if gen.normal_at(x, z).y < 0.62:
		return false
	return not spawns.is_occupied(x, z, clear)

func _build_trees() -> void:
	var step := 5.6
	var y_axis := Vector3.UP
	var i := 0
	var z := -436.0
	while z < 436.0:
		var x := -436.0
		while x < 436.0:
			i += 1
			var px := x + _rng.randf_range(-2.6, 2.6)
			var pz := z + _rng.randf_range(-2.6, 2.6)
			x += step
			var m := gen.mask_at(px, pz)
			var dd := pow(pow(absf(px), 6.0) + pow(absf(pz), 6.0), 1.0 / 6.0)
			var lake_d := Vector2(px - Layout.LAKE.center.x, pz - Layout.LAKE.center.z).length()
			var p := 0.035
			var clump_bias := 0.2
			if m.g > 0.05:
				p = lerpf(p, 0.9, m.g)
				clump_bias = 0.45
			if m.b > 0.3:
				p *= 0.5
			if m.a > 0.3:
				p = 0.0 if m.a > 0.6 else 0.05
			if dd > 350.0:
				p = maxf(p, 0.42 * smoothstep(350.0, 380.0, dd))
				clump_bias = 0.75
			if lake_d > Layout.LAKE.radius * 1.1 and lake_d < Layout.LAKE.radius * 1.6:
				p = maxf(p, 0.1)
			# a forest belt along the north between the woods and the quarry
			if pz < -300.0 and px > -90.0 and px < 160.0:
				p = maxf(p, 0.3)
			var noise := gen._n_shape.get_noise_2d(px * 0.5, pz * 0.5)
			p *= 0.6 + noise * 0.8 + 0.4
			if _rng.randf() > p:
				continue
			# v3: everything the player can reach or see up close uses Lookdev's leaf-card *scenery* variants (never the
			# five gatherable species). Cheap KayKit pines only on the outermost strip beyond the play boundary.
			if dd < 430.0 or _have_tree("scenery_fir"):      # (AD round 15: no cone pines in any frame; KayKit only if the fir is missing)
				if not _tree_ok(px, pz, 4.5):
					continue
				var near_lake := lake_d > Layout.LAKE.radius * 1.05 and lake_d < Layout.LAKE.radius * 1.7
				var sp := _scenery_species(m.g, near_lake, Vector2(px, pz).length(), dd)
				_decor_tree(px, pz, sp[0], sp[1])
				continue
			var clump := _rng.randf() < clump_bias
			var model: String = CLUMPS[_rng.randi() % CLUMPS.size()] if clump else SINGLES[_rng.randi() % SINGLES.size()]
			var clear := 4.5 if clump else 2.2
			if not _tree_ok(px, pz, clear):
				continue
			var path := NAT + model + ".gltf"
			var md := _load_mesh(path)
			if md.is_empty():
				continue
			var s := _rng.randf_range(7.0, 10.0) if not clump else _rng.randf_range(6.5, 9.0)
			var y := gen.height_at(px, pz) - 0.15
			var basis := Basis(y_axis, _rng.randf() * TAU).scaled(Vector3.ONE * s)
			var xf := Transform3D(basis, Vector3(px, y, pz)) * (md[1] as Transform3D)
			var hue := Color(_rng.randf_range(0.92, 1.05), _rng.randf_range(0.95, 1.05), _rng.randf_range(0.9, 1.0), 1.0)
			_add_inst("tree:" + model, md[0], _sway_mat(path, 0.28 if not clump else 0.2, 0.05), xf, hue, 0.0, true)
			spawns.occupy(px, y, pz, clear * 0.8)
			if clump:
				_add_cylinder(Vector3(px, y, pz), 0.22 * s, 6.0)
			else:
				_add_cylinder(Vector3(px, y, pz), 0.05 * s + 0.1, 5.0)
		z += step

const TREE_DIR := "res://assets/custom/environment/trees/"
var _tree_have := {}
var _broad_count := 0

func _have_tree(species: String) -> bool:
	if not _tree_have.has(species):
		_tree_have[species] = ResourceLoader.exists(TREE_DIR + species + ".glb")
	return _tree_have[species]

## Picks a scenery species + size for a spot: [species, scale multiplier].
## Forest = firs and tall broadleaves, valley = round broadleaves with autumn accents, blossom near the village,
## willows on the lake banks, mostly fir on the rim hills.
func _scenery_species(forest: float, near_lake: bool, dv: float, dd: float) -> Array:
	var r := _rng.randf()
	var r2 := _rng.randf()
	var broad: String = ["scenery_broadleaf_a", "scenery_broadleaf_b", "scenery_broadleaf_c"][_rng.randi() % 3]
	var species := broad
	var big := 1.0
	if near_lake and r < 0.5:
		species = "willow"
	elif dd > 350.0:
		species = "scenery_fir" if r < 0.6 else (broad if r < 0.92 else "scenery_autumn")
		big = 1.25 if species == "scenery_fir" else 1.1
	elif forest > 0.3:
		species = "scenery_fir" if r < 0.45 else (broad if r < 0.93 else "scenery_autumn")
		big = 1.15
	elif dv < 220.0 and r < 0.2:
		species = "blossom_tree"
	elif r < 0.32:
		species = "scenery_autumn"
	elif r < 0.42:
		species = "scenery_fir"
	if r2 < 0.08 and species != "willow" and species != "blossom_tree":
		big *= 1.55                 # the odd grand old tree
	# budget (Lookdev): broadleaves are 6-10k tris, so they stand near the village and paths; firs carry the mass forest
	if species.begins_with("scenery_broadleaf") or species == "scenery_autumn":
		if dv > 240.0 or _broad_count >= 220 or _rng.randf() < 0.6:
			species = "scenery_fir"
		else:
			_broad_count += 1
	if not _have_tree(species):
		species = "fir" if species == "scenery_fir" or forest > 0.3 or dd > 350.0 else "blossom_tree"
	return [species, big]

## Lookdev scenery species as MultiMesh parts. Returns false if unavailable.
func _decor_tree(px: float, pz: float, species: String, big := 1.0) -> bool:
	var parts := _scene_parts(TREE_DIR + species + ".glb", "nature")
	if parts.is_empty():
		return false
	# owner P19 / ENV_BRIEF: scenery trees rise behind the roofs
	var s := clampf(_rng.randf_range(0.85, 1.2) * big, 0.6, 1.35)     # Lookdev's trees are landmark-size at scale 1 (16-21 m)
	var y := gen.height_at(px, pz) - 0.1
	var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.92, 1.12), s)), Vector3(px, y, pz))
	for i in parts.size():
		_add_inst("lt:%s:%d" % [species, i], parts[i][0], null, xf * (parts[i][1] as Transform3D), Color(1, 1, 1, 1),
			260.0 if species != "scenery_fir" else 340.0, true, 32.0 if Vector2(px, pz).length() < 90.0 else BATCH_CELL)   # Lookdev: fades + LOD per smaller batch near the village
	spawns.occupy(px, y, pz, 3.6)
	_add_cylinder(Vector3(px, y, pz), 0.7 * s, 5.0)
	return true

var _parts_cache := {}
## Meshes of a scene with Lookdev materials baked into surface materials, + their local transforms.
func _scene_parts(path: String, preset: String) -> Array:
	if _parts_cache.has(path):
		return _parts_cache[path]
	var out := []
	if ResourceLoader.exists(path):
		var n: Node = (load(path) as PackedScene).instantiate()
		Lookdev.apply(n, preset)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var xf := Transform3D.IDENTITY
			var p: Node = m
			while p != n and p is Node3D:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var mesh := m.mesh.duplicate() as Mesh
			for si in mesh.get_surface_count():
				var mat: Material = m.material_override
				if mat == null:
					mat = m.get_surface_override_material(si)
				# AD r74: the maple bark set reads as cobblestones on big trunks; scenery trees use the oak bark
				if mat is ShaderMaterial and String(mat.get_meta("texture_set", "")) == "bark_maple":
					mat = (mat as ShaderMaterial).duplicate()
					Lookdev._apply_set(mat, "bark_oak", 1.0, false)
				if mat and mesh is ArrayMesh:
					(mesh as ArrayMesh).surface_set_material(si, mat)
			out.append([mesh, xf])
		n.free()
	_parts_cache[path] = out
	return out

func _broadleaf_at(px: float, pz: float, near_village: bool) -> void:
	var r := _rng.randf()
	var variant := 0 if r < 0.5 else 1
	if r > 0.86:
		variant = 2
	if r > (0.93 if not near_village else 0.78):
		variant = 3
	var s := _rng.randf_range(6.5, 9.5)
	var y := gen.height_at(px, pz) - 0.1
	var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.15), s)), Vector3(px, y, pz))
	var tint := Color(_rng.randf_range(0.9, 1.08), _rng.randf_range(0.92, 1.06), _rng.randf_range(0.9, 1.0), 1.0)
	_add_inst("broadleaf%d" % variant, WorldMeshes.broadleaf(variant), _bush_material(), xf, tint, 0.0, true)
	spawns.occupy(px, y, pz, 2.0)
	_add_cylinder(Vector3(px, y, pz), 0.07 * s, 5.0)

var _bush_plain: StandardMaterial3D
## Vertex-coloured material for single (non-MultiMesh) foliage nodes.
func _bush_material_plain() -> StandardMaterial3D:
	if _bush_plain == null:
		_bush_plain = StandardMaterial3D.new()
		_bush_plain.vertex_color_use_as_albedo = true
		_bush_plain.roughness = 0.9
	return _bush_plain

var _lt_wind_base := {}
## Weather wind 0..1: scales sway on our foliage shaders and Lookdev foliage (wind_strength).
func set_wind(w: float) -> void:
	if absf(w - wind) < 0.01:
		return
	wind = w
	var mul := lerpf(0.6, 3.2, w)
	for m in wind_materials():
		(m as ShaderMaterial).set_shader_parameter("wind_mul", mul)
	for path in _parts_cache:
		for part in _parts_cache[path]:
			var mesh: Mesh = part[0]
			for si in mesh.get_surface_count():
				var mat := mesh.surface_get_material(si) as ShaderMaterial
				if mat == null:
					continue
				var base = mat.get_shader_parameter("wind_strength")
				if base == null:
					continue
				if not _lt_wind_base.has(mat):
					_lt_wind_base[mat] = float(base)
				mat.set_shader_parameter("wind_strength", _lt_wind_base[mat] * mul)

## Every material with a `wind_mul` uniform (weather wind).
func wind_materials() -> Array:
	var out: Array = []
	for m in [_grass_mat, _flower_mat_c, _bush_mat, grass.mat if grass else null]:
		if m:
			out.append(m)
	for k in _sway_mats:
		out.append(_sway_mats[k])
	return out

func _bush_material() -> ShaderMaterial:
	if _bush_mat == null:
		_bush_mat = ShaderMaterial.new()
		_bush_mat.shader = BUSH_SHADER
	return _bush_mat

const STONE_MOSS := "res://src/lookdev/shaders/stone_moss.gdshader"
var _stone_mats := {}

## Mossy stone material (Lookdev's stone_moss shader when available).
func _stone_mat(moss: float) -> Material:
	var key := snappedf(moss, 0.1)
	if _stone_mats.has(key):
		return _stone_mats[key]
	var m: Material
	if ResourceLoader.exists(STONE_MOSS):
		var sm := ShaderMaterial.new()
		sm.shader = load(STONE_MOSS)
		sm.set_shader_parameter("use_vertex_color", true)
		sm.set_shader_parameter("albedo", Color(1, 1, 1, 1))
		sm.set_shader_parameter("moss_amount", moss)
		m = sm
	else:
		var st := StandardMaterial3D.new()
		st.vertex_color_use_as_albedo = true
		st.roughness = 0.9
		m = st
	_stone_mats[key] = m
	return m

func _build_boulders() -> void:
	# SPEC v33: boulders only where rock belongs: around outcrops, in boulder fields, along cliff feet and some banks
	for o in WorldLandforms.OUTCROPS:
		var c: Vector2 = o[0]
		var r: float = o[1]
		for k in int(4 + r * 0.4):
			var a := _rng.randf() * TAU
			var d := _rng.randf_range(r * 0.85, r + 4.0)
			_try_boulder(c.x + cos(a) * d, c.y + sin(a) * d, Vector2(1.2, 3.0), 0.5)
	for bf in WorldLandforms.BOULDER_FIELDS:
		var c: Vector2 = bf[0]
		var r: float = bf[1]
		for k in int(r * r / 26.0):
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * r
			_try_boulder(c.x + cos(a) * d, c.y + sin(a) * d, Vector2(1.0, 3.0) if _rng.randf() < 0.7 else Vector2(0.6, 1.2), 0.55)
	var foot := 0
	for t in 40000:
		if foot >= 170:
			break
		var x := _rng.randf_range(-392, 392)
		var z := _rng.randf_range(-392, 392)
		if gen.climbable_at(x, z) or not (gen.climbable_at(x + 5.0, z) or gen.climbable_at(x - 5.0, z) or gen.climbable_at(x, z + 5.0) or gen.climbable_at(x, z - 5.0)):
			continue
		if _try_boulder(x, z, Vector2(1.4, 3.2), 0.45):
			foot += 1
	var bank := 0
	for t in 20000:
		if bank >= 40:
			break
		var x := _rng.randf_range(-392, 392)
		var z := _rng.randf_range(-392, 392)
		var w := gen.water_sd_at(x, z)
		if w < 1.0 or w > 4.0:
			continue
		if _try_boulder(x, z, Vector2(1.2, 2.8), 0.75):
			bank += 1

	# pebbles (no collision)
	for k in 3600:
		var x := _rng.randf_range(-390, 390)
		var z := _rng.randf_range(-390, 390)
		var m := gen.mask_at(x, z)
		var chance := 0.015 + m.a * 0.45 + m.g * 0.08     # v33: pebbles mostly on rocky ground
		if _rng.randf() > chance:
			continue
		if gen.water_sd_at(x, z) < 0.5 or gen.path_dist_at(x, z) < 2.2 or Vector2(x, z).length() < 24.0:
			continue
		if Layout.plot_at(Vector3(x, 0, z)) >= 0 or spawns.is_occupied(x, z, 0.5):
			continue
		_boulder_at(Vector3(x, gen.height_at(x, z) - 0.05, z), _rng.randf_range(0.35, 0.9), 0.5, false)

func _try_boulder(x: float, z: float, sr: Vector2, moss: float) -> bool:
	if absf(x) > 392.0 or absf(z) > 392.0 or Vector2(x, z).length() < TerrainGen.VILLAGE_FLAT + 4.0:
		return false
	if gen.path_dist_at(x, z) < 3.2 or gen.water_sd_at(x, z) < 0.8 or WorldFeatures.in_reserved(x, z, 2.0):
		return false
	if Layout.plot_at(Vector3(x, 0, z)) >= 0 or spawns.is_occupied(x, z, 2.0) or WorldLandforms.in_glide_lane(x, z):
		return false
	if gen.normal_at(x, z).y < 0.6:
		return false
	var s := _rng.randf_range(sr.x, sr.y)
	_boulder_at(Vector3(x, gen.height_at(x, z) - 0.25 * s * 0.3, z), s, moss, true)
	spawns.occupy(x, gen.height_at(x, z), z, s * 0.6)
	return true

func _boulder_at(pos: Vector3, s: float, moss: float, collide: bool) -> void:
	var v := _rng.randi() % 4
	var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s * _rng.randf_range(0.9, 1.3), s * _rng.randf_range(0.8, 1.2), s))
	var xf := Transform3D(basis, pos)
	var tint := Color(1, 1, 1, 1)
	# Lookdev boulders (rocks/boulder_s|m|l, 0.6 / 1.6 / 3.5 m) instead of the faceted code rocks
	var lk := "boulder_l" if s > 2.6 else ("boulder_m" if s > 1.1 else "boulder_s")
	# AD r93: the Lookdev boulders read as white untextured blobs; anything over 1.1 m uses the cliff kit boulder (same
	# stone as the cliffs). Small ones keep boulder_s.
	if s > 1.1 and not _scene_parts(WorldCliffs.DIR + "cliff_boulder.glb", "nature").is_empty():
		var kparts := _scene_parts(WorldCliffs.DIR + "cliff_boulder.glb", "nature")
		var kxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.75, 1.0), s) / 2.4), pos)
		for ki in kparts.size():
			_add_inst("lr:kitb:%d" % ki, kparts[ki][0], null, kxf * (kparts[ki][1] as Transform3D), tint, 300.0, collide)
		if collide:
			_add_box(xf, AABB(Vector3(-0.45, 0, -0.45), Vector3(0.9, 0.7, 0.9)), 0.9)
			spawns.occupy(pos.x, pos.y, pos.z, s * 0.6)
		return
	var lparts := _scene_parts("res://assets/custom/environment/rocks/%s.glb" % lk, "nature")
	if lparts.is_empty():
		_add_inst("boulder%d_%s" % [v, snappedf(moss, 0.1)], WorldMeshes.boulder(v), _stone_mat(moss), xf, tint, 140.0 if not collide else 300.0, collide)
	else:
		var lref := 3.5 if s > 2.6 else (1.6 if s > 1.1 else 0.6)
		var lxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * (s / lref)), pos)
		for li in lparts.size():
			_add_inst("lr:%s:%d" % [lk, li], lparts[li][0], null, lxf * (lparts[li][1] as Transform3D), tint, 140.0 if not collide else 300.0, collide)
	if collide:
		_add_box(xf, AABB(Vector3(-0.45, 0, -0.45), Vector3(0.9, 0.7, 0.9)), 0.9)
		spawns.occupy(pos.x, pos.y, pos.z, s * 0.6)

## Distant snow-capped range: one ring mesh around the valley with rounded peaks, rock colour
## variation, snow caps and baked atmospheric tint (bluer/lighter with distance).
func _build_mountains() -> void:
	var n := FastNoiseLite.new()
	n.seed = Layout.SEED + 55
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.2
	n.fractal_octaves = 3
	var dn := FastNoiseLite.new()
	dn.seed = Layout.SEED + 56
	dn.frequency = 0.02
	# two layers: nearer green-blue foothills and a taller far range
	_mountain_layer(n, dn, 0, [[440.0, 0.0], [470.0, 0.3], [500.0, 0.75], [530.0, 1.0], [570.0, 0.7], [610.0, 0.3]], 42.0, 95.0, 0.0)
	_mountain_layer(n, dn, 1, [[520.0, 0.0], [580.0, 0.45], [640.0, 0.85], [690.0, 1.0], [740.0, 0.75], [820.0, 0.3]], 85.0, 180.0, 0.62)
	# third plane: tall, far and almost sky-coloured (layered depth, ref_23)
	_mountain_layer(n, dn, 2, [[860.0, 0.0], [960.0, 0.5], [1060.0, 0.9], [1140.0, 1.0], [1240.0, 0.7], [1380.0, 0.3]], 170.0, 340.0, 0.84)

func _mountain_layer(n: FastNoiseLite, dn: FastNoiseLite, layer: int, rows: Array, hmin: float, hmax: float, haze: float) -> void:
	var seg := 480
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var nr := rows.size()
	var haze_c := Color(0.55, 0.6, 0.86)
	for i in seg + 1:
		var a := TAU * float(i % seg) / seg
		var d := Vector2(cos(a), sin(a))
		var norm := pow(pow(absf(d.x), 6.0) + pow(absf(d.y), 6.0), 1.0 / 6.0)
		var o := float(layer) * 11.0
		var pk := n.get_noise_2d(cos(a) * 2.2 + o, sin(a) * 2.2 + o) * 0.5 + 0.5
		pk = pow(clampf(pk, 0.0, 1.0), 1.4)
		var peak := lerpf(hmin, hmax, pk)
		for r in nr:
			var rr: float = rows[r][0]
			var t: float = rows[r][1]
			var bump := n.get_noise_2d(cos(a) * 7.0 + r * 0.9 + o, sin(a) * 7.0 - o) * 6.0
			var tt := t * t * (3.0 - 2.0 * t)
			var h := lerpf(18.0, peak, tt) + bump * t
			var dist := rr / norm if layer == 0 and r < 2 else rr
			var p := d * dist
			verts.append(Vector3(p.x, h, p.y))
			var var_n := dn.get_noise_2d(p.x, p.y) * 0.5 + 0.5
			var grass := Color(0.27, 0.47, 0.3).lerp(Color(0.36, 0.52, 0.32), var_n)
			var rock := Color(0.44, 0.42, 0.47).lerp(Color(0.56, 0.5, 0.48), var_n)
			var c := grass.lerp(rock, smoothstep(hmin * 0.7 + 10.0, hmin + 30.0, h + bump))
			var snow_line := lerpf(hmax * 0.74, hmax * 0.64, var_n) if layer >= 1 else 1.0e6
			c = c.lerp(Color(0.96, 0.97, 1.0), smoothstep(snow_line - 4.0, snow_line + 4.0, h + bump * 1.5))
			c = c.lerp(haze_c, haze + 0.15 * t)
			cols.append(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		for r in nr - 1:
			var a0 := i * nr + r
			var a1 := (i + 1) * nr + r
			for k in [a0, a0 + 1, a1, a1, a0 + 1, a1 + 1]:     # front faces look inward/up (no normal flip on the visible side)
				st.set_color(cols[k])
				# soft normals: mostly up + a little inward relief -> evenly lit from any sun direction (no dark walls)
				var vv: Vector3 = verts[k]
				st.set_normal((Vector3.UP + Vector3(-vv.x, 0, -vv.z).normalized() * 0.45).normalized())
				st.add_vertex(vv)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var mi := MeshInstance3D.new()
	mi.name = "DistantRange%d" % layer
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_water_plants() -> void:
	var lilies := ["waterlily_A", "waterlily_B"]
	var plants := ["waterplant_A", "waterplant_B", "waterplant_C"]
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 3000:
		tries += 1
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.5, 1.15) * Layout.LAKE.radius
		var x: float = Layout.LAKE.center.x + cos(a) * r
		var z: float = Layout.LAKE.center.z + sin(a) * r
		var depth := Layout.WATER_Y - gen.height_at(x, z)
		if depth < 0.35 or depth > 1.8:
			continue
		if spawns.is_occupied(x, z, 1.5):
			continue
		# lilies grow in little clusters
		for k in _rng.randi_range(2, 5):
			var lx := x + _rng.randf_range(-1.8, 1.8)
			var lz := z + _rng.randf_range(-1.8, 1.8)
			if Layout.WATER_Y - gen.height_at(lx, lz) < 0.3:
				continue
			if _decor_inst("lily_pads", Vector3(lx, Layout.WATER_Y + 0.03, lz), _rng.randf_range(0.9, 1.5), 130.0):
				continue
			var model: String = lilies[_rng.randi() % 2]
			var md := _load_mesh(NAT + model + ".gltf")
			var s := _rng.randf_range(6.0, 9.0)
			var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(lx, Layout.WATER_Y + 0.02, lz))
			_add_inst("lily:" + model, md[0], null, xf, Color.WHITE, 120.0, false)
		placed += 1
	# reeds along every shoreline (lake + river)
	var reeds := 0
	tries = 0
	while reeds < 620 and tries < 30000:
		tries += 1
		var x := _rng.randf_range(-390, 395)
		var z := _rng.randf_range(120, 400)
		var sd := gen.water_sd_at(x, z)
		if sd < -1.6 or sd > 0.8:
			continue
		if absf(x) > 395.0 or spawns.is_occupied(x, z, 0.8) or gen.path_dist_at(x, z) < 3.0:
			continue
		var y := maxf(gen.height_at(x, z), Layout.WATER_Y - 0.6)
		if _decor_inst("reeds", Vector3(x, y - 0.15, z), _rng.randf_range(0.85, 1.35), 130.0):
			reeds += 1
			continue
		var model: String = plants[_rng.randi() % plants.size()]
		var path := NAT + model + ".gltf"
		var md := _load_mesh(path)
		var s := _rng.randf_range(5.0, 8.0)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y, z))
		_add_inst("reed:" + model, md[0], _sway_mat(path, 0.02, 0.6), xf, Color.WHITE, 120.0, false)
		reeds += 1

## One Lookdev decor piece as MultiMesh parts (painterly reeds, lily pads...). False when the model is missing.
func _decor_inst(item: String, pos: Vector3, s: float, vis: float) -> bool:
	var parts := _scene_parts("res://assets/custom/environment/decor/%s.glb" % item, "nature")
	if parts.is_empty():
		return false
	var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), pos)
	for i in parts.size():
		_add_inst("ld:%s:%d" % [item, i], parts[i][0], null, xf * (parts[i][1] as Transform3D), Color(1, 1, 1, 1), vis, false)
	return true

# ================================================================================ foliage
var _grass_mat: ShaderMaterial
var _flower_mat_c: ShaderMaterial
var _bush_mat: ShaderMaterial

func _flower_mat() -> ShaderMaterial:
	if _flower_mat_c == null:
		_flower_mat_c = ShaderMaterial.new()
		_flower_mat_c.shader = FLOWER_SHADER
	return _flower_mat_c

const FLOWER_COLOURS := [Color(1.0, 0.98, 0.94), Color(1.0, 0.86, 0.3), Color(1.0, 0.58, 0.72), Color(0.78, 0.62, 1.0),
	Color(1.0, 0.45, 0.35), Color(0.5, 0.7, 1.0), Color(1.0, 0.72, 0.45)]

func _flower_colour() -> Color:
	return FLOWER_COLOURS[_rng.randi() % FLOWER_COLOURS.size()]

const LUPIN_COLOURS := [Color(0.56, 0.36, 0.98), Color(0.42, 0.46, 1.0), Color(0.98, 0.56, 0.82), Color(0.72, 0.5, 1.0)]
const SMALL_FLOWER_COLOURS := [Color(1.0, 0.98, 0.94), Color(1.0, 0.86, 0.3), Color(1.0, 0.62, 0.74), Color(1.0, 0.98, 0.94)]

## 3–7 flowers of one kind and colour around (x, z).
func _flower_cluster(x: float, z: float, lupins: bool) -> void:
	if lupins and Vector2(x, z).length() < 45.0:
		lupins = false       # AD r94: up close the stacked-triangle lupins read as origami; round flowers round the village
	var mesh: Mesh = WorldMeshes.lupin() if lupins else WorldMeshes.flower()
	var col: Color = LUPIN_COLOURS[_rng.randi() % LUPIN_COLOURS.size()] if lupins else SMALL_FLOWER_COLOURS[_rng.randi() % SMALL_FLOWER_COLOURS.size()]
	var n := _rng.randi_range(3, 7)
	for i in n:
		var fx := x + _rng.randf_range(-0.9, 0.9)
		var fz := z + _rng.randf_range(-0.9, 0.9)
		if not _foliage_ground_ok(fx, fz):
			continue
		var fs := _rng.randf_range(0.9, 1.4) * (1.2 if lupins else 1.0)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * fs), Vector3(fx, gen.height_at(fx, fz) - 0.02, fz))
		_add_inst("lupin" if lupins else "flower", mesh, _flower_mat(), xf, col.lightened(_rng.randf_range(-0.05, 0.1)), 75.0, false, 32.0)

func _foliage_ground_ok(x: float, z: float) -> bool:
	var pr := Vector2(x, z).length()
	if pr < WorldVillage.PLAZA_R + 0.2:
		return false
	if village and pr < 80.0 and village.in_footprint(x, z, 0.4):
		return false
	if pr < WorldVillage.PLAZA_R + 1.5 and gen._n_detail.get_noise_2d(x * 2.0, z * 2.0) < 0.15:
		return false     # grass pockets break the cobble edge
	if WorldFeatures.in_hard_reserved(x, z):
		return false
	if gen.path_dist_at(x, z) < 2.3:
		return false
	if pr < 30.0 and _on_road_mouth(Vector2(x, z)):
		return false
	if gen.water_sd_at(x, z) < 0.6:
		return false
	var half := Layout.PLOT_SIZE * 0.5 + 0.5
	for c in Layout.PLOTS:
		if absf(x - c.x) < half and absf(z - c.z) < half:
			return false
	return true

## Lookdev v35: the cobbled tongue that joins each dirt road to the square (terrain.gdshader ROAD_MOUTHS): no grass on it.
static func _on_road_mouth(q: Vector2) -> bool:
	for key in TerrainGen.PATHS:
		var m: Vector2 = TerrainGen.PATHS[key][0]
		var dir := m.normalized()
		var a := dir * 17.0
		var b := m + dir * 2.6
		var t := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if q.distance_to(a + (b - a) * t) < 2.7:
			return true
	return false

func _build_foliage() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = GRASS_SHADER
	_grass_mat.set_shader_parameter("near_hide", 21.0)      # the fine near mat (world_grass.gd, fading 15-27 m) takes over inside ~21 m
	_grass_mat.set_shader_parameter("far_start", 40.0)      # P72: tufts thin + shorten 40-85 m, gone before the 90 m visibility range
	_grass_mat.set_shader_parameter("far_len", 45.0)
	_bush_material()
	var grass := WorldMeshes.grass_tuft()
	var fl := WorldMeshes.flower()
	var fm := _flower_mat()
	var bushes := [WorldMeshes.bush(0), WorldMeshes.bush(1), WorldMeshes.bush(2)]
	var lim := 395.0
	# grass + flowers on a jittered grid
	var step := 1.2      # v31: far tufts only (the near mat carries the close-up look); 800 m map
	var z := -lim
	while z < lim:
		var x := -lim
		while x < lim:
			var px := x + _rng.randf_range(-0.6, 0.6)
			var pz := z + _rng.randf_range(-0.6, 0.6)
			x += step
			var m := gen.mask_at(px, pz)
			var patch := gen._n_detail.get_noise_2d(px * 0.6, pz * 0.6)
			var dens := 0.62 + patch * 0.45 + m.b * 0.3 - m.a * 0.9 - m.r * 0.6
			if _rng.randf() > dens:
				continue
			if not _foliage_ground_ok(px, pz):
				continue
			var n := gen.normal_at(px, pz)
			if n.y < 0.8:
				continue
			var y := gen.height_at(px, pz)
			if y < Layout.WATER_Y + 0.35:
				continue
			# flowers in clusters of one kind/colour (lupins, daisies, buttercups...): lots in the meadow
			var fchance := 0.006 + m.b * 0.035 + (0.01 if patch > 0.35 else 0.0)
			if _rng.randf() < fchance:
				_flower_cluster(px, pz, m.b > 0.3 or _rng.randf() < 0.35)
				continue
			var s := _rng.randf_range(0.75, 1.25) * (1.0 + m.b * 0.3)
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.3), s))
			var xf := Transform3D(basis, Vector3(px, y - 0.03, pz))
			_add_inst("grass", grass, _grass_mat, xf, Color(m.g, m.b, _rng.randf(), 0), 90.0, false, 32.0)
		z += step
	# bushes
	for k in 9000:
		var px := _rng.randf_range(-lim, lim)
		var pz := _rng.randf_range(-lim, lim)
		var m := gen.mask_at(px, pz)
		var chance := (0.08 + m.g * 0.5 + (0.25 if gen.water_sd_at(px, pz) < 8.0 else 0.0)) * (1.0 - m.a)
		if _rng.randf() > chance:
			continue
		if not _foliage_ground_ok(px, pz) or gen.path_dist_at(px, pz) < 3.0:
			continue
		if Vector2(px, pz).length() < 50.0 or gen.normal_at(px, pz).y < 0.75:
			continue
		if spawns.is_occupied(px, pz, 1.2):
			continue
		var s := _rng.randf_range(0.8, 1.7)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.1), s)), Vector3(px, gen.height_at(px, pz) - 0.1, pz))
		var tint := Color(_rng.randf_range(0.85, 1.1), _rng.randf_range(0.9, 1.1), _rng.randf_range(0.85, 1.0), 1.0)
		# Lookdev shrubs (leaf cards) instead of the faceted code bushes
		if _decor_inst(["bush_round", "bush_small", "bush_flowering", "bush_round", "bush_hydrangea"][k % 5], Vector3(px, gen.height_at(px, pz) - 0.05, pz), s * 1.15, 150.0):
			spawns.occupy(px, 0, pz, 0.6 * s)
			continue
		_add_inst("bush%d" % (k % 3), bushes[k % 3], _bush_mat, xf, tint, 160.0, true)
		spawns.occupy(px, 0, pz, 0.6 * s)

# ================================================================================ clouds
func _build_clouds() -> void:
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = CLOUD_SHADER
	var root := Node3D.new()
	root.name = "Clouds"
	add_child(root)
	for i in 22:
		var model := "cloud_big" if _rng.randf() < 0.6 else "cloud_small"
		var md := _load_mesh(NAT + model + ".gltf")
		if md.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = md[0]
		mi.material_override = _cloud_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := _rng.randf_range(9.0, 17.0)
		mi.scale = Vector3(s, s * 0.8, s)
		mi.rotation.y = _rng.randf() * TAU
		mi.position = Vector3(_rng.randf_range(-700, 700), _rng.randf_range(110, 170), _rng.randf_range(-700, 700))
		mi.set_meta("speed", _rng.randf_range(0.6, 1.4))
		root.add_child(mi)
		_clouds.append(mi)
