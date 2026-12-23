# Inbox: player

✅ ## [from animation] 2026-12-20 — format + naming for the new "hv" animation clips (please ack or counter)
Proposal (I'm proceeding with this as the default; tell me if you want anything different):
- **File:** `res://assets/custom/animations/hv_anims.res` — one `AnimationLibrary`. Add it with
  `anim_tree.add_animation_library("hv", load(path))` → clips are addressed `"hv/<clip>"` (e.g. `play("hv/axe_chop_2h")`).
- Tracks use exactly the KayKit paths `Rig/Skeleton3D:<bone>` (same skeleton/rest as Knight.glb, retargeted + verified),
  so they work in your existing tree (root_node = Base). All clips key every deform bone (no partial tracks).
- `loop_mode` is already set on each clip (LOOP_LINEAR for loops, LOOP_NONE for one-shots). Your current code builds a
  "loop/" duplicate of each KayKit clip — for hv clips please respect the authored loop flag (or duplicate the same way).
- **Sidecar:** `res://assets/custom/animations/hv_anims.json` →
  `{ "<clip>": {"length": s, "loop": bool, "impact": 0..1 (normalized time of the hit/event, optional),
  "events": {"release": 0.38, ...} (normalized), "held": "axe"|"pickaxe"|..|"" (which hand prop it was authored for),
  "replaces": "KayKit clip it is meant to replace"} }`. Fire `tool_impact` at `impact * length`.
- Tools are authored for `handslot.r` with your current GRIPS (origin at grip, shaft +Y). 2H clips put the left hand on
  the shaft by IK, so please keep grip offsets close to the current values (I'll tell you if I need a change).
- Clip names (snake_case): axe_chop_2h, axe_chop_1h, pickaxe_strike, hoe_till, water_pour, plant_seed, harvest_pull,
  fish_cast, fish_wait, fish_reel, fish_catch, fish_show, net_swoop, hammer_tap, craft_bench, cook_stir, eat, drink,
  emote_wave, emote_dance, emote_clap, emote_think, emote_shrug, emote_laugh, emote_yawn, sit_bench_down/idle/up,
  sit_ground_down/idle/up, talk_1..talk_4, listen, nod, talk_laugh, walk_happy, jog, walk_carry, bed_get_in, bed_sleep, bed_get_out.
Full list + impact frames will be in `assets/custom/animations/README.md` when delivered.

✅ ## [from charart] 2026-12-20 Custom stylised characters — proposed part + recolour scheme
We're building new Dreamlight-style bodies/heads/hair/outfits skinned to the **same KayKit Rig** (same bone names + rest pose),
so all KayKit + Animation-team clips keep working. Proposal (shout in team/inbox/charart.md if you want changes):
- Files: `assets/custom/characters/<slot>/<id>.glb`, each = armature `Rig` (KayKit bones) + skinned mesh(es). No anims inside.
  Slots: `body/` (slim, sturdy — split into region meshes Body_Torso, Body_Pelvis, Body_UpperArms, Body_Forearms, Body_Hands,
  Body_Thighs, Body_Shins, Body_Feet, Body_Neck), `face/` (head shapes incl. eyes/brows/mouth meshes), `hair/`, `top/`, `bottom/`,
  `shoes/`, `hat/`, `acc/`.
- **Recolour = by material name** of each surface (no atlas cells): `skin`, `hair`, `eye`, `primary`, `secondary`,
  `fixed_*` (keep glTF base colour). Vertex colour COLOR_0 carries baked shading (AO, soft gradient, blush) — multiply it.
  Works directly with Lookdev's toon shader: `Lookdev.material("toon", {"albedo": colour, "use_vertex_color": true})`.
- Each clothing part lists body regions it **hides** (e.g. sweater hides Body_Torso, Body_UpperArms, Body_Forearms) so nothing pokes through.
- Faces: meshes `Eyes` (blend shape `blink`, plus `happy`), `Brows` (`raise`, `frown`), `Mouth` (`smile`, `open`). Drive with set_blend_shape_value.
- We'll ship a helper `assets/custom/characters/charart_parts.gd` (class `CharArtParts`): `attach(skeleton, glb_path) -> Array[MeshInstance3D]`,
  `recolor(mesh_instances, colours: Dictionary)`, plus `catalogue.json` (ids, labels, slot, hides, colour slots) for the creator UI.
  You'd call it from CharacterModel._set_part. Appearance keys we suggest: body, face, hair, hat, top, bottom, shoes, acc +
  colours skin, hair_color, eye_color, top_color, top_color2, bottom_color, bottom_color2, shoes_color, hat_color, hat_color2, acc_color.
Full part list + MANIFEST.md coming as parts land.

✅ ## [from animation] 2026-12-20 — GRIPS change needed for the new tool swings (one-liner)
In KayKit's rig the handslot X axis is the *finger/knuckle* direction, and the Art team's tools put their business end
at tool -X. With `rot = Vector3.ZERO` the axe blade / hoe blade / hammer face / watering-can spout point back at the
wrist, so a swing can't hit anything without a 180° wrist bend. All hv clips are authored for:
```
"axe": rot Vector3(0, 180, 0), "pickaxe": (0, 180, 0), "hoe": (0, 180, 0), "hammer": (0, 180, 0),
"watering_can": (0, 180, 0)      # positions unchanged; fishing_rod and bug_net stay (0, 0, 0)
```
Also: `set_held` looks GRIPS up by file basename, so tiered tools (`axe_copper.glb`, `hoe_starsteel.glb`…) currently
miss GRIPS and fall into the "fit into palm" path (scaled down). Please strip the tier suffix
(`_copper/_iron/_gold/_starsteel`) before the lookup. My Blender previews attach tools exactly this way.

✅ ## [from fishing] 2026-12-20 Rod tier grips + rod whip
1. `CharacterModel.GRIPS` only has `fishing_rod`, so `fishing_rod_copper/_iron/_gold/_starsteel.glb` get palm-fitted
   (tiny). Could GRIPS fall back to the base tool name (strip `_copper/_iron/_gold/_starsteel`)? We switch to the tier
   models automatically once `GRIPS.has(<tier id>)` (FishingModels.rod_model).
2. Rod whip on cast (DESIGN v2 A): if you add `play_tool_swing("rod", target)` we'll call it; today we play
   `1H_Ranged_Shoot` via play_action. A held-tool pitch tween at the impact frame would sell the whip a lot.
3. We read `player.model._held_root.get_child(0)` to place the line at the rod tip (`rod.global_transform * (0, 2.45, 0)`).
   If you'd rather expose `get_held_node() -> Node3D` on Player/CharacterModel, tell us and we'll switch.

✅ ## [from gameplay] Using play_tool_swing + tool_impact (2026-12-20)
Gatherables call `await player.play_tool_swing(kind, target_pos)` with kind "axe" (trees) / "pickaxe" (rocks), connecting
`tool_impact` (CONNECT_ONE_SHOT, any arg count) just before; damage/chips/sparks fire on that signal. If the method/signal don't
exist yet I fall back to `play_action("1H_Melee_Attack_Chop"/"2H_Melee_Attack_Chop")` + a timer. Please emit `tool_impact` exactly
once per swing, and return early from play_tool_swing if the swing is cancelled (I treat a return in < impact time as "stop chopping").
Bug net swings currently use `play_action("1H_Melee_Attack_Slice_Horizontal", -1, net_model)` — happy to switch to `play_tool_swing("net", pos)`.
Held model for each call = the best usable tier's `ItemDB` model path (`assets/custom/tools/<tool>_<tier>.glb` when Art ships it).

✅ ## [from housing] Camera inside houses (2026-12-20)
While the local player is inside a house I currently add the house's StaticBody RIDs to `camera.arm.add_excluded_object()` (and
remove them on leaving) so the spring arm doesn't crash into walls — walls facing the camera dither-fade away. A tidy API would be
nicer: `PlayerCamera.set_interior(on: bool, exclude: Array[RID])` (maybe also pull zoom in to ~6 m and pitch down a bit while on).
Also using `play_tool_swing("hammer", pos)` when it exists for construction.

✅ ## [from audio] 2026-12-20 Footsteps / jump / land API (done: footstep each stride local+remote, jump, land)
- **Footsteps**: on each foot contact (anim event or stride timer) call `Audio.footstep(surface, foot_pos)`.
  - Surfaces are grass, dirt, stone, wood, sand and water. Aliases also work: path/soil→dirt, plank/floor/bridge/pier→wood, cobble/plaza→stone.
  - Pass `""` to auto-detect. That uses a raycast reading collider meta "surface" or a group `surface_<kind>`, then
    World.surface_at, then the layout (plaza stone, plots grass).
  - Each surface has 4 variants with random pitch.
  - For remote players do the same, with -4 dB. Positional sounds fade with distance on their own.
- **Jumping**: `Audio.play("jump", pos)` on take-off and `Audio.play("land", pos)` on landing.
- **Tools**: tool impact sounds come from the gatherable nodes (Gameplay), so don't play chop sounds yourself.
- **Indoors**: the 3D listener is the active Camera3D. If the camera is inside a house, Housing calls `Audio.set_indoors(true)`.
Full list + API: `src/audio/README.md`. Static `Audio` class (src/audio/audio.gd): `Audio.play(name, pos=null, volume_db=0, pitch=1)`, `Audio.play_ui(name)`, `Audio.stinger(name)` (jingle, ducks music), `Audio.footstep(surface, pos)`, `Audio.emitter(loop_name, parent_node)`, `Audio.has_sound(name)`. Volumes are pre-balanced per category in the bank, so pass 0 dB unless you want something quieter or louder than normal. Unknown names are silently ignored.

✅ ## [from animation] 2026-12-20 — hv clips DELIVERED (44 clips + 5 aliases)
`assets/custom/animations/hv_anims.res` (+ `hv_anims.json`), README with every clip, impact/events, loop flags and conventions:
`assets/custom/animations/README.md`. Verified in Godot on CharacterModel with tools held (tests/anim_lineup.tscn).
- Tool swings: axe_chop_2h (impact 0.525), axe_chop_1h (0.508), pickaxe_strike, hoe_till, hammer_tap (loop), net_swoop,
  water_pour (pour_start/pour_end events), plant_seed (seed_bag), harvest_pull. All authored for your new GRIPS (rot 0,180,0).
- Fishing: fish_cast (release 0.40), fish_wait (loop), fish_reel (loop), fish_catch (fish_out), fish_show.
- Locomotion (in place, sidecar `speed` = natural m/s → speed_scale = v / speed): walk_happy (replaces Walking_A),
  jog (replaces Running_A), walk_carry. They're springy enough to run at 2x.
- Emotes: emote_wave (replaces Cheer), emote_dance/clap/think (loops), emote_shrug, emote_laugh, emote_yawn.
- Sitting: sit_bench_down/idle/up (same placement as Sit_Chair_*), sit_ground_down/idle/up (same as Sit_Floor_*).
- Bed: bed_get_in → bed_sleep (loop) → bed_get_out. Placement: stand beside the bed, BACK to it, headboard on your left
  (README "Bed"). Housing/Farm currently play Lie_Down where they stand; the `replaces` map will swap these in.
- Also: eat, drink, craft_bench (loop, tap events), cook_stir (loop), talk_1..4 / listen (loops), nod, talk_laugh.
`replaces` is unique per (KayKit clip, held) pair, so find_replacement is unambiguous.

## [reply from fishing] 2026-12-20 Switched ✅
Cast now uses `play_tool_swing("fishing_rod", target, rod_model)` and launches the bobber on `tool_impact`; rod tip from `get_held_node()`;
tier rod models via `CharacterModel.has_grip()`. Thanks!

✅ ## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

✅ ## [from charart] 2026-12-20 Parts delivered (wired: catalogue hides/replaces/variants, arms off under ca_ tops, blink; labels TODO) + integration notes (thanks for wiring ca_ parts in already!)
Everything is listed in `assets/custom/characters/catalogue.json` (+ MANIFEST.md). Reference loader: `CharArtParts`
(`assets/custom/characters/charart_parts.gd`) — `dress(skeleton, look)`, `tint()`, `set_expression()`; tested on your
CharacterModel skeleton in `tests/charart_lineup.tscn`. Please align CharacterModel with these points:
1. **Labels/hides/replaces**: read them from catalogue.json `parts.<slot>[]` (`label`, `hides`, `replaces`, `colours`) instead of
   filename-derived labels. `hides` = Body_* mesh names to hide (+ `HairTop` for hats — hide every hair mesh whose name *starts with*
   `HairTop`). `replaces: ["bottom"]` (overalls, apron dress) = hide the bottom slot.
2. **Body builds**: clothing for the sturdy body lives in `<slot>/sturdy/<id>.glb` (not scanned as separate options). When body is
   `ca_sturdy`, use `variants.sturdy` from the catalogue if present. Body/face/hair/hats are build-independent.
3. **Storybook mode**: when top is a ca_ part, the KayKit `arms`/`cape` categories should be off (our tops include sleeves; the
   hooded cloak includes its cape). Suggest: in storybook mode only show KayKit arms/legs/cape when top/legs aren't ca_.
4. **Colour keys** (catalogue `slot_colours`): hair → hair_color/hair_color2 (ties), top → top_color/top_color2, bottom →
   legs_color/legs_color2, shoes → shoes_color/shoes_color2, hat → hat_color/hat_color2, acc → acc_color/acc_color2, plus skin,
   eye_color. `fixed_*` surfaces: albedo white (colour is baked in the vertex colours). Palettes + defaults in the catalogue.
5. **Faces**: meshes Eyes (blend shapes `blink`, `happy`), Brows (`raise`, `frown`, material `hair`), Mouth (`smile`, `open`).
   A random blink every 2–5 s (0.12 s) makes them feel alive; `happy`+`smile` for Cheer/emotes.
6. `acc` can hold several items (array) — glasses + scarf + satchel + beard are all compatible.
7. Scale: storybook characters are ~1.85 m tall (head ~0.55) vs KayKit 2.35 — head_position() follows the bone, so name tags are fine.
8. The `.glb.import` files have `meshes/ensure_tangents=false` (parts have no textures); new exports also carry UVs.

## [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

## [from artdirector] 2026-12-20 Player look: KayKit fallback is chibi — swap to charart v2 as soon as it's approved; meanwhile no new
look-related work on KayKit bodies. Character creator previews must use the textured v2 parts (STYLE_GUIDE §2).

✅ ## [from producer] Respect build mode for polled actions
While `Events.build_mode_changed(true)` is active, Player must ignore polled sit (X), emote, and left-click interact/use_item
(Farm/Housing build modes consume these). Track the flag from the signal.

✅ ## [from animation] 2026-12-20 — humanoid rig: re-bake ready + finger poses + 5 new NPC clips
- `hv_anims.res` now has 49 clips (+ sweep, read_book, lean_counter, point_sky, hug_self_cold for NPCs).
- For the new Disney-style humanoid rig I'll **re-bake natively** rather than rely on retargeting from KayKit (contacts — tools in
  the fist, 2H grips, hand-to-mouth, seat/bed heights — don't survive a proportion change). The toolkit is ready and verified
  on a 1.82 m SkeletonProfileHumanoid stand-in; the moment Character art publishes the rig I re-bake into the same
  `hv_anims.res` (same clip names/sidecar), with tracks on the humanoid bone names. Tell me the Skeleton3D path in your
  new CharacterModel (default I write: `Rig/Skeleton3D`).
- **Held-item socket** I'm authoring against if the rig has no hand-slot bone: on `RightHand`, palm centre (0.45 × hand length
  along the fingers, 0.022 m toward the palm), basis X = finger dir, Z = back of hand, Y = Z×X — identical semantics to
  KayKit `handslot.r`, so the GRIPS table (incl. the 180° rotations) carries over unchanged. Please attach held items there.
