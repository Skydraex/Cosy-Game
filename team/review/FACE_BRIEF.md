# Hearthvale FACE BRIEF: cozy, cute, Disney-adjacent faces (binding input for charart + eye/face kit)

Author: Face Design researcher, 20 Dec. Status: research brief for the Art Director to adopt into STYLE_GUIDE §2.
Owner's target: *a nice, cozy face that fits a Disney style. Bigger eyes are fine, but the face must be much smoother and cuter.*
The core audience is players (mostly women) who want their character to look **pretty** and want control over eyes, brows, lashes,
eyeshadow, lipstick, blush and hair colour.
Everything here is principles and numbers from public sources (listed at the end). **Never copy a Disney, Dreamlight or Palia character,
mesh, texture or likeness.** We learn the rules, and our designs stay original.

**Notation:** **H** = head height from crown (skull, no hair) to chin. **W** = face width at the cheekbones (no ears). **E** = eye-opening
width from corner to corner. Heights are measured **down from the crown** as a fraction of H. The current `soft` head is H ≈ 0.30 m and
W ≈ 0.21 m.

---
## 1. Diagnosis: why the current faces read as "alien"

Measured on `face_soft.glb` (Head mesh) and looked at in `r10_charart_faces_v3_4.png`, `r12_eyekit_wip_front.png` and `eyekit_1.png`:

| # | problem | measured / seen | why it reads alien |
|---|---|---|---|
| 1 | **V-shaped lower face: big cranium, tiny pointed chin** | face width drops from 0.213 m at the cheeks (z 1.60) to 0.142 m at the mouth line and 0.118 m 2 cm lower: **0.67 W at the mouth, 0.55 W just below** | This is the classic "grey alien" silhouette: a large dome, huge eyes, and a jaw that collapses to a point. Disney-style cute faces are a **soft U/egg**: the cheeks stay full down to the mouth, and the chin is small but **rounded and broad** (≈ 0.33 W). |
| 2 | **Eyes set too wide** | eye centres 93 mm apart, E ≈ 38 mm, so the inner-corner gap is 57 mm = **1.5 E** | Wide-set big eyes over a narrow lower face look insect- or alien-like. The target is an inner-corner gap of **1.0–1.15 E**. |
| 3 | **Features crushed into the bottom 43 % of the head** | eye line at 0.57 H from the crown, mouth at 0.85 H, chin-to-mouth only 0.15 H | A huge empty forehead over a compressed face looks embryonic rather than cute. Eye line target is 0.52–0.54 H for adults. |
| 4 | **Stylised eyes on a realistic MakeHuman face** | The neck tendons, realistic ear, MakeHuman nose pyramid and nostril wings, malar/cheek planes and philtrum ridges are all still present | Research is clear on this: **enlarging eyes on a realistic face is the strongest eeriness trigger** (MacDorman 2009). **Shape and material stylisation that don't match** make a face less appealing and more eerie (Zell 2015). Our eyes are stylised and the rest is not. |
| 5 | **Nose is a flat triangular pyramid** | Wide alar base, bridge planes running up into the inner eye corners, and no rounded tip | Hard planes plus a missing tip read as a mask or a snout. The target is a small soft "button" with a rounded tip, an upturn, and nostrils shown only as soft shadows. |
| 6 | **Dark wedge at the inner eye corner** | Liner and lid shadow run down and in towards the nose, and the inner corner sits lower than the outer (b_in −3°, b_out +5°, plus the flick) | This gives a slanted, reptile-slit look. The inner corner should be a small, soft, rounded pink point. Keep the canthal tilt modest at +3–4°. |
| 7 | **Almond is too narrow; iris clipped by both lids; small pupil with a hard black limbal ring** | Opening height/width ≈ 0.50, iris 23 mm vs opening 19 mm, pupil ≈ 0.3 iris | Narrow lids plus a tiny pupil plus a hard ring give a fixed stare. Cute eyes are rounder (h/w 0.62–0.70 female) with a **large soft pupil (0.40 iris)** and a soft ring. |
| 8 | **Blush is two hard discs under the eyes** | It sits directly under the lower lid | It reads as puffy bags or a rash. Blush belongs on the cheek apples: lower, wider, feathered (§4). |
| 9 | **Mouth is small, pursed and pushed out** | Thin upper lip, a protruding lower lip shell, and a decal-like edge (eyekit_1) | A pursed mouth looks wary. The target is a **gentle smile**: wide enough (to under the iris centres), corners tucked up, full but soft lips that are part of the skin surface. |
| 10 | **Hard planes and dents on the cranium/forehead; brows too high and flat; ears low and large** | A horizontal dent above the brows (eyekit_1 front) and rectangular or flat brows | Any hard plane on a face reads as "sculpt artefact" or "bony". Everything should be convex and soft. |

