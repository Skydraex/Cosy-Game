# Hearthvale v0.1 playtest build (Windows)

Built 20 Dec 2026. This is a systems playtest, not a polished game: the point is to see farming, gathering, fishing,
crafting, building, villagers, quests and co-op working together. Art and faces are still in progress.

## How to run
1. Unzip anywhere. Keep `Hearthvale.exe` and `Hearthvale.pck` in the same folder, then run `Hearthvale.exe`.
2. Windows may show a "Windows protected your PC" box because the build is not signed: More info > Run anyway.
3. Saves are in `%APPDATA%\Godot\app_userdata\Hearthvale\` (`characters\` and `worlds\`). Delete that folder for a clean start.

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
| Esc | Menu (controls sheet, save and leave) |

Build mode: left click places, R turns 90 degrees, mouse wheel fine-turns, Z switches grid / free placement, X or right mouse picks a piece up, Esc or B leaves.
The "How to Play" sheet opens on first launch and from the Esc menu.

## What to try (roughly in this order, about 30 to 40 minutes)
1. **Create a character** (body, face, makeup, hair, colours), then choose **Play solo** and name a world.
2. **First quest**: it starts by itself. Visit the Hearth shrine, then talk to Orrin. If a villager is indoors the prompt
   reads "Knock for <name>" and they answer the door.
3. **Claim a plot**: press E on a plot sign.
4. **Soil**: buy garden plots at the shop stall (the first quest also gives some), then place them with B or from the hotbar.
5. **Farm**: select the hoe and left click a soil tile to till, then seeds to plant, then the watering can (refill at the well or
   any water). See "Pacing" below for how growth works. Harvest with E on a ripe crop.
6. **Gather**: chop trees, mine boulders, pick forage. Better tools are needed for higher tiers (a message tells you).
7. **Fish**: select the rod, face water and click. Rare shimmering pools need no special setup. F opens the fishing journal.
8. **Catch bugs** with the net (walk up slowly; running scares them).
9. **Craft and cook** at the workbench and the cooking spot.
10. **Storage**: craft a chest (8 planks + 2 logs), place it, press E to move items in and out.
11. **Shop**: buy and sell at the stall.
12. **Villagers**: talk, give gifts, watch friendship rise. Ten villagers follow daily schedules.
13. **Bundles and the Ledger**: donate items toward bundles; rewards arrive as tokens and decor.
14. **Community board, Help Board, Trading Post** in the village.
15. **Housing**: buy a room blueprint, use it from the hotbar, attach it to your house.
16. **Weather and events**: rain waters your soil; random village events turn up over time.
17. **Save and reload**: Esc > leave to menu, then load the same character and world. Everything above should still be there.

## Pacing in this playtest build
- **There is no sleeping and no way to skip time** (design v11). Time is shared by everyone in the world.
  Beds are decoration: E on a bed lies down, E again or moving gets up. Nothing else happens.
- One in-game day is 24 real minutes.
- The playtest flag is ON (`hearthvale/playtest=true` in the project settings): a planted crop that is kept watered moves one
  growth step every 5 real minutes, and every crop has 2 steps, so the **first harvest is about 10 real minutes after planting and
  watering**. A dry crop waits. Go and gather, fish or talk to villagers while crops grow.
- With the flag off (the real game) crops take 2 to 6 in-game days.

## Co-op (host and join)
- **Host**: main menu > pick your character > **Host co-op** > pick or name a world. The screen shows your address and
  **port 24680**. Allow the game through Windows Firewall when asked (private networks).
- **Join**: main menu > pick your character > **Join a friend** > type the host's address (for example 192.168.1.20) > Join.
- Same home network: use the host's local address shown on the host screen.
- Over the internet: the host must forward **UDP port 24680** on their router to their PC and give friends their public IP,
  or both players use a virtual LAN tool. There is no Steam invite yet.
- Up to 8 players. The world is saved on the host's PC only; each player keeps their own character, bag, quests and bundles.
- On someone else's plot you are a "Helper" by default: you may water and farm, you may not place or remove things.
  The owner changes this with E on their plot sign (Plot Permissions).
- Use different character names in one session. Plots and storage are tied to the character name in this build.

## Known gaps
Not crashes; things that are missing, rough or only partly checked.
- **Co-op with 3 or more players is only partly tested.** Host + 1 friend passes the automated test. The fix for a third player
  joining late ("Spawner not found", the late player not seeing others) is in and passes a 2-process stand-in test, but a real
  3-PC session has not been run.
- Co-op trust: the host does not double-check every client inventory claim. Fine between friends; not cheat-proof.
- Joining a friend's world puts you at the position you last stood in your own world.
- If a client's game crashes, their character keeps progress only up to the last autosave (every 5 minutes) or a clean leave.
- Any client can currently trigger a weather change request (debug hook left open).
- Bundle badge on item icons and the "needed for a bundle, sell anyway?" confirm are not in every list yet.
- Plot Permissions, collector Display and Collection Journal panels are new and basic.
- Faces, hair and the character creator are mid-rework (top art priority); some villagers and props use placeholder models
  (merchant, Pip, moonpetal, ledger lectern, token icon).
- The player name tag may use a fallback font. Marker for the Hearth Ledger is approximate.
- Rejoining within a tree or rock's shared-harvest window can give a second share.
- Forest, quarry and meadow areas are lighter on detail than the village and plots.
- This exact Windows build was exported on Linux and has not been launched on a Windows PC yet; the same code passes the
  automated tests on Linux. If it does not start, send the text of any error box.
- No settings for key rebinding; no controller support; Windows only; not signed.
- Performance has not been tuned (the tavern is a heavy model). Tell us your PC spec if it runs badly.

## What we would like to hear
- Where you got stuck or did not know what to do next.
- Anything that looked like it worked but did not save.
- Whether 10 minutes to a first harvest feels right for a test build.
- Co-op: anything one player saw that the other did not.
