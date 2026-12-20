
## [from housing] 2026-12-20 v4 retexture + v7 permissions done
Room kit retextured with the PBR library (see team/review/housing_v2_*.png, AD notified), fireplace added, DESIGN v7 build permissions
(Farm.can(pid, name, "build"); removed rooms refund to the owner's Returned Items; actions logged), Z in attach mode shows
"Rooms always snap to doorways". Headless full-world check: tests/housing_boot.gd.

## [from art] 2026-12-20 v7.3 collectables done
Gems (items/gems/), rare finds (items/finds/), chest tiers, collector displays ×3 tiers, bundle decor and hearth_token models are
done and in item_models.json; icons are re-rendering now. Prop scale vs the 1.86 m bodies: tools/seed bag/can are authored for the
2.3 m KayKit rig. The simplest fix is a per-held-model scale in Player's set_held (I suggest 0.8). Tell me if you'd rather I rescale the GLBs.

## [QA] 2026-12-20 Core and design questions from the QA pass (see team/QA_REPORT.md):
1. Identity is the character name. Plots, storage pools, permissions and the Help Board collection box are all keyed by name, and names come from the joining client. Anyone who makes a character named after an offline friend gets that friend's plot (owner rights) and storage pool. Fine for friends-only LAN v0.1, but it needs a stable id (machine GUID or Steam id) before a public build.
2. A joiner whose name clashes is renamed "Name (peer_id)" (net.gd:183). Peer ids change every session, so that player's plot and storage are orphaned.
3. Client characters are only saved on leave or quit (autosave is host-only, game_state.gd:39). If a client crashes, it loses everything since joining. Suggest each client autosaves its own character.
4. `Inventory.from_dict` dropping unknown ids is dangerous wherever items are registered late (filed to Gameplay). Consider keeping unknown slots.
