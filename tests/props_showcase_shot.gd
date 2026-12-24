extends Node
## Props review shots (Forward+): the five housing showcases (SPEC v24, assets/custom/housing/showcase/*.glb through the real
## HousingShowcase with fish / bugs) and Fishing's seven per-villager lost keepsakes (assets/custom/fish/finds/lost_*.glb via
## FishingFindModels), the v2 player for scale.
##   xvfb-run ... --rendering-method forward_plus res://tests/props_showcase_shot.tscn  -> /tmp/props_show_{a..f}.png

var cam: Camera3D
var root: Node3D
var cases: Array = []
const KEEPSAKES := ["lost_barnabys_lure", "lost_pips_sailboat", "lost_posys_thimble", "lost_rowans_rule", "lost_orrins_spectacles",
	"lost_marigolds_tankard", "lost_maples_tin"]

func _ready() -> void:
	root = Node3D.new()
	add_child(root)
	_env()
	_build()
	await get_tree().process_frame
	await _shots()
	get_tree().quit()

func _env() -> void:
	var we := WorldEnvironment.new()
	var e: Environment = null
	if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		var ld: Script = load("res://src/lookdev/lookdev.gd")
		if ld.get_script_method_list().any(func(m): return m.name == "environment"):
			e = ld.call("environment")
	if e == null:
		e = Environment.new()
		var sky := Sky.new()
		sky.sky_material = ProceduralSkyMaterial.new()
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.environment = e
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.rotation_degrees = Vector3(-40, -30, 0)
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.46, 0.62, 0.34)
	g.material_override = gm
	root.add_child(g)
	cam = Camera3D.new()
	cam.fov = 55
	root.add_child(cam)
	cam.current = true

func _case(variant: String, pos: Vector3, sp: Array) -> Node3D:
	var sc: Node3D = load("res://src/housing/housing_showcase.gd").new()
	sc.position = pos
	root.add_child(sc)
	sc.set("variant", variant)
	print("[props] %s art=%s inner=%s" % [variant, str(sc.find_child("Case", false, false) != null), str(sc.get("inner"))])
	sc.set("species", sp)
	sc.set("always_animate", true)
	for m in ["_build_creatures", "_build_bubbles"]:
		if sc.has_method(m): sc.call(m)
	if sc.has_method("_set_active"): sc.call("_set_active", true)
	cases.append(sc)
	return sc

## The showcase only animates its fish / bugs on a placed building (it returns early without one); drive them here.
func _process(delta: float) -> void:
	for sc in cases:
		if sc.has_method("_update_creatures"): sc.call("_update_creatures", delta)

func _build() -> void:
	_case("aquarium_tabletop", Vector3(-3.2, 0, 0), ["minnow", "perch", "carp"])
	_case("aquarium_large", Vector3(-0.6, 0, 0), ["koi", "sunscale", "salmon"])
	_case("terrarium_small", Vector3(1.8, 0, 0), ["ladybug", "moth"])
	_case("aquarium_grand", Vector3(-1.0, 0, -5.0), ["koi", "sturgeon", "catfish", "moonfish", "bass", "trout"])
	_case("bug_house", Vector3(6.5, 0, -3.5), ["butterfly", "beetle", "dragonfly"])
	var cm: Node3D = load("res://src/player/character_model.gd").new()
	cm.position = Vector3(0.6, 0.0, 1.6)
	root.add_child(cm)
	if cm.has_method("play"): cm.play("Idle", true)
	_ruin(Vector3(20, 0, 20))
	for i in 4:      # World's POI hero pieces (front -Z faces the camera row at z = 52)
		var nm: String = ["folly_tower", "watchtower_ruin", "watermill", "wayside_shrine"][i]
		var path := "res://assets/custom/environment/poi/%s.glb" % nm
		if ResourceLoader.exists(path):
			var n: Node3D = (load(path) as PackedScene).instantiate()
			n.position = Vector3(-14.0 + i * 10.0, 0, 40.0)
			n.rotation.y = PI
			root.add_child(n)
			Lookdev.apply(n, "nature")
	# keepsakes on a little table row, life size
	var models: Script = load("res://src/fishing/fishing_find_models.gd")
	for i in KEEPSAKES.size():
		var id: String = KEEPSAKES[i]
		var x := -12.0 + i * 0.34
		var ped := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.28, 0.9, 0.28)
		ped.mesh = bm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color("e8dcc4")
		ped.material_override = pm
		ped.position = Vector3(x, 0.45, 0)
		root.add_child(ped)
		var n: Node3D = models.call("model", "lost", id)
		n.position = Vector3(x, 0.98, 0)
		root.add_child(n)
		print("[props] keepsake %s glb=%s" % [id, str(n.name == "Find_" + id and n.get_child_count() == 1)])

