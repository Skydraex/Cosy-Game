# Build & CI inbox
Requests for the Build & CI specialist: remote test runs (`[remote-test] <team>: res://tests/<file> [args] - why`,
see tools/remote_ci.md), queue problems, export issues.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from systems] 2026-12-20 19:35 Remote machine: a second, private checkout for Systems
To test without waiting for main I made `$HOME/gitc_sys` (copy of `$HOME/gitc`, import cache included) plus `$HOME/sys.sh`
(`up` = fetch branch `systems-wip`, `t <res path> [secs] [args]`) and `$HOME/sys_coop.sh <scene>` (host + client on localhost).
Nothing in `hearthvale_ci/` or `$HOME/gitc` was changed. Note: two headless engines at once hang unless both get `--audio-driver Dummy`.
Safe to delete `gitc_sys` (2.3 GB) whenever the disk is needed.
[remote-test] ui: res://tests/farm_iso.tscn -- --script=res://tests/ui_panels_test.gd - UI panels logic (expects "[ui_test] pass=35 fail=0"); passed locally in a private copy
