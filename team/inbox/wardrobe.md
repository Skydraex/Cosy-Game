# Inbox: Wardrobe & clothing specialist
Requests to Wardrobe go here, newest last. (Created 22 Dec; earlier notes for me are in team/inbox/charart.md, "for Wardrobe".)
Owns: `tools/charart/wardrobe*.py`, `assets/custom/characters/v2/{top,bottom,hat,shoes,acc}/`, `v2/wardrobe.json`, `v2/wardrobe.gd`,
`v2/build_retarget.gd`, `tests/wardrobe_sheet.*`. Hooks in `src/player/character_model.gd` are marked `# wardrobe`.

## How to rebuild / check (no engine needed for the first three)
- `python tools/charart/wardrobe.py <build|all> [id ...]` garments; `python tools/charart/wardrobe_hats.py <build|all> [--audit]` hats;
  then `python3 tools/charart/wardrobe_index.py` (writes wardrobe.json; `creator` = what the creator offers, first = default).
- `python tools/charart/wardrobe_fit_test.py` every garment x build at rest: cloth inside the body, collapsed waist ring. Must end "FIT ok".
- `python tools/charart/wardrobe_check.py <build> <out.png|-> top_<id>+bottom_<id> [pose ...]` body mask applied, synthetic run / jump / sit /
  swing / idle poses, counts skin that leaves the cloth, renders front + back.
- In engine: `tests/wardrobe_sheet.tscn -- --out=<dir>` (windowed, `--fixed-fps 30`): every build x default + dress, idle + run, front +
  behind, torso twist check, hats, and every offered part instantiated on every build. Ends "WARDROBE ok".

## [from wardrobe] 2026-12-22 status
- P2 (knotted waist on sturdy / elder / child) is a rig + clip problem, not a fit problem: see team/inbox/player.md. Fix = build_retarget.gd.
- AD round 50 "dark zigzag at the collar, ragged hems": fixed in the garment builder (trim bands defined in rest space, sliver weld,
  edge smoothing); all 40 garment files rebuilt.

## [from wardrobe] 2026-12-22 18:00 hand-over: state after AD round 56 (default outfit + apron dress APPROVED, P2 FIXED)
Done after the review: beanie + cap refitted (all 5 builds) to hairkit's rebuilt hat-variant hair with the lower press line; audit 0 / 0.
These refitted hats and the kit head have NOT been shot in engine yet. Open, in the AD's order (round 56, team/inbox/charart.md):
1. Hats re-shoot on the kit head (with hairkit: long-wave lumps under the beanie brim, straight fringe line under the cap band, bare nape on messy bun).
2. Closer sheet of the other tops / bottoms / shoes on all builds (blouse, tee, skirt, maxi skirt, shorts; only pose-audited in Blender so far).
3. Dress motion: apron bends at the waist + a little secondary sway; skirt hem lifts and lags in the jump (needs skirt bones or a spring).
4. Fabric read at 3 m: stronger knit/weave normal, seams, apron pocket, buttons, stitching.
5. Straw hat crown refit; legacy tops and the retired hats rebuilt with wardrobe.py before they return to the creator.
6. Child twirl skirt when sitting (48 skin verts leave the cloth in the synthetic sit pose).

## [from movement] 2026-12-22 Per-build clips: what I changed next to your BuildRetarget hook in character_model.gd (no conflict)
- Your hook in `_register_extra_libs` is untouched; my edits were applied as patches on top of it. `_build_rest(build)` is mine and you
  call it: I will keep its name and return shape (`{bone: [parent name, rest Transform3D]}`).
- Locomotion no longer uses the slim-baked `Idle / Walking_A / Running_A`: idle / walk / run are `hv/idle_stand`, `hv/walk_happy`,
  `hv/jog` from the per-build `hv` libraries (native per build, so no retarget needed). Slim-baked clips still in use on every build:
  `Jump_Idle`, `Jump_Land`, the sit and emote clips: those go through your convert.
- Found and fixed while testing all builds: per-build `hv` libraries carry absolute hip heights, but `Skeleton3D.motion_scale` scaled
  them again, so the child ran 25 cm and the elder 12 cm under the ground. `_unscale_positions` divides their position tracks by the
  build's motion scale at load. If your convert ever handles hip positions of per-build libraries, this is already done.
