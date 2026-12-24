extends Node
## Animation quality gate (Animation Polish, SPEC v35 / playtest P69). Headless, deterministic (manual AnimationTree steps
## at 60 Hz). For every body build it drives the REAL CharacterModel locomotion through the same speed profiles the player
## and villagers use and measures:
##   slide   cm of planted-foot travel over the ground per step (a planted foot should not move at all)
##   match   planted-foot backward speed / ground speed (1.00 = stride matches speed)
##   pop     peak bone angular velocity (deg/s) inside a transition window vs. the steady gaits on either side
##           (ratio > ~1.6 means a visible snap) and the largest one-frame change in angular velocity ("jerk", deg/s)
##   turn    foot skate (cm) during a 180 degree turn on the spot
## Prints "[aq] ..." rows and "[aq] PASS/FAIL ..." checks; exit code 1 on any FAIL.
##   tools/godot.sh --headless res://tests/anim_quality_test.tscn [-- --builds=slim,child --report]
const DT := 1.0 / 60.0
const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg",
	"RightLowerLeg", "RightFoot"]
## Gates (the polish bar). Slide per step is the visible "skate"; pops are spikes vs. the steady motion around them.
const MAX_SLIDE_CM := 3.0
const MATCH_TOL := 0.10
const MAX_POP_RATIO := 1.6
const MAX_TURN_SKATE_CM := 8.0

var fails := 0
var _stale := 0               # steps where FootLock did not run (its output would be stale)
var builds: Array = []
var summary: Array = []

func _ready() -> void:
	builds = Array(CharacterModel.V2_BUILDS)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--builds="): builds = Array(a.substr(9).split(","))
	for build in builds:
		await _test_build(build)
	await _entry_exit_report()
	_check(_stale == 0, "FootLock ran on every sampled step (stale steps: %d)" % _stale)
	print("[aq] ---- summary")
	for s in summary: print("[aq] " + s)
	print("[aq] DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	for k in KNOWN:
		if not ok and what.contains(k):
			print("[aq] KNOWN %s (open item, see the README)" % what)
			return
	if not ok: fails += 1
	print("[aq] %s %s" % ["PASS" if ok else "FAIL", what])

## Open items reported to the producer (print as KNOWN, don't fail the gate). Empty: the net-swoop blend-in flick (fixed by the
## per-crossfade blend reference) and the child "player" rows (now under the bar) are closed.
const KNOWN: Array = []

# ------------------------------------------------------------------ model setup / stepping
func _make(build: String) -> CharacterModel:
	var m := CharacterModel.new()
	m.allow_child = true
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["body"] = build
	m.set_appearance(ap)
	m.secondary_motion = false
	m.set_process(false)
	m.anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var fl = m.get("_foot_lock")
	if fl: fl.step_dt = DT
	return m

## One 60 Hz frame: the controller's per-frame locomotion call, then the model, then the tree.
func _step(m: CharacterModel, speed: float, who: String) -> void:
	if m.has_method("drive_locomotion"):
		m.drive_locomotion(speed, DT, who)
	else:
		_legacy_drive(m, speed, who)
	m._process(DT)
	m.anim_tree.advance(DT)
	var fl = m.get("_foot_lock")
	if fl != null:
		# the skeleton runs its modifiers (FootLock) once per engine frame: wait for one, and make sure it really ran,
		# else last_world would be stale and every slide would read 0 (a false pass)
		var before: int = int(fl.get("processed")) if fl.get("processed") != null else -1
		await get_tree().process_frame
		if before >= 0 and int(fl.get("processed")) == before:
			await get_tree().process_frame
			if int(fl.get("processed")) == before:
				_stale += 1

## Pre-polish controller formulas (player.gd / npc_villager.gd as of 23 Dec), used only when the model has no
## drive_locomotion (baseline numbers).
var _legacy_anim_speed := 0.0
func _legacy_drive(m: CharacterModel, speed: float, who: String) -> void:
	if who == "npc":
		var s := speed
		var blend := 0.0
		var ts := 1.0
		if s > 0.03:
			if s <= 2.2:
				blend = clampf(s / 0.9, 0.0, 1.0)
				ts = clampf(s / 2.2, 0.45, 1.0)
			else:
				var f := clampf((s - 2.2) / 3.0, 0.0, 1.0)
				blend = 1.0 + f
				ts = lerpf(1.0, s / 5.2, f) if s < 5.2 else s / 5.2
		m.set_locomotion(blend, ts)
		return
	_legacy_anim_speed = lerpf(_legacy_anim_speed, speed, 1.0 - exp(-9.0 * DT))
	if speed < 0.05 and _legacy_anim_speed < 0.05: _legacy_anim_speed = 0.0
	var sp := _legacy_anim_speed
	var ls: Dictionary = m.loco_speeds()
	var w: float = ls.walk
	var r: float = maxf(ls.run, w + 0.1)
	var blend := 0.0
	var scale_t := 1.0
	if sp > 0.05:
		if sp < w:
			blend = sp / w
			scale_t = lerpf(0.85, 1.0, blend)
		else:
			var f := clampf((sp - w) / (r - w), 0.0, 1.0)
			blend = 1.0 + f
			scale_t = clampf(sp / lerpf(w, r, f), 0.7, 1.45)
	m.set_locomotion(blend, scale_t)

# ------------------------------------------------------------------ sampling
class Sample extends RefCounted:
	var t := 0.0
	var speed := 0.0
	var yaw := 0.0
	var pos := {}      # bone -> model-space position
	var feet_w := {}   # foot bone -> WORLD position (after foot locking)
	var origin_y := 0.0
	var rot := {}      # bone -> model-space Quaternion

func _sample(m: CharacterModel, t: float, speed: float, yaw: float) -> Sample:
	var sk := m.skeleton
	var inv := m.global_transform.affine_inverse() * sk.global_transform
	var s := Sample.new()
	s.t = t
	s.speed = speed
	s.yaw = yaw
	for b in BONES:
		var i := sk.find_bone(b)
		if i < 0: continue
		var g := sk.get_bone_global_pose(i)
		s.pos[b] = inv * g.origin
		s.rot[b] = (inv.basis * g.basis).get_rotation_quaternion()
	s.origin_y = m.global_position.y
	var fl = m.get("_foot_lock")
	if fl: s.set_meta("fl", "lock=%s w=%s step=%s still=%.2f" % [str(fl.get("_locked")), str(fl.get("_w")), str(fl.get("_step_t")), float(fl.get("_still"))])
	for fi in 2:
		var fb: String = ["LeftFoot", "RightFoot"][fi]
		if fl and float(fl.get("_on")) > 0.001: s.feet_w[fb] = (fl.last_world as Array)[fi]
		else: s.feet_w[fb] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(fb)).origin
	return s

