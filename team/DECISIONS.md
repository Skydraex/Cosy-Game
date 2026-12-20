# Decisions log (producer)
- 2026-12-20 Engine Godot 4.5.1; co-op host/join ENet (Steam later via GodotSteam); KayKit CC0 + custom Blender art.
- 2026-12-20 Design v2: 5 tool tiers, soil patches, blueprint housing, Palia x Dreamlight art direction.
- 2026-12-20 Design v3: villagers with schedules + stories, main quest, random events, weather, wildlife, rare fishing pools + bait.
  Map scope for now: plots area + village hub + waters fully finished; forest/quarry/meadow playable but can be lighter.
- Time scale: 1 in-game day = 24 real minutes (1 real second = 1 game minute). Schedules use game hours 0-24.
- 2026-12-20 Design v4: textured & polished, never chibi/clay. Art Director + Materials hired. Characters rebuilt Dreamlight-style on new humanoid rig.
## Producer follow-ups (check every check-in)
- [ ] When Character art posts the new humanoid rig GLB (team/inbox/animation.md), resume the Animation agent to re-bake hv clips:
      HV_RIG=humanoid HV_RIG_GLB=<path> python tools/anim/build.py ; make_library.gd --src=res://tools/anim/baked_humanoid/ --out=res://assets/custom/animations/hv_anims.res
- [ ] Owner to allow acg-download.struffelproductions.com, api.polyhaven.com, dl.polyhaven.org for CC0 texture downloads.
- [ ] Show owner: charart lineup v2 + AD-approved hero pieces (bakery, cottage_rose, oak, lake shore, player, villager).
