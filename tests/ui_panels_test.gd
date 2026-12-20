extends RefCounted
## UI team: headless logic test for the storage, plot permissions, display and collection panels, the bundle
## badge helpers and the sell confirm, against the real Farm (isolated harness).
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_panels_test.gd

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[ui_test] PASS ", what)
	else:
		fails += 1
		print("[ui_test] FAIL ", what)

## Minimal stand-in for Quests/Bundles (group "bundles").
class FakeBundles extends Node:
	signal bundles_changed
	var need := {"minnow": true}
	func is_item_needed(id: String) -> bool: return need.has(id)
	func slots_needing(id: String) -> Array: return [{"bundle": "b1", "slot": 0, "need": 1}] if need.has(id) else []
	func get_bundle(_id: String) -> Dictionary: return {"name": "First Furrows"}

static func find_buttons(root: Node, text: String) -> Array:
	var out := []
	for b in root.find_children("*", "BaseButton", true, false):
		if b is Button and String(b.text).begins_with(text): out.append(b)
	return out

static func open(host: Control, script: String, data: Dictionary) -> UiPanel:
	var p: UiPanel = load(script).new()
	host.add_child(p)
	p.open(data)
	return p

static func run(tree: SceneTree) -> void:
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	for it in [{"id": "log", "name": "Log"}, {"id": "plank", "name": "Plank"}, {"id": "stone", "name": "Stone"},
			{"id": "fiber", "name": "Fiber"}, {"id": "copper_bar", "name": "Copper Bar"}, {"id": "crystal", "name": "Crystal"},
			{"id": "minnow", "name": "Minnow", "category": "fish", "sell": 5}, {"id": "carp", "name": "Carp", "category": "fish", "sell": 9, "rarity": "rare"},
			{"id": "garnet", "name": "Garnet", "category": "gem", "sell": 40}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	Skills.add_xp("building", 300000)
	Inventory.clear()
	for k in ["log", "plank", "stone", "fiber", "copper_bar", "crystal"]: Inventory.add(k, 99)
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var host := Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.theme = load("res://src/ui/theme/hearthvale_theme.tres")
	layer.add_child(host)
	var pid := 1
	var c: Vector3 = Layout.plot_center(pid)
	farm.claim_plot(pid)
	await tree.process_frame
	farm._test_names = {2: "Bea", 3: "Cal"}

	# ---------------------------------------------------------------- storage panel
	var sp: UiChestPanel = open(host, "res://src/ui/panels/ui_chest_panel.gd", {"chest_uid": "none"})
	await tree.process_frame
	check(sp._note.text.contains("Place a chest"), "storage: no chest → 'place a chest' note")
	farm.place_building(pid, "chest", c + Vector3(-12, 0, 6), 0, true)
	await tree.process_frame
	await tree.process_frame
	check(farm.storage_capacity() == 40, "chest placed (40 slots)")
	sp.refresh()
	check(sp._cap_label.text.begins_with("0 / 40"), "storage: capacity label 0 / 40 (got '%s')" % sp._cap_label.text)
	var slot := -1
	for i in Inventory.SIZE:
		if Inventory.slots[i].get("id", "") == "plank": slot = i
	sp._put(slot, -1)
	await tree.process_frame
	await tree.process_frame
	var shown := []
	for s in sp._grid.get_children():
		if (s as UiSlot).item_id != "": shown.append((s as UiSlot).item_id)
	check(shown == ["plank"], "QA blocker: deposit shows up in the panel without any other bag change (got %s)" % str(shown))
	check(sp._cap_label.text.begins_with("1 / 40"), "storage: capacity label follows deposits")
	Inventory.add("minnow", 3)
	for i in Inventory.SIZE:
		if Inventory.slots[i].get("id", "") == "minnow": slot = i
	sp._put(slot, 2)
	await tree.process_frame
	await tree.process_frame
	sp._query = "minn"
	sp._refresh_pool()
	shown.clear()
	for s in sp._grid.get_children():
		if (s as UiSlot).item_id != "": shown.append([(s as UiSlot).item_id, (s as UiSlot).qty])
	check(shown == [["minnow", 2]], "storage: search filters the pool (got %s)" % str(shown))
	sp._query = ""
	sp._cat = "fish"
	sp._refresh_pool()
	check((sp._grid.get_child(0) as UiSlot).item_id == "minnow" and (sp._grid.get_child(1) as UiSlot).item_id == "", "storage: category filter")
	sp._cat = ""
	sp._sort = "qty"
	sp._refresh_pool()
	check((sp._grid.get_child(0) as UiSlot).item_id == "plank", "storage: sort by amount")
	check(sp._cat_box.item_count == 3, "storage: filter lists only stored categories (+All)")
	sp._take("minnow", 1)
	await tree.process_frame
	await tree.process_frame
	var left := 0
	for e in farm.get_storage():
		if e.id == "minnow": left = e.qty
	check(left == 1, "storage: right-click style take of one")
	sp.queue_free()

	# ---------------------------------------------------------------- plot permissions panel
	farm.apply_preset(pid, "Bea", "friend")
	farm.set_perm(pid, "Cal", "farm", false)
	await tree.process_frame
	var pp: UiPlotPermsPanel = open(host, "res://src/ui/panels/ui_plot_perms_panel.gd", {"plot_id": pid})
	await tree.process_frame
	check(pp._list.get_child_count() == 2, "perms: lists known visitors (got %d)" % pp._list.get_child_count())
	check(find_buttons(pp._default_box, "").size() == 4, "perms: four default presets")
	var boxes := pp._list.get_child(0).find_children("*", "CheckBox", true, false)
	check(boxes.size() == 6, "perms: six per-visitor toggles (farm/place/move/remove/build/stations)")
	# click Co-owner for the first listed visitor
	var first_name := String(farm.known_visitors(pid)[0])
	(find_buttons(pp._list.get_child(0), "Co-owner")[0] as Button).pressed.emit()
	await tree.process_frame
	await tree.process_frame
	check(FarmPerms.preset_of(farm.perms_for(pid, first_name)) == "coowner" and farm.can(pid, first_name, "build"), "perms: preset button reaches Farm (host-enforced)")
	boxes = pp._list.get_child(0).find_children("*", "CheckBox", true, false)
	(boxes[4] as CheckBox).button_pressed = false     # build
	await tree.process_frame
	await tree.process_frame
	check(not farm.can(pid, first_name, "build") and farm.can(pid, first_name, "remove"), "perms: single toggle reaches Farm")
	(find_buttons(pp._default_box, "Visitor")[0] as Button).pressed.emit()
	await tree.process_frame
	await tree.process_frame
	check(FarmPerms.preset_of(farm.perms_for(pid, "_default")) == "visitor" and not farm.can(pid, "Zed", "farm"), "perms: default for new visitors")
	pp._view = "log"
	pp.refresh()
	check(pp._list.get_child_count() >= 1, "perms: activity log view builds")
	pp.queue_free()

	# ---------------------------------------------------------------- display panel
	farm.place_building(pid, "aquarium", c + Vector3(-6, 0, 12), 0, true)
	await tree.process_frame
	await tree.process_frame
	var aq := ""
	for u in farm.plot_data(pid).buildings:
		if String(farm.plot_data(pid).buildings[u].id) == "aquarium": aq = u
	check(aq != "", "aquarium placed")
	Inventory.add("carp", 2)
	var dp: UiDisplayPanel = open(host, "res://src/ui/panels/ui_display_panel.gd", {"uid": aq, "plot_id": pid, "kind": "fish", "types": 24, "owner": farm.my_name(), "can_edit": true})
	await tree.process_frame
	var offered := []
	for s in dp._bag.get_children():
		if s is UiSlot: offered.append((s as UiSlot).item_id)
	offered.sort()
	check(offered == ["carp", "minnow"], "display: only fitting bag items offered (got %s)" % str(offered))
	for s in dp._bag.get_children():
		if s is UiSlot and (s as UiSlot).item_id == "carp": (s as UiSlot).clicked.emit(s, MOUSE_BUTTON_LEFT)
	await tree.process_frame
	await tree.process_frame
	check(farm.get_display(aq).size() == 1 and String(farm.get_display(aq)[0].id) == "carp", "display: click puts the item on show")
	var on_show := 0
	for s in dp._shown.get_children():
		if s is UiSlot: on_show += 1
	check(on_show == 1 and dp._count.text.begins_with("1 / 24"), "display: panel refreshes on display_changed")
	dp.queue_free()

	# ---------------------------------------------------------------- bundle badge + sell confirm
	check(not UiItemIcon.bundle_needed("minnow"), "badge: off without a Bundles node")
	var fb := FakeBundles.new()
	fb.add_to_group("bundles")
	tree.root.add_child(fb)
	check(UiItemIcon.bundle_needed("minnow") and not UiItemIcon.bundle_needed("plank"), "badge: on for needed items only")
	check(UiItemIcon.bundle_names("minnow") == PackedStringArray(["First Furrows"]), "badge: bundle name for tooltip/confirm")
	var ic := UiItemIcon.new("minnow")
	host.add_child(ic)
	await tree.process_frame
	check(ic._bundles_hooked == fb, "badge: icons redraw on bundles_changed")
	fb.need.clear()
	fb.bundles_changed.emit()
	check(not UiItemIcon.bundle_needed("minnow"), "badge: disappears once the slot is filled")
	ic.queue_free()
	fb.need["minnow"] = true
	if UiGp.sell_price("minnow") > 0:
		var shop: UiPanel = open(host, "res://src/ui/panels/ui_shop_panel.gd", {"tab": "sell"})
		await tree.process_frame
		var ms := -1
		for i in Inventory.SIZE:
			if Inventory.slots[i].get("id", "") == "minnow": ms = i
		var before := int(Inventory.slots[ms].qty)
		shop._select_sell(ms)
		shop._do_action()
		await tree.process_frame
		var dlg: UiDialog = null
		for d in shop.find_children("*", "Control", true, false):
			if d is UiDialog: dlg = d
		check(dlg != null and int(Inventory.slots[ms].get("qty", 0)) == before, "sell: needed item asks first, nothing sold yet")
		if dlg:
			dlg._choose(1)
			await tree.process_frame
			check(int(Inventory.slots[ms].get("qty", 0)) == before, "sell: 'Keep it' sells nothing")
		shop._do_action()
		await tree.process_frame
		for d in shop.find_children("*", "Control", true, false):
			if d is UiDialog: d._choose(0)
		await tree.process_frame
		await tree.process_frame
		check(int(Inventory.slots[ms].get("qty", 0)) < before, "sell: 'Sell anyway' sells")
		shop.queue_free()
	else:
		print("[ui_test] SKIP sell confirm (no shop price for the test item)")
	fb.queue_free()

	# ---------------------------------------------------------------- collection journal
	GameState.profile.erase("collection")
	check(UiCollection.record("garnet", 1) and not UiCollection.record("garnet", 2), "collection: first find reported once")
	check(not UiCollection.record("plank", 5), "collection: materials aren't collectables")
	check(int(UiCollection.data().garnet.n) == 3, "collection: totals add up")
	var pr := UiCollection.progress("gem")
	check(pr.found == 1 and pr.total >= 1, "collection: progress per category")
	var cp: UiCollectionPanel = open(host, "res://src/ui/panels/ui_collection_panel.gd", {})
	await tree.process_frame
	cp._cat = "gem"
	cp.refresh()
	check(cp._grid.get_child_count() == pr.total and cp._total_label.text.contains("%"), "collection: panel lists the category with a completion %")
	cp.queue_free()
	var ctl: UiPanel = open(host, "res://src/ui/panels/ui_controls_panel.gd", {})
	await tree.process_frame
	var has_z := false
	for l in ctl.find_children("*", "Label", true, false):
		if String((l as Label).text).contains("Free placement"): has_z = true
	check(has_z, "controls sheet: Z free placement listed")
	ctl.queue_free()
	await tree.process_frame
	print("[ui_test] pass=%d fail=%d" % [passes, fails])
