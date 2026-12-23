extends Node
## Player profiles (SPEC v22): bio, title, name flair, skill levels, photo galleries, inspect, reports.
## Node "Profiles" under Social (group "profiles"). Path is the same on every peer, so its RPCs line up.
##
## Ownership: each player's profile is CLIENT-OWNED and saved with the character (GameState.profile.social_profile;
## photo files in user://gallery/<character>/). The client pushes a PUBLIC CARD (name, title, flair, bio, skill levels,
## published-photo list) to the host; the host sanitises + re-moderates it (ProfileStore.sanitize_card / TextFilter),
## keeps it in a ProfileDirectory and broadcasts only compact nameplate tags. Full cards are fetched on inspect.
## A future dedicated server replaces the host half (directory + relay) without touching the client half.
##
## Photos: never leave the machine unless PUBLISHED, and only on request: a viewer asks for thumbnails (one page at a
## time), and a full image only when clicked. Requests go viewer -> host -> owner; the owner streams chunks
## (rate-limited) -> host -> viewer on a separate reliable channel, so gameplay traffic never waits behind photos.
##
## Wire: client -> host _h(kind, data) | host -> client _c(kind, data) | photo chunks _h_chunk / _c_chunk (channel 2).

signal profile_changed                       # local profile edited (bio/title/flair/unlocks/gallery)
signal tags_changed                          # nameplate tags of anyone changed
signal card_received(name: String)           # a requested card arrived (or "missing": card_of(name) is {})
signal photo_received(who_owner: String, id: String, kind: String)
signal photo_failed(who_owner: String, id: String, kind: String)
signal unlocked(kind: String, id: String)

const TF := preload("res://src/social/text_filter.gd")
const STORE := preload("res://src/social/profile/profile_store.gd")
const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const PHOTOS := preload("res://src/social/profile/profile_photos.gd")
const DIRECTORY := preload("res://src/social/profile/profile_directory.gd")
const NAMEPLATE := preload("res://src/social/profile/profile_nameplate.gd")
const SPOT := preload("res://src/social/profile/inspect_spot.gd")
const PANELS := {
	"profile": "res://src/social/profile/ui/ui_profile_panel.gd",
	"inspect": "res://src/social/profile/ui/ui_inspect_panel.gd",
	"gallery": "res://src/social/profile/ui/ui_gallery_panel.gd",
	"player_menu": "res://src/social/profile/ui/ui_player_menu.gd",
}
const REPORTS_PATH := "user://social/reports.json"
const REPORT_REASONS := {"offensive": "Offensive or hateful words", "personal": "Shares personal details",
	"photos": "Inappropriate photos", "spam": "Spam or advertising", "other": "Something else"}

const CHUNK := 16 * 1024                     # bytes per photo chunk
const SEND_RATE := 192 * 1024                # bytes / second per sender (owner), across all requests
const MAX_PENDING_PER_VIEWER := 40           # host: outstanding photo requests one viewer may have
const THUMB_CACHE := 160
const FULL_CACHE := 6
const PUSH_DELAY := 0.6
const RMB_PICK_PX := 70.0
const RMB_PICK_RANGE := 30.0

var store                                    # ProfileStore (local character)
var directory                                # ProfileDirectory (host only)
var tags: Dictionary = {}                    # name -> {title, flair, rev}
var cards: Dictionary = {}                   # name -> card (viewer cache)
var _push_t := -1.0
var _rx: Dictionary = {}                     # "owner|id|kind" -> {n, parts}
var _tex: Dictionary = {}                    # "owner|id|kind" -> Texture2D
var _tex_order: Array = []
var _asked: Dictionary = {}                  # "owner|id|kind" -> time asked (dedupe)
var _send_q: Array = []                      # owner side: [{to, owner, id, kind, bytes, i, n}]
var _send_budget := 0.0
var _relay_pending: Dictionary = {}          # host: viewer name -> outstanding count
var _peer_names: Dictionary = {}             # host: pid -> name
var _facts_dirty := true
var _facts_t := 0.0
var _first_refresh := true
var _hooked := false

