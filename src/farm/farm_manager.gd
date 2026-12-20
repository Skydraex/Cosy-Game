class_name FarmManager
extends Node3D
## Farm & Build entry point → node "Farm" under WorldRoot (group "farm").
## Owns: plot claiming, tile farming (till / plant / water / harvest, daily growth), building
## placement + pickup, chests (host-side storage), sleeping, home crafting stations.
##
## Networking (SPEC): every change is host-authoritative.
##   client → _rq_*.rpc_id(1, ...)  (host calls the same function directly)
##   host validates, mutates GameState.world.plots, broadcasts _apply_*.rpc(...) (call_local)
##   host → _grant(peer, {...}) gives items / XP / consumes inventory on the acting client.
## World layout: GameState.world.plots[str(id)] = {owner, help, tiles: {"x,z": tile}, buildings: {uid: b}}
##   tile = {"crop": String, "days": int, "watered": bool}
##   b    = {"id": buildable_id, "x": float, "z": float, "rot": float(deg), "owner": String, ["store": Array(18)]}

signal chest_changed(uid: String)

const TILES := 16
const CHEST_SLOTS := 18
const TOOL_PATHS := {
	"hoe": "res://assets/custom/tools/hoe.glb",
	"watering_can": "res://assets/custom/tools/watering_can.glb",
	"hammer": "res://assets/custom/tools/hammer.glb",
}

var plot_nodes: Array[FarmPlot] = []
var build_mode: BuildMode = null
var overlay: FarmOverlay = null
var _tile_cursor: MeshInstance3D = null
var _cursor_mat: ShaderMaterial = null
var _working := false
var _hold_item := ""
var _warn_cd := 0.0
var _light_cd := 0.0
var _sleepers: Dictionary = {}        # host: peer -> true
var _open_panels: Dictionary = {}     # UI panels currently open (from Events.ui_panel_toggled)
var _sleeping_local := false

# ================================================================= setup
func _ready() -> void:
	add_to_group("farm")
	_register_items()
	_ensure_inputs()
	_ensure_world()
	for i in Layout.PLOTS.size():
		var p := FarmPlot.new()
		add_child(p)
		p.setup(self, i)
		plot_nodes.append(p)
	overlay = FarmOverlay.new()
	add_child(overlay)
	build_mode = BuildMode.new()
	build_mode.farm = self
	add_child(build_mode)
	_make_tile_cursor()
	Events.use_item.connect(_on_use_item)
	Events.new_day.connect(_on_new_day)
	Events.ui_panel_toggled.connect(_on_panel_toggled)

func _register_items() -> void:
	for d in CropData.item_defs() + BuildCatalogue.item_defs():
		if not ItemDB.has(d.id):
			ItemDB.register(d)

func _ensure_inputs() -> void:
	var keys := {"build_mode": KEY_B, "rotate_build": KEY_R, "build_remove": KEY_X}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[a]
			InputMap.action_add_event(a, ev)

func _ensure_world() -> void:
	if not GameState.world.has("plots"):
		GameState.world["plots"] = {}
	for i in Layout.PLOTS.size():
		plot_data(i)

## World dict for a plot (created on demand, normalised after JSON loads).
func plot_data(pid: int) -> Dictionary:
	var plots: Dictionary = GameState.world.get("plots", {})
	if not GameState.world.has("plots"): GameState.world["plots"] = plots
	var k := str(pid)
	if not plots.has(k) or not (plots[k] is Dictionary):
		plots[k] = {"owner": "", "help": true, "tiles": {}, "buildings": {}}
	var p: Dictionary = plots[k]
	if not p.has("owner"): p["owner"] = ""
	if not p.has("help"): p["help"] = true
	if not p.has("tiles"): p["tiles"] = {}
	if not p.has("buildings"): p["buildings"] = {}
	return p

func _make_tile_cursor() -> void:
	_tile_cursor = MeshInstance3D.new()
	_tile_cursor.name = "TileCursor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(Layout.TILE, Layout.TILE)
	_tile_cursor.mesh = pm
	_cursor_mat = ShaderMaterial.new()
	_cursor_mat.shader = load("res://src/farm/tile_highlight.gdshader")
	_cursor_mat.set_shader_parameter("size", Vector2(Layout.TILE, Layout.TILE))
	_tile_cursor.material_override = _cursor_mat
	_tile_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tile_cursor.visible = false
	add_child(_tile_cursor)

