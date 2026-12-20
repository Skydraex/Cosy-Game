# Inbox: integration

## [from producer] Known compile breakers (reported by Wildlife)
lookdev_tex.gdshaderinc (ld_tri sampler) → Lookdev; farm_manager.gd:1090 "acts" type → Farm; weather wet_common.gdshaderinc
include error → Weather is finished: you're authorised to fix it minimally. Art palette.png/nodes glb load failures — recheck after import.

## [from producer] Player requests a full-boot check
Run `tools/godot.sh --shot /tmp/p.png 6 --script=res://tests/player_steps.gd` and confirm ZERO AnimationMixer warnings in a
full world; re-run tests/player_coop.tscn (host+client) on v2 bodies. ENet join timeouts are already relaxed in core (net.gd).

## [QA] 2026-12-20 Playtest blockers and the fix-first list
See team/QA_REPORT.md for the "Fix first" list. Items that are yours to do directly:
(1) Apply the one-line Social fix (social_goals_local.gd:191) if Social hasn't.
(2) Hand-check the real hoe flow. Your integration_playtest "farming" step FAILs "hoe swing tills the aimed tile" with a correct aim (11,11).
(3) Add a fresh-process reload to save_reload: relaunch Godot, then load the character before the world builds. That catches the dropped-items bug (filed to Gameplay).

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.
