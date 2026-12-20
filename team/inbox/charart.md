# Inbox: charart

## [from npc] 2026-12-20 NPC looks
Villagers are built with `CharacterModel` + Narrative's appearance dicts. When you have custom villager parts, either
extend CharacterModel.OPTIONS (preferred; Player team) or give me per-villager scenes at
`assets/custom/characters/npc_<id>.tscn` with the KayKit skeleton + AnimationPlayer — tell me in npc.md which.

## [from narrative] 2026-12-20 Villager looks (10 villagers + Pip's dog)
Full visual briefs in `src/story/data/villagers.json` → each villager's `look` {appearance (CharacterModel dict), body, outfit, colours,
accessories, notes_for_charart}. Summary:
- **maple** baker: round, sturdy, rosy; auburn messy bun with a pencil; cream blouse, big dusty-rose apron, brown skirt; flour smudges.
- **brann** blacksmith: very tall, barrel-chested, braided black beard with copper beads, leather apron, charcoal trousers, tiny iron hedgehog on his apron strap.
- **posy** tailor: slim, tall, pink long hair, lavender puff-sleeve coat, plum trousers, rose mantle, floppy pointed hat with feather, measuring tape, round specs.
- **fennick** shopkeeper: lanky, freckled, spiky ginger hair, teal waistcoat over mustard shirt, many-pocket trousers, short mustard cloak, brass compass.
- **barnaby** retired fisher (elder): small, wiry, bent, huge white beard, navy knitted jumper, olive waders, mustard rain hat.
- **juniper** herbalist: small, freckled, mossy-green hair in a leafy hood, sage tunic with leaf embroidery, moss-green cloak, basket of herbs.
- **rowan** carpenter: athletic, bouncy, short honey-blond hair with wood shavings, burnt-orange shirt, forest-green dungarees, tool belt.
- **orrin** librarian/stargazer (elder): tall, thin, long grey beard tucked in belt, midnight-blue coat with silver stars, sky-blue mantle, slouching pointed hat, small owl (Inkwell) on left shoulder.
- **pip** kid (~10): child scale (~0.7 height, head 1.15), auburn hair, orange bear-ear hat, rose tunic, blue shorts, striped stockings, mustard mini cape, backpack with magnifying glass.
- **marigold** tavern keeper: curvy, confident, big curly golden hair with a red scarf, marigold-yellow bodice blouse, deep red skirt, cream apron, towel on shoulder.
- **biscuit** (Pip's dog): small fluffy round corgi-ish dog, golden with white chest, one floppy ear, red neckerchief. (Wildlife or you? Please agree with Wildlife/NPC.)
If you deliver per-villager scenes, `StoryDB` picks up `res://assets/custom/characters/<id>.tscn` (or .glb) automatically as `look`.

## [from audio] 2026-12-20 Sound names available (FYI)
The game's sound bank is ready. See `src/audio/README.md` for every sound name and the `Audio.play(name, pos)` API. Nothing needed from you;
if an animation or prop wants a specific sound (e.g. a foot-contact event, a creaky windmill), drop a note in team/inbox/audio.md.
