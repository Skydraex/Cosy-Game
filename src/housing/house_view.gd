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
	var c: Vector3 = Layout.PLOTS[pid]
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
	for r in rooms.values():
		r.queue_free()
	rooms.clear()
	_fade.clear()
	_geo_cache.clear()
	if house.is_empty(): return
	var c := ctx()
	for rid in house.get("rooms", {}):
		var rm := HouseRoom.new()
		add_child(rm)
		rm.build(String(rid), house.rooms[rid], c)
		rooms[String(rid)] = rm
	if anim_rid != "" and rooms.has(anim_rid):
		rooms[anim_rid].play_build_anim()

func set_night(v: float) -> void:
	for r in rooms.values():
		r.set_night(v)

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

## Cut-away: when inside, roofs vanish and walls facing the camera dither out above the stone base.
func update_cutaway(delta: float, cam: Camera3D) -> void:
	if rooms.is_empty(): return
	var fwd := Vector3.FORWARD
	if cam:
		fwd = -cam.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var cut := global_position.y + HouseKit.CUT_KEEP
	for rid in rooms:
		var rm: HouseRoom = rooms[rid]
		_step(rid + "/roof", 1.0 if inside else 0.0, delta, func(): return rm.roof_geoms(), -1000.0)
		for side in HouseKit.SIDES:
			var target := 0.0
			if inside:
				var out: Vector3 = rm.sides[side].global_transform.basis * Vector3(0, 0, -1)
				if out.dot(-fwd) > 0.2: target = 1.0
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
