extends Node
## Gentle procedural soundscape: a soft kalimba-and-pad music loop (generated on a worker thread),
## birdsong around the player by day and a cricket bed at night. Lives under Resources.

const MUSIC_RATE := 16000
const MUSIC_DB := -21.0
const CRICKET_DB := -24.0

var _music: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _bird_streams: Array = []
var _bird_t := 4.0
var _task := -1
var _music_data: PackedFloat32Array
var _night_w := 0.0

func _ready() -> void:
	if ResourceLoader.exists("res://src/audio/audio.gd"):
		set_process(false)   # the Audio team's music/ambience takes over
		return
	var bus := "Master"
	for b in ["Music", "Ambience", "Ambient"]:
		if AudioServer.get_bus_index(b) >= 0:
			bus = b
			break
	_music = AudioStreamPlayer.new()
	_music.bus = bus
	_music.volume_db = -80.0
	add_child(_music)
	_crickets = AudioStreamPlayer.new()
	_crickets.bus = bus
	_crickets.volume_db = -80.0
	_crickets.stream = Sfx.to_wav(_cricket_loop(), true)
	add_child(_crickets)
	_crickets.play()
	for k in 3:
		_bird_streams.append(Sfx.to_wav(_bird_phrase(k)))
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return   # don't burn CPU synthesising music in headless tests
	_task = WorkerThreadPool.add_task(_gen_music, false, "hearthvale music")

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _gen_music() -> void:
	_music_data = make_music(Layout.SEED)

func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var w := Sfx.to_wav(_music_data, true)
		w.mix_rate = MUSIC_RATE
		_music.stream = w
		_music.play()
		var tw := create_tween()
		tw.tween_property(_music, "volume_db", MUSIC_DB, 6.0).set_trans(Tween.TRANS_SINE)
	var night := GameplayAssets.is_night()
	_night_w = move_toward(_night_w, 1.0 if night else 0.0, delta / 8.0)
	_crickets.volume_db = linear_to_db(maxf(0.0001, _night_w)) + CRICKET_DB
	if _music.playing and _music.stream:
		var target := MUSIC_DB - 4.0 * _night_w
		if _music.volume_db > -60.0:
			_music.volume_db = move_toward(_music.volume_db, target, delta * 2.0)
	# birds: occasional phrases from somewhere nearby, by day
	_bird_t -= delta
	if _bird_t <= 0.0:
		_bird_t = randf_range(5.0, 13.0)
		var me := Net.local_player()
		if me and not night and _bird_streams.size() > 0:
			var a := randf() * TAU
			var pos: Vector3 = me.global_position + Vector3(cos(a) * randf_range(8, 18), randf_range(4, 9), sin(a) * randf_range(8, 18))
			var p := AudioStreamPlayer3D.new()
			p.stream = _bird_streams.pick_random()
			p.volume_db = -14.0
			p.pitch_scale = randf_range(0.9, 1.12)
			p.unit_size = 10.0
			p.bus = _music.bus
			add_child(p)
			p.global_position = pos
			p.play()
			p.finished.connect(p.queue_free)

