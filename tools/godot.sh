#!/bin/bash
# Shared Godot launcher for all teams. Always run Godot through this script.
#   tools/godot.sh --headless --import            (re-import assets; exclusive, priority)
#   tools/godot.sh --headless -s res://tests/x.gd (run a script test)
#   tools/godot.sh --shot out.png [seconds] [--script=res://tests/steps.gd ...]  (boot solo world + screenshot)
#   HV_HEAVY=1 tools/godot.sh ...   exclusive run for Forward+/full-world renders: waits for an empty box, holds both slots
# Lock order (never change): turnstile pass -> cache lock (shared, or exclusive for imports) -> run slot (in tools/godot).
cd "$(dirname "$0")/.."
WRAP=/home/claude/tools/godot.bin      # queue wrapper: takes 1 of 2 run slots (see tools/BUILD.md)
BIN=/home/claude/tools/godot.bin
export HV_VIA_SH=1                     # tells the queue wrapper the cache lock is handled here
export HV_OWNER=${HV_OWNER:-main}
LOCK=/tmp/hearthvale_godot.lock
TURN=/tmp/hearthvale_turnstile.lock
EXCL=0
for a in "$@"; do case "$a" in --import|-e|--editor|--export-release|--export-debug|--export-pack) EXCL=1;; esac; done
if [ $EXCL = 1 ]; then
  # Coalesce: if a plain import STARTED (and succeeded) after we joined the queue, the cache is already fresh -> skip ours.
  IS_IMPORT=0; for a in "$@"; do [ "$a" == "--import" ] && IS_IMPORT=1; done
  QUEUED_AT=$(date +%s.%N)
  exec flock -x $TURN flock -x $LOCK bash -c '
    if [ "'$IS_IMPORT'" = "1" ] && [ -f /tmp/hearthvale_last_import ]; then
      LAST=$(cat /tmp/hearthvale_last_import)
      if awk -v l="$LAST" -v q="'$QUEUED_AT'" "BEGIN{exit !(l>q)}"; then echo "[godot.sh] import already done by another team after you queued - skipping"; exit 0; fi
    fi
    STARTED=$(date +%s.%N)
    HV_TIMEOUT=2400 '$BIN' --path . "$@"; RC=$?
    [ "'$IS_IMPORT'" = "1" ] && [ $RC = 0 ] && echo $STARTED > /tmp/hearthvale_last_import
    exit $RC' _ "$@"
fi
flock -x $TURN true   # wait here while an import is queued
if [ "$1" == "--shot" ]; then
  OUT=${2:-/tmp/shot.png}; SECS=${3:-6}
  HV_TIMEOUT=1500 exec flock -s $LOCK xvfb-run -a -s "-screen 0 1600x900x24" \
    $WRAP --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
    res://tests/smoke_test.tscn -- --autostart --shot="$OUT" --secs="$SECS" "${@:4}"
fi
HV_TIMEOUT=1200 exec flock -s $LOCK $WRAP --path . "$@"
