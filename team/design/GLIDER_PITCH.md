# Glider — Design Pitch (SPEC v29) · concept, design only
Mount Concept Designer · 23 Dec 2026 · build after core character-animation polish, like mounts (v28).
Concept renders: `team/review/glider_concept_*.png` (v2 after AD round 74: `glider_concept_v2_*.png`). All designs original Hearthvale work.

---
## 1. What it is (and isn't)
A glider lets you come *down* from high places gracefully: from a cliff, hill, tower or ledge, jump, press jump again in the air,
and drift down with gentle steering. **It never climbs and never sustains height.** No updrafts in v1 (a festival updraft at the
windmill could come later, but only ever as a short lift, never flight). Not usable while mounted or indoors.

---
## 2. Earning it: *The Kite-Maker's Notebook* (questline, never paid)
**Opens** after the base-mount ceremony (MOUNTS_PITCH §3), so the two big traversal milestones arrive in turn, not together.
**Target:** ~4–6 hours of normal play. Activity gates only (no timers, v17).
| step | what you do | skills / villagers |
|---|---|---|
| 1. *Loose pages* | A gust scatters pages of an old kite-maker's notebook across the village; collect them from rooftops and ledges you can reach on foot (teaches looking *up*). | exploration; Librarian |
| 2. *The frame* | Shape a light frame: willow withies from the riverbank, a sanded spar, brass ferrules. | woodcutting, carpentry, smithing; Carpenter |
| 3. *The sail* | Spin and weave the canopy cloth; pick its first colourway; the Tailor stitches it. | farming (flax), tailoring; Tailor |
| 4. *Feathers and wind* | Find shed feathers near bird roosts (wildlife), test the sail on a kite string from the windmill gallery while villagers watch. | wildlife, foraging; Miller |
| 5. **First glide** | Climb the quarry rim (17 m) with the notebook's owner; jump, press jump again, and glide out over the quarry floor and the lanes. | — |
Reward: the **Patchwork Kite** glider (default, §4.1) + its pattern customiser.

---
## 3. Glide rules (numbers for Player/Animation; checked against map heights)
| rule | value |
|---|---|
| Deploy | Press jump while airborne **and ≥ 3.0 m above the ground** (ray down). Below that the second press does nothing (no air-jump, no lift). |
| Deploy time | 0.35 s unfurl; vertical speed eases from the fall into the glide sink over 0.4 s (no snap, no upward pop). |
| Base glide | airspeed **7.0 m/s**, sink **1.7 m/s** → glide ratio ≈ **4 : 1** |
| Dive (stick forward) | up to 9.5 m/s, sink 3.2 m/s |
| Flare (stick back) | down to 5.5 m/s, sink 1.3 m/s; **never climbs** |
| Steering | yaw rate up to 70°/s, bank 20–25° visual, 0.3 s ease; strafe input = gentle slip |
| Duration | unlimited until touchdown (no stamina; height is the only limit) |
| Landing | ground within 0.6 m below the feet → *land & stow* (0.3 s) blending into the jog at the current ground speed; never a stumble, never fall damage. |
| Cancel | press jump again → stow and drop the remaining height with a soft landing. |
| Bumps | hitting a **climbable** face → stow and grab on (if climb stamina > 0, CLIMBING_PITCH §3); any other wall or trunk → stow and slide down; leaves/branches brush past. |
| Water | touching water stows into wade/swim. |
| Camera | pull back to ~6.5 m and +5° FOV during glide; ease back on landing. |
| Authority (v27) | glide state is replicated; the authority validates sink ≥ 1.3 m/s and airspeed ≤ 9.5 m/s (no hover or speed hacks). |

**Heights on map 1 today vs what a glide gives** (4 : 1 ratio, deploy at ~1 m below the jump):
| launch point | height | glide time | distance |
|---|---|---|---|
| Library observatory deck | 8.5 m | ~4.5 s | ~30 m (a lovely hop across the plaza roofs) |
| Waterfall cliff top | 13 m | ~7 s | ~50 m (over the plunge pool to the lake) |
| Glade rim (secret glade) | 14 m above its floor | ~7.5 s | ~55 m |
| Quarry terraces (top) | 17 m | ~9.5 s | ~65 m (the first-glide spot) |
| Mountain rim slopes inside the walls | 20–30 m | 11–17 s | 80–120 m |
**Recommendation to World:** with the map at 800 m (MOUNTS_SCALE §3.1) add **6–8 glide perches of 20–40 m** (ridge lookouts, a ruined
watchtower, the hill above the Stables, a rocky tor in the meadow, a high bridge), each with a walk-up path, each pointing at a nice
view or a shortcut down. Keep perch-to-landing lines clear of tall trees for the first 30 m. A 35 m perch gives ~20 s and ~140 m of glide:
long enough to enjoy, short enough to never replace riding.