**In short:** the eyes are no longer the problem. The **skull and lower face** are still a realistic MakeHuman head, pulled into an
alien silhouette. Fix the face *shape* (U-jaw, closer eyes, softer nose, fuller mouth) and smooth everything else. The eye kit itself
(lid shells, liner, lash cards, iris) is the right construction and only needs re-tuning.

---
## 2. Target proportions (numbers)

The general rules come from the baby schema (Lorenz; Glocker 2009). A high forehead, large eyes, a short narrow nose, a small mouth and
a wider, rounder face all read as cuter. We apply these **moderately**: our adults are stylised humans, not babies.
Children push further; elders and males pull back.

### 2.1 Table (crown = 0, chin = 1.0 H; widths relative to W or E)

| measure | adult female (hero) | adult male | elder | child (~10, H≈0.26 m) |
|---|---|---|---|---|
| Face W / H | 0.72–0.76 | 0.74–0.78 | 0.72–0.76 | 0.80–0.85 |
| **Eye line** (eyeball centre) from crown | **0.52–0.54 H** | 0.50–0.52 H | 0.51–0.53 H | 0.56–0.58 H |
| **Eye opening width E** | **0.20–0.22 W** | 0.18–0.19 W | 0.17–0.19 W | 0.23–0.25 W |
| Opening height / E | 0.62–0.70 | 0.50–0.58 | 0.45–0.52 | 0.75–0.85 |
| **Inner-corner gap** | **1.00–1.10 E** | 1.05–1.15 E | 1.05–1.15 E | 1.10–1.20 E |
| Canthal tilt (outer corner higher) | +3–4° | 0–+2° | −2–0° | 0–+2° |
| **Iris diameter / E** | **0.58–0.62** | 0.52–0.56 | 0.50–0.55 | 0.62–0.66 |
| Pupil / iris diameter | 0.40 (soft edge) | 0.36 | 0.34 | 0.42 |
| Upper lid covers iris top by | 12–15 % | 18–22 % | 22–28 % (soft hood) | 8–12 % |
| Lower lid | touches the iris bottom (0–5 % cover), **no white below the iris** | same | same | same |
| Brow: lower edge at its peak above the upper-lid crease | 0.45–0.55 E | 0.30–0.40 E (lower, straighter) | 0.40–0.50 E | 0.55–0.65 E |
| Brow arc | peak at 0.62–0.66 of length from the inner end; inner end over the inner corner (±0.1 E); tail ends on the line nose-wing → outer corner, slightly higher than the head | flatter (peak 0.1 E lower), thicker | slightly drooping tail, bushier | soft, short, low arch |
| Brow thickness inner → tail | 0.20 E → 0.05 E | 0.28 E → 0.10 E | 0.26 E → 0.08 E | 0.16 E → 0.05 E |
| Gap between inner brow ends | ≈ inner-corner gap × 0.95 | × 0.9 | × 0.95 | × 1.0 |
| **Nose length** (eye line → nose base) | **0.19–0.21 H** | 0.22–0.24 H | 0.22–0.24 H | 0.16–0.18 H |
| Nose width at the alae | **0.70–0.80 × inner-corner gap** | 0.85–0.95 × | 0.85–0.95 × | 0.65–0.75 × |
| Nose tip | rounded "ball" Ø ≈ 0.35 nose width, upturned 10–15°, highlight dot | rounded, straight to slightly up | rounded, slightly longer and lower | button, 15–20° up |
| Nose bridge (front view) | **no ridge line**; bridge is a soft low ramp starting below the brow line | soft, slightly visible | soft | almost none |
| **Philtrum** (nose base → upper-lip top) | **0.045–0.055 H** | 0.06–0.065 H | 0.065–0.07 H | 0.04–0.045 H |
| Mouth line from crown | 0.80–0.82 H | 0.80–0.83 H | 0.81–0.84 H | 0.80–0.82 H |
| **Mouth width** (corner to corner) | **= distance between iris centres × 0.85–0.95** (corners under the inner half of the iris) | × 0.95–1.0 | × 0.9 | × 0.75–0.8 (inner iris edges) |
| Lip heights: upper : lower | 1 : 1.4–1.6 | 1 : 1.3 | 1 : 1.3 (thinner overall) | 1 : 1.5 |
| Total lip height / mouth width | 0.36–0.42 | 0.26–0.30 | 0.22–0.28 | 0.36–0.40 |
| Cupid's-bow peaks apart | 0.22–0.26 × mouth width, soft rounded peaks | 0.25, soft | 0.25, faint | 0.22 |
| Mouth corners at rest | **2–3 mm above the lip-centre line** + a small tuck/dimple shadow (soft smile) | 1–2 mm | 1–2 mm | 2–3 mm |
| **Chin** width (front, at the lower-lip level − 0.08 H) | **0.32–0.36 W, rounded U** | 0.40–0.45 W, rounded square | 0.34–0.38 W, soft | 0.35–0.40 W, round |
| Jaw width at the mouth line | **≥ 0.75 W** | ≥ 0.82 W | ≥ 0.78 W | ≥ 0.80 W |
| Cheek contour (front) | **one continuous convex curve** from the temple to the chin; widest at the eye line to 0.05 H below it; **no concavity** under the cheekbone | gentler, slight jaw corner at 0.88 H | slightly lower, softer fullness | very full; widest 0.05–0.08 H below the eye line |
| Cheek apple centre | 0.35 E below the lower lid, 0.3 E outside the iris centre, +2–3 mm forward | weaker | lower by 0.05 H | strong |
| Forehead (brow line → hairline) | 0.28–0.32 H, convex | 0.26–0.30 H | 0.30–0.34 H (receding hairline option) | 0.34–0.38 H |
| Profile | forehead convex, low soft bridge, upturned tip; lips sit on a soft S; chin 0–4 mm behind the lower lip | chin level with the lower lip | chin 2–5 mm behind | chin 4–6 mm behind |
| Ears | top at the upper-lid line, bottom at the nose base; length 0.19–0.21 H; simplified (helix + one bowl), tilted back 10° | 0.21–0.23 H | 0.23–0.25 H, longer lobe | 0.20 H, set slightly lower |
| Neck width (front) | 0.42–0.45 W, no tendons | 0.50–0.55 W, soft Adam's apple at most | 0.45 W, one soft vertical fold painted, not modelled | 0.42 W |