func _ready() -> void:
	name = "Profiles"
	add_to_group("profiles")
	_open_store()
	if Net.is_host():
		directory = DIRECTORY.new()
		Net.peer_ready.connect(_on_peer_ready)
		Net.players_changed.connect(_on_players_changed)
	GameState.character_saving.connect(_on_saving)
	Events.player_spawned.connect(_on_player_spawned)
	Events.player_despawned.connect(func(_id): _apply_nameplates())
	Events.level_up.connect(func(_s, _l):
		_facts_dirty = true
		_queue_push())
	Events.item_gained.connect(func(_i, _q): _facts_dirty = true)
	if Events.has_signal("world_ready"):
		Events.world_ready.connect(_on_world_ready, CONNECT_ONE_SHOT)
	_queue_push()

func _open_store() -> void:
	if not (GameState.profile.get("social_profile") is Dictionary):
		GameState.profile["social_profile"] = {}
	var cname := String(GameState.profile.get("name", "Traveller"))
	store = STORE.new(GameState.profile.social_profile, "user://gallery/%s" % cname.validate_filename())
	var cap := int(ProjectSettings.get_setting("hearthvale/gallery_private_cap", STORE.DEFAULT_PRIVATE_CAP))
	store.private_cap = clampi(cap, 10, 2000)

func _on_world_ready() -> void:
	var hud := _hud()
	if hud and hud.has_method("register_panel"):
		for p in PANELS: hud.register_panel(p, PANELS[p])
	_hook_unlock_sources()
	var cx = UNLOCKS.codex()
	if cx: cx.bus().changed.connect(_on_codex_changed)
	_refresh_unlocks(true)
	for pid in Net.player_nodes: _on_player_spawned(pid, Net.player_nodes[pid])
	_queue_push()

func _on_codex_changed() -> void:
	if not is_inside_tree(): return
	_queue_push()
	profile_changed.emit()

func _hud() -> Node:
	return get_node_or_null("/root/Main/WorldRoot/HUD")

func _on_saving() -> void:
	pass   # the store edits GameState.profile.social_profile in place; nothing to copy

# ================================================================== identity / public API
func my_name() -> String:
	var n := String(Net.players.get(Net.my_id(), {}).get("name", ""))
	return n if n != "" else String(GameState.profile.get("name", "Traveller"))

func skill_levels() -> Dictionary:
	var out := {}
	for k in Skills.SKILLS: out[k] = Skills.level(k)
	return out

func my_card() -> Dictionary:
	return store.public_card(my_name(), skill_levels(), equipped("title"), equipped("flair"))

## Unlock state: the v24 Codex when present, else our own store.
func is_unlocked(kind: String, id: String) -> bool:
	var cx = UNLOCKS.codex()
	if cx: return bool(cx.is_unlocked(id)) and UNLOCKS.exists(kind, id)
	return store.has_unlocked(kind, id)

func equipped(kind: String) -> String:
	var cx = UNLOCKS.codex()
	if cx: return String(cx.equipped(kind))
	return String(store.d.get(kind, UNLOCKS.default_id(kind)))

func _equip(kind: String, id: String) -> bool:
	var cx = UNLOCKS.codex()
	if cx:
		if not UNLOCKS.exists(kind, id) or not cx.equip(id): return false
		store.d[kind] = id        # mirror, so the card survives a build without the Codex
		store.d.rev = int(store.d.rev) + 1
		return true
	return store.set_title(id) if kind == "title" else store.set_flair(id)

## Card for a name: own card for yourself, cached card for others ({} until request_card() answers).
func card_of(who: String) -> Dictionary:
	if who == my_name(): return my_card()
	return cards.get(who, {})

func tag_of(who: String) -> Dictionary:
	if who == my_name(): return STORE.tag_of(my_card())
	return tags.get(who, {})

func set_bio(text: String) -> Dictionary:
	var r: Dictionary = store.set_bio(text, my_name())
	if r.ok: _changed()
	return r

func set_title(id: String) -> bool:
	var ok := _equip("title", id)
	if ok: _changed()
	return ok

func set_flair(id: String) -> bool:
	var ok := _equip("flair", id)
	if ok: _changed()
	return ok

