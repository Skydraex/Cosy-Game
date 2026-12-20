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
signal water_changed(current: int, capacity: int)   # watering can (local); capacity -1 = unlimited
signal crop_planted(crop_id: String)                # local player's actions only (for Quests)
signal crop_harvested(crop_id: String, qty: int)
signal building_placed(buildable_id: String)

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
var _cursor_bad_mat: ShaderMaterial = null
var _cursors: Array[MeshInstance3D] = []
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
	_cursors.append(_tile_cursor)
	_cursor_mat.set_shader_parameter("tint", Color(1.0, 0.96, 0.75, 0.95))
	_cursor_bad_mat = _cursor_mat.duplicate()
	_cursor_bad_mat.set_shader_parameter("tint", Color(1.0, 0.45, 0.38, 0.6))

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

## (The B key belongs to the UI build menu, which calls enter_build_mode(); producer decision.)

## Plays a sound through the Audio team's bank if it exists (silently does nothing otherwise).
static var _audio = null
static var _audio_checked := false
static func sfx(sound: String, pos = null) -> void:
	if not _audio_checked:
		_audio_checked = true
		if ResourceLoader.exists("res://src/audio/audio.gd"):
			var sc = load("res://src/audio/audio.gd")
			if sc is GDScript and sc.can_instantiate(): _audio = sc
	if _audio: _audio.play(sound, pos)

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
	if p.has("signal"):
		var sg: Array = p.signal
		match String(sg[0]):
			"crop_planted": crop_planted.emit(String(sg[1]))
			"crop_harvested": crop_harvested.emit(String(sg[1]), int(sg[2]))
			"building_placed": building_placed.emit(String(sg[1]))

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

## Validates a tile action. Returns "" when allowed, else a friendly reason.
## Tiles only exist inside soil the owner placed (garden_plot / garden_bed / quality_bed).
func check_tile(action: String, pid: int, t: Vector2i, who: String, arg := "") -> String:
	if pid < 0 or pid >= Layout.PLOTS.size(): return "That's not farmland."
	if t.x < 0 or t.y < 0 or t.x >= TILES or t.y >= TILES: return "That's not farmland."
	var owner_name := plot_owner(pid)
	var tile := get_tile(pid, t.x, t.y)
	var no_soil := "Place a garden plot or bed first — crops only grow in soil."
	match action:
		"till", "plant", "clear":
			if owner_name == "": return "Claim this plot first."
			if owner_name != who: return "Only %s can do that here." % owner_name
			if tile.is_empty(): return no_soil
			if action == "till":
				if String(tile.get("crop", "")) != "": return "Something is growing here."
				if bool(tile.get("tilled", false)): return "Already tilled."
			elif action == "plant":
				if not bool(tile.get("tilled", false)): return "Till the soil first."
				if String(tile.get("crop", "")) != "": return "Something is already growing here."
				if not CropData.has(arg): return "Those aren't seeds."
			else:
				if String(tile.get("crop", "")) == "": return "Nothing to clear."
		"water":
			if owner_name == "" or tile.is_empty(): return "Nothing to water here."
			if not can_help(pid, who): return "%s hasn't asked for help." % owner_name
			if not bool(tile.get("tilled", false)) and String(tile.get("crop", "")) == "": return "Till the soil before watering."
			if bool(tile.get("watered", false)): return "Already watered today."
		"harvest":
			if not can_help(pid, who): return "That's not your crop."
			if not CropData.is_ripe(String(tile.get("crop", "")), float(tile.get("days", 0))): return "It isn't ready yet."
		_:
			return "?"
	return ""

## Public helpers (go through the host). Gameplay code normally uses the *_with(player) versions.
func till(pid: int, tx: int, tz: int) -> void: _send("_rq_tiles", [pid, [tx, tz], "till", ""])
func plant(pid: int, tx: int, tz: int, crop: String) -> void: _send("_rq_tiles", [pid, [tx, tz], "plant", crop])
func water(pid: int, tx: int, tz: int) -> void: _send("_rq_tiles", [pid, [tx, tz], "water", ""])
func harvest(pid: int, tx: int, tz: int) -> void: _send("_rq_tiles", [pid, [tx, tz], "harvest", ""])
func clear_tile(pid: int, tx: int, tz: int) -> void: _send("_rq_tiles", [pid, [tx, tz], "clear", ""])

