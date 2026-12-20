#!/bin/bash
# Build sets one process at a time (keeps peak memory low on a shared box), retrying if the OOM killer strikes.
#   tools/materials/build_each.sh name1 name2 ...      (no args = every set in the registry)
cd "$(dirname "$0")/../.."
names="$@"
[ -z "$names" ] && names=$(python3 -c "import sys; sys.path.insert(0,'tools/materials'); from registry import REGISTRY; print(' '.join(REGISTRY))")
for s in $names; do
  for try in 1 2 3; do
    if python3 tools/materials/build.py --only "$s" 2>&1 | grep -E "^$s:"; then break; fi
    echo "$s: failed (try $try), retrying" ; sleep 20
  done
done
python3 tools/materials/readme.py
