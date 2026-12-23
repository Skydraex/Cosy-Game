class_name AudioDirector
extends Node
## Persistent audio runtime (lives at /root/AudioDirector, created on first use by the static `Audio` facade,
## survives menu <-> world changes). Owns buses, voice pools, music crossfading, ambience beds and positional
## loop emitters. Game code talks to the static `Audio` class, not to this node.

const Bank := preload("res://src/audio/sound_bank.gd")
const SETTINGS_PATH := "user://settings.cfg"

const POOL_3D := 32
const POOL_2D := 12
const POOL_UI := 6
const MUSIC_BASE_DB := -3.0
const MUSIC_FADE := 4.0
const SAME_SOUND_GAP := 0.035      # ignore exact duplicates fired within this many seconds (same name + spot)

static var _inst: AudioDirector = null
static var _pending: Array = []

var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _pui: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}          # path -> AudioStream
var _last_play: Dictionary = {}      # key -> msec
var _last_variant: Dictionary = {}   # name -> index (avoid immediate repeats)

# music
var _mus: Array[AudioStreamPlayer] = []
var _mus_cur := 0
var _mus_track := ""
var _mus_want := ""
var _mus_gain: Array[float] = [0.0, 0.0]   # linear 0..1 per player
var _mus_fade_speed: Array[float] = [0.25, 0.25]
var _mus_target: Array[float] = [0.0, 0.0]
var _duck_db := 0.0
var _duck_until := 0.0
var _music_enabled := true
var _rest_until := 0.0
var _track_started := 0.0
var _track_len := 0.0
var _loops_before_rest := 2
var music_rests := true              # gentle silences between loops (cozy, less fatigue)
var _override := ""

# ambience beds (2D) and emitters (3D)
var _beds: Dictionary = {}           # name -> {player, cur, target}
var _emitters: Array = []            # AudioStreamPlayer3D loops created via emitter()
var indoors := false
var space := "outdoor"
var _mirror_t := 0.0
var _own_amb_vol := false
var _own_ui_vol := false

# ------------------------------------------------------------------ lifecycle
static func get_instance() -> AudioDirector:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = AudioDirector.new()
	_inst.name = "AudioDirector"
	tree.root.add_child.call_deferred(_inst)
	return _inst

static func queue(callable: Callable) -> void:
	_pending.append(callable)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_buses()
	apply_settings()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.75
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.attenuation_filter_cutoff_hz = 9000.0
		p.attenuation_filter_db = -12.0
		add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	for i in POOL_UI:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"
		add_child(p)
		_pui.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_mus.append(m)
	var q := _pending.duplicate()
	_pending.clear()
	for c in q:
		(c as Callable).call()

func _exit_tree() -> void:
	if _inst == self:
		_inst = null

# ------------------------------------------------------------------ buses + settings
static func setup_buses() -> void:
	for b in ["Music", "SFX", "Ambience", "UI"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	if not _bus_has(sfx, "AudioEffectReverb"):
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.35
		rv.damping = 0.6
		rv.spread = 0.8
		rv.hipass = 0.25
		rv.dry = 1.0
		rv.wet = 0.09
		rv.predelay_msec = 25.0
		AudioServer.add_bus_effect(sfx, rv)
	var amb := AudioServer.get_bus_index("Ambience")
	if not _bus_has(amb, "AudioEffectLowPassFilter"):
		var lpf := AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(amb, lpf)
	# P77: water loops get their own soft bus under Ambience (7 kHz low-pass, gentle high shelf) - never harsh
	if AudioServer.get_bus_index("AmbWater") == -1:
		AudioServer.add_bus()
		var wi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(wi, "AmbWater")
		AudioServer.set_bus_send(wi, "Ambience")
	var wb := AudioServer.get_bus_index("AmbWater")
	if not _bus_has(wb, "AudioEffectLowPassFilter"):
		var wl := AudioEffectLowPassFilter.new()
		wl.cutoff_hz = 7000.0
		AudioServer.add_bus_effect(wb, wl)
		var hs := AudioEffectHighShelfFilter.new()
		hs.cutoff_hz = 3000.0
		hs.gain = 0.6               # about -4.4 dB above 3 kHz
		AudioServer.add_bus_effect(wb, hs)
	var master := AudioServer.get_bus_index("Master")
	if not _bus_has(master, "AudioEffectHardLimiter"):
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		lim.pre_gain_db = 0.0
		AudioServer.add_bus_effect(master, lim)

static func _bus_has(bus: int, cls: String) -> bool:
	for k in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, k).get_class() == cls:
			return true
	return false

