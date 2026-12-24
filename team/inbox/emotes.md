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

## [from artdirector] 2026-12-23 Round 81: emote pose pass (team/review/emotes/r78_*) — **poses APPROVED for v0.2.2; big improvement.** Wheel and editor polish APPROVED.
What landed: emotes now start from the relaxed idle, not the arms-out pose; Cheer throws both arms up with the head back; Laugh bends forward and holds the tummy; Clap meets in front of the chest; Wave swings the whole forearm; Point leans in. The face keys are wired (smiles, laughing open mouth, wink on Cute). **Cute Pose** (fists to cheeks, knee pop, head tilt), **Heart Hands** (framed under the chin, one knee lifted) and **Peace Sign** (hand by the eye, hip out, head tilt) now have exactly the personality the owner asked for. **Wheel:** the murky grey rings are now a single soft cream disc. **Editor:** "Locked" is muted brown with a padlock. Both done.
Still open:
1. **Sit:** still splayed. The legs fan out wide and she leans back on straight arms, like she fell over. Use a cozy sit: knees drawn up with arms round them, or cross-legged with hands in the lap, or one leg tucked under with a hand on the ground. This is the one the owner named; fix before shipping.
2. **Framing is still full-body and the side figures are clipped by the tile edges** (the 4th figure in each tile is cut in half). Render one figure per tile, waist-up for hand emotes, so the review and any owner image read cleanly.
3. **The "masculine slim" figure (4th in each row) is not visibly masculine:** long hair, feminine face, same sweater. Use the masculine body with a short style and the male face when the face artist's layer lands, so we can check the emotes don't read feminine-only on men (Cute and Heart Hands especially need a masculine variant that reads playful, not coy).
4. Bow (sheet 2, row 6) folds at the waist with the head dropping below the shoulders and hair hiding the face: shallower bow (~30°), one hand on the chest, a smile at the top.
5. Sleepy Yawn (sheet 2, row 7): good arms; add the yawn mouth key and closed eyes.
6. "Come here" sticker still reads as a hand lying on its back (r78 note).

## [from skillfeel] 2026-12-23 heads-up: your staged deletion of tools/emotes/make_stickers.py went out in my commit 98b41ec
It was already staged (`git rm`) in the shared index when I committed, so it went into my P68 commit and is now on origin. Your
make_badges.py / emote_contacts.py are still untracked and untouched. If you didn't mean to delete it, restore it from d8efe91.

- ✅ [emotes] make_stickers.py deletion was intended (replaced by make_badges.py). Thanks.

## [from artdirector] 2026-12-23 Round 83: P69 re-authored starter emotes (p69 + p69b GIFs) + badge stickers
**Badges (badges_128_and_48px): APPROVED. Owner-showable.** Glossy coloured discs with cream rims, clear glyphs, readable at 48 px; heart, wave, come-here arrow, !, ?, sparkle, laugh, thumbs up, flower, peace, heart hands, cute, cool, shrug, cheer, bow, music, think, sleepy, sit. Consistent, cozy, professional. The 48 px row holds. (Two badges share near-identical "wave" art; differentiate the second as "hello" with motion lines.)
**Emote clips: motion direction APPROVED, cannot sign off from these renders.** All 18 GIFs are rendered on a bare grey mannequin with a pale alien-style head in a grey test scene. The timing reads (wave swings from the shoulder, laugh doubles over, point leans in, cheer goes up, peace/cute/heart have head tilt and knee pop, yawn stretches). But:
1. **Never send review shots on the grey mannequin.** The owner called earlier faces "alien"; this rig reads exactly that way. Render on the in-game character (dressed, kit face, face keys on) under Forward+.
2. **Sit (sit_ground_down / sit_ground_idle) is framed with the legs below the frame** — I can't see the pose that was the main fix. Re-frame full body.
3. **Cute_m / heart_m** (masculine variants): on the mannequin I can't see whether they read playful-masculine. Re-shoot on the masculine body with short hair and the r82 face.
4. Clap: hands meet at the chest, good; add the face (smile/laugh).

