class_name GameplayBuffs
extends RefCounted
## Local-player buffs. Hearthvale has no energy bar; food grants "Well-Fed" instead:
## +25% gathering speed (damage per swing) and slightly easier fishing for a few minutes.

const WELL_FED_MULT := 1.25

static var well_fed_until_ms := 0

static func well_fed() -> bool:
	return Time.get_ticks_msec() < well_fed_until_ms

static func well_fed_seconds_left() -> int:
	return maxi(0, int((well_fed_until_ms - Time.get_ticks_msec()) / 1000))

static func gather_mult() -> float:
	return WELL_FED_MULT if well_fed() else 1.0

## Extends (stacks up to 20 minutes) the buff by `minutes` real minutes.
static func feed(minutes: float) -> void:
	var now := Time.get_ticks_msec()
	var base := maxi(now, well_fed_until_ms)
	well_fed_until_ms = mini(base + int(minutes * 60000.0), now + 20 * 60000)
