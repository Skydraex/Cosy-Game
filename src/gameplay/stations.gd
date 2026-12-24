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
Open the Home Gate (the garden gate beside the west road, just outside the arch) with [E], or use Go home on the map (M), to reach your own home plot. Place soil from the build menu, till it with the hoe, plant seeds and water them.
Press B for the build menu to place fences, furniture and even a house.

[b]In the village[/b]
• Market stall: buy seeds, tools and furniture; sell anything you've gathered.
• Workbench: planks, metal bars, furniture and better tools.
• Cooking stove: turn crops, fish and forage into meals. Eating makes you Well-Fed, so you gather faster.
• Wardrobe: change your outfit any time.

I opens your bag, K shows your skills, Enter opens chat. Have a cosy time!"""

func _ready() -> void:
	# v13 interiors hook: the stall, booth, workbench and stove (and their signposts) are replaced by walk-in buildings:
	# Pennywhistle Provisions, Thimble & Thread, Ironbell Smithy and the Lantern Kitchen (src/interiors).
	if not VillageInteriors.replaces_outdoor_stations():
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

const BLD := "res://assets/custom/environment/buildings/"
const WORKTOP := 0.92                         # counter / stove / bench working height for the 1.86 m player
const STOVE_SCALE := 1.1 * WORKTOP / 1.32     # KayKit stove_multi: 1.32 m tall at x1.1
const TABLE_SCALE := 1.1 * WORKTOP / 1.10     # KayKit kitchen table: 1.10 m tall at x1.1

func _collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = pos + Vector3(0, size.y / 2.0, 0)
	b.add_child(cs)
	parent.add_child(b)

## A signpost with the station's ICON painted on both faces of its board (no floating text: playtest P18).
## The name only appears in the HUD interact prompt when the player is near.
func _sign(parent: Node3D, icon: String, pos: Vector3, width := 2.0, rot_y := 0.0) -> void:
	# Lookdev's carved post with a hanging painted board (no text). Icon roundel centre (0.62, 2.05), faces at z = +-0.062.
	var s := A.instance("res://assets/custom/environment/decor/station_sign.glb")
	if s:
		s.position = pos
		s.rotation.y = rot_y
		parent.add_child(s)
		for side in [1.0, -1.0]:
			var q := A.icon_quad(icon, 0.5)
			q.position = Vector3(0.62, 2.05, 0.064 * side)
			q.rotation.y = 0.0 if side > 0 else PI
			s.add_child(q)
		return
	s = A.instance("res://assets/custom/farm/sign.glb")
	if s:
		s.position = pos
		s.rotation.y = rot_y
		s.scale = Vector3.ONE * 1.4
		parent.add_child(s)
		var bb := A.local_aabb(s)
		for side in [1.0, -1.0]:
			var q := A.icon_quad(icon, 0.4)
			q.position = Vector3(0, 1.15, (bb.end.z + 0.012) if side > 0 else (bb.position.z - 0.012))
			q.rotation.y = 0.0 if side > 0 else PI
			s.add_child(q)
	else:
		var b := A.build_sign(icon, width)
		b.position = pos
		b.rotation.y = rot_y
		parent.add_child(b)

# ------------------------------------------------------------------ market stall
func _market() -> void:
	var s := _station(Layout.SHOP, "Browse the Market", "shop")
	s.radius = 4.2
	s.focus_offset = Vector3(0, 1.0, -1.6)
	# Lookdev's market stall at FILE SIZE (6.5 m wide, 4.2 m tall: awning well above the 1.86 m player). Scale audit P19:
	# never a KayKit building for a visible structure and never scaled below file size.
	_add(s, BLD + "market_stall.glb", Vector3(0, 0, 0.6), 1.0, PI)
	_collider(s, Vector3(6.4, 1.1, 2.6), Vector3(0, 0, 0.9))
	var rest := A.KK_REST
	_add(s, rest + "crate_carrots.gltf", Vector3(-3.6, 0, -2.0), 0.55, 0.3)
	_add(s, rest + "crate_tomatoes.gltf", Vector3(-4.6, 0, -1.1), 0.55, -0.4)
	_add(s, rest + "crate_potatoes.gltf", Vector3(3.7, 0, -2.0), 0.55, 0.2)
	_add(s, rest + "crate_onions.gltf", Vector3(4.6, 0, -1.0), 0.55, -0.2)
	_add(s, A.KK_PROPS + "barrel.gltf", Vector3(-4.8, 0, 1.2), A.MED_SCALE)
	_add(s, A.KK_PROPS + "sack.gltf", Vector3(4.9, 0, 1.4), A.MED_SCALE * 1.2, 0.8)
	_sign(s, "carrot", Vector3(-2.6, 0, -3.0), 2.0, PI)

# ------------------------------------------------------------------ wardrobe booth
func _wardrobe() -> void:
	var s := _station(Layout.WARDROBE, "Change Outfit", "wardrobe")
	s.radius = 3.8
	s.focus_offset = Vector3(0, 1.0, -1.2)
	# Lookdev's wardrobe booth at FILE SIZE (4.6 x 4.9 x 3.9 m pavilion with its own mirror, counter and racks) replaces
	# the tiny KayKit tent "gazebo" (P14/P19). Its back counter + mirror are solid; you walk in from the front.
	var booth := _add(s, BLD + "wardrobe_booth.glb", Vector3(0, 0, 1.0), 1.0, 0.0)     # front (curtain, mirror, dress form) = -Z
	if booth:
		_collider(s, Vector3(4.3, 3.5, 4.3), Vector3(0, 0, 1.0))               # the pavilion itself
		_collider(s, Vector3(0.8, 2.4, 0.5), Vector3(2.5, 0, 1.0 - 1.77))      # full-length mirror: solid (P14)
		_collider(s, Vector3(1.1, 2.4, 1.1), Vector3(-2.47, 0, 1.0 - 1.56))    # dress form
	else:
		s.add_child(_mirror(Vector3(-2.5, 0, 0.2), 0.45))
		s.add_child(_clothes_rack(Vector3(0, 0, 1.4)))
	_sign(s, "hearthkeeper_sash", Vector3(2.4, 0, -1.6), 2.0, 0.0)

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
	_sign(s, "workbench", Vector3(1.8, 0, -1.6), 2.0, PI)

# ------------------------------------------------------------------ cooking station
func _cooking() -> void:
	var s := _station(Layout.COOKING, "Cook at the Stove", "crafting", {"station": "cooking"})
	s.radius = 3.4
	s.focus_offset = Vector3(0, 1.0, -0.8)
	# worktops at 0.92 m (audit: the stove top was 1.32 m, chest height on a 1.86 m player)
	_add(s, A.KK_REST + "stove_multi.gltf", Vector3(0, 0, 0), STOVE_SCALE, PI)
	_add(s, A.KK_REST + "pot_A_stew.gltf", Vector3(-0.32, WORKTOP, 0.0), 0.55, 0.3)
	_add(s, A.KK_REST + "pan_A.gltf", Vector3(0.35, WORKTOP, 0.08), 0.6, -0.6)
	_add(s, A.KK_REST + "kitchentable_A_decorated.gltf" if A.exists(A.KK_REST + "kitchentable_A_decorated.gltf") else A.KK_REST + "kitchentable_A.gltf", Vector3(2.0, 0, 0), TABLE_SCALE, PI)
	_add(s, A.KK_REST + "crate_lettuce.gltf", Vector3(-1.9, 0, 0.3), 0.55, 0.3)
	_collider(s, Vector3(4.4, 0.95, 2.0), Vector3(0.4, 0, 0))
	_add_steam(s, Vector3(-0.32, WORKTOP + 0.45, 0.0))
	var light := OmniLight3D.new()
	light.light_color = Color("ffb36b")
	light.light_energy = 0.8
	light.omni_range = 4.5
	light.position = Vector3(0, 1.6, -0.6)
	s.add_child(light)
	_sign(s, "cooking_station", Vector3(-2.1, 0, -1.6), 2.0, PI)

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
	var board := A.build_sign("fathers_notebook", 2.4)
	board.rotation.y = 0.0
	s.add_child(board)
	# pinned notes
	var colors := [Color("fff3c9"), Color("e8f4d8"), Color("f9dfd2")]
	# pinned ON the board face (build_sign: 0.6 m tall plank at y 2.05, front at z -0.05), either side of the painted icon;
	# they used to hang at 1.55 m, below the plank, touching nothing (QA v2 S1)
	var note_x := [-0.95, 0.48, 0.95]
	for i in 3:
		var note := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 0.3)
		note.mesh = qm
		note.material_override = A.mat(colors[i])
		note.position = Vector3(note_x[i], 2.05 + (0.08 if i == 1 else -0.04), -0.062)
		note.rotation = Vector3(0, PI, randf_range(-0.12, 0.12))
		s.add_child(note)
	# AD r100: the back faces the south arrival street and read as a blank plank with a dark diamond; pin notes on that
	# side too, two either side of the painted icon, so the board reads as a notice board from both ways
	var back_x := [-0.92, -0.47, 0.47, 0.92]
	for i in 4:
		var bn := MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = Vector2(0.38, 0.28) if i % 2 == 0 else Vector2(0.32, 0.4)
		bn.mesh = bq
		bn.material_override = A.mat(colors[(i + 1) % 3])
		bn.position = Vector3(back_x[i], 2.05 + [-0.06, 0.04, -0.02, 0.06][i], 0.062)
		bn.rotation = Vector3(0, 0, [0.09, -0.05, 0.07, -0.1][i])
		s.add_child(bn)
	_collider(s, Vector3(2.4, 2.5, 0.3), Vector3.ZERO)