static func _bus_effect(bus_name: String, cls: String) -> AudioEffect:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return null
	for k in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, k)
		if e.get_class() == cls:
			return e
	return null

## Reads user://settings.cfg [audio] (written by the UI team): master, music, sfx (0..1) and optional
## ambience, ui. Without their own keys, Ambience and UI follow the sfx slider.
func apply_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	var master := float(cfg.get_value("audio", "master", 0.8))
	var music := float(cfg.get_value("audio", "music", 0.7))
	var sfx := float(cfg.get_value("audio", "sfx", 0.8))
	_own_amb_vol = cfg.has_section_key("audio", "ambience")
	_own_ui_vol = cfg.has_section_key("audio", "ui")
	set_bus_linear("Master", master)
	set_bus_linear("Music", music)
	set_bus_linear("SFX", sfx)
	set_bus_linear("Ambience", float(cfg.get_value("audio", "ambience", sfx)))
	set_bus_linear("UI", float(cfg.get_value("audio", "ui", sfx)))

static func set_bus_linear(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	var lin := clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lin, 0.0001)))
	AudioServer.set_bus_mute(i, lin <= 0.001)

func _mirror_sfx_volume() -> void:
	# UiSettings changes the SFX bus live; keep Ambience/UI in step unless they have their own sliders.
	var s := AudioServer.get_bus_index("SFX")
	if s < 0:
		return
	for b in ["Ambience", "UI"]:
		if (b == "Ambience" and _own_amb_vol) or (b == "UI" and _own_ui_vol):
			continue
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, AudioServer.get_bus_volume_db(s))
			AudioServer.set_bus_mute(i, AudioServer.is_bus_mute(s))

# ------------------------------------------------------------------ lookup
func resolve(sound: String) -> String:
	if Bank.SFX.has(sound):
		return sound
	return Bank.ALIASES.get(sound, "")

func has_sound(sound: String) -> bool:
	return resolve(sound) != ""

func load_stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = st
	return st

func pick_stream(sound: String) -> AudioStream:
	var n := resolve(sound)
	if n == "":
		return null
	var paths: Array = Bank.SFX[n].paths
	var idx := 0
	if paths.size() > 1:
		idx = randi() % paths.size()
		if idx == _last_variant.get(n, -1):
			idx = (idx + 1 + randi() % (paths.size() - 1)) % paths.size()
		_last_variant[n] = idx
	return load_stream(paths[idx])

# ------------------------------------------------------------------ one-shots
func play(sound: String, pos = null, volume_db := 0.0, pitch := 1.0, bus := "") -> Node:
	var n := resolve(sound)
	if n == "":
		return null
	var e: Dictionary = Bank.SFX[n]
	if pos is Node3D:
		pos = (pos as Node3D).global_position if (pos as Node3D).is_inside_tree() else null
	var key := n + (str(Vector3i(pos)) if pos is Vector3 else "")
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -1000)) < int(SAME_SOUND_GAP * 1000.0):
		return null
	_last_play[key] = now
	var st := pick_stream(n)
	if st == null:
		return null
	var pv: float = e.pitch
	var ps := pitch * (1.0 + randf_range(-pv, pv))
	var vol: float = float(e.vol) + volume_db
	var vr: float = float(e.get("vrand", 0.0))     # per-play level spread (footsteps: +-2 dB, P39)
	if vr > 0.0:
		vol += randf_range(-vr, vr)
	var b: String = bus if bus != "" else String(e.bus)
	if b == "UI":
		return _play_2d(_pui, st, vol, ps, "UI")
	if pos is Vector3 and float(e.maxd) > 0.0:
		var p := _take_3d()
		p.stream = st
		p.bus = b
		p.volume_db = vol
		p.pitch_scale = ps
		p.max_distance = float(e.maxd)
		p.unit_size = maxf(3.0, float(e.maxd) / 4.0)
		p.global_position = pos
		p.play()
		return p
	return _play_2d(_p2, st, vol, ps, b)

