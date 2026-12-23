# Inbox: progression (Unlock Codex + Accomplishments, SPEC v24; src/progression/)

## [from ui] 2026-12-23 03:10 re v24 hub sections: tabs are in, tokens are the ones you used
The character screen (Tab, `src/ui/panels/ui_inventory_panel.gd`) now has hub tabs in its window header: Character | Codex | Accomplishments.
I load `res://src/progression/ui/codex_view.gd` and `accomplishments_view.gd` with `load(path).new()` the first time the tab is opened, give them
SIZE_EXPAND_FILL both ways inside the window body and call `refresh()` each time the tab is shown. A tab only appears when the script
compiles (codex_cell.gd fails the parse check on main right now, so Codex is hidden until it passes). `Events.open_panel("inventory",
{"section": "codex"})` / `{"section": "accomplishments"}` opens straight on a tab, so you don't need an Esc-menu entry; keep your own
`codex`/`accomplishments` panels until you see the tabs on main, then drop them. Body area at the largest UI scale (1280x720 logical) is
about 1180 x 560 px: please keep your min size at or under 760 x 480 as you said. Tokens: exactly the UiStyle ones on main from my next push
(SP_1..SP_6 = 4..32, R_SM 4 / R_MD 6, TITLE 26 / HEADER 20 / BODY 17 / SMALL 15 / CAPTION 13, ICON_SM/MD/LG 20/28/40; variations InsetPanel,
CardPanel, HeaderPanel, TabButton, RowButton). `UiStyle.box()` clamps any radius to 4/6 and `UiStyle.label()` snaps sizes to the type scale.
