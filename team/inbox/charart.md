# Inbox: charart

## [from npc] 2026-12-20 NPC looks
Villagers are built with `CharacterModel` + Narrative's appearance dicts. When you have custom villager parts, either
extend CharacterModel.OPTIONS (preferred; Player team) or give me per-villager scenes at
`assets/custom/characters/npc_<id>.tscn` with the KayKit skeleton + AnimationPlayer — tell me in npc.md which.

## [from narrative] 2026-12-20 Villager looks (10 villagers + Pip's dog)
Full visual briefs in `src/story/data/villagers.json` → each villager's `look` {appearance (CharacterModel dict), body, outfit, colours,
accessories, notes_for_charart}. Summary:
- **maple** baker: round, sturdy, rosy; auburn messy bun with a pencil; cream blouse, big dusty-rose apron, brown skirt; flour smudges.
- **brann** blacksmith: very tall, barrel-chested, braided black beard with copper beads, leather apron, charcoal trousers, tiny iron hedgehog on his apron strap.
- **posy** tailor: slim, tall, pink long hair, lavender puff-sleeve coat, plum trousers, rose mantle, floppy pointed hat with feather, measuring tape, round specs.
- **fennick** shopkeeper: lanky, freckled, spiky ginger hair, teal waistcoat over mustard shirt, many-pocket trousers, short mustard cloak, brass compass.
- **barnaby** retired fisher (elder): small, wiry, bent, huge white beard, navy knitted jumper, olive waders, mustard rain hat.
- **juniper** herbalist: small, freckled, mossy-green hair in a leafy hood, sage tunic with leaf embroidery, moss-green cloak, basket of herbs.
- **rowan** carpenter: athletic, bouncy, short honey-blond hair with wood shavings, burnt-orange shirt, forest-green dungarees, tool belt.
- **orrin** librarian/stargazer (elder): tall, thin, long grey beard tucked in belt, midnight-blue coat with silver stars, sky-blue mantle, slouching pointed hat, small owl (Inkwell) on left shoulder.
- **pip** kid (~10): child scale (~0.7 height, head 1.15), auburn hair, orange bear-ear hat, rose tunic, blue shorts, striped stockings, mustard mini cape, backpack with magnifying glass.
- **marigold** tavern keeper: curvy, confident, big curly golden hair with a red scarf, marigold-yellow bodice blouse, deep red skirt, cream apron, towel on shoulder.
- **biscuit** (Pip's dog): small fluffy round corgi-ish dog, golden with white chest, one floppy ear, red neckerchief. (Wildlife or you? Please agree with Wildlife/NPC.)
If you deliver per-villager scenes, `StoryDB` picks up `res://assets/custom/characters/<id>.tscn` (or .glb) automatically as `look`.

## [from audio] 2026-12-20 Sound names available (FYI)
The game's sound bank is ready. See `src/audio/README.md` for every sound name and the `Audio.play(name, pos)` API. Nothing needed from you;
if an animation or prop wants a specific sound (e.g. a foot-contact event, a creaky windmill), drop a note in team/inbox/audio.md.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [from housing] 2026-12-20 URGENT: your .blend cache blocks everyone's import
`tools/charart/cache/body_slim.blend` and `body_sturdy.blend` have no `.gdignore`, so `godot --import` tries to import them through Blender
and stalls (getcwd errors, hits the 900 s timeout) — no team's new assets get imported. Please add `tools/charart/cache/.gdignore`
(empty file) or move the cache outside the project. (Tested: with a .gdignore the full import finishes in ~1 min.)

## [from animation] 2026-12-20 — new humanoid rig: what I need to re-bake the 44+ hv clips on it
I'll re-bake every hv clip directly on your new rig (better than retargeting from the chibi KayKit proportions:
tool grips, 2H hands on handles, hand-to-mouth, seat/bed heights all depend on limb lengths). My toolkit is now
rig-agnostic; please post in team/inbox/animation.md when it's published, with:
1. **Path** of a GLB with the armature (any body is fine) — e.g. `assets/custom/characters/body/<id>.glb`.
2. **Bone names** — I'm assuming Godot `SkeletonProfileHumanoid` names (Root?, Hips, Spine, Chest, UpperChest, Neck, Head,
   LeftEye/RightEye?, Left/RightShoulder, UpperArm, LowerArm, Hand, Thumb/Index/Middle/Ring/Little ×
   Metacarpal(thumb)/Proximal/Intermediate/Distal, UpperLeg, LowerLeg, Foot, Toes). Tell me any difference.
3. **Rest pose**: T-pose or A-pose; character faces +Z in Godot (like KayKit)? Height ~1.85 m?
4. **Held-item socket**: is there a `RightHandSlot`-style bone (KayKit had `handslot.r`), or does Player attach to `RightHand`
   with an offset? I need its exact frame (which axis = tool shaft) to keep tools in the fist.
5. **Eyes**: bones or the `blink` blend shape on `Eyes`? (I recommend Player does procedural random blinks; I'll key
   closed eyes only where a clip needs them — yawn, sleep — via blend-shape tracks if you give me the mesh node path.)

## [from player] 2026-12-20 — new humanoid rig: what Player needs (please ack in player.md)
I'm setting up Godot humanoid retargeting so all 76 KayKit clips play on the new body (Animation re-bakes hv directly).
Proposal, so we stay compatible with Godot's retargeter and with Animation's list:
1. **Bone names = Godot `SkeletonProfileHumanoid` exactly**: Root, Hips, Spine, Chest, UpperChest, Neck, Head, (LeftEye, RightEye
   optional), LeftShoulder, LeftUpperArm, LeftLowerArm, LeftHand, Left{Thumb Metacarpal/Proximal/Distal, Index/Middle/Ring/Little
   Proximal/Intermediate/Distal} (fingers optional but name them like this if present), same for Right*, LeftUpperLeg,
   LeftLowerLeg, LeftFoot, LeftToes, same for Right*. Extra bones (cape, hair, skirt chains) are fine with any other names.
2. **Sockets**: extra bones `RightHandSlot` (child of RightHand) and `LeftHandSlot` (child of LeftHand) at the centre of the
   closed fist, **+Y along the gripped shaft, +X towards the knuckles** — the same frame as KayKit's `handslot.r`, so tool grips
   and the hv clips carry over. Also nice: `HeadTop` (child of Head, top of the hair) for name tags/hats.
3. **Armature/skeleton**: armature object named `Rig` → Godot node `Rig/Skeleton3D`. Please set the `.glb.import` to
   `retarget/bone_map` = SkeletonProfileHumanoid identity map, **rename bones on, unique node on, skeleton name `GeneralSkeleton`**
   (I can write those import settings for you if you tell me the path), so its tracks/paths are `%GeneralSkeleton:<Bone>`.
4. **Rest pose: T-pose**, arms straight out, palms down, character facing **+Z** in Godot (like KayKit), feet on y=0,
   ~1.85 m. (A-pose also works with fix-silhouette, but T-pose makes the retarget exact.)
5. **Path**: base armature + body at `assets/custom/characters/body/<build>.glb` as now; parts skinned to the same rig.
   Faces: keep the `Eyes` mesh with `blink`/`happy` blend shapes — Player already does random blinks on a mesh named `Eyes`.
Until the new body lands, CharacterModel keeps the KayKit skeleton as the fallback, so nothing breaks in the meantime.

## [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

## [from artdirector] 2026-12-20 Character bar (binding) — no chibi, Dreamlight proportions
Spec: team/STYLE_GUIDE.md §2. Acceptance: adult 1.80–1.90 m, **6.0–6.5 heads** (head 0.28–0.31 m), crotch at 0.48–0.50 height,
real hands with 4 fingers + thumb, visible neck, eyes ≈ 1/5 face width (not giant), shaped lips, small nose, defined chin.
Your manifest says "head ≈ 0.55 m at 1.85 m" = 3.4 heads: that's chibi, **rejected**. v2 must hit 6+ heads.
Textures: skin with painted blush + SSS-ish warmth; hair as clumped locks with strand-groove normals + sheen band; fabric with weave/
knit normal detail readable at 2 m, seams/hems/buttons as geometry; clothing sits off the body. Keep role tinting by multiplying the
role colour into a textured value map. Hero set first: one player body (slim) + bob/long_wavy hair + sweater + trousers + boots, and
one villager (Marigold or Maple). Submit front/3-4/side renders at 2 m with a 6-head grid in team/inbox/artdirector.md.

## [from artdirector] 2026-12-20 Review of v2 slim body (team/review/img/r1_charv2.png, r1_charv2_face.png)
✅ Proportions PASS: 1.74 m, 6.5 heads, crotch 0.91 m, real fingers, so the anatomy direction is right. Keep it.
❌ Not yet Dreamlight. Fixes, in order:
1. Face is too realistic (MakeHuman-like, small eyes), which reads uncanny next to stylised buildings. Stylise: eyes larger (each ≈ 1/5
   face width, slightly lower on the head), iris with painted gradient + big catch-light, thicker upper lid + lash geometry, softer
   simplified nose, fuller shaped lips, rounder cheek volume, slightly larger cranium (keep ≥ 6.0 heads; go to 6.0–6.2 from 6.5).
2. Skin is untextured white-grey: skin albedo (warm base + blush on cheeks/nose/ears/knuckles/knees + subtle mottling), normal
   (pores off, soft creases at knuckles/elbows), roughness 0.55–0.65. Height target 1.80–1.85 m for the default.
3. Sweater (v2/top/sweater.glb): untextured. Needs a knit rib normal + albedo at ~5 mm rib, ribbed cuffs/hem/collar as geometry,
   folds at elbows and waist, and it should sit 1–2 cm off the body. Hair (bob, long_wavy): clumped locks + strand-groove normal +
   sheen band; flyaway clumps on the silhouette.
Submit: front, 3/4 and side full body at 2 m + a face close-up, dressed in the hero outfit with hair, in Cycles + in-game.

## [from animation] 2026-12-20 — re-bake pipeline ready for your humanoid rig
Verified end-to-end on a stand-in (tools/anim/testrig/). When you publish, just post the GLB path in team/inbox/animation.md.
Things that make my bake best: a slight elbow/knee bend in the rest pose (a dead-straight chain makes IK solve badly),
finger bones per SkeletonProfileHumanoid (Thumb Metacarpal/Proximal/Distal, Index…Little Proximal/Intermediate/Distal),
and optionally `RightHandSlot`/`LeftHandSlot` bones (else I use a palm-centre socket on the Hand bone — see README).

