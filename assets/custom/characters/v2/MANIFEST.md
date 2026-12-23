# Character art v2 — MANIFEST (Dreamlight-style, humanoid rig)

**Use this, not the v1 KayKit-rig parts** (v1 stays in ../ until Player/NPC switch over).
- Base: MakeHuman CC0 mesh (see ../LICENSES.md), stylised to ~6.0–6.3 heads (adults), ~4.5 (child): big soft eyes with
  iris/pupil/catch-light geometry, upper lash line, small nose, small smiling mouth with lip tint, cheek blush, 5-finger hands.
- **Skeleton** `Rig` (Godot SkeletonProfileHumanoid names 1:1 + `LeftHandSlot`/`RightHandSlot`): Root, Hips, Spine, Chest, UpperChest,
  Neck, Head, Jaw, LeftEye, RightEye, L/R Shoulder, UpperArm, LowerArm, Hand, Thumb(Metacarpal/Proximal/Distal),
  Index/Middle/Ring/Little(Proximal/Intermediate/Distal), UpperLeg, LowerLeg, Foot, Toes. T-pose rest with 10° elbow / 4° knee bends.
- **Builds**: `slim` (1.86 m, player default), `sturdy` (1.88 m, player), `elder` (1.74 m), `child` (1.33 m). Each part file
  carries the skeleton of its build: `<slot>/<id>.glb` = slim, `<slot>/<build>/<id>.glb` = other builds (`variants` in catalogue).
- **Body types (SPEC v25)**: every player build exists feminine (`slim`, `sturdy`, `elder`: every save from before v25) and
  masculine (`slim_m`, `sturdy_m`, `elder_m`): flat chest with a soft pectoral plate, shoulders 1.6-2.2 cm wider each side, narrower
  hips and seat, thicker neck base, hands/feet 6-8 % larger. Same rig and bone names; the head chain (Hips..Head, eyes, jaw) has the
  exact feminine rest, so face kit, hair kit and hats bind unchanged. Every garment id has one file per body id
  (`<slot>/<build>_m/<id>.glb`); `Wardrobe.path_for(cat, id, body)` resolves it, so outfits, gifts and mystery items always come in the
  wearer's variant. Source: `tools/charart/masc/` (mascify.py, masc_field.py, fit_bodytypes.py); runtime helper `body_types.gd`; data
  `body_types.json` (garment status refit / needs_design / designed).
- **Body GLB** = Body_Head, Body_Torso, Body_Arms, Body_Hands, Body_Legs, Body_Feet (skin, custom normals) + Brows (role hair) +
  Lashes + EyeLeft/EyeRight (sclera fixed_white, iris role `eye`, fixed_shine catch-light; rigid to the eye bones → eye look-at).
- **Colour roles** = material names (skin, hair, eye, primary, secondary, fixed_*). Final = role colour × vertex colour × fabric detail.
- **Fabric detail**: `fabric[role]` names a tiling texture pair in `textures/` (knit, linen, denim, felt, leather, skin, hair), applied
  triplanar in object space by `charart_v2.gdshader` (Lookdev lighting + skin subsurface + fabric sheen). Loader: `charart_v2.gd`
  (`CharArtV2.instantiate_look(look)`, `CharArtV2.dress(skeleton, look)`).
- **Hides**: clothing lists Body_* meshes it covers; hats hide hair meshes whose names start with `HairTop`.


## Part list (generated)


### body (4)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_slim | body/slim.glb | Slender | skin=Skin, eye=Eyes, hair=Brows | skin:skin |  | slim |
| ca2_sturdy | body/sturdy.glb | Sturdy | skin=Skin, eye=Eyes, hair=Brows | skin:skin |  | sturdy |
| ca2_elder | body/elder.glb | Elder | skin=Skin, eye=Eyes, hair=Brows | skin:skin |  | elder |
| ca2_child | body/child.glb | Child | skin=Skin, eye=Eyes, hair=Brows | skin:skin |  | child |

