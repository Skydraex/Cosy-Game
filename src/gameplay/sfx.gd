class_name Sfx
extends Node
## Procedurally synthesised sound effects (no audio files). Streams are generated once on first use
## and cached. Usage from anywhere:   Sfx.play("chop", global_position)   or   Sfx.play("ui_click")
## Positional when `pos` is a Vector3 / Node3D, otherwise 2D.
## Names: chop, tree_fall, mine, rock_break, pickup, rustle, splash, bite, cast, reel, coin, level,
##        ui_click, step, craft, cook, eat, catch, net, fail, sparkle, bug_flutter

const RATE := 22050
const POOL_3D := 20
const POOL_2D := 8

static var _inst: Sfx = null
static var _streams: Dictionary = {}

var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _pending: Array = []
var _bus := "Master"

## Per-sound base volume (dB) and random pitch spread, tuned so nothing is shrill or repetitive.
const MIX := {
	"chop": [-3.0, 0.08], "tree_fall": [-2.0, 0.03], "mine": [-6.0, 0.07], "rock_break": [-3.0, 0.05],
	"pickup": [-8.0, 0.06], "rustle": [-6.0, 0.12], "splash": [-6.0, 0.08], "bite": [-4.0, 0.05],
	"cast": [-8.0, 0.08], "reel": [-14.0, 0.04], "coin": [-9.0, 0.02], "level": [-6.0, 0.0],
	"ui_click": [-12.0, 0.05], "step": [-16.0, 0.15], "craft": [-6.0, 0.06], "cook": [-8.0, 0.04],
	"eat": [-6.0, 0.08], "catch": [-6.0, 0.0], "net": [-8.0, 0.1], "fail": [-9.0, 0.0],
	"sparkle": [-10.0, 0.05], "bug_flutter": [-18.0, 0.1], "chirp": [-20.0, 0.15],
}

const AUDIO_PATH := "res://src/audio/audio.gd"
static var _audio_checked := false
static var _audio: Script = null

