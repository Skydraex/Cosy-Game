class_name HomePlot
extends Node3D
## One home-plot instance (DESIGN v12): the reusable scene every character's plot uses.
## Flat grass clearing with the 32 m build area in the middle (Farm draws its boundary, soil and objects; Housing puts the
## starter house at the north-centre), a closed ring of wooded hills as the horizon, the return gate at the south edge and
## the Visiting Board beside the path. Sits at Layout.plot_center(pid); ground is y = 0 everywhere a player can walk.
## Backdrop art is a first version: World may take it over (see team/inbox/world.md).

const TREES := "res://assets/custom/environment/trees/"
const DECOR := "res://assets/custom/environment/decor/"
const HILL_START := 44.0
const HILL_END := 120.0

var home: Node = null
var pid := -1
var gate: HomeGate = null
var board: HomeBoard = null
var _lights: Array[OmniLight3D] = []
var _light_cd := 0.0

func setup(h: Node, plot_id: int) -> void:
	home = h
	pid = plot_id
	name = "HomePlot%d" % plot_id
	position = Layout.plot_center(plot_id)

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + pid * 7919
	_build_ground(rng.randf() * 100.0)
	_build_walls()
	_build_entrance()
	_build_scenery(rng)
	# World team's backdrop art pass (grass mat, far mountain planes, groves, flower drifts, board dressing)
	if ResourceLoader.exists("res://src/world/world_backdrop.gd"):
		load("res://src/world/world_backdrop.gd").dress(self, get_meta("phase", 0.0), rng)

func rest_gate() -> void:
	if gate: gate.rest()

func _process(delta: float) -> void:
	_light_cd -= delta
	if _light_cd > 0.0: return
	_light_cd = 1.0
	var w := get_node_or_null("/root/Main/WorldRoot/World")
	var night: float = w.night_factor() if w and w.has_method("night_factor") else 0.0
	for l in _lights:
		l.light_energy = 1.6 * night
		l.visible = night > 0.02

# ---------------------------------------------------------------- ground + horizon
## Height of the backdrop hills at a point relative to the centre (0 inside the clearing).
func hill_height(x: float, z: float, phase: float) -> float:
	var r := sqrt(x * x + z * z)
	if r <= HILL_START: return 0.0
	var a := atan2(z, x)
	var t := clampf((r - HILL_START) / 40.0, 0.0, 1.0)
	var rise := t * t * (3.0 - 2.0 * t)
	var ridge := 20.0 + 6.0 * sin(a * 3.0 + phase) + 4.0 * sin(a * 7.0 + phase * 2.3) + 2.5 * sin(a * 13.0 + phase * 0.7)
	return rise * ridge

func _build_ground(phase: float) -> void:
	set_meta("phase", phase)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radii := [0.0, 16.0, 30.0, 40.0, HILL_START, 48.0, 53.0, 59.0, 66.0, 74.0, 84.0, 98.0, HILL_END]
	var segs := 64
	for ri in radii.size() - 1:
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var q := []
			for pr in [[radii[ri], a0], [radii[ri + 1], a0], [radii[ri + 1], a1], [radii[ri], a1]]:
				var x: float = cos(pr[1]) * pr[0]
				var z: float = sin(pr[1]) * pr[0]
				q.append(Vector3(x, hill_height(x, z, phase), z))
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(q[i].x, q[i].z) * 0.25)
				st.add_vertex(q[i])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = tex("grass_lush", Color(0.42, 0.62, 0.3), 1.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.0 * HILL_END, 4.0, 2.0 * HILL_END)
	cs.shape = b
	cs.position = Vector3(0, -2.0, 0)
	body.add_child(cs)
	add_child(body)

## Invisible ring that keeps players in the clearing (the hills are scenery, not terrain).
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "Edge"
	body.collision_layer = 1
	body.collision_mask = 0
	var n := 28
	var r := Layout.HOME_WALK_RADIUS + 0.75
	var w := 2.0 * r * tan(PI / n) + 0.6
	for i in n:
		var a := TAU * i / n
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(w, 8.0, 1.5)
		cs.shape = b
		cs.position = Vector3(cos(a) * r, 4.0, sin(a) * r)
		cs.rotation.y = -a + PI * 0.5
		body.add_child(cs)
	add_child(body)

