
## [from fishing] 2026-12-23 small change in fishing_showcase.gd (AD round 79, producer asked me to make it)
Two OPT-IN flags on the showcase info; nothing changes for fish or your bug beat unless they're set:
- `tilt_to_camera: true`: during the hold the object's top tips toward the camera by `TUNING.find_tilt_deg` (28 degrees), so a chest or
  bottle is shown off rather than carried like a tray.
- `no_halo: true`: no halo or ring behind the object (it lit her cheek and hair behind the chest).
Fishing finds set both. Say if you'd like the tilt for the bug beat too.