# ================================================================= identity & access
func my_name() -> String:
	var n: String = String(Net.players.get(Net.my_id(), {}).get("name", ""))
	if n == "": n = String(GameState.profile.get("name", ""))
	return n if n != "" else "Traveller"

func peer_name(peer: int) -> String:
	if peer == Net.my_id() or peer == 0: return my_name()
	return Net.player_name(peer)

## Character name of a Player node (local player → my_name()).
func name_of(player) -> String:
	if player == null: return my_name()
	if player.get("peer_id") != null:
		return peer_name(int(player.peer_id))
	return my_name()

func local_player() -> Node3D:
	var p := Net.local_player()
	if p == null:
		p = get_tree().get_first_node_in_group("local_player") as Node3D
	return p

func plot_owner(pid: int) -> String:
	if pid < 0 or pid >= Layout.PLOTS.size(): return ""
	return String(plot_data(pid).owner)

func plot_help(pid: int) -> bool:
	return bool(plot_data(pid).help)

func plot_of(who: String) -> int:
	for i in Layout.PLOTS.size():
		if plot_owner(i) == who and who != "": return i
	return -1

## SPEC API: plot id owned by the local character, -1 if none.
func my_plot_id() -> int:
	return plot_of(my_name())

func is_owner(pid: int, who: String) -> bool:
	return pid >= 0 and who != "" and plot_owner(pid) == who

## Owner, or anyone when the owner allows friends to help.
func can_help(pid: int, who: String) -> bool:
	if pid < 0: return false
	var o := plot_owner(pid)
	return o != "" and (o == who or plot_help(pid))

func ground_height(x: float, z: float) -> float:
	var w := get_node_or_null("../World")
	if w and w.has_method("height_at"):
		var h = w.height_at(x, z)
		if h is float: return h
	return 0.0

func ui_blocking() -> bool:
	for k in _open_panels:
		if _open_panels[k]: return true
	return false

func _on_panel_toggled(panel: String, open: bool) -> void:
	_open_panels[panel] = open

## B with no build menu UI → move/remove mode. (If the UI opens its build menu on B we stay out.)
func _unhandled_input(event: InputEvent) -> void:
	if build_mode == null or build_mode.active or ui_blocking(): return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("build_mode"):
		await get_tree().process_frame
		await get_tree().process_frame
		if build_mode.active or ui_blocking() or local_player() == null: return
		enter_build_mode("")

# ================================================================= RPC plumbing
func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else Net.my_id()

## Send a request to the host (or run it directly when we are the host).
func _send(method: String, args: Array) -> void:
	if Net.is_host():
		callv(method, args)
	else:
		callv("rpc_id", [1, method] + args)

## Host: give/take items + XP on the acting peer.
## payload keys: add {item: qty}, remove {item: qty}, xp {skill: amount}, fail String, toast String,
##               chest String (uid to return overflow into)
func _grant(peer: int, payload: Dictionary) -> void:
	if peer == Net.my_id() or peer == 0:
		_apply_grant(payload)
	else:
		_apply_grant.rpc_id(peer, payload)

@rpc("authority", "call_remote", "reliable")
func _apply_grant(p: Dictionary) -> void:
	if p.has("fail"):
		Events.toast.emit(String(p.fail), "warn")
	for id in p.get("remove", {}):
		Inventory.remove(id, int(p.remove[id]))
	for id in p.get("add", {}):
		var left := Inventory.add(id, int(p.add[id]))
		if left > 0 and p.has("chest"):
			_send("_rq_chest_put", [String(p.chest), id, left])
	for s in p.get("xp", {}):
		Skills.add_xp(s, int(p.xp[s]))
	if p.has("toast"):
		Events.toast.emit(String(p.toast), String(p.get("toast_kind", "good")))

# ================================================================= claiming
## SPEC API: ask the host to give this plot to the local character.
func claim_plot(pid: int) -> void:
	_send("_rq_claim", [pid])

