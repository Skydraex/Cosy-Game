#!/bin/bash
# Show the Hearthvale engine queue: running + queued engine jobs, owner and age.
#   tools/q.sh        (one-shot)      watch -n5 tools/q.sh   (live)
JOBS=/tmp/hv_jobs; NOW=$(date +%s)
age() { local s=$1; printf '%dm%02ds' $((s/60)) $((s%60)); }
printf '%-7s %-16s %-14s %-9s %s\n' PID STATE OWNER AGE ARGS
for f in $JOBS/*; do
  [ -f "$f" ] || continue; pid=${f##*/}
  if ! kill -0 $pid 2>/dev/null; then rm -f "$f"; continue; fi
  . <(sed 's/^\([a-z]*\)=\(.*\)$/J_\1='"'"'\2'"'"'/' "$f" 2>/dev/null)
  if [ -n "$J_started" ]; then a=$((NOW-J_started)); else a=$((NOW-J_queued)); fi
  printf '%-7s %-16s %-14s %-9s %s\n' $pid "$J_state" "${J_owner:0:14}" "$(age $a)" "${J_args:0:90}"
  J_started=""
done | sort -k2,2r
# godot.sh callers still waiting for the import turnstile / cache lock (not yet at the slot queue)
W=$(ps -eo pid,etimes,args | awk '/flock -x \/tmp\/hearthvale_turnstile.lock true/ && !/awk/ {print $1":"$2}')
if [ -n "$W" ]; then
  echo "-- waiting behind an import (tools/godot.sh turnstile):"
  for w in $W; do p=${w%%:*}; e=${w##*:}; pp=$(ps -o ppid= -p $p | tr -d ' ')
    printf '   %-7s %-9s %s\n' $pp "$(age $e)" "$(ps -o args= -p $pp | cut -c1-110)"; done
fi
X=$(ps -eo pid,args | awk '/flock -x \/tmp\/hearthvale_turnstile.lock flock -x/ && !/awk/ {print $1}')
for p in $X; do echo "   import queued/running: pid $p $(ps -o etimes= -p $p | tr -d ' ')s"; done
echo "-- slots: ${HV_SLOTS:-2}   load: $(cut -d' ' -f1-3 /proc/loadavg)   free mem: $(awk '/MemAvailable/{printf "%.1f GB",$2/1048576}' /proc/meminfo)"
