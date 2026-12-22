extends Node3D
## Catch showcase (DESIGN v14, playtest P27): no card. After a successful reel the character turns to the camera
## and holds the real fish up in both hands; the camera eases in to a flattering framing and back; the fish
## carries its own rarity effects; a small caption names it; then it is tucked away and ONLY THEN goes into the
## bag. Skippable after TUNING.skip_after seconds. The item is granted exactly once however the showcase ends
## (finished, skipped, aborted, node freed). Other players see the pose and the fish, never the camera or caption.
##
##   const FishingShowcase := preload("res://src/fishing/fishing_showcase.gd")     (no class_name: no class-cache dependency)
##   var sc := FishingShowcase.start(manager, player, info)        # info from FishingManager.prepare_catch
##   await sc.finished
##   FishingShowcase.start(manager, other_player, {"id": ..., "size": ...}, true)   # spectator view of a friend's catch
## Other catches (bugs, DESIGN v14 "show-the-catch beat") reuse it with a custom info:
##   {"custom": true, "model": Node3D, "name": "Ladybug", "stars": 1, "rarity": "Common", "badge": "New!",
##    "camera": false, "times": {"lift": 0.3, "present": 0.5, "hold": 0.9, "tuck": 0.4}}     (nothing is granted)

signal finished

const SELF_PATH := "res://src/fishing/fishing_showcase.gd"
const TUNING := {
	"lift": 0.55,            # s: both hands gather the fish in, slight crouch (anticipation)
	"present": 0.65,         # s: turn to the camera and raise it
	"hold": 1.35,            # s: hold for every catch
	"hold_new_species": 0.9, # s extra for a first catch
	"hold_rare": 0.7,        # s extra for 4 stars and up
	"tuck": 0.6,             # s: lower it to the bag
	"skip_after": 0.6,       # s before a click / E / Space / Esc may skip
	"skip_tuck": 0.28,       # s: shortened tuck after a skip
	"cam_in": 0.6,           # s camera ease in
	"cam_out": 0.5,          # s camera ease back
	"cam_distance": 2.6,     # m from the character (plus a little for long fish)
	"cam_fov": 40.0,
	"cam_height": 0.66,      # focus height as a fraction of the character's height
	"min_length": 0.16,      # m: shown fish length clamp (catch size in metres otherwise)
	"max_length": 1.25,
}
const FX_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;
// Additive overlay on the fish: rarity-coloured rim glow plus a highlight band sweeping from head to tail.
uniform vec4 tint : source_color = vec4(1.0);
uniform float rim = 0.0;
uniform float shimmer = 0.0;
uniform float span = 0.8;       // fish length in mesh space
uniform float wet = 0.25;       // faint wet sheen every fresh catch has
varying float along;
void vertex() { along = VERTEX.z; }
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float u = along / max(span, 0.01) + 0.5;
	float band = fract(TIME * 0.42) * 2.8 - 0.9;
	float sweep = exp(-pow((u - band) * 5.5, 2.0));
	ALBEDO = tint.rgb * (fres * rim + sweep * shimmer) + vec3(0.75, 0.9, 1.0) * fres * wet;
}
"""
const RAYS_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(abs(sin(a * 5.0 + TIME * 0.5)), 5.0) * 0.7 + pow(abs(sin(a * 9.0 - TIME * 0.33)), 9.0) * 0.5;
	float fall = smoothstep(1.0, 0.1, r);
	ALBEDO = tint.rgb * (rays * fall + smoothstep(0.55, 0.0, r) * 0.6) * strength;
}
"""

## Clips per phase, first that exists (the new showcase clips, then older stand-ins).
const CLIPS := {
	"lift": ["hv/fish_lift", "hv/fish_show", "Cheer"],
	"present": ["hv/fish_present", "hv/fish_show", "Cheer"],
	"hold": ["hv/fish_present_hold", "hv/fish_show", "Cheer"],
	"tuck": ["hv/fish_tuck", "Interact", "Idle"],
}
static var _clip_cache: Dictionary = {}
static var _fx_shader: Shader
static var _rays_shader: Shader

var manager: Node
var player: Node3D
var info: Dictionary = {}
var spectator := false
var granted := false
var done := false
var phase := "lift"              # lift, present, hold, tuck, done
var fish: Node3D
var two_hand := true

