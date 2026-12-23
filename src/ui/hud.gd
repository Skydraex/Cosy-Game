extends CanvasLayer
## HUD entry point (node "HUD" under WorldRoot). Builds every in-game widget and owns the panel
## manager: one panel at a time, opened by keys (Tab/I, K, B, Esc, Enter) or Events.open_panel.
## While a panel (or chat) is open the mouse is released and the local player is input-locked.

const PANELS := {
	"inventory": "res://src/ui/panels/ui_inventory_panel.gd",
	"skills": "res://src/ui/panels/ui_skills_panel.gd",
	"shop": "res://src/ui/panels/ui_shop_panel.gd",
	"crafting": "res://src/ui/panels/ui_crafting_panel.gd",
	"build": "res://src/ui/panels/ui_build_panel.gd",
	"chest": "res://src/ui/panels/ui_chest_panel.gd",
	"notice": "res://src/ui/panels/ui_notice_panel.gd",
	"wardrobe": "res://src/ui/panels/ui_wardrobe_panel.gd",
	"pause": "res://src/ui/panels/ui_pause_panel.gd",
	"controls": "res://src/ui/panels/ui_controls_panel.gd",
	"plot_permissions": "res://src/ui/panels/ui_plot_perms_panel.gd",
	"display": "res://src/ui/panels/ui_display_panel.gd",
	"collection": "res://src/ui/panels/ui_collection_panel.gd",
	"visiting_board": "res://src/ui/panels/ui_visit_board_panel.gd",
	"friends": "res://src/ui/panels/ui_visit_board_panel.gd",
	"map": "res://src/ui/panels/ui_world_map_panel.gd",          # SPEC v16 world map with the lettered grid (Systems)
	"inspect_screen": "res://src/ui/panels/ui_inspect_screen.gd",   # SPEC v22 read-only inspect in the character-screen layout (UI)
}
const ALIASES := {"bag": "inventory", "cooking": "crafting", "workbench": "crafting", "settings": "pause", "menu": "pause", "help": "controls"}

var root: Control
var hotbar: UiHotbar
var clock: UiClock
var minimap: UiMinimap
var prompt: UiPrompt
var notify: UiNotify
var chat: UiChat
var players: UiPlayerList
var water_meter: UiWaterMeter
var _hud_widgets: Control
var _panel_layer: Control
var _panels := {}           # name -> UiPanel (cached)
var current_panel := ""
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var _build_hint: Control
var _locked := false
var _extra_panels := {}     # name -> script path (register_panel)
var _slots := {}            # slot name -> Container
var _external := {}         # panels owned by other teams (e.g. NPC "dialogue") that are open

func _ready() -> void:
	name = "HUD"
	layer = 10
	UiSettings.apply_all()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load("res://src/ui/theme/hearthvale_theme.tres") if ResourceLoader.exists("res://src/ui/theme/hearthvale_theme.tres") else null
	add_child(root)
	_hud_widgets = Control.new()
	_hud_widgets.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_widgets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud_widgets)
	_build_widgets()
	_panel_layer = Control.new()
	_panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel_layer)
	Events.open_panel.connect(open_panel)
	Events.ui_panel_toggled.connect(_on_any_panel_toggled)
	Events.build_mode_changed.connect(_on_build_mode)
	Events.local_player_spawned.connect(func(_p): _apply_lock())
	Events.item_gained.connect(_on_item_collected)
	for sl in Inventory.slots:   # things already in the bag count as discovered
		if sl is Dictionary and not sl.is_empty() and not UiCollection.found(String(sl.id)):
			UiCollection.record(String(sl.id), int(sl.qty))
	get_tree().node_added.connect(_on_node_added)
	_ensure_actions()
	if not bool(UiSettings.get_value("ui", "seen_controls")) and not OS.get_cmdline_user_args().has("--autostart"):
		get_tree().create_timer(1.2).timeout.connect(func():
			if current_panel == "": open_panel("controls", {}))

