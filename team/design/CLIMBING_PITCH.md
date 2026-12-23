# Climbing — Design Pitch (SPEC v32) · concept, design only
Mount Concept Designer · 23 Dec 2026 · built with the mount/glider phase, after core character-animation polish.
Concept frame: `team/review/climb_concept_v1.png` (cliff + resting ledge + stamina ring mock). Related: GLIDER_PITCH.md, MOUNTS_SCALE.md.

**Cozy first.** Climbing is a way to reach a view, not a test of endurance. Stamina is generous, every main climb has a place to rest,
running out means a gentle slide and a soft stumble, never damage, never a lost item, never a respawn.

---
## 1. Climb rules
### 1.1 Getting on and off
| action | rule |
|---|---|
| Grab | Move into a climbable surface (§4) with forward held for ≥ 0.15 s, or jump at it, or glide into it (if stamina > 0). Mounted riders can't climb (mounts never climb). |
| Climbable angle | Surface 50°–100° from horizontal. Under 50° you just walk (matches `floor_max_angle_deg` 50°); overhangs past 100° can't be climbed. |
| Mantle | At a top edge with ≥ 1.9 m clear headroom: automatic mantle (low ≤ 1.0 m, high ≤ 2.0 m variants), 0.5–0.8 s, no stamina. |
| Let go | Crouch/Interact drops you; Jump with the stick pulled back kicks off the wall (backwards hop). |
| Ladders, vine trellises | Climb with no stamina at all (village ladders, lookout tower ladders). |
### 1.2 Speeds (player at 1.86 m)
| move | speed |
|---|---|
| Up | 1.3 m/s |
| Sideways | 1.6 m/s |
| Diagonal up | 1.4 m/s |
| Down | 2.0 m/s |
| Jump-climb (lunge) | +1.6 m up (or 1.4 m sideways) in 0.45 s |
| Tired climb (< 25 % stamina) | all speeds × 0.7 |
### 1.3 Stamina (one pool, 100 points; generous)
| cost | value | what it means |
|---|---|---|
| Climbing up | 4 / s | 25 s straight up ≈ **32 m** on a full bar |
| Sideways / diagonal | 2.5 / 3.2 per s | |
| Down | 1.5 / s | climbing down is always cheap |
| Hanging still | 1 / s | 100 s just to hang on |
| Jump-climb | 12 each | a fast but costly burst |
| Refill | starts 0.5 s after standing on solid ground or a resting ledge; full in **2.5 s** | |
| Snacks | an "Oat Trail Bar" (cooking) restores 30 mid-climb, one-handed nibble | |
- **Out of stamina:** the arms tremble for 0.6 s, then you **slide** down at 1.5 m/s for up to 1 s (a ledge or hold you slide onto catches
  you and you can rest), then let go. Landing from any height is a **soft stumble** (≥ 6 m: a little roll and stand, 0.6 s). Never damage.
- **Growth without gating:** the base bar climbs every main route World builds (§4.3). Optional +10 % steps (max 150) come from
  climbing accomplishments and the codex; food buffs give a temporary +25 %. Nothing on the main path ever needs them.
- **Sprint keeps no bar** (v31): this ring is climbing only.
### 1.4 Authority (v27)
Stamina is simulated by the authority from inputs and time; climb speed, lunge height and position deltas are validated like other
movement. A client can't hold a wall forever or climb faster than the table.

---
## 2. The stamina UI: a small ring beside the shoulder
- A **thin ring (~48 px at 1080p)** anchored in screen space just beside the character's right shoulder (it follows the shoulder, not
  a fixed HUD corner). Cream fill with a fine gold inner edge on a soft translucent night-blue backing; drains **clockwise**.
- **Visibility:** fades in over 0.2 s when you grab a wall; while gliding it shows at **50 % opacity** (gliding costs no stamina; the
  ring just tells you what you have left if you want to grab a wall); fades out 1 s after it's full again on solid ground. Never shown
  otherwise.
- **Tired (< 25 %):** the fill turns soft amber and pulses slowly. **Never red, no alarm sound**: a soft breath cue instead.
- Options: size, position (shoulder or bottom-centre), "reduce effects" removes the pulse and glow. Readable by fill amount alone
  (colour-blind safe).
- See `team/review/climb_concept_v1.png` for the five states.

