class_name HousingManager
extends Node3D
## Housing entry point → node "Housing" under WorldRoot (group "housing").
## Blueprint houses: every home plot gets a furnished starter room; players attach 3×3 / 5×5 / 10×10
## room blueprints at doorway connectors. Houses are enterable (collision, auto doors, cut-away, lights).
##
## Data (host-authoritative, replicated, saved with the world):
##   GameState.world.plots[str(pid)]["house"] = {
##       "rooms": {rid: {"size": 3|5|10, "gx": int, "gz": int, "rot": 0..3, "style": 0..2, ["furn": [...]]}},
##       "doors": [edge_key, ...],   # open arches between rooms ("x2,z2" = edge midpoint in half grid units)
##       "front": edge_key,          # the front door
##       "next": int }
##   Grid: unit 1.5 m, origin HouseView.origin_of(pid) (starter room = cells 0..2 × 0..2 at the plot's north-centre).
## Networking: client → _rq_*.rpc_id(1) (host calls directly) → host validates + mutates → _apply_*.rpc (call_local).
## Public API: see src/housing/README.md.

## Emitted on every peer when a room is constructed (Quests: `build` objectives).
signal room_built(blueprint_id: String, owner_name: String)

var views: Dictionary = {}           # pid -> HouseView
var attach: HousingAttachMode = null
var _open_panels: Dictionary = {}
var _night_cd := 0.0
var _inside_view: HouseView = null
var _excluded: Array = []            # RIDs excluded from the camera spring arm while inside
var decor: HousingDecor = null       # SPEC v24 Decor Storage (node "Decor": bag sweeper + changed signal)

# ================================================================= setup
func _ready() -> void:
	add_to_group("housing")
	_register_items()
	Authority.register_apply("housing", _apply_grant)   # SPEC v27 durable grants (room take-down refunds)
	Authority.register("housing", _auth_deposit)        # SPEC v27 M4: rooms are pay-first (blueprint + materials)
	attach = HousingAttachMode.new()
	attach.mgr = self
	add_child(attach)
	decor = HousingDecor.new()
	add_child(decor)
	if Net.is_host():
		for pid in plot_count():
			if plot_owner(pid) != "" and house_data(pid).is_empty():
				_set_house(pid, make_starter_house(pid))
	sync_views()
	if Net.is_host():
		for pid in plot_count():
			migrate_props(pid, false)   # SPEC v24: old baked starter furniture -> individually placed props
	lift_indoor_furniture()
	_register_panels.call_deferred()
	Events.plot_claimed.connect(_on_plot_claimed)
	Events.use_item.connect(_on_use_item)
	Events.ui_panel_toggled.connect(func(p, o): _open_panels[p] = o)
	_update_night(true)

func _register_items() -> void:
	for d in HouseKit.item_defs():
		if not ItemDB.has(d.id):
			ItemDB.register(d)
	HousingCatalogue.register_items()

## SPEC v24 panels through the HUD's panel manager (dim, mouse release, input lock, Esc).
func _register_panels() -> void:
	var hud := get_node_or_null("../HUD")
	if hud == null:
		await get_tree().process_frame
		hud = get_node_or_null("../HUD")
	if hud and hud.has_method("register_panel"):
		hud.register_panel("decor", "res://src/housing/housing_decor_panel.gd")
		hud.register_panel("showcase", "res://src/housing/housing_showcase_panel.gd")

# ================================================================= plots (SPEC v12: instanced home plots)
## Number of plot ids (0..count-1): the same range Farm uses (the Home part is its provider).
func plot_count() -> int:
	return FarmManager.plot_count()

## One HouseView per plot id; called again by Home whenever a plot is added.
func sync_views() -> void:
	for pid in plot_count():
		_view(pid)

## The view of a plot, made on demand (a peer can hear about a new plot's house before its plot count is updated).
func _view(pid: int) -> HouseView:
	if not views.has(pid):
		var v: HouseView = HouseView.new()
		v.setup(pid)
		add_child(v)
		views[pid] = v
		v.rebuild(house_data(pid))
	return views[pid]

# ================================================================= helpers / identity
func farm() -> Node:
	return get_node_or_null("../Farm")

func my_name() -> String:
	var f: Node = farm()
	if f and f.has_method("my_name"): return f.my_name()
	var n := String(Net.players.get(Net.my_id(), {}).get("name", ""))
	return n if n != "" else String(GameState.profile.get("name", "Traveller"))

func peer_name(peer: int) -> String:
	var f: Node = farm()
	if f and f.has_method("peer_name"): return f.peer_name(peer)
	if peer == Net.my_id() or peer == 0: return my_name()
	return Net.player_name(peer)

func plot_owner(pid: int) -> String:
	if pid < 0 or pid >= plot_count(): return ""
	var p = GameState.world.get("plots", {}).get(str(pid), {})
	return String(p.get("owner", "")) if p is Dictionary else ""

func my_plot_id() -> int:
	var f: Node = farm()
	if f and f.has_method("my_plot_id"): return f.my_plot_id()
	var me := my_name()
	for i in plot_count():
		if plot_owner(i) == me: return i
	return -1

func local_player() -> Node3D:
	var p := Net.local_player()
	if p == null: p = get_tree().get_first_node_in_group("local_player") as Node3D
	return p

func ui_blocking() -> bool:
	for k in _open_panels:
		if _open_panels[k]: return true
	return false

func view(pid: int) -> HouseView:
	return views.get(pid, null)

func default_style(pid: int) -> int:
	return posmod(pid, HouseKit.STYLES.size())

func house_data(pid: int) -> Dictionary:
	var plots: Dictionary = GameState.world.get("plots", {})
	var p = plots.get(str(pid), null)
	if not (p is Dictionary): return {}
	var h = p.get("house", {})
	return h if h is Dictionary else {}

func _set_house(pid: int, h: Dictionary) -> void:
	if not GameState.world.has("plots"): GameState.world["plots"] = {}
	var plots: Dictionary = GameState.world.plots
	var k := str(pid)
	if not (plots.get(k) is Dictionary):
		plots[k] = {"owner": "", "help": true, "tiles": {}, "buildings": {}}
	plots[k]["house"] = h

