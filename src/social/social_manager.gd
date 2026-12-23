extends Node3D
## Social (DESIGN v8 + v10): Help Board requests, Collection Boxes, Hearth Tokens + Token Vendor, Trading Post
## booths, Community Goals. Node "Social" under WorldRoot (group "social").
##
## Host-authoritative: SocialCore (host only) owns GameState.world.social. Every peer has a SocialClient that is
## the ONLY code touching its own bag for social purposes (journaled deposit / grant handshake, see README).
## Wire: client -> host  _h_req(kind, data) (any_peer)  |  host -> client  _c_msg(kind, data) (authority).
## Messages are addressed by character name ("*" everyone, "*!name" everyone but name); offline names just miss
## them — everything durable (boxes, parked grants, tx results) is in the saved world and re-sent on join.

signal view_changed                         # requests / boxes / rep / goals changed
signal booths_changed
signal request_posted(info: Dictionary)
signal request_fulfilled(info: Dictionary)  # local player helped someone
signal request_completed(info: Dictionary)  # local player's own request was filled
signal trade_completed(info: Dictionary)
signal goal_contributed(info: Dictionary)
signal box_collected(items: Dictionary, coins: int)

const BOARD_PANEL := "res://src/social/ui/social_board_panel.gd"
const TRADE_PANEL := "res://src/social/ui/social_trade_panel.gd"
const BOOTH_LEAVE_DIST := 5.5
const ACTIVITY_FLUSH := 3.0
const ITEM_MSGS := ["grant", "tx_result", "trade_done", "delivered"]

var core: SocialCore                        # host only
var client: SocialClient
var view: Dictionary = {}                   # replicated public view (same shape on every peer)
var booths: Dictionary = {}                 # replicated booths view
var site: SocialWorld
var _peer_names: Dictionary = {}            # host: peer -> name (to notice leavers)
var _tick_accum := 0.0
var _last_minute := -1
var _acts: Dictionary = {}
var _act_accum := 0.0
var _pending_effects: Array = []
var _effect_retry := 0.0

func _ready() -> void:
	name = "Social"
	add_to_group("social")
	SocialItems.register_missing()
	if not (GameState.world.get("social") is Dictionary):
		GameState.world["social"] = {}
	if not (GameState.profile.get("social") is Dictionary):
		GameState.profile["social"] = {}
	if Net.is_host():
		core = SocialCore.new(GameState.world.social)
		core.villager_requests = true
		core.tick()
		view = core.public_view()
		booths = core.booths_view()
		Net.peer_ready.connect(_on_peer_ready)
		Net.players_changed.connect(_on_players_changed)
		_on_players_changed()
	else:
		view = SocialCore.view_of(GameState.world.social, GameState.day())
	client = SocialClient.new(SocialBag.new(), GameState.profile.social, _send_to_host, _save_char,
		GameState.world_name, my_name())
	client.toast.connect(func(t, k): Events.toast.emit(t, k))
	client.result.connect(_on_client_result)
	client.granted.connect(_on_granted)
	site = SocialWorld.new()
	site.name = "Site"
	add_child(site)
	site.build(self)
	add_child(load("res://src/social/profile/profile_manager.gd").new())   # SPEC v22 profiles (node "Profiles")
	Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	Events.ui_panel_toggled.connect(_on_panel_toggled)

func _on_world_ready() -> void:
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud and hud.has_method("register_panel"):
		hud.register_panel("help_board", BOARD_PANEL)
		hud.register_panel("trade", TRADE_PANEL)
	_hook_activity()
	client.resync()
	if Net.is_host():
		core.player_seen(my_name())
		core.resend_outbox(my_name())
		_flush()
	site.refresh()

# ------------------------------------------------------------------ identity
func my_name() -> String:
	var n := String(Net.players.get(Net.my_id(), {}).get("name", ""))
	return n if n != "" else String(GameState.profile.get("name", "Traveller"))

func _save_char() -> void:
	GameState.save_character()

# ------------------------------------------------------------------ wire
func _send_to_host(kind: String, data: Dictionary) -> void:
	if Net.is_host():
		_host_handle(my_name(), kind, data)
	else:
		_h_req.rpc_id(1, kind, data)

@rpc("any_peer", "call_remote", "reliable")
func _h_req(kind: String, data: Dictionary) -> void:
	if not Net.is_host():
		return
	var pid := multiplayer.get_remote_sender_id()
	if not Net.players.has(pid):
		return
	# SPEC v27: rate limits (spam / scripted loops); activity reports are batched every 3 s by honest clients
	if not Authority.rate(pid, "social", 12.0, 30.0, "social"):
		return
	if kind == "goal_progress" and not Authority.rate(pid, "social_goal", 0.5, 2.0, "social"):
		return
	_host_handle(String(Net.players[pid].name), kind, data)

