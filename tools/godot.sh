#!/bin/bash
# Shared Godot launcher for all teams. Always run Godot through this script.
#   tools/godot.sh --headless --import            (re-import assets; exclusive)
#   tools/godot.sh --headless -s res://tests/x.gd (run a script test)
#   tools/godot.sh --shot out.png [seconds] [--script=res://tests/steps.gd ...]  (boot solo world + screenshot)
# Locking: imports/exports take the cache EXCLUSIVELY and get priority (a turnstile stops new runs from
# starving them). Plain runs share the cache but at most 3 run at once (2 CPUs).
cd "$(dirname "$0")/.."
GODOT=/home/claude/tools/godot
LOCK=/tmp/hearthvale_godot.lock
TURN=/tmp/hearthvale_turnstile.lock
EXCL=0
for a in "$@"; do case "$a" in --import|-e|--editor|--export-release|--export-debug|--export-pack) EXCL=1;; esac; done

if [ $EXCL = 1 ]; then
  # Hold the turnstile while waiting for + doing the import so no new runs sneak in.
  exec flock -x $TURN flock -x $LOCK timeout 1200 $GODOT --path . "$@"
fi

# Readers: pass through the turnstile (blocks while an import is waiting), take a run slot, then a shared lock.
flock -x $TURN true
SLOTS="1 2 3"; [ "$1" == "--shot" ] && SLOTS="1 2"   # world screenshot runs use ~1.3 GB each; keep them to 2
while true; do
  for i in $SLOTS; do
    exec 9>/tmp/hearthvale_slot$i
    if flock -n 9; then SLOT=$i; break 2; fi
    exec 9>&-
  done
  sleep 3
done
if [ "$1" == "--shot" ]; then
  OUT=${2:-/tmp/shot.png}; SECS=${3:-6}
  flock -s $LOCK timeout 900 xvfb-run -a -s "-screen 0 1600x900x24" \
    $GODOT --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
    res://tests/smoke_test.tscn -- --autostart --shot="$OUT" --secs="$SECS" "${@:4}"
  exit $?
fi
flock -s $LOCK timeout 900 $GODOT --path . "$@"
