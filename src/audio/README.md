# Audio (src/audio, assets/audio, tools/audio)

Every sound, music track and ambience bed in Hearthvale. Every one of them is original: synthesised or composed
by us. Sources and licences are listed in `assets/audio/LICENSES.md`.

## Use it (static, callable from anywhere, menu or world, host or client)
```gdscript
Audio.play("chop_oak", hit_pos)            # 3D one-shot (Vector3 or Node3D). Random variant + pitch, voice pool
Audio.play("coin")                         # 2D one-shot (pos null)
Audio.play("quack", pos, -3.0, 1.1)        # optional volume trim (dB) and pitch multiplier
Audio.play_ui("ui_click")                  # UI bus, never positional
Audio.stinger("quest_complete")            # jingle; ducks the music while it plays
Audio.footstep("grass", foot_pos)          # grass|dirt|stone|wood|sand|water|rug. "" = auto-detect from the ground
FootstepTracker.attach(body, model, local, speed_fn)   # steps on the real foot plants (player + villagers do this)
Audio.add_surface_patch(rug_node, 1.2, "rug")          # soft patch for things without colliders (rugs, mats)
Audio.music("menu") / Audio.music_auto()   # force a track / go back to automatic choice (time + weather)
Audio.ambience("tavern", 0.8)              # manually drive a 2D bed (0..1). The world already drives the usual ones
Audio.emitter("fire", hearth_node)         # looping positional sound parented to a node (free the node to stop it)
Audio.thunder(delay_sec, strength)         # rolling thunder after a delay
Audio.set_indoors(true)                    # muffles outdoor beds, adds a small-room reverb, switches rain to roof patter
Audio.set_space("cave")                    # "outdoor" | "indoor" | "cave" reverb character
Audio.wire_buttons(panel)                  # every BaseButton under panel gets a hover tick + click
Audio.has_sound(name) / Audio.stream(name) / Audio.sound_names()
```
Gameplay's `Sfx.play(name, pos)` forwards to `Audio.play`, so older calls still work. Unknown names do
nothing, and a call made before the director exists is queued.

Volume trims are already balanced per category in the bank, so pass 0 dB unless you want something quieter
or louder than normal.

## Available sound names (variants in brackets are picked at random, never the same one twice in a row)
- **Woodcutting** (one per tree tier): `chop_birch` `chop_oak` `chop_maple` `chop_elder` `chop_starwood` [3 each], `tree_fall` [2], `leaf_rustle` [4]
- **Mining** (one per rock tier): `mine_stone` `mine_copper` `mine_iron` `mine_gold` `mine_crystal` `mine_starstone` [3 each], `rock_break` [3]
- **Footsteps** (v0.2.2, P39): `step_grass` `step_dirt` `step_stone` `step_wood` `step_sand` `step_water` `step_rug` [6 each]
  plus a crisper `_run` set of each [6] used while sprinting; `jump` [2], `land` [3]. Aliases `step_cobble`/`step_tile`
  → stone, `step_carpet` → rug, `step_floor` → wood.
- **Rewards**: `pickup` [3], `coin` [3], `coins_many` (selling), `sparkle` [2], `magic_poof` [2], `gift`, `friendship_up`, `friendship_down`, `quest_accept`
- **Jingles** (use `Audio.stinger` for these): `level_up`, `quest_complete`, `event_announce`, `catch`, `catch_rare`, `rainbow`, `hearth_blaze` (about 7 s finale swell for the Great Hearth)
- **UI**: `ui_click` [3], `ui_hover` [2], `ui_open`, `ui_close`, `ui_tab` [2], `ui_error`, `notify`, `page_turn` [2]
- **Fishing**: `cast` [2], `plop` [3], `bite` [2], `reel` (one ratchet loop, about 0.9 s; raise the pitch with progress), `splash` [3], `fish_jump` [3], `line_snap`, `rare_pool` [2], plus the looping bed `pool`
- **Bugs**: `net` [3] (swoosh), `bug_catch` [2], `bug_flutter` [2]
- **Farming**: `till` [3], `plant` [2], `watering` [2], `refill`, `harvest` [3]
- **Building and home**: `build_hammer` [3], `build_pop` [2] (placed), `build_remove`, `door_open` [2], `door_close` [2], `chest_open`, `chest_close`
- **Food and crafting**: `eat` [3], `drink`, `craft` [2], `cook` [2], `fire_whoosh`
- **Critters**: `chirp` [6], `quack` [3], `quack_small` [3], `croak` [3], `owl` [2], `squeak` [3], `caw` [3], `fox_yip` [2], `deer_snort` [2], `rabbit_hop` [2], `bark` [3], `wing_flap` [2], `cricket` [3], `water_plop` [3]
- **World**: `thunder` [3], `village_bell` [2], `wind_chime` [2]
- **Voices**: `talk` [6]. Soft, muffled vowel blips for NPC dialogue babble. Play one every 70–110 ms while
  text types out, and give each villager their own pitch (0.8–1.3).
