#!/bin/bash
# Make (or refresh) a private copy of the repo WITH the main import cache, so it does not re-import ~1 GB.
#   tools/copy_repo.sh /tmp/mycopy     then edit there and run:
#   HV_OWNER=myteam /home/claude/tools/godot.bin --headless --path /tmp/mycopy -s res://tests/x.gd
# Only run --import in the copy if you added/changed assets there (it will only redo those).
set -e
DEST=${1:?usage: tools/copy_repo.sh DEST}
MAIN=/home/claude/hearthvale
mkdir -p "$DEST"
# source (no .git, no .godot) - update in place
# team/ (review images, ~0.8 GB) and Blender backup files (*.blend1) are not needed to run or test the game.
# Set HV_COPY_TEAM=1 if you really need team/ in your copy.
EXTRA="--exclude=./team"; [ "${HV_COPY_TEAM:-0}" = 1 ] && EXTRA=""
tar -C $MAIN --exclude=./.git --exclude=./.godot $EXTRA --exclude='*.blend1' -cf - . | tar -C "$DEST" -xf -
# import cache under the shared cache lock (never copies a half-finished main import)
mkdir -p "$DEST/.godot"
flock -s -w 3600 /tmp/hearthvale_godot.lock cp -a -u $MAIN/.godot/imported $MAIN/.godot/uid_cache.bin $MAIN/.godot/global_script_class_cache.cfg "$DEST/.godot/"
touch "$DEST/.godot/.hv_seeded"
echo "copy ready: $DEST (cache seeded from main)"
