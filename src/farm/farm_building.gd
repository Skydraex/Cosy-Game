class_name FarmBuilding
extends Node3D
## A placed buildable on a plot: model + collision + optional use (sleep, chest, crafting, sit, light).

var farm: FarmManager = null
var plot_id := -1
var uid := ""
var bid := ""
var entry: Dictionary = {}
var data: Dictionary = {}
var model: Node3D = null
var _light: OmniLight3D = null
var _aabb := AABB()
var _highlight := false

static var _hl_mat: StandardMaterial3D = null

func setup(f: FarmManager, pid: int, id: String, d: Dictionary) -> void:
	farm = f
	plot_id = pid
	uid = id
	data = d
	bid = String(d.get("id", ""))
	entry = BuildCatalogue.get_entry(bid)
	name = "B_" + uid
	position = Vector3(float(d.get("x", 0.0)), 0.0, float(d.get("z", 0.0)))
	# indoor furniture stands on the house floor (Housing: floor at y = 0.2)
	var housing := f.get_node_or_null("../Housing")
	if entry.get("category", "") == "furniture" and housing and housing.has_method("is_inside") and housing.is_inside(position):
		position.y = float(housing.floor_height(position)) if housing.has_method("floor_height") else 0.2
	rotation.y = deg_to_rad(float(d.get("rot", 0.0)))
	model = FarmModels.building(bid)
	add_child(model)
	_aabb = FarmModels.aabb_of(model)
	if entry.get("collide", true) and _aabb.size.y > 0.2:
		var body := StaticBody3D.new()
		body.name = "Body"
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var shrink := 0.9 if entry.get("category", "") == "building" and _aabb.size.x > 3.0 else 1.0
		box.size = Vector3(maxf(0.2, _aabb.size.x * shrink), _aabb.size.y, maxf(0.2, _aabb.size.z * shrink))
		cs.shape = box
		cs.position = _aabb.get_center()
		body.add_child(cs)
		add_child(body)
	if String(entry.get("use", "")) != "":
		add_to_group("interactable")
	if bid == "lamp_post" or bid == "lamp" or bid == "hearth_lantern":
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.78, 0.48)
		_light.light_energy = 1.6
		_light.omni_range = 8.0
		_light.shadow_enabled = false
		_light.position = Vector3(_aabb.get_center().x, _aabb.end.y - 0.35, _aabb.get_center().z)
		add_child(_light)
		update_light()

func is_fence() -> bool:
	return bool(entry.get("fence", false))

## World-space end points of a fence piece (along local X).
func endpoints() -> Array:
	return FarmBuilding.fence_endpoints(bid, global_position, rotation.y)

static func fence_endpoints(id: String, pos: Vector3, rot_y: float) -> Array:
	var a := FarmModels.building_aabb(id)
	var half := a.size.x * 0.5 - minf(0.1, a.size.z * 0.5)  # posts of neighbours overlap
	var dir := Vector3(cos(rot_y), 0, -sin(rot_y))
	var c := pos + dir * a.get_center().x
	return [c - dir * half, c + dir * half]

func pop_in() -> void:
	model.scale = Vector3(0.2, 0.05, 0.2)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(1.08, 1.12, 1.08), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var r := maxf(0.8, maxf(_aabb.size.x, _aabb.size.z) * 0.55)
	FarmFx.dust(get_parent(), global_position, r)

func pop_out() -> void:
	remove_from_group("interactable")
	FarmFx.dust(get_parent(), global_position, maxf(0.6, maxf(_aabb.size.x, _aabb.size.z) * 0.4))
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(0.05, 0.05, 0.05), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

func set_highlight(on: bool) -> void:
	if on == _highlight: return
	_highlight = on
	if _hl_mat == null:
		_hl_mat = StandardMaterial3D.new()
		_hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hl_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_hl_mat.albedo_color = Color(0.45, 0.32, 0.08)
		_hl_mat.render_priority = 2
	CropTile._set_overlay(model, _hl_mat if on else null)

func update_light() -> void:
	if _light == null: return
	var h := GameState.hour_float()
	_light.visible = h >= 18.5 or h < 6.0

func local_aabb() -> AABB:
	return _aabb

## Floor point beside a bed's long side (+X), for the hv/bed_* clips (head towards the player's left).
func bed_side_point() -> Vector3:
	return global_transform * Vector3(_aabb.end.x + 0.3, 0, _aabb.get_center().z)

## Floor point in front of a seat (+Z), for hv/sit_bench_* (player stands with their back to it).
func seat_front_point() -> Vector3:
	return global_transform * Vector3(_aabb.get_center().x, 0, _aabb.end.z + 0.05)

# ---------------------------------------------------------------- interactable contract
func get_interact_text(player) -> String:
	if farm == null: return ""
	var who: String = farm.name_of(player)
	match String(entry.get("use", "")):
		"sleep":
			return "Sleep" if farm.is_bedtime() else ""
		"chest":
			return "Open Chest" if farm.can_help(plot_id, who) else ""
		"workbench":
			return "Use Workbench" if farm.can_help(plot_id, who) else ""
		"cooking":
			return "Cook" if farm.can_help(plot_id, who) else ""
		"sit":
			return "Sit"
		"well":
			return "Refill Watering Can" if farm.water_capacity() != 0 else ""
	return ""

func interact(player) -> void:
	if farm == null: return
	match String(entry.get("use", "")):
		"sleep":
			await farm.sleep_with(player, self)
		"chest":
			Events.open_panel.emit("chest", {"chest_uid": uid, "plot_id": plot_id})
		"workbench":
			Events.open_panel.emit("crafting", {"station": "workbench"})
		"cooking":
			Events.open_panel.emit("crafting", {"station": "cooking"})
		"well":
			await farm.refill_with(player)
		"sit":
			await farm.sit_with(player, self)

func get_interact_position() -> Vector3:
	if String(entry.get("use", "")) == "sleep" and entry.get("category", "") == "building":
		# front door: KayKit houses have their door on the +Z side
		var fwd := global_transform.basis.z.normalized()
		return global_position + fwd * (_aabb.end.z + 0.4)
	return global_transform * _aabb.get_center() * Vector3(1, 0, 1) + Vector3(0, global_position.y, 0)

func interact_radius() -> float:
	if entry.get("category", "") == "building" and _aabb.size.x > 3.0:
		return 3.2
	return maxf(2.4, maxf(_aabb.size.x, _aabb.size.z) * 0.5 + 1.2)