- **Aliases** (legacy and convenience names): chop→chop_birch, mine→mine_stone, rustle, step, level, fail/error→ui_error,
  hoot→owl, thump→rabbit_hop, duck, frog, bird, squirrel, hedgehog, bobber, escape, sell, buy, place/build,
  remove, door, chest, toast, bell, heart, poof, and `fishing_cast|bite|splash|reel|catch|catch_rare|fail|plop|ui_click|sparkle|pool|jump`.
  See `ALIASES` in `sound_bank.gd`.

## Music (assets/audio/music, Music bus, looping, crossfaded)
| track | title | feel | instruments |
|---|---|---|---|
| `morning` | Dewdrop Morning | D major, 84 bpm | nylon guitar, flute, celesta, strings, pizzicato |
| `day` | Market Square Stroll | G major, 104 bpm, light swing | ukulele, tin whistle, pizzicato, glockenspiel, clarinet, brushes |
| `evening` | Lanterns at Dusk | F major waltz, 90 bpm | harp, clarinet, cello, flute, guitar, accordion |
| `night` | Fireflies & Moonlight | C lydian, 66 bpm | soft piano, music box, celesta, flute, strings |
| `rain` | Raindrops on the Roof | E minor, 72 bpm | piano, cello, English horn, harp, kalimba |
| `festival` | Lantern Night (the Lantern Song) | G major, 96 bpm, light swing | dulcimer, hand drums, tin whistle, flute, violin, strings |
| `menu` | Hearthvale (main theme) | C major, 92 bpm | strings, harp, flute & oboe, violin, horns, glockenspiel |

Automatic selection:
- **Times**: morning 05–10, day 10–17, evening 17–20:30, night after that. Rain or a storm switches to `rain`.
- **Breaks**: after one or two loops the music rests for 25–55 s and the ambience carries on.
- **Menu**: outside a world the `menu` theme plays.
- **Overriding**: `Audio.music(track)` overrides all of this until `Audio.music_auto()` is called. Events and
  festivals can use it.

## Ambience (assets/audio/ambience, Ambience bus, seamless loops)
- **2D beds** (driven by the world `Audio` node):
  - `birds`: by day, with a dawn chorus, quieter in rain and fog.
  - `crickets`: at night, with frogs, quieter in rain and storms.
  - `rain_light` and `rain_heavy`: follow the rain and storm intensity.
  - `rain_roof`: replaces outdoor rain when you're indoors.
  - `wind` and `leaves`: follow the wind and storm intensity.
  - `village`: a murmur that depends on how far you are from the plaza and how busy that hour is.
  - `cave`: plays near any marker whose name contains cave, tunnel or grotto.
- **Positional**:
  - `river`: a moving emitter at the closest point on `Layout.RIVER`.
  - `lake`: a moving emitter at the closest point on the shore.
  - `waterfall`, `fire` and `tavern`: placed automatically at World markers whose names contain
    waterfall, campfire, hearth, forge, bonfire or tavern_inside.
  - `pool`: placed on every rare fishing pool from `Fishing.get_pools()`.
- **Life sprinkles**:
  - Songbird chirps come from the trees around you by day.
  - At night you hear an owl or a distant fox now and then.
  - Wind chimes sound in the village.
  - The village bell rings at 08:00 and 18:00.

## Buses and settings
- **Buses**: `Master` ← `Music`, `SFX`, `Ambience`, `UI`. `SFX` has a gentle reverb (`set_space` changes it),
  `Ambience` has a low-pass for indoors and `Master` has a hard limiter at -0.5 dB.