## Photo mode hands every capture here (ui_photo_mode.gd). Returns {ok, id, reason, message}.
func add_photo(img: Image) -> Dictionary:
	var r: Dictionary = store.add_photo(img, int(Time.get_unix_time_from_system()))
	if r.ok:
		_changed(false)
		Events.toast.emit("Photo added to your gallery (%d/%d)." % [store.photo_count(), store.private_cap], "good")
	else:
		Events.toast.emit(String(r.message), "warn")
	return r

func publish(id: String, on: bool) -> Dictionary:
	var r: Dictionary = store.publish(id, on, int(Time.get_unix_time_from_system()))
	if r.ok: _changed()
	return r

func delete_photo(id: String) -> bool:
	var ok: bool = store.delete_photo(id)
	if ok:
		_drop_tex(my_name(), id)
		_changed()
	return ok

func set_caption(id: String, text: String) -> Dictionary:
	var r: Dictionary = store.set_caption(id, text, my_name())
	if r.ok: _changed()
	return r

func _changed(push := true) -> void:
	GameState.save_character()
	profile_changed.emit()
	if push: _queue_push()
	_apply_nameplates()

# ================================================================== unlocks (titles / flairs)
func _hook_unlock_sources() -> void:
	if _hooked: return
	_hooked = true
	var b := get_tree().get_first_node_in_group("bundles")
	if b:
		for s in ["bundle_completed", "group_completed"]:
			if b.has_signal(s): b.connect(s, func(_id): _facts_dirty = true)
	var em := get_tree().get_first_node_in_group("event_manager")
	if em and em.has_signal("event_attended"):
		em.event_attended.connect(func(id: String):
			var cid := id
			var defs = load("res://src/events/event_defs.gd") if ResourceLoader.exists("res://src/events/event_defs.gd") else null
			if defs and defs.has_method("canonical"): cid = String(defs.canonical(id))
			store.note_event(cid, int(Time.get_unix_time_from_system()))
			_facts_dirty = true)

func facts() -> Dictionary:
	var f := {"skills": skill_levels(), "collection": {}, "bundles": {}, "groups": {}, "events": {}, "grants": {}}
	var total := 0
	for k in f.skills: total += int(f.skills[k])
	f["total_level"] = total
	var col = load("res://src/ui/ui_collection.gd") if ResourceLoader.exists("res://src/ui/ui_collection.gd") else null
	if col:
		f.collection[""] = float(col.percent(""))
		for cat in col.CATEGORIES: f.collection[cat] = float(col.percent(cat))
	var b := get_tree().get_first_node_in_group("bundles")
	if b:
		for kind in ["title", "flair"]:
			for e in UNLOCKS.own_list(kind): _bundle_facts(e.get("unlock", {}), b, f)
	return f

func _bundle_facts(rule: Dictionary, b: Node, f: Dictionary) -> void:
	var subs: Array = (rule.get("any", []) as Array) + (rule.get("all", []) as Array)
	for sub in subs: _bundle_facts(sub, b, f)
	var id := String(rule.get("id", ""))
	var t := String(rule.get("type", ""))
	if t == "bundle_group" and b.has_method("is_group_complete") and b.is_group_complete(id): f.groups[id] = true
	elif t == "bundle" and b.has_method("is_bundle_complete") and b.is_bundle_complete(id): f.bundles[id] = true

## Grants an unlock directly (future: store purchases, special events, community goal cosmetics).
func grant(kind: String, id: String) -> bool:
	if _unlock(kind, id):
		_announce(kind, id)
		_changed(false)
		return true
	return false

func _unlock(kind: String, id: String) -> bool:
	var cx = UNLOCKS.codex()
	if cx: return UNLOCKS.exists(kind, id) and bool(cx.unlock(id, UNLOCKS.source_of(id)))
	return store.unlock(kind, id)

func _refresh_unlocks(silent := false) -> void:
	_facts_dirty = false
	var new: Array = []
	var f: Dictionary = store.with_seen(facts())
	for kind in ["title", "flair"]:
		for id in UNLOCKS.met(kind, f):
			if UNLOCKS.codex() and UNLOCKS.source_of(id) == "default": continue   # the Codex treats starters as unlocked
			if _unlock(kind, id): new.append({"kind": kind, "id": id})
	if new.is_empty():
		_first_refresh = false
		return
	for e in new:
		if not (silent and _first_refresh): _announce(e.kind, e.id)
	_first_refresh = false
	GameState.save_character()
	profile_changed.emit()

