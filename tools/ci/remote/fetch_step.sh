#!/bin/bash
# One time-boxed step of fetching the repo (each device call is limited to ~3 min). Re-run until it prints ALL DONE.
G=$HOME/gitc; cd $G || exit 1
LIST=$(echo assets/icons assets/textures assets/audio; git ls-tree --name-only HEAD assets/kaykit/ assets/custom/)
START=$(date +%s)
for p in $LIST; do
  grep -qxF "/$p" .git/info/sparse-checkout && continue
  [ $(( $(date +%s) - START )) -gt 100 ] && { echo "time budget used - run again"; exit 0; }
  echo "/$p" >> .git/info/sparse-checkout
  timeout $((165 - ($(date +%s) - START))) git read-tree -mu HEAD || { sed -i '$d' .git/info/sparse-checkout; echo "partial: $p"; exit 0; }
  echo "got $p"
done
echo ALL DONE
