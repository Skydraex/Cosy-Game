class_name BuildMode
extends Node3D
## Local build mode: translucent ghost snapped to a 0.5 m grid on your plot.
##   LMB place · R rotate 90° · wheel fine-rotate 15° · X / RMB pick up hovered object · Esc / B exit
## bid == "" means "move / remove" mode (no ghost; picking something up lets you place it again).

const SNAP := 0.5
const FINE_ROT := 15.0
const MAX_REACH := 14.0

var farm: FarmManager = null
var active := false
var bid := ""
var from_item := false
var rot := 0.0                 # degrees
var cursor := Vector3.ZERO     # snapped placement point
var cursor_override = null     # Vector3: tests/automation can drive the cursor
var valid := false
var reason := ""
var hover: FarmBuilding = null
var _ghost: Node3D = null
var _ghost_pos := Vector3.ZERO
var _decal: MeshInstance3D = null
var _busy := false
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D
var _decal_mat: ShaderMaterial

func _ready() -> void:
	name = "BuildMode"
	_mat_ok = _ghost_mat(Color(0.45, 1.0, 0.55, 0.45))
	_mat_bad = _ghost_mat(Color(1.0, 0.35, 0.3, 0.45))
	_decal = MeshInstance3D.new()
	_decal.name = "FootprintDecal"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	_decal.mesh = pm
	_decal_mat = ShaderMaterial.new()
	_decal_mat.shader = load("res://src/farm/tile_highlight.gdshader")
	_decal.material_override = _decal_mat
	_decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decal.visible = false
	add_child(_decal)
	set_process(false)

func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	return m

# ---------------------------------------------------------------- enter / exit
func enter(id: String, use_item: bool) -> bool:
	if id != "" and not BuildCatalogue.has(id):
		return false
	if farm.my_plot_id() == -1:
		Events.toast.emit("Claim a farm plot first — look for a \"For claim\" sign.", "warn")
		return false
	var was_active := active
	active = true
	bid = id
	from_item = use_item
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if bid != "":
		_ghost = FarmModels.building(bid)
		_ghost.name = "Ghost"
		add_child(_ghost)
		_apply_ghost_mat(_ghost, _mat_ok)
		_ghost_pos = _compute_cursor()
		_ghost.position = _ghost_pos
	_decal.visible = bid != ""
	set_process(true)
	if not was_active:
		Events.build_mode_changed.emit(true)
	_update()
	return true

func exit() -> void:
	if not active: return
	active = false
	bid = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_decal.visible = false
	_set_hover(null)
	set_process(false)
	farm.overlay.hide_build_hint()
	Events.build_mode_changed.emit(false)

func _apply_ghost_mat(n: Node, m: Material) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_override = m
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_apply_ghost_mat(c, m)

# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
	if not active: return
	_update(delta)
	if from_item and bid != "" and not _busy and not Inventory.has(bid):
		# placed the last one from the bag
		if BuildCatalogue.has(bid) and _can_afford_materials():
			from_item = false
		else:
			exit()

func _update(delta := 1.0) -> void:
	cursor = _compute_cursor()
	if bid != "":
		var e := BuildCatalogue.get_entry(bid)
		if e.get("fence", false):
			cursor = _snap_fence(cursor)
		if int(e.get("soil", 0)) > 0:
			cursor = _snap_tile(cursor)
			rot = 0.0
		_ghost_pos = _ghost_pos.lerp(cursor, clampf(delta * 18.0, 0.0, 1.0)) if _ghost_pos.distance_to(cursor) < 6.0 else cursor
		_ghost.position = _ghost_pos
		_ghost.rotation.y = deg_to_rad(rot)
		reason = _check()
		valid = reason == ""
		_apply_ghost_mat(_ghost, _mat_ok if valid else _mat_bad)
		var lr := FarmModels.footprint_local(bid)
		var fp := lr.size
		var lc := lr.get_center()
		_decal.position = cursor + Basis(Vector3.UP, deg_to_rad(rot)) * Vector3(lc.x, 0, lc.y) + Vector3(0, 0.04, 0)
		_decal.rotation.y = deg_to_rad(rot)
		_decal.scale = Vector3(fp.x, 1, fp.y)
		_decal_mat.set_shader_parameter("tint", Color(0.55, 1.0, 0.6, 0.9) if valid else Color(1.0, 0.4, 0.35, 0.9))
		_decal_mat.set_shader_parameter("size", fp)
	_set_hover(_find_hover())
	farm.overlay.show_build_hint(_hint_text())

