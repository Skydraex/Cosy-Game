class_name UiStyle
extends RefCounted
## Shared palette, StyleBox factories and small widget helpers for every Hearthvale screen.
## The global Theme (theme/hearthvale_theme.tres) is generated from these values by
## theme/theme_builder.gd — keep them in one place so the whole UI stays cohesive.
##
## v0.2.2 professional pass (owner P41, SPEC v18): warm and cozy, but crisp and grown-up.
##   corners  R_SM 4 px (slots, chips, inputs) / R_MD 6 px (buttons, cards, windows); nothing pill-shaped.
##            box() clamps any radius a caller passes onto this scale, so every team's UI follows it.
##   borders  1 px hairlines (LINE) on cards and insets, 2 px frames on windows and selection.
##   spacing  4 / 8 px grid: SP_1..SP_6 = 4, 8, 12, 16, 24, 32.
##   type     Bitter (serif) for titles and headers, Source Sans 3 for body and captions.
##            TITLE 26, HEADER 20, BODY 17, SMALL 15, CAPTION 13 (label() snaps any size onto this scale).
##   shadows  restrained: windows 10 px at 20 % alpha, HUD widgets 3 px.
##   icons    ICON_SM 20, ICON_MD 28, ICON_LG 40; item slots SLOT 64 (HUD) / SLOT_PANEL 60.

# ------------------------------------------------------------------ palette
const CREAM := Color("fbf4e6")
const CREAM_2 := Color("f3e7d0")       # inset / slot background
const CREAM_3 := Color("e2cfae")       # borders on cream
const PARCHMENT := Color("f8eedb")
const WOOD := Color("8f6440")
const WOOD_DARK := Color("5e3f27")
const WOOD_LIGHT := Color("b98a5c")
const INK := Color("3f2d21")           # main text
const INK_SOFT := Color("74604f")      # secondary text
const LEAF := Color("5f9a42")
const LEAF_DARK := Color("467a2f")
const LEAF_LIGHT := Color("8dbd6c")
const GOLD := Color("e2a93b")
const GOLD_DARK := Color("a8771c")
const SKY := Color("5f9fc8")
const SKY_DARK := Color("3a7aa6")
const BERRY := Color("c9604b")
const BERRY_DARK := Color("9c4433")
const PLUM := Color("8a6bb8")
const LINE := Color("dcc7a3")          # 1 px hairline on cream
const LINE_SOFT := Color("e9dcc3")
const HEADER_BG := Color("f1e4c9")     # window header strip
const SHADOW := Color(0.20, 0.12, 0.05, 0.20)
const DIM := Color(0.12, 0.08, 0.05, 0.50)

# spacing grid (4 / 8)
const SP_1 := 4
const SP_2 := 8
const SP_3 := 12
const SP_4 := 16
const SP_5 := 24
const SP_6 := 32
# corner radii
const R_SM := 4
const R_MD := 6
# type scale
const TITLE := 26
const HEADER := 20
const BODY := 17
const SMALL := 15
const CAPTION := 13
# icon sizes
const ICON_SM := 20
const ICON_MD := 28
const ICON_LG := 40
const SLOT := 64
const SLOT_PANEL := 60

const FONT_SERIF := "res://src/ui/fonts/bitter-variable.ttf"          # SIL OFL 1.1 (OFL-Bitter.txt)
const FONT_SANS := "res://src/ui/fonts/source-sans-3-variable.ttf"    # SIL OFL 1.1 (OFL-SourceSans3.txt)
# legacy files (kept for any code that loads them by path)
const FONT_HEAD := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
const FONT_HEAD_EXT := "res://src/ui/fonts/fredoka-latin-ext-600-normal.woff2"
const FONT_BOLD := "res://src/ui/fonts/fredoka-latin-700-normal.woff2"
const FONT_BOLD_EXT := "res://src/ui/fonts/fredoka-latin-ext-700-normal.woff2"
const FONT_BODY := "res://src/ui/fonts/fredoka-latin-500-normal.woff2"
const FONT_BODY_EXT := "res://src/ui/fonts/fredoka-latin-ext-500-normal.woff2"
const FONT_TEXT := "res://src/ui/fonts/nunito-latin-700-normal.woff2"
const FONT_TEXT_EXT := "res://src/ui/fonts/nunito-latin-ext-700-normal.woff2"
## kind -> [file, weight]
const FONT_KINDS := {
	"head": [FONT_SERIF, 640], "title": [FONT_SERIF, 700],
	"bold": [FONT_SANS, 700], "body": [FONT_SANS, 600], "text": [FONT_SANS, 500],
}