### hair (10)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_bob | hair/bob.glb | Chin Bob | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_braids | hair/braids.glb | Twin Braids | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_curly_puff | hair/curly_puff.glb | Curly Puff | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_long_wavy | hair/long_wavy.glb | Long Waves | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_man_bun | hair/man_bun.glb | Top-knot Bun | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_pigtails | hair/pigtails.glb | Bunches | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_ponytail | hair/ponytail.glb | High Ponytail | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_short_spiky | hair/short_spiky.glb | Spiky Crop | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_tousled | hair/tousled.glb | Tousled Mop | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |
| ca2_undercut | hair/undercut.glb | Swoop Undercut | hair=Hair, secondary=Hair ties | hair:hair |  | slim, sturdy |

### top (10)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_apron_dress | top/apron_dress.glb | Apron Dress | primary=Dress, secondary=Apron | primary:linen, secondary:linen | Body_Torso / replaces bottom | slim, sturdy |
| ca2_blouse | top/blouse.glb | Puffy-Sleeve Blouse | primary=Blouse, secondary=Bodice | primary:linen, secondary:felt | Body_Torso | slim, sturdy |
| ca2_cardigan | top/cardigan.glb | Snug Cardigan | primary=Cardigan, secondary=Under-top | primary:knit, secondary:linen | Body_Torso, Body_Arms | slim, sturdy |
| ca2_hooded_cloak | top/hooded_cloak.glb | Hooded Cloak | primary=Cloak, secondary=Shirt | primary:felt, secondary:linen | Body_Torso, Body_Arms | slim, sturdy |
| ca2_overalls | top/overalls.glb | Farmer Overalls | primary=Denim, secondary=Shirt | primary:denim, secondary:linen | Body_Torso, Body_Legs / replaces bottom | slim, sturdy |
| ca2_raincoat | top/raincoat.glb | Puddle Raincoat | primary=Coat, secondary=Toggles | primary:felt, secondary:leather | Body_Torso, Body_Arms | slim |
| ca2_sweater | top/sweater.glb | Cosy Sweater | primary=Knit, secondary=Ribbing & stripe | primary:knit, secondary:knit | Body_Torso, Body_Arms | slim, sturdy |
| ca2_tshirt | top/tshirt.glb | Comfy Tee | primary=Shirt, secondary=Trim | primary:linen, secondary:linen | Body_Torso | slim, sturdy |
| ca2_tunic | top/tunic.glb | Adventurer Tunic | primary=Tunic, secondary=Belt & cuffs | primary:linen, secondary:leather | Body_Torso, Body_Arms | slim, sturdy |
| ca2_vest_shirt | top/vest_shirt.glb | Vest & Shirt | primary=Vest, secondary=Shirt | primary:felt, secondary:linen | Body_Torso | slim, sturdy |

### bottom (6)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_bloomers | bottom/bloomers.glb | Puffy Pantaloons | primary=Pantaloons, secondary=Cuffs | primary:linen, secondary:linen | Body_Legs | slim |
| ca2_long_skirt | bottom/long_skirt.glb | Meadow Maxi Skirt | primary=Skirt, secondary=Tiers | primary:linen, secondary:linen | Body_Legs | slim |
| ca2_shorts | bottom/shorts.glb | Turn-up Shorts | primary=Shorts, secondary=Turn-ups | primary:linen, secondary:linen |  | slim |
| ca2_skirt | bottom/skirt.glb | Twirl Skirt | primary=Skirt, secondary=Waistband | primary:linen, secondary:linen |  | slim |
| ca2_trousers | bottom/trousers.glb | Comfy Trousers | primary=Trousers, secondary=Waistband | primary:linen, secondary:leather | Body_Legs | slim, sturdy |
| ca2_work_trousers | bottom/work_trousers.glb | Patched Work Trousers | primary=Trousers, secondary=Knee patches | primary:denim, secondary:leather | Body_Legs | slim |