func _announce(kind: String, id: String) -> void:
	var def := UNLOCKS.get_def(kind, id)
	var what := "title" if kind == "title" else "name flair"
	Events.toast.emit("New %s unlocked: %s! Pick it in your profile." % [what, def.get("name", id)], "level")
	unlocked.emit(kind, id)

# ================================================================== sync: cards + tags
func _queue_push() -> void:
	_push_t = PUSH_DELAY

func _push_card() -> void:
	var c := my_card()
	if Net.is_host(): _host_card(my_name(), c)
	elif not Net.offline: _h.rpc_id(1, "card", c)

@rpc("any_peer", "call_remote", "reliable")
func _h(kind: String, data: Dictionary) -> void:
	if not Net.is_host(): return
	var pid := multiplayer.get_remote_sender_id()
	if not Net.players.has(pid) or not _rate_ok(pid): return
	_host_handle(pid, String(Net.players[pid].name), kind, data)

## Host: per-peer token bucket (RATE msgs/s, burst BURST) so a scripted client can't flood cards or photo requests.
const RATE := 15.0
const BURST := 45.0
var _buckets: Dictionary = {}
func _rate_ok(pid: int) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var b: Array = _buckets.get(pid, [BURST, now])
	b[0] = minf(BURST, float(b[0]) + (now - float(b[1])) * RATE)
	b[1] = now
	_buckets[pid] = b
	if float(b[0]) < 1.0: return false
	b[0] = float(b[0]) - 1.0
	return true

@rpc("authority", "call_remote", "reliable")
func _c(kind: String, data: Dictionary) -> void:
	_on_msg(kind, data)

func _host_handle(pid: int, who: String, kind: String, d: Dictionary) -> void:
	match kind:
		"card":
			_peer_names[pid] = who
			_host_card(who, d)
		"get_card":
			var n := String(d.get("name", ""))
			var c: Dictionary = directory.card(n)
			_send_to(pid, "card", {"name": n, "card": c})
		"get_photo":
			_host_get_photo(pid, who, d)
		"photo_missing":
			_relay_done(String(d.get("to", "")))
			_send_to_name(String(d.get("to", "")), "photo_missing", d)

func _host_card(who: String, raw: Dictionary) -> void:
	var c := STORE.sanitize_card(raw, who)
	if c.is_empty(): return
	var tag: Dictionary = directory.put(who, c)
	if who == my_name():
		pass
	elif cards.has(who):
		cards[who] = c
	_broadcast("tags", {"set": {who: tag}})
	# anyone currently looking at this profile gets the fresh card
	_broadcast("card_rev", {"name": who, "rev": int(c.get("rev", 0))})

func _send_to(pid: int, kind: String, data: Dictionary) -> void:
	if pid == Net.my_id() or pid == 0:
		_on_msg(kind, data.duplicate(true))
	elif not Net.offline:
		_c.rpc_id(pid, kind, data)

func _send_to_name(n: String, kind: String, data: Dictionary) -> void:
	var pid := _pid_of(n)
	if pid != 0: _send_to(pid, kind, data)

func _broadcast(kind: String, data: Dictionary) -> void:
	for pid in Net.players.keys(): _send_to(int(pid), kind, data)
	if Net.players.is_empty(): _on_msg(kind, data.duplicate(true))

func _pid_of(n: String) -> int:
	for pid in Net.players:
		if String(Net.players[pid].get("name", "")) == n: return int(pid)
	return 0

func _on_peer_ready(pid: int) -> void:
	if pid == Net.my_id(): return
	_send_to(pid, "tags", {"all": directory.tags()})

func _on_players_changed() -> void:
	if directory == null: return
	var online := {}
	for pid in Net.players: online[String(Net.players[pid].get("name", ""))] = true
	var gone := []
	for n in directory.names():
		if not online.has(n): gone.append(n)
	for n in gone:
		directory.remove(n)
		_relay_pending.erase(n)
	if not gone.is_empty(): _broadcast("tags", {"remove": gone})

