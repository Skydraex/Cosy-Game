#!/bin/bash
# Serialised Godot launcher: several agents share one project, and concurrent imports corrupt
# the .godot cache. Always run Godot through this script.
#   tools/godot.sh --headless --import            (re-import assets)
#   tools/godot.sh --headless -s res://tests/x.gd (run a script test)
#   tools/godot.sh --shot out.png [seconds]       (boot the smoke test with a display, save a screenshot)
cd "$(dirname "$0")/.."
GODOT=/home/claude/tools/godot
if [ "$1" == "--shot" ]; then
  OUT=${2:-/tmp/shot.png}; SECS=${3:-6}
  exec flock -s /tmp/hearthvale_godot.lock timeout 400 xvfb-run -a -s "-screen 0 1600x900x24" \
    $GODOT --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
    res://tests/smoke_test.tscn -- --autostart --shot="$OUT" --secs="$SECS" "${@:4}"
fi
# Imports/editor runs rewrite the .godot cache -> exclusive lock. Plain runs only read it -> shared lock (parallel).
MODE=-s
for a in "$@"; do case "$a" in --import|-e|--editor|--export-release|--export-debug|--export-pack) MODE=-x;; esac; done
exec flock $MODE /tmp/hearthvale_godot.lock timeout 900 $GODOT --path . "$@"
