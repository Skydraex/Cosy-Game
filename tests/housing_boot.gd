extends RefCounted
## Headless full-world housing check (no screenshots):
##   tools/godot.sh --headless res://tests/smoke_test.tscn -- --autostart --secs=3 --script=res://tests/housing_boot.gd --shot=/tmp/hb.png
## Claims plot 0, attaches a 5x5 + 10x10 through attach mode, checks permissions/removal rules and queries, prints [housing_boot] lines.

static func run(tree: SceneTree) -> void:
	var wr := tree.root.get_node_or_null("Main/WorldRoot")
	var housing = wr.get_node_or_null("Housing") if wr else null
	var farm = wr.get_node_or_null("Farm") if wr else null
	print("[housing_boot] housing=", housing != null, " farm=", farm != null)
	if housing == null: return
	if farm and farm.has_method("claim_plot"):
		farm.claim_plot(0)
	else:
		GameState.world.plots["0"] = {"owner": GameState.profile.name, "help": true, "tiles": {}, "buildings": {}}
		Events.plot_claimed.emit(0, GameState.profile.name)
	await tree.create_timer(1.0, true).timeout
	var o: Vector3 = HouseView.origin_of(0)
	print("[housing_boot] house rooms=", housing.house_data(0).get("rooms", {}).keys(), " door=", housing.get_house_door(0))
	for k in {"blueprint_room_5x5": 1, "blueprint_room_10x10": 1, "plank": 300, "stone": 300, "oak_log": 80, "iron_bar": 20}.keys():
		Inventory.add(k, {"blueprint_room_5x5": 1, "blueprint_room_10x10": 1, "plank": 300, "stone": 300, "oak_log": 80, "iron_bar": 20}[k])
	var me: Node3D = housing.local_player()
	if me: me.global_position = o + Vector3(4, 0, 9)
	housing.enter_attach_mode("blueprint_room_5x5")
	housing.attach.cursor_override = o + Vector3(8.0, 0, 3.5)
	housing.attach._update(1.0)
	print("[housing_boot] 5x5 cand valid=", housing.attach.cand.get("valid"), " ", housing.attach.cand.get("reason"))
	await housing.attach.try_build()
	await tree.create_timer(1.0, true).timeout
	housing.enter_attach_mode("blueprint_room_10x10")
	housing.attach.cursor_override = o + Vector3(3.0, 0, 15.0)
	housing.attach._update(1.0)
	print("[housing_boot] 10x10 cand valid=", housing.attach.cand.get("valid"), " ", housing.attach.cand.get("reason"))
	await housing.attach.try_build()
	await tree.create_timer(1.0, true).timeout
	housing.exit_attach_mode()
	var h: Dictionary = housing.house_data(0)
	print("[housing_boot] rooms=", h.rooms.keys(), " doors=", h.doors, " bounds=", housing.get_house_bounds(0).size())
	print("[housing_boot] remove r3='", housing.check_remove(0, "r3", housing.my_name()), "' stranger build=", housing.can_build(0, "Stranger"))
	if me:
		me.global_position = housing.view(0).rooms["r1"].global_position + Vector3(0, 0.3, 0)
	await tree.create_timer(0.5, true).timeout
	print("[housing_boot] inside=", housing.is_inside(me.global_position) if me else "no player", " fireplaces=",
		housing.view(0).rooms.values().filter(func(r): return r.fireplace != null).size())
	print("[housing_boot] OK")
