class_name FarmManager
extends Node3D
## Farm & Build entry point → node "Farm" under WorldRoot (group "farm").
## Owns: plot claiming, tile farming (till / plant / water / harvest, daily growth), building
## placement + pickup, chests (host-side storage), beds to lie on (decor, SPEC v11: no sleeping), home crafting stations.
##
## Networking (SPEC): every change is host-authoritative.
##   client → _rq_*.rpc_id(1, ...)  (host calls the same function directly)
##   host validates, mutates GameState.world.plots, broadcasts _apply_*.rpc(...) (call_local)
##   host → _grant(peer, {...}) gives items / XP / consumes inventory on the acting client.
## World layout: GameState.world.plots[str(id)] = {owner, perms, share, log, log_n, tiles: {"x,z": tile}, buildings: {uid: b}}
##   perms = {"<name>": {farm, place, move, remove, build, stations}, "_default": {...}} (see FarmPerms)
##   GameState.world.farm_returned = {"<name>": {item: qty}}   Returned Items box per character
##   GameState.world.farm_storage  = {"<name>": [{id, qty}, ...]} personal storage pool (SPEC v7.2)
##   tile = {"crop": String, "days": int, "watered": bool}
##   b    = {"id": buildable_id, "x": float, "z": float, "rot": float(deg), "owner": placer name}

signal chest_changed(uid: String)                   # kept for the chest panel ("" = your pool changed)
signal storage_changed                              # local character's storage pool changed
signal display_changed(uid: String)                 # a collector display's contents changed
signal water_changed(current: int, capacity: int)   # watering can (local); capacity -1 = unlimited
signal crop_planted(crop_id: String)                # local player's actions only (for Quests)
signal crop_harvested(crop_id: String, qty: int)
signal building_placed(buildable_id: String)
signal perms_changed(plot_id: int)                  # owner changed someone's permissions (all peers)
signal log_changed(plot_id: int)                    # activity log grew / entry restored
signal returned_changed                             # Returned Items boxes changed

const TILES := 16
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
var _working_since := 0
var open_chest_uid := ""        # last chest the local player opened (for chest_changed)
var _hold_item := ""
var _warn_cd := 0.0
var _light_cd := 0.0
var _open_panels: Dictionary = {}     # UI panels currently open (from Events.ui_panel_toggled)
var _lie_phase := 0          # local player on a bed: 0 no, 1 getting in, 2 lying, 3 getting out
var _lie_player = null
var _lie_stand := Vector3.ZERO  # where the player stood beside the bed (they return here on get-up)

# ================================================================= setup
func _ready() -> void:
	add_to_group("farm")
	_register_items()
	_ensure_inputs()
	_ensure_world()
	for i in plot_count():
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
	Events.time_changed.connect(_on_time_changed)
	Events.ui_panel_toggled.connect(_on_panel_toggled)
	# SPEC v27: item hand-overs (storage, displays, placing) go through the journaled Authority handshake
	Authority.register("farm", _auth_deposit)
	Authority.register_apply("farm", _apply_grant)
	Authority.overflow_sink = _auth_sink

func _register_items() -> void:
	for d in CropData.item_defs() + BuildCatalogue.item_defs():
		if not ItemDB.has(d.id):
			ItemDB.register(d)

func _ensure_inputs() -> void:
	var keys := {"build_mode": KEY_B, "rotate_build": KEY_R, "build_remove": KEY_X, "build_free": KEY_Z}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[a]
			InputMap.action_add_event(a, ev)

func _ensure_world() -> void:
	if not GameState.world.has("plots"):
		GameState.world["plots"] = {}
	for i in plot_count():
		plot_data(i)
	if not GameState.world.has("farm_tick"):
		GameState.world["farm_tick"] = {"morning": _morning_index()}
	migrate_world()

## Move any old per-chest contents into personal pools (safe to call repeatedly, e.g. after loading).
func migrate_world() -> void:
	for i in plot_count():
		var p := plot_data(i)
		for uid in p.buildings:
			var b: Dictionary = p.buildings[uid]
			if b.has("store") or b.has("stores"): _migrate_chest(p, b)

## World dict for a plot (created on demand, normalised after JSON loads).
func plot_data(pid: int) -> Dictionary:
	var plots: Dictionary = GameState.world.get("plots", {})
	if not GameState.world.has("plots"): GameState.world["plots"] = plots
	var k := str(pid)
	if not plots.has(k) or not (plots[k] is Dictionary):
		plots[k] = {"owner": "", "tiles": {}, "buildings": {}}
	var p: Dictionary = plots[k]
	if not p.has("owner"): p["owner"] = ""
	if not p.has("tiles"): p["tiles"] = {}
	if not p.has("buildings"): p["buildings"] = {}
	if not p.has("perms"): _migrate_plot(p)
	return p

## Older saves: "help" flag → default preset; old chest contents → the owners' storage pools.
func _migrate_plot(p: Dictionary) -> void:
	var def := "helper" if bool(p.get("help", true)) else "visitor"
	p["perms"] = {"_default": FarmPerms.preset(def)}
	p.erase("help")
	if not p.has("share"): p["share"] = FarmPerms.DEFAULT_SHARE
	if not p.has("log"): p["log"] = []
	for uid in p.buildings:
		_migrate_chest(p, p.buildings[uid])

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
	if _test_names.has(peer): return String(_test_names[peer])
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
	if pid < 0 or pid >= plot_count(): return ""
	return String(plot_data(pid).owner)

func plot_of(who: String) -> int:
	for i in plot_count():
		if plot_owner(i) == who and who != "": return i
	return -1

## SPEC API: plot id owned by the local character, -1 if none.
func my_plot_id() -> int:
	return plot_of(my_name())

func is_owner(pid: int, who: String) -> bool:
	return pid >= 0 and who != "" and plot_owner(pid) == who

# ================================================================= permissions (SPEC v7)
## THE permission check (Housing/Gameplay/UI use it too). action: farm | place | move | remove | build | stations
## ("storage" is accepted and always true: chests are personal). Owners can do everything on their plot.
func can(pid: int, who: String, action: String) -> bool:
	if pid < 0 or pid >= plot_count() or who == "": return false
	var o := plot_owner(pid)
	if o == "": return false
	if o == who: return true
	if action in ["storage", "sit", "sleep", "visit"]: return true
	return bool(perms_for(pid, who).get(action, false))

## Effective flags for a character on a plot (their own entry, else the plot's default).
func perms_for(pid: int, who: String) -> Dictionary:
	var perms: Dictionary = plot_data(pid).perms
	if who == plot_owner(pid): return FarmPerms.preset("coowner")
	return FarmPerms.normalize(perms.get(who, perms.get("_default", FarmPerms.preset(FarmPerms.DEFAULT_PRESET))))

## True if `who` has their own entry (else they follow the default).
func has_custom_perms(pid: int, who: String) -> bool:
	return plot_data(pid).perms.has(who)

## Kept for older callers: may `who` farm here?
func can_help(pid: int, who: String) -> bool:
	return can(pid, who, "farm")

## Owner API (UI panel). name "_default" edits the default for everyone without their own entry.
func set_perms(pid: int, who: String, flags: Dictionary) -> void:
	_send("_rq_set_perms", [pid, who, FarmPerms.normalize(flags)])

func set_perm(pid: int, who: String, flag: String, on: bool) -> void:
	var f := perms_for(pid, who) if who != "_default" else FarmPerms.normalize(plot_data(pid).perms.get("_default", {}))
	f[flag] = on
	set_perms(pid, who, f)

func apply_preset(pid: int, who: String, preset_name: String) -> void:
	set_perms(pid, who, FarmPerms.preset(preset_name))

func set_default_preset(pid: int, preset_name: String) -> void:
	set_perms(pid, "_default", FarmPerms.preset(preset_name))

## Forget a visitor's custom entry (they fall back to the default).
func reset_perms(pid: int, who: String) -> void:
	_send("_rq_set_perms", [pid, who, {}])

func set_harvest_share(pid: int, share: float) -> void:
	_send("_rq_set_share", [pid, clampf(share, 0.0, 1.0)])

func harvest_share(pid: int) -> float:
	return float(plot_data(pid).get("share", FarmPerms.DEFAULT_SHARE))

@rpc("any_peer", "call_remote", "reliable")
func _rq_set_perms(pid: int, who: String, flags: Dictionary) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not is_owner(pid, peer_name(peer)) or who == "" or who == plot_owner(pid): return
	var perms: Dictionary = plot_data(pid).perms
	if flags.is_empty() and who != "_default": perms.erase(who)
	else: perms[who] = FarmPerms.normalize(flags)
	_apply_perms.rpc(pid, perms, harvest_share(pid))

@rpc("any_peer", "call_remote", "reliable")
func _rq_set_share(pid: int, share: float) -> void:
	if not Net.is_host(): return
	if not is_owner(pid, peer_name(_sender())): return
	plot_data(pid)["share"] = clampf(share, 0.0, 1.0)
	_apply_perms.rpc(pid, plot_data(pid).perms, harvest_share(pid))

@rpc("authority", "call_local", "reliable")
func _apply_perms(pid: int, perms: Dictionary, share: float) -> void:
	plot_data(pid)["perms"] = perms
	plot_data(pid)["share"] = share
	_plot_node(pid).sign_node.refresh()
	perms_changed.emit(pid)
	if _banner_pid == pid: _show_plot_banner(pid)   # live update for visitors standing there

