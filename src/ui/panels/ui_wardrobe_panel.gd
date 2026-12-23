class_name UiWardrobePanel
extends UiPanel
## WARDROBE (housing wardrobe furniture and the tailor; SPEC v18). The only place where clothing pieces are edited.
##   editor        the character editor in "wardrobe" mode (live preview + clothing tabs); "Wear this look" applies it
##   saved outfits MAX named slots: pick a slot, then Save current look / Rename / Delete / Wear.
## Saved outfits are worn from the character screen (Tab) anywhere. Storage: UiOutfits (character save, co-op synced
## through Player.set_appearance).

var _holder: VBoxContainer
var _editor: UiCharacterEditor
var _slot_btns: Array[Button] = []
var _selected := 0
var _name_edit: LineEdit
var _save_btn: Button
var _rename_btn: Button
var _delete_btn: Button
var _wear_btn: Button
var _status: Label

func _init() -> void:
	super()
	title = "Wardrobe"

func _ready() -> void:
	var view := get_viewport_rect().size
	window_size = Vector2(minf(view.x - 48.0, 1320.0), minf(view.y - 48.0, 820.0))
	super._ready()

func _build() -> void:
	_holder = win.body

func refresh() -> void:
	if _holder == null: return
	UiStyle.clear(_holder)
	_slot_btns.clear()
	_editor = UiCharacterEditor.new("wardrobe")
	_editor.name = "Editor"
	_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor.setup(String(GameState.profile.get("name", "")), UiOutfits.current_appearance())
	_editor.cancelled.connect(func(): close_requested.emit())
	_editor.confirmed.connect(_on_wear_look)
	_holder.add_child(_editor)
	_holder.add_child(_outfit_bar())
	var worn := UiOutfits.worn_index()
	_select(worn if worn >= 0 else _first_free())

# ------------------------------------------------------------------ saved outfits bar
func _outfit_bar() -> Control:
	var card := PanelContainer.new()
	card.name = "SavedOutfits"
	card.theme_type_variation = "CardPanel"
	var v := UiStyle.vbox(UiStyle.SP_2)
	card.add_child(v)
	var head := UiStyle.hbox(UiStyle.SP_2)
	v.add_child(head)
	head.add_child(UiStyle.label("Saved outfits", UiStyle.BODY, UiStyle.INK, "head"))
	_status = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	_status.name = "Status"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_status)
	# AD r76: the six slots get the full width; name + actions on their own line below
	var slots := HBoxContainer.new()
	slots.name = "Slots"
	slots.add_theme_constant_override("separation", UiStyle.SP_2)
	slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(slots)
	var row := UiStyle.hbox(UiStyle.SP_2)
	v.add_child(row)
	var group := ButtonGroup.new()
	for i in UiOutfits.MAX:
		var b := UiStyle.button("", "RowButton")
		b.name = "Slot_%d" % i
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 36)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", UiStyle.SMALL)
		b.pressed.connect(_select.bind(i))
		_slot_btns.append(b)
		slots.add_child(b)
	_name_edit = LineEdit.new()
	_name_edit.name = "OutfitName"
	_name_edit.placeholder_text = "Outfit name"
	_name_edit.max_length = UiOutfits.NAME_MAX
	_name_edit.custom_minimum_size = Vector2(220, 0)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(_t): _on_save())
	row.add_child(_name_edit)
	_save_btn = UiStyle.button("Save look", "")
	_save_btn.name = "SaveOutfit"
	_save_btn.tooltip_text = "Save the look in the preview into the selected slot"
	_save_btn.pressed.connect(_on_save)
	row.add_child(_save_btn)
	_rename_btn = UiStyle.button("Rename", "")
	_rename_btn.name = "Rename"
	_rename_btn.pressed.connect(_on_rename)
	row.add_child(_rename_btn)
	_delete_btn = UiStyle.button("Delete", "")
	_delete_btn.name = "Delete"
	_delete_btn.pressed.connect(_on_delete)
	row.add_child(_delete_btn)
	_wear_btn = UiStyle.button("Wear", "")
	_wear_btn.name = "WearOutfit"
	_wear_btn.pressed.connect(_on_wear_slot)
	row.add_child(_wear_btn)
	_redraw_slots()
	return card

func _first_free() -> int:
	for i in UiOutfits.MAX:
		if UiOutfits.is_empty(i): return i
	return 0

func _redraw_slots() -> void:
	for i in _slot_btns.size():
		var s := UiOutfits.get_slot(i)
		_slot_btns[i].text = String(s.get("name", "")) if not s.is_empty() else "Empty"
		_slot_btns[i].tooltip_text = ("\"%s\"" % _slot_btns[i].text) if not s.is_empty() else "Empty slot %d" % (i + 1)
		_slot_btns[i].set_pressed_no_signal(i == _selected)
	var empty := UiOutfits.is_empty(_selected)
	if _rename_btn: _rename_btn.disabled = empty
	if _delete_btn: _delete_btn.disabled = empty
	if _wear_btn: _wear_btn.disabled = empty
	if _save_btn: _save_btn.text = "Save look" if empty else "Overwrite"
	if _status:
		_status.text = "%d of %d slots used  ·  wear saved outfits anywhere from your character screen (Tab)" % [UiOutfits.count(), UiOutfits.MAX]

func _select(i: int) -> void:
	_selected = clampi(i, 0, UiOutfits.MAX - 1)
	var s := UiOutfits.get_slot(_selected)
	if _name_edit: _name_edit.text = String(s.get("name", "")) if not s.is_empty() else ""
	_redraw_slots()

func _look() -> Dictionary:
	if _editor and _editor.preview and _editor.preview.has_character_model():
		var a := _editor.preview.get_appearance()
		if not a.is_empty(): return a
	return _editor.appearance if _editor else {}

func _on_save() -> void:
	var nm := _name_edit.text if _name_edit else ""
	if nm.strip_edges() == "": nm = UiOutfits.default_name(_selected)
	var err := UiOutfits.save(_selected, nm, _look())
	if err != "":
		Events.toast.emit(err, "warn")
		return
	Events.toast.emit("Saved outfit \"%s\"" % UiOutfits.get_slot(_selected).name, "good")
	_select(_selected)

func _on_rename() -> void:
	var err := UiOutfits.rename(_selected, _name_edit.text if _name_edit else "")
	if err != "": Events.toast.emit(err, "warn")
	_select(_selected)

func _on_delete() -> void:
	if UiOutfits.is_empty(_selected): return
	var nm := String(UiOutfits.get_slot(_selected).name)
	var d := UiDialog.open(self, "Delete outfit?", "Delete the saved outfit \"%s\"? The clothes you are wearing stay on." % nm, [["Keep", ""], ["Delete", "DangerButton"]])
	var c: int = await d.chosen
	if c == 1:
		UiOutfits.delete(_selected)
		_select(_selected)

## "Wear" a saved slot: load it into the editor preview and put it on.
func _on_wear_slot() -> void:
	if UiOutfits.is_empty(_selected): return
	UiOutfits.wear(_selected)
	if _editor:
		_editor.setup(String(GameState.profile.get("name", "")), UiOutfits.current_appearance())
		_editor.refresh_tab()
	_redraw_slots()

## The editor's confirm button: wear the look in the preview (does not save it into a slot).
func _on_wear_look(_n: String, appearance: Dictionary) -> void:
	var me := Net.local_player()
	if me and me.has_method("set_appearance"):
		me.set_appearance(appearance)
	else:
		GameState.profile.appearance = appearance
	GameState.save_character()
	Events.toast.emit("Looking good!", "good")
	close_requested.emit()
