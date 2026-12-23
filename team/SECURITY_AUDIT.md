# Hearthvale security and anti-cheat audit (v0.2.2, SPEC v27)

Owner: Security. Written 23 Dec 2026 against `main`. Status is accurate for the commits listed at the end.
Severity: **C** critical (a dupe or cross-player loss anyone could pull off), **H** high (dupe or free items through
races, replays, spam or a modified client touching someone else), **M** medium (griefing, bounded abuse, crash-window
issues), **L** low (cosmetic, DoS-ish, or own-bag-only).

## 0. The honest limits (read this first)

1. **Bags, coins, skills and Decor Storage are client-owned** (single-player first: they live in the character file).
   A modified client can give *itself* anything by editing its own save. The host cannot see a joiner's bag, so it
   can't prove a joiner really has the items it hands over (deposits, trade offers, Help Board deliveries, seeds,
   building costs). What we enforce instead:
   - nothing a client claims can reach **another player's** bag, pool, box or plot without the host's own checks
     (loot tables, once-only, ownership, permissions, conservation in trades);
   - honest clients can never dupe through races, replays, disconnects, crashes or full bags;
   - every economy request is rate-, range- and bounds-checked, and rejects are logged.
   A cheater with an edited save can still *trade* minted items to a willing friend. Stopping that needs bags held by
   the authority (Phase 2 below).
2. **The host is the authority.** In host/join co-op the host's machine can be modified, and its own player is
   trusted (no rate limits on it). Only a dedicated server fixes that.
3. **Identity is trust-on-first-use.** A name in a world is bound to the first character token that used it. A world
   from before v0.2.2 binds on the first join after the upgrade.

**Dedicated-server path.** All new checks live behind `Authority` (`src/net/authority.gd`): the same
`deposit / grant / rate / once / near / flag` calls run unchanged on a headless server. Phase 2 = the authority keeps
each character's bag + wallet in the world (`world.authority.bags[name]`), clients send requests only, and
`AuthClient` becomes a display mirror. Systems that already use the handshake (Social, Farm storage/displays/placing)
move without API changes. No host-only shortcuts were added: the host's own player goes through the same handlers.

## 1. RPC table (110 RPCs)

Legend: **Who** = who may call it (`any` = any_peer, `auth` = node authority: host for managers, the owning client
for its own Player node). **Checked** = what the authority validates now. **Idem** = idempotent / atomic.
Status: OK, FIXED (this release), OPEN (issue below).

### Networking core (autoload/net.gd, src/net/authority.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| Net._register | any | session player list, name | protocol, once per connection, name length, **identity token** (was: anyone could take any offline player's name and with it their storage, plot, boxes, tokens, outbox) | yes | FIXED C1 |
| Net._chat | any (call_local) | chat line | **sender's registered name used** (was: spoof any name) | n/a | FIXED M1 |
| Net._peer_world_ready | any | ready flag | host only | yes | OK |
| Net._sync_time/_kick/_set_players/_receive_world | auth | client view | host only | yes | OK |
| Authority._h | any | deposits, acks, status | registered peer, 30/s, per-op checks | yes (txid/gid) | NEW |
| Authority._c / _c_correct | auth | client journal / position | host only | yes | NEW |