@rpc("any_peer", "call_remote", "reliable")
func _rq_claim(pid: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	if pid < 0 or pid >= Layout.PLOTS.size(): return
	if plot_owner(pid) != "":
		_grant(peer, {"fail": "%s already farms here." % plot_owner(pid)})
		return
	if plot_of(who) != -1:
		_grant(peer, {"fail": "You already have a plot."})
		return
	var p := plot_data(pid)
	p.owner = who
	p.help = true
	_apply_owner.rpc(pid, who, true)

@rpc("authority", "call_local", "reliable")
func _apply_owner(pid: int, owner_name: String, help: bool) -> void:
	var p := plot_data(pid)
	p.owner = owner_name
	p.help = help
	plot_nodes[pid].refresh_owner()
	Events.plot_claimed.emit(pid, owner_name)
	if owner_name == my_name():
		Events.toast.emit("This plot is yours! Till the soil with your hoe and plant some seeds.", "good")
	elif owner_name != "":
		Events.toast.emit("%s claimed a farm plot." % owner_name, "info")

func set_plot_help(pid: int, on: bool) -> void:
	_send("_rq_help", [pid, on])

@rpc("any_peer", "call_remote", "reliable")
func _rq_help(pid: int, on: bool) -> void:
	if not Net.is_host(): return
	if not is_owner(pid, peer_name(_sender())): return
	plot_data(pid).help = on
	_apply_help.rpc(pid, on)

@rpc("authority", "call_local", "reliable")
func _apply_help(pid: int, on: bool) -> void:
	plot_data(pid).help = on
	plot_nodes[pid].sign_node.refresh()
	if is_owner(pid, my_name()):
		Events.toast.emit("Friends %s water and harvest your crops." % ("can" if on else "can no longer"), "info")

# ================================================================= tiles
static func tile_key(tx: int, tz: int) -> String:
	return "%d,%d" % [tx, tz]

func get_tile(pid: int, tx: int, tz: int) -> Dictionary:
	if pid < 0: return {}
	return plot_data(pid).tiles.get(tile_key(tx, tz), {})

## Tile in front of a player: {pid, tile: Vector2i, pos} (pid -1 when not on farmland).
func target_tile(player) -> Dictionary:
	var aim: Vector3
	if player and player.has_method("get_aim_point"):
		aim = player.get_aim_point()
	elif player:
		aim = player.global_position - player.global_transform.basis.z * 1.6
	else:
		return {"pid": -1}
	var pid := Layout.plot_at(aim)
	if pid < 0: return {"pid": -1}
	var t := Layout.tile_at(pid, aim)
	if t.x < 0 or t.y < 0 or t.x >= TILES or t.y >= TILES: return {"pid": -1}
	return {"pid": pid, "tile": t, "pos": Layout.tile_center(pid, t.x, t.y)}

func _tile_blocked(pid: int, tx: int, tz: int) -> bool:
	var c := Layout.tile_center(pid, tx, tz)
	var tr := Rect2(c.x - Layout.TILE * 0.5, c.z - Layout.TILE * 0.5, Layout.TILE, Layout.TILE).grow(-0.08)
	for uid in plot_data(pid).buildings:
		var b: Dictionary = plot_data(pid).buildings[uid]
		if building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot)).intersects(tr):
			return true
	return false

## Validates a tile action. Returns "" when allowed, else a friendly reason.
func check_tile(action: String, pid: int, t: Vector2i, who: String, arg := "") -> String:
	if pid < 0 or pid >= Layout.PLOTS.size(): return "That's not farmland."
	if t.x < 0 or t.y < 0 or t.x >= TILES or t.y >= TILES: return "That's not farmland."
	var owner_name := plot_owner(pid)
	var tile := get_tile(pid, t.x, t.y)
	match action:
		"till", "plant":
			if owner_name == "": return "Claim this plot first."
			if owner_name != who: return "Only %s can do that here." % owner_name
			if action == "till":
				if not tile.is_empty(): return "Already tilled."
				if _tile_blocked(pid, t.x, t.y): return "Something's in the way."
			else:
				if tile.is_empty(): return "Till the soil first."
				if String(tile.get("crop", "")) != "": return "Something is already growing here."
				if not CropData.has(arg): return "Those aren't seeds."
		"water":
			if not can_help(pid, who): return "%s hasn't asked for help." % owner_name if owner_name != "" else "Nothing to water here."
			if tile.is_empty(): return "Nothing to water here."
			if bool(tile.get("watered", false)): return "Already watered today."
		"harvest":
			if not can_help(pid, who): return "That's not your crop."
			if not CropData.is_ripe(String(tile.get("crop", "")), int(tile.get("days", 0))): return "It isn't ready yet."
		"clear":
			if owner_name != who: return "Only %s can do that here." % owner_name
			if tile.is_empty(): return "Nothing to clear."
		_:
			return "?"
	return ""

