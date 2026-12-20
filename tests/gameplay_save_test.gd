extends Node
## Cross-run save/load test (QA blocker 3): run twice, as two separate processes, so ItemDB is fresh on load.
##   tools/godot.sh --headless res://tests/gameplay_save_test.tscn -- --phase=save
##   tools/godot.sh --headless res://tests/gameplay_save_test.tscn -- --phase=load
## Items registered only at world build used to be dropped on load; unknown ids must survive as pending.

const CHAR := "GpSaveTest"
## All 12 Token Stall rewards, the 3 bundle group rewards, plus one of each other team's late-registered kinds.
const KEEP := ["friendship_bunting", "twinkle_lights", "cosy_birdhouse", "glowcap_ring", "neighbour_mailbox", "picnic_blanket",
	"tulip_bed", "rose_arch", "garden_swing", "picnic_set", "lantern_post_cosy", "hydrangea_bush",
	"painted_boat", "star_globe", "hearth_brazier",
	"garnet", "golden_acorn", "chest_grand", "gem_cabinet_t2", "worm", "moonpetal", "axe_gold"]

var fails := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("  FAIL: ", what)

func _ready() -> void:
	var phase := "save"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phase="): phase = a.substr(8)
	if phase == "save":
		GameState.profile = {"name": CHAR, "appearance": {}}
		Inventory.clear()
		for id in KEEP:
			ok(ItemDB.has(id), "registered before any world exists: " + id)
			ok(Inventory.add(id, 3) == 0, "fits in the bag: " + id)
		# a stack from a future version / removed team: must survive untouched
		var d := Inventory.to_dict()
		d.slots[30] = {"id": "future_mystery_item", "qty": 7}
		Inventory.from_dict(d)
		ok(Inventory.pending.size() == 1, "unknown id kept as pending, not dropped")
		Inventory.add_coins(123)
		GameState.save_character()
		print("[save-test] saved")
	else:
		ok(GameState.load_character(CHAR), "character file loads")
		for id in KEEP:
			ok(Inventory.count(id) == 3, "survived quit+relaunch: %s (%d)" % [id, Inventory.count(id)])
		ok(Inventory.pending.size() == 1 and Inventory.pending[0].id == "future_mystery_item" and int(Inventory.pending[0].qty) == 7, "unknown id still pending")
		ok(Inventory.to_dict().slots.any(func(s): return s is Dictionary and s.get("id", "") == "future_mystery_item"), "pending written back on save")
		ok(Inventory.coins >= 123, "coins")
		# bundle rewards all exist
		var f := FileAccess.get_file_as_string("res://src/story/data/bundles.json")
		var reward_ids := []
		var rx := RegEx.create_from_string("\"items\"\\s*:\\s*\\{([^}]*)\\}")
		for m in rx.search_all(f):
			for kv in RegEx.create_from_string("\"([a-z0-9_]+)\"\\s*:").search_all(m.get_string(1)):
				reward_ids.append(kv.get_string(1))
		for id in reward_ids:
			ok(ItemDB.has(id), "bundle reward item registered at startup: " + id)
		GameState.delete_character(CHAR)
	print("[save-test] phase=%s failures=%d RESULT: %s" % [phase, fails, "PASS" if fails == 0 else "FAIL"])
	get_tree().quit(1 if fails > 0 else 0)
