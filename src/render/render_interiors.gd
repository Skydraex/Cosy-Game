extends Node
## RenderInteriors (Rendering & Lighting, SPEC v26): lighting dressing for every walk-in room (village shops, tavern, smithy,
## the player's home). Child of the RenderDirector autoload; HouseViews register themselves as they enter the tree.
##  - Reflection probe per room (Medium+): box-projected, interior, captured once (staggered so loading never spikes).
##  - VoxelGI for the building you are in (High+): bounce light from the hearth, lamps and windows. Outdoors SDFGI covers the valley.
##    P63: never baked at the door. Performance prewarms with prebake_all() / prebake_next() during loading; a building that
##    was not prewarmed bakes only after the player has stood inside it for BAKE_AFTER seconds, and until then uses probes.
##  - P71: at night (set_night from RenderDirector) probes, VoxelGI and beam fog step down, so GI never lifts a dark room:
##    a room with the lamps off at night stays dim, lit by the moon through the windows.
##  - Dust motes (Medium+): a few lit specks per room that only sparkle where a sunbeam or lamp light hits them.
##  - Beam fog (High+, with volumetric fog): a little extra density inside the room so window light reads as soft shafts.
## Nothing here touches the room meshes or Interiors' / Housing's scripts.

const PROBE_GAP := 0.15                 # seconds between probe captures while dressing at load
const VGI_SUBDIV := VoxelGI.SUBDIV_64
const BAKE_AFTER := 4.0                 # seconds inside before a not-prewarmed building bakes its VoxelGI

var _pr: Dictionary = {}
var _views: Array = []                  # [weakref(HouseView)]
var _dressed: Dictionary = {}           # view instance id -> {sig, holder: Node3D, vgi: VoxelGI, baked: bool}
var _queue: Array = []                  # pending probe captures [[holder, ReflectionProbe]]
var _t := 0.0
var _probe_t := 0.0
var _inside: HouseView = null
var bake_ms: Dictionary = {}            # view name -> VoxelGI bake time (ms), for the perf log
var _night := 0.0
var _inside_t := 0.0

## Night factor 0..1 (RenderDirector, every frame): dims the indirect light that was captured or baked.
func set_night(n: float) -> void:
	if absf(n - _night) < 0.01: return
	_night = n
	for id in _dressed:
		_apply_night(_dressed[id])

func _apply_night(d: Dictionary) -> void:
	if is_instance_valid(d.holder):
		for c in d.holder.get_children():
			if c is ReflectionProbe: c.intensity = lerpf(0.55, 0.08, _night)   # probes are captured once (by day)
	for f in d.fog:
		if is_instance_valid(f) and f.material: (f.material as FogMaterial).density = lerpf(0.035, 0.008, _night)
	var g: VoxelGI = d.vgi
	if g and is_instance_valid(g) and g.data:
		g.data.energy = lerpf(0.9, 0.45, _night)
		g.data.propagation = lerpf(0.6, 0.4, _night)

## P63 (Performance): bake every not-yet-baked building's VoxelGI now (call during a loading screen). Returns how many.
func prebake_all() -> int:
	var n := 0
	while prebake_next(): n += 1
	return n

## Bakes ONE not-yet-baked building (spread over frames: call once per frame/tick). False when nothing is left.
func prebake_next() -> bool:
	for w in _views:
		var v = w.get_ref()
		if v == null or not is_instance_valid(v) or not v.is_inside_tree(): continue
		_dress(v)
		var d: Dictionary = _dressed.get(v.get_instance_id(), {})
		if d.is_empty() or d.vgi == null or d.baked: continue
		_bake(v, d)
		return true
	return false

func _bake(v: Node, d: Dictionary) -> void:
	var g: VoxelGI = d.vgi
	var t0 := Time.get_ticks_msec()
	g.bake(v, false)
	d.baked = true
	if g.data:
		g.data.normal_bias = 0.5
		g.data.interior = true            # no sky light inside: the room's own lamps, hearth and windows
	_apply_night(d)
	bake_ms[String(v.name)] = Time.get_ticks_msec() - t0

func set_preset(pr: Dictionary) -> void:
	_pr = pr
	for id in _dressed.keys():
		var d: Dictionary = _dressed[id]
		if is_instance_valid(d.holder): d.holder.queue_free()
	_dressed.clear()
	_inside = null

func register(v: Node) -> void:
	if not (v is HouseView): return
	for w in _views:
		if w.get_ref() == v: return
	_views.append(weakref(v))

func player_inside() -> bool:
	return _inside != null and is_instance_valid(_inside)

func _process(delta: float) -> void:
	_probe_t -= delta
	if _probe_t <= 0.0 and not _queue.is_empty():
		_probe_t = PROBE_GAP
		var q: Array = _queue.pop_front()
		if is_instance_valid(q[0]):
			q[1].intensity = lerpf(0.55, 0.08, _night)
			q[0].add_child(q[1])     # a ONCE probe captures when it enters the tree
		elif is_instance_valid(q[1]): q[1].free()
	if _inside and is_instance_valid(_inside):
		_inside_t += delta
		var di: Dictionary = _dressed.get(_inside.get_instance_id(), {})
		if not di.is_empty() and di.vgi != null and not di.baked and _inside_t > BAKE_AFTER:
			_bake(_inside, di)
			if is_instance_valid(di.vgi): di.vgi.visible = true
	else:
		_inside_t = 0.0
	_t -= delta
	if _t > 0.0: return
	_t = 0.25
	var now: HouseView = null
	var alive: Array = []
	for w in _views:
		var v = w.get_ref()
		if v == null or not is_instance_valid(v) or not v.is_inside_tree(): continue
		alive.append(w)
		_dress(v)
		if bool(v.get("inside")): now = v
	_views = alive
	if now != _inside:
		if _inside and is_instance_valid(_inside): _set_active(_inside, false)
		_inside = now
		_inside_t = 0.0
		if _inside: _set_active(_inside, true)