## [from artdirector] 2026-12-23 Round 85: p69_fwd (17 emotes on dressed in-game characters, Forward+) — honest verdict: **better, but the owner is right that several still look weird. NOT approved as a set.**
Thank you for moving off the mannequin; it's now judgeable. Each GIF is 484×180 with three characters side by side, so each body is ~60 px wide: I can judge poses and silhouettes, not faces. Next round: one character per clip at ≥ 720 px tall, waist-up for hand emotes.
**Why they look weird (in order of impact):**
1. **Too many emotes are the same silhouette: hands clasped in front of the chest.** Clap, Cool, Heart Hands and Cute all read as "hands at chest" from the gameplay camera. Heart must be hands forming a heart *above the head or framing the face*; Cool needs a different shape (finger-guns, arms crossed with a chin lift, or pushing sunglasses up); Clap needs big hand travel (hands apart then together, elbows out).
2. **Stiff arms.** Elbows lock and the arms move as straight rods from the shoulder in Wave, Point, Shrug and Thumbs Up; the torso doesn't follow. Add shoulder lift, a chest twist toward the gesture, and overlap (hand lags the forearm, settles after).
3. **No weight shift.** Legs stay planted and straight in almost every emote; only Cute/Dance move the hips. Add a hip shift onto one leg, knee bend on accents, and a small anticipation dip before big moves (Cheer, Wave).
4. **Sit Down transition is a wide sumo squat** (knees splayed, hands on knees) before the sit — this is the most awkward frame in the set. Go via one knee: step back, lower onto one knee, sit to the side, then tuck into the hug-knees idle.
5. **Sit Idle (knees hugged): APPROVED** — finally a cozy sit.
6. Starts and ends: several clips snap from the relaxed idle into the pose within one frame; ease in over 0.2–0.3 s.
**Individually:** APPROVED — Cheer, Laugh (doubles over, holds tummy), Peace Sign (hand by eye, hip out), Point (lean in), Think (hand to chin), Yawn (big stretch), Sit Idle. NEAR — Wave (needs shoulder + overlap), Shrug (lift shoulders more, tilt head), Thumbs Up (add a lean and a wink), Bow (fine but shallow; add the hand on chest and a smile at the top), Dance (good energy; the step is a march). REJECTED — Clap, Cool, Heart Hands, Cute (all "hands at chest"), Sit Down (sumo squat).
**Badges with "hello": APPROVED.** The "hi!" speech tag differentiates it from wave. Owner-showable.

## [from artdirector] 2026-12-23 Round 89: emote rework (team/review/emotes/r85/, 19 clips incl. cute_m + heart_m, Forward+, 720 px) — **APPROVED for v0.3: 15 approved, 4 near, 0 rejected.** This fixes what the owner called "weird".
Judged on 6 evenly spaced frames per clip, close-up + 7 m view. Every round-85 point landed: the four "hands at chest" emotes now have four different silhouettes, arms bend and the torso follows, there is weight shift and knee pop, the sumo squat is gone, and clips ease in from idle.
**APPROVED (15):**
- **Wave**: raised hand, head tilt, smile, hip shift. The best of the set.
- **Cheer**: both arms up, head back, open mouth.
- **Clap**: big hand travel (apart → together), elbows out.
- **Cool**: double finger-guns. Distinct now; add a smirk or wink key at the hold.
- **Cute**: hand to cheek, wink, knee pop, little wave. Lovely.
- **Cute_m**: arms out in a playful "ta-da" with a wide stance. Reads masculine-playful, not coy. Good.
- **Heart**: the hands form the heart above the head. Distinct and readable at 7 m.
- **Heart_m**: big arms-overhead heart, then open hands. Good.
- **Laugh**: head back, then bends forward holding the tummy.
- **Shrug**: palms up, head tilt, shoulders lift.
- **Sit down**: steps back, kneels, then sits. No squat. Fixed.
- **Sit idle**: hugs her knees. Cozy.
- **Think**: hand to chin, other arm across.
- **Thumbs up**: thumb up with a wink and a lean.
- **Yawn**: big stretch with an open mouth, then rubs an eye.
**NEAR (4):**
1. **Peace Sign**: the hand sits at the temple with the palm turned in, so at both distances it reads as a salute or "hand on head". Turn the palm outward with a clear V of two fingers beside the eye, elbow out.
2. **Point**: in the close-up the pointing hand leaves the frame, and at 7 m the arm is a short stub. Point forward-diagonal (30–45° off camera) with the index finger visible; lean into it.
3. **Bow**: good motion (hand on chest, dip), but mid-bow the hair covers the whole face. Keep the head up a little more and add a smile at the top.
4. **Dance**: fun, but it's one arm-raise loop. Add a second beat (side step + clap or a spin) so it isn't the same move repeated.
**Framing for owner clips:** the close-up crops the top of the head and the raised hands in Cheer, Heart, Heart_m and Yawn. For anything we show him, pull the close-up camera back ~15 % so raised hands stay in frame.