## Names the owner may want to manage: session players + everyone with an entry + everyone in the log.
func known_visitors(pid: int) -> Array:
	var out := []
	for id in Net.players:
		var n := String(Net.players[id].get("name", ""))
		if n != "" and n != plot_owner(pid) and not n in out: out.append(n)
	for n in plot_data(pid).perms:
		if n != "_default" and not n in out: out.append(n)
	for e in plot_data(pid).log:
		var n := String(e.get("who", ""))
		if n != "" and n != plot_owner(pid) and not n in out: out.append(n)
	return out

# ---------------------------------------------------------------- activity log + restore
## Owner-viewable log, newest last: [{n, t (total game minutes), who, what, id, uid, undo?, restored?}]
func get_log(pid: int) -> Array:
	return plot_data(pid).log.duplicate(true)

func _log(pid: int, who: String, what: String, id: String, uid := "", undo := {}) -> void:
	if not Net.is_host() or pid < 0: return
	var p := plot_data(pid)
	var n := int(p.get("log_n", 0)) + 1
	p["log_n"] = n
	var e := {"n": n, "t": GameState.total_minutes(), "ut": int(Time.get_unix_time_from_system()), "who": who, "what": what, "id": id, "uid": uid}
	if not undo.is_empty(): e["undo"] = undo
	_apply_log.rpc(pid, e)

@rpc("authority", "call_local", "reliable")
func _apply_log(pid: int, e: Dictionary) -> void:
	var lg: Array = plot_data(pid).log
	if lg.is_empty() or int(lg[-1].get("n", 0)) != int(e.n): lg.append(e)
	while lg.size() > FarmPerms.LOG_MAX: lg.pop_front()
	plot_data(pid)["log_n"] = maxi(int(plot_data(pid).get("log_n", 0)), int(e.n))
	log_changed.emit(pid)

## Entries the owner can still undo: removals/moves by others within one in-game day, not yet restored.
func restorable(pid: int) -> Array:
	var out := []
	var now := GameState.total_minutes()
	for e in plot_data(pid).log:
		if e.has("undo") and not bool(e.get("restored", false)) and now - int(e.t) <= FarmPerms.UNDO_WINDOW_MIN:
			out.append(e.duplicate(true))
	return out

func restore(pid: int, entry_n: int) -> void:
	# the owner's own bag may have to supply the item if they already collected it from the Returned box
	_send("_rq_restore", [pid, entry_n])

@rpc("any_peer", "call_remote", "reliable")
func _rq_restore(pid: int, entry_n: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	if not is_owner(pid, who): return
	var e: Dictionary = {}
	for x in plot_data(pid).log:
		if int(x.n) == entry_n: e = x
	if e.is_empty() or not e.has("undo") or bool(e.get("restored", false)):
		_grant(peer, {"fail": "Nothing to restore."})
		return
	if GameState.total_minutes() - int(e.t) > FarmPerms.UNDO_WINDOW_MIN:
		_grant(peer, {"fail": "That was more than a day ago."})
		return
	var u: Dictionary = e.undo
	var grant := {}
	match String(u.kind):
		"remove":
			var b: Dictionary = u.b.duplicate(true)
			var uid := String(e.uid)
			if plot_data(pid).buildings.has(uid): uid = _new_uid()
			var err := check_place(pid, String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot), who, "", "place")
			if err != "":
				_grant(peer, {"fail": err})
				return
			var to := String(u.get("to", who))
			if _mail_take(to, String(b.id), 1):
				pass
			elif to == who:
				grant["remove"] = {String(b.id): 1}   # client checked it has one
			else:
				_grant(peer, {"fail": "%s already has it back." % to})
				return
			plot_data(pid).buildings[uid] = b
			_apply_building.rpc(pid, uid, b, "place")
		"move":
			var uid := String(e.uid)
			var b: Dictionary = plot_data(pid).buildings.get(uid, {})
			if b.is_empty():
				_grant(peer, {"fail": "It's no longer there."})
				return
			var f: Dictionary = u.from
			var err := check_place(pid, String(b.id), Vector3(float(f.x), 0, float(f.z)), float(f.rot), who, uid, "move")
			if err != "":
				_grant(peer, {"fail": err})
				return
			var nb := b.duplicate(true)
			nb.x = float(f.x)
			nb.z = float(f.z)
			nb.rot = float(f.rot)
			_apply_building.rpc(pid, uid, nb, "move")
	e["restored"] = true
	_apply_log_restored.rpc(pid, entry_n)
	grant["toast"] = "Restored."
	_grant(peer, grant)
	_mail_sync()

@rpc("authority", "call_local", "reliable")
func _apply_log_restored(pid: int, entry_n: int) -> void:
	for x in plot_data(pid).log:
		if int(x.n) == entry_n: x["restored"] = true
	log_changed.emit(pid)

# ---------------------------------------------------------------- Returned Items boxes (per character, world-wide)
func _mailboxes() -> Dictionary:
	if not (GameState.world.get("farm_returned", null) is Dictionary): GameState.world["farm_returned"] = {}
	return GameState.world.farm_returned

## {item_id: qty} waiting for `who` (default: me). Collect at any plot sign or via collect_returned().
func returned_items(who := "") -> Dictionary:
	return _mailboxes().get(who if who != "" else my_name(), {}).duplicate()

func returned_count(who := "") -> int:
	var n := 0
	var d := returned_items(who)
	for k in d: n += int(d[k])
	return n

func _mail_add(who: String, id: String, qty: int) -> void:
	if who == "" or qty <= 0: return
	var box: Dictionary = _mailboxes().get(who, {})
	box[id] = int(box.get(id, 0)) + qty
	_mailboxes()[who] = box
	_mail_sync()

func _mail_take(who: String, id: String, qty: int) -> bool:
	var box: Dictionary = _mailboxes().get(who, {})
	if int(box.get(id, 0)) < qty: return false
	box[id] = int(box[id]) - qty
	if int(box[id]) <= 0: box.erase(id)
	_mail_sync()
	return true

func _mail_sync() -> void:
	if Net.is_host(): _apply_mail.rpc(_mailboxes())

@rpc("authority", "call_local", "reliable")
func _apply_mail(boxes: Dictionary) -> void:
	GameState.world["farm_returned"] = boxes
	returned_changed.emit()
	for p in plot_nodes: p.sign_node.refresh()

func collect_returned() -> void:
	_send("_rq_collect", [])

@rpc("any_peer", "call_remote", "reliable")
func _rq_collect() -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var box: Dictionary = _mailboxes().get(who, {})
	if box.is_empty(): return
	_mailboxes().erase(who)
	_mail_sync()
	_grant_durable(peer, {"add": box, "toast": "Collected your returned items.", "toast_kind": "good"})

# ---------------------------------------------------------------- owner: send a visitor to the plot edge
func push_visitor(pid: int, who: String) -> void:
	_send("_rq_push", [pid, who])

