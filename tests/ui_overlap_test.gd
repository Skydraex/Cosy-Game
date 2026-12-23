extends RefCounted
## UI team, P41 / SPEC v18: overlap + clipped-text sweep over the whole HUD and every panel.
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_overlap_test.gd [--quick] [--verbose]
##
## For every screen (1280x720, 1600x900, 1920x1080, 2560x1440, 3840x2160 and 16:10 1920x1200) at UI scale 1.0 and the
## largest UI scale, a fresh HUD is built inside a SubViewport that stretches exactly like the game window
## (project: canvas_items, aspect expand, base 1600x900; UI scale = Window.content_scale_factor). Then every HUD state
## (base widgets with prompt / toasts / item feed / XP popups / roster / tracker / chat lines / water meter, chat typing,
## build mode, level-up banner) and every panel is opened, and the test reports:
##   overlap   two visible text or interactive Controls (Label, RichTextLabel, Button, LineEdit, Range...) whose on-screen
##             rects intersect, neither inside the other (HUD widgets are checked together; an open panel by itself,
##             since it is modal and covers the dimmed HUD),
##   offscreen a text / interactive Control that is partly outside the screen,
##   clipped   a Label / Button whose text is cut (clip_text / overrun / autowrap lines that do not fit, RichTextLabel content
##             taller than its box), or text that spills out of its own panel background.
## Prints one line per unique problem and "[ui_overlap] hits=N" at the end (N must be 0).

const SCREENS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160), Vector2i(1920, 1200)]
const BASE := Vector2(1600, 900)
const MIN_OVERLAP := 2.0       # px (logical) in both axes before two rects count as overlapping

static var hits := {}          # unique key -> {text, configs:[...]}
static var total := 0
static var verbose := false

static func run(tree: SceneTree) -> void:
	var quick := "--quick" in OS.get_cmdline_user_args()
	verbose = "--verbose" in OS.get_cmdline_user_args()
	UiSettings.set_value("ui", "seen_controls", true, false)
	_loot()
	var scales: Array = [1.0, _max_ui_scale()]
	var screens: Array = SCREENS
	if quick: screens = [Vector2i(1600, 900), Vector2i(1920, 1200)]
	for scr in screens:
		for sc in scales:
			await sweep(tree, scr, sc)
	var keys := hits.keys()
	keys.sort()
	for k in keys:
		var h: Dictionary = hits[k]
		print("[ui_overlap] HIT %s   (%d config%s: %s)" % [h.text, h.configs.size(), "" if h.configs.size() == 1 else "s", ", ".join(h.configs.slice(0, 4)) + (" ..." if h.configs.size() > 4 else "")])
	var per := {}
	for k in hits:
		for c in hits[k].configs: per[c] = int(per.get(c, 0)) + 1
	for c in per: print("[ui_overlap] config %s: %d" % [c, per[c]])
	print("[ui_overlap] unique=%d hits=%d (all configs)" % [hits.size(), total])

static func _max_ui_scale() -> float:
	var s = (load("res://src/ui/ui_settings.gd") as Script).get_script_constant_map().get("UI_SCALES")
	var m := 1.0
	if s is Array:
		for v in s: m = maxf(m, float(v))
	else:
		m = 1.25   # no setting yet: test the target the setting will have
	return m

static func _loot() -> void:
	for k in [["log", 24], ["stone", 12], ["carrot", 6], ["wild_berries", 9], ["trout", 2], ["plank", 10], ["grilled_fish", 3],
			["copper_ore", 5], ["mushroom", 4], ["sunflower_seeds", 30], ["tulip_bulb", 7]]:
		if ItemDB.has(k[0]): Inventory.add(k[0], k[1])
	Inventory.add_coins(12345)
	Skills.add_xp("woodcutting", 400)
	Skills.add_xp("fishing", 90)

## Logical canvas size Godot uses for this window (canvas_items + expand) at this UI scale.
static func logical(scr: Vector2i, ui_scale: float) -> Vector2:
	var k := minf(scr.x / BASE.x, scr.y / BASE.y) * ui_scale
	return (Vector2(scr) / k).floor()

