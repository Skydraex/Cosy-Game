class_name EmoteManager
extends Node
## SPEC v30 emote wheel, emotes and quick-emote stickers (Emotes team). World part "Emotes"
## (/root/Main/WorldRoot/Emotes, built by scenes/world_root.gd).
##
##  - Hold the wheel key (action "emote_wheel", T by default, rebindable) to open the radial wheel; the mouse wheel cycles
##    wheels 1-3; release over a slot to play it, release in the centre to cancel; right-click opens the wheel editor.
##    The wheel announces itself as panel "emote_wheel" through Events.ui_panel_toggled, so the camera frees the mouse
##    while it is held and captures it again on release (PlayerCamera.on_panel_toggled, the P31 path).
##  - Body emotes play through Player.play_action(clip, …, lock_move = false), which is already synced to every peer;
##    any move or jump input cancels them (Player.cancel_action broadcasts the end). Loops play until you move.
##  - Stickers: a little animated sticker over the head (EmoteSticker), sent to every peer (rpc), shown within 30 m.
##    Rate-limited on the sender AND on every receiver (no spam even from a modified client).
##
## Public API:  play(id) -> String ("" = ok, else a short reason)   open_wheel() / close_wheel(select)   is_wheel_open()
##              show_sticker(peer_id, id)   current_emote()   open_editor()

const EmoteDB := preload("res://src/emotes/emote_db.gd")
const WheelUi := preload("res://src/emotes/ui/emote_wheel_ui.gd")
const Sticker := preload("res://src/emotes/emote_sticker.gd")
const EDITOR_PANEL := "res://src/emotes/ui/emote_panel.gd"
const PANEL_ID := "emote_wheel"

## stickers: at most STICKER_BURST in STICKER_WINDOW seconds, and STICKER_GAP between two
const STICKER_GAP := 0.9
const STICKER_BURST := 4
const STICKER_WINDOW := 10.0
const EMOTE_GAP := 0.35
const LOOP_SECONDS := 3600.0
const STICKER_RANGE := 30.0

signal emote_started(id: String)
signal emote_ended(id: String)
signal sticker_shown(peer_id: int, id: String, node: Node3D)

var _layer: CanvasLayer
var _wheel: WheelUi
var _open := false
var _current := ""            # emote id playing on the local player ("" none)
var _current_clip := ""
var _last_emote_t := -10.0
var _sticker_log: Dictionary = {}   # peer id -> [times]
var _stickers: Dictionary = {}      # peer id -> EmoteSticker node
var _panel_registered := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _clock := 0.0             # game-time seconds (rate limits follow game time, not the wall clock)

static func instance() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("Main/WorldRoot/Emotes") if t else null

func _ready() -> void:
	EmoteDB.ensure_action()
	EmoteDB.register_codex()
	_layer = CanvasLayer.new()
	_layer.layer = 11            # just above the HUD (10); the wheel only opens when no panel is up
	_layer.name = "EmoteWheelLayer"
	add_child(_layer)
	_wheel = WheelUi.new()
	_wheel.wheel_scrolled.connect(_cycle)
	_wheel.edit_requested.connect(func():
		close_wheel(false)
		open_editor())
	_layer.add_child(_wheel)
	Events.world_ready.connect(_register_panel, CONNECT_DEFERRED)
	_register_panel.call_deferred()

