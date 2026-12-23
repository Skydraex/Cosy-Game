# Skill feel brief (DESIGN v14, playtest P26–P29)

Owner's words: no "bonking" trees, no catch cards, a health bar on what you hit, stronger tools take bigger bites,
"make it feel a lot more playable". One page; every number lives in `GameplayNodeDefs.TUNING` / `FishingShowcase.TUNING`.

## What good games do (public sources only: patch notes, articles, talks; no game files opened)
- **A hit is a five-beat sentence:** anticipation → strike → impact → follow-through → settle. The impact frame is where
  everything fires together: a short hit pause, a small camera shake, particles, the sound, and the target reacting.
  (Gamedeveloper.com, "The role of animations in hit effects": hit pause, camera shake with fade, sparks; hit reactions
  that move fast first and then slow down.)
- **The target must change, not wobble.** A struck thing shows damage that stays (notch, cracks), then gives way.
  A reaction that returns to exactly the start pose reads as rubber.
- **Fishing has three phases** (Gamedeveloper.com, "Taxonomy of fishing mini-games"): approach (serenity), bite
  (surprise), catch (excitement). Ours is a "threshold fight". It feels best when the fish, the line and the rod all
  show the same tension the meter shows (practiceflip, "What makes a fishing mechanic feel good": small line and bobber
  motions "make a big difference").
- **The catch is the reward.** Cozy games present the creature itself, held by the character, with a small caption.
  The player reads rarity from the fish, not from a card.

## Targets per skill
| skill | per hit | finish | never |
|---|---|---|---|
| **All nodes** | Health bar over the node on hit: chunk removed flashes white then drains, tick marks = hits left with your tool, fades after 3 s. Too-weak tool: bar shakes, "Needs Copper Axe" under it, dull thunk, one tiny chip, no damage. | Bar empties and pops away. | Floating numbers as the only feedback. |
| **Chopping** | 65 ms hit pause (Player), camera kick, chips fly back at the chopper, a pale notch on the trunk grows and deepens on the side you hit, the trunk jolts 2–3 cm and is still again within 0.15 s, the canopy shivers for 0.3 s and drops a few leaves. | Creak and slow lean (0.35 s), then an accelerating fall away from the chopper, hinge at the cut, stump left behind. Crash: dust, leaf burst, camera kick; the crown gives against the ground, the trunk does not bounce. The tree lies a moment, then the crown comes apart into leaves and a log is left for the shared harvest window. Rewards show as HUD item toasts, never as floating world text. | Whole-tree wobble, scale punches, a bounce on landing. |
| **Mining** | Sparks and stone chips from the strike point, dark soft grooves spread from that point in 4 stages (they stay; no bright or inked lines), a 1 cm jolt. | The rock bursts into rounded stones that land and fade behind a small warm dust puff; a rubble pile with glinting ore nuggets stays for the harvest window. | Shrinking the rock as it loses health, squash and stretch on stone. |
| **Fishing catch** | – | Reel succeeds → rod yank, fish leaps to the hands → character turns to the camera, smiles and holds the fish up beside the head, broadside → camera pushes in to waist-up → caption (icon, name, size, rarity stars, "New!") → tuck away → fish goes in the bag. Full version about 3 s for new species, personal bests, 3★+ and pool catches; a 1.2 s quick lift for repeat common catches. Click after 0.6 s skips. Rarity is on and behind the fish, never in front: 1★ wet sheen only, 2★ shimmer + faint halo ring, 3★ rim light + halo, 4★ + sparkles round the halo, 5★ + slow rays. | A card, a spinning model in a window, anything that blocks other players. |
| **Fishing fight** | Fish shadow darts under the bobber; splashes when it darts; rod bends and the line tightens with the meter; species have their own pattern (minnow jittery, carp lazy with long pulls, trout quick zig-zags, catfish heavy lunges, koi smooth sweeps, legendary fish feint). | Line slackens on a win, snaps back on a loss. | A meter that is the only thing moving. |
| **Bug net** | Wind-up, lunge, net claps down; small leaf puff. | New species: character lifts the net and looks at the catch for a beat, caption only. | Card for every bug. |
| **Foraging** | Plant bends toward the hand, snaps, springs back shorter; petals or spores puff. | – | Instant vanish. |

**Tool use (SPEC v21).** Left click always swings the axe, pickaxe or net in hand; there is no "Press E" on trees, rocks or bugs.
A swing counts only if the tool's arc meets the node (or the net's sweep holds the bug) on the contact frame. A miss is a clean
whoosh with no hit pause, no camera kick, no chips and no bar. Aim assist is a gentle turn over the wind-up toward a node inside
34 degrees and in reach; it never snaps and never reaches far. Forage keeps a simple pick (E or left click, no bar).

## Rules for every skill clip
Anticipation ≥ 30% of the clip, strike ≤ 0.16 s, contact on the `impact` frame of the sidecar, follow-through and a
settle that ends in the idle pose. Feet stay planted from wind-up to settle (no hops, no pogo). Tool sits in
`RightHandSlot` with the `CharacterModel.GRIPS` offset; the second hand is on the shaft for two-handed tools.

## Damage maths (one place: `GameplayNodeDefs.hit_damage`)
`damage = (1 + tier_damage_step·(tool tier − 1)) · (1 + level_damage_step·(level − 1)) · buff`, node hp from `DEFS`.
A matching tool needs 4 hits, each tier above removes a visibly bigger chunk (worn axe on birch 25%, copper 40%,
iron 55%, gold 70%, starsteel 85%). A tool below the node's tier does `weak_tool_damage` (0 by default).
