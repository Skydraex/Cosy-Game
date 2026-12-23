class_name ContentRareLook
extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
const _CL = preload("res://src/content/content_loot.gd")
## The "rare" dressing shared by every rare node until Art delivers bespoke models (SPEC v19):
## a soft rim glow in the family colour (next_pass on per-node material copies, so normal nodes are untouched),
## a slow sparkle of motes and a small warm light. Cheap: one light, ~10 CPU particles, one extra pass.

const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float strength = 0.55;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float pulse = 0.82 + 0.18 * sin(TIME * 1.7);
	ALBEDO = col.rgb * f * strength * pulse;
}
"""

static var _shader: Shader

static func rim_material(c: Color, strength := 0.55) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = RIM_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("strength", strength)
	return m

## Adds the rim pass to every mesh under `root` (per-node material copies).
static func add_rim(root: Node, c: Color, strength := 0.55) -> void:
	var rim := rim_material(c, strength)
	for m_ in _meshes(root):
		var mi: MeshInstance3D = m_
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				continue
			var m2: Material = mat.duplicate()
			m2.next_pass = rim
			mi.set_surface_override_material(s, m2)

static func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

## Motes + light. Returns the holder so callers can hide it when the node is gone.
static func add_aura(parent: Node3D, c: Color, height: float, radius: float, light_energy := 0.7) -> Node3D:
	var holder := Node3D.new()
	holder.name = "RareAura"
	parent.add_child(holder)
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 2.6
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, height * 0.45, radius)
	p.position = Vector3(0, height * 0.5, 0)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, 0.12, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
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
	g.set_color(0, Color(c, 0.0))
	g.add_point(0.35, Color(c, 0.8))
	g.set_color(g.get_point_count() - 1, Color(c, 0.0))
	p.color_ramp = g
	holder.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = light_energy
	l.omni_range = maxf(3.5, radius * 3.0)
	l.position = Vector3(0, height * 0.6, 0)
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 12.0
	holder.add_child(l)
	return holder

## Builds the ResourceNode def of a tree / rock family from its Gameplay base species.
static func node_def(family: String) -> Dictionary:
	var f: Dictionary = _CD.FAMILIES[family]
	var d: Dictionary = GameplayNodeDefs.DEFS.get(String(f.get("base", "")), {}).duplicate(true)
	for k in ["name", "skill", "tool", "tier", "level", "hp", "xp", "drops", "vein", "height"]:
		if f.has(k):
			d[k] = f[k]
	d["respawn"] = 1 << 30           # never regrows in place: ContentManager moves it (SPEC v19)
	d["rare_family"] = family
	return d

## Rare-node loot: the base roll + 1..2 of the family's rare material.
static func roll_with_material(src, family: String) -> Dictionary:
	var f: Dictionary = _CD.FAMILIES[family]
	var res := _CL.base_roll(src)
	res.items.append([String(f.material), randi_range(int(f.mat_min), int(f.mat_max))])
	if String(res.skill) == "":
		res.skill = String(f.skill)
	res.xp = int(f.get("xp", res.xp))
	return res
