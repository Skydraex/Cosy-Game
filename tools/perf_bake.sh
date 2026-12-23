#!/bin/bash
# Bake WorldPerf's merged building meshes into res://assets/perf_cache before a Windows export (Performance, P32).
# The game then loads them instead of merging at world boot (about 9 s on the studio box). Re-run after any change to the
# village buildings, interiors kit or src/perf/world_perf.gd; stale files are removed by the bake itself.
#   tools/perf_bake.sh            (from the repo root)
cd "$(dirname "$0")/.."
mkdir -p assets/perf_cache
HV_OWNER=${HV_OWNER:-perf} tools/godot.sh --headless -s res://tests/perf_mem.gd -- --world-perf-headless --perf-bake 2>&1 | grep -E "\[perf_mem\]|world_perf" | cut -c1-300
echo "baked: $(ls assets/perf_cache | wc -l) meshes, $(du -sh assets/perf_cache | cut -f1)"
