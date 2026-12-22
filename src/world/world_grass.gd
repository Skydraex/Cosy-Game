extends Node3D
## Near-camera grass mat (ENV_BRIEF section 5, owner P21). 16 m tiles around the camera are filled with small leaf-blade
## clumps at ~7 per m2 (about 10x the valley-wide tufts in WorldScenery, which stay as the far ring). Tiles are built a
## couple per frame as the camera moves and dropped when far; blades shrink to nothing at the ring edge (no popping).
## Placement is hashed per tile, so the mat is identical every time a tile comes back (and on every client).

const GRASS_SHADER := preload("res://src/world/shaders/grass.gdshader")
const TILE := 16.0
const PER_M2 := 12.0
const FADE_START := 22.0
const FADE_LEN := 7.0
const DROP := 52.0

var sc                              # WorldScenery
var gen: TerrainGen
var mat: ShaderMaterial
var mesh: Mesh
var _tiles := {}                    # Vector2i -> MultiMeshInstance3D (or null for an empty tile)

func setup(scenery) -> void:
	name = "GrassNear"
	sc = scenery
	gen = scenery.gen
	mesh = WorldMeshes.grass_clump()
	mat = ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("fade_start", FADE_START)
	mat.set_shader_parameter("fade_len", FADE_LEN)

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_update(cam.global_position, 2)

## Build every tile around `p` at once (screenshots, teleports).
func fill_now(p: Vector3) -> void:
	_update(p, 999)

func _update(p: Vector3, budget: int) -> void:
	var reach := FADE_START + FADE_LEN + TILE * 0.71
	var c := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	var want: Array = []
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var t := c + Vector2i(dx, dz)
			if _tiles.has(t):
				continue
			var d := Vector2((t.x + 0.5) * TILE - p.x, (t.y + 0.5) * TILE - p.z).length()
			if d < reach:
				want.append([d, t])
	if not want.is_empty():
		want.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(budget, want.size()):
			_tiles[want[i][1]] = _build(want[i][1])
	for t in _tiles.keys():
		if Vector2((t.x + 0.5) * TILE - p.x, (t.y + 0.5) * TILE - p.z).length() > DROP:
			if _tiles[t]:
				(_tiles[t] as Node).queue_free()
			_tiles.erase(t)

func _build(t: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(t) ^ Layout.SEED
	var x0 := t.x * TILE
	var z0 := t.y * TILE
	if absf(x0 + TILE * 0.5) > 200.0 or absf(z0 + TILE * 0.5) > 200.0:
		return null
	var buf := PackedFloat32Array()
	var n := int(TILE * TILE * PER_M2)
	for i in n:
		var x := x0 + rng.randf() * TILE
		var z := z0 + rng.randf() * TILE
		var r1 := rng.randf()
		var r2 := rng.randf()
		var r3 := rng.randf()
		if absf(x) > 192.0 or absf(z) > 192.0 or not sc._foliage_ground_ok(x, z):
			continue
		var m := gen.mask_at(x, z)
		# thinner on the forest floor and quarry dust, patchy everywhere (soft clearings, never rows)
		var patch := gen._n_detail.get_noise_2d(x * 0.9, z * 0.9)
		if r1 > 0.9 + patch * 0.35 - m.g * 0.3 - m.a * 0.95:
			continue
		var y := gen.height_at(x, z)
		if y < Layout.WATER_Y + 0.3 or gen.normal_at(x, z).y < 0.8:
			continue
		# blades get shorter towards paths and the shore, taller in the meadow
		var s := lerpf(0.5, 0.85, r2) * (1.0 + m.b * 0.25)      # small blades, many of them
		s *= lerpf(0.4, 1.0, smoothstep(2.3, 3.6, gen.path_dist_at(x, z)))
		s *= lerpf(0.5, 1.0, smoothstep(0.6, 2.5, gen.water_sd_at(x, z)))
		var a := r3 * TAU
		var ca := cos(a) * s
		var sa := sin(a) * s
		var sy := s * lerpf(0.8, 1.25, r1)
		# 3x4 row-major transform, then custom data (forest, meadow, tint, 0)
		buf.append_array([ca, 0.0, sa, x, 0.0, sy, 0.0, y - 0.03, -sa, 0.0, ca, z, m.g, m.b, r2, 0.0])
	if buf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi
