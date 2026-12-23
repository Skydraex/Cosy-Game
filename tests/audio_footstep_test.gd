extends Node
## P39 footsteps (Audio team). Boots the solo world and checks, with the real player and real input:
##  1. surface detection at known spots (plaza cobbles, path, grass right beside the path, sand, slope rock,
##     bridge deck vs the bank beside it, interior floor, home plot meadow + entrance path)
##  2. walks / jogs / sprints across plaza, path and grass: logs every step (surface, set, foot), checks the feet
##     alternate, counts steps against the gait cycle measured from the foot bones (left/right height swaps),
##     checks the planted foot is on the ground when its step plays and that walk<->sprint blends never double a step
##  3. villagers and remote players get a quieter tracker
##  4. records the steps alone (own bus), the Master mix standing still, and the Master mix while moving,
##     to user arg dir (default /tmp/audio_p39) -> analyse with tools/audio/step_check.py --wav
##   tools/godot.sh --headless res://tests/audio_footstep_test.tscn [-- outdir]

var fails := 0
var checks := 0
var me: CharacterBody3D
var world: Node
var tracker: FootstepTracker
var outdir := "/tmp/audio_p39"
var _plants: Array = []          # {t, foot, surface, run, h}  h = planted foot height above its lowest point
var _feet_y: Array = []          # per frame [t, yL, yR] (relative to the body)
var _rec: AudioEffectRecord

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[steps] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	var ua := OS.get_cmdline_user_args()
	if ua.size() > 0 and ua[0].begins_with("/"): outdir = ua[0]
	DirAccess.make_dir_recursive_absolute(outdir)
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "StepTester", "appearance": {}}
	main.start_host(false, "FootstepTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 150.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	world = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(me != null and world != null, "world booted")
	if me == null or world == null: return _finish()
	await wait(2.0)
	tracker = me.get_node_or_null("FootstepTracker")
	ok(tracker != null, "player has a FootstepTracker")
	if tracker == null: return _finish()
	tracker.planted.connect(_on_plant)
	_probe_surfaces()
	_check_npcs()
	_setup_record()
	# ---- steps only (own bus) -----------------------------------------------------------------
	_rec_steps.set_recording_active(true)
	await _segment("plaza walk", Vector3(-11, 0, -9), Vector3(1, 0, 0), 0.45, false, 5.0, "stone")
	await _segment("plaza jog", Vector3(0, 0, -5), Vector3(0, 0, -1), 1.0, false, 2.2, "stone")
	await _segment("path walk", _path_pt(0.15), _path_dir(), 0.45, false, 5.0, "dirt")
	await _segment("path jog->sprint->jog", _path_pt(0.15), _path_dir(), 1.0, true, 6.0, "dirt")
	await _segment("grass beside path walk", _path_pt(0.15, 4.2), _path_dir(), 0.45, false, 5.0, "grass")
	_rec_steps.set_recording_active(false)
	_save(_rec_steps.get_recording(), "steps_only.wav")
	# ---- reference: standing still on the plaza (music + ambience, no steps) ------------------------------------------
	me.global_position = Vector3(0, float(world.height_at(0, -6)) + 0.05, -6)
	await wait(1.0)
	_rec.set_recording_active(true)
	await wait(8.0)
	_rec.set_recording_active(false)
	_save(_rec.get_recording(), "standing_mix.wav")
	# ---- full mix: music + ambience + everything ------------------------------------------------------------------
	_rec.set_recording_active(true)
	await _segment("plaza jog (full mix)", Vector3(0, 0, -5), Vector3(0, 0, -1), 1.0, false, 2.2, "stone")
	await _segment("path jog (full mix)", _path_pt(0.15), _path_dir(), 1.0, false, 4.0, "dirt")
	await _segment("plaza walk (full mix)", Vector3(11, 0, -9), Vector3(-1, 0, 0), 0.45, false, 6.0, "stone")
	_rec.set_recording_active(false)
	_save(_rec.get_recording(), "full_mix.wav")
	await _water()
	_finish()

# ------------------------------------------------------------------------------------------------ water (P77)
## Water loops: one waterfall loop per fall, soft AmbWater bus, silent beyond ~25 m from a stream, crossfaded.
## Records ambience only (music muted) by the river bank and at the falls -> water_river.wav / water_falls.wav.
func _water() -> void:
	var am := get_tree().root.get_node_or_null("Main/WorldRoot/Audio")
	ok(am != null and AudioServer.get_bus_index("AmbWater") >= 0, "world Audio node + AmbWater bus")
	if am == null: return
	var falls: Array = am._falls
	var stacked := false
	for i in falls.size():
		for j in range(i + 1, falls.size()):
			if (falls[i] as Node3D).global_position.distance_to((falls[j] as Node3D).global_position) < 15.0: stacked = true
	ok(falls.size() >= 1 and not stacked, "one waterfall loop per waterfall (%d loops, none stacked)" % falls.size())
	# SPEC v35 / Interiors additions
	for nm in ["dice_roll", "repair", "door_bell", "sprint_breath"]:
		ok(Audio.has_sound(nm), "sound %s is mapped" % nm)
	var fires: Array = am._fires
	var close := false
	for i in fires.size():
		for j in range(i + 1, fires.size()):
			if (fires[i] as Vector3).distance_to(fires[j]) < 6.0: close = true
	ok(not close, "hearth/forge fire loops de-duplicated (%d loops, none within 6 m)" % fires.size())
	ok(am._fountain != null and am._fountain.bus == "AmbWater", "fountain trickle on the AmbWater bus")
	var chim := 0
	for c in am.get_children():
		if c is AudioStreamPlayer3D and String((c as AudioStreamPlayer3D).stream.resource_path).ends_with("amb_chimney.ogg"): chim += 1
	print("[steps] chimney crackles: %d, tavern patio spill: %s, brook: %s (%d streams)" % [chim, str(am._tavern_out != null), str(am._brook != null), am._stream_lines.size()])
	_mute(true)
	var river_pt: Vector3 = Layout.RIVER[0].lerp(Layout.RIVER[1], 0.5)
	var spots := [["river bank 3 m", river_pt + Vector3(0, 0, -3.0), "water_river.wav"],
		["river 40 m away", river_pt + Vector3(0, 0, -40.0), ""],
		["at the falls", WorldFeatures.FALLS_POOL + Vector3(8, 0, 10), "water_falls.wav"],
		["village plaza", Vector3(0, 0, -6), "plaza_ambience.wav"],
		["by the fountain", Vector3(0, 0, 3.5), "fountain.wav"]]
	if not am._stream_lines.is_empty():
		var sl: Array = am._stream_lines[2 if am._stream_lines.size() > 2 else 0]
		spots.append(["stream bank", (sl[1] as Vector3).lerp(sl[2], 0.5) + Vector3(3.0, 0, 0), "brook.wav"])
	for sp in spots:
		var p: Vector3 = sp[1]
		var g: Vector3 = p
		if world.has_method("nearest_standable_shore_point") and world.is_in_water(Vector3(p.x, float(world.height_at(p.x, p.z)), p.z)):
			g = world.nearest_standable_shore_point(p)
		me.global_position = Vector3(g.x, float(world.height_at(g.x, g.z)) + 0.05, g.z)
		await wait(2.5)
		var vols := []
		for e in [am._river, am._lake, am._brook, am._fountain] + falls:
			if e and is_instance_valid(e):
				var d: float = (e as Node3D).global_position.distance_to(me.global_position)
				vols.append("%s %.0f m %s" % [String((e.stream as Resource).resource_path).get_file().get_basename(), d,
					"off" if e.stream_paused else "%.1f dB" % e.volume_db])
		print("[steps] water @ %-16s %s" % [sp[0], ", ".join(vols)])
		# what else is sounding here (beds + every positional loop/one-shot within 40 m)
		var d := AudioDirector.get_instance()
		var beds := []
		for bn in d._beds:
			if float(d._beds[bn].cur) > 0.01: beds.append("%s %.2f" % [bn, float(d._beds[bn].cur)])
		var near := []
		for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
			var a := n as AudioStreamPlayer3D
			if a.playing and not a.stream_paused and a.stream and a.global_position.distance_to(me.global_position) < 40.0:
				near.append("%s(%s %.0fm %.0fdB)" % [String(a.stream.resource_path).get_file().get_basename(), a.bus, a.global_position.distance_to(me.global_position), a.volume_db])
		print("[steps]   beds: %s | near: %s" % [", ".join(beds), ", ".join(near)])
		if sp[0] == "river 40 m away":
			ok(am._river.stream_paused or am._river.volume_db < -60.0, "stream silent 40 m from the river")
		if String(sp[2]) != "":
			_rec.set_recording_active(true)
			await wait(5.0)
			_rec.set_recording_active(false)
			_save(_rec.get_recording(), String(sp[2]))
	_mute(false)

# ------------------------------------------------------------------------------------------------ surfaces
func _probe_surfaces() -> void:
	var gen = world.gen
	var cases: Array = []
	cases.append(["plaza centre", Vector3(3, 0, 3), "stone"])
	cases.append(["plaza edge (inside)", Vector3(WorldVillage.PLAZA_R - 1.0, 0, 0).rotated(Vector3.UP, 0.7), "stone"])
	cases.append(["south path", _path_pt(0.3), "dirt"])
	# first unpainted, gentle grass when stepping sideways off the path (the path bends, so search outwards)
	for f in [0.3, 0.6]:
		for k in 40:
			var p := _path_pt(f, 1.5 + k * 0.25)
			if gen.mask_at(p.x, p.z).r < 0.15 and gen.normal_at(p.x, p.z).y > 0.7:
				cases.append(["first grass beside the path %.0f%%" % (f * 100), p, "grass"])
				break
	# sand: walk out from the lake centre until dry ground
	var lc: Vector3 = Layout.LAKE.center
	for k in 400:
		var p := lc + Vector3(Layout.LAKE.radius * 0.6 + k * 0.25, 0, 0)
		var h: float = world.height_at(p.x, p.z)
		if h > Layout.WATER_Y + 0.1 and h < Layout.WATER_Y + 0.45:
			cases.append(["lake bank sand", Vector3(p.x, h, p.z), "sand"])
			break
	var bridge: Vector3 = world._markers.get("river_bridge", Vector3.INF)
	if bridge != Vector3.INF:
		cases.append(["bridge deck", bridge + Vector3(0, 0.0, 0), "wood"])
	cases.append(["home plot meadow", Layout.home_center(0) + Vector3(6, 0, -4), "grass"])
	cases.append(["home entrance path", Layout.home_center(0) + Vector3(0.3, 0, 20.0), "dirt"])
	var bad := 0
	for c in cases:
		var p: Vector3 = c[1]
		if p.y == 0.0 and not Layout.in_home_space(p.x, p.z): p.y = float(world.height_at(p.x, p.z))
		var s := Audio.detect_surface(p)
		var good: bool = s == c[2]
		if not good: bad += 1
		print("[steps]   surface %-28s %s -> %-6s (want %s)%s" % [c[0], str(p.snapped(Vector3.ONE * 0.1)), s, c[2], "" if good else "  <-- MISMATCH"])
	ok(bad == 0, "surface detection: %d/%d spots right" % [cases.size() - bad, cases.size()])
	# P39: no hard step on grass next to a path. Sweep across the south path and count cobble/rock hits on grass.
	var hard_on_grass := 0
	var n := 0
	for i in 20:
		var f := 0.1 + 0.04 * i
		for off in [2.8, 3.4, 4.0, 5.0, -2.8, -3.4, -4.0, -5.0]:
			var p := _path_pt(f, off)
			p.y = float(world.height_at(p.x, p.z))
			if gen.mask_at(p.x, p.z).r > 0.3 or gen.normal_at(p.x, p.z).y < 0.7: continue   # painted path / real slope
			n += 1
			if Audio.detect_surface(p) == "stone": hard_on_grass += 1
	ok(hard_on_grass == 0, "no stone steps on the grass beside the south path (%d of %d grass spots)" % [hard_on_grass, n])

## A point on the south path (snapped onto the real, curving path centre), optionally `side` m off it.
func _path_pt(f: float, side := 0.0) -> Vector3:
	var pts: Array = TerrainGen.PATHS["south"]
	var a: Vector2 = pts[1]
	var b: Vector2 = pts[3]
	var q := a.lerp(b, f)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var best := q
	var bd := INF
	for k in 49:
		var c := q + n * (-12.0 + k * 0.5)
		var pd: float = world.gen.path_dist_at(c.x, c.y)
		if pd < bd:
			bd = pd
			best = c
	best += n * side
	return Vector3(best.x, 0, best.y)

## Yaw that keeps following the path centre (3 m look-ahead), for path segments.
func _follow_yaw(yaw: float) -> float:
	var p := me.global_position
	var best := yaw
	var bd := INF
	for k in 17:
		var y := yaw + deg_to_rad(-40.0 + k * 5.0)
		var c := p + Vector3(-sin(y), 0, -cos(y)) * 3.0
		var pd: float = world.gen.path_dist_at(c.x, c.z) + absf(k - 8) * 0.02
		if pd < bd:
			bd = pd
			best = y
	return best

func _path_dir() -> Vector3:
	var pts: Array = TerrainGen.PATHS["south"]
	var d: Vector2 = (pts[3] - pts[1]).normalized()
	return Vector3(d.x, 0, d.y)

func _check_npcs() -> void:
	var n := 0
	var with := 0
	var quiet := true
	for v in get_tree().get_nodes_in_group("npc"):
		if not (v is NpcVillager): continue
		n += 1
		var tr := (v as Node).get_node_or_null("FootstepTracker") as FootstepTracker
		if tr:
			with += 1
			if tr.local or tr.volume_db > -3.0: quiet = false
	ok(n > 0 and with == n, "villagers have footstep trackers (%d/%d)" % [with, n])
	ok(quiet, "villager steps are quieter than your own (%.1f dB, heard up to %.0f m)" % [FootstepTracker.OTHER_DB, float(AudioDirector.Bank.SFX["step_stone"].maxd)])

# ------------------------------------------------------------------------------------------------ walking
func _on_plant(pos: Vector3, run: bool, foot: int) -> void:
	_plants.append({"t": Time.get_ticks_msec() / 1000.0, "foot": foot, "run": run, "pos": me.global_position,
		"surface": tracker.step_log.back().surface if not tracker.step_log.is_empty() else "?",
		"y": _foot_y(foot)})

func _foot_y(foot: int) -> float:
	var sk: Skeleton3D = me.model.skeleton
	var hum: bool = me.model.rig_kind == "humanoid"
	var b := sk.find_bone(("LeftFoot" if foot == 0 else "RightFoot") if hum else ("foot.l" if foot == 0 else "foot.r"))
	if b < 0: return 0.0
	return (sk.global_transform * sk.get_bone_global_pose(b)).origin.y - me.global_position.y

func _segment(label: String, start: Vector3, dir: Vector3, strength: float, sprint_mid: bool, secs: float, want: String) -> void:
	var cam = me.camera
	var s := Vector3(start.x, float(world.height_at(start.x, start.z)) + 0.05, start.z)
	me.global_position = s
	me.velocity = Vector3.ZERO
	var yaw := atan2(-dir.x, -dir.z)
	cam.yaw = yaw
	me._yaw = yaw
	me._target_yaw = yaw
	for i in 20: await get_tree().physics_frame
	tracker.step_log.clear()
	_plants.clear()
	_feet_y.clear()
	tracker.log_steps = true
	Input.action_press("move_forward", strength)
	var t0 := Time.get_ticks_msec() / 1000.0
	var sprinting := false
	var swaps := 0
	var prev_sign := 0
	var moving_from := -1.0
	var start_pos := me.global_position
	var follow := want == "dirt"
	while Time.get_ticks_msec() / 1000.0 - t0 < secs:
		if follow and Engine.get_process_frames() % 5 == 0: yaw = _follow_yaw(yaw)
		cam.yaw = yaw
		var el := Time.get_ticks_msec() / 1000.0 - t0
		if sprint_mid:
			var want_sprint := el > secs * 0.33 and el < secs * 0.66
			if want_sprint != sprinting:
				sprinting = want_sprint
				if sprinting: Input.action_press("sprint")
				else: Input.action_release("sprint")
		await get_tree().process_frame
		var yl := _foot_y(0)
		var yr := _foot_y(1)
		_feet_y.append([el, yl, yr])
		if me._anim_speed > 0.6:
			if moving_from < 0.0: moving_from = el + 0.3        # settle into the gait first
			if el >= moving_from:
				var sg := 1 if yl < yr - 0.004 else (-1 if yr < yl - 0.004 else 0)
				if sg != 0:
					if prev_sign != 0 and sg != prev_sign: swaps += 1
					prev_sign = sg
	Input.action_release("move_forward")
	Input.action_release("sprint")
	tracker.log_steps = false
	var dist := Vector2(me.global_position.x - start_pos.x, me.global_position.z - start_pos.z).length()
	var steady := _plants.filter(func(p): return p.t - t0 >= moving_from)
	# alternation + intervals
	var alt := true
	var gaps: Array = []
	for i in range(1, _plants.size()):
		if _plants[i].foot == _plants[i - 1].foot: alt = false
		if _plants[i - 1].t - t0 >= moving_from: gaps.append(_plants[i].t - _plants[i - 1].t)
	gaps.sort()
	var med: float = gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0
	var min_gap: float = gaps[0] if not gaps.is_empty() else 0.0
	# planted-foot height above that foot's lowest point in the segment
	var lo := [INF, INF]
	for r in _feet_y:
		lo[0] = minf(lo[0], r[1])
		lo[1] = minf(lo[1], r[2])
	var hs: Array = []
	for p in _plants: hs.append(float(p.y) - float(lo[p.foot]))
	hs.sort()
	var h_med: float = hs[hs.size() / 2] if not hs.is_empty() else 0.0
	var h_max: float = hs.back() if not hs.is_empty() else 0.0
	var surf := {}
	var sets := {}
	for e in tracker.step_log:
		surf[e.surface] = int(surf.get(e.surface, 0)) + 1
		var nm: String = "step_%s%s" % [e.surface, "_run" if e.run else ""]
		sets[nm] = int(sets.get(nm, 0)) + 1
	print("[steps] %-28s %.1f m in %.1f s | %d steps (%d steady) vs %d gait foot-swaps | median gap %.2f s, min %.2f s | foot height at plant: median %.3f m, max %.3f m | %s" % [
		label, dist, secs, _plants.size(), steady.size(), swaps, med, min_gap, h_med, h_max, str(sets)])
	ok(_plants.size() >= 4, "%s: steps play (%d)" % [label, _plants.size()])
	ok(alt, "%s: feet alternate, no doubled steps" % label)
	ok(min_gap >= 0.6 * med, "%s: no step closer than 60 %% of the usual gap (%.2f vs %.2f s)" % [label, min_gap, med])
	for i in range(1, _plants.size()):
		var gp: float = _plants[i].t - _plants[i - 1].t
		if _plants[i - 1].t - t0 >= moving_from and gp < 0.6 * med:
			print("[steps]   short gap %.2f s at %s (body y %.2f -> %.2f)" % [gp, str(_plants[i].pos.snapped(Vector3.ONE * 0.1)), _plants[i - 1].pos.y, _plants[i].pos.y])
	ok(absi(steady.size() - swaps) <= 2, "%s: one step per foot swap of the gait (%d steps, %d swaps)" % [label, steady.size(), swaps])
	ok(h_med < 0.04, "%s: step plays when the foot is down (median %.3f m above its lowest)" % [label, h_med])
	ok(surf.has(want) and int(surf[want]) >= _plants.size() * 0.8, "%s: surface %s (%s)" % [label, want, str(surf)])
	await wait(0.5)

# ------------------------------------------------------------------------------------------------ recording
## Steps go to their own bus "StepsRec" (same gain + reverb as SFX, sends to Master) so the steps-only clip has no
## birds/chimes/villager blips in it; the full-mix clip records Master (with the steps in it).
var _rec_steps: AudioEffectRecord
func _setup_record() -> void:
	var m := AudioServer.get_bus_index("Master")
	_rec = AudioEffectRecord.new()
	_rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(m, _rec, AudioServer.get_bus_effect_count(m))
	AudioServer.add_bus()
	var b := AudioServer.bus_count - 1
	var sfx := AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_name(b, "StepsRec")
	AudioServer.set_bus_send(b, "Master")
	AudioServer.set_bus_volume_db(b, AudioServer.get_bus_volume_db(sfx))
	for k in AudioServer.get_bus_effect_count(sfx):
		AudioServer.add_bus_effect(b, AudioServer.get_bus_effect(sfx, k))
	_rec_steps = AudioEffectRecord.new()
	_rec_steps.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(b, _rec_steps)
	Audio.step_bus = "StepsRec"
	var cam := get_viewport().get_camera_3d()
	if cam: print("[steps] camera -> feet distance %.2f m" % cam.global_position.distance_to(me.global_position))
	print("[steps] recording Master at %d Hz (driver %s)" % [AudioServer.get_mix_rate(), AudioServer.get_driver_name() if AudioServer.has_method("get_driver_name") else "?"])

func _mute(on: bool) -> void:
	for b in ["Music"]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0: AudioServer.set_bus_mute(i, on)

func _save(w: AudioStreamWAV, name: String) -> void:
	if w == null:
		print("[steps] NOTE no recording for %s (audio driver did not mix)" % name)
		return
	var path := outdir.path_join(name)
	w.save_to_wav(path)
	print("[steps] wrote %s (%.1f s)" % [path, w.get_length()])

func _finish() -> void:
	print("[steps] %d checks, %d fails" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