@rpc("any_peer", "call_remote", "reliable")
func _rq_push(pid: int, who: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not is_owner(pid, peer_name(peer)) or who == plot_owner(pid): return
	_log(pid, peer_name(peer), "asked to leave", who)
	var home := get_tree().get_first_node_in_group("home_plots")
	for id in Net.players:
		if String(Net.players[id].get("name", "")) == who:
			if home and home.has_method("send_peer_to_valley") and int(home.pid_of_peer(id)) == pid:
				# instanced plots (SPEC v12): the visitor goes back to the valley's Home Gate
				home.send_peer_to_valley(id)
				_grant(id, {"toast": "%s asked you to head home for now." % plot_owner(pid)})
			elif id == Net.my_id(): _apply_push(pid)
			else: _apply_push.rpc_id(id, pid)

@rpc("authority", "call_remote", "reliable")
func _apply_push(pid: int) -> void:
	var me := local_player()
	if me == null: return
	var r := plot_rect(pid).grow(1.5)
	var p := Vector2(me.global_position.x, me.global_position.z)
	if not r.has_point(p): return
	# nearest edge, just outside
	var d := [p.x - r.position.x, r.end.x - p.x, p.y - r.position.y, r.end.y - p.y]
	var i := d.find(d.min())
	match i:
		0: p.x = r.position.x
		1: p.x = r.end.x
		2: p.y = r.position.y
		_: p.y = r.end.y
	me.global_position = Vector3(p.x, ground_height(p.x, p.y) + 0.1, p.y)
	Events.toast.emit("%s asked you to step off their farm for now." % plot_owner(pid), "info")

# ---------------------------------------------------------------- entering-plot banner
var _banner_pid := -2
var _banner_cd := 0.0

func _update_banner(delta: float) -> void:
	_banner_cd -= delta
	if _banner_cd > 0.0: return
	_banner_cd = 0.4
	var me := local_player()
	var pid := plot_at(me.global_position) if me else -1
	if pid == _banner_pid: return
	_banner_pid = pid
	if pid >= 0: _show_plot_banner(pid)

func _show_plot_banner(pid: int) -> void:
	var o := plot_owner(pid)
	if o == "" or o == my_name(): return
	overlay.show_banner("%s's Farm" % o, "You can: " + FarmPerms.summary(perms_for(pid, my_name())))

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
## Tests can impersonate other peers on the host: _test_names = {peer: name}, _test_sender = peer.
var _test_names: Dictionary = {}
var _test_sender := 0
var _test_grants: Dictionary = {}    # peer -> [payloads] for impersonated peers

func _sender() -> int:
	if _test_sender != 0: return _test_sender
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else Net.my_id()

## Test helper: run a host request as another (fake) peer.
func as_peer(peer: int, method: String, args: Array) -> void:
	_test_sender = peer
	callv(method, args)
	_test_sender = 0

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
	if _cap_peer != 0 and peer == _cap_peer:
		# inside an Authority deposit: the client already paid, so "add" becomes the deposit's refund and the
		# legacy "remove" charge is dropped (never charge twice, never refund twice)
		if payload.has("fail"): _cap_failed = true
		for k in payload.get("add", {}): _cap_refund[k] = int(_cap_refund.get(k, 0)) + int(payload.add[k])
		payload = payload.duplicate()
		payload.erase("add")
		payload.erase("remove")
		if payload.is_empty(): return
	if _test_names.has(peer):
		if not _test_grants.has(peer): _test_grants[peer] = []
		_test_grants[peer].append(payload)
		return
	if peer == Net.my_id() or peer == 0:
		_apply_grant(payload)
	else:
		_apply_grant.rpc_id(peer, payload)

## SPEC v27: items handed out of host-held state (storage pool, displays, Returned box, pick-ups) to a REMOTE player go
## through Authority.grant: parked in the world until acked, sent only after the world is saved (no crash dupes).
func _grant_durable(peer: int, payload: Dictionary) -> void:
	var remote := peer != Net.my_id() and peer != 0 and _cap_peer == 0
	if remote and (not _test_names.has(peer) or Authority.test_wire.is_valid()):
		Authority.grant(peer, "farm", payload)
	else:
		_grant(peer, payload)

var _cap_peer := 0
var _cap_refund: Dictionary = {}
var _cap_failed := false
const TILES_PER_REQUEST := 64          # SPEC v27: one click covers a handful of tiles (the best can 5x5), never a plot
const TILE_REACH_M := 9.0

## Authority deposit handler (host). The client has ALREADY removed `items` from its bag (journaled).
## Returns {ok, why, refund}: rejected = everything comes back; ok + refund = the part that didn't fit.
func _auth_deposit(peer: int, _who: String, op: String, args: Array, items: Dictionary, coins: int) -> Dictionary:
	if coins != 0: return {"ok": false, "why": "Coins can't go in there."}
	if not Authority.rate(peer, "farm_dep", 8.0, 16.0, "farm"): return {"ok": false, "why": "Slow down a little."}
	_cap_peer = peer
	_cap_refund = {}
	_cap_failed = false
	_test_sender = peer
	var res := {"ok": false, "why": "That isn't something you can do here."}
	match op:
		"store_put", "display_put":
			var id := String(args[0]) if args.size() > 0 else ""
			if items.size() == 1 and items.has(id) and Authority.qty_ok(int(items[id]), STORAGE_STACK * 99):
				if op == "store_put":
					if String(ItemDB.get_item(id).get("category", "")) == "tool": res = {"ok": false, "why": "Keep your tools with you."}
					else:
						_rq_store_put(id, int(items[id]), false)
						res = {"ok": true}
				elif args.size() >= 2:
					_rq_display_put(String(args[1]), id, int(items[id]))
					res = {"ok": true}
		"place":
			if args.size() >= 6:
				var id := String(args[1])
				var e := BuildCatalogue.get_entry(id)
				var cost: Dictionary = {id: 1} if bool(args[5]) else Dictionary(e.get("cost", {}))
				if not e.is_empty() and SocialCore.items_equal(cost, items):
					_rq_place(int(args[0]), id, float(args[2]), float(args[3]), float(args[4]), bool(args[5]))
					res = {"ok": not _cap_failed, "why": ""}
				else:
					res = {"ok": false, "why": "That isn't what it costs."}
	if bool(res.get("ok", false)): res["refund"] = _cap_refund.duplicate()
	_cap_peer = 0
	_cap_refund = {}
	_test_sender = 0
	return res

## Authority: items a player's full bag couldn't take. Storage takes go back to the pool; the rest to Returned Items.
func _auth_sink(who: String, items: Dictionary, payload: Dictionary = {}) -> void:
	for id in items:
		if bool(payload.get("store_overflow", false)):
			var pool := _pool(who)
			var left := int(items[id])
			for s in pool:
				if left <= 0: break
				if String(s.get("id", "")) == id and int(s.qty) < STORAGE_STACK:
					var put := mini(STORAGE_STACK - int(s.qty), left)
					s.qty = int(s.qty) + put
					left -= put
			while left > 0:
				pool.append({"id": id, "qty": mini(STORAGE_STACK, left)})
				left -= STORAGE_STACK
			if not Net.offline: _apply_storage.rpc(who, pool)
			else: _apply_storage(who, pool)
		else:
			_mail_add(who, String(id), int(items[id]))

@rpc("authority", "call_remote", "reliable")
func _apply_grant(p: Dictionary) -> void:
	if p.has("fail"):
		Events.toast.emit(String(p.fail), "warn")
	for id in p.get("remove", {}):
		if not BuildCatalogue.decor_take(id, int(p.remove[id])):   # SPEC v24: placed decor comes out of Decor Storage
			Inventory.remove(id, int(p.remove[id]))
	for id in p.get("add", {}):
		if BuildCatalogue.decor_add(id, int(p.add[id])): continue   # SPEC v24: picked-up decor goes to Decor Storage (unlimited)
		var left := Inventory.add(id, int(p.add[id]))
		if left > 0 and p.has("store_overflow"):
			_send("_rq_store_put", [id, left, true])   # bag full: back into storage, ignoring capacity
	for s in p.get("xp", {}):
		Skills.add_xp(s, int(p.xp[s]))
	if p.has("toast"):
		Events.toast.emit(String(p.toast), String(p.get("toast_kind", "good")))
	if p.has("signal"):
		var sg: Array = p.signal
		match String(sg[0]):
			"crop_planted":
				for _n in maxi(1, int(sg[2]) if sg.size() > 2 else 1): crop_planted.emit(String(sg[1]))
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
	# SPEC v12: nothing is claimed in the game (see ensure_home_plot); this stays for tests and tools, and may ask the
	# provider for more plot ids
	var prov := _provider()
	if pid >= plot_count() and pid < 64 and prov and prov.has_method("ensure_count"): prov.ensure_count(pid + 1)
	if pid < 0 or pid >= plot_count(): return
	if plot_owner(pid) != "":
		_grant(peer, {"fail": "%s already farms here." % plot_owner(pid)})
		return
	if plot_of(who) != -1:
		_grant(peer, {"fail": "You already have a plot."})
		return
	var p := plot_data(pid)
	p.owner = who
	_apply_owner.rpc(pid, who, true)
	_log(pid, who, "claimed the plot", "")

@rpc("authority", "call_local", "reliable")
func _apply_owner(pid: int, owner_name: String, help: bool) -> void:
	var p := plot_data(pid)
	p.owner = owner_name
	_plot_node(pid).refresh_owner()
	Events.plot_claimed.emit(pid, owner_name)
	if owner_name == my_name():
		Events.toast.emit("This is your home plot! Place soil from the build menu (B), then till and plant.", "good")

# ================================================================= plot geometry (SPEC v12 seam)
## ALL Farm code asks these six functions where a plot is, never Layout directly. In the game the Home part
## (src/home/home_plots.gd) is the provider: plots are instanced, one per character, and nothing is claimed.
## The instanced home-plot system (SPEC v12) can take over by setting `FarmManager.plot_provider` to an object with
## `plot_count() -> int` and `plot_center(pid) -> Vector3` (optional `plot_at(pos) -> int`); a plot is always a
## PLOT_SIZE square with the 2 m tile grid around its centre. Call `Farm.sync_plot_nodes()` after the count changes.
static var plot_provider: Object = null
## Without a provider (isolated test scenes with no Home part) Farm runs on this many free plots at Layout.plot_center.
const ISO_PLOTS := 4

static func _provider() -> Object:
	return plot_provider if plot_provider != null and is_instance_valid(plot_provider) else null

static func plot_count() -> int:
	var p := _provider()
	return int(p.plot_count()) if p else maxi(ISO_PLOTS, int(GameState.world.get("home_count", 0)))

static func plot_center(pid: int) -> Vector3:
	var p := _provider()
	return p.plot_center(pid) if p else Layout.plot_center(pid)

static func plot_rect(pid: int) -> Rect2:
	var c := plot_center(pid)
	return Rect2(c.x - Layout.PLOT_SIZE / 2.0, c.z - Layout.PLOT_SIZE / 2.0, Layout.PLOT_SIZE, Layout.PLOT_SIZE)

static func plot_at(pos: Vector3) -> int:
	var p := _provider()
	if p and p.has_method("plot_at"): return int(p.plot_at(pos))
	for i in plot_count():
		if plot_rect(i).has_point(Vector2(pos.x, pos.z)): return i
	return -1

static func tile_center(pid: int, tx: int, tz: int) -> Vector3:
	var r := plot_rect(pid)
	return Vector3(r.position.x + (tx + 0.5) * Layout.TILE, plot_center(pid).y, r.position.y + (tz + 0.5) * Layout.TILE)

static func tile_at(pid: int, pos: Vector3) -> Vector2i:
	var r := plot_rect(pid)
	return Vector2i(floori((pos.x - r.position.x) / Layout.TILE), floori((pos.z - r.position.y) / Layout.TILE))

## Create FarmPlot views for plots that appeared since _ready (instanced plots come and go).
func sync_plot_nodes() -> void:
	_grow_plot_nodes(plot_count())

func _grow_plot_nodes(n: int) -> void:
	while plot_nodes.size() < n:
		var p := FarmPlot.new()
		add_child(p)
		p.setup(self, plot_nodes.size())
		plot_nodes.append(p)
		plot_data(plot_nodes.size() - 1)

## View of a plot, made on demand (a peer can hear about a new plot before its plot count is updated).
func _plot_node(pid: int) -> FarmPlot:
	if pid >= plot_nodes.size(): _grow_plot_nodes(pid + 1)
	return plot_nodes[pid]

## SPEC v12: no claim step. Host: the plot that belongs to `who`, giving them the first free one if they have none.
## Returns -1 only when every plot is taken (the provider should then add one and call sync_plot_nodes()).
func ensure_home_plot(who := "") -> int:
	if who == "": who = my_name()
	var pid := plot_of(who)
	if pid >= 0 or not Net.is_host() or who == "": return pid
	for i in plot_count():
		if plot_owner(i) == "":
			_apply_owner.rpc(i, who, true)
			_log(i, who, "moved in", "")
			return i
	return -1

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
	var pid := plot_at(aim)
	if pid < 0: return {"pid": -1}
	var t := tile_at(pid, aim)
	if t.x < 0 or t.y < 0 or t.x >= TILES or t.y >= TILES: return {"pid": -1}
	return {"pid": pid, "tile": t, "pos": tile_center(pid, t.x, t.y)}

## Validates a tile action. Returns "" when allowed, else a friendly reason.
## Tiles only exist inside soil the owner placed (garden_plot / garden_bed / quality_bed).
func check_tile(action: String, pid: int, t: Vector2i, who: String, arg := "") -> String:
	if pid < 0 or pid >= plot_count(): return "That's not farmland."
	if t.x < 0 or t.y < 0 or t.x >= TILES or t.y >= TILES: return "That's not farmland."
	var owner_name := plot_owner(pid)
	var tile := get_tile(pid, t.x, t.y)
	var no_soil := "Place a garden plot or bed first — crops only grow in soil."
	match action:
		"till", "plant", "clear":
			if owner_name == "": return "Claim this plot first."
			if not can(pid, who, "farm"): return "%s hasn't asked for help with farming." % owner_name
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
			if not can(pid, who, "farm"): return "%s hasn't asked for help." % owner_name
			if not bool(tile.get("tilled", false)) and String(tile.get("crop", "")) == "": return "Till the soil before watering."
			if bool(tile.get("watered", false)): return "Already watered today."
		"harvest":
			if not can(pid, who, "farm"): return "That's not your crop."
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
	# SPEC v27: batch size cap, rate, and reach (from the host's trusted position of that player)
	if coords.size() > TILES_PER_REQUEST * 2: coords = coords.slice(0, TILES_PER_REQUEST * 2)
	if not Authority.rate(peer, "farm_tiles", 8.0, 16.0, "farm"): return
	if coords.size() >= 2 and pid >= 0 and pid < plot_count() \
			and not Authority.near(peer, tile_center(pid, int(coords[0]), int(coords[1])), TILE_REACH_M, "farm"):
		_grant(peer, {"fail": "You're too far away."})
		return
	var tiles: Dictionary = plot_data(pid).tiles if pid >= 0 and pid < plot_count() else {}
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
				# P37: one signal per planted tile (a batch used to report only 1 to Quests / Social)
				grant["signal"] = ["crop_planted", arg, int(grant.get("signal", ["", "", 0])[2]) + 1]
			"water":
				d.watered = true
				_add_to(grant.xp, "farming", CropData.XP_WATER)
			"harvest":
				var crop := String(d.crop)
				var c := CropData.get_crop(crop)
				var qty := randi_range(int(c["yield"][0]), int(c["yield"][1]))
				var lvl := clampi(int(arg), 1, Skills.MAX_LEVEL) if arg.is_valid_int() else 1   # client-reported: clamp
				var owner_name := plot_owner(pid)
				if who != owner_name:
					# helpers keep their harvest but the owner gets a share; bonus seeds stay the owner's (SPEC v7)
					var share_f := float(qty) * harvest_share(pid)
					var share := int(share_f) + (1 if randf() < share_f - floorf(share_f) else 0)
					qty -= share
					if share > 0: _mail_add(owner_name, crop, share)
					if randf() < float(c.get("seed_chance", 0.1)) + 0.01 * lvl:
						_mail_add(owner_name, CropData.seed_for(crop), 1)
				elif randf() < float(c.get("seed_chance", 0.1)) + 0.01 * lvl:
					_add_to(grant.add, CropData.seed_for(crop), 1)
				if qty > 0: _add_to(grant.add, crop, qty)
				_add_to(grant.xp, "farming", int(c.xp))
				var prev_h: Array = grant.get("signal", ["", "", 0])
				grant["signal"] = ["crop_harvested", crop, qty + (int(prev_h[2]) if String(prev_h[1]) == crop else 0)]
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
		# playtest stage timer starts when a planted tile gets water (or a watered tile gets a plant / regrows)
		if action in ["plant", "water", "harvest", "clear"]:
			if String(d.get("crop", "")) != "" and bool(d.get("watered", false)): d["gt"] = GameState.total_minutes()
			else: d.erase("gt")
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
		_plot_node(pid).set_tile(key, d, fx)
		if n == 0:
			var kxz: PackedStringArray = String(key).split(",")
			var sp := tile_center(pid, int(kxz[0]), int(kxz[1]))
			match fx:
				"till": sfx("till", sp)
				"plant": sfx("plant", sp)
				"water": sfx("watering", sp)
				"harvest": sfx("harvest", sp)
		if fx == "water" and n < 9:
			n += 1
			var xz: PackedStringArray = String(key).split(",")
			var to := tile_center(pid, int(xz[0]), int(xz[1]))
			var from := to + Vector3(0, 1.2, 1.0)
			if pl:
				var fwd := (to - pl.global_position) * Vector3(1, 0, 1)
				from = pl.global_position + fwd.normalized() * 0.7 + Vector3(0, 1.1, 0)
			FarmFx.water_arc(self, from, to + Vector3(0, 0.1, 0))

# ---------------------------------------------------------------- growth on the shared clock (host; SPEC v11)
## Nobody can skip time. Crops tick when the shared world clock passes 6:00 (host-authoritative), however the clock
## got there (minute by minute, or a host time sync). Playtest flag: watered crops also advance one stage every
## CropData.PLAYTEST_STAGE_MINUTES game minutes (= 5 real minutes), timed per tile from when it was watered.
static func _morning_index() -> int:
	return floori(float(GameState.total_minutes() - 6 * 60) / float(GameState.MINUTES_PER_DAY))

func _on_time_changed(_day: int, _minute: int) -> void:
	if not Net.is_host(): return
	var now := GameState.total_minutes()
	var tick: Dictionary = GameState.world.get("farm_tick", {})
	var idx := _morning_index()
	var morning := tick.has("morning") and idx > int(tick.morning)
	tick["morning"] = idx
	GameState.world["farm_tick"] = tick
	var fast := CropData.playtest()
	if not morning and not fast: return
	for pid in plot_count():
		var tiles: Dictionary = plot_data(pid).tiles
		if tiles.is_empty(): continue
		var changed := false
		if fast and grow_tiles_fast(tiles, now): changed = true
		if morning:
			if fast: dry_tiles(tiles)
			else: grow_tiles(tiles)
			changed = true
		if changed: _apply_tiles.rpc(pid, tiles)

## Playtest pacing (pure): a watered, unripe crop gains one stage each time PLAYTEST_STAGE_MINUTES have passed since
## it was watered / last grew (tile field "gt", total game minutes). Returns true if any crop grew.
static func grow_tiles_fast(tiles: Dictionary, now: int) -> bool:
	var grew := false
	for k in tiles:
		var t: Dictionary = tiles[k]
		var crop := String(t.get("crop", ""))
		var d := float(t.get("days", 0.0))
		if crop == "" or not bool(t.get("watered", false)) or CropData.is_ripe(crop, d):
			t.erase("gt")
			continue
		if not t.has("gt") or int(t.gt) > now:
			t["gt"] = now
			continue
		while now - int(t.gt) >= CropData.PLAYTEST_STAGE_MINUTES and not CropData.is_ripe(crop, d):
			d = minf(d + 1.0 + float(t.get("q", 0.0)), float(CropData.grow_days(crop)))
			t["gt"] = int(t.gt) + CropData.PLAYTEST_STAGE_MINUTES
			grew = true
		t["days"] = d
	return grew

## The 6:00 tick while the playtest flag is on: soil dries, growth is left to the stage timer.
static func dry_tiles(tiles: Dictionary) -> void:
	for k in tiles:
		tiles[k]["watered"] = false
		tiles[k].erase("gt")

## The 6:00 tick: advance one day of growth on a tiles dict (pure; used by tests too).
## Watered crops grow 1 day (+ the bed's grow bonus, e.g. quality_bed 0.25).
static func grow_tiles(tiles: Dictionary) -> void:
	for k in tiles:
		var t: Dictionary = tiles[k]
		var crop := String(t.get("crop", ""))
		var d := float(t.get("days", 0.0))
		if crop != "" and bool(t.get("watered", false)) and not CropData.is_ripe(crop, d):
			d = minf(d + 1.0 + float(t.get("q", 0.0)), float(CropData.grow_days(crop)))
		t["days"] = d
		t["watered"] = false

@rpc("authority", "call_local", "reliable")
func _apply_tiles(pid: int, tiles: Dictionary) -> void:
	plot_data(pid).tiles = tiles
	_plot_node(pid).sync_tiles(tiles)

## Host API for Weather: rain waters every tilled/planted soil tile on every plot.
func water_all_outdoor_soil() -> void:
	if not Net.is_host(): return
	for pid in plot_count():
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
	for pid in plot_count():
		if only_pid >= 0 and pid != only_pid: continue
		var tiles: Dictionary = plot_data(pid).tiles
		var any := false
		for k in tiles:
			var t: Dictionary = tiles[k]
			var crop := String(t.get("crop", ""))
			if crop == "" or CropData.is_ripe(crop, float(t.get("days", 0))): continue
			t["days"] = minf(float(t.get("days", 0)) + days, float(CropData.grow_days(crop)))
			any = true
			grown += 1
		if any:
			_apply_tiles.rpc(pid, tiles)
			for k in tiles:
				if String(tiles[k].get("crop", "")) != "":
					var xz: PackedStringArray = String(k).split(",")
					_fx_pop.rpc(tile_center(pid, int(xz[0]), int(xz[1])))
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
	if _working and Time.get_ticks_msec() - _working_since > 5000:
		_working = false   # watchdog: a stuck action must never block farming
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
	_working_since = Time.get_ticks_msec()
	_hold_item = selected_id
	var coords := []
	for t in ok: coords.append_array([t.x, t.y])
	var tier := tool_tier(item_id)
	var speed: float = CropData.TOOL_SPEED[tier] if kind != "plant" else 1.0
	var anim: String = {"till": "2H_Melee_Attack_Chop", "water": "Use_Item", "plant": "Interact"}[kind]
	var held: String = tool_model(item_id) if kind != "plant" else (FarmModels.seed_bag_path() if ResourceLoader.exists(FarmModels.seed_bag_path()) else "")
	var impact: float = {"till": 0.5, "water": 0.3, "plant": 0.45}[kind]
	var send := func():
		if kind in ["till", "water"]:
			ToolWear.use(item_id)   # v13 interiors hook: hoes and watering cans wear with use (Brann mends them; never break)
		if kind == "water" and water_level() > 0:
			_set_water(water_level() - ok.size())
		_send("_rq_tiles", [pid, coords, kind, arg])
	if kind == "till" and player and player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		# Never depend on the swing coroutine finishing (a cancelled/erroring swing must not lock farming):
		# fire on the impact signal, or after a safety timeout, and always release _working.
		var st := {"fired": false, "done": false}
		var on_hit := func(_a = null, _b = null):
			if not st.fired:
				st.fired = true
				send.call()
		player.connect("tool_impact", on_hit, CONNECT_ONE_SHOT)
		var swing := func():
			await player.play_tool_swing("hoe", tgt.pos)
			st.done = true
		swing.call()
		var t := 0.0
		while not st.fired and t < 1.6:
			await get_tree().process_frame
			t += get_process_delta_time()
		if player.is_connected("tool_impact", on_hit): player.disconnect("tool_impact", on_hit)
		on_hit.call()   # no-op if the impact already fired
		while not st.done and t < 3.5:
			await get_tree().process_frame
			t += get_process_delta_time()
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
	await _act(player, tile_center(pid, tx, tz), "PickUp", "", 0.45, 1.0,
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
	_update_banner(delta)
	_lie_watch_input()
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
		if pid >= 0 and can(pid, who, "farm"):
			var tiles: Array = pattern_tiles(me, sel) if kind != "plant" else [tgt.tile]
			var crop := CropData.crop_for_seed(sel)
			for t in tiles:
				if get_tile(pid, t.x, t.y).is_empty() and tiles.size() > 1: continue
				var err := check_tile(kind, pid, t, who, crop)
				var c := _cursor(shown)
				c.visible = true
				c.global_position = tile_center(pid, t.x, t.y) + Vector3(0, 0.22, 0)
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

## Validates a placement spot. "" = OK. ignore_uid lets a moved object ignore itself.
## `action` is the permission needed ("place" for new objects, "move" for repositioning).
func check_place(pid: int, id: String, pos: Vector3, rot_deg: float, who: String, ignore_uid := "", action := "place") -> String:
	if not BuildCatalogue.has(id): return "Can't build that."
	if pid < 0 or pid >= plot_count(): return "Claim a plot first."
	if plot_owner(pid) == "": return "Claim this plot first."
	if not can(pid, who, action):
		return "%s hasn't let you %s things here." % [plot_owner(pid), action]
	var r := building_rect(id, pos, rot_deg)
	if not plot_rect(pid).grow(0.01).encloses(r): return "Must be inside the plot"
	var e := BuildCatalogue.get_entry(id)
	var test := r.grow(-0.12)
	var housing := get_node_or_null("../Housing")
	var indoors: bool = e.get("category", "") == "furniture" and housing != null and housing.has_method("is_inside") and housing.is_inside(pos)
	if not indoors:
		if house_reserve_rect(pid).intersects(test) and not (housing and housing.has_method("blocks_rect")):
			return "That spot is kept free for the house"
		if housing and housing.has_method("blocks_rect") and housing.blocks_rect(pid, test):
			return "The house is in the way"
		if housing and housing.has_method("is_area_blocked") and housing.is_area_blocked(pid, test):
			return "The house is in the way"
	var soil := int(e.get("soil", 0)) > 0
	for uid in plot_data(pid).buildings:
		if uid == ignore_uid: continue
		var b: Dictionary = plot_data(pid).buildings[uid]
		var be := BuildCatalogue.get_entry(String(b.id))
		if not soil and int(be.get("soil", 0)) == 0 and bool(be.get("floor", false)) != bool(e.get("floor", false)):
			continue  # rugs can go under/over furniture
		if bool(e.get("tabletop", false)) and housing and housing.has_method("surface_top") and float(housing.surface_top(pid, pos, id)) > 0.0 \
				and float(housing.surface_height_of(String(b.id))) > 0.0:
			continue  # Housing v24: small decor standing on a table / bedside table / dresser
		if bool(be.get("wall", false)) or bool(e.get("wall", false)) or bool(be.get("clutter", false)) or bool(e.get("clutter", false)):
			continue  # Housing SPEC v24: wall decor hangs above furniture; small clutter (plants, baskets) may tuck in beside it
		var t2 := test
		if bool(be.get("fence", false)) and bool(e.get("fence", false)):
			# fence pieces may overlap at their posts (shrink along the length only)
			t2 = r.grow_individual(-0.35, -0.12, -0.35, -0.12) if r.size.x >= r.size.y else r.grow_individual(-0.12, -0.35, -0.12, -0.35)
		if building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.rot)).intersects(t2):
			return "Something's in the way"
	return ""

