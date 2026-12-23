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
	# full showcase: first catch of a species, a personal best, 3 stars and up, or a pool catch (about 3 s)
	"lift": 0.45,            # s: both hands gather the fish in, slight crouch (anticipation)
	"present": 0.55,         # s: turn to the camera and raise it beside the head
	"hold": 1.5,             # s
	"hold_legend": 0.4,      # s extra for 5 stars
	"tuck": 0.5,             # s: lower it to the bag
	# quick lift for repeat catches of common fish (about 1.2 s)
	"quick_lift": 0.28, "quick_present": 0.32, "quick_hold": 0.30, "quick_tuck": 0.30,
	"quick_cam": 0.45,       # how far the camera goes toward the showcase framing on a quick lift (0..1)
	"skip_after": 0.6,       # s before a click / E / Space / Esc may skip
	"skip_tuck": 0.28,       # s: shortened tuck after a skip
	"cam_in": 0.55,          # s camera push in
	"cam_out": 0.45,         # s camera ease back
	"cam_distance": 2.0,     # m from the character: waist-up (plus a little for long fish)
	"cam_fov": 38.0,
	"cam_height": 0.72,      # focus height as a fraction of the character's height (the fish is held beside the head)
	"min_length": 0.32,      # m: shown fish length = base_length + catch size * length_gain, clamped
	"max_length": 0.85,
	"base_length": 0.30,
	"length_gain": 0.5,
	"find_tilt_deg": 28.0,   # custom items with info.tilt_to_camera (fishing finds): top tipped toward the camera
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
const HALO_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Soft halo BEHIND the fish, coloured by rarity: a ring, a faint fill, and slow rays for legendary fish.
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 0.0;
uniform float rays = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring = exp(-pow((r - 0.62) / 0.11, 2.0));
	float fill = smoothstep(0.8, 0.0, r) * 0.05;      // almost none: a filled centre read as a glow blob on her hand
	float ray = (pow(abs(sin(a * 6.0 + TIME * 0.45)), 6.0) * 0.6 + pow(abs(sin(a * 10.0 - TIME * 0.3)), 10.0) * 0.4) * smoothstep(1.0, 0.25, r) * rays;
	ALBEDO = tint.rgb * (ring * 0.85 + fill + ray * 0.7) * strength;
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
static var _halo_shader: Shader

var manager: Node
var player: Node3D
var info: Dictionary = {}
var spectator := false
var granted := false
var done := false
var phase := "lift"              # lift, present, hold, tuck, done
var fish: Node3D
var two_hand := true
var full := true                # full showcase (new / rare) or the quick lift for repeat catches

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
var _halo_root: Node3D
var _halo_mat: ShaderMaterial
var _faces: Array = []           # [[MeshInstance3D, blend shape index, value before]] for the smile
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
	return clampf(float(TUNING.base_length) + size_cm / 100.0 * float(TUNING.length_gain), float(TUNING.min_length), float(TUNING.max_length))

## Full showcase or the quick lift? Full for anything worth a look: new species, personal best, 3 stars and up, pool catches.
static func is_full(catch_info: Dictionary) -> bool:
	if bool(catch_info.get("custom", false)):
		return true
	var stars := int(catch_info.get("stars", FishingSpecies.get_fish(String(catch_info.get("id", "minnow"))).get("stars", 1)))
	return bool(catch_info.get("new_species", false)) or bool(catch_info.get("new_best", false)) or stars >= 3 or bool(catch_info.get("in_pool", false))

## Phase lengths for a catch: {lift, present, hold, tuck, full}.
static func plan(catch_info: Dictionary) -> Dictionary:
	if not is_full(catch_info):
		return {"lift": float(TUNING.quick_lift), "present": float(TUNING.quick_present), "hold": float(TUNING.quick_hold),
			"tuck": float(TUNING.quick_tuck), "full": false}
	var stars := int(catch_info.get("stars", FishingSpecies.get_fish(String(catch_info.get("id", "minnow"))).get("stars", 1)))
	return {"lift": float(TUNING.lift), "present": float(TUNING.present),
		"hold": float(TUNING.hold) + (float(TUNING.hold_legend) if stars >= 5 else 0.0), "tuck": float(TUNING.tuck), "full": true}

static func total_seconds(catch_info: Dictionary) -> float:
	var pl := plan(catch_info)
	return float(pl.lift) + float(pl.present) + float(pl.hold) + float(pl.tuck)

