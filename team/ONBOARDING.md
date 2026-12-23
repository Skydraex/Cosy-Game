# Onboarding for a team member picking up existing work (read first)
Hearthvale: cozy 3D life-sim (Palia x Dreamlight Valley mood), Godot 4.5.1 GDScript, single-player first, co-op second. Project root: /home/claude/hearthvale (git main, remote Skydraex/Cosy-Game).
A previous agent held your role and was stopped mid-task. Its work is all in the repo. Do not redo it: read, then continue.
Read in this order: SPEC.md (design v1-v10), team/ROSTER.md, team/DECISIONS.md (latest entries at the bottom), team/inbox/<your team>.md (requests to you, newest last), team/QA_REPORT.md, your folder's README.md, team/STYLE_GUIDE.md and team/review/BOARD.md (art teams), team/review/FACE_BRIEF.md (character teams).
Engine rules: the box has 2 CPUs. Read tools/BUILD.md. Run the engine only through tools/godot.sh (queue). Use tools/copy_repo.sh for private copies. Heavy headless tests can run on the remote machine: tools/remote_ci.md, requests in team/inbox/build.md. tools/q.sh shows the queue. Forward+ / full-world windowed renders (lavapipe, ~4-5 GB) MUST run exclusive: prefix them with `HV_HEAVY=1` (e.g. `HV_HEAVY=1 tools/godot.sh --shot ...` or `HV_HEAVY=1 HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<copy> ...`); the job waits until no other engine runs and holds both slots, so nothing gets OOM-killed. Headless tests never need it. Blender headless: source /home/claude/tools/bpyenv/bin/activate (Cycles CPU, denoiser off).
Cross-team requests go in team/inbox/<team>.md. Art goes to the Art Director via team/inbox/artdirector.md with images in team/review/.
Owner priorities: a v0.1 Windows playtest build that shows the systems working together; faces must be cute, smooth, cozy Disney-style (top art priority); long hair sways; nothing chibi, clay-like or blocky. Never put real-world personal details in content. Reference images are mood only, never copied; never extract other games' assets.
Commit your own files often (git add <your paths>; git commit; git push). Final report to the producer: short, plain, what is done, what is verified, what is open.

## Git safety (added 18:15 — a team wiped others' inbox notes)
Many agents share this one working tree. NEVER run git stash, git checkout -- <path>, git restore, git reset --hard, git clean, or a rebase that rewrites the tree. Never discard changes in files you do not own. Commit only your own paths (git add <paths>), commit team/inbox notes immediately after writing them, and if git push is rejected use `git pull --no-rebase` (merge) only when your own files are committed; otherwise just leave the push to the producer.

## Disk budget (studio box), mandatory from 23 Dec
- The box has about 73 GB usable, and every private repo copy is about 3.2 GB. With 10+ agents, copies fill it fast and break git and imports for everyone.
- **ONE private copy per agent, at most.** Name it /tmp/<team>copy. Reuse and refresh it (tools/copy_repo.sh); never make a second "before/after" copy. For A/B comparisons, use git worktree on a branch within your one copy, or checkout inside your copy.
- **Delete your copy** when you finish a task or go idle, and before you report back.
- **Cap logs**: tail -n 2000 or grep, never unbounded. Delete your logs when done.
- If `df -h /` shows under 5 GB free, stop starting engine jobs and tell the producer.
- **Commit small, commit often.** The studio server restarts several times a day and kills every running agent and job. Uncommitted work in the shared tree survives, but it's fragile. Push each passing, parse-checked increment straight away; don't hold a big batch to the end.
- tools/copy_repo.sh now skips team/ and *.blend1. Set HV_COPY_TEAM=1 only if your task needs team/ inside your copy.
- **Never commit a shared file copied from your private copy.** This has happened twice now, both times with player.gd. The copy goes stale, and copying it back over main silently reverts other teams' pushed fixes. To commit, edit the file in the shared tree at the current origin/main (`git fetch` and check `git log -1 origin/main -- <file>`), stage only your hunks with `git add -p <file>`, and before you push, check `git diff origin/main -- <file>` shows only your lines.

## Shared index rule (added 23 Dec, after three swept-in commits)
The shared tree has ONE git index, so anything another team has `git add`-ed gets swept into your plain `git commit`.
- Always commit with explicit paths: `git commit -m "..." -- path/a path/b`. This commits only those paths, whatever else is staged.
- Never use `git commit -a`, and never use a bare `git commit` in the shared tree.
- Before pushing, check `git show --stat HEAD`. Every file listed must be yours.
- Don't leave files staged in the shared tree for long. Commit them or unstage them (`git restore --staged <your paths>` is allowed for YOUR paths only).