## 7×7 m area at the plot's north-centre kept free for the Housing team's starter house.
func house_reserve_rect(pid: int) -> Rect2:
	var r := plot_rect(pid)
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
	var c := tile_at(pid, Vector3(x, 0, z))
	var h := n / 2
	for dx in range(-h, n - h):
		for dz in range(-h, n - h):
			out.append(tile_key(c.x + dx, c.y + dz))
	return out

func _soil_has_crops(pid: int, b: Dictionary) -> bool:
	for k in soil_tile_keys(pid, String(b.id), float(b.x), float(b.z)):
		if String(plot_data(pid).tiles.get(k, {}).get("crop", "")) != "": return true
	return false

## SPEC API. Enter build mode for a buildable (uses one from the bag if you carry it, else materials).
## id "" = move/remove mode.
func enter_build_mode(buildable_id: String = "") -> bool:
	return build_mode.enter(buildable_id, buildable_id != "" and BuildCatalogue.owned(buildable_id) > 0)   # bag or Decor Storage (SPEC v24)

func exit_build_mode() -> void:
	build_mode.exit()

func is_build_mode_active() -> bool:
	return build_mode.active

func _new_uid() -> String:
	var flags: Dictionary = GameState.world.get("flags", {})
	var n := int(flags.get("farm_uid", 0)) + 1
	flags["farm_uid"] = n
	GameState.world["flags"] = flags
	return "b%d" % n

