extends Node3D
## Builds the public village stations at Layout positions, each facing the village centre.

const A = preload("res://src/gameplay/gp_assets.gd")
const HOW_TO_PLAY := """[b]Welcome to Hearthvale![/b]

[b]Getting about[/b]
WASD to move, Shift to run, Space to jump, hold right mouse to look around.
E or left click uses whatever you're looking at; the right tool is picked for you.

[b]Gathering[/b]
• Forest (north-west): chop trees for logs, pick mushrooms and herbs.
• Quarry (north-east): mine boulders for stone and veins for copper, iron, gold and crystal.
• Lake (south-west) and river: cast at rippling water, then hold left mouse to keep the fish in the green zone.
• Meadow (south-east): berries, wildflowers and fiber. Walk slowly to sneak up on bugs, then swing your net.
Trees regrow in two days, rocks and forage in one, berry bushes every morning.

[b]Your farm[/b]
Claim an empty plot, till soil with the hoe, plant seeds and water them every day.
Press B for the build menu to place fences, furniture and even a house.

[b]In the village[/b]
• Market stall: buy seeds, tools and furniture; sell anything you've gathered.
• Workbench: planks, metal bars, furniture and better tools.
• Cooking stove: turn crops, fish and forage into meals. Eating makes you Well-Fed, so you gather faster.
• Wardrobe: change your outfit any time.

I opens your bag, K shows your skills, Enter opens chat. Have a cosy time!"""

func _ready() -> void:
	_market()
	_wardrobe()
	_workbench()
	_cooking()
	_notice_board()

func _station(pos: Vector3, label: String, panel: String, data := {}) -> GameplayStation:
	var s := GameplayStation.new()
	s.label = label
	s.panel = panel
	s.panel_data = data
	s.name = panel.capitalize() + "Station" if data.is_empty() else String(data.get("station", panel)).capitalize() + "Station"
	add_child(s)
	s.global_position = Vector3(pos.x, A.ground_y(pos.x, pos.z, pos.y), pos.z)
	var to_centre := Layout.VILLAGE - pos
	to_centre.y = 0
	if to_centre.length() > 0.1:
		s.rotation.y = atan2(-to_centre.x, -to_centre.z)   # local -Z faces the plaza
	return s

func _add(parent: Node3D, paths, pos: Vector3, scale := 1.0, rot_y := 0.0, builder := Callable()) -> Node3D:
	var m := A.instance_or(paths, builder)
	if m == null:
		return null
	m.position = pos
	m.scale = Vector3.ONE * scale
	m.rotation.y = rot_y
	parent.add_child(m)
	return m

func _collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = pos + Vector3(0, size.y / 2.0, 0)
	b.add_child(cs)
	parent.add_child(b)

func _sign(parent: Node3D, text: String, pos: Vector3, width := 2.0, rot_y := 0.0) -> void:
	var s := A.instance("res://assets/custom/farm/sign.glb")
	if s:
		s.position = pos
		s.rotation.y = rot_y
		s.scale = Vector3.ONE * 1.4
		parent.add_child(s)
		var bb := A.local_aabb(s)
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = text
			l.font_size = 56
			l.pixel_size = 0.0032
			l.outline_size = 8
			l.modulate = Color("fff6df")
			l.outline_modulate = Color("4a2e17")
			l.width = 300
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var f := A.ui_font()
			if f: l.font = f
			l.position = Vector3(0, bb.end.y * 0.8, (bb.end.z + 0.015) if side > 0 else (bb.position.z - 0.015))
			l.rotation.y = 0.0 if side > 0 else PI
			s.add_child(l)
	else:
		var b := A.build_sign(text, width)
		b.position = pos
		b.rotation.y = rot_y
		parent.add_child(b)