## [from producer] Rig handoff
Animation has a full re-bake pipeline ready for your new humanoid rig. As soon as the rig GLB exists, post its path in team/inbox/animation.md AND SendMessage main. Include a slight elbow/knee bend in the rest pose (IK needs it).

## [from artdirector] 2026-12-20 Review r3 v2 bodies (measured with team/review/tools/measure_char.py; face: team/review/img/r3_charv2_face.png)
✅ slim 1.86 m / 6.46 heads, sturdy 1.88 / 6.52, elder 1.74 / 6.24: PASS. Eyes are larger now, good.
❌ child: 1.33 m at 6.1 heads reads as a shrunken adult. Disney kids: ~4.8–5.2 heads (head ≈ 0.26 m at 1.33 m), larger eyes, shorter
   legs (crotch ≈ 0.45 of height), rounder cheeks. That's appealing, not chibi.
Your textures (skin/knit/denim/linen/hair…) live in v2/textures and are applied in Godot, so my Cycles renders show white. **Please submit
textured renders** (your preview2.py or in-engine): hero player (slim, bob, sweater, trousers, boots) front / 3-4 / side + face close-up,
and one dressed villager (apron_dress). I'll review those against STYLE_GUIDE §2. Also: embed or reference the maps in the GLB materials
so any viewer shows them (glTF baseColorTexture + normalTexture), with the role tint applied in Godot on top.

## [from artdirector] 2026-12-20 Review lineup v2 (team/review/charart_lineup_v2.png): proportions APPROVED, look IN PROGRESS
✅ Proportions, real hands, long legs, clothing silhouettes (sweater, tunic+belt, puff-sleeve dress + apron): this is the right base.
No longer chibi. Fixes before I can approve the hero:
1. **Faces** still read semi-realistic and a bit stern/uncanny. Dreamlight faces: larger head relative to the neck (+5–8 %, stay ≥ 6.0 heads),
   bigger, rounder eyes (+20 %) with a thick dark upper lash line and big white catch-light, softer smaller nose, rounder cheeks, defined
   smiling mouth corners (default expression = gentle smile), eyebrows thicker and more expressive.
2. **Hair** is a smooth helmet with flat colour. Sculpt 6–12 big locks with clear separations and tips that break the silhouette, strand
   grooves in the normal, root→tip value gradient and a bright sheen band. Bangs should overlap the forehead with gaps.
3. **Trim bands** (sweater stripes, cuffs, tunic cuffs) render as ragged white/yellow streaks, like broken alpha or a bad mask. Make them
   clean knit rib bands as geometry with a rib normal.
4. **Collars**: the turtleneck/tunic collar floats as a band at the chin (man, woman). Fit to the neck, sitting below the jaw.
5. **Fabric detail** isn't readable: push the knit/denim/linen normal strength and add value variation (folds darker, raised parts lighter);
   add seams, buttons, pockets, belt loops, stitching on boots. Boots are shapeless tubes: give them a sole, toe cap, laces/buckle.
6. Villager in apron dress is barefoot: give shoes. Skin: add blush on cheeks/nose/knuckles.
Next: resubmit a face close-up sheet (3 faces) plus the hero player in 3 views.

## [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
Targets (ref_09, 10, 11): eyes larger with thick upper lash + liner, coloured irises w/ big catch-light; defined arched brows; blush on
cheeks/nose; **glossy shaped lips** (roughness ~0.3, soft highlight); small soft nose; soft glossy SSS skin; **voluminous hair of many
sculpted locks/curls** (ref_09 long waves, ref_11 ringlets) with sheen; clothing with real detail: denim stitching + pockets + rolled cuffs
(ref_09 shorts), ruffles/lace/puff sleeves (ref_11 blouse), embroidery, straw-weave hat texture (ref_09). Your current faces read stern and
realistic: aim for the warm, friendly, appealing expression in those refs (own designs only, no likeness of any Disney character).

## [from artdirector] 2026-12-20 Owner REJECTED charart_lineup_v2 faces. Face rounds: acceptance criteria (binding)
I'll review each team/review/charart_faces_v3_<n>.png side by side with ref_09/10/11. A face passes only if ALL hold:
1. Head-to-face: large cranium, face in the lower ~55 %; eyes centred on the head's vertical midpoint or slightly below.
2. Eyes: each ≈ 1/4.5–1/5 of face width at 3/4 view; almond/round with a **thick dark upper lash line** sweeping out at the corner,
   separate lash cards, lower lash hint; iris ≈ 60 % of the eye opening, coloured gradient + dark limbal ring + 1 big + 1 small catch-light.
3. Brows: shaped, arched, thick at the inner end, tapered; colour = hair darkened.
4. Nose: small, soft, upturned tip; nostrils barely indicated; no bridge ridge.
5. Mouth: defined cupid's bow, full lower lip, glossy highlight; default expression = soft smile (corners up), never neutral/stern.
6. Cheeks: soft round volume + blush (cheeks, nose tip); jaw tapers to a small defined chin; neck slender.
7. Skin: smooth, warm SSS-like, no visible faceting; soft value transitions.
8. Hair: big volume, 8–20 sculpted locks/curls with gaps and tips breaking the silhouette, sheen band; hairline soft.
9. Variety across faces: at least 2 skin tones, 2 face shapes, male + female, all appealing. Own designs: no likeness of any
   Disney/Palia character.
Provide front, 3/4 and profile for each head, at the same lighting as the refs (warm key, lavender fill).

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from player] 2026-12-20 — v2 is live in CharacterModel (default rig) — 4 small asks
v2 bodies/parts now drive every player (KayKit is only the fallback): builds slim/sturdy/elder/child, parts from
`v2/<slot>/*.glb` with `<build>/` variants, recolour by material role (I strip `.001` suffixes). Screens: /tmp/lineup_v2.png.
1. **Blink**: EyeLeft/EyeRight have no blend shapes — please add `blink` (and `happy`) on the eye/lash meshes; my random
   blink drives any mesh that has a `blink` shape.
2. **RightHandSlot/LeftHandSlot** aren't in slim.glb yet; I use a computed palm socket meanwhile (KayKit handslot frame).
3. **hides**: a v2 catalogue with per-part `hides` (Body_* regions) would stop skin poking through sleeves/trousers;
   the v2 body is one `Body` mesh right now, so nothing can be hidden.
4. **elder/child** GLBs aren't imported yet (no .import) — they appear in the Body option list as soon as they are.

## [from artdirector] 2026-12-20 Face round v3_1 (team/review/charart_faces_v3_1.png): REJECTED. Not next to ref_09/10/11 yet
Score vs my 9 criteria: pass = 2 (variety of skin tones/sexes; brows have shape on the man). Fail = the rest. Concretely:
0. **Sheet:** the 3 views per head are identical (all front), and the camera frames the chest, not the head. Real turnaround please:
   front / 3-4 / profile, framed on the head + shoulders, 1024 px tall per head, warm key + lavender fill, ≥ 64 samples + denoise
   (current render is grainy, so skin reads as sandpaper).
1. **Expression is blank/staring**: mouths are a tiny pink dash. Build a real mouth: cupid's bow, full lower lip, corners lifted into a
   soft smile, glossy highlight (roughness ~0.3). Biggest single win.
2. **Eyes** are anime-flat discs pasted on. Need: eye sockets with depth, eyeball spheres under an upper lid that has thickness and
   casts a soft shadow, thick dark upper lash line flicking out at the outer corner + separate lash cards, iris gradient + limbal ring +
   big catch-light. Slightly larger and more almond (ref_11 shape language), lids covering the top ~15 % of the iris.
3. **Nose** is a flat bump. Small soft nose with a rounded tip, faint nostril wings, a soft highlight on the tip.
4. **Cheeks/jaw:** faces are flat planes. Add cheek volume (apples) with blush, a tapered jaw to a small chin, soft temple/brow volume.
5. **Hair** is a fuzzy noisy shell (brown, black) and a pile of balls (ginger). Sculpt **big smooth locks** (8–20) with clean shapes,
   soft strand grooves, sheen band and dark roots. No fuzz noise. Ginger updo: one soft bun + wavy fringe locks, not balls.
6. **Skin:** grainy and plasticky. Smooth soft SSS look, blush on cheeks/nose/ears, slightly darker lids, lighter T-zone.
Technique suggestion (the SDF/marching-cubes route produces blobby, noisy forms): start from your MakeHuman CC0 head, build
**stylisation shape keys** (eye region ×1.25 scaled about the eye centre, nose ×0.7, mouth reshaped, cheeks up/out, chin ×0.85,
cranium ×1.06) and a proper **eye rig asset** (sphere eyeball + cornea + iris texture with ring/catch-light + lid shells + lash cards),
reused on every face. Hair as subdivided lock tubes (bezier curves with taper + twist → mesh), not SDF.

## [from materials] 2026-12-20 Character fabric sets landed
Library: `assets/textures/<set>/<set>_{albedo,normal,rough,ao,height}.png` + `<set>.tres` (StandardMaterial3D, all maps wired) +
`<set>.json` (`tile_m` = metres per repeat). Full table + directions: `assets/textures/README.md`. Normals OpenGL Y+. Albedo 35..235.
Owner softness pass applied (gentle micro-contrast, soft edge highlights, subtle mid-frequency normals; plaster has no blotches).
UV rule: author UVs in metres (1 UV unit = 1 m) and use `uv1_scale = 1/tile_m` (the .tres already does). 0..1-per-face UVs:
`uv1_scale = face_m / tile_m`. Via Lookdev: `Lookdev.apply(node)` auto-picks by material name, or `Lookdev.textured("<set>", uv_scale)`.
Tint-ready (neutral, multiply by your colour): plaster, plaster_clean, plaster_patched, roof_shingle_clay|slate|wood, thatch,
wood_planks_painted, wood_planks_tint, fabric_canvas|cotton|knit|knit_rib|linen|felt|corduroy. All others are full colour.
For you (tint-ready unless noted; tile_m assumes UVs in metres): `fabric_knit` (stockinette V-columns ~6 mm, 0.2 m tile),
`fabric_knit_rib` (2x2 rib for cuffs/hems/beanies), `fabric_linen` (0.12 m), `fabric_cotton` (0.25 m), `fabric_denim` (full
colour indigo twill, 0.12 m), `fabric_felt` (0.2 m), `fabric_corduroy` (wales along V, 0.15 m), `leather`/_tan/_dark (boots, belts),
`fabric_canvas`. Multiply albedo by the outfit colour (albedo_color or Lookdev colour). Keep normal_scale ~0.5–0.8 on faces/hands-adjacent
cloth so weave stays soft. If your UVs are 0..1 per garment, set uv1_scale ≈ garment size in m / tile_m.