func place_building(pid: int, id: String, pos: Vector3, rot_deg: float, from_item: bool) -> void:
	# SPEC v27: pay first (journaled), the host places or refunds. A double click can't place two for the price of one.
	var cost: Dictionary = {id: 1} if from_item else Dictionary(BuildCatalogue.get_entry(id).get("cost", {}))
	if Authority.deposit("farm", "place", [pid, id, pos.x, pos.z, rot_deg, from_item], cost) == "":
		Events.toast.emit("You don't have everything that needs.", "warn")

## Host only (reached through the "place" deposit, or as_peer in tests). No longer an RPC: a client could
## place without paying.
func _rq_place(pid: int, id: String, x: float, z: float, rot_deg: float, from_item: bool) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var err := check_place(pid, id, Vector3(x, 0, z), rot_deg, who)
	if err != "":
		_grant(peer, {"fail": err})
		return
	if BuildCatalogue.get_entry(id).get("item_only", false) and not from_item:
		_grant(peer, {"fail": BuildCatalogue.need_item_text(id)})
		return
	var uid := _new_uid()
	var b := {"id": id, "x": x, "z": z, "rot": rot_deg, "owner": who}
	plot_data(pid).buildings[uid] = b
	_apply_building.rpc(pid, uid, b, "place")
	_log(pid, who, "placed", id, uid)
	var e := BuildCatalogue.get_entry(id)
	var grant := {"xp": {"building": int(e.get("xp", 10))}}
	grant["remove"] = {id: 1} if from_item else e.cost.duplicate()
	grant["signal"] = ["building_placed", id]
	_grant(peer, grant)

## Move an existing object (needs the "move" permission; the owner can always move).
func move_building(pid: int, uid: String, pos: Vector3, rot_deg: float) -> void:
	_send("_rq_move", [pid, uid, pos.x, pos.z, rot_deg])

