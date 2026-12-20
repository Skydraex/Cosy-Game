class_name HousingAttachMode
extends Node3D
## Local blueprint attach / remove mode (Palia-style snapping).
##   attach: a translucent ghost room snaps to the free doorway connector nearest the cursor and slides
##           along that wall to follow it.  [LMB] build  [R] which wall attaches  [T] style  [X] remove mode  [Esc] exit
##   remove: hover a room, [LMB] takes it down (refunds blueprint + materials) if the house stays connected.

const MAX_REACH := 26.0

var mgr: Node = null                  # HousingManager
var active := false
var mode := "attach"
var bp_id := ""
var size := 3
var rot := 0
var style := 0
var cursor := Vector3.ZERO
var cursor_override = null            # Vector3 for tests/automation
var cand: Dictionary = {}             # {pid, gx, gz, rot, style, door, valid, reason}
var hover_rid := ""
var _ghost: HouseRoom = null
var _ghost_sig := ""
var _decal: MeshInstance3D = null
var _mat_ok: ShaderMaterial
var _mat_bad: ShaderMaterial
var _hl_ok: StandardMaterial3D
var _hl_bad: StandardMaterial3D
var _busy := false
var _hint: Label = null

func _ready() -> void:
	name = "AttachMode"
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;
uniform vec4 tint : source_color;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.5 + 0.5 * sin(TIME * 4.0);
	ALBEDO = tint.rgb + vec3(f * 0.35);
	ALPHA = clamp(tint.a + f * 0.35 + pulse * 0.06, 0.0, 1.0);
}"""
	_mat_ok = ShaderMaterial.new()
	_mat_ok.shader = sh
	_mat_ok.set_shader_parameter("tint", Color(0.45, 1.0, 0.6, 0.28))
	_mat_bad = ShaderMaterial.new()
	_mat_bad.shader = sh
	_mat_bad.set_shader_parameter("tint", Color(1.0, 0.38, 0.32, 0.3))
	_hl_ok = _overlay(Color(0.9, 0.35, 0.25, 0.35))
	_hl_bad = _overlay(Color(0.6, 0.6, 0.6, 0.25))
	_decal = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	_decal.mesh = pm
	_decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decal.visible = false
	add_child(_decal)
	set_process(false)

func _overlay(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.render_priority = 2
	return m

# ------------------------------------------------------------------ enter / exit
func enter(id: String) -> bool:
	var bp: Dictionary = HouseKit.blueprint(id)
	if bp.is_empty(): return false
	if mgr.target_plot_id() < 0:
		Events.toast.emit("Go through the Home Gate first: your blueprints attach to your house on your home plot.", "warn")
		return false
	var was := active
	active = true
	mode = "attach"
	bp_id = id
	size = int(bp.size)
	style = mgr.default_style(mgr.target_plot_id())
	_ghost_sig = ""
	set_process(true)
	if not was: Events.build_mode_changed.emit(true)
	_update(1.0)
	return true

func enter_remove() -> bool:
	if mgr.target_plot_id() < 0: return false
	var was := active
	active = true
	mode = "remove"
	_clear_ghost()
	set_process(true)
	if not was: Events.build_mode_changed.emit(true)
	_update(1.0)
	return true

func exit() -> void:
	if not active: return
	active = false
	_clear_ghost()
	_set_hover("")
	_decal.visible = false
	set_process(false)
	_show_hint({})
	Events.build_mode_changed.emit(false)

func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_sig = ""

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if active: _update(delta)

func _update(_delta: float) -> void:
	if not active or (mode == "attach" and HouseKit.blueprint(bp_id).is_empty()):
		return
	cursor = _compute_cursor()
	if mode == "attach":
		cand = compute_candidate(cursor)
		_update_ghost()
	else:
		_set_hover(_room_under_cursor())
	_show_hint(_hint_data())

## Best attach placement for a cursor position (pure, also used by tests).
func compute_candidate(at: Vector3) -> Dictionary:
	var pid: int = mgr.target_plot_id()
	var out := {"pid": pid, "valid": false, "reason": "No free doorway nearby"}
	var view: HouseView = mgr.view(pid)
	if view == null or view.house.is_empty(): return out
	var origin: Vector3 = view.origin()
	var best: Dictionary = {}
	var best_d := INF
	for c in mgr.free_connectors(pid):
		var wp: Vector3 = origin + Vector3(c.mid.x, 0, c.mid.y) * HouseKit.U
		var d := Vector2(wp.x - at.x, wp.z - at.z).length()
		if d < best_d:
			best_d = d
			best = c
	if best.is_empty(): return out
	var o: Vector2i = best.out
	var mid: Vector2 = best.mid
	var choices := []
	for j in range(1, size - 1):
		var gx := 0
		var gz := 0
		if o.x != 0:
			gx = roundi(mid.x) if o.x > 0 else roundi(mid.x) - size
			gz = floori(mid.y) - j
		else:
			gz = roundi(mid.y) if o.y > 0 else roundi(mid.y) - size
			gx = floori(mid.x) - j
		choices.append(Vector2i(gx, gz))
	var bestc: Vector2i = choices[0]
	var bd := INF
	for ch in choices:
		var cc: Vector3 = origin + Vector3(ch.x + size * 0.5, 0, ch.y + size * 0.5) * HouseKit.U
		var d := Vector2(cc.x - at.x, cc.z - at.z).length()
		if d < bd:
			bd = d
			bestc = ch
	out = {"pid": pid, "gx": bestc.x, "gz": bestc.y, "rot": rot, "style": style, "size": size, "door": String(best.key)}
	var why: String = mgr.check_attach(pid, size, bestc.x, bestc.y, mgr.my_name())
	if why == "": why = _local_check()
	var me: Node3D = mgr.local_player()
	if why == "" and me and cursor_override == null:
		var cc2: Vector3 = origin + Vector3(bestc.x + size * 0.5, 0, bestc.y + size * 0.5) * HouseKit.U
		if me.global_position.distance_to(cc2) > MAX_REACH: why = "Too far away"
	out["valid"] = why == ""
	out["reason"] = why
	return out

func _local_check() -> String:
	if not Inventory.has(bp_id): return "You need a %s" % HouseKit.blueprint(bp_id).name
	var cost: Dictionary = HouseKit.blueprint(bp_id).cost
	for k in cost:
		if Inventory.count(k) < int(cost[k]): return "Not enough materials"
	return ""

func _update_ghost() -> void:
	if not cand.has("gx"):
		_clear_ghost()
		_decal.visible = false
		return
	var sig := "%d,%d,%d,%d,%d,%s" % [size, cand.gx, cand.gz, rot, style, cand.door]
	var view: HouseView = mgr.view(cand.pid)
	if sig != _ghost_sig:
		_clear_ghost()
		_ghost_sig = sig
		var d := {"size": size, "gx": cand.gx, "gz": cand.gz, "rot": rot, "style": style}
		_ghost = HouseRoom.new()
		add_child(_ghost)
		_ghost.build("ghost", d, view.ctx({"ghost": d}, [cand.door]).merged({"ghost": true}, true))
	_ghost.apply_ghost(_mat_ok if cand.valid else _mat_bad)
	var fp: Rect2 = _ghost.footprint()
	_decal.visible = true
	_decal.position = Vector3(fp.get_center().x, 0.06, fp.get_center().y)
	_decal.scale = Vector3(fp.size.x + 0.3, 1, fp.size.y + 0.3)
	_decal.material_override = _mat_ok if cand.valid else _mat_bad

func _room_under_cursor() -> String:
	var pid: int = mgr.target_plot_id()
	var view: HouseView = mgr.view(pid)
	if view == null: return ""
	for rid in view.rooms:
		if view.rooms[rid].footprint().has_point(Vector2(cursor.x, cursor.z)):
			return rid
	return ""

func _set_hover(rid: String) -> void:
	var view: HouseView = mgr.view(mgr.target_plot_id())
	if hover_rid != "" and view and view.rooms.has(hover_rid):
		view.rooms[hover_rid].set_overlay(null)
	hover_rid = rid
	if rid != "" and view and view.rooms.has(rid):
		var why: String = mgr.check_remove(mgr.target_plot_id(), rid, mgr.my_name())
		view.rooms[rid].set_overlay(_hl_ok if why == "" else _hl_bad)

# ------------------------------------------------------------------ cursor
func _compute_cursor() -> Vector3:
	if cursor_override != null: return cursor_override
	var me: Node3D = mgr.local_player()
	var cam := get_viewport().get_camera_3d()
	if cam:
		var vp := get_viewport()
		var sp: Vector2 = vp.get_mouse_position() if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else vp.get_visible_rect().size * 0.5
		var o := cam.project_ray_origin(sp)
		var d := cam.project_ray_normal(sp)
		if d.y < -0.02:
			var hit := o + d * (-o.y / d.y)
			if me == null: return hit
			var flat := Vector3(hit.x - me.global_position.x, 0, hit.z - me.global_position.z)
			if flat.length() <= MAX_REACH: return hit
			return me.global_position + flat.normalized() * MAX_REACH
	if me:
		var fwd := -me.global_transform.basis.z
		fwd.y = 0
		return me.global_position + fwd.normalized() * 6.0
	return Vector3.ZERO

# ------------------------------------------------------------------ actions
func cycle_rotation() -> void:
	rot = (rot + 1) % 4

func cycle_style() -> void:
	style = (style + 1) % HouseKit.STYLES.size()

func try_build() -> void:
	if _busy or mode != "attach": return
	_update(1.0)
	if not cand.get("valid", false):
		Events.toast.emit(String(cand.get("reason", "Can't build there")), "warn")
		HouseFx.sound("fail")
		return
	_busy = true
	var c: Dictionary = cand.duplicate()
	var centre: Vector3 = _ghost.global_position if _ghost else cursor
	await mgr.swing_hammer(centre)
	mgr.request_attach(c.pid, bp_id, c.gx, c.gz, c.rot, c.style, c.door)
	_busy = false
	if active and not Inventory.has(bp_id):
		exit()

func try_remove() -> void:
	if _busy or hover_rid == "": return
	var why: String = mgr.check_remove(mgr.target_plot_id(), hover_rid, mgr.my_name())
	if why != "":
		Events.toast.emit(why, "warn")
		return
	_busy = true
	var rid := hover_rid
	var view: HouseView = mgr.view(mgr.target_plot_id())
	await mgr.swing_hammer(view.rooms[rid].global_position if view and view.rooms.has(rid) else cursor)
	_set_hover("")
	mgr.request_remove(mgr.target_plot_id(), rid)
	_busy = false

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if not active or mgr.ui_blocking(): return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if mode == "attach": try_build()
			else: try_remove()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			exit()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_R and mode == "attach":
			cycle_rotation()
		elif k == KEY_T and mode == "attach":
			cycle_style()
		elif k == KEY_X:
			if mode == "attach": enter_remove()
			elif bp_id != "" and Inventory.has(bp_id): enter(bp_id)
			else: exit()
		elif k == KEY_Z:
			Events.toast.emit("Rooms always snap to doorways.", "info")
		elif k == KEY_ESCAPE or k == KEY_B:
			exit()
		else:
			return
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ hint (Farm overlay when present)
func _hint_data() -> Dictionary:
	if mode == "remove":
		var status := "Aim at a room you built"
		if hover_rid != "":
			var why: String = mgr.check_remove(mgr.target_plot_id(), hover_rid, mgr.my_name())
			status = why if why != "" else "Take down this room (refunds blueprint + materials)"
		return {"title": "Remove a Room", "cost": "", "status": status, "keys": "[LMB] Remove   [X] Back to building   [Esc] Exit",
			"valid": hover_rid != "" and mgr.check_remove(mgr.target_plot_id(), hover_rid, mgr.my_name()) == ""}
	var bp: Dictionary = HouseKit.blueprint(bp_id)
	var lines := ["Blueprint %d" % Inventory.count(bp_id)]
	for k in bp.cost:
		lines.append("%s %d/%d" % [ItemDB.display_name(k), Inventory.count(k), int(bp.cost[k])])
	return {"title": "%s — %s" % [bp.name, HouseKit.style(style).name], "cost": "   ".join(lines),
		"status": String(cand.get("reason", "")) if not cand.get("valid", false) else "Ready to build",
		"keys": "[LMB] Build   [R] Turn   [T] Style   [X] Remove mode   [Esc] Exit", "valid": cand.get("valid", false)}

func _show_hint(d: Dictionary) -> void:
	var farm: Node = mgr.farm()
	var ov = farm.get("overlay") if farm else null
	if ov and ov.has_method("show_build_hint"):
		if d.is_empty(): ov.hide_build_hint()
		else: ov.show_build_hint(d)
		return
	if _hint == null:
		var cl := CanvasLayer.new()
		cl.layer = 5
		add_child(cl)
		_hint = Label.new()
		_hint.anchor_left = 0.5
		_hint.anchor_right = 0.5
		_hint.anchor_top = 1.0
		_hint.anchor_bottom = 1.0
		_hint.offset_top = -170
		_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.05))
		_hint.add_theme_constant_override("outline_size", 6)
		cl.add_child(_hint)
	_hint.visible = not d.is_empty()
	if not d.is_empty():
		_hint.text = "%s\n%s\n%s\n%s" % [d.title, d.cost, d.status, d.keys]