func _host_handle(who: String, kind: String, data: Dictionary) -> void:
	core.handle(who, kind, data)
	_flush()

## Host: deliver everything the core produced (loops: local delivery can trigger more requests).
func _flush() -> void:
	if core == null:
		return
	var guard := 0
	while guard < 200:
		guard += 1
		if core.dirty:
			core.dirty = false
			core.out.append({"to": "*", "kind": "state", "data": core.public_view()})
		if core.booths_dirty:
			core.booths_dirty = false
			core.out.append({"to": "*", "kind": "booths", "data": core.booths_view()})
		var msgs := core.take_out()
		if msgs.is_empty():
			break
		for m in msgs:
			# SPEC v27 write-ahead: anything that hands items/coins to a remote player leaves only after the world
			# recording it is saved, so a host crash can't leave a trade or a box payout in two places
			if String(m.kind) in ITEM_MSGS and not Net.offline and Net.players.size() > 1:
				var to := String(m.to)
				var kind := String(m.kind)
				var data: Dictionary = m.data
				Authority.after_commit(func(): _deliver(to, kind, data))
			else:
				_deliver(String(m.to), String(m.kind), m.data)
	if not core.effects.is_empty():
		_pending_effects.append_array(core.effects)
		core.effects = []
		_apply_effects()

func _deliver(to: String, kind: String, data: Dictionary) -> void:
	for pid in Net.players.keys():
		var n := String(Net.players[pid].get("name", ""))
		var hit := to == "*" or to == n or (to.begins_with("*!") and to.substr(2) != n)
		if not hit:
			continue
		if pid == Net.my_id():
			_on_msg(kind, data.duplicate(true))
		elif not Net.offline:
			_c_msg.rpc_id(pid, kind, data)

@rpc("authority", "call_remote", "reliable")
func _c_msg(kind: String, data: Dictionary) -> void:
	_on_msg(kind, data)

func _on_msg(kind: String, d: Dictionary) -> void:
	match kind:
		"state":
			view = d
			view_changed.emit()
			if site: site.refresh()
		"booths":
			booths = {}
			for k in d: booths[int(k)] = d[k]
			booths_changed.emit()
			if site: site.refresh_booths()
			_auto_trade_panel()
		"toast":
			Events.toast.emit(String(d.get("text", "")), String(d.get("kind", "info")))
		"delivered":
			if d.get("completed", false):
				request_completed.emit(d)
			_sfx("coin")
		"trade_done":
			trade_completed.emit(d)
			var got: Dictionary = d.get("got", {})
			Events.toast.emit("Trade with %s complete! You got %s." % [d.get("partner", ""),
				SocialCore.items_text(got.get("items", {}), int(got.get("coins", 0)))], "good")
			_sfx("coin")
		"goal_done":
			var t := "Community Goal complete: %s! %s" % [d.get("title", ""), d.get("text", "")]
			Events.toast.emit(t, "level")
		_:
			_in_social = true
			client.on_msg(kind, d)
			_in_social = false

func _sfx(n: String) -> void:
	var s = load("res://src/gameplay/sfx.gd") if ResourceLoader.exists("res://src/gameplay/sfx.gd") else null
	if s and s.has_method("play"):
		s.play(n)

# ------------------------------------------------------------------ host: sessions
func _on_peer_ready(pid: int) -> void:
	if not Net.players.has(pid) or pid == Net.my_id():
		return
	var n := String(Net.players[pid].name)
	core.player_seen(n)
	_c_msg.rpc_id(pid, "state", core.public_view())
	_c_msg.rpc_id(pid, "booths", core.booths_view())
	core.resend_outbox(n)
	_flush()

func _on_players_changed() -> void:
	if core == null:
		return
	var now_names := {}
	for pid in Net.players:
		now_names[pid] = String(Net.players[pid].get("name", ""))
	for pid in _peer_names:
		if not now_names.has(pid):
			core.player_gone(String(_peer_names[pid]))
	_peer_names = now_names
	_flush()