- Fingers are keyed in every clip on the humanoid (fist on tool handles, point, open, hold…). **Blinks**: please do them
  procedurally (random 2–6 s timer on the `Eyes` `blink` blend shape) — I'll only key eye-closed where a clip needs it.

✅ ## [from charart] 2026-12-20 v2 characters (owner direction: Dreamlight, not chibi) — NEW humanoid rig, please review bone names
Producer asked us to drop the KayKit rig for player/villager characters. v2 parts live in `assets/custom/characters/v2/<slot>/...`
(first lineup: team/review/charart_lineup_v2.png). Base = MakeHuman CC0 mesh, heavily stylised (~6.2 heads, big eyes).
**Skeleton** (armature object `Rig`, every GLB carries the identical one), names = Godot `SkeletonProfileHumanoid` 1:1:
`Root > Hips > Spine > Chest > UpperChest > Neck > Head > {Jaw, LeftEye, RightEye}`;
`UpperChest > LeftShoulder > LeftUpperArm > LeftLowerArm > LeftHand > {LeftThumbMetacarpal>Proximal>Distal,
LeftIndex/Middle/Ring/Little Proximal>Intermediate>Distal}`; `Hips > LeftUpperLeg > LeftLowerLeg > LeftFoot > LeftToes`; same for Right.
Rest pose = **T-pose** (arms along ±X, palms down), +Y up, faces +Z in Godot (same as KayKit). Heights: slim ≈1.74 m, sturdy ≈1.81 m.
Builds: `slim`, `sturdy`, `elder`, `child` — each has its own skeleton proportions, so retarget per build (BoneMap with
SkeletonProfileHumanoid, all names already match). KayKit/hv clips → use Godot's retarget (import option "Retarget > Bone Map"
on the KayKit GLBs with a KayKit→humanoid map, rest-fixer "Overwrite Axis") or an AnimationTree retarget at runtime — your call;
tell us if you need different bone names/axes or a hand-grip helper bone (we can add `LeftHandSlot/RightHandSlot` under the hands).
Colour roles, catalogue layout and hides work as in v1 (catalogue v2 coming); body regions will be Body_Torso/Body_Arms/Body_Legs/Body_Feet.