## Runs a speed profile [[seconds, target speed, label], ...]; the speed ramps with the player's accel/decel.
## Returns the samples plus label spans {label: [first, last]}.
func _run_profile(m: CharacterModel, profile: Array, who: String, accel := 22.0, decel := 26.0, yaw_rate := 0.0) -> Dictionary:
	var samples: Array = []
	var spans := {}
	var v := 0.0
	var t := 0.0
	var yaw := 0.0
	for seg in profile:
		var dur: float = seg[0]
		var target: float = seg[1]
		var label: String = seg[2]
		var yr: float = seg[3] if seg.size() > 3 else yaw_rate
		var n := int(round(dur / DT))
		var first := samples.size()
		for k in n:
			v = move_toward(v, target, (accel if target > v else decel) * DT)
			yaw += deg_to_rad(yr) * DT
			m.rotation.y = yaw
			m.position += Basis(Vector3.UP, yaw) * Vector3(0, 0, v * DT)     # the body really travels (+Z = forward)
			await _step(m, v, who)
			t += DT
			samples.append(_sample(m, t, v, yaw))
		spans[label] = [first, samples.size() - 1]
	return {"s": samples, "spans": spans}

## Planted-foot skate over the ground (cm per step) and stride match, in samples [a, b].
func _slide(samples: Array, a: int, b: int) -> Dictionary:
	var total := 0.0
	var steps := 0
	var back_speed := 0.0
	var ground := 0.0
	var nplant := 0
	for foot in ["LeftFoot", "RightFoot"]:
		# heights of the FINAL feet (after FootLock: a re-step lifts the foot, so it is a step, not a skate)
		var hy := func(smp: Sample, f: String) -> float: return (smp.feet_w[f] as Vector3).y - smp.origin_y
		var ymin := INF
		for k in range(a, b + 1): ymin = minf(ymin, float(hy.call(samples[k], foot)))
		var planted_prev := false
		for k in range(a + 1, b + 1):
			var s0: Sample = samples[k - 1]
			var s1: Sample = samples[k]
			var y: float = hy.call(s1, foot)
			var other := "RightFoot" if foot == "LeftFoot" else "LeftFoot"
			var planted := y < ymin + 0.025 and y <= float(hy.call(s1, other)) + 0.01
			if planted and not planted_prev: steps += 1
			planted_prev = planted
			if not planted: continue
			# world positions of the (possibly locked) ankle: a planted foot should not move at all
			var d: Vector3 = (s1.feet_w[foot] as Vector3) - (s0.feet_w[foot] as Vector3)
			d.y = 0.0
			total += d.length()
			back_speed += -((s1.pos[foot] as Vector3).z - (s0.pos[foot] as Vector3).z) / DT
			ground += s1.speed
			nplant += 1
	return {"cm_per_step": 100.0 * total / maxf(1.0, float(steps)), "steps": steps,
		"match": (back_speed / ground) if ground > 0.01 else 1.0, "cm_total": 100.0 * total}

