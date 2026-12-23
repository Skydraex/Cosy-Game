# Mounts — World Scale Study (map 1)
Owner: Mount Concept Designer · 23 Dec 2026 · SPEC v20 (mount-ready terrain), v28 (+ addenda) · DESIGN ONLY, nothing here is implemented yet.

All numbers below are read from code on `main` (23 Dec): `src/world/layout.gd`, `src/world/terrain_gen.gd`,
`src/world/world_village.gd`, `src/world/world_builder.gd`, `src/player/movement_tuning.gd`, `src/npc/npc_villager.gd`.
Player reference height: 1.86 m (`v2/body/slim.glb`).

---
## 1. What map 1 is today

### 1.1 Extents
| measure | value | source |
|---|---|---|
| Terrain mesh | 448 × 448 m (−224…224) | `TerrainGen.EXTENT` |
| Playable square | **388 × 388 m** (edge walls at ±194) | `WorldBuilder._build_edge_walls()` |
| Playable diagonal | 549 m | — |
| Playable area | 0.15 km² | — |
| Village flat pad | radius 48 m + 20 m blend | `TerrainGen.VILLAGE_FLAT/BLEND` |
| Biome centres from the village | forest 134 m, quarry 144 m, lake 166 m, meadow 141 m | `Layout.FOREST/QUARRY/LAKE/MEADOW` |

### 1.2 Roads (spline length from the plaza centre)
| road | length to its end | jog 4.8 m/s | sprint 6.5 m/s | walk 1.56 m/s |
|---|---|---|---|---|
| west (Home Gate / lake side) | 163 m | 34 s | 25 s | 104 s |
| south (arrival) | 135 m | 28 s | 21 s | 86 s |
| forest | 135 m | 28 s | 21 s | 87 s |
| quarry | 141 m | 29 s | 22 s | 90 s |
| meadow | 147 m | 31 s | 23 s | 94 s |
Road width: `PATH_HALF_WIDTH` 1.9 m → **3.8 m** paved ribbon, shoulders blending out to 7.5 m. Slopes capped at 0.30 (17°), lane banks under ~19°.

### 1.3 Village
| measure | value |
|---|---|
| Plaza (paved) | radius 16 m → **32 m across**; five shop fronts at 16.5–17 m |
| Fountain dais | radii 7.4 / 6.3 m, two 0.18 m steps |
| Gaps between plaza buildings (centre arc at 17 m) | 20–23 m apart, so **≈10–12 m street openings** between ~9–10 m facades |
| Streets (south street, west street) | **9 m** road centre to facade line ×2 (fronts 4.5 m off the centre) |
| Lane cottages (meadow + quarry lanes) | 7.5–9 m wide, **2.0–3.5 m gaps** between neighbours, fronts 4.5–5.5 m off the road, out to r ≈ 62 m |
| Built-up span, west cottages ↔ windmill | ≈ **80 m** (x −41 … +39) |
| Built-up span along the meadow–quarry lanes | ≈ **124 m** |

### 1.4 Speeds today
| mover | speed | source |
|---|---|---|
| Player walk (analog / partial stick) | 1.56 m/s (natural speed of `hv/walk_happy`) | character_model |
| **Player jog (default)** | **4.8 m/s** | `run_speed` |
| Player sprint (unlimited, no stamina) | 6.5 m/s | `sprint_speed` |
| Villager stroll / walk / hurry | 1.25 / 1.85 / 4.4 m/s | `npc_villager.gd` |

### 1.5 Travel times today
| trip | distance | walk | jog | sprint |
|---|---|---|---|---|
| Edge to edge (straight) | 388 m | 4 m 09 s | **81 s** | 60 s |
| Corner to corner | 549 m | 5 m 52 s | 114 s | 84 s |
| Village → any biome (road) | 135–163 m | 86–104 s | **28–34 s** | 21–25 s |
| Plaza across | 32 m | 21 s | **7 s** | 5 s |
| Village core (west cottages ↔ windmill) | 80 m | 51 s | **17 s** | 12 s |
| Village incl. lanes | 124 m | 79 s | **26 s** | 19 s |

**Verdict.** Map 1 is roughly a **third of the size** the v28 targets ask for. A biome is half a minute's jog from the plaza, and the map
is crossed in under a minute and a half. A mount at any sensible gait (9–10 m/s) would cross it in 40 s: it would feel pointless, and in
the village (17 s across on foot) it would feel absurdly fast.