# ------------------------------------------------------------------ market stall
func _market() -> void:
	var s := _station(Layout.SHOP, "Browse the Market", "shop")
	s.radius = 4.2
	s.focus_offset = Vector3(0, 1.0, -1.6)
	_add(s, A.KK_BUILD + "yellow/building_market_yellow.gltf", Vector3(0, 0, 0.6), A.MED_SCALE, PI)
	_collider(s, Vector3(7.5, 3.0, 4.0), Vector3(0, 0, 0.6))
	var rest := A.KK_REST
	_add(s, rest + "crate_carrots.gltf", Vector3(-3.6, 0, -2.0), 0.55, 0.3)
	_add(s, rest + "crate_tomatoes.gltf", Vector3(-4.6, 0, -1.1), 0.55, -0.4)
	_add(s, rest + "crate_potatoes.gltf", Vector3(3.7, 0, -2.0), 0.55, 0.2)
	_add(s, rest + "crate_onions.gltf", Vector3(4.6, 0, -1.0), 0.55, -0.2)
	_add(s, A.KK_PROPS + "barrel.gltf", Vector3(-4.8, 0, 1.2), A.MED_SCALE)
	_add(s, A.KK_PROPS + "sack.gltf", Vector3(4.9, 0, 1.4), A.MED_SCALE * 1.2, 0.8)
	_sign(s, "Market", Vector3(-2.6, 0, -3.0), 2.0, PI)

# ------------------------------------------------------------------ wardrobe booth
func _wardrobe() -> void:
	var s := _station(Layout.WARDROBE, "Change Outfit", "wardrobe")
	s.radius = 3.8
	s.focus_offset = Vector3(0, 1.0, -1.2)
	_add(s, A.KK_PROPS + "tent.gltf", Vector3(0, 0, 1.0), A.MED_SCALE * 1.25, PI)
	_collider(s, Vector3(3.2, 2.6, 3.2), Vector3(0, 0, 1.0))
	s.add_child(_mirror(Vector3(-2.5, 0, 0.2), 0.45))
	s.add_child(_clothes_rack(Vector3(0, 0, 1.4)))
	_add(s, A.KK_FURN + "cabinet_medium.gltf", Vector3(2.5, 0, 0.6), 1.1, PI - 0.35)
	_add(s, A.KK_FURN + "chair_stool_wood.gltf", Vector3(1.4, 0, -0.8), 1.0, 0.4)
	_sign(s, "Wardrobe", Vector3(2.4, 0, -1.6), 2.0, 0.0)

## Tall standing mirror: wooden frame + glossy glass.
func _mirror(pos: Vector3, rot_y: float) -> Node3D:
	var m := Node3D.new()
	m.position = pos
	m.rotation.y = rot_y
	var wood := Color("9a6a43")
	var frame := BoxMesh.new()
	frame.size = Vector3(1.0, 2.0, 0.12)
	m.add_child(A.mesh_node(frame, wood, Vector3(0, 1.25, 0)))
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.82, 1.82, 0.02)
	glass.mesh = gm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("cfe6f2")
	mat.metallic = 0.9
	mat.roughness = 0.08
	glass.material_override = mat
	glass.position = Vector3(0, 1.25, -0.065)
	m.add_child(glass)
	for x in [-0.35, 0.35]:
		var foot := BoxMesh.new()
		foot.size = Vector3(0.12, 0.08, 0.7)
		m.add_child(A.mesh_node(foot, wood.darkened(0.15), Vector3(x, 0.04, 0)))
	var cs := BoxMesh.new()
	cs.size = Vector3(0.1, 0.3, 0.1)
	m.add_child(A.mesh_node(cs, wood.darkened(0.15), Vector3(0, 2.32, 0)))
	return m

## Clothes rail with colourful shirts hanging on it.
func _clothes_rack(pos: Vector3) -> Node3D:
	var r := Node3D.new()
	r.position = pos
	var wood := Color("6b4529")
	for x in [-1.1, 1.1]:
		r.add_child(A.mesh_node(A._cyl(0.05, 0.06, 1.9, 6), wood, Vector3(x, 0.95, 0)))
		var foot := BoxMesh.new()
		foot.size = Vector3(0.12, 0.08, 0.7)
		r.add_child(A.mesh_node(foot, wood, Vector3(x, 0.04, 0)))
	var bar := A.mesh_node(A._cyl(0.03, 0.03, 2.3, 6), Color("c4925f"), Vector3(0, 1.85, 0))
	bar.rotation.z = PI / 2
	r.add_child(bar)
	var cols := [Color("e2725b"), Color("72b04f"), Color("f3bb45"), Color("6fb6dc"), Color("9a78c9"), Color("fff7e8")]
	for i in cols.size():
		var shirt := Node3D.new()
		shirt.position = Vector3(-0.85 + i * 0.34, 1.82, 0)
		shirt.rotation.y = PI / 2 + randf_range(-0.15, 0.15)
		var body := BoxMesh.new()
		body.size = Vector3(0.5, 0.62, 0.06)
		shirt.add_child(A.mesh_node(body, cols[i], Vector3(0, -0.38, 0)))
		var sleeves := BoxMesh.new()
		sleeves.size = Vector3(0.78, 0.16, 0.05)
		shirt.add_child(A.mesh_node(sleeves, cols[i].darkened(0.06), Vector3(0, -0.15, 0)))
		r.add_child(shirt)
	return r

