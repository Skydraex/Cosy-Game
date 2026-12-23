extends Node3D
## World audio driver — node "Audio" under /root/Main/WorldRoot (instanced by world_root.gd).
## Every frame it reads the clock, weather, player position and indoor state and steers the persistent
## AudioDirector: music by time of day + weather, ambience beds (birds, crickets, rain, wind, leaves, village),
## moving river/lake shore emitters, marker-based loops (waterfall, fires, caves), little positional
## life sprinkles (songbirds by day, owls/frogs at night) and the village bell.
## When this node leaves the tree (back to menu) the beds fade and the menu theme returns.

const MORNING := 5.0
const DAY := 10.0
const EVENING := 17.0
const NIGHT := 20.5

var _dir: AudioDirector
var _weather: Node = null
var _rain := 0.0
var _storm := 0.0
var _wind := 0.15
var _fog := 0.0
var _river: AudioStreamPlayer3D
var _lake: AudioStreamPlayer3D
var _sprinkle_t := 3.0
var _night_call_t := 20.0
var _last_bell_hour := -1
var _thunder_hooked := false
var _weather_poll := 0.0
var _cave_markers: Array[Vector3] = []
var _scanned := false
var _in_cave := false
var _pool_emitters: Dictionary = {}   # fishing pool id -> AudioStreamPlayer3D
var _falls: Array[AudioStreamPlayer3D] = []

# P77 (owner: water "incredibly loud, harsh on the ears"). Water loops: base dB, distance where they reach silence,
# inverse-distance unit size. They play through the "AmbWater" bus (7 kHz low-pass + soft high shelf) and are
# faded to silence by max_d, crossfaded so the waterfall takes over from the stream near the falls, and
# energy-normalised so two beds never stack.
const WATER := {"river": [-8.0, 25.0, 5.0], "lake": [-9.0, 25.0, 5.0], "waterfall": [-8.0, 45.0, 6.0],
	"brook": [-9.0, 20.0, 4.0], "fountain": [-16.0, 14.0, 3.0]}
var _brook: AudioStreamPlayer3D          # SPEC v33 streams: one calm brook loop on the nearest stream
var _stream_lines: Array = []            # WorldFeatures.STREAMS as Vector3 polylines
var _fountain: AudioStreamPlayer3D
var _fires: Array[Vector3] = []          # fire loops already placed (one per ~6 m)
var _tavern_out: AudioStreamPlayer3D     # SPEC v35 lively: tavern murmur spilling onto the patio in the evening
var _frog_t := 8.0
var _pool_poll := 1.0

func _ready() -> void:
	_dir = AudioDirector.get_instance()
	Audio.music_auto()
	await get_tree().process_frame
	_river = _make_mover("river")
	_lake = _make_mover("lake")
	# read dynamically: streams arrive with World's SPEC v33 map (no hard dependency on the constant)
	var wf: Script = load("res://src/world/world_features.gd") as Script
	var streams: Array = wf.get_script_constant_map().get("STREAMS", []) if wf else []
	for line in streams:
		var pl: Array = []
		for v in line: pl.append(Vector3(v.x, Layout.WATER_Y, v.y))
		_stream_lines.append(pl)
	if not _stream_lines.is_empty():
		_brook = _make_mover("brook")
	_hook_weather()

func _exit_tree() -> void:
	if _dir and is_instance_valid(_dir):
		_dir.silence_beds(0.6)
		if _dir.get_music_override() == "":
			_dir.music("menu", 3.0)

func _make_mover(name: String, pos := Vector3(0, -1000, 0)) -> AudioStreamPlayer3D:
	var w: Array = WATER[name]
	var e := Audio.emitter(name, self, pos, float(w[0]), float(w[1]))
	if e:
		e.bus = "AmbWater" if AudioServer.get_bus_index("AmbWater") >= 0 else "Ambience"
		e.unit_size = float(w[2])
		e.attenuation_filter_cutoff_hz = 4500.0
	return e

