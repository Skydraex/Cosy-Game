#!/bin/bash
# Co-op test on localhost (Integration). Usage:
#   tests/coop_test.sh [seconds]          3 headless peers: host, client (joins ~6 s later), late joiner (joins later)
#   tests/coop_test.sh --legacy [secs]    the old 2-peer walk-around (tests/coop_peer.tscn)
# Uses tools/godot.sh run slots (max 3 engines). Logs: /tmp/coop_{host,client,late}.log. Exit 0 = all PASS.
cd "$(dirname "$0")/.."
if [ "$1" == "--legacy" ]; then
  SECS=${2:-25}
  timeout $((SECS+200)) tools/godot.sh --headless --audio-driver Dummy res://tests/coop_peer.tscn -- --role=host --name=HostPlayer --secs=$SECS > /tmp/coop_host.log 2>&1 &
  sleep 6
  timeout $((SECS+200)) tools/godot.sh --headless --audio-driver Dummy res://tests/coop_peer.tscn -- --role=client --name=ClientPlayer --secs=$((SECS-6)) > /tmp/coop_client.log 2>&1 &
  wait
  grep -E "\[coop\]|SCRIPT ERROR|ERROR" /tmp/coop_host.log /tmp/coop_client.log | head -80
  exit 0
fi
SECS=${1:-200}
rm -f /tmp/coop_host.log /tmp/coop_client.log /tmp/coop_late.log
S="res://tests/integration_coop.tscn"
timeout $((SECS+300)) tools/godot.sh --headless --audio-driver Dummy $S -- --role=host --name=Hosty --secs=$SECS --linger=90 > /tmp/coop_host.log 2>&1 &
H=$!
# wait until the host is listening
for i in $(seq 1 200); do grep -q "PASS claimed plot 0" /tmp/coop_host.log 2>/dev/null && break; sleep 2; done
timeout $((SECS+250)) tools/godot.sh --headless --audio-driver Dummy $S -- --role=client --name=Visitor --secs=$((SECS/2)) --linger=$SECS > /tmp/coop_client.log 2>&1 &
C=$!
for i in $(seq 1 200); do grep -q "client PASS saw the host fell\|client FAIL saw the host fell" /tmp/coop_client.log 2>/dev/null && break; sleep 2; done
sleep 4
timeout $((SECS+200)) tools/godot.sh --headless --audio-driver Dummy $S -- --role=late --name=Latecomer --linger=5 > /tmp/coop_late.log 2>&1 &
L=$!
wait $H $C $L
RC=0
for r in host client late; do
  echo "== $r"
  grep -E "\[coop\]" /tmp/coop_$r.log
  grep -E "SCRIPT ERROR|^ERROR|Parse Error" /tmp/coop_$r.log | sort | uniq -c | sort -rn | head -8
  grep -q "RESULT fails=0" /tmp/coop_$r.log || RC=1
done
exit $RC