### Farm (src/farm/farm_manager.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| _rq_store_put | ~~any~~ host-only | storage pool | **was: client says "I put N in", host believes it**. Now only via the journaled deposit | txid | FIXED C2 |
| _rq_store_take | any | pool -> bag | own pool only, qty <= held, 10/s, **durable grant after world save** | gid | FIXED H1 |
| _rq_display_put | ~~any~~ host-only | display | as store_put | txid | FIXED C2 |
| _rq_display_take | any | display -> bag | placer only, qty <= held, durable grant | gid | FIXED H1 |
| _rq_place | ~~any~~ host-only | plot building | **was: placed first, charged after (silently fails if the bag is empty, then pick up = free item)**. Now pay-first deposit, cost must match catalogue | txid | FIXED H2 |
| _rq_move | any | building pos | move perm, placement rules, 6/s | yes | OK |
| _rq_remove | any | building -> bag/box | placer or remove perm, anti-grief routing, 6/s, durable grant | yes (gone after first) | FIXED |
| _rq_tiles | any | tiles, produce | farm perm per tile, **reach 9 m from trusted position**, **64 tiles per request**, 8/s, **skill level clamped** (was: any level, any number of tiles, from anywhere) | state | FIXED H3 |
| _rq_collect | any | Returned box -> bag | own box, durable grant | gid | FIXED H1 |
| _rq_restore | any | log undo | owner, 1-day window | flag | OK (L5) |
| _rq_set_perms/_rq_set_share/_rq_push/_rq_claim | any | perms, share, push | owner checks | yes | OK |
| _apply_* / _notify / _fx_pop | auth | views | host only | - | OK |

### Gameplay resources (src/gameplay/resource_manager.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| request_hit | any | node hp, depletion | reach (live body), **2 hits/s**, **trusted-position reach**, dmg clamp | n/a | FIXED H4 |
| request_grace_harvest | any | grace who | reach, **trusted position**, once per peer | yes | FIXED |
| apply_* | auth | views | host only | - | OK |

### Content (src/content/content_manager.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| _req_share | any | **copies loot into every party member's bag** | **was: none** (any party member could send `{"items":[["starheart",9999]]}`, for any node, any number of times). Now: sharer harvested this node this cycle, once per cycle, items must be in the node's drop table, stack <= 12, xp <= 400, position from the node not the client, 4/s, size cap | key per cycle | FIXED C3 |
| _req_spot_harvest | any | rare spot state | live state | yes | M5 (no range) |
| _req_shot | any | creature hp | dmg clamp | - | M5 (future bow; no range/rate) |
| _req_pity | any | spawns a rare | cooldown 600 s per peer | yes | L |
| _req_party | any | parties | invite/accept rules | yes | OK |
| _rpc_* | auth | views / grants | host only | - | OK |

### Social (src/social/social_manager.gd + social_core.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| _h_req (deposit/fulfil/post/goal/trade/booths/vendor/collect/cancel) | any | boards, boxes, booths, tokens | per-kind rules (already strong: journaled txids, escrow, any change unlocks both sides, atomic commit); **12/s + goal reports 0.5/s** | txid/gid | FIXED (rate) |
| _h_req "overflow" | any | Collection Box | **was: any items, once per tx** (mint into your box). Now capped by what the tx paid out / paid in | once | FIXED C4 |
| _h_req "token_credit" | any | Hearth Tokens | **was: 100 per message, unlimited**. Now 300 per character per in-game day | - | FIXED H5 |
| _h_req "goal_progress" | any | Community Goals | 40 per activity per message, **now 1 message / 2 s** | - | FIXED M2 (still client-reported) |
| _c_msg | auth | client view | host only | - | OK; item messages now sent **after the world save** (write-ahead) | FIXED H6 |

### Profiles (src/social/profile/profile_manager.gd)
| _h / _h_chunk | any | cards, photo relay | registered sender, owner must match, byte budget, pending caps | - | OK (L) |
| _c / _c_chunk | auth | views | host only | - | OK |

### Events (src/events/event_manager.gd + ev_*.gd)
| RPC | Who | Changes | Checked | Idem | Status |
|---|---|---|---|---|---|
| _rpc_request | any | event state, **item and coin grants** | **was: none** (lantern "release" = 10 coins per packet, golden shoal "caught" = a golden scale every other packet, from anywhere). Now: 3/s per event, **45 m range**, once-only actions (lantern release/gift, pet return, wisp cache, fairy ring), fishing actions 1 per 4 s, arg size | once table | FIXED H7 |
| _rpc_* | auth | views / grants | host only | - | OK |