## Eye-check copy of world_village.gd::_starfall_ruin's layout (QA v2): the rune column ring with the arch in its gap.
func _ruin(c: Vector3) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.76, 0.73, 0.7)
	var rune := StandardMaterial3D.new()
	rune.albedo_color = Color(0.55, 0.75, 1.0)
	rune.emission_enabled = true
	rune.emission = Color(0.55, 0.75, 1.0)
	var arch_a := -PI * 0.5
	for i in 9:
		var a := arch_a + TAU * (i + 0.5) / 9.0
		var p := c + Vector3(cos(a) * 6.0, 0, sin(a) * 6.0)
		var h: float = [3.2, 1.4, 2.6, 0.9, 3.4, 2.0, 1.2, 2.9, 1.7][i]
		var hs := [1.0, 1.7, 2.6, 3.3]
		var best := 0
		for k in hs.size():
			if absf(hs[k] - h) < absf(hs[best] - h): best = k
		var st: Node3D = (load("res://assets/custom/environment/ruin/rune_column_%d.glb" % (best + 1)) as PackedScene).instantiate()
		st.position = p
		var d := c - p
		st.rotation.y = atan2(-d.x, -d.z) + 0.1 * sin(i * 2.3)
		st.scale = Vector3(1.0, h / float(hs[best]), 1.0)
		root.add_child(st)
		Lookdev.apply(st, "nature")
		var runes := st.find_child("Runes", true, false) as MeshInstance3D
		if runes: runes.material_override = rune
	var arch: Node3D = (load("res://assets/custom/environment/ruin/starfall_arch.glb") as PackedScene).instantiate()
	arch.position = c + Vector3(cos(arch_a) * 6.0, 0, sin(arch_a) * 6.0)
	root.add_child(arch)
	Lookdev.apply(arch, "nature")

func _look(from: Vector3, to: Vector3, path: String, fov := 55.0) -> void:
	cam.fov = fov
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[props] saved ", path)

func _shots() -> void:
	await get_tree().create_timer(2.0).timeout
	await _look(Vector3(-0.8, 1.7, 4.2), Vector3(-0.8, 0.9, 0.0), "/tmp/props_show_a.png")            # tabletop, large, terrarium + player
	await _look(Vector3(-1.0, 2.2, 1.2), Vector3(-1.0, 1.3, -5.0), "/tmp/props_show_b.png")           # grand aquarium
	await _look(Vector3(6.5, 1.7, 1.8), Vector3(6.5, 1.3, -3.5), "/tmp/props_show_c.png")             # bug house from the front path
	await _look(Vector3(6.5, 1.6, -3.2), Vector3(6.5, 1.0, -5.0), "/tmp/props_show_d.png", 70.0)      # inside the bug house
	await _look(Vector3(-10.98, 1.45, 0.75), Vector3(-10.98, 0.98, 0.0), "/tmp/props_show_e.png", 48.0)   # keepsakes row
	await _look(Vector3(-3.2, 1.25, 0.9), Vector3(-3.2, 0.95, 0.0), "/tmp/props_show_f.png", 50.0)    # tabletop close
	await _look(Vector3(1.8, 1.25, 0.85), Vector3(1.8, 0.95, 0.0), "/tmp/props_show_g.png", 50.0)     # terrarium close
	await _look(Vector3(-0.6, 1.2, 1.4), Vector3(-0.6, 1.05, 0.0), "/tmp/props_show_h.png", 55.0)     # large tank close
	await _look(Vector3(1.0, 6.0, 62.0), Vector3(1.0, 3.0, 40.0), "/tmp/props_show_p0.png", 60.0)       # the four POI pieces
	await _look(Vector3(-11.5, 2.2, 47.0), Vector3(-14.0, 3.0, 40.0), "/tmp/props_show_p1.png", 60.0)  # folly tower
	await _look(Vector3(-0.5, 2.5, 49.0), Vector3(-4.0, 3.0, 40.0), "/tmp/props_show_p2.png", 60.0)   # watchtower + stair
	await _look(Vector3(9.5, 2.0, 50.0), Vector3(6.0, 2.6, 40.0), "/tmp/props_show_p3.png", 60.0)     # watermill
	await _look(Vector3(16.6, 1.6, 43.6), Vector3(16.0, 1.2, 40.0), "/tmp/props_show_p4.png", 55.0)   # wayside shrine
	await _look(Vector3(24.0, 2.2, 22.5), Vector3(20.0, 1.6, 14.0), "/tmp/props_show_r1.png", 55.0)     # starfall ring: arch between columns
	await _look(Vector3(20.6, 1.7, 18.0), Vector3(20.0, 1.8, 14.0), "/tmp/props_show_r2.png", 60.0)     # the arch from inside the ring
	await _look(Vector3(20.0, 1.6, 20.5), Vector3(24.0, 1.3, 16.0), "/tmp/props_show_r3.png", 55.0)     # rune stones close (glyphs face the centre)
	for i in KEEPSAKES.size():     # one close-up per keepsake, framed on its own bounds (the whole boat, mast and all)
		var n: Node3D = root.get_node_or_null("Find_" + KEEPSAKES[i])
		var bb := _bounds(n) if n else AABB(Vector3(-12.0 + i * 0.34, 0.95, 0), Vector3(0.1, 0.1, 0.1))
		var c := bb.get_center()
		var r := maxf(bb.size.length() * 0.5, 0.05)
		var d := r / tan(deg_to_rad(34.0) * 0.5) * 1.05
		await _look(c + Vector3(0.3, 0.35, 0.89).normalized() * d, c, "/tmp/props_show_k%d.png" % i, 34.0)

func _bounds(n: Node) -> AABB:
	var bb := AABB()
	var first := true
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb
