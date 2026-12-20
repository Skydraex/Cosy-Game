extends Node3D
## Base class for every world event node (Events team). One instance per active event, on EVERY peer.
## The EventManager ("Events" under WorldRoot) creates it from a replicated state dictionary:
##   state = {uid, id, start, end, pos: [x,y,z], seed, data: {...}, participants: {peer: name}, done}
## Host-authoritative: only the host changes `data` (set_data -> replicated to all peers -> on_data()).
## Clients ask the host with request(action, args) -> host_request() runs on the host.
##
## Override in subclasses:
##   static func pick(rng, mgr) -> Dictionary   HOST: {"pos": Vector3, "data": {...}} or {} if it can't run now
##   build()                     make visuals (called once in _ready, on every peer)
##   on_data(key, value)         react to replicated data changes (also called for every key on build)
##   on_fx(fx_name, args)        transient effects broadcast with fx()
##   host_request(peer, action, args)
##   host_tick(dt)               HOST, every frame while running
##   host_rewards(peer, n) -> {"items": {id: qty}, "coins": int, "xp": {skill: amt}, "note": String}
##   reward_on_timeout() -> bool  give completion rewards even if the timer ran out (default true)
##   ending()                    play the leave animation (default: shrink + fade), then the node frees itself

const EvFx = preload("res://src/events/event_fx.gd")
const EvDefs = preload("res://src/events/event_defs.gd")
const EvInteract = preload("res://src/events/ev_interact.gd")

var manager: Node
var uid := ""
var id := ""
var def: Dictionary = {}
var state: Dictionary = {}
var rng := RandomNumberGenerator.new()
var is_ending := false
var linger := 6.0          # real seconds the event stays after completing (celebration)
var _fresh := true         # false when built for a late joiner / loaded save (skip intro animations)

func setup(mgr: Node, st: Dictionary, fresh: bool) -> void:
	manager = mgr
	state = st
	uid = String(st.uid)
	id = String(st.id)
	def = EvDefs.get_def(id)
	rng.seed = int(st.get("seed", 1))
	_fresh = fresh
	name = "Ev_" + uid

func _ready() -> void:
	var p: Array = state.get("pos", [0, 0, 0])
	position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	add_to_group("world_event")
	add_to_group("minimap_poi")
	build()
	EvFx.unshadow_glow(self)
	var d: Dictionary = state.get("data", {})
	for k in d.keys():
		on_data(k, d[k])

# ------------------------------------------------------------------ virtuals
func build() -> void: pass
func on_data(_key: String, _value) -> void: pass
func on_fx(_fx_name: String, _args: Array) -> void: pass
func host_request(_peer: int, _action: String, _args: Array) -> void: pass
func host_tick(_dt: float) -> void: pass
func host_rewards(_peer: int, _n: int) -> Dictionary: return {}
func reward_on_timeout() -> bool: return true
func on_started() -> void: pass       # every peer, when the event is announced (not for late joiners)
func on_finished() -> void: pass      # every peer, just before the leave animation

func ending() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tw.finished

## Called by the manager on every peer when the event ends.
func end_event() -> void:
	if is_ending: return
	is_ending = true
	for n in find_children("*", "", true, false):
		if n.has_method("disable"): n.disable()
	await ending()
	queue_free()

# ------------------------------------------------------------------ helpers
func is_host() -> bool:
	return Net.is_host()

func fresh() -> bool:
	return _fresh

func data(key: String, default = null):
	return state.get("data", {}).get(key, default)

## HOST: change replicated data (all peers get on_data).
func set_data(key: String, value) -> void:
	if manager and is_host():
		manager.host_set_data(uid, key, value)

## Any peer: ask the host to do something (host_request runs on the host).
func request(action: String, args: Array = []) -> void:
	if manager:
		manager.send_request(uid, action, args)

## HOST: broadcast a transient effect to every peer (on_fx).
func fx(fx_name: String, args: Array = []) -> void:
	if manager and is_host():
		manager.host_fx(uid, fx_name, args)

