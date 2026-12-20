extends RefCounted
## UI team: REAL mouse-event test (playtest P11). Opens every HUD panel and
##  1. hit-tests every visible, enabled button: a mouse-motion event at its centre must hover that button
##     (catches controls stacked on top that swallow clicks),
##  2. clicks the window's X with press + release events and expects the panel to close,
##  3. checks the creator/wardrobe preview holds a still pose (P3/P17).
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_click_test.gd

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[ui_click] PASS ", what)
	else:
		fails += 1
		print("[ui_click] FAIL ", what)

static func move_to(root: Window, pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	root.push_input(m, true)

static func click_at(root: Window, pos: Vector2) -> void:
	move_to(root, pos)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = pos
		b.global_position = pos
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(b, true)

## Centre of the part of `c` that is really on screen (inside the viewport and every clipping ancestor), or INF.
static func visible_centre(c: Control, view: Rect2) -> Vector2:
	var r := c.get_global_rect().intersection(view)
	var n: Node = c.get_parent()
	while n != null:
		if n is Control and ((n as Control).clip_contents or n is ScrollContainer):
			r = r.intersection((n as Control).get_global_rect())
		n = n.get_parent()
	if r.size.x < 6.0 or r.size.y < 6.0: return Vector2.INF
	return r.get_center()

static func audit_buttons(root: Window, panel: Control, name: String) -> void:
	var view := root.get_visible_rect()
	if view.size.x < 100.0: view = Rect2(Vector2.ZERO, Vector2(1600, 900))
	var total := 0
	var seen := 0
	var bad := []
	for b in panel.find_children("*", "BaseButton", true, false):
		var btn := b as BaseButton
		if not btn.is_visible_in_tree() or btn.disabled or btn.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		seen += 1
		var c := visible_centre(btn, view)
		if c == Vector2.INF: continue
		total += 1
		move_to(root, c)
		var over := root.gui_get_hovered_control()
		if over == null or not (over == btn or btn.is_ancestor_of(over)):
			var label := String(btn.text) if btn is Button and String(btn.text) != "" else String(btn.name)
			bad.append("%s (blocked by %s)" % [label, str(over.get_path()) if over else "nothing hovered"])
	check(bad.is_empty() and total > 0, "%s: all %d on-screen buttons take the mouse (%d enabled in the panel, view %s)%s" % [name, total, seen, str(view.size), "" if bad.is_empty() else " -> " + ", ".join(bad.slice(0, 6))])

static func run(tree: SceneTree) -> void:
	var root := tree.root
	var farm: Node = load("res://tests/farm_logic.gd").ensure_farm(tree)
	farm.claim_plot(1)
	Inventory.add_coins(500)
	for k in ["log", "plank", "stone"]:
		if ItemDB.has(k): Inventory.add(k, 20)
	UiSettings.set_value("ui", "seen_controls", true, false)
	var wr: Node = root.get_node("Main/WorldRoot")
	var hud: Node = wr.get_node_or_null("HUD")
	if hud == null:
		hud = load("res://src/ui/hud.gd").new()
		hud.name = "HUD"
		wr.add_child(hud)
	for i in 10: await tree.process_frame

	var panels := {"inventory": {}, "skills": {}, "shop": {}, "crafting": {"station": "workbench"}, "build": {}, "chest": {"chest_uid": "none"},
		"notice": {"text": "Hello", "title": "Notice Board"}, "pause": {}, "controls": {}, "plot_permissions": {"plot_id": 1},
		"display": {"uid": "none", "kind": "fish", "types": 24}, "collection": {}, "visiting_board": {}, "friends": {}, "wardrobe": {}}
	for extra in hud._extra_panels: panels[extra] = {}
	# friends list (v12)
	var Friends = load("res://src/ui/ui_friends.gd")
	GameState.profile["friends"] = []
	check(Friends.add("Bramble") == "" and Friends.add("Bramble") != "" and Friends.add("") != "", "friends: add by name, no duplicates or blanks")
	check(Friends.add(String(GameState.profile.name)) != "", "friends: can't add yourself")
	Friends.add("Alder")
	check(Friends.list() == ["Alder", "Bramble"], "friends: sorted list saved on the character")
	Friends.remove("Alder")
	check(Friends.list() == ["Bramble"], "friends: remove")
	for pname in panels:
		hud.open_panel(pname, panels[pname])
		await tree.create_timer(0.6).timeout
		if hud.current_panel == "":
			check(false, "%s: opens" % pname)
			continue
		var p: UiPanel = hud._panels.get(hud.current_panel)
		audit_buttons(root, p, pname)
		if pname == "wardrobe": await preview_still(tree, p)
		var x: Button = p.win.close_button()
		check(x != null and x.is_visible_in_tree(), "%s: has an X" % pname)
		if x:
			click_at(root, x.get_global_rect().get_center())
			await tree.process_frame
			await tree.process_frame
			check(hud.current_panel == "", "%s: clicking the X closes it" % pname)
		if hud.current_panel != "": hud.close_panel()
		await tree.process_frame

	# the same window class outside the panel manager (main menu screens, other teams' windows)
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var w := UiWindow.new("Standalone", true, Vector2(500, 300))
	w.position = Vector2(200, 150)
	layer.add_child(w)
	var got := [false]
	w.close_requested.connect(func(): got[0] = true)
	await tree.process_frame
	await tree.process_frame
	click_at(root, w.close_button().get_global_rect().get_center())
	await tree.process_frame
	check(got[0], "UiWindow: X emits close_requested from a real click (centre)")
	got[0] = false
	click_at(root, w.close_button().get_global_rect().position + Vector2(23, 40))
	await tree.process_frame
	check(got[0], "UiWindow: X works on the part that overlaps the card")
	layer.queue_free()
	print("[ui_click] pass=%d fail=%d" % [passes, fails])

static func preview_still(tree: SceneTree, panel: Control) -> void:
	var prev: UiCharacterPreview = null
	for c in panel.find_children("*", "Control", true, false):
		if c is UiCharacterPreview: prev = c
	if prev == null or prev.model == null:
		print("[ui_click] SKIP preview stillness (no preview model)")
		return
	await tree.create_timer(0.8).timeout
	var sk: Skeleton3D = null
	for s in prev.model.find_children("*", "Skeleton3D", true, false): sk = s
	if sk == null:
		print("[ui_click] SKIP preview stillness (no skeleton)")
		return
	var bones := []
	for i in sk.get_bone_count():
		var bn := sk.get_bone_name(i).to_lower()
		if bn in ["head", "hips", "chest", "spine", "hand.l", "lefthand", "handslot.l"] or bones.size() < 1: bones.append(i)
	var first := {}
	var worst := 0.0
	for f in 45:
		await tree.process_frame
		for i in bones:
			var o: Vector3 = (sk.global_transform * sk.get_bone_global_pose(i)).origin
			if not first.has(i): first[i] = o
			worst = maxf(worst, o.distance_to(first[i]))
	check(worst < 0.0005, "preview: character holds still (max bone travel %.5f m over 45 frames, %d bones)" % [worst, bones.size()])
