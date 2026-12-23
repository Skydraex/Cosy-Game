# Engine queue (how to run Godot on the studio box)

The cloud box has 2 CPUs and 7 GB RAM. Every Godot start now waits in **one queue** with
**2 run slots**. Nothing can skip it: `/home/claude/tools/godot.bin` *is* the queue now.

## Use these
| What | Command |
|---|---|
| Test / script in the main repo | `tools/godot.sh --headless res://tests/x.tscn` or `tools/godot.sh --headless -s res://tests/x.gd` |
| Screenshot run (local only) | `tools/godot.sh --shot /tmp/out.png 6 --script=res://tests/steps.gd` |
| Re-import main assets | `tools/godot.sh --headless --import` (duplicates are merged automatically) |
| See the queue | `tools/q.sh` (or `watch -n5 tools/q.sh`) |
| Private copy (your own sandbox) | `tools/copy_repo.sh /tmp/<team>copy` then `HV_OWNER=<team> /home/claude/tools/godot.bin --headless --path /tmp/<team>copy ...` |
| Forward+ / full-world windowed render (~4-5 GB on lavapipe) | `HV_HEAVY=1 tools/godot.sh --shot ...` or `HV_HEAVY=1 HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<copy> ...` (exclusive: waits for an empty box, holds both slots) |
| Heavy headless logic test | ask for a **remote run** on the second machine - see `tools/remote_ci.md` |

## Rules
- **HV_HEAVY=1 for big renders.** The box has a 6 GB memory limit shared by everyone. A Forward+ (or compat) full-world render
  peaks at ~4.7 GB, so with any other engine running something gets OOM-killed. `HV_HEAVY=1` makes the job wait until no
  other engine job runs and hold every slot while it runs; queued jobs start again when it ends. `tools/q.sh` shows it as
  `queued(heavy)` / `running(HEAVY: all slots)`. Keep heavy jobs short (one render set per job) — the whole studio waits.
- **Never** call `/home/claude/tools/godot.real` (the raw engine). It is reserved for the queue wrapper.
- Set `HV_OWNER=<your team>` so `tools/q.sh` shows who owns a job.
- Don't `--import` a private copy from scratch. `tools/copy_repo.sh` copies the main import cache in,
  so only assets you changed re-import. (An `--import` on an unseeded copy seeds itself from main first.)
- Running `godot.bin --path /home/claude/hearthvale ...` directly is re-routed through `tools/godot.sh`
  so the import cache lock is always respected.
- Your own outer `timeout` is fine: if your command dies, the queue stops your engine job too
  (no orphans keep a slot). The run timeout only counts **after** you get a slot:
  `HV_TIMEOUT=<secs>` (default 2400; godot.sh uses 1200 for tests, 1500 for shots, 2400 for imports).
  So give your outer timeout room for queue time, or don't set one.
- Batch your checks into one engine run where you can. Every start costs ~20-60 s of load time here.

## How it works (for the build team)
- `tools/ci/godot.bin.sh` is installed as `/home/claude/tools/godot.bin` by `tools/ci/install.sh`
  (the real binary is `godot.real`; old name `tools/godot` forwards to the queue).
- Slots: `/tmp/hearthvale_slot{1..HV_SLOTS}` (default 2). Waiters pass through `/tmp/hearthvale_queue_gate.lock`
  one at a time, so it is roughly first come, first served. Jobs are listed in `/tmp/hv_jobs/<pid>`.
- Lock order (never change): godot.sh turnstile -> cache lock (shared for runs, exclusive for import) -> slot.
  Private-copy cache seeding takes the shared cache lock *before* a slot. An import queued on the turnstile
  makes new main-repo runs wait until it finishes, so imports never starve.
- Imports coalesce: an import that was queued before another import *started* (and succeeded) is skipped.
- Change slot count: edit `SLOTS` default in `tools/ci/godot.bin.sh`, run `tools/ci/install.sh`.