var _t := 0.0
var _t_lift := 0.55
var _t_present := 0.65
var _t_hold := 1.35
var _t_tuck := 0.6
var _skipped := false
var _locked := false
var _cam: Camera3D
var _gcam: Camera3D
var _cam_dir := Vector3(0, 0, 1)
var _caption: CanvasLayer
var _fish_len := 0.4
var _fish_h := 0.12
var _stars := 1
var _rc := Color.WHITE
var _fx_mats: Array = []
var _fx_nodes: Array = []
var _burst_done := false
var _hand_r := -1
var _hand_l := -1
var _skel: Skeleton3D
var _rest_scale := Vector3.ONE

static func start(mgr: Node, who: Node3D, catch_info: Dictionary, as_spectator := false) -> Node3D:
	if mgr == null or who == null or not is_instance_valid(who):
		return null
	var sc = (load(SELF_PATH) as Script).new()
	sc.manager = mgr
	sc.player = who
	sc.info = catch_info
	sc.spectator = as_spectator
	mgr.add_child(sc)
	return sc

static func clip(kind: String) -> String:
	if not _clip_cache.has(kind):
		var list: Array = CLIPS.get(kind, ["Idle"])
		_clip_cache[kind] = list[list.size() - 1]
		for a in list:
			if CharacterModel.has_animation(a):
				_clip_cache[kind] = a
				break
	return _clip_cache[kind]

## Shown length (m) for a catch of size_cm: the real size, clamped so tiny and huge fish still read.
static func display_length(size_cm: float) -> float:
	return clampf(size_cm / 100.0, float(TUNING.min_length), float(TUNING.max_length))

static func hold_seconds(stars: int, new_species: bool) -> float:
	return float(TUNING.hold) + (float(TUNING.hold_new_species) if new_species else 0.0) + (float(TUNING.hold_rare) if stars >= 4 else 0.0)

static func total_seconds(stars: int, new_species: bool) -> float:
	return float(TUNING.lift) + float(TUNING.present) + hold_seconds(stars, new_species) + float(TUNING.tuck)

func _ready() -> void:
	var id := String(info.get("id", "minnow"))
	var custom := bool(info.get("custom", false))
	var sp := {} if custom else FishingSpecies.get_fish(id)
	_stars = clampi(int(info.get("stars", sp.get("stars", 1))), 1, 5)
	_rc = info.get("color", FishingSpecies.RARITY_COLORS[_stars])
	var times: Dictionary = info.get("times", {})
	_t_lift = float(times.get("lift", TUNING.lift))
	_t_present = float(times.get("present", TUNING.present))
	_t_hold = float(times.get("hold", hold_seconds(_stars, bool(info.get("new_species", false)))))
	_t_tuck = float(times.get("tuck", TUNING.tuck))
	if custom and info.get("model") is Node3D:
		fish = Node3D.new()
		fish.add_child(info.model)
		var bb := FishingModels.aabb(fish)
		(info.model as Node3D).position -= bb.get_center()
		_fish_len = maxf(0.05, bb.size.z)
	else:
		_fish_len = display_length(float(info.get("size", 30.0)))
		fish = FishingModels.fish(id, _fish_len)
	fish.name = "ShowFish"
	add_child(fish)
	fish.top_level = true
	_fish_h = maxf(0.04, FishingModels.aabb(fish).size.y)
	_rest_scale = fish.scale
	_find_hands()
	two_hand = _hand_l >= 0 and _hand_r >= 0 and CharacterModel.has_animation("hv/fish_present")
	_apply_rarity_fx()
	if not spectator:
		if player.has_method("set_input_locked"):
			player.set_input_locked(true)
			_locked = true
		if bool(info.get("camera", true)):
			_start_camera()
		elif player.has_method("face_towards"):
			var vc := get_viewport().get_camera_3d()
			if vc:
				player.face_towards(vc.global_position)
		_play("lift", _t_lift + 0.05)
	_place_fish(0.0)

func _find_hands() -> void:
	var m = player.get("model")
	_skel = m.get("skeleton") if m else null
	if _skel == null:
		return
	for n in ["RightHandSlot", "handslot.r", "RightHand", "hand.r"]:
		_hand_r = _skel.find_bone(n)
		if _hand_r >= 0: break
	for n in ["LeftHandSlot", "handslot.l", "LeftHand", "hand.l"]:
		_hand_l = _skel.find_bone(n)
		if _hand_l >= 0: break

func _play(kind: String, dur: float) -> void:
	if spectator or not is_instance_valid(player) or not player.has_method("play_action"):
		return
	player.play_action(clip(kind), dur, "")