func _process(delta: float) -> void:
	if core:
		core.tick_real(delta)
		var m := GameState.total_minutes()
		if m != _last_minute:
			_last_minute = m
			core.tick()
		if core.dirty or core.booths_dirty or not core.out.is_empty():
			_flush()
		if not _pending_effects.is_empty():
			_effect_retry += delta
			if _effect_retry > 30.0:
				_effect_retry = 0.0
				_apply_effects()
	_act_accum += delta
	if _act_accum > ACTIVITY_FLUSH:
		_act_accum = 0.0
		if not _acts.is_empty():
			var a := _acts
			_acts = {}
			_send_to_host("goal_progress", {"acts": a})
	_check_booth_distance()

# ------------------------------------------------------------------ goal effects (host)
func _apply_effects() -> void:
	var ev := get_node_or_null("/root/Main/WorldRoot/Events")
	var keep := []
	for e in _pending_effects:
		var event_id := String(e.get("event", ""))
		if event_id == "":
			continue      # decorations/upgrades/cosmetics are already in the replicated state
		if ev and ev.has_method("force_event"):
			if ev.has_method("all_event_ids") and not (event_id in ev.all_event_ids()) and int(e.get("_tries", 0)) == 0:
				# Narrative's festival ids aren't all real events yet: use the closest one Events has
				var t := String(e.get("type", ""))
				var alt := "merchant" if t == "merchant" else "lantern_night"
				if alt in ev.all_event_ids(): event_id = alt
			var uid = ev.force_event(event_id)
			if String(uid) == "" and int(e.get("_tries", 0)) < 120:
				e["_tries"] = int(e.get("_tries", 0)) + 1
				keep.append(e)      # an event is running; try again shortly
	_pending_effects = keep

# ------------------------------------------------------------------ activity -> community goals
func _hook_activity() -> void:
	var root := get_parent()
	var fishing := root.get_node_or_null("Fishing")
	if fishing and fishing.has_signal("fish_caught"):
		fishing.fish_caught.connect(_on_fish)
	var res := root.get_node_or_null("Resources")
	if res and res.has_signal("bug_caught"):
		res.bug_caught.connect(_on_bug)
	if res and res.has_signal("crafted"):
		res.crafted.connect(_on_crafted)
	var farm := root.get_node_or_null("Farm")
	if farm and farm.has_signal("crop_planted"):
		farm.crop_planted.connect(_on_planted)
	if farm and farm.has_signal("crop_harvested"):
		farm.crop_harvested.connect(_on_harvested)
	Events.item_gained.connect(_on_item_gained)

const GATHER_CATS := ["resource", "ore", "forage", "gem"]
var _in_social := false   # true while social itself hands items back (those aren't "gathered")

func _on_item_gained(id: String, qty: int) -> void:
	if _in_social or get_node_or_null("/root/Main/WorldRoot/HUD") == null:
		return
	var hud := get_node("/root/Main/WorldRoot/HUD")
	if String(hud.get("current_panel")) in ["shop", "chest", "crafting", "trade", "help_board"]:
		return       # bought / taken out of storage / crafted, not gathered
	if String(ItemDB.get_item(id).get("category", "")) in GATHER_CATS:
		_act("gathered", qty)

func _on_fish(_id: String, _size: float) -> void: _act("fish_caught", 1)
func _on_bug(_id: String) -> void: _act("bug_caught", 1)
func _on_planted(_c: String) -> void: _act("crop_planted", 1)
func _on_harvested(_c: String, qty: int) -> void: _act("crop_harvested", qty)
func _on_crafted(_rid: String, item_id: String, qty: int) -> void:
	var cat := String(ItemDB.get_item(item_id).get("category", ""))
	_act("dish_cooked" if cat == "food" else "item_crafted", qty)

func _act(kind: String, n: int) -> void:
	_acts[kind] = int(_acts.get(kind, 0)) + max(1, n)

# ------------------------------------------------------------------ public API (UI, quests, other teams)
func me_rep() -> Dictionary:
	return view.get("rep", {}).get(my_name(), {"tokens": 0, "neigh": 0, "helped": 0, "earned": 0, "day_tokens": 0,
		"title": SocialCore.title_for(0)})

func tokens() -> int: return int(me_rep().get("tokens", 0))
func neighbourliness() -> int: return int(me_rep().get("neigh", 0))
func title() -> String: return String(me_rep().get("title", ""))

func my_box() -> Dictionary:
	return view.get("boxes", {}).get(my_name(), {"items": {}, "coins": 0, "notes": []})

func box_count() -> int:
	var b := my_box()
	var n := 1 if int(b.get("coins", 0)) > 0 else 0
	for k in b.get("items", {}): n += 1
	return n

func requests() -> Array:
	var arr: Array = view.get("requests", {}).values()
	arr.sort_custom(func(a, b): return int(a.posted) > int(b.posted))
	return arr