### 2.2 What this means for `facekit.py` (first-pass parameter moves, soft build)
- **Eye spacing:** bring the eye centres in to 81–83 mm (from 93) **or** enlarge E to ≈ 44 mm and leave the centres alone.
  Recommendation: move the centres to ~84 mm **and** grow E to ~41 mm (inner gap ≈ 43 mm ≈ 1.05 E). The AD already asked
  for "5 % closer". This is ~10 %.
- **Eye shape:** `Hu` 15.8 → ~19, `Hl` 21 → ~22, giving h/w ≈ 0.64. Set `b_in` −3 → 0 and `b_out` 5 → 4. Iris 22.5° stays; enlarge the pupil to 0.40.
  Soften the limbal ring (§4.3).
- **Jaw:** reverse the narrowing. Replace `jaw` 0.085 (narrower) with a **cheek/jaw fill**: +6–8 mm per side at the mouth line,
  fading to +3 mm at the chin, keeping the chin round (chin width ≈ 70 mm). Keep `chin_fwd`.
- **Eye line / cranium:** lower the cranium growth (`cranium` 0.065 → ~0.04), **or** lengthen the lower face by +8–10 mm
  (chin down) so the eyes sit at ≈ 0.53 H.
- **Nose:** shrink the alar width ×0.8, remove the bridge planes (smooth), build a rounded tip (spherical blend, Ø ≈ 9 mm) and
  upturn it 12°.