### shoes (6)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_ankle_boots | shoes/ankle_boots.glb | Lace-up Ankle Boots | primary=Boots, secondary=Sole | primary:leather, secondary:leather | Body_Feet | slim |
| ca2_boots | shoes/boots.glb | Tall Boots | primary=Leather, secondary=Sole & cuff | primary:leather, secondary:leather | Body_Feet | slim, sturdy |
| ca2_clogs | shoes/clogs.glb | Wooden Clogs | primary=Clog upper | primary:felt | Body_Feet | slim |
| ca2_slip_ons | shoes/slip_ons.glb | Rounded Slip-ons | primary=Shoes, secondary=Sole | primary:felt, secondary:leather | Body_Feet | slim |
| ca2_slippers | shoes/slippers.glb | Fluffy Slippers | primary=Fluff, secondary=Pompom & sole | primary:felt, secondary:felt | Body_Feet | slim |
| ca2_wellies | shoes/wellies.glb | Puddle Wellies | primary=Rubber, secondary=Trim & sole | primary:felt, secondary:felt | Body_Feet, Body_Legs | slim |

### hat (9)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_bandana | hat/bandana.glb | Polka Bandana | primary=Bandana, secondary=Dots | primary:linen, secondary:linen | HairTop | slim |
| ca2_beanie | hat/beanie.glb | Cosy Beanie | primary=Knit, secondary=Cuff & pompom | primary:knit, secondary:knit | HairTop | slim |
| ca2_bear_hat | hat/bear_hat.glb | Bear-ear Hat | primary=Fur, secondary=Inner ears | primary:felt, secondary:felt | HairTop | slim |
| ca2_beret | hat/beret.glb | Painter's Beret | primary=Beret, secondary=Band | primary:felt, secondary:felt | HairTop | slim |
| ca2_cap | hat/cap.glb | Newsboy Cap | primary=Cap, secondary=Peak & button | primary:felt, secondary:felt | HairTop | slim |
| ca2_flower_crown | hat/flower_crown.glb | Flower Crown | primary=Flowers A, secondary=Flowers B |  |  | slim |
| ca2_rain_hat | hat/rain_hat.glb | Sou'wester Rain Hat | primary=Oilskin, secondary=Band | primary:leather, secondary:leather | HairTop | slim |
| ca2_straw_hat | hat/straw_hat.glb | Straw Sun Hat | primary=Straw, secondary=Ribbon | primary:linen, secondary:linen | HairTop | slim |
| ca2_witch_hat | hat/witch_hat.glb | Wide-brim Witchy Hat | primary=Hat, secondary=Band | primary:felt, secondary:felt | HairTop | slim |

### acc (4)

| id | file | label | colour roles | fabric | hides / replaces | builds |
|---|---|---|---|---|---|---|
| ca2_beard | acc/beard.glb | Bushy Beard | hair=Beard (hair colour) | hair:hair |  | slim |
| ca2_glasses | acc/glasses.glb | Round Glasses | primary=Frames |  |  | slim |
| ca2_satchel | acc/satchel.glb | Forager's Satchel | primary=Bag, secondary=Flap | primary:leather, secondary:leather |  | slim |
| ca2_scarf | acc/scarf.glb | Knitted Scarf | primary=Scarf, secondary=Stripes | primary:knit, secondary:knit |  | slim |

## Villager looks (`looks` in catalogue.json)

- **maple** (ca2_sturdy): Baker: brown dress, big dusty-rose apron, auburn bun.
- **brann** (ca2_sturdy): Blacksmith: leather vest over rolled sleeves, charcoal patched trousers, big black beard.
- **posy** (ca2_slim): Tailor: lavender puff-sleeve blouse + plum bodice, plum trousers, floppy pointed hat, round specs, tape-measure scarf.
- **fennick** (ca2_slim): Shopkeeper: teal waistcoat over mustard shirt, pocket trousers, satchel, spiky ginger hair.
- **barnaby** (ca2_elder): Old fisher: navy jumper, olive waders, mustard sou'wester, huge white beard.
- **juniper** (ca2_slim): Herbalist: moss cloak over sage shirt, mossy bob, flower crown, herb satchel.
- **rowan** (ca2_slim): Carpenter: forest-green dungarees over burnt-orange shirt, honey-blond mop.
- **orrin** (ca2_elder): Librarian/stargazer: midnight shirt under sky-blue mantle, slouching pointed hat, specs, long grey beard.
- **pip** (ca2_child): Kid (child build, ~4.5 heads): rose tunic, blue shorts, orange bear-ear hat, explorer satchel.
- **marigold** (ca2_sturdy): Tavern keeper: marigold blouse + red bodice, deep red maxi skirt, red head-scarf over golden curls.