## Public helpers (go through the host). Gameplay code normally uses the *_with(player) versions.
func till(pid: int, tx: int, tz: int) -> void: _send("_rq_tile", [pid, tx, tz, "till", ""])
func plant(pid: int, tx: int, tz: int, crop: String) -> void: _send("_rq_tile", [pid, tx, tz, "plant", crop])
func water(pid: int, tx: int, tz: int) -> void: _send("_rq_tile", [pid, tx, tz, "water", ""])
func harvest(pid: int, tx: int, tz: int) -> void: _send("_rq_tile", [pid, tx, tz, "harvest", ""])
func clear_tile(pid: int, tx: int, tz: int) -> void: _send("_rq_tile", [pid, tx, tz, "clear", ""])

@rpc("any_peer", "call_remote", "reliable")
func _rq_tile(pid: int, tx: int, tz: int, action: String, arg: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var err := check_tile(action, pid, Vector2i(tx, tz), who, arg)
	if err != "":
		_grant(peer, {"fail": err})
		return
	var tiles: Dictionary = plot_data(pid).tiles
	var key := tile_key(tx, tz)
	var grant := {}
	match action:
		"till":
			tiles[key] = {"crop": "", "days": 0, "watered": false}
			grant = {"xp": {"farming": CropData.XP_TILL}}
		"plant":
			var t: Dictionary = tiles[key]
			t.crop = arg
			t.days = 0
			grant = {"remove": {CropData.seed_for(arg): 1}, "xp": {"farming": CropData.XP_PLANT}}
		"water":
			tiles[key].watered = true
			grant = {"xp": {"farming": CropData.XP_WATER}}
		"harvest":
			var t: Dictionary = tiles[key]
			var crop := String(t.crop)
			var c := CropData.get_crop(crop)
			var qty := randi_range(int(c["yield"][0]), int(c["yield"][1]))
			var add := {crop: qty}
			var lvl := int(arg) if arg.is_valid_int() else 1
			if randf() < float(c.get("seed_chance", 0.1)) + 0.01 * lvl:
				add[CropData.seed_for(crop)] = 1
			grant = {"add": add, "xp": {"farming": int(c.xp)}}
			var back := CropData.days_after_harvest(crop)
			if back < 0:
				t.crop = ""
				t.days = 0
			else:
				t.days = back
		"clear":
			tiles.erase(key)
	_apply_tile.rpc(pid, key, tiles.get(key, {}), action, peer)
	_grant(peer, grant)

@rpc("authority", "call_local", "reliable")
func _apply_tile(pid: int, key: String, d: Dictionary, fx: String, peer: int) -> void:
	var tiles: Dictionary = plot_data(pid).tiles
	if d.is_empty(): tiles.erase(key)
	else: tiles[key] = d
	plot_nodes[pid].set_tile(key, d, fx)
	if fx == "water":
		var xz := key.split(",")
		var to := Layout.tile_center(pid, int(xz[0]), int(xz[1]))
		var pl: Node3D = Net.player_nodes.get(peer, null)
		var from := to + Vector3(0, 1.2, 1.0)
		if pl:
			var fwd := (to - pl.global_position) * Vector3(1, 0, 1)
			from = pl.global_position + fwd.normalized() * 0.7 + Vector3(0, 1.1, 0)
		FarmFx.water_arc(self, from, to + Vector3(0, 0.1, 0))

# ---------------------------------------------------------------- daily growth (host)
func _on_new_day(_day: int) -> void:
	_sleepers.clear()
	if not Net.is_host(): return
	for pid in Layout.PLOTS.size():
		var tiles: Dictionary = plot_data(pid).tiles
		if tiles.is_empty(): continue
		grow_tiles(tiles)
		_apply_tiles.rpc(pid, tiles)

## Advance one day of growth on a tiles dict (pure; used by tests too).
static func grow_tiles(tiles: Dictionary) -> void:
	for k in tiles:
		var t: Dictionary = tiles[k]
		var crop := String(t.get("crop", ""))
		var d := int(t.get("days", 0))
		if crop != "" and bool(t.get("watered", false)) and not CropData.is_ripe(crop, d):
			d += 1
		t["days"] = d
		t["watered"] = false

@rpc("authority", "call_local", "reliable")
func _apply_tiles(pid: int, tiles: Dictionary) -> void:
	plot_data(pid).tiles = tiles
	plot_nodes[pid].sync_tiles(tiles)

# ---------------------------------------------------------------- player-facing tool use
func tool_kind(item_id: String) -> String:
	if item_id == "": return ""
	var it := ItemDB.get_item(item_id)
	var tool := String(it.get("tool", ""))
	if tool == "hoe" or item_id == "hoe": return "till"
	if tool == "watering_can" or item_id == "watering_can": return "water"
	if tool == "hammer" or item_id == "hammer": return "hammer"
	if CropData.crop_for_seed(item_id) != "": return "plant"
	if BuildCatalogue.has(String(it.get("buildable", item_id))): return "place"
	return ""

func tool_model(kind: String) -> String:
	var path: String = TOOL_PATHS.get(kind, "")
	var it := ItemDB.get_item(kind)
	if String(it.get("model", "")) != "": path = it.model
	return path if ResourceLoader.exists(path) else ""

func _is_local(player) -> bool:
	if player == null: return false
	if player.has_method("is_local"): return player.is_local()
	return player == local_player()

func _on_use_item(item_id: String, player) -> void:
	if not _is_local(player) or build_mode.active: return
	var kind := tool_kind(item_id)
	match kind:
		"till", "water", "plant":
			use_tool_with(player, item_id, false)
		"place":
			var it := ItemDB.get_item(item_id)
			enter_build_mode(String(it.get("buildable", item_id)))
		"hammer":
			Events.open_panel.emit("build", {})

## Do the selected tool's action on the tile in front of `player` (animation + host request).
func use_tool_with(player, item_id: String, silent: bool) -> bool:
	if _working: return false
	var kind := tool_kind(item_id)
	var tgt := target_tile(player)
	var who := name_of(player)
	var arg := ""
	if kind == "plant":
		arg = CropData.crop_for_seed(item_id)
		if not Inventory.has(item_id):
			return false
	var pid: int = tgt.get("pid", -1)
	var err := check_tile(kind, pid, tgt.get("tile", Vector2i(-1, -1)), who, arg)
	if err != "":
		if not silent and pid >= 0 and _warn_cd <= 0.0:
			_warn_cd = 1.2
			Events.toast.emit(err, "warn")
		return false
	_working = true
	_hold_item = item_id
	var t: Vector2i = tgt.tile
	var anim: String = {"till": "2H_Melee_Attack_Chop", "water": "Use_Item", "plant": "Interact"}[kind]
	var held: String = {"till": tool_model("hoe"), "water": tool_model("watering_can"),
		"plant": FarmModels.seed_bag_path() if ResourceLoader.exists(FarmModels.seed_bag_path()) else ""}[kind]
	var impact: float = {"till": 0.5, "water": 0.3, "plant": 0.45}[kind]
	await _act(player, tgt.pos, anim, held, impact, func(): _send("_rq_tile", [pid, t.x, t.y, kind, arg]))
	_working = false
	return true

## Plays `anim` on the player and fires `on_impact` part-way through. Awaitable.
func _act(player, at: Vector3, anim: String, held: String, impact: float, on_impact: Callable) -> void:
	if player and player.has_method("play_action"):
		if player.has_method("face_towards"): player.face_towards(at)
		var state := [false]
		var run := func():
			await player.play_action(anim, -1, held)
			state[0] = true
		run.call()
		await get_tree().create_timer(impact).timeout
		on_impact.call()
		var waited := 0.0
		while not state[0] and waited < 4.0:
			await get_tree().process_frame
			waited += get_process_delta_time()
	else:
		on_impact.call()
		await get_tree().process_frame

## Harvest (called by a ripe CropTile's interact()).
func harvest_with(player, pid: int, tx: int, tz: int) -> void:
	var err := check_tile("harvest", pid, Vector2i(tx, tz), name_of(player))
	if err != "":
		Events.toast.emit(err, "warn")
		return
	var lvl := str(Skills.level("farming"))
	await _act(player, Layout.tile_center(pid, tx, tz), "PickUp", "", 0.45,
		func(): _send("_rq_tile", [pid, tx, tz, "harvest", lvl]))

# ================================================================= per-frame (hold-to-work, tile cursor, lights)
func _process(delta: float) -> void:
	_warn_cd = maxf(0.0, _warn_cd - delta)
	_light_cd -= delta
	if _light_cd <= 0.0:
		_light_cd = 2.0
		for p in plot_nodes: p.update_lights()
	var me := local_player()
	var sel := Inventory.selected_id()
	# hold the mouse to keep working along tiles
	if _hold_item != "":
		if build_mode.active or ui_blocking() or sel != _hold_item or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_hold_item = ""
		elif not _working and me and not (me.has_method("is_busy") and me.is_busy()):
			use_tool_with(me, _hold_item, true)
	_update_tile_cursor(me, sel)

func _update_tile_cursor(me, sel: String) -> void:
	var kind := tool_kind(sel)
	if me == null or build_mode.active or not kind in ["till", "water", "plant"]:
		_tile_cursor.visible = false
		return
	var tgt := target_tile(me)
	var pid: int = tgt.get("pid", -1)
	var who := my_name()
	if pid < 0 or not (is_owner(pid, who) or (kind == "water" and can_help(pid, who))):
		_tile_cursor.visible = false
		return
	var err := check_tile(kind, pid, tgt.tile, who, CropData.crop_for_seed(sel))
	_tile_cursor.visible = true
	_tile_cursor.global_position = tgt.pos + Vector3(0, 0.09, 0)
	_cursor_mat.set_shader_parameter("tint", Color(1.0, 0.96, 0.75, 0.95) if err == "" else Color(1.0, 0.45, 0.38, 0.7))

# ================================================================= building
## Footprint rect on the ground (world XZ) for a buildable at pos/rot(deg).
func building_rect(id: String, pos: Vector3, rot_deg: float) -> Rect2:
	var lr := FarmModels.footprint_local(id)
	var r := deg_to_rad(rot_deg)
	var c := absf(cos(r))
	var s := absf(sin(r))
	var w := lr.size.x * c + lr.size.y * s
	var d := lr.size.x * s + lr.size.y * c
	var lc := lr.get_center()
	# rotate the local centre offset by rot around +Y (x' = x cos + z sin, z' = -x sin + z cos)
	var off := Vector2(lc.x * cos(r) + lc.y * sin(r), -lc.x * sin(r) + lc.y * cos(r))
	return Rect2(pos.x + off.x - w * 0.5, pos.z + off.y - d * 0.5, w, d)

## Validates a placement. "" = OK. ignore_uid lets a moved object ignore itself.
func check_place(pid: int, id: String, pos: Vector3, rot_deg: float, who: String, ignore_uid := "") -> String:
	if not BuildCatalogue.has(id): return "Can't build that."
	if pid < 0: return "Claim a plot first."
	if not is_owner(pid, who): return "You can only build on your own plot."
	var r := building_rect(id, pos, rot_deg)
	if not Layout.plot_rect(pid).grow(0.01).encloses(r): return "Must be inside your plot"
	var e := BuildCatalogue.get_entry(id)
	var test := r.grow(-0.12)
	for uid in plot_data(pid).buildings:
		if uid == ignore_uid: continue
		var b: Dictionary = plot_data(pid).buildings[uid]
		var be := BuildCatalogue.get_entry(String(b.id))
		if bool(be.get("floor", false)) != bool(e.get("floor", false)):
			continue  # rugs can go under/over furniture
		var t2 := test
		if bool(be.get("fence", false)) and bool(e.get("fence", false)):
			t2 = r.grow(-0.3)  # fence pieces may overlap at their posts
		if building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot)).intersects(t2):
			return "Something's in the way"
	for key in plot_data(pid).tiles:
		var xz: PackedStringArray = key.split(",")
		var c := Layout.tile_center(pid, int(xz[0]), int(xz[1]))
		if Rect2(c.x - 1.0, c.z - 1.0, 2.0, 2.0).intersects(test):
			return "Can't build on tilled soil"
	return ""

