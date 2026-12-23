extends ResourceNode
## Boulders, ore veins and crystal clusters (DESIGN v14 mining feel).
## Per hit: sparks and stone chips from the strike point, a 1 cm jolt, and cracks that spread from that point in
## stages and stay (ore colour glows inside them). At 2/3 and 1/3 health a chunk splits off and tumbles away.
## Final hit: the rock bursts into chunks that land and fade; a rubble pile with glinting ore stays for the shared
## harvest window (DESIGN v5), then plain rubble until it regrows. The rock never shrinks or squashes.

const ROCK_COL := Color("8f8a84")
const STONE_FALLBACKS := ["rock_single_C.gltf", "rock_single_D.gltf", "rock_single_E.gltf", "rock_single_B.gltf"]
const CRACK_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Cracks as dark, soft grooves spreading from the first strike point (no bright or inked lines).
// World-space cellular pattern, so it needs no UVs. A groove is widest and darkest near the strike and thins
// to nothing at the frontier; a faint lighter lip on one side makes it read as recessed.
uniform vec3 origin_w = vec3(0.0);
uniform float reach = 0.0;          // metres the cracks have spread from origin_w
uniform float cell = 0.5;           // crack cell size (m): large cells = a few long cracks, not a web
uniform vec4 groove : source_color = vec4(0.16, 0.12, 0.10, 1.0);
varying vec3 wpos;
vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}
float edge_at(vec3 q) {
	vec3 ip = floor(q);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z));
		float d = length(g + hash3(ip + g) - (q - ip));
		if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
	}
	return f2 - f1;
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = wpos / cell;
	// wobble the lookup so the cracks wander instead of running in straight cell edges
	p += (hash3(floor(p * 3.0)) - 0.5) * 0.10;
	float edge = edge_at(p);
	float dist = length(wpos - origin_w);
	float inside = smoothstep(reach, reach * 0.45, dist) * step(0.001, reach);
	// only some cell borders crack (drops about half of them): long branching cracks, not a shell pattern
	float keep = step(0.42, hash3(floor(p) + floor(p + 0.5)).y);
	float width = mix(0.012, 0.075, inside);
	float line = (1.0 - smoothstep(width * 0.25, width, edge)) * inside * keep;
	float lip = (1.0 - smoothstep(width, width * 2.2, edge)) * inside * keep * (1.0 - line);
	ALBEDO = mix(groove.rgb, vec3(1.0, 0.96, 0.88), lip * 0.5);
	ROUGHNESS = 1.0;
	ALPHA = clamp(line * 0.72 + lip * 0.10, 0.0, 1.0);
}
"""

const NodeScale := preload("res://src/gameplay/node_scale.gd")
var _fit := 1.0                 # P64 scale factor applied to the model (rubble follows it)
static var _crack_shader: Shader
static var _chunk_meshes: Array = []

var _rubble: Node3D
var _glint: Node3D              # ore nuggets + twinkle on the rubble during the harvest window
var _size := 1.0
var _top := 1.0
var _frac := 1.0
var _base_scale := Vector3.ONE
var _crack_mat: ShaderMaterial
var _crack_tw: Tween
var _crack_reach := 0.0

func _build_visual() -> void:
	var rng := node_rng()
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var vein: Color = def.get("vein", ROCK_COL)
	var species: String = def.get("species", "stone")
	var m := GameplayAssets.instance(NodeScale.rock_models(species, def))
	NodeScale.dress_ore(m, species, vein)      # AD r83: rounded nugget clusters + crystal gradients, no hexagon patches
	var s := rng.randf_range(0.9, 1.15)
	if species == "starstone" and not GameplayAssets.exists(def.get("model", "")):
		# no dedicated model yet: tint the crystal fallback starsteel-violet
		if m: _tint(m, vein)
		s *= 1.2
	if m == null:
		if species == "stone":
			m = GameplayAssets.instance(GameplayAssets.KK_NATURE + STONE_FALLBACKS[rng.randi() % STONE_FALLBACKS.size()])
			if m: s *= 6.5
		elif species in ["crystal", "starstone"]:
			m = GameplayAssets.build_crystal_cluster(vein)
		else:
			m = GameplayAssets.build_ore(vein, 1.0)
	if m:
		m.scale = Vector3.ONE * s
		m.rotation.y = rng.randf() * TAU
		visual.add_child(m)
		GameplayAssets.lookdev(m)
		_fit = NodeScale.fit_rock(m, visual, species, def, rng.randf())   # P64: knee-to-hip height, not raw model size
		var bb := GameplayAssets.local_aabb(visual)
		_size = maxf(0.4, maxf(bb.size.x, bb.size.z) * 0.5)
		_top = maxf(0.4, bb.end.y)
	_base_scale = visual.scale
	GameplayAssets.set_visibility_range(visual, 220.0)
	add_collision(_size * 0.8, _top * 0.9)
	if def.get("species", "") in ["crystal", "starstone"]:
		NodeScale.add_base_glow(visual, vein, _size)
		var light := OmniLight3D.new()
		light.light_color = vein
		light.light_energy = 0.6
		light.omni_range = 4.0
		light.position = Vector3(0, _top * 0.8, 0)
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 40.0
		light.distance_fade_length = 10.0
		visual.add_child(light)
	# rubble left behind
	_rubble = Node3D.new()
	_rubble.visible = false
	add_child(_rubble)
	var dep := GameplayAssets.instance(String(def.get("model", "")).replace(".glb", "_depleted.glb"))
	if dep:
		dep.scale *= _fit
		dep.rotation.y = rng.randf() * TAU
		_rubble.add_child(dep)
		GameplayAssets.lookdev(dep)
	for i in (0 if dep else 3):
		var p := GameplayAssets.instance(GameplayAssets.KK_NATURE + "rock_single_A.gltf")
		if p == null:
			p = GameplayAssets.mesh_node(GameplayAssets._sphere(0.25, 0.25, 6, 3), ROCK_COL)
		else:
			p.scale = Vector3.ONE * rng.randf_range(1.6, 2.4)
		var a := rng.randf() * TAU
		p.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, _size * 0.6)
		p.rotation.y = rng.randf() * TAU
		_rubble.add_child(p)
	GameplayAssets.set_visibility_range(_rubble, 120.0)

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, (0.3 if state == GRACE else _top * 0.5), 0)

func interact_radius() -> float:
	return _size * 0.8 + 2.2

func bar_height() -> float:
	return clampf(_top + 0.75, 1.5, 3.2)

# ------------------------------------------------------------------ per hit
func _strike_point(d: Vector3) -> Vector3:
	return global_position + Vector3(0, _top * 0.62, 0) - d * _size * 0.62

func _on_hit_fx(player, _local: bool) -> void:
	var d := dir_from(player)
	var hit := _strike_point(d)
	var vein: Color = def.get("vein", ROCK_COL)
	_flash(0.28)
	GameplayFx.burst(hit, "sparks", Color(1.0, 0.9, 0.55) if _is_stone() else vein.lightened(0.35), 12, 1.0, -d + Vector3(0, 0.7, 0), 38.0)
	GameplayFx.burst(hit, "stone", ROCK_COL, 6, 0.9, -d + Vector3(0, 0.9, 0), 42.0)
	GameplayFx.burst(hit, "dust", Color(0.80, 0.70, 0.56, 0.35), 2, 0.4)
	GameplayFx.jolt(visual, d * 0.016 + Vector3(0, -0.008, 0), 0.18, 0.5)   # P68: a firmer knock with a short shake
	Sfx.play("mine_" + String(def.get("species", "stone")), hit)
	if not _is_stone() and hp_frac < 0.75:
		# the ore is showing: it glints when struck
		GameplayFx.burst(hit + Vector3(0, 0.15, 0), "sparkle", vein.lightened(0.45), 5, 0.7)
		if def.get("species", "") in ["crystal", "starstone"]:
			Sfx.play("sparkle", hit, -6.0)

func _on_weak_hit_fx(player) -> void:
	var d := dir_from(player)
	var hit := _strike_point(d)
	GameplayFx.burst(hit, "sparks", Color(1.0, 0.9, 0.6), 3, 0.6, -d + Vector3(0, 0.7, 0), 30.0)
	Sfx.play("mine_" + String(def.get("species", "stone")), hit, -9.0, 1.35)

## Health changed (every peer): cracks spread in stages from the first strike point; chunks split off.
func hp_changed(frac: float) -> void:
	super.hp_changed(frac)
	if state != READY:
		_frac = frac
		return
	for th in [0.66, 0.33]:
		if _frac > th and frac <= th and frac > 0.0:
			_break_chunk()
	_frac = frac
	if frac > 0.0 and frac < 1.0:
		_grow_cracks(frac)

static func crack_stage(frac: float) -> int:
	var n := int(GameplayNodeDefs.TUNING.crack_stages)
	return clampi(int(ceil((1.0 - frac) * n - 0.001)), 0, n)

func _grow_cracks(frac: float) -> void:
	if _crack_mat == null:
		if _crack_shader == null:
			_crack_shader = Shader.new()
			_crack_shader.code = CRACK_SHADER
		_crack_mat = ShaderMaterial.new()
		_crack_mat.shader = _crack_shader
		var d := hitter_dir()
		_crack_mat.set_shader_parameter("origin_w", _strike_point(d if d != Vector3.ZERO else Vector3(0, 0, -1)))
		_crack_mat.set_shader_parameter("cell", clampf(_size * 0.5, 0.3, 0.8))
		_crack_reach = 0.0
		_apply_overlay(visual, _crack_mat)
		_flash_mat = null          # the overlay slot now carries the cracks
	var n := float(GameplayNodeDefs.TUNING.crack_stages)
	var target := (0.35 + 2.1 * float(crack_stage(frac)) / n) * _size
	if _crack_tw: _crack_tw.kill()
	_crack_tw = create_tween()
	_crack_tw.tween_method(func(r: float) -> void:
		_crack_reach = r
		_crack_mat.set_shader_parameter("reach", r), _crack_reach, target, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## White hit flash; while cracks own the overlay slot the flash is skipped (the cracks growing is the feedback).
func _flash(strength := 0.45) -> void:
	if _crack_mat != null:
		return
	super._flash(strength)

func _clear_cracks() -> void:
	if _crack_tw: _crack_tw.kill()
	_crack_mat = null
	_crack_reach = 0.0
	_flash_mat = null
	_apply_overlay(visual, null)

func _break_chunk() -> void:
	var d := hitter_dir()
	if d == Vector3.ZERO: d = Vector3(0, 0, -1)
	var p := _strike_point(d) + Vector3(0, 0.1, 0)
	var vein: Color = def.get("vein", ROCK_COL)
	GameplayFx.burst(p, "dust", Color(0.80, 0.70, 0.56, 0.4), 3, 0.5)
	for i in 2:
		var side := d.cross(Vector3.UP) * (1.0 if i == 0 else -1.0)
		_fling(p, (-d * 1.6 + side * randf_range(0.6, 1.6) + Vector3(0, randf_range(2.2, 3.2), 0)), randf_range(0.16, 0.24) * _size,
			vein if (not _is_stone() and i == 0) else ROCK_COL.lerp(Color("6f6a64"), float(randi() % 4) / 3.0))

# ------------------------------------------------------------------ chunks
## Debris and nuggets are rounded stones (smooth-shaded, a little lumpy), never faceted blocks.
static func chunk_mesh(i: int) -> ArrayMesh:
	if _chunk_meshes.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7741
		for v in 4:
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 12
			sm.rings = 7
			var arr := sm.get_mesh_arrays()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var squash := Vector3(rng.randf_range(0.8, 1.15), rng.randf_range(0.55, 0.85), rng.randf_range(0.8, 1.15))
			var ph := Vector3(rng.randf() * 6.0, rng.randf() * 6.0, rng.randf() * 6.0)
			for k in verts.size():
				var n := verts[k].normalized()
				# two soft lumps so no two stones look the same; low frequency keeps the surface smooth
				var bump := 1.0 + 0.10 * sin(n.x * 2.3 + ph.x) * sin(n.y * 2.1 + ph.y) + 0.07 * sin(n.z * 3.1 + ph.z)
				verts[k] = n * bump * squash
				nrm[k] = (n / squash).normalized()
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = nrm
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_chunk_meshes.append(am)
	return _chunk_meshes[i % _chunk_meshes.size()]

## One rock chunk on a ballistic arc: it lands, skids a little, rests, then sinks away.
func _fling(from: Vector3, vel: Vector3, radius: float, color: Color, emissive := 0.0) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = chunk_mesh(randi())
	mi.material_override = GameplayAssets.mat(color, 0.9, emissive)
	mi.scale = Vector3.ONE * radius
	parent.add_child(mi)
	mi.global_position = from
	var ground := GameplayAssets.ground_y(from.x, from.z, global_position.y) + radius * 0.45
	# time of flight until it meets the ground
	var g := 12.0
	var h := maxf(0.0, from.y - ground)
	var t_land := (vel.y + sqrt(vel.y * vel.y + 2.0 * g * h)) / g
	var spin := Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	var land := from + Vector3(vel.x, 0, vel.z) * t_land
	land.y = ground
	var skid := Vector3(vel.x, 0, vel.z) * 0.12
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.global_position = from + vel * t + Vector3(0, -g, 0) * t * t * 0.5
		mi.rotation = spin * t, 0.0, t_land, t_land)
	tw.tween_callback(func() -> void:
		GameplayFx.burst(land, "dust", Color(0.80, 0.70, 0.56, 0.3), 1, 0.35))
	tw.tween_property(mi, "global_position", land + skid, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "rotation", spin * t_land + spin.normalized() * 0.5, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(randf_range(1.4, 2.2))
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

func _shatter(centre: Vector3, vein: Color) -> void:
	var away := hitter_dir()
	for i in 11:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		if away != Vector3.ZERO and out.dot(away) < -0.3:
			out = -out            # most pieces fly away from the miner, not into their face
		var ore := not _is_stone() and i % 3 == 0
		_fling(centre + out * _size * 0.3 + Vector3(0, randf_range(-0.2, 0.25) * _top, 0),
			out * randf_range(1.6, 3.6) + Vector3(0, randf_range(2.4, 4.6), 0), randf_range(0.14, 0.3) * _size,
			vein if ore else ROCK_COL.lerp(Color("6f6a64"), float(randi() % 4) / 3.0), 0.5 if ore else 0.0)

# ------------------------------------------------------------------ broken / harvest window
## Ore nuggets and a slow twinkle on the rubble while it can still be gathered.
func _set_glint(on: bool) -> void:
	if not on:
		if _glint:
			_glint.queue_free()
			_glint = null
		return
	if _glint or _is_stone():
		return
	var vein: Color = def.get("vein", ROCK_COL)
	_glint = Node3D.new()
	_glint.name = "OreGlint"
	add_child(_glint)
	var rng := node_rng()
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = chunk_mesh(i)
		mi.material_override = GameplayAssets.mat(vein, 0.35, 0.9, 0.4)
		var a := rng.randf() * TAU
		mi.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, _size * 0.55) + Vector3(0, 0.12 + rng.randf() * 0.14, 0)
		mi.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
		mi.scale = Vector3.ONE * rng.randf_range(0.07, 0.12) * clampf(_size, 0.7, 1.4)
		_glint.add_child(mi)
	var p := CPUParticles3D.new()
	p.amount = 5
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(_size * 0.55, 0.12, _size * 0.55)
	p.position = Vector3(0, 0.3, 0)
	p.gravity = Vector3(0, 0.15, 0)
	p.initial_velocity_max = 0.05
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	p.material_override = m
	var gr := Gradient.new()
	var c := vein.lightened(0.5)
	gr.set_color(0, Color(c, 0.0))
	gr.add_point(0.3, Color(c, 0.95))
	gr.set_color(gr.get_point_count() - 1, Color(c, 0.0))
	p.color_ramp = gr
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = sc
	_glint.add_child(p)

## Broken open on the last hit: the rock bursts into chunks; rubble with glinting ore stays for the harvest window.
func _on_grace_fx(instant: bool, _peer: int) -> void:
	_frac = 1.0
	_clear_cracks()
	_set_collision(false)
	visual.visible = false
	visual.scale = _base_scale
	_rubble.visible = true
	_set_glint(true)
	if instant:
		return
	var vein: Color = def.get("vein", ROCK_COL)
	var centre := global_position + Vector3(0, _top * 0.5, 0)
	Sfx.play("rock_break", centre)
	GameplayFx.burst(centre, "dust", Color(0.80, 0.70, 0.56, 0.5), 7, 0.75)      # small warm puff: the break itself must stay visible
	GameplayFx.burst(centre, "sparks", Color(1.0, 0.9, 0.55) if _is_stone() else vein.lightened(0.3), 16, 1.3)
	_shatter(centre, vein)
	GameplayFx.kick_near(centre, 0.16, 14.0)
	if not _is_stone():
		GameplayFx.burst(centre, "sparkle", vein.lightened(0.45), 12, 1.0)
		Sfx.play("sparkle", centre, -5.0)
	# the rubble pile rises out of the dust: eased, no overshoot
	var rest := _rubble.scale
	_rubble.scale = rest * Vector3(1.0, 0.3, 1.0)
	_rubble.create_tween().tween_property(_rubble, "scale", rest, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func grace_label() -> String:
	return "Gather from Broken %s" % display_name()

func _on_grace_hit_fx(player) -> void:
	var d := dir_from(player)
	var hit := global_position + Vector3(0, 0.3, 0) - d * _size * 0.4
	GameplayFx.burst(hit, "stone", ROCK_COL, 8, 0.9, -d + Vector3(0, 1, 0), 45.0)
	if not _is_stone():
		GameplayFx.burst(hit, "sparkle", Color(def.get("vein", ROCK_COL)).lightened(0.4), 6, 0.8)
	Sfx.play("mine_" + String(def.get("species", "stone")), hit)

## Grace over: the ore is gone; plain rubble stays until the rock regrows.
func _on_despawn_fx(instant: bool) -> void:
	_set_collision(false)
	_clear_cracks()
	_rubble.visible = true
	visual.visible = false
	visual.scale = _base_scale
	_frac = 1.0
	_set_glint(false)
	if instant:
		return
	GameplayFx.burst(global_position + Vector3(0, 0.3, 0), "dust", Color(0.82, 0.78, 0.72, 0.6), 8, 1.2)

func _on_respawn_fx(instant: bool) -> void:
	_clear_cracks()
	_set_glint(false)
	_rubble.visible = false
	visual.scale = _base_scale
	visual.visible = true
	_frac = 1.0
	_set_collision(true)
	if not instant:
		grow_in(visual, 1.0)
		GameplayFx.burst(global_position + Vector3(0, 0.3, 0), "dust", Color(0.82, 0.78, 0.72, 0.6), 10, 1.2)

func _is_stone() -> bool:
	return def.get("species", "stone") == "stone"

## Overlay a translucent emissive tint on every mesh (fallback look for starstone).
func _tint(n: Node, c: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.6
	_apply_overlay(n, m)
