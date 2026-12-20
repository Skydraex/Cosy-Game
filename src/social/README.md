# Social (`src/social/`) — Help Board, Hearth Tokens, Trading Post, Community Goals

Entry: `social_manager.gd` → node **`Social`** under WorldRoot (group `social`). DESIGN v8 (requests + trading booths)
and DESIGN v10 (Community Goals). Everything is host-authoritative, replicated, saved in `GameState.world["social"]`,
and late-joiner safe.

## Files
| file | what |
|---|---|
| `social_manager.gd` | Node "Social": RPC wire, name↔peer routing, replication, activity hooks, public API, goal effects |
| `social_core.gd` (`SocialCore`) | **host rules** (pure logic over the world dict): requests, boxes, tokens/caps, vendor, booths, escrow + atomic swap, goals glue |
| `social_client.gd` (`SocialClient`) | **client half** of the item handshake: journaled deposits, rollback, idempotent grants, reconnect resync |
| `social_bag.gd` (`SocialBag`) | adapter from SocialClient to the `Inventory` autoload |
| `social_goal_backend.gd` (`SocialGoalBackend`) | Community Goal aggregation **interface** (swap in an online backend later) |
| `social_goals_local.gd` (`SocialGoalsLocal`) | per-world implementation (host), rotation, content loader, DEFAULT_GOALS |
| `social_items.gd` (`SocialItems`) | Token Stall stock (12 exclusive decor items) as ItemDB + BuildCatalogue entries |
| `social_world.gd` (`SocialWorld`) | 3D: Help Board (+ pinned request notes, Collection Box mailbox, Token Stall), Community Board, Trading Post (4 booths, "occupied by" labels, "Come trade with me!" bubbles), plaza unlock decorations |
| `social_spot.gd` (`SocialSpot`) | interactable (SPEC contract) |
| `ui/social_board_panel.gd` | HUD panel `help_board`: tabs Requests · Post a Request · Collection Box · Token Stall · Community |
| `ui/social_trade_panel.gd` | HUD panel `trade`: two-sided trade window |
| `ui/social_ui.gd`, `ui/social_token_glyph.gd` | shared widgets (token pill, spin boxes, drawn token icon) |

