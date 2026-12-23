extends Node
## Cliff kit review shots (SPEC v32, Props): the kit assembled into an 18 m climb band with a cap, a resting ledge, corners,
## a boulder + scree at the foot, and the smooth non-climbable variant beside it; the v2 player for scale.
##   xvfb-run ... --rendering-method forward_plus res://tests/cliff_kit_shot.tscn  -> /tmp/cliff_kit_{a,b,c}.png
## Also prints each piece's `climbable` node metadata (glTF extras) so World can rely on it.

const DIR := "res://assets/custom/environment/cliffs/"
var cam: Camera3D
var root: Node3D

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

func _piece(name: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var ps := load(DIR + name + ".glb") as PackedScene
	if ps == null:
		push_error("missing " + name)
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation.y = deg_to_rad(yaw)
	root.add_child(n)
	if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		load("res://src/lookdev/lookdev.gd").call("apply", n, "nature")
	return n

func _build() -> void:
	# an 18 m band: 8 + 6 + 4, three columns wide (18 m), cap on top; walls face -Z, so the camera sits at -Z
	var stacks := [["cliff_wall_8a", "cliff_wall_6", "cliff_wall_4"], ["cliff_wall_8b", "cliff_wall_6", "cliff_wall_4"], ["cliff_wall_8a", "cliff_wall_4", "cliff_wall_6"]]
	var hs := {"cliff_wall_4": 4.0, "cliff_wall_6": 6.0, "cliff_wall_8a": 8.0, "cliff_wall_8b": 8.0}
	for c in 3:
		var y := 0.0
		for nm in stacks[c]:
			_piece(nm, Vector3(-6.0 + c * 6.0, y, 0.0))
			y += float(hs[nm])
		_piece("cliff_cap", Vector3(-6.0 + c * 6.0, y, 0.0))
	_piece("cliff_corner_out_8", Vector3(10.5, 0.0, -1.5))
	_piece("cliff_corner_out_8", Vector3(10.5, 8.0, -1.5))
	for c in 3:
		_piece("cliff_foot", Vector3(-6.0 + c * 6.0, 0.0, 0.0))      # battered foot at the bottom of each column
	_piece("cliff_ledge", Vector3(-1.5, 8.0, -2.0))        # resting ledge on the 8 m course
	_piece("cliff_boulder", Vector3(-4.0, 0.0, -5.4), 25.0)
	_piece("cliff_scree", Vector3(5.0, 0.0, -4.0))
	_piece("cliff_wall_smooth_6", Vector3(-16.5, 0.0, 0.0))
	_piece("cliff_wall_smooth_6", Vector3(-16.5, 6.0, 0.0))
	_piece("cliff_corner_in_8", Vector3(-11.0, 0.0, 1.5), 0.0)
	# the player, 1.86 m, at the foot of the climb
	if ClassDB.class_exists("CharacterModel") or ResourceLoader.exists("res://src/player/character_model.gd"):
		var cm: Node3D = load("res://src/player/character_model.gd").new()
		cm.position = Vector3(1.6, 0.0, -4.9)
		cm.rotation.y = 0.0
		root.add_child(cm)
		if cm.has_method("play"): cm.play("Idle", true)
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".glb"):
			var n := (load(DIR + f) as PackedScene).instantiate()
			print("[cliffs] %s climbable=%s" % [f, str(climbable_of(n))])
			n.free()

## How World reads the flag: Godot imports glTF node extras as metadata ("extras" dict) on the piece's mesh node.
static func climbable_of(n: Node) -> Variant:
	for c in [n] + n.get_children():
		if c.has_meta("extras") and (c.get_meta("extras") as Dictionary).has("climbable"):
			return bool(c.get_meta("extras").climbable)
		if c.has_meta("climbable"):
			return bool(c.get_meta("climbable"))
	return null

func _look(from: Vector3, to: Vector3, path: String) -> void:
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[cliffs] saved ", path)

func _shots() -> void:
	await get_tree().create_timer(1.5).timeout
	await _look(Vector3(4.0, 7.0, -34.0), Vector3(-2.0, 9.0, 0.0), "/tmp/cliff_kit_a.png")        # whole band + smooth variant
	await _look(Vector3(4.2, 1.9, -11.5), Vector3(0.5, 4.0, -1.5), "/tmp/cliff_kit_b.png")         # player at the foot, holds up close
	await _look(Vector3(1.5, 11.0, -8.0), Vector3(-1.5, 8.3, -1.8), "/tmp/cliff_kit_c.png")       # resting ledge from above
