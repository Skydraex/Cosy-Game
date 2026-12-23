class_name TerrainChunks
extends Node3D
## Builds the render meshes (7x7 chunks of 64 m) and per-chunk HeightMapShape3D collision
## from a generated TerrainGen. Triangulation matches TerrainGen.height_at().

const TERRAIN_SHADER := preload("res://src/world/shaders/terrain.gdshader")

var material: ShaderMaterial

func build(gen: TerrainGen) -> void:
	name = "Terrain"
	material = ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("water_y", Layout.WATER_Y)
	material.set_shader_parameter("plaza_radius", WorldVillage.PLAZA_R)
	var T := "res://assets/textures/"
	var maps := {"grass_tex": "grass/grass_albedo", "grass_nrm": "grass/grass_normal", "forest_tex": "forest_floor/forest_floor_albedo",
		"path_tex": "dirt_path/dirt_path_albedo", "path_nrm": "dirt_path/dirt_path_normal", "sand_tex": "sand/sand_albedo",
		"rock_tex": "rock_cliff/rock_cliff_albedo", "cobble_tex": "cobble/cobble_albedo", "cobble_nrm": "cobble/cobble_normal",
		"flag_tex": "flagstone/flagstone_albedo"}
	var ok := true
	for k in maps:
		var path: String = T + maps[k] + ".png"
		if ResourceLoader.exists(path):
			material.set_shader_parameter(k, load(path))
		else:
			ok = false
	material.set_shader_parameter("use_textures", ok)
	var normals := _compute_normals(gen)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for cz in TerrainGen.CHUNKS:
		for cx in TerrainGen.CHUNKS:
			_build_chunk(gen, normals, cx, cz, body)

func _compute_normals(gen: TerrainGen) -> PackedVector3Array:
	var n := TerrainGen.N
	var out := PackedVector3Array()
	out.resize(n * n)
	var h := gen.heights
	for iz in n:
		for ix in n:
			var l := h[iz * n + maxi(ix - 1, 0)]
			var r := h[iz * n + mini(ix + 1, n - 1)]
			var u := h[maxi(iz - 1, 0) * n + ix]
			var d := h[mini(iz + 1, n - 1) * n + ix]
			out[iz * n + ix] = Vector3(l - r, 2.0 * TerrainGen.CELL, u - d).normalized()
	return out

func _build_chunk(gen: TerrainGen, normals: PackedVector3Array, cx: int, cz: int, body: StaticBody3D) -> void:
	var n := TerrainGen.N
	var s := TerrainGen.CHUNK + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(s * s)
	norms.resize(s * s)
	cols.resize(s * s)
	var hm := PackedFloat32Array()
	hm.resize(s * s)
	var ox := cx * TerrainGen.CHUNK
	var oz := cz * TerrainGen.CHUNK
	var origin := Vector3(-TerrainGen.EXTENT + ox * TerrainGen.CELL, 0, -TerrainGen.EXTENT + oz * TerrainGen.CELL)
	var hmin := 1.0e9
	var hmax := -1.0e9
	for lz in s:
		for lx in s:
			var gi := (oz + lz) * n + (ox + lx)
			var li := lz * s + lx
			var hh := gen.heights[gi]
			verts[li] = Vector3(lx * TerrainGen.CELL, hh, lz * TerrainGen.CELL)
			norms[li] = normals[gi]
			cols[li] = gen.masks[gi]
			hm[li] = hh
			hmin = minf(hmin, hh)
			hmax = maxf(hmax, hh)
	var idx := PackedInt32Array()
	idx.resize(TerrainGen.CHUNK * TerrainGen.CHUNK * 6)
	var k := 0
	for lz in TerrainGen.CHUNK:
		for lx in TerrainGen.CHUNK:
			var i00 := lz * s + lx
			var i10 := i00 + 1
			var i01 := i00 + s
			var i11 := i01 + 1
			idx[k] = i00; idx[k + 1] = i10; idx[k + 2] = i11
			idx[k + 3] = i00; idx[k + 4] = i11; idx[k + 5] = i01
			k += 6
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
	mi.name = "Chunk_%d_%d" % [cx, cz]
	mi.mesh = mesh
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	# collision: HeightMapShape3D is centred on its origin, 1 unit per sample
	var shape := HeightMapShape3D.new()
	shape.map_width = s
	shape.map_depth = s
	shape.map_data = hm
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = origin + Vector3(TerrainGen.CHUNK * TerrainGen.CELL * 0.5, 0, TerrainGen.CHUNK * TerrainGen.CELL * 0.5)
	body.add_child(cs)
