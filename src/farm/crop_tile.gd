class_name CropTile
extends Node3D
## One tilled 2 m tile: soil model (darker when watered) + optional crop model.
## Becomes an `interactable` ("Harvest X") while its crop is ripe.

var farm: FarmManager = null
var plot_id := -1
var tx := 0
var tz := 0
var data: Dictionary = {}

var _soil: Node3D = null
var _crop: Node3D = null
var _crop_key := ""
var _sparkle: CPUParticles3D = null
var _soil_state := ""
var _hash := 0

static var _wet_mat: StandardMaterial3D = null

static func wet_material() -> StandardMaterial3D:
	if _wet_mat == null:
		_wet_mat = StandardMaterial3D.new()
		_wet_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		_wet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wet_mat.albedo_color = Color(0.78, 0.68, 0.62)
		_wet_mat.render_priority = 1
	return _wet_mat

func setup(f: FarmManager, pid: int, x: int, z: int) -> void:
	farm = f
	plot_id = pid
	tx = x
	tz = z
	name = "Tile_%d_%d" % [x, z]
	_hash = hash("%d:%d:%d" % [pid, x, z])


func key() -> String:
	return "%d,%d" % [tx, tz]

func crop_id() -> String:
	return String(data.get("crop", ""))

func days() -> float:
	return float(data.get("days", 0.0))

func is_ripe() -> bool:
	return crop_id() != "" and CropData.is_ripe(crop_id(), days())

## Hide the small crop while an Events giant crop sits on this tile.
func refresh_giant() -> void:
	if _crop == null or farm == null: return
	var g := farm.has_giant(plot_id, key())
	if _crop.visible == g:
		_crop.visible = not g
		if _sparkle: _sparkle.visible = not g

## Apply tile state. animate = play a little pop when the crop stage changes.
func apply(d: Dictionary, animate := false) -> void:
	data = d
	var wet := bool(d.get("watered", false))
	var tilled := bool(d.get("tilled", true)) or crop_id() != ""
	var state := "raw" if not tilled else ("wet" if wet else "dry")
	if state != _soil_state:
		_soil_state = state
		if _soil: _soil.queue_free()
		_soil = FarmModels.soil_raw() if state == "raw" else FarmModels.soil(wet)
		_soil.name = "Soil"
		# P56: tilled furrows all run the same way, along the plot grid (was a random 90-degree turn per tile).
		# Untilled mounds keep a random quarter turn so they don't look stamped.
		_soil.rotation.y = 0.0 if state != "raw" else (_hash % 4) * PI * 0.5
		add_child(_soil)
		if wet and not FarmModels.has_wet_soil():
			_set_overlay(_soil, wet_material())
		if animate and state != "wet":
			_soil.scale = Vector3(0.8, 0.3, 0.8)
			var stw := create_tween()
			stw.tween_property(_soil, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var c := crop_id()
	var stage := CropData.stage_for(c, days()) if c != "" else -1
	var ck := "%s:%d" % [c, stage] if c != "" else ""
	if ck != _crop_key:
		_crop_key = ck
		if _crop:
			_crop.queue_free()
			_crop = null
		if c != "":
			_crop = FarmModels.crop(c, stage)
			_crop.name = "Crop"
			_crop.rotation.y = float(_hash % 360) * PI / 180.0
			var s := 0.92 + float((_hash >> 4) % 17) / 100.0
			_crop.scale = Vector3.ONE * s
			add_child(_crop)
			if animate:
				_crop.scale = Vector3(s * 0.4, s * 0.2, s * 0.4)
				var tw := create_tween()
				tw.tween_property(_crop, "scale", Vector3.ONE * s, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _crop and farm: _crop.visible = not farm.has_giant(plot_id, key())
	var ripe := is_ripe() and (farm == null or not farm.has_giant(plot_id, key()))
	if ripe and _sparkle == null:
		_sparkle = FarmFx.sparkle()
		add_child(_sparkle)
		_sparkle.emitting = true
	elif not ripe and _sparkle:
		_sparkle.queue_free()
		_sparkle = null
	if ripe and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not ripe and is_in_group("interactable"):
		remove_from_group("interactable")

static func _set_overlay(n: Node, m: Material) -> void:
	if n == null: return
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_overlay = m
	for c in n.get_children():
		_set_overlay(c, m)

# ---------------------------------------------------------------- interactable contract
func get_interact_text(player) -> String:
	if not is_ripe() or farm == null: return ""
	if not farm.can(plot_id, farm.name_of(player), "farm"): return ""
	return "Harvest %s" % CropData.get_crop(crop_id()).get("name", crop_id())

func interact(player) -> void:
	if farm: await farm.harvest_with(player, plot_id, tx, tz)

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 2.4
