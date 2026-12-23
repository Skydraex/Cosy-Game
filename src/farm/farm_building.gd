class_name FarmBuilding
extends Node3D
## A placed buildable on a plot: model + collision + optional use (bed to lie on, chest, crafting, sit, light).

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
var _shows_root: Node3D = null
var _show_nodes: Array = []   # [{node, base: Vector3, cell: float, phase: float}]
var _t := 0.0

static var _hl_mat: StandardMaterial3D = null

func setup(f: FarmManager, pid: int, id: String, d: Dictionary) -> void:
	set_process(false)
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
		if housing.has_method("surface_top"): position.y += float(housing.surface_top(pid, position, bid))   # v24 table tops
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
		if entry.get("category", "") == "furniture" and box.size.y < 1.4:
			# Housing v24 wall-slide test: low furniture (bedside table, bed, chairs) must not be a step the player climbs onto
			box.size.y = 1.4
			cs.position.y = _aabb.position.y + 0.7
		body.add_child(cs)
		add_child(body)
	if String(entry.get("use", "")) != "" or String(entry.get("display", "")) != "":
		add_to_group("interactable")
	if String(entry.get("display", "")) != "":
		_shows_root = Node3D.new()
		_shows_root.name = "Shows"
		add_child(_shows_root)
		refresh_display()
	if String(entry.get("display", "")) in ["fish", "bug"] and FarmModels.exists(String(entry.get("model", ""))):
		_add_glass(String(entry.display))
	if bid == "lamp_post" or bid == "lamp" or bid == "hearth_lantern" or bool(entry.get("glow_at_night", false)):
		# P71 (Housing): cosy ambient pools, not floodlights. ~3.5 m indoors / 5 m outdoors, soft falloff, warm, modest
		# energy; soft shadows only on High+; E toggles it (state "lit" in the building data, saved + synced by Housing).
		var indoor := String(entry.get("category", "")) == "furniture"
		_candle = model.find_child("Flame", true, false) != null and model.find_child("Bulb", true, false) == null
		_light = OmniLight3D.new()
		_light.name = "LampLight"
		_light.light_color = Color(1.0, 0.66, 0.36) if _candle else Color(1.0, 0.72, 0.44)
		# AD r85: each lamp makes a real warm pool that falls off into cool corners; candles are smaller and flicker
		_lit_energy = (1.4 if _candle else 2.8) if indoor else 1.4
		_light.light_energy = _lit_energy
		_light.omni_range = (2.6 if _candle else 4.2) if indoor else 5.0
		_light.omni_attenuation = 1.25
		_light.light_size = 0.12
		var rd := get_node_or_null("/root/RenderDirector") if is_inside_tree() else (Engine.get_main_loop() as SceneTree).root.get_node_or_null("RenderDirector")
		_light.shadow_enabled = rd != null and int(rd.get("preset")) >= 2   # RenderQuality.HIGH and up
		if rd and rd.has_signal("preset_changed"):
			rd.preset_changed.connect(_on_render_preset)   # follows a quality change live (freed with this node)
		_light.position = Vector3(_aabb.get_center().x, _aabb.end.y - 0.35, _aabb.get_center().z)
		add_child(_light)
		update_light()
		add_to_group("interactable")

## Art's displays have no glass (no alpha in their pipeline): add a soft glass front / water tint in code.
func _add_glass(kind: String) -> void:
	var a := _aabb
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.8, 0.95, 0.18) if kind == "fish" else Color(0.88, 0.96, 0.9, 0.12)
	m.roughness = 0.05
	m.metallic_specular = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := MeshInstance3D.new()
	g.name = "Glass"
	var bm := BoxMesh.new()
	var floor_y := a.position.y + 0.5
	var top_y := minf(a.end.y - 0.05, 1.25) if kind == "fish" else a.end.y - 0.1
	bm.size = Vector3(a.size.x * 0.92, maxf(0.2, top_y - floor_y), a.size.z * 0.85)
	g.mesh = bm
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = Vector3(a.get_center().x, (floor_y + top_y) * 0.5, a.get_center().z)
	add_child(g)

