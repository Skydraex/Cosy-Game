#!/bin/bash
# Hearthvale engine queue - installed as /home/claude/tools/godot.bin (the real engine is godot.real).
# EVERY engine start on this box goes through here, including private copies in /tmp.
#  - Max $HV_SLOTS engines at once (default 2). Others wait in a FIFO-ish queue (gate lock).
#  - Each job is registered in /tmp/hv_jobs/<pid> so tools/q.sh can show it.
#  - Main-repo runs that did not come via tools/godot.sh are re-routed through it (cache lock).
#  - A private-copy --import first seeds the copy's .godot cache from main (no 1 GB re-import).
#  - HV_HEAVY=1: exclusive job (waits for an empty box, holds every slot) for Forward+ full-world renders.
#  - HV_TIMEOUT (seconds, default 2400) is a run timeout that starts AFTER the slot is taken (queue time is free).
#  - If the caller dies (its own timeout fired, agent gave up), the engine is stopped: no orphans hold slots.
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
Q=$(date +%s); reg queued ""; CALLER0=$PPID

# Main-repo import/export = priority: skips the gate, and normal waiters hold back while it waits.
PRIO=0
if [ "$PROJ" = "$MAIN" ]; then for a in "$@"; do case "$a" in --import|--export-release|--export-debug|--export-pack) PRIO=1;; esac; done; fi
prio_waiting() { for f in $JOBS/prio.*; do [ -e "$f" ] || continue; kill -0 ${f##*.} 2>/dev/null && return 0; rm -f "$f"; done; return 1; }
caller_gone() { ! kill -0 $CALLER0 2>/dev/null || [ "$(ps -o ppid= -p $$ | tr -d ' ')" != "$CALLER0" ]; }

# Run the engine as a child and watch the caller: if whoever started us dies (e.g. their own `timeout`
# killed flock/godot.sh), stop the engine so orphans never hold a slot.
run_engine() {
  CALLER=$PPID
  timeout -k 15 "${HV_TIMEOUT:-2400}" $REAL "$@" &
  CHILD=$!
  trap 'kill -TERM $CHILD 2>/dev/null; wait $CHILD; exit 143' TERM INT HUP
  while kill -0 $CHILD 2>/dev/null; do
    if ! kill -0 $CALLER 2>/dev/null || [ "$(ps -o ppid= -p $$ | tr -d ' ')" != "$CALLER" ]; then
      echo "[godot.bin] caller $CALLER gone - stopping orphaned engine job" >&2
      kill -TERM $CHILD 2>/dev/null; sleep 5; kill -KILL $CHILD 2>/dev/null; rm -f $JOBS/$$; exit 143
    fi
    sleep 3 & wait $!
  done
  wait $CHILD; RC=$?; rm -f $JOBS/$$; exit $RC
}

if [ $PRIO = 1 ]; then touch $JOBS/prio.$$; else
  # Take the gate (one waiter at a time hunts for a slot -> roughly first come first served).
  exec 8>$GATE
  flock 8
fi
# HV_HEAVY=1 (Forward+ / lavapipe full-world renders, ~4-5 GB): exclusive. Waits until NO other engine job runs and holds
# every slot while it runs, so nothing else can push the box into the 6 GB memory limit. Normal waiters queue behind it.
if [ "${HV_HEAVY:-0}" = "1" ]; then
  if [ $PRIO = 1 ]; then rm -f $JOBS/prio.$$; exec 8>$GATE; flock 8; fi   # a heavy job always queues through the gate
  reg "queued(heavy)" ""
  while [ $PRIO = 0 ] && prio_waiting; do caller_gone && { rm -f $JOBS/$$; exit 143; }; sleep 2; done
  for i in $(seq 1 $SLOTS); do
    if [ $i = 1 ]; then exec 9>/tmp/hearthvale_slot1; fd=9; else exec {fd}>/tmp/hearthvale_slot$i; fi
    until flock -n $fd; do
      if caller_gone; then echo "[godot.bin] caller gone while queued (heavy) - leaving queue" >&2; rm -f $JOBS/$$; exit 143; fi
      sleep 2
    done
  done
  exec 8>&-
  export HV_SLOT_HELD=all
  reg "running(HEAVY: all slots)" "$(date +%s)"
  run_engine "$@"
fi
while true; do
  if [ $PRIO = 0 ] && prio_waiting; then sleep 2; continue; fi
  for i in $(seq 1 $SLOTS); do
    exec 9>/tmp/hearthvale_slot$i
    if flock -n 9; then
      exec 8>&-; rm -f $JOBS/prio.$$   # release gate / priority mark for the next waiter
      export HV_SLOT_HELD=$i
      reg "running(slot$i)" "$(date +%s)"
      # Run as a child and watch the caller: if whoever started us dies (e.g. their own `timeout`
      # killed flock/godot.sh), stop the engine so orphans never hold a slot.
      run_engine "$@"
    fi
    exec 9>&-
  done
  if caller_gone; then
    echo "[godot.bin] caller gone while queued - leaving queue" >&2; rm -f $JOBS/$$ $JOBS/prio.$$; exit 143; fi
  sleep 2
done
