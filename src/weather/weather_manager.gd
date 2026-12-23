class_name WeatherManager
extends Node3D
## Weather entry point (node "Weather" under WorldRoot, group "weather").
##
## Host-driven and deterministic: each day has a schedule of [minute, state] segments generated from a
## per-world seed (WeatherData.generate_day). The schedule lives in GameState.world["weather"], so it is
## saved with the world and arrives in the join snapshot; the host re-broadcasts it whenever it changes
## (new day, force_weather). Every peer derives the same state from the synced clock, and blends the
## look parameters smoothly over ~TRANSITION_MIN in-game minutes. Lightning is seeded per game minute so
## co-op friends see (and hear) the same flashes.
##
## Public API: current(), is_raining(), is_stormy(), wind_vector(), force_weather(state, minutes, instant),
## get_intensity(kind), forecast(day), headline(day), label(state), icon_path(state),
## fish_weight(id), bug_weight(id), spawn_mult(kind), params(). Signals below.

signal weather_changed(state: String)
## A lightning flash just happened. Audio: play a distant rumble after delay_sec (0.8..4 s), strength 0..1.
signal thunder(delay_sec: float, strength: float)
signal forecast_changed

const TRANSITION_MIN := 40.0       # in-game minutes for a full 0→1 parameter blend
const WET_FILL_MIN := 28.0         # minutes of steady light rain to soak the ground
const WET_DRY_MIN := 150.0         # minutes to dry out fully under clear skies
const FARM_WATER_EVERY := 30       # game minutes between "rain waters the soil" calls while raining

var state := "clear"
var p := {}                         # blended look params (see WeatherData.PARAM_KEYS)
var wet := 0.0
var flash := 0.0                    # 0..1 lightning flash brightness right now

var _world: Node
var _sky: Node                      # World's SkyCycle (has env, sun, sky_mat)
var _features := PackedStringArray()
var _fx: WeatherFx
var _fallback: WeatherFallback
var _last_tm := -1
var _last_farm_water := -9999
var _strikes: Array = []            # pending [time_left, strength, delay, bolt]
var _flash_t := 99.0
var _flash_strength := 0.0
var _started := false

func _ready() -> void:
	name = "Weather"
	add_to_group("weather")
	process_priority = 50           # after World's SkyCycle so post-adjustments win
	_world = get_node_or_null("../World")
	if _world:
		_sky = _world.get("sky")
		if _world.has_method("weather_features"):
			_features = PackedStringArray(_world.weather_features())
	_ensure_data()
	state = _target_state()
	p = WeatherData.params(state).duplicate()
	wet = float(_data().get("wet", 0.0))
	_fx = WeatherFx.new()
	add_child(_fx)
	_fx.setup(_world)
	_fallback = WeatherFallback.new()
	_fallback.setup(_world, _sky, _features)
	Events.new_day.connect(_on_new_day)
	if Net.is_host():
		Net.peer_ready.connect(_on_peer_ready)
	_started = true

# ================================================================================== public API
## Current weather state: clear, partly_cloudy, overcast, rain, storm, fog, windy, rainbow.
func current() -> String:
	return state

## Alias for teams that asked for it (Wildlife).
func current_state() -> String:
	return state

func is_raining() -> bool:
	return state == "rain" or state == "storm"

func is_stormy() -> bool:
	return state == "storm"

## True while it's wet enough that villagers want shelter / umbrellas.
func wants_shelter() -> bool:
	return float(p.get("rain", 0.0)) > 0.25

## World-space wind: direction (XZ) * strength in m/s (≈0.5 calm .. 7 windy/storm).
func wind_vector() -> Vector3:
	var d := _wind_dir()
	var s := lerpf(0.4, 7.0, float(p.get("wind", 0.2)))
	return Vector3(d.x, 0.0, d.y) * s

## 0..1 wind strength (Wildlife alias of get_intensity("wind")).
func wind_strength() -> float:
	return float(p.get("wind", 0.2))

## True while Weather's own rainbow arc is showing (Events skips its Rainbow Bloom arc then).
func rainbow_visible() -> bool:
	return float(p.get("rainbow", 0.0)) > 0.05