## Gameplay rules (tunables: top of `social_core.gd` / `social_goals_local.gd`)
**Help Board.** Post item + quantity (1–999) + optional coin tip (≤5,000); max **3** active per player. Anyone else fulfils
fully or partly from their bag. Delivered items go to the requester's **Collection Box** (per character name, in the saved
world: works while they're offline / in a later session). Helpers get a tip share (`tip·given/qty`, the last delivery gets
whatever is left), **Hearth Tokens** (`1 + sell value delivered / 40`, max 6 per delivery) and **Neighbourliness** (+1, +2 if
it completes the request). Titles: New Neighbour 0 · Friendly Face 5 · Helping Hand 20 · Good Neighbour 50 · Valley Treasure
100 · Heart of Hearthvale 200. Requests expire after **3 in-game days**: unused tip returns to the box, delivered items stay
there. The owner can take a request down any time (same refund).
**Anti-abuse:** can't fulfil your own request; per helper per in-game day: ≤ **20** tokens total, ≤ **8** tokens and ≤ 6
Neighbourliness from any one requester (stops alt/friend farming). Tokens are a host-side wallet per character per world
(not an item → can't be traded or duped). Deliveries beyond what's needed are handed back.
**Villager requests (solo-friendly, SPEC v9.1).** The host keeps `VILLAGER_REQUESTS` (2) requests from villagers on the board,
topped up once per in-game day (`SocialCore._villager_requests`, list `VILLAGER_WANTS`; flag `npc: true` on the request). You fulfil
them like any request: the villager pays a tip (1.5 × sell value) and you earn Hearth Tokens + Neighbourliness under the same
daily caps. Nothing goes to a Collection Box. This is how a solo player earns tokens. Off in unit sims (`core.villager_requests`).
**Tokens from elsewhere.** `Social.credit_tokens(n, why)` (host message `token_credit`, ≤100 per message) pays Hearth Tokens into
the wallet: Hearthlight Bundle rewards use it (`QuestBundles._pay_tokens`), so bundle tokens are spendable at the Token Stall.
**Token Stall** (beside the board): 12 exclusive decor items for tokens (`SocialItems.STOCK`).
**Trading Post.** 4 booths in a pavilion. Trading is only possible at a booth: the first player "opens" it (label
"Occupied by X", bouncing "Come trade with me!" bubble, a toast invites everyone), the second joins → the trade window
opens for both. Each side offers ≤ 8 item stacks + coins. Both **Lock**, then both **Confirm**. **Any change to either
offer unlocks both sides and clears confirms** (revision number; stale locks/confirms are ignored). Cancel any time
(close the window / "Leave booth" / walk > 5.5 m away / disconnect). Every completed trade is logged (`trade_log`, last 100).
Quest items can't be traded or requested.
**Community Goals (DESIGN v10).** Two goals run at once (one *donate*, one *activity*), each for N in-game days. Donations
are made at the Community Board (items consumed via the same handshake; extra handed back). Activities (fish caught, bugs
caught, crops planted/harvested, dishes cooked, items crafted; tree_felled/rock_mined when Gameplay exposes signals) are
counted on the player's machine and reported every 3 s (≤ 40 per activity per message). On completion: every contributor gets
the reward tokens (+ an optional cosmetic item via the grant path, even if offline), and the world effect fires —
`festival`/`merchant` → `Events.force_event(event)` (retried while another event runs), `decoration`/`upgrade` → a
permanent plaza decoration (`unlocked`), `cosmetic` → item for contributors. Unfinished goals simply fade (no penalty) and
the next rotates in. Goals never touch personal progression (v9.1).
Content: Narrative's `src/story/data/community_goals.json` (14 goals), read through `SocialGoalsLocal.normalize()` which
also accepts the compact `DEFAULT_GOALS` format (fallback if the file is missing). Mapping: `target.kind` deliver → donate
(`item` list / `category`), catch_fish/catch_bug/plant/harvest/craft/cook/gather/help_requests/attend_event → activities
(help_requests is counted by the host from real Help Board deliveries, never self-reported; gather = wood/ore/forage picked
up outside shop/storage/crafting windows; attend_event has no hook yet). Target = `base × clamp(players seen this week, 1, 8)
× 0.75`, never below base. Expired goals keep their progress for the next time they rotate in. `contributor_reward`:
`hearth_tokens` + `items` (granted via the outbox, offline-safe) for everyone who gave at least `min_share × base`;
`cosmetic` names are shown (no cosmetic items exist yet). `on_complete.kind` festival/merchant → `Events.force_event(id)`,
falling back to `lantern_night` / `merchant` while Events doesn't know Narrative's new ids (harvest_supper, fishing_derby,
music_night, …); decoration/upgrade (or `permanent`) → id added to `unlocked` (plaza decorations I can show today:
`plaza_flower_tubs, plaza_lantern_arch, plaza_harvest_cart, plaza_bunting, plaza_fountain_lights`; other ids such as
blossom_grove, well_roof, duck_pond, hill_telescope are recorded and waiting for World/Lookdev to realise them).
**Online later:** `SocialCore.set_goal_backend(b)` takes any `SocialGoalBackend` (goals_view, history_view, accepts_item,
remaining, contribute, report_activity, tick, unlocked, signal goal_completed). A server backend would forward
contribute/report_activity to the service and serve its aggregate in goals_view (`scope: "server"`); nothing else changes.

## Item transfer handshake (inventories are client-owned)
The host never edits a bag; a client only edits its own bag in two journaled situations. Both are idempotent and
survive disconnects / crashes at any point.

**1. Deposit (client → host)** — posting a tip, fulfilling, donating, handing over a trade offer.
1. Client checks it has the items, **removes them, writes `profile.social.pending[txid] = {w: world, kind, items, coins}`
   and saves the character**, then sends `deposit{txid, kind, payload, items, coins}`.
2. Host decides **once per txid** and records the decision in the *world* (`social.tx[txid] = {by, ok, give, info, t}`),
   applying the effect in the same step; replies `tx_result`. A repeated txid only re-sends the recorded result.
3. Client on `tx_result`: `ok` → add `give` (handed-back extras, tip share) and drop the journal entry; not ok → **roll back**:
   put the journaled items/coins back. If the bag is full, the leftover goes to the host as `overflow{txid}` → Collection Box
   (accepted once per tx).
4. **Reconnect:** the client sends `tx_status{txids}` for its journal (this world only). Known → the recorded result is
   re-sent. Unknown → the host never got it *or* its world wasn't saved since (crash) → a "lost" tombstone is recorded and the
   client rolls back. Either way world state and bag agree. Records are pruned after 7 in-game days.

**2. Grant (host → client)** — collecting the box, vendor purchases, received trade goods, goal cosmetics.
Host moves the goods out of world state into `social.outbox[name][gid]` (saved) and sends `grant{gid}`. The client adds
them, remembers `"world:gid"` in `profile.social.applied` (last 200), saves, and acks with any leftover that didn't fit →
back to the box. Unacked grants are re-sent when the player rejoins (`Net.peer_ready`); an already-applied gid is just acked.

**Trades** use both: when both sides have locked + confirmed revision R, the host sends each side `escrow_req{txid, R, offer}`.
Each client verifies and deposits its exact offer (kind "trade"); the host *holds* it in memory (no tx record yet). When
both are held, **one synchronous `_commit`** records both txids as ok, parks each side's goods in the other's outbox, logs
the trade and resets the booth — nothing in between can interleave. If anything goes wrong before that (a side can't pay →
`trade_fail`, offer mismatch, leave/disconnect, 12 s timeout) `_abort` records held sides as rejected (they roll back);
a late hand-over for an aborted escrow is rejected and rolled back too. A host crash mid-escrow leaves no record → unknown →
both roll back. Result: no duplication, no loss (tested by conservation checks in every scenario).

Co-op trust notes: the host can't see bags, so a modified client could lie about what it removed (same trust model as
gathering grants in SPEC). Activity reports are clamped per message.

