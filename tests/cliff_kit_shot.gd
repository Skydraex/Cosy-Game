extends Node
## Cliff kit review shots (SPEC v32, Props): the kit assembled into an 18 m climb band with a cap, a resting ledge, corners,
## a boulder + scree at the foot (v4: the smooth variant is gone); the v2 player for scale.
##   xvfb-run ... --rendering-method forward_plus res://tests/cliff_kit_shot.tscn  -> /tmp/cliff_kit_{a,b,c,d,e}.png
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
	# a band of 4 columns with different heights, depths and slight turns (no two line up); each piece above another is pushed
	# back by (base_front_m - top_front_m of the piece below) from cliffs.json so the ledges recess as the cliff rises
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cliffs.json")).pieces
	var hs := {"cliff_wall_4": 4.0, "cliff_wall_6": 6.0, "cliff_wall_8a": 8.0, "cliff_wall_8b": 8.0}
	var cols := [[["cliff_wall_8a", "cliff_wall_6", "cliff_wall_4"], -9.0, 0.3, -4.0], [["cliff_wall_8b", "cliff_wall_8a"], -3.0, -0.4, 3.0],
		[["cliff_wall_6", "cliff_wall_8b", "cliff_wall_6"], 3.0, 0.5, -2.5], [["cliff_wall_8a", "cliff_wall_4"], 9.0, -0.2, 5.0]]
	for col in cols:
		var y := 0.0
		var z: float = col[2]
		var prev := ""
		for nm in col[0]:
			if prev != "":
				z += float(meta[prev].base_front_m) - float(meta[prev].top_front_m)
			_piece(nm, Vector3(col[1], y, z), col[3])
			y += float(hs[nm])
			prev = nm
		z += float(meta[prev].base_front_m) - float(meta[prev].top_front_m)
		_piece("cliff_cap", Vector3(col[1], y, z + 0.8), col[3])
		_piece("cliff_foot", Vector3(col[1], 0.0, col[2]), col[3])
	_piece("cliff_corner_out_8", Vector3(13.3, 0.0, -1.2), 4.0)
	_piece("cliff_ledge", Vector3(-3.0, 8.0, -2.4 + 1.0))
	_piece("cliff_boulder", Vector3(-6.0, 0.0, -7.6), 25.0)
	_piece("cliff_corner_in_8", Vector3(-13.6, 0.0, 1.5), 0.0)
	# the player, 1.86 m, at the foot of the climb
	if ClassDB.class_exists("CharacterModel") or ResourceLoader.exists("res://src/player/character_model.gd"):
		var cm: Node3D = load("res://src/player/character_model.gd").new()
		cm.position = Vector3(0.5, 0.0, -7.2)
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
	await _look(Vector3(4.0, 7.0, -36.0), Vector3(-1.0, 9.0, 0.0), "/tmp/cliff_kit_a.png")        # whole band
	await _look(Vector3(3.5, 2.0, -14.5), Vector3(-0.5, 4.5, -2.0), "/tmp/cliff_kit_b.png")         # player at the foot, holds up close
	await _look(Vector3(0.0, 11.5, -9.0), Vector3(-2.5, 8.3, -1.5), "/tmp/cliff_kit_c.png")
	await _look(Vector3(8.0, 9.0, -48.0), Vector3(0.0, 9.0, 0.0), "/tmp/cliff_kit_d.png")         # 40 m squint view
	await _look(Vector3(-1.5, 5.5, -7.0), Vector3(-1.5, 4.5, -2.0), "/tmp/cliff_kit_e.png")         # moss caps + vines close-up
