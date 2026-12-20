#!/bin/bash
# Water review shots from a private copy (lean World-only scene). Usage: tools/water/shot.sh <copy> <fp|gl> <prefix> [views] [extra args]
#   fp = Forward+ on the software Vulkan driver (the Windows build's renderer), gl = gl_compatibility.
COPY=${1:?copy}; MODE=${2:-fp}; PREFIX=${3:-}; VIEWS=${4:-}
if [ "$MODE" = fp ]; then
  export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json VK_DRIVER_FILES=/opt/lavapipe/lvp_icd.json
  R="--rendering-driver vulkan --rendering-method forward_plus"
else
  R="--rendering-driver opengl3 --rendering-method gl_compatibility"
fi
RES=${WATER_RES:-1280x720}
mkdir -p /tmp/water_out
HV_OWNER=water HV_TIMEOUT=${HV_TIMEOUT:-1800} exec xvfb-run -a -s "-screen 0 ${RES}x24" /home/claude/tools/godot.bin --audio-driver Dummy \
  --path "$COPY" $R --resolution $RES -s res://tests/water_shots.gd -- --wout=/tmp/water_out --wprefix=$PREFIX ${VIEWS:+--wviews=$VIEWS} "${@:5}"