- **Mouth:** `mouth_w` stays at ~1.2, but measure the result against the iris-centre rule. Make the upper lip fuller (+30 %) and pull the
  lower lip **back** 1–2 mm (it protrudes). Lips should be part of the Head surface with colour from FacePaint/Lips, not a shell floating proud.

---
## 3. Topology and shape guidance

**Keep the MakeHuman CC0 topology.** Stylised faces use the same loop layout as realistic ones (Blender Artists thread). The loops just
describe simpler, rounder forms. Do not re-mesh with SDFs.

1. **Eyes:** at least 5 concentric loops around each opening (lid margin, lid roll, crease, orbit, brow/cheek blend). Leave the lids enough
   rows to close fully on `blink` without collisions (Roblox guide). Keep a clear gap between lid and brow loops so `raise` and `blink` don't
   crash. The upper crease is a **soft fold**, not a cut: shading only, ≤ 1.5 mm deep.
2. **Mouth:** at least 5 concentric loops (lip border, lip body, inner lip, outer orbicularis, cheek blend) with continuous radial flow, so
   `smile`, `O`, `E` and `open` deform cleanly. Lip border: one tight loop gives a soft, crisp vermilion line. That one loop is the only
   allowed sharp-ish edge.
3. **The nasolabial loop stays in the mesh** because the smile needs it, but at rest it must be **geometrically flat**: no crease, no
   shadow. The smile key may add a **very soft** cheek push, never a fold line.
4. **Smooth away** (mask-protected Taubin/Laplacian smoothing, then check curvature): nasolabial folds, tear troughs and malar bags, deep
   philtrum ridges, the chin dimple, the supraorbital ridge (keep one soft brow mass), temple hollows, zygomatic arch and cheekbone ridges,
   the forehead dent above the brows, neck tendons and the sternal notch, hard collarbones (soft hint only), and inner ear detail (keep the helix +
   one bowl). Male: Adam's apple ≤ 2 mm.
5. **Curvature rule:** at rest the face surface is **convex everywhere** except the lid crease, mouth corners and line, nostrils,
   the groove under the lower lip, and the ear bowl. Check with a mean-curvature or "cavity" view: any other concave patch is a bug.
6. **Shading normals:** after smoothing, **transfer normals** from a smoothed proxy (head shrinkwrapped to an ellipsoid-ish blob, blended 40–60 %
   over cheeks, forehead and jaw; not lids, lips or nose tip). This is the standard stylised-face trick for big, soft light shapes without
   noisy terminators. Export the custom normals in the glTF.
7. **Density:** 3–5k verts for the head region is enough. Render at subsurf 1 in Blender and don't rely on subsurf to hide faceting.
   Silhouettes (jaw, cheek, cranium) must be smooth at the base level.
8. **Inner eye corner:** a small rounded caruncle bump (pink, roughness 0.3) at the **same height** as the outer corner minus the tilt. The
   lid margins meet in a soft rounded "U", not a sharp slit, and nothing dark runs down towards the nose.
9. **Ears/neck:** ears join the head with a smooth blend. The neck goes from the jaw to the shoulders as one tapered cylinder.

---
## 4. Shading

Research (Zell 2015) says **material** drives appeal and eeriness more than shape. Smooth, evenly pigmented albedo wins, realistic
uneven pigmentation loses, and mismatches hurt. So the skin must be as stylised as the shapes.

### 4.1 Skin (Godot 4.5, Forward+)
- **Albedo:** even, low-frequency. Base tone + large soft value shifts only (±4 %): forehead/T-zone 3 % lighter, lids 5–8 % warmer and darker (rose),
  ears/nose tip/knuckles rosier. **No pores, no noise, no mottling.** Normal map: off on the face (or 0.1 for tiny lip texture).
- **Diffuse ramp / wrap:** `ndl_w = clamp((dot(N,L) + w) / (1 + w), 0, 1)` with **w = 0.35–0.45**, then
  `smoothstep(0.0, 0.55, ndl_w)` for a soft, wide terminator (≥ 0.25 band per STYLE_GUIDE §7).