# ---------------------------------------------------------------- entrance: return gate, path, board
func _build_entrance() -> void:
	var g := Layout.HOME_RETURN_GATE
	# dirt path from the gate to the edge of the build area
	var path := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.8, g.z - Layout.PLOT_SIZE * 0.5 + 2.0)
	path.mesh = pm
	path.material_override = tex("dirt_path", Color(0.62, 0.5, 0.36), 1.0, true)
	path.position = Vector3(0, 0.03, (g.z + Layout.PLOT_SIZE * 0.5) * 0.5 + 0.6)
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path)
	gate = HomeGate.new()
	gate.setup(home, "valley")
	gate.position = g
	gate.rotation.y = PI           # you walk south (+Z) through it
	add_child(gate)
	var arch := decor("garden_arch", g, PI, 1.5)
	if arch == null:
		arch = make_arch()
		arch.position = g
		add_child(arch)
	for sx: float in [-1.0, 1.0]:
		decor("stone_bollard", g + Vector3(2.3 * sx, 0, 0), 0.0, 1.6, true)
		var lp := g + Vector3(3.3 * sx, 0, -1.4)
		if decor("lantern_post", lp, 0.0, 1.0, true):
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.82, 0.55)
			l.omni_range = 9.0
			l.position = lp + Vector3(0, 2.6, 0)
			l.visible = false
			add_child(l)
			_lights.append(l)
		for k in 4:
			decor("hedge", g + Vector3((4.6 + k * 1.9) * sx, 0, 0.3 + 0.12 * k * k), sx * -0.12 * k, 1.0, true)
		decor("bush_hydrangea" if sx > 0.0 else "bush_flowering", g + Vector3(3.9 * sx, 0, -2.6), 0.6 * sx, 1.1)
	board = HomeBoard.new()
	board.setup(home)
	board.position = Layout.HOME_BOARD
	# front (-Z) turned towards people arriving on the path
	var to_path := Layout.HOME_ARRIVE - Layout.HOME_BOARD
	board.rotation.y = atan2(-to_path.x, -to_path.z) - 0.5
	add_child(board)
	var bl := OmniLight3D.new()
	bl.light_color = Color(1.0, 0.85, 0.6)
	bl.omni_range = 6.0
	bl.position = Layout.HOME_BOARD + Vector3(-0.6, 2.4, -1.0)
	bl.visible = false
	add_child(bl)
	_lights.append(bl)

# ---------------------------------------------------------------- scenery
func _build_scenery(rng: RandomNumberGenerator) -> void:
	var phase: float = get_meta("phase", 0.0)
	var species := ["scenery_broadleaf_a", "scenery_broadleaf_b", "scenery_broadleaf_c", "scenery_fir", "scenery_fir",
		"scenery_autumn", "blossom_tree"]
	# wooded slopes: two loose rings so the horizon is closed from every side
	for i in 46:
		var a := TAU * i / 46.0 + rng.randf_range(-0.05, 0.05)
		var r := rng.randf_range(46.0, 58.0) if i % 2 == 0 else rng.randf_range(60.0, 80.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = hill_height(p.x, p.z, phase) - 0.3
		tree(species[rng.randi() % species.size()], p, rng.randf() * TAU, rng.randf_range(1.0, 1.5))
	# soft edge of the clearing: bushes, flowers, rocks (never inside the build square, never on the path)
	var bits := ["bush_round", "bush_small", "bush_flowering", "bush_hydrangea", "flowers_wild", "flowers_pink", "flowers_blue",
		"flowers_yellow", "flowers_white", "rock_cluster", "rock_small", "grass_tuft", "grass_tuft", "mushrooms_brown"]
	for i in 60:
		var a := rng.randf() * TAU
		var r := rng.randf_range(27.0, 43.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 6.0 and p.z > 0.0: continue
		decor(bits[rng.randi() % bits.size()], p, rng.randf() * TAU, rng.randf_range(0.9, 1.4))
	# a few blossom trees inside the clearing, off the build square, for shade and a cosy frame
	for a: float in [0.55, 2.45, 3.75, 5.7]:
		var p := Vector3(cos(a) * 33.0, 0, sin(a) * 33.0)
		tree("blossom_tree" if a < 3.0 else "scenery_broadleaf_b", p, rng.randf() * TAU, 1.0, true)

func tree(species: String, pos: Vector3, yaw: float, scale_f: float, collide := false) -> Node3D:
	var n := _instance(TREES + species + ".glb", pos, yaw, scale_f, "nature")
	if n and collide:
		_collider(pos, 0.45, 3.0)
	return n

func decor(item: String, pos: Vector3, yaw: float, scale_f := 1.0, collide := false) -> Node3D:
	var n := _instance(DECOR + item + ".glb", pos, yaw, scale_f, "default")
	if n and collide:
		_collider(pos, 0.4 * scale_f, 1.2)
	return n

func _instance(path: String, pos: Vector3, yaw: float, scale_f: float, preset: String) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale_f
	add_child(n)
	Lookdev.apply(n, preset)
	return n

func _collider(pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	body.position = pos + Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	add_child(body)

# ---------------------------------------------------------------- shared helpers (also used by HomeGate / HomeBoard)
## Textured Lookdev material, or a flat colour when the set (or Lookdev) is missing.
static func tex(set_name: String, fallback: Color, uv_scale := 1.0, triplanar := false) -> Material:
	var m := Lookdev.material("toon", {"albedo": Color.WHITE})
	if m and Lookdev._apply_set(m, set_name, uv_scale, triplanar): return m
	return Lookdev.material("toon", {"albedo": fallback})

static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

## Plain timber arch, used only when no gate model exists at that spot.
static func make_arch() -> Node3D:
	var root := Node3D.new()
	root.name = "Arch"
	var wood := tex("wood_beam_walnut", Color(0.42, 0.28, 0.17))
	for sx: float in [-1.7, 1.7]:
		box(root, Vector3(0.28, 3.6, 0.28), Vector3(sx, 1.8, 0), wood)
	box(root, Vector3(4.2, 0.3, 0.36), Vector3(0, 3.6, 0), wood)
	box(root, Vector3(3.2, 0.22, 0.3), Vector3(0, 4.0, 0), wood)
	return root
