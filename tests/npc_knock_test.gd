extends Node
## NPC: villagers who are indoors / asleep must still be reachable for talk_to quest steps (QA major).
##   tools/godot.sh --headless res://tests/npc_knock_test.tscn
## Night: every hidden villager shows "[E] Knock for <name>" through the player's REAL interaction scan, answers the door
## while talking, the quest talk_to step ticks, and the villager goes back in afterwards. Day: normal "Talk to".

var fails := 0
var checks := 0
var me: Node3D
var npcs: Node

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[npc-knock] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _stand_by(v: Node3D) -> void:
	var w := get_tree().root.get_node_or_null("Main/WorldRoot/World")
	var p: Vector3 = v.global_position + Vector3(1.2, 0, 0)
	if w and w.has_method("height_at"): p.y = maxf(p.y, w.height_at(p.x, p.z))
	me.global_position = p + Vector3(0, 0.3, 0)
	if "velocity" in me: me.velocity = Vector3.ZERO
	if me.has_method("face_towards"): me.face_towards(v.global_position)

func _close_dialogue() -> void:
	for i in 12:
		if not npcs.is_dialogue_open(): break
		npcs._box_result.emit(-1)
		await wait(0.25)
	if npcs.is_dialogue_open(): npcs._box_result.emit(-2)
	await wait(0.6)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "KnockTester", "appearance": {}}
	Inventory.clear()
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "NpcKnockTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	npcs = get_tree().root.get_node_or_null("Main/WorldRoot/NPCs")
	var q: Node = get_tree().get_first_node_in_group("quests")
	ok(me != null and npcs != null and q != null, "world booted with NPCs + Quests")
	if me == null or npcs == null or q == null: return _finish()
	await wait(1.0)

	# ---------------------------------------------------------------- night: everyone is indoors
	GameState.set_time(GameState.day(), 2 * 60)
	npcs.resync()
	await wait(2.0)
	var ids: Array = npcs.npc_ids()
	var hidden: Array = ids.filter(func(i): return npcs.get_npc(i).net_hidden)
	ok(hidden.size() >= 5, "at 2 am most villagers are indoors (%d of %d hidden)" % [hidden.size(), ids.size()])
	var no_prompt: Array = []
	for id in hidden:
		var v: Node3D = npcs.get_npc(id)
		_stand_by(v)
		await wait(0.5)
		var f: Node = me.get_focus()
		if f == v: continue
		# a housemate at the same door may take the prompt, but then a quest marker must hand it to this villager
		if f != null and f.is_in_group("npc") and f.global_position.distance_to(v.global_position) < 3.0:
			npcs.set_quest_marker(id, "available")
			await wait(0.5)
			if me.get_focus() != v: no_prompt.append(id)
			else: print("[npc-knock] info: %s shares a door with %s; the quest marker gives %s the prompt" % [id, f.id, id])
			npcs.set_quest_marker(id, "")
		else:
			no_prompt.append(id)
	ok(no_prompt.is_empty(), "every hidden villager can be knocked for at their door (missing: %s)" % [no_prompt])

	# the first main quest: visit the shrine, then talk to Orrin (who is asleep)
	q.report("visit", "hearth_shrine")
	var giver := "orrin" if "orrin" in ids else String(ids[0])
	var v: Node3D = npcs.get_npc(giver)
	ok(v.net_hidden, "%s is indoors" % giver)
	_stand_by(v)
	await wait(0.5)
	var prompt := String(v.get_interact_text(me))
	ok(prompt.begins_with("Knock for"), "prompt for a hidden villager: '%s'" % prompt)
	ok(me.get_focus() == v, "the player's interaction scan focuses the hidden villager")
	var talked := []
	npcs.talked_to.connect(func(i): talked.append(i))
	var done0: bool = q.is_done("mq1_1")
	if me.has_method("_do_interact"): me._do_interact(false)   # the real [E] path
	else: v.interact(me)
	await wait(1.2)
	ok(npcs.is_dialogue_open(), "knocking opens the dialogue box")
	ok(not v.net_hidden and v.body.visible, "the villager answers the door (visible while talking)")
	ok(giver in talked, "talked_to fired for the quest step")
	await _close_dialogue()
	ok(not npcs.is_dialogue_open(), "dialogue closes")
	if q.get_quest("mq1_1").size() > 0:
		ok(not done0 and q.is_done("mq1_1"), "talk_to quest step (mq1_1) completed at night")
	await wait(1.0)
	ok(v.net_hidden, "the villager goes back indoors afterwards")
	ok(String(v.get_interact_text(me)).begins_with("Knock for"), "and can be knocked for again")

	# ---------------------------------------------------------------- day: normal talk
	GameState.set_time(GameState.day(), 11 * 60)
	npcs.resync()
	await wait(2.0)
	var out: Array = ids.filter(func(i): return not npcs.get_npc(i).net_hidden)
	ok(out.size() >= 5, "at 11 am villagers are out and about (%d of %d)" % [out.size(), ids.size()])
	if not out.is_empty():
		var d: Node3D = npcs.get_npc(out[0])
		_stand_by(d)
		await wait(0.5)
		ok(String(d.get_interact_text(me)).begins_with("Talk to"), "daytime prompt: '%s'" % d.get_interact_text(me))
	# ---------------------------------------------------------------- personal space (playtest P13)
	# through the day: nobody who is visible and standing is ever inside anyone else
	var worst := 99.0
	var worst_pair := ""
	for hour in [8, 10, 12, 14, 16, 18, 20]:
		GameState.set_time(GameState.day(), hour * 60)
		npcs.resync()
		await wait(2.5)
		for i in ids.size():
			var a: Node3D = npcs.get_npc(ids[i])
			if a.net_hidden or a._sitting: continue
			for j in range(i + 1, ids.size()):
				var b: Node3D = npcs.get_npc(ids[j])
				if b.net_hidden or b._sitting: continue
				var dd := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
				if dd < worst:
					worst = dd
					worst_pair = "%s + %s at %d:00" % [ids[i], ids[j], hour]
	ok(worst >= 1.1, "villagers keep their distance all day (closest pair %.2f m: %s)" % [worst, worst_pair])
	_finish()

func _finish() -> void:
	print("[npc-knock] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/KnockTester.json")
	DirAccess.remove_absolute("user://worlds/NpcKnockTest.json")
	get_tree().quit(1 if fails else 0)
