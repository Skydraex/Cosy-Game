extends Node3D
## SPEC v30 emotes (Emotes team): wheel input, emote playback + move-cancel, stickers (spawn, expire, rate limit),
## wheel editing + save/load, codex registration, every emote clip present on the active library.
##   tools/godot.sh --headless --fixed-fps 30 res://tests/emote_test.tscn
## Prints "[emote] PASS/FAIL ..." lines; exit code 1 on any FAIL.

const EmoteDB := preload("res://src/emotes/emote_db.gd")
const Manager := preload("res://src/emotes/emote_manager.gd")
const EditorView := preload("res://src/emotes/ui/emote_editor_view.gd")

var player: Player
var mgr
var fails := 0
var _panel_events: Array = []

func _ready() -> void:
	GameState.profile = {"name": "", "appearance": CharacterModel.default_appearance()}
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	floor.add_child(cs)
	floor.position.y = -0.5
	add_child(floor)
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Emoter", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 0)})
	add_child(player)
	mgr = Manager.new()
	mgr.name = "Emotes"
	add_child(mgr)
	Events.ui_panel_toggled.connect(func(p, o): _panel_events.append([p, o]))
	await _wait(0.6)
	await _run()
	print("[emote] DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("[emote] %s %s" % ["PASS" if ok else "FAIL", what])

func _wait(secs: float) -> void:
	for i in maxi(1, int(round(secs * 30.0))):
		await get_tree().process_frame

func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _scroll(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	e.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(e)
	var r := e.duplicate() as InputEventMouseButton
	r.pressed = false
	Input.parse_input_event(r)

func _run() -> void:
	# ---------------------------------------------------------------- data + codex
	_check(EmoteDB.all("anim").size() == 16 and EmoteDB.all("sticker").size() == 10, "16 emotes + 10 stickers registered")
	var cx = load("res://src/progression/codex.gd")
	_check(cx.has("emote_heart") and cx.has("emote_st_sparkle") and cx.has("emote_wave"), "every emote is in the Unlock Codex")
	_check(EmoteDB.is_unlocked("wave") and EmoteDB.is_unlocked("st_heart") and not EmoteDB.is_unlocked("heart"),
		"starter set unlocked, others locked")
	_check(EmoteDB.current_key() == KEY_T or EmoteDB.current_key() != 0, "wheel key bound (%s)" % EmoteDB.key_label())
	var missing: Array = []
	for e in EmoteDB.all("anim"):
		if String(e.kind) == "anim" and EmoteDB.clip_for(String(e.id)) != String(e.clip): missing.append(String(e.clip))
	_check(missing.is_empty(), "every emote clip is in the hv library %s" % str(missing))
	var tex_missing: Array = []
	for e in EmoteDB.all():
		if EmoteDB.icon(String(e.id)) == null: tex_missing.append(String(e.id))
	_check(tex_missing.is_empty(), "every emote has an icon %s" % str(tex_missing))

	# ---------------------------------------------------------------- hold T: wheel opens, scroll cycles, release plays
	_panel_events.clear()
	_key(EmoteDB.current_key(), true)
	await _wait(0.1)
	_check(mgr.is_wheel_open(), "holding the wheel key opens the wheel")
	_check(["emote_wheel", true] in _panel_events, "wheel announced as an open panel (camera frees the mouse)")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "mouse is free while the wheel is held")
	var cam: PlayerCamera = player.camera
	var cam_open: bool = cam != null and cam._open_panels.has("emote_wheel")
	_check(cam_open, "camera knows the wheel is up (no orbit while held)")
	_scroll(true)
	await _wait(0.05)
	_check(EmoteDB.current_wheel() == 1, "scroll down -> wheel 2")
	_scroll(true)
	_scroll(true)
	await _wait(0.05)
	_check(EmoteDB.current_wheel() == 0, "scroll wraps 3 -> 1")
	_scroll(false)
	await _wait(0.05)
	_check(EmoteDB.current_wheel() == 2, "scroll up wraps 1 -> 3")
	_scroll(true)
	await _wait(0.05)
	var w = mgr._wheel
	w.test_hover = 0                         # wheel 1 slot 0 = Wave
	await _wait(0.05)
	_check(w.hovered_id() == "wave", "hover slot 0 of wheel 1 = wave")
	_key(EmoteDB.current_key(), false)
	await _wait(0.1)
	w.test_hover = -2
	_check(not mgr.is_wheel_open(), "releasing the key closes the wheel")
	_check(["emote_wheel", false] in _panel_events and not cam._open_panels.has("emote_wheel"), "camera told the wheel closed (mouse recaptured)")
	_check(mgr.current_emote() == "wave" and player.model.current_action() == EmoteDB.clip_for("wave"), "release over a slot plays it (%s)" % player.model.current_action())
	await _wait(CharacterModel.anim_length(EmoteDB.clip_for("wave")) + 0.4)
	_check(mgr.current_emote() == "" and not player.is_busy(), "one-shot emote ends by itself")
	# release in the centre cancels
	_key(EmoteDB.current_key(), true)
	await _wait(0.1)
	w.test_hover = -1
	await _wait(0.05)
	_key(EmoteDB.current_key(), false)
	await _wait(0.1)
	w.test_hover = -2
	_check(not mgr.is_wheel_open() and mgr.current_emote() == "" and not player.is_busy(), "release in the centre cancels")

	# ---------------------------------------------------------------- moving cancels
	var why: String = mgr.play("clap")
	await _wait(0.6)
	_check(why == "" and mgr.current_emote() == "clap" and player.is_busy(), "looping emote plays (clap)")
	Input.action_press("move_forward")
	await _wait(0.2)
	Input.action_release("move_forward")
	_check(mgr.current_emote() == "" and player.model.current_action() != EmoteDB.clip_for("clap") and not player.is_busy(),
		"moving cancels the emote")
	await _wait(0.8)
	why = mgr.play("cheer")
	_check(why != "", "locked emote refused: '%s'" % why)
	for id in ["point", "laugh", "thumbs_up", "shrug", "think"]:
		await _wait(0.5)
		why = mgr.play(id)
		await _wait(0.3)
		_check(why == "" and player.model.current_action() == EmoteDB.clip_for(id), "plays %s" % id)
		Input.action_press("jump")
		await _wait(0.1)
		Input.action_release("jump")
		await _wait(1.1)
	_check(mgr.current_emote() == "", "jump cancels too")

	# ---------------------------------------------------------------- stickers
	await _wait(1.0)
	why = mgr.play("st_heart")
	await _wait(0.1)
	var st = mgr.get_node_or_null("Sticker_st_heart")
	_check(why == "" and st != null, "sticker spawns over the head")
	_check(not player.is_busy(), "a sticker plays no body animation")
	if st:
		var head: Vector3 = player.model.head_position()
		_check(st.global_position.y > head.y + 0.3, "sticker sits above the head (%.2f > %.2f)" % [st.global_position.y, head.y])
	why = mgr.play("st_wave")
	_check(why != "", "rate limit: a second sticker right away is refused ('%s')" % why)
	await _wait(2.7)
	_check(mgr.get_node_or_null("Sticker_st_heart") == null, "sticker expires after ~2.5 s")
	var ok_n := 0
	for i in 8:
		if mgr._allow_sticker(77): ok_n += 1
	_check(ok_n == 1, "receiver-side limit per peer (burst of 8 -> %d shown)" % ok_n)

	# ---------------------------------------------------------------- wheel editing + save / load
	var view = EditorView.new()
	var holder := Control.new()
	holder.size = Vector2(1000, 600)
	add_child(holder)
	holder.add_child(view)
	await _wait(0.1)
	view.select_wheel(2)
	_check(view.assign(0, "laugh"), "editor: put Laugh in wheel 3 slot 1")
	_check(not view.assign(1, "heart"), "editor: a locked emote can't go on a wheel")
	cx.unlock("emote_heart")
	_check(view.assign(1, "heart"), "editor: unlocked through the codex -> allowed")
	var s3 = view._slots[3]
	s3._drop_data(Vector2.ZERO, {"emote": "st_come_here", "from_slot": -1})
	_check(String(EmoteDB.wheel(2)[3]) == "st_come_here", "editor: drag-and-drop a sticker onto a slot")
	view._slots[5]._drop_data(Vector2.ZERO, {"emote": "laugh", "from_slot": 0})
	_check(String(EmoteDB.wheel(2)[5]) == "laugh" and String(EmoteDB.wheel(2)[0]) == "", "editor: drag a slot onto another swaps them")
	view._drop_list(Vector2.ZERO, {"emote": "heart", "from_slot": 1})
	_check(String(EmoteDB.wheel(2)[1]) == "", "editor: drag a slot back to the list clears it")
	view.assign(1, "heart")
	var nm := "EmoteTest%d" % (randi() % 100000)
	GameState.profile["name"] = nm
	GameState.save_character()
	GameState.profile = {"name": "", "appearance": {}}
	_check(String(EmoteDB.wheel(2)[5]) == "", "profile cleared before load")
	var loaded := GameState.load_character(nm)
	var row: Array = EmoteDB.wheel(2)
	_check(loaded and String(row[1]) == "heart" and String(row[3]) == "st_come_here" and String(row[5]) == "laugh",
		"wheel edits survive save + load %s" % str(row))
	GameState.delete_character(nm)
	holder.queue_free()

	# ---------------------------------------------------------------- hand shapes (owner P85 / P86)
	await _wait(1.0)
	var sk: Skeleton3D = player.model.skeleton
	var gp := func(n: String) -> Vector3:
		var skel: Skeleton3D = player.model.skeleton       # read live: the model is rebuilt when the body changes
		var i := skel.find_bone(n)
		return skel.get_bone_global_pose(i).origin if i >= 0 else Vector3.INF
	var tip := func(fin: String, side: String) -> Vector3:
		var d: Vector3 = gp.call(side + fin + "Distal")
		var m: Vector3 = gp.call(side + fin + ("Proximal" if fin == "Thumb" else "Intermediate"))
		return d + (d - m) * 0.8          # the fingertip: one more segment past the distal joint
	cx.unlock("emote_peace")              # peace is an accomplishment emote: unlock it for the test
	why = mgr.play("peace")
	await _wait(1.0)                      # inside the hold
	var hand: Vector3 = gp.call("RightHand")
	var fdir: Vector3 = (gp.call("RightMiddleProximal") - hand).normalized()
	var tdir: Vector3 = gp.call("RightThumbProximal") - hand
	tdir = (tdir - fdir * tdir.dot(fdir)).normalized()
	var hback := fdir.cross(tdir).normalized()         # same construction as the authoring rig (right hand)
	var palm := -hback
	var fwd_model := Vector3(0, 0, 1)                   # CharacterModel faces +Z (Player turns it by PI)
	var ang := rad_to_deg(palm.angle_to(fwd_model))
	_check(why == "" and ang <= 45.0, "peace: the V hand's palm faces forward (%.0f deg from her forward, limit 45)" % ang)
	player.cancel_action()
	await _wait(1.0)
	why = mgr.play("heart")
	await _wait(1.0)                      # face-height heart hold
	var it := (tip.call("Index", "Left") as Vector3).distance_to(tip.call("Index", "Right"))
	var tt := (tip.call("Thumb", "Left") as Vector3).distance_to(tip.call("Thumb", "Right"))
	var top: Vector3 = (tip.call("Index", "Left") + tip.call("Index", "Right")) * 0.5
	var bot: Vector3 = (tip.call("Thumb", "Left") + tip.call("Thumb", "Right")) * 0.5
	var gap := top.distance_to(bot)
	_check(why == "" and it <= 0.015, "heart: index fingertips meet (<= 1.5 cm, %.1f cm)" % (it * 100.0))
	_check(tt <= 0.02, "heart: thumb tips meet (<= 2 cm, %.1f cm)" % (tt * 100.0))
	_check(gap >= 0.05 and top.y > bot.y, "heart: open gap, lobes above the point (%.1f cm)" % (gap * 100.0))
	# AD r98 polish: square to the camera (lobes straight above the point, no roll), held at upper-chest height and out
	# from the body (both as fractions of the head bone's height, so they hold on every build)
	var hax := top - bot
	var hroll := rad_to_deg(atan2(hax.x, hax.y))
	var hy: float = (gp.call("Head") as Vector3).y
	var hc := (top + bot) * 0.5
	var hout: float = (hc.z - (gp.call("UpperChest") as Vector3).z) / hy
	_check(absf(hroll) <= 8.0, "heart: square to the camera (roll %.1f deg, limit 8)" % hroll)
	_check(hc.y / hy >= 0.80 and hc.y / hy <= 0.87 and hout >= 0.25, "heart: upper-chest height, below the face, out from the body (centre at %.2f of head height, limits 0.80-0.87; %.2f out, limit 0.25)" % [hc.y / hy, hout])
	player.cancel_action()
	# the masculine variant, measured on a masculine body (it plays the slim bake on broader shoulders)
	if "slim_m" in CharacterModel.V2_BUILDS:
		await _wait(1.0)
		var app := player.get_appearance().duplicate()
		app["body"] = "slim_m"
		player.set_appearance(app)
		await _wait(0.5)
		why = mgr.play("heart")
		await _wait(1.0)
		var it_m := (tip.call("Index", "Left") as Vector3).distance_to(tip.call("Index", "Right"))
		var tt_m := (tip.call("Thumb", "Left") as Vector3).distance_to(tip.call("Thumb", "Right"))
		_check(why == "" and player.model.current_action() == "hv/emote_heart_m" and it_m <= 0.005 and tt_m <= 0.01,
			"heart_m on a masculine body: index tips touch %.2f cm (limit 0.5), thumbs %.2f cm (limit 1.0) (%s)" % [it_m * 100.0, tt_m * 100.0, player.model.current_action()])
		player.cancel_action()
		app["body"] = "slim"
		player.set_appearance(app)
		await _wait(0.5)

	# ---------------------------------------------------------------- face keys (AD round 78)
	await _wait(1.0)
	var meshes: Array = Manager._face_meshes(player.model)
	why = mgr.play("laugh")
	await _wait(0.9)
	var open_w := -1.0
	for mi in meshes:
		var bi: int = (mi as MeshInstance3D).find_blend_shape_by_name("open")
		if bi >= 0: open_w = maxf(open_w, (mi as MeshInstance3D).get_blend_shape_value(bi))
	_check(meshes.is_empty() or open_w > 0.3, "laugh opens the mouth through the face kit (%d meshes, open %.2f)" % [meshes.size(), open_w])
	var tg: Dictionary = Manager.face_targets("hv/emote_peace", 1.6, 3.3, false)
	_check(float(tg.get("wink", 0.0)) > 0.9 and float(tg.get("smile", 0.0)) > 0.9, "peace sign keys a wink + smile")
	var ty: Dictionary = Manager.face_targets("hv/emote_yawn", 1.2, 3.4, false)
	_check(float(ty.get("open", 0.0)) > 0.9 and float(ty.get("eyes", 0.0)) > 0.9, "yawn: yawn mouth + closed eyes")
	_check(EmoteDB.clip_for("cute", true) == "hv/emote_cute_m" and EmoteDB.clip_for("heart", true) == "hv/emote_heart_m"
		and EmoteDB.clip_for("cute", false) == "hv/emote_cute", "masculine bodies get the playful Cute / Heart variants")
	Input.action_press("move_forward")
	await _wait(0.2)
	Input.action_release("move_forward")
	await _wait(0.6)
	var back := true
	for mi in meshes:
		var bi: int = (mi as MeshInstance3D).find_blend_shape_by_name("open")
		if bi >= 0 and (mi as MeshInstance3D).get_blend_shape_value(bi) > 0.05: back = false
	_check(back, "face keys ease back after the emote is cancelled")