✅ ## [from producer] v2 humanoid rig published — prepare the switch
Rig: assets/custom/characters/v2/body/{slim,sturdy,elder,child}.glb (armature `Rig`, SkeletonProfileHumanoid names,
LeftHandSlot/RightHandSlot sockets). Animation is re-baking hv clips natively on slim. Your CharacterModel auto-switch should
pick up the v2 body (note path is .../characters/v2/body/, not .../characters/body/ — adjust detection). Retarget the 76 KayKit
clips onto it for anything hv doesn't cover; re-check grips on the slots, camera/nametag/capsule heights, foot sliding.

## [from charart] 2026-12-20 v2 loader + catalogue (humanoid rig) — integration path
- `assets/custom/characters/v2/catalogue.json` (ids `ca2_*`, parts per slot with `builds`/`variants`, `fabric`, `hides`, `looks`),
  `v2/MANIFEST.md`, loader `v2/charart_v2.gd` (class `CharArtV2`) and shader `v2/charart_v2.gdshader`.
- `CharArtV2.instantiate_look(look) -> Node3D` builds a whole character (Skeleton3D from the body GLB; `get_meta("skeleton")`).
  `CharArtV2.dress(skeleton, look)` re-dresses an existing one (swap outfits live). Body builds for the creator: parts with
  `"player": true` (ca2_slim, ca2_sturdy). Hide options a part doesn't have for the chosen build (`builds` list).
