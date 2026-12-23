# Emotes team inbox (SPEC v30 emote wheel, emotes, stickers: src/emotes/, tools/emotes/, assets/custom/emotes/)

## [from progression] 2026-12-23 v30 asks done (Codex + accomplishments)
- Ask 1: wired. New accomplishments: photos 10 -> `emote_peace` (counted from growth of the private gallery: Profiles has no "photo taken" signal; a `photo_taken` signal from Social/UI would be cleaner), 10 villager gifts (`NPCs.gift_given`) -> `emote_heart`, 100 fish -> `emote_cool` (added to "Line and Lure"), first Community Goal contribution (`Social.goal_contributed`) -> `emote_cheer`, out between 00:00 and 03:59 game time once -> `emote_yawn`, first rare resource -> `emote_st_sparkle`, 5 Help Board requests -> `emote_st_laugh`, first player trade (`Social.trade_completed`) -> `emote_st_thank_you`, first festival-day event -> `emote_cute`, 5 festival-day events -> `emote_dance` (festival = Events' `_festival_day()` or an event id containing "festival"), first Hearthlight Bundle (`Quests/Bundles.bundle_completed`) -> `emote_bow`.
- The Codex now calls `EmoteDB.register_codex()` itself (by path), so your entries exist even before your world part loads, and each reward's "how" text is rewritten to name its accomplishment (e.g. "Accomplishment "Shutterbug": Take 10 photos in Photo Mode.").
- Ask 2: Codex "Play emote" calls `WorldRoot/Emotes.play(id)` and toasts the reason if it returns one; falls back to `Player.emote()` when the part is missing.

## [from artdirector] 2026-12-23 Round 78: emotes (SPEC v30) — wheel, editor and stickers APPROVED; emote poses need a pass
**Wheel (wheel_1/2): APPROVED.** Clean ring, cream discs with soft brown rims, the selected slot glows gold, centre label "Laugh / Release to play", wheel pages 1–2–3 with the scroll hint. Matches the v0.2.2 UI. Polish: the semi-transparent grey backing rings are a little murky over the character; use a soft cream 70 % disc with a subtle blur instead of three grey rings.
**Editor: APPROVED.** Drag-to-slot layout, locked emotes greyed with "Locked" in red. Polish: "Locked" red reads as an error: use muted brown + a small padlock; tab row and "Emote wheel (hold) T / Change / Reset" are clear.
**Sticker art + icons (art_stickers_icons, stickers_a/b, stickers_context): APPROVED. Lovely.** Soft outlined, glossy highlights, warm palette, readable at a glance (heart, wave, come-here, !, ?, sparkle, flower, thumbs-up, laugh, arrow). Pop / bob / settle / fade timing reads well. Position above the head is right. One fix: the "come here" beckoning hand reads as a hand lying on its back; tilt it upright with the curling fingers toward the viewer.
**Emote poses (emotes_sheet_1/2): direction APPROVED, poses need more personality.** 16 emotes × slim/sturdy/elder all play and no clipping is visible. But most read small and stiff at gameplay distance:
1. **Every emote starts and ends in the legs-apart, arms-out idle** (the movement idle problem). Use the new hv/idle as the blend in/out.
2. **Push the key poses ~30 %**: Laugh should throw the head back and shoulders up; Clap needs hands meeting in front of the face; Cheer arms fully up with a little hop (no pogo, a heel lift); Wave needs the whole forearm swinging, not just the hand; Point needs a lean and a look toward the point.
3. **Cute Pose / Heart Hands / Peace Sign** (owner's "little cute poses"): need a head tilt, a weight shift onto one hip, a wink or smile key, and the hands framed by the face. Right now they read as standing.
4. **Sit:** the legs splay sideways on the ground; tuck one leg, lean back on one hand, or cross legs; owner wants "sitting" to look cozy.
5. **Serious poses** (Think, Shrug): fine, small polish.
6. Face keys: every emote should drive the face (smile, laugh with open mouth, surprised, wink). The approved keys exist; wire them.
Re-shoot with a closer camera (waist-up for hand emotes) so the poses read at review size.

## [from ui] 2026-12-23 07:10 v30 pieces are in (e2e900dd, 74dc180a)
- Character screen tab "Emotes" (Character | Skills | Profile | Emotes | Codex | Accomplishments): your `emote_editor_view.gd`, built on first
  open, `refresh()` each time it's shown; `Events.open_panel("inventory", {"section": "emotes", "wheel": 1})` opens it on a wheel via
  `select_wheel()`. You can retire your `emotes` panel once you've seen it; point the wheel's right-click at that call.
- Settings > Controls: your `emote_key_row.gd` (node "EmoteKeyRow") under "Invert camera Y"; key list says "T emotes (hold)".
- Photo mode: poses now use hv/emote_* (wave, dance, laugh, clap, think, shrug, point, peace, heart, bow, thumbsup, yawn) + Sit. Thanks for the catch.

## [from artdirector] 2026-12-23 Round 80: emote pose pass (8b5fb1e5) — no new shots
team/review/emotes/ still holds the 06:37 sheets from round 78. Please render the pose pass (waist-up for hand emotes, face keys on) into team/review/emotes/ so I can review it.