func _on_node_added(n: Node) -> void:
	UiStyle.maybe_juice(_panel_layer, n)

func _on_item_collected(id: String, qty: int) -> void:
	var before := UiCollection.percent()
	if not UiCollection.record(id, qty): return
	Events.toast.emit("New in your Collection Journal: %s" % ItemDB.display_name(id), "good")
	var after := UiCollection.percent()
	for m in UiCollection.MILESTONES:
		if before < m and after >= m:
			Events.toast.emit("Collection milestone: %d%% discovered!" % m, "good")

func _ensure_actions() -> void:
	if not InputMap.has_action("collection_journal"):
		InputMap.add_action("collection_journal")
		var ce := InputEventKey.new()
		ce.physical_keycode = KEY_N
		InputMap.action_add_event("collection_journal", ce)
	if not InputMap.has_action("world_map"):          # SPEC v16: M opens the world map (grid for "event in DJ")
		InputMap.add_action("world_map")
		var me_ := InputEventKey.new()
		me_.physical_keycode = KEY_M
		InputMap.action_add_event("world_map", me_)
	if not InputMap.has_action("photo_mode"):
		InputMap.add_action("photo_mode")
		var pe := InputEventKey.new()
		pe.physical_keycode = KEY_P
		InputMap.action_add_event("photo_mode", pe)
	for i in 9:
		var a := "hotbar_%d" % (i + 1)
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var e := InputEventKey.new()
			e.physical_keycode = KEY_1 + i
			InputMap.action_add_event(a, e)

# ------------------------------------------------------------------ widgets
func _build_widgets() -> void:
	# bottom centre: prompt above hotbar
	hotbar = UiHotbar.new()
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hotbar.offset_bottom = -18
	_hud_widgets.add_child(hotbar)
	prompt = UiPrompt.new()
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt.offset_bottom = -170
	_hud_widgets.add_child(prompt)
	# top right: clock + minimap
	var tr := UiStyle.vbox(14)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.offset_right = -22
	tr.offset_top = 20
	_hud_widgets.add_child(tr)
	clock = UiClock.new()
	clock.size_flags_horizontal = Control.SIZE_SHRINK_END
	tr.add_child(clock)
	minimap = UiMinimap.new()
	minimap.custom_minimum_size = Vector2(220, 220)
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	tr.add_child(minimap)
	tr.add_child(UiStyle.spacer(16))
	_slots["right_quest"] = _slot_box(tr, "right_quest", BoxContainer.ALIGNMENT_BEGIN)
	(_slots["right_quest"] as Control).custom_minimum_size.x = 300
	# top left: co-op roster (+ generic "top_left" slot)
	var tl := UiStyle.vbox(10)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tl.offset_left = 22
	tl.offset_top = 20
	_hud_widgets.add_child(tl)
	players = UiPlayerList.new()
	tl.add_child(players)
	_slots["top_left"] = _slot_box(tl, "top_left", BoxContainer.ALIGNMENT_BEGIN)
	# bottom left: chat
	var bl := UiStyle.vbox(10)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.alignment = BoxContainer.ALIGNMENT_END
	bl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl.offset_left = 22
	bl.offset_bottom = -26
	_hud_widgets.add_child(bl)
	_slots["bottom_left_dialogue"] = _slot_box(bl, "bottom_left_dialogue", BoxContainer.ALIGNMENT_END)
	chat = UiChat.new()
	chat.typing_changed.connect(_on_chat_typing)
	bl.add_child(chat)
	# feedback
	notify = UiNotify.new()
	_hud_widgets.add_child(notify)
	# top centre column: other teams' banners ("top_center" slot) above the toasts
	var tc := UiStyle.vbox(8)
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.anchor_left = 0.0
	tc.anchor_right = 1.0
	tc.offset_left = 300
	tc.offset_right = -300
	tc.offset_top = 18
	_hud_widgets.add_child(tc)
	_slots["top_center"] = _slot_box(tc, "top_center", BoxContainer.ALIGNMENT_BEGIN)
	var toasts := notify._toasts
	notify.remove_child(toasts)
	toasts.anchor_left = 0
	toasts.anchor_right = 0
	tc.add_child(toasts)
	# watering-can meter just above the hotbar, right side
	water_meter = UiWaterMeter.new()
	water_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	water_meter.grow_horizontal = Control.GROW_DIRECTION_END
	water_meter.offset_left = 125
	water_meter.offset_bottom = -126
	water_meter.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud_widgets.add_child(water_meter)
	# key hints bottom right (above XP popups area)
	_hud_widgets.add_child(_key_hints())
	# P41: bottom half re-laid out by containers (feed+chat | prompt+hotbar | XP+key hints): nothing can overlap
	UiHudLayout.apply(self)

