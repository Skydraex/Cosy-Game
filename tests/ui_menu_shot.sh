#!/bin/bash
# UI team: menu screenshots. Usage: tests/ui_menu_shot.sh [/tmp/prefix]
cd "$(dirname "$0")/.."
OUT=${1:-/tmp/ui_menu}
exec flock /tmp/hearthvale_godot.lock timeout 300 xvfb-run -a -s "-screen 0 1600x900x24" \
  /home/claude/tools/godot --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
  res://tests/ui_menu_shot.tscn -- --out="$OUT"
