extends ResourceNode
## Choppable tree (DESIGN v14 chopping feel).
## Per hit: chips fly back at the chopper, the trunk takes a 2-3 cm jolt and is still again, the canopy shivers
## briefly and drops a few leaves, and a pale notch grows on the side being chopped (it stays: damage is visible).
## Final hit: creak and slow lean, then an accelerating fall away from the chopper hinged at the cut, the stump
## stays behind, a thud with dust and leaves (no bounce), and the crown bursts leaving a log for the shared
## harvest window (DESIGN v5). No whole-tree wobble, no scale punches.

const CHIP := Color("d7a56b")
const FRESH_WOOD := Color("dba45c")   # cut wood: warm enough to read on pale birch bark as well as on dark oak
const DEEP_WOOD := Color("6b3f20")

static var _trunk_cache: Dictionary = {}     # model path|cut -> {"c": Vector2 centre, "r": radius} in Body-mesh space
static var _cut_mesh_cache: Dictionary = {}  # model path|cut -> ArrayMesh with everything below the cut flattened
static var _notch_meshes: Array = []         # [pale lens, dark core] unit meshes

var _stump: Node3D
var _log: Node3D                 # felled trunk (lookdev's <species>_fallen.glb), shown during the harvest window
var _model: Node3D
var _body: MeshInstance3D
var _body_mesh: Mesh
var _canopy: Node3D
var _notch: Node3D
var _notch_dir := Vector3.ZERO   # side the notch is on (unit, XZ, pointing from the trunk to the chopper)
var _height := 6.0
var _cut_y := 0.65               # cut height above the node origin (top of the stump)
var _trunk_r := 0.3              # trunk radius at the cut (m)
var _trunk_c := Vector3.ZERO     # trunk centre at the cut, relative to the node
var _base_xf := Transform3D.IDENTITY
var _log_scale := Vector3.ONE
var _fall_tw: Tween
var _leaf := Color("5f9e3e")
var _chip := CHIP
var _fall_dir := Vector3(1, 0, 0)
var _creaking := false
var _notch_y := 0.9
var _notch_c := Vector3.ZERO
var _notch_r := 0.3
var _canopy_scale := Vector3.ONE