func _key_hints() -> Control:
	var h := UiStyle.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.offset_right = -24
	h.offset_bottom = -26
	h.modulate.a = 0.92
	for k in [["Tab", "Bag"], ["K", "Skills"], ["B", "Build"], ["M", "Map"], ["Esc", "Menu"]]:
		var row := UiStyle.hbox(5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UiStyle.key_cap(k[0], 14))
		var l := UiStyle.label(k[1], 16, Color.WHITE, "bold")
		UiStyle.outlined(l, UiStyle.WOOD_DARK, 6)
		row.add_child(l)
		h.add_child(row)
	h.name = "KeyHints"
	return h

# ------------------------------------------------------------------ photo mode
const PhotoMode := preload("res://src/ui/hud/ui_photo_mode.gd")
var photo: Control

func open_photo() -> void:
	if photo != null: return
	if current_panel != "": _close_current(false)
	if chat.typing: chat.close_input()
	photo = PhotoMode.new()
	photo.hud = self
	root.add_child(photo)
	photo.closed.connect(_on_photo_closed)
	_hud_widgets.visible = false
	_lock(true)
	photo.begin()
	Events.ui_panel_toggled.emit("photo", true)

func close_photo() -> void:
	if photo: photo.end()

func _on_photo_closed() -> void:
	if photo:
		photo.queue_free()
		photo = null
	_hud_widgets.visible = true
	_hud_widgets.modulate.a = 1.0
	_lock(false)
	Events.ui_panel_toggled.emit("photo", false)

# ------------------------------------------------------------------ public API for other teams
const SLOTS := ["top_center", "right_quest", "bottom_left_dialogue", "top_left", "buffs"]   # "buffs": row above the hotbar (UiHudLayout)

func _slot_box(parent: Control, slot: String, align: int) -> VBoxContainer:
	var v := UiStyle.vbox(8)
	v.name = "Slot_" + slot
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = align
	if slot == "right_quest" or slot == "top_center":
		v.size_flags_horizontal = Control.SIZE_FILL
	parent.add_child(v)
	return v

## Returns the container for a HUD slot: "top_center" (event banners; above toasts), "right_quest"
## (under the minimap, ~300 px, right-aligned), "bottom_left_dialogue" (above chat), "top_left" (under roster).
func get_slot(slot: String) -> Control:
	return _slots.get(slot, _slots["top_left"])

## Adds `control` to a HUD slot. Removing it again is just control.queue_free().
## Widgets fade with the rest of the HUD while a panel is open.
func add_widget(slot: String, control: Control) -> void:
	var box := get_slot(slot)
	if slot == "top_center" or slot == "right_quest":
		if control.size_flags_horizontal == Control.SIZE_FILL:
			control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if slot == "top_center" else Control.SIZE_SHRINK_END
	box.add_child(control)

## True if open_panel(name) is handled by the HUD panel manager.
func supports_panel(panel_name: String) -> bool:
	var p: String = ALIASES.get(panel_name, panel_name)
	return PANELS.has(p) or _extra_panels.has(p) or panel_name in ["chat", "settings", "blueprints"]

