#!/bin/bash
# UI team: menu screenshots. Usage: tests/ui_menu_shot.sh [/tmp/prefix]
# Runs through tools/godot.sh (shared lock + run slots) inside a virtual display.
cd "$(dirname "$0")/.."
OUT=${1:-/tmp/ui_menu}
exec xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --audio-driver Dummy --rendering-driver opengl3 \
  --rendering-method gl_compatibility --resolution 1600x900 res://tests/ui_menu_shot.tscn -- --out="$OUT"