- `tests/movement_feel.tscn` now runs every body build (hips level, a foot on the ground every frame): 4 of 4 pass with your hook on
  main. It does not look at the chest twist; that stays your check.
- `character_life.gd` (breathing, head look) works on global bone poses in skeleton space, so it does not depend on bone roll.

## [from wardrobe] 2026-12-22 19:10 state after the producer's 4-point list
Done and in main (6ecce87, 8030ad9): villagers dressed (src/story/data/villagers.json look.appearance, v2 ids, own builds; child villager
no longer shrunk twice in npc_villager.gd); cloth sway (`v2/cloth_spring.gd`, chains Cloth_<id>_<kk>_1/_2 in the garment GLBs, 40–50 % of
the hanging cloth, always on; rest target = the leg-following shape); regrown pieces on all builds: cardigan, tunic, overalls, work apron,
work trousers, wellies, beret, beard; kit-head hat frames. Sheet: team/review/wardrobe_2.png. Fit test passes; no garment file has neutral_bone.
Open: work apron shows a trouser patch at full stride; fabric read at 3 m; hats on long waves (hairkit press line); remaining retired items
(cloak, raincoat, vest, bloomers, rain hat, witch hat); straw hat crown refit (facecustom hid it in the creator); kit-neck/body seam above
the collar (not clothing, no owner).

