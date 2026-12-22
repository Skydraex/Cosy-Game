# Hearthvale v0.1.1 playtest build (Windows)

Built 22 Dec 2026 from commit aca46f8. This is a corrected build of v0.1: the missing-face bug is fixed and the systems
work from your first round of feedback is in. Most of the art, movement and clothing uplift you asked for is NOT in yet;
see "Not in this build" so you know what not to judge.

## How to run
1. Unzip all THREE zips into the same empty folder (part 1 is the game, parts 2 and 3 are the data, split in two because
   of a 400 MB file limit). Double-click `JOIN_DATA.bat` once: it joins the two data parts into `Hearthvale.pck`
   (801,237,028 bytes). Then run `Hearthvale.exe`. Keep your v0.1 copy in a separate folder if you want to compare.
2. Windows may show a "Windows protected your PC" box because the build is not signed: More info > Run anyway.
3. Saves are in `%APPDATA%\Godot\app_userdata\Hearthvale\`. Old v0.1 saves are migrated (your plot moves to your home
   plot). For a clean test, delete that folder first.

## What changed since v0.1
- **Faces are back on every body.** The Slim face falling to the floor was a naming clash in the new face kit. This build
  ships the previous head on all four bodies; the new face is switched off until it passes its checks.
- **Home plots (design v12).** There are no plots in the shared valley any more. Walk through the **Home Gate** in the
  village to reach your own private plot; the first trip creates it. A return gate takes you back.
- **Visiting Board.** Inside your plot, the board lets you visit other players' plots and set who may visit yours.
- **Walk-in village buildings (design v13).** No loading screens: walk through the door and the roof cuts away.
  - **Ironbell Smithy**: repair worn tools and buy the manuals that unlock tool tiers.
  - **The Snug Lantern** (tavern and kitchen): chef recipes, a dice table and the Lantern Pairs card game.
  - **Pennywhistle Provisions**: the general store.
  - **Thimble & Thread**: the tailor (wardrobe and mirror).
  - The Boutique is a locked "opening soon" shopfront.
- **Tool wear and repair.** Hoe, watering can, rod and net wear with use; a wear bar shows on the item. Repair at the smithy.
- **No sleeping.** Beds are decoration. Lying down now locks movement, and moving gets you up beside the bed.
- **New water.** Per-pixel water with depth colour, refraction, foam and flow; the grid lines and squares are gone.
- **You cannot get stuck in water.** Falling into deep water puts you back on the nearest shore, and the Esc menu has an
  **Unstuck** button. Swimming itself is not in yet.
- **Quest next-step card.** The tracker now always says what to do next; three places where the main quest stalled are fixed.
  Chapter 1 now goes: Home Gate, place 4 soil plots, talk to Maple, plant 4 carrots.
- **Floating text is gone.** Stations use icon signs, and the prompt shows only when you are near.
- **Gathering shows a small health bar** on the tree or rock you are hitting.
- Also fixed: the X button on panels, the creator preview holding still, floating lights, villagers standing inside each
  other, walking through the Hearthlight Ledger, event paths leading into water, a bigger plaza with a central fountain,
  and several causes of the black lines around the sun and valley.

## Controls
| Key | Action |
|---|---|
| W A S D | Move |
| Shift | Sprint |
| Space | Jump |
| E or left click | Interact / use the held tool |
| 1 to 9 | Pick a hotbar slot |
| Tab | Bag |
| K | Skills |
| B | Build on your plot |
| J | Quest journal |
| N | Collection journal |
| F | Fishing journal |
| Q | Change bait (rod held) |
| Enter | Chat |
| G | Wave |
| X | Sit |
| P | Photo mode |
| Right mouse | Orbit camera |
| Esc | Menu (Resume, Unstuck, Settings, Controls, Invite friends, Save and quit) |

Build mode: left click places, R turns 90 degrees, mouse wheel fine-turns, Z switches grid / free placement, X or right
mouse picks a piece up, Esc or B leaves.

## What to try (about 30 minutes)
1. Create a character on each body and check the face is where it should be.
2. Follow the next-step card: Hearth shrine, Orrin, then the Home Gate.
3. On your plot: place soil, till, plant, water. Crops move one step every 5 real minutes while watered, so the first
   harvest is about 10 minutes after watering. There is no way to skip time.
4. Go back through the return gate and walk into the smithy, tavern, store and tailor.
5. Use a tool until the wear bar drops, then repair it at the smithy.
6. Jump into the lake: you should be put back on shore. Try Unstuck from the Esc menu anywhere.
7. Chop a tree and mine a rock: watch the health bar.
8. Fish, catch bugs, craft, cook, sell, give a villager a gift.
9. Save and quit to menu, reload, and check the plot, bag and quests are intact.

## Co-op
- **Host**: main menu > your character > **Host co-op**. The screen shows your address and **port 24680**. Allow the game
  through Windows Firewall when asked.
- **Join**: main menu > your character > **Join a friend** > type the host's address > Join.
- Over the internet the host must forward **UDP port 24680** on their router. There is no Steam invite yet.
- Each player has their own home plot. Visit a friend's through the Visiting Board; the owner's rule decides who gets in.
- Use different character names in one session.

## Not in this build (do not judge these yet)
- **The new face** (smoother, cuter, Disney-style) and the new eye, brow and makeup kit: built, switched off here.
- **Clothing fixes**: the warped waist on the Sturdy dress, hair clipping through hats, bald patches.
- **Movement feel**: the smoother, grounded Palia / Dreamlight-style movement and the lower, closer camera.
- **Gathering and fishing feel**: new chop and fall reactions, and holding the fish up to the camera instead of a pop-up.
  Only the health bar is in.
- **Swimming.**
- **The scale, terrain and grass pass**: building scale, lush grass and village density are still in progress; what you see
  is a halfway state.

## Known gaps
- This Windows build was exported on Linux and has not been launched on a Windows PC by us. If it does not start, send the
  text of any error box.
- Co-op with 3 or more players is only partly tested. Host plus one friend passes the automated tests.
- The host does not double-check every client inventory claim. Fine between friends; not cheat-proof.
- A client whose game crashes keeps progress only up to the last autosave (every 5 minutes) or a clean leave.
- Plots and storage are tied to the character name.
- Some props are still old placeholder models (kitchen stove and table among them).
- The bundle badge and the "sell anyway?" confirm are not in every list.
- No key rebinding, no controller support, Windows only, not signed. Performance is not tuned.

## What we would like to hear
- Is the face present and correct on all four bodies?
- Does the Home Gate and Visiting Board flow make sense without being told?
- Do the buildings feel like places you walk into?
- Anywhere you got stuck, in the world or in the quest line.