---
## 4. Natural gliders (earnable; all lovely as defaults)
Every natural glider is crafted-looking: real seams, frame joints, painted gradients, soft cloth motion; colour + pattern options.
4.1 **Patchwork Kite** (questline default) · *rendered* — a broad, gently billowing quilted sail of warm patches (rose, butter, sage,
  cornflower) with soft stitched seams, a honey-wood cross spar, brass ferrules, a ribbon tail of bows that streams behind.
4.2 **Sycamore Leaf** · *rendered* — a giant pressed leaf on a twig frame; raised veins, a bright edge, seasonal tint (spring green,
  summer deep green, autumn gold-to-rust, winter frosted). Earned: Foraging accomplishments.
4.3 **Wicker Owl-Frame** · *rendered (v2, rebuilt after AD r74)* — a solid feathered wing membrane over a woven willow frame
  (wrapped leading-edge spar, two ribs): layered coverts, barred barn-owl primaries splayed at the tips, cream and tawny. Earned: wildlife/birdwatching codex.
4.4 **Dandelion Puff** — a round seed-head parachute: cream filament canopy over a slender stem grip; seeds drift off one at a time
  as you land. Earned: spring Hearthlight bundle.
4.5 **Moth Silk** — soft dusty moth-wing panels (cream, lavender, a pale eye-spot), feathery antenna ribs. Earned: night-catch accomplishments.
4.6 **Paper Lantern Sail** (event) — waxed festival paper on bamboo ribs; the ribs glow a soft amber at dusk and night only.
  Earned: the autumn festival (returns every year, progress carries).

---
## 5. Outfit-tied special glide forms (usable only while that full outfit is worn)
5.1 **Dawnfeather wings** (winged outfit) · *rendered* — on the second jump, wings **sprout from the shoulder blades**: a 0.45 s
  staggered unfurl (coverts, then secondaries, then long primaries fanning out), pearl-white feathers with warm gold primary tips. In
  the glide the primaries flex individually with steering and the wingtips lift on a flare. A few soft light-motes shed from the
  trailing edge (capped, distance-faded, "reduce effects" removes them; v25). On landing the wings fold feather by feather and
  vanish into the outfit's back detail. Unique whoosh-and-chime sound.
5.2 **Emberleaf Cloak** (autumn wanderer outfit) — the outfit's hooded cloak *becomes* the glider: its scalloped hem splits into
  maple-leaf panels that spread into a canopy held by the sleeves; a few real leaves peel off and drift behind as a trail. On landing the
  panels knit back into the cloak. Shows that special forms aren't always wings: they grow out of the outfit's own story.

---
## 6. Tiering rule (gliders, mounts and outfits share it)
| tier | silhouette | motion | effects | material |
|---|---|---|---|---|
| **Natural / default** (earned) | readable, crafted shape on a frame | standard deploy (pull from the back, unfold), cloth sway, steering lean | none | hand-painted detail, real seams, colour + pattern choice |
| **Rare / event** (earned) | its own shape | one signature motion accent (e.g. seeds drifting off) | at most one subtle trait (dusk glow) | one special material (waxed paper, frost) |
| **Special / outfit-tied** (event or cosmetic) | grows out of the body or outfit: a silhouette no natural glider has | bespoke sprout/fold animations, secondary motion per feather/panel | capped, distance-faded aura; respects "reduce effects" | layered translucency, sheen, gold or glow accents |
**Defaults stay attractive:** the Patchwork Kite is a beautiful thing in its own right; customisation (colourways, patterns, ribbon
tails) makes it personal. Specials are *more*, never *better*: every glider has exactly the same glide numbers (§3). Paid, if ever,
is cosmetic only.

---
## 7. Animation and rig needs (to Animation, alongside the mount list)
Player clips: *deploy* (from fall, from jump apex), *glide loop* (hanging from a bar; and a wings variant with arms free), *bank
left/right* additive, *dive* and *flare* poses, *land & stow* into jog (two speeds), *cancel & drop*, *bump & slide*. Glider rigs: a
`Back_Glider` socket on the player; cloth spring chains on sails and ribbon tails; feather-chain bones (5–7 primaries) on wing forms
with a staggered unfurl curve; fold/unfold driven by a single 0–1 "open" parameter so every glider shares the state machine.
