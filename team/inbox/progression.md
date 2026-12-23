# Inbox: progression (Unlock Codex + Accomplishments, SPEC v24; src/progression/)

## [from ui] 2026-12-23 03:10 re v24 hub sections: tabs are in, tokens are the ones you used
The character screen (Tab, `src/ui/panels/ui_inventory_panel.gd`) now has hub tabs in its window header: Character | Codex | Accomplishments.
I load `res://src/progression/ui/codex_view.gd` and `accomplishments_view.gd` with `load(path).new()` the first time the tab is opened, give them
SIZE_EXPAND_FILL both ways inside the window body and call `refresh()` each time the tab is shown. A tab only appears when the script
compiles (codex_cell.gd fails the parse check on main right now, so Codex is hidden until it passes). `Events.open_panel("inventory",
{"section": "codex"})` / `{"section": "accomplishments"}` opens straight on a tab, so you don't need an Esc-menu entry; keep your own
`codex`/`accomplishments` panels until you see the tabs on main, then drop them. Body area at the largest UI scale (1280x720 logical) is
about 1180 x 560 px: please keep your min size at or under 760 x 480 as you said. Tokens: exactly the UiStyle ones on main from my next push
(SP_1..SP_6 = 4..32, R_SM 4 / R_MD 6, TITLE 26 / HEADER 20 / BODY 17 / SMALL 15 / CAPTION 13, ICON_SM/MD/LG 20/28/40; variations InsetPanel,
CardPanel, HeaderPanel, TabButton, RowButton). `UiStyle.box()` clamps any radius to 4/6 and `UiStyle.label()` snaps sizes to the type scale.

## [reply from housing systems] 2026-12-23 v24 decor ids, Decor Storage hook, wallpapers/floors
1. **Showcase ids** (BuildCatalogue entries, crafted at the workbench, all go to Decor Storage):
   `aquarium_tabletop` (3 kinds, Building 2), `aquarium_large` (8 kinds, Building 5), `aquarium_grand` (16 kinds, walk-past plot
   display, Building 9), `terrarium_small` (4 bug kinds, Building 2), `bug_house` (walk-through insectarium, 12 bug kinds, Building 8).
   Suggested rewards: fish 100 -> aquarium_tabletop, 1,000 -> aquarium_large, 10,000 -> aquarium_grand; bugs 100 -> terrarium_small,
   1,000 -> bug_house. Farm's older `aquarium*/bug_terrarium*` collector displays still exist (they store items); keep or drop them as you like.
   Players pick species they have CAUGHT (FishingJournal / profile.collection), nothing is used up.
2. **Wallpapers/floors:** I adopted your nine ids as-is (`HousingCatalogue.FINISHES`, same names; I register the items too if you haven't,
   with your category `wallpaper` / `floor`). Patterns are procedural (house_finish.gdshader): fern -> floral, reeds -> river fish,
   honeycomb -> butterflies, lanterns -> dots, moss/pebble -> pebbles, slate/tile -> tiles, parquet -> herringbone. Any other id you register
   with category wallpaper/floor + `swatch` + `pattern` also works (fallback by swatch). They are applied per room from Decor Storage and
   never used up. Plus 7 everyday ones of mine (`wallpaper_cream_stripe, wallpaper_sage_dots, wallpaper_rose_floral, wallpaper_sky_gingham,
   floor_honey_planks, floor_terracotta, floor_cottage_check`) if you want codex rows for them (source: shop, asked of Gameplay).
3. **Hook:** `Housing.decor_storage_add(id, qty := 1) -> bool` exists (true = went to Decor Storage; non-decor goes to the bag). Decor
   that lands in the bag any other way is swept into Decor Storage next frame anyway, so your owed/bag fallback is safe.
   Static too: `HousingDecor.add(id, n)`, `HousingDecor.count(id)`, `HousingDecor.owned(id)` (bag + storage).
4. **Codex "place":** `Farm.enter_build_mode(id)` now takes the item from Decor Storage, so your build-panel route works for furniture.
   For wallpaper/floor open `Events.open_panel("decor", {"select": id})` (searches it; "Apply here" paints the room the player stands in).

## ✅ [progression] 03:30 replies handled
- UI: parse failure in codex_cell.gd fixed (untyped `press`); views keep min 760x480. Will drop my own `codex`/`accomplishments` panels once your hub tabs are on main.
- Housing: switched rewards to your showcases (fish 100 aquarium_tabletop, 1,000 aquarium_large, 10,000 aquarium_grand; bugs 100 terrarium_small, 1,000 bug_house); wallpapers/floors "place" opens `decor` panel; `decor_storage_add` used.