# ------------------------------------------------------------------ timeline
func _process(delta: float) -> void:
	if done:
		return
	if not is_instance_valid(player) or not player.is_inside_tree():
		finish_now()
		return
	_t += delta
	var t_present := _t_lift
	var t_hold := t_present + _t_present
	var t_tuck := t_hold + _t_hold
	var t_end := t_tuck + _t_tuck
	if phase == "lift" and _t >= t_present:
		phase = "present"
		_play("present", _t_present + 0.05)
		if not spectator:
			FishingFx.sound("catch_rare" if (_stars >= 3 or bool(info.get("in_pool", false))) else "catch")
			_show_caption()
	if phase == "present" and _t >= t_hold:
		phase = "hold"
		_play("hold", _t_hold + _t_tuck + 1.0)
		_reveal_burst()
	if phase == "hold" and _t >= t_tuck:
		phase = "tuck"
		_play("tuck", _t_tuck + 0.05)
		_hide_caption()
	if _t >= t_end:
		finish_now()
		return
	_place_fish(delta)
	_update_camera(t_tuck, t_end)
	_update_fx()

## Skip: jump to a short tuck. The fish still goes into the bag (finish_now grants).
func skip() -> void:
	if done or _skipped or _t < float(TUNING.skip_after):
		return
	_skipped = true
	if phase != "tuck":
		var t_tuck := _t_lift + _t_present + _t_hold
		_t_tuck = float(TUNING.skip_tuck)
		_t_hold -= t_tuck - _t          # cut the rest of the lift / present / hold
		phase = "tuck"
		_play("tuck", _t_tuck + 0.05)
		_hide_caption()

func _input(e: InputEvent) -> void:
	if spectator or done or _t < float(TUNING.skip_after):
		return
	var hit := false
	if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		hit = true
	elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		hit = true
	elif e.is_action_pressed("interact") or (InputMap.has_action("use_tool") and e.is_action_pressed("use_tool")):
		hit = true
	if hit:
		get_viewport().set_input_as_handled()
		skip()

## Ends the showcase now, wherever it is: grants the catch (once), restores camera and input, frees itself.
func finish_now() -> void:
	if done:
		return
	done = true
	phase = "done"
	grant()
	_restore()
	finished.emit()
	queue_free()

## Puts the fish in the bag (XP, journal, bait, signals). Safe to call more than once.
func grant() -> void:
	if granted or spectator or bool(info.get("custom", false)):
		return
	granted = true
	if manager and is_instance_valid(manager) and manager.has_method("grant_catch"):
		manager.grant_catch(info)
		if is_instance_valid(player) and fish and is_instance_valid(fish) and fish.is_inside_tree():
			FishingFx.sparkle(fish.global_position, _rc.lightened(0.3), 8, 0.7)
			FishingFx.sound("pickup", fish.global_position, -4.0)

func _restore() -> void:
	if _locked and is_instance_valid(player) and player.has_method("set_input_locked"):
		player.set_input_locked(false)
	_locked = false
	if _cam and is_instance_valid(_cam):
		if _cam.current and _gcam and is_instance_valid(_gcam):
			_gcam.make_current()
		_cam.queue_free()
	_cam = null
	if _caption and is_instance_valid(_caption):
		_caption.queue_free()
	_caption = null
	if not spectator and is_instance_valid(player) and player.has_method("cancel_action") and player.has_method("is_busy") and player.is_busy():
		player.cancel_action()

func _exit_tree() -> void:
	# freed from outside (session aborted, world closing): the catch is still the player's
	if not done:
		done = true
		grant()
		_restore()

# ------------------------------------------------------------------ fish in the hands
func _hand_pos(idx: int) -> Vector3:
	return _skel.global_transform * _skel.get_bone_global_pose(idx).origin

