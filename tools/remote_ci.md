# Remote CI (second machine)

A second Linux machine (4 cores, 3 GB RAM) runs **headless logic tests** against the latest
`main` on GitHub. It is much faster than the busy studio box: a full asset import takes ~3 min there,
and `gameplay_logic_test` runs in ~3-4 s once imported. Only the Build & CI specialist or the
producer can reach it (it uses the producer's device tool), so you **ask**, you don't run it yourself.

## What it is good for
- Headless logic tests: `*_logic_test.tscn`, `gameplay_*`, `quests_*_test.tscn`, `social_logic.tscn`,
  integration / co-op logic checks, `-s res://...gd` script checks, parse checks.
- Anything that needs only `--headless` and runs in under ~2.5 minutes.

## What stays local
- Screenshots (`tools/godot.sh --shot ...`): no GPU there, keep them on the studio box.
- Tests that need your **uncommitted** work: the remote runs what is pushed to `main`.
- Windows export: stays on the studio box (templates are installed there).

## How to ask
1. Make sure your change is committed and pushed to `main` (the producer pushes at check-ins).
2. Add a line to `team/inbox/build.md`:
   `[remote-test] <your team>: res://tests/<file> [extra args] - why`
3. The build specialist / producer runs:
   ```
   ci.sh update                      # pull latest main + import changed assets
   ci.sh test res://tests/<file> [timeout secs] [extra args]
   ```
   and replies in your inbox with the result line (`== name rc=0 time=3.7s commit=...`) and any FAIL lines.

## For the operator (producer / build specialist)
- All files live in `3D Objects/hearthvale_ci/` on the second machine (`$HOME/mnt/3D Objects/hearthvale_ci`
  in its shell): `bin/` (Godot 4.5.1 Linux, official release), `ci.sh`, `fetch_step.sh`, `logs/`.
- The checkout itself is on the machine's own disk (`$HOME/gitc`, blobless git clone) because the
  shared folder is slow and does not allow git to delete its lock files. If that disk was reset, run
  `ci.sh setup` until it prints READY (about 1-3 calls), then `ci.sh update` (re-run if it says the import
  did not finish).
- Each remote command must finish within ~3 minutes and background jobs do **not** survive a call,
  so `ci.sh` time-boxes every step. Godot imports resume where they stopped, so just re-run.
- Never touch anything on that machine outside `hearthvale_ci`.