## HOST: finish the event successfully (rewards participants, then ends after `linger`).
func complete() -> void:
	if manager and is_host():
		manager.host_complete(uid)

## HOST: change when the event ends (game minutes from now).
func set_remaining(minutes: int) -> void:
	if manager and is_host():
		manager.host_set_end(uid, GameState.total_minutes() + minutes)

## HOST: grant something to one peer right now (e.g. per-shard drops).
func grant(peer: int, payload: Dictionary) -> void:
	if manager and is_host():
		manager.host_grant(uid, peer, payload)

## HOST: mark a peer as having taken part.
func add_participant(peer: int) -> void:
	if manager and is_host():
		manager.host_add_participant(uid, peer)

func participants() -> int:
	return maxi(1, state.get("participants", {}).size())

func is_done() -> bool:
	return bool(state.get("done", false))

func local_player() -> Node3D:
	return Net.local_player()

func player_of(peer: int) -> Node3D:
	return Net.player_nodes.get(peer, null)

func remaining_minutes() -> int:
	return int(state.get("end", 0)) - GameState.total_minutes()

func add_child_glow(n: Node) -> void:
	add_child(n)
	EvFx.unshadow_glow(n)

func spawn_interact(pos: Vector3, text_fn: Callable, act_fn: Callable, radius := 2.6, tag := "") -> Node3D:
	var n: Node3D = EvInteract.new()
	n.text_fn = text_fn
	n.act_fn = act_fn
	n.radius = radius
	n.tag = tag
	add_child(n)
	n.position = pos
	return n

## Pop-in animation for a freshly spawned piece (skipped for late joiners).
func pop_in(n: Node3D, delay := 0.0, secs := 0.6) -> void:
	if not _fresh:
		return
	var target := n.scale
	n.scale = Vector3(0.01, 0.01, 0.01)
	var tw := n.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(n, "scale", target, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Minimap hook (UI: draw a pin for every node in group "minimap_poi").
func get_minimap_poi() -> Dictionary:
	return {"pos": global_position, "color": def.get("color", Color.WHITE), "icon": def.get("icon", "star"),
		"label": def.get("name", id)}

## Plays a tool/action animation on the player if it has the API; falls back to a wait.
func act(player, anim: String, held := "", duration := -1.0) -> void:
	if player and player.has_method("play_action"):
		await player.play_action(anim, duration, held)
	else:
		await get_tree().create_timer(maxf(duration, 0.8)).timeout

## One tool swing at target. Uses Player.play_tool_swing + tool_impact (DESIGN v2) when available,
## else play_action with a timed impact. on_impact is called once at the hit frame.
## Returns false if the swing was cancelled (player moved / opened a panel).
func swing(player, kind: String, target: Vector3, anim: String, held: String, impact_at: float, on_impact: Callable) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var fired := [false]
	var hit := func(_a = null, _b = null) -> void:
		if fired[0] or not is_instance_valid(self) or is_ending: return
		fired[0] = true
		on_impact.call()
	var t0 := Time.get_ticks_msec()
	if player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		player.tool_impact.connect(hit, CONNECT_ONE_SHOT)
		await player.play_tool_swing(kind, target)
		if is_instance_valid(player) and player.tool_impact.is_connected(hit):
			player.tool_impact.disconnect(hit)
	else:
		if player.has_method("face_towards"): player.face_towards(target)
		get_tree().create_timer(impact_at).timeout.connect(hit)
		await act(player, anim, held)
	return fired[0] or (Time.get_ticks_msec() - t0) / 1000.0 >= impact_at

func near(player, pos: Vector3, r: float) -> bool:
	return is_instance_valid(player) and Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() <= r

func best_tool_model(kind: String, fallback: String) -> String:
	var t := Inventory.best_tool(kind)
	var m := String(t.get("model", ""))
	return m if m != "" else fallback

func tool_tier(kind: String) -> int:
	return int(Inventory.best_tool(kind).get("tier", 0))