## Rebuild the one-of-each item models shown in a collector display.
func refresh_display() -> void:
	if _shows_root == null: return
	for c in _shows_root.get_children(): c.queue_free()
	_show_nodes.clear()
	var shows: Array = farm.plot_data(plot_id).buildings.get(uid, {}).get("shows", []) if farm else []
	var n := shows.size()
	set_process(n > 0)
	if n == 0: return
	var a := _aabb
	var w := a.size.x * 0.8
	var h := a.size.y * 0.7
	var cols := maxi(1, int(ceil(sqrt(float(n) * w / maxf(h, 0.1)))))
	var rows := int(ceil(float(n) / cols))
	var cell := minf(w / cols, h / rows)
	for i in n:
		var id := String(shows[i].id)
		var m := FarmModels.instance(String(ItemDB.get_item(id).get("model", "")))
		if m == null:
			m = Node3D.new()
			FarmModels._sphere(m, 0.5, Vector3(0, 0.5, 0), FarmModels.mat("show_" + id, Color.from_hsv(float(hash(id) % 360) / 360.0, 0.55, 0.9)))
		var holder := Node3D.new()
		holder.add_child(m)
		var ma := FarmModels.aabb_of(m)
		var big := maxf(ma.size.x, maxf(ma.size.y, ma.size.z))
		var sc := (cell * 0.7) / maxf(big, 0.01)
		m.scale = Vector3.ONE * sc
		m.position = -ma.get_center() * sc
		var cx := a.position.x + a.size.x * 0.1 + (i % cols + 0.5) * (w / cols)
		var cy := a.position.y + a.size.y * 0.15 + (rows - 1 - i / cols + 0.5) * (h / rows)
		holder.position = Vector3(cx, cy, a.get_center().z)
		_shows_root.add_child(holder)
		_show_nodes.append({"node": holder, "base": holder.position, "cell": cell, "phase": float(i) * 1.7})

## Gentle life in displays: fish swim, bugs flutter, gems turn slowly.
func _process(delta: float) -> void:
	if _candle and _light and _light.visible and not (_light_tw and _light_tw.is_running()):
		_flick_t += delta
		_light.light_energy = _lit_energy * (0.86 + 0.1 * sin(_flick_t * 11.0) * sin(_flick_t * 6.7 + 1.3) + randf_range(-0.03, 0.03))
	if _show_nodes.is_empty(): return
	_t += delta
	var kind := String(entry.get("display", ""))
	for d in _show_nodes:
		var n: Node3D = d.node
		if not is_instance_valid(n): continue
		var ph: float = _t + float(d.phase)
		var c: float = d.cell
		match kind:
			"fish":
				n.position = d.base + Vector3(sin(ph * 0.6) * c * 0.3, sin(ph * 1.3) * c * 0.05, 0)
				n.rotation.y = PI * 0.5 if cos(ph * 0.6) > 0.0 else -PI * 0.5
			"bug":
				n.position = d.base + Vector3(sin(ph * 0.9) * c * 0.15, absf(sin(ph * 2.1)) * c * 0.12, cos(ph * 0.7) * c * 0.1)
				for w in ["WingL", "WingR"]:
					var wing := n.find_child(w, true, false) as Node3D
					if wing: wing.rotation.z = sin(ph * 22.0) * 0.7 * (1.0 if w == "WingL" else -1.0)
			"gem":
				n.rotation.y = ph * 0.6
			_:
				n.rotation.y = sin(ph * 0.4) * 0.25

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

## P71: soft lamp shadows only on High and Ultra, switched live when the player changes the quality preset.
func _on_render_preset(preset: int) -> void:
	if _light: _light.shadow_enabled = preset >= 2

var _lit_energy := 0.85
var _light_tw: Tween = null

func is_lit() -> bool:
	return bool(data.get("lit", true))

func update_light() -> void:
	if _light == null: return
	var h := GameState.hour_float()
	if _light_tw and _light_tw.is_running(): return
	_light.visible = (h >= 18.5 or h < 6.0) and is_lit()
	_light.light_energy = _lit_energy
	_show_glow(is_lit())
	set_process(not _show_nodes.is_empty() or (_candle and _light.visible))   # candles flicker while lit at night

var _candle := false
var _flick_t := 0.0
static var _dull_fire: StandardMaterial3D = null
static var _dull_glass: StandardMaterial3D = null

## The lamp's glowing parts (bulb, candle flame, glowing glass) follow its switch: off = dark bulb, no flame.
func _show_glow(on: bool) -> void:
	if model == null: return
	if _dull_fire == null:
		_dull_fire = StandardMaterial3D.new()
		_dull_fire.albedo_color = Color(0.86, 0.82, 0.72)
		_dull_fire.roughness = 0.4
		_dull_glass = StandardMaterial3D.new()
		_dull_glass.albedo_color = Color(0.5, 0.52, 0.55, 0.5)
		_dull_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dull_glass.roughness = 0.1
	var flame := model.find_child("Flame", true, false) as Node3D
	if flame: flame.visible = on
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var src: Material = m.mesh.surface_get_material(s)
			var hk = FarmModels._house_kit()   # Housing's kit materials, by path (Farm runs without Housing)
			var is_fire: bool = src != null and hk != null and src == hk.mat_fire
			var is_glass: bool = src != null and src is ShaderMaterial and (src as ShaderMaterial).get_shader_parameter("is_glass") == true \
				and (src as ShaderMaterial).get_shader_parameter("glass_inside") != true
			if is_fire: m.set_surface_override_material(s, null if on else _dull_fire)
			elif is_glass: m.set_surface_override_material(s, null if on else _dull_glass)