func _on_msg(kind: String, d: Dictionary) -> void:
	match kind:
		"tags":
			if d.has("all"): tags = (d.all as Dictionary).duplicate(true)
			for n in d.get("set", {}): tags[n] = d.set[n]
			for n in d.get("remove", []):
				tags.erase(n)
				cards.erase(n)
			tags_changed.emit()
			_apply_nameplates()
		"card":
			var n := String(d.get("name", ""))
			var c: Dictionary = d.get("card", {})
			if c.is_empty(): cards.erase(n)
			else: cards[n] = c
			card_received.emit(n)
		"card_rev":
			var n2 := String(d.get("name", ""))
			if cards.has(n2) and int(cards[n2].get("rev", -1)) != int(d.get("rev", 0)):
				request_card(n2)
		"want_photo":
			_owner_serve(d)
		"photo_missing":
			var key := _key(String(d.get("owner", "")), String(d.get("id", "")), String(d.get("kind", "")))
			_asked.erase(key)
			_rx.erase(key)
			photo_failed.emit(String(d.get("owner", "")), String(d.get("id", "")), String(d.get("kind", "")))

## Ask the host for someone's full card (inspect). card_received(name) fires when it arrives.
func request_card(who: String) -> void:
	if who == my_name():
		card_received.emit(who)
		return
	if Net.is_host():
		_host_handle(Net.my_id(), my_name(), "get_card", {"name": who})
	elif not Net.offline:
		_h.rpc_id(1, "get_card", {"name": who})

# ================================================================== photos on demand
static func _key(who_owner: String, id: String, kind: String) -> String:
	return "%s|%s|%s" % [who_owner, id, kind]

## Texture if cached (own photos load from disk), else null and a request goes out; photo_received fires later.
func get_photo(who_owner: String, id: String, kind: String = "thumb") -> Texture2D:
	var key := _key(who_owner, id, kind)
	if _tex.has(key):
		_tex_order.erase(key)
		_tex_order.append(key)
		return _tex[key]
	if who_owner == my_name():
		var t: Texture2D = store.load_texture(id, kind)
		if t: _cache_tex(key, t, kind)
		return t
	if _asked.has(key) and Time.get_ticks_msec() - int(_asked[key]) < 20000: return null
	_asked[key] = Time.get_ticks_msec()
	var req := {"owner": who_owner, "id": id, "kind": kind}
	if Net.is_host(): _host_get_photo(Net.my_id(), my_name(), req)
	elif not Net.offline: _h.rpc_id(1, "get_photo", req)
	return null

func has_photo(who_owner: String, id: String, kind: String) -> bool:
	return _tex.has(_key(who_owner, id, kind))

func _cache_tex(key: String, t: Texture2D, kind: String) -> void:
	_tex[key] = t
	_tex_order.erase(key)
	_tex_order.append(key)
	var limit_thumb := 0
	var limit_full := 0
	for i in range(_tex_order.size() - 1, -1, -1):
		var k: String = _tex_order[i]
		var full := k.ends_with("|full")
		if full: limit_full += 1
		else: limit_thumb += 1
		if (full and limit_full > FULL_CACHE) or (not full and limit_thumb > THUMB_CACHE):
			_tex.erase(k)
			_tex_order.remove_at(i)

func _drop_tex(who_owner: String, id: String) -> void:
	for kind in ["thumb", "full"]:
		var k := _key(who_owner, id, kind)
		_tex.erase(k)
		_tex_order.erase(k)