---
## 2. Targets (v28)

| trip | on foot (jog) | on foot (sprint) | mounted (canter) |
|---|---|---|---|
| Map 1 edge to edge, by road | **3–4 min** | ~2.5 min | **~1.6–1.8 min** (≈ half) |
| Village → a biome edge | 60–75 s | 45–55 s | 30–35 s |
| Village crossing, gate to gate | **30–45 s** | 25–32 s | 30–40 s at the **village gait** (deliberately no faster than jogging) |
| Plaza across | 8–9 s | 6 s | 8 s (village gait) |

Road paths wind; I use a **winding factor of 1.2** (road length ÷ straight distance), which is what today's five roads average (1.12–1.25).

---
## 3. Recommendations for World

### 3.1 Map 1 size: 2.06× linear → **800 × 800 m playable**
- `Layout.WORLD_HALF` 200 → **420**; edge walls `lim` 194 → **400**; `TerrainGen.EXTENT` 224 → **440** (20–40 m rim kept).
- Check: 800 m × 1.2 / 4.8 = **200 s (3 m 20 s) jog**, 148 s sprint, **100 s mounted canter** (9.6 m/s). Corner to corner ≈ 4.7 min jog.
- Stretch option if Perf can afford it: 880 m (±440) → 3 m 40 s jog. Do **not** go beyond 960 m on map 1; the extra must be filled.
- Biome centres scale ×2.1 from the village (forest ≈ (−180, −220), quarry ≈ (230, −200), lake ≈ (−250, 240), meadow ≈ (220, 200));
  biome radii ×1.5 (not ×2.1: the extra distance is travel landscape, not bigger biomes). Roads re-splined accordingly, ending
  ≈ 290–340 m from the plaza (60–70 s jog, ~32 s mounted).
- **Fill the new ground, don't stretch it.** Area grows 0.15 → 0.64 km². Rule of thumb for a cozy pace: a *point of interest* every
  **20–30 s of jogging (100–150 m)** along each road — a shrine, a bench overlook, an orchard, a ruined mill, a stone bridge, a picnic
  meadow, a roadside stall, waystones (already exist), an old stable ruin (see the base-mount questline). That is ~10–12 new small
  POIs on map 1, plus a ring of "travel landscape" (rolling hills, hedgerows, fields, copses) that mounts are made for.
- Terrain cost: at `CELL` 1 m the height grid goes 449² → 881² samples (3.9×). Suggest 1 m cells within ~150 m of the village and
  along roads, 2 m cells elsewhere, or a 2 m grid with the path profiles kept analytic. Chunks 7 → 14 per side. World + Perf decide.
- Fog / far planes: the aerial-perspective bands (ENV_BRIEF V3) move out with the map; mountains ring the new edge.