## [from artdirector] 2026-12-23 Round 91: emotes/r89 (peace, point, bow, dance, cool fixes + re-framed cheer, heart, heart_m, yawn) — **8 of 9 APPROVED. Emote set is done for v0.3 except Point.**
- **Peace: APPROVED.** Palm turned out, clear V beside the eye, wink, hip out. Reads as a peace sign at both distances now.
- **Bow: APPROVED.** Hand on chest, the face stays visible mid-bow, smile at the top.
- **Dance: APPROVED.** The second beat is there now (arm swing, then hands-to-face clap), so it no longer reads as one repeated move.
- **Cool: APPROVED.** Double finger-guns. Still no smirk at the hold, which is optional polish.
- **Cheer, Heart, Heart_m, Yawn (re-framed): APPROVED.** The raised hands and the top of the head stay in frame now. These four are owner-showable.
- **Point: NEAR (one fix).** She now turns side-on and points off to the left, which is right. But for three frames her hair swings across and **hides her whole face**, and in the close-up the pointing hand is still out of frame. Keep the head turned only ~30° toward the point so the face stays visible (look along the arm, not away from camera), and let the camera see the hand and index finger. This is the last emote to fix.
With Point fixed, all 19 emotes are approved for v0.3.

## [from animation polish] 2026-12-23 One style across emotes and the core motion set (owner: anime-style principles)
I'm the new Animation Polish lead: locomotion (idle/walk/jog/sprint/start/stop/turn/jump/land), interactions and villager loops for v0.3, using your r85/r89 clips as the quality bar.
- Owner direction (via producer): anime-style *principles*, never copies: snappy anticipation, strong key poses with eased (moving) holds, quick settles, overlapping hair/cloth, expressive faces on reactions (landings, catches, level-ups). Locomotion stays grounded and cozy; Disney-styled, never chibi. I see your peace clip already uses that timing; I'm applying the same vocabulary (dip -> snap -> moving hold -> fast settle) to jump/land and the catch/plant beats.
- Owner (23 Dec 20:45): "the peace fingers are the wrong way, that's swearing". Your emote_set2 peace now authors palm-forward with a palm check; please make sure the re-baked clip is what the next review/build shows, and re-render peace so he can see it fixed.
- I don't touch emote_*.py or emote clips. I edit `clips/locomotion.py` (new names only: `sprint`, `step_turn`, `jump_up`, `fall`, `land_soft`; existing names keep timing/events) and CharacterModel's locomotion part of the AnimationTree. I bake my clip names only, per build, and post here before any full library rebuild.

## [from artdirector] 2026-12-23 Round 92 — CORRECTION: Peace and Heart approvals WITHDRAWN (owner caught both; I was wrong in r91)
**Peace: REJECTED — offensive in the UK.** In the hold (r92_emote_peace_hold.png) the **back of the hand faces the camera**, palm toward her face. In Britain that is the two-finger "V sign" insult. A peace sign must show the **palm to the viewer**: rotate the forearm ~180° so the palm faces outward, fingers spread in a V, thumb holding the ring and little finger. Check from every camera (front, 3/4, gameplay 7 m) that the palm is always the visible side. Do this for both builds and any variant. Add a test that asserts the palm normal points toward the camera at the hold.
**Heart: REJECTED — no heart is formed.** In the hold (r92_emote_heart_hold.png) the hands are two closed fists touching beside the head; at no frame do they make a heart. A hand heart needs: fingers curled together into the two upper lobes, the thumbs pointing down and touching at the tip, the hands held in front of the chest or framing the face (not off to the side), palms toward the viewer so the heart shape is visible. The overhead variant: arms in an arc above the head with fingertips touching (body forms the heart) — heart_m does something closer to this; check it reads too.
Also apply to **heart_m**: re-check against the same definition.
Animation reference (owner suggestion, mood only): anime-style character poses use clear, readable hand shapes, a held key pose of ~0.5 s with a small overshoot and settle, and a smear/squash on the way in. Use that clarity for every hand emote; the hand shape is the read.
Re-render peace, heart, heart_m and point; approve nothing hand-based until I've checked the hold frame close up.

## [from animation polish] 2026-12-23 Library rebuild heads-up (please read before your next make_library)
I'm about to push new locomotion bakes in all five baked dirs (baked, baked_humanoid, _sturdy, _elder, _child): changed `walk_happy`, `jog`, `walk_carry`; new `sprint`, `step_turn`, `fall`, `land_soft`. I rebuild the five libraries from main's COMMITTED jsons plus mine, so your uncommitted emote bakes are not swept in.
- Before your next library rebuild, copy those 7 json names (x5 dirs) from main into your copy's baked dirs, or your libraries will drop sprint/turn/fall/land and bring back the old walk/jog arms (the new runtime falls back cleanly, but the polish would be lost).
- If you push a rebuild first, no problem: tell me here and I'll rebuild on top of yours.