## Host: route a viewer's request to the owner (or serve it when the host owns the photo).
func _host_get_photo(viewer_pid: int, viewer: String, d: Dictionary) -> void:
	var who_owner := String(d.get("owner", ""))
	var id := String(d.get("id", ""))
	var kind := "full" if String(d.get("kind", "")) == "full" else "thumb"
	var req := {"to": viewer, "owner": who_owner, "id": id, "kind": kind}
	if not STORE._valid_id(id) or who_owner == viewer:
		_send_to(viewer_pid, "photo_missing", req)
		return
	# only photos the owner has published (as far as the host's card knows) are ever asked for
	var known := false
	for e in (directory.card(who_owner).get("photos", []) as Array):
		if String(e.get("id", "")) == id: known = true
	if not known or int(_relay_pending.get(viewer, 0)) >= MAX_PENDING_PER_VIEWER:
		_send_to(viewer_pid, "photo_missing", req)
		return
	_relay_pending[viewer] = int(_relay_pending.get(viewer, 0)) + 1
	if who_owner == my_name(): _owner_serve(req)
	else: _send_to_name(who_owner, "want_photo", req)

## Owner: queue a published photo for streaming (rate-limited in _process).
func _owner_serve(d: Dictionary) -> void:
	var id := String(d.get("id", ""))
	var kind := String(d.get("kind", "thumb"))
	var bytes: PackedByteArray = store.photo_bytes(id, kind, true)
	if bytes.is_empty():
		var miss := {"to": d.get("to", ""), "owner": my_name(), "id": id, "kind": kind}
		if Net.is_host(): _host_handle(Net.my_id(), my_name(), "photo_missing", miss)
		else: _h.rpc_id(1, "photo_missing", miss)
		return
	for q in _send_q:      # same request already streaming
		if q.to == d.get("to", "") and q.id == id and q.kind == kind: return
	var n := maxi(1, ceili(float(bytes.size()) / CHUNK))
	var item := {"to": String(d.get("to", "")), "owner": my_name(), "id": id, "kind": kind, "bytes": bytes, "i": 0, "n": n}
	if kind == "thumb": _send_q.push_front(item)    # thumbnails first
	else: _send_q.append(item)

func _pump_sends(delta: float) -> void:
	if _send_q.is_empty():
		_send_budget = 0.0
		return
	_send_budget = minf(_send_budget + SEND_RATE * delta, SEND_RATE * 0.25)
	while not _send_q.is_empty() and _send_budget >= CHUNK * 0.5:
		var q: Dictionary = _send_q[0]
		var b: PackedByteArray = q.bytes
		var part := b.slice(q.i * CHUNK, mini(b.size(), (q.i + 1) * CHUNK))
		_send_budget -= part.size()
		var head := {"to": q.to, "owner": q.owner, "id": q.id, "kind": q.kind, "i": q.i, "n": q.n}
		if Net.is_host(): _host_chunk(head, part)
		elif not Net.offline: _h_chunk.rpc_id(1, head, part)
		q.i += 1
		if q.i >= q.n: _send_q.pop_front()

@rpc("any_peer", "call_remote", "reliable", 2)
func _h_chunk(head: Dictionary, part: PackedByteArray) -> void:
	if not Net.is_host(): return
	var pid := multiplayer.get_remote_sender_id()
	if not Net.players.has(pid) or String(Net.players[pid].name) != String(head.get("owner", "")): return
	_host_chunk(head, part)

func _host_chunk(head: Dictionary, part: PackedByteArray) -> void:
	var to := String(head.get("to", ""))
	if int(head.get("i", 0)) + 1 >= int(head.get("n", 1)): _relay_done(to)
	var pid := _pid_of(to)
	if to == my_name() or pid == Net.my_id(): _on_chunk(head, part)
	elif pid != 0 and not Net.offline: _c_chunk.rpc_id(pid, head, part)

func _relay_done(viewer: String) -> void:
	if _relay_pending.has(viewer): _relay_pending[viewer] = maxi(0, int(_relay_pending[viewer]) - 1)

@rpc("authority", "call_remote", "reliable", 2)
func _c_chunk(head: Dictionary, part: PackedByteArray) -> void:
	_on_chunk(head, part)

