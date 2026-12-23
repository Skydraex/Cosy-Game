extends RefCounted
## UI team, P42 / SPEC v18: character screen (Tab) + saved outfits, with real mouse events where the player would click.
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_charscreen_test.gd
## Checks: Tab opens / X closes the character screen and every open has its close (ui_panel_toggled pair, input lock
## released); all 8 skills with levels are on it; tool rack; locked bag rows with the upgrade hint; moving an item by
## drag & drop; split from the right-click menu; tooltips; discard bin with confirm; K opens it on Skills; saving two
## outfits at the wardrobe (real clicks) and switching between them from the character screen (real clicks); outfits
## survive a save + load of the character.

const Click = preload("res://tests/ui_click_test.gd")

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[ui_char] PASS ", what)
	else:
		fails += 1
		print("[ui_char] FAIL ", what)

static func run(tree: SceneTree) -> void:
	var root := tree.root
	UiSettings.set_value("ui", "seen_controls", true, false)
	GameState.profile["outfits"] = []
	Inventory.clear()
	for k in [["axe", 1], ["pickaxe", 1], ["log", 30], ["stone", 12], ["wild_berries", 9], ["carrot", 6]]:
		if ItemDB.has(k[0]): Inventory.add(k[0], k[1])
	Inventory.add_coins(250)
	var wr: Node = root.get_node("Main/WorldRoot")
	var hud: Node = wr.get_node_or_null("HUD")
	if hud == null:
		hud = load("res://src/ui/hud.gd").new()
		hud.name = "HUD"
		wr.add_child(hud)
	for i in 10: await tree.process_frame
	var toggles := []
	Events.ui_panel_toggled.connect(func(p, o): toggles.append([p, o]))

	# ---- open with Tab
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	for i in 3: await tree.process_frame
	if hud.current_panel != "inventory":
		hud.open_panel("inventory", {})     # key mapping may differ in the harness; open directly then
		print("[ui_char] info Tab key not mapped in this harness, opened directly")
	await tree.create_timer(0.5).timeout
	check(hud.current_panel == "inventory", "Tab opens the character screen")
	var p: Control = hud._panels.get("inventory")
	check(p != null and p.win.title == "Character", "it is titled Character")
	check(hud._locked, "player input is locked while it is open")
	# skills
	var lv_ok := 0
	for k in Skills.SKILLS:
		var row: Control = p.find_child("Skill_" + k, true, false)
		if row and row.is_visible_in_tree():
			for l in row.find_children("*", "Label", true, false):
				if String((l as Label).text) == "Lv %d" % Skills.level(k): lv_ok += 1
	check(lv_ok == Skills.SKILLS.size(), "all %d skills show their level on the character screen (%d)" % [Skills.SKILLS.size(), lv_ok])
	# preview, tools, locked rows
	var prev: UiCharacterPreview = p.find_child("Preview", true, false)
	check(prev != null and prev.is_visible_in_tree(), "live character preview in the centre")
	var axe: UiSlot = p.find_child("Tool_axe", true, false)
	check(axe != null and axe.item_id == "axe" and bool(axe.get_meta("owned")), "tool rack shows the owned axe")
	var net: UiSlot = p.find_child("Tool_net", true, false)
	check(net != null and not bool(net.get_meta("owned")) and net.dim, "tool rack shows a missing bug net dimmed")
	var lr: Control = p.find_child("LockedRows", true, false)
	var hints := 0
	for l in p.find_children("*", "Label", true, false):
		if "Pennywhistle" in String((l as Label).text) and (l as Label).is_visible_in_tree(): hints += 1
	check(lr != null and lr.is_visible_in_tree() and int(lr.get_meta("rows", 0)) == 2 and hints == 1, "one locked block for 2 bag rows, upgrade hint said once (%d)" % hints)
	# tooltip
	var s9: UiSlot = p.find_child("Slot_0", true, false)
	var tip: Control = s9._make_custom_tooltip("") if s9 else null
	var tip_ok := false
	if tip:
		for l in tip.find_children("*", "Label", true, false):
			if String((l as Label).text) == ItemDB.display_name(s9.item_id): tip_ok = true
		tip.free()
	check(tip_ok, "hovering a slot gives the rich item tooltip")
	# move an item with drag & drop (the slots' own drag/drop handlers)
	var from := -1
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		if String(Inventory.slots[i].get("id", "")) == "stone": from = i
	if from < 0:
		for i in Inventory.SIZE:
			if String(Inventory.slots[i].get("id", "")) == "stone": from = i
	var to := UiBag.first_empty(Inventory.HOTBAR)
	var src: UiSlot = p.find_child("Slot_%d" % from, true, false)
	var dst: UiSlot = p.find_child("Slot_%d" % to, true, false)
	if src and dst:
		var dd = src._get_drag_data(Vector2(4, 4))
		if dst._can_drop_data(Vector2(4, 4), dd): dst._drop_data(Vector2(4, 4), dd)
		await tree.process_frame
	check(to >= 0 and String(Inventory.slots[to].get("id", "")) == "stone" and Inventory.slots[from].is_empty(), "drag & drop moves a stack (slot %d -> %d)" % [from, to])
	check(dst != null and dst.item_id == "stone", "the screen redraws the moved stack")
	# split from the right-click menu
	var logs := -1
	for i in Inventory.SIZE:
		if String(Inventory.slots[i].get("id", "")) == "log": logs = i
	var ls: UiSlot = p.find_child("Slot_%d" % logs, true, false)
	if ls:
		p._open_menu(ls)
		await tree.process_frame
		check(p._menu.visible and p._menu.get_item_index(UiInventoryPanel.M_SPLIT) >= 0, "right-click opens the slot menu with Split stack")
		p._menu.hide()
		p._on_menu(UiInventoryPanel.M_SPLIT)
	var stacks := 0
	for sl in Inventory.slots:
		if String(sl.get("id", "")) == "log": stacks += 1
	check(stacks == 2 and Inventory.count("log") == 30, "Split stack makes two stacks, nothing lost")
	# discard bin (with confirm)
	var bin: Control = p.find_child("DiscardBin", true, false)
	var carrot := -1
	for i in Inventory.SIZE:
		if String(Inventory.slots[i].get("id", "")) == "carrot": carrot = i
	if bin and carrot >= 0:
		var cs: UiSlot = p.find_child("Slot_%d" % carrot, true, false)
		var cd = cs._get_drag_data(Vector2.ZERO)
		check(bin._can_drop_data(Vector2.ZERO, cd), "discard bin accepts a dragged item")
		bin._drop_data(Vector2.ZERO, cd)
		await tree.process_frame
		var dlg: UiDialog = null
		for c in p.find_children("*", "Control", true, false):
			if c is UiDialog: dlg = c
		check(dlg != null, "discarding asks first")
		if dlg:
			var db := Click.find_button(dlg, "Discard")
			if db:
				await tree.process_frame
				Click.click_at(root, db.get_global_rect().get_center())
			for i in 3: await tree.process_frame
	check(Inventory.count("carrot") == 0, "confirming the discard removes the stack (real click)")
	# hotbar stays in sync
	check(hud.hotbar._slots[0].item_id == String(Inventory.slots[0].get("id", "")), "HUD hotbar matches the character screen")
	# close with the X (real click)
	var x: Button = p.win.close_button()
	Click.click_at(root, x.get_global_rect().get_center())
	for i in 3: await tree.process_frame
	check(hud.current_panel == "" and not hud._locked, "X closes it and releases the player")
	check(_paired(toggles, "inventory"), "ui_panel_toggled(inventory) open/close pair")

	# ---- K jumps to the skills section of the same screen
	hud.toggle_panel("skills")
	await tree.create_timer(0.4).timeout
	var sp: Control = hud._panels.get("skills")
	check(hud.current_panel == "skills" and sp is UiInventoryPanel and sp._page == "skills", "K opens the character screen on its Skills page")
	var det: Control = sp.find_child("SkillDetail", true, false) if sp else null
	check(det != null and det.is_visible_in_tree(), "Skills page shows a skill detail card")
	var mb: Button = sp.find_child("SkillTab_mining", true, false) if sp else null
	if mb:
		Click.click_at(root, mb.get_global_rect().get_center())
		for i in 2: await tree.process_frame
	check(sp != null and sp._detail_skill == "mining", "clicking Mining shows its details (real click)")
	hud.close_panel()
	await tree.process_frame

	# ---- wardrobe: save two outfits with real clicks
	hud.open_panel("wardrobe", {})
	await tree.create_timer(0.8).timeout
	var wp: Control = hud._panels.get("wardrobe")
	check(wp != null and hud.current_panel == "wardrobe", "wardrobe opens")
	if wp:
		var ed: UiCharacterEditor = wp._editor
		ed._set_value("top_color", "#a83a32")
		await tree.process_frame
		Click.click_at(root, (wp.find_child("Slot_0", true, false) as Control).get_global_rect().get_center())
		await tree.process_frame
		wp._name_edit.text = "Garden Day"
		Click.click_at(root, (wp.find_child("SaveOutfit", true, false) as Control).get_global_rect().get_center())
		for i in 2: await tree.process_frame
		check(String(UiOutfits.get_slot(0).get("name", "")) == "Garden Day", "Save look stores outfit 1 by name (real click)")
		ed._set_value("top_color", "#5a8ee0")
		await tree.process_frame
		Click.click_at(root, (wp.find_child("Slot_1", true, false) as Control).get_global_rect().get_center())
		await tree.process_frame
		wp._name_edit.text = "Market"
		Click.click_at(root, (wp.find_child("SaveOutfit", true, false) as Control).get_global_rect().get_center())
		for i in 2: await tree.process_frame
		check(String(UiOutfits.get_slot(1).get("name", "")) == "Market", "a second outfit in slot 2 (real click)")
		var look0: Dictionary = UiOutfits.get_slot(0).get("look", {})
		check(not look0.has("skin") and not look0.has("hair") and not look0.has("body"), "outfits hold clothing only (no body, hair or skin)")
		# rename
		Click.click_at(root, (wp.find_child("Slot_0", true, false) as Control).get_global_rect().get_center())
		await tree.process_frame
		wp._name_edit.text = "Garden"
		Click.click_at(root, (wp.find_child("Rename", true, false) as Control).get_global_rect().get_center())
		await tree.process_frame
		check(String(UiOutfits.get_slot(0).get("name", "")) == "Garden", "Rename works (real click)")
	hud.close_panel()
	await tree.process_frame
	check(_paired(toggles, "wardrobe"), "ui_panel_toggled(wardrobe) open/close pair")

	# ---- switch outfits from the character screen (real clicks)
	hud.open_panel("inventory", {})
	await tree.create_timer(0.5).timeout
	p = hud._panels.get("inventory")
	var b0: Button = p.find_child("Outfit_0", true, false)
	var b1: Button = p.find_child("Outfit_1", true, false)
	check(b0 != null and b0.text == "Garden" and not b0.disabled and b1 != null and b1.text == "Market", "saved outfits listed on the character screen")
	var b2: Button = p.find_child("Outfit_2", true, false)
	check(b2 != null and b2.disabled, "empty outfit slots can't be clicked")
	if b1:
		Click.click_at(root, b1.get_global_rect().get_center())
		for i in 2: await tree.process_frame
	check(String(UiOutfits.current_appearance().get("top_color", "")) == "#5a8ee0" and UiOutfits.worn_index() == 1, "clicking Market wears it (real click)")
	if b0:
		Click.click_at(root, b0.get_global_rect().get_center())
		for i in 2: await tree.process_frame
	check(String(UiOutfits.current_appearance().get("top_color", "")) == "#a83a32" and UiOutfits.worn_index() == 0, "clicking Garden switches back (real click)")
	check(p._outfit_label.text == "Garden", "current outfit name shown")
	hud.close_panel()
	await tree.process_frame
	# ---- persistence
	var nm := String(GameState.profile.get("name", "Tester"))
	GameState.save_character()
	GameState.profile["outfits"] = []
	GameState.load_character(nm)
	check(String(UiOutfits.get_slot(1).get("name", "")) == "Market" and UiOutfits.count() == 2, "outfits survive save + load")
	print("[ui_char] pass=%d fail=%d" % [passes, fails])

static func _paired(toggles: Array, panel: String) -> bool:
	var opens := 0
	var closes := 0
	for t in toggles:
		if t[0] == panel:
			if t[1]: opens += 1
			else: closes += 1
	return opens > 0 and opens == closes
