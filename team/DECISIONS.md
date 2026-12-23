# Decisions log (producer)
- 2026-12-20 Engine Godot 4.5.1; co-op host/join ENet (Steam later via GodotSteam); KayKit CC0 + custom Blender art.
- 2026-12-20 Design v2: 5 tool tiers, soil patches, blueprint housing, Palia x Dreamlight art direction.
- 2026-12-20 Design v3: villagers with schedules + stories, main quest, random events, weather, wildlife, rare fishing pools + bait.
  Map scope for now: plots area + village hub + waters fully finished; forest/quarry/meadow playable but can be lighter.
- Time scale: 1 in-game day = 24 real minutes (1 real second = 1 game minute). Schedules use game hours 0-24.
- 2026-12-20 Design v4: textured & polished, never chibi/clay. Art Director + Materials hired. Characters rebuilt Dreamlight-style on new humanoid rig.
## Producer follow-ups (check every check-in)
- [x] (13:4x) When Character art posts the new humanoid rig GLB (team/inbox/animation.md), resume the Animation agent to re-bake hv clips:
      HV_RIG=humanoid HV_RIG_GLB=<path> python tools/anim/build.py ; make_library.gd --src=res://tools/anim/baked_humanoid/ --out=res://assets/custom/animations/hv_anims.res
- [ ] Owner to allow acg-download.struffelproductions.com, api.polyhaven.com, dl.polyhaven.org for CC0 texture downloads.
- [ ] Show owner: charart lineup v2 + AD-approved hero pieces (bakery, cottage_rose, oak, lake shore, player, villager).
- 2026-12-20 14:23 Owner away; studio to deliver a finished product. Owner rejected charart lineup v2 (faces not Disney enough) → head-first redo, AD-gated.
  Owner decisions so far: single-player first; per-character progression & bundles; community goals separate; personal storage pool;
  per-visitor plot permissions; grid + Z free placement; trading only at booths; Help Board; shared harvest window + respawn.
## Producer plan while owner away
1. Get the integrated build booting clean (errors → teams) and export an early Windows playtest build.
2. Art bar via AD; show owner approved before/after when back.
3. QA agent pass once systems settle; then full Windows build + notes.

