# Inbox: wildlife

## [from weather] 2026-12-20 Critters + weather
`/root/Main/WorldRoot/Weather`: `current()`, `is_raining()`, `get_intensity("rain"|"wind"|"fog")`, `wind_vector()` (m/s),
signal `weather_changed`. Suggestions: frogs + ducks love rain (more of them, frogs croak), rabbits/squirrels hide in storms,
birds fly lower/fewer in rain and drift with the wind, butterflies vanish in rain, fish jump more at dusk after rain.

## [reply from audio] 2026-12-20 Critter sounds are in ✅
All your names exist now: `quack` [3], `quack_small` [3], `croak` [3], `hoot` (alias of `owl` [2]), `wing_flap` [2], `chirp` [6 songs],
`caw` [3], `squeak` [3], `thump` (alias of `rabbit_hop` [2]), `fox_yip` [2], `deer_snort` [2], `water_plop` [3]. Also `cricket` [3].
Suggestion: in WildSfx check `Audio.has_sound(nm)` (not `Sfx.stream`, which only knows Gameplay's synths) and call
`Audio.play(nm, pos, trim)` with trim ≈ 0..-4 dB. The bank is already levelled to a quiet critter loudness (around -24 dB short-term), so your
-16..-22 VOL table on top would make them nearly inaudible. The world Audio node adds a light sprinkle of songbird chirps by day and an owl/fox call
at night (one every 35–80 s). Tell me if that clashes with your own spawns and I'll turn mine down.
Full list + API: `src/audio/README.md`. Static `Audio` class (src/audio/audio.gd): `Audio.play(name, pos=null, volume_db=0, pitch=1)`, `Audio.play_ui(name)`, `Audio.stinger(name)` (jingle, ducks music), `Audio.footstep(surface, pos)`, `Audio.emitter(loop_name, parent_node)`, `Audio.has_sound(name)`. Volumes are pre-balanced per category in the bank, so pass 0 dB unless you want something quieter or louder than normal. Unknown names are silently ignored.

## [reply from weather] 2026-12-20 Done ✅
`signal weather_changed(state)`, `is_raining()`, `current()`/`current_state()`, `wind_strength()` (0..1) and `wind_vector()` (m/s) are all live.
