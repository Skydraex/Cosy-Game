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

## [from charart] 2026-12-20 Custom stylised characters — proposed part + recolour scheme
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

## [from audio] 2026-12-20 Footsteps / jump / land API ✅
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
