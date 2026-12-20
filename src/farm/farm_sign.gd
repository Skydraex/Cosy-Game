class_name FarmSign
extends Node3D
## Plot signpost. Unclaimed: "For claim" (interact to claim). Owned: "<Owner>'s Farm";
## the owner can interact to toggle whether friends may water/harvest.

var farm: FarmManager = null
var plot_id := -1
var _labels: Array[Label3D] = []
var _model: Node3D = null

func setup(f: FarmManager, pid: int) -> void:
	farm = f
	plot_id = pid
	name = "Sign"
	add_to_group("interactable")
	_model = FarmModels.sign_model()
	add_child(_model)
	var a := FarmModels.aabb_of(_model)
	# board face height: upper part of the sign
	var y := a.position.y + a.size.y * 0.72
	for side in [-1, 1]:
		var l := Label3D.new()
		l.font_size = 56
		l.pixel_size = 0.0042
		l.outline_size = 10
		l.modulate = Color(0.98, 0.95, 0.86)
		l.outline_modulate = Color(0.32, 0.2, 0.1)
		l.width = maxf(120.0, a.size.x * 0.9 / l.pixel_size)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.double_sided = false
		# model faces -Z: front face at a.position.z, back at a.end.z
		var z: float = (a.position.z - 0.03) if side == -1 else (a.end.z + 0.03)
		l.position = Vector3(a.get_center().x, y, z)
		if side == -1:
			l.rotation.y = PI
		_labels.append(l)
		add_child(l)
	refresh()

func refresh() -> void:
	var owner_name: String = farm.plot_owner(plot_id) if farm else ""
	var text := "For claim" if owner_name == "" else "%s's\nFarm" % owner_name
	for l in _labels:
		l.text = text
		var w := maxf(1.0, _labels[0].width * _labels[0].pixel_size)
		var base := 64.0 if owner_name == "" else (52.0 if owner_name.length() < 10 else 40.0)
		l.font_size = int(base * clampf(w / 1.6, 0.45, 1.0))

# ---------------------------------------------------------------- interactable contract
func get_interact_text(player) -> String:
	if farm == null: return ""
	var owner_name: String = farm.plot_owner(plot_id)
	var who: String = farm.name_of(player)
	var waiting: int = farm.returned_count(who)
	if waiting > 0:
		return "Collect returned items (%d)" % waiting
	if owner_name == "":
		return "Claim this plot" if farm.plot_of(who) == -1 else ""
	if owner_name == who:
		return "Plot Permissions"
	return ""

func interact(player) -> void:
	if farm == null: return
	var owner_name: String = farm.plot_owner(plot_id)
	var who: String = farm.name_of(player)
	if farm.returned_count(who) > 0:
		farm.collect_returned()
		return
	if owner_name == "":
		if player and player.has_method("play_action"):
			await player.play_action("Interact", 0.8)
		farm.claim_plot(plot_id)
	elif owner_name == who:
		Events.open_panel.emit("plot_permissions", {"plot_id": plot_id})

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 2.8
