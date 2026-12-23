extends RefCounted
## Shared widgets for the profile, inspect and gallery panels (SPEC v22). UiStyle only; no style of our own.

const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const ART := preload("res://src/social/profile/flair_art.gd")

static func mgr(n: Node) -> Node:
	return n.get_tree().get_first_node_in_group("profiles") if n.is_inside_tree() else null

## Name plate: [flair icon] Name, title underneath. Coloured by the flair on a soft plate.
static func name_plate(card: Dictionary, size: int = UiStyle.TITLE) -> Control:
	var look := UNLOCKS.flair_look(String(card.get("flair", "")))
	var p := PanelContainer.new()
	var bg := UiStyle.CREAM_2 if look.plain else (look.color as Color)
	var border := UiStyle.LINE if look.plain else (look.outline as Color).lightened(0.25)
	p.add_theme_stylebox_override("panel", UiStyle.box(bg, UiStyle.R_MD, border, 2 if look.plate else 1, 0, UiStyle.SP_3))
	var v := UiStyle.vbox(UiStyle.SP_1)
	p.add_child(v)
	var row := UiStyle.hbox(UiStyle.SP_2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := flair_icon(String(look.icon), size + 6)
	if ic: row.add_child(ic)
	var nm := UiStyle.label(String(card.get("name", "")), size, UiStyle.INK if look.plain else (look.outline as Color), "head")
	nm.name = "Name"
	row.add_child(nm)
	v.add_child(row)
	var tid := String(card.get("title", ""))
	var tt := UNLOCKS.title_text(tid)
	if tt != "":
		var tl := UiStyle.label(tt, UiStyle.SMALL, UiStyle.INK_SOFT, "bold")
		tl.name = "Title"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(tl)
	return p

static func flair_icon(shape: String, px: int) -> Control:
	var t := ART.icon(shape)
	if t == null: return null
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func section(text: String) -> Label:
	return UiStyle.label(text, UiStyle.HEADER, UiStyle.INK, "head")

## Skill levels as a 2-column grid of "Name ..... Lv n" rows.
static func skills_grid(skills: Dictionary) -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", UiStyle.SP_5)
	g.add_theme_constant_override("v_separation", UiStyle.SP_1)
	var keys: Array = skills.keys()
	var order: Array = Skills.SKILLS.keys()
	keys.sort_custom(func(a, b): return order.find(a) < order.find(b))
	for k in keys:
		var row := UiStyle.hbox(UiStyle.SP_2)
		row.custom_minimum_size.x = 200
		var dot := ColorRect.new()
		dot.color = UiStyle.skill_color(String(k))
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var nm: String = Skills.SKILLS.get(k, {}).get("name", String(k).capitalize())
		row.add_child(UiStyle.label(nm, UiStyle.SMALL, UiStyle.INK, "text"))
		row.add_child(UiStyle.expander())
		row.add_child(UiStyle.label("Lv %d" % int(skills[k]), UiStyle.SMALL, UiStyle.skill_color(String(k)).darkened(0.35), "bold"))
		g.add_child(row)
	return g

static func message_label() -> Label:
	var l := UiStyle.label("", UiStyle.SMALL, UiStyle.BERRY_DARK, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l

static func set_msg(l: Label, text: String, good := false) -> void:
	if l == null: return
	l.text = text
	l.add_theme_color_override("font_color", UiStyle.LEAF_DARK if good else UiStyle.BERRY_DARK)

## Character preview (the UI team's live preview) showing `appearance`.
static func preview(appearance: Dictionary, size: Vector2) -> Control:
	var s = load("res://src/ui/ui_character_preview.gd")
	if s == null: return Control.new()
	var p: Control = s.new()
	p.custom_minimum_size = size
	if not appearance.is_empty():
		p.ready.connect(func(): p.set_appearance(appearance), CONNECT_ONE_SHOT)
	return p

static func appearance_of(who: String) -> Dictionary:
	for pid in Net.players:
		if String(Net.players[pid].get("name", "")) == who:
			var node = Net.player_nodes.get(pid)
			if node and is_instance_valid(node) and node.has_method("get_appearance"): return node.get_appearance()
			var a = Net.players[pid].get("appearance", {})
			return a if a is Dictionary else {}
	if who == String(GameState.profile.get("name", "")): return GameState.profile.get("appearance", {})
	return {}