# ====================================================================== synthesis (thread-safe, static)
static func make_music(seed: int) -> PackedFloat32Array:
	var rate := MUSIC_RATE
	var beat := 60.0 / 72.0
	var bar := beat * 4.0
	var bars := 8
	var length := bar * bars
	var n := int(length * rate)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var chords := [
		[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
	var roots := [130.81, 110.0, 87.31, 98.0]
	# --- pad (crossfaded chords, periodic across the loop seam)
	var xf := 0.9
	for i in n:
		var t := float(i) / rate
		var bi := int(t / bar)
		var tb := t - bi * bar
		var cur: Array = chords[bi % 4]
		var prev: Array = chords[(bi + 3) % 4]
		var w := smoothstep(0.0, xf, tb)
		var trem := 0.85 + 0.15 * sin(TAU * 0.25 * t)
		var v := 0.0
		for k in 3:
			var fc: float = cur[k]
			var fp: float = prev[k]
			v += (sin(TAU * fc * t) + 0.25 * sin(TAU * fc * 2.0 * t)) * w
			v += (sin(TAU * fp * t) + 0.25 * sin(TAU * fp * 2.0 * t)) * (1.0 - w)
		buf[i] = v * 0.055 * trem
	# --- notes (bass + kalimba melody), wrapped around the loop end so it is seamless
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var scale := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5]
	var notes: Array = []   # [start_time, freq, amp, decay, kind]
	for b in bars:
		var root: float = roots[b % 4]
		notes.append([b * bar, root, 0.32, 1.6, 0])
		notes.append([b * bar + beat * 2.0, root * 1.5, 0.18, 1.8, 0])
		var last := rng.randi() % scale.size()
		for e in 8:
			var phrase_rest := (b % 2 == 1 and e >= 6)
			if phrase_rest or rng.randf() > 0.52:
				continue
			last = clampi(last + rng.randi_range(-2, 2), 0, scale.size() - 1)
			var chord: Array = chords[b % 4]
			var f: float = scale[last]
			# nudge toward chord tones on strong beats
			if e % 4 == 0:
				f = chord[rng.randi() % 3] * 2.0
			notes.append([b * bar + e * beat * 0.5, f, rng.randf_range(0.14, 0.22), 3.2, 1])
	for nt in notes:
		var start := int(nt[0] * rate)
		var f: float = nt[1]
		var amp: float = nt[2]
		var dec: float = nt[3]
		var dur := int(minf(2.6, 6.0 / dec) * rate)
		for j in dur:
			var tt := float(j) / rate
			var env := minf(1.0, tt / 0.004) * exp(-tt * dec)
			var s: float
			if nt[4] == 0:
				s = sin(TAU * f * tt) + 0.2 * sin(TAU * f * 2.0 * tt)
			else:
				s = sin(TAU * f * tt) + 0.35 * sin(TAU * f * 2.0 * tt) * exp(-tt * 6.0) + 0.12 * sin(TAU * f * 5.4 * tt) * exp(-tt * 12.0)
			var idx := (start + j) % n
			buf[idx] += s * env * amp
	return buf

static func _cricket_loop() -> PackedFloat32Array:
	var rate := Sfx.RATE
	var secs := 4.0
	var b := PackedFloat32Array()
	b.resize(int(secs * rate))
	var crickets := [[4300.0, 0.55, 0.0], [4720.0, 0.8, 0.27], [3950.0, 1.0, 0.6]]
	for i in b.size():
		var t := float(i) / rate
		var v := 0.0
		for c in crickets:
			var period: float = c[1]
			var ph := fmod(t + c[2], period)
			if ph < 0.16:   # one chirp = 4 quick pulses
				var pulse := 0.5 - 0.5 * cos(TAU * ph / 0.04)
				v += sin(TAU * c[0] * t) * pulse * 0.3
		b[i] = v
	return b

static func _bird_phrase(variant: int) -> PackedFloat32Array:
	var rate := Sfx.RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + variant
	var notes := rng.randi_range(3, 6)
	var secs := notes * 0.13 + 0.3
	var b := PackedFloat32Array()
	b.resize(int(secs * rate))
	var ph := 0.0
	for k in notes:
		var start := int(k * 0.13 * rate)
		var dur := int(rng.randf_range(0.06, 0.11) * rate)
		var f0 := rng.randf_range(2400.0, 3600.0)
		var f1 := f0 + rng.randf_range(-900.0, 1200.0)
		for j in dur:
			var t := float(j) / dur
			ph += TAU * lerpf(f0, f1, t) / rate
			var idx := start + j
			if idx < b.size():
				b[idx] += sin(ph) * sin(PI * t) * 0.6
	return b
