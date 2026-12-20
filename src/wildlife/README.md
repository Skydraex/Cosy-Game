# Wildlife (src/wildlife/, assets/custom/wildlife/, tools/wildlife/)

Ambient animal life that makes the valley feel alive. It's cosmetic only: nothing is interactable
and nothing goes over the network. Each client runs its own simulation, but homes, flocks, pads and
daily group sizes are seeded from `Layout.SEED` plus the game day, so co-op friends see the same
animals in the same places.

## Cast
| critter | where / when | behaviour |
|---|---|---|
| rabbit (brown/grey/cream) | meadow, round the farm plots, village outskirts, forest edge; 05–21:30 | hops between pauses, grazes, sits up, grooms; freezes and watches when you walk close, bolts with big hops (thump) if you run or get too close, then looks back over its shoulder |
| squirrel | by the trees nearest the village and plots, forest; 06–20 | quick bounding hops, sits up and nibbles, tail flicks |
| hedgehog | plot hedges, village gardens, forest edge; 17–09:30 | slow trundle and sniff; curls into a ball instead of fleeing |
| fox | forest/meadow edges; dusk 17–21:30 and dawn 04:30–07 | trots, sits, head tilt, mouse-pounce |
| deer (spotted fawn) | meadow, forest clearing; 05–10 and 16–20:30 | grazes, flicks its ears, bounds away in long leaps |
| songbirds (robin, bluebird, goldfinch) | 4 flocks: village, both plot pairs, meadow | loop over their patch, land on roofs, walls and the plaza or plot grass, hop, peck and preen; scatter when you come close or run past; perch longer in rain; roost at night |
| magpie | farm plots, village edge | pairs that potter about on the ground |
| owl | 2 at night (20:30–05) on rooftops near the player | head swivels, slow blinks, hoots and puffs up; glides off to another roof if approached |
| sky passage | by day, every 70–160 s | a V of birds high overhead |
| ducks (mallard pairs, ducklings) | 2 families + a pair on the lake, a pair on the river | paddle with ripple wakes, tip up to dabble, flap; ducklings follow mum in a line; paddle away from the shore when you come near |
| frog on lily pad | lake shallows and river banks; dusk/night and rain (some by day) | breathes, croaks with a ballooning throat, plops into the water when approached and climbs back on later |

Weather: in rain, rabbits, squirrels, foxes and deer leave (they hop off and shrink away if you can see them). Frogs come out, ducks stay, and birds perch longer, preferring roofs. In a storm the songbirds roost.
Fireflies, moths and butterflies are not ours. Gameplay owns the catchable bugs and World's AmbientFx has the firefly particles.

## Files
- `wildlife_manager.gd` (`WildlifeManager`, node `Wildlife`, group `wildlife`): homes, pooling, spawn cap (22 ground critters within 50 m), LOD (full animation within 40 m, 1/3 rate beyond; flocks/ducks/frogs throttled when far), threat tracking (players in group `player`, villagers in group `npc`), weather polling, perch discovery.
- `wl_critter.gd` (`WildCritter`): the ground critter state machine and procedural animation (hop/trot gaits, squash on landing, blinks, ear twitches, tail flicks, look-around).
- `wl_bird.gd` (`WildBird`) and `wl_flock.gd` (`WildFlock`): flight steering, finch-style bounding flight, owl glides, landing flare, perched life, and the flock modes `local`, `owl` and `passage`.
- `wl_duck.gd` (`WildDuck`), `wl_frog.gd` (`WildFrog`), `wl_ripples.gd` (`WildRipples`, one MultiMesh of ripple rings), `wl_ripple.gdshader`.
- `wl_rig.gd` (`WildRig`): poses named model parts on top of their rest transforms. `wl_assets.gd` (`WildAssets`): model cache plus the critter material (`wl_critter.gdshader`: Look-dev's shared light ramp from `lookdev_common`, applied to vertex colours). `wl_species.gd` (`WildSpecies`): tuning table.
- `wl_sfx.gd` (`WildSfx`): critter sounds via `Audio.play` (Audio team bank), else `Sfx`, else a tiny built-in synth.

Perches are found at runtime. The manager raycasts the collision world over the village and plots, then snaps each hit onto the visible mesh below it (`TriangleMesh.intersect_ray`), so birds sit on the real roof surface rather than on the collision box. Plaza, plot and meadow ground groups are added on top.

## Public API
`ground(x,z)`, `walkable(x,z,ref_y)`, `swimmable(x,z,margin)`, `nearest_threat(pos)`, `hour()`, `raining()`,
`ripple(pos,size,life)`, `sfx(name,pos,vol_db)`, `in_view(pos)`, `player_center()`, `counts()`,
`scare_all_near(pos, radius)` (for events such as fireworks: everything nearby bolts for ~3 s), `debug_passage(dir, offset)`.

## Models
`tools/wildlife/gen_wildlife.py` builds every GLB in Blender (bpy 4.2 headless), using `wl_lib.py` for the soft primitives, vertex colours and the part hierarchy:
`source /home/claude/tools/bpyenv/bin/activate && python tools/wildlife/gen_wildlife.py [names]`, then re-import.
`tools/wildlife/preview.py out.png names...` renders a quick Cycles line-up without Godot.
Node names the code animates: `Body > Head > EarL/EarR, EyeL/EyeR, Throat`; `Body > LegFL/LegFR/LegBL/LegBR, FootL/FootR, WingL/WingR, Tail`. Each part's origin is on its joint.

## Tests
- `tests/wildlife_sim_test.gd` (headless, fake world): `tools/godot.sh --headless -s res://tests/wildlife_sim_test.gd`. Runs 5 scenarios and prints timings and counts.
- `tests/wildlife_render.gd` (standalone render with a fake valley, independent of other teams): `xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 -s res://tests/wildlife_render.gd` saves `/tmp/wl/r_*.png`.
- Full game:
`tools/godot.sh --shot /tmp/wl/x.png 5 --script=res://tests/wildlife_steps.gd --views=lineup,meadow,village,lake,frogs,night,sky`
saves `/tmp/wl/<view>.png`.

## Known gaps
- Animation is procedural per part. There are no skinned armatures, so bodies don't bend.
- Critters don't path around obstacles. They only refuse targets that are water, steep, or under a collision top.
- Squirrels don't climb trees, and nothing is pettable yet.