func _check() -> String:
	var e := BuildCatalogue.get_entry(bid)
	if Skills.level("building") < int(e.get("level", 1)):
		return "Needs Building level %d" % int(e.level)
	if from_item:
		if not Inventory.has(bid): return "You don't have one"
	elif e.get("item_only", false):
		return "Buy a %s at the shop first" % e.name
	elif not _can_afford_materials():
		return "Not enough materials"
	var me := farm.local_player()
	if me and cursor_override == null and me.global_position.distance_to(cursor) > MAX_REACH:
		return "Too far away"
	return farm.check_place(farm.my_plot_id(), bid, cursor, rot, farm.my_name())

func _can_afford_materials() -> bool:
	var e := BuildCatalogue.get_entry(bid)
	for k in e.get("cost", {}):
		if Inventory.count(k) < int(e.cost[k]): return false
	return true

func _compute_cursor() -> Vector3:
	var p: Vector3
	if cursor_override != null:
		p = cursor_override
	else:
		p = _ray_point()
	return Vector3(snappedf(p.x, SNAP), 0.0, snappedf(p.z, SNAP))

func _ray_point() -> Vector3:
	var me := farm.local_player()
	var cam := get_viewport().get_camera_3d()
	var fp := FarmModels.footprint_m(bid) if bid != "" else Vector2.ONE
	var reach := maxf(fp.x, fp.y) * 0.5 + 1.6
	if cam:
		var vp := get_viewport()
		var sp: Vector2 = vp.get_mouse_position() if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else vp.get_visible_rect().size * 0.5
		var o := cam.project_ray_origin(sp)
		var d := cam.project_ray_normal(sp)
		if d.y < -0.02:
			var t := -o.y / d.y
			var hit := o + d * t
			if me == null: return hit
			var flat := Vector3(hit.x - me.global_position.x, 0, hit.z - me.global_position.z)
			var dist := flat.length()
			var lo := reach
			if dist >= lo and dist <= MAX_REACH - 1.0:
				return hit
			if dist > 0.01:
				return me.global_position + flat / dist * clampf(dist, lo, MAX_REACH - 1.0)
	if me:
		var fwd := -me.global_transform.basis.z
		fwd.y = 0
		return me.global_position + fwd.normalized() * reach
	var pid: int = farm.my_plot_id()
	return Layout.PLOTS[maxi(pid, 0)]

## Soil beds sit exactly on the 2 m farm tile grid (centre on a tile centre).
func _snap_tile(p: Vector3) -> Vector3:
	var pid: int = farm.my_plot_id()
	if pid < 0: return p
	var t := Layout.tile_at(pid, p)
	var n := int(BuildCatalogue.get_entry(bid).get("soil", 1))
	var lo := n / 2
	t.x = clampi(t.x, lo, int(Layout.PLOT_SIZE / Layout.TILE) - 1 - (n - 1 - lo))
	t.y = clampi(t.y, lo, int(Layout.PLOT_SIZE / Layout.TILE) - 1 - (n - 1 - lo))
	return Layout.tile_center(pid, t.x, t.y)

## Pull a fence ghost so one of its ends meets a nearby fence end.
func _snap_fence(p: Vector3) -> Vector3:
	var pid: int = farm.my_plot_id()
	if pid < 0: return p
	var mine := FarmBuilding.fence_endpoints(bid, p, deg_to_rad(rot))
	var best := 0.9
	var shift := Vector3.ZERO
	for b in farm.plot_nodes[pid].buildings.values():
		if not b.is_fence(): continue
		for e in b.endpoints():
			for m in mine:
				var dd: float = Vector2(e.x - m.x, e.z - m.z).length()
				if dd < best:
					best = dd
					shift = Vector3(e.x - m.x, 0, e.z - m.z)
	return p + shift

func _find_hover() -> FarmBuilding:
	var pid: int = farm.my_plot_id()
	if pid < 0: return null
	var best: FarmBuilding = null
	var best_area := INF
	var pt := Vector2(cursor.x, cursor.z)
	for b in farm.plot_nodes[pid].buildings.values():
		var r: Rect2 = farm.building_rect(b.bid, b.global_position, rad_to_deg(b.rotation.y)).grow(0.25)
		if r.has_point(pt):
			var area := r.get_area()
			if area < best_area:
				best_area = area
				best = b
	# in placement mode only highlight what the ghost is actually blocked by
	if bid != "" and valid:
		return null
	return best

