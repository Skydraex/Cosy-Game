class_name QuestLedgerSpot
extends Node3D
## The Hearthlight Ledger in the world: a carved lectern with an open, softly glowing book beside the Great Hearth
## (marker "hearth_ledger"). Interactable: opens the Ledger panel. Uses the lectern model from Lookdev/World when
## it exists (MODEL), else builds a rounded lectern in code. Golden motes rise while you carry something it needs.

const MODEL := "res://assets/custom/environment/ledger_lectern.glb"

var quests: QuestManager
var _motes: GPUParticles3D
var _page_mat: StandardMaterial3D
var _t := 0.0
var _acc := 0.0

func _ready() -> void:
	add_to_group("interactable")
	if ResourceLoader.exists(MODEL):
		var m = load(MODEL)
		if m is PackedScene: add_child(m.instantiate())
	else:
		_build_lectern()
	# solid: you walk around the lectern, not through it (playtest P14)
	var sb := StaticBody3D.new()
	sb.name = "Collider"
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 1.4
	cs.shape = cyl
	cs.position.y = 0.7
	sb.add_child(cs)
	add_child(sb)
	_motes = GPUParticles3D.new()
	_motes.amount = 14
	_motes.lifetime = 2.4
	_motes.position = Vector3(0, 1.25, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.85, 0.45, 0.0))
	grad.add_point(0.25, Color(1, 0.85, 0.45, 1.0))
	grad.set_color(grad.get_point_count() - 1, Color(1, 0.9, 0.6, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	_motes.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(1, 0.9, 0.55)
	q.material = qm
	_motes.draw_pass_1 = q
	_motes.emitting = false
	add_child(_motes)

func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _build_lectern() -> void:
	var wood := _mat(Color("8a5a36"))
	var wood_l := _mat(Color("b07a4a"))
	var stone := _mat(Color("b9ad98"), 0.95)
	# mossy round stone base
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.42; bc.bottom_radius = 0.5; bc.height = 0.18; bc.radial_segments = 18
	base.mesh = bc; base.material_override = stone; base.position.y = 0.09
	add_child(base)
	var moss := MeshInstance3D.new()
	var ms := SphereMesh.new()
	ms.radius = 0.2; ms.height = 0.12; ms.radial_segments = 10; ms.rings = 5
	moss.mesh = ms; moss.material_override = _mat(Color("7fa955")); moss.position = Vector3(0.28, 0.17, 0.12)
	add_child(moss)
	# turned post (stacked rounded segments)
	var y := 0.18
	for seg in [[0.12, 0.16, 0.22], [0.09, 0.12, 0.38], [0.13, 0.09, 0.2], [0.1, 0.13, 0.16]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = seg[0]; c.bottom_radius = seg[1]; c.height = seg[2]; c.radial_segments = 14
		m.mesh = c; m.material_override = wood; m.position.y = y + seg[2] * 0.5
		add_child(m)
		y += seg[2]
	# slanted reading desk with a raised lip
	var desk := Node3D.new()
	desk.position = Vector3(0, y + 0.06, 0)
	desk.rotation_degrees.x = 22
	add_child(desk)
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.78, 0.06, 0.56)
	top.mesh = tb; top.material_override = wood_l
	desk.add_child(top)
	var lip := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = 0.03; lc.bottom_radius = 0.03; lc.height = 0.78; lc.radial_segments = 8
	lip.mesh = lc; lip.material_override = wood; lip.rotation_degrees.z = 90; lip.position = Vector3(0, 0.05, 0.27)
	desk.add_child(lip)
	# open book: two curved page blocks + leather cover
	var cover := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.66, 0.03, 0.46)
	cover.mesh = cb; cover.material_override = _mat(Color("7b2f2a"), 0.6); cover.position.y = 0.045
	desk.add_child(cover)
	_page_mat = _mat(Color("fbf1d8"), 0.9)
	_page_mat.emission_enabled = true
	_page_mat.emission = Color(1.0, 0.82, 0.45)
	_page_mat.emission_energy_multiplier = 0.25
	for side in [-1, 1]:
		var p := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.16; pc.bottom_radius = 0.16; pc.height = 0.42; pc.radial_segments = 16
		p.mesh = pc; p.material_override = _page_mat
		p.rotation_degrees.x = 90
		p.scale = Vector3(1.0, 1.0, 0.22)
		p.position = Vector3(side * 0.15, 0.07, 0)
		desk.add_child(p)
	# ribbon bookmark
	var rib := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.03, 0.005, 0.3)
	rib.mesh = rb; rib.material_override = _mat(Color("e0a63c"), 0.5); rib.position = Vector3(0.02, 0.11, 0.3)
	desk.add_child(rib)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.82, 0.5)
	light.light_energy = 0.6
	light.omni_range = 2.6
	light.position = Vector3(0, y + 0.5, 0.1)
	add_child(light)

func get_interact_text(_player) -> String:
	return "Open the Hearthlight Ledger"

func interact(player) -> void:
	if player and player.has_method("face_towards"): player.face_towards(global_position)
	if quests: quests.open_ledger({})

func interact_radius() -> float:
	return 2.4

func _process(delta: float) -> void:
	_t += delta
	if _page_mat:
		_page_mat.emission_energy_multiplier = 0.25 + 0.12 * sin(_t * 1.7)
	_acc += delta
	if _acc < 1.0: return
	_acc = 0.0
	var want := false
	var b: QuestBundles = quests.bundles if quests else null
	if b:
		for s in Inventory.slots:
			if not s.is_empty() and b.is_item_needed(String(s.id)):
				want = true
				break
	_motes.emitting = want
