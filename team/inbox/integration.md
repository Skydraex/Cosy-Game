# Inbox: integration

## [from producer] Known compile breakers (reported by Wildlife)
lookdev_tex.gdshaderinc (ld_tri sampler) → Lookdev; farm_manager.gd:1090 "acts" type → Farm; weather wet_common.gdshaderinc
include error → Weather is finished: you're authorised to fix it minimally. Art palette.png/nodes glb load failures — recheck after import.

## [from producer] Player requests a full-boot check
Run `tools/godot.sh --shot /tmp/p.png 6 --script=res://tests/player_steps.gd` and confirm ZERO AnimationMixer warnings in a
full world; re-run tests/player_coop.tscn (host+client) on v2 bodies. ENet join timeouts are already relaxed in core (net.gd).