# ================================================================= starter house
func make_starter_house(pid: int) -> Dictionary:
	var room := {"size": 3, "gx": 0, "gz": 0, "rot": 0, "style": default_style(pid), "furn": [
		{"m": "rug_pattern", "x": 0.25, "z": 0.45, "r": 0.0},
		{"m": "bed", "x": -1.28, "z": -0.68, "r": 0.0},
		{"m": "bedside", "x": -0.4, "z": -1.55, "r": 0.0},
		{"m": "dresser", "x": 0.72, "z": -1.66, "r": 0.0},
		{"m": "table", "x": 1.2, "z": -0.35, "r": 0.0},
		{"m": "chair", "x": 1.2, "z": 0.4, "r": 180.0},
		{"m": "chair", "x": 0.42, "z": -0.35, "r": 90.0},
		{"m": "lamp", "x": 1.62, "z": -1.62, "r": 0.0},
		{"m": "armchair", "x": -1.3, "z": 1.2, "r": 135.0},
		{"m": "basket", "x": 1.74, "z": -1.08, "r": 20.0},
		{"m": "plant_floor", "x": 1.62, "z": 1.6, "r": 0.0},
		{"m": "plant_floor", "x": -1.65, "z": 1.72, "r": 140.0},
		{"m": "curtains", "x": 0.0, "z": -1.95, "r": 180.0},
		{"m": "curtains", "x": 1.95, "z": 0.0, "r": 90.0},
		{"m": "curtains", "x": -1.95, "z": 0.0, "r": -90.0},
		{"m": "clock", "x": -1.3, "z": 1.95, "r": 0.0},
		{"m": "shelf_books", "x": 1.95, "z": 1.25, "r": 90.0},
		{"m": "herbs", "x": 1.5, "z": 1.95, "r": 0.0},
		{"m": "frame_a", "x": -1.28, "z": -1.95, "r": 180.0},
		{"m": "frame_b", "x": -1.95, "z": 1.2, "r": -90.0},
		{"m": "hydrangea_blue", "x": -1.4, "z": 3.15, "r": 20.0},
		{"m": "hydrangea_pink", "x": 1.4, "z": 3.15, "r": -35.0},
		{"m": "chest", "x": 1.0, "z": 1.62, "r": 180.0},   # SPEC v24: the starter home has a chest (opens storage + Decor)
	]}
	var front: String = HouseRoom.segment_edge(room, "S", 1).key
	return {"rooms": {"r1": room}, "doors": [], "front": front, "next": 2}

func _on_plot_claimed(pid: int, owner_name: String) -> void:
	if not Net.is_host() or owner_name == "" or not house_data(pid).is_empty(): return
	var h: Dictionary = make_starter_house(pid)
	_set_house(pid, h)
	migrate_props(pid, true, "build")   # sends the house, then its starter props as placed objects

# ================================================================= SPEC v24: placed starter props
## Host: turns a plot's baked room furniture ("furn" lists: the old starter set, or a fresh starter house) into Farm
## buildings in exactly the same spots, owned by the plot owner, so build mode can move / rotate / pick each one up.
## The house is re-sent without "furn" first (so clients have the floor before the props arrive). live=false: world boot
## (no peers yet; writes the data and the local views directly). Returns the number of props created.
func migrate_props(pid: int, live := true, fx := "") -> int:
	if not Net.is_host(): return 0
	var f: Node = farm()
	var h: Dictionary = house_data(pid)
	var owner := plot_owner(pid)
	if f == null or not f.has_method("plot_data") or h.is_empty() or owner == "": return 0
	var props: Array = []
	var o: Vector3 = HouseView.origin_of(pid)
	for rid in h.get("rooms", {}):
		var r: Dictionary = h.rooms[rid]
		if not r.has("furn"): continue
		var list = r.get("furn", [])
		r.erase("furn")
		if not (list is Array): continue
		var n := int(r.get("size", 3))
		var centre := o + Vector3((int(r.gx) + n * 0.5) * HouseKit.U, 0.0, (int(r.gz) + n * 0.5) * HouseKit.U)
		var yaw := -int(r.get("rot", 0)) * PI * 0.5
		var inner: float = HouseKit.half(n) - HouseKit.T
		for it in list:
			if not (it is Dictionary): continue
			var bid := String(HousingCatalogue.STARTER_MAP.get(String(it.get("m", "")), ""))
			if bid == "" or not BuildCatalogue.has(bid): continue
			var lx := float(it.get("x", 0.0))
			var lz := float(it.get("z", 0.0))
			if bool(BuildCatalogue.get_entry(bid).get("wall", false)):
				if absf(lx) > inner - HousingCatalogue.WALL_INSET: lx = signf(lx) * (inner - HousingCatalogue.WALL_INSET)
				if absf(lz) > inner - HousingCatalogue.WALL_INSET: lz = signf(lz) * (inner - HousingCatalogue.WALL_INSET)
			var wp: Vector3 = centre + Basis(Vector3.UP, yaw) * Vector3(lx, 0.0, lz)
			props.append({"id": bid, "x": wp.x, "z": wp.z, "rot": fposmod(float(it.get("r", 0.0)) + rad_to_deg(yaw), 360.0),
				"owner": owner, "starter": true})
	if props.is_empty() and fx == "": return 0
	if live: _apply_house.rpc(pid, h, fx)
	else: _view(pid).rebuild(h)
	for b in props:
		var uid: String = f._new_uid()
		if live:
			f._apply_building.rpc(pid, uid, b, "")
		else:
			f.plot_data(pid).buildings[uid] = b
			if f.has_method("_plot_node"): f._plot_node(pid).set_building(uid, b, "")
	if not props.is_empty() and f.has_method("_log"):
		f._log(pid, owner, "unpacked the starter furniture", "house")
	return props.size()

## Farm builds its objects before Housing exists, so indoor furniture loaded from a save starts on the ground (y 0).
## Lift every indoor "furniture" object to the house floor (called after the views are built).
func lift_indoor_furniture() -> void:
	var f: Node = farm()
	if f == null or not ("plot_nodes" in f): return
	for pn in f.plot_nodes:
		if not ("buildings" in pn): continue
		for b in pn.buildings.values():
			if not (b is Node3D) or not is_instance_valid(b): continue
			var e: Dictionary = b.get("entry") if b.get("entry") is Dictionary else {}
			if String(e.get("category", "")) == "furniture" and is_inside(b.position) and b.position.y < HouseKit.FLOOR_Y - 0.01:
				b.position.y = floor_height(b.position)