## SPEC API. Enter build mode for a buildable (uses one from the bag if you carry it, else materials).
## id "" = move/remove mode.
func enter_build_mode(buildable_id: String = "") -> bool:
	return build_mode.enter(buildable_id, buildable_id != "" and Inventory.has(buildable_id))

func exit_build_mode() -> void:
	build_mode.exit()

func is_build_mode_active() -> bool:
	return build_mode.active

func place_building(pid: int, id: String, pos: Vector3, rot_deg: float, from_item: bool) -> void:
	_send("_rq_place", [pid, id, pos.x, pos.z, rot_deg, from_item])

@rpc("any_peer", "call_remote", "reliable")
func _rq_place(pid: int, id: String, x: float, z: float, rot_deg: float, from_item: bool) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var err := check_place(pid, id, Vector3(x, 0, z), rot_deg, who)
	if err != "":
		_grant(peer, {"fail": err})
		return
	var flags: Dictionary = GameState.world.get("flags", {})
	var n := int(flags.get("farm_uid", 0)) + 1
	flags["farm_uid"] = n
	GameState.world["flags"] = flags
	var uid := "b%d" % n
	var b := {"id": id, "x": x, "z": z, "rot": rot_deg, "owner": who}
	if BuildCatalogue.get_entry(id).get("use", "") == "chest":
		var store := []
		for i in CHEST_SLOTS: store.append({})
		b["store"] = store
	plot_data(pid).buildings[uid] = b
	_apply_building.rpc(pid, uid, b, "place")
	var e := BuildCatalogue.get_entry(id)
	var grant := {"xp": {"building": int(e.get("xp", 10))}}
	grant["remove"] = {id: 1} if from_item else e.cost.duplicate()
	_grant(peer, grant)