@rpc("any_peer", "call_remote", "reliable")
func _rq_move(pid: int, uid: String, x: float, z: float, rot_deg: float) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not Authority.rate(peer, "farm_build", 6.0, 10.0, "farm"): return
	var who := peer_name(peer)
	var b: Dictionary = plot_data(pid).buildings.get(uid, {}) if pid >= 0 and pid < plot_count() else {}
	if b.is_empty(): return
	var err := check_place(pid, String(b.id), Vector3(x, 0, z), rot_deg, who, uid, "move")
	if err == "" and int(BuildCatalogue.get_entry(String(b.id)).get("soil", 0)) > 0 and _soil_has_crops(pid, b):
		err = "Harvest the crops in it first."
	if err != "":
		_grant(peer, {"fail": err})
		return
	var before := {"x": b.x, "z": b.z, "rot": b.rot}
	var housing := get_node_or_null("../Housing")
	var riders: Array = housing.items_on(pid, uid) if housing and housing.has_method("items_on") else []
	var nb := b.duplicate(true)
	nb.x = x
	nb.z = z
	nb.rot = rot_deg
	_apply_building.rpc(pid, uid, nb, "move")
	# Housing v24: small decor on this table / dresser rides along (same offset and turn relative to it)
	var dr := deg_to_rad(rot_deg - float(before.rot))
	for ru in riders:
		var r: Dictionary = plot_data(pid).buildings.get(ru, {})
		if r.is_empty(): continue
		var rel := Vector3(float(r.x) - float(before.x), 0.0, float(r.z) - float(before.z)).rotated(Vector3.UP, dr)
		var nr := r.duplicate(true)
		nr.x = x + rel.x
		nr.z = z + rel.z
		nr.rot = fposmod(float(r.get("rot", 0.0)) + rot_deg - float(before.rot), 360.0)
		_apply_building.rpc(pid, String(ru), nr, "")
	_log(pid, who, "moved", String(b.id), uid, {"kind": "move", "from": before} if who != plot_owner(pid) else {})

## Pick an object up. Where it goes (anti-grief, SPEC v7):
##   the person who placed it picks it up      → their own bag
##   the owner picks up a visitor's object     → back to the placer's Returned box
##   a visitor picks up anything else           → the plot owner's Returned box (never the visitor's bag)
func remove_building(pid: int, uid: String) -> void:
	_send("_rq_remove", [pid, uid])

