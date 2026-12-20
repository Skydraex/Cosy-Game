class_name WildRipples
extends MultiMeshInstance3D
## Pool of expanding ripple rings on the water (one MultiMesh, one draw call).
## emit(pos, size, life): pos.y should be the water surface.

const MAX := 96

var _pos: Array[Vector3] = []
var _size: Array[float] = []
var _age: Array[float] = []
var _life: Array[float] = []
var _next := 0

func _ready() -> void:
	name = "Ripples"
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/wildlife/wl_ripple.gdshader")
	q.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MAX
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in MAX:
		_pos.append(Vector3.ZERO)
		_size.append(0.0)
		_age.append(1.0)
		_life.append(1.0)
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3.ZERO))
		multimesh.set_instance_custom_data(i, Color(1, 0, 0, 0))
	# huge AABB so it never gets culled as a whole
	custom_aabb = AABB(Vector3(-250, -50, -250), Vector3(500, 100, 500))

func emit(p: Vector3, size: float, life := 1.6) -> void:
	var i := _next
	_next = (_next + 1) % MAX
	_pos[i] = p + Vector3(0, 0.03, 0)
	_size[i] = size
	_age[i] = 0.0
	_life[i] = life

func _process(delta: float) -> void:
	for i in MAX:
		if _age[i] >= 1.0:
			continue
		_age[i] = minf(1.0, _age[i] + delta / _life[i])
		var a := _age[i]
		var s := _size[i] * (0.4 + a * 0.9)
		if a >= 1.0:
			s = 0.0001
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, 1, s)), _pos[i]))
		multimesh.set_instance_custom_data(i, Color(a, 0, 0, 0))