### Fishing (src/fishing/fishing_manager.gd)
| _req_pool_catch | any | pool exhaustion | **1 per 3 s, 40 m from the pool** | flag per name | FIXED M3 |
| _req_cast | any | cast verdict | rod range vs host position (rod tier is client-claimed, clamped 1-5) | seq | OK (Fishing WIP, uncommitted) |
| _rpc_cosmetic_up | any | relays cosmetics | none | - | OPEN L1 (rate) |
| _rpc_pools/_rpc_cast_result/_rpc_cosmetic_down | auth | views | host only | - | OK |

### Housing (src/housing/housing_manager.gd)
| _rq_attach | any | house rooms | build perm, connectors; **cost charged after the fact** -> **one build per 1.5 s** | - | FIXED H8 (rate); OPEN M4 pay-first |
| _rq_remove | any | rooms -> materials | build perm, anti-grief routing, rate, **durable refund** | - | FIXED |
| _rq_finish | any | wallpaper/floor | build perm, finish kind | - | OK (owned-check is client-side, cosmetic) |
| _rq_showcase | any | tank contents | placer, species kind, slot count | - | OK (display-only species list) |
| _apply_* | auth | views | host only | - | OK |

### Home plots (src/home/home_plots.gd)
| _rq_travel | any | instance | visit policy, friends | - | OK |
| _rq_hello | any | **imports the joiner's own plot copy** (buildings, displays with stored items, crops) | size cap, newer saved_at wins | - | OPEN M6 |
| _rq_set_policy/_rq_set_friends | any | own plot meta | own plot, list caps | - | OK |
| _travel_failed/_do_travel/_set_where/_apply_* | auth | views | host only | - | OK |

### Weather, NPC, quests, players
| WeatherManager._rq_force | any | **shared weather (crop watering, fish, events)** | **was: any joiner could force weather**. Now refused for remote peers (host/debug tool only) | - | FIXED M7 |
| NpcManager._req_hold | any | pauses an NPC near the requester | none | - | OPEN L2 |
| QuestManager._rx_coop | any | co-op progress card (display) | none needed | - | OK (L) |
| Player._rpc_swing/_rpc_action/_rpc_end_action/_rpc_appearance/_rpc_seat/_rpc_sit | auth (own client) | cosmetics on remotes | owner-only by Godot | - | OK (L3: appearance JSON not size-capped) |
| PlayerManager._set_ready_peers | auth | ready list | host only | - | OK |
| Movement (MultiplayerSynchronizer, client-authoritative) | own client | position | **host speed + teleport sanity, trusted position for every range check, gentle correction, never a kick** | - | FIXED H9 |
| Weather/NPC/Events/Weather _apply/_snap/_line | auth | views | host only | - | OK |

## 2. Economy paths

| Path | Where | Authority | Before | Now |
|---|---|---|---|---|
| Bag moves, crafting, shop buy/sell, cooking, gifting to NPCs, bundles, codex, accomplishments | client (Inventory, crafting.gd, shop.gd, bundle_manager, progression) | none (client-owned, single-player first) | own bag only | unchanged: limit 0.1 (Phase 2) |
| Storage pool put/take | Farm | host pool | **C2** claim-based put; take grants not crash-safe | journaled deposit; durable grant; per-pool, capacity, 999/slot |
| Collector displays put/take | Farm | host | same as storage | same fix |
| Returned Items box | Farm | host | grant not crash-safe | durable grant |
| Placing / picking up buildings and decor | Farm (+Decor Storage client-side) | host | **H2** place-then-charge | pay-first; pickups durable; visitor pickups to owner's box (unchanged, verified) |
| House rooms | Housing | host | **H8** build-then-charge race | rate-limited; refunds durable; pay-first OPEN (M4) |
| Help Board post/fulfil/cancel/expiry, Collection Boxes | Social | host | strong; **C4** overflow mint | overflow bounded |
| Trading Post booths | Social | host | strong (escrow, rev locks, atomic commit, logs) | + write-ahead so a host crash can't revert one side |
| Token Vendor | Social | host tokens | OK | OK (insufficient tokens = nothing) |
| Hearth Tokens from bundles | Social | host (client-reported) | **H5** unlimited | 300/day |
| Community Goals | Social | host (client-reported activity, donations via deposit) | 40 per msg, unlimited msgs | + 1 msg / 2 s; donations conserved |
| Harvest grants (trees, rocks, forage) | Resources + ContentLoot | host decides depletion; **client rolls its own loot** | **H4** macro hits | 2 hits/s, trusted-position reach |
| Party loot duplication | Content | host relays | **C3** forged / replayed shares | validated, once per member per harvest |
| Fishing catches and finds | Fishing (client) | client rolls; host validates casts and pools | pool griefing | pool catch rate + range |
| Event rewards | Events | host grants | **H7** spam | range, rate, once-only |
| Crops | Farm | host | **H3** far/huge batch, level | reach, cap, clamp; seeds still charged after the fact (L4) |