## Host: wall decor (curtains, frames, clock, shelf) hanging where a new doorway was cut goes back to its placer's
## Decor Storage (online: durable grant; offline: their Returned Items, which sweep into Decor Storage when collected).
func _clear_doorway(pid: int, door_key: String) -> void:
	var f: Node = farm()
	if f == null or not f.has_method("plot_data"): return
	var xz := door_key.split(",")
	if xz.size() != 2: return
	var o: Vector3 = HouseView.origin_of(pid)
	var mid := Vector2(o.x + float(xz[0]) * 0.5 * HouseKit.U, o.z + float(xz[1]) * 0.5 * HouseKit.U)
	var blds: Dictionary = f.plot_data(pid).get("buildings", {})
	var moved := {}   # placer -> [names]
	for uid in blds.keys():
		var b: Dictionary = blds[uid]
		if not bool(BuildCatalogue.get_entry(String(b.id)).get("wall", false)): continue
		if Vector2(float(b.x), float(b.z)).distance_to(mid) > DOORWAY_CLEAR_M: continue
		var placer := String(b.get("owner", plot_owner(pid)))
		f._apply_building.rpc(pid, uid, {}, "remove")
		f._log(pid, placer, "moved to Decor Storage (new doorway)", String(b.id), uid)
		var peer := _peer_of(placer)
		if peer != 0 and f.has_method("_grant_durable"):
			f._grant_durable(peer, {"add": {String(b.id): 1}})
		elif f.has_method("_mail_add"):
			f._mail_add(placer, String(b.id), 1)
		if not moved.has(placer): moved[placer] = []
		moved[placer].append(BuildCatalogue.get_entry(String(b.id)).get("name", b.id))
	for placer in moved:
		var peer := _peer_of(placer)
		if peer != 0:
			_grant(peer, {"toast": "%s went back to your Decor Storage: the new doorway cut that wall." % ", ".join(PackedStringArray(moved[placer]))})

const DOORWAY_CLEAR_M := 0.8

# ================================================================= SPEC v24: wall snapping + table tops (Farm build mode asks)
## Nearest inner wall face of a house room within `reach` of a world point: {ok, pos, rot (deg, facing into the room)}.
## Wall pieces were authored with their back on the wall line, facing -Z; rot 0 = hangs on the room's +Z wall.
## grid: snap along the wall in 0.25 m steps (Z free placement: no snapping along it).
func wall_snap(pos: Vector3, grid := true, reach := 1.3) -> Dictionary:
	var best := {"ok": false}
	var best_d := reach
	for pid in views:
		var v: HouseView = views[pid]
		for rid in v.rooms:
			var rm: HouseRoom = v.rooms[rid]
			var inner: float = HouseKit.half(rm.size) - HouseKit.T - HousingCatalogue.WALL_INSET
			var lp: Vector3 = rm.global_transform.affine_inverse() * pos
			if absf(lp.x) > inner + reach or absf(lp.z) > inner + reach: continue
			# [normal-axis value, along, local rot]
			for w in [[Vector3(0, 0, -1), 180.0], [Vector3(0, 0, 1), 0.0], [Vector3(1, 0, 0), 90.0], [Vector3(-1, 0, 0), -90.0]]:
				var n: Vector3 = w[0]
				var d := absf(lp.dot(n) - inner)
				if d >= best_d: continue
				var t := Vector3(-n.z, 0, n.x)
				var along := clampf(lp.dot(t), -inner + 0.35, inner - 0.35)
				if grid: along = snappedf(along, 0.25)
				var local := n * inner + t * along
				# don't hang it in a doorway / arch: the segment there must be a plain or window wall
				var side := "N" if n.z < 0 else ("S" if n.z > 0 else ("E" if n.x > 0 else "W"))
				var seg := clampi(int(floor((along + HouseKit.half(rm.size)) / HouseKit.U)), 0, rm.size - 1)   # t = the side's local x
				var kind := String(rm.segment_kind.get(side + str(seg), "plain"))
				if kind in ["arch", "door"]: continue
				best_d = d
				best = {"ok": true, "pos": rm.global_transform * local, "rot": fposmod(float(w[1]) + rad_to_deg(rm.rotation.y), 360.0), "pid": int(pid)}
	return best

## Small decor standing on the surface piece `uid` (table, bedside table, dresser): their uids (Farm carries them
## along when the piece is moved, and picks them up with it).
func items_on(pid: int, uid: String) -> Array:
	var out := []
	var f: Node = farm()
	if f == null or not f.has_method("building_rect"): return out
	var blds: Dictionary = f.plot_data(pid).get("buildings", {})
	var t: Dictionary = blds.get(uid, {})
	if t.is_empty() or surface_height_of(String(t.id)) <= 0.0: return out
	var r: Rect2 = f.building_rect(String(t.id), Vector3(float(t.x), 0, float(t.z)), float(t.get("rot", 0.0))).grow(-0.05)
	for u in blds:
		if u == uid: continue
		var b: Dictionary = blds[u]
		if bool(BuildCatalogue.get_entry(String(b.id)).get("tabletop", false)) and r.has_point(Vector2(float(b.x), float(b.z))):
			out.append(u)
	return out

## Top height of a surface piece (table, bedside table, dresser) above its floor; 0 = not a surface.
func surface_height_of(bid: String) -> float:
	return float(HousingCatalogue.SURFACES.get(bid, 0.0))

## Small "tabletop" decor standing on a table / bedside table / dresser: height of that surface above the floor (0 = none).
func surface_top(pid: int, pos: Vector3, bid: String) -> float:
	if not bool(BuildCatalogue.get_entry(bid).get("tabletop", false)): return 0.0
	var f: Node = farm()
	if f == null or not f.has_method("building_rect"): return 0.0
	var best := 0.0
	for uid in f.plot_data(pid).get("buildings", {}):
		var b: Dictionary = f.plot_data(pid).buildings[uid]
		var top := float(HousingCatalogue.SURFACES.get(String(b.id), 0.0))
		if top <= 0.0: continue
		var r: Rect2 = f.building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.get("rot", 0.0)))
		if r.grow(-0.05).has_point(Vector2(pos.x, pos.z)): best = maxf(best, top)
	return best

func _peer_of(who: String) -> int:
	if who == my_name(): return Net.my_id()
	for id in Net.players:
		if String(Net.players[id].get("name", "")) == who: return int(id)
	return 0

