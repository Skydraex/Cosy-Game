## Headless check of the hair kit spring: tools/godot.sh --headless -s res://assets/custom/characters/v2/kits/hair/tests/spring_test.gd
extends SceneTree

const HairSpring = preload("res://assets/custom/characters/v2/kits/hair/hair_spring.gd")
const HairKit = preload("res://assets/custom/characters/v2/kits/hair/hair_kit.gd")

func _initialize() -> void:
	var body: Node3D = (load("res://assets/custom/characters/v2/body/slim.glb") as PackedScene).instantiate()
	root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var hair: Node = (load("res://assets/custom/characters/v2/kits/hair/long_curls_spring.glb") as PackedScene).instantiate()
	var n := HairSpring.add_chains(sk, hair)
	print("HAIRTEST chains bones added: ", n)
	for mi in hair.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.get_parent().remove_child(m)
		sk.add_child(m)
		m.skeleton = NodePath("..")
	HairKit.apply(sk, Color("#7a4a2c"))
	var tun := {}
	for s in HairKit.styles():
		if s.get("id") == "long_curls":
			tun = s.get("spring_tuning", {})
	var spring = HairSpring.attach(sk, tun)
	var head := sk.find_bone("Head")
	var tip := sk.find_bone("HairB_3")
	for f in 120:
		var yaw := sin(f / 20.0) * 0.5
		sk.set_bone_pose_rotation(head, sk.get_bone_rest(head).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, yaw))
		await process_frame
		if f % 20 == 0:
			print("HAIRTEST f=", f, " tip=", sk.get_bone_global_pose(tip).origin)
	print("HAIRTEST done ok")
	quit()
