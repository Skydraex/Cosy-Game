#!/bin/bash
# Regenerates every Art-team model (palette first). Run from anywhere.
set -e
cd "$(dirname "$0")/../.."
source /home/claude/tools/bpyenv/bin/activate
for g in gen_tools gen_crops gen_nodes gen_farm gen_fish gen_bugs gen_items gen_quest; do
  echo "== $g"; python tools/art/$g.py 2>&1 | grep -e exported -e Error -e Traceback | grep -v Draco || true
done
