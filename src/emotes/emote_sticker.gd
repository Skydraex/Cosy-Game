extends Node3D
## A quick-emote sticker (SPEC v30) floating over a player's head: pops in with an elastic overshoot, bobs and does
## its own little motion (a wave wiggles, a heart beats, a sparkle twinkles…), then fades. LIFE seconds in all.
## Always readable, the P46 way (same approach as NpcBubble): drawn with no depth test so ceilings never cut it, kept
## under the ceiling indoors (or beside the head when the gap is too small), faded when the player is hidden from the
## camera (ray test) and with distance. Billboarded in the shader; a near-constant screen size between NEAR and FAR.
## Lives under the Emotes node (not the player), follows `target` every frame.

const LIFE := 2.5
const SIZE := 0.62               # metres at NEAR
const NEAR := 6.0
const FAR := 30.0                # gone beyond this
const ABOVE_HEAD := 0.62         # sticker centre above the head bone
const CEIL_ABOVE_FLOOR := 3.35   # kit ceiling height above a room floor (Interiors / Housing, as NpcBubble)

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float alpha = 1.0;
uniform float spin = 0.0;          // radians, in the screen plane
void vertex() {
	// billboard: keep the node's position and scale, face the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	float c = cos(spin), n = sin(spin);
	VERTEX.xy = mat2(vec2(c, n), vec2(-n, c)) * VERTEX.xy * s;
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a * alpha;
}
"""

static var _shader: Shader

var target: Node3D
var sticker_id := ""
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0
var _seen := 1.0
var _seen_target := 1.0
var _ray_cd := 0.0

## Builds a sticker following `who`. tex may be null (tests): the sticker still lives and expires.
static func make(who: Node3D, id: String, tex: Texture2D) -> Node3D:
	var s = load("res://src/emotes/emote_sticker.gd").new()
	s.target = who
	s.sticker_id = id
	s.name = "Sticker_" + id
	s._build(tex)
	return s

func _build(tex: Texture2D) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 20
	if tex: _mat.set_shader_parameter("tex", tex)
	_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_mesh.mesh = q
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.scale = Vector3.ONE * 0.001
	add_child(_mesh)

func age() -> float:
	return _t

func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE or target == null or not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var head := _head_of(target)
	var base := head + Vector3.UP * ABOVE_HEAD
	# grow a little with distance so it stays readable, fade out far away
	var dist := cam.global_position.distance_to(base) if cam else NEAR
	var size := SIZE * clampf(dist / NEAR, 1.0, 2.2) if dist > NEAR else SIZE
	var dist_fade := 1.0 - smoothstep(FAR * 0.75, FAR, dist)
	# motion: elastic pop, bob, per-sticker flourish, fade
	var pop := _elastic(clampf(_t / 0.42, 0.0, 1.0))
	var fade := 1.0 - smoothstep(LIFE - 0.55, LIFE, _t)
	var bob := sin(_t * TAU * 0.9) * 0.04
	var spin := 0.0
	var sx := 1.0
	var off := Vector3.ZERO
	var right := cam.global_transform.basis.x if cam else Vector3.RIGHT
	match sticker_id:
		"st_heart": sx = 1.0 + 0.09 * maxf(0.0, sin(_t * TAU * 1.6))                 # heartbeat
		"st_wave": spin = sin(_t * TAU * 2.2) * 0.30                                   # waving
		"st_come_here": off.y += absf(sin(_t * TAU * 1.6)) * 0.07                    # "over here!" bounce
		"st_exclaim": off.y += maxf(0.0, sin(minf(_t, 0.9) * TAU * 1.7)) * 0.10 * (1.0 - minf(_t, 0.9))   # startled hop
		"st_question": spin = sin(_t * TAU * 0.8) * 0.16
		"st_sparkle":
			spin = _t * 0.9
			sx = 1.0 + 0.12 * sin(_t * TAU * 2.4)
		"st_laugh": spin = sin(_t * TAU * 4.0) * 0.10                                  # giggle shake
		"st_thumbs_up": off.y += absf(sin(_t * TAU * 1.4)) * 0.05
		"st_follow_me": off += right * sin(_t * TAU * 1.2) * 0.08
		"st_thank_you": spin = sin(_t * TAU * 0.7) * 0.22
	# P46: indoors keep it under the ceiling, or beside the head when there is no room
	var ceil_y := _ceiling_at(head)
	var half := size * 0.5
	if ceil_y < INF and base.y + half + bob > ceil_y - 0.08:
		var drop := (base.y + half + bob) - (ceil_y - 0.08)
		var max_drop := ABOVE_HEAD - half * 0.4
		if drop <= max_drop:
			off.y -= drop
		else:
			off.y -= max_drop
			off += right * (half + 0.35)
	global_position = base + off + Vector3.UP * bob
	_mesh.scale = Vector3.ONE * size * pop * sx
	_ray_cd -= delta
	if _ray_cd <= 0.0 and cam:
		_ray_cd = 0.2
		_seen_target = 1.0 if _visible_from(cam, head) else 0.0
	_seen = move_toward(_seen, _seen_target, delta * 4.0)
	_mat.set_shader_parameter("alpha", fade * dist_fade * _seen * clampf(_t / 0.08, 0.0, 1.0))
	_mat.set_shader_parameter("spin", spin)

static func _elastic(t: float) -> float:
	if t <= 0.0: return 0.0
	if t >= 1.0: return 1.0
	return pow(2.0, -9.0 * t) * sin((t * 10.0 - 0.75) * TAU / 3.0) + 1.0

static func _head_of(p: Node3D) -> Vector3:
	var m = p.get("model")
	if m and m is Node and (m as Node).has_method("head_position"):
		return m.head_position()
	return p.global_position + Vector3.UP * 1.7

## Ceiling height (world y) over `p` when it is inside a building, else INF (same rule as NpcBubble, P46).
func _ceiling_at(p: Vector3) -> float:
	if not is_inside_tree(): return INF
	if ResourceLoader.exists("res://src/interiors/village_interiors.gd"):
		var b: Node3D = VillageInteriors.building_at(p, 0.2)
		if b: return b.global_position.y + CEIL_ABOVE_FLOOR
	var h := get_tree().get_first_node_in_group("housing")
	if h and h.has_method("is_inside") and h.is_inside(p):
		var fy: float = float(h.floor_height(p)) if h.has_method("floor_height") else HouseKit.FLOOR_Y
		return fy - HouseKit.FLOOR_Y + CEIL_ABOVE_FLOOR
	return INF

func _visible_from(cam: Camera3D, head: Vector3) -> bool:
	if target == get_tree().get_first_node_in_group("local_player"): return true     # your own: always
	if ResourceLoader.exists("res://src/interiors/village_interiors.gd"):
		var b: Node3D = VillageInteriors.building_at(head, 0.3)
		if b and b.get("inside"): return true
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var to := head + (from - head).normalized() * 0.45
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if target is CollisionObject3D: q.exclude = [(target as CollisionObject3D).get_rid()]
	return space.intersect_ray(q).is_empty()
