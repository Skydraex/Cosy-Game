extends RefCounted
## Placeholder 3D models for fishing finds (SPEC v23), built from primitives so the showcase has something real to
## hold up. Props can replace any of them: drop assets/custom/fish/finds/<id>.glb and it is used instead.
## Sizes are real-world-ish (a boot is ~28 cm long, a small chest ~30 cm wide).

const GLB_DIR := "res://assets/custom/fish/finds/"
## Per-model turn for the catch showcase, which holds a model with its local Z across the hands and looks along X.
## Props' chest is 30 cm along X with the lock on -Z; the bottle lies along X. A quarter turn puts the long side across the
## hands and the chest's lock toward the camera.
const TURN := {"small_treasure_chest": Vector3(0, PI / 2.0, 0), "bottle_note": Vector3(0, PI / 2.0, 0)}

static func model(model_id: String, find_id := "") -> Node3D:
	for id in [find_id, model_id]:
		if id != "" and ResourceLoader.exists(GLB_DIR + id + ".glb"):
			var ps := load(GLB_DIR + id + ".glb") as PackedScene
			if ps:
				var holder := Node3D.new()
				holder.name = "Find_" + id
				var inst := ps.instantiate() as Node3D
				if inst:
					inst.rotation = TURN.get(id, Vector3.ZERO)
					holder.add_child(inst)
				return holder
	var root := Node3D.new()
	root.name = "Find_" + model_id
	match model_id:
		"boot":
			var leather := _mat(Color("6b4a32"), 0.85)
			root.add_child(_box(Vector3(0.11, 0.2, 0.12), leather, Vector3(0, 0.1, -0.06)))           # shaft
			root.add_child(_box(Vector3(0.11, 0.08, 0.28), leather, Vector3(0, 0.04, 0.02)))          # foot
			root.add_child(_box(Vector3(0.115, 0.025, 0.29), _mat(Color("3a2a1e"), 0.9), Vector3(0, 0.0, 0.02)))   # sole
			root.add_child(_box(Vector3(0.02, 0.12, 0.005), _mat(Color("c9b48a"), 0.9), Vector3(0, 0.14, 0.0)))    # laces
			root.add_child(_weed(Vector3(0.04, 0.2, -0.06)))
		"tangle":
			var line := _mat(Color("dfe6d8"), 0.5)
			for i in 7:
				var t := TorusMesh.new()
				t.inner_radius = 0.07 + i * 0.006
				t.outer_radius = t.inner_radius + 0.006
				var mi := _mi(t, line)
				mi.rotation = Vector3(i * 0.9, i * 0.6, i * 1.3)
				root.add_child(mi)
			root.add_child(_weed(Vector3(0, 0.02, 0.05)))
		"driftwood":
			var wood := _mat(Color("b8ad9c"), 0.95)
			var c := CapsuleMesh.new()
			c.radius = 0.045
			c.height = 0.55
			var mi2 := _mi(c, wood)
			mi2.rotation.z = PI / 2
			mi2.rotation.y = 0.2
			root.add_child(mi2)
			var c2 := CapsuleMesh.new()
			c2.radius = 0.025
			c2.height = 0.2
			var br := _mi(c2, wood)
			br.position = Vector3(0.1, 0.05, 0.03)
			br.rotation.z = 0.7
			root.add_child(br)
		"can":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.045
			cyl.bottom_radius = 0.045
			cyl.height = 0.12
			root.add_child(_mi(cyl, _mat(Color("9a5a2e"), 0.8, Color(0, 0, 0), 0.4)))
			var rim := TorusMesh.new()
			rim.inner_radius = 0.04
			rim.outer_radius = 0.048
			var r := _mi(rim, _mat(Color("7a4422"), 0.7, Color(0, 0, 0), 0.5))
			r.position.y = 0.06
			root.add_child(r)
		"bottle_empty", "bottle_note":
			var glass := _mat(Color(0.45, 0.7, 0.5, 0.55), 0.1)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.rim_enabled = true
			var body := CylinderMesh.new()
			body.top_radius = 0.05
			body.bottom_radius = 0.05
			body.height = 0.18
			root.add_child(_mi(body, glass))
			var neck := CylinderMesh.new()
			neck.top_radius = 0.018
			neck.bottom_radius = 0.045
			neck.height = 0.08
			var n := _mi(neck, glass)
			n.position.y = 0.13
			root.add_child(n)
			if model_id == "bottle_note":
				var cork := CylinderMesh.new()
				cork.top_radius = 0.02
				cork.bottom_radius = 0.018
				cork.height = 0.03
				var ck := _mi(cork, _mat(Color("b98a55"), 0.9))
				ck.position.y = 0.18
				root.add_child(ck)
				var paper := CylinderMesh.new()
				paper.top_radius = 0.022
				paper.bottom_radius = 0.022
				paper.height = 0.14
				var pp := _mi(paper, _mat(Color("f2e6c8"), 0.9))
				pp.rotation.z = 0.15
				root.add_child(pp)
				var ribbon := TorusMesh.new()
				ribbon.inner_radius = 0.022
				ribbon.outer_radius = 0.027
				root.add_child(_mi(ribbon, _mat(Color("c8463a"), 0.6)))
		"chest":
			var wood2 := _mat(Color("8a5a34"), 0.8)
			var band := _mat(Color("4b4b52"), 0.4, Color(0, 0, 0), 0.7)
			var gold := _mat(Color("e5b94a"), 0.3, Color("6b4a10"), 0.8)
			root.add_child(_box(Vector3(0.3, 0.15, 0.2), wood2, Vector3(0, 0.075, 0)))
			var lid := CylinderMesh.new()
			lid.top_radius = 0.1
			lid.bottom_radius = 0.1
			lid.height = 0.3
			var l := _mi(lid, wood2)
			l.rotation.z = PI / 2
			l.scale = Vector3(1, 1, 1)
			l.position.y = 0.15
			root.add_child(l)
			for x in [-0.1, 0.1]:
				root.add_child(_box(Vector3(0.025, 0.16, 0.205), band, Vector3(x, 0.08, 0)))
			root.add_child(_box(Vector3(0.05, 0.06, 0.02), gold, Vector3(0, 0.15, 0.105)))
			root.add_child(_weed(Vector3(-0.1, 0.22, 0.0)))
			_glow(root, Color("ffd97a"))
		"lost":
			var box := _box(Vector3(0.12, 0.08, 0.1), _mat(Color("9a7bb8"), 0.6), Vector3.ZERO)
			root.add_child(box)
			var tag := _box(Vector3(0.05, 0.03, 0.003), _mat(Color("f4ecd6"), 0.9), Vector3(0.07, 0.02, 0.052))
			root.add_child(tag)
			_glow(root, Color("e9d6ff"))
		"frostlight_bauble":
			var sp := SphereMesh.new()
			sp.radius = 0.06
			sp.height = 0.12
			root.add_child(_mi(sp, _mat(Color("9fd3ff"), 0.15, Color("3a6a9a"), 0.3)))
			_glow(root, Color("cfe9ff"))
		"blossom_paper_boat":
			var paper2 := _mat(Color("f7efe2"), 0.9)
			root.add_child(_box(Vector3(0.16, 0.035, 0.07), paper2, Vector3.ZERO))
			root.add_child(_box(Vector3(0.005, 0.08, 0.06), paper2, Vector3(0, 0.05, 0)))
			for i in 5:
				var pt := SphereMesh.new()
				pt.radius = 0.012
				pt.height = 0.01
				var p := _mi(pt, _mat(Color("ffb7cf"), 0.7))
				p.position = Vector3(-0.05 + i * 0.025, 0.025, randf_range(-0.02, 0.02))
				root.add_child(p)
		"midsummer_lantern":
			root.add_child(_box(Vector3(0.12, 0.14, 0.12), _mat(Color(1.0, 0.85, 0.6, 0.8), 0.9), Vector3(0, 0.07, 0)))
			_glow(root, Color("ffcf7a"))
		"prize_ribbon":
			var ros := CylinderMesh.new()
			ros.top_radius = 0.06
			ros.bottom_radius = 0.06
			ros.height = 0.01
			var rr := _mi(ros, _mat(Color("3d6fd8"), 0.7))
			rr.rotation.x = PI / 2
			root.add_child(rr)
			root.add_child(_box(Vector3(0.03, 0.1, 0.004), _mat(Color("3d6fd8"), 0.7), Vector3(-0.02, -0.08, 0)))
			root.add_child(_box(Vector3(0.03, 0.1, 0.004), _mat(Color("3d6fd8"), 0.7), Vector3(0.02, -0.08, 0)))
		"soggy_witch_hat":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.08
			cone.height = 0.22
			var hat := _mi(cone, _mat(Color("3b2f4a"), 0.9))
			hat.position.y = 0.11
			hat.rotation.z = 0.35
			root.add_child(hat)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.15
			brim.bottom_radius = 0.15
			brim.height = 0.01
			root.add_child(_mi(brim, _mat(Color("3b2f4a"), 0.9)))
		_:
			var s := SphereMesh.new()
			s.radius = 0.07
			s.height = 0.14
			root.add_child(_mi(s, _mat(Color("c9b89a"), 0.8)))
	return root

static func _mat(c: Color, rough := 0.8, emit := Color(0, 0, 0), metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emit
	return m

static func _mi(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	return mi

static func _box(size: Vector3, m: Material, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := _mi(b, m)
	mi.position = pos
	return mi

## A wet strand of pond weed draped over a find.
static func _weed(pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = Vector3(0.015, 0.12, 0.004)
	var mi := _mi(b, _mat(Color("4f7a3a"), 0.6))
	mi.position = pos
	mi.rotation.z = 0.4
	return mi

static func _glow(root: Node3D, c: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.6
	l.omni_range = 0.8
	l.shadow_enabled = false
	root.add_child(l)