func _place_fish(_delta: float) -> void:
	if fish == null or not is_instance_valid(fish):
		return
	var up := Vector3.UP
	var fwd: Vector3 = player.get_forward() if player.has_method("get_forward") else -player.global_transform.basis.z
	var pos := player.global_position + Vector3(0, 1.15, 0) + fwd * 0.35
	var z := fwd.cross(up).normalized()        # fish lies across the body
	if _skel and is_instance_valid(_skel) and _hand_r >= 0:
		var r := _hand_pos(_hand_r)
		if two_hand:
			var l := _hand_pos(_hand_l)
			pos = (l + r) * 0.5 + up * (_fish_h * 0.5 + 0.012)
			var across := r - l
			across.y *= 0.35                       # keep the fish close to level even if the hands aren't
			if across.length() > 0.02:
				z = across.normalized()
		else:
			pos = r + up * (_fish_h * 0.5 + 0.03)
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var b := Basis(x, y, z)
	# fresh out of the water it flops, then lies still to be admired
	var lively := clampf(1.0 - _t / (_t_lift + _t_present + 0.5), 0.0, 1.0)
	b = b * Basis(Vector3.RIGHT, sin(_t * 21.0) * 0.16 * lively) * Basis(Vector3.UP, sin(_t * 17.0 + 1.0) * 0.10 * lively)
	var s := 1.0
	var t_tuck := _t_lift + _t_present + _t_hold
	if _t < 0.12:
		s = lerpf(0.75, 1.0, _t / 0.12)
	elif _t > t_tuck:
		# tucked away: slides down toward the bag at the hip and is gone
		var k := clampf((_t - t_tuck) / maxf(0.05, _t_tuck), 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var hip := player.global_position + Vector3(0, 0.95, 0) + fwd.cross(up) * 0.22 - fwd * 0.05
		if e > 0.45:
			pos = pos.lerp(hip, (e - 0.45) / 0.55)
		s = lerpf(1.0, 0.08, clampf((e - 0.5) / 0.5, 0.0, 1.0))
	fish.global_transform = Transform3D(b.scaled(_rest_scale * s), pos)

# ------------------------------------------------------------------ camera (local player only)
func _start_camera() -> void:
	var pc = player.get("camera")
	_gcam = pc.get_camera() if (pc and pc.has_method("get_camera")) else get_viewport().get_camera_3d()
	if _gcam == null or not is_instance_valid(_gcam) or DisplayServer.get_name() == "headless":
		_gcam = null
		return
	var focus := _focus()
	var d := _gcam.global_position - focus
	d.y = 0
	if d.length() < 0.3:
		d = player.get_forward() if player.has_method("get_forward") else Vector3(0, 0, 1)
	_cam_dir = d.normalized()
	if player.has_method("face_towards"):
		player.face_towards(focus + _cam_dir * 6.0)
	_cam = Camera3D.new()
	_cam.name = "ShowcaseCam"
	add_child(_cam)
	_cam.top_level = true
	_cam.global_transform = _gcam.global_transform
	_cam.fov = _gcam.fov
	_cam.near = _gcam.near
	_cam.far = _gcam.far
	_cam.cull_mask = _gcam.cull_mask
	_cam.attributes = _gcam.attributes
	_cam.environment = _gcam.environment
	_cam.make_current()

func _char_height() -> float:
	var m = player.get("model")
	if m and m.has_method("head_position"):
		return clampf(m.head_position().y - player.global_position.y + 0.14, 1.0, 2.2)
	return 1.8

func _focus() -> Vector3:
	return player.global_position + Vector3(0, _char_height() * float(TUNING.cam_height), 0)

func _update_camera(t_tuck: float, t_end: float) -> void:
	if _cam == null or _gcam == null or not is_instance_valid(_gcam):
		return
	var w := smoothstep(0.0, 1.0, clampf(_t / float(TUNING.cam_in), 0.0, 1.0))
	var out_len := minf(float(TUNING.cam_out), t_end - t_tuck)
	if _t > t_end - out_len:
		w = minf(w, smoothstep(0.0, 1.0, clampf((t_end - _t) / maxf(0.05, out_len), 0.0, 1.0)))
	var focus := _focus()
	var side := _cam_dir.cross(Vector3.UP)
	var pos := focus + _cam_dir * (float(TUNING.cam_distance) + _fish_len * 0.55) + Vector3(0, 0.16, 0) + side * 0.18
	var target := Transform3D(Basis.IDENTITY, pos).looking_at(focus + side * 0.10 + Vector3(0, -0.04, 0), Vector3.UP)
	var live := _gcam.global_transform
	_cam.global_transform = live.interpolate_with(target, w)
	_cam.fov = lerpf(_gcam.fov, float(TUNING.cam_fov), w)

# ------------------------------------------------------------------ rarity effects (on the fish itself)
static func fx_shader() -> Shader:
	if _fx_shader == null:
		_fx_shader = Shader.new()
		_fx_shader.code = FX_SHADER
	return _fx_shader

## What each rarity shows. Kept as data so tests and the brief agree.
static func fx_for(stars: int) -> Dictionary:
	stars = clampi(stars, 1, 5)
	return {
		"wet": 0.25,
		"shimmer": [0.0, 0.35, 0.55, 0.8, 1.1][stars - 1],
		"rim": [0.0, 0.0, 0.7, 1.1, 1.6][stars - 1],
		"sparkles": [0, 0, 0, 7, 14][stars - 1],
		"light": [0.0, 0.0, 0.0, 0.7, 1.4][stars - 1],
		"rays": stars >= 5,
		"burst": [0, 0, 8, 16, 30][stars - 1],
	}

func _apply_rarity_fx() -> void:
	var fx := fx_for(_stars)
	var mat := ShaderMaterial.new()
	mat.shader = fx_shader()
	mat.set_shader_parameter("tint", _rc.lightened(0.25))
	mat.set_shader_parameter("rim", float(fx.rim))
	mat.set_shader_parameter("shimmer", float(fx.shimmer))
	mat.set_shader_parameter("wet", float(fx.wet))
	mat.set_shader_parameter("span", maxf(0.05, FishingModels.aabb(fish.get_child(0) as Node3D).size.z if fish.get_child_count() > 0 else 0.8))
	_overlay(fish, mat)
	_fx_mats.append(mat)
	# water still dripping off it
	var drip := CPUParticles3D.new()
	drip.amount = 5
	drip.lifetime = 0.6
	drip.one_shot = false
	drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drip.emission_box_extents = Vector3(0.02, 0.01, _fish_len * 0.4)
	drip.direction = Vector3.DOWN
	drip.spread = 8.0
	drip.gravity = Vector3(0, -7.0, 0)
	drip.initial_velocity_min = 0.1
	drip.initial_velocity_max = 0.4
	var dq := QuadMesh.new()
	dq.size = Vector2(0.035, 0.06)
	drip.mesh = dq
	drip.material_override = _particle_mat(false)
	drip.color = Color(0.8, 0.93, 1.0, 0.8)
	fish.add_child(drip)
	_fx_nodes.append({"node": drip, "kind": "drip"})
	if int(fx.sparkles) > 0:
		var sp := CPUParticles3D.new()
		sp.amount = int(fx.sparkles)
		sp.lifetime = 1.1
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sp.emission_sphere_radius = maxf(0.18, _fish_len * 0.55)
		sp.gravity = Vector3(0, 0.25, 0)
		sp.initial_velocity_max = 0.08
		var sq := QuadMesh.new()
		sq.size = Vector2(0.07, 0.07)
		sp.mesh = sq
		sp.material_override = _particle_mat(true)
		var g := Gradient.new()
		var c := _rc.lightened(0.45)
		g.set_color(0, Color(c, 0.0))
		g.add_point(0.25, Color(c, 1.0))
		g.set_color(g.get_point_count() - 1, Color(c, 0.0))
		sp.color_ramp = g
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.2))
		cv.add_point(Vector2(0.25, 1.0))
		cv.add_point(Vector2(1, 0.0))
		sp.scale_amount_curve = cv
		fish.add_child(sp)
		_fx_nodes.append({"node": sp, "kind": "sparkle"})
	if float(fx.light) > 0.0:
		var l := OmniLight3D.new()
		l.light_color = _rc.lightened(0.2)
		l.light_energy = 0.0
		l.omni_range = 2.6
		l.shadow_enabled = false
		l.position = Vector3(0.25, 0.1, 0)
		fish.add_child(l)
		_fx_nodes.append({"node": l, "kind": "light", "energy": float(fx.light)})
	if bool(fx.rays):
		if _rays_shader == null:
			_rays_shader = Shader.new()
			_rays_shader.code = RAYS_SHADER
		var rays := MeshInstance3D.new()
		var q := QuadMesh.new()
		var sz := maxf(1.1, _fish_len * 2.4)
		q.size = Vector2(sz, sz)
		rays.mesh = q
		var rm := ShaderMaterial.new()
		rm.shader = _rays_shader
		rm.set_shader_parameter("tint", _rc.lightened(0.35))
		rm.set_shader_parameter("strength", 0.0)
		rays.material_override = rm
		rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rays.sorting_offset = -1.0
		fish.add_child(rays)
		_fx_nodes.append({"node": rays, "kind": "rays", "mat": rm})

