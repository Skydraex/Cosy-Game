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
	_case("aquarium_large", Vector3(-0.6, 0, 0), ["koi", "minnow", "salmon"])
	_case("terrarium_small", Vector3(1.8, 0, 0), ["ladybug", "moth"])
	_case("aquarium_grand", Vector3(-1.0, 0, -5.0), ["koi", "sturgeon", "catfish", "moonfish", "bass", "trout"])
	_case("bug_house", Vector3(6.5, 0, -3.5), ["butterfly", "beetle", "dragonfly"])
	var cm: Node3D = load("res://src/player/character_model.gd").new()
	cm.position = Vector3(0.6, 0.0, 1.6)
	root.add_child(cm)
	if cm.has_method("play"): cm.play("Idle", true)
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
	for i in KEEPSAKES.size():     # one close-up per keepsake, the catch-showcase distance
		var x := -12.0 + i * 0.34
		await _look(Vector3(x + 0.07, 1.06, 0.19), Vector3(x, 0.985, 0.0), "/tmp/props_show_k%d.png" % i, 34.0)
