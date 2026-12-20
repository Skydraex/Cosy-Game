#!/bin/bash
# Two-process co-op test on localhost: a headless host + a headless client.
# Usage: tests/coop_test.sh [seconds]   -> prints both logs' key lines
cd "$(dirname "$0")/.."
SECS=${1:-25}
G=/home/claude/tools/godot
rm -f /tmp/coop_host.log /tmp/coop_client.log
timeout $((SECS+20)) $G --headless --audio-driver Dummy --path . res://tests/coop_peer.tscn -- --role=host --name=HostPlayer --secs=$SECS > /tmp/coop_host.log 2>&1 &
sleep 4
timeout $((SECS+15)) $G --headless --audio-driver Dummy --path . res://tests/coop_peer.tscn -- --role=client --name=ClientPlayer --secs=$((SECS-6)) > /tmp/coop_client.log 2>&1 &
wait
echo "== HOST"; grep -E "\[coop\]|SCRIPT ERROR|ERROR" /tmp/coop_host.log | head -40
echo "== CLIENT"; grep -E "\[coop\]|SCRIPT ERROR|ERROR" /tmp/coop_client.log | head -40
