extends RefCounted
## Per-system frame-time spans for PerfTelemetry (Performance, P33). A system wraps its per-frame work:
##     const PerfSpans = preload("res://src/debug/perf_spans.gd")
##     var t0 := Time.get_ticks_usec()
##     ... work ...
##     PerfSpans.add("npc", Time.get_ticks_usec() - t0)
## Telemetry takes the totals every sample and logs ms per frame per system. Costs two clock reads per call; no allocation
## once a system's key exists. Works without the autoload (tests, headless tools).

static var _us: Dictionary = {}

static func add(system: String, usec: int) -> void:
	_us[system] = int(_us.get(system, 0)) + usec

## Totals since the last take (microseconds per system), then reset.
static func take() -> Dictionary:
	var out := _us
	_us = {}
	return out