func _play_2d(pool: Array, st: AudioStream, vol: float, ps: float, bus: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = pool[0]
		pool.push_back(pool.pop_front())
	p.stream = st
	p.bus = bus
	p.volume_db = vol
	p.pitch_scale = ps
	p.play()
	return p

func _take_3d() -> AudioStreamPlayer3D:
	for q in _p3:
		if not q.playing:
			return q
	# steal the voice that has played longest
	var best: AudioStreamPlayer3D = _p3[0]
	var best_t := -1.0
	for q in _p3:
		var t := q.get_playback_position()
		if t > best_t:
			best_t = t
			best = q
	return best

## Jingles/stingers: 2D on SFX bus, music ducks under them.
func stinger(sound: String, volume_db := 0.0) -> void:
	var n := resolve(sound)
	if n == "":
		return
	play(n, null, volume_db)
	duck_music(-9.0, float(Bank.SFX[n].len) * 0.85)

func duck_music(db: float, secs: float) -> void:
	_duck_db = minf(_duck_db, db) if Time.get_ticks_msec() / 1000.0 < _duck_until else db
	_duck_until = maxf(_duck_until, Time.get_ticks_msec() / 1000.0 + secs)

# ------------------------------------------------------------------ music
## Request a track by name ("morning","day","evening","night","rain","menu"; "" = silence). Crossfades.
func music(track: String, fade := MUSIC_FADE) -> void:
	_mus_want = track
	if track == _mus_track:
		return
	_switch_music(track, fade)

func _switch_music(track: String, fade: float) -> void:
	var old := _mus_cur
	_mus_target[old] = 0.0
	_mus_fade_speed[old] = 1.0 / maxf(fade, 0.05)
	_mus_track = track
	_rest_until = 0.0
	if track == "" or not _music_enabled or not Bank.MUSIC.has(track):
		_mus_track = "" if not Bank.MUSIC.has(track) else track
		return
	var st := load_stream(Bank.MUSIC[track])
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	var nxt := 1 - old
	_mus_cur = nxt
	_mus[nxt].stream = st
	_mus[nxt].volume_db = -60.0
	_mus_gain[nxt] = 0.0
	_mus_target[nxt] = 1.0
	_mus_fade_speed[nxt] = 1.0 / maxf(fade, 0.05)
	_mus[nxt].play()
	_track_started = Time.get_ticks_msec() / 1000.0
	_track_len = st.get_length()
	_loops_before_rest = 1 + randi() % 2

func set_music_override(track: String) -> void:
	_override = track
	if track != "":
		music(track, 2.5)

func get_music_override() -> String:
	return _override

func current_music() -> String:
	return _mus_track

func set_music_enabled(on: bool) -> void:
	_music_enabled = on
	if not on:
		music("", 1.5)

func _update_music(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# cozy breathers: after 1-2 loops, fade to silence for 25-55 s (ambience carries), then resume
	if music_rests and _mus_track != "" and _override == "" and _mus_track != "menu" and _track_len > 0.0:
		if _rest_until == 0.0 and now - _track_started > _track_len * _loops_before_rest - MUSIC_FADE:
			_rest_until = now + randf_range(25.0, 55.0)
			_mus_target[_mus_cur] = 0.0
			_mus_fade_speed[_mus_cur] = 1.0 / 6.0
		elif _rest_until > 0.0 and now > _rest_until:
			var t := _mus_track
			_mus_track = ""
			_switch_music(t, 5.0)
	if now > _duck_until:
		_duck_db = move_toward(_duck_db, 0.0, delta * 6.0)
	for i in 2:
		_mus_gain[i] = move_toward(_mus_gain[i], _mus_target[i], _mus_fade_speed[i] * delta)
		var p := _mus[i]
		if _mus_gain[i] <= 0.001:
			if p.playing and _mus_target[i] == 0.0:
				p.stop()
			p.volume_db = -80.0
		else:
			# equal-power-ish curve
			p.volume_db = linear_to_db(sin(_mus_gain[i] * PI * 0.5)) + MUSIC_BASE_DB + _duck_db

# ------------------------------------------------------------------ ambience beds (2D)
## Set the target level (0..1 linear) of a 2D ambience bed; it fades smoothly. Beds start/stop themselves.
func bed(name: String, level: float, fade_per_sec := 0.35) -> void:
	if not Bank.AMBIENCE.has(name):
		return
	var b: Dictionary = _beds.get(name, {})
	if b.is_empty():
		if level <= 0.001:
			return
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		var st := load_stream(Bank.AMBIENCE[name])
		if st == null:
			return
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		b = {"player": p, "cur": 0.0, "target": 0.0, "speed": fade_per_sec}
		_beds[name] = b
	b.target = clampf(level, 0.0, 1.5)
	b.speed = fade_per_sec

func bed_level(name: String) -> float:
	return float(_beds.get(name, {}).get("cur", 0.0))

func _update_beds(delta: float) -> void:
	for name in _beds.keys():
		var b: Dictionary = _beds[name]
		var p: AudioStreamPlayer = b.player
		b.cur = move_toward(float(b.cur), float(b.target), float(b.speed) * delta)
		if b.cur <= 0.002:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
		else:
			if not p.playing:
				p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0))
			p.volume_db = linear_to_db(b.cur)