- **SSS-lite:** tint the **terminator band** (ndl_w ≈ 0.15–0.45) towards a warm red-orange (`#E06A4E` light skin, `#B8452E` deep skin),
  strength 0.25–0.35, and tint the shadow side with the scene's lavender (`skin × (0.78, 0.70, 0.86)`, lifted, never grey).
  Optionally also enable Godot's `subsurf_scatter_enabled` + `subsurf_scatter_skin_mode` (strength 0.3–0.5) on Forward+. It's screen-space
  and costs little, but the custom ramp must still look right without it (Mobile/Compatibility fallbacks).
  (Pattern as in godotshaders "Stylized Skin": offset Lambert + hue-shifted shadow/edge + lit-side-only fresnel rim.)
- **Specular:** soft, broad. Roughness 0.50–0.60 (cheeks, forehead), 0.40 nose tip/cheekbone highlight mask, specular 0.35. Deeper skin
  tones get **more** sheen (roughness −0.05, specular +0.1) so they never look ashy.
- **Rim:** fresnel pow 3–4, strength 0.12–0.18, warm peach `#FFD2B8`, **masked by the lit side**.
- **AO:** only in the lid crease, nostrils, mouth corners, under the jaw, ear bowl, tinted warm violet, max 25 %.

### 4.2 Blush, lips, lids
- **Blush (default, every face):** elliptical Gaussian centred on the cheek apple (§2.1), size **0.9 E wide × 0.6 E tall**, tilted 10° up/out,
  feathered over ≥ 3 cm, opacity **0.22–0.32**. Colour = skin hue shifted to rose (`#E8898A` on light, `#C9605E` on medium, berry
  `#9E3F4E` on deep, at higher opacity 0.35). Secondary: nose tip 0.12, ear rims 0.15, chin 0.06. **Never directly under the lower lid.**
- **Natural lip colour:** skin × rose `#C8706F`, saturation +15 %, darker 8 % at the inner line and lighter 6 % at the centre of the lower lip.
  **Gloss:** roughness 0.28–0.35 + clearcoat 0.3 (glossy lipstick 0.12–0.18 + clearcoat 0.6). Keep the highlight a soft oval on the lower-lip centre.
  The lip border fades over ~1 mm, never a decal edge.
- **Upper lid:** 5–8 % darker warm-rose tint by default (base for eyeshadow).

### 4.3 Eye shader (keep the kit's geometry; tune the look)
- **Sclera:** warm off-white `#F3ECE4`, **never `#FFFFFF`**. Soft lavender-grey shading toward the corners (20 %) and a **lid shadow** band
  under the upper lid (top 25–30 % of the visible eyeball, multiply 0.65, tinted `#8A7FA8`). Roughness 0.15 (the cornea carries the gloss).
- **Iris:** concave disc under a cornea dome (as now), **or** parallax: offset the iris UV by the tangent-space view vector ×
  depth 0.15–0.25 iris radius. Paint a **soft** dark limbal ring (outer 10 % of the radius, 35–45 % darker, blurred, not black), a mid colour,
  and a lighter, more saturated ring around the pupil. Use low-contrast radial streaks and a **brighter lower-half crescent** (light "entering"
  the eye from above). Add +0.05–0.08 emission on the lower half so eyes don't go dead in shadow.
- **Pupil:** 0.40 iris diameter (female/child), soft edge. Optional fun pupils (heart/star/flower) as texture variants.
- **Catch-lights:** two. A **big one** (Ø 0.25–0.30 iris) upper-left and a **small one** (Ø 0.08–0.12) lower-right, **on the same side in both
  eyes**, soft-edged, unshaded white at 0.95. Best practice: compute them in the cornea shader from a fixed **view-space** light direction so
  they stay put when the eyes look around. Keep the current decals only as a fallback.
- **Cornea:** glossy, roughness 0.02–0.05, fresnel. It mustn't whiten the iris; alpha ≤ 0.05.

