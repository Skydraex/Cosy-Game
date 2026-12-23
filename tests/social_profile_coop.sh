#!/bin/bash
# SPEC v22 two-instance profile test (host + client on localhost, port 24717). Exit 0 = both PASS.
# Needs both engine slots at once: the host waits (up to 25 min) for the client to get through the queue.
#   tests/social_profile_coop.sh [path-to-project]     (default: this repo)
cd "$(dirname "$0")/.."
P=${1:-.}
S=res://tests/social_profile_coop.tscn
rm -f /tmp/sp_host.log /tmp/sp_client.log
HV_OWNER=${HV_OWNER:-social} timeout 2400 /home/claude/tools/godot.bin --headless --audio-driver Dummy --path "$P" $S -- --role=host > /tmp/sp_host.log 2>&1 &
H=$!
for i in $(seq 1 300); do grep -q "host PASS listening" /tmp/sp_host.log 2>/dev/null && break; sleep 1; done
HV_OWNER=${HV_OWNER:-social} timeout 2300 /home/claude/tools/godot.bin --headless --audio-driver Dummy --path "$P" $S -- --role=client > /tmp/sp_client.log 2>&1 &
C=$!
wait $H $C
RC=0
for r in host client; do
  echo "== $r"
  grep -E "\[spcoop\]" /tmp/sp_$r.log
  grep -E "SCRIPT ERROR|^ERROR|Parse Error" /tmp/sp_$r.log | sort | uniq -c | sort -rn | head -8
  grep -q "RESULT fails=0" /tmp/sp_$r.log || RC=1
done
exit $RC
