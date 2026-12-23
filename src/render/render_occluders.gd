extends Node
## RenderOccluders (Rendering & Lighting, SPEC v26): occlusion culling for the village.
## Godot's occlusion culling skips drawing anything hidden behind an occluder (CPU-side depth test, fewer draw calls).
## No baking is needed: each solid Lookdev building (bakery, houses, mill... GLBs with no interior) gets one BoxOccluder3D
## inside its walls, below the roof slope. Walk-in buildings get none (you can see into them through doors and arches;
## Performance's HLOD proxies cover them). Requires rendering/occlusion_culling/use_occlusion_culling (project.godot).

const BUILDINGS := "res://assets/custom/environment/buildings/"
const SKIP := ["home_gate", "home_garden_gate", "well", "notice_board", "windmill"]   # SPEC v34: the garden gate too   # open or thin shapes: nothing solid to hide behind
## P79: stilts, piers, decks and stalls you can walk under or into: a box in their bounds hides the world from under them.
const SKIP_STRUCTURES := ["fishing_hut", "bridge", "market_stall", "wardrobe_booth", "lamp_post"]
const MIN_SIDE := 3.0

var occluders: Array = []
var _enabled := true
var skipped_open: Array = []       # building scene names left without an occluder because they have an open bay (P50)
const GUARD_GROW := 1.5            # an occluder switches off while the camera or the player is within this of its box (P50)
var _guard_t := 0.0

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
		for s in SKIP + SKIP_STRUCTURES:
			if base.begins_with(s): skip = true
		if skip: continue
		# P50: a building with an open bay or archway (Lookdev marks doorways "DoorVolume_<i>_open") is not solid: you stand in
		# it and look out of it, so a box inside its walls would hide the world (camera inside) or you (player inside).
		if _has_open_doorway(n):
			skipped_open.append(base)
			continue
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

static func _has_open_doorway(n: Node) -> bool:
	for c in n.find_children("DoorVolume_*", "", true, false):
		if String(c.name).to_lower().contains("open"): return true
	return false

## Safety net for any shape the rules above miss: an occluder never stays on while the camera or the local player is in
## (or right next to) its box. Checked 10x a second; tests call guard() directly.
func _process(delta: float) -> void:
	_guard_t -= delta
	if _guard_t > 0.0 or occluders.is_empty(): return
	_guard_t = 0.1
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var me: Node3D = null
	var net := get_tree().root.get_node_or_null("Net")
	if net and net.has_method("local_player"):
		me = net.call("local_player") as Node3D
	guard(cam.global_position if cam else null, me.global_position if me else null)

func guard(cam_pos, player_pos) -> void:
	for o in occluders:
		if not is_instance_valid(o): continue
		var oi := o as OccluderInstance3D
		var inside := (cam_pos != null and _in_box(oi, cam_pos)) or (player_pos != null and _in_box(oi, player_pos))
		oi.visible = _enabled and not inside

static func _in_box(oi: OccluderInstance3D, p: Vector3) -> bool:
	var box := oi.occluder as BoxOccluder3D
	if box == null: return false
	var lp := oi.global_transform.affine_inverse() * p
	var h := box.size * 0.5 + Vector3.ONE * GUARD_GROW
	return absf(lp.x) <= h.x and absf(lp.y) <= h.y and absf(lp.z) <= h.z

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
