#!/bin/bash
# Hearthvale engine queue - installed as /home/claude/tools/godot.bin (the real engine is godot.real).
# EVERY engine start on this box goes through here, including private copies in /tmp.
#  - Max $HV_SLOTS engines at once (default 2). Others wait in a FIFO-ish queue (gate lock).
#  - Each job is registered in /tmp/hv_jobs/<pid> so tools/q.sh can show it.
#  - Main-repo runs that did not come via tools/godot.sh are re-routed through it (cache lock).
#  - A private-copy --import first seeds the copy's .godot cache from main (no 1 GB re-import).
#  - HV_TIMEOUT (seconds) is a run timeout that starts AFTER the slot is taken (queue time is free).
REAL=/home/claude/tools/godot.real
MAIN=/home/claude/hearthvale
SLOTS=${HV_SLOTS:-2}
JOBS=/tmp/hv_jobs
GATE=/tmp/hearthvale_queue_gate.lock
CACHE_LOCK=/tmp/hearthvale_godot.lock

for a in "$@"; do case "$a" in --version|--help|-h) exec $REAL "$@";; esac; done
# Already inside a slot (e.g. engine child process): run directly.
[ -n "$HV_SLOT_HELD" ] && [ -e /proc/$$/fd/9 ] && exec $REAL "$@"

# Which project?
PROJ=""; prev=""
for a in "$@"; do
  [ "$prev" = "--path" ] && PROJ="$a"
  case "$a" in --path=*) PROJ="${a#--path=}";; esac
  prev="$a"
done
[ -z "$PROJ" ] && PROJ="$PWD"
PROJ=$(realpath -m "$PROJ" 2>/dev/null || echo "$PROJ")
IS_IMPORT=0; for a in "$@"; do [ "$a" = "--import" ] && IS_IMPORT=1; done

# Main repo without the cache lock -> go through godot.sh (it calls us back with HV_VIA_SH=1).
if [ "$PROJ" = "$MAIN" ] && [ -z "$HV_VIA_SH" ]; then
  echo "[godot.bin] main repo run re-routed through tools/godot.sh" >&2
  ARGS=(); skip=0
  for a in "$@"; do
    if [ $skip = 1 ]; then skip=0; continue; fi
    case "$a" in --path) skip=1; continue;; --path=*) continue;; esac
    ARGS+=("$a")
  done
  exec $MAIN/tools/godot.sh "${ARGS[@]}"
fi

# Private copy import: seed .godot from main so only changed assets re-import.
if [ "$PROJ" != "$MAIN" ] && [ $IS_IMPORT = 1 ] && [ -d "$PROJ" ] && [ -z "$HV_NO_SEED" ]; then
  if [ ! -f "$PROJ/.godot/.hv_seeded" ]; then
    echo "[godot.bin] seeding $PROJ/.godot from main cache" >&2
    mkdir -p "$PROJ/.godot"
    # shared cache lock so we never copy a half-written main import; taken BEFORE a slot (lock order).
    flock -s -w 3600 $CACHE_LOCK cp -a -u $MAIN/.godot/imported $MAIN/.godot/uid_cache.bin $MAIN/.godot/global_script_class_cache.cfg "$PROJ/.godot/" 2>/dev/null
    touch "$PROJ/.godot/.hv_seeded"
  fi
fi

mkdir -p $JOBS
OWNER=${HV_OWNER:-$(basename "$PROJ")}
DESC="$*"; DESC=${DESC:0:200}
reg() { printf 'state=%s\nowner=%s\nproj=%s\nqueued=%s\nstarted=%s\nargs=%s\n' "$1" "$OWNER" "$PROJ" "$Q" "$2" "$DESC" > $JOBS/$$; }
Q=$(date +%s); reg queued ""

# Take the gate (one waiter at a time hunts for a slot -> roughly first come first served).
exec 8>$GATE
flock 8
while true; do
  for i in $(seq 1 $SLOTS); do
    exec 9>/tmp/hearthvale_slot$i
    if flock -n 9; then
      exec 8>&-                 # release gate for the next waiter
      export HV_SLOT_HELD=$i
      reg "running(slot$i)" "$(date +%s)"
      if [ -n "$HV_TIMEOUT" ]; then exec timeout -k 15 "$HV_TIMEOUT" $REAL "$@"; fi
      exec $REAL "$@"
    fi
    exec 9>&-
  done
  sleep 2
done