func _set_hover(b: FarmBuilding) -> void:
	if b == hover: return
	if is_instance_valid(hover): hover.set_highlight(false)
	hover = b
	if is_instance_valid(hover): hover.set_highlight(true)

func _hint_text() -> Dictionary:
	var lines := []
	var title := "Move / Remove"
	var status := ""
	if bid != "":
		var e := BuildCatalogue.get_entry(bid)
		title = e.name
		if from_item or e.get("item_only", false):
			lines.append("From your bag (x%d)" % Inventory.count(bid))
		else:
			for k in e.cost:
				var have := Inventory.count(k)
				lines.append("%s %d/%d" % [ItemDB.display_name(k), have, int(e.cost[k])])
		status = reason
	var keys := "[LMB] Place   [R] Rotate   [Wheel] Fine rotate   [X/RMB] Pick up   [Esc] Exit" if bid != "" \
		else "Aim at something you built:   [X/RMB] Pick up & move   [Esc] Exit"
	if hover and bid == "":
		status = "Pick up %s" % hover.entry.get("name", hover.bid)
	return {"title": title, "cost": "   ".join(lines), "status": status, "keys": keys, "valid": valid or bid == ""}

# ---------------------------------------------------------------- actions
func rotate_by(deg: float) -> void:
	if bid != "" and int(BuildCatalogue.get_entry(bid).get("soil", 0)) > 0: return
	rot = fposmod(rot + deg, 360.0)

## Reusable ghost look for other teams (e.g. Housing): tints every mesh under `n` green/red.
static func style_ghost(n: Node, ok: bool) -> void:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	m.albedo_color = Color(0.45, 1.0, 0.55, 0.45) if ok else Color(1.0, 0.35, 0.3, 0.45)
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_override = m
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stack.append_array(c.get_children())

func try_place() -> void:
	if _busy or bid == "": return
	_update(1.0)
	if not valid:
		Events.toast.emit(reason, "warn")
		return
	_busy = true
	var place_at := cursor
	var place_rot := rot
	var place_bid := bid
	var use_item := from_item
	var me := farm.local_player()
	if me and me.has_method("play_tool_swing") and me.has_signal("tool_impact"):
		var fired := [false]
		var hit := func(_a = null, _b = null):
			if not fired[0]:
				fired[0] = true
				farm.place_building(farm.my_plot_id(), place_bid, place_at, place_rot, use_item)
		me.connect("tool_impact", hit, CONNECT_ONE_SHOT)
		await me.play_tool_swing("hammer", place_at)
		if not fired[0]:
			if me.is_connected("tool_impact", hit): me.disconnect("tool_impact", hit)
			hit.call()
	elif me and me.has_method("play_action"):
		me.face_towards(place_at)
		var done := [false]
		var f := func():
			await me.play_action("1H_Melee_Attack_Chop", -1, farm.tool_model("hammer"))
			done[0] = true
		f.call()
		await get_tree().create_timer(0.4).timeout
		farm.place_building(farm.my_plot_id(), place_bid, place_at, place_rot, use_item)
		var t := 0.0
		while not done[0] and t < 3.0:
			await get_tree().process_frame
			t += get_process_delta_time()
	else:
		farm.place_building(farm.my_plot_id(), place_bid, place_at, place_rot, use_item)
		await get_tree().process_frame
	_busy = false

func try_remove() -> void:
	if _busy: return
	var target := hover
	if target == null:
		# placement mode with a valid ghost: still allow picking up what's under the cursor
		var pid: int = farm.my_plot_id()
		var pt := Vector2(cursor.x, cursor.z)
		if pid >= 0:
			for b in farm.plot_nodes[pid].buildings.values():
				if farm.building_rect(b.bid, b.global_position, rad_to_deg(b.rotation.y)).grow(0.25).has_point(pt):
					target = b
					break
	if target == null: return
	var move_after := bid == ""
	var picked: String = target.bid
	farm.remove_building(target.plot_id, target.uid)
	if move_after:
		# "move": immediately carry it as a ghost (placed from the bag)
		rot = rad_to_deg(target.rotation.y)
		await get_tree().create_timer(0.15).timeout
		if active and bid == "":
			enter(picked, true)

# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if not active or farm.ui_blocking(): return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				try_place()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				try_remove()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP:
				if bid != "":
					rotate_by(FINE_ROT)
					get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_DOWN:
				if bid != "":
					rotate_by(-FINE_ROT)
					get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("rotate_build"):
			rotate_by(90.0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("build_remove"):
			try_remove()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE or event.is_action_pressed("build_mode"):
			exit()
			get_viewport().set_input_as_handled()