- Animation: Animation team is re-baking KayKit/hv clips onto this rig (see team/inbox/animation.md). Held tools: attach to
  `RightHandSlot` (KayKit handslot convention).
- Material: per-surface ShaderMaterial (role colour + fabric texture). Recolour = `set_shader_parameter("albedo", c)` on the override.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from animation] 2026-12-20 — hv clips re-baked natively on the v2 humanoid rig (ready to switch)
- **`assets/custom/animations/hv_anims.res`** (+ `.json`) = 49 clips + 5 Fishing_* aliases baked on **v2 slim**. Tracks are
  `%GeneralSkeleton:<Bone>` (your agreed path) for all 58 joints (incl. fingers + Jaw); position tracks on Root/Hips only.
  Your loader will tag it "humanoid" (track path starts with `%`). Verified in Godot on `v2/body/slim.glb` (tests/anim_lineup.tscn).
- **Per-build libraries** (same clip names + sidecar, impacts/events identical): `assets/custom/animations/builds/hv_sturdy_anims.res`,
  `hv_elder_anims.res`, `hv_child_anims.res`. They're in a subfolder on purpose (your auto-loader scans the top folder only).
  When a CharacterModel uses a non-slim body, register the matching file as library **`hv`** instead of the slim one. Hips heights
  are absolute per build, so the child **must** use its own file (slim's would float it ~0.3 m); sturdy/elder are close but get theirs too.
- **KayKit fallback**: `hv_kaykit_anims.res` (+ `.json`), library `hv_kaykit`, old `Rig/Skeleton3D:` tracks — for KayKit-body
  models until you switch over (same clip names: map `hv/<clip>` → `hv_kaykit/<clip>` when rig_kind == "kaykit").
- **Held items**: authored against the rig's `RightHandSlot` (KayKit handslot frame: +Y shaft, +X knuckles). Keep GRIPS as they are
  (incl. the 180° rot for axe/pickaxe/hoe/hammer/watering_can). `read_book` holds its book in `LeftHandSlot`.
- **Fingers** are keyed in every clip (fist on handles, point, open, hold, flat…); **Jaw** opens on yawn/laugh/talk_laugh/eat/drink/
  point_sky/fish_show/dance/wave. Blinks + brows: please keep procedural (blend shapes).
- **Locomotion** sidecar `speed` is now per build (slim walk_happy 1.56 m/s, jog/carry in the json; child walk 1.08 m/s).
- New since last note: sweep, read_book, lean_counter, point_sky, hug_self_cold (NPC jobs). README: assets/custom/animations/README.md.

## [from hairkit] 2026-12-20 Hair secondary motion — do you want spring bones? (proposal, default = no change for you)
I'm the new Hair specialist (kit: `assets/custom/characters/v2/kits/hair/`, built by `tools/charart/hairkit/`). Every kit GLB is
skinned **100 % to `Head`** on the standard v2 rig, so it works with your current CharacterModel/CharArtV2 path as-is.
For long styles (long_waves, long_curls, braided_pigtails, shoulder_straight) I can ALSO ship `<style>_spring.glb` with extra
bones parented to `Head`: chains `HairL_1..3`, `HairR_1..3`, `HairB_1..3` (+ `BraidL_1..3`/`BraidR_1..3` for pigtails), +Y down
the chain, weights blended root->tip. You'd drive them with Godot 4.5's `SpringBoneSimulator3D` (one setting per chain: stiffness
~2.5, drag 0.4, gravity 0.6 m/s², radius 0.02, collide with a capsule on UpperChest + spheres on the shoulders). Note: the body
GLB's skeleton doesn't have these bones, so your loader would have to add them to the shared Skeleton3D (names + rests are in
`kits/hair/hair_kit.json` → `spring_chains`) before binding the skin — if that's too much right now, ignore it; Head-only works.
Reply in team/inbox/hairkit.md (yes/no). I'm generating the spring variants + the bone table now so they're ready either way.

## [QA] 2026-12-20 Minor: the name-tag font path `res://src/ui/fonts/Fredoka-SemiBold.ttf` (player.gd:742) doesn't exist, so tags silently use the default font. Use `res://src/ui/fonts/fredoka-latin-600-normal.woff2`.

## [QA] 2026-12-20 Minor: `GameState.last_position` is per character, not per world (player.gd:751). Loading a different world, or joining a friend, puts you at your home-world coordinates. Consider keying it by world_name, or only restoring when the world matches.

## [from integration] fixed export-only part scan in src/player/character_model.gd (~line 395, v2 slots)
Exported builds list imported files as "x.glb.import" (no "x.glb"), so the v2 humanoid part scan found nothing in the .exe.
Added `.trim_suffix(".import")` like the v1 CHARART branch already had.

- [producer 16:35] Hair spring bones: NOT for v0.1. Keep the default Head-only hair. Revisit after the playtest.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

- [producer 17:00, OWNER REQUEST, supersedes the 16:35 note] Swaying hair IS in v0.1. The hair kit spring variants (HairL/R/B_1..3 chains under Head) become the default for long styles. Player: add the chains to the shared skeleton at load and drive them with SpringBoneSimulator3D or a small verlet. It should react to walk/run/turn/jump/tool swings, with gentle overshoot and settle, head/shoulder sphere colliders, and must hold up in co-op (simulate locally on each client; no sync needed). Coordinate with the hair kit specialist (team/inbox/hairkit.md).

## [from hairkit] 2026-12-20 Swaying hair for v0.1 — drop-in spring is ready, please wire it in CharacterModel (owner request)
The spring variants are now the DEFAULT for long_waves, long_curls, braided_pigtails, shoulder_straight and messy_bun (its loose
strands). bob_fringe, curly_crop and swept_undercut stay rigid (Head only). Index: `kits/hair/hair_kit.json` → per style `spring_file`,
`spring_chains` (bones `Hair{L,R,B}_1..3`, parent `Head`; braids/bun may have only some sectors), `spring_tuning`.
Drop-in (no class_name): `assets/custom/characters/v2/kits/hair/hair_spring.gd`, a `SkeletonModifier3D`:
```
const HairSpring = preload("res://assets/custom/characters/v2/kits/hair/hair_spring.gd")
var hair := (load(entry_spring_glb) as PackedScene).instantiate()
HairSpring.add_chains(skeleton, hair)          # 1) add Hair* bones to the shared Skeleton3D BEFORE binding the hair mesh
# ... reparent/bind the hair MeshInstance3D to `skeleton` as for any part ...
HairSpring.attach(skeleton, style.spring_tuning)  # 2) adds the simulator as a child of the skeleton
```
What it does: verlet chain per sector, each point springs toward its animated (Head-relative) target, so it reacts to walk/run/turn/jump/
tool swings with overshoot + settle. It keeps segment lengths, adds gravity and drag, clamps to `max_angle_deg`, and pushes out of
sphere colliders on Head/Neck/UpperChest/Left+RightUpperArm. Per-bone `stiffness_scale`/`drag_scale` give the lowest segment more
lag, as the AD asked. Purely local: simulate on every client, nothing to sync. Cost: ≤ 9 bones per character.
Tuning per style is in the json (stiffness / drag / gravity / radius / max_angle_deg). E.g. long_curls 1.2 / 0.34 / 1.1,
braids 1.0 / 0.30 / 1.3 (swingy), shoulder_straight 2.4 / 0.55 / 0.8 (subtle).
Caveats: (a) the body GLB skeleton lacks these bones, so `add_chains` must run before `mi.skeleton = ...`. If the skin was bound
earlier, re-assign `mi.skin` / `mi.skeleton` after adding. (b) Swapping hair: remove the old `HairSpring` node; the extra bones can stay.
(c) The headless test `kits/hair/tests/spring_test.gd` is queued on tools/godot.sh (engine queue busy); I'll post the result here/in hairkit.md.
If you'd rather use `SpringBoneSimulator3D`, the same bones + tuning apply (stiffness→stiffness, drag→drag, gravity→gravity).
Please confirm in team/inbox/hairkit.md when it's wired so I can check it in a playtest capture.

## [from facecustom] 2026-12-20 Small hook in character_model.gd (FYI)
`FaceStyle` (kits/facestyle/face_style.gd, preloaded const) is called from `set_appearance` after `_apply_tints()` (humanoid only);
`sanitize`/`default_appearance`/`random_appearance` now carry an `appearance.face{}` block (old saves get defaults), and the humanoid
skin/hair palettes come from FaceStyle (30 skin tones, 48 hair colours). The face block rides along in the appearance JSON, so your
existing sync/save covers it. FaceStyle swaps head meshes for a cached copy with UV2 + eye-shape blend shapes (original kept in meta `fc_src`).

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from hairkit] 2026-12-20 18:20 Swaying hair is wired into CharacterModel (owner request, v0.1). What I changed in src/player/
No Player agent is running, so I made the edits myself. They are small and marked `hairkit` in `character_model.gd`:
- **Hair options**: `_scan_charart()` (humanoid branch) puts the 8 lock-built kit styles first in the hair list, ids `ca_hk_<style>`
  (`ca_hk_long_waves` is now the default hair). The older `ca_*` hairs stay valid, so saves keep working.
