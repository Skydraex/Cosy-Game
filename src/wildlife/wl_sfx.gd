class_name WildSfx
extends Node3D
## Critter sounds. Prefers the Audio team's bank (Audio.has_sound/Audio.play), then Gameplay's Sfx;
## otherwise uses a tiny built-in synth so the valley is never silent. All quiet and cozy.

const RATE := 22050
const POOL := 8
const NAMES := ["quack", "quack_small", "croak", "hoot", "wing_flap", "caw", "squeak", "thump", "water_plop",
	"fox_yip", "deer_snort", "chirp"]
const VOL := {"quack": -16.0, "quack_small": -20.0, "croak": -17.0, "hoot": -15.0, "wing_flap": -16.0, "caw": -20.0,
	"squeak": -22.0, "thump": -16.0, "water_plop": -14.0, "fox_yip": -18.0, "deer_snort": -18.0, "chirp": -20.0}

static var _own := {}
var _players: Array[AudioStreamPlayer3D] = []
var _i := 0
var _use_shared := {}

func _ready() -> void:
	name = "WildSfx"
	var bus := "Master"
	for b in ["SFX", "Sfx", "Ambience", "Ambient"]:
		if AudioServer.get_bus_index(b) >= 0:
			bus = b
			break
	for k in POOL:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = 5.0
		p.max_distance = 40.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_players.append(p)

func play(nm: String, pos: Vector3, vol_db := 0.0) -> void:
	if nm == "":
		return
	if not _use_shared.has(nm):
		# the Audio team's bank (pre-levelled) first; Gameplay's Sfx synths second; own synth last
		if Audio.has_sound(nm):
			_use_shared[nm] = "audio"
		elif Sfx.stream(nm) != null:
			_use_shared[nm] = "sfx"
		else:
			_use_shared[nm] = ""
	match _use_shared[nm]:
		"audio":
			Audio.play(nm, pos, vol_db)
			return
		"sfx":
			Sfx.play(nm, pos, vol_db)
			return
	var st := _stream(nm)
	if st == null:
		return
	var p := _players[_i]
	_i = (_i + 1) % _players.size()
	p.stream = st
	p.volume_db = VOL.get(nm, -18.0) + vol_db
	p.pitch_scale = randf_range(0.92, 1.08)
	p.global_position = pos
	p.play()

static func _stream(nm: String) -> AudioStreamWAV:
	if _own.has(nm):
		return _own[nm]
	var d: PackedFloat32Array
	match nm:
		"quack": d = _quack(0.22, 1.0)
		"quack_small": d = _quack(0.12, 1.9)
		"croak": d = _croak()
		"hoot": d = _hoot()
		"wing_flap": d = _flaps()
		"caw": d = _caw()
		"squeak": d = _squeak()
		"thump": d = _thump()
		"water_plop": d = _plop()
		"fox_yip": d = _yip()
		"deer_snort": d = _snort()
		"chirp": d = _chirp()
		_:
			return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(d.size() * 2)
	var peak := 0.0001
	for v in d:
		peak = maxf(peak, absf(v))
	for i in d.size():
		bytes.encode_s16(i * 2, int(clampf(d[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	w.data = bytes
	_own[nm] = w
	return w

static func _buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	return b

static func _env(t: float, a: float, len: float) -> float:
	return minf(1.0, t / a) * clampf(1.0 - t / len, 0.0, 1.0)

static func _quack(len: float, pitch: float) -> PackedFloat32Array:
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := (420.0 - 160.0 * t / len) * pitch
		ph += f / RATE
		var saw := fposmod(ph, 1.0) * 2.0 - 1.0
		var nasal := sin(ph * TAU * 3.0) * 0.4
		b[i] = (saw * 0.6 + nasal) * _env(t, 0.01, len) * (0.7 + 0.3 * sin(t * 60.0))
	return b

static func _croak() -> PackedFloat32Array:
	var len := 0.32
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 110.0 + 40.0 * sin(t * 9.0)
		ph += f / RATE
		var pulse := 1.0 if fposmod(t * 38.0, 1.0) < 0.45 else 0.2   # the rattly "rib-bit"
		b[i] = (sin(ph * TAU) + 0.5 * sin(ph * TAU * 2.0)) * pulse * _env(t, 0.015, len)
	return b

static func _hoot() -> PackedFloat32Array:
	var len := 1.1
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var note := 0.0
		var f := 380.0
		if t < 0.32:
			note = _env(t, 0.06, 0.32)
		elif t > 0.45:
			note = _env(t - 0.45, 0.08, 0.6)
			f = 340.0 - (t - 0.45) * 30.0
		ph += f / RATE
		b[i] = (sin(ph * TAU) + 0.15 * sin(ph * TAU * 2.0) + randf_range(-0.04, 0.04)) * note
	return b

static func _flaps() -> PackedFloat32Array:
	var len := 0.6
	var b := _buf(len)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var burst := pow(maxf(0.0, sin(t * TAU * 11.0)), 3.0)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.25)
		b[i] = lp * burst * _env(t, 0.02, len)
	return b

static func _caw() -> PackedFloat32Array:
	var len := 0.5
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var chunk := fposmod(t * 7.0, 1.0)
		var f := 900.0 + 200.0 * sin(t * 40.0)
		ph += f / RATE
		b[i] = (fposmod(ph, 1.0) * 2.0 - 1.0) * (1.0 if chunk < 0.55 else 0.0) * 0.5 * _env(t, 0.01, len)
	return b

static func _squeak() -> PackedFloat32Array:
	var len := 0.14
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (2400.0 + 900.0 * sin(t / len * PI)) / RATE
		b[i] = sin(ph * TAU) * _env(t, 0.008, len)
	return b

static func _thump() -> PackedFloat32Array:
	var len := 0.18
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (90.0 - 50.0 * t / len) / RATE
		b[i] = (sin(ph * TAU) + randf_range(-0.2, 0.2) * exp(-t * 60.0)) * exp(-t * 22.0)
	return b

static func _plop() -> PackedFloat32Array:
	var len := 0.3
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += (300.0 + 900.0 * t / len) / RATE
		b[i] = sin(ph * TAU) * exp(-t * 18.0) + randf_range(-0.15, 0.15) * exp(-t * 30.0)
	return b

static func _yip() -> PackedFloat32Array:
	var len := 0.35
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 700.0 + 500.0 * sin(clampf(t / 0.2, 0.0, 1.0) * PI)
		ph += f / RATE
		b[i] = (sin(ph * TAU) + 0.3 * sin(ph * TAU * 2.0)) * _env(t, 0.01, 0.22)
	return b

static func _snort() -> PackedFloat32Array:
	var len := 0.3
	var b := _buf(len)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		b[i] = lp * _env(t, 0.01, len)
	return b

static func _chirp() -> PackedFloat32Array:
	var len := 0.25
	var b := _buf(len)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := fposmod(t * 12.0, 1.0)
		ph += (3000.0 + 1400.0 * k) / RATE
		b[i] = sin(ph * TAU) * (1.0 if k < 0.6 else 0.0) * _env(t, 0.005, len)
	return b