- **Settings**: volumes come from `user://settings.cfg` `[audio] master, music, sfx` (UI team). Optional
  `ambience` and `ui` keys are honoured; without them those buses follow the `sfx` slider live.
  `Audio.reload_settings()` re-reads the file.
- **Weather hooks**: reads `Weather.get_intensity("rain"|"storm"|"wind"|"fog")`, plays rolling thunder on
  the `Weather.thunder(delay, strength)` signal and the `rainbow` jingle on `weather_changed("rainbow")`.

## Files
- `audio.gd` — `class_name Audio`, the static facade.
- `audio_director.gd` — `class_name AudioDirector`, the persistent node at `/root/AudioDirector`. It holds the
  pools, buses, music, beds and emitters.
- `audio_manager.gd` — the world node `Audio` under WorldRoot. It drives music, ambience and emitters from
  time, weather and position, and offers `play_sfx(name, pos, db, pitch)` for Fishing.
- `sound_bank.gd` — generated: names → files plus mix data.

## Regenerate (tools/audio)
```
python3 tools/audio/gen_sfx.py [prefixes]     # SFX -> assets/audio/sfx + tools/audio/sfx_bank.json
python3 tools/audio/compose.py [tracks]        # music (needs pip: tinysoundfont; fetches GeneralUser GS)
python3 tools/audio/gen_ambience.py [beds]     # ambience
python3 tools/audio/build_bank.py              # -> src/audio/sound_bank.gd
python3 tools/audio/plot_check.py out.png assets/audio/sfx       # waveform/spectrogram sheet + peak/clip report
python3 tools/audio/step_check.py [--music] [--wav rec.wav]      # footstep levels/character + simulated walk mix
python3 tools/audio/music_check.py out.png assets/audio/music/*.ogg  # loudness curve, LUFS, loop-seam check
tools/godot.sh --headless -s res://tools/audio/audio_test.gd     # loads everything + exercises the API
```
Python deps: `pip install --break-system-packages numpy scipy soundfile pyloudnorm matplotlib` and
`pip install --break-system-packages --no-deps tinysoundfont`.

## Footsteps (v0.2.2, owner P39 "too harsh, thudding on the tiles")
- **Sound**: soft heel-then-toe scuffs (toe 55–95 ms after the heel walking, 30–45 ms running), rounded 4–15 ms
  attacks, a transient softener on every file, and a 4th-order low cut (120–200 Hz by surface) so there is no
  thump. Cobbles/tiles = soft leather tap + light grit; wood floors = gentle hollow tap, a small creak on some
  variants; grass = swish; dirt = muffled crunch; sand = shhh; shallow water = small slosh; rug = muffled pat.
- **Mix**: ±6.5 % pitch and ±2 dB level per step (bank `vrand`), never the same variant twice in a row. Levels
  (`tools/audio/step_check.py`, game mix simulated at the default 5.4 m camera distance and default bus settings):
  walking ≈ −36 LUFS short-term at Master, the default jog ≈ −33 to −35, sprint ≈ −32 to −34; step peaks −15 to
  −21 dBFS (were −11 to −18, with 25–70 % of their energy below 150 Hz; now 0 %). In game (Master recording,
  tests/audio_footstep_test) the village mix standing still is ≈ −24 LUFS, so steps sit ≈ 9–12 LU under it.
- **Timing**: `FootstepTracker` (src/audio/footstep_tracker.gd) watches the two foot bones (heights in the
  character's own frame, so stepping up kerbs or the dais and slopes never fake a plant); a step plays when the
  foot that hasn't planted yet becomes the lower foot and stops descending. Feet strictly alternate (no doubled
  steps across walk/jog/sprint blends); 0.16 s minimum gap; stride-timer fallback without foot bones. The player's
  run set plays only while sprinting (default pace is a jog and uses the normal set).
- **Others**: remote players and villagers use the same tracker at −5 dB, only within 16 m of the camera
  (inverse-distance, unit size 4 m, max 16–18 m).
- **Surfaces**: collider meta/group first (house floors are wood), rug patches, wading (`World.is_in_water`), home
  plots (meadow grass, entrance path and tilled soil = dirt), then `World.surface_at(x, z, y)`, whose thresholds
  follow the terrain shader (plaza ≤ PLAZA_R + 0.2, painted path mask > 0.5, sand below water + 0.55, rock where the
  slope shader paints rock, quarry dust = dirt, bridge/pier wood only when standing above the ground).