## Registers a panel script (must extend UiPanel) so it uses the panel manager:
## Events.open_panel(name) / toggle_panel(name) then work (dim, mouse release, input lock, Esc).
func register_panel(panel_name: String, script_path: String, key_hint: String = "") -> void:
	_extra_panels[panel_name] = script_path
	if key_hint != "":
		var hints := _hud_widgets.find_child("KeyHints", true, false)
		if hints:
			var row := UiHudLayout.hint_row(key_hint, panel_name.capitalize())
			hints.add_child(row)
			hints.move_child(row, hints.get_child_count() - 2)

# ------------------------------------------------------------------ panels
## P72 (Performance): build every reusable panel once behind the loading screen (WorldRoot awaits this), one per frame,
## so the first open of the bag, skills, build menu, codex... no longer stalls 150-700 ms. Data-bound panels are rebuilt per
## use by design and are skipped.
const _NO_PREWARM := ["chest", "wardrobe", "notice", "display", "plot_permissions"]
func prewarm() -> void:
	var names: Array = PANELS.keys()
	names.append_array(_extra_panels.keys())
	for pn in names:
		if _panels.has(pn) or pn in _NO_PREWARM: continue
		var path: String = _extra_panels.get(pn, PANELS.get(pn, ""))
		if path == "" or not ResourceLoader.exists(path): continue
		var s = load(path)
		if s == null or not s.can_instantiate(): continue
		var p = s.new()
		if not (p is UiPanel):
			p.free()
			continue
		p.panel_name = pn
		p.close_requested.connect(close_panel)
		p.visible = false
		_panel_layer.add_child(p)          # _ready builds it once
		_panel_layer.remove_child(p)
		_panels[pn] = p
		await get_tree().process_frame

func _exit_tree() -> void:
	for p in _panels.values():              # closed panels live outside the tree: free them with the HUD
		if is_instance_valid(p) and not p.is_inside_tree(): p.queue_free()

func open_panel(panel: String, data: Dictionary = {}) -> void:
	if panel == "settings": data["settings"] = true
	if panel == "blueprints" and not _extra_panels.has("blueprints"):
		data["tab"] = "housing"
		panel = "build"
	panel = ALIASES.get(panel, panel)
	if panel == "chat":
		chat.open_input()
		return
	if panel == "photo":
		open_photo()
		return
	if not PANELS.has(panel) and not _extra_panels.has(panel):
		push_warning("HUD: unknown panel '%s'" % panel)
		return
	if current_panel == panel:
		_panels[panel].open(data)
		return
	if current_panel != "":
		_close_current(false)
	var p: UiPanel = _panels.get(panel)
	if p == null:
		var s = load(_extra_panels.get(panel, PANELS.get(panel, "")))
		p = s.new()
		p.panel_name = panel
		p.close_requested.connect(close_panel)
		_panels[panel] = p
	_panel_layer.add_child(p)
	p.visible = true
	p.open(data)
	current_panel = panel
	UiStyle.sfx("ui_open")
	if chat.typing: chat.close_input()
	_set_hud_dim(true)
	_lock(true)
	Events.ui_panel_toggled.emit(panel, true)

func close_panel() -> void:
	_close_current(true)

func _close_current(unlock: bool) -> void:
	if current_panel == "": return
	var name_ := current_panel
	var p: UiPanel = _panels.get(name_)
	current_panel = ""
	if p and p.get_parent():
		_panel_layer.remove_child(p)
	if name_ in ["chest", "wardrobe", "notice", "display", "plot_permissions"]:
		# data-bound panels are rebuilt fresh next time
		_panels.erase(name_)
		if p: p.queue_free()
	Events.ui_panel_toggled.emit(name_, false)
	UiStyle.sfx("ui_close")
	if unlock:
		_set_hud_dim(false)
		_lock(false)

func toggle_panel(panel: String) -> void:
	if current_panel == panel: close_panel()
	else: open_panel(panel, {})

func is_panel_open() -> bool:
	return current_panel != ""

func _set_hud_dim(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_hud_widgets, "modulate:a", 0.35 if on else 1.0, 0.15)