static func sweep(tree: SceneTree, scr: Vector2i, ui_scale: float) -> void:
	var cfg := "%dx%d@%d%%" % [scr.x, scr.y, roundi(ui_scale * 100)]
	var vp := SubViewport.new()
	vp.size = scr
	vp.size_2d_override = Vector2i(logical(scr, ui_scale))
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.gui_disable_input = true
	tree.root.add_child(vp)
	var hud: Node = load("res://src/ui/hud.gd").new()
	hud.name = "HUD"
	vp.add_child(hud)
	for i in 6: await tree.process_frame
	var view := Rect2(Vector2.ZERO, logical(scr, ui_scale))
	var panels := _panel_list(hud)       # registers other teams' panels (and the quest journal's "J" key hint) first
	await tree.process_frame
	# ---- HUD: everything that can be on screen at once
	_hud_busy(hud)
	await tree.create_timer(0.5).timeout
	audit(hud._hud_widgets, view, "HUD (busy)", cfg, [hud.root])
	hud.chat.open_input()
	await tree.create_timer(0.25).timeout
	audit(hud._hud_widgets, view, "HUD (chat typing)", cfg, [hud.root])
	hud.chat.close_input()
	Events.level_up.emit("woodcutting", 5)
	await tree.create_timer(0.7).timeout
	audit(hud._hud_widgets, view, "HUD (level-up banner)", cfg, [hud.root])
	Events.build_mode_changed.emit(true)
	await tree.create_timer(0.3).timeout
	audit(hud.root, view, "HUD (build mode)", cfg, [hud.root], hud._panel_layer)
	Events.build_mode_changed.emit(false)
	await tree.process_frame
	# ---- every panel
	for pn in panels:
		hud.open_panel(pn[0], pn[1])
		await tree.create_timer(0.35).timeout
		if hud.current_panel == "":
			_hit("%s: did not open" % pn[0], cfg)
			continue
		var p: Control = hud._panels.get(hud.current_panel)
		var label := String(pn[0]) + ("" if pn[1].is_empty() else " " + JSON.stringify(pn[1]))
		audit(p, view, "panel " + label, cfg, [p])
		hud.close_panel()
		await tree.process_frame
	vp.queue_free()
	await tree.process_frame
	await tree.process_frame

static func _panel_list(hud: Node) -> Array:
	var out := []
	for k in hud.PANELS:
		var d := {}
		match k:
			"crafting": d = {"station": "workbench"}
			"chest": d = {"chest_uid": "none"}
			"notice": d = {"text": "The [b]Starfall Shower[/b] was spotted near the lake. Bring a net and a friend.", "title": "Notice Board"}
			"plot_permissions": d = {"plot_id": 1}
			"display": d = {"uid": "none", "kind": "fish", "types": 24}
		out.append([k, d])
	out.append(["shop", {"tab": "sell"}])
	out.append(["crafting", {"station": "cooking"}])
	out.append(["settings", {}])
	# other teams' panels registered at runtime in the full world
	for extra in [["smith", "res://src/interiors/ui/ui_smith_panel.gd", ""], ["chef", "res://src/interiors/ui/ui_chef_panel.gd", ""],
			["dice", "res://src/interiors/ui/ui_dice_panel.gd", ""], ["pairs", "res://src/interiors/ui/ui_pairs_panel.gd", ""],
			["journal", "res://src/quests/ui/quest_journal_panel.gd", "J"], ["help_board", "res://src/social/ui/social_board_panel.gd", ""],
			["trade", "res://src/social/ui/social_trade_panel.gd", ""], ["codex", "res://src/progression/ui/progression_panel.gd", ""]]:
		if ResourceLoader.exists(extra[1]):
			var s = load(extra[1])
			if s is GDScript and s.can_instantiate() and _extends_panel(s):
				hud.register_panel(extra[0], extra[1], extra[2])
				out.append([extra[0], {}])
	return out

static func _extends_panel(s: Script) -> bool:
	var b: Script = s
	while b != null:
		if b.resource_path == "res://src/ui/panels/ui_panel.gd": return true
		b = b.get_base_script()
	return false