## Public API (`/root/Main/WorldRoot/Social`)
- Signals (local player): `request_posted(info)`, `request_fulfilled(info)` {rid,item,qty,tip,tokens,neigh,completed,requester},
  `request_completed(info)`, `trade_completed(info)` {partner, got, gave, booth}, `goal_contributed(info)`, `box_collected(items, coins)`,
  `view_changed`, `booths_changed`.
- `open_board(tab)` ("requests"|"post"|"box"|"tokens"|"community"), `tokens()`, `neighbourliness()`, `title()`, `requests()`,
  `my_requests()`, `my_box()`, `box_count()`, `goals()`, `post_request(item, qty, tip)`, `fulfil(rid, item, qty)`,
  `donate_goal(goal_id, items)`, `cancel_request(rid)`, `collect_box()`, `vendor_buy(item)`, `booth_join(i)`, `booth_leave()`,
  `trade_offer(items, coins)`, `trade_lock(on)`, `trade_confirm()`, host: `box_deliver(name, items, note)`.
- Panels: `Events.open_panel("help_board", {tab})`, `Events.open_panel("trade", {booth})`.

## World state (`GameState.world.social`)
`{seq, requests{rid:{id,by,item,qty,got,tip,tip_left,posted,expires,helpers}}, boxes{name:{items,coins,notes}},
rep{name:{tokens,earned,neigh,helped,day,day_tokens,pairs}}, tx{txid:{by,kind,ok,why,give,info,t}}, outbox{name:{gid:{items,coins,why,t}}},
trade_log[], goals{active, contrib, history, unlocked, next, seq}}`. Booth sessions are transient (not saved).
Character profile: `profile.social = {pending{txid:…}, applied[]}`.