## Host: apply one action to many tiles. coords = flat [x0, z0, x1, z1, ...].
## Invalid tiles are skipped; only if none succeed does the actor get a warning.
@rpc("any_peer", "call_remote", "reliable")
func _rq_tiles(pid: int, coords: Array, action: String, arg: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var tiles: Dictionary = plot_data(pid).tiles if pid >= 0 and pid < Layout.PLOTS.size() else {}
	var changes := {}
	var grant := {"xp": {}, "add": {}, "remove": {}}
	var first_err := ""
	var i := 0
	while i + 1 < coords.size():
		var t := Vector2i(int(coords[i]), int(coords[i + 1]))
		i += 2
		var err := check_tile(action, pid, t, who, arg)
		if err != "":
			if first_err == "": first_err = err
			continue
		var key := tile_key(t.x, t.y)
		var d: Dictionary = tiles[key]
		match action:
			"till":
				d.tilled = true
				_add_to(grant.xp, "farming", CropData.XP_TILL)
			"plant":
				d.crop = arg
				d.days = 0.0
				_add_to(grant.remove, CropData.seed_for(arg), 1)
				_add_to(grant.xp, "farming", CropData.XP_PLANT)
				grant["signal"] = ["crop_planted", arg]
			"water":
				d.watered = true
				_add_to(grant.xp, "farming", CropData.XP_WATER)
			"harvest":
				var crop := String(d.crop)
				var c := CropData.get_crop(crop)
				var qty := randi_range(int(c["yield"][0]), int(c["yield"][1]))
				var lvl := int(arg) if arg.is_valid_int() else 1
				_add_to(grant.add, crop, qty)
				if randf() < float(c.get("seed_chance", 0.1)) + 0.01 * lvl:
					_add_to(grant.add, CropData.seed_for(crop), 1)
				_add_to(grant.xp, "farming", int(c.xp))
				grant["signal"] = ["crop_harvested", crop, qty]
				var back := CropData.days_after_harvest(crop)
				if back < 0:
					d.crop = ""
					d.days = 0.0
					d.tilled = false   # re-till after harvest (SPEC v2 C)
				else:
					d.days = back
			"clear":
				d.crop = ""
				d.days = 0.0
		changes[key] = d
	if changes.is_empty():
		if first_err != "": _grant(peer, {"fail": first_err})
		return
	_apply_tile_changes.rpc(pid, changes, action, peer)
	_grant(peer, grant)

static func _add_to(d: Dictionary, k: String, n: int) -> void:
	d[k] = int(d.get(k, 0)) + n

@rpc("authority", "call_local", "reliable")
func _apply_tile_changes(pid: int, changes: Dictionary, fx: String, peer: int) -> void:
	var tiles: Dictionary = plot_data(pid).tiles
	var pl: Node3D = Net.player_nodes.get(peer, null)
	var n := 0
	for key in changes:
		var d: Dictionary = changes[key]
		if d.is_empty(): tiles.erase(key)
		else: tiles[key] = d
		plot_nodes[pid].set_tile(key, d, fx)
		if n == 0:
			var kxz: PackedStringArray = String(key).split(",")
			var sp := Layout.tile_center(pid, int(kxz[0]), int(kxz[1]))
			match fx:
				"till": sfx("till", sp)
				"plant": sfx("plant", sp)
				"water": sfx("watering", sp)
				"harvest": sfx("harvest", sp)
		if fx == "water" and n < 9:
			n += 1
			var xz: PackedStringArray = String(key).split(",")
			var to := Layout.tile_center(pid, int(xz[0]), int(xz[1]))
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
## Watered crops grow 1 day (+ the bed's grow bonus, e.g. quality_bed 0.25).
static func grow_tiles(tiles: Dictionary) -> void:
	for k in tiles:
		var t: Dictionary = tiles[k]
		var crop := String(t.get("crop", ""))
		var d := float(t.get("days", 0.0))
		if crop != "" and bool(t.get("watered", false)) and not CropData.is_ripe(crop, d):
			d = minf(d + 1.0 + float(t.get("q", 0.0)), float(CropData.get_crop(crop).days))
		t["days"] = d
		t["watered"] = false

@rpc("authority", "call_local", "reliable")
func _apply_tiles(pid: int, tiles: Dictionary) -> void:
	plot_data(pid).tiles = tiles
	plot_nodes[pid].sync_tiles(tiles)

## Host API for Weather: rain waters every tilled/planted soil tile on every plot.
func water_all_outdoor_soil() -> void:
	if not Net.is_host(): return
	for pid in Layout.PLOTS.size():
		var tiles: Dictionary = plot_data(pid).tiles
		var any := false
		for k in tiles:
			var t: Dictionary = tiles[k]
			if (bool(t.get("tilled", false)) or String(t.get("crop", "")) != "") and not bool(t.get("watered", false)):
				t["watered"] = true
				any = true
		if any: _apply_tiles.rpc(pid, tiles)

## Host API for Events ("harvest blessing"): every planted crop grows `days` (default 1) right now.
## only_pid = -1 → all plots.
func bless_crops(days := 1.0, only_pid := -1) -> int:
	if not Net.is_host(): return 0
	var grown := 0
	for pid in Layout.PLOTS.size():
		if only_pid >= 0 and pid != only_pid: continue
		var tiles: Dictionary = plot_data(pid).tiles
		var any := false
		for k in tiles:
			var t: Dictionary = tiles[k]
			var crop := String(t.get("crop", ""))
			if crop == "" or CropData.is_ripe(crop, float(t.get("days", 0))): continue
			t["days"] = minf(float(t.get("days", 0)) + days, float(CropData.get_crop(crop).days))
			any = true
			grown += 1
		if any:
			_apply_tiles.rpc(pid, tiles)
			for k in tiles:
				if String(tiles[k].get("crop", "")) != "":
					var xz: PackedStringArray = String(k).split(",")
					_fx_pop.rpc(Layout.tile_center(pid, int(xz[0]), int(xz[1])))
	return grown

## Host API for Events: the giant crop on this tile was harvested (Events paid the haul) — clear the small crop.
func giant_crop_done(pid: int, tx: int, tz: int) -> void:
	if not Net.is_host(): return
	var key := tile_key(tx, tz)
	var t: Dictionary = plot_data(pid).tiles.get(key, {})
	if t.is_empty(): return
	t.crop = ""
	t.days = 0.0
	t.tilled = false
	_apply_tile_changes.rpc(pid, {key: t}, "harvest", 1)

## True while Events has a giant crop sitting on this tile (its small crop model is hidden).
func has_giant(pid: int, key: String) -> bool:
	var ev = GameState.world.get("events", {})
	return ev is Dictionary and ev.get("giant", {}) is Dictionary and ev.get("giant", {}).has("%d:%s" % [pid, key])

@rpc("authority", "call_local", "reliable")
func _fx_pop(pos: Vector3) -> void:
	FarmFx.pop(self, pos, Color(1.0, 0.9, 0.5))

# ---------------------------------------------------------------- tools, tiers, water
func tool_kind(item_id: String) -> String:
	if item_id == "": return ""
	var it := ItemDB.get_item(item_id)
	var tool := String(it.get("tool", ""))
	var base := String(it.get("base_tool", item_id))
	if tool == "hoe" or base == "hoe" or item_id.begins_with("hoe"): return "till"
	if tool == "watering_can" or base == "watering_can" or item_id.begins_with("watering_can"): return "water"
	if tool == "hammer" or item_id == "hammer": return "hammer"
	if CropData.crop_for_seed(item_id) != "": return "plant"
	if BuildCatalogue.has(String(it.get("buildable", item_id))): return "place"
	return ""

## Tier 1..5 of a tool item (ItemDB `tier`, else from the id suffix).
func tool_tier(item_id: String) -> int:
	var it := ItemDB.get_item(item_id)
	if it.has("tier"): return clampi(int(it.tier), 1, 5)
	for i in ["_copper", "_iron", "_gold", "_starsteel"].size():
		if item_id.ends_with(["_copper", "_iron", "_gold", "_starsteel"][i]): return i + 2
	return 1

func tool_model(item_id: String) -> String:
	var it := ItemDB.get_item(item_id)
	var path := String(it.get("model", ""))
	if path == "" or not ResourceLoader.exists(path):
		path = TOOL_PATHS.get(String(it.get("base_tool", item_id)), TOOL_PATHS.get(item_id, ""))
	return path if ResourceLoader.exists(path) else ""

## Watering can: current water and capacity (-1 = unlimited) for the best can in the bag.
func water_capacity() -> int:
	var can := best_usable_tool("watering_can")
	if can == "": return 0
	return CropData.CAN_CAPACITY[tool_tier(can)]

## Best tool of a kind ("hoe" / "watering_can") the player may use (Gameplay's level gates).
func best_usable_tool(kind: String) -> String:
	var tiers_path := "res://src/gameplay/tiers.gd"
	if ResourceLoader.exists(tiers_path):
		var gt = load(tiers_path)
		if gt and gt.has_method("best_usable"):
			return String(gt.best_usable(kind).get("id", ""))
	var best := ""
	for sl in Inventory.slots:
		if sl is Dictionary and not sl.is_empty() and tool_kind(String(sl.id)) == ("till" if kind == "hoe" else "water"):
			var t := tool_tier(String(sl.id))
			if Skills.level("farming") >= CropData.TIER_LEVEL[t] and (best == "" or t > tool_tier(best)): best = String(sl.id)
	return best

## For the HUD water meter: {"level", "capacity"} (capacity -1 = unlimited, level -1 then too).
func get_water() -> Dictionary:
	return {"level": water_level(), "capacity": water_capacity()}

func water_level() -> int:
	var cap := water_capacity()
	if cap < 0: return -1
	return clampi(int(GameState.profile.get("farm_water", cap)), 0, cap)

func _set_water(n: int) -> void:
	GameState.profile["farm_water"] = n
	water_changed.emit(water_level(), water_capacity())

## True if the player is aiming at water or standing by a well (village well or a placed one).
func can_refill_at(player) -> bool:
	if player == null: return false
	var aim: Vector3 = player.get_aim_point() if player.has_method("get_aim_point") else player.global_position
	var w := get_node_or_null("../World")
	if w and w.has_method("is_water"):
		for p in [aim, aim + (aim - player.global_position) * 0.8]:
			if w.is_water(p.x, p.z): return true
	if w and w.has_method("get_marker"):
		var wp = w.get_marker("well")
		if wp is Vector3 and wp != Vector3.ZERO and wp.distance_to(player.global_position) < 4.0: return true
	for p in plot_nodes:
		for b in p.buildings.values():
			if b.bid == "well" and b.global_position.distance_to(player.global_position) < 4.5: return true
	return false

func refill_with(player) -> void:
	var cap := water_capacity()
	if cap == 0: return
	if cap > 0 and water_level() >= cap:
		Events.toast.emit("Your watering can is already full.", "info")
		return
	_working = true
	await _act(player, player.get_aim_point() if player.has_method("get_aim_point") else player.global_position,
		"Interact", tool_model(_best_can()), 0.4, 0.9, func(): pass)
	_set_water(cap if cap > 0 else 0)
	sfx("refill", player.global_position)
	FarmFx.splash(self, player.get_aim_point() if player.has_method("get_aim_point") else player.global_position)
	Events.toast.emit("Watering can filled (%s)." % ("∞" if cap < 0 else "%d/%d" % [cap, cap]), "good")
	_working = false

func _best_can() -> String:
	return best_usable_tool("watering_can")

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

## Tiles (Vector2i) a tool item covers when `player` aims, in work order.
func pattern_tiles(player, item_id: String) -> Array:
	var tgt := target_tile(player)
	if int(tgt.get("pid", -1)) < 0: return []
	var kind := tool_kind(item_id)
	var tier := tool_tier(item_id)
	var pattern := "1"
	if kind == "till": pattern = CropData.HOE_PATTERN[tier]
	elif kind == "water": pattern = CropData.CAN_PATTERN[tier]
	var origin: Vector2i = tgt.tile
	var fwd := Vector2i(0, -1)
	if player:
		var f: Vector3 = Vector3(tgt.pos) - player.global_position
		if f.length() < 0.2: f = -player.global_transform.basis.z
		fwd = Vector2i(int(signf(f.x)), 0) if absf(f.x) > absf(f.z) else Vector2i(0, int(signf(f.z)))
	var right := Vector2i(-fwd.y, fwd.x)
	var out := []
	for o in CropData.pattern_offsets(pattern):
		var t: Vector2i = origin + right * o.x + fwd * o.y
		if t.x >= 0 and t.y >= 0 and t.x < TILES and t.y < TILES: out.append(t)
	return out

## Do the selected tool's action on the tile(s) in front of `player` (animation + host request).
func use_tool_with(player, item_id: String, silent: bool) -> bool:
	if _working: return false
	var selected_id := item_id
	var kind := tool_kind(item_id)
	var tgt := target_tile(player)
	var who := name_of(player)
	var arg := ""
	var warn := func(msg: String):
		if not silent and _warn_cd <= 0.0:
			_warn_cd = 1.2
			Events.toast.emit(msg, "warn")
	var it := ItemDB.get_item(item_id)
	if kind in ["till", "water"]:
		var need := int(it.get("level", CropData.TIER_LEVEL[tool_tier(item_id)]))
		if Skills.level("farming") < need:
			# too advanced: fall back to the best tier this player can use (Gameplay level gates)
			var fallback := best_usable_tool("hoe" if kind == "till" else "watering_can")
			if fallback == "":
				warn.call("You need Farming %d to use the %s." % [need, it.get("name", item_id)])
				return false
			if not silent and _warn_cd <= 0.0:
				_warn_cd = 3.0
				Events.toast.emit("Farming %d needed for the %s — using your %s." % [need, it.get("name", item_id), ItemDB.display_name(fallback)], "info")
			item_id = fallback
			it = ItemDB.get_item(item_id)
	if kind == "water" and can_refill_at(player):
		if silent: return false
		await refill_with(player)
		return true
	if kind == "plant":
		arg = CropData.crop_for_seed(item_id)
		if not Inventory.has(item_id): return false
		if Skills.level("farming") < CropData.level_for(arg):
			warn.call("You need Farming %d to plant %s." % [CropData.level_for(arg), CropData.get_crop(arg).name])
			return false
	var pid: int = tgt.get("pid", -1)
	if pid < 0: return false
	var tiles := pattern_tiles(player, item_id) if kind != "plant" else [tgt.tile]
	var ok := []
	var first_err := ""
	for t in tiles:
		var err := check_tile(kind, pid, t, who, arg)
		if err == "": ok.append(t)
		elif first_err == "": first_err = err
	if kind == "water" and not ok.is_empty():
		var lvl := water_level()
		if lvl == 0:
			warn.call("Your watering can is empty — refill it at the well or any water.")
			return false
		if lvl > 0 and ok.size() > lvl: ok.resize(lvl)
	if ok.is_empty():
		if pid >= 0: warn.call(first_err)
		return false
	_working = true
	_hold_item = selected_id
	var coords := []
	for t in ok: coords.append_array([t.x, t.y])
	var tier := tool_tier(item_id)
	var speed: float = CropData.TOOL_SPEED[tier] if kind != "plant" else 1.0
	var anim: String = {"till": "2H_Melee_Attack_Chop", "water": "Use_Item", "plant": "Interact"}[kind]
	var held: String = tool_model(item_id) if kind != "plant" else (FarmModels.seed_bag_path() if ResourceLoader.exists(FarmModels.seed_bag_path()) else "")
	var impact: float = {"till": 0.5, "water": 0.3, "plant": 0.45}[kind]
	var send := func():
		if kind == "water" and water_level() > 0:
			_set_water(water_level() - ok.size())
		_send("_rq_tiles", [pid, coords, kind, arg])
	if kind == "till" and player and player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		var fired := [false]
		var on_hit := func(_a = null, _b = null):
			if not fired[0]:
				fired[0] = true
				send.call()
		player.connect("tool_impact", on_hit, CONNECT_ONE_SHOT)
		await player.play_tool_swing("hoe", tgt.pos)
		if not fired[0]:
			if player.is_connected("tool_impact", on_hit): player.disconnect("tool_impact", on_hit)
			on_hit.call()
	else:
		# face the aimed tile (not the pattern centre) so the player's aim doesn't drift between uses
		await _act(player, tgt.pos, anim, held, impact * speed, speed, send)
	_working = false
	return true

## Plays `anim` on the player and fires `on_impact` part-way through. Awaitable.
## speed < 1 plays a shorter action (higher tool tiers).
func _act(player, at: Vector3, anim: String, held: String, impact: float, speed: float, on_impact: Callable) -> void:
	if player and player.has_method("play_action"):
		if player.has_method("face_towards"): player.face_towards(at)
		var state := [false]
		var dur := -1.0
		if speed < 0.99:
			dur = _anim_length(anim) * speed
		var run := func():
			await player.play_action(anim, dur, held)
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

func _anim_length(anim: String) -> float:
	var path := "res://src/player/character_model.gd"
	if ResourceLoader.exists(path):
		var sc = load(path)
		if sc and sc.has_method("anim_length"):
			return float(sc.anim_length(anim))
	return 1.0

## Harvest (called by a ripe CropTile's interact()).
func harvest_with(player, pid: int, tx: int, tz: int) -> void:
	var err := check_tile("harvest", pid, Vector2i(tx, tz), name_of(player))
	if err != "":
		Events.toast.emit(err, "warn")
		return
	var lvl := str(Skills.level("farming"))
	await _act(player, Layout.tile_center(pid, tx, tz), "PickUp", "", 0.45, 1.0,
		func(): _send("_rq_tiles", [pid, [tx, tz], "harvest", lvl]))

# ================================================================= per-frame (hold-to-work, tile cursor, lights)
func _process(delta: float) -> void:
	_warn_cd = maxf(0.0, _warn_cd - delta)
	_light_cd -= delta
	if _light_cd <= 0.0:
		_light_cd = 2.0
		for p in plot_nodes:
			p.update_lights()
			for t in p.tiles.values():
				if t.crop_id() != "": t.refresh_giant()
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
	var shown := 0
	if me != null and not build_mode.active and kind in ["till", "water", "plant"] and not (kind == "water" and can_refill_at(me)):
		var tgt := target_tile(me)
		var pid: int = tgt.get("pid", -1)
		var who := my_name()
		if pid >= 0 and (is_owner(pid, who) or (kind == "water" and can_help(pid, who))):
			var tiles: Array = pattern_tiles(me, sel) if kind != "plant" else [tgt.tile]
			var crop := CropData.crop_for_seed(sel)
			for t in tiles:
				if get_tile(pid, t.x, t.y).is_empty() and tiles.size() > 1: continue
				var err := check_tile(kind, pid, t, who, crop)
				var c := _cursor(shown)
				c.visible = true
				c.global_position = Layout.tile_center(pid, t.x, t.y) + Vector3(0, 0.22, 0)
				c.material_override = _cursor_mat if err == "" else _cursor_bad_mat
				shown += 1
	for i in range(shown, _cursors.size()):
		_cursors[i].visible = false

func _cursor(i: int) -> MeshInstance3D:
	while _cursors.size() <= i:
		var c: MeshInstance3D = _tile_cursor.duplicate()
		add_child(c)
		_cursors.append(c)
	return _cursors[i]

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
	var housing := get_node_or_null("../Housing")
	var indoors: bool = e.get("category", "") == "furniture" and housing != null and housing.has_method("is_inside") and housing.is_inside(pos)
	if not indoors:
		if house_reserve_rect(pid).intersects(test) and not (housing and housing.has_method("blocks_rect")):
			return "That spot is kept free for your house"
		if housing and housing.has_method("blocks_rect") and housing.blocks_rect(pid, test):
			return "Your house is in the way"
		if housing and housing.has_method("is_area_blocked") and housing.is_area_blocked(pid, test):
			return "Your house is in the way"
	var soil := int(e.get("soil", 0)) > 0
	for uid in plot_data(pid).buildings:
		if uid == ignore_uid: continue
		var b: Dictionary = plot_data(pid).buildings[uid]
		var be := BuildCatalogue.get_entry(String(b.id))
		if not soil and int(be.get("soil", 0)) == 0 and bool(be.get("floor", false)) != bool(e.get("floor", false)):
			continue  # rugs can go under/over furniture
		var t2 := test
		if bool(be.get("fence", false)) and bool(e.get("fence", false)):
			# fence pieces may overlap at their posts (shrink along the length only)
			t2 = r.grow_individual(-0.35, -0.12, -0.35, -0.12) if r.size.x >= r.size.y else r.grow_individual(-0.12, -0.35, -0.12, -0.35)
		if building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot)).intersects(t2):
			return "Something's in the way"
	return ""

