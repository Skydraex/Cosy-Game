class_name HouseView
extends Node3D
## Visuals for one plot's house: builds a HouseRoom per room from
## GameState.world.plots[str(pid)]["house"] and runs the cut-away fade when the local player is inside.

const FADE_SPEED := 5.0

var plot_id := -1
var rooms: Dictionary = {}      # rid -> HouseRoom
var house: Dictionary = {}
var inside := false
var _fade: Dictionary = {}      # "rid/side" or "rid/roof" -> current fade
var _geo_cache: Dictionary = {}

func setup(pid: int) -> void:
	plot_id = pid
	name = "House%d" % pid

static func origin_of(pid: int) -> Vector3:
	var c: Vector3 = Layout.plot_center(pid)
	var top := c.z - Layout.PLOT_SIZE * 0.5
	return Vector3(c.x - 1.5 * HouseKit.U, 0.0, top + 0.75)

func origin() -> Vector3:
	return HouseView.origin_of(plot_id)

func ctx(extra_rooms := {}, extra_doors := []) -> Dictionary:
	var rs: Dictionary = house.get("rooms", {}).duplicate()
	rs.merge(extra_rooms)
	var ds := {}
	for k in house.get("doors", []): ds[String(k)] = true
	for k in extra_doors: ds[String(k)] = true
	return {"origin": origin(), "rooms": rs, "doors": ds, "front": String(house.get("front", ""))}

## Rebuild everything from data. anim_rid: room to play the assemble animation on.
func rebuild(h: Dictionary, anim_rid := "") -> void:
	house = h
	# SPEC v24: a plot record that arrived with baked room furniture (an old character copy / old save) is unpacked
	# into placed props by the host right after this rebuild.
	if Net.is_host() and get_parent() and get_parent().has_method("migrate_props"):
		for rd in h.get("rooms", {}).values():
			if rd is Dictionary and rd.has("furn"):
				get_parent().migrate_props.call_deferred(plot_id, true)
				break
	for r in rooms.values():
		r.queue_free()
	rooms.clear()
	_fade.clear()
	_geo_cache.clear()
	_glass_geoms = []
	_windows_lit = -1.0
	if house.is_empty(): return
	var c: Dictionary = ctx()
	for rid in house.get("rooms", {}):
		var rm: HouseRoom = HouseRoom.new()
		add_child(rm)
		rm.build(String(rid), house.rooms[rid], c)
		rooms[String(rid)] = rm
	if anim_rid != "" and rooms.has(anim_rid):
		rooms[anim_rid].play_build_anim()

func set_night(v: float) -> void:
	for r in rooms.values():
		r.set_night(v)

var _glass_geoms: Array = []
var _windows_lit := -1.0

func _under_porch_light(n: Node) -> bool:
	while n and n != self:
		if n.name == &"PorchLight": return true
		n = n.get_parent()
	return false

## P71: the outside window panes glow warm at night only while a lamp in this house is lit (instance uniform
## `lamps_on` of house.gdshader, so the shared glass material stays shared). Cheap to call every second.
func set_windows_lit(v: float) -> void:
	if is_equal_approx(v, _windows_lit) and _glass_geoms.all(func(g): return is_instance_valid(g)): return
	if _glass_geoms.is_empty() or not _glass_geoms.all(func(g): return is_instance_valid(g)):
		_glass_geoms = []
		var glass: Material = HouseKit.mat_glass
		for mi in find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null or _under_porch_light(m): continue   # the porch lantern stays lit
			for s in m.mesh.get_surface_count():
				if m.get_surface_override_material(s) == glass or m.mesh.surface_get_material(s) == glass:
					_glass_geoms.append(m)
					break
	_windows_lit = v
	for g in _glass_geoms:
		(g as GeometryInstance3D).set_instance_shader_parameter("lamps_on", v)

func contains(pos: Vector3, grow := 0.0) -> bool:
	for r in rooms.values():
		var a: AABB = r.interior_aabb().grow(grow)
		a.position.y -= 0.6
		a.size.y += 0.6
		if a.has_point(pos): return true
	return false

func front_room() -> HouseRoom:
	for r in rooms.values():
		if r.door: return r
	return null

func bodies() -> Array:
	var out := []
	for r in rooms.values():
		if r.body: out.append(r.body)
	return out

## Cut-away: when inside, roofs vanish and walls dither out above the stone base if the camera is outside
## them or they stand between the camera and the player.
func update_cutaway(delta: float, cam: Camera3D, focus: Vector3) -> void:
	if rooms.is_empty(): return
	var cpos := cam.global_position if cam else focus + Vector3(0, 8, 8)
	var cut: float = global_position.y + HouseKit.CUT_KEEP
	for rid in rooms:
		var rm: HouseRoom = rooms[rid]
		_step(rid + "/roof", 1.0 if inside else 0.0, delta, func(): return rm.roof_geoms(), -1000.0)
		# the ceiling only gets out of the way for a camera that looks down from above it
		var above: bool = cpos.y > rm.global_position.y + 3.3
		_step(rid + "/ceil", 1.0 if (inside and above) else 0.0, delta, func(): return rm.ceil_geoms(), -1000.0)
		var h: float = HouseKit.half(rm.size)
		for side in HouseKit.SIDES:
			var target := 0.0
			if inside:
				var sn: Node3D = rm.sides[side]
				var out: Vector3 = (sn.global_transform.basis * Vector3(0, 0, -1)).normalized()
				var wall_pt: Vector3 = rm.global_position + out * h
				var dc: float = (cpos - wall_pt).dot(out)
				var dp: float = (focus - wall_pt).dot(out)
				if dc > 0.0 or signf(dc) != signf(dp):
					target = 1.0
			_step(rid + "/" + side, target, delta, func(): return rm.side_geoms(side), cut)

func _step(key: String, target: float, delta: float, getter: Callable, cut: float) -> void:
	var cur: float = _fade.get(key, 0.0)
	if is_equal_approx(cur, target) and _fade.has(key): return
	cur = move_toward(cur, target, delta * FADE_SPEED)
	_fade[key] = cur
	if not _geo_cache.has(key): _geo_cache[key] = getter.call()
	var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cur < 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in _geo_cache[key]:
		if not is_instance_valid(g): continue
		g.set_instance_shader_parameter("fade", cur)
		g.set_instance_shader_parameter("cut_y", cut)
		g.cast_shadow = shadow
