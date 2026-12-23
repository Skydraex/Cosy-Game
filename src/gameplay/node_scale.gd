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
const ROCK_JITTER := 0.08

## Longest dimension (wingspan or body length) in metres per bug species.
const BUG_SIZE := {
	"ladybug": 0.035, "butterfly": 0.09, "beetle": 0.05, "dragonfly": 0.1, "moth": 0.075, "firefly": 0.03,
	"jewel_beetle": 0.055, "starwing": 0.11,
}
const BUG_DEFAULT := 0.07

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
	return f

## Scales a bug model so its longest side is the species size. Returns that size.
static func fit_bug(model: Node3D, species: String, size_override := 0.0) -> float:
	var size := size_override if size_override > 0.0 else float(BUG_SIZE.get(species, BUG_DEFAULT))
	if model == null:
		return size
	var bb := GameplayAssets.local_aabb(model)
	var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	if longest > 0.001:
		model.scale *= size / longest
	return size

## A soft twinkle that keeps a real-size bug readable at third-person distance (2 particles, unshaded, additive).
static func add_glint(parent: Node3D, color: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Glint"
	p.amount = 2
	p.lifetime = 0.9
	p.preprocess = 0.9
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.4
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.02
	var q := QuadMesh.new()
	q.size = Vector2.ONE * maxf(0.05, size * 0.9)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	m.no_depth_test = false
	p.material_override = m
	var g := Gradient.new()
	g.set_color(0, Color(color, 0.0))
	g.add_point(0.5, Color(color.lightened(0.4), 0.7))
	g.set_color(g.get_point_count() - 1, Color(color, 0.0))
	p.color_ramp = g
	parent.add_child(p)
	return p