## Placement
Markers (requested from World): `help_board`, `community_board`, `trading_post`, `trading_booth_1..4`, `plaza_unlock_1..5`.
Fallbacks: board (11,0,15), community board (-11,0,14), post (-17,0,-20), unlocks on a 17 m ring. Models: Lookdev
`help_board.glb` / `trade_booth(_rose|_teal).glb` / `community_board.glb` when they exist, else assembled from Lookdev's
`notice_board`, `market_stall`, `mailbox`, `patio_table`, `lantern_post`, `string_lights`, `bunting`, flowers (all `Lookdev.apply`'d).

## Site rules after the v0.1 playtest (P12, P18, P19)
- **No floating world text.** Boards and stalls carry `GameplayAssets.icon_plaque(icon)` (wooden plaque, painted icon on both
  faces); names only appear in the HUD interact prompt. Booth state is a small lamp on the counter: green = free, pulsing gold =
  someone is waiting to trade, rose = trading. Collection Box: a red flag on the mailbox is up while something is waiting.
  Community Board: two painted progress bars on the board face. (The `3/12` on a pinned request note is paint on the note.)
- **Nothing floats.** `string_lights.glb` / `bunting.glb` are garlands WITH their own posts from the ground (6.2 m wide, 3.4 m
  tall): `_garland()` stands them on the terrain. Lights sit at the lantern head (`_lamp()`), never in mid-air.
- **File size.** Every Lookdev model is placed at scale 1.0 (stall 6.5 × 4.2 m, notice board 3.4 × 3.3 m); lantern posts are
  scaled UP to 3.4 m. The booth ring radius is 8 m; World booth markers closer than that are pushed out along their direction.

## Tests
- `tools/godot.sh --headless res://tests/social_logic.tscn` — simulated 2- and 4-player sessions over an in-memory wire
  (offline players drop messages): posting, caps, partial/over-fulfil, self-fulfil, wrong item, collection box (+ full bag,
  offline requester), expiry/cancel refunds, tx pruning, vendor, lock/confirm/unlock-on-change, stale revisions, stack limit,
  gifts, failed hand-over, parallel booths, disconnect in every escrow phase (A: before hand-over, B: hand-over lost, C: after
  commit, D: timeout), replayed messages, save/load (JSON round trip, parked grants, host crash), community goals (donate,
  activity caps, top contributors, completion rewards/effects/unlocks, expiry, rotation, save/load, swapped backend).
  Item and coin **conservation** is asserted after each scenario.
- `tests/systems_social_e2e.tscn -- --role=solo|host|client` — the REAL Social node, HUD panels and Inventory in a booted world.
  Solo (37 checks): panels, post/cancel/refund, villager request → tokens → Token Stall, goals (donate, activity, completion,
  rotation), booth open/leave, saved world reload. Co-op (host 19 + client 17 checks, two processes on localhost): friend fulfils
  my request, Collection Box, booth trade with lock / unlock-on-change / confirm / atomic swap, friend's goal donation.
  Run both peers with `--audio-driver Dummy` (two headless engines without it hang on the audio device).
- `tools/godot.sh --shot /tmp/s_end.png 5 --script=res://tests/social_steps.gd` → `/tmp/s_board3d.png, s_board_ui.png,
  s_community.png, s_tokens.png, s_post3d.png, s_trade_ui.png`.

## Known gaps / requests out
- Dedicated board/booth models (Lookdev), item icons + `hearth_token.png` (Art), item_data loading `social_items.gd`
  (Gameplay; I register missing items at runtime), placeable token decor (Farm: `SocialItems.buildables()`), markers (World),
  villager introduction (Narrative), quest objectives (Quests), `community_goals.json` (Narrative).
- Booth proximity is enforced client-side (walk-away → leave); the host trusts it.
- "Browse a friend's stall" mode (v8 optional) not built.