## 0..1 intensities for audio/visuals. kind: rain, storm, wind, fog, cloud, wet, rainbow, flash, beams.
func get_intensity(kind: String = "rain") -> float:
	match kind:
		"wet":
			return wet
		"flash":
			return flash
		"cloud":
			return clampf((float(p.get("cloud", 0.4)) - 0.4) / 0.6, 0.0, 1.0)
	return float(p.get(kind, 0.0))

## Snapshot of all blended params plus wet/flash/wind_dir (handy for shaders/other teams).
func params() -> Dictionary:
	var d := p.duplicate()
	d["wet"] = wet
	d["flash"] = flash
	d["wind_dir"] = _wind_dir()
	return d

## Change the weather now (host-authoritative; clients forward the request). Lasts `minutes`
## (then the day's forecast resumes). instant=true snaps visuals (tests / cutscenes).
func force_weather(new_state: String, minutes: int = 180, instant: bool = false) -> void:
	if not new_state in WeatherData.STATES:
		push_warning("Weather: unknown state '%s'" % new_state)
		return
	if Net.is_host():
		_do_force(new_state, minutes, instant)
	else:
		_rq_force.rpc_id(1, new_state, minutes, instant)

## Schedule for a day: Array of [minute, state]. Today and tomorrow are always available.
func forecast(day: int = -1) -> Array:
	if day < 0:
		day = GameState.day()
	var days: Dictionary = _data().days
	if not days.has(str(day)):
		return []
	return days[str(day)]

## The headline weather of a day ("rain", "storm", "fog", "clear"…) for forecast boards.
func headline(day: int = -1) -> String:
	return WeatherData.headline(forecast(day))

func label(s: String = "") -> String:
	return WeatherData.label(s if s != "" else state)

func blurb(s: String = "") -> String:
	return WeatherData.BLURBS.get(s if s != "" else state, "")

## Icon (SVG) for the HUD; picks moon variants at night.
func icon_path(s: String = "") -> String:
	var night := false
	if _world and _world.has_method("is_night"):
		night = _world.is_night()
	return WeatherData.icon_path(s if s != "" else state, night)

## Multiplier for a fish's roll weight in the current weather (1.0 = unchanged).
func fish_weight(fish_id: String) -> float:
	return WeatherData.fish_mult(state, fish_id)

func bug_weight(bug_id: String) -> float:
	return WeatherData.bug_mult(state, bug_id)

## kind: "bugs" (how many bugs are out), "rare_pools" (bubbling pool spawn rate), "fish_bite" (bite speed).
func spawn_mult(kind: String) -> float:
	return WeatherData.spawn_mult(state, kind)

# ================================================================================== data
func _data() -> Dictionary:
	return GameState.world["weather"]

func _ensure_data() -> void:
	if not GameState.world.has("weather") or not (GameState.world["weather"] is Dictionary):
		GameState.world["weather"] = {"seed": randi() % 1000000000 if Net.is_host() else 0, "days": {}, "wet": 0.0}
	var d: Dictionary = GameState.world["weather"]
	if not d.has("days"):
		d["days"] = {}
	if not d.has("seed"):
		d["seed"] = randi() % 1000000000
	_ensure_days()

## Make sure today + tomorrow exist (deterministic from seed, so clients agree even before a sync).
func _ensure_days() -> void:
	if not GameState.world.has("time"):
		return
	var d: Dictionary = _data()
	var days: Dictionary = d.days
	var today := GameState.day()
	for day in [today, today + 1]:
		if days.has(str(day)):
			days[str(day)] = _clean_schedule(days[str(day)])
			continue
		var prev := "clear"
		if days.has(str(day - 1)) and (days[str(day - 1)] as Array).size() > 0:
			prev = String(days[str(day - 1)][-1][1])
		days[str(day)] = WeatherData.generate_day(int(d.seed), day, prev)
	for k in days.keys():
		if int(k) < today - 1:
			days.erase(k)

## JSON round-trips turn ints into floats; normalise.
static func _clean_schedule(a) -> Array:
	var out: Array = []
	if a is Array:
		for seg in a:
			if seg is Array and seg.size() >= 2:
				out.append([int(seg[0]), String(seg[1])])
	return out

func _target_state() -> String:
	if not GameState.world.has("time"):
		return "clear"
	return WeatherData.state_at(forecast(GameState.day()), GameState.minute())

