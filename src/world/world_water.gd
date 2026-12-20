class_name WorldWater
extends Node3D
## Lake + river surface at Layout.WATER_Y. A 2 m grid covering only cells near water, with depth
## and flow baked into vertex colours for the water shader.

const WATER_SHADER := preload("res://src/world/shaders/water.gdshader")
const STEP := 2.0

var material: ShaderMaterial

func build(gen: TerrainGen) -> void:
	name = "Water"
	material = ShaderMaterial.new()
	material.shader = WATER_SHADER
	# per-pixel depth: the terrain heightfield as a float texture (the old per-vertex depth showed the 2 m grid as squares)
	var img := Image.create_from_data(TerrainGen.N, TerrainGen.N, false, Image.FORMAT_RF, gen.heights.to_byte_array())
	material.set_shader_parameter("height_tex", ImageTexture.create_from_image(img))
	material.set_shader_parameter("height_extent", TerrainGen.EXTENT)
	material.set_shader_parameter("height_n", float(TerrainGen.N))
	material.set_shader_parameter("water_y", Layout.WATER_Y)
	# bounds: lake + river corridor, then each pond
	_build_area(gen, Vector2(-180, 60), Vector2(176, 200))
	for pd in WorldFeatures.PONDS:
		var c: Vector2 = pd[0]
		var r: float = pd[1] * 1.4 + 4.0
		_build_area(gen, (c - Vector2(r, r)).snapped(Vector2(STEP, STEP)), (c + Vector2(r, r)).snapped(Vector2(STEP, STEP)))

func _build_area(gen: TerrainGen, lo: Vector2, hi: Vector2) -> void:
	var nx := int((hi.x - lo.x) / STEP)
	var nz := int((hi.y - lo.y) / STEP)
	var cs := 32
	for cz in range(0, nz, cs):
		for cx in range(0, nx, cs):
			_build_chunk(gen, lo, cx, cz, mini(cs, nx - cx), mini(cs, nz - cz))

func _build_chunk(gen: TerrainGen, lo: Vector2, cx: int, cz: int, w: int, d: int) -> void:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var vmap := {}
	var y := Layout.WATER_Y
	for z in d:
		for x in w:
			var x0 := lo.x + (cx + x) * STEP
			var z0 := lo.y + (cz + z) * STEP
			# include the cell if any corner (or centre) is under water
			var under := false
			for o in [Vector2(0, 0), Vector2(STEP, 0), Vector2(0, STEP), Vector2(STEP, STEP), Vector2(STEP * 0.5, STEP * 0.5)]:
				if gen.height_at(x0 + o.x, z0 + o.y) < y + 0.05:
					under = true
					break
			if not under:
				continue
			var ids := []
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key := Vector2i(cx + x + o.x, cz + z + o.y)
				if not vmap.has(key):
					var px := lo.x + key.x * STEP
					var pz := lo.y + key.y * STEP
					var depth := y - gen.height_at(px, pz)
					var fl := gen.flow_at(px, pz)
					vmap[key] = verts.size()
					verts.append(Vector3(px, y, pz))
					norms.append(Vector3.UP)
					cols.append(Color(clampf(depth / 4.0, 0.0, 1.0), fl.x * 0.5 + 0.5, fl.y * 0.5 + 0.5, 1.0))
				ids.append(vmap[key])
			idx.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
	if idx.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func set_look(sky_tint: Color, night: float) -> void:
	material.set_shader_parameter("sky_tint", Vector3(sky_tint.r, sky_tint.g, sky_tint.b))
	material.set_shader_parameter("night", night)
