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
