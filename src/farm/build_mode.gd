class_name BuildMode
extends Node3D
## Local build mode: translucent ghost snapped to a 0.5 m grid on your plot.
## LMB place · R rotate 90° · wheel rotate (15° grid / 5° free, Shift = 1°) · Z grid <-> free placement ·
## move mode: LMB carries the hovered object, LMB again drops it · X / RMB pick up · Esc cancel / exit.
## Works on your own plot and on friends' plots where the owner granted place / move / remove (SPEC v7).
## (B belongs to the UI build menu.)
## bid == "" means "move / remove" mode (no ghost; picking something up lets you place it again).

const SNAP := 0.5
const FINE_ROT := 15.0
const FREE_ROT := 5.0
const SHIFT_ROT := 1.0

## Z: free placement (no grid). Remembered for the session (static).
static var free_mode := false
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
var target_pid := -1           # plot the cursor is on (where we place / move / remove)
var carry_uid := ""            # moving an existing object
var _carry_node: FarmBuilding = null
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
	var here := _standing_pid()
	if farm.my_plot_id() == -1 and here == -1:
		Events.toast.emit("Go through the Home Gate first: you build on your home plot.", "warn")
		return false
	if here >= 0: target_pid = here
	elif target_pid < 0: target_pid = farm.my_plot_id()
	_end_carry(false)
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

## Plot the local player stands on, if they may build there (owner or place/move/remove granted), else -1.
func _standing_pid() -> int:
	var me := farm.local_player()
	if me == null: return -1
	var pid := FarmManager.plot_at(me.global_position)
	if pid < 0: return -1
	var who := farm.my_name()
	for a in ["place", "move", "remove"]:
		if farm.can(pid, who, a): return pid
	return -1

func exit() -> void:
	if not active: return
	_end_carry(false)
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
	if from_item and bid != "" and not _busy and BuildCatalogue.owned(bid) <= 0:
		# placed the last one from the bag
		if BuildCatalogue.has(bid) and not BuildCatalogue.get_entry(bid).get("item_only", false) and _can_afford_materials():
			from_item = false
		else:
			exit()

func _update(delta := 1.0) -> void:
	cursor = _compute_cursor()
	var under := FarmManager.plot_at(cursor)
	if under >= 0: target_pid = under
	if target_pid < 0: target_pid = farm.my_plot_id()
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
	if carry_uid != "":
		return farm.check_place(target_pid, bid, cursor, rot, farm.my_name(), carry_uid, "move")
	if Skills.level("building") < int(e.get("level", 1)):
		return "Needs Building level %d" % int(e.level)
	if from_item:
		if BuildCatalogue.owned(bid) <= 0: return "You don't have one"
	elif e.get("item_only", false):
		return BuildCatalogue.need_item_text(bid)
	elif not _can_afford_materials():
		return "Not enough materials"
	var me := farm.local_player()
	if me and cursor_override == null and me.global_position.distance_to(cursor) > MAX_REACH:
		return "Too far away"
	return farm.check_place(target_pid, bid, cursor, rot, farm.my_name())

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
	if free_mode: return Vector3(p.x, 0.0, p.z)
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
	var pid: int = target_pid
	return FarmManager.plot_center(maxi(pid, 0))

## Soil beds sit exactly on the 2 m farm tile grid (centre on a tile centre).
func _snap_tile(p: Vector3) -> Vector3:
	var pid: int = target_pid
	if pid < 0: return p
	var t := FarmManager.tile_at(pid, p)
	var n := int(BuildCatalogue.get_entry(bid).get("soil", 1))
	var lo := n / 2
	t.x = clampi(t.x, lo, int(Layout.PLOT_SIZE / Layout.TILE) - 1 - (n - 1 - lo))
	t.y = clampi(t.y, lo, int(Layout.PLOT_SIZE / Layout.TILE) - 1 - (n - 1 - lo))
	return FarmManager.tile_center(pid, t.x, t.y)