### 3.2 Village: **1.6× span**, wider streets, same cozy plaza
Target: **≈ 190–210 m gate to gate** on the main axis (40–44 s jog, 29–32 s sprint).
- **Plaza:** keep it enclosed (the AD's 6:1 complaint about the old open field still holds). Grow it modestly: `PLAZA_R` 16 → **19 m**
  (38 m across, fronts at 19.5–20 m). That gives a mount a 6 m trot circle round the fountain dais without nicking the facades, and
  height:width stays ≈ 1:3.5–4 with the two-storey facades.
- **Main carriage streets** (south arrival street, west street to the Home Gate, and the two terrace lanes): **9 m → 12 m facade to
  facade** (fronts 6 m off the centre). Inside that: a 6 m cobbled roadway (a two-seat cart is 2.0 m wide; two mounts pass at 1.3 m
  each with 1 m clearance) and 1.5 m walk strips each side carrying lamps, planters and benches, so the street still *feels* 9 m.
  Height:width with 7 m eaves ≈ 1:1.7 — still a street, not a field.
- **Side lanes / alleys** stay **6–8 m** (no change): they are on-foot texture, and the mount is already at village gait there.
- **Lane length:** extend `LANES` lane end from 45–46 m to **~90 m** and let `_slot_ok` accept centres up to r ≈ 95 m (today 62 m).
  Cottage gaps stay 2.0–3.5 m (alleys), but break each lane every **35–45 m** with a cross-lane, green or well so a ridden route
  "turns the corner" rather than running a long straight.
- `TerrainGen.VILLAGE_FLAT` 48 → **80 m**, `VILLAGE_BLEND` 20 → 28 m. Gates (arches, ENV_BRIEF ≥ 4.0–4.5 m clear) at r ≈ 95–100 m on
  the south and west streets mark where the **village gait zone** ends (see 3.3).
- **Room for a stable yard:** reserve a **35 × 25 m** flat pad on the edge of the village (suggest the meadow-lane side, by the
  windmill, r ≈ 60–75 m) for the Stables: barn, paddock rail, water trough, hay loft. It is the base-mount ceremony site and the
  home of every collected mount (MOUNTS_PITCH §5).
- **Thresholds:** every building door keeps a 2 m clear apron. Riders auto-dismount 1.5 m before a door (mounts never go indoors).

### 3.3 Mount gaits and the village gait (all mounts share the same bands; skins never change speed)
| gait | speed | when | turn radius at speed |
|---|---|---|---|
| walk | 1.8–2.0 m/s | light stick, or within 4 m of villagers/players in the village | ~0.8 m (turns on the spot) |
| **village trot (auto)** | **≤ 5.0 m/s** (≈ a player's jog) | **automatic inside the village zone** (r < 100 m, plus a 15 m ease band) and on the Stables pad; sprint input is ignored | 2.5 m |
| road trot | 7.0 m/s | default outside the village | 3.5 m |
| canter | **9.6 m/s** (2× jog, 1.5× sprint) | hold sprint | 5 m |
| gallop burst | 11.5 m/s for ≤ 6 s | double-tap sprint; 3 "puff" pips, refill while trotting or with a treat; never blocks travel | 8 m |

- **Village gait is automatic, not a penalty.** Entering the zone eases the mount down over ~1.5 s with a "collected" trot (shorter
  stride, higher knee, head up: it looks proud, not throttled), and a soft hoof-on-cobble change in audio. Leaving it, the mount lifts
  back into its road trot. Owner's intent: "you're not running way too fast compared to everything around".
- So in the village, mounted ≈ jog (5.0 vs 4.8 m/s). The mount is a *journey* tool; the village stays a walking place.
- Acceleration: 0 → canter in ~2.5 s, canter → stop in ~1.2 s (weight). Turning blends the body yaw over 0.25 s and leans 4–6° at canter.
- Terrain limits for mounts (to World, matches SPEC v20): main-route slope ≤ 17° (≤ 19° on short banks: already true), off-road
  walkable to 28°, step-up 0.45 m, every stair has a ≤ 20° ramp or slope beside it (south steps already do), arches/beams over a ridden
  route ≥ 3.2 m clear (a rider's head on the base mount is at ~2.75 m), gates and bridges ≥ 3.0 m wide (bridges already 3.0–3.5 m).
- **Co-op cart (the one two-rider mount):** 2.16 m over the wheels, 5.6 m long nose to tail, 4.5 m min turn radius. Simulated
  (`tools/mounts/cart_turn_check.py`): a 90° corner needs streets **≥ 4.2 m** on both legs; a U-turn needs an ~11 m circle. Roads it may use
  need a **≥ 4.6 m** paved width: raise `PATH_HALF_WIDTH` 1.9 → **2.4 m** on the five main roads (4.8 m paved). Off-road it
  goes where the slope ≤ 15°.

### 3.4 Resulting times (with 3.1 + 3.2 + 3.3)
| trip | walk | jog | sprint | mounted |
|---|---|---|---|---|
| Edge to edge by road (~960 m) | 10 m | **3 m 20 s** | 2 m 28 s | **1 m 40 s** canter |
| Plaza → forest edge (~300 m) | 3 m 12 s | 63 s | 46 s | 31 s canter (+ ~6 s of village trot) |
| Village gate to gate (~200 m) | 2 m 08 s | **42 s** | 31 s | 40 s (village trot, by design) |
| Plaza across (38 m) | 24 s | 8 s | 6 s | 8 s |

---
## 4. Open questions for World / Producer
1. 800 m vs 880 m (perf). I recommend 800 m now, structured so a later 880 m is a re-spline, not a rebuild.
2. Unlimited sprint makes "on foot" 1.35× faster than the jog baseline. Fine as is; if the map feels short at sprint, a very gentle
   on-foot sprint "breath" (no punishment, just a fade back to jog after ~20 s) would protect the mount's value. Player team's call.
3. Waystones already exist: they are fast travel. Keep them few (3–4 on map 1) so riding stays the normal way to travel.