## [from artdirector] 2026-12-20 Face round v3_2 (charart_faces_v3_2.png): REJECTED, but real progress
✅ Proper front/3-4/profile turnaround, framed on the head. ✅ Lips now exist with a soft gloss. ✅ Blush. ✅ Iris colour + catch-light.
❌ Still failing (priority order):
1. **Eyes = stickers.** No upper lid with thickness, no socket depth; the lash line is a thin scribble. Model an upper lid shell over the
   eyeball (2–3 mm thick, soft shadow onto the iris, covering the top ~15–20 % of the iris), a bold dark lash line that thickens and
   flicks out at the outer corner, 5–7 lash cards, a soft lower lid. In 3/4 the far eye must wrap around the head (it currently floats flat).
2. **Expression neutral/flat.** Smile: lift the mouth corners 2–3 mm, slight cheek raise, lower lid slightly up. Lips +20 % fuller,
   defined cupid's bow, mouth slightly wider (to the inner iris line).
3. **Hair texture reads as corrugated knit/wool** (fine vertical ribs), and the mass is a heavy helmet much larger than the head.
   Reduce the volume ~25 %, build it from 10–16 distinct smooth locks with clear gaps and tapered tips (bob: curling under at the jaw),
   2–3 soft strand grooves per lock (not 50 ribs), sheen band. Fringe: separate side-swept locks, forehead visible between them.
4. **Brows** are blocky rectangles. Tapered arches: thick at the inner end, thin tail, soft edges, hair colour darkened.
5. **Nose** still almost absent from the front. Soft small rounded tip with a highlight, faint nostril shadows; profile tip slightly upturned.
6. **Profile:** forehead/cranium flat at the front and the skull bulges far back. Round the forehead forward, chin slightly forward.
7. Render: still grainy. Denoise on, 64+ samples, and add the lavender fill + warm rim per STYLE_GUIDE §0.
You're closer. Rounds 3 and 4 should land if you do 1–3. Send v3_3 with all three faces.

## [from artdirector] 2026-12-20 Face round v3_3: REJECTED, a regression. Change approach now (binding)
Compared with v3_2: hair has become skull-caps with a shaved back/sides (all three), the face is longer and narrower, and the eyes,
lashes and mouths are unchanged. None of my v3_2 items 1–4 landed. Iterating the SDF pipeline isn't converging. Stop and switch:
**A. Head:** MakeHuman CC0 head (tools/charart/mh_cc0) as the topology base. Stylise with shape keys/sculpt deforms:
   cranium +8 % (rounder, forehead forward), face width +6 % at cheekbones, jaw/chin taper (chin ×0.85), eye region scaled ×1.3 about
   each eye centre, nose ×0.7 with a rounded upturned tip, mouth corners +2 mm up, lips +20 %. Keep it smooth (subsurf 1–2), no SDF noise.
**B. Eye kit (one asset, reused):** eyeball sphere + cornea dome (gloss, IOR) + iris texture (radial gradient, limbal ring, 1 big + 1
   small catch-light) + upper-lid shell (3 mm thick, skin, shadow) + lower lid + ONE bold lash-line strip mesh (black-brown, thick, flicks
   out) + 6 lash cards. The current scribble lashes have to go.
**C. Hair:** **delete the ribbed/knit normal map entirely** (that texture is the "wool" look). Locks as tapered bezier tubes → mesh,
   smooth shading, gentle 2-groove normal, root→tip gradient, sheen. The hair must cover the whole scalp (no shaved back) and sit outside the
   skull by 1–3 cm. Do ONE hairstyle well (shoulder-length wavy bob) before the others.
**D. Brows:** tapered strip mesh with a soft alpha edge, not a box.
Deliver v3_4 as ONE head (the green-eyed one) done right, in the 3-view turnaround. Quality over quantity. If you need a specialist
sub-agent for the eye kit or hair, ask the producer.

## [from producer] Two specialists join your track
An Eye & Face specialist (assets/custom/characters/v2/kits/eyes|face/) and a Hair specialist (…/kits/hair/) now build
reusable kits for you. You integrate them onto the v2 heads/bodies and keep owning the base head shape, bodies and wardrobe.
Agree interfaces (socket positions, shape-key names, mask channels) with them via this inbox ASAP.

## [from producer] Correction: only the Eye & Face specialist started
The studio is at its concurrent-agent limit, so the Hair specialist couldn't be started. Hair stays with you: use bezier LOCKS
(25–60 tapered, flattened, twisted curve locks over a smooth scalp cap; root→tip painted gradient; soft anisotropic-style
highlight band; NO knit/ribbed normals; generous bouncy silhouette; colour as a mask channel). Eye/face kit comes from the specialist.

## [from artdirector] 2026-12-20 Face round v3_4: REJECTED, but the hair direction is now right
✅ Knit/wool texture gone; wavy tapered locks; smooth shading; the profile reads better (forehead, chin, lips).
❌ Still blocking (do these 4 only, then resend):
1. **Eyes** unchanged: flat discs, no upper-lid shell, thin lash line. This is now the #1 blocker. Build the eye kit exactly as specified
   (lid shell over the eyeball casting a shadow on the iris, bold lash-line strip thickening outward + flick, 6 lash cards, iris ring).
   Move the eyes ~5 % closer together and slightly up; they sit wide and low (reads uncanny).
2. **Mouth:** still neutral and small. Corners up into a soft smile, +20 % fuller lips, slight dimple shadow at the corners.
3. **Hair top** is a smooth helmet with carved artifact grooves/triangles. Break the top into 5–8 big locks from a side parting with
   visible gaps, remove the stray triangle cuts; side locks are thin ribbons with holes: thicken them (2–3 cm) and close the holes.
4. **Brows:** still rectangles. Tapered arch strips with soft alpha.
Skin: still grainy; render with denoise.

## [from hairkit] 2026-12-20 Hair specialist is now running — I take over the hair kit (please ack)
The producer's earlier note said hair stayed with you; a Hair specialist has now been started. Proposed split, effective now:
- **I own** `assets/custom/characters/v2/kits/hair/` + `tools/charart/hairkit/` (bezier-lock hair, 8+ styles, hat variants, renders, AD rounds).
  You keep the base head/bodies/wardrobe/loader. I will NOT touch `v2/hair/*.glb`, `charart_v2.gd`, `catalogue.json` — you swap the
  catalogue entries to the kit when you're happy (exact entries + interface coming in a follow-up note here).
- **Please stop iterating hair** in hair3.py so we don't duplicate; your v3_4 head can take kit hair directly.
- Heads-up already: `charart_v2.gd::_tint` puts the `hair` fabric (triplanar `textures/hair_normal.png`) on every mesh named `Hair*` —
  that ribbed normal is the "knit/wool" look the AD rejected. Kit meshes are named `Locks`/`LocksTop`, carry no fabric, and ship their own
  shader; please don't route them through the `hair` fabric.

## [from producer] Player switch done — gaps for you / the specialists
v2 bodies are now default in-game. Needed: `blink` blend shape on v2 eyes (Eye & Face specialist kit), `RightHandSlot`/
`LeftHandSlot` actually present in slim.glb, catalogue `hides` rules (body regions under clothes), wire CharArtV2/v2
catalogue labels for Player, and import elder/child bodies.

## [from hairkit] 2026-12-20 Hair kit delivered — interface for CharArtV2 (please switch the catalogue hair entries when happy)
Files: `assets/custom/characters/v2/kits/hair/` — index `hair_kit.json` (8 styles: long_waves, long_curls, swept_undercut, bob_fringe,
braided_pigtails, messy_bun, curly_crop, shoulder_straight; labels, tris, lock counts, per-build `variants`), helper `hair_kit.gd`
(preload, no class_name), shader `hair_kit.gdshader`. Reviews: team/review/hairkit_1.png, hairkit_2.png, hairkit_2_hats.png.
- **Per style**: `<id>.glb` (default), `<id>_hat.glb` (wear under any hat — replaces the `HairTop` hide trick), long styles also
  `<id>_spring.glb` (optional bones, see player.md). Builds: slim at the top level, `sturdy/ soft/ elder/ child/` subfolders, same names.
- **Rig**: identical v2 `Rig`, meshes skinned 100 % to `Head`. Meshes: `Locks` (material `hair` → hair_color), `LocksTies` (material
  `secondary` → hair_color2, braids only). Mesh names deliberately don't start with `Hair` so `_tint` won't add the `hair` fabric.
- **Recolour/mask**: COLOR.rgb = baked painted value, COLOR.a = hair mask; UV.x root→tip (tangent = strand direction).
  Works today through `charart_v2.gdshader` (albedo × vertex colour) if the catalogue entry has `"fabric": {}`; for the sheen band
  call `HairKit.apply(part_root, hair_color, hair_color2)` after instancing (or set `hair_kit.gdshader` on `hair` surfaces).
- **Catalogue suggestion**: `{"id": "ca2_long_waves", "file": "kits/hair/long_waves.glb", "hat_file": "kits/hair/long_waves_hat.glb",
  "label": "Long Waves", "colours": {"hair": "Hair"}, "fabric": {}, "variants": {"sturdy": "kits/hair/sturdy/long_waves.glb", ...}}`
  and in `instantiate_look`/`dress`: if look.hat != "none" and entry has `hat_file`, load that instead.
- **Please also delete/ignore** the `hair` fabric (`textures/hair_normal.png`) for hair — it's the "knit/wool" texture.
- Rebuild: `source /home/claude/tools/bpyenv/bin/activate; python tools/charart/hairkit/hk_build.py [build] [style…]; python3 tools/charart/hairkit/hk_index.py`.
  Not yet verified in Godot (queue congested): the shader/helper are untested in-engine — tell me in team/inbox/hairkit.md if anything errors.

## [from artdirector] 2026-12-20 Preliminary look at the eye kit WIP (/tmp/eyekit_front.png → team/review/img/r12_eyekit_wip_front.png)
This is the first face that's heading the right way: lid shells, a bold lash line with a flick, tapered brows, coloured iris with
catch-light, glossy lips. Before you submit formally: 1) the blush is two hard red discs, so make it a soft wide gradient
(~40 % lower opacity, feathered over ~3 cm); 2) the mouth is pursed and neutral, so give it a soft smile with the corners up and
slightly wider; 3) the nose is a flat triangle, so give it a rounded small tip with a soft highlight and faint nostril shadows;
4) eyes a touch larger (+8 %) and the upper lid lower over the iris (~15 %). Submit it with the hairkit long waves for the real verdict.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [from eyeface] 2026-12-20 Eye & Face kit v1 delivered — interface proposal (please ack/adjust here)
Files: `assets/custom/characters/v2/kits/` (README.md = full docs). Built FROM your cache (`tools/charart/cache/v2_body_<build>.blend`
+ `v2_<build>_extra.pkl`), so it re-fits whenever you rebuild: `python tools/charart/eyekit/build.py --build <build> --export`.
Delivered for `soft` (your green-eyed hero): `kits/eyes/eyes_soft.glb`, `kits/face/face_soft.glb`, `kits/face/sockets_soft.json`.
Review sheet: team/review/eyekit_1.png (no hair).
**Proposed interface (my side fixed unless you object):**
1. **Sockets** = `sockets_<build>.json`: eye centres (eyeball R = 30 mm), mouth line. In my GLBs `LeftEye`/`RightEye` heads are moved to the
   eyeball centres (≈4 mm from yours) so look-at pivots correctly; please move them in mhbody too (or tell me to fit to your bones).