@rpc("any_peer", "call_remote", "reliable")
func _rq_remove(pid: int, uid: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	if pid < 0 or pid >= plot_count(): return
	if not Authority.rate(peer, "farm_build", 6.0, 10.0, "farm"): return
	_do_remove(peer, who, pid, uid, true)

## The pick-up itself (host). cascade: small decor standing on this table / dresser is picked up with it (Housing v24).
func _do_remove(peer: int, who: String, pid: int, uid: String, cascade: bool) -> void:
	var b: Dictionary = plot_data(pid).buildings.get(uid, {})
	if b.is_empty(): return
	var owner_name := plot_owner(pid)
	var placer := String(b.get("owner", owner_name))
	# placers may always take back their own things; otherwise the "remove" permission decides
	if placer != who and not can(pid, who, "remove"):
		_grant(peer, {"fail": "%s hasn't let you pick things up here." % owner_name})
		return
	if _soil_has_crops(pid, b):
		_grant(peer, {"fail": "Harvest the crops in it first."})
		return
	var housing := get_node_or_null("../Housing")
	if cascade and housing and housing.has_method("items_on"):
		for iu in housing.items_on(pid, uid): _do_remove(peer, who, pid, String(iu), false)
	var bid := String(b.id)
	var to := who
	if placer != who:
		to = placer if who == owner_name else owner_name
	# (chests are only access points: removing one never touches anyone's storage pool;
	#  displays hand their contents to the placer's pool)
	_display_to_pool(b)
	_apply_building.rpc(pid, uid, {}, "remove")  # (apply erases it and its soil tiles)
	var undo := {}
	if who != owner_name:
		var bcopy := b.duplicate(true)
		bcopy.erase("shows")   # display contents went to the placer's storage pool
		undo = {"kind": "remove", "b": bcopy, "to": to}
	_log(pid, who, "picked up", bid, uid, undo)
	if to == who:
		_grant_durable(peer, {"add": {bid: 1}})
	else:
		_mail_add(to, bid, 1)
		_grant(peer, {"toast": "Sent to %s's Returned Items." % to, "toast_kind": "info"})

@rpc("authority", "call_local", "reliable")
func _apply_building(pid: int, uid: String, b: Dictionary, fx: String) -> void:
	var blds: Dictionary = plot_data(pid).buildings
	var old: Dictionary = blds.get(uid, {})
	if b.is_empty(): blds.erase(uid)
	else: blds[uid] = b
	_plot_node(pid).set_building(uid, b, fx)
	if fx == "place" or fx == "move": sfx("build_pop", Vector3(float(b.x), 0, float(b.z)))
	elif fx == "remove" and not old.is_empty(): sfx("build_remove", Vector3(float(old.x), 0, float(old.z)))
	# soil beds own their tiles
	var tiles: Dictionary = plot_data(pid).tiles
	if not old.is_empty() and (b.is_empty() or float(old.x) != float(b.x) or float(old.z) != float(b.z)):
		for k in soil_tile_keys(pid, String(old.id), float(old.x), float(old.z)):
			tiles.erase(k)
			_plot_node(pid).set_tile(k, {}, "")
	if not b.is_empty():
		var bonus := float(BuildCatalogue.get_entry(String(b.id)).get("grow_bonus", 0.0))
		for k in soil_tile_keys(pid, String(b.id), float(b.x), float(b.z)):
			if not tiles.has(k):
				tiles[k] = {"soil": uid, "tilled": false, "crop": "", "days": 0.0, "watered": false, "q": bonus}
			_plot_node(pid).set_tile(k, tiles[k], "soil" if fx == "place" or fx == "move" else "")

# ================================================================= personal storage (SPEC v7.2, Palia-style)
const STORAGE_STACK := 999
const DISPLAY_STACK := 999
## Items each collector display accepts (by ItemDB category, or explicit ids for rare finds).
const DISPLAY_CATS := {"bug": ["bug"], "fish": ["fish"], "gem": ["gem", "ore"], "curio": ["curio", "rare", "treasure"]}
const DISPLAY_IDS := {
	"gem": ["garnet", "jade", "amethyst", "topaz", "sapphire", "starheart", "crystal", "copper_ore", "iron_ore", "gold_ore", "starsteel_ore"],
	"curio": ["bird_nest", "amber", "golden_acorn", "maple_sugar_crystal", "heartwood_knot", "star_sap", "mushroom", "wildflower", "sweet_herb"],
}

## One storage pool per character (world.farm_storage[name] = [{id, qty}, ...]). Chests are access points + capacity:
## capacity (stack slots) = sum of the chests that character placed on their OWN plot. Opening any chest anywhere
## shows your own pool. Removing a chest never touches items; over capacity you can take out but not put in.
func _find_building(uid: String) -> Array:
	for pid in plot_count():
		var b = plot_data(pid).buildings.get(uid, null)
		if b is Dictionary: return [pid, b]
	return [-1, {}]

func _pools() -> Dictionary:
	if not (GameState.world.get("farm_storage", null) is Dictionary): GameState.world["farm_storage"] = {}
	return GameState.world.farm_storage

func _pool(who: String) -> Array:
	var pools := _pools()
	if not (pools.get(who, null) is Array): pools[who] = []
	return pools[who]

## Stack slots available to `who` (0 = no chest placed on their own plot → no access).
func storage_capacity(who := "") -> int:
	if who == "": who = my_name()
	var pid := plot_of(who)
	if pid < 0: return 0
	var cap := 0
	for uid in plot_data(pid).buildings:
		var b: Dictionary = plot_data(pid).buildings[uid]
		if String(b.get("owner", who)) != who: continue   # visitors' chests don't count for the owner
		cap += int(BuildCatalogue.get_entry(String(b.id)).get("capacity", 0))
	return cap

func storage_used(who := "") -> int:
	return _pool(who if who != "" else my_name()).size()

func can_access_storage(who := "") -> bool:
	return storage_capacity(who) > 0

## UI-friendly copy of `who`'s pool (default me): [{index, id, qty, name, category, icon}] — search/sort/filter in UI
## or with storage_view().
func get_storage(who := "") -> Array:
	if who == "": who = my_name()
	var out := []
	var pool := _pool(who)
	for i in pool.size():
		var s = pool[i]
		if not (s is Dictionary) or not s.has("id"): continue
		var it := ItemDB.get_item(String(s.id))
		out.append({"index": i, "id": String(s.id), "qty": int(s.qty), "name": String(it.get("name", s.id)),
			"category": String(it.get("category", "")), "icon": String(it.get("icon", ""))})
	return out

## Filtered/sorted view: query matches name or id (case-insensitive); category "" = all;
## sort_by "name" | "category" | "qty" (desc) | "recent" (pool order).
func storage_view(query := "", category := "", sort_by := "name", who := "") -> Array:
	var q := query.strip_edges().to_lower()
	var out := get_storage(who).filter(func(e):
		return (category == "" or e.category == category) and (q == "" or e.name.to_lower().contains(q) or e.id.contains(q)))
	match sort_by:
		"name": out.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
		"category": out.sort_custom(func(a, b): return a.category < b.category or (a.category == b.category and a.name.naturalnocasecmp_to(b.name) < 0))
		"qty": out.sort_custom(func(a, b): return a.qty > b.qty)
	return out

## Compatibility for the chest panel: the opener's own pool (uid is just the access point).
func get_chest(_uid: String, who := "") -> Array:
	return get_storage(who)

func can_use_chest(uid: String, who := "") -> bool:
	return _find_building(uid)[0] >= 0 and can_access_storage(who)

## Put qty (-1 = whole stack) from an inventory slot into storage. Returns false if refused locally.
func storage_put(inv_slot: int, qty: int = -1) -> bool:
	if inv_slot < 0 or inv_slot >= Inventory.SIZE: return false
	if not can_access_storage():
		Events.toast.emit("Place a chest on your own plot to unlock your storage.", "info")
		return false
	var s: Dictionary = Inventory.slots[inv_slot]
	if s.is_empty(): return false
	if String(ItemDB.get_item(s.id).get("category", "")) == "tool":
		Events.toast.emit("Keep your tools with you.", "warn")
		return false
	var n: int = s.qty if qty < 0 else mini(qty, s.qty)
	if n <= 0: return false
	var id: String = s.id
	# SPEC v27: journaled hand-over (Authority) instead of "remove, then tell the host how many you put in"
	return Authority.deposit("farm", "store_put", [id], {id: n}) != ""

## Take qty (-1 = all) of an item id out of storage into the bag.
func storage_take(item_id: String, qty: int = -1) -> bool:
	if not can_access_storage(): return false
	_send("_rq_store_take", [item_id, qty])
	return true

## Chest-panel wrappers (uid kept for the UI; it must be a real chest you're standing at).
func chest_put(uid: String, inv_slot: int, qty: int = -1) -> bool:
	return _find_building(uid)[0] >= 0 and storage_put(inv_slot, qty)

func chest_take(uid: String, index: int, qty: int = -1) -> bool:
	if _find_building(uid)[0] < 0: return false
	var pool := _pool(my_name())
	if index < 0 or index >= pool.size(): return false
	return storage_take(String(pool[index].id), qty)

## Host only (reached through the "store_put" deposit / overflow paths, or as_peer in tests). No longer an RPC:
## it trusted the client's word for what it put in.
func _rq_store_put(id: String, qty: int, returning: bool) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	if qty <= 0: return
	var cap := storage_capacity(who)
	if returning: cap = maxi(cap, _pool(who).size() + int(ceil(float(qty) / STORAGE_STACK)))
	var pool := _pool(who)
	if not ItemDB.has(id) or cap <= 0:
		_grant(peer, {"add": {id: qty}, "fail": "Place a chest on your own plot to unlock your storage."})
		return
	var max_stack: int = STORAGE_STACK   # one storage slot holds up to 999 of one item (SPEC v7.3)
	var left := qty
	if pool.size() <= cap:
		for s in pool:
			if left <= 0: break
			if String(s.get("id", "")) == id and int(s.qty) < max_stack:
				var put := mini(max_stack - int(s.qty), left)
				s.qty = int(s.qty) + put
				left -= put
	while left > 0 and pool.size() < cap:
		var put := mini(max_stack, left)
		pool.append({"id": id, "qty": put})
		left -= put
	_apply_storage.rpc(who, pool)
	if left > 0:
		_grant(peer, {"add": {id: left}, "fail": "Your storage is full (%d/%d). Place another chest for more room." % [pool.size(), cap]})

@rpc("any_peer", "call_remote", "reliable")
func _rq_store_take(id: String, qty: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	if not Authority.rate(peer, "farm_store", 10.0, 20.0, "farm"): return
	if storage_capacity(who) <= 0: return       # no chest placed → no access
	var pool := _pool(who)                       # only ever the requester's own pool
	var have := 0
	for s in pool:
		if String(s.get("id", "")) == id: have += int(s.qty)
	var n := have if qty < 0 else mini(qty, have)
	if n <= 0: return
	var left := n
	for i in range(pool.size() - 1, -1, -1):
		if left <= 0: break
		var s: Dictionary = pool[i]
		if String(s.get("id", "")) != id: continue
		var t := mini(int(s.qty), left)
		s.qty = int(s.qty) - t
		left -= t
		if int(s.qty) <= 0: pool.remove_at(i)
	_apply_storage.rpc(who, pool)
	_grant_durable(peer, {"add": {id: n}, "store_overflow": true})

@rpc("authority", "call_local", "reliable")
func _apply_storage(who: String, pool: Array) -> void:
	_pools()[who] = pool
	if who == my_name():
		storage_changed.emit()
		chest_changed.emit(open_chest_uid)

# ---------------------------------------------------------------- collector displays (SPEC v7.3)
## A display stores up to `types` kinds of its category (999 each) outside main storage and shows one of each.
## Only the person who placed it can put items in / take them out; anyone can look.
func display_accepts(display_id: String, item_id: String) -> bool:
	var kind := String(BuildCatalogue.get_entry(display_id).get("display", ""))
	if kind == "": return false
	if item_id in DISPLAY_IDS.get(kind, []): return true
	return String(ItemDB.get_item(item_id).get("category", "")) in DISPLAY_CATS.get(kind, [])

## UI: [{id, qty, name, category, icon}] in the display (copy).
func get_display(uid: String) -> Array:
	var fb := _find_building(uid)
	var out := []
	for s in fb[1].get("shows", []):
		var it := ItemDB.get_item(String(s.id))
		out.append({"id": String(s.id), "qty": int(s.qty), "name": String(it.get("name", s.id)),
			"category": String(it.get("category", "")), "icon": String(it.get("icon", ""))})
	return out

func display_types(uid: String) -> int:
	var fb := _find_building(uid)
	return int(BuildCatalogue.get_entry(String(fb[1].get("id", ""))).get("types", 0))

func display_put(uid: String, inv_slot: int, qty: int = -1) -> bool:
	var fb := _find_building(uid)
	if fb[0] < 0 or inv_slot < 0 or inv_slot >= Inventory.SIZE: return false
	if String(fb[1].get("owner", "")) != my_name():
		Events.toast.emit("Only %s can stock this display." % fb[1].get("owner", "its owner"), "info")
		return false
	var s: Dictionary = Inventory.slots[inv_slot]
	if s.is_empty() or not display_accepts(String(fb[1].id), String(s.id)):
		Events.toast.emit("That doesn't belong in this display.", "info")
		return false
	var n: int = s.qty if qty < 0 else mini(qty, s.qty)
	if n <= 0: return false
	var id: String = s.id
	return Authority.deposit("farm", "display_put", [id, uid], {id: n}) != ""   # SPEC v27 journaled hand-over

func display_take(uid: String, item_id: String, qty: int = -1) -> bool:
	_send("_rq_display_take", [uid, item_id, qty])
	return true

## Host only (the "display_put" deposit, or as_peer in tests). No longer an RPC.
func _rq_display_put(uid: String, id: String, qty: int) -> void:
	if not Net.is_host() or qty <= 0: return
	var peer := _sender()
	var who := peer_name(peer)
	var fb := _find_building(uid)
	if fb[0] < 0 or String(fb[1].get("owner", "")) != who or not display_accepts(String(fb[1].id), id):
		_grant(peer, {"add": {id: qty}, "fail": "You can't put that there."})
		return
	var b: Dictionary = fb[1]
	if not (b.get("shows", null) is Array): b["shows"] = []
	var shows: Array = b.shows
	var types := int(BuildCatalogue.get_entry(String(b.id)).get("types", 0))
	var left := qty
	var found := false
	for s in shows:
		if String(s.id) == id:
			found = true
			var put := mini(DISPLAY_STACK - int(s.qty), left)
			s.qty = int(s.qty) + put
			left -= put
	if not found and shows.size() < types:
		var put := mini(DISPLAY_STACK, left)
		shows.append({"id": id, "qty": put})
		left -= put
	_apply_display.rpc(fb[0], uid, shows)
	if left > 0:
		_grant(peer, {"add": {id: left}, "fail": "The display is full." if not found else "That shelf holds 999."})

@rpc("any_peer", "call_remote", "reliable")
func _rq_display_take(uid: String, id: String, qty: int) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var fb := _find_building(uid)
	if fb[0] < 0 or String(fb[1].get("owner", "")) != peer_name(peer): return
	var shows: Array = fb[1].get("shows", [])
	for i in shows.size():
		if String(shows[i].id) != id: continue
		var n: int = int(shows[i].qty) if qty < 0 else mini(qty, int(shows[i].qty))
		shows[i].qty = int(shows[i].qty) - n
		if int(shows[i].qty) <= 0: shows.remove_at(i)
		_apply_display.rpc(fb[0], uid, shows)
		_grant_durable(peer, {"add": {id: n}, "store_overflow": true})
		return

@rpc("authority", "call_local", "reliable")
func _apply_display(pid: int, uid: String, shows: Array) -> void:
	var b: Dictionary = plot_data(pid).buildings.get(uid, {})
	if b.is_empty(): return
	b["shows"] = shows
	var node: FarmBuilding = _plot_node(pid).buildings.get(uid, null)
	if node: node.refresh_display()
	display_changed.emit(uid)

## Host: a display is being removed → its contents go to the placer's storage pool (never lost, may exceed capacity).
func _display_to_pool(b: Dictionary) -> void:
	var shows: Array = b.get("shows", [])
	if shows.is_empty(): return
	var who := String(b.get("owner", ""))
	var pool := _pool(who)
	for s in shows:
		var left := int(s.qty)
		for p in pool:
			if left <= 0: break
			if String(p.id) == String(s.id) and int(p.qty) < STORAGE_STACK:
				var put := mini(STORAGE_STACK - int(p.qty), left)
				p.qty = int(p.qty) + put
				left -= put
		while left > 0:
			var put := mini(STORAGE_STACK, left)
			pool.append({"id": String(s.id), "qty": put})
			left -= put
	_apply_storage.rpc(who, pool)

## Old saves: per-chest "store" / per-name "stores" → owners' pools.
func _migrate_chest(p: Dictionary, b: Dictionary) -> void:
	var src := {}
	if b.has("store"):
		src[String(p.owner) if String(p.owner) != "" else String(b.get("owner", ""))] = b.store
		b.erase("store")
	if b.get("stores", null) is Dictionary:
		for n in b.stores: src[String(n)] = b.stores[n]
		b.erase("stores")
	for n in src:
		if n == "" or not (src[n] is Array): continue
		var pool := _pool(n)
		for s in src[n]:
			if s is Dictionary and s.has("id") and int(s.get("qty", 0)) > 0:
				pool.append({"id": String(s.id), "qty": int(s.qty)})

# ================================================================= beds (decor only, SPEC v11)
## There is NO sleeping: the world clock is shared and nothing can skip it. A bed is something to lie on.
## Interact = lie down (hv/bed_get_in → hv/bed_sleep pose, looping); interact again or move = get up (hv/bed_get_out).
## Nothing else happens: no time change, no save, no growth. Housing's starter bed calls this too.
func lie_down_with(player, bed: Node3D) -> void:
	if player == null or not player.has_method("play_action"): return
	if _lie_phase != 0:
		get_up()
		return
	_lie_phase = 1
	_lie_player = player
	var stand: Vector3 = player.global_position
	if bed:
		var side: Vector3 = bed.bed_side_point() if bed.has_method("bed_side_point") else bed.global_position + bed.global_transform.basis.x * 1.8
		# P52: face straight away from the bed's long side (its local +X), at once: the old "away from the bed origin" was
		# diagonal whenever the side point wasn't level with the origin, and a lerped turn laid you down at an angle
		var out := bed.global_transform.basis.x
		out.y = 0.0
		var away := side + out.normalized()
		stand = Vector3(side.x, player.global_position.y, side.z)
		player.global_position = stand
		if player.has_method("face_now"): player.face_now(away)
		elif player.has_method("face_towards"): player.face_towards(away)
		_pose_exception(player, bed, true)
	if "velocity" in player: player.velocity = Vector3.ZERO
	_lie_stand = stand
	await player.play_action("hv/bed_get_in", -1)
	if _lie_phase == 1 and is_instance_valid(player):
		_lie_phase = 2
		if bed and bed.has_method("bed_axis"): _snap_lie.call_deferred(player, bed)
		# Movement stays LOCKED for the whole pose (playtest P5: an unlocked pose let the player slide around lying down).
		# Farm itself watches the move / jump / interact input and turns it into get_up() (see _process, _unhandled_input).
		await player.play_action("hv/bed_sleep", 3600.0, "", true)
	var was_lying := _lie_phase == 2
	_lie_phase = 3 if was_lying else 0
	if was_lying and is_instance_valid(player):
		# stand up beside the bed, exactly where we got in, before any movement is possible again
		player.global_position = Vector3(_lie_stand.x, player.global_position.y, _lie_stand.z)
		if "velocity" in player: player.velocity = Vector3.ZERO
		if not (player.has_method("is_busy") and player.is_busy()):
			await player.play_action("hv/bed_get_out", -1)
	_lie_phase = 0
	_lie_player = null
	if is_instance_valid(player): _pose_exception(player, bed, false)

## True from the moment the player starts getting in until they are standing again.
func is_lying() -> bool:
	return _lie_phase != 0

## Get the local player off the bed (second interact, or any move / jump input; safe to call any time).
func get_up() -> void:
	if _lie_phase == 2 and is_instance_valid(_lie_player) and _lie_player.has_method("cancel_action"):
		_lie_player.cancel_action()

func _lie_watch_input() -> void:
	if _lie_phase != 2: return
	if not is_instance_valid(_lie_player):
		_lie_phase = 0
		_lie_player = null
		return
	if ui_blocking(): return
	var wants_move := false
	if InputMap.has_action("move_left") and InputMap.has_action("move_forward"):
		wants_move = Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2
	if InputMap.has_action("jump") and Input.is_action_pressed("jump"): wants_move = true
	if InputMap.has_action("interact") and Input.is_action_just_pressed("interact"): wants_move = true   # second [E]
	# safety net: if anything else ended the pose or moved the body, never leave a lying player drifting
	var drifted: bool = _lie_player.global_position.distance_to(Vector3(_lie_stand.x, _lie_player.global_position.y, _lie_stand.z)) > 0.15
	if drifted:
		_lie_player.global_position = Vector3(_lie_stand.x, _lie_player.global_position.y, _lie_stand.z)
		if "velocity" in _lie_player: _lie_player.velocity = Vector3.ZERO
	if wants_move or drifted: get_up()

func _unhandled_input(event: InputEvent) -> void:
	# the Player ignores [E] while an action plays, so the second press is caught here
	if _lie_phase == 2 and event.is_action_pressed("interact"):
		get_up()
		get_viewport().set_input_as_handled()

## Sit on a chair/couch with the hv/sit_bench_* clips (back to the seat).
## P51: sit centred on the seat, facing its front, until any move / jump input stands you up (Player.sit_on_seat:
## movement is locked while seated). The hips are pulled onto the seat anchor once the sit-down clip has played.
const SEAT_ROOT_FWD := 0.28            # first guess: root this far in front of the anchor (the bench clips sit back)
static var seat_hips_back := -1.0      # learned: how far behind the root the hips land in the seated idle (m)

func sit_with(player, seat: Node3D) -> void:
	if player == null: return
	if player.has_method("is_sitting") and player.is_sitting(): return
	var fwd: Vector3 = seat.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var anchor: Vector3 = seat.seat_anchor() if seat.has_method("seat_anchor") else seat.global_position
	var back := seat_hips_back if seat_hips_back > 0.0 else SEAT_ROOT_FWD
	var at := Vector3(anchor.x, player.global_position.y, anchor.z) + fwd * back
	if not player.has_method("sit_on_seat"):
		# older Player: the timed clip fallback (movement locked)
		player.global_position = at
		if player.has_method("face_towards"): player.face_towards(at + fwd)
		await player.play_action("hv/sit_bench_down", -1)
		await player.play_action("hv/sit_bench_idle", 8.0)
		await player.play_action("hv/sit_bench_up", -1)
		return
	_pose_exception(player, seat, true)
	if not player.sit_on_seat(at, at + fwd):
		_pose_exception(player, seat, false)
		return
	await get_tree().create_timer(CharacterModel.anim_length("hv/sit_bench_down") + 0.15).timeout
	if is_instance_valid(player) and player.is_sitting():
		snap_hips(player, anchor, fwd)
	while is_instance_valid(player) and player.is_sitting():
		await get_tree().create_timer(0.1).timeout
	if not is_instance_valid(player): return
	# stand up clear of the seat (its collider comes back): just in front of it, same facing
	if is_instance_valid(seat) and seat.has_method("seat_front_point"):
		var clear: Vector3 = seat.seat_front_point() + fwd * 0.3
		player.global_position = Vector3(clear.x, player.global_position.y, clear.z)
	_pose_exception(player, seat, false)

## Move a seated player so the Hips bone sits over `anchor` (flat), and remember the clip's hips offset.
func snap_hips(player, anchor: Vector3, fwd: Vector3) -> void:
	var hp: Variant = hips_of(player)
	if hp == null: return
	var d := Vector3(anchor.x - hp.x, 0.0, anchor.z - hp.z)
	if d.length() > 0.8: return   # something's off (no skeleton pose yet): leave it
	player.global_position += d
	seat_hips_back = clampf((Vector3(player.global_position.x, 0, player.global_position.z) - Vector3(anchor.x, 0, anchor.z)).dot(fwd), 0.0, 0.8)

## P52: once lying, slide the body sideways so the hips are on the bed's long axis (centred on the mattress).
func _snap_lie(player, bed: Node3D) -> void:
	await get_tree().create_timer(0.2).timeout
	if _lie_phase != 2 or not is_instance_valid(player) or not is_instance_valid(bed): return
	var hp: Variant = hips_of(player)
	if hp == null: return
	var ax: Array = bed.bed_axis()
	var c: Vector3 = ax[0]
	var dir: Vector3 = ax[1]
	var rel := Vector3(hp.x - c.x, 0.0, hp.z - c.z)
	var perp := rel - dir * rel.dot(dir)
	if perp.length() < 0.6: player.global_position -= perp

## World position of a player's Hips bone (null if the model has no skeleton).
static func hips_of(player) -> Variant:
	var cm = player.get("model")
	var sk: Skeleton3D = cm.get("skeleton") if cm else null
	if sk == null: return null
	var i := sk.find_bone("Hips")
	if i < 0: return null
	return sk.global_transform * sk.get_bone_global_pose(i).origin

## While seated / lying the body overlaps the furniture's collider on purpose: no collision between them.
func _pose_exception(player, piece: Node, on: bool) -> void:
	if not (player is PhysicsBody3D) or piece == null: return
	var body := piece.get_node_or_null("Body") as PhysicsBody3D
	if body == null: return
	if on: (player as PhysicsBody3D).add_collision_exception_with(body)
	else: (player as PhysicsBody3D).remove_collision_exception_with(body)

@rpc("authority", "call_local", "reliable")
func _notify(text: String, kind: String) -> void:
	Events.toast.emit(text, kind)
