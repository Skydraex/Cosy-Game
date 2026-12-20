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
