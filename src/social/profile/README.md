# Profiles (`src/social/profile/`) + moderation (`src/social/text_filter.gd`) — SPEC v22

Node **`Profiles`** (group `profiles`) at `/root/Main/WorldRoot/Social/Profiles`, added by `social_manager.gd`.

## Files
| file | what |
|---|---|
| `../text_filter.gd` (`TextFilter`) | moderation for bios, character names, outfit names, captions. `check(text, ctx, {own_name}) -> {ok, reason, message, text}` |
| `../data/text_filter.json` | blocked terms (ROT13), phrases, allowed look-alike words, first names, harmless place words |
| `profile_store.gd` | data model over `GameState.profile.social_profile` + photo files; public card; `sanitize_card` (host/server side) |
| `profile_photos.gd` | WebP encode (full ≤1600 px wide q0.8, ≤450 KB; thumb 320 px q0.7), decode |
| `profile_unlocks.gd` + `data/profile_unlocks.json` | titles/flairs: registered into the v24 Codex (`src/progression/codex.gd`) when present, own fallback otherwise; unlock rules |
| `profile_directory.gd` | host registry of public cards (the part a dedicated server replaces) |
| `profile_manager.gd` | sync (cards, tags), on-demand photo streaming, unlock hooks, reports, nameplates, inspect input |
| `profile_nameplate.gd`, `flair_art.gd` | title line + flair icon/plate on other players' `NameTag`; procedural icons |
| `inspect_spot.gd` | interactable on other players: interact key -> player menu (left click stays a tool swing) |
| `ui/` | `ui_profile_view.gd` (embeddable), panels `profile`, `inspect` {name}, `gallery` {owner}, `player_menu` {name} |

## Rules
- Bio ≤300 chars / 6 lines, caption ≤80, name ≤20, outfit ≤24. Reason codes: `slur, personal_phone|email|link|handle|address|postcode|name|location|age, spam_repeat|spam_caps, too_long, too_many_lines, empty`.
- Gallery: every Photo Mode capture -> private gallery (cap `hearthvale/gallery_private_cap`, default 300). Public cap 100. Delete removes files.
- Co-op: client owns its profile; pushes a public card (name, title, flair, bio, skill levels, published photo list) to the host, which
  re-moderates it and broadcasts only `{title, flair}` tags. Inspect fetches the full card. Photos are streamed only when a viewer asks
  (thumbs one page at a time, full on click), only if published, 16 KB chunks at ≤192 KB/s per sender on RPC channel 2, viewer ->
  host -> owner. Nothing is ever uploaded anywhere outside the session.
- Reports: `Profiles.report(name, reason, note)` -> `user://social/reports.json` (status `queued` for a future backend).

## API
`Profiles.my_card(), card_of(name), request_card(name), tag_of(name), set_bio(text), set_title(id), set_flair(id), equipped(kind),
is_unlocked(kind, id), grant(kind, id), add_photo(img), publish(id, on), delete_photo(id), set_caption(id, text),
get_photo(owner, id, "thumb"|"full"), report(name, reason, note)`. Signals: `profile_changed, tags_changed, card_received(name),
photo_received(owner, id, kind), photo_failed(...), unlocked(kind, id)`.

## Tests
- `tools/godot.sh --headless res://tests/social_text_filter_test.tscn` (920 checks; blocked samples are generated from the data file)
- `tools/godot.sh --headless res://tests/social_profile_test.tscn` (77 checks: round trip, caps, sanitising, unlocks, Codex bridge, nameplate)
- `tests/social_profile_coop.sh` two ENet processes (host + client): cards, tags, inspect, re-moderation, photo streaming. Needs both engine slots.

## Known gaps
- Own profile is a separate panel (`profile`) until the UI Lead's character screen has a Profile section; inspect uses my panel
  until the character screen has a read-only mode. No key bound to `profile` yet.
- Gallery folders are per character name; deleting a character leaves its folder.
- Reports stay local (no backend yet). Host trusts the owner for what a photo contains (no image moderation).