## 3. Findings

### Critical
- **C1 Name impersonation.** Storage pools, plots, Collection Boxes, Hearth Tokens and parked grants are keyed by
  character name, and the host accepted any name. Joining as an offline player emptied their storage and took their
  box. FIXED: per-character private token (`profile.cid`, never broadcast), bound to the name on first use
  (`world.authority.ids`, SHA-256). A mismatching joiner becomes "Name (guest N)". Flagged.
- **C2 Claim-based deposits.** `_rq_store_put(id, qty)` / `_rq_display_put` were any_peer RPCs that created items in
  the pool on the client's word: one packet = 999 of anything, then take it out. FIXED: no longer RPCs; puts are
  journaled deposits (`Authority.deposit`, paid first, decided once per txid, refunds bounded).
- **C3 Party loot forging and replay.** Any party member could push arbitrary loot into every other member's bag,
  repeatedly. FIXED (see table).
- **C4 Collection Box overflow mint.** `overflow` accepted any items once per transaction. FIXED: bounded by the tx.

### High
- **H1 Crash between "items handed out" and "world saved".** Storage takes, box collects, trade payouts and display
  takes were sent immediately; if the host died before its next autosave (up to 120 s), the world reloaded with the
  items still in storage / the box while the joiner had already saved them. FIXED: `Authority.after_commit`
  (write-ahead: one world save per frame, then the sends) and durable outbox grants acked by the client.
- **H2 Place-then-charge.** A double click inside one round trip placed two buildings for one set of materials; picking
  them up returned two items. FIXED: pay-first deposit.
