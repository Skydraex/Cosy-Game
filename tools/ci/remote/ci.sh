#!/bin/bash
# Hearthvale remote CI runner (Linux VM). Each call must finish in < 3 min, so every step is time-boxed.
#   ci.sh setup            first time / after the VM was reset: blobless clone + sparse fetch (re-run until READY)
#   ci.sh update           pull latest main from GitHub (+ import changed assets, time-boxed; re-run if it says so)
#   ci.sh test <res://scene.tscn | res://script.gd> [secs] [extra args...]   run one headless test, log in logs/
# Work tree lives on the VM's own disk ($HOME/gitc) for speed; binary, scripts and logs live here (hearthvale_ci).
CI="$(cd "$(dirname "$0")" && pwd)"; G=$HOME/gitc; GODOT=$HOME/godot
[ -x $GODOT ] || cp "$CI/bin/Godot_v4.5.1-stable_linux.x86_64" $GODOT
imp() { local S=$(date +%s); timeout ${1:-150} $GODOT --headless --path $G --import > "$CI/logs/import.log" 2>&1; local rc=$?
        echo "import rc=$rc ($(( $(date +%s)-S ))s)"; [ $rc = 124 ] && echo "IMPORT NOT FINISHED - run 'ci.sh update' again"; }
case "$1" in
  setup)
    if [ ! -d $G/.git ]; then timeout 120 git clone -q --filter=blob:none --depth 1 --no-checkout https://github.com/Skydraex/Cosy-Game $G || exit 1
      cd $G && git sparse-checkout init --no-cone && printf '/*\n!/assets/\n' > .git/info/sparse-checkout && git checkout -q main; fi
    "$CI/fetch_step.sh" | tail -1 | grep -q 'ALL DONE' && { printf '/*\n' > $G/.git/info/sparse-checkout; echo READY - now run: ci.sh update; } || echo "fetching - run setup again";;
  update)
    cd $G && timeout 90 git fetch -q --depth 1 origin main && git reset -q --hard FETCH_HEAD && git log --oneline -1 && imp 120;;
  test)
    T=$2; SECS=${3:-150}; shift 3 2>/dev/null || shift $#
    NAME=$(basename "$T" | sed 's/\.[a-z]*$//'); LOG="$CI/logs/$NAME.log"
    case "$T" in *.gd) A=(-s "$T");; *) A=("$T");; esac
    cd $G; S=$(date +%s.%N)
    timeout $SECS $GODOT --headless --path $G "${A[@]}" "$@" > "$LOG" 2>&1; RC=$?
    echo "== $NAME rc=$RC time=$(python3 -c "import time;print(round(time.time()-$S,1))")s commit=$(git log --oneline -1 | cut -c1-60)" | tee -a "$LOG"
    grep -E 'RESULT|FAIL|SCRIPT ERROR|Parse Error' "$LOG" | head -20;;
  *) sed -n 2,6p "$0";;
esac