## 7×7 m area at the plot's north-centre kept free for the Housing team's starter house.
func house_reserve_rect(pid: int) -> Rect2:
	var r := Layout.plot_rect(pid)
	return Rect2(r.get_center().x - 3.5, r.position.y, 7.0, 7.0)

## For Housing / others: is this world-XZ rect free of farm objects on the plot?
func is_area_free(pid: int, rect: Rect2) -> bool:
	for uid in plot_data(pid).buildings:
		var b: Dictionary = plot_data(pid).buildings[uid]
		if building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot)).intersects(rect):
			return false
	return true

## Tile keys a soil buildable covers at (x, z).
func soil_tile_keys(pid: int, id: String, x: float, z: float) -> Array:
	var n := int(BuildCatalogue.get_entry(id).get("soil", 0))
	var out := []
	if n <= 0: return out
	var c := Layout.tile_at(pid, Vector3(x, 0, z))
	var h := n / 2
	for dx in range(-h, n - h):
		for dz in range(-h, n - h):
			out.append(tile_key(c.x + dx, c.y + dz))
	return out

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
	if BuildCatalogue.get_entry(id).get("item_only", false) and not from_item:
		_grant(peer, {"fail": "You need a %s from the shop." % BuildCatalogue.get_entry(id).name})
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
	grant["signal"] = ["building_placed", id]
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
	for k in soil_tile_keys(pid, String(b.id), float(b.x), float(b.z)):
		if String(plot_data(pid).tiles.get(k, {}).get("crop", "")) != "":
			_grant(peer, {"fail": "Harvest the crops in it first."})
			return
	_apply_building.rpc(pid, uid, {}, "remove")  # (apply erases it and its soil tiles)
	_grant(peer, {"add": {String(b.id): 1}})