func _on_new_day(_day: int) -> void:
	_ensure_days()
	forecast_changed.emit()
	if Net.is_host() and not Net.offline:
		_apply_data.rpc(_data())

func _on_peer_ready(peer_id: int) -> void:
	if peer_id != 1:
		_apply_data.rpc_id(peer_id, _data())

@rpc("authority", "call_remote", "reliable")
func _apply_data(d: Dictionary) -> void:
	var keep_wet := wet
	GameState.world["weather"] = d
	_ensure_days()
	wet = keep_wet if d.get("wet", null) == null else lerpf(keep_wet, float(d.wet), 0.5)
	forecast_changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _rq_force(new_state: String, minutes: int, instant: bool) -> void:
	# SPEC v27: weather is shared world state (it waters crops, picks fish and events); a joiner can't set it.
	# Forcing stays a host / debug tool. Remote requests are refused and logged.
	if Net.is_host():
		Authority.flag(multiplayer.get_remote_sender_id(), "weather", "remote weather force refused")

func _do_force(new_state: String, minutes: int, instant: bool) -> void:
	_ensure_days()
	var today := GameState.day()
	var now := GameState.minute()
	var sched: Array = forecast(today)
	var resume_state := WeatherData.state_at(sched, now + minutes)
	var out: Array = []
	for seg in sched:
		var m := int(seg[0])
		if m < now or m > now + minutes:
			out.append(seg)
	out.append([now, new_state])
	if now + minutes < 1440:
		out.append([now + minutes, resume_state])
	out.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var clean: Array = []
	for seg in out:
		if clean.size() > 0 and int(seg[0]) == int(clean[-1][0]):
			clean[-1] = seg
		else:
			clean.append(seg)
	_data().days[str(today)] = clean
	if instant:
		_snap_to(new_state)
	forecast_changed.emit()
	if not Net.offline:
		_apply_data.rpc(_data())
		if instant:
			_snap_remote.rpc(new_state)

@rpc("authority", "call_remote", "reliable")
func _snap_remote(s: String) -> void:
	_snap_to(s)

func _snap_to(s: String) -> void:
	p = WeatherData.params(s).duplicate()
	if WeatherData.is_wet_state(s):
		wet = 1.0
	if _fx:
		_fx.snap()

# ================================================================================== tick
func _process(delta: float) -> void:
	if not _started or not GameState.world.has("time"):
		return
	var dm := delta / GameState.REAL_SECONDS_PER_GAME_MINUTE if GameState.in_game else 0.0
	# state from schedule
	var ts := _target_state()
	if ts != state:
		var old := state
		state = ts
		_announce(old, ts)
		weather_changed.emit(ts)
	# blend params towards the target
	var target := WeatherData.params(state)
	var step := dm / TRANSITION_MIN
	for k in WeatherData.PARAM_KEYS:
		var cur := float(p.get(k, 0.0))
		var tgt := float(target[k])
		# rain eases in a little slower than clouds gather, and stops a little faster
		var rate := step
		if k == "rain" and tgt > cur:
			rate = step * 0.8
		elif k == "rainbow" and tgt > cur:
			rate = step * 0.6
		p[k] = move_toward(cur, tgt, rate)
	# wetness
	var rain := float(p.rain)
	if rain > 0.05:
		wet = minf(1.0, wet + dm * (0.35 + rain) / WET_FILL_MIN)
	else:
		var sun_help := 1.0 - 0.6 * get_intensity("cloud")
		wet = maxf(0.0, wet - dm * sun_help / WET_DRY_MIN)
	# per game-minute host jobs + deterministic lightning
	var tm := GameState.total_minutes()
	if tm != _last_tm:
		if _last_tm >= 0:
			_on_minute(tm)
		_last_tm = tm
	_tick_lightning(delta)
	# apply
	_fallback.apply(p, wet, flash, _wind_dir(), delta)
	if _world and _world.has_method("apply_weather"):
		var d := params()
		d["night"] = _night()
		_world.apply_weather(d)
	_fx.update(p, wet, flash, _wind_dir(), wind_vector(), _night(), _sky, delta)
	_boost_night_light()
	_lookdev_wind()