## Delegates to the Audio team's `Audio.play(name, pos)` once src/audio/audio.gd exists
## (and has a static play); otherwise uses the built-in synthesiser below.
static func play(sound: String, pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	if _audio_script():
		if pos is Node3D:
			pos = (pos as Node3D).global_position
		_audio.call("play", sound, pos, volume_db, pitch)
		return
	var s := _get_instance()
	if s == null:
		return
	if not s.is_inside_tree():
		s._pending.append([sound, pos, volume_db, pitch])
		return
	s._play(sound, pos, volume_db, pitch)

static func _audio_script() -> Script:
	if not _audio_checked:
		_audio_checked = true
		if ResourceLoader.exists(AUDIO_PATH):
			var sc := load(AUDIO_PATH) as Script
			if sc:
				for m in sc.get_script_method_list():
					if m.name == "play" and (int(m.flags) & METHOD_FLAG_STATIC):
						_audio = sc
	return _audio

static func _get_instance() -> Sfx:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = Sfx.new()
	_inst.name = "GameplaySfx"
	tree.root.add_child.call_deferred(_inst)
	return _inst

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["SFX", "Sfx", "Effects"]:
		if AudioServer.get_bus_index(b) >= 0:
			_bus = b
			break
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = _bus
		p.unit_size = 6.0
		p.max_distance = 45.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.6
		add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = _bus
		add_child(p)
		_p2.append(p)
	for q in _pending:
		_play(q[0], q[1], q[2], q[3])
	_pending.clear()

func _exit_tree() -> void:
	if _inst == self:
		_inst = null

func _play(sound: String, pos, volume_db: float, pitch: float) -> void:
	var st := stream(sound)
	if st == null:
		return
	var key := "chop" if sound.begins_with("chop_") else ("mine" if sound.begins_with("mine_") else String(ALIASES.get(sound, sound)))
	var mix: Array = MIX.get(key, [-6.0, 0.05])
	var pitch_scale := pitch * (1.0 + randf_range(-mix[1], mix[1]))
	if pos is Node3D:
		pos = (pos as Node3D).global_position
	if pos is Vector3:
		var p := _p3[_i3]
		_i3 = (_i3 + 1) % _p3.size()
		p.stream = st
		p.volume_db = mix[0] + volume_db
		p.pitch_scale = pitch_scale
		p.global_position = pos
		p.play()
	else:
		var p := _p2[_i2]
		_i2 = (_i2 + 1) % _p2.size()
		p.stream = st
		p.volume_db = mix[0] + volume_db
		p.pitch_scale = pitch_scale
		p.play()

# ====================================================================== synthesis
## Audio team's stream when it has the sound, else our synthesised one.
static func stream(sound: String) -> AudioStream:
	var a := _audio_script()
	if a:
		var has := false
		for m in a.get_script_method_list():
			if m.name == "has_sound":
				has = bool(a.call("has_sound", sound))
		if has:
			var st = a.call("stream", sound)
			if st is AudioStream:
				return st
	return synth(sound)

const ALIASES := {"leaf_rustle": "rustle", "coins_many": "coin", "bug_catch": "catch", "drink": "eat"}

static func synth(sound: String) -> AudioStreamWAV:
	if sound.begins_with("chop_"): sound = "chop"
	elif sound.begins_with("mine_"): sound = "mine"
	sound = ALIASES.get(sound, sound)
	if _streams.has(sound):
		return _streams[sound]
	var data: PackedFloat32Array
	match sound:
		"chop": data = _chop()
		"tree_fall": data = _tree_fall()
		"mine": data = _mine()
		"rock_break": data = _rock_break()
		"pickup": data = _pickup()
		"rustle": data = _rustle(0.35)
		"splash": data = _splash(0.65)
		"bite": data = _bite()
		"cast", "net": data = _whoosh(0.32 if sound == "cast" else 0.22)
		"reel": data = _reel()
		"coin": data = _coin()
		"level": data = _arp([523.25, 659.25, 783.99, 1046.5], 0.085, 1.3)
		"catch": data = _arp([587.33, 739.99, 880.0, 1174.66], 0.07, 1.0)
		"fail": data = _arp([392.0, 311.13], 0.16, 0.7)
		"ui_click": data = _ui_click()
		"step": data = _step()
		"craft": data = _knocks(3, 0.16)
		"cook": data = _sizzle(0.8)
		"eat": data = _crunch()
		"sparkle": data = _sparkle()
		"bug_flutter": data = _flutter()
		"chirp": data = _chirp()
		_:
			return null
	var s := to_wav(data)
	_streams[sound] = s
	return s

static func to_wav(data: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var peak := 0.0001
	for v in data:
		peak = maxf(peak, absf(v))
	var g := 0.85 / peak
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i] * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	return w

static func _buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	return b

## Soft attack to avoid clicks.
static func _att(t: float, a := 0.004) -> float:
	return clampf(t / a, 0.0, 1.0)

static func _chop() -> PackedFloat32Array:
	var b := _buf(0.32)
	var lp := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(110.0, 70.0, clampf(t / 0.12, 0, 1))
		ph += TAU * f / RATE
		lp += (randf_range(-1, 1) - lp) * 0.18
		var v := sin(ph) * exp(-t * 16.0) * 0.8
		v += lp * exp(-t * 32.0) * 1.4
		v += sin(TAU * 410.0 * t) * exp(-t * 30.0) * 0.25
		b[i] = v * _att(t, 0.002)
	return b

static func _tree_fall() -> PackedFloat32Array:
	var b := _buf(1.9)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.9:  # creak: buzzy, wobbling low tone swelling up
			var f := 120.0 + 30.0 * sin(t * 13.0) + t * 40.0
			ph += TAU * f / RATE
			var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
			lp += (saw - lp) * 0.08
			v += lp * smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(0.75, 0.9, t)) * 0.5
		if t > 0.85:  # thud + leaves
			var tt := t - 0.85
			lp2 += (randf_range(-1, 1) - lp2) * 0.05
			v += sin(TAU * 52.0 * tt) * exp(-tt * 7.0) * 1.0
			v += lp2 * exp(-tt * 9.0) * 2.2
			v += randf_range(-1, 1) * exp(-tt * 5.0) * 0.08 * (0.5 + 0.5 * sin(tt * 90.0))
		b[i] = v
	return b

static func _mine() -> PackedFloat32Array:
	var b := _buf(0.45)
	for i in b.size():
		var t := float(i) / RATE
		var v := sin(TAU * 1830.0 * t) * exp(-t * 16.0) * 0.32
		v += sin(TAU * 2950.0 * t) * exp(-t * 24.0) * 0.18
		v += sin(TAU * 4420.0 * t) * exp(-t * 36.0) * 0.1
		v += sin(TAU * 130.0 * t) * exp(-t * 28.0) * 0.55
		v += randf_range(-1, 1) * exp(-t * 160.0) * 0.6
		b[i] = v * _att(t, 0.001)
	return b

static func _rock_break() -> PackedFloat32Array:
	var b := _buf(0.9)
	var lp := 0.0
	var grains := [0.0, 0.05, 0.11, 0.19, 0.3]
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.22
		var v := 0.0
		for g in grains:
			if t >= g:
				v += lp * exp(-(t - g) * 26.0) * 0.7
		v += sin(TAU * 70.0 * t) * exp(-t * 9.0) * 0.6
		b[i] = v * _att(t, 0.002)
	return b

static func _pickup() -> PackedFloat32Array:
	var b := _buf(0.16)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(520.0, 1100.0, sqrt(t / 0.16))
		ph += TAU * f / RATE
		b[i] = (sin(ph) + 0.25 * sin(ph * 2.0)) * sin(PI * t / 0.16) * exp(-t * 8.0)
	return b

static func _rustle(secs: float) -> PackedFloat32Array:
	var b := _buf(secs)
	var lp1 := 0.0
	var lp2 := 0.0
	var amp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := randf_range(-1, 1)
		lp1 += (n - lp1) * 0.5
		lp2 += (n - lp2) * 0.08
		if randf() < 0.004: amp = randf_range(0.4, 1.0)
		amp *= 0.9993
		b[i] = (lp1 - lp2) * amp * sin(PI * t / secs)
	return b