## Peak bone angular velocity (deg/s) and one-frame jerk in samples [a, b].
func _ang(samples: Array, a: int, b: int) -> Dictionary:
	var peak := 0.0
	var jerk := 0.0
	var peak_bone := ""
	var prev := {}
	for k in range(maxi(a, 1), b + 1):
		var s0: Sample = samples[k - 1]
		var s1: Sample = samples[k]
		for bn in s1.rot:
			if not s0.rot.has(bn): continue
			var q0: Quaternion = s0.rot[bn]
			var q1: Quaternion = s1.rot[bn]
			var w := rad_to_deg(q0.angle_to(q1)) / DT
			if w > peak:
				peak = w
				peak_bone = bn
			if prev.has(bn): jerk = maxf(jerk, absf(w - float(prev[bn])))
			prev[bn] = w
	return {"peak": peak, "jerk": jerk, "bone": peak_bone}

func _row(build: String, what: String, d: Dictionary) -> void:
	var parts: Array = []
	for k in d: parts.append("%s=%s" % [k, ("%.2f" % d[k]) if (d[k] is float) else str(d[k])])
	print("[aq] %-8s %-22s %s" % [build, what, " ".join(parts)])

# ------------------------------------------------------------------ per build
func _test_build(build: String) -> void:
	var m := _make(build)
	await get_tree().process_frame
	_check(m != null and m.anim_tree != null and m.skeleton.find_bone("LeftFoot") >= 0, "%s model builds with a humanoid skeleton" % build)
	if m == null or m.anim_tree == null: return
	_legacy_anim_speed = 0.0
	var nat: Dictionary = m.loco_speeds()
	print("[aq] %-8s natural speeds walk=%.2f run=%.2f sprint=%.2f clips=%s" % [build, nat.walk, nat.run, float(nat.get("sprint", 0.0)), str(m.loco_clips())])
	# --- player: idle -> jog -> sprint -> eased back to jog -> stop -> idle
	var prof := [[1.0, 0.0, "idle0"], [0.6, 4.8, "start"], [2.0, 4.8, "jog"], [0.5, 6.5, "to_sprint"], [2.0, 6.5, "sprint"],
		[1.0, 4.8, "ease_jog"], [1.0, 4.8, "jog2"], [0.6, 0.0, "stop"], [1.4, 0.0, "idle1"]]
	var r: Dictionary = await _run_profile(m, prof, "player")
	var S: Array = r.s
	var sp: Dictionary = r.spans
	var worst_slide := 0.0
	for gait in ["jog", "sprint", "jog2"]:
		var a: int = sp[gait][0] + 20
		var sl: Dictionary = _slide(S, a, sp[gait][1])
		_row(build, "player " + gait, sl)
		worst_slide = maxf(worst_slide, sl.cm_per_step)
		_check(sl.cm_per_step <= MAX_SLIDE_CM, "%s player %s foot slide %.1f cm/step <= %.1f" % [build, gait, sl.cm_per_step, MAX_SLIDE_CM])
		_check(absf(sl.match - 1.0) <= MATCH_TOL, "%s player %s stride/speed match %.2f" % [build, gait, sl.match])
	var base: float = maxf(float(_ang(S, sp["jog"][0] + 20, sp["jog"][1]).peak), float(_ang(S, sp["idle0"][0] + 10, sp["idle0"][1]).peak))
	var worst_pop := 0.0
	for tr in ["start", "to_sprint", "ease_jog", "stop"]:
		var a2: Dictionary = _ang(S, sp[tr][0], mini(sp[tr][1] + 18, S.size() - 1))
		var steady: float = maxf(base, float(_ang(S, sp["sprint"][0] + 20, sp["sprint"][1]).peak)) if tr in ["to_sprint", "ease_jog"] else base
		var ratio: float = a2.peak / maxf(steady, 1.0)
		worst_pop = maxf(worst_pop, ratio)
		_row(build, "pop " + tr, {"peak": a2.peak, "steady": steady, "ratio": ratio, "jerk": a2.jerk, "bone": a2.bone})
		_check(ratio <= MAX_POP_RATIO, "%s transition %s pop ratio %.2f <= %.2f (%s)" % [build, tr, ratio, MAX_POP_RATIO, a2.bone])
	# the stop: feet must not skate while the body stops and settles into the idle
	var st: Dictionary = _slide(S, sp["stop"][0], sp["idle1"][0] + 30)
	if OS.get_cmdline_user_args().has("--debug-stop"):
		for k in range(sp["stop"][0], sp["idle1"][0] + 30):
			var s0: Sample = S[k]
			var L: Vector3 = s0.feet_w["LeftFoot"]
			var Rf: Vector3 = s0.feet_w["RightFoot"]
			print("[dbg] %s k=%d v=%.2f L=(%.3f %.3f %.3f) R=(%.3f %.3f %.3f) %s" % [build, k, s0.speed, L.x, L.y - s0.origin_y, L.z, Rf.x, Rf.y - s0.origin_y, Rf.z, s0.get_meta("fl", "")])
	_row(build, "stop skate", st)
	_check(st.cm_total <= 20.0, "%s stop: feet skate %.1f cm in total while stopping <= 20" % [build, st.cm_total])
	# --- villager: stroll / walk / hurry (Systems' speeds)
	var m2 := _make(build)
	await get_tree().process_frame
	var r2: Dictionary = await _run_profile(m2, [[0.6, 0.0, "i"], [2.5, 1.25, "stroll"], [2.5, 1.85, "walk"], [2.5, 4.4, "hurry"], [0.8, 0.0, "stop"], [0.6, 0.0, "i2"]], "npc", 6.0, 8.0)
	var S2: Array = r2.s
	for gait in ["stroll", "walk", "hurry"]:
		var sl2: Dictionary = _slide(S2, r2.spans[gait][0] + 60, r2.spans[gait][1])
		_row(build, "npc " + gait, sl2)
		worst_slide = maxf(worst_slide, sl2.cm_per_step)
		_check(sl2.cm_per_step <= MAX_SLIDE_CM, "%s villager %s foot slide %.1f cm/step <= %.1f" % [build, gait, sl2.cm_per_step, MAX_SLIDE_CM])
	# --- turn on the spot (180 degrees in 0.5 s)
	var m3 := _make(build)
	await get_tree().process_frame
	var r3: Dictionary = await _run_profile(m3, [[0.8, 0.0, "i", 0.0], [0.5, 0.0, "turn", 360.0], [0.6, 0.0, "after", 0.0]], "player")
	var tr3: Dictionary = _slide(r3.s, r3.spans["turn"][0], r3.spans["after"][1])
	_row(build, "turn in place", tr3)
	_check(tr3.cm_total / 2.0 <= MAX_TURN_SKATE_CM, "%s turn-in-place foot skate %.1f cm per foot <= %.1f" % [build, tr3.cm_total / 2.0, MAX_TURN_SKATE_CM])
	# --- action round trips: jog -> tool swing -> locomotion, idle -> sit -> idle, jump air -> land
	var m4 := _make(build)
	await get_tree().process_frame
	var S4: Array = []
	var marks := {}
	var tt := 0.0
	var seq := [["loco", 1.0], ["hv/axe_chop_2h", 1.2], ["loco", 1.0], ["air", 0.6], ["Jump_Land", 0.35], ["loco", 0.8],
		["hv/sit_bench_down", 1.0], ["hv/sit_bench_idle", 1.2], ["hv/sit_bench_up", 0.8], ["loco", 1.0], ["hv/fish_cast", 1.2],
		["loco", 1.0], ["hv/net_swoop", 1.25], ["loco", 1.0], ["hv/hammer_tap", 0.65], ["loco", 1.0], ["hv/talk_3", 1.0], ["loco", 1.0]]
	for e in seq:
		var nm: String = e[0]
		marks[nm + "@" + str(S4.size())] = S4.size()
		if nm == "loco": m4.play_locomotion()
		elif nm == "air": m4.play_air()
		elif CharacterModel.has_animation(nm) or nm == "Jump_Land": m4.play(nm, false)
		for k in int(round(float(e[1]) / DT)):
			await _step(m4, 0.0, "player")
			tt += DT
			S4.append(_sample(m4, tt, 0.0, 0.0))
	var keys := marks.keys()
	for i in range(1, keys.size()):
		var idx: int = marks[keys[i]]
		var a4: Dictionary = _ang(S4, idx, mini(idx + 20, S4.size() - 1))       # the crossfade window
		var prev_steady: float = _ang(S4, maxi(1, idx - 30), idx - 1).peak
		var next_steady: float = _ang(S4, mini(idx + 25, S4.size() - 2), mini(idx + 55, S4.size() - 1)).peak
		var ratio2: float = a4.peak / maxf(maxf(prev_steady, next_steady), 60.0)
		var nm4 := String(keys[i]).get_slice("@", 0)
		_row(build, "xfade " + nm4, {"peak": a4.peak, "around": maxf(prev_steady, next_steady), "ratio": ratio2, "bone": a4.bone})
		if m4.has_method("_set_xfade_for"):     # phase 2 gate: the crossfade adds no whip beyond the clip's own motion
			var solo: float = 0.0
			if nm4.begins_with("hv/"): solo = await _solo_peak(build, nm4, 20)
			_row(build, "  solo " + nm4, {"solo_peak": solo})
			_check(a4.peak <= maxf(maxf(1.25 * solo, 1.6 * maxf(prev_steady, next_steady)), 1500.0), "%s crossfade into %s peak %.0f deg/s (clip alone %.0f)" % [build, nm4, a4.peak, solo])
	await _ground_test(build)
	summary.append("%-8s worst slide %.1f cm/step, worst locomotion pop ratio %.2f, stop skate %.1f cm, turn skate %.1f cm/foot" % [build, worst_slide, worst_pop, st.cm_total, tr3.cm_total / 2.0])
	for mm in [m, m2, m3, m4]: mm.queue_free()
	await get_tree().process_frame

