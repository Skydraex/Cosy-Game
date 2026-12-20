class_name UiStyle
extends RefCounted
## Shared palette, StyleBox factories and small widget helpers for every Hearthvale screen.
## The global Theme (theme/hearthvale_theme.tres) is generated from these values by
## theme/theme_builder.gd — keep them in one place so the whole UI stays cohesive.

# ------------------------------------------------------------------ palette
const CREAM := Color("fff7e8")
const CREAM_2 := Color("f6ead3")       # inset / slot background
const CREAM_3 := Color("ead8b8")       # borders on cream
const PARCHMENT := Color("fdf0d5")
const WOOD := Color("9a6a43")
const WOOD_DARK := Color("6b4529")
const WOOD_LIGHT := Color("c4925f")
const INK := Color("4a3426")           # main text
const INK_SOFT := Color("7d6450")      # secondary text
const LEAF := Color("72b04f")
const LEAF_DARK := Color("4f8a37")
const LEAF_LIGHT := Color("94c973")
const GOLD := Color("f3bb45")
const GOLD_DARK := Color("c98b1c")
const SKY := Color("6fb6dc")
const SKY_DARK := Color("3f88b4")
const BERRY := Color("e2725b")
const BERRY_DARK := Color("b44c38")
const PLUM := Color("9a78c9")
const SHADOW := Color(0.24, 0.14, 0.06, 0.28)
const DIM := Color(0.16, 0.11, 0.07, 0.45)

const FONT_HEAD := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
const FONT_HEAD_EXT := "res://src/ui/fonts/fredoka-latin-ext-600-normal.woff2"
const FONT_BOLD := "res://src/ui/fonts/fredoka-latin-700-normal.woff2"
const FONT_BOLD_EXT := "res://src/ui/fonts/fredoka-latin-ext-700-normal.woff2"
const FONT_BODY := "res://src/ui/fonts/fredoka-latin-500-normal.woff2"
const FONT_BODY_EXT := "res://src/ui/fonts/fredoka-latin-ext-500-normal.woff2"
const FONT_TEXT := "res://src/ui/fonts/nunito-latin-700-normal.woff2"
const FONT_TEXT_EXT := "res://src/ui/fonts/nunito-latin-ext-700-normal.woff2"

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
	var pair: Array = {"head": [FONT_HEAD, FONT_HEAD_EXT], "bold": [FONT_BOLD, FONT_BOLD_EXT],
		"body": [FONT_BODY, FONT_BODY_EXT], "text": [FONT_TEXT, FONT_TEXT_EXT]}.get(kind, [FONT_BODY, FONT_BODY_EXT])
	var fv := FontVariation.new()
	if ResourceLoader.exists(pair[0]):
		fv.base_font = load(pair[0])
		if ResourceLoader.exists(pair[1]):
			fv.fallbacks = [load(pair[1])]
	_font_cache[kind] = fv
	return fv

# ------------------------------------------------------------------ styleboxes
static func box(bg: Color, radius: int = 16, border: Color = Color.TRANSPARENT, border_w: int = 0,
		shadow: int = 0, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.anti_aliasing = true
	if border_w > 0:
		s.border_color = border
		s.set_border_width_all(border_w)
	if shadow > 0:
		s.shadow_color = SHADOW
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.45)
	s.set_content_margin_all(pad)
	return s

## A chunky "pressable" box: lighter face with a darker bottom lip.
static func lip_box(face: Color, lip: Color, radius: int = 14, lip_h: int = 5, pad_h: int = 22, pad_v: int = 10) -> StyleBoxFlat:
	var s := box(face, radius)
	s.border_color = lip
	s.border_width_bottom = lip_h
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v + lip_h * 0.5
	s.shadow_color = Color(SHADOW, 0.18)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	return s

static func window_box() -> StyleBoxFlat:
	var s := box(CREAM, 26, WOOD_LIGHT, 0, 22, 22)
	s.border_color = Color("f1dfbf")
	s.set_border_width_all(4)
	s.border_width_bottom = 8
	return s

static func hud_box(alpha: float = 0.93, radius: int = 18) -> StyleBoxFlat:
	var s := box(Color(CREAM, alpha), radius, Color(CREAM_3, alpha), 0, 8, 10)
	s.border_color = Color("ecd9b6")
	s.border_width_bottom = 4
	return s

# ------------------------------------------------------------------ widgets
static func label(text: String, size: int = 20, color: Color = INK, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func outlined(l: Label, outline: Color = WOOD_DARK, w: int = 6) -> Label:
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", w)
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

static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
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

static func key_cap(key: String, size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "KeyCap"
	var l := label(key, size, INK, "bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.custom_minimum_size = Vector2(size * 1.7, 0)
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
static func juice(b: BaseButton, scale_to: float = 1.05) -> void:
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
	var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2(s, s), t)
	b.set_meta("_scale_tw", tw)

## Call from a root's get_tree().node_added handler: juices new buttons under `root`.
static func maybe_juice(root: Node, n: Node) -> void:
	if n is BaseButton and is_instance_valid(root) and root.is_ancestor_of(n):
		var b: BaseButton = n
		_juice_later.call_deferred(weakref(b), 1.04 if b.custom_minimum_size.x > 260 else 1.06)

static func _juice_later(ref: WeakRef, s: float) -> void:
	var b = ref.get_ref()
	if b != null and is_instance_valid(b) and b is BaseButton: juice(b, s)

## Pop-in: fade + scale from 0.9.
static func pop_in(c: Control, t: float = 0.22, from: float = 0.92) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2(from, from)
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, t * 0.7)
	tw.tween_property(c, "scale", Vector2.ONE, t)

static func first_focusable(root: Node) -> Control:
	for c in root.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and c.disabled):
			return c
	return null

static func juice_all(root: Node) -> void:
	for c in root.find_children("*", "BaseButton", true, false):
		juice(c, 1.04 if c.custom_minimum_size.x > 260 else 1.06)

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
static func req_badge(text: String, met: bool, size: int = 14) -> PanelContainer:
	var col := LEAF_DARK if met else BERRY
	var p := panel(box(Color(col, 0.14), 10, Color(col, 0.6), 2, 0, 3))
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.content_margin_left = 8
	st.content_margin_right = 8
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
	return panel(box(Color("fffbf2"), 18, Color("efdfc2"), 2, 4, pad))

## Translucent cream HUD panel for on-screen widgets (trackers, banners).
static func hud_panel(alpha: float = 0.93, radius: int = 18) -> PanelContainer:
	return panel(hud_box(alpha, radius))

## Inset (sunken) panel for lists and grids.
static func inset() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "InsetPanel"
	return p

## Wood ribbon label (titles on banners).
static func ribbon(text: String, size: int = 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "RibbonPanel"
	var l := outlined(label(text, size, CREAM, "head"), WOOD_DARK, 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

## Themed progress bar in any colour.
static func progress(color: Color = LEAF, height: int = 14) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	var fill := box(color, height / 2, Color.TRANSPARENT, 0, 0, 0)
	fill.border_color = Color(1, 1, 1, 0.3)
	fill.border_width_top = 2
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", box(Color("e9d8b8"), height / 2, Color.TRANSPARENT, 0, 0, 0))
	return b