### 4.4 Liner and lashes
- **Liner:** a mesh strip along the upper lid margin, dark warm brown-black `#2B1D1C` (never pure black). It thickens from the inner third to
  the outer corner (0.3 mm → 1.2 mm at our scale ×2.5) and ends in a short soft flick **up and out** (≤ 0.15 E). It does **not** continue
  along the inner corner downwards.
- **Upper lashes:** 5–9 alpha cards per eye in clumps, longest at the outer third (female 0.25–0.35 E; male 0.10–0.15 E or liner-only),
  curling up/out. Lower lashes: female 3–5 tiny clumps at the outer third only (or painted); male none.
- **Rendering in Godot:** `transparency = ALPHA_SCISSOR` (threshold 0.4–0.5) + `alpha_antialiasing_mode = ALPHA_TO_COVERAGE`
  (no sorting problems, soft edges with MSAA), `cull_mode = DISABLED`. Liner opaque or scissor. Keep render_priority Lashes/Liner +2 as in the
  kit README. Lash colour defaults to the liner colour and is customisable.

---
## 5. Character-creator option list (cozy-game expectations)

What players expect, from public wiki and press pages. Dreamlight's Wardrobe has ~8 presets per face part (eyes, nose, mouth, jaw), 14 brow
shapes, 12 pupil styles, eyeshadow, lipstick, blush and freckles with colour + opacity, birth marks, face paint, and 17 realistic + 13
"colourful" skin tones. Palia has preset faces, 60 hair colours applicable to main/highlight/brows, eyeliner (7 colours), lipstick (17),
blush (11), and later added **gloss and opacity sliders** for makeup. **Presets plus colour and opacity sliders** is the genre norm:
easy to make pretty, hard to make ugly. We follow that. Shape sliders, if any, stay narrow (±15 %) and are clamped to the §2 ranges.

**Implementation key:** **SK** = shape key (blend shape on Head + all overlays carrying the same name); **MESH** = swap a kit sub-mesh;
**TEX** = texture-layer mask (Texture2DArray slice selected by index) composited in the FacePaint/skin shader; **MAT** = material uniform.