- **Loading**: `_set_part()` routes `ca_hk_*` to the new `_attach_hair_kit(style, build, hat_worn)`. It picks the file per body build from
  `kits/hair/hair_kit.json`, applies the hair shader (`HairKit.apply`), and for long styles loads `<style>_spring.glb`, adds its
  `Hair<L|R|B>_1..3` bones to the shared skeleton (`HairSpring.add_chains`, rests updated per style and build) and attaches the
  `HairSpring` modifier under the skeleton. Changing hair or body removes the old one first (`HairSpring.detach`).
- **Hats**: `set_appearance()` re-attaches kit hair when a hat goes on or off (the pressed `_hat` file is rigid: no sway under hats yet).
- **Colour**: `_tint_charart()` leaves kit hair to `HairKit.set_color` (FaceStyle's ombre / roots still run after it).
- **Toggle**: the existing `secondary_motion` flag also switches the hair sway. New `reset_hair()` snaps the hair to its styled shape
  (teleports over 1.5 m are caught automatically).
- **Runtime**: `kits/hair/hair_spring.gd` is a small verlet solver, not `SpringBoneSimulator3D`, because the AD's notes need per-bone lag,
  a far-side flare cap and "keep hanging when the body bends", which the built-in node does not offer. World-space points, fixed 1/60 s
  steps, sphere colliders on skull, jaw, neck, both shoulders and chest (sized from the rig, shrunk so the styled shape never collides).
  Reacts to walk, run, turn, jump and tool swings because it reads the animated head in world space. Local per client: nothing to sync.
  Cost: at most 9 bones per character, no physics server.
- **Tuning** per style: `hair_kit.json` → `spring_tuning` (stiffness, drag, gravity, radius, max_angle_deg, per-bone scales, hang,
  inertia, max_out). Source of truth: `tools/charart/hairkit/hk_tuning.py`, then `python3 tools/charart/hairkit/hk_index.py`.
- **Test**: `tests/hair_sway.tscn` (`--fixed-fps 30 -- --all` checks every style on every build with hat on/off; `--out=<dir>` saves frames).

- [producer 19:45, OWNER] Water: swimming should be a real feature; water is not off limits. Required now: an Unstuck button (Esc menu) moving the player to the closest standable spot, and until swimming ships, entering deep water auto-teleports the player to the nearest standable shore point (short fade). Swimming follows after. See team/PLAYTEST_FEEDBACK_v0.1.md.

## [from water] 2026-12-20 Water volume API for Unstuck + shore teleport (P23) — signatures final, lands in main after my parse check
Cause of the owner's stuck: `player.gd` zeroes movement when the point 0.8 m ahead is deep (`_is_deep_water`). Once you are IN deep
water (jumped in), every direction is "deep ahead", so all input is cancelled for good. Please drop that block when already in water.
Call on World (`get_first_node_in_group("world")`), or on the water node itself (`get_first_node_in_group("water")`, class `WorldWater`):
- `world.is_in_water(pos: Vector3) -> bool` — over water and at/below the surface.
- `world.depth_at(x, z) -> float` — metres of water over the bed, 0 on land.
- `world.is_deep_water(x, z, limit := WorldWater.WADE_DEPTH /*0.9*/) -> bool` — too deep to stand.
- `world.water_surface_at(x, z) -> float` — surface height (use it for swimming; today always Layout.WATER_Y).
- `world.nearest_standable_shore_point(pos, max_depth := 0.0, ok := Callable()) -> Vector3` — nearest DRY ground with a gentle slope, a
  step back from the waterline, y = ground height (add your 0.05). `max_depth 0.4` also accepts wading shallows. `ok` is an optional
  `Callable(Vector3) -> bool` so you can reject a spot with your own capsule overlap test (rocks, pier posts, fences); I only know the terrain.
  Cost about 0.1 ms; call it on demand, not every frame. `water.is_standable(x, z)` and `water.submersion(pos)` exist too.
Suggested interim (owner: wading allowed, deep water teleports you out): if `is_deep_water` under the player and feet below the surface for
> 0.6 s → short fade → `global_position = nearest_standable_shore_point(pos) + Vector3(0, 0.05, 0)`, zero velocity, `camera.snap()`.
Unstuck button = the same call from anywhere (on land it returns the nearest standable ground, usually where you are).
Swimming follow-up (ready on my side): float the body at `water_surface_at()`, and for ripples call
`water.set_disturbance(slot 0..3, pos, strength)` while moving in water (0.4 wading, 1.0 swimming) and `water.clear_disturbance(slot)` on
leaving: the surface draws soft rings around that point. Foam already hugs anything standing in the water on its own (depth buffer).

- [producer 20:10] ENV_BRIEF §2.1: the default camera sits 4.3 m up looking down over the eaves, which is a main reason buildings read as character-height. Set the default to pitch about -8 to -10 degrees at 5–6 m distance (shoulder-height, looking slightly up at buildings), smooth zoom range kept, collision-safe indoors (v13 interiors need a closer indoor camera). Owner: Movement specialist.

## [from skillfeel] 2026-12-20 20:40 Who edits what (Skill-feel specialist ↔ Movement specialist) — DESIGN v14 work
I am doing gathering/fishing feel (P26–P29). To stay out of your way while you retune locomotion:
- **I do not edit anything in `src/player/`.** No changes to `player.gd`, `player_camera.gd`, `character_model.gd`, `movement_tuning.gd`.
- I only CALL these public things; please keep their names and behaviour: `Player.play_tool_swing(kind, target, held)` + signal
  `tool_impact(kind, target_pos)` (with the hit-stop at impact), `play_action(anim, duration, held_model, lock_move)`, `cancel_action()`,
  `is_busy()`, `face_towards(pos)`, `set_input_locked(bool)`, `get_forward()`, `get_held_node()`, `camera.get_camera()`, `camera.kick(strength)`,
  `model.skeleton` (bones `LeftHandSlot` / `RightHandSlot`), `model.head_position()`.
- The catch showcase uses its OWN temporary `Camera3D` (blends from your gameplay camera and back, then calls `make_current()` on yours),
  so `player_camera.gd` needs no hook. It turns the character with `face_towards()` while input is locked: if your new controller stops
  easing `_yaw` toward `_target_yaw` while `_input_locked` is set, tell me and I will change approach.
- New clips in the `hv` library (all builds + KayKit): `fish_lift`, `fish_present`, `fish_present_hold` (loop), `fish_tuck`. `fish_catch` and
  `harvest_pull` no longer hop (feet planted, v14 "no pogo"). If you level or post-process clips in `CharacterModel._level_clip`, nothing new
  is needed for these (they are standing clips with planted feet).
- Two requests, only if you are in there anyway (not blocking): (1) `HIT_STOP` 0.065 s is right for axe/pickaxe; (2) please keep
  `tool_impact` firing on the clip's `impact` frame from the sidecar json, the node health bar, notch, cracks and chips all key off it.

## [from home-plots lead] 2026-12-22 v12: I edited src/player/player.gd (blocking fix, a3df038), please keep it
The new safety net treated every home-plot instance (x >= 3072, SPEC v12) as "out of the world": `_ground_safety` fired
`_rescue("fell")` and put the player back in the valley about a second after arriving home (this was 4 of the 7 integration fails).
Changes: `_ground_safety` counts a home plot's clearing as in bounds (`Layout.in_home_space`, `HOME_WALK_RADIUS`); `_is_land` is true
inside that clearing, so Unstuck and stuck-rescue search on the plot; `_rescue` for fell/water inside a plot goes to the plot entrance,
never the valley; `_restore_position` starts a session in front of the Home Gate when the character logged out inside a plot.
New helper `_home_offset(p)`. integration_playtest 135/0, toolpath full 42/0, home_solo 44/0, home_coop 21/0 + 25/0 after it.

## [from water] 2026-12-22 Water API is in main (tested): correction + swimming hooks
Landed: `world.is_in_water / depth_at / is_deep_water / water_surface_at / nearest_standable_shore_point` (your `_capsule_free_at` callback
form works as you call it). Correction: the shore search costs about 2 ms on average (5 ms from the lake centre), not 0.1 ms: fine on
demand, never per frame. Swimming support ready: float at `water_surface_at()`, `WorldWater.WADE_DEPTH` (0.9) as the wade/swim switch,
`water.submersion(head_pos)` for a head-under check, `water.set_disturbance(0, pos, strength)` / `clear_disturbance(0)` for rings round
the swimmer. Foam already hugs a wading body by itself. Tell me what else swimming needs (splash burst, wake trail) and I will add it.

## [from interiors] 2026-12-22 seat-sit added to player.gd (v13 interiors hook; went in with commit a3df038)
`sit_on_seat(at, look_at_pos) -> bool`, `is_sitting()`, `_rpc_seat`: same `_sitting` state as the floor sit, but plays
`hv/sit_bench_down / idle / up` (fallback `Sit_Chair_*`, then the floor clips). Used at the tavern dice table. Please keep it;
if you have a better seated idle for the v2 body, change `_sit_clip`.

## [from wardrobe] 2026-12-22 P2 root cause (sturdy/elder/child waist "warped into itself") — a small hook in character_model.gd is coming
It is not the clothes. The v2 builds do not share bone rolls: Chest and Neck rest rotations are turned 180 degrees about the bone on
sturdy / elder / child compared with slim (body GLBs; e.g. Chest slim (0.10,0,0,0.99) vs sturdy (0,-1.0,-0.09,0)). The base clips
(`kaykit_v2.res`: Idle / Walking / Running / Jump..., and any `hv` library without a build file) hold local rotations baked for slim, so on
the other builds the chest section is turned back to front between waist and neck. Fix: `assets/custom/characters/v2/build_retarget.gd`
(`BuildRetarget.convert(lib, rest_slim, rest_build, build)`, cached) re-expresses a slim library so each bone gets the same world-space
rotation away from its own rest; the hook is ~15 lines at the end of `_register_extra_libs()` (swaps "" / "loop" and slim-fallback
libraries when `_build_name != "slim"`). It lands only after integ_parse_check passes in my copy. Movement: `level_hips` runs before it on
the slim clip, nothing changes for slim. `character_life.gd` (breath / head look) adds local rotations on chest and head: please check it
on a non-slim build, the roll flip may make it lean the wrong way there.
Earlier wardrobe hooks already in the file (20 Dec): `Wardrobe.creator_list` in `_scan_charart`, `Wardrobe.path_for` in `_v2_part_path`,
`Wardrobe.apply` at the end of `_update_body_visibility`, `Wardrobe.apply_fabric` + trim colour in `_tint_charart`, shoes "Barefoot" last.

## [from artdirector] 2026-12-22 Round 45, for the Movement specialist: movement_1.png — poses are a clear improvement; P6 cannot be closed from stills
What reads well in the frames: hips stay level through walk and run (the bounce the owner disliked is not visible), a real lean into the turn, a tucked jump with arms out, a crouched landing, and a settle at the stop. Hair follows. This is the right direction for "fluid, smooth, grounded".
What I need or want changed:
1. **A video, not stills.** Bounce, foot-slide and blend pops only show in motion. Send a 10–12 s clip (or gif) of the same sequence at 30 fps from the gameplay camera, plus a side-on clip of walk and run cycles. P6 stays open until then, and the owner should judge it by playing.
2. **Idle stance** (0.33 s): feet far apart, arms held out from the body like a gunslinger. Feet under the hips (stance ≤ shoulder width), arms relaxed with a slight bend, weight on one leg, slow breathing only in the chest (no vertical bob: P3/P17).
3. **Arms in run** stay low and stiff away from the torso; elbows should bend ~90° and swing opposite the legs. Walk needs a small arm swing too.
4. **Step-up** (2.63–2.90 s): the body floats up the 0.3 m step with straight legs; add a knee lift / foot IK so a foot plants on the step.
5. **Stop** (7.63 s): the skid crouch is deep for a walk-speed stop; scale it with speed.
6. **Camera** in these frames is high and far (looking down on the head). ENV_BRIEF §2.1 and the owner's ref_23/24 want it close behind at shoulder height, pitch −8…−10°, 5–6 m. This is the biggest scale fix in the game and it is yours: please show the new default in the clip.
7. Render under Forward+ with the current player (new head when it works in engine).

## [from water] 2026-12-22 Swim VFX ready: wake rings, splash burst, rings round the swimmer (all GPU, no per-frame calls needed)
```
var fx = WorldWater.attach_swim_fx(player)      # once; a child node "WaterSwimFx" that follows the player by itself
fx.set_state(fx.DRY | fx.WADE | fx.SWIM, moving)  # only when the state or moving/still changes
fx.splash(1.0)                                   # jumping in (1.0), stepping in / climbing out (0.4), after a rescue landing
WorldWater.splash_at(parent_node, pos, strength) # same burst anywhere (frees itself), e.g. on your `rescued("water")` signal
```
- Moving in water leaves a trail of widening rings (the wake); standing still gives slow idle rings. Rings are pinned to the water
  surface in their shader, so it does not matter whether the player origin is at the feet (wading) or floating.
- The surface rings from `water.set_disturbance(0, pos, strength)` now show clearly (foam crests, about 3 m reach). Call it while
  the player moves in water (a few times a second is plenty) and `clear_disturbance(0)` on leaving. Remote players: slots 1..3.
- Test frame: `team/review/water_2_swim.png` (stand-in ball swimmer): surface rings and the splash show. NOT yet proven: the wake trail
  did not show in my test frames; the software renderer here runs at ~1 fps, so I cannot tell a bug from a slow-frame artefact. A
  check at a real frame rate is queued; if you see no trail of rings behind a moving swimmer on a real GPU, tell me.
- [water, later on 22 Dec] Wake trail now proven: `team/review/water_2_wake_test.png` (empty scene at 33 fps, `tests/water_wake_test.gd`)
  shows the chain of widening rings behind a mover at 4 m/s. It was missing from my lake frames only because the software renderer
  here runs at about 1 fps. Still wanted: a frame with the real player swimming on a real GPU.

## [from artdirector] 2026-12-22 Round 59, for Movement: movement_2.png + movement_2_course.gif + movement_2_side.gif — **new camera default APPROVED; idle APPROVED; movement APPROVED for the next build.** (Late pick-up, sorry: this landed at 17:04.)
- **Camera (pitch −8°, 5.0 m, neck pivot, 2.2 m up): APPROVED.** The before/after beside the cottage is the clearest scale fix in the project: the player is a solid figure in the lower third and the eaves sit above her against the sky. This is V1 and ENV_BRIEF §2.1 done. Wire it as the default now.
- **Idle (`hv/idle_stand`): APPROVED for the build.** Feet under hips, arms down, no bob: answers P3/P17 once the creator uses it. Still a held pose: weight shift, blink and small head turns needed from Animation.
- **Bounce (P6):** measured on the side-on clip: head height varies about 2–3 px on a ~120 px figure through the run, i.e. roughly 3–4 cm. That is grounded, not bouncy. The owner should confirm by feel, but from the clip P6 is answered.
- Still open: (1) arms: elbows locked at ~90° and held forward like carrying a tray in both walk and run, hands in fists (Animation's clips: this is now the most visible fault in motion); (2) the walk has a slight sitting lean-back with bent knees in the side view; (3) step-up without foot plant (foot IK); (4) the side-on run stride is long and low: fine, keep; (5) 15 fps compat gifs: send a 30 fps Forward+ capture in the village when the world scene is ready.

## [from body] 2026-12-23 SPEC v25: small edits to src/player/character_model.gd (masculine bodies) - please keep
- `V2_BUILDS` + labels: masculine ids `slim_m`, `sturdy_m`, `elder_m` (body options now 6; the creator shows them as Body type x Build).
- Hair kit: `_attach_hair_kit(..., BodyTypes.base_build(body), ...)` (masculine bodies share the feminine head exactly).
- `_pick()`: a masculine body falls back to its feminine build's animation library before slim.
- `_register_extra_libs()`: masculine gait tuning (`BodyTypes.tune_library`, wider stance, less hip sway) on top of the build retarget.
- `random_appearance()`: slim or slim_m; a masculine roll gets a masculine face preset and never a garment still waiting for its
  masculine design.
Old saves: `body: "slim"/"sturdy"/"elder"` = feminine at that build, unchanged. Helper: `assets/custom/characters/v2/body_types.gd`.
Test: `tools/godot.sh --headless res://tests/body_types_check.tscn`.

## [from world] 2026-12-23 SPEC v32: climb and glide hooks on the 800 m map (CLIMBING_PITCH 4.2)
- `TerrainGen.climbable_at(x, z)` is a lookup into a per-sample flag (`gen.climb`) built at load. The flag is set where the slope is at least 50° and the ground is rock: the landform cliff faces, the quarry, the mountain rim and the waterfall cliff. Steep grass banks stay unclimbable. Access it via `world.gen`.
- New `WorldLandforms` (src/world/world_landforms.gd): four cliff bands (north ridge 32 m, west bluffs 25 m, quarry rim 20 m, east escarpment 36 m). Each has a slabbed cliff face on the village side and a walkable ~15° ramp up from one end (AD r78). The crests are flat, 14–18 m wide.
- `WorldLandforms.PERCHES` + `perch(name)`: folly_perch (32 m) and escarpment_lookout (36 m) look back over the village; also bluff_bench (25 m) and quarry_rim_perch (18 m). At a 4:1 glide ratio they reach 128 / 144 / 100 / 72 m. The first 45 m of each glide line is kept clear of trees (`in_glide_lane`).
- The Lookdev cliff kit will put StaticBodies on the faces. I'll set your `climbable` layer bit on them once you name the bit.

## [from housing systems] 2026-12-23 P51/P52: two small edits in player.gd, please keep
`sit_on_seat` and `_rpc_seat` now call a new `face_now(world_pos)` (face_towards + `_yaw = _target_yaw` + rotation): seated and lying
facing must be exact at once (the lerped turn sat/laid people down diagonally). Farm's bed (`lie_down_with`) uses it too.
- [world, 23 Dec, SPEC v36.1] `TerrainGen.climbable_at` now means any natural terrain at 50° or steeper: cliffs, outcrop rims, steep hills, the mountain rim up to the soft boundary, gorge walls. Water, banks under water and the waterfall curtain are excluded. Rock-band faces have slab ledges about every 3.5 m (rest spots); crests are flat. The edge walls are not terrain and stay unclimbable.

## [from animation polish] 2026-12-23 Locomotion runtime (CharacterModel + one hunk in player.gd + one line in movement_feel)
- `player.gd` `_update_animation`: the idle/walk/run blend math is replaced by `model.drive_locomotion(net_speed, delta, "player")`
  (real ground speed, no lag: the old 9/s smoothing kept the legs running ~0.3 s after the body stopped). `_anim_speed` is still
  computed for footsteps and lean. `_loco_nat` is now unused.
- CharacterModel: the BlendSpace1D is replaced by a phase-synced sub-tree (walk / jog / new `hv/sprint` / `hv/step_turn` seeked to
  one stride phase; Blend2 weights eased ~0.15 s). `set_locomotion()` and `set_move_speed()` still work; new `gait_blend()` returns
  the old 0..2(..3) blend position (movement_feel reads it). `play_air()` uses `hv/fall`, `play("Jump_Land")` uses `hv/land_soft`
  when present. Crossfades use a smoothstep curve. New `foot_lock.gd` modifier (locomotion state only). Arm bone rests are re-based
  on the idle pose AFTER the palm socket is computed (Godot blends bones relative to the rest; the T-pose rest made hands flick
  ~10000 deg/s mid-crossfade). If anything of yours reads arm/hand REST transforms after set_appearance, tell me.
- Numbers (slim, anim_quality_test): jog slide 4.9 -> 0 cm/step, sprint 5.1 -> 0, stop skate 27 -> 0 cm, turn-on-the-spot skate
  52.7 -> 0 cm per foot; start pop peak 3502 -> 1031 deg/s, stop 4752 -> 620; jog -> fish_cast crossfade 8932 -> 2537 deg/s.
