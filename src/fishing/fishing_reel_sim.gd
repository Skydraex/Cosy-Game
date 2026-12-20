class_name FishingReelSim
extends RefCounted
## Pure reel-minigame model (no nodes), so balance can be tested headless.
## Track 0..1. Hold = the catch zone accelerates right, release = it drifts back left.
## Keep the fish inside the zone to fill `progress`; it drains while the fish is outside.
## Harder fish (tier/difficulty) move faster, dart more and drain faster;
## better rods (tier) widen the zone, reel faster and damp the drain.

var difficulty := 0.2      # 0..1 from FishingSpecies.reel_difficulty
var rod_tier := 1
var zone_w := 0.24
var fill_rate := 0.30
var drain_rate := 0.16
var grace := 0.9           # seconds at the start where nothing drains

var zone_x := 0.3
var zone_v := 0.0
var fish_x := 0.5
var fish_target := 0.5
var fish_speed := 2.0
var progress := 0.3
var elapsed := 0.0
var overlap := false
var darting := false
var _retarget := 0.0
var rng := RandomNumberGenerator.new()

func setup(diff: float, rod_t: int, level: int = 1, well_fed := false, seed_value := -1) -> void:
	difficulty = clampf(diff, 0.0, 1.0)
	rod_tier = clampi(rod_t, 1, 5)
	if seed_value >= 0: rng.seed = seed_value
	else: rng.randomize()
	zone_w = clampf(0.20 + (rod_tier - 1) * 0.03 + (level - 1) * 0.002 - difficulty * 0.05, 0.13, 0.42)
	fill_rate = 0.28 * (1.0 + (rod_tier - 1) * 0.10) * (1.12 if well_fed else 1.0)
	drain_rate = (0.11 + difficulty * 0.22) * (1.0 - (rod_tier - 1) * 0.06)
	fish_x = rng.randf_range(0.3, 0.7)
	fish_target = fish_x
	zone_x = clampf(fish_x - zone_w / 2.0, 0.0, 1.0 - zone_w)
	progress = 0.3

func fish_pos() -> float:
	var wobble := sin(elapsed * (3.0 + difficulty * 6.0)) * 0.006 * (1.0 + difficulty * 2.0)
	return clampf(fish_x + wobble, 0.02, 0.98)

## Advance by dt. Returns 1 = caught, -1 = escaped, 0 = still fighting.
func step(dt: float, holding: bool) -> int:
	elapsed += dt
	var accel := 2.6
	zone_v += (accel if holding else -accel) * dt
	zone_v = clampf(zone_v, -1.3, 1.3)
	zone_x += zone_v * dt
	if zone_x < 0.0:
		zone_x = 0.0
		zone_v = absf(zone_v) * 0.25
	elif zone_x > 1.0 - zone_w:
		zone_x = 1.0 - zone_w
		zone_v = -absf(zone_v) * 0.25
	_retarget -= dt
	if _retarget <= 0.0:
		var span := lerpf(0.22, 0.8, difficulty)
		fish_target = clampf(fish_x + rng.randf_range(-span, span), 0.04, 0.96)
		_retarget = lerpf(1.8, 0.5, difficulty) * rng.randf_range(0.6, 1.4)
		fish_speed = lerpf(1.1, 4.4, difficulty)
		darting = rng.randf() < difficulty * 0.45
		if darting: fish_speed *= 2.2
	fish_x = lerpf(fish_x, fish_target, 1.0 - exp(-fish_speed * dt))
	var fx := fish_pos()
	overlap = fx >= zone_x and fx <= zone_x + zone_w
	if overlap:
		progress += fill_rate * dt
	elif elapsed > grace:
		progress -= drain_rate * dt
	progress = clampf(progress, 0.0, 1.0)
	if progress >= 1.0: return 1
	if progress <= 0.0: return -1
	return 0

## A "decent human" policy for balance tests: sees the fish ~0.22 s late, re-decides ~8x a second,
## holds when the (late) fish is right of the zone centre.
static func bot_success_rate(diff: float, rod_t: int, trials := 200, level := 1) -> float:
	var wins := 0
	var dt := 1.0 / 30.0
	for i in trials:
		var s := FishingReelSim.new()
		s.setup(diff, rod_t, level, false, 1000 + i)
		var seen: Array = []
		var hold := false
		var decide := 0.0
		var res := 0
		var t := 0.0
		while res == 0 and t < 90.0:
			seen.append(s.fish_pos())
			if seen.size() > 7: seen.pop_front()
			decide -= dt
			if decide <= 0.0:
				decide = 0.12
				hold = seen[0] > s.zone_x + s.zone_w * 0.5 + s.zone_v * 0.15
			res = s.step(dt, hold)
			t += dt
		if res == 1: wins += 1
	return float(wins) / trials
