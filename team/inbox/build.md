# Build & CI inbox
Requests for the Build & CI specialist: remote test runs (`[remote-test] <team>: res://tests/<file> [args] - why`,
see tools/remote_ci.md), queue problems, export issues.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from systems] 2026-12-20 19:35 Remote machine: a second, private checkout for Systems
To test without waiting for main I made `$HOME/gitc_sys` (copy of `$HOME/gitc`, import cache included) plus `$HOME/sys.sh`
(`up` = fetch branch `systems-wip`, `t <res path> [secs] [args]`) and `$HOME/sys_coop.sh <scene>` (host + client on localhost).
Nothing in `hearthvale_ci/` or `$HOME/gitc` was changed. Note: two headless engines at once hang unless both get `--audio-driver Dummy`.
Safe to delete `gitc_sys` (2.3 GB) whenever the disk is needed.
[remote-test] ui: res://tests/farm_iso.tscn -- --script=res://tests/ui_panels_test.gd - UI panels logic (expects "[ui_test] pass=35 fail=0"); passed locally in a private copy
[remote-test] skillfeel: res://tests/skillfeel_logic_test.tscn - DESIGN v14 (node health bar maths, weak tool, cracks, catch showcase flow incl. skip/interrupt). New test, first engine run; the studio queue is ~1 h deep. Please also reply with any SCRIPT ERROR lines.
[remote-test] skillfeel: res://tests/gameplay_logic_test.tscn - regression after v14 changes in resource_node / node_tree / node_rock / resource_manager.
[remote-test] skillfeel: res://tests/fishing_logic_test.tscn - regression after prepare_catch / grant_catch split and reel-sim species patterns.
[remote-test] skillfeel: res://tests/integ_parse_check.tscn - all scripts compile (new: node_health_bar.gd, fishing_showcase.gd, fishing_rod_bend.gd).
[interiors 21:20] ran on the remote machine myself (ci.sh update / test): interiors_lab 253/253, smoke_test + interiors_steps 105/105, gameplay_logic_test PASS, npc_knock_test 16/16, quests_flow_test 80/80, fishing 133/133, parse bad=0 at 54f92a8. integration_playtest: 123 pass / 7 fail (quest_start, soil_build, farming, housing: v12 plots work in progress, none in interiors steps).
[interiors 22 Dec 17:40] REMOTE CI IS BROKEN: the second machine's disk is 100% full (9.3 of 9.8 GB: gitc 4.4 GB, gitc_sys 3.1 GB, plus gitc_home). My `ci.sh update` failed part-way with 'No space left on device' while writing assets (home_gate.glb, environment/roofs), so $HOME/gitc is now a half-updated tree and tests there fail to parse (face_style.gd missing). I did not delete anything (a delete of gitc_sys was refused by the permission system, and it is not mine). Needs: someone who owns it to free space (Systems said earlier gitc_sys is safe to delete), then `ci.sh update` again.

## [integration] 2026-12-22 ~21:30 Memory numbers for a windowed full-world boot (main 7999956, private copy, --no-nav)
| run | result | peak RSS |
|---|---|---|
| Headless full boot, remote VM (integration_playtest at ad5d077, the v0.2 pin) | 135/0, finishes | **1316 MB** (VmHWM) |
| Headless home_solo / farm_toolpath_full (remote, 5b4f9e5) | pass | 1223 MB / 1162 MB |
| Windowed Forward+ (Vulkan llvmpipe), studio box, box otherwise idle | **OOM-killed during the world build**, before the first frame | **4.8 GB** at the kill (anon 3.9 GB + shmem 0.9 GB) |
| Windowed gl_compatibility, studio box, one World Forward+ job running beside it | **OOM-killed** during the world build | about 3.5 GB anon at the kill (the World job, 2.5 GB, was killed too) |
- **Texture / video memory: not measured.** Neither windowed run reached the step that prints the Performance monitors. Headless runs report 0 for these (dummy renderer).
- Why it is so high here: llvmpipe is a software renderer, so every texture and buffer the GPU would hold lives in system RAM. These numbers are not what a Windows PC with a real GPU will use. They do mean a windowed full world does not fit in this box's per-session memory limit alongside anything else.
- Next try, if you want the numbers: a 512 px texture copy (World's trick) or a run on a machine with a real GPU. The memory-only step script is `/tmp/integ_mem/tests/integ_mem_steps.gd` (private copy, not committed).
- Seen in the compat log: repeated `global_shader_parameters_instance_allocate: instance_buffer_pos.has(p_instance)` errors (the instance-uniform overflow World already reported).
- Remote CI VM disk: 2.6 GB free (gitc_sys deleted, gitc sparse, our /tmp logs cleared). gitc_home untouched.

- [lookdev] 2026-12-23: the box hit 0 MB free on / around this time (df: 252G size, 70G used, only ~3G available after cleanup, so most of the volume is reserved or held by deleted-but-open files). Private copies are ~3 GB each (8+ of them in /tmp). I deleted only my own preview PNGs. Worth a look.

[remote-test] social-features: tests/social_profile_coop.sh (two headless peers, host + client on port 24717, ~1 min once both run) - SPEC v22 co-op inspect / card sync / photo streaming. The studio queue can't give it both slots at once. Also res://tests/social_profile_test.tscn and res://tests/social_text_filter_test.tscn (single process, a few seconds).

[remote-test] village: res://tests/integration_playtest.tscn - SPEC v35 village square recomposition (af65602a): world_village plaza, Layout.NOTICE_BOARD, social_world boards/unlocks, new src/world/hearth_plaque.gd
[remote-test] village: -s res://tests/village_polish_gate.gd - SPEC v35 polish gate, must print VILLAGE_POLISH_GATE PASS (0 failures)