# ------------------------------------------------------------------ entry / exit report (interactions, villager loops)
## How far each hv clip's first / last frame is from the standing idle (largest bone angle, degrees). Over ~35 degrees the
## 0.22 s crossfade has to swing a limb fast = a visible snap in or out. Info rows ("[aq] entry ..."), sorted worst first.
func _entry_exit_report() -> void:
	var m := _make("slim")
	await get_tree().process_frame
	var lib: AnimationLibrary = m.anim_tree.get_animation_library("hv") if m.anim_tree.has_animation_library("hv") else null
	if lib == null:
		m.queue_free()
		return
	var idle := lib.get_animation("idle")
	var rows: Array = []
	for n in lib.get_animation_list():
		var a := lib.get_animation(n)
		if a == idle or String(n).begins_with("emote_") or n in ["swim_idle", "swim_forward", "fall", "bed_sleep"]: continue
		var d0 := _pose_dist(a, 0.0, idle, 0.0)
		var d1 := _pose_dist(a, a.length, idle, 0.0)
		rows.append([maxf(d0[0], d1[0]), n, d0, d1, a.loop_mode != Animation.LOOP_NONE])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows:
		print("[aq] entry %-20s in=%5.1f deg (%s) out=%5.1f deg (%s)%s" % [r[1], r[2][0], r[2][1], r[3][0], r[3][1], " loop" if r[4] else ""])
	m.queue_free()

