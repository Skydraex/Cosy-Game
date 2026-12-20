class_name WeatherFallback
extends RefCounted
## Applies weather to World's sky / light / fog / foliage / ground until World handles it itself
## (World.weather_features() lists what it handles). Runs every frame AFTER SkyCycle has written its
## time-of-day values, and only nudges them (multiplies / lerps), so day-night stays World's.

const WET_DARKEN_PATH := "res://src/weather/shaders/wet_darken.gdshader"
const WET_SHEEN_PATH := "res://src/weather/shaders/wet_sheen.gdshader"

var world: Node
var sky: Node
var features := PackedStringArray()
var _base_fog := 0.0014
var _foliage: Array = []           # [ShaderMaterial, param, base]
var _terrain_meshes: Array = []    # MeshInstance3D
var _wet_mat: ShaderMaterial
var _wet_on := false

func setup(w: Node, s: Node, f: PackedStringArray) -> void:
	world = w
	sky = s
	features = f
	if sky and sky.get("env"):
		_base_fog = (sky.env as Environment).fog_density
	if world:
		if not features.has("wind"):
			_collect_foliage(world)
		if not features.has("wetness"):
			var t := world.get_node_or_null("Terrain")
			if t:
				for c in t.find_children("*", "MeshInstance3D", true, false):
					_terrain_meshes.append(c)
	if features.has("wetness"):
		return
	_wet_mat = ShaderMaterial.new()
	_wet_mat.shader = load(WET_DARKEN_PATH)
	_wet_mat.render_priority = 1
	var sheen := ShaderMaterial.new()
	sheen.shader = load(WET_SHEEN_PATH)
	sheen.render_priority = 2
	_wet_mat.next_pass = sheen

func _collect_foliage(root: Node) -> void:
	var seen := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = []
		var gi := n as GeometryInstance3D
		if gi.material_override:
			mats.append(gi.material_override)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(i)
				if m == null:
					m = mi.mesh.surface_get_material(i)
				if m:
					mats.append(m)
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var mm := (n as MultiMeshInstance3D).multimesh.mesh
			for i in mm.get_surface_count():
				var m2 := mm.surface_get_material(i)
				if m2:
					mats.append(m2)
		for m in mats:
			if not (m is ShaderMaterial) or seen.has(m) or (m as ShaderMaterial).shader == null:
				continue
			seen[m] = true
			for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
				var un: String = u.name
				if un == "wind_strength" or un == "sway_amount":
					var base = (m as ShaderMaterial).get_shader_parameter(un)
					if base == null:
						base = 0.22 if un == "wind_strength" else 0.035
					_foliage.append([m, un, float(base)])

func apply(p: Dictionary, wet: float, flash: float, _wind_dir: Vector2, _delta: float) -> void:
	var cloud := clampf((float(p.cloud) - 0.4) / 0.6, 0.0, 1.0)     # 0 fair .. 1 solid overcast
	var storm := float(p.storm)
	var rain := float(p.rain)
	var fog := float(p.fog)
	if sky and sky.get("sky_mat") and not features.has("sky"):
		_apply_sky(sky.sky_mat, float(p.cloud), cloud, storm, flash)
	if sky and sky.get("env"):
		var env: Environment = sky.env
		var sun: DirectionalLight3D = sky.sun
		if not features.has("light"):
			sun.light_energy *= 1.0 - 0.6 * cloud - 0.12 * storm
			sun.shadow_opacity *= 1.0 - 0.65 * cloud
			sun.light_color = _desat(sun.light_color, 0.55 * cloud)
			env.ambient_light_color = _desat(env.ambient_light_color, 0.35 * cloud).lerp(Color(0.62, 0.68, 0.8), 0.15 * cloud)
			env.ambient_light_energy *= 1.0 + 0.22 * cloud
			env.adjustment_saturation *= 1.0 - 0.12 * cloud - 0.05 * storm
		if not features.has("flash") and flash > 0.0:
			env.ambient_light_energy += flash * 0.9
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.85, 0.85, 1.0), flash * 0.6)
		if not features.has("fog"):
			env.fog_density = _base_fog * (1.0 + 11.0 * fog + 2.5 * rain + 1.5 * storm)
			env.fog_light_color = _desat(env.fog_light_color, 0.5 * maxf(cloud, fog)).lerp(Color(0.8, 0.82, 0.86) * env.fog_light_color.get_luminance() * 1.3, 0.3 * fog)
			env.fog_sky_affect = 0.35 * fog + 0.15 * rain
	if not features.has("wind"):
		var mult := 0.55 + 2.4 * float(p.wind)
		for e in _foliage:
			(e[0] as ShaderMaterial).set_shader_parameter(e[1], e[2] * mult)
	if not features.has("wetness"):
		_apply_wet(wet, rain)

func _apply_sky(mat: ShaderMaterial, cover: float, cloud: float, storm: float, flash: float) -> void:
	mat.set_shader_parameter("cloud_cover", cover)
	var dim := 1.0 - 0.18 * cloud - 0.22 * storm
	for k in ["top_color", "horizon_color"]:
		var v = mat.get_shader_parameter(k)
		if v is Vector3:
			var c := Color(v.x, v.y, v.z)
			var g := c.get_luminance()
			var grey := Color(g * 0.95, g * 0.98, g * 1.06)
			c = c.lerp(grey, 0.85 * cloud) * dim
			c = c.lerp(Color(0.85, 0.86, 1.0), flash * 0.45)
			mat.set_shader_parameter(k, Vector3(c.r, c.g, c.b))
	for k in ["cloud_color", "cloud_shade"]:
		var v2 = mat.get_shader_parameter(k)
		if v2 is Vector3:
			var c2 := Color(v2.x, v2.y, v2.z)
			var g2 := c2.get_luminance()
			var shade := 0.82 if k == "cloud_color" else 0.62
			c2 = c2.lerp(Color(g2, g2 * 1.01, g2 * 1.06) * shade, 0.8 * cloud) * (1.0 - 0.3 * storm)
			c2 = c2.lerp(Color(1.0, 1.0, 1.0), flash * 0.6)
			mat.set_shader_parameter(k, Vector3(c2.r, c2.g, c2.b))
	var ga = mat.get_shader_parameter("glow_amount")
	if ga != null:
		mat.set_shader_parameter("glow_amount", float(ga) * (1.0 - 0.9 * cloud))
	var st = mat.get_shader_parameter("stars")
	if st != null:
		mat.set_shader_parameter("stars", float(st) * (1.0 - 0.85 * cloud))

func _apply_wet(wet: float, rain: float) -> void:
	var on := wet > 0.015
	if on != _wet_on:
		_wet_on = on
		for m in _terrain_meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_overlay = _wet_mat if on else null
	if on:
		_wet_mat.set_shader_parameter("wetness", wet)
		_wet_mat.set_shader_parameter("puddles", smoothstep(0.35, 1.0, wet))
		var sheen := _wet_mat.next_pass as ShaderMaterial
		sheen.set_shader_parameter("wetness", wet)
		sheen.set_shader_parameter("puddles", smoothstep(0.35, 1.0, wet))
		sheen.set_shader_parameter("raining", rain)

static func _desat(c: Color, amt: float) -> Color:
	var g := c.get_luminance()
	return c.lerp(Color(g, g, g, c.a), clampf(amt, 0.0, 1.0))