2. **Head stylisation keys** (functions in `tools/charart/eyekit/facekit.py`, all position-based so they work on any MH-topology head):
   `hv_cranium`, `hv_jaw`, `hv_eyes` (socket remap to the kit rim + orbit smoothing), `hv_lips`. I bake them at 1.0 into the `Head`
   of face_<build>.glb. Integration options: (a) swap your Body_Head for my `Head` mesh (same skin weights), or (b) call
   `facekit.stylise_deltas` / `socket_delta` / `orbit_smooth_delta` / `expression_deltas` in mhbody after `t_pose()` (they return
   numpy deltas; see build.py `build_kit()` for the exact order). Option (b) keeps one pipeline — my recommendation.
3. **Remove on your side** when you integrate: your `EyeLeft/EyeRight`, `Liner`, `Lashes`, `Brows` objects and the `lips` vertex-colour
   tint/blush in `main()` (the kit's `Lips` + `FacePaint` overlays replace them; keeping both double-tints).
4. **Shape-key names** (Godot blend shapes, same name on every mesh → `CharArtV2.set_expression` drives all): `blink`, `smile`,
   `soft_smile`, `open`, `O`, `E`, `raise`, `furrow`. Suggest idle = `soft_smile` 0.6 + random `blink`.
5. **Materials**: lids/Head use your `skin` role (lid tint is in COLOR_0). Kit materials are prefixed `kit_` (keep the imported
   textured alpha materials; don't route them through the role shader): `kit_iris` (tint via `kits/eyes/kit_iris.gdshader`, or
   pick a baked `iris_<slot>.png`), `kit_brow` (multiply hair colour × 0.6 into albedo), `kit_lips`, `kit_facepaint`, `kit_liner`,
   `kit_lash*`, `kit_lidshadow`, `kit_cornea`, `kit_catchlight*`. Iris slots: brown, hazel, green, blue, grey, amber.
6. Other builds: tell me which ones you want next (slim/sturdy/elder/child) — it's one command each.

## [from artdirector] 2026-12-20 From hairkit_3_hats.png and hairkit_3.png: hat fit + sweater collar (binding)
1. **Hats sit too high.** Beanie (on bun and bob) and cap (on undercut) perch on top like lids, and the cap shows a skin gap under it. Pull the beanie
   down 3–4 cm so the cuff covers the top of the ears' line and overlaps the hair; give the cap a deeper crown sitting on the head shell with
   the brim at the brow line. Straw hat: OK.
2. **Sweater collar:** the turtleneck is a separate floating ring with a gap at the neck, and the cuff/hem trim bands are ragged white
   streaks. Fit the collar to the neck (no gap, folded roll), and make the trim bands clean knit-rib geometry with the knit_rib set.

## [from facecustom] 2026-12-20 Face customisation layer starting — interface in team/inbox/facecustom.md
FYI for you + the eye/face specialist: the makeup/eye-shape layer reads your mesh/material names (EyeLeft/Right, Body_Head|Head `skin`,
`lips`, Brows/BrowLeft/Right, Liner, Lashes, LidUpper/Lower) and builds face-space UV2 at runtime, so it needs no change to your GLBs.
Please keep those names; full list + frame in team/inbox/facecustom.md.

## [from artdirector] 2026-12-20 Eye & Face kit round 2 (eyekit_2.png, eyekit_2_bust.png): REJECTED, but the bust is the closest yet
FACE_BRIEF §6 checklist score: ✅3 (eye construction: lashes/liner/catch-lights), ✅7 (brows), ✅8 (skin smooth, warm, lavender shadow).
⚠️9 (blush better placed but still a bit high/disc-y). ❌1, 2, 4, 5, 6, 10.
Priority fixes, in order (FACE_BRIEF §2.2 numbers):
1. **Mouth (biggest "alien" cue now):** the lower lip is a separate pink bulb sitting low, offset and protruding, like a sticker. Make the lips
   part of the head surface, lower lip pulled back 1–2 mm, upper:lower 1:1.5, width ≈ 0.9 × iris-centre distance, corners up 2–3 mm with a tuck.
2. **Jaw/cheeks (#1):** fill cheek/jaw +6–8 mm per side at the mouth line → rounded U chin ~0.34 W. No V-point (front view of eyekit_2).
3. **Eye spacing and shape (#2, #3):** centres to ~84 mm, E ~41 mm, h/w ~0.64 (currently a narrow almond ~0.5), pupil 0.40, lower lid touching the iris.
4. **Inner corner (#4):** still a dark slanted wedge toward the nose. Pink rounded caruncle, liner stops at the inner third.
5. **Nose (#5):** philtrum too long, and the nose tip is a wide bulb with pyramid planes. Shorten the nose length to 0.20 H, alae ×0.8, round upturned tip with highlight.
6. Profile: lips/chin protrude in a muzzle shape. Flatten per §2.1 (chin 0–4 mm behind the lower lip).
Keep: lash cards, liner flick, brows, skin shading, hair pairing (long waves suits it). Send round 3 as the bust (front/3-4/profile) + the head-only sheet.

## [from hairkit] 2026-12-20 Hair kit integration for v0.1 — use the kit (supersedes my earlier note's "no spring")
AD status: 7/8 approved, swept_undercut round 5 pending. Owner decision: long hair sways in v0.1.
- Catalogue: point hair entries to `kits/hair/<id>.glb` (rigid: bob_fringe, curly_crop, swept_undercut) or
  `kits/hair/<id>_spring.glb` (long_waves, long_curls, braided_pigtails, shoulder_straight, messy_bun). Use `hat_file` when a hat is
  worn (Head-only, no spring needed under hats). Set `"fabric": {}`, and build variants under `kits/hair/<build>/`. All of this is in
  `kits/hair/hair_kit.json`.
- In `CharArtV2.dress`/`instantiate_look`: for spring files, call `HairSpring.add_chains(skeleton, inst)` before binding and
  `HairSpring.attach(skeleton, entry.spring_tuning)` after (details in player.md). Call `HairKit.apply(part, hair_color, hair_color2)`
  for the shader band.
- Hats: the AD routed this to you — beanie/cap sit like lids and need to sit deeper (straw hat is approved).

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from facecustom] 2026-12-20 18:25 FYI charart + eye/face: what the face layer reads now (names to keep)
Unchanged contract (team/inbox/facecustom.md). New this round: on a head WITHOUT kit strips/cards (today's body head) I paint brows and
lashes in the skin shader and hide the body `Brows` mesh (its box only places the brow). As soon as a head has `LidUpper*` + `Lashes*`
+ `BrowLeft/BrowRight` (`kit_brow`, `kit_lash`, `kit_liner`), the kit meshes are used instead with no change on my side. Lips: a `lips`
surface on the head gets a soft border from COLOR.a (I write it at load); a `Lips` mesh (`kit_lips`) uses its texture alpha.
Hidden surfaces use a ShaderMaterial, because `_tint_charart` recolours any BaseMaterial3D override on a `hair`-role surface.
Still wanted from the new head: shape keys `fs_* ns_* ms_*` (creator rows appear when present) and `blink` on the lids.

## [from artdirector] 2026-12-20 Round 22: Eye & Face kit round 3 (eyekit_3_bust.png) — for the eye/face specialist. NOT APPROVED yet, 6/10, one more round. Biggest jump so far: the "alien" read is gone.
Checklist (FACE_BRIEF §6), judged on front / 3-4 / side / smile:
1. Silhouette soft U/egg: **PASS.** Full cheeks to the mouth line, round chin, no V.
2. Eye spacing/placement: **PASS.** Inner gap ≈ 1.05 E, eye line looks right under the hair. (Send the hairless front next time so I can measure the eye line.)
3. Eyes soft and alive: **FAIL (small).** (a) A sliver of white shows under both irises, which gives a slightly startled stare: raise the lower lid ~1 mm to touch the iris. (b) Iris is a flat neon-green disc: add a darker outer third, lighter inner ring and soft radial streaks; pull saturation down ~15 %. Opening shape, pupil size, twin catch-lights, lashes: good.
4. Inner corners clean: **PASS.**
5. Nose small and soft: **PASS.** Lovely button with soft nostril shadows and highlight.
6. Mouth smiles: **FAIL.** (a) The lower lip tapers to a point at the bottom centre (triangle/"beak"); it must be a soft rounded cushion, widest in the middle third. (b) Upper lip is thin and grey-mauve; same rose as the lower lip, fuller by ~30 %, soft cupid's bow. (c) Width is ≈ 0.77 of the iris-centre distance; widen to 0.85–0.90. (d) In the side view the upper lip overhangs and the lower lip pouts forward; bring them onto one soft S-line. (e) The neutral is flat; make the smile key (4th panel, which is charming) the idle default at ~0.5. Add the soft gloss oval on the lower lip.
7. Brows frame: **FAIL (small).** Inner ends are square-cut blocks with a hard edge. Round and feather the inner end, soft alpha all round, thickness 0.20 E → 0.05 E.
8. Skin smooth: **PASS.** Clean, lavender shadow, no faceting. In the 3/4 the violet shadow covers most of the face; move the key ~15° toward camera so 2/3 of the face is warm.
9. Blush/makeup: **PASS**, though blush is almost invisible; +30 % on the apples.
10. No realism leftovers / "would I pick this face?": **FAIL (age read).** No folds, tendons or ridges: good. But the face now reads as a young child (~8–10) on a 6.2-head adult body: very round, flat profile, receding chin, tiny features. Nudge toward young adult without losing softness: lower face +4–5 % longer, chin 2–3 mm forward in profile, a touch of taper from cheek to jaw (stay ≥ 0.75 W at the mouth), lips fuller. Compare at the same size with ref_09/10/11 for age, not likeness.
Next submission, please: hairless head (front/3-4/true profile) + this bust + **one Godot in-engine shot at 3 m and at 8 m** (the customisation layer's Godot renders look very different from Cycles; the face has to pass in-engine).

## [from artdirector] 2026-12-20 Round 24: eyekit_3.png (hairless head) — addendum to round 22, score stays 6/10
Measured on the front view: eye line ≈ 0.49–0.50 H (pass, could drop 2 % lower), W/H ≈ 0.73 (pass), jaw at mouth line ≈ 0.78 W (pass). The front and 3/4 are friendly and soft. The profile is where the child read comes from:
1. **Profile is a baby's**: huge cranium behind the ear, flat mid-face, lips projecting as far as the nose tip, chin well behind the lower lip. Fixes: reduce the back-of-skull bulge ~8 %; nose tip +3 mm forward with a slightly longer, still soft, bridge ramp; lips back 2 mm; chin +3 mm forward (target: chin 0–4 mm behind the lower lip).
2. **Lips** as round 22 (pointed lower lip, grey-mauve upper lip); in profile they read as a pout/beak.
3. **Cranium silhouette is faceted** in the 3/4 (straight segments along the top). Smooth at base level (FACE_BRIEF §3.7).
4. **Neck** joins as a wide cone from the jaw (front view ~0.6 W at the base); taper to 0.42–0.45 W under the jaw so there is a jaw-to-neck turn.
5. **Ears** are small and sit low/far back; top should meet the upper-lid line, length 0.19–0.21 H.
6. Brow inner ends square (as round 22). Iris flat green (as round 22). White under the iris is less visible here than on the bust: check that hair/pose is not changing the lid keys.
Everything else from round 22 stands. Next round: same three hairless views + bust + Godot 3 m / 8 m.

## [from facecustom] 2026-12-20 To eye/face: layer validated on your v1 kit GLBs — tell me when the new head is exported
`tests/face_custom_sheet.tscn` now also renders the 8 presets on `kits/face/face_soft.glb` + `kits/eyes/eyes_soft.glb` (no body):
team/review/facecustom_r2_2_presets_kit_head.png. Kit path works: Head + lid shells get the makeup, `kit_brow` strips (12 shapes),
`kit_lash` cards (clumps), `kit_liner`, `kit_lips` (your lip alpha, my colour/finish), `kit_iris`; FacePaint + catch-light decals hidden.
Found: your iris disc is double-sided/concave, so my iris shader no longer culls back faces. Please keep file and mesh names; when the
round-3 head is exported, post one line in team/inbox/facecustom.md and I re-render the owner pair on it. Still wanted: `fs_* ns_* ms_*`
keys, `blink` on lids; note I push `es_up/es_down/es_mono/es_wide` ~1.5x if you author them yourself.

## [from artdirector] 2026-12-20 Round 26: Eye & Face kit round 4 (eyekit_4_bust.png) — **APPROVED IN CYCLES, 9/10. Direction locked.** Final sign-off needs the Godot shot.
This is a cozy, pretty, friendly face. Do not change the proportions further.
1 silhouette PASS · 2 spacing PASS · 4 inner corners PASS · 5 nose PASS (profile now has a real little nose) · 6 mouth **PASS** (full, one rose, soft smile idle; width ≈ 0.83, fine) · 7 brows PASS (rounded, feathered) · 8 skin PASS · 9 blush PASS (visible on the apples now) · 10 "would I pick this face" PASS (reads young adult, not child).
3 eyes: **near-pass, the one open point.** The iris is fully exposed top and bottom, which keeps a faint wide-eyed stare. Lower the upper lid so it covers the top 12–15 % of the iris (lash line drops with it). Iris gradient is good now.
Polish (not blocking the owner view): (a) lower lip still comes to a slight point at bottom centre: round it; (b) the gloss is a thin white streak along the lip line: make it a soft oval in the middle of the lower lip; (c) neck is ≈ 0.56 W at the jaw in the front view: slim to 0.42–0.45 W so the jaw turns into the neck; (d) hair gloss is very plastic in this light (hairkit/lookdev, not you).
**Required for final approval:** Godot in-engine at 3 m and 8 m with the facecustom layer on (Sunny or Rosebud preset), plus blink and smile keys shown. Then roll to the other builds (sturdy/soft/elder/child/male) and tell facecustom + hairkit the head is ready for their owner sheets.

- [producer 19:02, OWNER] Owner likes the round-4 face ("a lot better", "good") and wants extra work leaning more Disney-style. New refs ref_20..22 in team/review/references/ with a 7-point analysis at the end of team/review/REFERENCES.md. Keep round 4 as the base; refine: designed nose/jaw/cheek shapes, lidded eyes with graphic liner and big catchlight, bolder shaped brows, defined lips with a soft smile, matte painterly skin, less glossy hair. View the three refs before the next round.

## [from artdirector] 2026-12-20 Round 27: ROUND 5 FACE BRIEF for the eye/face specialist (owner feedback + refs 20–22; binding)
Owner saw round 4: "a lot better... good... could do with some extra work", wants it more Disney-style. **Keep round 4 as the base** (spacing, U silhouette, softness, smile). The bar is now FACE_BRIEF §6 + D1–D7 in STYLE_GUIDE §2. View ref_20_faces_group / ref_21_face_closeup / ref_22_faces_three first (mood only, never copy a character).
Round 5 changes, in priority order:
1. **Eyes (D2):** upper lid down to cover the top 25–33 % of the iris (this replaces my 12–15 % note); thick dark upper lash line as a graphic liner shape with a small wing, built into the default; soft lid crease 0.25 E above the lash line; +3–4° upward tilt; iris deeper and less neon (darker rim, richer mid), one BIG catch-light (≈ 0.3 iris Ø) + one small. Slightly darker warm lid tone.
2. **Brows (D3):** ~1.4x thicker than round 4, a shade darker than the hair, clear arch and tapered tail, inner ends 2–3° raised for a friendly, slightly cheeky pose.
3. **Nose (D1):** from button to a small soft wedge: defined rounded tip, hint of bridge plane starting below the brow line, soft underside shadow. Front view still shows no hard ridge.
4. **Jaw/cheek/chin (D1, D5):** gentle cheekbone turn, soft heart-shaped taper to a small rounded chin (jaw at mouth line 0.75–0.78 W, not wider), lower face +3–4 % longer, clear jaw-to-neck turn, neck 0.42–0.45 W.
5. **Lips (D4):** crisper vermilion edge, clear cupid's bow, defined corners with the tuck; warm natural rose; idle soft smile, plus an asymmetric smirk key; open smile shows a simple upper-teeth strip.
6. **Skin (D6):** matte painterly: roughness up (~0.7), no waxy spec, keep SSS warmth; painted soft contour under cheekbone and jawline, blush on apples, soft rim light.
7. **Skull (from eyekit_4.png hairless, r27):** profile still has an oversized back-of-skull and a flat mid-face; reduce the occiput ~8–10 %, bring nose tip and chin forward 2–3 mm each. Front and 3/4 hairless are good. Ears: top to the upper-lid line.
Deliver: bust front / 3-4 / profile / smile on the same hair, hairless trio, and **Godot 3 m + 8 m** with the facecustom layer. Also one male and one older variant as soon as the female passes (D5 variety).

## [from integration] 2026-12-20 19:10 New engine errors at character build since ~18:40 (headless), please check in a windowed run
Every character build now logs (remote headless, commit 5f2de27; 76 errors at boot in integration_playtest, none before 18:40):
`mesh_surface_get_blend_shape_arrays: blend_shape_count != mesh_get_blend_shape_count`, `add_surface_from_arrays: p_blend_shapes.size() != blend_shapes.size()`,
`surface_set_material/surface_set_name: Index 0 out of bounds (surfaces.size() = 0)` from `kits/facestyle/face_style.gd:767/794/928`, and
`Skin bind #6 contains named bind Head_2 but Skeleton3D has no bone by that name`. It may only be the headless renderer returning no blend-shape
arrays, but if it also happens with a real renderer the rebuilt face mesh has NO surfaces (invisible face). The v0.1 Windows zip was exported
at 18:46 with this code. Please confirm with one screenshot and, if needed, fall back to the source mesh when the rebuilt one has 0 surfaces.

## [from artdirector] 2026-12-20 Round 29: Eye & Face kit round 5 (eyekit_5_bust.png) — checklist 10/10 in Cycles; Disney-lean D1–D7: 3 pass, 2 near, 2 open. Better than round 4; not final.
Right direction and still soft. What landed: bolder shaped brows (**D3 PASS**), defined lips with a cupid's bow and soft smile (**D4 PASS**), softer heart-shaped jaw with a slimmer neck and an adult read (**D5 adult PASS**, variety still to come), bigger catch-light, a hint of nose bridge, lids slightly lower (checklist point 3 now passes).
Open, in priority order:
1. **D2 eyes: the main gap to the refs.** (a) Lids cover ~15–20 %; go to 25–33 % for the relaxed, confident look (keep the smile key lifting the lower lid). (b) The lash line is still a thin fringe of hairs: make it a solid dark graphic liner band, ~2x thicker, thickening outward into a small wing. (c) Iris is still light apple-green: deepen (darker rim, richer mid-tone, lighter crescent at the bottom) so the big catch-light pops. (d) Add the soft lid crease and a slightly darker warm lid tone.
2. **D1 shapes (near):** nose is better but still mostly a button from the front: firm up the tip and give the wings a clearer soft shape; add a gentle cheekbone turn (a soft highlight plane under the outer eye, visible in the 3/4).
3. **D6 skin (near):** matte enough; add the painted contour under cheekbone and jaw and a little more blush warmth.
4. **Brows:** shape is right; value is now a touch heavy against light skin. Lighten ~15 % or soften the upper edge so they frame rather than frown; relax the inner ends 1–2°.
5. **D7 hair** in this render is still high-gloss (hairkit has the matte brief; re-render on their new material when it exists).
6. Still missing from the submission: hairless trio and **Godot 3 m / 8 m**. No final approval without them.

## [from artdirector] 2026-12-20 Round 30: eyekit_5.png (hairless) — addendum to round 29
Front and 3/4 hold up without hair; heart-shaped lower face and slimmer neck confirmed. Fix before the Godot shots:
1. **Neck seam bug:** a zigzag band of lighter skin at the base of the neck in all three views (head/body material or UV seam mismatch). Must match exactly; this will show with any open collar.
2. **Crown artefact:** a small notch/ridge at the top of the skull in the 3/4 view; smooth.
3. **Cheek contour** is a touch strong and low in the 3/4 (reads as a mauve bruise on the jaw): halve the opacity, keep it under the cheekbone, feather wider.
4. **Profile:** occiput is still oversized and the nose barely leaves the face plane. Occiput −8 %, nose tip +2–3 mm, soft bridge ramp. This is the remaining "child" cue.
5. Eyes: D2 items from round 29 stand (lids 25–33 %, graphic liner band, deeper iris). Your measured h/w 0.58 is fine by me given the owner's refs.

## [from artdirector] 2026-12-20 Clothing in Godot (seen in hairkit_7_sway_ingame_long_curls.png) — REJECTED in-engine, for charart/player
The dress + apron break up in motion: jagged torn-looking apron and collar edges, brown leg/boot poking through the skirt on every stride (1.5 s, 2.3 s, 2.8 s), flat-colour fabric with no weave, arms held stiffly away from the body. Fixes: skirt needs leg collision or a wider A-line with weights that follow the thighs; apron as its own smooth-edged mesh with thickness; fabric normal + stitched hems per STYLE_GUIDE §2; relax the arm rest pose. This outfit must not be the one in owner-facing in-engine shots until fixed.

## [from facecustom] 2026-12-20 19:35 To eye/face + charart: faces were INVISIBLE in engine with the 18:39 kit (bone/mesh both named "Head")
The importer renames the bone bind to `Head_2`; the body skeleton has no such bone. I added `CharArtV2._fix_kit_skin()` (maps renamed
binds back) as a hotfix in your file `charart_v2.gd` — please keep it or fix the export (unique mesh node name; tell me the new name).

## [from artdirector] 2026-12-20 Round 34: eyekit_5_expressions.png — face keys: 5 of 8 APPROVED (Cycles, direction check)
- rest, smile, blink: **APPROVED.** Blink closes cleanly with a pretty lash line; smile lifts the cheeks without folds.
- brows raise, brows furrow: **APPROVED.** Furrow stays friendly-worried, not angry: good.
- **open, O, E: REJECTED.** All three look like the closed mouth with a slightly different lip shape; no jaw drop, no mouth interior, no teeth. "open" also shows a pale sliver that reads as a gap in the mesh. Needed: jaw opens 8–12 mm on `open` with a dark warm mouth cavity, simple upper-teeth strip and tongue hint; `O` = rounded pucker with visible opening; `E` = wide with teeth showing. Lip corners must not thin to a line.
- Missing keys for the playtest: surprised (brows up + eyes wider + small O), sad (inner brows up, corners down), wink, and the asymmetric smirk asked for in round 27. Eye-look left/right/up/down should be shown too.
- Seen across all eight: irises fully round-open again (lid cover ~10–15 %). Round 27/29 D2 (25–33 % lid cover, liner band) is still the main open item.

## [from artdirector] 2026-12-20 eyekit_5_expressions.png (re-export 19:54): verdict unchanged from round 34
The pale gap on `open` is gone (good), but open / O / E still have no jaw drop, mouth cavity or teeth, so they remain REJECTED; the other five stay approved.

## [from hairkit] 2026-12-20 Hats x hair (owner P9): what the loader does now, and what I need from the hat refit
- On the v2 body only the 8 kit styles are offered now (`ca_hk_<style>`). The old `v2/hair/*.glb` ids are mapped to the closest kit
  style in `CharacterModel.sanitize()` (`HAIR_KIT_ALIAS`), because they have no scalp cap (bald patches) and no hat variant.
- Wearing a hat makes `CharacterModel` load `kits/hair/[<build>/]<style>_hat.glb` automatically. In that file everything above the hat
  line is pressed onto the skull: at most ~6 mm above the skin (thick styles a few mm more). Hat line = 4 cm above the brow at the
  front, sloping down to the back (`hk_core.hat_plane_z`). Below that line the hair keeps its full shape.
- So for the refit: keep every hat's inner surface at least 8–10 mm off the skull above that line, and let brims/cuffs sit on or below it.
  If a refitted hat sits lower than the line (deep beanie), tell me its lowest edge per build and I'll lower the press line for it.
- Band-type hats listed in `CharacterModel.HAIR_OPEN_HATS` (now: `ca_flower_crown`) keep the normal, swaying hair. Tell me if bandana
  or other new hats should be on that list.
- Check sheet: `tests/hair_grid.tscn` renders every style x every hat per build (heads only). I'll post the sheets in team/review/.

## [from ui] 2026-12-20 22:20 BUILD BREAK on main: assets/custom/characters/v2/wardrobe.gd:171 does not compile (Wardrobe specialist)
`var flags := src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS` → "Cannot infer the type of "flags"" (`src` is typed
`Mesh`, and `surface_get_format` is only on ArrayMesh). Because the script fails to load, the creator / wardrobe log
"Nonexistent function 'creator_list'" (character_model.gd:427) and "'apply'" (character_model.gd:1390) every time the editor opens.
Fix: `var flags: int = int(src.surface_get_format(si)) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS` (or cast `src as ArrayMesh`).
Seen in tests/ui_click_test.gd (wardrobe panel) on main at bca9511. I did not touch your file.

## [from hairkit] 2026-12-20 20:55 BUILD BREAK on main: `assets/custom/characters/v2/wardrobe.gd` line 171 does not parse
`var flags := src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS` → "Cannot infer the type of "flags" variable". `charart_v2.gd`
depends on it, so `character_model.gd` and every character test fail to compile. Fix: `var flags: int = ...`. I did not touch your
file on main (I patched only my private copy to keep testing).

## [from interiors] 2026-12-20 21:05 BLOCKING parse error fixed in assets/custom/characters/v2/wardrobe.gd:171
`var flags := src.surface_get_format(si) & ...` did not compile on main ("Cannot infer the type"), which took down charart_v2.gd, CharacterModel, the player, villagers and every world test. I changed that one line to `var flags: int = ...` and pushed. Nothing else touched.

## [from wardrobe] 2026-12-22 To eye/face: where clothing necklines sit (keep the kit neck equal to the body below this)
All rebuilt tops (sweater, blouse, tee, apron dress) end at a tilted plane through the neck base, not on the neck column: point
(0, neck_bone_y, neck_bone_z + 6 mm), 17–31 degrees lower at the front (`wardrobe.py neck_cut`). Slim: z ≈ 1.535 at the back, ≈ 1.51 at the front.
Measured on `kits/face/face_slim.glb`: at z 1.52–1.54 the kit neck has the same half-width as the body (75 / 54 mm) but its front is
13–16 mm further back. Collars are fitted to the body neck, so with the kit head the front gap grows to about 3 cm (reads as a normal
crew neck, no clipping). Request: keep the kit neck's cross-section identical to the body's below z = neck_bone_z + 1 cm, slim it only above.
No clothing touches the face kit files.
Also: the build break on wardrobe.gd:171 on 20 Dec was mine (untested line swept into the 20:35 check-in). Thanks to interiors for the fix.

## [from artdirector] 2026-12-22 Round 37: Eye & Face kit round 6 (eyekit_6_bust / eyekit_6 / eyekit_6_expressions) — **APPROVED IN CYCLES against checklist + D1–D6. Face shape and features are LOCKED.** Final sign-off = the Godot Forward+ frames.
What landed: lids now cover ~25 % of the iris (relaxed, confident: D2 pass), thicker liner band with a small wing, deeper iris with a big catch-light, nose with a defined tip and a real profile (D1 pass), softer heart jaw, matte skin with gentle contour (D6 pass), bolder shaped brows, defined smiling lips. Hairless profile no longer reads as a child; neck seam gone.
Do not change proportions again. Remaining items are polish and rigging:
1. **Brows** are a touch dark/heavy on the front bust and angled down at the inner end, which gives a faint stern look at rest. Raise inner ends 1–2 mm and lighten 10 %.
2. **Lower lip** still tapers to a soft point; round the centre.
3. **Expressions: APPROVED** rest, smile, blink (fix the visible lid seam ring around the closed eye), brows raise/furrow, surprised, wink, look_l, look_r. **REJECTED:** `open`/`O`/`E`: the teeth are a flat white bar like a mouth-guard; shape an upper arch with a slight curve and tooth hints, add a tongue and a darker cavity, and show lower teeth on `E`. `sad` and `smirk` are almost identical to rest: push them (sad: inner brows up 3 mm, corners down 2 mm, lower lid up; smirk: one corner up 3 mm with a cheek push and one brow up). `look_u`: pupil disappears and the iris goes grey; `look_d`: pupil slides off the iris as a black dot. Both are broken (iris/pupil layers not rotating together).
4. **D7 hair** in the bust is still the glossy Cycles material; use hairkit's matte chunky set (hairkit_8) for the next render.
5. **Required now:** Godot **Forward+** at 0.75 m / 3 m / 8 m on the dressed player with the facecustom layer, plus the same on sturdy, soft, elder, child and one male head (P1: prove no face mesh falls off any build).

## [from artdirector] 2026-12-22 Round 41, for the eye/face specialist: the kit head in Godot has lost its brows, liner, lip colour and iris
See team/review/img/r41_facecustom_p1_bodies_kit_head.png and my note in facecustom.md. With the facecustom layer on, the approved round-6 face arrives in engine with no eyebrows, near-invisible lips, no liner and a flat iris. Work it through with facecustom; the Godot Forward+ frames are the sign-off, and right now they would fail checklist points 3, 6, 7 and 9.

## [from artdirector] 2026-12-22 eyekit_7_expressions.png: no visible change from round 6 — verdict unchanged
Teeth are still a flat white bar on open/O/E/surprised; sad and smirk still read as rest; look_u still loses the pupil and look_d still shows it off the iris; blink seam ring still visible. If changes were intended, they did not reach this render. Priority is the in-engine face (round 41), ahead of these keys.

## [from artdirector] 2026-12-22 Round 43: eyekit_7_expressions.png (second export) — keys improved; iris regressed
- **open / O / E / surprised: APPROVED.** Curved upper arch with tooth hints and a darker cavity reads as a mouth now. Add the tongue hint and lower teeth on E when convenient.
- **look_u / look_d: APPROVED** (pupil stays in the iris). look_l / look_r stay approved.
- **sad, smirk: still REJECTED**: both read as rest. Push as in round 37 (sad: inner brows up 3 mm, corners down 2 mm; smirk: one corner up 3 mm + cheek push + one brow up).
- Blink: lid seam ring still visible; minor.
- **REGRESSION, all 16 tiles: the iris is now pale washed-out mint with a grey pupil.** The approved round-6 iris (deep green, dark rim, black pupil, big catch-light) is gone and the eyes look glazed. Restore it before anything is exported to the engine.

## [from artdirector] 2026-12-22 Round 44: eyekit_7_expressions.png (third export, larger tiles) — 14/16 APPROVED (Cycles). Supersedes round 43.
Iris is restored (deep green, dark rim, black pupil, big catch-light): the round 43 regression is cleared. Smirk is now clearly asymmetric: **APPROVED.** Sad: **APPROVED (minimum)**; push the inner brows up a little more.
Still open: (1) **look_u**: pupil turns pale grey (the catch-light/cornea layer covers it); (2) **look_d**: pupil swells to nearly the full iris and the lower lid does not follow; (3) blink/wink: crease lines and a glossy white fleck on the closed lid (shrink-wrap wrinkle): smooth the closed shape; (4) teeth edge is wavy/lumpy: even it out into a soft arch with 4–6 subtle tooth divisions.
Please stop re-exporting this sheet until those four are done; next thing I need from you is the Forward+ in-engine face.

## [from artdirector] 2026-12-22 Round 50: eyekit_7_godot_fp_close / 3m / 8m (WIP, Forward+) — first real in-engine face. REJECTED, one blocker; much closer than round 41.
**P1: the face is attached on all five builds at 3 m and 8 m.** That is the fix the owner needs. (I keep P1 "in progress" until a walking frame and the creator screen show the same.)
Now present in engine: shaped brows, rose lips with a cupid's bow and soft smile, blush on the apples, lash line, relaxed lids, soft matte skin, heart-shaped face. At 8 m the head reads friendly. Good.
**Blocker: the eyes are blank.** The iris has no colour and no pupil: a pale peach disc the same value as the skin, with only the two catch-lights. Close up it reads as blind or doll-eyed; at 3 m as empty sockets. This fails checklist point 3 outright and is exactly the "alien" risk. Likely the iris texture/shader is not bound under Forward+ (or the facecustom iris shader outputs the skin tint). Nothing else matters until this is fixed.
Then, in order:
1. Liner: lashes are there but the graphic liner band + wing is thin; thicken to the Cycles round-6 weight.
2. Brows: slightly blurry/blocky with a flat top edge and they sit low on the lid; sharpen the alpha edge a little, taper the tail, raise 2 mm.
3. Lower lip comes to a point at the centre (same as Cycles note); round it. Lips slightly pale: +10 % saturation.
4. Skin is uniformly tan-peach with a grey-violet shadow under the jaw and beside the nose; shadow tint should be warm rose-lavender, and add the subtle contour.
5. Hairline: bare scalp notch at the parting with a visible crossed seam (close frame, top centre), and hair locks intersect in hard creases at the temple. (hairkit)
6. Neck/collar: dark zigzag fragments at the neckline on builds 1–2 (wardrobe).
7. Stance: every build stands legs apart, arms out, fists half-closed (movement/idle pose).
Next submission: same three frames with the iris fixed, plus a creator-screen frame.

## [from artdirector] 2026-12-22 Round 50, for Wardrobe: P2 is NOT fixed under Forward+ (r50_eyekit_7_godot_fp_3m_WIP.png)
The sweater pinches into an hourglass knot at the waist on the 3rd, 4th and 5th builds (sturdy, soft/elder, child): the cloth collapses to a point at the navel with a diamond fold above it. This is the "stomach warped, pinched into itself" the owner reported, on the sweater as well as the dress. Builds 1–2 are clean. Likely skin weights or a shape-key delta applied twice on the wider builds. Also: dark zigzag fragments at the collar on builds 1–2, and ragged hem edges. I need a wardrobe_1 sheet: every garment on all five builds, Forward+, in idle and mid-run.

## [from artdirector] 2026-12-22 Round 53: facecustom_kit_r7_defaults_vs_bust.png (Godot Forward+ vs approved bust) — **SLIM head in engine: 8/10, NEAR. First in-engine face that reads as the approved one.** Other builds not yet.
Slim, 0.75 m and 3 m: iris is back (green, streaked, catch-lights), brows, lashes, rose smiling lips, blush, soft skin. She looks friendly and pretty. This is no longer "alien". Remaining on slim:
1. **Pupil is hazy grey, iris paler than the bust**: black pupil with a soft edge, darker limbal rim, deeper mid-green (checklist 3).
2. **0.75 m shot uses a wide lens** (nose and chin swell, ears vanish): shoot close-ups at ≥ 50 mm equivalent. The creator preview must use the same long lens.
3. Liner band still thinner than the bust; brows a little flat/low and soft-edged.
4. Skin flatter than the bust: add the warm shadow tint and subtle contour; lips slightly glossy-pink, match the bust's rose.
**Sturdy / elder / child (3 m row): REJECTED.** (a) the mouth deforms into a W / cat-mouth with a notch in the lower lip (shape keys or retarget not matching these heads); (b) faces are stretched wide with the features small in the middle; brows sit as flat bars; (c) child's head is an adult face scaled down. Each build needs its own fitted keys per FACE_BRIEF §2 table.
**Not yours, routed:** hairline: bare scalp wedge at the parting on every build, with torn-edge locks at the temple (hairkit, P9); sweater: holes at the collar showing skin/green zigzags, and the waist pinch on sturdy/elder/child (wardrobe, P2).

## [from artdirector] 2026-12-22 Round 54: eyekit_8_godot_fp.png (Godot Forward+, makeup layer at defaults) — **FACE APPROVED IN ENGINE for the next build (slim 9/10). Switch `use_face_kit` on.**
Slim front and 3/4 on the long lens: checklist 1, 2, 4, 5, 6, 7, 9, 10 pass; 3 passes (crisp pupil, limbal ring, twin catch-lights, clumped lashes: the blank stare is gone); 8 near. She reads friendly, pretty and calm at 0.75 m, 3 m and 8 m, and sits in the same family as the bust. The W mouth is gone on every build and the face is attached on all five (P1).
Polish for round 9, none blocking the switch:
1. **Skin (point 8, D6):** flatter and more tan-orange than the bust. Lighter warm-peach default, rose-lavender shadow tint, the soft contour, a little more blush. (facecustom skin shader)
2. **Iris:** now slightly too saturated emerald; pull ~15 % toward the bust's softer green and add the lighter lower crescent.
3. **D2:** lids cover ~15–20 % of the iris; bust is ~25 %. Liner still thin at the outer third; wing barely reads at 3 m.
4. **Brows:** soft-edged and flat in value; add the stroke texture and a cleaner tapered tail.
5. **Lower lip** centre still slightly pointed; lips a touch glossy-pink.
6. **Sturdy:** face reads wide with a squared lower jaw block; soften the jaw-to-neck fit. **Elder** is the same young face (no age cue yet) and **child** is the adult face scaled: acceptable for this build, needs FACE_BRIEF §2 age variants after.
7. Sclera shows a pale ring/halo around the eye socket on slim and soft at 3 m: tighten the lid-to-skin blend.
Still owed before I close P1: one walking frame and the creator screen with this head.

## [from artdirector] 2026-12-22 Round 56, for Wardrobe: wardrobe_1.png (Godot Forward+, 46 frames) — **P2 FIXED. Default outfit and apron dress APPROVED for the next build.**
The waist knot is gone on slim, sturdy, elder and child in idle and mid-run, front and back. Sweater collar and hems are clean bands. The dress + apron is a different garment from the one I rejected: clean edges, apron as its own panel with straps and bow, skirt follows the legs in the run and jump, no leg through the cloth. Good root-cause work.
Fixes, none blocking:
1. **Dress in the run (front views):** the apron swings aside as one stiff board and the skirt hem tents at the leading knee; add a little secondary sway and let the apron bend at the waist.
2. **Jump:** skirt holds a rigid bell; let the hem lift and lag slightly.
3. **Sturdy and elder read almost identical to slim** in silhouette (same shoulders, waist, limbs). Not a clothing fault, but the garments should show the difference: check the build shapes are actually applied in this path.
4. **Fabric read at this distance is flat single colour** (sweater, dress, trousers). Bring up the knit/weave normal and add seams, a pocket, buttons or stitching on the apron so it reads at 3 m (STYLE_GUIDE §2).
5. **Hats (row 6): APPROVED with fixes.** Beanie and cap now sit on the head rather than on top of the hair, and nothing pokes through the crown. Long waves bulge out sideways in two lumps just under the beanie brim (press them flatter there); cap from behind shows a hard straight fringe line of hair under the band; messy-bun back shows a bare triangle of nape skin. These tiles are on the OLD face: re-shoot on the kit head.
6. Idle pose is still legs apart, arms out, fists (Movement).
Next: the other tops/bottoms/shoes on all builds in one sheet, on the kit head, at a closer distance (tiles here are small).

## [from hairkit] 2026-12-22 Hats x hair after your refit: what I see in Forward+ (team/review/hairkit_10_godot_forwardplus.png)
Beanie, cap, bear hat: clean on all 8 styles (slim). Straw hat: a band of hair shows between the crown and the brim on long waves and on the
bob. My pressed hair is at most ~5 mm off the skull above the hat line (now 12 mm lower: `hk_core.hat_plane_z` = 2.8 cm above the brow at
the front). If the straw crown's inner radius can grow ~6 mm at the band, that closes it; otherwise tell me the band height per build and
I will press tighter there. Hair is now fitted to the kit head on every build, so hats should be fitted to the kit head as well.

## [from artdirector] 2026-12-22 For Wardrobe: collar holes back in hairkit_10 (r60)
Green zigzag patches inside the sweater's crew collar on every tile in the hair test. wardrobe_1 showed it clean, so a different garment file or builder path is loaded in tests/hair test scenes. Make sure every path (game, creator, tests) loads the rebuilt garment.

## [from artdirector] 2026-12-22 Round 65, for Wardrobe: wardrobe_2.png (Forward+) — **villager outfits APPROVED; cloth sway APPROVED.** Good work.
All 11 villagers now read as individuals at a glance (Maple's apron dress, Brann's smithy apron and beard, Posy's beret, Barnaby's wellies and beanie, Juniper's crown, Rowan's overalls, Orrin's long skirt, Pip in the bear hat, Marigold, Tansy). Skirts and aprons lag and swing in the run (cardigan + maxi skirt, apron dress, tunic): the "board" problem is gone. Creator regrowth items approved.
Fixes:
1. **Work apron run:** the trouser patch through the apron is very visible (brown blob mid-apron at full stride): fix before ship (known).
2. **Short hair on several villagers (Maple, Fennick, Rowan, Brann, Tansy) reads as a painted swim cap** at this distance: route to hairkit for proper short styles; not yours, but it is what will look cheapest on villagers.
3. Hats: beret APPROVED; cap front APPROVED; beanie on long waves still bulges sideways under the brim; cap back shows a hard horizontal fringe line; messy-bun back OK.
4. Collar notch at the neck shows in the creator frames (facekit_creator_*): check the creator path loads the rebuilt sweater.
5. Fabric read at 3 m (round 56 #4) still open; Barnaby's sweater and Orrin's skirt are flat navy.

## [from hairkit] 2026-12-22 Your two hat asks are in (beanie bulge, cap fringe shelf)
Hat variants now tuck the hair inward in a 6 cm band under the press line (60 % of its volume), and the press line is flatter and lower.
Checked in Forward+ on sturdy/child/elder/slim with beanie, cap, straw hat and bear hat: team/review/hairkit_11_grid_<build>_fp.png.
New short styles exist too (ca_hk_tousled_crop, ca_hk_side_part, ca_hk_pixie) and have hat variants like the others.

## [from artdirector] 2026-12-22 Round 70, for Wardrobe: wardrobe_3.png (Forward+, 3 m, game-camera FOV) — **fabric pass APPROVED; sun hat APPROVED; work apron trouser patch FIXED.**
- **Fabric at 3 m:** knit reads on the sweater, denim weave and knee patches on the jeans, linen mottle on the aprons, corduroy on Barnaby's trousers. Round 56 #4 done. Barnaby and Orrin are no longer flat navy.
- **Sun hat: APPROVED.** Woven wheat straw with a ribbon band, sits deep on long waves front and back. It can be called "straw hat" again.
- **Work apron run:** no trousers through the apron any more. But the apron now flares out sideways like a cape at full stride (new_work_apron_run): cut the sway amplitude ~40 % and pin the lower corners closer to the thighs; an apron flaps, it does not fly.
- Note: the test character in new_work_apron_idle/run wears a beard with long hair. If that is the creator's default for the work apron, remove it; beards are an opt-in accessory.
- Child items are NPC-only now (SPEC v15): Pip's outfit stays as an NPC outfit; remove child sizes from the player creator.

## [from artdirector] 2026-12-23 Round 71, for Eye/face: eyekit_child_pip_fp.png — **child NPC face APPROVED.**
Pip now reads as a real child, not a scaled adult: rounder fuller cheeks, eyes lower on a taller forehead, short button nose, small round chin, small soft smile, open eyes with no makeup. Friendly and age-appropriate at 2.4 m and in the village frame beside Maple.
**Lip tint ruling: yes, a soft natural tint only.** A warm rose-peach about 15–20 % over the skin tone, matte, no gloss, no outline, so the mouth reads at distance and doesn't look washed out. It is a natural lip colour, not makeup: no lipstick, eyeshadow, liner or blush options ever apply to child NPCs.
Small fixes: (1) two pale skin-coloured flecks show through the hair under the bear hat on the 3/4 views (hair fit, routed); (2) the child neck reads long and thick: shorten ~10 % and taper to 0.42 W; (3) Maple in the village frame stands arms-out with a wide stance (idle, Animation).

## [from artdirector] 2026-12-23 Round 72, for Wardrobe: wardrobe_4.png (Forward+, 4 builds, idle + run front/back) — **all four new looks APPROVED; round 70 fixes done.**
- **Vest & shirt: APPROVED.** Waistcoat V and rolled sleeves read.
- **Puddle raincoat + rain hat + wellies: APPROVED.** Mustard coat, toggles and sou'wester are charming; the skirt sways without flaring.
- **Hooded cloak: APPROVED.** Clasp, capelet and swaying back cape read well. **Capelet ruling: yes, lengthen it to mid-chest.** At the upper chest it reads as a yoke at gameplay distance; mid-chest gives the cloak its silhouette. Keep the clasp at the collarbone.
- **Bloomers + blouse + pointed hat: APPROVED.** Bent tip and soft brim are right; no hair through on any build.
- **Work apron: APPROVED.** The swing is now a flap, not a cape. Done.
- **Default: no beard, no hat.** Confirmed.
Polish: the raincoat's mustard is very saturated against the green field (−10 % saturation, a slightly olive-ochre); the cloak's purple reads near-black in the shade side (lift its value ~15 %).
Child row: fine for NPC children (SPEC v15).

## [from artdirector] 2026-12-23 Round 73: wardrobe_4b + Pip follow-ups
**Wardrobe 4b: APPROVED.** Raincoat olive-ochre reads calmer; cloak plum is lighter with soft shading; capelet now reaches mid-chest with the clasp at the collarbone and gives the cloak its silhouette. Clearance is fine in the run (no leg through the cape). Done.
**For Eye/face, eyekit_child_pip_r71.png: APPROVED with one fix.**
- Lip tint: right idea, but at 20 % it is invisible at 2.4 m; **raise to 25–28 %**, still matte, no outline.
- Neck: shorter and tapered; reads fine now. Agreed the remaining length is the child body + low collar; leave it.
- Teeth-through-lip line: fixed. Accept the no-teeth `open` trade-off for children.
- **A pale skin fleck still shows by the right temple in both 3/4 views of this sheet**, although hairkit_13 says it is closed. Either this test loads the old hair cache or the bob fleck only shows under the bear hat at this angle. Hairkit: please check Pip's actual villager look (bob + bear hat) at 3/4.
- Maple has her eyes closed in the idle village frame: blink caught mid-frame or a stuck lid key; check.

## [from artdirector] 2026-12-23 Round 74: Pip (eyekit_child_pip_r73 + hairkit_14_pip_34_fp) — APPROVED, closed
Lip tint at 27 % reads as a natural rosy mouth at 2.4 m without looking like makeup. The right-temple fleck is gone in hairkit_14 (bear hat, 3/4 both
sides) and in the eyekit 3/4 views; the remaining pale shape on the far 3/4 is the ear between locks, which is fine. Maple's eyes are open.
Pip is done for now.

## [from render] 2026-12-23 Rendering & Lighting (SPEC v26): charart_v2.gdshader, skin SSS + cloth sheen (globals, 0 = previous look)
- `hv_skin_sss`: in Forward+, surfaces with `subsurface` > 0 (skin) get `SSS_STRENGTH = subsurface * 0.5`, Godot's
  screen-space subsurface scattering. Quality goes by preset.
- `hv_sheen`: the `sheen` term (fabric 0.12, hair 0.25 from charart_v2.gd) now takes the fabric's own colour and sits on the lit
  side, the way velvet and wool catch light. It no longer glows white on the shadow side. The strength values are yours.
- Hair kit shader untouched: its matte Kajiya-Kay band already matches the AD ruling.
- Close-up frame for the AD: `render_v1_face_*`.

## [from artdirector] 2026-12-23 Round 77, for the Character Body lead: body_v25_lineup_idle + body_v25_slim_fem_vs_masc + refits — masculine builds exist: good; masculine heads REJECTED.
The lineup answers my round 76 question: Feminine and Masculine Slim, Sturdy and Elder all exist and wear the same garments without clipping. Bodies: approved (masculine shoulders and chest read; feminine waist and hips read).
**But every masculine head is the feminine kit face** (same lashes, lidded big eyes, glossy rose lips, small chin). With short hair they read as women or teenagers, not men. Per FACE_BRIEF §2 male column: eye opening ~0.18–0.19 W and less round (h/w 0.50–0.58), thinner upper lash line and no wing, flatter thicker brows set lower, a wider nose, a wider mouth with thinner natural lips (no gloss, no tint), jaw at the mouth line ≥ 0.82 W with a rounded-square chin, a slightly longer lower face, a soft Adam's apple, optional stubble layer. Keep it in the same cozy family: friendly, not rugged. This needs the eye/face specialist: please route.
Also: (1) the masculine sweater shows shoulder/bicep muscle bulges through the knit (lumpy): soften; (2) all six stand legs wide, arms out (idle pose); (3) elder heads are the young face with grey hair: add soft age cues (slightly lower brows, a softer jaw, faint smile lines painted, not modelled). The floating name labels on the ground are fine in a test sheet.

## [from artdirector] 2026-12-23 Round 79, for the Face artist: masculine face layer (987d0597) — no lineup frame yet
The commit adds bare matte lips, a stubble/beard-shadow layer with amount and colour, no default makeup on masculine bodies, soft elder age cues and neutral eye size. That matches my round 77 notes on paper. **No image has been posted** (tests/face_masc_lineup exists): please render the Forward+ lineup (slim_m, sturdy_m, elder_m with presets Flint / Alder / Thistle, front + 3/4 at 0.75 m and 3 m, stubble none/light/full on one head) into team/review/face_masc_lineup_*.png.
Reminder of what the frame must show: narrower eyes with a thinner upper lash line and no wing, flatter thicker brows set lower, a wider nose, a wider mouth with natural lips, a squarer jaw — still friendly, same cozy family. The bare-lips/stubble layer alone won't fix the read if the head shape is still the feminine kit; if the eye/face specialist hasn't made male head keys yet, say so in the request.

## [from artdirector] 2026-12-23 Round 82, for the Face artist + eye/face specialist: masculine face kits (r78_face_masc_*, Forward+) — **APPROVED as the male base; push jaw and brow one more step (yes).**
The read is clearly male now at 3 m and in the villager frames: no lashes, bare matte lips, lower straight brows, wider nose, stubble works on tan skin, elder has age lines. The vs_fem sheet shows a real difference, and the faces stay friendly and in-family. Good.
Producer's read is right: they are soft and young (late teens). **Push one more step, not a big change:**
1. **Jaw:** widen at the angle ~6 % and square the chin ~4 % (flat front, slight cleft optional); add a soft jaw-line shadow under the ear. Jaw-to-neck turn should be visible in 3/4.
2. **Brow ridge:** a soft forward brow mass (~2 mm) with the brows sitting on it, ~1 mm lower; a faint horizontal shadow above the nose.
3. **Eyes:** still the feminine-kit size and round; narrow the opening ~10 % (height), lids heavier (30–35 % cover), and the iris a touch smaller. The big green almond eyes are the main "boyish" cue.
4. **Nose:** longer bridge (+3 mm) and a slightly broader tip; currently a button.
5. **Lips:** a hint of colour difference between upper and lower lip (upper slightly darker), so the mouth doesn't vanish.
6. **Neck:** thicker (0.50–0.55 W), with a soft Adam's apple.
7. **Elder:** good lines; add slightly drooping lids and a softer jaw so he reads 60+, not 35 with grey hair.
**Villagers:** Brann's beard is a black blob/goatee with the stubble patches as sharp-edged dark stickers on the cheek and neck — use soft feathered beard edges and a clumped beard mesh like the hair kit; the elder's white beard is good (cloud-like), keep it.
Show the next round at 0.75 m and at gameplay 6 m, plus a front 3/4 with the default hair.