static func _hud_busy(hud: Node) -> void:
	Events.toast.emit("Welcome to the valley! Your storage chest is ready.", "good")
	Events.toast.emit("You need a Bug Net to catch bugs.", "warn")
	Events.interact_prompt.emit("[E] Chop Ancient Oak Tree")
	Events.item_gained.emit("log", 3)
	Events.item_gained.emit("wild_berries", 2)
	Events.xp_gained.emit("woodcutting", 14, 400)
	Events.xp_gained.emit("fishing", 6, 90)
	Events.chat_message.emit("Bramble Hazelnut", "anyone want to go fishing at the lake? starfall in grid DJ")
	Events.chat_message.emit("Tester", "sure! meet at the dock")
	var tracker := UiStyle.hud_panel()
	var tv := UiStyle.vbox(4)
	tracker.add_child(tv)
	tv.add_child(UiStyle.label("Chapter 1: A Spark at the Hearth", 18, UiStyle.INK, "head"))
	tv.add_child(UiStyle.label("Till the soil and plant 4 carrots", 16, UiStyle.INK_SOFT, "text"))
	hud.add_widget("right_quest", tracker)
	for i in Inventory.HOTBAR:
		if String(Inventory.slots[i].get("id", "")) == "watering_can": Inventory.select(i)
	if hud.water_meter: hud.water_meter._update()

# ------------------------------------------------------------------ the audit
static func _is_leaf(c: Control) -> bool:
	if c is Label: return String((c as Label).text).strip_edges() != ""
	if c is RichTextLabel: return String((c as RichTextLabel).get_parsed_text()).strip_edges() != ""
	return c is BaseButton or c is LineEdit or c is TextEdit or c is Range

static func _alpha(c: CanvasItem) -> float:
	var a := c.self_modulate.a
	var n: Node = c
	while n != null and n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a

## On-screen rect after every clipping ancestor (clip_contents / ScrollContainer) up to `top`.
static func _vis_rect(c: Control, top: Node) -> Rect2:
	var r := c.get_global_rect()
	var n: Node = c.get_parent()
	while n != null and n != top.get_parent():
		if n is Control and ((n as Control).clip_contents or n is ScrollContainer):
			r = r.intersection((n as Control).get_global_rect())
		n = n.get_parent()
	return r

static func _in_scroll(c: Control, top: Node) -> bool:
	var n: Node = c.get_parent()
	while n != null and n != top:
		if n is ScrollContainer: return true
		n = n.get_parent()
	return false

static func _desc(c: Control) -> String:
	var t := ""
	if c is Label: t = String((c as Label).text)
	elif c is Button: t = String((c as Button).text)
	elif c is RichTextLabel: t = String((c as RichTextLabel).get_parsed_text())
	elif c is LineEdit: t = String((c as LineEdit).placeholder_text)
	t = t.replace("\n", " ").strip_edges()
	if t.length() > 28: t = t.left(26) + "…"
	var cls := c.get_class()
	if c.get_script() and c.get_script().get_global_name() != "": cls = c.get_script().get_global_name()
	var path := str(c.get_path()).split("/")
	var tail := "/".join(path.slice(maxi(0, path.size() - 2)))
	var rx := RegEx.create_from_string("@[A-Za-z0-9]+@[0-9]+")
	tail = rx.sub(tail, "~", true)       # auto-generated names differ per run: keep the key stable
	return "%s'%s'(%s)" % [cls, t, tail] if t != "" else "%s(%s)" % [cls, tail]

static func _hit(text: String, cfg: String) -> void:
	total += 1
	if not hits.has(text): hits[text] = {"text": text, "configs": []}
	if not cfg in hits[text].configs: hits[text].configs.append(cfg)