func _build_visual() -> void:
	var rng := node_rng()
	_leaf = def.get("leaf", _leaf)
	_chip = Color(def.get("trunk", CHIP)).lerp(CHIP, 0.4)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var jitter := rng.randf_range(0.92, 1.12)
	var custom := true
	var m := GameplayAssets.instance(def.get("model", ""))
	if m:
		m.scale *= jitter
	else:
		custom = false
		# Fallback until the Look-dev team's species models land: KayKit tree, sized per species.
		m = GameplayAssets.instance(GameplayAssets.KK_NATURE + String(def.get("fallback", "tree_single_A.gltf")))
		if m:
			m.scale = Vector3.ONE * GameplayAssets.MED_SCALE * float(def.get("scale", 1.0)) * jitter
	var yaw := rng.randf() * TAU
	if m:
		m.rotation.y = yaw
		visual.add_child(m)
		GameplayAssets.lookdev(m)
		_model = m
		_canopy = m.find_child("Canopy", true, false) as Node3D
		if _canopy:
			_canopy_scale = _canopy.scale
		_body = m.find_child("Body", true, false) as MeshInstance3D
		if _body:
			_body_mesh = _body.mesh
	var bb := GameplayAssets.local_aabb(visual)
	_height = maxf(2.0, bb.end.y)
	_base_xf = visual.transform
	GameplayAssets.set_visibility_range(visual, 260.0)
	add_collision(float(def.get("trunk_r", 0.45)) + 0.1, 3.0)
	if def.get("species", "") == "starwood":
		var light := OmniLight3D.new()
		light.light_color = _leaf
		light.light_energy = 0.9
		light.omni_range = 7.0
		light.position = Vector3(0, _height * 0.6, 0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 50.0
		light.distance_fade_length = 15.0
		visual.add_child(light)
	# stump (hidden until felled): same yaw and size as the tree so the roots line up when the trunk lets go
	_stump = GameplayAssets.instance([def.get("stump", ""), "res://assets/custom/nodes/stump.glb"])
	if _stump == null:
		_stump = GameplayAssets.instance(GameplayAssets.KK_NATURE + String(def.get("fallback", "tree_single_A.gltf")).replace(".gltf", "_cut.gltf"))
		if _stump:
			var ss := GameplayAssets.MED_SCALE * float(def.get("scale", 1.0))
			_stump.scale = Vector3(ss, ss * 0.55, ss)
	elif def.get("stump", "") == "" or not GameplayAssets.exists(def.stump):
		_stump.scale *= float(def.get("scale", 1.0))
	elif custom:
		_stump.scale *= jitter
	if _stump:
		GameplayAssets.lookdev(_stump)
		_stump.name = "Stump"
		_stump.rotation.y = yaw
		_stump.visible = false
		add_child(_stump)
		GameplayAssets.set_visibility_range(_stump, 160.0)
		_cut_y = clampf(GameplayAssets.local_aabb(_stump).end.y * _stump.scale.y - 0.02, 0.3, 1.4) if custom else 0.6
	_trunk_r = float(def.get("trunk_r", 0.45)) * 0.8
	if custom and _body:
		_measure_trunk()
	# felled log for the harvest window
	if custom:
		_log = GameplayAssets.instance(String(def.get("model", "")).replace(".glb", "_fallen.glb"))
		if _log:
			GameplayAssets.lookdev(_log)
			_log.name = "Log"
			var clump := _log.find_child("Leaves", true, false) as Node3D
			if clump:
				clump.visible = false       # the model's leaf clump reads as lime balls; the crown dissolves into leaves instead
			_log_scale = _log.scale * jitter
			_log.scale = _log_scale
			_log.visible = false
			add_child(_log)
			GameplayAssets.set_visibility_range(_log, 200.0)

## Trunk centre and radius at the cut height, read once per species from the Body mesh.
func _measure_trunk() -> void:
	var rel := _body_rel()
	var s := maxf(0.001, rel.basis.get_scale().y)
	var y_local := (_cut_y - rel.origin.y) / s
	var key := "%s|%.2f" % [def.get("model", ""), y_local]
	if not _trunk_cache.has(key):
		var res := {"c": Vector2.ZERO, "r": -1.0}
		for band in [0.16, 0.45]:
			var pts: Array = []
			for i in _body_mesh.get_surface_count():
				var verts: PackedVector3Array = _body_mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				for v in verts:
					if absf(v.y - y_local) < band / s:
						pts.append(Vector2(v.x, v.z))
			if pts.size() >= 6:
				var c := Vector2.ZERO
				for p in pts: c += p
				c /= pts.size()
				var r := 0.0
				for p in pts: r += p.distance_to(c)
				res = {"c": c, "r": r / pts.size()}
				break
		_trunk_cache[key] = res
	var got: Dictionary = _trunk_cache[key]
	if float(got.r) > 0.0:
		var c3 := rel * Vector3(got.c.x, y_local, got.c.y)
		_trunk_c = Vector3(c3.x, 0, c3.z)
		_trunk_r = clampf(float(got.r) * rel.basis.get_scale().x, 0.08, 2.0)

## Body mesh instance transform relative to this node (rest pose).
func _body_rel() -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = _body
	while n and n != visual:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return _base_xf * xf

func get_interact_position() -> Vector3:
	if state == GRACE:   # the lying log, a little way along the fall direction
		return global_position + _fall_dir * minf(_height * 0.3, 3.0) + Vector3(0, 0.6, 0)
	return global_position + Vector3(0, 1.0, 0)

func cue_height() -> float:
	return 1.3

func bar_height() -> float:
	return clampf(_cut_y + 1.75, 2.1, 3.0)

func interact_radius() -> float:
	return float(def.get("trunk_r", 0.45)) + (3.2 if state == GRACE else 2.3)

# ------------------------------------------------------------------ per hit
func _hit_point(d: Vector3) -> Vector3:
	if _notch:
		return global_position + _notch_c + Vector3(0, _notch_y, 0) + _notch_dir * _notch_r
	return global_position + _trunk_c + Vector3(0, _cut_y + 0.1, 0) - d * _trunk_r

func _on_hit_fx(player, _local: bool) -> void:
	var d := dir_from(player)
	var hit := _hit_point(d)
	_flash_trunk(0.22)
	# chips spray back toward the chopper, a few leaves let go; nothing wobbles
	GameplayFx.burst(hit, "chips", _chip, 9, 0.9, (-d + Vector3(0, 0.55, 0)), 32.0)
	GameplayFx.burst(hit, "chips", FRESH_WOOD, 4, 0.6, (-d + Vector3(0, 0.9, 0)), 45.0)
	# the whole tree answers every hit: the trunk takes the blow, the crown shudders and lets leaves go
	GameplayFx.burst(global_position + Vector3(0, _height * 0.78, 0), "leaves", _leaf, 12, 0.7, Vector3.DOWN, 80.0)
	GameplayFx.burst(global_position + Vector3(0, _height * 0.6, 0), "leaves", _leaf.lightened(0.15), 6, 0.5, Vector3.DOWN, 60.0)
	GameplayFx.jolt(visual, d * 0.04, 0.16)
	if _canopy:
		GameplayFx.shiver(_canopy, 0.04, 0.42, Vector3(d.z, 0, -d.x))
	Sfx.play("chop_" + String(def.get("species", "birch")), hit)
	Sfx.play("leaf_rustle", hit, -9.0)

func _on_weak_hit_fx(player) -> void:
	var d := dir_from(player)
	var hit := _hit_point(d)
	GameplayFx.burst(hit, "chips", _chip.darkened(0.2), 2, 0.5, (-d + Vector3(0, 0.5, 0)), 30.0)
	GameplayFx.jolt(visual, d * 0.008, 0.1)
	Sfx.play("chop_" + String(def.get("species", "birch")), hit, -10.0, 0.7)

func _flash_trunk(strength: float) -> void:
	if _body == null:
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 0.97, 0.88, 0.0)
		_body.material_overlay = _flash_mat
	_flash_mat.albedo_color.a = strength
	create_tween().tween_property(_flash_mat, "albedo_color:a", 0.0, 0.12)

