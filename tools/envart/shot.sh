#!/bin/bash
# Re-import and render look-dev contact sheets: tools/envart/shot.sh trees,rocks  -> /tmp/env_<set>.png
cd "$(dirname "$0")/../.."
tools/godot.sh --headless --import > /tmp/envart_import.log 2>&1
ENVART_SET="${1:-trees}" tools/godot.sh --shot /tmp/env_last.png 2 --script=res://tests/envart_steps.gd > /tmp/envart_shot.log 2>&1
grep -E "SCRIPT ERROR|Parse Error|lookdev|envart|shader" /tmp/envart_shot.log /tmp/envart_import.log | grep -v "Jolt" | head -30