@rpc("authority", "call_local", "reliable")
func _apply_building(pid: int, uid: String, b: Dictionary, fx: String) -> void:
	var blds: Dictionary = plot_data(pid).buildings
	var old: Dictionary = blds.get(uid, {})
	if b.is_empty(): blds.erase(uid)
	else: blds[uid] = b
	plot_nodes[pid].set_building(uid, b, fx)
	if fx == "place": sfx("build_pop", Vector3(float(b.x), 0, float(b.z)))
	elif fx == "remove" and not old.is_empty(): sfx("build_remove", Vector3(float(old.x), 0, float(old.z)))
	# soil beds own their tiles
	var tiles: Dictionary = plot_data(pid).tiles
	if b.is_empty() and not old.is_empty():
		for k in soil_tile_keys(pid, String(old.id), float(old.x), float(old.z)):
			tiles.erase(k)
			plot_nodes[pid].set_tile(k, {}, "")
	elif not b.is_empty():
		var bonus := float(BuildCatalogue.get_entry(String(b.id)).get("grow_bonus", 0.0))
		for k in soil_tile_keys(pid, String(b.id), float(b.x), float(b.z)):
			if not tiles.has(k):
				tiles[k] = {"soil": uid, "tilled": false, "crop": "", "days": 0.0, "watered": false, "q": bonus}
			plot_nodes[pid].set_tile(k, tiles[k], "soil" if fx == "place" else "")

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

