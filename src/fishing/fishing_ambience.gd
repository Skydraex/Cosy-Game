class_name FishingAmbience
extends Node3D
## Ambient water life around the local player (cosmetic, per client):
##  - fish leap out of the water and splash back (more often near fish spots and at dawn/dusk),
##  - soft ripple rings over the fish spots so good water reads from the shore.

var manager: Node            # FishingManager
var spots: Array = []        # Vector3 fish spot points
var _jump_t := 2.0
var _ripple_t := 0.5
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func _process(delta: float) -> void:
	var me := Net.local_player()
	if me == null or manager == null: return
	var pos: Vector3 = me.global_position
	_ripple_t -= delta
	if _ripple_t <= 0.0:
		_ripple_t = _rng.randf_range(0.5, 1.1)
		for s in spots:
			if Vector2(s.x - pos.x, s.z - pos.z).length() < 45.0 and _rng.randf() < 0.5:
				var off := Vector3(_rng.randf_range(-1.0, 1.0), 0.04, _rng.randf_range(-1.0, 1.0))
				FishingFx.ripple(s + off, _rng.randf_range(0.8, 1.5), _rng.randf_range(1.4, 2.0), 0.35)
	_jump_t -= delta
	if _jump_t <= 0.0:
		var bucket := FishingSpecies.time_bucket(GameState.hour_float())
		var busy := 0.6 if bucket in ["dawn", "dusk"] else 1.0
		_jump_t = _rng.randf_range(3.0, 8.0) * busy
		var p = _pick_water(pos)
		if p != null:
			jump(p)

func _pick_water(near: Vector3):
	# Prefer a fish spot in view range, else any water within ~35 m.
	var close := spots.filter(func(s): return Vector2(s.x - near.x, s.z - near.z).length() < 40.0)
	if not close.is_empty() and _rng.randf() < 0.6:
		var s: Vector3 = close[_rng.randi() % close.size()]
		return s + Vector3(_rng.randf_range(-2.0, 2.0), 0, _rng.randf_range(-2.0, 2.0))
	for i in 12:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(6.0, 35.0)
		var p := near + Vector3(cos(a) * r, 0, sin(a) * r)
		if manager.is_deep_water(p.x, p.z, 0.6):
			return Vector3(p.x, Layout.WATER_Y, p.z)
	return null

## One fish leaping at water point p.
func jump(p: Vector3) -> void:
	var water: String = manager.water_kind_at(p.x, p.z)
	var bucket := FishingSpecies.time_bucket(GameState.hour_float())
	var cands := FishingSpecies.available(water, bucket, manager.current_weather())
	cands = cands.filter(func(f): return int(f.tier) <= 3 or _rng.randf() < 0.25)
	if cands.is_empty(): return
	var sp: Dictionary = cands[_rng.randi() % cands.size()]
	var length: float = lerpf(float(sp.size[0]), float(sp.size[1]), _rng.randf_range(0.2, 0.7)) / 100.0
	length = clampf(length * 1.3, 0.25, 1.1)
	var fish := FishingModels.fish(sp.id, length)
	add_child(fish)
	var dir := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	var dist := _rng.randf_range(0.9, 1.8) * (0.6 + length)
	var height := _rng.randf_range(0.5, 1.0) * (0.6 + length * 0.8)
	var start := p + Vector3(0, -0.25, 0)
	fish.global_position = start
	fish.look_at(start + dir, Vector3.UP)
	FishingFx.splash(p + Vector3(0, 0.12, 0), 7, 0.55)
	var tw := fish.create_tween()
	var secs := 0.75 + length * 0.35
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(fish): return
		fish.global_position = start + dir * dist * t + Vector3(0, 4.0 * height * t * (1.0 - t), 0)
		fish.rotation.x = lerpf(0.95, -0.95, t)
		fish.rotation.z = sin(t * 18.0) * 0.15, 0.0, 1.0, secs)
	tw.tween_callback(func() -> void:
		var q := fish.global_position
		FishingFx.splash(Vector3(q.x, Layout.WATER_Y + 0.1, q.z), 10, 0.7)
		FishingFx.ripple(Vector3(q.x, Layout.WATER_Y + 0.04, q.z), 1.3, 1.3, 0.55)
		var me := Net.local_player()
		if me and me.global_position.distance_to(q) < 30.0:
			FishingFx.sound("splash", q, -9.0, 1.1)
		fish.queue_free())
