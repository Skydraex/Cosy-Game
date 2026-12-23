extends Node3D
## SPEC v23 aimed cast: the landing indicator (a soft arc from the rod tip + a ring on the water) and the aim maths.
##
## Hold left mouse with a rod selected: the ring starts close and eases further out the longer you hold, up to the
## rod tier's max range, steered by the camera's facing (the character turns with it). Release to cast: the bobber
## lands exactly at the ring, give or take a small tier-based scatter (the ring's size shows that scatter). There is
## no snapping to pools: if the ring is outside a pool, you fish ordinary water. On land the ring turns to
## "can't cast here" styling (muted red, dashed, a small label). Right click cancels.
##
## Pure helpers (static, headless-testable): range_for, distance_for, aim_point, scatter_radius, scatter, can_land.
## Visual: one node per aiming player (local or a co-op friend's, via FishingManager cosmetics).

const TUNING := {
	"min_range": 2.5,           # m from the player at the first frame of the hold
	"base_max": 8.0,            # tier 1 max range (m)
	"max_per_tier": 1.5,        # + per rod tier above 1 (tier 5 = 14 m)
	"fill_time": 1.35,          # s of holding to reach max range
	"min_depth": 0.3,           # water this deep or more takes a bobber
	"scatter": {1: 0.45, 2: 0.36, 3: 0.27, 4: 0.19, 5: 0.12},   # max landing error (m) by rod tier
	"ring_base": 0.45,          # ring radius = ring_base + scatter (readable at gameplay distance)
	"arc_segments": 28,
	"ok_color": Color(1.0, 0.97, 0.86, 0.9),
	"bad_color": Color(0.86, 0.42, 0.38, 0.75),
}

static func range_for(rod_tier: int) -> Vector2:
	return Vector2(float(TUNING.min_range), float(TUNING.base_max) + float(TUNING.max_per_tier) * (clampi(rod_tier, 1, 5) - 1))

## Distance out after holding for `hold_s` seconds (eases out, then stays at max).
static func distance_for(hold_s: float, rod_tier: int) -> float:
	var r := range_for(rod_tier)
	var t := clampf(hold_s / float(TUNING.fill_time), 0.0, 1.0)
	t = 1.0 - pow(1.0 - t, 2.2)
	return lerpf(r.x, r.y, t)

## Aimed landing point on the water surface.
static func aim_point(origin: Vector3, dir: Vector3, dist: float) -> Vector3:
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001: d = Vector3.FORWARD
	var p := origin + d.normalized() * dist
	p.y = Layout.WATER_Y
	return p

static func scatter_radius(rod_tier: int) -> float:
	return float((TUNING.scatter as Dictionary).get(clampi(rod_tier, 1, 5), 0.3))

## Where the bobber really lands: uniform in a disc of the tier's scatter radius around the aimed point.
static func scatter(aimed: Vector3, rod_tier: int, rng: RandomNumberGenerator) -> Vector3:
	var r := scatter_radius(rod_tier) * sqrt(rng.randf())
	var a := rng.randf() * TAU
	return Vector3(aimed.x + cos(a) * r, aimed.y, aimed.z + sin(a) * r)

## Can a bobber land at p? world: anything with is_water(x,z) + height_at(x,z) (and optionally depth_at(x,z)).
static func can_land(world: Node, p: Vector3) -> bool:
	if world == null: return false
	if world.has_method("depth_at"):
		return float(world.depth_at(p.x, p.z)) >= float(TUNING.min_depth)
	if world.has_method("is_water") and not bool(world.is_water(p.x, p.z)): return false
	if world.has_method("height_at"):
		return float(world.height_at(p.x, p.z)) < Layout.WATER_Y - float(TUNING.min_depth)
	return false

