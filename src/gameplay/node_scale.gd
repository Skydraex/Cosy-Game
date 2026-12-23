extends RefCounted
## P64 scale pass (owner, 23 Dec): gatherables are sized against the player (about 1.7–1.86 m), not by raw model size.
##  - Rock and ore nodes: knee to hip height at most (0.55–0.9 m to the top of the model).
##  - Bugs: real-insect scale. Readability comes from a soft glint (and the glow on night bugs), not from size.
## Used by node_rock.gd (fit_rock) and bug_critter.gd (fit_bug); Content's rare nodes use the same helpers.
## No class_name: preload("res://src/gameplay/node_scale.gd").

## Top-of-model height in metres per rock species (before a ±8% per-node variation).
const ROCK_HEIGHT := {
	"stone": 0.75, "copper": 0.6, "iron": 0.65, "gold": 0.7, "crystal": 0.85, "starstone": 0.9,
}
const ROCK_JITTER := 0.15     # AD r83: mixed sizes
const ROCK_SINK := 0.1        # half-buried look: the model sits this fraction of its height into the ground

## Longest dimension (wingspan or body length) in metres per bug species.
const BUG_SIZE := {
	"ladybug": 0.035, "butterfly": 0.09, "beetle": 0.05, "dragonfly": 0.1, "moth": 0.075, "firefly": 0.03,
	"jewel_beetle": 0.055, "starwing": 0.11,
}
const BUG_DEFAULT := 0.07
## AD round 83: real size read as specks at gameplay distance, so bugs are storybook-scaled 1.5x.
const BUG_STORYBOOK := 1.5

static func rock_models(_species: String, def: Dictionary) -> Array:
	return [def.get("model", ""), def.get("fallback", "")].filter(func(p): return String(p) != "")

# ------------------------------------------------------------------ AD r83: ore + crystal dressing
## The rock models carry the ore as flat hexagon patches (an "ore_*" surface stuck on the rock: the rejected "tortoise
## shell"). That surface is removed and replaced by 2-3 clusters of 3-5 rounded, glinting nuggets seated into the rock
## where the patches were (Art's approved look, r21/r40). Crystal / star shards get a root-to-tip gradient with a glow
## at the base so they grow out of the rock instead of sitting on it like ice.
const NUGGET_SHADE := {"copper": Color("d9813f"), "iron": Color("9aa6b8"), "gold": Color("f2c24a"), "starstone": Color("a993ff")}
static var _nugget_mesh: SphereMesh
static var _dressed: Dictionary = {}       # source mesh id -> {"mesh": Mesh, "centres": Array[Vector3]}

static func dress_ore(model: Node3D, species: String, vein: Color) -> void:
	if model == null:
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		_dress_mesh(mi as MeshInstance3D, species, vein)

static func _dress_mesh(mi: MeshInstance3D, species: String, vein: Color) -> void:
	var mesh := mi.mesh
	if mesh == null or not (mesh is ArrayMesh):
		return
	var key := mesh.get_instance_id()
	if not _dressed.has(key):
		var keep: Array = []
		var ore_pts := PackedVector3Array()
		var glow: Array = []
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var nm := String(mat.resource_name if mat else "").to_lower()
			if nm.begins_with("ore_"):
				ore_pts.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
			else:
				keep.append(i)
				if nm.contains("glow"):
					glow.append(keep.size() - 1)
		var out: Mesh = mesh
		if keep.size() != mesh.get_surface_count():
			var am := ArrayMesh.new()
			for i in keep:
				am.add_surface_from_arrays(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i))
				am.surface_set_material(am.get_surface_count() - 1, mesh.surface_get_material(i))
			out = am
		_dressed[key] = {"mesh": out, "centres": _cluster_centres(ore_pts, 3), "glow": glow,
			"y": [mesh.get_aabb().position.y, mesh.get_aabb().end.y]}
	var d: Dictionary = _dressed[key]
	mi.mesh = d.mesh
	var shade: Color = NUGGET_SHADE.get(species, vein)
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var centre: Vector3 = mi.mesh.get_aabb().get_center()
	for c in d.centres:
		var inward: Vector3 = (centre - c).normalized()
		for k in rng.randi_range(3, 5):
			var n := MeshInstance3D.new()
			n.mesh = _nugget()
			var r := rng.randf_range(0.11, 0.17)
			n.scale = Vector3(r, r * rng.randf_range(0.75, 0.95), r)
			n.position = c + Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.08, 0.1), rng.randf_range(-0.16, 0.16)) + inward * r * 0.45
			n.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
			n.material_override = _nugget_mat(shade.lerp(Color.WHITE, rng.randf_range(0.0, 0.12)))
			mi.add_child(n)
	if not (d.glow as Array).is_empty():
		var gm := gradient_material(vein, float(d.y[0]), float(d.y[1]))
		for s in d.glow:
			mi.set_surface_override_material(int(s), gm)

