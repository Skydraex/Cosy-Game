class_name HouseFx
extends RefCounted
## Small housing effects: dust puffs and sound hooks (degrades gracefully if Sfx/Audio is missing).

const AUDIO_PATH := "res://src/audio/audio.gd"
const SFX_PATH := "res://src/gameplay/sfx.gd"
static var _audio = null
static var _sfx = null
static var _dust_mat: StandardMaterial3D = null

static func _script_with(path: String, method: String):
	if not ResourceLoader.exists(path): return false
	var s: Script = load(path)
	if s and s.get_script_method_list().any(func(m): return m.name == method):
		return s
	return false

## Audio team's Audio.<method>(args) if available. Returns true if called.
static func audio(method: String, args: Array) -> bool:
	if _audio == null: _audio = _script_with(AUDIO_PATH, "play")
	if _audio is Script and (_audio as Script).get_script_method_list().any(func(m): return m.name == method):
		_audio.callv(method, args)
		return true
	return false

static func sound(name: String, pos = null) -> void:
	if audio("play", [name, pos]): return
	if _sfx == null: _sfx = _script_with(SFX_PATH, "play")
	if _sfx is Script:
		_sfx.call("play", name, pos)

## Ring of soft cream dust blobs that billow out and fade.
static func dust(parent: Node, at: Vector3, radius: float, count := 14) -> void:
	if parent == null or not parent.is_inside_tree(): return
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_mat.albedo_color = Color(0.93, 0.86, 0.72, 0.42)
		_dust_mat.vertex_color_use_as_albedo = false
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 6
	for i in count:
		var a := TAU * i / count + randf() * 0.4
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := _dust_mat.duplicate() as StandardMaterial3D
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		var dir := Vector3(cos(a), 0, sin(a))
		mi.global_position = at + dir * radius * 0.7 + Vector3(0, 0.3, 0)
		var s := randf_range(0.5, 0.9)
		mi.scale = Vector3.ONE * s * 0.3
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position", mi.global_position + dir * randf_range(0.8, 1.6) + Vector3(0, randf_range(0.4, 1.0), 0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, "scale", Vector3.ONE * s * 1.3, 0.9).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)
