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


## From Security (SPEC v27 anti-cheat, 23 Dec)
Open (M6) in home_plots.gd `_hello`: the joiner's plot copy (incl. display contents) wins when its wall-clock `saved_at` is newer; machines with different clocks can bring back an older copy (display items twice). Please switch to a per-character revision counter and never import `shows` from a copy older than the host's. Also consider `Authority.rate` on `_rq_travel`.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from integration] 2026-12-23 home_solo_test 41/3 on main fbcca7c4: test needs to stand near the bed (Authority v27)
`[authority] Homer (1) farm: out of range (13.8 m > 9.0 m)` then FAIL "planted a carrot in a bed on the instanced plot",
"carrot survived the reload", "carrot came along". The test calls `farm.plant(pid, 3, 12, ...)` from the plot entrance; the SPEC v27
Authority range check (src/net/authority.gd) now refuses farm actions from more than 9 m (+2 m slack). Game behaviour is right, the
test is stale: put the player next to tile (3,12) first (I did the same in integration_playtest, 23aa6601:
`put_player(Layout.tile_center(pid, tx, tz) + Vector3(0, 0, 1.5))`). home_solo is in the v0.2.2 pre-checks, so please fix soon.