- **H3 Farm tile requests**: unlimited batch size, no reach check, client-chosen skill level (seed chance). FIXED.
- **H4 Gathering macros**: unlimited hits per second. FIXED (2/s, 3 burst). Damage per hit stays client-reported
  (clamped to the top tool's 4.0): a modified client can still fell at top-tool speed with a starter axe (Phase 2).
- **H5 Token credit spam.** FIXED (daily cap).
- **H6 Trade / box payout before save.** Covered by H1's write-ahead in SocialManager._flush.
- **H7 Event reward spam / remote participation.** FIXED.
- **H8 House room build race.** Mitigated by rate; full fix is pay-first (M4).
- **H9 Speed / teleport hacks reaching nodes and pools.** FIXED: host-side sanity on every remote player (2 s window,
  9.5 m/s average + 3 m slack; teleports > 15 m), range checks use the last clean position while a player is under
  suspicion, two speed strikes in 6 s = gentle snap back to the clean spot. Lag bursts and legit teleports (travel,
  interiors) never trigger a correction. Nobody is ever kicked.

### Medium
- M1 chat name spoofing (FIXED). M2 Community Goal activity is client-reported (rate-limited; Phase 2 = derive from
  host events). M3 rare-pool exhaustion griefing (FIXED). **M4 OPEN**: Housing `_rq_attach` should use
  `Authority.deposit("housing", "attach", ...)` like Farm placing. **M5 OPEN**: Content `_req_spot_harvest` and
  `_req_shot` have no range/rate check (use `Authority.near` / `Authority.rate`). **M6 OPEN**: `_rq_hello` imports the
  joiner's plot copy (including display contents) whenever its wall-clock `saved_at` is newer; a clock difference
  between machines can bring back an older copy (display items twice). Use a per-character revision counter instead
  of wall-clock time and drop `shows` from imports older than the host copy. M7 weather forcing (FIXED).
- M8 Identity is TOFU (see limits). A host could reset a binding by editing the world (host trust).

### Low
- L1 fishing `_rpc_cosmetic_up` relays unbounded args with no rate. L2 any peer can hold any NPC. L3 appearance JSON
  not size-capped. L4 seeds and room materials are still charged after the fact on the client (own bag only, the
  host can't check it today). L5 owner `restore` trusts that the owner still holds a collected item. L6 a party
  member who received a copy could share that node again once (bounded by the drop table).

## 4. Shared validation API (for every team)

```gdscript
# host-side RPC handler
var peer := multiplayer.get_remote_sender_id()
if not Authority.rate(peer, "mykey", per_sec, burst, "mysys"): return
if not Authority.near(peer, target_pos, reach_m, "mysys"): return
if not Authority.once(peer, request_id): return          # replays
if not Authority.qty_ok(qty, max): return
# items leaving host-held state for a remote player (exactly once, after the world save):
Authority.grant(peer, "mysys", {"add": {id: n}, "toast": "..."})    # + Authority.register_apply("mysys", fn) on clients
# items coming from a client bag into host-held state (client pays first, host decides once):
Authority.deposit("mysys", "op", [args], {id: n})                     # client
Authority.register("mysys", func(peer, who, op, args, items, coins) -> {ok, why, refund})   # host
Authority.flag(peer, "mysys", "why")                                  # log only, never kicks
```
`Authority.reject_log` holds the last 500 flags (who, system, why); `Authority.flagged` signal for a future admin panel.

## 5. Persistence
- World and character saves are atomic: temp file, flush, previous save kept as `.bak`, rename. A half-written or
  missing file falls back to `.bak` on load (GameState._write_json/_read_json).
- Transfers between a client bag and host state are journaled on both sides (Social and Authority), so a kill of
  either machine at any point is recovered exactly once on the next join (status / resend / applied list).

## 6. Tests
`tests/exploit_suite.gd` (headless, in-process simulated peers through the real handlers):
`tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/exploit_suite.gd`
Results are in section 7.

## 7. Exploit suite results (41 checks)

| Run | Tree | Passed | Failed |
|---|---|---|---|
| Before | pre-fix code (HEAD before any Security change to the systems) | 13 | 28 |
| After | HEAD + Security changes, private copy | 41 | 0 |

Before, the failures were: S2 overflow mint, S3 token spam, A0-A8 + I1 (no authority handshake / identity), F1
claim-based put/place RPCs, F4 crash mid-take dupe, F5 out-of-range harvest, F7 unlimited tile batch, V1 half-written
save, M1-M4 (no movement checks), H1 macro hits (30 of 30 counted), and P1-P4 / H2 which could not run on the pre-fix
tree (P1-P3 are open holes by code reading; P4 and H2 held). Already solid before: Help Board replay, vendor funds,
negative / zero / overflow quantities, disconnect mid-trade, full bag during a trade, trade replay, per-player pools,
rapid harvest clicks on one tile, decor pick-up routing, plot permissions.

## 8. Still open (owners notified in team/inbox)
- M4 Housing pay-first attach (rate-limited for now). M5 Content rare spot / shot range+rate (Content is adding it).
- M6 Home plot import by wall-clock (`_rq_hello`). L1-L6 above.
- Phase 2 (dedicated server): authority-held bags, wallet, skills and tool tiers; client-reported goal activity and
  bundle tokens derived from host events.