const SKILL_COLORS := {
	"woodcutting": Color("b9804a"), "mining": Color("8d97a8"), "foraging": Color("8cc063"),
	"fishing": Color("5ea8d6"), "bug_catching": Color("e0a43c"), "farming": Color("6fae46"),
	"building": Color("c27a4e"), "cooking": Color("e0775e"),
}
const SKILL_ICON_ITEMS := {
	"woodcutting": "axe", "mining": "pickaxe", "foraging": "wild_berries", "fishing": "fishing_rod",
	"bug_catching": "bug_net", "farming": "hoe", "building": "hammer", "cooking": "veggie_stew",
}
const CATEGORY_COLORS := {
	"tool": Color("8d97a8"), "seed": Color("a5c262"), "crop": Color("ef9a4a"), "resource": Color("b08458"),
	"ore": Color("9b8f87"), "fish": Color("5ea8d6"), "bug": Color("e0a43c"), "forage": Color("8cc063"),
	"food": Color("e0775e"), "furniture": Color("c4925f"), "building": Color("b9804a"), "decor": Color("c58fd0"),
	"soil": Color("9c7350"), "blueprint": Color("5f8fc4"), "bait": Color("c9a24d"), "quest": Color("e0b14a"),
	"gem": Color("9a7fd6"), "curio": Color("d6a06a"),
}
const CATEGORY_NAMES := {
	"tool": "Tools", "seed": "Seeds", "crop": "Crops", "resource": "Materials", "ore": "Ores",
	"fish": "Fish", "bug": "Bugs", "forage": "Forage", "food": "Food", "furniture": "Furniture",
	"building": "Buildings", "decor": "Decor", "soil": "Soil", "blueprint": "Blueprints", "bait": "Bait",
	"housing": "Housing", "gem": "Gems", "curio": "Curios",
}

static var _font_cache := {}

# ------------------------------------------------------------------ fonts
static func font(kind: String = "body") -> Font:
	if _font_cache.has(kind): return _font_cache[kind]
	var spec: Array = FONT_KINDS.get(kind, FONT_KINDS["body"])
	var fv := FontVariation.new()
	var path: String = spec[0]
	var base: Font = null
	if ResourceLoader.exists(path):
		base = load(path)
	if base == null:
		# fonts not imported yet (fresh checkout before --import): fall back to the old bundled files
		var old: String = {"head": FONT_HEAD, "title": FONT_HEAD, "bold": FONT_BOLD, "body": FONT_BODY}.get(kind, FONT_TEXT)
		if ResourceLoader.exists(old): base = load(old)
	if base:
		fv.base_font = base
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): int(spec[1])}
	_font_cache[kind] = fv
	return fv

## Snaps any font size onto the type scale (callers across teams pass many sizes).
static func type_size(s: int) -> int:
	if s >= 40: return s            # display sizes (title logo, big numbers) stay as asked
	if s >= 34: return 32
	if s >= 25: return TITLE
	if s >= 20: return HEADER
	if s >= 17: return BODY
	if s >= 15: return SMALL
	return maxi(12, CAPTION if s >= 13 else s)

## Snaps a corner radius onto the restrained scale (4 / 6 px). 0-3 stay as given.
static func corner(r: int) -> int:
	if r <= 3: return r
	if r <= 9: return R_SM
	return R_MD

