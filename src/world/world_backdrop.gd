extends RefCounted
## World's art pass for the instanced home plot (design v12). Called by HomePlot after its own build:
##   preload("res://src/world/world_backdrop.gd").dress(self, phase, rng)
## Adds, around the plot (local coordinates, clearing radius 44 m, build square 32 m in the middle):
## a dense grass mat on the clearing, three hazy mountain planes behind the wooded hills, tall grove trees on the slopes,
## landmark trees at the clearing edge, flower drifts, and dressing around the Visiting Board. No gameplay nodes.

const TREES := "res://assets/custom/environment/trees/"
const DECOR := "res://assets/custom/environment/decor/"
const GRASS_SHADER := preload("res://src/world/shaders/grass.gdshader")

static func dress(plot: Node3D, phase: float, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.name = "WorldBackdrop"
	plot.add_child(holder)
	_grass(holder, rng)
	for layer in 3:
		_range(holder, layer, phase)
	# groves of tall trees on the slopes (5-9 per grove, mostly one species each) so crowns rise above everything
	var kinds := ["scenery_broadleaf_a", "scenery_broadleaf_b", "scenery_autumn", "scenery_fir", "scenery_broadleaf_c"]
	for gi in 9:
		var ga := TAU * gi / 9.0 + rng.randf_range(-0.2, 0.2)
		var gr := rng.randf_range(54.0, 74.0)
		var kind: String = kinds[gi % kinds.size()]
		for k in rng.randi_range(5, 9):
			var a := ga + rng.randf_range(-0.16, 0.16)
			var r := gr + rng.randf_range(-7.0, 9.0)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = _hill(plot, p, phase) - 0.4
			_inst(holder, TREES + (kind if rng.randf() < 0.75 else "scenery_broadleaf_b") + ".glb", p, rng.randf() * TAU, rng.randf_range(0.9, 1.2), "nature")
	# three landmark trees at the clearing edge (never on the path, south = +Z)
	for a: float in [1.05, 3.3, 5.1]:
		var p := Vector3(cos(a) * 40.5, 0, sin(a) * 40.5)
		if absf(p.x) < 8.0 and p.z > 0.0:
			continue
		_inst(holder, TREES + ("scenery_autumn" if a > 5.0 else "scenery_broadleaf_a") + ".glb", p, rng.randf() * TAU, 1.25, "nature")
	# flower drifts: 14 groups of one kind
	var flowers := ["flowers_pink", "flowers_blue", "flowers_white", "flowers_yellow", "flowers_tulips", "flowers_wild"]
	for gi in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24.0, 41.0)
		var c := Vector3(cos(a) * r, 0, sin(a) * r)
		if (absf(c.x) < 19.0 and absf(c.z) < 19.0) or (absf(c.x) < 5.0 and c.z > 0.0):
			continue
		var kind: String = flowers[gi % flowers.size()]
		for k in rng.randi_range(4, 7):
			_inst(holder, DECOR + kind + ".glb", c + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6)), rng.randf() * TAU, rng.randf_range(0.9, 1.3), "default")
	# a stepping-stone path from the gate path to the Visiting Board, edged with flowers (AD r74: the lawn needed a path)
	var brd := plot.get("board") as Node3D
	if brd:
		var a := Vector3(0, 0, 18.0)
		var b := brd.position + Vector3(0, 0, 1.6)
		var n := int(a.distance_to(b) / 2.6)
		for k in n:
			var q := a.lerp(b, (k + 0.5) / n)
			_inst(holder, DECOR + "stepping_stones.glb", q, atan2(b.x - a.x, b.z - a.z), 1.0, "default")
			if k % 2 == 0:
				var side := Vector3(b.z - a.z, 0, -(b.x - a.x)).normalized() * 1.3
				_inst(holder, DECOR + ["flowers_white", "flowers_pink", "flowers_blue"][k % 3] + ".glb", q + side, rng.randf() * TAU, 0.9, "default")
	# dressing around the Visiting Board (the board itself belongs to Home)
	var board := plot.get("board") as Node3D
	if board:
		var b := Node3D.new()
		b.name = "BoardDressing"
		b.position = board.position
		b.rotation.y = board.rotation.y
		holder.add_child(b)
		for pc in [["lantern_post", Vector3(-2.4, 0, 0.1), 0.0, 1.0], ["mailbox", Vector3(2.3, 0, -0.1), 0.0, 1.0], ["flower_pot", Vector3(-1.5, 0, -0.7), 0.6, 1.0],
				["flower_pot_yellow", Vector3(1.5, 0, -0.75), 1.9, 1.0], ["flowers_wild", Vector3(0, 0, 1.0), 0.0, 1.2], ["stepping_stones", Vector3(0, 0, -2.6), 0.0, 1.0],
				["bush_hydrangea", Vector3(-3.2, 0, 1.2), 0.0, 1.1], ["bench", Vector3(3.6, 0, -1.6), -0.7, 1.0]]:
			_inst(b, DECOR + String(pc[0]) + ".glb", pc[1], pc[2], pc[3], "default")