# ================================================================= P71: lamps switch on / off (E), saved + synced
## The owner, whoever placed the lamp, or a visitor allowed to move things may switch it.
func can_toggle_light(pid: int, uid: String, who: String) -> bool:
	var f: Node = farm()
	if f == null or who == "": return false
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	if b.is_empty(): return false
	return who == plot_owner(pid) or who == String(b.get("owner", "")) or bool(f.can(pid, who, "move"))

func toggle_light(pid: int, uid: String) -> void:
	_send("_rq_light", [pid, uid])

@rpc("any_peer", "call_remote", "reliable")
func _rq_light(pid: int, uid: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not Authority.rate(peer, "house_light", 6.0, 6.0, "housing"): return
	var f: Node = farm()
	if f == null or pid < 0 or pid >= plot_count(): return
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	if b.is_empty() or not can_toggle_light(pid, uid, peer_name(peer)): return
	var on := not bool(b.get("lit", true))
	b["lit"] = on
	if Net.offline: _apply_light(pid, uid, on)
	else: _apply_light.rpc(pid, uid, on)

@rpc("authority", "call_local", "reliable")
func _apply_light(pid: int, uid: String, on: bool) -> void:
	var f: Node = farm()
	if f == null: return
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	if not b.is_empty(): b["lit"] = on
	var n = f.plot_nodes[pid].buildings.get(uid, null) if "plot_nodes" in f and pid < f.plot_nodes.size() else null
	if n and n.has_method("set_lit"):
		n.set_lit(on)
		HouseFx.sound("ui_click", n.global_position)
	_refresh_windows(pid)

# ================================================================= SPEC v24: showcases (aquarium, bug house)
## Species a showcase shows (building data "tank"), in order.
func showcase_species(pid: int, uid: String) -> Array:
	var f: Node = farm()
	if f == null: return []
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	var t = b.get("tank", [])
	return (t as Array).duplicate() if t is Array else []

## Species the local character may put into a showcase of `kind` ("fish" | "bug"): every one they have ever caught.
static func caught_species(kind: String) -> Array:
	var out := []
	var ids: Array = []
	if kind == "fish":
		ids = FishingSpecies.ids()
	else:
		for it in ItemDB.by_category("bug"): ids.append(String(it.id))
	var col = GameState.profile.get("collection", {})
	for id in ids:
		var seen := col is Dictionary and (col as Dictionary).has(id)
		if kind == "fish" and FishingJournal.count(id) > 0: seen = true
		if seen: out.append(String(id))
	return out

## True if `who` may change what a showcase holds (the person who placed it, or the plot owner).
func can_edit_showcase(pid: int, uid: String, who: String) -> bool:
	var f: Node = farm()
	if f == null or who == "": return false
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	if b.is_empty(): return false
	return String(b.get("owner", "")) == who or plot_owner(pid) == who

## Progression (accomplishment rewards) and anyone else granting decor: straight into the local Decor Storage.
## Not decor -> the bag. Returns true if it went to Decor Storage.
func decor_storage_add(id: String, qty := 1) -> bool:
	if HousingDecor.add(id, qty): return true
	Inventory.add(id, qty)
	return false

func set_showcase(pid: int, uid: String, species: Array) -> void:
	_send("_rq_showcase", [pid, uid, species])

@rpc("any_peer", "call_remote", "reliable")
func _rq_showcase(pid: int, uid: String, species: Array) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var f: Node = farm()
	if f == null: return
	var b: Dictionary = f.plot_data(pid).buildings.get(uid, {})
	var e: Dictionary = BuildCatalogue.get_entry(String(b.get("id", "")))
	var kind := String(e.get("showcase", ""))
	if b.is_empty() or kind == "": return
	if not can_edit_showcase(pid, uid, peer_name(peer)):
		_grant(peer, {"fail": "Only the person who placed it can change what's inside."})
		return
	var clean := []
	for s in species:
		var id := String(s)
		if id in clean: continue
		var ok := FishingSpecies.is_fish(id) if kind == "fish" else String(ItemDB.get_item(id).get("category", "")) == "bug"
		if ok: clean.append(id)
	if clean.size() > int(e.get("slots", 1)):
		_grant(peer, {"fail": "That only holds %d kinds." % int(e.get("slots", 1))})
		return
	var nb: Dictionary = b.duplicate(true)
	nb["tank"] = clean
	f._apply_building.rpc(pid, uid, nb, "showcase")

# ================================================================= SPEC v24: wallpaper + floors
## [pid, rid] of the house room the local player stands in, if they may decorate it (owner or "build"), else [].
func local_room() -> Array:
	var me: Node3D = local_player()
	if me == null: return []
	for pid in views:
		var v: HouseView = views[pid]
		for rid in v.rooms:
			var a: AABB = v.rooms[rid].interior_aabb()
			a.position.y -= 0.6
			a.size.y += 0.6
			if a.has_point(me.global_position):
				return [int(pid), String(rid)] if can_build(int(pid), my_name()) else []
	return []

func room_finish(pid: int, rid: String) -> Dictionary:
	var r: Dictionary = house_data(pid).get("rooms", {}).get(rid, {})
	return {"wall": String(r.get("wallpaper", "")), "floor": String(r.get("flooring", ""))}

## Paint a room's walls ("wall") or floor ("floor") with a wallpaper / floor from Decor Storage ("" = back to plain).
## Never used up: owning one lets you use it in every room.
func apply_finish(pid: int, rid: String, kind: String, id: String) -> void:
	if id != "" and HousingDecor.owned(id) <= 0:
		Events.toast.emit("You don't have that in your Decor Storage.", "warn")
		return
	_send("_rq_finish", [pid, rid, kind, id])

@rpc("any_peer", "call_remote", "reliable")
func _rq_finish(pid: int, rid: String, kind: String, id: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var h: Dictionary = house_data(pid)
	if not h.get("rooms", {}).has(rid) or not kind in ["wall", "floor"]: return
	if not can_build(pid, who):
		_grant(peer, {"fail": "%s hasn't let you decorate this house." % plot_owner(pid)})
		return
	if id != "" and HousingDecor.finish_kind(id) != kind: return
	_apply_finish.rpc(pid, rid, kind, id)
	_log(pid, who, "decorated a room", id if id != "" else "plain")

@rpc("authority", "call_local", "reliable")
func _apply_finish(pid: int, rid: String, kind: String, id: String) -> void:
	var h: Dictionary = house_data(pid)
	var r = h.get("rooms", {}).get(rid, null)
	if not (r is Dictionary): return
	var key := "wallpaper" if kind == "wall" else "flooring"
	if id == "": r.erase(key)
	else: r[key] = id
	_view(pid).rebuild(h)
	_refresh_inside()
	var live := HousingDecor.live()
	if live: live.changed.emit()

# ================================================================= queries (public)
## World rects (XZ) of each room's footprint on a plot.
func house_rects(pid: int) -> Array:
	var out := []
	var h: Dictionary = house_data(pid)
	var o: Vector3 = HouseView.origin_of(pid) if pid >= 0 else Vector3.ZERO
	for rid in h.get("rooms", {}):
		var r: Dictionary = h.rooms[rid]
		var n := int(r.size)
		out.append(Rect2(o.x + int(r.gx) * HouseKit.U, o.z + int(r.gz) * HouseKit.U, n * HouseKit.U, n * HouseKit.U))
	return out

## SPEC/Farm: interior volumes (world AABBs, inside the walls) of a plot's house.
func get_house_bounds(pid: int) -> Array:
	var out := []
	var v: HouseView = view(pid)
	if v:
		for r in v.rooms.values(): out.append(r.interior_aabb())
	return out

## True if a world position is inside any house (any plot).
func is_inside(pos: Vector3) -> bool:
	for v in views.values():
		if v.contains(pos): return true
	return false

## Plot id whose house contains pos, or -1.
func house_at(pos: Vector3) -> int:
	for pid in views:
		if views.has(pid) and views[pid].contains(pos): return pid
	return -1

## True if a ground rect (world XZ) overlaps a house footprint (incl. a little porch room) — Farm uses this.
func blocks_rect(pid: int, r: Rect2) -> bool:
	for hr in house_rects(pid):
		if (hr as Rect2).grow(0.15).intersects(r): return true   # SPEC v24: porch flowers / pots may stand against the walls
	var d: Vector3 = get_house_door(pid)
	if d != Vector3.ZERO and Rect2(d.x - 0.7, d.z - 0.9, 1.4, 1.8).intersects(r): return true   # keep the step clear
	return false

## Farm calls this before placing soil/decor/fences (same as blocks_rect).
func is_area_blocked(pid: int, r: Rect2) -> bool:
	return blocks_rect(pid, r)

## Height of the walkable floor at a world point (house floor inside, else 0). For indoor furniture.
func floor_height(pos: Vector3) -> float:
	return HouseKit.FLOOR_Y if is_inside(pos) else 0.0

## NPC team: world point just outside the front door (on the step), facing out. Vector3.ZERO if no house.
func get_house_door(pid: int) -> Vector3:
	var h: Dictionary = house_data(pid)
	var front := String(h.get("front", ""))
	if front == "": return Vector3.ZERO
	var xz := front.split(",")
	var mid := Vector2(float(xz[0]) * 0.5, float(xz[1]) * 0.5)
	var out: Vector2 = _front_out(h, front)
	var o: Vector3 = HouseView.origin_of(pid)
	return o + Vector3(mid.x + out.x * 0.8, 0, mid.y + out.y * 0.8) * HouseKit.U

func _front_out(h: Dictionary, key: String) -> Vector2:
	for rid in h.get("rooms", {}):
		var r: Dictionary = h.rooms[rid]
		for side in HouseKit.SIDES:
			for i in int(r.size):
				var e: Dictionary = HouseRoom.segment_edge(r, side, i)
				if e.key == key: return Vector2(e.out)
	return Vector2(0, 1)

## UI: blueprint catalogue.
func catalogue() -> Array:
	var out := []
	for b in HouseKit.BLUEPRINTS:
		var cost: Dictionary = b.cost.duplicate()
		var it: Dictionary = ItemDB.get_item(b.id)
		out.append({"id": b.id, "name": String(it.get("name", b.name)), "size": int(b.size), "cost": cost,
			"price": int(it.get("buy", b.price)), "desc": String(it.get("desc", b.desc)), "note": b.note, "model_preview": HouseKit.DIR + "room_%d_preview.glb" % int(b.size),
			"icon": HouseKit.icon_path(b.id)})
	return out

## Free connectors on a plot's house: [{key, mid: Vector2, out: Vector2i, rid}]
func free_connectors(pid: int) -> Array:
	var out := []
	var h: Dictionary = house_data(pid)
	if h.is_empty(): return out
	var rooms: Dictionary = h.rooms
	var doors: Array = h.get("doors", [])
	for rid in rooms:
		var r: Dictionary = rooms[rid]
		var n := int(r.size)
		for side in HouseKit.SIDES:
			for i in range(1, n - 1):
				var e: Dictionary = HouseRoom.segment_edge(r, side, i)
				if e.key in doors or e.key == String(h.get("front", "")): continue
				var b: Vector2 = e.beyond
				if HouseRoom.room_at_cell(rooms, floori(b.x), floori(b.y)) != "": continue
				out.append({"key": e.key, "mid": e.mid, "out": e.out, "rid": rid})
	return out

## SPEC v7: owners always; visitors need the plot's "build" permission (Farm.can).
func can_build(pid: int, who: String) -> bool:
	if pid < 0 or who == "": return false
	var o := plot_owner(pid)
	if o == "": return false
	if o == who: return true
	var f: Node = farm()
	return f != null and f.has_method("can") and bool(f.can(pid, who, "build"))

## The plot the local player is building on: the one they stand on if allowed, else their own.
func target_plot_id() -> int:
	var me: Node3D = local_player()
	if me:
		var here := Layout.plot_at(me.global_position)
		if here >= 0 and not house_data(here).is_empty() and can_build(here, my_name()): return here
	return my_plot_id()

func _log(pid: int, who: String, what: String, id: String) -> void:
	var f: Node = farm()
	if f and f.has_method("_log"): f._log(pid, who, what, id)

## Placement check for a new room (grid coords). "" = OK.
func check_attach(pid: int, n: int, gx: int, gz: int, who: String) -> String:
	if pid < 0: return "Go through the Home Gate first."
	if not can_build(pid, who):
		return "%s hasn't given you permission to build here." % plot_owner(pid) if plot_owner(pid) != "" else "Go through the Home Gate first."
	var h: Dictionary = house_data(pid)
	var rooms: Dictionary = h.get("rooms", {})
	var gr := Rect2i(gx, gz, n, n)
	for rid in rooms:
		var r: Dictionary = rooms[rid]
		if gr.intersects(Rect2i(int(r.gx), int(r.gz), int(r.size), int(r.size))): return "Overlaps your house"
	var o: Vector3 = HouseView.origin_of(pid)
	var wr := Rect2(o.x + gx * HouseKit.U, o.z + gz * HouseKit.U, n * HouseKit.U, n * HouseKit.U)
	if not Layout.plot_rect(pid).encloses(wr.grow(0.55)): return "Must stay inside your plot"
	var f: Node = farm()
	if f and f.has_method("is_area_free") and f.has_method("building_rect"):
		# SPEC v24: furniture standing INSIDE the existing rooms (the starter props are Farm buildings) can't be in the new
		# room's way: the new room only shares a wall with them. Only objects outside the house count.
		var mine: Array = house_rects(pid)
		var test2 := wr.grow(0.3)
		for uid in f.plot_data(pid).get("buildings", {}):
			var b: Dictionary = f.plot_data(pid).buildings[uid]
			var bp := Vector2(float(b.x), float(b.z))
			var indoors := false
			for hr in mine:
				if (hr as Rect2).has_point(bp): indoors = true
			if indoors: continue
			var br: Rect2 = f.building_rect(String(b.id), Vector3(bp.x, 0, bp.y), float(b.get("rot", 0.0)))
			# porch flowers / pots (clutter) may stand right against a wall: only their real footprint counts, no margin
			var e: Dictionary = BuildCatalogue.get_entry(String(b.id))
			var soft := bool(e.get("clutter", false)) or bool(e.get("wall", false))
			if br.grow(-0.05).intersects(wr if soft else test2): return "Something on your farm is in the way"
	elif f and f.has_method("is_area_free"):
		if not f.is_area_free(pid, wr.grow(0.3)): return "Something on your farm is in the way"
	elif f and f.has_method("plot_data"):
		var pd: Dictionary = f.plot_data(pid)
		var test := wr.grow(0.3)
		for key in pd.get("tiles", {}):
			var xz: PackedStringArray = String(key).split(",")
			var c := Layout.tile_center(pid, int(xz[0]), int(xz[1]))
			if Rect2(c.x - Layout.TILE * 0.5, c.z - Layout.TILE * 0.5, Layout.TILE, Layout.TILE).intersects(test):
				return "Your farm soil is in the way"
		if f.has_method("building_rect"):
			for uid in pd.get("buildings", {}):
				var b: Dictionary = pd.buildings[uid]
				var br: Rect2 = f.building_rect(String(b.id), Vector3(float(b.x), 0, float(b.z)), float(b.get("rot", 0.0)))
				if br.grow(-0.05).intersects(test): return "Something's in the way"
	return ""

## Removal check. "" = OK.
func check_remove(pid: int, rid: String, who: String) -> String:
	if not can_build(pid, who): return "You don't have permission to change this house."
	var h: Dictionary = house_data(pid)
	var rooms: Dictionary = h.get("rooms", {})
	if not rooms.has(rid): return "Nothing to remove."
	if rooms.size() <= 1: return "Your house needs at least one room."
	if _room_has_front(h, rid): return "The front door room keeps your house standing."
	# remaining rooms must stay connected through doorways
	var rest := rooms.keys().filter(func(r): return r != rid)
	var adj: Dictionary = _adjacency(h, rid)
	var seen := {rest[0]: true}
	var stack := [rest[0]]
	while not stack.is_empty():
		var cur = stack.pop_back()
		for nb in adj.get(cur, []):
			if not seen.has(nb):
				seen[nb] = true
				stack.append(nb)
	if seen.size() < rest.size(): return "Other rooms are only reachable through this one."
	return ""

func _room_has_front(h: Dictionary, rid: String) -> bool:
	var r: Dictionary = h.rooms[rid]
	for side in HouseKit.SIDES:
		for i in int(r.size):
			if HouseRoom.segment_edge(r, side, i).key == String(h.get("front", "")): return true
	return false

## rid -> [rid...] linked by doorway edges (excluding `skip`).
func _adjacency(h: Dictionary, skip := "") -> Dictionary:
	var edge_rooms := {}
	for rid in h.rooms:
		if rid == skip: continue
		var r: Dictionary = h.rooms[rid]
		for side in HouseKit.SIDES:
			for i in int(r.size):
				var k: String = HouseRoom.segment_edge(r, side, i).key
				if k in h.get("doors", []):
					if not edge_rooms.has(k): edge_rooms[k] = []
					edge_rooms[k].append(rid)
	var adj := {}
	for k in edge_rooms:
		var l: Array = edge_rooms[k]
		if l.size() == 2:
			adj[l[0]] = adj.get(l[0], []) + [l[1]]
			adj[l[1]] = adj.get(l[1], []) + [l[0]]
	return adj

# ================================================================= UI / attach API
func enter_attach_mode(blueprint_id: String) -> bool:
	var f: Node = farm()
	if f and f.has_method("exit_build_mode"): f.exit_build_mode()
	return attach.enter(blueprint_id)

func enter_remove_mode() -> bool:
	var f: Node = farm()
	if f and f.has_method("exit_build_mode"): f.exit_build_mode()
	return attach.enter_remove()

func exit_attach_mode() -> void:
	attach.exit()

func is_attach_mode_active() -> bool:
	return attach.active

func _on_use_item(item_id: String, player) -> void:
	if not HouseKit.is_blueprint(item_id): return
	if player and player.has_method("is_local") and not player.is_local(): return
	if attach.active: return
	enter_attach_mode(item_id)

## Hammer swing for the local player (awaitable): uses Player.play_tool_swing when available.
func swing_hammer(at: Vector3) -> void:
	var me: Node3D = local_player()
	if me == null: return
	if me.has_method("face_towards"): me.face_towards(at)
	var hammer := "res://assets/custom/tools/hammer.glb"
	var it := ItemDB.get_item("hammer")
	if String(it.get("model", "")) != "": hammer = String(it.model)
	var done := [false]
	var run := func():
		if me.has_method("play_tool_swing"):
			await me.play_tool_swing("hammer", at)
		elif me.has_method("play_action"):
			await me.play_action("1H_Melee_Attack_Chop", -1, hammer if ResourceLoader.exists(hammer) else "")
		done[0] = true
	run.call()
	await get_tree().create_timer(0.42).timeout
	HouseFx.sound("build_hammer", at)
	HouseFx.dust(self, Vector3(at.x, 0, at.z), 1.2, 8)
	var t := 0.0
	while not done[0] and t < 2.5:
		await get_tree().process_frame
		t += get_process_delta_time()

# ================================================================= networking
func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else Net.my_id()

func _send(method: String, args: Array) -> void:
	if Net.is_host():
		callv(method, args)
	else:
		callv("rpc_id", [1, method] + args)

## SPEC v27 M4: pay first (journaled Authority deposit of the blueprint + materials); the host builds or refunds.
## A double click can't build two rooms for one set of materials.
func request_attach(pid: int, bp: String, gx: int, gz: int, rot: int, style: int, door_key: String) -> void:
	var cost := attach_cost(bp)
	if cost.is_empty(): return
	if Authority.deposit("housing", "attach", [pid, bp, gx, gz, rot, style, door_key], cost) == "":
		Events.toast.emit("You don't have the blueprint and materials for that room.", "warn")

## Blueprint + materials a room costs ({} = unknown blueprint).
static func attach_cost(bp: String) -> Dictionary:
	var b: Dictionary = HouseKit.blueprint(bp)
	if b.is_empty(): return {}
	var cost: Dictionary = {bp: 1}
	for k in b.cost: cost[k] = int(cost.get(k, 0)) + int(b.cost[k])
	return cost

## Authority deposit handler (host). The client has ALREADY handed over `items` (journaled).
## {ok: true} keeps them (room built); {ok: false, why} gives everything back.
func _auth_deposit(peer: int, who: String, op: String, args: Array, items: Dictionary, coins: int) -> Dictionary:
	if coins != 0 or op != "attach" or args.size() < 7: return {"ok": false, "why": "That isn't something you can do here."}
	var bp := String(args[1])
	var cost := attach_cost(bp)
	if cost.is_empty() or not SocialCore.items_equal(cost, items): return {"ok": false, "why": "That isn't what the room costs."}
	var why := _do_attach(peer, who, int(args[0]), bp, int(args[2]), int(args[3]), int(args[4]), int(args[5]), String(args[6]))
	return {"ok": why == "", "why": why}

func request_remove(pid: int, rid: String) -> void:
	_send("_rq_remove", [pid, rid])

## Host only (reached through the "attach" deposit). No longer an RPC: a client could build without paying.
## Returns "" when the room was built (the deposit is kept), else the reason (the deposit is refunded).
func _do_attach(peer: int, who: String, pid: int, bp: String, gx: int, gz: int, rot: int, style: int, door_key: String) -> String:
	if not Net.is_host(): return "Only the host builds."
	if not Authority.rate(peer, "house_build", 0.67, 1.0, "housing"): return "One room at a time."
	var b: Dictionary = HouseKit.blueprint(bp)
	if b.is_empty(): return "That isn't a blueprint."
	var n := int(b.size)
	var why: String = check_attach(pid, n, gx, gz, who)
	if why == "":
		# the doorway must be a free connector touching the new room
		var ok := false
		for c in free_connectors(pid):
			if c.key == door_key:
				var beyond: Vector2 = c.mid + Vector2(c.out) * 0.5
				ok = Rect2(gx, gz, n, n).has_point(beyond)
		if not ok: why = "That doorway is taken."
	if why != "": return why
	var h: Dictionary = house_data(pid)
	var rid := "r%d" % int(h.get("next", 2))
	h["next"] = int(h.get("next", 2)) + 1
	var room := {"size": n, "gx": gx, "gz": gz, "rot": posmod(rot, 4), "style": posmod(style, HouseKit.STYLES.size())}
	h.rooms[rid] = room
	h.doors.append(door_key)
	_apply_room.rpc(pid, rid, room, door_key)
	_clear_doorway(pid, door_key)
	_log(pid, who, "built a room", bp)
	# paid already (deposit): only XP + the toast go back
	_grant(peer, {"xp": {"building": int(b.xp)}, "toast": "Your %s is built!" % b.name.replace(" Blueprint", "")})
	return ""

@rpc("authority", "call_local", "reliable")
func _apply_room(pid: int, rid: String, room: Dictionary, door_key: String) -> void:
	var h: Dictionary = house_data(pid)
	if h.is_empty(): return
	if not Net.is_host():
		h.rooms[rid] = room
		if not door_key in h.doors: h.doors.append(door_key)
		var nx := int(rid.substr(1)) + 1
		h["next"] = maxi(int(h.get("next", 2)), nx)
	_view(pid).rebuild(h, rid)
	_refresh_inside()
	room_built.emit(String(HouseKit.blueprint_for_size(int(room.get("size", 3))).get("id", "")), plot_owner(pid))

@rpc("any_peer", "call_remote", "reliable")
func _rq_remove(pid: int, rid: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	if not Authority.rate(peer, "house_build", 0.67, 1.0, "housing"): return
	var why: String = check_remove(pid, rid, peer_name(peer))
	if why != "":
		_grant(peer, {"fail": why})
		return
	var h: Dictionary = house_data(pid)
	var n := int(h.rooms[rid].size)
	var gone: Array = _remove_room(h, rid)
	_apply_remove.rpc(pid, rid, gone)
	var b: Dictionary = HouseKit.blueprint_for_size(n)
	var add: Dictionary = {String(b.id): 1}
	for k in b.cost: add[k] = int(b.cost[k])
	var who := peer_name(peer)
	var owner := plot_owner(pid)
	_log(pid, who, "removed a room", String(b.id))
	var f: Node = farm()
	if who != owner and f and f.has_method("_mail_add"):
		# SPEC v7: what a visitor takes down goes back to the OWNER (Returned Items box), never the visitor's bag
		for k in add: f._mail_add(owner, k, int(add[k]))
		_grant(peer, {"toast": "Room taken down — materials sent to %s's Returned Items." % owner})
	else:
		var pay := {"add": add, "toast": "Room taken down — blueprint and materials returned."}
		if peer != Net.my_id() and peer != 0: Authority.grant(peer, "housing", pay)   # durable, after the world save
		else: _grant(peer, pay)

func _remove_room(h: Dictionary, rid: String) -> Array:
	var r: Dictionary = h.rooms[rid]
	var gone := []
	for side in HouseKit.SIDES:
		for i in int(r.size):
			var k: String = HouseRoom.segment_edge(r, side, i).key
			if k in h.doors:
				h.doors.erase(k)
				gone.append(k)
	h.rooms.erase(rid)
	return gone

@rpc("authority", "call_local", "reliable")
func _apply_remove(pid: int, rid: String, _gone: Array) -> void:
	var h: Dictionary = house_data(pid)
	if h.is_empty(): return
	if not Net.is_host() and h.rooms.has(rid):
		_remove_room(h, rid)
	var v: HouseView = _view(pid)
	if v.rooms.has(rid):
		HouseFx.dust(self, v.rooms[rid].global_position, v.rooms[rid].size * HouseKit.U * 0.5, 18)
	v.rebuild(h)
	_refresh_inside()

@rpc("authority", "call_local", "reliable")
func _apply_house(pid: int, h: Dictionary, fx: String) -> void:
	_set_house(pid, h)
	_view(pid).rebuild(h, "r1" if fx == "build" else "")
	_refresh_inside()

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
		Inventory.add(id, int(p.add[id]))
	for s in p.get("xp", {}):
		Skills.add_xp(s, int(p.xp[s]))
	if p.has("toast"):
		Events.toast.emit(String(p.toast), "good")
		HouseFx.sound("level")

# ================================================================= per frame: inside / cut-away / night
func _process(delta: float) -> void:
	_night_cd -= delta
	if _night_cd <= 0.0:
		_night_cd = 1.0
		_update_night(false)
	var me: Node3D = local_player()
	var now: HouseView = null
	if me:
		for v in views.values():
			if v.contains(me.global_position, 0.1 if v == _inside_view else -0.1):
				now = v
				break
	if now != _inside_view:
		_set_inside(now)
	_update_house_mood(delta)
	var cam := get_viewport().get_camera_3d()
	var focus: Vector3 = me.global_position + Vector3(0, 1.0, 0) if me else Vector3.ZERO
	for v in views.values():
		v.update_cutaway(delta, cam, focus)

# ---------------------------------------------------------------- P71: house mood (the sky's ambient doesn't fill a room)
## While the local player is inside a house, the outdoor ambient light (SkyCycle writes it, ~0.44 even at night) is scaled
## down to the room's level, so the lamps, candles and fireplace carry the room at night and the window side reads as
## moonlight. Same pattern as Interiors' village-building mood: scale whatever the sky last wrote, restore on leaving.
const HOUSE_AMBIENT_DAY := 0.8
const HOUSE_AMBIENT_NIGHT := 0.18
var _mood := 1.0
var _amb_written := -1.0
var _amb_base := -1.0
var _house_env: Environment = null

func _env_for_mood() -> Environment:
	if _house_env and is_instance_valid(_house_env): return _house_env
	var w := get_node_or_null("../World")
	var sky = w.get("sky") if w else null
	if sky and sky.get("env") is Environment:
		_house_env = sky.get("env")
		return _house_env
	for n in get_tree().root.find_children("*", "SkyCycle", true, false):
		if n.get("env") is Environment:
			_house_env = n.get("env")
			return _house_env
	return null

func _update_house_mood(delta: float) -> void:
	var want := 1.0
	if _inside_view != null:
		want = lerpf(HOUSE_AMBIENT_DAY, HOUSE_AMBIENT_NIGHT, HouseKit.night_level)
	if is_equal_approx(_mood, 1.0) and is_equal_approx(want, 1.0) and _amb_written < 0.0: return
	_mood = move_toward(_mood, want, delta * 0.9)
	var env := _env_for_mood()
	if env == null: return
	if _amb_written < 0.0 or not is_equal_approx(env.ambient_light_energy, _amb_written):
		_amb_base = env.ambient_light_energy
	if is_equal_approx(_mood, 1.0) and is_equal_approx(want, 1.0):
		env.ambient_light_energy = _amb_base
		_amb_written = -1.0
		return
	_amb_written = _amb_base * _mood
	env.ambient_light_energy = _amb_written

func _refresh_inside() -> void:
	var v: HouseView = _inside_view
	_set_inside(null)
	_set_inside(v)

func _set_inside(v: HouseView) -> void:
	if _inside_view and is_instance_valid(_inside_view):
		_inside_view.inside = false
	var was_inside := _inside_view != null
	var cam = _player_camera()
	var arm: SpringArm3D = _camera_arm()
	if cam and cam.has_method("set_interior"):
		if was_inside: cam.set_interior(false, _excluded)
	else:
		for rid in _excluded:
			if arm: arm.remove_excluded_object(rid)
	_excluded.clear()
	_inside_view = v
	if (v != null) != was_inside:
		HouseFx.audio("set_indoors", [v != null])
	if v:
		v.inside = true
		if cam and cam.has_method("set_interior"):
			for b in v.bodies(): _excluded.append((b as StaticBody3D).get_rid())
			cam.set_interior(true, _excluded)
		elif arm:
			for b in v.bodies():
				var r: RID = b.get_rid()
				arm.add_excluded_object(r)
				_excluded.append(r)

func _player_camera() -> Node:
	var me: Node3D = local_player()
	if me == null: return null
	return me.get("camera") as Node

func _camera_arm() -> SpringArm3D:
	var cam = _player_camera()
	if cam == null: return null
	var arm = cam.get("arm")
	return arm as SpringArm3D

func _update_night(_force: bool) -> void:
	var h := GameState.hour_float()
	var n := clampf(smoothstep(17.6, 19.4, h) + (1.0 - smoothstep(5.4, 7.0, h)), 0.0, 1.0)
	var w := get_node_or_null("../World")
	if w and w.has_method("is_night") and n < 0.05 and w.is_night():
		n = 1.0
	HouseKit.set_night(n)
	for v in views.values():
		v.set_night(n)
	for pid in views:
		_refresh_windows(int(pid))

## P71 (AD r90): a house's outside window panes glow warm only while one of its indoor lamps is switched on.
func _refresh_windows(pid: int) -> void:
	var v: HouseView = views.get(pid, null)
	var f: Node = farm()
	if v == null or f == null or not ("plot_nodes" in f) or pid < 0 or pid >= f.plot_nodes.size(): return
	var pn = f.plot_nodes[pid]
	if pn == null: return
	var lit := 0.0
	for b in pn.buildings.values():
		if is_instance_valid(b) and b.get_node_or_null("LampLight") and b.has_method("is_lit") and b.is_lit() \
				and v.contains(b.global_position, 0.05):
			lit = 1.0
			break
	v.set_windows_lit(lit)