# ------------------------------------------------------------------ styleboxes
static func box(bg: Color, radius: int = R_MD, border: Color = Color.TRANSPARENT, border_w: int = 0,
		shadow: int = 0, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(corner(radius))
	s.corner_detail = 5
	s.anti_aliasing = true
	s.anti_aliasing_size = 0.6
	if border_w > 0:
		s.border_color = border
		s.set_border_width_all(mini(border_w, 2))
	if shadow > 0:
		var sh := mini(shadow, 6)
		s.shadow_color = SHADOW
		s.shadow_size = sh
		s.shadow_offset = Vector2(0, ceili(sh * 0.5))
	s.set_content_margin_all(_grid(pad))
	return s

## Rounds a padding onto the 4 px grid.
static func _grid(v: float) -> int:
	return int(roundf(v / 4.0) * 4.0) if v >= 3.0 else int(v)

## Button face: flat fill, 1 px border in the darker tone and a 2 px base line (a crisp hint of depth, no chunky lip).
static func lip_box(face: Color, lip: Color, radius: int = R_MD, lip_h: int = 2, pad_h: int = 16, pad_v: int = 8) -> StyleBoxFlat:
	var s := box(face, radius)
	s.border_color = lip
	s.set_border_width_all(1)
	s.border_width_bottom = clampi(lip_h, 1, 2)
	s.content_margin_left = _grid(mini(pad_h, 20))
	s.content_margin_right = _grid(mini(pad_h, 20))
	s.content_margin_top = _grid(mini(pad_v, 10))
	s.content_margin_bottom = _grid(mini(pad_v, 10))
	return s

## Window card: cream, 2 px warm-wood frame, small radius, one restrained shadow.
static func window_box() -> StyleBoxFlat:
	var s := box(CREAM, R_MD, WOOD_LIGHT, 2, 0, SP_5)
	s.border_color = Color("a77d54")
	s.shadow_color = Color(0.12, 0.07, 0.03, 0.22)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_top = SP_4
	return s

## HUD widget background (AD r76): cream, 1 px warm-brown border and a deeper soft shadow, so cards hold up over
## bright grass and sky. HUD cards only; panels inside windows keep the lighter LINE hairline.
const HUD_BORDER := Color("b9824a")   # AD r76: warm brown at 60 %
static func hud_box(alpha: float = 0.93, radius: int = R_MD) -> StyleBoxFlat:
	var s := box(Color(CREAM, maxf(alpha, 0.9)), radius, Color(HUD_BORDER, 0.6), 1, 0, SP_2)
	s.shadow_color = Color(0.12, 0.07, 0.03, 0.30 * alpha)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = SP_3
	s.content_margin_right = SP_3
	return s

# ------------------------------------------------------------------ widgets
static func label(text: String, size: int = 20, color: Color = INK, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", type_size(size))
	l.add_theme_color_override("font_color", color)
	return l

## Light text on the 3D world: a thin dark outline plus a soft drop shadow (no thick sticker outline).
static func outlined(l: Label, outline: Color = WOOD_DARK, w: int = 4) -> Label:
	l.add_theme_color_override("font_outline_color", Color(outline.darkened(0.25), 0.9))
	l.add_theme_constant_override("outline_size", clampi(w, 2, 4))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

static func button(text: String, variation: String = "", min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	if variation != "": b.theme_type_variation = variation
	if min_w > 0: b.custom_minimum_size.x = min_w
	b.focus_mode = Control.FOCUS_ALL
	return b

static func spacer(h: float = 8, w: float = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func expander() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func hbox(sep: int = SP_2) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", _grid(sep))
	return h

static func vbox(sep: int = SP_2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", _grid(sep))
	return v

static func panel(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	return p

static func margin(all: int) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, all)
	return m

static func key_cap(key: String, size: int = 15) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "KeyCap"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(key, mini(size, 15), INK, "bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	p.custom_minimum_size = Vector2(24, 24)
	return p

static func skill_color(skill: String) -> Color:
	return SKILL_COLORS.get(skill, LEAF)

static func category_color(cat: String) -> Color:
	return CATEGORY_COLORS.get(cat, WOOD_LIGHT)

static func format_num(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ------------------------------------------------------------------ sound + juice
static func sfx(name: String) -> void:
	# Audio team's facade first (UI bus), then the Gameplay Sfx fallback.
	var audio := "res://src/audio/audio.gd"
	if ResourceLoader.exists(audio):
		var a = load(audio)
		if a and a.has_method("play_ui"):
			a.call("play_ui", name)
			return
	var path := "res://src/gameplay/sfx.gd"
	if not ResourceLoader.exists(path): return
	var s = load(path)
	if s == null: return
	# Sfx may be a static API (preferred) or expose an instance via a singleton accessor.
	for m in s.get_script_method_list():
		if m.name == "play" and (m.flags & METHOD_FLAG_STATIC):
			s.call("play", name)
			return

## Hover/press scale tween + click sound. Safe to call more than once per button.
static func juice(b: BaseButton, scale_to: float = 1.02) -> void:
	if b.has_meta("_juiced") or b.has_meta("no_juice"): return
	b.set_meta("_juiced", true)
	b.resized.connect(_center_pivot.bind(b))
	_center_pivot(b)
	b.mouse_entered.connect(_on_hover.bind(b, scale_to, true))
	b.mouse_exited.connect(_tween_scale.bind(b, 1.0, 0.2))
	b.focus_entered.connect(_on_hover.bind(b, scale_to, false))
	b.focus_exited.connect(_tween_scale.bind(b, 1.0, 0.2))
	b.button_down.connect(_tween_scale.bind(b, 0.95, 0.08))
	b.button_up.connect(_on_up.bind(b, scale_to))
	b.pressed.connect(sfx.bind("ui_click"))

static func _center_pivot(b: Control) -> void:
	b.pivot_offset = b.size * 0.5

static func _on_hover(b: BaseButton, s: float, sound: bool) -> void:
	if b.disabled: return
	_tween_scale(b, s, 0.18)
	if sound: sfx("ui_hover")

static func _on_up(b: BaseButton, s: float) -> void:
	_tween_scale(b, s if b.is_hovered() else 1.0, 0.2)

static func _tween_scale(b: Control, s: float, t: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree(): return
	if b.has_meta("_scale_tw"):
		var old = b.get_meta("_scale_tw")
		if old is Tween and old.is_valid(): old.kill()
	# professional pass: hover lifts by at most 2 %, no springy overshoot (and never grows into a neighbour)
	s = clampf(s, 0.97, 1.02)
	var tw := b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2(s, s), minf(t, 0.12))
	b.set_meta("_scale_tw", tw)

## Call from a root's get_tree().node_added handler: juices new buttons under `root`.
static func maybe_juice(root: Node, n: Node) -> void:
	if n is BaseButton and is_instance_valid(root) and root.is_ancestor_of(n):
		var b: BaseButton = n
		_juice_later.call_deferred(weakref(b), 1.01 if b.custom_minimum_size.x > 260 else 1.02)

static func _juice_later(ref: WeakRef, s: float) -> void:
	var b = ref.get_ref()
	if b != null and is_instance_valid(b) and b is BaseButton: juice(b, s)

## Pop-in: fade + scale from 0.9.
static func pop_in(c: Control, t: float = 0.16, from: float = 0.98) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2(maxf(from, 0.97), maxf(from, 0.97))
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, minf(t, 0.16))
	tw.tween_property(c, "scale", Vector2.ONE, minf(t, 0.16))

static func first_focusable(root: Node) -> Control:
	for c in root.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and c.disabled):
			return c
	return null

static func juice_all(root: Node) -> void:
	for c in root.find_children("*", "BaseButton", true, false):
		juice(c, 1.01 if c.custom_minimum_size.x > 260 else 1.02)

## Removes and frees all children immediately (so fresh children can be queried right away).
static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


# ------------------------------------------------------------------ requirements (tiers / level gates)
## {skill, level, met} for an item that has "skill" + "level" fields (tools, seeds…), or {} if none.
static func requirement(item: Dictionary) -> Dictionary:
	var lvl := int(item.get("level", 0))
	var skill := String(item.get("skill", ""))
	if lvl <= 1 or skill == "" or not Skills.SKILLS.has(skill): return {}
	return {"skill": skill, "level": lvl, "met": Skills.level(skill) >= lvl}

## "Requires Mining 6" (or "" when there is no gate).
static func requirement_text(item: Dictionary) -> String:
	var r := requirement(item)
	if r.is_empty(): return ""
	return "Requires %s %d" % [Skills.SKILLS[r.skill].name, r.level]

## Small rounded badge: "Requires Mining 6" (berry when unmet, leaf when met).
static func req_badge(text: String, met: bool, size: int = CAPTION) -> PanelContainer:
	var col := LEAF_DARK if met else BERRY
	var p := panel(box(Color(col, 0.12), R_SM, Color(col, 0.55), 1, 0, 2))
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.content_margin_left = SP_2
	st.content_margin_right = SP_2
	var l := label(text, size, col.darkened(0.15), "bold")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p

# ------------------------------------------------------------------ public API for other teams' UIs
## A full framed window (wood ribbon title + optional close button). Put content in .body.
static func window(title: String, show_close := true, min_size := Vector2.ZERO) -> UiWindow:
	return UiWindow.new(title, show_close, min_size)

## Cream card panel (rounded, soft shadow) — the standard content card.
static func card(pad: int = 14) -> PanelContainer:
	return panel(box(Color("fffaf0"), R_MD, LINE, 1, 0, pad))

## Standalone HUD card stylebox (level-up card, toasts, trackers): hud_box at full strength.
static func hud_card() -> StyleBoxFlat:
	return hud_box(0.97)

## Translucent cream HUD panel for on-screen widgets (trackers, banners).
static func hud_panel(alpha: float = 0.93, radius: int = R_MD) -> PanelContainer:
	return panel(hud_box(alpha, radius))

## Inset (sunken) panel for lists and grids.
static func inset() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "InsetPanel"
	return p

## Wood ribbon label (titles on banners).
static func ribbon(text: String, size: int = HEADER) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "RibbonPanel"
	var l := label(text, size, CREAM, "head")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

## Themed progress bar in any colour.
static func progress(color: Color = LEAF, height: int = 8) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, mini(height, 10))
	var fill := box(color, 2, Color.TRANSPARENT, 0, 0, 0)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", box(Color("e6d6b8"), 2, Color(LINE.darkened(0.08), 0.8), 1, 0, 0))
	return b