---
## 3. Climbing and gliding together
- **Climb, then glide off:** mantle onto a perch, run, jump, press jump again → glider (deploy needs ≥ 3 m clearance, GLIDER_PITCH §3).
- **Kick off a wall into a glide:** mid-climb, Jump + pull back kicks off; press jump again in the air to deploy (if ≥ 3 m up).
- **Glide into a wall to grab it:** touching a climbable face while gliding stows the glider and grabs on (if stamina > 0; otherwise you
  stow and slide down). Gliding does **not** refill stamina; landing does.
- **Designed loops (for World):** "climb a 25 m bluff → rest on its ledge → glide 100 m to the next lookout → walk down the path".
  Every perch has two ways up (a walk-up path and a climb route), so climbing is a choice, never a wall.

---
## 4. How World marks climbable surfaces
### 4.1 Rule: rock is climbable, made things are not (by default)
| climbable | not climbable |
|---|---|
| natural rock faces, cliffs, bluffs, quarry terraces, boulders > 2 m, the waterfall's rock flanks | buildings (plaster, timber, shingle roofs), dressed/smooth stone, ice, glass, metal |
| rough fieldstone walls and ruins **opted in** | the water curtain itself, cave ceilings, overhangs > 100° |
| landmark trees **opted in** (a few big hollow oaks) | other players' home plots and anything in a home instance by default |
| vine trellises and ivy patches (no stamina) | fences, lamp posts, NPCs, mounts |
### 4.2 Implementation hooks (for World + Systems; nothing built now)
- **Physics layer `climbable`** (one collision-layer bit) on StaticBodies that can be climbed. Rock meshes and cliff props get it by
  default; `building_collision.gd` colliders never get it unless a node is in group `climb_ok` (ruins, rough walls, landmark trees).
- **Terrain:** a sample is climbable where the slope is 50°–100° **and** the terrain mask says rock (quarry/cliff/rim channels), so
  steep grass banks stay walk-or-slide, not climb. Store as a per-sample flag beside `masks` (TerrainGen) so the climb probe is a lookup.
- **Visual language (must read without UI):** climbable rock always shows hand-holds: chunky faceted ledges, cracks, moss caps on the
  holds, hanging vines; non-climbable surfaces read smooth (plaster, dressed stone, ice). Trying to grab a non-climbable wall plays a
  short "can't get a grip" hand-slip and a soft sound, never an invisible stop.
### 4.3 Layout rules for the 800 m map (to World)
- **Main climbs ≤ 30 m between rests** (a full bar does ~32 m straight up). Taller faces get a **resting ledge every 20–25 m**:
  ≥ 0.8 m deep × 1.5 m wide, flat, often with a flower tuft or a sitting rock. Optional "challenge" faces up to 40 m with one ledge.
- **Perches** 20–40 m (GLIDER_PITCH §3), each with a walk-up path *and* a climb route, and a clear 30 m glide lane off the edge.
- Lookouts per v32: a bridge overlook, the waterfall top (rock flanks climbable, the falls themselves not), a hilltop folly with a ladder,
  a cliffside bench, the ruined watchtower (climbable rough stone, ladder inside), the hill above the Stables.
- Keep climb faces off main mount routes (v20): faces rise beside paths, never across them.

---
## 5. Animation list (to Skill-feel / Animation; all body types, outfits incl. skirts and cloaks)
1. **Climb idle** (hands and feet planted, breathing; hair and cloth hang with gravity).
2. **Climb move, 8 directions** (up, down, left, right, 4 diagonals) as a 2D blend space, hand and foot IK onto the surface normal.
3. **Grab** from walk, from jump, from glide (stow + catch).
4. **Ledge mantle** low (≤ 1.0 m) and high (≤ 2.0 m); **climb over** outside corners; inside/outside 90° corner turns.
5. **Jump-climb lunge** up and sideways.
6. **Tired climb** (slower, trembling arms, heavier breath) as an additive layer; **tremble** before letting go.
7. **Slide** (hands dragging, feet scrabbling) and **let go / drop**.
8. **Kick off** backwards (into fall or glider deploy).
9. **Landings:** normal, and the **soft stumble-roll** for ≥ 6 m.
10. **Rest on a ledge** (sit, swing legs: a cozy idle) and **one-handed snack** while hanging.
11. **Ladder** up/down/top/bottom, **vine trellis** variant (hand poses).
12. **Can't get a grip** hand-slip on non-climbable walls.
Rig needs: hand and foot IK targets with surface-normal alignment (shared with mount stirrups/reins IK), a chest probe socket for the
climb ray, and a 0–1 "fatigue" parameter for the tired layer.