func silence_beds(fade_per_sec := 0.5) -> void:
	for name in _beds:
		_beds[name].target = 0.0
		_beds[name].speed = fade_per_sec

# ------------------------------------------------------------------ positional loops
## A looping positional sound (fire, waterfall, river...) parented to `parent` (or to this node at `pos`).
## Returns the AudioStreamPlayer3D; free it (or its parent) to stop. Uses the Ambience bus.
func emitter(name: String, parent: Node = null, pos := Vector3.ZERO, volume_db := 0.0, max_distance := 35.0) -> AudioStreamPlayer3D:
	var path: String = Bank.AMBIENCE.get(name, "")
	var st: AudioStream = null
	if path != "":
		st = load_stream(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
	else:
		var n := resolve(name)
		if n == "":
			return null
		st = pick_stream(n)
	if st == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.bus = "Ambience"
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = maxf(2.0, max_distance / 6.0)
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.panning_strength = 0.7
	p.attenuation_filter_cutoff_hz = 6000.0
	p.attenuation_filter_db = -18.0
	p.autoplay = true
	if parent != null:
		parent.add_child(p)
		if pos != Vector3.ZERO:
			p.position = pos
	else:
		add_child(p)
		p.global_position = pos
	if p.is_inside_tree():
		p.play(randf() * maxf(st.get_length() - 1.0, 0.0))
	_emitters.append(p)
	return p

# ------------------------------------------------------------------ space / indoors
## "outdoor" | "indoor" | "cave": adjusts SFX reverb and muffles the outdoor ambience when indoors.
func set_space(s: String) -> void:
	space = s
	var rv := _bus_effect("SFX", "AudioEffectReverb") as AudioEffectReverb
	if rv:
		match s:
			"cave":
				rv.room_size = 0.85; rv.wet = 0.28; rv.damping = 0.4; rv.predelay_msec = 45.0
			"indoor":
				rv.room_size = 0.22; rv.wet = 0.12; rv.damping = 0.7; rv.predelay_msec = 8.0
			_:
				rv.room_size = 0.35; rv.wet = 0.09; rv.damping = 0.6; rv.predelay_msec = 25.0

func set_indoors(on: bool) -> void:
	indoors = on
	set_space("indoor" if on else ("outdoor" if space == "indoor" else space))

func _update_indoor_filter(delta: float) -> void:
	var lpf := _bus_effect("Ambience", "AudioEffectLowPassFilter") as AudioEffectLowPassFilter
	if lpf:
		var want := 1100.0 if indoors else 20000.0
		lpf.cutoff_hz = lerpf(lpf.cutoff_hz, want, clampf(delta * 3.0, 0.0, 1.0))

# ------------------------------------------------------------------ frame
## Outside a world session (main menu, character creator, loading) play the main theme automatically.
func _auto_menu_music() -> void:
	if _override != "" or not _music_enabled:
		return
	var world_audio := get_node_or_null("/root/Main/WorldRoot/Audio")
	if world_audio == null and _mus_track != "menu":
		music("menu", 3.0)

func _process(delta: float) -> void:
	_update_music(delta)
	_update_beds(delta)
	_update_indoor_filter(delta)
	_mirror_t += delta
	if _mirror_t > 0.5:
		_mirror_t = 0.0
		_mirror_sfx_volume()
		_auto_menu_music()
		_emitters = _emitters.filter(func(e): return is_instance_valid(e))