func _ready() -> void:
	var id := String(info.get("id", "minnow"))
	var custom := bool(info.get("custom", false))
	var sp := {} if custom else FishingSpecies.get_fish(id)
	_stars = clampi(int(info.get("stars", sp.get("stars", 1))), 1, 5)
	_rc = info.get("color", FishingSpecies.RARITY_COLORS[_stars])
	var times: Dictionary = info.get("times", {})
	var pl := plan(info)
	full = bool(pl.full)
	_t_lift = float(times.get("lift", pl.lift))
	_t_present = float(times.get("present", pl.present))
	_t_hold = float(times.get("hold", pl.hold))
	_t_tuck = float(times.get("tuck", pl.tuck))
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
	_find_faces()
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
	# a smile that arrives with the present and leaves with the tuck
	_set_smile(0.85 * smoothstep(0.0, 1.0, clampf((_t - t_present) / 0.3, 0.0, 1.0)) * (1.0 - clampf((_t - t_tuck) / maxf(0.05, _t_tuck), 0.0, 1.0)))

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
	_restore_faces()
	if _halo_root and is_instance_valid(_halo_root):
		_halo_root.queue_free()
	_halo_root = null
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
				# head (-Z of the model) points OUTWARD, away from the face; a long fish overhangs the outer hand,
				# never the inner one, so it stays clear of the face whatever its size
				z = -across.normalized()
				var overhang := _fish_len * 0.5 - across.length() * 0.5 - 0.04
				if overhang > 0.0:
					pos += across.normalized() * overhang
		else:
			pos = r + up * (_fish_h * 0.5 + 0.03)
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	var b := Basis(x, y, z)
	# fresh out of the water it flops, then lies still to be admired
	var lively := clampf(1.0 - _t / (_t_lift + _t_present + 0.5), 0.0, 1.0)
	b = b * Basis(Vector3.RIGHT, sin(_t * 21.0) * 0.16 * lively) * Basis(Vector3.UP, sin(_t * 17.0 + 1.0) * 0.10 * lively)
	if bool(info.get("tilt_to_camera", false)):
		# AD round 79: a find is shown off, not carried like a tray: tip its top toward the camera
		var tilt_axis := up.cross(fwd).normalized()
		if tilt_axis.length_squared() > 0.5:
			b = Basis(tilt_axis, deg_to_rad(float(TUNING.find_tilt_deg))) * b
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
	var w := smoothstep(0.0, 1.0, clampf(_t / float(TUNING.cam_in), 0.0, 1.0)) * (1.0 if full else float(TUNING.quick_cam))
	var out_len := minf(float(TUNING.cam_out), t_end - t_tuck)
	if _t > t_end - out_len:
		w = minf(w, smoothstep(0.0, 1.0, clampf((t_end - _t) / maxf(0.05, out_len), 0.0, 1.0)))
	var focus := _focus()
	var side := _cam_dir.cross(Vector3.UP)
	# `side` is the character's right once they face the camera: the fish is held on that side, so frame both
	var pos := focus + _cam_dir * (float(TUNING.cam_distance) + _fish_len * 0.35) + Vector3(0, 0.04, 0) + side * 0.22
	var target := Transform3D(Basis.IDENTITY, pos).looking_at(focus + side * 0.22, Vector3.UP)
	var live := _gcam.global_transform
	_cam.global_transform = live.interpolate_with(target, w)
	_cam.fov = lerpf(_gcam.fov, float(TUNING.cam_fov), w)

# ------------------------------------------------------------------ rarity effects (on the fish itself)
static func fx_shader() -> Shader:
	if _fx_shader == null:
		_fx_shader = Shader.new()
		_fx_shader.code = FX_SHADER
	return _fx_shader

