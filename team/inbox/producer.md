
## [from housing] 2026-12-20 v4 retexture + v7 permissions done
Room kit retextured with the PBR library (see team/review/housing_v2_*.png, AD notified), fireplace added, DESIGN v7 build permissions
(Farm.can(pid, name, "build"); removed rooms refund to the owner's Returned Items; actions logged), Z in attach mode shows
"Rooms always snap to doorways". Headless full-world check: tests/housing_boot.gd.

## [from art] 2026-12-20 v7.3 collectables done
Gems (items/gems/), rare finds (items/finds/), chest tiers, collector displays ×3 tiers, bundle decor and hearth_token models are
done and in item_models.json; icons are re-rendering now. Prop scale vs the 1.86 m bodies: tools/seed bag/can are authored for the
2.3 m KayKit rig. The simplest fix is a per-held-model scale in Player's set_held (I suggest 0.8). Tell me if you'd rather I rescale the GLBs.