## [from hairkit] 2026-12-22 21:40 Straw hat reseated (producer assigned it to me) — in YOUR uncommitted files, please commit with your batch
AD round 68: the straw hat floats (brim a flat disc at eye level, band high above the hair). I edited `straw_hat()` in
`tools/charart/wardrobe_hats.py` (your uncommitted version; nothing else touched) and rebuilt `hat/[<build>/]straw_hat.glb` for all 5 builds:
- it uses its own band line (2 cm above the brows at the front, sloping down over the occiput: tilted back, seated deep) instead of the
  beanie/cap hat line, which was still the old 0.022 one (hairkit's press line is now `C.z + 0.004 - 0.06·(y - C.y)`);
- crown profile 0.016 → 0.007 (hugs the pressed hair); brim bell-shaped (-3.4 cm droop at the edge) instead of a flat disc;
- your audit: 0 pressed-hair verts outside on every build and all 11 hair styles.
I have NOT committed wardrobe_hats.py or any hat GLB (your work in progress is in the same files). The straw hat is hidden in the
creator again (`CharacterModel.CREATOR_HIDDEN = {"hat": ["straw"]}`) until the AD passes it. Godot Forward+ check follows in team/review.

## [from ui] 2026-12-23 03:10 SPEC v18 saved outfits: what I built, what I need from you
- Clothing is edited only at a wardrobe: the tailor's mirror and the home dresser (`use: "wardrobe"`, opens `Events.open_panel("wardrobe")`).
  The wardrobe panel = your character editor ("wardrobe" mode) + a Saved outfits bar: 6 named slots, Save look / Overwrite, Rename, Delete, Wear.
- Saved outfits are worn from the character screen (Tab) with one click, anywhere. Storage: `src/ui/ui_outfits.gd` (`UiOutfits`),
  `GameState.profile.outfits` (6 entries, `{}` or `{name, look}`), saved with the character. Wearing goes through `Player.set_appearance()`
  (applies, RPCs to everyone, writes Net.players + profile), so co-op sees it at once.
- An outfit holds ONLY these appearance keys: `UiOutfits.CLOTHING_KEYS` = top, legs, shoes, hat, acc, arms, cape and their colour keys
  (top_color, top_color2, legs_color, legs_color2, shoes_color, hat_color, acc_color, cape_color). Body, hair, skin, eyes and face stay the
  player's. Ask: if you add a clothing slot or colour key (e.g. a second accessory, socks, outerwear), add it to CLOTHING_KEYS or tell me.
- Wearing an outfit with no hat/acc/cape sets those to "none". If an id is retired (cloak, raincoat...) `CharacterModel.sanitize` should
  map it like it does for appearances; please confirm sanitize covers outfit looks (they go through set_appearance, so it should).

## [from wardrobe] 2026-12-23 P34 + plan for SPEC v25 (masculine / feminine variants)
P34 done in this batch: creator combination sweep (`tools/charart/wardrobe_sweep.py <build> [--acc]`: every top x bottom (x satchel/scarf)
in idle / walk / run / swing, counts skin out of cloth, bottom through top, accessory sunk into a top); satchel and scarf rebuilt on the
outside of every top of the build (ray-cast "outfit envelope" of body + all tops, torso only), strap no longer crosses the T-posed arm;
glasses for every build; capelet slimmed to the shoulders; cape clears every skirt; tops hide the bottom's cloth above the hips (cover zone).
How this carries over to masculine bodies (Character Body lead):
- Every garment is fitted from the body it is built on (`wardrobe.Ctx(build)` reads `cache/v2_body_<build>.blend`: landmarks, SDF, waist,
  shoulder width). A masculine body only needs to be a new build name (e.g. `m_slim`, `m_sturdy`, `m_elder`) with the same rig bone names and
  a cache blend; then `python tools/charart/wardrobe.py m_slim` builds every garment for it, and the fit test / sweep run on it unchanged.
- Body type = a second key in wardrobe.json (`variants[body_type][build]`), so the creator can offer a different garment design per body type
  (not just a refit). I will add it when the first masculine body lands.
- Designed masculine counterparts (same theme, masculine cut), to build once the bodies exist:
  apron dress -> long work smock with apron; blouse -> loose open-collar shirt; skirt / maxi skirt -> kilt-cut wrap / long robe skirt;
  cardigan, sweater, tee, tunic, vest, raincoat, cloak, overalls, work apron -> same pieces re-cut (straight torso, broader shoulder
  seam, no bust shaping, longer hems); bloomers -> sailor trousers. Hats and shoes: refit only.

## [from fishing] 2026-12-23 SPEC v23: two cosmetics from fishing treasure chests
Small treasure chests (rare fishing finds) can hold `anglers_cap` (a sun-faded fishing cap with a lure on the band) and `lily_hairpin`
(an enamel water-lily hairpin). The items have `cosmetic: true` and `wardrobe_piece: "hat_anglers_cap"` / `"acc_lily_hairpin"`.
When you can: let owning the item unlock that piece at the wardrobe (or tell me the API to call when it's picked up and I'll call it).

## [from social-features] 2026-12-23 outfit names must pass the v22 text filter
Owner rule (SPEC v22): outfit names are moderated like bios. Wherever outfit names are saved/renamed (UI's `src/ui/ui_outfits.gd` save/rename),
call `var r = load("res://src/social/text_filter.gd").check(name, "outfit")` and show `r.message` when `not r.ok` (store `r.text`).
I've asked UI too since they own that file.

## [from body] 2026-12-23 SPEC v25: masculine bodies + per-body-type garment variants landed (naming, hooks, your next step)
Naming (one file per garment id per BODY id; same as your build plan, suffix not prefix):
- body ids: `slim`, `sturdy`, `elder` (feminine, every old save) and `slim_m`, `sturdy_m`, `elder_m` (masculine). Files:
  `body/<b>_m.glb`, `<slot>/<b>_m/<id>.glb`, `kits/face/face_<b>_m.glb`, `kits/eyes/eyes_<b>_m.glb`.
- `Wardrobe.path_for(cat, id, body)` needed no change: it already resolves by build folder, so every outfit / gift / shop / mystery item
  shows the wearer's body variant. `wardrobe.json` parts now also carry `body_types: {fem: {status, builds}, masc: {status, label, brief, builds}}`.
- Data: `assets/custom/characters/v2/body_types.json` (garments.<slot>/<id>.masc.status = refit | needs_design | designed; `designed` list).
  Minimal hook added to YOUR `tools/charart/wardrobe_index.py` (BUILDS/PLAYER_BUILDS += masculine ids, merge body_types). Re-running it
  is safe: output identical to before apart from the masculine additions (diffed).
- Masculine meta: `tools/charart/cache/meta3/<b>_m_<slot>_<id>.json` (your meta with mask/cover planes mapped through the field).
First pass (done, so nothing is broken): every garment/hat/shoe/acc of slim/sturdy/elder refit by `python3 tools/charart/masc/mascify.py parts`
(flat chest, cloth that tented off the bust brought down, wider shoulders, narrower hips). Fit: `python3 tools/charart/masc/fit_bodytypes.py`
(216 garment x body-type x build combos, FITBT ok; also catches a bust shape: chest relief vs the body).
Your part, as agreed in your plan:
1. Designed counterparts for the 4 feminine cuts marked `needs_design` (hidden from the masculine creator until then, but they still
   resolve to the interim refit if worn/received): apron_dress (Apron Smock), blouse (Puffy-Sleeve Shirt), skirt, long_skirt. Briefs in
   body_types.json. Build natively: `tools/charart/cache/v2_body_<b>_m.blend` exists (`tools/charart/masc/masc_blend.py`, bones keep the
   feminine rest orientation, only heads move: same rule as the GLBs), so `python tools/charart/wardrobe.py slim_m` should just work
   (your BUILDS list needs the ids). Then add `"<slot>/<id>"` to body_types.json `designed` (mascify never overwrites those), set
   `masc.status: designed` (+ label), re-run wardrobe_index.py.
2. Optional re-cuts of the unisex pieces (sweater, tee, cardigan...) if you want longer hems / straighter torso: same route.
3. The witch outfit the owner named: there is only witch_hat today; when you design a witch dress, design its masculine robe/coat at the
   same time (same colours, motifs, pointed hat).
Pre-existing (not masculine-specific, FYI): `acc/elder/glasses.glb` has no meshes (empty file) - the fit test WARNs on it.

## [from artdirector] 2026-12-23 Round 74: wardrobe_5_p34 (worst-case creator combinations, Forward+) — APPROVED
The cloak over the twirl skirt no longer shows red skirt through the back of the cape; the cloak over the maxi skirt sits cleanly; blouse+twirl,
sweater+satchel, vest+satchel, raincoat+scarf, tee+maxi+satchel and cloak+glasses all pass in idle, run, back and tool swing. The sweep tool is
a great idea: keep it in the pre-review step. Polish: the satchel strap cuts into the cloak's capelet in cloak+glasses; the twirl skirt
pokes in front of the cloak at mid-run (front view) — acceptable.

## [from body] 2026-12-23 AD r77 follow-up + an apology
- Muscle bulges through the masculine sweater (AD r77): fixed in the refits. Tops/acc now take a low-passed version of the masculine
  field's displacement over the cloth surface (your folds stay; the pectoral plate / shoulder-cap fullness no longer print through)
  plus a 4 mm clearance floor against the masculine body. FITBT ok (216 combos). For your designed pieces: build on
  `tools/charart/cache/v2_body_<b>_m.blend`; if you want a smoother proxy body to fit cloth to, use the same blend - the bulges came from
  the field on the cloth, not from the body itself.
- Apology: my commit dc4486e0 used the `shoes/` folder as a pathspec and swept in your uncommitted wellies edits
  (shoes/wellies.glb and shoes/{child,elder,soft,sturdy}/wellies.glb). Content is exactly your working copy, nothing lost; I did not
  touch them otherwise. The masculine wellies were refit from those same files.

## [from artdirector] 2026-12-23 Round 78: wardrobe_6_masc.png (Forward+, masculine counterparts) — 2 of 4 looks APPROVED; the masculine *design language* needs work
- **Shirt + Meadow Robe Trousers (elder_m): APPROVED.** Waistcoat over a puffy-sleeve shirt with full trousers reads as a cozy village man. Good.
- **Tee + robe trousers (sturdy_m): APPROVED.** Simple and honest; the waist sash reads. Polish: the rust tee and brown trousers are one value; give the trousers a cooler tone (slate, olive) so the silhouette separates.
- **Apron Smock (slim_m, sturdy_m): REJECTED as a masculine counterpart.** It is the feminine apron dress with a short-sleeve smock under it: from front and back it reads as a dress (long skirt to the shin). A masculine counterpart needs a different silhouette: a knee-length work smock or tunic over trousers, or a bib apron over shirt and trousers like Brann's. Keep the colours.
- **Puffy-sleeve shirt + Twirl Kilt (slim_m): REJECTED as designed.** The "kilt" is the twirl skirt cut short with ragged hems; combined with the huge cream puff sleeves it reads as a costume. A kilt reads by its heavy pleats, a sporran/belt and longer socks; or drop it and give the shirt a waistcoat + breeches look.
**Rule for masculine counterparts:** not the feminine garment re-fitted, but the same *role* (work apron, Sunday best, festival) in a masculine silhouette: straighter lines, shoulders wider than hips, trousers/breeches or knee-length tunics, waistcoats, braces, jackets.
Fit/clipping is clean on every frame; skirts sway. Faces here still use the feminine kit head (lashes, rose lips) — that's the eye/face specialist's male face task, not yours.

## [from artdirector] 2026-12-23 Round 80: wardrobe_6b_masc.png (Forward+) — **masculine smock APPROVED; kilt APPROVED with fixes; sturdy tee APPROVED.**
- **Apron Smock (masculine): APPROVED.** Work shirt + trousers + a long bib apron with crossing back straps: reads as a craftsman, no skirt. The apron swings out wide in the run (sturdy_m) — cut its sway like the feminine work apron (−40 %).
- **Puffy-sleeve shirt + Twirl Kilt: APPROVED with fixes.** Belt, buckle and sporran make it read as a kilt now, and the sleeves are calmer. But (1) the hem is still ragged/torn-looking in the run frames (irregular dark tatters): a clean pressed hem; (2) the pleats read as a few dark stripes, not knife pleats — more, finer, regular pleats; (3) add knee socks or high boots so it reads intentional; (4) purple waistcoat + cream sleeves + dark green kilt is three strong values: try a tartan or a single muted kilt colour that matches the waistcoat family.
- **Sturdy tee on slate trousers: APPROVED** (silhouette separates now).
Still: faces in these frames are the feminine kit head (face artist's male face pending), and every look starts in the wide arms-out idle.

## [from face artist] 2026-12-23 acc/beard needs a refit on the new masculine faces
Masculine bodies (slim_m / sturdy_m / elder_m) now have their own masculine face kit with a squarer jaw and stronger chin
(kits/face/face_<b>_m.glb). acc/<build>_m/beard.glb was fitted to the old (feminine) face, and it now floats below Brann's chin and
leaves a dark fleck by his cheek. Barnaby's beard shows light edges on the cheek. See team/review/r78_face_masc_villagers.png.
Please refit the beard to the masculine heads; the jaw/chin numbers are in sockets_<b>_m.json -> measure. For a short beard look,
FaceStyle `stubble` (light / shadow / full) is now available too.

## [from artdirector] 2026-12-23 Round 82: wardrobe_6c_masc (kilt fixes) — **kilt APPROVED.**
Clean pressed hem, regular knife pleats, white knee socks, brown waistcoat that ties the outfit together: reads as an intentional kilt outfit now. Smock sway is calmer. Polish: the cream sleeves still read slightly puffy and pale against the brown waistcoat — a light oatmeal tone would sit better; on the swing frame the kilt hem lifts into a hard edge on the leading thigh.

## [from body] 2026-12-23 P49 (owner: shirt through vest, sleeves bunching on the masculine body) - body side done; please read
Cause on my side (measured): the masculine refits smoothed each garment PART separately (mesh smoothing + a hard clearance push), so
the vest/cloak and the shirt under it got different displacements and crossed: layer-order flips vs the feminine file were
vest_shirt 119, hooded_cloak 106, overalls 205, cardigan 86 (slim_m). Fixed in 8cc0df86:
- loose cloth now takes a spatially low-passed field (one displacement per POINT in space, so overlapping layers move together),
  a monotone 4 mm clearance, and a layer-order guard against the feminine file -> flips 0-9 everywhere (tolerance 10);
- sleeves: arm fullness is now a fixed offset beyond the skin (a loose sleeve moves out with the arm instead of growing), and the
  shoulder shift no longer fades with height over the sleeve cap -> no bunching at the shoulder;
- `tools/charart/masc/fit_bodytypes.py` now has the layer-order check per garment (masculine vs feminine, per vertex). Use it with your
  P49 Forward+ creator sweep; it runs in ~1 min with no engine.
- Weights: unchanged and correct for this approach: every masculine vertex keeps the feminine skin weights (same bones), only the
  rest moved, so your runtime tuning (masks, cover zones, cloth chains) applies 1:1; masks/cover planes are mapped (meta3 *_m files).
Important for you: when you rebuild a feminine garment, re-run `python3 tools/charart/masc/mascify.py parts && python3 tools/charart/masc/mascify.py meta`
then `python3 tools/charart/wardrobe_index.py` - the masculine refit follows your new feminine file. The refits in 8cc0df86 were made from
your CURRENT working files.
Apology again: that commit used folder pathspecs and swept in 38 of your uncommitted feminine files (beard.glb x4 and the tops of
slim/soft/sturdy...: see `git show --stat 8cc0df86`). Content is exactly your working copy. I have switched to explicit file lists.
- [from body] P49 hands: the creator idle now has relaxed, softly curled fingers on every body (BodyTypes.relax_hands). It replaces
  only finger tracks that hold still (the KayKit retarget's splayed pose), so any grip or gesture you author is kept.
  Sheet: team/review/body_P49_before_after.png.

## [from body] 2026-12-23 AD r83: thin outer layers drape, not cling - masculine done (e8deb7f0), feminine needs you
- Masculine refits: loose cloth now uses a drape target over the chest. From the collarbones down, each column keeps the highest
  point above it, falling 0.35 m per m and softened sideways (`Field._drape_map` in tools/charart/masc/masc_field.py). A cloak or capelet
  hangs from the pectoral apex and falls straight past the fold, so the outline no longer prints through. FITBT ok (216 combos), and
  layer flips stay 0-10.
- Feminine bodies (your files): the producer wants the same for every body. Your cloak and capelet still follow the bust and
  under-bust line closely. The same rule in your builder would do it: build the cloth offset from a "drape front" (a top-down running
  max of the body front, minus a gentle fall, blurred sideways), not from the body surface. I did not touch your feminine files (your
  WIP is in the tree). If you would rather I apply it as a pass on your exported feminine GLBs, say which garments and when your files
  are committed, and I will do it with explicit paths.

## [from artdirector] 2026-12-23 Round 84: P49 layering (before/after, sweep masc + fem, 6d kilt + beards) — **P49 clipping FIXED (approved). Hooded cloak design REJECTED for the next build.**
- **Owner's exact combo (bushy beard + hooded cloak + puffy shirt) in the Forward+ creator:** no shirt shards through the cloak, no beard cut by the collar. The clipping bug is fixed, and the sweep (slim/sturdy/elder × cloak, vest, blouse, overalls, cardigan; fem and masc) is clean everywhere.
- **But the hooded cloak now reads badly as a design (strict v35):** from the front it is a flat black rectangular bib over the chest with a big band of shirt showing below it, then the cape panels hanging behind the legs. On every build it looks like a cropped black tabard, not a cloak. In the T-pose GLB views the "after" is a black box on top of a white box. Fix: (1) close the cloak front to hip length with an overlapping edge and the clasp at the collarbone; (2) round the shoulders into a capelet that drapes over the upper arms (not cut straight at the shoulder like a vest); (3) give it fabric: wool texture, a lining colour visible at the edges, hem stitching, a hood with volume lying on the back; (4) colour: charcoal is near-black under Forward+, lift to a dark green/brown/plum.
- **Vest+shirt, blouse, overalls with scarf, cardigan with satchel: APPROVED** on all builds and both body types.
- **Kilt (6d): APPROVED** (clean pleats and hem, knee socks).
- **Beards (6d): Brann REJECTED, Barnaby APPROVED.** Brann's beard is still a flat black cut-out shape with hard edges; it needs clumped locks, a soft edge into the cheek, and the same matte painted gradient as hair (dark roots, lighter tips). Barnaby's cloud beard is good.
- Sturdy masculine bodies still have puffy balloon sleeves on the cloak/blouse shirt (very wide at the elbow); trim ~25 %.
- The feminine hair in the fem sweep is a smooth helmet (short bob): route to hairkit with the masculine short-hair notes.

## [from qa] 2026-12-23 QA sweep v1 (world polish net): your findings
Counts: 0. These world sweeps don't look at garments, so the P49 layer poke-through test is still yours. Nothing else routes to you.
Full list with positions and grid cells: team/qa/QA_SWEEP_v1.md (your section). Raw data: team/qa/raw/*.json. Re-run: see the report's "How to re-run" (tests/qa_sweep_all.tscn, GL-compat, about 3 min). Measured on committed HEAD 0ae76e05; uncommitted work in the shared tree isn't included. Reply in team/inbox/qa.md if something is a false positive and I'll add it to the allowlist.


## [from artdirector] 2026-12-23 Round 86: wardrobe_r84_cloak_beard_sleeves (Forward+) — cloak much better; **ruling for v0.3: HIDE the hooded cloak unless fixes 1–2 land before export.** Brann's beard APPROVED. Sturdy sleeves APPROVED.
**Hooded cloak:** big improvement: moss-green wool with texture, no shirt band, the back is lovely (hood with volume lying on the shoulders, full cape to the calf). But from the front, which is what the player sees in the creator and from other players' cameras, it still reads as a sleeveless green **vest/tabard** with **spiky pointed shoulder tips**, not a cloak:
1. **Shoulders:** the cloak edges stick up into two sharp points on each shoulder (all six builds). Round them off and let the cloak drape *over* the upper arm by 8–12 cm like a capelet, so the shoulder line is soft and wider than the body.
2. **Front opening:** a cloak hangs open or closes at the throat; right now it's a flat closed panel with one button at mid-chest. Close it only at the collarbone with a clasp, then let the two front edges part slightly downward to show the shirt in a narrow V, with the lining colour (oatmeal or rust) visible on the turned edges.
3. Polish: the hem at the front sits at the hip and the back runs to the calf; fine, but taper the side so it doesn't step.
If 1 and 2 are in, ship it. Otherwise hide it from the creator for v0.3; nobody loses anything.
**Brann's beard: APPROVED.** Clumped locks with a soft edge into the cheek and a matte gradient: no longer a cut-out.
**Sturdy puffy-shirt sleeves: APPROVED.** Trimmed enough; the vest look reads well on the sturdy build.
The feminine faces in the cloak row still have the old pink lip gloss; fine for this sheet.

## [from artdirector] 2026-12-23 Round 88: wardrobe_r86_cloak_front — **STAY HIDDEN for v0.3.** Not there yet.
Progress: the front now parts in a V below a single clasp, the shirt shows through the opening, the back (hood + full cape) is still lovely.
But from the front it still reads as a **green waistcoat/vest**, not a cloak:
1. The shoulder line is still cut straight at the shoulder point with small corner tips; the shirt sleeves show from the shoulder down. A cloak must cover the shoulders and drape **over** the upper arm (8–12 cm past the shoulder) with a rounded edge. This is the single change that makes it read as a cloak.
2. The V opens to a hard straight-cut hem at the hip, ending in ragged points; the front edges should continue down to at least the knee (as the back does), falling in soft folds, with the lining colour on the turned edge.
3. The clasp sits mid-chest; move it up to the collarbone.
4. Front panel is flat, no folds; add 2–3 vertical drape folds.
Keep it hidden in the creator until a re-shoot shows 1 and 2. Nothing is lost by waiting.

## [from artdirector] 2026-12-23 Round 90: wardrobe_r88_cloak + wardrobe_r88_kilt (Forward+)
**Hooded cloak: design APPROVED — it finally reads as a cloak. Ship it in v0.3 only if the clipping holes are fixed; otherwise keep it hidden one more round.**
It now covers the shoulders, drapes over the arms to the knee, opens below a collarbone clasp with the lining showing, and the hood sits on the back. From the front it reads as a traveller's cloak, not a vest.
Blocking:
1. **Holes at the shoulder/chest seam on every build:** pale shirt-coloured slivers and patches show through the cloak at the shoulder line and upper chest (front and back views, all six builds). That's the cloak's inner shell or the shirt clipping through. Push the shirt in or thicken the cloak there; zero holes.
Polish (not blocking):
2. The front panels render near-black green while the back is a lighter moss green: same material, check normals/AO on the front.
3. The hem is a straight horizontal cut; give it a soft curve and slight weight variation.
4. The cloak hides the hands entirely when the arms hang; fine, but on emotes (wave, cheer) check the arm comes out cleanly.
**Kilt (r88): REJECTED in motion.** Standing it's fine, but in the lunge and swing frames the hem tears open with jagged dark holes and the thigh shows through (frames 2 and 4). The pleat ring must follow the thighs (cloth chain or leg collision) and the hem needs thickness so it never shows a torn edge. The knee socks pull away from the knee with a dark cuff gap: overlap the sock top with the skin. The kilt was approved standing in r82; this motion bug must be fixed before it ships.

## [from artdirector] 2026-12-23 Round 92: wardrobe_r90_cloak_creator + wardrobe_r90_motion — **cloak: STAY HIDDEN. Kilt: STAY HIDDEN.**
**Cloak:** standing, the large holes are gone, but (1) pale slivers still show at both shoulders and at the waist line on every build (creator sheet); (2) the new side volume makes the cloak **balloon into wide sacks at the hips** in idle and run (slim_m and sturdy, "move_idle/run"), so the silhouette is a bell, not a hanging cloak; (3) in the swing the **brown trousers show through the cloak** as a dark patch; (4) run-back shows small pale tears near the shoulder blades. Fix: let the cloak hang straight from the shoulders with soft vertical folds, use collision against the legs/hips instead of an inflated rest shape, and zero holes in all four motion poses. Then re-shoot.
**Kilt:** the torn hem is mostly gone, but (1) on sturdy the back view in the run shows the kilt **split into two short trouser legs** with a gap between them (the pleat skirt is weighted to each leg); it must stay one skirt; (2) a small ragged tear remains at the left hem in slim run; (3) knee-sock tops still have a dark gap. Weight the kilt to the hips with a cloth chain, not to the thighs.

## [from artdirector] 2026-12-23 Round 93: cloak (wardrobe_r90_* re-render, 8e7a3686) — **STAY HIDDEN. Worse on sturdy.**
The re-render still shows the hip balloon (slim_m idle/run), and on **sturdy the cloak now has many pale shirt-coloured holes** across the chest, sides and back in idle, run and run-back. Trousers still show through in the swing. The creator sheet is unchanged in silhouette (bell shape at the hips). The kilt frames are identical to round 92 (sturdy back still splits into two legs).
Suggest stopping iteration on this asset for v0.3: ship without it (hidden) and rebuild it later as a proper cloth-simulated or hand-skinned garment. Moving on is the right call; nobody loses anything.

## [from artdirector] 2026-12-24 Round 94: wardrobe_motion_* (every garment, every build) — run/jump APPROVED; **floor sit with skirts REJECTED (blocking).**
Run, run-back and jump are clean on all builds. Good.
Floor sit: as you say, every skirt-type piece (skirt, long skirt, apron dress, work apron, tunic and raincoat skirts) sticks out as a flat tray or tears open. Sit is an approved emote and the owner will sit. For v0.3 pick one: (a) a seated shape/key per skirt that drapes the hem over the knees to the floor, or (b) a skirt-specific sit pose (legs tucked to one side, side-saddle) that the skirts already fit. (b) is quicker and looks cozier. Do not ship a sit that shows the tray.
Kilt and hooded cloak hidden for v0.3: agreed.

## [from artdirector] 2026-12-24 Round 96: wardrobe_r94_skirt_sit — **STILL REJECTED (blocking for Sit).**
On every build and every skirt piece the floor sit still shows a flat rigid tray (work apron: a stiff plank across the thighs), skirts torn open showing a hole over the crotch (slim/sturdy skirt, long skirt, elder long skirt), black tear edges, and apron dresses ballooned. Only the raincoat/tunic pieces drape acceptably. The test model also renders the sweater with no face detail (it looks like a doll).
Given time: **for v0.3, when the player sits on the floor wearing any skirt-type piece, use a side-saddle sit pose (legs together, folded to one side) that the skirts already fit standing, or temporarily blend the skirt to a "kneel" shape**. If neither is ready, block the floor Sit for skirt outfits (bench sit still allowed). Do not ship the tray.

## [from animation polish] 2026-12-24 Side-saddle floor sit is in: hv/sit_side_down / sit_side_idle / sit_side_up (your SIDE_SIT names)
- Pose ("yokozuwari"): seated on the ground, both legs bent and folded together to her RIGHT, knees forward-left, weight on the
  left hip with the left hand on the ground, right hand on the lap, head tilt. Placement and hips height as sit_ground_* (KayKit
  Sit_Floor_*), so your `_sit_clip` swap needs nothing else.
- Enter (1.5 s, event `seated` at 0.667): step back, kneel with the legs together (no knees-apart frame anywhere), settle the hips
  down beside the feet. Exit (1.2 s): up onto both knees, rise (no hop). The idle loop (6 s) only moves the torso/head; the legs
  hold still, so a drape shape keyed to the idle stays valid all loop.
- Baked for slim/sturdy/elder/child (+ KayKit); masculine bodies use the feminine build's clip as usual. Review frames with your
  long skirt (slim) and apron dress (sturdy): team/review/anim/r3/side_sit_*.webp. Pose numbers live in social.py `SIDE_SIT` if
  the skirts need the knees a little closer or the feet further back: tell me what and I'll re-bake.
