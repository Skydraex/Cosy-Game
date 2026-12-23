extends Node
## RenderOccluders (Rendering & Lighting, SPEC v26): occlusion culling for the village.
## Godot's occlusion culling skips drawing anything hidden behind an occluder (CPU-side depth test, fewer draw calls).
## No baking is needed: each solid Lookdev building (bakery, houses, mill... GLBs with no interior) gets one BoxOccluder3D
## inside its walls, below the roof slope. Walk-in buildings get none (you can see into them through doors and arches;
## Performance's HLOD proxies cover them). Requires rendering/occlusion_culling/use_occlusion_culling (project.godot).

const BUILDINGS := "res://assets/custom/environment/buildings/"
const SKIP := ["home_gate", "well", "notice_board", "windmill"]   # open or thin shapes: nothing solid to hide behind
const MIN_SIDE := 3.0

var occluders: Array = []
var _enabled := true

func _ready() -> void:
	if Events.has_signal("world_ready"):
		Events.world_ready.connect(build)
	build.call_deferred()

func set_enabled(on: bool) -> void:
	_enabled = on
	for o in occluders:
		if is_instance_valid(o): o.visible = on

func build() -> void:
	if not ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling", false): return
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		var path := String(n.scene_file_path)
		if not path.begins_with(BUILDINGS): continue
		if n.has_node("RenderOccluder"): continue
		var base := path.get_file().get_basename()
		var skip := false
		for s in SKIP:
			if base.begins_with(s): skip = true
		if skip: continue
		var a := _local_aabb(n)
		if a.size.x < MIN_SIDE or a.size.z < MIN_SIDE or a.size.y < MIN_SIDE: continue
		var box := BoxOccluder3D.new()
		# inside the walls (porches, eaves, beams and window frames stick out), up to where the roof starts to slope
		box.size = Vector3(a.size.x * 0.78, a.size.y * 0.6, a.size.z * 0.78)
		var oi := OccluderInstance3D.new()
		oi.name = "RenderOccluder"
		oi.occluder = box
		oi.position = Vector3(a.get_center().x, a.position.y + 0.25 + box.size.y * 0.5, a.get_center().z)
		oi.visible = _enabled
		n.add_child(oi)
		occluders.append(oi)

static func _local_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var p: Node = m
		while p != n and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var a: AABB = xf * m.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out