- **Test**: `tools/godot.sh --headless res://tests/audio_footstep_test.tscn` (surfaces, step/gait sync, alternation,
  villagers, and a Master-bus recording to /tmp/audio_p39) → `python3 tools/audio/step_check.py --wav <file>`.

## Water and ambience mix (v0.2.2a, owner P77 "water incredibly loud, harsh")
- River, lake, waterfall and fishing-pool loops play through the `AmbWater` bus (→ Ambience): 7 kHz low-pass and a
  high shelf of about −4.4 dB above 3 kHz.
- Levels (`WATER` in audio_manager.gd): river −8 dB with unit size 5 m, lake −9 dB / 5 m, waterfall −8 dB / 6 m
  (were +2, +1 and 0 dB with unit sizes of 10–12 m).
  Fishing pools went from −2 dB to −12 dB (special pools −9 dB), unit size 2.5 m, max 16 m.
- Each loop fades to silence by its max distance (streams 25 m, waterfall 45 m) and pauses once silent. The
  waterfall crossfades out the stream/lake bed as you get close, and all water loops are equal-power normalised,
  so two never stack.
- Only one waterfall loop per waterfall: the `waterfall_pool` and `secret_waterfall_cave` markers used to add two
  more copies on top of it.
- In-game recordings of the Master bus with the music muted (tests/audio_footstep_test): all ambience on the river bank
  ≈ −29 LUFS, at the falls ≈ −26.5, village plaza ≈ −32. Those were taken at −5/−7/−5 dB, before the final −3 dB trim.
  Above 6 kHz the falls recording is 16–30 dB below its mids.
- Mix pass: fire emitter −2 → −6 dB, tavern −4 → −6 dB, heavy-rain bed ×0.8. The beds (birds, village, crickets)
  sit around −35 LUFS at Master, about the same as footsteps (walk −36, jog −33) and under the music (−28 to −32).
- `sprint_breath` (Skill-feel, SPEC v31): 3 soft, unvoiced exhales.

## v0.3 lively pass (SPEC v33 streams, SPEC v35 village)
- **Brook:** `amb_brook`, a calm burble, follows the nearest SPEC v33 stream (read from `WorldFeatures.STREAMS` at
  run time). It plays at −9 dB, is silent by 20 m, and is mixed with the river, lake and waterfall.
- **Fountain:** `amb_fountain`, a soft trickle at the `fountain` marker, on AmbWater at −16 dB, unit size 3 m, silent
  by 14 m.
- **Hearths:** one fire loop per 6 m and `*_ledger` markers are skipped. Outdoor braziers are −8 dB, max 14 m.
- **Chimneys:** `amb_chimney`, a muffled hearth crackle (−14 dB, max 12 m) under every `ChimneySmoke` node.
- **Chatter:** the `village` murmur bed, plus the tavern murmur spilling onto `tavern_patio` at lunch and from 17:00
  to 23:00.
- **Birds:** a dawn chorus, a midday lull (−30 %), an evening song (+20 %) and a fade at dusk.
- **Night:** soft frogs (`croak`, −7 to −12 dB) from the nearest water within 35 m, on top of the crickets and
  owl/fox calls.
- **New one-shots:** `dice_roll` [3], `repair` [2] (alias `anvil`), `door_bell` [2] (alias `shop_bell`) for
  Interiors, and `sprint_breath` [3].
- **Measured** (Master, music muted, whole ambience): plaza ≈ −31, by the fountain ≈ −30, stream bank ≈ −31, river
  bank ≈ −28, falls ≈ −32 LUFS. Footsteps alone are −37 LUFS integrated; the full mix standing on the plaza is ≈ −26.

## Known gaps
- Footstep detection works best when colliders carry `set_meta("surface", "wood")` or are in a
  `surface_<kind>` group. Rugs have no colliders: Interiors/Housing should call `Audio.add_surface_patch(rug, r)`
  (asked in their inboxes). Stone stairs in the world use `stone` (no separate set yet).
- The director is created on first use. Until core autoloads it or the main menu calls `Audio.music_auto()`,
  the menu theme starts on the first UI sound.
- No dedicated tavern music yet. The `tavern` ambience bed plays at `tavern_inside` markers.