## Compatibility entry for teams that look the world Audio node up (Fishing: "fishing_" + name).
func play_sfx(sound: String, pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	if sound == "fishing_ui_click":
		Audio.play_ui("ui_click", volume_db)
		return
	if sound in ["fishing_catch", "fishing_catch_rare"]:
		Audio.stinger(sound, volume_db)
		return
	Audio.play(sound, pos, volume_db, pitch)

## Soft bubbling/chime loop on every rare fishing pool (Fishing.get_pools()).
func _update_pools() -> void:
	var f := get_node_or_null("/root/Main/WorldRoot/Fishing")
	if f == null or not f.has_method("get_pools"):
		return
	var seen := {}
	for d in f.get_pools():
		if not (d is Dictionary) or not d.has("pos"):
			continue
		var id := str(d.get("id", ""))
		seen[id] = true
		var e: AudioStreamPlayer3D = _pool_emitters.get(id)
		if e == null or not is_instance_valid(e):
			e = Audio.emitter("pool", self, d.pos, -12.0 if not d.get("special", false) else -9.0, 16.0)
			if e:
				e.unit_size = 2.5
				if AudioServer.get_bus_index("AmbWater") >= 0: e.bus = "AmbWater"
			if e == null:
				continue
			_pool_emitters[id] = e
			Audio.play("rare_pool", d.pos, -4.0)
		else:
			e.global_position = d.pos
	for id in _pool_emitters.keys():
		if not seen.has(id):
			var e2 = _pool_emitters[id]
			if is_instance_valid(e2):
				e2.queue_free()
			_pool_emitters.erase(id)

# ------------------------------------------------------------------ weather
func _hook_weather() -> void:
	_weather = get_node_or_null("/root/Main/WorldRoot/Weather")
	if _weather == null:
		var g := get_tree().get_nodes_in_group("weather")
		_weather = g[0] if g.size() > 0 else null
	if _weather == null or _thunder_hooked:
		return
	if _weather.has_signal("thunder"):
		_weather.connect("thunder", _on_thunder)
	if _weather.has_signal("weather_changed"):
		_weather.connect("weather_changed", _on_weather_changed)
	_thunder_hooked = true

func _on_thunder(delay_sec: float, strength: float) -> void:
	Audio.thunder(delay_sec, strength * (0.45 if _dir.indoors else 1.0))

func _on_weather_changed(state: String) -> void:
	if state == "rainbow":
		Audio.play("rainbow", null, -4.0)

func _intensity(kind: String) -> float:
	if _weather and is_instance_valid(_weather) and _weather.has_method("get_intensity"):
		return clampf(float(_weather.get_intensity(kind)), 0.0, 1.0)
	return 0.0

# ------------------------------------------------------------------ helpers
func _listener_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var lp = Net.local_player() if Net.has_method("local_player") else null
	if lp is Node3D and (lp as Node3D).is_inside_tree():
		return (lp as Node3D).global_position
	return cam.global_position if cam else Vector3.ZERO

static func _smooth(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)

## 0 at night, 1 by day, with dawn/dusk ramps.
static func daylight(h: float) -> float:
	return _smooth(h, 4.8, 6.3) * (1.0 - _smooth(h, 19.3, 20.8))

func _pick_track(h: float) -> String:
	if _rain > 0.35 or _storm > 0.25:
		return "rain"
	if h >= MORNING and h < DAY:
		return "morning"
	if h >= DAY and h < EVENING:
		return "day"
	if h >= EVENING and h < NIGHT:
		return "evening"
	return "night"

func _closest_on_polyline(p: Vector3, pts: Array) -> Vector3:
	var best := Vector3(0, -1000, 0)
	var bd := INF
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := Vector3(lerpf(a.x, b.x, t), Layout.WATER_Y, lerpf(a.z, b.z, t))
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < bd:
			bd = d
			best = c
	return best

func _scan_markers() -> void:
	_scanned = true
	var world := get_node_or_null("/root/Main/WorldRoot/World")
	if world == null or not world.has_method("markers"):
		return
	var m = world.markers()
	if not (m is Dictionary):
		return
	for k in m:
		var key := String(k).to_lower()
		var p = m[k]
		if not (p is Vector3):
			continue
		if "waterfall" in key and not ("pool" in key or "cave" in key):
			# one loop per waterfall (markers "waterfall_pool" and "secret_waterfall_cave" used to stack 3 copies)
			var dup := false
			for f in _falls:
				if f.global_position.distance_to(p) < 15.0: dup = true
			if not dup:
				var e := _make_mover("waterfall", p)
				if e: _falls.append(e)
		elif ("campfire" in key or "hearth" in key or "forge" in key or "bonfire" in key) and not key.ends_with("_ledger"):
			# SPEC v35: hearth_shrine + great_hearth (+ the Ledger lectern) stand within 3 m: one loop per ~6 m
			var dup_f := false
			for q in _fires:
				if q.distance_to(p) < 6.0: dup_f = true
			if not dup_f:
				_fires.append(p)
				var outdoor := "great_hearth" in key or "hearth_shrine" in key or "bonfire" in key or "campfire" in key
				Audio.emitter("fire", self, p, -8.0 if outdoor else -6.0, 14.0 if outdoor else 18.0)
		elif key == "fountain" and _fountain == null:
			_fountain = _make_mover("fountain", p + Vector3(0, 0.8, 0))
		elif key == "tavern_patio" and _tavern_out == null:
			_tavern_out = Audio.emitter("tavern", self, p + Vector3(0, 1.2, 0), -80.0, 18.0)
			if _tavern_out: _tavern_out.unit_size = 3.0
		elif "tavern_inside" in key:
			Audio.emitter("tavern", self, p, -6.0, 16.0)
		if "cave" in key or "tunnel" in key or "grotto" in key:
			_cave_markers.append(p)
	_scan_chimneys(world)

## SPEC v35 lively: a muffled hearth crackle under every smoking chimney (World's "ChimneySmoke" particles).
func _scan_chimneys(world: Node) -> void:
	var placed: Array[Vector3] = []
	for n in world.find_children("ChimneySmoke", "", true, false):
		if not (n is Node3D): continue
		var sp := (n as Node3D).global_position
		var dup := false
		for q in placed:
			if Vector2(q.x - sp.x, q.z - sp.z).length() < 5.0: dup = true
		if dup: continue
		placed.append(sp)
		var gy: float = float(world.height_at(sp.x, sp.z)) if world.has_method("height_at") else 0.0
		var e := Audio.emitter("chimney", self, Vector3(sp.x, gy + 2.0, sp.z), -14.0, 12.0)
		if e: e.unit_size = 2.5

## Presence 1 near a water loop, 0 at its max distance (smooth), so nothing pops at the cut-off.
func _presence(e: AudioStreamPlayer3D, lp: Vector3, max_d: float) -> float:
	var d := e.global_position.distance_to(lp)
	return 1.0 - _smooth(d, max_d * 0.45, max_d)

func _mix_water(lp: Vector3, indoors: bool) -> void:
	var items: Array = []        # [player, base_db, presence]
	var falls_p := 0.0
	for f in _falls:
		if is_instance_valid(f):
			var pf := _presence(f, lp, float(WATER.waterfall[1]))
			falls_p = maxf(falls_p, pf)
			items.append([f, float(WATER.waterfall[0]), pf])
	if _fountain and is_instance_valid(_fountain):
		items.append([_fountain, float(WATER.fountain[0]), _presence(_fountain, lp, float(WATER.fountain[1]))])
	for pair in [[_river, "river"], [_lake, "lake"], [_brook, "brook"]]:
		var e: AudioStreamPlayer3D = pair[0]
		if e and is_instance_valid(e):
			# crossfade: the waterfall replaces the calm stream/lake bed as you get close to it
			var pr := _presence(e, lp, float(WATER[pair[1]][1])) * (1.0 - 0.8 * falls_p)
			items.append([e, float(WATER[pair[1]][0]), pr])
	var sum2 := 0.0
	for it in items: sum2 += float(it[2]) * float(it[2])
	var norm := sqrt(maxf(1.0, sum2))     # equal-power: two beds together are never louder than one
	for it in items:
		var g: float = float(it[2]) / norm
		var e: AudioStreamPlayer3D = it[0]
		e.volume_db = float(it[1]) + linear_to_db(maxf(g, 0.0001)) + (-8.0 if indoors else 0.0)
		var on := g > 0.002
		if e.stream_paused == on: e.stream_paused = not on

# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if _dir == null or not is_instance_valid(_dir):
		_dir = AudioDirector.get_instance()
		return
	if not _scanned and Engine.get_process_frames() % 30 == 0:
		_scan_markers()
	_pool_poll -= delta
	if _pool_poll <= 0.0:
		_pool_poll = 2.0
		_update_pools()
	_weather_poll -= delta
	if _weather_poll <= 0.0:
		_weather_poll = 0.1
		if _weather == null or not is_instance_valid(_weather):
			_thunder_hooked = false
			_hook_weather()
		_rain = lerpf(_rain, _intensity("rain"), 0.15)
		_storm = lerpf(_storm, _intensity("storm"), 0.15)
		_wind = lerpf(_wind, maxf(_intensity("wind"), 0.12), 0.1)
		_fog = lerpf(_fog, _intensity("fog"), 0.1)
	var h := GameState.hour_float()
	var lp := _listener_pos()
	var day := daylight(h)
	var night := 1.0 - day
	var indoors := _dir.indoors
	var out_k := 0.35 if indoors else 1.0          # outdoor beds when inside (bus is muffled too)

	# --- cave detection (secret passages)
	var cave := false
	for c in _cave_markers:
		if lp.distance_to(c) < 14.0:
			cave = true
			break
	if cave != _in_cave:
		_in_cave = cave
		_dir.set_space("cave" if cave else ("indoor" if indoors else "outdoor"))
	_dir.bed("cave", 0.9 if cave else 0.0, 0.5)
	var open_k := out_k * (0.25 if cave else 1.0)

	# --- music
	if _dir.get_music_override() == "":
		_dir.music(_pick_track(h))

	# --- beds
	var dawn_chorus := 1.0 + 0.5 * _smooth(h, 5.0, 6.0) * (1.0 - _smooth(h, 7.5, 9.0))
	# SPEC v35: birds follow the day - a dawn chorus, a quieter midday lull, an evening song that fades at dusk
	var lull := 1.0 - 0.3 * _smooth(h, 11.0, 12.5) * (1.0 - _smooth(h, 14.5, 16.0))
	var evensong := 1.0 + 0.2 * _smooth(h, 16.5, 17.5) * (1.0 - _smooth(h, 19.0, 20.3))
	var birds := day * dawn_chorus * lull * evensong * (1.0 - 0.9 * _rain) * (1.0 - _storm) * (1.0 - 0.5 * _fog)
	_dir.bed("birds", birds * 0.9 * open_k)
	_dir.bed("crickets", night * (1.0 - 0.7 * _rain) * (1.0 - _storm) * 0.9 * open_k)
	var light := clampf(_rain * 1.8, 0.0, 1.0) * (1.0 - 0.6 * _smooth(_rain + _storm, 0.6, 1.0))
	var heavy := clampf(_smooth(_rain, 0.55, 1.0) + _storm * 0.8, 0.0, 1.0)
	_dir.bed("rain_light", light * (0.25 if indoors else 1.0) * (0.4 if cave else 1.0), 0.25)
	_dir.bed("rain_heavy", heavy * 0.8 * (0.25 if indoors else 1.0) * (0.4 if cave else 1.0), 0.25)
	_dir.bed("rain_roof", maxf(light, heavy) * (1.0 if indoors else 0.0), 0.5)
	var wind := clampf(_wind * 0.9 + _storm * 0.5, 0.0, 1.2)
	_dir.bed("wind", (0.12 + 0.85 * wind) * open_k, 0.2)
	_dir.bed("leaves", clampf(0.15 + wind * 0.8, 0.0, 1.0) * (0.6 + 0.4 * day) * open_k, 0.2)
	var vd := Vector2(lp.x - Layout.VILLAGE.x, lp.z - Layout.VILLAGE.z).length()
	var near_village := 1.0 - _smooth(vd, Layout.VILLAGE_RADIUS * 0.6, Layout.VILLAGE_RADIUS + 45.0)
	var busy := _smooth(h, 7.0, 9.0) * (1.0 - 0.7 * _smooth(h, 20.0, 22.5))
	_dir.bed("village", near_village * busy * (1.0 - 0.6 * _rain) * 0.85 * (0.5 if indoors else 1.0), 0.3)
	if _tavern_out and is_instance_valid(_tavern_out):
		var eve := _smooth(h, 17.0, 18.5) * (1.0 - _smooth(h, 23.0, 24.0)) + 0.35 * _smooth(h, 11.5, 12.5) * (1.0 - _smooth(h, 14.0, 15.0))
		_tavern_out.volume_db = -14.0 + linear_to_db(maxf(eve * (1.0 - 0.5 * _rain), 0.0001)) + (-8.0 if indoors else 0.0)

	# --- moving water emitters (closest point on the river polyline / lake shore) + falls, mixed together (P77)
	if _river and is_instance_valid(_river) and Layout.RIVER.size() >= 2:
		_river.global_position = _river.global_position.lerp(_closest_on_polyline(lp, Layout.RIVER), clampf(delta * 4.0, 0.0, 1.0))
	if _lake and is_instance_valid(_lake):
		var c: Vector3 = Layout.LAKE.center
		var r: float = Layout.LAKE.radius
		var dir := Vector3(lp.x - c.x, 0, lp.z - c.z)
		var shore := c + (dir.normalized() * r if dir.length() > 0.1 else Vector3(r, 0, 0))
		shore.y = Layout.WATER_Y
		_lake.global_position = shore
	if _brook and is_instance_valid(_brook):
		var bp := Vector3(0, -1000, 0)
		var bd := INF
		for pl in _stream_lines:
			var c := _closest_on_polyline(lp, pl)
			var d := Vector2(c.x - lp.x, c.z - lp.z).length()
			if d < bd:
				bd = d
				bp = c
		# jump when switching to another stream far away, glide along the same one
		_brook.global_position = bp if _brook.global_position.distance_to(bp) > 30.0 else _brook.global_position.lerp(bp, clampf(delta * 4.0, 0.0, 1.0))
	_mix_water(lp, indoors)

	# --- little positional life (only outdoors)
	if not indoors and not cave:
		_sprinkle_t -= delta
		if _sprinkle_t <= 0.0:
			_sprinkle_t = randf_range(3.5, 9.0)
			if birds > 0.25 and randf() < birds:
				var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(10.0, 26.0)
				Audio.play("chirp", lp + off + Vector3(0, randf_range(3.0, 7.0), 0), randf_range(-6.0, 0.0), randf_range(0.92, 1.1))
		_night_call_t -= delta
		if _night_call_t <= 0.0:
			_night_call_t = randf_range(35.0, 80.0)
			if night > 0.7 and _rain < 0.3:
				var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(18.0, 34.0)
				Audio.play("owl" if randf() < 0.6 else "fox_yip", lp + off + Vector3(0, 6, 0), -3.0)
			elif _rain > 0.3 and night > 0.4:
				pass
			elif day > 0.5 and randf() < 0.3:
				var off2 := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(20.0, 40.0)
				Audio.play("wind_chime", Layout.VILLAGE + Vector3(4, 3, -4) if vd < 60.0 else lp + off2, -6.0)

	# --- SPEC v35 gentle night: an occasional frog from the nearest water within 35 m (stream, river or lake shore)
	if not indoors and not cave and night > 0.6 and _rain < 0.5:
		_frog_t -= delta
		if _frog_t <= 0.0:
			_frog_t = randf_range(7.0, 16.0)
			var wp := Vector3.INF
			for e in [_brook, _river, _lake]:
				if e and is_instance_valid(e) and e.global_position.distance_to(lp) < 35.0:
					if wp == Vector3.INF or e.global_position.distance_to(lp) < wp.distance_to(lp): wp = e.global_position
			if wp != Vector3.INF:
				var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(2.0, 6.0)
				Audio.play("croak", wp + side, randf_range(-12.0, -7.0), randf_range(0.9, 1.15))

	# --- village bell at 08:00 and 18:00 (positional at the plaza)
	var hr := int(h)
	if (hr == 8 or hr == 18) and hr != _last_bell_hour and fmod(h, 1.0) < 0.1:
		_last_bell_hour = hr
		Audio.play("village_bell", Layout.VILLAGE + Vector3(0, 9, 0), 0.0)
	elif hr != 8 and hr != 18:
		_last_bell_hour = -1