# ================================================================================== visual
var player: Node3D
var rod_tier := 1
var point := Vector3.ZERO       # aimed point (water surface)
var valid := false
var pool_tint := Color(0, 0, 0, 0)   # a = 0 when the ring is not inside a pool
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// AD round 79: a soft glowing landing ring (dashed when you can't cast there). Ring sits at r = 0.8 of the quad.
uniform vec4 col : source_color = vec4(1.0);
uniform float dashed = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float line = exp(-pow((r - 0.8) / 0.055, 2.0));
	float glow = exp(-pow((r - 0.8) / 0.2, 2.0)) * 0.45;
	float fill = (1.0 - smoothstep(0.0, 0.8, r)) * 0.1;
	float dash = mix(1.0, smoothstep(0.3, 0.42, abs(fract(a / 6.2831853 * 20.0 - TIME * 0.25) - 0.5) * 2.0), dashed);
	ALBEDO = col.rgb;
	ALPHA = clamp(col.a * (line * dash + glow * (1.0 - 0.5 * dashed) + fill), 0.0, 1.0);
}
"""
var _arc: MeshInstance3D
var _arc_mesh: ImmediateMesh
var _arc_mat: StandardMaterial3D
var _label: Label3D
var _t := 0.0
var _shown_r := 0.5

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.5, 2.5)        # ring at 0.8 * 1.25 = 1.0 m, scaled to the shown radius
	_ring.mesh = pm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = RING_SHADER
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = sh
	_ring_mat.render_priority = 2
	_ring.material_override = _ring_mat
	_ring.top_level = true
	add_child(_ring)
	_arc_mesh = ImmediateMesh.new()
	_arc = MeshInstance3D.new()
	_arc.mesh = _arc_mesh
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_mat = _unlit(Color(1, 1, 1, 0.5))
	_arc_mat.vertex_color_use_as_albedo = true
	_arc.material_override = _arc_mat
	add_child(_arc)
	_label = Label3D.new()
	_label.text = "Can't cast here"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 40
	_label.pixel_size = 0.004
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.9, 0.86)
	_label.outline_modulate = Color(0.25, 0.12, 0.1, 0.8)
	_label.top_level = true
	_label.visible = false
	add_child(_label)

static func _unlit(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	m.no_depth_test = false
	m.render_priority = 2
	return m

## Called every frame by whoever drives the aim (FishingManager for the local player, cosmetics for friends).
func set_aim(p: Vector3, is_valid: bool, tier: int, tint := Color(0, 0, 0, 0)) -> void:
	point = p
	valid = is_valid
	rod_tier = tier
	pool_tint = tint

func _process(delta: float) -> void:
	_t += delta
	var target_r := float(TUNING.ring_base) + scatter_radius(rod_tier)
	_shown_r = lerpf(_shown_r, target_r, 1.0 - exp(-10.0 * delta))
	var y := point.y + 0.04
	var ground_y := y
	if not valid:
		var w = GameplayAssets.world()
		if w and w.has_method("height_at"):
			ground_y = maxf(y, float(w.height_at(point.x, point.z)) + 0.05)
	var pulse := 1.0 + 0.04 * sin(_t * 5.0)
	_ring.global_transform = Transform3D(Basis().scaled(Vector3(_shown_r * pulse, 1.0, _shown_r * pulse)), Vector3(point.x, ground_y, point.z))
	var c: Color = TUNING.ok_color
	if not valid:
		c = TUNING.bad_color
	elif pool_tint.a > 0.0:
		c = Color(pool_tint.lightened(0.15), c.a)      # inside a pool: the pool's own (rarity) colour
	_ring_mat.set_shader_parameter("col", c)
	_ring_mat.set_shader_parameter("dashed", 0.0 if valid else 1.0)
	_label.visible = not valid
	_label.global_position = Vector3(point.x, ground_y + 0.6, point.z)
	_draw_arc(c, ground_y)

func _draw_arc(c: Color, end_y: float) -> void:
	_arc_mesh.clear_surfaces()
	if player == null or not is_instance_valid(player): return
	var from := FishingModels.rod_tip(player)
	var to := Vector3(point.x, end_y, point.z)
	var peak := maxf(from.y, to.y) + clampf(from.distance_to(to) * 0.3, 0.8, 3.0)
	var n := int(TUNING.arc_segments)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var t := float(i) / n
		var p := from.lerp(to, t)
		p.y = lerpf(from.y, to.y, t) + 4.0 * (peak - maxf(from.y, to.y)) * t * (1.0 - t)
		var side := Vector3.RIGHT
		if cam:
			var view := (p - cam.global_position).normalized()
			var tg := (to - from).normalized()
			side = view.cross(tg).normalized()
		var w := 0.018 * (1.0 - t * 0.5)
		# soft dotted arc: alpha dips every few segments
		var a := c.a * (0.25 + 0.5 * (0.5 + 0.5 * sin(t * 40.0 - _t * 8.0))) * (1.0 - t * 0.3)
		_arc_mesh.surface_set_color(Color(c, a))
		_arc_mesh.surface_add_vertex(p - side * w)
		_arc_mesh.surface_set_color(Color(c, a))
		_arc_mesh.surface_add_vertex(p + side * w)
	_arc_mesh.surface_end()