func remove_building(pid: int, uid: String) -> void:
	_send("_rq_remove", [pid, uid])

@rpc("any_peer", "call_remote", "reliable")
func _rq_remove(pid: int, uid: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not is_owner(pid, peer_name(peer)): return
	var b: Dictionary = plot_data(pid).buildings.get(uid, {})
	if b.is_empty(): return
	for s in b.get("store", []):
		if s is Dictionary and not s.is_empty():
			_grant(peer, {"fail": "Empty the chest first."})
			return
	plot_data(pid).buildings.erase(uid)
	_apply_building.rpc(pid, uid, {}, "remove")
	_grant(peer, {"add": {String(b.id): 1}})

@rpc("authority", "call_local", "reliable")
func _apply_building(pid: int, uid: String, b: Dictionary, fx: String) -> void:
	var blds: Dictionary = plot_data(pid).buildings
	if b.is_empty(): blds.erase(uid)
	else: blds[uid] = b
	plot_nodes[pid].set_building(uid, b, fx)

# ================================================================= chests
func _find_building(uid: String) -> Array:
	for pid in Layout.PLOTS.size():
		var b = plot_data(pid).buildings.get(uid, null)
		if b is Dictionary: return [pid, b]
	return [-1, {}]

## For the UI: 18 slots, each {} or {"id", "qty"} (copy).
func get_chest(uid: String) -> Array:
	var fb := _find_building(uid)
	var out := []
	var store: Array = fb[1].get("store", [])
	for i in CHEST_SLOTS:
		var s = store[i] if i < store.size() else {}
		out.append({"id": String(s.id), "qty": int(s.qty)} if (s is Dictionary and s.has("id")) else {})
	return out

func can_use_chest(uid: String, who := "") -> bool:
	var fb := _find_building(uid)
	return fb[0] >= 0 and can_help(fb[0], who if who != "" else my_name())

## Move qty (-1 = whole stack) from an inventory slot into the chest. Returns false if refused locally.
func chest_put(uid: String, inv_slot: int, qty: int = -1) -> bool:
	if inv_slot < 0 or inv_slot >= Inventory.SIZE or not can_use_chest(uid): return false
	var s: Dictionary = Inventory.slots[inv_slot]
	if s.is_empty(): return false
	var it := ItemDB.get_item(s.id)
	if String(it.get("category", "")) == "tool":
		Events.toast.emit("Keep your tools with you.", "warn")
		return false
	var n: int = s.qty if qty < 0 else mini(qty, s.qty)
	if n <= 0: return false
	var id: String = s.id
	Inventory.remove_at(inv_slot, n)
	_send("_rq_chest_put", [uid, id, n])
	return true

## Move qty (-1 = whole stack) from a chest slot into the bag.
func chest_take(uid: String, chest_slot: int, qty: int = -1) -> bool:
	if not can_use_chest(uid) or chest_slot < 0 or chest_slot >= CHEST_SLOTS: return false
	_send("_rq_chest_take", [uid, chest_slot, qty])
	return true

@rpc("any_peer", "call_remote", "reliable")
func _rq_chest_put(uid: String, id: String, qty: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var fb := _find_building(uid)
	if fb[0] < 0 or not can_help(fb[0], peer_name(peer)) or not ItemDB.has(id):
		_grant(peer, {"add": {id: qty}, "fail": "You can't use that chest."})
		return
	var store: Array = fb[1].store
	var max_stack: int = int(ItemDB.get_item(id).get("stack", 99))
	var left := qty
	for s in store:
		if left <= 0: break
		if s is Dictionary and String(s.get("id", "")) == id and int(s.qty) < max_stack:
			var put := mini(max_stack - int(s.qty), left)
			s.qty = int(s.qty) + put
			left -= put
	for i in store.size():
		if left <= 0: break
		if not (store[i] is Dictionary) or store[i].is_empty():
			var put := mini(max_stack, left)
			store[i] = {"id": id, "qty": put}
			left -= put
	_apply_chest.rpc(uid, store)
	if left > 0:
		_grant(peer, {"add": {id: left}, "fail": "The chest is full."})

@rpc("any_peer", "call_remote", "reliable")
func _rq_chest_take(uid: String, slot: int, qty: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var fb := _find_building(uid)
	if fb[0] < 0 or not can_help(fb[0], peer_name(peer)): return
	var store: Array = fb[1].store
	if slot < 0 or slot >= store.size(): return
	var s = store[slot]
	if not (s is Dictionary) or s.is_empty(): return
	var n: int = int(s.qty) if qty < 0 else mini(qty, int(s.qty))
	var id := String(s.id)
	s.qty = int(s.qty) - n
	if int(s.qty) <= 0: store[slot] = {}
	_apply_chest.rpc(uid, store)
	_grant(peer, {"add": {id: n}, "chest": uid})

@rpc("authority", "call_local", "reliable")
func _apply_chest(uid: String, store: Array) -> void:
	var fb := _find_building(uid)
	if fb[0] >= 0:
		fb[1]["store"] = store
	chest_changed.emit(uid)

# ================================================================= sleeping
func is_bedtime() -> bool:
	var m := GameState.minute()
	return m >= 18 * 60 or m < 6 * 60

## Local player goes to bed (house / bed interact).
func sleep_with(player, bed: Node3D) -> void:
	if not is_bedtime():
		Events.toast.emit("You're not tired yet — come back in the evening.", "info")
		return
	_sleeping_local = true
	if player and player.has_method("play_action"):
		if bed and player.has_method("face_towards"): player.face_towards(bed.global_position)
		await player.play_action("Lie_Down", -1)
	_send("_rq_sleep", [])
	if player and player.has_method("play_action"):
		await player.play_action("Lie_Idle", 2.2)
		await player.play_action("Lie_StandUp", -1)
	_sleeping_local = false

@rpc("any_peer", "call_remote", "reliable")
func _rq_sleep() -> void:
	if not Net.is_host() or not is_bedtime(): return
	var peer := _sender()
	_sleepers[peer] = true
	var everyone := true
	for id in Net.players:
		if not _sleepers.has(id): everyone = false
	if peer == 1 or everyone:
		skip_night()
	else:
		_notify.rpc("%s is ready for bed. The night ends when the host sleeps." % peer_name(peer), "info")

## Host: jump to 6:00 the next morning (crops grow via Events.new_day).
func skip_night() -> void:
	if not Net.is_host(): return
	var d := GameState.day()
	if GameState.minute() >= 12 * 60: d += 1
	_sleepers.clear()
	_apply_morning.rpc(d, 6 * 60)

@rpc("authority", "call_local", "reliable")
func _apply_morning(d: int, m: int) -> void:
	overlay.sleep_fade(func():
		GameState.set_time(d, m)
		Events.toast.emit("Good morning! Day %d" % d, "good"))

@rpc("authority", "call_local", "reliable")
func _notify(text: String, kind: String) -> void:
	Events.toast.emit(text, kind)
