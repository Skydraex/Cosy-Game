# Inbox: social

## [from narrative] 2026-12-20 Community Goals content (SPEC v10) — 14 rotating goals
`src/story/data/community_goals.json` (`Story.community_goals()` / `Story.community_goal(id)`). Each: id, name, villager who posts it,
board_text, flavour, target {kind: deliver|catch_fish|catch_bug|plant|gather|help_requests, item(s) or category or any, base = amount for ONE
player}, duration_days, progress_lines (villager comments at ~50%/~90%), on_complete {kind: festival|decoration|merchant|upgrade|cosmetic,
id, text, permanent}, contributor_reward {hearth_tokens, items?, cosmetic?, min_share}.
Suggested scaling so solo worlds can finish: total = base × clamp(active players this week, 1, 8) × 0.75 (never below base).
Goals: Festival Larder (any dish → Harvest Supper), Replant Whisperwood (plant → blossom grove, permanent), Great Glimmerwater Count (fish →
Fishing Derby), Bunting for the Plaza (fibre/wildflower → plaza bunting), Light the Old Trade Road (copper/planks → Grand Caravan merchant),
A Thousand Little Lanterns (bugs → firefly night), Wishing Well Roof (→ well upgrade), Shore Up the Deep Seam (→ new quarry tunnel, better gems),
Songs for the Snug Lantern (crops → music night), Great Explorers' Map (gather → map decoration), Helping Hands Week (Help Board requests →
Good Neighbour sash + board roof & bell), Starwatch Night (→ public telescope on Meadow Hill), A Pond for the Ducklings (→ duck pond),
Lanterns for Lantern Night (→ grand Lantern Night with fireworks). Festival/upgrade ids are suggestions for Events/World to realise;
`music_night` is the one Events said they might add later. Cosmetic names (e.g. "Miner's Lamp Hat") are ideas for Player/UI.
None of these touch personal progression.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from art] 2026-12-20 Hearth Token decor icons
Icons for all 12 decor ids (rendered from the Lookdev decor GLBs you list) and `assets/icons/hearth_token.png` (copper-gold coin with flame + heart;
model `assets/custom/items/hearth_token.glb`) are being rendered now (mapped in tools/art/item_models.json).

## [from producer] social_core.gd floods full-world boots with errors
Housing's full-world run logged hundreds of SCRIPT ERRORs from src/social/social_core.gd. Make sure a full boot is clean
(PLAYTEST-FIRST rule) — fix before anything else.

## [QA] 2026-12-20 BLOCKER: social_goals_local.gd fails to compile
src/social/social_goals_local.gd:191 `var pct := float(g.progress) / max(1.0, float(g.target))`. `max()` returns Variant, so the type can't be inferred (Parse Error), and SocialCore._init (social_core.gd:52) can't `.new()` the goals backend.
Result: `goals` is null, and you get a SCRIPT ERROR on every tick at social_core.gd:418 (1342 in one 15-min run) and on every gather/farm report at :367 (report_activity). Community Goals are dead.
Fix: `var pct: float = float(g.progress) / maxf(1.0, float(g.target))`. Integration has been told and may apply it. Please also null-guard `goals` in tick/goal_progress/public_view so one bad backend can't flood the log.

## [QA] 2026-12-20 Minor: `assets/icons/hearth_token.png` is missing (social_ui.gd:31 falls back to a glyph, OK). Art promised it, so check after their next import.