## Health changed (every peer): the notch on the chopped side grows with the damage and stays.
func hp_changed(frac: float) -> void:
	super.hp_changed(frac)
	if state == READY and frac > 0.0 and frac < 1.0:
		_update_notch(1.0 - frac)
		if frac <= 0.27 and not _creaking:
			# last fifth: it creaks and leans a little away from the chopper, about to go
			_creaking = true
			var d := hitter_dir()
			_fall_dir = d if d != Vector3.ZERO else _fall_dir
			Sfx.play("tree_fall", global_position + Vector3(0, 2, 0), -9.0, 1.35)
			if _fall_tw: _fall_tw.kill()
			_fall_tw = create_tween()
			_fall_tw.tween_method(func(a: float) -> void: _set_fall(a, 0.0), 0.0, deg_to_rad(2.2), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static func notch_meshes() -> Array:
	if _notch_meshes.is_empty():
		_notch_meshes = [_lens_mesh(1.0, 1.02, false), _lens_mesh(0.42, 1.03, true)]
	return _notch_meshes

## A lens-shaped patch wrapped round a unit cylinder (facing +Z): the painted shape of an axe cut.
## Vertex colours shade it like a V-groove: pale fresh wood at the lips, darker toward the middle line.
static func _lens_mesh(height_k: float, radius: float, core: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var half := deg_to_rad(42.0)       # a narrow arc: it sits on the bark even where the trunk is not round
	var rows := 4
	for i in segs:
		for j in rows:
			var quad := []
			for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var u := float(i + c[0]) / segs            # 0..1 round the arc
				var v := float(j + c[1]) / rows            # 0..1 bottom to top
				var a := lerpf(-half, half, u)
				var width := sqrt(maxf(0.0, 1.0 - pow(u * 2.0 - 1.0, 2.0)))   # lens: tall in the middle
				var y := (v - 0.5) * width * height_k
				var mid := 1.0 - absf(v - 0.5) * 2.0       # 1 on the centre line
				var rr := radius - 0.035 * mid * width * (0.0 if core else 1.0)
				var col := DEEP_WOOD.darkened(0.25) if core else FRESH_WOOD.lerp(DEEP_WOOD, pow(mid, 1.5) * 0.85)
				if not core and v > 0.5:
					col = col.lightened(0.08)              # the upper face catches the light
				quad.append([Vector3(sin(a) * rr, y, cos(a) * rr), Vector3(sin(a), (0.5 - v) * 0.9, cos(a)).normalized(), col])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(quad[k][1])
				st.set_color(quad[k][2])
				st.add_vertex(quad[k][0])
	return st.commit()

## Where the bark is on the side facing `dir` at height y: {"c": trunk centre (node space, y = 0), "r": radius}.
## Trunks are not cylinders and their rings of vertices are far apart, so this casts two rays through the Body
## mesh's triangles: one from the chopper's side, one from behind. The two hits give the centre and the radius.
func _surface_toward(dir: Vector3, y: float) -> Dictionary:
	var out := {"c": _trunk_c, "r": _trunk_r}
	if _body_mesh == null:
		return out
	var rel := _body_rel()
	var inv := rel.affine_inverse()
	var axis := Vector3(_trunk_c.x, y, _trunk_c.z)
	var hits: Array = []
	for side in 2:
		var sgn := 1.0 if side == 0 else -1.0
		var from: Vector3 = inv * (axis + dir * 6.0 * sgn)
		var to: Vector3 = inv * axis
		var rd: Vector3 = (to - from).normalized()
		var best := INF
		for si in _body_mesh.get_surface_count():
			var arr := _body_mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var n: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
			var k := 0
			while k + 2 < n:
				var a: Vector3 = verts[idx[k]] if idx != null and idx.size() > 0 else verts[k]
				var b: Vector3 = verts[idx[k + 1]] if idx != null and idx.size() > 0 else verts[k + 1]
				var c: Vector3 = verts[idx[k + 2]] if idx != null and idx.size() > 0 else verts[k + 2]
				var hit = Geometry3D.ray_intersects_triangle(from, rd, a, b, c)
				if hit != null:
					var d: float = (hit as Vector3).distance_to(from)
					if d < best:
						best = d
				k += 3
		if best == INF:
			return out
		hits.append(rel * (from + rd * best))
	var front: Vector3 = hits[0]
	var back: Vector3 = hits[1]
	var r := Vector2(front.x - back.x, front.z - back.z).length() * 0.5
	if r > 0.03 and r < 3.0:
		out = {"c": Vector3((front.x + back.x) * 0.5, 0, (front.z + back.z) * 0.5), "r": r}
	return out

func _update_notch(depth: float) -> void:
	if _body == null:
		return
	if _notch == null:
		var d := hitter_dir()
		_notch_dir = -d if d != Vector3.ZERO else Vector3(0, 0, 1)
		_notch_y = _cut_y + 0.1          # where the axe lands (the shot showed +0.3 sat above the blade)
		var surf := _surface_toward(_notch_dir, _notch_y)
		_notch_c = surf.c
		_notch_r = float(surf.r)
		_notch = Node3D.new()
		_notch.name = "Notch"
		add_child(_notch)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED    # the cut is painted light and shadow; in the trunk's own shade a lit patch went grey
		mat.roughness = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		for mesh in notch_meshes():
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_notch.add_child(mi)
		_notch.position = _notch_c + Vector3(0, _notch_y, 0)
		_notch.rotation.y = atan2(_notch_dir.x, _notch_dir.z)
		_notch.scale = Vector3(_notch_r * 1.02, 0.01, _notch_r * 1.02)
	_notch.visible = true
	# taller and wider with every hit; the dark core opens up as the cut gets deep
	var h := lerpf(0.2, 0.62, depth) * clampf(_notch_r * 2.6, 0.7, 1.25)
	# radius stays just outside the bark on the chopped side; only the height grows
	var rr := _notch_r * 1.02
	var tw := _notch.create_tween()
	tw.tween_property(_notch, "scale", Vector3(rr, h, rr), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var core := _notch.get_child(1) as Node3D
	core.scale = Vector3(1, clampf(depth * 1.3, 0.05, 1.0), 1)

func _clear_notch() -> void:
	if _notch:
		_notch.queue_free()
		_notch = null

# ------------------------------------------------------------------ felling
## Body mesh with everything below the cut pressed flat into the cut plane, so the roots stay with the stump.
func _cut_mesh() -> Mesh:
	var rel := _body_rel()
	var s := maxf(0.001, rel.basis.get_scale().y)
	var y_local := (_cut_y - rel.origin.y) / s
	var key := "%s|%.2f" % [def.get("model", ""), y_local]
	if _cut_mesh_cache.has(key):
		return _cut_mesh_cache[key]
	var inv := rel.affine_inverse()
	var c_local := inv * (_trunk_c + Vector3(0, _cut_y, 0))
	var r_local := _trunk_r / maxf(0.001, rel.basis.get_scale().x) * 0.92
	var out := ArrayMesh.new()
	for i in _body_mesh.get_surface_count():
		var arr := _body_mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for k in verts.size():
			var v := verts[k]
			if v.y < y_local:
				var off := Vector2(v.x - c_local.x, v.z - c_local.z)
				if off.length() > r_local:
					off = off.normalized() * r_local
				verts[k] = Vector3(c_local.x + off.x, y_local, c_local.z + off.y)
		arr[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, _body_mesh.surface_get_material(i))
	_cut_mesh_cache[key] = out
	return out

## Tree pose while falling: rotation `a` about a hinge on the fall side of the cut; `drop` 0..1 slides the
## butt off the stump so the trunk ends on the ground.
func _set_fall(a: float, drop: float) -> void:
	var axis := Vector3.UP.cross(_fall_dir).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	var hinge := _trunk_c + _fall_dir * _trunk_r * 0.85 + Vector3(0, _cut_y, 0)
	var slide := _fall_dir * (_trunk_r * 0.6) * drop + Vector3(0, -(_cut_y - _trunk_r * 0.9) * drop, 0)
	visual.transform = Transform3D(Basis.IDENTITY, hinge + slide) * Transform3D(Basis(axis, a), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, -hinge) * _base_xf

func _log_transform() -> Transform3D:
	var x := _fall_dir
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, Vector3.UP, z).scaled(_log_scale), _trunk_c + _fall_dir * _trunk_r * 0.7)

## Felled: creak, lean, fall away from the finisher, thud; a log stays for the shared harvest window.
func _on_grace_fx(instant: bool, finisher_peer: int) -> void:
	_set_collision(false)
	_clear_notch()
	if _stump:
		_stump.visible = true
	var player = Net.player_nodes.get(finisher_peer)
	_fall_dir = dir_from(player) if player else Vector3(1, 0, 0)
	if _fall_tw: _fall_tw.kill()
	if instant:
		_show_felled()
		return
	if _body and _body_mesh and _stump:
		_body.mesh = _cut_mesh()
	var lean := deg_to_rad(float(GameplayNodeDefs.TUNING.fell_lean_degrees))
	var t_lean := float(GameplayNodeDefs.TUNING.fell_lean_seconds)
	var t_fall := float(GameplayNodeDefs.TUNING.fell_fall_seconds)
	var crown := global_position + Vector3(0, _height * 0.75, 0)
	Sfx.play("tree_fall", global_position + Vector3(0, 2, 0))
	GameplayFx.burst(crown, "leaves", _leaf, 10, 0.9)
	_fall_tw = create_tween()
	# creak: the trunk lets go slowly ...
	_fall_tw.tween_method(func(a: float) -> void: _set_fall(a, 0.0), deg_to_rad(2.2) if _creaking else 0.0, lean, t_lean).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fall_tw.tween_interval(0.07)
	# ... then gravity takes it: slow start, fast finish, sliding off the stump near the end
	_fall_tw.tween_method(func(t: float) -> void:
		var e := t * t * t * 0.6 + t * t * 0.4
		_set_fall(lerpf(lean, PI * 0.5, e), smoothstep(0.55, 1.0, e)), 0.0, 1.0, t_fall)
	_fall_tw.tween_callback(_land)

## The crash: dust along the trunk, the crown takes the hit (it flattens against the ground and recovers part of
## it, once), leaves fly. The trunk does not bounce. The tree lies there a moment, then the crown comes apart into leaves
## and the log is left for the harvest window.
func _land() -> void:
	var along := _height * 0.55
	var base := global_position + _trunk_c
	for k in [0.18, 0.45, 0.75]:
		GameplayFx.burst(base + _fall_dir * _height * k + Vector3(0, 0.2, 0), "dust", Color(0.86, 0.78, 0.62, 0.55), 6, 1.0)
	for k in [0.55, 0.72, 0.9]:
		GameplayFx.burst(base + _fall_dir * _height * k + Vector3(0, 0.9, 0), "leaves", _leaf, 20, 1.4)
	GameplayFx.burst(base + _fall_dir * along + Vector3(0, 0.3, 0), "chips", _chip, 8, 0.8)
	GameplayFx.kick_near(base + _fall_dir * along, 0.22, 24.0)
	Sfx.play("leaf_rustle", base + _fall_dir * along, -2.0, 0.8)
	_fall_tw = create_tween()
	# the trunk lands and stays down (SPEC v14: bounce-free settle); only the crown gives
	if _canopy:
		# crown: flattens on impact along the trunk's up axis, recovers most of it
		var flat := _canopy_scale * Vector3(0.78, 1.0, 1.12)
		var ctw := _canopy.create_tween()
		ctw.tween_property(_canopy, "scale", flat, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ctw.tween_property(_canopy, "scale", _canopy_scale * Vector3(0.9, 1.0, 1.05), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fall_tw.tween_interval(0.75)
	# the crown comes apart into falling leaves; the log remains
	_fall_tw.tween_callback(func() -> void:
		for k in [0.5, 0.65, 0.8, 0.95]:
			GameplayFx.burst(base + _fall_dir * _height * k + Vector3(0, 0.7, 0), "leaves", _leaf, 16, 1.0))
	if _canopy and _log:
		_fall_tw.tween_property(_canopy, "scale", _canopy_scale * 0.05, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fall_tw.tween_callback(_show_felled)

func _show_felled() -> void:
	if _log:
		visual.visible = false
		_restore_tree_pose()
		_log.transform = _log_transform()
		_log.visible = true
	else:
		_set_fall(PI * 0.5, 1.0)     # fallback trees without a log model: the trunk itself lies there

func _restore_tree_pose() -> void:
	_creaking = false
	if _canopy:
		_canopy.scale = _canopy_scale
	visual.transform = _base_xf
	if _body and _body_mesh:
		_body.mesh = _body_mesh

## Grace over: the log sinks away in a puff of dust; the stump stays until regrowth.
func _on_despawn_fx(instant: bool) -> void:
	_set_collision(false)
	_clear_notch()
	if _stump:
		_stump.visible = true
	if _fall_tw: _fall_tw.kill()
	var gone := func() -> void:
		visual.visible = false
		_restore_tree_pose()
		if _log:
			_log.visible = false
			_log.scale = _log_scale
	if instant:
		gone.call()
		return
	var mid := global_position + _fall_dir * _height * 0.3 + Vector3(0, 0.4, 0)
	GameplayFx.burst(mid, "dust", Color(0.9, 0.84, 0.72, 0.6), 16, 1.6)
	GameplayFx.burst(mid, "chips", _chip, 10, 0.9)
	var target: Node3D = _log if (_log and _log.visible) else visual
	_fall_tw = create_tween()
	_fall_tw.tween_property(target, "scale", target.scale * 0.02, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fall_tw.tween_callback(gone)

func grace_label() -> String:
	return "Gather Logs from %s" % display_name()

func _on_grace_hit_fx(player) -> void:
	var p := global_position + _fall_dir * _height * 0.3 + Vector3(0, 0.5, 0)
	GameplayFx.burst(p, "chips", _chip, 10, 0.9, -dir_from(player) + Vector3(0, 0.8, 0), 40.0)
	if _log and _log.visible:
		GameplayFx.jolt(_log, Vector3(0, -0.02, 0), 0.14)
	Sfx.play("chop_" + String(def.get("species", "birch")), p)

func _on_respawn_fx(instant: bool) -> void:
	if _fall_tw: _fall_tw.kill()
	_clear_notch()
	_restore_tree_pose()
	visual.scale = _base_xf.basis.get_scale()
	visual.visible = true
	if _log:
		_log.visible = false
		_log.scale = _log_scale
	if _stump: _stump.visible = false
	_set_collision(true)
	if not instant:
		grow_in(visual, 1.4)
		GameplayFx.burst(global_position + Vector3(0, 0.5, 0), "leaves", _leaf, 10, 0.8)