static func audit(root: Control, view: Rect2, what: String, cfg: String, tops: Array, skip: Node = null) -> void:
	var leaves: Array = []
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if skip != null and (c == skip or skip.is_ancestor_of(c)): continue
		if not c.is_visible_in_tree() or not _is_leaf(c): continue
		if _alpha(c) < 0.05: continue
		# a leaf inside another leaf (label inside a button) belongs to it
		var inner := false
		var a: Node = c.get_parent()
		while a != null and a != root:
			if a is BaseButton or a is LineEdit: inner = true
			a = a.get_parent()
		var r := _vis_rect(c, root)
		if r.size.x < 1.0 or r.size.y < 1.0: continue        # scrolled / clipped out of sight
		leaves.append({"c": c, "r": r, "inner": inner})
		_text_checks(c, r, view, what, cfg, root)
	for i in leaves.size():
		var A: Dictionary = leaves[i]
		for j in range(i + 1, leaves.size()):
			var B: Dictionary = leaves[j]
			var ca: Control = A.c
			var cb: Control = B.c
			if ca.is_ancestor_of(cb) or cb.is_ancestor_of(ca): continue
			var x: Rect2 = (A.r as Rect2).intersection(B.r)
			if x.size.x < MIN_OVERLAP or x.size.y < MIN_OVERLAP: continue
			# two pieces of the same button (icon + caption) are one control
			if _same_button(ca, cb): continue
			var k := "overlap %s: %s  x  %s" % [what, _desc(ca), _desc(cb)]
			if verbose: k += "  [%s vs %s]" % [str(A.r), str(B.r)]
			_hit(k, cfg)

static func _same_button(a: Control, b: Control) -> bool:
	var pa := _owner_button(a)
	return pa != null and pa == _owner_button(b)

static func _owner_button(c: Node) -> Node:
	var n := c
	while n != null:
		if n is BaseButton: return n
		n = n.get_parent()
	return null

static func _text_checks(c: Control, r: Rect2, view: Rect2, what: String, cfg: String, root: Control) -> void:
	var full := c.get_global_rect()
	if not _in_scroll(c, root) and not view.grow(0.5).encloses(full):
		_hit("offscreen %s: %s" % [what, _desc(c)], cfg)
	if c is Label:
		var l := c as Label
		var f: Font = l.get_theme_font("font")
		var fs: int = l.get_theme_font_size("font_size")
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() and l.max_lines_visible < 0:
				_hit("clipped %s: %s (%d of %d lines fit)" % [what, _desc(c), l.get_visible_line_count(), l.get_line_count()], cfg)
		elif l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			var need := f.get_multiline_string_size(l.text, l.horizontal_alignment, -1, fs).x
			if need > l.size.x + 1.0:
				_hit("clipped %s: %s (needs %d px, has %d)" % [what, _desc(c), ceili(need), floori(l.size.x)], cfg)
		_spill(c, what, cfg, root)
	elif c is Button:
		var b := c as Button
		if b.text != "" and (b.clip_text or b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var bf: Font = b.get_theme_font("font")
			var need := bf.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			var sb: StyleBox = b.get_theme_stylebox("normal")
			need += sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) if sb else 0.0
			if b.icon: need += minf(b.icon.get_width(), float(b.get_theme_constant("icon_max_width"))) + b.get_theme_constant("h_separation")
			if need > b.size.x + 1.0:
				_hit("clipped %s: %s (needs %d px, has %d)" % [what, _desc(c), ceili(need), floori(b.size.x)], cfg)
	elif c is RichTextLabel:
		var rt := c as RichTextLabel
		if not rt.scroll_active and not rt.fit_content and rt.get_content_height() > rt.size.y + 1.0:
			_hit("clipped %s: %s (content %d px, box %d)" % [what, _desc(c), rt.get_content_height(), floori(rt.size.y)], cfg)

## Text that pokes out of the nearest panel background it sits on.
static func _spill(c: Control, what: String, cfg: String, root: Control) -> void:
	var n: Node = c.get_parent()
	while n != null and n != root.get_parent():
		if n is PanelContainer or n is Panel:
			var pr := (n as Control).get_global_rect().grow(1.0)
			if not pr.encloses(c.get_global_rect()):
				_hit("spills %s: %s out of %s" % [what, _desc(c), _desc(n as Control)], cfg)
			return
		if n is ScrollContainer: return
		n = n.get_parent()
