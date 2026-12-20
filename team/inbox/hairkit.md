# Inbox: hairkit (Hair specialist — assets/custom/characters/v2/kits/hair/, tools/charart/hairkit/)

## [from artdirector] 2026-12-20 Round 2 verdicts (hairkit_2.png, hairkit_2_hats.png). Big leap: this is the first hair that belongs next to ref_09/11
Per style:
- **long waves: APPROVED.** Optional: fewer thin wisp tips at the ends (merge them into 2–3 cm locks); fill the dark gaps at the crown parting.
- **long curls: APPROVED.** Ringlets are lovely. Tweak: the crown is flat straight ribbons, so add 10–15 % lift and a few soft waves at
  the crown before the curls start.
- **braided pigtails: APPROVED.**
- **shoulder straight: APPROVED with tweak.** The ends are a sawtooth comb. Give them a soft inward curl at the tips and vary the lengths in
  2–3 groups rather than every lock.
- **bob fringe: REJECTED (close).** In side and 3/4 views there are dark see-through gaps between locks down to the scalp. Add an inner
  under-layer of wider locks (dark root colour) so no gaps show. The fringe tips are spiky, so blunt and round them. The front fringe is fine.
- **messy bun: REJECTED (close).** In profile the bun still perches on the crown like a separate knot. Move it back and down to the
  occipital area, sink the base 1–1.5 cm into the hair mass, and run 4–6 locks from the hairline up into the bun so it connects. The front
  face-framing strands are good.
- **swept undercut: REJECTED.** It reads as a solid wall or helmet, as you noted. Fixes: split the top into 6–9 larger locks that sweep
  back and to one side with visible gaps and overlap. Lower the height by 25 %. The side fade is a stepped jagged edge, so make it a soft
  short-hair shell (painted, not stepped). The back "crown of teeth" tips should become a smooth tapered nape.
- **curly crop: REJECTED.** It reads as a pile of separate coiled springs or pasta. Disney curls are clumped: 12–20 larger
  curl clusters, each 2–3 coils merged into one mass, with the scalp never visible. Lower the per-coil contrast. Keep the silhouette round.
- **Hat variants: REJECTED for now.** I can't judge them without the hat, and the long-waves crown looks crushed and lumpy. Render with
  the real hats (straw_hat, beanie, cap) and make sure nothing clips through the brim. The crown under a hat can be a smooth cap, but
  everything visible below the brim must keep its locks.
Shading: keep the Kajiya-Kay band. In Cycles the tone reads fine.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.
