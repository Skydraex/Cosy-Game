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
## Darting behaviour by species (DESIGN v14). "plain" = the original behaviour (balance tests use it).
## The rules of the minigame are the same for every pattern; only how the fish moves differs.
const PATTERNS := {
	"minnow": "jitter",    # tiny quick hops
	"perch": "plain",
	"carp": "lazy",        # long slow pulls
	"trout": "zigzag",     # left, right, left
	"bass": "lunge",       # calm, calm, big dart
	"salmon": "zigzag",
	"catfish": "lunge",
	"koi": "sweep",        # smooth wide sweeps, no darts
	"sturgeon": "lazy",
	"moonfish": "feint",   # starts one way, goes the other
	"sunscale": "feint",
}
var pattern := "plain"
## SPEC v23 pool fight flavour (FishingPoolTypes.fight): >1 = the fish changes direction / darts more often. 1 = unchanged.
var turn_mult := 1.0
var dart_mult := 1.0
var _beat := 0
var _dir := 1.0
var _feint_t := 0.0
var _feint_target := 0.5

static func pattern_for(fish_id: String) -> String:
	return String(PATTERNS.get(fish_id, "plain"))

## 0..1 strain on the line: low while the fish sits in the catch zone, high when it is outside or darting.
## Drives the rod bend, the line and the fish's wake in the world so they agree with the meter.
func tension() -> float:
	var fx := fish_pos()
	var centre := zone_x + zone_w * 0.5
	var off := absf(fx - centre) / maxf(0.01, zone_w * 0.5)
	var t := 0.3 + 0.25 * clampf(off, 0.0, 1.0)
	if not overlap:
		t = clampf(0.68 + (off - 1.0) * 0.22, 0.68, 1.0)
	if darting:
		t += 0.15
	return clampf(t, 0.0, 1.0)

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
		var move := rng.randf_range(-span, span)
		var gap := lerpf(1.8, 0.5, difficulty) * rng.randf_range(0.6, 1.4)
		var dart_p := difficulty * 0.45
		fish_speed = lerpf(1.1, 4.4, difficulty)
		_beat += 1
		var force_dart := false
		match pattern:
			"jitter":
				move *= 0.55
				gap *= 0.55
				fish_speed *= 1.25
			"lazy":
				move *= 1.15
				gap *= 1.5
				fish_speed *= 0.7
				dart_p *= 0.5
			"zigzag":
				_dir = -_dir
				move = _dir * (0.25 + 0.40 * absf(move) / span) * span
				gap *= 1.0
			"lunge":
				if _beat % 3 == 0:
					move = signf(move if move != 0.0 else 1.0) * span * 1.2
					force_dart = true
					gap *= 0.9
				else:
					move *= 0.4
					gap *= 1.25
					dart_p = 0.0
			"sweep":
				_dir = -_dir
				move = _dir * span * 0.6
				gap *= 1.45
				fish_speed *= 0.5
				dart_p = 0.0
		fish_target = clampf(fish_x + move, 0.04, 0.96)
		_retarget = gap / maxf(0.2, turn_mult)
		darting = rng.randf() < clampf(dart_p * dart_mult, 0.0, 0.9) or force_dart
		if darting: fish_speed *= 2.2
		if pattern == "feint" and absf(move) > span * 0.3 and _beat % 3 == 0:
			_feint_target = fish_target
			_feint_t = 0.12
			fish_target = clampf(fish_x - move * 0.12, 0.04, 0.96)     # a twitch the wrong way, then the real run
	if _feint_t > 0.0:
		_feint_t -= dt
		if _feint_t <= 0.0:
			fish_target = _feint_target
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
static func bot_success_rate(diff: float, rod_t: int, trials := 200, level := 1, fish_pattern := "plain") -> float:
	var wins := 0
	var dt := 1.0 / 30.0
	for i in trials:
		var s := FishingReelSim.new()
		s.setup(diff, rod_t, level, false, 1000 + i)
		s.pattern = fish_pattern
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