func _on_chunk(head: Dictionary, part: PackedByteArray) -> void:
	var who_owner := String(head.get("owner", ""))
	var id := String(head.get("id", ""))
	var kind := String(head.get("kind", ""))
	var key := _key(who_owner, id, kind)
	var n := clampi(int(head.get("n", 1)), 1, 64)
	var r: Dictionary = _rx.get(key, {"n": n, "parts": {}})
	r.parts[clampi(int(head.get("i", 0)), 0, n - 1)] = part
	_rx[key] = r
	if r.parts.size() < n: return
	_rx.erase(key)
	_asked.erase(key)
	var all := PackedByteArray()
	for i in n: all.append_array(r.parts.get(i, PackedByteArray()))
	var t := PHOTOS.texture_from(all)
	if t == null:
		photo_failed.emit(who_owner, id, kind)
		return
	_cache_tex(key, t, kind)
	photo_received.emit(who_owner, id, kind)

# ================================================================== reports
## Logs a report locally and queues it for the future moderation backend. reason: a REPORT_REASONS key.
func report(who: String, reason: String, note: String = "") -> bool:
	if who == "" or who == my_name(): return false
	var c := card_of(who)
	var entry := {"t": int(Time.get_unix_time_from_system()), "reporter": my_name(), "target": who,
		"world": GameState.world_name, "reason": reason if REPORT_REASONS.has(reason) else "other",
		"note": TF.clean(note, "bio").left(300),
		"snapshot": {"title": c.get("title", ""), "flair": c.get("flair", ""), "bio": c.get("bio", ""),
			"photos": (c.get("photos", []) as Array).map(func(e): return e.get("id", ""))},
		"status": "queued"}
	var all := reports()
	all.append(entry)
	while all.size() > 200: all.pop_front()
	DirAccess.make_dir_recursive_absolute(REPORTS_PATH.get_base_dir())
	var f := FileAccess.open(REPORTS_PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(all, "\t"))
	return true

func reports() -> Array:
	if not FileAccess.file_exists(REPORTS_PATH): return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(REPORTS_PATH))
	return d if d is Array else []

## Reports not yet sent to a backend (a future uploader marks them "sent").
func queued_reports() -> Array:
	return reports().filter(func(e): return String(e.get("status", "")) == "queued")

# ================================================================== nameplates + inspect hooks
func _on_player_spawned(pid: int, p: Node) -> void:
	if p == null or not is_instance_valid(p) or pid == Net.my_id(): return
	if p.get_node_or_null("InspectSpot") == null:
		var s := SPOT.new()
		s.name = "InspectSpot"
		p.add_child(s)
	_apply_nameplate.call_deferred(p)

func _apply_nameplates() -> void:
	for pid in Net.player_nodes:
		if pid != Net.my_id(): _apply_nameplate(Net.player_nodes[pid])

func _apply_nameplate(p: Node) -> void:
	if p == null or not is_instance_valid(p): return
	var n := String(p.get("display_name")) if p.get("display_name") != null else ""
	NAMEPLATE.apply(p, tags.get(n, {}))

func open_inspect(who: String) -> void:
	Events.open_panel.emit("inspect", {"name": who})

func open_player_menu(who: String) -> void:
	Events.open_panel.emit("player_menu", {"name": who})

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_RIGHT: return
	var hud := _hud()
	if hud and hud.has_method("is_panel_open") and hud.is_panel_open(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var at: Vector2 = e.position if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else get_viewport().get_visible_rect().size * 0.5
	var best := ""
	var best_d := RMB_PICK_PX
	for pid in Net.player_nodes:
		if pid == Net.my_id(): continue
		var p: Node3D = Net.player_nodes[pid]
		if not is_instance_valid(p) or not p.is_visible_in_tree(): continue
		var tag := p.get_node_or_null("NameTag") as Node3D
		var wp: Vector3 = tag.global_position if tag else p.global_position + Vector3.UP * 2.2
		if cam.is_position_behind(wp) or cam.global_position.distance_to(wp) > RMB_PICK_RANGE: continue
		var d := cam.unproject_position(wp).distance_to(at)
		if d < best_d:
			best_d = d
			best = String(p.get("display_name"))
	if best != "":
		get_viewport().set_input_as_handled()
		open_player_menu(best)

func _process(delta: float) -> void:
	if _push_t >= 0.0:
		_push_t -= delta
		if _push_t < 0.0: _push_card()
	_pump_sends(delta)
	_facts_t += delta
	if _facts_dirty and _facts_t > 3.0:
		_facts_t = 0.0
		_refresh_unlocks()