## Local player goes to bed (bed interact; Housing's starter bed calls this too).
## Uses the Animation team's hv/bed_* clips: stand beside the bed, back to it, headboard on the left.
func sleep_with(player, bed: Node3D) -> void:
	if not is_bedtime():
		Events.toast.emit("You're not tired yet — come back in the evening.", "info")
		return
	_sleeping_local = true
	var acts: bool = player != null and player.has_method("play_action")
	if acts and bed:
		var side: Vector3 = bed.bed_side_point() if bed.has_method("bed_side_point") else bed.global_position + bed.global_transform.basis.x * 1.8
		var away := side + (side - bed.global_position) * Vector3(1, 0, 1)
		player.global_position = Vector3(side.x, player.global_position.y, side.z)
		if player.has_method("face_towards"): player.face_towards(away)
	if acts:
		await player.play_action("hv/bed_get_in", -1)
	_send("_rq_sleep", [])
	if acts:
		await player.play_action("hv/bed_sleep", 2.6)
		await player.play_action("hv/bed_get_out", -1)
	_sleeping_local = false

## Sit on a chair/couch with the hv/sit_bench_* clips (back to the seat).
func sit_with(player, seat: Node3D) -> void:
	if player == null or not player.has_method("play_action"): return
	var front: Vector3 = seat.seat_front_point() if seat.has_method("seat_front_point") else seat.global_position
	player.global_position = Vector3(front.x, player.global_position.y, front.z)
	if player.has_method("face_towards"):
		player.face_towards(front + (front - seat.global_position) * Vector3(1, 0, 1))
	await player.play_action("hv/sit_bench_down", -1)
	await player.play_action("hv/sit_bench_idle", 8.0, "", false)
	await player.play_action("hv/sit_bench_up", -1)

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
