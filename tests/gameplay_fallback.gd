extends Node3D
## TEST-ONLY fallback for gameplay screenshot tests while other teams' parts are stubs.
## Adds (only if missing): a ground plane + light + sky, and a minimal Player implementing the
## SPEC Player API (play_action, face_towards, cancel_action, set_input_locked, is_local) on a
## KayKit Knight, registered as the local player. Never used by the shipping game.

class FallbackPlayer extends CharacterBody3D:
	var peer_id := 1
	var display_name := "Tester"
	var model: Node3D
	var anim: AnimationPlayer
	var hand: BoneAttachment3D
	var _held: Node3D
	var _busy := false
	var _cancel := false
	var _locked := false

	func is_local() -> bool: return true
	func is_busy() -> bool: return _busy
	func set_input_locked(v: bool) -> void: _locked = v
	func cancel_action() -> void: _cancel = true
	func get_aim_point() -> Vector3: return global_position - global_transform.basis.z * 1.6

	func _ready() -> void:
		add_to_group("player")
		add_to_group("local_player")
		model = load("res://assets/kaykit/characters/Knight.glb").instantiate()
		model.rotation.y = PI      # KayKit faces +Z; our forward is -Z
		add_child(model)
		for n in ["1H_Sword", "2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "Knight_Helmet", "Knight_Cape"]:
			var m := model.find_child(n, true, false)
			if m: m.visible = false
		anim = model.find_child("AnimationPlayer", true, false)
		hand = model.find_child("handslot_r", true, false)
		anim.play("Idle")
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 2.2
		cs.shape = cap
		cs.position.y = 1.1
		add_child(cs)
		Net.register_player_node(Net.my_id(), self)

	func face_towards(p: Vector3) -> void:
		var d := p - global_position
		d.y = 0
		if d.length() > 0.01:
			rotation.y = atan2(-d.x, -d.z)

	func play_action(a: String, duration: float = -1, held_model: String = "", _lock := true) -> void:
		_busy = true
		_cancel = false
		if _held: _held.queue_free(); _held = null
		if held_model != "" and ResourceLoader.exists(held_model):
			_held = load(held_model).instantiate()
			hand.add_child(_held)
		var len := anim.get_animation(a).length if anim.has_animation(a) else 1.0
		if duration < 0: duration = len
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if duration > len + 0.01 else Animation.LOOP_NONE
		anim.play(a, 0.15)
		var t := 0.0
		while t < duration and not _cancel:
			await get_tree().process_frame
			t += get_process_delta_time()
		anim.play("Idle", 0.2)
		if _held: _held.queue_free(); _held = null
		_busy = false

	func _physics_process(delta: float) -> void:
		if not is_on_floor():
			velocity.y -= 20.0 * delta
		else:
			velocity.y = 0
		move_and_slide()

static func ensure(tree: SceneTree) -> Node3D:
	var root := tree.root
	var wr := root.get_node_or_null("Main/WorldRoot")
	var parent: Node = wr if wr else root
	var me := Net.local_player()
	var world := root.get_node_or_null("Main/WorldRoot/World")
	var have_world := world != null and world.has_method("height_at")
	if not have_world and parent.get_node_or_null("GameplayFallbackEnv") == null:
		var env := Node3D.new()
		env.name = "GameplayFallbackEnv"
		parent.add_child(env)
		var ground := StaticBody3D.new()
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(600, 600)
		mi.mesh = pm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color("8cbf5a")
		gm.roughness = 1.0
		mi.material_override = gm
		ground.add_child(mi)
		var cs := CollisionShape3D.new()
		var ws := WorldBoundaryShape3D.new()
		cs.shape = ws
		ground.add_child(cs)
		env.add_child(ground)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.9, 0.7, 0)
		sun.shadow_enabled = true
		sun.light_energy = 1.2
		sun.light_color = Color("fff1d6")
		env.add_child(sun)
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_SKY
		var sky := Sky.new()
		var psm := ProceduralSkyMaterial.new()
		psm.sky_top_color = Color("5aa7e0")
		psm.sky_horizon_color = Color("cfe6f2")
		psm.ground_horizon_color = Color("cfe6f2")
		sky.sky_material = psm
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_energy = 0.8
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		we.environment = e
		env.add_child(we)
	if me == null:
		var p := FallbackPlayer.new()
		p.name = "FallbackPlayer"
		parent.add_child(p)
		p.global_position = Layout.SPAWN
		me = p
	if tree.root.get_viewport().get_camera_3d() == null:
		var cam := Camera3D.new()
		cam.name = "GameplayTestCam"
		cam.fov = 55
		parent.add_child(cam)
		cam.make_current()
	return me

## Point the active camera at `target` from an offset (works with any camera).
static func look(tree: SceneTree, target: Vector3, offset: Vector3) -> void:
	var cam: Camera3D = tree.root.get_node_or_null("GameplayShotCam")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "GameplayShotCam"
		cam.fov = 55
		tree.root.add_child(cam)
	cam.make_current()
	cam.global_position = target + offset
	cam.look_at(target, Vector3.UP)

## Teleport the local player next to a node, facing it.
static func place_near(player: Node3D, target: Vector3, dist := 1.8, side := Vector3(0, 0, 1)) -> void:
	var p := target + side.normalized() * dist
	p.y = target.y
	player.global_position = p
	if player is CharacterBody3D:
		player.velocity = Vector3.ZERO
	if player.has_method("face_towards"):
		player.face_towards(target)