## Room layout signature: rebuild the dressing when the player edits the house.
static func _sig(v: HouseView) -> String:
	var s := ""
	for rid in v.rooms:
		var r = v.rooms[rid]
		if r == null or not is_instance_valid(r): continue
		s += "%s:%d:%.1f,%.1f;" % [rid, r.size, r.position.x, r.position.z]
	return s

func _dress(v: HouseView) -> void:
	if _pr.is_empty() or v.rooms.is_empty(): return
	var id := v.get_instance_id()
	var sig := _sig(v)
	if _dressed.has(id):
		if _dressed[id].sig == sig: return
		if is_instance_valid(_dressed[id].holder): _dressed[id].holder.queue_free()
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	var holder := Node3D.new()
	holder.name = "RenderDressing"
	v.add_child(holder)
	var d := {"sig": sig, "holder": holder, "vgi": null, "baked": false, "dust": [], "fog": []}
	var mn := Vector3(INF, 0, INF)
	var mx := Vector3(-INF, 0, -INF)
	for rid in v.rooms:
		var r = v.rooms[rid]
		if r == null or not is_instance_valid(r): continue
		var half: float = HouseKit.half(r.size) - HouseKit.T
		var c: Vector3 = r.position
		mn = Vector3(minf(mn.x, c.x - half), 0, minf(mn.z, c.z - half))
		mx = Vector3(maxf(mx.x, c.x + half), 0, maxf(mx.z, c.z + half))
		var mid := c + Vector3(0, HouseKit.FLOOR_Y + HouseKit.WALL_H * 0.5, 0)
		if bool(_pr.get("interior_probe", false)) and fp:
			var p := ReflectionProbe.new()
			p.name = "Probe_" + String(rid)
			p.size = Vector3(half * 2.0, HouseKit.WALL_H, half * 2.0)
			p.position = mid
			p.box_projection = true
			p.interior = true
			p.update_mode = ReflectionProbe.UPDATE_ONCE
			p.intensity = 0.55
			p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED       # Interiors' warm ambient stays as approved
			p.mesh_lod_threshold = 4.0
			_queue.append([holder, p])
		if bool(_pr.get("dust", false)):
			var dust := _dust(Vector3(half - 0.3, 1.1, half - 0.3))
			dust.position = c + Vector3(0, HouseKit.FLOOR_Y + 1.55, 0)
			dust.emitting = false
			dust.visible = false
			holder.add_child(dust)
			d.dust.append(dust)
		if bool(_pr.get("volumetric", false)) and fp:
			var fv := FogVolume.new()
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
			fv.size = Vector3(half * 2.0, HouseKit.WALL_H, half * 2.0)
			fv.position = mid
			var fm := FogMaterial.new()
			fm.density = 0.035
			fm.albedo = Color(1.0, 0.94, 0.84)
			fm.edge_fade = 0.25
			fv.material = fm
			fv.visible = false
			holder.add_child(fv)
			d.fog.append(fv)
	if bool(_pr.get("interior_voxelgi", false)) and fp and mn.x < INF:
		var g := VoxelGI.new()
		g.name = "RoomGI"
		g.subdiv = VGI_SUBDIV
		g.size = Vector3(mx.x - mn.x + 1.0, HouseKit.WALL_H + 1.2, mx.z - mn.z + 1.0)
		g.position = Vector3((mn.x + mx.x) * 0.5, HouseKit.FLOOR_Y + HouseKit.WALL_H * 0.5 + 0.3, (mn.z + mx.z) * 0.5)
		g.visible = false
		holder.add_child(g)
		d.vgi = g
	_dressed[id] = d
	_apply_night(d)
	if v == _inside: _set_active(v, true)

func _set_active(v: HouseView, on: bool) -> void:
	var d: Dictionary = _dressed.get(v.get_instance_id(), {})
	if d.is_empty(): return
	for p in d.dust:
		if is_instance_valid(p):
			p.visible = on
			p.emitting = on
	for f in d.fog:
		if is_instance_valid(f): f.visible = on
	var g: VoxelGI = d.vgi
	if g and is_instance_valid(g):
		g.visible = on and d.baked             # P63: never bake at the door (see _process / prebake_next)

## Lit dust specks: no emission, so they only show where light (a sunbeam, a lamp) actually falls on them.
static func _dust(ext: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "DustMotes"
	p.amount = 36
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.local_coords = true
	p.visibility_aabb = AABB(-ext - Vector3.ONE, (ext + Vector3.ONE) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.gravity = Vector3(0, -0.004, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.03
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 2.5
	pm.turbulence_noise_speed_random = 0.3
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_offset(0, 0.0)
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_offset(1, 1.0)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	fade.add_point(0.75, Color(1, 1, 1, 1))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.95, 0.85, 0.6)
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.2
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
