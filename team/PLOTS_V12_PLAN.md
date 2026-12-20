# Design v12 — instanced home plots: technical plan (Home-plots lead, 20 Dec 19:55)
Owner: no plots on the shared land. A **Home Gate** in the village takes you to your own plot. A **Visiting Board** in the plot
lets you visit other players (everyone on the server + friends). Rules of farming, housing, storage and permissions do not change.

## 1. Data model
- A plot record stays where it is: `GameState.world.plots[str(pid)]` = `{owner, tiles, buildings, perms, share, log, house}`
  plus new keys `visit` ("everyone" | "friends" | "nobody", default "everyone"), `friends` (the owner's friends list, mirrored for
  the host's check) and `saved_at` (unix seconds, stamped by the host).
- **One plot per character, keyed by owner name** (same key as perms, storage pool, returned box). `pid` is only a handle:
  the host gives the next free number (`world.home_seq`) the first time a character goes through the gate. Look up with
  `Home.plot_of(owner_name)`. Nobody claims anything.
- **Saved per character** (single-player first): the owner's client keeps a copy in `GameState.profile.home = {saved_at, plot}`
  with building positions stored relative to the plot centre. On joining any session the client sends it to the host; the
  host takes it if it has no plot for that name or the copy is newer. The host holds the live state while the session runs and
  still saves it in the world file, so friends can visit a plot whose owner is away.
- Friends: `GameState.profile.friends` (array of character names, per character; UI's `UiFriends` already does this).

## 2. Where an instance lives
- All instances are in the same scene tree, far from the valley and from each other: `Layout.home_center(pid)`
  (16 columns, 256 m apart, starting at x = 3072; rows alternate either side of z = 0). Ground is flat at y = 0.
  The valley camera never reaches them (far plane 900 m), and a ring of hills and trees closes each plot visually.
- `Layout.plot_center / plot_rect / plot_at / tile_center / tile_at` work for home pids, so farm and housing maths is unchanged.
  `Layout.PLOTS` (the four shared plots) becomes empty at the end of Stage 2; old saves are moved over (section 6).
- One reusable scene, `src/home/home_plot.gd` (`HomePlot`): ground + collision, 32 m build area with the 2 m grid, scenic ring,
  return gate (south edge), Visiting Board beside it. The starter house comes from Housing as before (north-centre).

## 3. Instancing in host/join co-op
- New world part **`Home`** (`src/home/home_plots.gd`, class `HomePlots`, group `home_plots`), added to `world_root.gd` before `Farm`.
- The host keeps `where = {peer_id: pid}` (-1 = valley) and sends it to every peer on each change.
- **Loaded** = has a player inside. The host loads every occupied plot; a client loads only the plot it stands in.
  `instance_loaded(pid)` / `instance_unloaded(pid)` tell Farm and Housing to build or free their views. Plot *data* stays in
  `world.plots` on every peer and crops keep growing while nobody is there (data-only tick).
- **Players**: a player's synchronizer only sends to peers in the same instance (and always to the host, which validates).
  Players in another instance are hidden, parked and not processed on your machine. Nothing is despawned, so there is no respawn churn.
- All plot requests still go through the host and v7 permissions are checked there with the owner taken from the plot record.

## 4. Travel
- Valley **Home Gate** (World's markers `home_gate`, `home_gate_arrive`): walk through or press E → fade out → own plot → fade in.
  First time: the host creates the record, `Events.plot_claimed(pid, owner)` still fires (Housing adds the starter house).
- **Visiting Board** (in every plot): opens UI panel `visiting_board`; `Home.visit(name)` travels if `Home.can_visit(name)`.
- **Return gate** in the plot: back to the valley at `home_gate_arrive`. Logging in always starts in the valley.
- Flow: client `_rq_travel(dest)` → host validates (plot exists or is created, visiting rule) → updates `where` → `_do_travel` to the
  traveller. Owner setting **Visitors allowed: everyone / friends / nobody** (`Home.set_visit_policy`). The owner is always allowed.

## 5. Public API (`get_tree().get_first_node_in_group("home_plots")`)
`go_home()`, `visit(owner_name)`, `leave()`, `can_visit(owner_name) -> bool`, `visit_block_reason(owner_name) -> String`,
`current_pid() -> int`, `current_plot_owner() -> String`, `pid_of_peer(peer) -> int`, `same_instance(peer_a, peer_b) -> bool`,
`plot_of(owner_name) -> int`, `has_plot(pid) -> bool`, `plot_ids() -> Array[int]`, `is_loaded(pid)`, `loaded_pids()`,
`center(pid) -> Vector3`, `visit_policy(pid) -> String`, `set_visit_policy(mode)`, `is_travelling() -> bool`.
Signals: `plots_changed`, `instance_loaded(pid)`, `instance_unloaded(pid)`, `travel_finished(pid)`, `where_changed`.

## 6. Migration of old saves
On load the host moves every owned shared-map plot (ids 0–3) to its instance position: building x/z shifted by
(new centre − old centre), tiles and house data are already relative. Unowned ones are dropped. Flag `world.flags.plots_v12`.

## 7. Stages (main stays green after each)
1. **Core (Home lead)**: Layout home functions, `Home` part, `HomePlot` scene, gate trigger, travel + fade, `where` map, player
   visibility filter, first-visit creation, return gate, board prop. Farm/Housing still run their old code; nothing breaks.
2. **Farm + Housing onto instances**; `Layout.PLOTS = []`; signs and the four plots leave the valley; migration.
3. **Visiting Board panel** (UI has a draft), visit policy toggle, friends.
4. **Quests/tutorial text**, solo test and 2-process co-op test, remote CI.

## 8. Who changes what
| team | files | change |
|---|---|---|
| Home lead | `src/home/*` (new), `src/world/layout.gd`, `scenes/world_root.gd`, `src/player/player_manager.gd`, one signal in `autoload/game_state.gd`, 2-line guard in `world_builder.height_at` | Stage 1 |
| Farm | `farm_manager.gd`, `farm_plot.gd`, `build_mode.gd`, `farm_sign.gd`, README | plot ids from `Home` instead of `Layout.PLOTS.size()`; `plot_nodes` keyed by pid, built on `instance_loaded`; guards in `_apply_*`; no claim, no "For claim" sign (keep a small owner sign with Permissions / Collect returned); `my_plot_id()` = `Home.plot_of(my_name())` |
| Housing | `housing_manager.gd`, `house_view.gd`, README | same id handling; views per loaded pid; `origin_of` via `Layout.plot_center`; starter house on `plot_claimed` stays |
| World | `world_*`, MARKERS | gate markers (done); `height_at` 0 and no water in home space; delete the plots area and fill it; art pass on the home backdrop |
| UI | `ui_visit_board_panel.gd`, `ui_minimap.gd`, pause, tips | panel against section 5; visit policy toggle; minimap shows a "Home" card inside a plot; drop "claim" wording |
| Quests / Narrative | quest data, `quest_manager.gd` marker `my_plot` | "Go through the Home Gate"; marker = `home_gate` in the valley |
| Integration | tests, PLAYTEST_NOTES | plot tests enter through `Home`; new `tests/home_solo_test.gd`, `tests/home_coop_*` |