static func _hill(plot: Node3D, p: Vector3, phase: float) -> float:
	return float(plot.call("hill_height", p.x, p.z, phase)) if plot.has_method("hill_height") else 0.0

static func _inst(parent: Node3D, path: String, pos: Vector3, yaw: float, s: float, preset: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	Lookdev.apply(n, preset)
	return n

## Dense clump grass on the clearing (outside the build square and off the gate path), fading up the first slope.
static func _grass(holder: Node3D, rng: RandomNumberGenerator) -> void:
	var buf := PackedFloat32Array()
	var half := Layout.PLOT_SIZE * 0.5 + 0.8
	for i in 72000:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 47.0
		var x := cos(a) * r
		var z := sin(a) * r
		var r2 := rng.randf()
		if (absf(x) < half and absf(z) < half) or (absf(x) < 2.0 and z > 0.0):
			continue
		var s := lerpf(0.75, 1.3, r2) * lerpf(0.55, 1.0, smoothstep(half, half + 2.5, maxf(absf(x), absf(z))))
		var ya := rng.randf() * TAU
		var ca := cos(ya) * s
		var sa := sin(ya) * s
		buf.append_array([ca, 0.0, sa, x, 0.0, s * lerpf(0.8, 1.25, rng.randf()), 0.0, -0.03, -sa, 0.0, ca, z, 0.0, 0.25, r2, 0.0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = WorldMeshes.grass_clump()
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("fade_start", 38.0)
	mat.set_shader_parameter("fade_len", 14.0)
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)

## A hazy mountain ring behind the wooded hills; three of them at growing distance fade towards the sky colour.
static func _range(holder: Node3D, layer: int, phase: float) -> void:
	var r0: float = [135.0, 230.0, 380.0][layer]
	var depth: float = [70.0, 110.0, 170.0][layer]
	var peak: float = [48.0, 95.0, 180.0][layer]
	var haze: float = [0.35, 0.62, 0.84][layer]
	var n := FastNoiseLite.new()
	n.seed = Layout.SEED + 300 + layer
	n.frequency = 1.1
	n.fractal_octaves = 3
	var seg := 200
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var haze_c := Color(0.6, 0.66, 0.9)
	var rows := [[0.0, 0.0], [0.35, 0.55], [0.6, 1.0], [1.0, 0.35]]
	var verts := []
	var cols := []
	for i in seg + 1:
		var a := TAU * float(i % seg) / seg
		var pk := pow(clampf(n.get_noise_2d(cos(a) * 2.0 + phase, sin(a) * 2.0) * 0.5 + 0.5, 0.0, 1.0), 1.3)
		for row in rows:
			var rr: float = r0 + depth * float(row[0])
			var h: float = lerpf(6.0, lerpf(peak * 0.45, peak, pk), float(row[1])) + n.get_noise_2d(cos(a) * 9.0, sin(a) * 9.0 + float(row[0]) * 3.0) * 5.0 * float(row[1])
			verts.append(Vector3(cos(a) * rr, h, sin(a) * rr))
			var c := Color(0.3, 0.5, 0.32).lerp(Color(0.5, 0.47, 0.5), smoothstep(peak * 0.35, peak * 0.7, h))
			if layer > 0:
				c = c.lerp(Color(0.96, 0.97, 1.0), smoothstep(peak * 0.72, peak * 0.86, h))
			cols.append(c.lerp(haze_c, haze))
	var nr := rows.size()
	for i in seg:
		for r in nr - 1:
			var a0 := i * nr + r
			var a1 := (i + 1) * nr + r
			for k in [a0, a0 + 1, a1, a1, a0 + 1, a1 + 1]:
				var v: Vector3 = verts[k]
				st.set_color(cols[k])
				st.set_normal((Vector3.UP + Vector3(-v.x, 0, -v.z).normalized() * 0.45).normalized())
				st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var mi := MeshInstance3D.new()
	mi.name = "FarRange%d" % layer
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
