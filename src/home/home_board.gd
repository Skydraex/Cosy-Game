class_name HomeBoard
extends StaticBody3D
## The Visiting Board in every home plot (DESIGN v12): opens the UI panel that lists players on the server and your
## friends, to travel to their plots. A simple timber notice board until World delivers a model.

var home: Node = null

func setup(h: Node) -> void:
	home = h
	name = "VisitingBoard"
	add_to_group("interactable")
	collision_layer = 1
	collision_mask = 0
	var wood := HomePlot.tex("wood_beam_walnut", Color(0.42, 0.28, 0.17))
	var plank := HomePlot.tex("wood_planks_honey", Color(0.78, 0.6, 0.38))
	var roof := HomePlot.tex("roof_shingle_wood", Color(0.5, 0.33, 0.24))
	for sx: float in [-0.95, 0.95]:
		HomePlot.box(self, Vector3(0.14, 2.3, 0.14), Vector3(sx, 1.15, 0), wood)
	HomePlot.box(self, Vector3(2.0, 1.15, 0.08), Vector3(0, 1.45, 0), plank)
	HomePlot.box(self, Vector3(2.16, 0.1, 0.12), Vector3(0, 0.84, 0), wood)
	HomePlot.box(self, Vector3(2.16, 0.1, 0.12), Vector3(0, 2.06, 0), wood)
	for sgn: float in [-1.0, 1.0]:
		var r := HomePlot.box(self, Vector3(2.5, 0.07, 0.48), Vector3(0, 2.36, 0.19 * sgn), roof)
		r.rotation.x = 0.5 * sgn
	# pinned notes, so it reads as a board from a distance
	var notes := [Color(0.97, 0.93, 0.8), Color(0.93, 0.8, 0.78), Color(0.8, 0.9, 0.82), Color(0.82, 0.86, 0.95), Color(0.98, 0.9, 0.66)]
	var i := 0
	for nx: float in [-0.68, -0.22, 0.26, 0.7]:
		for ny: float in [1.2, 1.68]:
			var m := StandardMaterial3D.new()
			m.albedo_color = notes[i % notes.size()]
			m.roughness = 0.9
			var n := HomePlot.box(self, Vector3(0.32, 0.36, 0.012), Vector3(nx + (0.05 if ny > 1.5 else 0.0), ny, -0.05), m)
			n.rotation.z = (i % 3 - 1) * 0.07
			i += 1
	var title := Label3D.new()
	title.text = "Visiting Board"
	title.font_size = 44
	title.pixel_size = 0.004
	title.outline_size = 8
	title.modulate = Color(0.99, 0.95, 0.84)
	title.outline_modulate = Color(0.3, 0.19, 0.1)
	title.position = Vector3(0, 2.06, -0.075)
	title.rotation.y = PI
	add_child(title)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 2.4, 0.3)
	cs.shape = shape
	cs.position = Vector3(0, 1.2, 0)
	add_child(cs)

func get_interact_text(_player) -> String:
	return "Visiting Board"

func interact(_player) -> void:
	Events.open_panel.emit("visiting_board", {})

func get_interact_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(0, 1.0, -0.6)

func interact_radius() -> float:
	return 2.8
