extends RefCounted
## Screenshot steps for the quest UI, using the live story data (Narrative) when present.
##   tools/godot.sh --shot /tmp/q_end.png 6 --script=res://tests/quests_shot_steps.gd --qout=/tmp/q
## Writes <qout>_newquest.png, _fanfare.png, _tracker.png, _journal_main.png, _journal_side.png,
## _journal_done.png, _ledger.png, _chapter.png

static func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.split("=", true, 1)[1]
	return d

static func snap(tree: SceneTree, path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[quests-shot] saved ", path)

static func wait(tree: SceneTree, s: float) -> void:
	await tree.create_timer(s).timeout

## Finish every open objective of a quest by simulation (markers may not exist yet).
static func _finish_objectives(q: QuestManager, qid: String) -> void:
	var qd := q.get_quest(qid)
	for i in qd.objectives.size():
		if not q.is_active(qid) or q.objective_done(qid, i): continue
		var o: Dictionary = qd.objectives[i]
		var need: int = o.count - int(q.progress_of(qid)[i])
		match String(o.type):
			"talk_to": q.npc_interact(o.target)
			"deliver":
				if ItemDB.has(o.target): Inventory.add(o.target, need)
				q.npc_interact(o.npc)
			_: q.report(o.type, o.target, need, {"from_pool": true, "room": true})

static func _clear_fx(q: QuestManager) -> void:
	if q.fx_layer:
		for c in q.fx_layer.get_children(): c.queue_free()

static func run(tree: SceneTree) -> void:
	var out := _arg("qout", "/tmp/quests")
	var q: QuestManager = tree.get_first_node_in_group("quests")
	if q == null:
		push_error("quests-shot: no Quests node")
		return
	var me := Net.local_player()
	var first := ""
	for id in q.active_ids():
		first = id
		break
	print("[quests-shot] data: ", q.db.source, " first active: ", first)
	# 1) the "New quest" card for the opening quest
	q._show_new_quest(q.get_quest(first), "")
	await wait(tree, 0.8)
	await snap(tree, out + "_newquest.png")
	_clear_fx(q)
	# 2) finish the opening quest -> fanfare with rewards
	_finish_objectives(q, first)
	var ti: String = q.get_quest(first).turn_in
	if q.is_active(first) and ti != "": q.npc_interact(ti)
	await wait(tree, 0.9)
	await snap(tree, out + "_fanfare.png")
	_clear_fx(q)
	# 3) take the next main quest and make some progress; tracker + waypoint beacon
	for id in q.db.order:
		if q.is_available(id) and q.get_quest(id).kind == "main":
			var g: String = q.get_quest(id).giver
			if g != "": q.npc_interact(g)
			break
	var cur := q.tracked_id()
	print("[quests-shot] tracking ", cur, " waypoint ", q.waypoint_position())
	var wp = q.waypoint_position()
	if me and wp is Vector3:
		var back := Vector3(wp.x, 0, wp.z) + Vector3(5, 0, 14)
		me.global_position = Vector3(back.x, me.global_position.y + 0.3, back.z)
		if me.has_method("face_towards"): me.face_towards(wp)
	await wait(tree, 0.5)
	_clear_fx(q)
	await wait(tree, 1.5)
	await snap(tree, out + "_tracker.png")
	# 4) journal tabs (+ a pretend co-op friend)
	q.coop[99] = {"name": "Willow", "chapter": 2, "chapter_title": q.db.chapter_info(2).title, "done": 1,
		"total": q.chapter_progress(2).y, "quest_title": "", "finished": false}
	q.coop_changed.emit()
	q.open_journal({"tab": "main", "quest": cur})
	await wait(tree, 0.9)
	await snap(tree, out + "_journal_main.png")
	q.close_journal()
	q.open_journal({"tab": "side"})
	await wait(tree, 0.7)
	await snap(tree, out + "_journal_side.png")
	q.close_journal()
	q.open_journal({"tab": "done"})
	await wait(tree, 0.7)
	await snap(tree, out + "_journal_done.png")
	q.close_journal()
	# 5) the Hearthlight Ledger with some baskets filled
	var bun: QuestBundles = q.bundles
	if bun and bun.is_group_unlocked("g1"):
		for it in [["carrot", 5], ["wheat", 2], ["minnow", 3], ["mushroom", 3]]:
			Inventory.add(it[0], it[1])
		bun.donate_all("b1_furrows")
		bun.donate_all("b1_ripples")
		Inventory.add("fiber", 10); Inventory.add("wild_berries", 5); Inventory.add("sweet_herb", 3)
		bun.donate_all("b1_hedgerow")
		_clear_fx(q)
		Inventory.add("potato", 5)
	q.open_ledger({"group": "g1"})
	await wait(tree, 0.9)
	await snap(tree, out + "_ledger.png")
	var hud = q._hud
	if hud and hud.has_method("close_panel"): hud.close_panel()
	# 6) chapter title card
	q._show_chapter_banner(2, q.db.chapter_info(2).title)
	await wait(tree, 0.9)
	await snap(tree, out + "_chapter.png")
	_clear_fx(q)