| category | options (v1 target) | implementation |
|---|---|---|
| Body/face preset | 8 full-face presets per body type (each = a named blend of the parts below), incl. at least 2 with East-Asian features, 2 with African features, 1 South-Asian, 1 freckled, 1 soft-round, 1 heart-shaped | preset = JSON of SK weights + TEX indices + MAT values |
| Face shape / jaw | 8: oval, round, heart, soft-square, long-soft, wide-cheek, pointed-soft (still ≥ 0.30 W chin), full | SK on Head (`fs_*`), mutually exclusive weights |
| Eye shape | 8: doe/round, almond, upturned, downturned, **hooded**, **monolid**, sleepy, wide-bright | SK on Head + lid shells + liner + lashes + lid shadow (`es_*`); the kit must carry the same keys on every eye mesh |
| Eye size | slider ±10 % | SK `eye_size` (scale about the eye centre; eyeball scales too) |
| Eye colour | 24 swatches (browns ×6, hazels ×3, greens ×4, blues ×4, greys ×2, amber ×2, violet, teal, rose-gold) **+ heterochromia toggle** (separate L/R) **+ ring colour** | MAT on `kit_iris` (outer/mid/inner colours ×2 sides) |
| Pupil style | 4–6: round (default), soft-heart, star, flower, cat-slit (fantasy) | TEX slice in the iris |
| Brows | 12 shapes (soft arch, straight, high arch, bushy, thin, rounded, feathered, angled, short, tapered, natural-full, slit-optional) × colour (default = hair × 0.6, or free) × opacity | MESH strip variants **or** one strip + TEX alpha slice; MAT colour |
| Lashes | 7: none/natural, wispy, doll (round), winged, bold, clumped, bottom-heavy; + colour | MESH (lash card sets) + MAT colour |
| Eyeliner | 6 styles: none, tightline, classic, soft wing, cat, puppy (down-turned) × 8 colours (black-brown, brown, navy, plum, teal, forest, gold, white) × thickness | liner MESH variants or TEX alpha on the liner strip + MAT |
| Eyeshadow | 8 styles: none, soft wash, smoky, cut crease, halo, outer-V, lower-lash smudge, rainbow/gradient × colour (+ optional second colour) × opacity × **shimmer** | TEX masks (2 channels for 2 colours) in FacePaint + MAT (colour, opacity, roughness/sparkle) |
| Lipstick | 24 colours (nudes ×6 across skin tones, pinks, corals, reds, berries, plums, browns, fantasy) × **finish** (matte → satin → gloss slider) × opacity × style (full, blotted/gradient, ombré, liner-defined) | MAT on Lips (albedo, roughness 0.6→0.15, clearcoat) + TEX style mask |
| Blush | 12 colours × 4 placements (apples, draped up to the temple, across-the-nose "sun-kissed", soft low) × opacity | TEX masks + MAT |
| Freckles | 5 patterns (nose bridge, cheeks light, full face, sparse large, shoulders/arms) × colour × opacity | TEX on the skin shader (face + body) |
| Beauty marks | 8 placements (upper lip L/R, cheek, under eye, chin, temple, jaw, none) | TEX decal atlas |
| Skin details | vitiligo (3 patterns), under-eye shadow (soft, off by default), rosy nose/cheeks, scar (1–2 soft) | TEX layers |
| Face paint (fun) | 8: hearts, stars, whiskers, flower cheek, freckle-stars, bandage, mud smudge, sparkle | TEX decal atlas, colour |
| Skin tone | **30 realistic swatches** (Fitzpatrick I–VI, each in warm / neutral / cool / olive undertones) + **10 fantasy** (lavender, mint, sky, peach-gold…) | MAT: base colour **plus a matched set** (terminator tint, shadow tint, blush default, lip default, spec). Don't just darken one albedo |
| Nose | 8: button, upturned, soft straight, small round, wide soft, broad flat-bridge, narrow, soft aquiline | SK `ns_*` |
| Mouth | 8: full, heart, wide smile, bow, round, pouty, thin, wide-full | SK `ms_*` on Head + Lips + FacePaint |
| Ears | 4: round, small, pointed-elf, long-elf (fantasy) | SK or MESH |
| Default expression | 3: gentle smile (default), cheerful, sleepy-content | SK weights preset (`soft_smile`, `smile`, lids) |
| Hair colour | **48–60 swatches** (natural + pastel + vivid) + **two-tone**: main + secondary × pattern (ombré tips, dark roots, highlights/streaks, peekaboo under-layer, split) × blend softness | MAT on the hair shader: hair kit already provides UV.x root→tip + COLOR.a mask. Patterns = UV.x gradients or a lock-id mask |
| Facial hair | stubble 3, beards 6, moustaches 4 × colour (default = hair) | MESH + TEX |
| Glasses | 4 frames × colour | MESH accessory |

Pipeline notes: one 2048² face atlas. The shader composites skin → freckles/marks → blush → eyeshadow → face paint (FacePaint overlay)
with style masks as a `Texture2DArray`, so all options cost one draw. Keep the total blend shapes ≤ ~48 per face, and every new SK must
exist (zero-delta is fine) on Head, FacePaint, Lips, lids, liner, lashes, lid shadow and brows so `CharArtV2.set_expression`/`set_shape`
drives them together.
Hard rule for the UI team: **every combination of presets at default sliders must pass the §6 checklist.** Ship nothing that can produce an
alien face (clamp eye spacing, eye size and chin width).

---
## 6. Acceptance checklist (Art Director, per render; front + 3/4 + profile, warm key + lavender fill, denoised)
1. **Silhouette is a soft U/egg:** jaw width at the mouth line ≥ 0.75 W, chin a rounded 0.32–0.36 W (female), no V-point, no cheek hollow.
2. **Eye spacing and placement:** inner-corner gap 1.0–1.15 E; eye line 0.52–0.54 H from the crown (adult); E 0.20–0.22 W (female).
3. **Eyes read soft and alive:** opening h/w ≥ 0.62 (female), lid over the top 12–15 % of the iris, no white below the iris, pupil ≈ 0.4 iris,
   soft limbal ring, 2 catch-lights on the same side in both eyes, warm off-white sclera with lid shadow.