## P71: switch the lamp on / off with a soft 0.3 s fade (Housing calls this on every peer).
func set_lit(on: bool) -> void:
	data["lit"] = on
	_show_glow(on)
	if _light == null: return
	var h := GameState.hour_float()
	var night := h >= 18.5 or h < 6.0
	if _light_tw: _light_tw.kill()
	if not night:
		_light.visible = false
		return
	_light.visible = true
	if on: _light.light_energy = 0.0
	_light_tw = create_tween()
	_light_tw.tween_property(_light, "light_energy", _lit_energy if on else 0.0, 0.3)
	if not on: _light_tw.tween_callback(func(): _light.visible = false)

func local_aabb() -> AABB:
	return _aabb

## Floor point beside a bed's long side (+X), for the hv/bed_* clips (head towards the player's left).
func bed_side_point() -> Vector3:
	# Props&Housing: -0.22 puts the head on the pillow of furn_bed (2.5 m); KayKit fallback beds keep the centre
	var head_shift := -0.22 if String(entry.get("model", "")).ends_with("furn_bed.glb") else 0.0
	return global_transform * Vector3(_aabb.end.x + 0.3, 0, _aabb.get_center().z + head_shift)

## Floor point in front of a seat (+Z), for hv/sit_bench_* (player stands with their back to it).
func seat_front_point() -> Vector3:
	return global_transform * Vector3(_aabb.get_center().x, 0, _aabb.end.z + 0.05)

## P51: where the hips go on a seat (floor level): centred across, a little forward of the middle (the back is at -Z).
func seat_anchor() -> Vector3:
	return global_transform * Vector3(_aabb.get_center().x, 0, lerpf(_aabb.position.z, _aabb.end.z, 0.58))

## P52: the bed's long axis through its middle (world): [centre point at floor level, unit direction head -> foot].
func bed_axis() -> Array:
	var c := global_transform * Vector3(_aabb.get_center().x, 0, _aabb.get_center().z)
	var d := global_transform.basis.z
	d.y = 0.0
	return [c, d.normalized()]

# ---------------------------------------------------------------- interactable contract
func get_interact_text(player) -> String:
	if farm == null: return ""
	if _light != null and String(entry.get("use", "")) == "" and String(entry.get("display", "")) == "":
		var hm := farm.get_node_or_null("../Housing")
		if hm and hm.has_method("can_toggle_light") and hm.can_toggle_light(plot_id, uid, farm.name_of(player)):
			return ("Turn off the %s" if is_lit() else "Turn on the %s") % String(entry.get("name", bid)).to_lower()
		return ""
	var who: String = farm.name_of(player)
	if String(entry.get("display", "")) != "":
		return ("Stock %s" if String(data.get("owner", "")) == who else "Look at %s") % entry.get("name", bid)
	match String(entry.get("use", "")):
		"sleep":   # beds are decor (SPEC v11): lie down, nothing else
			return "Get up" if farm.is_lying() else "Lie down"
		"chest":
			return "Open Storage" if farm.storage_capacity(who) > 0 else "Open Storage (place a chest on your plot first)"
		"workbench":
			return "Use Workbench" if farm.can(plot_id, who, "stations") else ""
		"cooking":
			return "Cook" if farm.can(plot_id, who, "stations") else ""
		"sit":
			return "Sit"
		"wardrobe":   # UI v18 (SPEC v18): home wardrobe furniture, outfits are built and saved here
			return "Open Wardrobe"
		"well":
			return "Refill Watering Can" if farm.water_capacity() != 0 and farm.can(plot_id, who, "stations") else ""
	return ""

func interact(player) -> void:
	if farm == null: return
	if _light != null and String(entry.get("use", "")) == "" and String(entry.get("display", "")) == "":
		var hm := farm.get_node_or_null("../Housing")
		if hm and hm.has_method("toggle_light"): hm.toggle_light(plot_id, uid)
		return
	if String(entry.get("display", "")) != "":
		Events.open_panel.emit("display", {"uid": uid, "plot_id": plot_id, "display_id": bid, "kind": entry.display, "types": int(entry.get("types", 0)),
			"owner": String(data.get("owner", "")), "can_edit": String(data.get("owner", "")) == farm.name_of(player)})
		return
	match String(entry.get("use", "")):
		"sleep":
			await farm.lie_down_with(player, self)
		"chest":
			if farm.storage_capacity(farm.name_of(player)) <= 0:
				Events.toast.emit("Place a chest on your own plot to unlock your storage.", "info")
			else:
				farm.open_chest_uid = uid
				Events.open_panel.emit("chest", {"chest_uid": uid, "plot_id": plot_id})
		"wardrobe":   # UI v18
			Events.open_panel.emit("wardrobe", {"from": "home"})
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