func _lock(on: bool) -> void:
	_locked = on
	if on:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			_prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if _prev_mouse != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = _prev_mouse
		_prev_mouse = Input.MOUSE_MODE_VISIBLE
	_apply_lock()

func _apply_lock() -> void:
	var me := Net.local_player()
	if me and me.has_method("set_input_locked"):
		me.set_input_locked(_locked or chat.typing)

func _on_chat_typing(active: bool) -> void:
	Events.ui_panel_toggled.emit("chat", active)
	if current_panel == "":
		_lock(active)

var _build_active := false

func _on_build_mode(active: bool) -> void:
	_build_active = active
	if active and current_panel != "":
		_close_current(true)
	hotbar.modulate.a = 0.5 if active else 1.0
	var hints := _hud_widgets.find_child("KeyHints", true, false)
	if hints: hints.visible = not active
	# Farm team draws its own build hint bar (FarmOverlay); add ours only if it is missing.
	if active and get_tree().root.find_child("FarmOverlay", true, false) == null:
		if _build_hint == null:
			_build_hint = PanelContainer.new()
			_build_hint.add_theme_stylebox_override("panel", UiStyle.hud_box(0.95, 18))
			var h := UiStyle.hbox(14)
			_build_hint.add_child(h)
			for k in [["Ctrl", "Aim"], ["LMB", "Place"], ["R", "Rotate"], ["Z", "Grid / Free"], ["RMB", "Pick up"], ["Esc", "Done"]]:
				h.add_child(UiStyle.key_cap(k[0], 15))
				h.add_child(UiStyle.label(k[1], 18, UiStyle.INK, "body"))
			_build_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
			_build_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
			_build_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_build_hint.offset_bottom = -150
			root.add_child(_build_hint)
		_build_hint.visible = true
	elif _build_hint:
		_build_hint.visible = false

# ------------------------------------------------------------------ input
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventJoypadButton): return
	if not e.is_pressed() or e.is_echo(): return
	if chat.typing:
		return
	if photo != null:
		if e is InputEventKey and photo.handle_key(e):
			get_viewport().set_input_as_handled()
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		if e is InputEventKey and e.keycode == KEY_ESCAPE:
			fo.release_focus()
		else:
			return
	if _has_dialog() or not _external.is_empty(): return
	var build_active := _build_mode_active()
	if e.is_action_pressed("pause") or (e is InputEventKey and e.keycode == KEY_ESCAPE):
		if current_panel != "": close_panel()
		elif build_active: return  # build mode handles its own Esc
		else: open_panel("pause", {})
		get_viewport().set_input_as_handled()
		return
	if current_panel == "" and not build_active:
		if e.is_action_pressed("photo_mode"):
			open_photo()
			get_viewport().set_input_as_handled()
			return
		if e.is_action_pressed("chat"):
			chat.open_input()
			get_viewport().set_input_as_handled()
			return
		for i in 9:
			if e.is_action_pressed("hotbar_%d" % (i + 1)):
				Inventory.select(i)
				get_viewport().set_input_as_handled()
				return
	if build_active: return
	if e.is_action_pressed("inventory"):
		toggle_panel("inventory")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("skills_menu"):
		toggle_panel("skills")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("build_mode"):
		toggle_panel("build")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("collection_journal"):
		toggle_panel("collection")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("world_map"):
		toggle_panel("map")
		get_viewport().set_input_as_handled()

func _on_any_panel_toggled(panel: String, open: bool) -> void:
	if panel == current_panel or PANELS.has(panel) or _extra_panels.has(panel) or panel == "chat": return
	if open: _external[panel] = true
	else: _external.erase(panel)

func _has_dialog() -> bool:
	for c in root.find_children("*", "Control", true, false):
		if c is UiDialog: return true
	return false

func _build_mode_active() -> bool:
	if _build_active: return true
	var f := UiBag.farm()
	return f != null and f.has_method("is_build_mode_active") and bool(f.is_build_mode_active())