func _particle_mat(additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GameplayFx.soft_texture()
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _overlay(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = m
	for c in n.get_children():
		_overlay(c, m)

func _update_fx() -> void:
	# effects come up as the fish is presented, and the drips stop once it has been held a moment
	var shown := smoothstep(0.0, 1.0, clampf((_t - _t_lift * 0.6) / 0.5, 0.0, 1.0))
	var t_tuck := _t_lift + _t_present + _t_hold
	if _t > t_tuck:
		shown *= 1.0 - clampf((_t - t_tuck) / maxf(0.05, _t_tuck * 0.6), 0.0, 1.0)
	for f in _fx_nodes:
		var n: Node = f.node
		if not is_instance_valid(n):
			continue
		match String(f.kind):
			"drip":
				(n as CPUParticles3D).emitting = _t < _t_lift + _t_present + 0.7
			"sparkle":
				(n as CPUParticles3D).emitting = shown > 0.5
			"light":
				(n as OmniLight3D).light_energy = float(f.energy) * shown * (0.9 + 0.1 * sin(_t * 5.0))
			"rays":
				(f.mat as ShaderMaterial).set_shader_parameter("strength", 0.55 * shown)

func _reveal_burst() -> void:
	if _burst_done or fish == null:
		return
	_burst_done = true
	var n := int(fx_for(_stars).burst)
	if n > 0:
		FishingFx.sparkle(fish.global_position, _rc.lightened(0.4), n, 0.4 + _stars * 0.04)     # small: the camera is close
		if not spectator and _stars >= 4:
			FishingFx.sound("sparkle", fish.global_position, -3.0)

# ------------------------------------------------------------------ caption (small, not a card)
static func caption_text(catch_info: Dictionary) -> Dictionary:
	var id := String(catch_info.get("id", "minnow"))
	var custom := bool(catch_info.get("custom", false))
	var sp := {} if custom else FishingSpecies.get_fish(id)
	var stars := clampi(int(catch_info.get("stars", sp.get("stars", 1))), 1, 5)
	var badge := String(catch_info.get("badge", ""))
	if bool(catch_info.get("new_species", false)): badge = "New!"
	elif bool(catch_info.get("new_best", false)): badge = "Best!"
	return {"name": String(catch_info.get("name", sp.get("name", id.capitalize()))),
		"size": "" if custom else FishingSpecies.format_size(float(catch_info.get("size", 0.0))),
		"stars": stars, "rarity": String(catch_info.get("rarity", FishingSpecies.RARITY[stars])), "badge": badge}

func _show_caption() -> void:
	if spectator or _caption != null:
		return
	var c := caption_text(info)
	_caption = CanvasLayer.new()
	_caption.layer = 40
	add_child(_caption)
	var pill := UiStyle.hud_panel(0.94, 22)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiStyle.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var pad := UiStyle.margin(4)
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_child(row)
	pill.add_child(pad)
	if String(c.badge) != "":
		var chip := UiStyle.panel(UiStyle.box(UiStyle.GOLD, 11, UiStyle.GOLD_DARK, 2, 0, 3))
		var sb := chip.get_theme_stylebox("panel") as StyleBoxFlat
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		var bl := UiStyle.label(String(c.badge), 16, Color.WHITE, "bold")
		UiStyle.outlined(bl, UiStyle.GOLD_DARK, 4)
		chip.add_child(bl)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
	row.add_child(UiStyle.label(String(c.name), 24, UiStyle.INK, "bold"))
	var stars_c := FishingFx.stars_control(int(c.stars), 5, 8.0, _rc, UiStyle.CREAM_3)
	stars_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stars_c)
	row.add_child(UiStyle.label(String(c.rarity), 16, _rc.darkened(0.2), "bold"))
	if String(c["size"]) != "":
		row.add_child(UiStyle.label(String(c["size"]), 18, UiStyle.INK_SOFT, "bold"))
	_caption.add_child(pill)
	pill.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(pill):
		return
	var vs := get_viewport().get_visible_rect().size
	pill.position = Vector2((vs.x - pill.size.x) / 2.0, vs.y * 0.74)
	pill.pivot_offset = pill.size / 2.0
	pill.scale = Vector2(0.9, 0.9)
	var tw := pill.create_tween().set_parallel(true)
	tw.tween_property(pill, "modulate:a", 1.0, 0.16)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _hide_caption() -> void:
	if _caption == null or not is_instance_valid(_caption) or _caption.get_child_count() == 0:
		return
	var pill := _caption.get_child(0) as Control
	pill.create_tween().tween_property(pill, "modulate:a", 0.0, 0.2)