static func _splash(secs: float) -> PackedFloat32Array:
	var b := _buf(secs)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := lerpf(0.5, 0.04, clampf(t / secs, 0, 1))
		lp += (randf_range(-1, 1) - lp) * k
		var env := _att(t, 0.01) * exp(-t * 6.0)
		var bub := sin(TAU * (600.0 + 400.0 * t) * t) * exp(-t * 18.0) * 0.15
		b[i] = lp * env + bub
	return b

static func _bite() -> PackedFloat32Array:
	var b := _buf(0.22)
	var ph := 0.0
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * lerpf(380.0, 130.0, clampf(t / 0.1, 0, 1)) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.2
		b[i] = (sin(ph) * exp(-t * 22.0) + lp * exp(-t * 30.0) * 0.6) * _att(t)
	return b

static func _whoosh(secs: float) -> PackedFloat32Array:
	var b := _buf(secs)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := lerpf(0.05, 0.4, t / secs)
		var n := randf_range(-1, 1)
		lp1 += (n - lp1) * k
		lp2 += (n - lp2) * k * 0.2
		b[i] = (lp1 - lp2) * pow(sin(PI * t / secs), 2.0)
	return b

static func _reel() -> PackedFloat32Array:
	var b := _buf(0.05)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 2300.0 * t) * 0.5 + randf_range(-1, 1) * 0.5) * exp(-t * 120.0)
	return b

static func _coin() -> PackedFloat32Array:
	var b := _buf(0.75)
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for n in [[1318.5, 0.0], [1975.5, 0.075]]:
			var tt: float = t - n[1]
			if tt >= 0.0:
				v += (sin(TAU * n[0] * tt) + 0.3 * sin(TAU * n[0] * 2.0 * tt)) * exp(-tt * 7.0) * _att(tt, 0.002)
		b[i] = v
	return b

static func _arp(notes: Array, step: float, secs: float) -> PackedFloat32Array:
	var b := _buf(secs)
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in notes.size():
			var tt: float = t - k * step
			if tt >= 0.0:
				var f: float = notes[k]
				var env := _att(tt, 0.006) * exp(-tt * (4.0 if k == notes.size() - 1 else 7.0))
				v += (sin(TAU * f * tt) + 0.35 * sin(TAU * f * 2.0 * tt) + 0.12 * sin(TAU * f * 3.0 * tt)) * env
		b[i] = v * 0.5
	return b

static func _ui_click() -> PackedFloat32Array:
	var b := _buf(0.06)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 990.0 * t) + 0.4 * sin(TAU * 1980.0 * t)) * exp(-t * 70.0) * _att(t, 0.001)
	return b

static func _step() -> PackedFloat32Array:
	var b := _buf(0.1)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.09
		b[i] = lp * exp(-t * 45.0) * _att(t, 0.003)
	return b

static func _knocks(n: int, gap: float) -> PackedFloat32Array:
	var b := _buf(n * gap + 0.2)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.25
		var v := 0.0
		for k in n:
			var tt := t - k * gap
			if tt >= 0.0:
				v += (sin(TAU * 240.0 * tt) * 0.8 + lp * 0.8) * exp(-tt * 35.0)
		b[i] = v
	return b

static func _sizzle(secs: float) -> PackedFloat32Array:
	var b := _buf(secs)
	var hp := 0.0
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := randf_range(-1, 1) * (1.0 if randf() < 0.3 else 0.2)
		hp = n - prev
		prev = n
		b[i] = hp * 0.4 * sin(PI * t / secs) + sin(TAU * 660.0 * t) * exp(-t * 6.0) * 0.15
	return b

static func _crunch() -> PackedFloat32Array:
	var b := _buf(0.5)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.35
		var v := 0.0
		for g in [0.0, 0.17, 0.33]:
			var tt: float = t - g
			if tt >= 0.0: v += lp * exp(-tt * 40.0)
		b[i] = v
	return b

static func _sparkle() -> PackedFloat32Array:
	var b := _buf(0.8)
	var notes := [2093.0, 2637.0, 3136.0, 2349.0, 2794.0]
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in notes.size():
			var tt: float = t - k * 0.06
			if tt >= 0.0: v += sin(TAU * notes[k] * tt) * exp(-tt * 9.0) * _att(tt, 0.003)
		b[i] = v * 0.4
	return b

static func _flutter() -> PackedFloat32Array:
	var b := _buf(0.3)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1, 1) - lp) * 0.1
		b[i] = lp * (0.5 + 0.5 * sin(TAU * 28.0 * t)) * sin(PI * t / 0.3)
	return b

static func _chirp() -> PackedFloat32Array:
	var b := _buf(0.18)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * (3200.0 + 1400.0 * sin(t * 60.0)) / RATE
		b[i] = sin(ph) * sin(PI * t / 0.18)
	return b