func _register_panel() -> void:
	if _panel_registered: return
	var hud = get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("register_panel"):
		hud.register_panel("emotes", EDITOR_PANEL)
		_panel_registered = true

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if _open: return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed(EmoteDB.ACTION):
		if open_wheel():
			get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not _open: return
	# while the wheel is up, the scroll belongs to it (never the hotbar), and number keys pick a wheel
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_cycle(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			close_wheel(false)
			open_editor()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k < KEY_1 + EmoteDB.WHEELS:
			_set_wheel(k - KEY_1)
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE:
			close_wheel(false)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_clock += delta
	_update_faces(delta)
	if _open and not Input.is_action_pressed(EmoteDB.ACTION):
		close_wheel(true)

func _physics_process(_delta: float) -> void:
	if _current == "": return
	var me = _local_player()
	if me == null:
		_current = ""
		return
	# finished on its own (one-shot ended, or something else replaced it)
	var still: bool = me.has_method("is_busy") and me.is_busy() and me.model and me.model.current_action() == _current_clip
	if _current == "sit": still = me.has_method("is_sitting") and me.is_sitting()
	if not still:
		_finish()
		return
	# any move or jump input cancels (the sit stands itself up in Player)
	if _current != "sit" and _move_input():
		me.cancel_action()
		_finish()

func _move_input() -> bool:
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2: return true
	return Input.is_action_just_pressed("jump")

func _finish() -> void:
	var id := _current
	_current = ""
	_current_clip = ""
	emote_ended.emit(id)

# ------------------------------------------------------------------ wheel
func is_wheel_open() -> bool:
	return _open

## Opens the wheel if nothing else owns the screen. Returns true when it opened.
func open_wheel() -> bool:
	if _open: return true
	var me = _local_player()
	if me == null: return false
	if me.has_method("is_input_locked") and me.is_input_locked(): return false
	var hud = get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("is_panel_open") and hud.is_panel_open(): return false
	if hud and hud.get("photo") and is_instance_valid(hud.photo) and (hud.photo as Control).visible: return false
	if _build_mode(): return false
	_open = true
	_prev_mouse = Input.mouse_mode
	_wheel.show_wheel(EmoteDB.current_wheel())
	Events.ui_panel_toggled.emit(PANEL_ID, true)       # camera frees the mouse and stops orbiting
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport()
	if vp: Input.warp_mouse(vp.get_visible_rect().size * 0.5)
	UiStyle.sfx("ui_open")
	return true

## Closes the wheel; select = play the hovered slot.
func close_wheel(select: bool) -> void:
	if not _open: return
	var id: String = _wheel.hovered_id() if select else ""
	_open = false
	_wheel.hide_wheel()
	Events.ui_panel_toggled.emit(PANEL_ID, false)      # camera captures the mouse again (no panel left open)
	if id != "":
		var why := play(id)
		if why != "": Events.toast.emit(why, "info")

func _cycle(step: int) -> void:
	_set_wheel(posmod(EmoteDB.current_wheel() + step, EmoteDB.WHEELS))

func _set_wheel(i: int) -> void:
	EmoteDB.set_current_wheel(i)
	_wheel.set_wheel(EmoteDB.current_wheel())
	UiStyle.sfx("ui_tab")

func open_editor() -> void:
	_register_panel()
	Events.open_panel.emit("emotes", {})

func _build_mode() -> bool:
	var farm = get_parent().get_node_or_null("Farm") if get_parent() else null
	return farm != null and farm.has_method("is_build_mode_active") and bool(farm.is_build_mode_active())

# ------------------------------------------------------------------ playing
func current_emote() -> String:
	return _current

## Plays an emote or sticker on the local player. Returns "" when it played, else a short player-facing reason.
func play(id: String) -> String:
	if not EmoteDB.has(id): return "Unknown emote."
	if not EmoteDB.is_unlocked(id): return "You haven't unlocked that emote yet."
	var me = _local_player()
	if me == null: return "No character."
	if EmoteDB.is_sticker(id):
		return _send_sticker(id)
	var now := _clock
	if now - _last_emote_t < EMOTE_GAP: return ""
	var e := EmoteDB.get_emote(id)
	if String(e.kind) == "sit":
		if me.has_method("emote"): me.emote("sit")
		_last_emote_t = now
		if me.has_method("is_sitting") and me.is_sitting():
			_current = "sit"
			emote_started.emit(id)
		return ""
	if me.has_method("is_sitting") and me.is_sitting(): return "Stand up first."
	if me.has_method("is_swimming") and me.is_swimming(): return "Not while swimming."
	if me.has_method("is_airborne") and me.is_airborne(): return ""
	var hv := Vector3(me.velocity.x, 0, me.velocity.z)
	if hv.length() > 0.6: return "Stand still to emote."
	if me.has_method("is_posed") and me.is_posed(): return "You're busy."
	var clip := EmoteDB.clip_for(id, _is_masc(me))
	if clip == "": return "That emote isn't available on this character yet."
	var loop := bool(e.loop)
	_last_emote_t = now
	_current = id
	_current_clip = clip
	me.play_action(clip, LOOP_SECONDS if loop else -1.0, "", false)
	emote_started.emit(id)
	return ""

static func _is_masc(p) -> bool:
	var a = p.get_appearance() if p and p.has_method("get_appearance") else {}
	return a is Dictionary and String((a as Dictionary).get("body", "")).ends_with("_m")

func _local_player() -> Node:
	var me: Node = Net.local_player()
	if me == null: me = get_tree().get_first_node_in_group("local_player")
	return me

# ------------------------------------------------------------------ stickers
## Sender-side check + local show + broadcast.
func _send_sticker(id: String) -> String:
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	if not _allow_sticker(my_id): return "Easy there - one at a time."
	show_sticker(my_id, id)
	if _net_active():
		_rpc_sticker.rpc(id)
	return ""

@rpc("any_peer", "call_remote", "reliable")
func _rpc_sticker(id: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not EmoteDB.is_sticker(id): return
	if not _allow_sticker(from): return          # a receiver never shows more than the rate allows
	show_sticker(from, id)

## True if `peer` may show a sticker now (records it).
func _allow_sticker(peer: int) -> bool:
	var now := _clock
	var log: Array = _sticker_log.get(peer, [])
	while not log.is_empty() and now - float(log[0]) > STICKER_WINDOW:
		log.pop_front()
	if not log.is_empty() and now - float(log[-1]) < STICKER_GAP: return false
	if log.size() >= STICKER_BURST: return false
	log.append(now)
	_sticker_log[peer] = log
	return true

## Shows a sticker over a player's head (any peer). Replaces that player's previous sticker. Returns the node or null.
func show_sticker(peer_id: int, id: String) -> Node3D:
	var who: Node3D = Net.player_nodes.get(peer_id)
	if who == null or not is_instance_valid(who):
		var me = _local_player()
		if me and peer_id == (multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1): who = me as Node3D
	if who == null: return null
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(who.global_position) > STICKER_RANGE: return null
	var old = _stickers.get(peer_id)
	if old and is_instance_valid(old): old.queue_free()
	var s: Node3D = Sticker.make(who, id, EmoteDB.sticker_texture(id))
	add_child(s)
	_stickers[peer_id] = s
	var au = get_parent().get_node_or_null("Audio") if get_parent() else null
	if au and au.has_method("play_sfx"): au.play_sfx("plop", who.global_position, -8.0, 1.25)
	sticker_shown.emit(peer_id, id, s)
	return s

func _net_active() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and not (mp is OfflineMultiplayerPeer) and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# ------------------------------------------------------------------ face keys (AD round 78)
## Expression keys of the v2 face kit (CharArtV2 / kits/README.md) driven while an emote clip plays, on EVERY peer:
## each machine watches each player's current action, so no extra network traffic. [key, weight, from, to] with from/to
## as fractions of the clip (loops: always on). Eases in/out over FACE_EASE s; the previous key values come back after.
const FACE_EASE := 0.15
const FACE_KEYS := ["smile", "soft_smile", "open", "wink", "smirk", "surprised", "raise", "furrow", "E", "O", "look_u", "look_l"]
const FACE := {
	"hv/emote_wave": [["smile", 1.0, 0.1, 0.95], ["E", 0.3, 0.15, 0.85], ["eyes", 0.6, 0.18, 0.8], ["raise", 0.5, 0.15, 0.9]],   # ^^ happy eyes
	"hv/emote_point": [["surprised", 0.5, 0.15, 0.6], ["open", 0.35, 0.2, 0.55], ["raise", 0.8, 0.15, 0.8], ["smile", 0.7, 0.6, 0.95]],
	"hv/emote_laugh": [["smile", 1.0, 0.06, 0.98], ["open", 0.8, 0.13, 0.62], ["eyes", 0.55, 0.15, 0.62], ["raise", 0.6, 0.13, 0.62], ["open", 0.3, 0.62, 0.85]],
	"hv/emote_clap": [["smile", 1.0, 0.06, 0.94], ["open", 0.35, 0.15, 0.5], ["raise", 0.5, 0.1, 0.6]],
	"hv/emote_thumbsup": [["smile", 1.0, 0.12, 0.92], ["wink", 1.0, 0.25, 0.75]],
	"hv/emote_shrug": [["raise", 1.0, 0.12, 0.72], ["smirk", 0.7, 0.15, 0.72]],
	"hv/emote_think": [["furrow", 0.5, 0.12, 0.85], ["smirk", 0.4, 0.15, 0.85], ["look_u", 0.6, 0.2, 0.45], ["look_l", 0.4, 0.5, 0.75]],
	"hv/emote_peace": [["smile", 1.0, 0.1, 0.92], ["E", 0.35, 0.12, 0.85], ["wink", 1.0, 0.12, 0.8]],
	"hv/emote_heart": [["smile", 1.0, 0.08, 0.9], ["eyes", 0.65, 0.12, 0.45], ["wink", 1.0, 0.5, 0.8], ["raise", 0.4, 0.12, 0.9]],
	"hv/emote_cute": [["smile", 1.0, 0.1, 0.94], ["wink", 1.0, 0.2, 0.5], ["eyes", 0.65, 0.55, 0.85], ["E", 0.3, 0.55, 0.85]],
	"hv/emote_cool": [["smirk", 1.0, 0.12, 0.88], ["furrow", 0.3, 0.12, 0.88], ["wink", 1.0, 0.24, 0.38], ["smile", 0.4, 0.4, 0.88]],
	"hv/emote_cheer": [["smile", 1.0, 0.1, 0.95], ["open", 0.85, 0.15, 0.75], ["eyes", 0.7, 0.18, 0.72], ["raise", 1.0, 0.15, 0.8]],
	"hv/emote_bow": [["soft_smile", 1.0, 0.1, 0.95], ["eyes", 0.85, 0.3, 0.55], ["smile", 1.0, 0.62, 0.95]],
	"hv/emote_cute_m": [["smile", 1.0, 0.1, 0.94], ["E", 0.45, 0.15, 0.9], ["raise", 0.6, 0.15, 0.9]],
	"hv/emote_heart_m": [["smile", 1.0, 0.1, 0.94], ["E", 0.35, 0.15, 0.9], ["wink", 1.0, 0.4, 0.62]],
	"hv/emote_dance": [["smile", 1.0, 0.0, 1.0], ["open", 0.35, 0.0, 1.0]],
	"hv/emote_yawn": [["open", 1.0, 0.16, 0.56], ["O", 0.6, 0.16, 0.56], ["eyes", 1.0, 0.18, 0.6], ["furrow", 0.35, 0.2, 0.55],
		["eyes", 0.55, 0.6, 0.95], ["soft_smile", 0.6, 0.7, 0.98]],
	"hv/sit_ground_idle": [["soft_smile", 0.8, 0.0, 1.0]],
}
var _face_state: Dictionary = {}    # model instance id -> {clip, t, len, loop, meshes, saved: {mesh_id: {key: v}}, w: {key: current}}

## Target weights of the face keys for `clip` at clip time t (seconds).
static func face_targets(clip: String, t: float, length: float, loop: bool) -> Dictionary:
	var out := {}
	for k in FACE.get(clip, []):
		var w := float(k[1])
		if not loop:
			var a := float(k[2]) * length
			var b := float(k[3]) * length
			if t < a or t > b: w = 0.0
			else: w *= minf(1.0, minf((t - a) / FACE_EASE, (b - t) / FACE_EASE)) if b - a > 2.0 * FACE_EASE else 1.0
		out[k[0]] = maxf(float(out.get(k[0], 0.0)), w)
	return out

func _update_faces(delta: float) -> void:
	var seen := {}
	for p in Net.player_nodes.values():
		_face_for(p, delta, seen)
	var me = _local_player()
	if me: _face_for(me, delta, seen)
	for id in _face_state.keys():
		if not seen.has(id): _face_state.erase(id)

func _face_for(p, delta: float, seen: Dictionary) -> void:
	if p == null or not is_instance_valid(p): return
	var m = p.get("model")
	if m == null or not is_instance_valid(m) or not m.has_method("current_action"): return
	var id: int = m.get_instance_id()
	if seen.has(id): return
	seen[id] = true
	var busy: bool = (not p.has_method("is_busy")) or p.is_busy() or (p.has_method("is_sitting") and p.is_sitting())
	var clip: String = String(m.current_action()) if busy else ""
	var st: Dictionary = _face_state.get(id, {})
	if st.is_empty() and not FACE.has(clip): return
	if st.is_empty():
		st = {"clip": "", "t": 0.0, "meshes": _face_meshes(m), "saved": {}}
		for mi in st.meshes:
			var sv := {}
			for k in FACE_KEYS:
				var bi: int = (mi as MeshInstance3D).find_blend_shape_by_name(k)
				if bi >= 0: sv[k] = (mi as MeshInstance3D).get_blend_shape_value(bi)
			st.saved[mi.get_instance_id()] = sv
		_face_state[id] = st
	if clip != st.clip:
		st.clip = clip
		st.t = 0.0
		st.len = CharacterModel.anim_length(clip) if FACE.has(clip) else 1.0
		st.loop = clip.ends_with("_idle") or clip in ["hv/emote_dance"]
	st.t = float(st.t) + delta
	var tgt := face_targets(clip, fmod(float(st.t), float(st.len)) if st.loop else float(st.t), float(st.len), bool(st.loop)) if FACE.has(clip) else {}
	# "eyes" = lids closed: CharacterModel's blink driver rests the lids at meta fc_blink_rest, so raise that meta
	if not st.has("rest0"): st.rest0 = float(m.get_meta("fc_blink_rest", 0.0))
	var eg: float = maxf(float(st.rest0), float(tgt.get("eyes", 0.0)))
	var ecur: float = float(m.get_meta("fc_blink_rest", 0.0))
	var enew := move_toward(ecur, eg, delta / FACE_EASE)
	m.set_meta("fc_blink_rest", enew)
	var done := absf(enew - float(st.rest0)) < 0.001
	for mi in st.meshes:
		if not is_instance_valid(mi): continue
		var sv: Dictionary = st.saved.get(mi.get_instance_id(), {})
		for k in sv:
			var bi: int = (mi as MeshInstance3D).find_blend_shape_by_name(k)
			var goal: float = float(sv[k]) if not tgt.has(k) else maxf(float(tgt[k]), 0.0 if k != "smile" else float(sv[k]))
			var cur: float = (mi as MeshInstance3D).get_blend_shape_value(bi)
			var nv := move_toward(cur, goal, delta / FACE_EASE)
			(mi as MeshInstance3D).set_blend_shape_value(bi, nv)
			if absf(nv - float(sv[k])) > 0.001: done = false
	if clip == "" or not FACE.has(clip):
		if done: _face_state.erase(id)      # back at rest: stop touching the face

## Tools / review shots: set a model's face keys for `clip` at time t straight away (no easing, no restore).
static func apply_face(m: Node, clip: String, t: float, length: float, loop: bool) -> void:
	var tgt := face_targets(clip, t, length, loop)
	for mi in _face_meshes(m):
		for k in FACE_KEYS:
			var bi: int = (mi as MeshInstance3D).find_blend_shape_by_name(k)
			if bi >= 0 and tgt.has(k): (mi as MeshInstance3D).set_blend_shape_value(bi, float(tgt[k]))
		if tgt.has("eyes"):
			var bb: int = (mi as MeshInstance3D).find_blend_shape_by_name("blink")
			if bb >= 0: (mi as MeshInstance3D).set_blend_shape_value(bb, float(tgt.eyes))
	if tgt.has("eyes"): m.set_meta("fc_blink_rest", float(tgt.eyes))

static func _face_meshes(m: Node) -> Array:
	var out: Array = []
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		for k in ["smile", "wink", "open"]:
			if mi.find_blend_shape_by_name(k) >= 0:
				out.append(mi)
				break
	return out
