extends Node
## RenderUnderwater (Rendering & Lighting, SPEC v26): turns on the underwater pass (shaders/underwater.gdshader) while the
## active camera is below the lake / river surface. Uses World's water API (surface_height_at, depth_at) and the water
## material's own caustic pattern, so the caustics above and below the surface match.

const SHADER := preload("res://src/render/shaders/underwater.gdshader")

var water: Node = null
var quad: MeshInstance3D = null
var mat: ShaderMaterial = null
var forced := false               # tests: show the pass whatever the camera height

func setup(w: Node) -> void:
	water = w
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	quad = MeshInstance3D.new()
	quad.name = "UnderwaterPass"
	quad.mesh = q
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 16384.0
	quad.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	quad.visible = false
	add_child(quad)

func _process(_delta: float) -> void:
	if quad == null or not is_instance_valid(water): return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		quad.visible = false
		return
	var p := cam.global_position
	var wy: float = water.surface_height_at(p.x, p.z)
	var under: bool = forced or (float(water.depth_at(p.x, p.z)) > 0.0 and p.y < wy - 0.04)
	quad.visible = under
	if not under: return
	mat.set_shader_parameter("water_y", wy)
	var wm: ShaderMaterial = water.get("material")
	if wm:
		mat.set_shader_parameter("pattern_tex", wm.get_shader_parameter("pattern_tex"))
		var st = wm.get_shader_parameter("sky_tint")
		if st is Vector3: mat.set_shader_parameter("sky_col", Color(st.x, st.y, st.z))
		var night = wm.get_shader_parameter("night")
		mat.set_shader_parameter("daylight", 1.0 - 0.8 * float(night if night != null else 0.0))