## 16:10 follow-up (producer)
- Housing agent ended twice without picking up its next tasks. At the next check-in, resume it or reassign: wire metal/painted/plaster_clean sets, minimum interior clutter (shelf+books+candles, herbs, 2 frames, rug), porch hydrangeas, rerun housing_boot, send an interior image.
- Owner's Blender 5.3.1 is connected over MCP with Poly Haven on. Getting exports back needs a connected PC folder; ask the owner only when a team actually needs an asset.
- Materials: once the import lock is free, run `tools/godot.sh --headless -s res://tools/materials/check_tres.gd` and expect "materials ok=84 bad=0". Integration should fold this into its pre-export checks.
- 16:30 Lookdev v2.2: all 21 buildings rebuilt with textured kit; needs ONE Godot verification shot (plaza golden hour + bakery/cottage hero), an FPS check (tavern 141k tris) and AD final review. Resume lookdev/AD at check-in if not delivered.
- 16:35 Hair kit delivered (8 styles, tools/charart/hairkit). Decision: v0.1 uses the default Head-only hair files; spring-bone hair comes after the playtest. Character Art integrates per team/inbox/charart.md ("fabric": {}, hat_file, Locks mesh naming) once the AD approves. The AD has been resumed to review the hair kit and lookdev v2.2.
- 17:00 OWNER: (a) Buildings look good; keep the AD colour fixes. (b) Swaying hair required in v0.1 for long styles; short styles static. (c) Faces are the top art priority: smoother, cuter, cozy Disney-style, big eyes OK, nothing "alien". Character creator must offer eye shape and colour, brows, lashes, eyeshadow, lipstick, blush and hair colour. Research Disney/Dreamlight/Palia face design from PUBLIC sources only; never extract or copy their game assets.
- 17:25 Housing: textured starter furniture set requested (bed, table, chairs, lamp, wardrobe) to replace the plastic-looking KayKit set. Confirm at check-in that it actually started.
- 18:05 OWNER: no sleeping at all (MMO shared time). Beds are decorative lie-down only. See SPEC v11. Farm removes sleep/time-skip; UI removes any sleep prompt; Integration updates tests and PLAYTEST_NOTES.
- 19:40 OWNER PLAYED v0.1. Full list in team/PLAYTEST_FEEDBACK_v0.1.md (P1–P16). Design v12: instanced home plots via a Home Gate, Visiting Board inside the plot. Every item goes into v0.2.
- 19:45 OWNER design v13: enterable village buildings with interiors and keepers (blacksmith with forge, tool repair + tier recipes; general shop; tavern with tabletop games players can join; kitchen/restaurant with chef recipes; premium shop later as a closed boutique). Tool durability is new. Village Interiors specialist hired.
- 20:00 Producer: cleared a stale .git/rebase-merge left by the 18:02 autostash (did NOT continue/abort the rebase, which would have re-applied old files). The stash commit is kept as tag backup/autostash-1802 for anyone still missing work.
- 20:10 ENV_BRIEF.md landed (team/review). Producer decisions: (a) adopt §2 metrics and §8 checklist as binding; (b) stations move into the real shops — Layout SHOP/WARDROBE/WORKBENCH/COOKING constants may change, owned by the Village Interiors lead (v13) who must announce new values in every inbox; (c) default camera lower and closer (pitch about -8 to -10 deg, distance 5–6 m) — Movement specialist; (d) plaza paving 24 m across with 6–9 m streets — World; (e) Integration fails the export check on any KayKit fallback for ring buildings; (f) grass about 10x denser per the brief's recipe within the performance budget.
- 20:15 OWNER: the game lives at C:\Users\lthar\Desktop\Hearthvale on his PC (connected; visible to device_bash as $HOME/mnt/Hearthvale; holds v0.1 exe + pck). Deliver future builds there as well as by file card: the device VM has GitHub access, so the simplest route is a GitHub release asset or staged zips copied in; keep the previous build in a subfolder (old_v0.1) rather than overwriting. Saves are in %APPDATA%, not this folder.
- 20:28 AD finished its pass and is stopped; resume it (a0463146558499803) at the next check-in or when any of these land in team/review: water_1_*, movement_1, wardrobe_1, Godot face shots (3 m/8 m), world_v3, plaza Forward+ re-shoot, housing_v5 interior, interiors_*, skillfeel_*. Camera and station-scale routing it asked for is already done (Movement a3f859d8ca37a9135, Systems ac6eb60bde874f980). Rule: no P-item is closed on the tracker without an image.
- 20:45 P1 root cause: kits/face/face_<build>.glb has a mesh node AND a bone both named "Head"; Godot renames the bind to Head_2, which the body skeleton lacks, so the face collapses to the origin. Hotfix in charart_v2.gd (_fix_kit_skin) + FaceStyle hardening (never swaps in a broken mesh). PROPER FIX owed by eye/face: unique mesh node name in the kit export. Confirmed: the 18:46 v0.1 build shows no face on Slim and Soft; Sturdy/Elder/Child were on the old head and fine. A re-export is required once the windowed sheet confirms the fix.
- Producer note: FaceStyle's runtime mesh rebuild is KEPT (it adds face UVs and eye-shape keys; disabling it would switch off makeup, painted brows and eye shapes). It is now fail-safe. Kill switch if ever needed: FaceStyle.rebuild_meshes = false.
- 20:55 Systems finished: P10 (quest stall: NEXT STEP card + 3 real stalls fixed), P12 (floating lights), P13 (villager overlap), P18 (all floating text gone, icon signs), P19 (stall/board/post scale, 0.92 m worktops), P14 (ledger collider), P24 (events never on water). Systems agent is stopped; src/gameplay is now Skill-feel only. Remaining from its audit: event merchant wagon, stove and kitchen table are still KayKit (route to Props or Interiors).

## 2026-12-22 22:29 — Owner: no child playable character
- The character creator must NOT offer a child body for the player. Player bodies: slim, sturdy, elder (and soft when it exists).
- Children exist only as NPC villagers (e.g. Pip). Child NPCs are never romanceable: any romance/dating/gifting-affection system must exclude them outright.
- Old saves with a child player body migrate to slim on load.

## 2026-12-22 22:50 — Owner: deliveries must be ready to run
- Every build is delivered straight into C:\Users\lthar\Desktop\Hearthvale fully unpacked and joined: Hearthvale.exe + Hearthvale.pck + PLAYTEST_NOTES.md at the top level, ready to double-click.
- The owner never unzips or runs anything (no JOIN_DATA.bat steps). The producer does any unzip/join on the device and verifies the pck sha256 there.
- PLAYTEST_NOTES "How to run" = just "double-click Hearthvale.exe". Zips/parts/checksums go in _install, never the top level.

## 2026-12-23 — Producer: felled-tree logs stay visual
- Felled trees split into 3 visual logs; each harvest share in the 60 s shared window carries one log to that player. No walk-over pickups — keeps SPEC v5's shared harvest-window rule intact.
- (23 Dec 02:13) After the on-device sha256 check passes, the producer deletes the _install leftovers (zips, split parts). The owner's folder should hold only Hearthvale.exe, Hearthvale.pck, PLAYTEST_NOTES.md and old_vX folders.

## 2026-12-23 02:32: Owner: SPEC v17, no day counter; real-world calendar for seasons and events (no FOMO for late joiners)