## Pull a fence ghost so one of its ends meets a nearby fence end.
func _snap_fence(p: Vector3) -> Vector3:
	var pid: int = target_pid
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
	var pid: int = target_pid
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
			lines.append("From your things (x%d)" % BuildCatalogue.owned(bid))   # bag + Decor Storage (SPEC v24)
		else:
			for k in e.cost:
				var have := Inventory.count(k)
				lines.append("%s %d/%d" % [ItemDB.display_name(k), have, int(e.cost[k])])
		status = reason
	if carry_uid != "":
		title = "Moving %s" % BuildCatalogue.get_entry(bid).get("name", bid)
		lines = []
	var soil := bid != "" and int(BuildCatalogue.get_entry(bid).get("soil", 0)) > 0
	var mode := "Grid: ON" if not free_mode else "Free placement"
	if soil: mode = "Farm grid (soil beds always snap to tiles)"
	var keys := ""
	if bid != "":
		keys = ("[LMB] Drop   " if carry_uid != "" else "[LMB] Place   ") + "[R] Rotate   [Wheel] Rotate (Shift: fine)   [Z] Grid/Free   [X/RMB] Pick up   [Esc] " + ("Cancel" if carry_uid != "" else "Exit")
	else:
		keys = "[LMB] Move   [X/RMB] Pick up   [Z] Grid/Free   [Esc] Exit"
	if hover and bid == "":
		status = "%s" % hover.entry.get("name", hover.bid)
	if target_pid >= 0 and farm.plot_owner(target_pid) != farm.my_name() and farm.plot_owner(target_pid) != "":
		title += "  ·  %s's farm" % farm.plot_owner(target_pid)
	return {"title": title, "cost": "   ".join(lines), "status": status, "keys": keys, "valid": valid or bid == "", "mode": mode, "free": free_mode and not soil}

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

## Place a new object, or drop the carried one (move request).
func _commit(place_bid: String, at: Vector3, r: float, use_item: bool) -> void:
	if carry_uid != "":
		farm.move_building(target_pid, carry_uid, at, r)
		_end_carry(true)
	else:
		farm.place_building(target_pid, place_bid, at, r, use_item)

## Start carrying an existing object (move mode).
func start_carry(b: FarmBuilding) -> void:
	if b == null: return
	if not farm.can(b.plot_id, farm.my_name(), "move"):
		Events.toast.emit("%s hasn't let you move things here." % farm.plot_owner(b.plot_id), "warn")
		return
	carry_uid = b.uid
	_carry_node = b
	target_pid = b.plot_id
	rot = rad_to_deg(b.rotation.y)
	b.visible = false
	bid = b.bid
	from_item = false
	if _ghost: _ghost.queue_free()
	_ghost = FarmModels.building(bid)
	_ghost.name = "Ghost"
	add_child(_ghost)
	_apply_ghost_mat(_ghost, _mat_ok)
	_ghost_pos = b.global_position
	_ghost.position = _ghost_pos
	_decal.visible = true

## Stop carrying; `committed` = a move request was sent (the host's apply rebuilds the node).
func _end_carry(committed: bool) -> void:
	if carry_uid == "": return
	if is_instance_valid(_carry_node) and not committed: _carry_node.visible = true
	carry_uid = ""
	_carry_node = null
	bid = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_decal.visible = false

func toggle_free() -> void:
	free_mode = not free_mode
	Events.toast.emit("Free placement — no grid" if free_mode else "Grid snap on", "info")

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
				_commit(place_bid, place_at, place_rot, use_item)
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
		_commit(place_bid, place_at, place_rot, use_item)
		var t := 0.0
		while not done[0] and t < 3.0:
			await get_tree().process_frame
			t += get_process_delta_time()
	else:
		_commit(place_bid, place_at, place_rot, use_item)
		await get_tree().process_frame
	_busy = false

func try_remove() -> void:
	if _busy: return
	var target := hover
	if target == null:
		# placement mode with a valid ghost: still allow picking up what's under the cursor
		var pid: int = target_pid
		var pt := Vector2(cursor.x, cursor.z)
		if pid >= 0:
			for b in farm.plot_nodes[pid].buildings.values():
				if farm.building_rect(b.bid, b.global_position, rad_to_deg(b.rotation.y)).grow(0.25).has_point(pt):
					target = b
					break
	if target == null: return
	farm.remove_building(target.plot_id, target.uid)

# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if not active or farm.ui_blocking(): return
	if event is InputEventMouseButton and event.pressed:
		var step := (SHIFT_ROT if event.shift_pressed else (FREE_ROT if free_mode else FINE_ROT))
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if bid == "" and hover: start_carry(hover)
				else: try_place()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				try_remove()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP:
				if bid != "":
					rotate_by(step)
					get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_DOWN:
				if bid != "":
					rotate_by(-step)
					get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("rotate_build"):
			rotate_by(90.0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("build_remove"):
			try_remove()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("build_free"):
			toggle_free()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if carry_uid != "": _end_carry(false)
			else: exit()
			get_viewport().set_input_as_handled()