4. **Inner corners are clean:** rounded pink caruncle, no dark wedge or slant running towards the nose; tilt +3–4° only.
5. **Nose is small and soft:** alae ≤ 0.8 × inner gap, rounded upturned tip with a highlight, no bridge ridge or side planes from the front.
6. **Mouth smiles:** width ≈ 0.85–0.95 × iris-centre distance, corners 2–3 mm up with a tuck, upper:lower 1:1.5, lips flush with the skin
   (not protruding), soft gloss oval on the lower lip.
7. **Brows frame, not float:** tapered arch, peak at ~2/3, lower edge 0.45–0.55 E above the crease, colour = hair darkened, soft alpha edge.
8. **Skin is smooth and evenly pigmented:** no faceting, pores, grain or noise. Soft wide terminator with a warm SSS band, lavender (never grey)
   shadows, warm rim on the lit side only.
9. **Blush and makeup sit right:** blush on the apples (not under the lid), feathered ≥ 3 cm, opacity ≤ 0.32; lids 5–8 % rosier; makeup layers
   are soft-edged.
10. **Zero realism leftovers and the "would I pick this face?" test:** no nasolabial folds, tear troughs, neck tendons or bony ridges (curvature
    check). At gameplay distance (~6–10 m) and in a 3 m close-up, the default face reads **friendly, pretty and calm**. Show it next to the
    owner's ref_09/10/11 at the same size: it belongs in the same family without resembling any of their characters.

---
## Sources (public; paraphrased)
- Glocker et al. 2009, *Baby Schema in Infant Faces Induces Cuteness Perception and Motivation for Caretaking in Adults* (forehead, eye,
  nose and mouth ratios that raise cuteness): https://pmc.ncbi.nlm.nih.gov/articles/PMC3260535
- Cuteness / Kindchenschema overview: https://en.wikipedia.org/wiki/Cuteness
- Disney Research, *Designing Animated Characters for Children of Different Ages* (children disliked enlarged heads, and close-set eyes
  were not preferred): https://la.disneyresearch.com/wp-content/uploads/Designing-Animated-Characters-for-Children-of-Different-Ages-Paper.pdf
- Zell et al. 2015, *To Stylize or not to Stylize?* (material and albedo drive appeal and eeriness, and shape/material mismatches hurt):
  https://ls7-gv.cs.tu-dortmund.de/publications/2015-stylize.pdf and slides https://cg.cs.tu-dortmund.de/downloads/publications/2015/sigasia2015-slides.pdf
- MacDorman et al. (enlarged eyes on realistic faces raise eeriness; matched eye/skin realism is less eerie), reviewed in
  https://pmc.ncbi.nlm.nih.gov/articles/PMC4264966
- Dreamlight Valley Wardrobe/customisation (presets per part, colour + opacity, skin-tone counts): https://dreamlightvalleywiki.com/Wardrobe_menu ;
  https://gamerjournalist.com/how-to-create-a-character-in-disney-dreamlight-valley/ ; https://pcgamer.com/ive-already-sunk-over-an-hour-into-disney-dreamlight-valleys-free-character-creator
- Palia customisation (faces, 60 hair colours main/highlight/brows, eyeliner/lipstick/blush colours, gloss/opacity sliders):
  https://paliawiki.org/-/Guide:Character_Customization ; patch 0.172 additions: https://mmobomb.com/news/palia-update-introduces-player-requested-character-customization
- Face topology and edge flow for expressions: https://create.roblox.com/docs/art/characters/creating/modeling-best-practices ;
  https://blenderartists.org/t/disney-and-just-regular-face-topology/654815 ; Blender Studio stylized character workflow:
  https://studio.blender.org/training/stylized-character-workflow/
- Stylised skin shading pattern in Godot (offset Lambert, hue-shifted shadow, lit-side fresnel rim): https://godotshaders.com/shader/stylized-skin/
- Stylised eye construction (sphere + separated iris/pupil + highlight shells + iris gradient): https://80.lv/articles/see-how-you-can-make-stylized-eyes-using-zbrush-in-this-tutorial
- Disney eye research context: https://history.siggraph.org/wp-content/uploads/2022/09/2017-Talks-Lopez_The-Eyes-Have-It-Comprehensive-Eye-Control-for-Animated.pdf