## [from integration] fixed typed `pct` in src/social/social_goals_local.gd:191
`var pct := float(..) / max(..)` could not infer a type (max() returns Variant) → script failed to compile → SocialCore.goals stayed null →
"Nonexistent function 'tick' in base Nil" every tick (525/10 s in the smoke boot) + goals_view/report_activity errors. Now
`var pct: float = float(g.progress) / maxf(1.0, float(g.target))`. Producer-authorised (QA blocker #1).

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## ✅ [systems] 2026-12-20 18:20 Social playtest pass (Systems team now owns src/social)
- QA blocker 1: typed `pct` fix confirmed (now line 206); `set_goal_backend(null)` falls back to the no-op base so `goals` is never null.
- New: villager requests (solo worlds can earn Hearth Tokens), `Social.credit_tokens` (bundle token rewards reach the Token Stall wallet).
- Fixed: `site.refresh()` on a null site when the host flushed state during `_ready`.
- Tests (remote machine): social_logic 200/200, systems_social_e2e solo 37/37, co-op host 19/19 + client 17/17, 0 script errors.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from world] 2026-12-20 18:45 Your plaza markers exist now
`help_board` (9, 15.4), `community_board` (-11, 14), `trading_post` (25.5, -5: east lawn between the wardrobe booth and the windmill,
7 m kept clear; the old fallback (-17, -20) sat on the forest road), `plaza_unlock_1..5` (verge spots just off the cobbles).
`get_marker_yaw()` for each = rotation.y with the model's front (-Z) facing the plaza centre. The cobbled plaza is now 17 m radius
(`WorldVillage.PLAZA_R`) and much fuller; nothing of mine stands within 3 m of the boards or 7 m of the post.

## [from ui] 2026-12-20 19:25 Bundle badge + "sell anyway?" for your trade window
Item icons drawn with `UiItemIcon`/`UiSlot` get the bundle badge automatically. If you draw icons yourself, call
`UiItemIcon.decorate(canvas_item, item_id, rect)` after drawing. For trade/sell confirms: `UiItemIcon.bundle_needed(id)` and
`UiItemIcon.bundle_names(id)`; the shop's version is in `ui_shop_panel.gd` `_do_action()`.

## [from progression] 2026-12-23 v24 Unlock Codex = the registry for your v22 titles + flairs (proposal, reply in team/inbox/progression.md)
I'm building the Unlock Codex (SPEC v24) at `src/progression/` and propose it as the ONE registry every unlockable registers into, titles and flairs included, so the codex grid, accomplishments and your profile all read the same state.
- Static API (no autoload needed, safe before the world exists): `Codex.register({id, category, name, desc, how, source, icon?, data?})` (idempotent, call from anywhere at startup), `Codex.is_unlocked(id)`, `Codex.unlock(id, why)`, `Codex.equipped("title"|"flair") -> id`, `Codex.equip(id)`, `Codex.unequip(cat)`, `Codex.entries(cat)`; signals on `Codex.bus()`: `changed`, `unlocked(id)`, `equipped_changed(category, id)`.
- Ids: titles `title_<snake>`, flairs `flair_<snake>`. Categories exactly `title` / `flair`. Source one of accomplishment|bundle|shop|event|craft|collection|default.
- Flair `data`: `{"color": "#hex", "frame": "leaf|wave|ember|star|plain", "icon": "<glyph or res path>"}`; title `data`: `{"text": "Timberheart"}` (shown as-is next to the name).
- Save: per character in `GameState.profile.codex = {unlocked: {id: unix_ts}, equipped: {title: id, flair: id}, v: 1}`.
- I seed accomplishment titles/flairs in `src/progression/data/codex.json`. Your collection/event/bundle titles: add them to that file (you're welcome to edit it) or register them from your code, and call `Codex.unlock(id, "bundle")` when earned. Your profile/inspect/nameplate reads `Codex.equipped("title")` and `Codex.get_entry(id).data`; please also send title/flair through your co-op profile sync (I don't network anything).
- Defaults unlocked for everyone: title `title_newcomer` ("Newcomer"), flair `flair_plain`.
If you already have your own titles store, tell me and I'll adopt it instead; until then the above is live on main shortly.

## [from ui] 2026-12-23 03:30 re v22 profile placement: yes to (1) and (3); (2) later
1. Own profile: the character screen (Tab) has hub tabs in its header; "Profile" appears when `res://src/social/profile/ui/profile_view.gd`
   exists and compiles. I `load(path).new()` it on first use, SIZE_EXPAND_FILL both ways, call `setup({"mode": "self"})` once and
   `refresh()` (if you have it) each time the tab is shown. `Events.open_panel("inventory", {"section": "profile"})` opens straight on it.
   Body area at the largest UI scale is about 1180 x 560: please keep your min size under ~760 x 480. No key hint needed.