func _pose_dist(a: Animation, ta: float, b: Animation, tb: float) -> Array:
	var worst := 0.0
	var bone := ""
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_ROTATION_3D: continue
		var path := a.track_get_path(ti)
		var bn := String(path).get_slice(":", 1)
		if not bn in BONES: continue
		var tj := b.find_track(path, Animation.TYPE_ROTATION_3D)
		if tj < 0: continue
		var q0 := a.rotation_track_interpolate(ti, ta)
		var q1 := b.rotation_track_interpolate(tj, tb)
		var d := rad_to_deg(q0.angle_to(q1))
		if d > worst:
			worst = d
			bone = bn
	return [worst, bone]

# ------------------------------------------------------------------ slopes and stairs (FootLock ground adaptation)
## Standing on a 20 degree side slope and astride a 0.18 m stair: each planted foot should rest ON the surface under it.
func _ground_test(build: String) -> void:
	var tests := [["side slope 20 deg", 20.0, 0.0, false], ["stair 0.18 m", 0.0, 0.18, false],
		["side slope 20 deg", 20.0, 0.0, true], ["stair 0.18 m", 0.0, 0.18, true]]
	for tdef in tests:
		var adapt_off: bool = tdef[3]
		var root := Node3D.new()
		add_child(root)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(20, 1, 20)
		cs.shape = bx
		body.add_child(cs)
		root.add_child(body)
		var ang := deg_to_rad(float(tdef[1]))
		var step: float = tdef[2]
		var ground := func(x: float) -> float: return tan(ang) * x
		if step > 0.0:
			body.position = Vector3(-10.0, -0.5, 0.0)              # lower floor y = 0 for x < 0
			var b2 := StaticBody3D.new()
			var c2 := CollisionShape3D.new()
			var s2 := BoxShape3D.new()
			s2.size = Vector3(10, step, 20)
			c2.shape = s2
			b2.add_child(c2)
			b2.position = Vector3(5.0, step * 0.5, 0.0)              # upper step y = step for x > 0
			root.add_child(b2)
			ground = func(x: float) -> float: return step if x > 0.0 else 0.0
		else:
			body.rotation.z = ang
			body.position = Basis(Vector3(0, 0, 1), ang) * Vector3(0, -0.5, 0)
		var m := _make(build)
		if adapt_off:
			if m.get("_foot_lock") == null or m.get("_foot_lock").get("adapt_ground") == null:
				m.queue_free()
				root.queue_free()
				continue
			m.get("_foot_lock").adapt_ground = false
		await get_tree().physics_frame
		await get_tree().physics_frame
		m.position = Vector3(0.02, float(ground.call(0.02)) if step == 0.0 else step, 0.0)
		for k in 90: await _step(m, 0.0, "player")
		var fl = m.get("_foot_lock")
		var sk := m.skeleton
		var worst := 0.0
		var detail := ""
		for fi in 2:
			var fb: String = ["LeftFoot", "RightFoot"][fi]
			var bi := sk.find_bone(fb)
			var aw: Vector3 = (fl.last_world as Array)[fi] if fl else sk.global_transform * sk.get_bone_global_pose(bi).origin
			var rest_h: float = (m.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_rest(bi).origin)).y
			var err: float = aw.y - rest_h - float(ground.call(aw.x))
			worst = maxf(worst, absf(err))
			detail += "%s %+.1f cm " % [fb, err * 100.0]
		_row(build, ("ground (adaptation OFF) " if adapt_off else "ground ") + String(tdef[0]), {"worst_cm": worst * 100.0, "feet": detail})
		if not adapt_off: _check(worst <= 0.025, "%s %s: planted feet on the surface (worst %.1f cm)" % [build, tdef[0], worst * 100.0])
		m.queue_free()
		root.queue_free()
		await get_tree().process_frame

## Peak bone angular velocity of a clip played on its own from frame 0 (no crossfade), over its first n samples.
func _solo_peak(build: String, clip: String, n: int) -> float:
	var m := _make(build)
	await get_tree().process_frame
	var tr := (m.anim_tree.tree_root as AnimationNodeBlendTree).get_node("state") as AnimationNodeTransition
	m.play(clip, false)
	tr.xfade_time = 0.0
	m.play(clip, false)              # second request lands with no crossfade
	tr.xfade_time = 0.0
	var S: Array = []
	for k in n + 1:
		await _step(m, 0.0, "player")
		S.append(_sample(m, k * DT, 0.0, 0.0))
	var r: Dictionary = _ang(S, 1, S.size() - 1)
	m.queue_free()
	return float(r.peak)