func my_requests() -> Array:
	return requests().filter(func(r): return String(r.by) == my_name())

func goals() -> Array:
	return view.get("goals", [])

func open_board(tab := "requests") -> void:
	Events.open_panel.emit("help_board", {"tab": tab})

func post_request(item: String, qty: int, tip: int) -> bool:
	return client.deposit("post", {"item": item, "qty": qty}, {}, tip) != ""

func fulfil(rid: String, item: String, qty: int) -> bool:
	return client.deposit("fulfil", {"rid": rid}, {item: qty}, 0) != ""

func donate_goal(goal_id: String, items: Dictionary) -> bool:
	return client.deposit("goal", {"goal": goal_id}, items, 0) != ""

## Hearth Tokens earned elsewhere (Hearthlight Bundle rewards) go into this world's wallet so the Token Stall can spend them.
func credit_tokens(n: int, why := "") -> void:
	if n > 0: _send_to_host("token_credit", {"n": n, "why": why})
func cancel_request(rid: String) -> void: _send_to_host("cancel", {"rid": rid})
func collect_box() -> void: _send_to_host("collect", {})
func vendor_buy(item: String, qty := 1) -> void: _send_to_host("vendor_buy", {"item": item, "qty": qty})
func booth_join(id: int) -> void: _send_to_host("booth_join", {"booth": id})
func booth_leave() -> void: _send_to_host("booth_leave", {})
func trade_offer(items: Dictionary, coins: int) -> void: _send_to_host("offer", {"items": items, "coins": coins})
func trade_lock(on: bool) -> void: _send_to_host("lock", {"rev": int(my_booth().get("rev", -1)), "on": on})
func trade_confirm() -> void: _send_to_host("confirm", {"rev": int(my_booth().get("rev", -1))})

## Host: drop items into someone's Collection Box (e.g. Farm's returned items for offline players).
func box_deliver(who: String, items: Dictionary, note := "") -> void:
	if core == null: return
	core._box_add(who, SocialCore.clean_items(items), 0, note)
	_flush()

func my_booth_id() -> int:
	var me := my_name()
	for i in booths:
		if booths[i].a == me or booths[i].b == me:
			return int(i)
	return -1

func my_booth() -> Dictionary:
	var i := my_booth_id()
	return booths.get(i, {}) if i >= 0 else {}

# ------------------------------------------------------------------ local reactions
func _on_client_result(d: Dictionary) -> void:
	var info: Dictionary = d.get("info", {})
	if not d.get("ok", false):
		return
	match String(d.get("kind", "")):
		"post":
			request_posted.emit(info)
			Events.toast.emit("Request pinned to the Help Board.", "good")
		"fulfil":
			request_fulfilled.emit(info)
			var parts := ["Thank you, neighbour!"]
			if int(info.get("tip", 0)) > 0: parts.append("+%d coins" % int(info.tip))
			if int(info.get("tokens", 0)) > 0: parts.append("+%d Hearth Tokens" % int(info.tokens))
			elif info.get("capped", false): parts.append("(daily token limit reached)")
			Events.toast.emit("  ".join(parts), "good")
			_sfx("coin")
		"goal":
			goal_contributed.emit(info)
			Events.toast.emit("Donated %d to \"%s\". Thank you!" % [int(info.get("amount", 0)), info.get("title", "")], "good")

func _on_granted(why: String, items: Dictionary, coins: int) -> void:
	if why == "box":
		box_collected.emit(items, coins)
		_sfx("pickup")

func _on_panel_toggled(panel: String, open: bool) -> void:
	if panel == "trade" and not open and my_booth_id() >= 0:
		booth_leave()

## The trade window opens itself when a partner arrives at your booth.
func _auto_trade_panel() -> void:
	var b := my_booth()
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud == null or not hud.has_method("open_panel"):
		return
	if not b.is_empty() and String(hud.get("current_panel")) != "trade":
		if b.phase == "open" or b.phase == "waiting":
			hud.open_panel("trade", {"booth": int(b.id)})

func _check_booth_distance() -> void:
	var i := my_booth_id()
	if i < 0 or site == null:
		return
	var me := Net.local_player()
	if me == null:
		return
	var p: Vector3 = site.booth_position(i)
	if p != Vector3.INF and me.global_position.distance_to(p) > BOOTH_LEAVE_DIST:
		booth_leave()
		Events.toast.emit("You walked away from the booth.", "info")
		var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
		if hud and String(hud.get("current_panel")) == "trade":
			hud.close_panel()