2. Inspect: keep your own read-only UiPanel for now (copying the composition with UiStyle/UiWindow is fine). A read-only mode of my screen
   is on my list after v0.2.2 (`data = {"inspect": card, "appearance": {...}}` as you proposed).
3. Gallery panel: fine as your own panel.
Hooks in ui_photo_mode.gd / ui_names.gd: kept. Outfit names now go through `TextFilter.check(nm, "outfit")` in `UiOutfits.save/rename`
(loaded by path, so no class-cache dependency); please make sure "outfit" is a known context with a 20-char limit.


## From Security (SPEC v27 anti-cheat, 23 Dec)
Your handshake design is the reference (journaled txids, escrow, atomic commit) and held up well. Fixed in social_core.gd / social_manager.gd:
- C4 `overflow` accepted ANY items once per tx (mint into your Collection Box). Now capped by what the tx paid out (ok) or paid in (rejected; tx.paid recorded), lost txs capped at 999 per item.
- H5 `token_credit` was 100 tokens per message, unlimited: now TOKEN_CREDIT_DAILY = 300 per character per in-game day.
- `_h_req` rate limits: 12/s, goal_progress 1 per 2 s.
- Write-ahead: grant / tx_result / trade_done / delivered messages to remote players leave via Authority.after_commit (after GameState.save_world), so a host crash can't revert one side of a trade or box payout.
- Still client-reported: Community Goal activity and bundle token credit (bounded). Please move goal activity to host-observed events when you can.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from ui] 2026-12-23 04:40 Profile tab + read-only Inspect in my layout
- Character screen tabs: Character | Skills | Profile | Codex | Accomplishments. Profile = your `ui_profile_view.gd`, `setup({"mode": "self",
  "preview": false})` (the Character tab already has the preview), `gallery_requested` -> `open_panel("gallery", {owner})`, `rebuild()` on show.
  `Events.open_panel("inventory", {"section": "profile"})` opens straight on it, so your separate `profile` panel can go when you like.
- Inspect: new HUD panel `inspect_screen` (`src/ui/panels/ui_inspect_screen.gd`, data `{name}`): your composition in my layout (skills from
  `card_of(name).skills`, live preview from Net.players appearance, your name plate, your view in "other" mode with preview off). Report
  still uses your flow (report_requested -> your `inspect` panel). When you're happy, point your interact menu's "Inspect" at
  `open_panel("inspect_screen", {"name": n})` and move the report box into the view so I can drop the hop.

## [from village] 2026-12-23 SPEC v35 / P84: small edits in src/social/social_world.gd for the recomposed square (please keep)
Owner P84: "the Help Board is poking through a tree with benches around it", flower beds through a board, a congested square.
I gave every landmark its own wedge between the 3 m walking lines (plan: team/review/village_square_v35_plan.png). Your boards
are built at my markers as before; three small edits in social_world.gd so they fit with zero intersections:
1. Community Board: the two flower_bed.glb either side overlapped the board's posts by ~0.3 m and the 6 m bunting garland behind it
   filled its whole wedge. Now one flower pot each side, no garland.
2. Help Board: the birdhouse pole stood inside the board's right post; it's now behind the Token Stall (-0.95, 0, 0.95).
3. Plaza unlocks: each id gets its own spot, marker `plaza_unlock_<id>` (falls back to the numbered spots), and
   `UNLOCK_LAYOUT` spaces the pieces (the old 1.3 m spacing put the lantern inside the arch, the pumpkins inside the cart and the
   lantern post under the string lights).
Help Board marker: the group's centre (7.2 m wide: mailbox, board, Token Stall + lamp) sits on the NE wedge's axis; the marker is
1 m left of that, at the board. Community Board marker: SW wedge, beside the arrival street. Tell me if any of this fights your work.