# ------------------------------------------------------------------ workbench
func _workbench() -> void:
	var s := _station(Layout.WORKBENCH, "Craft at the Workbench", "crafting", {"station": "workbench"})
	s.radius = 3.4
	s.focus_offset = Vector3(0, 1.0, -0.6)
	var bench := _add(s, "res://assets/custom/farm/workbench.glb", Vector3.ZERO, 1.0, PI)
	if bench == null:
		_add(s, A.KK_FURN + "table_medium_long.gltf", Vector3.ZERO, 0.9, 0.0)
		_add(s, A.KK_PROPS + "resource_lumber.gltf", Vector3(0.4, 0.9, 0.2), 2.2, 0.2)
	_collider(s, Vector3(2.6, 1.1, 1.6), Vector3.ZERO)
	_add(s, A.KK_PROPS + "resource_lumber.gltf", Vector3(2.4, 0, 0.6), A.MED_SCALE * 0.8, 1.2)
	_add(s, A.KK_PROPS + "resource_stone.gltf", Vector3(-2.4, 0, 0.6), A.MED_SCALE * 0.8, 0.4)
	_add(s, A.KK_PROPS + "crate_A_big.gltf", Vector3(-2.2, 0, 1.9), A.MED_SCALE, 0.3)
	_sign(s, "Workbench", Vector3(1.8, 0, -1.6), 2.0, PI)

# ------------------------------------------------------------------ cooking station
func _cooking() -> void:
	var s := _station(Layout.COOKING, "Cook at the Stove", "crafting", {"station": "cooking"})
	s.radius = 3.4
	s.focus_offset = Vector3(0, 1.0, -0.8)
	_add(s, A.KK_REST + "stove_multi.gltf", Vector3(0, 0, 0), 1.1, PI)
	_add(s, A.KK_REST + "pot_A_stew.gltf", Vector3(-0.45, 1.32, 0.0), 0.7, 0.3)
	_add(s, A.KK_REST + "pan_A.gltf", Vector3(0.5, 1.32, 0.1), 0.8, -0.6)
	_add(s, A.KK_REST + "kitchentable_A_decorated.gltf" if A.exists(A.KK_REST + "kitchentable_A_decorated.gltf") else A.KK_REST + "kitchentable_A.gltf", Vector3(2.3, 0, 0), 1.1, PI)
	_add(s, A.KK_REST + "crate_lettuce.gltf", Vector3(-2.3, 0, 0.3), 0.55, 0.3)
	_collider(s, Vector3(5.0, 1.3, 2.4), Vector3(0.4, 0, 0))
	_add_steam(s, Vector3(-0.45, 1.85, 0.0))
	var light := OmniLight3D.new()
	light.light_color = Color("ffb36b")
	light.light_energy = 0.8
	light.omni_range = 4.5
	light.position = Vector3(0, 1.6, -0.6)
	s.add_child(light)
	_sign(s, "Cooking", Vector3(-2.1, 0, -1.6), 2.0, PI)

func _add_steam(parent: Node3D, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 2.2
	p.position = pos
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	p.material_override = m
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.2, Color(1, 1, 1, 0.35))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = c
	parent.add_child(p)

# ------------------------------------------------------------------ notice board
func _notice_board() -> void:
	var s := _station(Layout.NOTICE_BOARD, "Read the Notice Board", "notice", {"text": HOW_TO_PLAY, "title": "Notice Board"})
	s.radius = 3.0
	var board := A.build_sign("How to Play", 2.4)
	board.rotation.y = 0.0
	s.add_child(board)
	# pinned notes
	var colors := [Color("fff3c9"), Color("e8f4d8"), Color("f9dfd2")]
	for i in 3:
		var note := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 0.3)
		note.mesh = qm
		note.material_override = A.mat(colors[i])
		note.position = Vector3(-0.75 + i * 0.75, 1.55, -0.06)
		note.rotation = Vector3(0, PI, randf_range(-0.12, 0.12))
		s.add_child(note)
	_collider(s, Vector3(2.4, 2.5, 0.3), Vector3.ZERO)