## What each rarity shows. Kept as data so tests and the brief agree. Common fish are plain on purpose, so
## anything better is different at a glance.
static func fx_for(stars: int) -> Dictionary:
	stars = clampi(stars, 1, 5)
	return {
		"wet": 0.1,
		"shimmer": [0.0, 0.15, 0.25, 0.35, 0.45][stars - 1],      # highlight band sweeping along the fish
		"rim": [0.0, 0.0, 0.2, 0.3, 0.45][stars - 1],         # low: the fish keeps its own colours          # rarity-coloured edge light on the fish
		"halo": [0.0, 0.35, 0.6, 0.85, 1.0][stars - 1],         # soft ring BEHIND the fish
		"sparkles": [0, 0, 0, 8, 14][stars - 1],                # small, round the halo's edge
		"rays": stars >= 5,                                     # slow rays in the halo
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
	dq.size = Vector2(0.022, 0.045)
	drip.mesh = dq
	drip.material_override = _particle_mat(false)
	drip.color = Color(0.8, 0.93, 1.0, 0.7)
	fish.add_child(drip)
	_fx_nodes.append({"node": drip, "kind": "drip"})
	if float(fx.halo) <= 0.0 or bool(info.get("no_halo", false)):
		return      # info.no_halo (fishing finds, AD round 79): no glow behind the object, it lit her cheek and hair
	# halo: a quad that always faces the camera, kept a little BEHIND the fish
	if _halo_shader == null:
		_halo_shader = Shader.new()
		_halo_shader.code = HALO_SHADER
	_halo_root = Node3D.new()
	_halo_root.name = "Halo"
	add_child(_halo_root)
	_halo_root.top_level = true
	var quad := MeshInstance3D.new()
	var q := QuadMesh.new()
	var sz := maxf(0.55, _fish_len * 1.45)
	q.size = Vector2(sz, sz)
	quad.mesh = q
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = _halo_shader
	_halo_mat.set_shader_parameter("tint", _rc)
	_halo_mat.set_shader_parameter("strength", 0.0)
	_halo_mat.set_shader_parameter("rays", 1.0 if bool(fx.rays) else 0.0)
	quad.material_override = _halo_mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo_root.add_child(quad)
	_fx_nodes.append({"node": quad, "kind": "halo", "strength": float(fx.halo)})
	if int(fx.sparkles) > 0:
		var sp := CPUParticles3D.new()
		sp.amount = int(fx.sparkles)
		sp.lifetime = 1.0
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		sp.emission_ring_axis = Vector3(0, 0, 1)
		sp.emission_ring_radius = sz * 0.34
		sp.emission_ring_inner_radius = sz * 0.26
		sp.emission_ring_height = 0.02
		sp.gravity = Vector3(0, 0.12, 0)
		sp.initial_velocity_max = 0.05
		var sq := QuadMesh.new()
		sq.size = Vector2(0.045, 0.045)
		sp.mesh = sq
		sp.material_override = _particle_mat(true)
		var g := Gradient.new()
		var c := _rc.lightened(0.35)
		g.set_color(0, Color(c, 0.0))
		g.add_point(0.25, Color(c, 1.0))
		g.set_color(g.get_point_count() - 1, Color(c, 0.0))
		sp.color_ramp = g
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.2))
		cv.add_point(Vector2(0.25, 1.0))
		cv.add_point(Vector2(1, 0.0))
		sp.scale_amount_curve = cv
		_halo_root.add_child(sp)
		_fx_nodes.append({"node": sp, "kind": "sparkle"})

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
	var shown := smoothstep(0.0, 1.0, clampf((_t - _t_lift) / maxf(0.1, _t_present), 0.0, 1.0))
	var t_tuck := _t_lift + _t_present + _t_hold
	if _t > t_tuck:
		shown *= 1.0 - clampf((_t - t_tuck) / maxf(0.05, _t_tuck * 0.5), 0.0, 1.0)
	if _halo_root and is_instance_valid(_halo_root) and fish and is_instance_valid(fish):
		var cam := get_viewport().get_camera_3d()
		if cam:
			var to_cam := (cam.global_position - fish.global_position).normalized()
			# centred on the fish but nudged away from her body, so the ring never crosses her shoulder or hand
			var out_dir := fish.global_position - player.global_position
			out_dir.y = 0.0
			out_dir = out_dir.normalized() if out_dir.length() > 0.01 else Vector3.ZERO
			var hp := fish.global_position - to_cam * 0.4 + out_dir * _fish_len * 0.18
			if hp.distance_to(cam.global_position) > 0.05:
				_halo_root.global_transform = Transform3D(Basis.IDENTITY, hp).looking_at(cam.global_position, Vector3.UP)
	for f in _fx_nodes:
		var n: Node = f.node
		if not is_instance_valid(n):
			continue
		match String(f.kind):
			"drip":
				(n as CPUParticles3D).emitting = _t < _t_lift + _t_present + 0.6
			"sparkle":
				(n as CPUParticles3D).emitting = shown > 0.6
			"halo":
				_halo_mat.set_shader_parameter("strength", float(f.strength) * shown * (0.92 + 0.08 * sin(_t * 4.0)))

func _reveal_burst() -> void:
	# nothing bursts in front of the fish (it hid the fish and the face); the halo behind it does the talking
	if _burst_done or fish == null:
		return
	_burst_done = true
	if not spectator and _stars >= 4:
		FishingFx.sound("sparkle", fish.global_position, -3.0)

# ------------------------------------------------------------------ expression (blend shapes on the head, if the rig has them)
func _find_faces() -> void:
	var m = player.get("model")
	if not (m is Node):
		return
	for mi in (m as Node).find_children("*", "MeshInstance3D", true, false):
		var idx := (mi as MeshInstance3D).find_blend_shape_by_name("smile")
		if idx >= 0:
			_faces.append([mi, idx, (mi as MeshInstance3D).get_blend_shape_value(idx)])

func _set_smile(amount: float) -> void:
	for f in _faces:
		if is_instance_valid(f[0]):
			(f[0] as MeshInstance3D).set_blend_shape_value(int(f[1]), maxf(float(f[2]), amount))

func _restore_faces() -> void:
	for f in _faces:
		if is_instance_valid(f[0]):
			(f[0] as MeshInstance3D).set_blend_shape_value(int(f[1]), float(f[2]))
	_faces.clear()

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
		# "New!" pops: two quick pulses
		chip.ready.connect(func() -> void:
			chip.pivot_offset = chip.size / 2.0
			var ptw := chip.create_tween().set_loops(2)
			ptw.tween_property(chip, "scale", Vector2(1.22, 1.22), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ptw.tween_property(chip, "scale", Vector2.ONE, 0.16))
	var icon_path := String(ItemDB.get_item(String(info.get("id", ""))).get("icon", ""))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		var ic := TextureRect.new()
		ic.texture = load(icon_path)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(34, 34)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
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