## Lookdev foliage outside World (houses' planters, farm hedges…): 1 = calm .. ~3 = storm.
var _lookdev: Script
var _lookdev_w := -1.0
func _lookdev_wind() -> void:
	var w := float(p.get("wind", 0.2))
	if absf(w - _lookdev_w) < 0.02:
		return
	_lookdev_w = w
	if _lookdev == null and ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		var sc: Script = load("res://src/lookdev/lookdev.gd")
		if sc and sc.get_script_method_list().any(func(m): return m.name == "set_wind"):
			_lookdev = sc
	if _lookdev:
		_lookdev.call("set_wind", lerpf(0.8, 3.0, w), lerpf(0.9, 1.6, w))

## World owns the player's night light; make it a little stronger under clouds, rain and fog so
## the player always reads clearly.
func _boost_night_light() -> void:
	if _world == null:
		return
	var l = _world.get("_player_light")
	if l is OmniLight3D and (l as OmniLight3D).visible:
		var boost := 1.0 + 0.35 * get_intensity("cloud") + 0.2 * float(p.fog) + 0.15 * float(p.storm)
		(l as OmniLight3D).light_energy *= boost

func _on_minute(tm: int) -> void:
	if Net.is_host():
		_data()["wet"] = snappedf(wet, 0.001)
		if float(p.rain) > 0.3 and tm - _last_farm_water >= FARM_WATER_EVERY:
			_last_farm_water = tm
			_water_farms()
	# lightning: seeded by world seed + minute so every peer flashes together
	var storm := float(p.storm)
	if storm > 0.35:
		var h: int = absi(hash([int(_data().seed), tm, "bolt"]))
		if (h % 1000) < int(420.0 * storm):
			var offset := float((h / 1000) % 1000) / 1000.0 * GameState.REAL_SECONDS_PER_GAME_MINUTE
			var strength := 0.55 + 0.45 * float((h / 7) % 100) / 100.0
			var delay := 0.9 + float((h / 13) % 30) / 10.0
			_strikes.append([offset, strength, delay, (h % 3) == 0])

func _tick_lightning(delta: float) -> void:
	for i in range(_strikes.size() - 1, -1, -1):
		var s: Array = _strikes[i]
		s[0] -= delta
		if s[0] <= 0.0:
			_strikes.remove_at(i)
			_flash_t = 0.0
			_flash_strength = s[1]
			thunder.emit(s[2], s[1])
			if s[3] and _fx:
				_fx.bolt(_flash_strength)
	_flash_t += delta
	# soft double-flicker: 0-0.08 s bright, dip, 0.16-0.3 s second glow, gentle tail
	var t := _flash_t
	var f := 0.0
	if t < 0.08:
		f = t / 0.08
	elif t < 0.14:
		f = lerpf(1.0, 0.25, (t - 0.08) / 0.06)
	elif t < 0.24:
		f = lerpf(0.25, 0.8, (t - 0.14) / 0.1)
	elif t < 1.0:
		f = 0.8 * pow(1.0 - (t - 0.24) / 0.76, 2.0)
	flash = f * _flash_strength * 0.75   # kept soft: cozy, not scary

func _water_farms() -> void:
	var farm := get_node_or_null("../Farm")
	if farm and farm.has_method("water_all_outdoor_soil"):
		farm.water_all_outdoor_soil()

func _announce(old: String, s: String) -> void:
	# friendly toasts for the notable moments only
	var msg := ""
	match s:
		"rain":
			if old != "storm":
				msg = "It's starting to rain. Your crops are being watered!"
		"storm":
			msg = "A thunderstorm rolls in. Big fish love this weather!"
		"rainbow":
			msg = "A rainbow! Rare fish and bugs are out."
		"fog":
			msg = "A soft mist settles over the valley."
		"windy":
			msg = "The wind picks up. Leaves are dancing!"
	if msg != "":
		Events.toast.emit(msg, "info")

# ================================================================================== helpers
## Prevailing wind: slowly veers through the day (seeded), mostly from the west.
func _wind_dir() -> Vector2:
	var tm := float(GameState.total_minutes()) if GameState.world.has("time") else 0.0
	var seed_f := float(int(_data().get("seed", 0)) % 1000)
	var ang := 0.35 + sin(tm / 517.0 + seed_f) * 0.6 + sin(tm / 131.0 + seed_f * 1.7) * 0.15
	return Vector2(cos(ang), sin(ang))

func _night() -> float:
	if _world and _world.has_method("night_factor"):
		return _world.night_factor()
	return 0.0