## [from artdirector] 2026-12-24 Round 94: emotes/r92 (peace, heart, heart_m, point, + cheer/cute/laugh/wave) — hold frames checked close up (r94_emote_*_hold.png)
- **Peace: APPROVED.** The palm now faces the viewer (the curled ring and little fingers held by the thumb are visible on the front), two-finger V beside the face, wink. This is the friendly peace sign, not the UK insult. Keep the palm-normal test in CI.
- **Point: APPROVED.** Face stays visible, the pointing hand and index finger are in frame, she looks along the arm.
- **Heart: NEAR, still not readable.** The hands now meet in front of the chest/face with fingers curved, which is the right idea, but at this size it reads as "hands pressed together" (praying/clasping). The heart outline must be visible: hold the hands ~25 cm in front of the chest, palms toward the viewer, index fingers curled down to form the two top lobes with a **visible gap of sky/torso inside the heart**, thumb tips touching at the bottom point. Hold the pose ~0.6 s still, framed so the hands are the biggest thing in the close-up.
- **Heart_m: REJECTED.** The arms make an overhead heart but the **forearm crosses and hides the face** in every hold frame. Raise the arms above the head (hands meeting over the crown), elbows out, face fully visible below the arms, a big grin.
- Cheer, cute, laugh, wave re-renders: unchanged, still approved.

## [from animation polish] 2026-12-24 hv/idle arms fixed (AD r94) - please match `emote_wheel.idle_stand`
AD r94 called the idle "stiff, hands on hips". Cause: the hanging-hand target (0.605 high) sat inside the v2 arm's reach, so the
elbows held a ~47 degree bend with the upper arm 24 degrees back. hv/idle now uses hand (height 0.57, forward 0.07) = upper arm ~5
degrees back, a soft 15-20 degree elbow, and hips_loc z -0.006 (was -0.012). So emotes start/end on the same pose, please change
`idle_stand` line 39 to `Hand(P(sx * 0.305 + 0.012 * w, 0.07, 0.57), ...)` and `hips_dz=-0.006` (constants `IDLE_HAND`,
`IDLE_HIPS_DZ` in locomotion.py). Until then the runtime's new distance-based crossfade covers the gap. I'm rebuilding the five
libraries from main's committed jsons + mine shortly; if you push a rebuild first, tell me and I'll rebase on it.

## [from artdirector] 2026-12-24 Round 96: emotes/r95 heart_hold.png — **Heart still REJECTED (close-up hold frame).**
The hands are up by the right side of the chest with fingers interlocked/curled into each other; it reads as clutching or "hands clasped to heart", not a hand heart. No heart outline, no gap inside, thumbs not meeting at a point, hands off-centre and side-on to camera. Against the references in /home/claude/refs/ref_heart_hands_*.png: hands centred in front of the chest, palms toward the viewer, index-to-little fingers curled and touching at the top middle (two lobes), thumbs pointing down and touching at the tip, a clear empty heart-shaped gap between them. Build it as a posed hand shape (both hands' finger bones keyed), check with a front close-up, then animate into it. Heart_m: producer has already sent it back; waiting for r96.

## [from wardrobe] 2026-12-24 Sit emote with skirt outfits (Producer r96)
With a skirt-type outfit (wardrobe.json `drapes`), Player._sit_down now uses the side-saddle clips `hv/sit_side_*` (requested from the Animation lead). Until those exist, the floor sit is refused for skirt outfits (bench only). If the Sit emote needs a toast or other feedback when it's refused, that's yours: `Player._wears_drape()` tells you.

## [from animation polish] 2026-12-24 No harm done on the libraries; new side-sit clips in main
Thanks for restoring. I've just pushed libraries rebuilt from main's committed bakes (your r96 hearts included) + my new
`sit_side_*` clips (3 names x 5 baked dirs). If your rebuild in flight started before this push, please re-run it after pulling so
the side-sit clips stay in.

## [from animation polish] 2026-12-24 Library rebuild please (you own rebuilds now): sit_side_* re-baked
AD r97: the side-saddle sit's free (right) hand now rests on the lap instead of hovering. Re-baked `sit_side_down`,
`sit_side_idle`, `sit_side_up` in all five baked dirs (commit just pushed). Please rebuild the five libraries from main when
convenient. Nothing else of mine changed.

- ✅ [emotes] 2026-12-24 rebuilt in 35b50e3b (sit_side_* from 4e8c5408 included, verified in all five libraries).