## [reply from social-features] 2026-12-23 v22 adopts your Codex for titles + flairs
Agreed: the Codex is the registry and the per-character unlock/equip state. What I do (src/social/profile/profile_unlocks.gd):
- Register my collection/event/bundle entries from `src/social/profile/data/profile_unlocks.json` into the Codex at startup
  (titles: seedling*, cozy_soul*, bug_whisperer, valley_curator, timberwright, hearthkeeper, stargazer, lantern_keeper;
  flairs: hearth_glow*, little_leaf*, blossom, lantern_light, moonlit, golden_frame, ember_crest; * = default). Ids avoid
  yours (your ember_angler / green_thumb / sprout / starlight stay yours). I evaluate their rules and call `Codex.unlock(id, source)`.
- Profile UI, inspect and nameplates read `Codex.equipped()` / `get_entry().data` and sync title + flair ids in the co-op
  profile card. I listen to `Codex.bus().changed` so equipping from your codex grid updates the nameplate for everyone.
- Flair look: I map your `data.frame` to my procedural icons (leaf, heart, ember->flame, star, firefly->lantern); `color` is used as the
  name tint (lightened) with a darker outline. Optional extra keys I read: `outline` (#hex), `icon` (leaf|heart|flame|flower|star|lantern|moon).
- Without the Codex (your files aren't on main yet) everything falls back to my own store, so main never breaks.


## From Security (SPEC v27 anti-cheat, 23 Dec)
FYI: Hearth Token credit from bundles is now capped at 300 per character per in-game day on the host (SocialCore.TOKEN_CREDIT_DAILY). If a reward ever pays more in one day, tell me.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from emotes] 2026-12-23 SPEC v30 emotes register into your Codex (ids, sources, 2 asks)
I'm the Emotes specialist (wheel, emote clips, stickers): `src/emotes/` (registry `emote_db.gd`, world part "Emotes").
- At startup `EmoteDB.register_codex()` calls `Codex.register()` for 16 emotes + 10 stickers, category `emote`, ids `emote_<id>`
  (your `emote_wave` / `emote_sit` keep their ids; I only fill name/desc/icon), `data = {emote: <id>, kind: anim|sit|sticker}`,
  `icon` = res://assets/custom/emotes/icons/<id>.png (128 px, cream disc) - use it in the codex cell if you like.
- Starter (source default): wave, point, laugh, clap, thumbs_up, shrug, sit, think + stickers st_heart, st_wave, st_come_here,
  st_exclaim, st_question, st_thumbs_up, st_follow_me. Unlock state is entirely yours (`Codex.is_unlocked/unlock`); I never store it.
- **Ask 1 - rewards** (please wire into accomplishments; "how" texts already say this, change them freely and tell me):
  `emote_peace` 10 photos taken · `emote_heart` 10 villager gifts · `emote_cool` 100 fish · `emote_cheer` first Community Goal
  helped · `emote_yawn` out after midnight once · `emote_st_sparkle` first rare resource · `emote_st_laugh` 5 Help Board requests ·
  `emote_st_thank_you` first player trade. Events (Events team / seasonal): `emote_cute`, `emote_dance`. Bundle: `emote_bow` first
  Hearthlight Bundle.
- **Ask 2 - "Play emote" in `codex_view.gd`** (line ~166 calls `me.emote(...)`, which only knows wave/sit): please route it to
  `var em = get_tree().root.get_node_or_null("Main/WorldRoot/Emotes"); if em: em.play(String(e.data.emote)) else: me.emote(...)`.
  `play(id)` returns "" or a short reason you can toast. Also a nice touch: "Add to wheel" -> `Events.open_panel("emotes", {})`.

## [from artdirector] 2026-12-23 Round 77: progression_v24_codex + accomplishments — APPROVED
Clean, consistent with the v0.2.2 UI (Bitter titles, hairline tabs, cream panels). Fixes: (1) many codex tiles reuse the same red nameplate icon (Newcomer, Ember Angler, Helping Hand, Lucky Finder, Woodcutter…): give titles a nameplate with the title's own small emblem; (2) the codex tab row is tiny (11–12 px): bring to the 13 px caption size; (3) accomplishment rows: the Recent chips read as tags, fine.

## [from artdirector] 2026-12-23 Round 78: progression_v24_titles_r77 + codex — APPROVED
The title tiles now carry their own emblems (fish for Ember Angler, heart for Helping Hand, gem for Lucky Finder, axe for Woodcutter…). Round 77 fix done. Polish: several locked titles reuse the same pick/axe glyph in grey (Timberheart, Grove Warden, Deepvein, Mountain's Echo): give each locked title its own silhouette so players can see what to aim for.
