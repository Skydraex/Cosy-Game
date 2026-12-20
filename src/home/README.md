# Home plots (`src/home/`) — DESIGN v12, plan in team/PLOTS_V12_PLAN.md
Entry: `home_plots.gd` (`HomePlots`) → node **`Home`** under `WorldRoot`, group `home_plots`, built before Farm and Housing.
There are no plots on the shared map. Every character has one instanced plot, created on the first trip through the Home Gate.

| file | what |
|---|---|
| `home_plots.gd` | who is in which instance (`where`), loading instances, travel + fade, first-visit plot creation, visiting rule, friends mirror, per-character plot copy, old-save migration; it is Farm's `plot_provider` |
| `home_plot.gd` | `HomePlot`: one instance (grass clearing, ring of wooded hills, edge wall, path, return gate, Visiting Board) at `Layout.plot_center(pid)` |
| `home_gate.gd` | `HomeGate`: walk-through trigger + [E] prompt. kind `home` (valley gate at World marker `home_gate`) or `valley` (return gate) |
| `home_board.gd` | `HomeBoard`: the Visiting Board prop, opens UI panel `visiting_board` |

## How it works
- Plot record: `GameState.world.plots[str(pid)]` (Farm + Housing format) plus `visit` (everyone/friends/nobody), `friends`, `saved_at`.
  `world.home_count` = number of plot ids (0..count-1). One plot per character name: `plot_of(name)`.
- Position: `Layout.plot_center(pid)` (x >= 3072, 256 m apart, y = 0). `World.height_at` is 0 there.
- The host keeps `where = {peer: pid}` (-1 = valley) and sends it to every ready peer. Host loads every occupied instance, a client
  only the one it stands in. Farm/Housing currently keep a view for every plot id on every peer (cheap for small co-op worlds).
- Players: `player_manager.gd` filters each player's synchronizer to the host + peers in the same instance; others are hidden and,
  on clients, parked at y = -500. Nothing is despawned.
- Travel: `_rq_travel` (client → host) → host validates, updates `where`, sends the traveller a fresh copy of the plot record and
  `_do_travel` → fade, teleport, `travel_finished(pid)`. Login always starts in the valley.
- Per character: `GameState.profile.home = {saved_at, plot}` with building x/z relative to the centre, refreshed every 3 s and on
  `GameState.character_saving`. On joining, the host takes it when it has no plot for that name or the copy is newer.
- Old saves: owned shared-map plots (ids 0–3) keep their id; building positions are shifted to the instance (`_migrate_world`).

## API
`go_home()`, `visit(name)`, `leave()`, `can_visit(name)`, `visit_block_reason(name, visitor := me)`, `current_pid()`,
`current_plot_owner()`, `pid_of_peer(peer)`, `same_instance(a, b)`, `peers_in(pid)`, `plot_of(name)`, `plot_owner(pid)`, `has_plot(pid)`,
`plot_ids()`, `plot_count()`, `plot_center(pid)`, `plot_at(pos)`, `is_loaded(pid)`, `loaded_pids()`, `visit_policy(pid)`,
`set_visit_policy(mode)`, `is_travelling()`, `arrival_point(dest, peer)`; host: `send_peer_to_valley(peer)`, `debug_make_plot(name)`,
`ensure_count(n)`. Signals: `plots_changed`, `instance_loaded(pid)`, `instance_unloaded(pid)`, `travel_finished(pid)`, `where_changed`.

## Tests
- `tests/home_solo_test.tscn` (44 checks): gate, first trip, farm + build, board, visiting rule, return gate trigger, save, reload,
  plot carried into another world, old-save migration.
- `tests/home_coop_test.tscn` (host 21, client 25 checks; two processes): see the header of the script. Two full worlds need about
  3 GB of RAM together; on the 4 GB remote machine nothing else may run at the same time.

## Known gaps
- Backdrop is a first version built from existing trees and decor; no dedicated gate / board models yet (World).
- Farm and Housing build views for every plot id on every peer and broadcast plot changes to all peers. Fine for 8 players;
  for big servers they should follow `instance_loaded` / `instance_unloaded` and send only to `peers_in(pid)`.
- Friends are one-sided names; "away" friends can be visited only if this world has a copy of their plot.
- Minimap shows the valley map while you are in a plot (UI asked for a "Home" card).
- The storage pool and returned-items boxes are still saved with the world, not with the character.