## Up to `n` well-separated points among the ore-patch vertices (cluster centres).
static func _cluster_centres(pts: PackedVector3Array, n: int) -> Array:
	var out: Array = []
	if pts.is_empty():
		return out
	out.append(pts[0])
	while out.size() < n:
		var best := -1.0
		var bp := Vector3.ZERO
		for i in range(0, pts.size(), 3):
			var dmin := INF
			for o in out:
				dmin = minf(dmin, pts[i].distance_to(o))
			if dmin > best:
				best = dmin
				bp = pts[i]
		if best < 0.35:
			break
		out.append(bp)
	return out

static func _nugget() -> SphereMesh:
	if _nugget_mesh == null:
		_nugget_mesh = SphereMesh.new()
		_nugget_mesh.radius = 1.0
		_nugget_mesh.height = 2.0
		_nugget_mesh.radial_segments = 12
		_nugget_mesh.rings = 6
	return _nugget_mesh

static var _nugget_mats: Dictionary = {}
static func _nugget_mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _nugget_mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.65
		m.roughness = 0.32
		m.emission_enabled = true
		m.emission = c * 0.12
		m.rim_enabled = true
		m.rim = 0.35
		_nugget_mats[k] = m
	return _nugget_mats[k]

const GRADIENT_SHADER := """
shader_type spatial;
uniform vec4 root_col : source_color = vec4(0.35, 0.25, 0.8, 1.0);
uniform vec4 tip_col : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform float y0 = 0.0;
uniform float y1 = 1.0;
uniform float glow = 1.2;
varying float t;
void vertex() { t = clamp((VERTEX.y - y0) / max(0.001, y1 - y0), 0.0, 1.0); }
void fragment() {
	float k = smoothstep(0.0, 1.0, t);
	ALBEDO = mix(root_col.rgb, tip_col.rgb, k);
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
	EMISSION = root_col.rgb * glow * (1.0 - k) + tip_col.rgb * 0.15;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION += tip_col.rgb * f * 0.35;
}
"""
static var _grad_shader: Shader

## Root-to-tip gradient for crystal shards (deep saturated vein colour at the root, glowing; pale at the tips).
static func gradient_material(vein: Color, y0: float, y1: float) -> ShaderMaterial:
	if _grad_shader == null:
		_grad_shader = Shader.new()
		_grad_shader.code = GRADIENT_SHADER
	var m := ShaderMaterial.new()
	m.shader = _grad_shader
	var root := Color.from_hsv(vein.h, clampf(vein.s + 0.45, 0.0, 1.0), clampf(vein.v * 0.75, 0.0, 1.0))
	m.set_shader_parameter("root_col", root)
	m.set_shader_parameter("tip_col", vein.lerp(Color.WHITE, 0.55))
	m.set_shader_parameter("y0", y0 + (y1 - y0) * 0.35)
	m.set_shader_parameter("y1", y1)
	return m

## Scales `model` (a child of `holder`) so the holder's visual top sits at the species height. Returns the factor
## applied (1.0 when there's nothing to measure), so callers can scale rubble / depleted models the same way.
static func fit_rock(model: Node3D, holder: Node3D, species: String, def: Dictionary, jitter01: float) -> float:
	if model == null:
		return 1.0
	var target := float(def.get("height", ROCK_HEIGHT.get(species, 0.75)))
	target *= 1.0 + (jitter01 * 2.0 - 1.0) * ROCK_JITTER
	var bb := GameplayAssets.local_aabb(holder)
	if bb.end.y < 0.02:
		return 1.0
	var f := target / bb.end.y
	model.scale *= f
	model.position.y -= target * ROCK_SINK
	return f

## Scales a bug model so its longest side is the species size. Returns that size.
static func fit_bug(model: Node3D, species: String, size_override := 0.0) -> float:
	var size := size_override if size_override > 0.0 else float(BUG_SIZE.get(species, BUG_DEFAULT)) * BUG_STORYBOOK
	if model == null:
		return size
	var bb := GameplayAssets.local_aabb(model)
	var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	if longest > 0.001:
		model.scale *= size / longest
	return size

## A soft trail in the bug's own colour (AD r83: no white ring): a few small additive motes left behind in world space
## as it flies, so a real-size bug still reads at third-person distance. Crawlers get a faint shimmer.
static func add_glint(parent: Node3D, color: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Trail"
	p.amount = 6
	p.lifetime = 0.7
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.2
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.03
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * maxf(0.02, size * 0.3)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	p.material_override = m
	var g := Gradient.new()
	g.set_color(0, Color(color, 0.28))
	g.set_color(g.get_point_count() - 1, Color(color, 0.0))
	p.color_ramp = g
	parent.add_child(p)
	return p

## AD r83: crystals blend into the rock with a gradient glow at the base (not "ice on a stone").
static func add_base_glow(parent: Node3D, color: Color, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "BaseGlow"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius * 2.6
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = GameplayFx.soft_texture()
	m.albedo_color = Color(color, 0.55)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = Vector3(0, 0.03, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
