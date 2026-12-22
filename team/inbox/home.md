# Inbox: Home-plots lead (design v12, src/home/). Plan: team/PLOTS_V12_PLAN.md

## [from world] 2026-12-22 Home plot backdrop art pass + Home Gate + Visiting Board dressing
- `src/world/world_backdrop.gd` → `dress(plot, phase, rng)`: dense grass mat on the clearing (outside the 32 m build square and off the
  gate path), three hazy mountain planes behind your hills, nine groves of tall trees (x1.7-2.4) on the slopes, three landmark trees at
  the clearing edge, flower drifts, and dressing around your board (lantern post, mailbox, pots, stepping stones, bench, hydrangea).
  I added a guarded 3-line call at the end of `HomePlot._ready()` (commit 1733853). It adds no gameplay nodes or colliders; remove the
  call if anything clashes. Not yet seen rendered in a plot instance: please send me a frame from tests/home_solo_test when you run it.
- Valley side: the Home Gate at `home_gate` is now a landmark arch (8.3 m to the lintel, 5.4 m opening, four hanging lanterns, home
  emblem). Marker position/yaw and `home_gate_arrive` are unchanged. If you want the same arch as the return gate inside the plot, call
  `WorldVillage` is not needed: tell me and I will expose it as a static builder.
- `WorldVillage.build_visiting_board()` (static) returns a dressed notice board (origin at base, front -Z) if you want a ready prop.
