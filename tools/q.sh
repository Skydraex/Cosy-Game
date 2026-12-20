#!/bin/bash
# Show the Hearthvale engine queue: running + queued engine jobs, owner and age.
#   tools/q.sh        (one-shot)      watch -n5 tools/q.sh   (live)
JOBS=/tmp/hv_jobs; NOW=$(date +%s)
age() { local s=$1; printf '%dm%02ds' $((s/60)) $((s%60)); }
printf '%-7s %-16s %-14s %-9s %s\n' PID STATE OWNER AGE ARGS
for f in $JOBS/*; do
  [ -f "$f" ] || continue; pid=${f##*/}; case "$pid" in prio.*) continue;; esac
  if ! kill -0 $pid 2>/dev/null; then rm -f "$f"; continue; fi
  . <(sed 's/^\([a-z]*\)=\(.*\)$/J_\1='"'"'\2'"'"'/' "$f" 2>/dev/null)
  if [ -n "$J_started" ]; then a=$((NOW-J_started)); else a=$((NOW-J_queued)); fi
  printf '%-7s %-16s %-14s %-9s %s\n' $pid "$J_state" "${J_owner:0:14}" "$(age $a)" "${J_args:0:90}"
  J_started=""
done | sort -k2,2r
# godot.sh callers still waiting for the import turnstile / cache lock (not yet at the slot queue)
W=$(ps -C flock -o pid=,etimes=,args= | awk '$6=="true" && $5=="/tmp/hearthvale_turnstile.lock" {print $1":"$2}')
if [ -n "$W" ]; then
  echo "-- waiting behind an import (tools/godot.sh turnstile):"
  for w in $W; do p=${w%%:*}; e=${w##*:}; pp=$(ps -o ppid= -p $p | tr -d ' ')
    printf '   %-7s %-9s %s\n' $pp "$(age $e)" "$(ps -o args= -p $pp | cut -c1-110)"; done
fi
X=$(ps -C flock -o pid=,args= | awk '$3=="-x" && $4=="/tmp/hearthvale_turnstile.lock" && $5=="flock" {print $1}')
for p in $X; do
  c=$(pgrep -P $p | head -1); if [ -z "$c" ]; then st="waiting for turnstile"; elif [ -z "$(pgrep -P $c)" ]; then st="waiting for running tests to finish (cache lock)"; else st="has cache lock: queued for slot / importing"; fi
  echo "-- IMPORT pid $p age $(ps -o etimes= -p $p | tr -d ' ')s: $st"; done
echo "-- slots: ${HV_SLOTS:-2}   load: $(cut -d' ' -f1-3 /proc/loadavg)   free mem: $(awk '/MemAvailable/{printf "%.1f GB",$2/1048576}' /proc/meminfo)"
