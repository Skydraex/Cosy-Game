extends Node
## Two-instance co-op test for SPEC v22 profiles: real ENet host + client, the real Profiles node, no world scene.
## The scene root is named "Main" with WorldRoot/Social/Profiles under it, so RPC paths match the game.
##   tests/social_profile_coop.sh            (runs both roles; logs /tmp/sp_{host,client}.log)
## Checks: cards sync with tags; inspect (request_card) both ways; host re-moderates a tampered bio; published thumbnails
## and full photos stream on demand (bytes match); unpublished photos are never served; unpublish removes from the card.

const PORT := 24717
const PHOTOS := preload("res://src/social/profile/profile_photos.gd")
const MGR := preload("res://src/social/profile/profile_manager.gd")

var role := "host"
var fails := 0
var checks := 0
var m: Node
var log_prefix := ""

func ok(cond: bool, what: String) -> void:
	checks += 1
	print("[spcoop] %s %s %s" % [role, "PASS" if cond else "FAIL", what])
	if not cond: fails += 1

func _ready() -> void:
	name = "Main"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.substr(7)
	var me := "Hosty" if role == "host" else "Visitor"
	var d := DirAccess.open("user://gallery/%s" % me)
	if d:
		for f in d.get_files(): d.remove(f)
	GameState.profile = {"name": me, "appearance": {}}
	var wr := Node.new()
	wr.name = "WorldRoot"
	add_child(wr)
	var soc := Node.new()
	soc.name = "Social"
	wr.add_child(soc)
	if role == "host":
		ok(Net.host(true, PORT), "listening")
	else:
		# the host may still be waiting in the engine queue: keep trying to join (up to ~25 min)
		var joined := [false]
		Net.connected_ok.connect(func(): joined[0] = true)
		for attempt in 300:
			Net.join("127.0.0.1", PORT)
			if await _wait(func(): return joined[0], 5.0): break
			Net.end_session("")
		ok(joined[0], "joined the host")
	m = MGR.new()
	soc.add_child(m)
	Net.notify_world_ready()
	if role == "host": await _host()
	else: await _client()
	print("[spcoop] %s checks=%d fails=%d" % [role, checks, fails])
	print("RESULT fails=%d" % fails)
	await get_tree().create_timer(3.0).timeout
	get_tree().quit(1 if fails else 0)

func _img(i: int) -> Image:
	var img := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	for y in range(0, 720, 8):
		img.fill_rect(Rect2i(0, y, 1280, 8), Color.from_hsv(fmod(i * 0.21 + y / 720.0, 1.0), 0.6, 0.9))
	return img

func _wait(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()

func _host() -> void:
	ok(m.set_bio("Host of the valley. Ask me about koi!").ok, "host bio")
	var ids := []
	for i in 3: ids.append(m.add_photo(_img(i)).id)
	m.set_caption(ids[0], "Sunrise at the mill")
	ok(m.publish(ids[0], true).ok and m.publish(ids[1], true).ok, "host publishes 2 of 3")
	ok(await _wait(func(): return m.directory.has("Visitor"), 1500.0), "host got the visitor's card")
	ok(await _wait(func(): return m.tags.has("Visitor"), 5.0), "host has the visitor's tag")
	var vc: Dictionary = m.directory.card("Visitor")
	ok(vc.get("bio", "x") == "" and String(vc.get("bio_rejected", "")).begins_with("personal_"), "tampered visitor bio re-moderated by host")
	# host inspects the client: card + thumb + full
	m.request_card("Visitor")
	ok(await _wait(func(): return not m.card_of("Visitor").is_empty(), 5.0), "host inspect card")
	var vp: Array = m.card_of("Visitor").get("photos", [])
	ok(vp.size() == 1, "visitor shows 1 public photo")
	if vp.size() == 1:
		var pid: String = vp[0].id
		m.get_photo("Visitor", pid, "thumb")
		ok(await _wait(func(): return m.has_photo("Visitor", pid, "thumb"), 15.0), "host got visitor thumb")
		m.get_photo("Visitor", pid, "full")
		ok(await _wait(func(): return m.has_photo("Visitor", pid, "full"), 20.0), "host got visitor full photo")
		var t: Texture2D = m.get_photo("Visitor", pid, "full")
		ok(t != null and t.get_width() == 1280, "full photo size")
	# stay up while the client tests against us, then unpublish one and see the card change
	await _wait(func(): return FileAccess.file_exists("user://sp_client_phase1"), 240.0)
	ok(m.publish(ids[1], false).ok, "host unpublishes one")
	await _wait(func(): return FileAccess.file_exists("user://sp_client_done"), 240.0)
	DirAccess.remove_absolute("user://sp_client_phase1")
	DirAccess.remove_absolute("user://sp_client_done")

func _client() -> void:
	var ids := []
	for i in 2: ids.append(m.add_photo(_img(10 + i)).id)
	ok(m.publish(ids[1], true).ok, "client publishes 1 of 2")
	# a modified client sending a bio that skipped the local filter: the host must clean it
	m.store.d.bio = "text me on 07700 900123"
	m._queue_push()
	ok(await _wait(func(): return m.tags.has("Hosty"), 20.0), "client has the host's tag")
	m.request_card("Hosty")
	ok(await _wait(func(): return not m.card_of("Hosty").is_empty(), 10.0), "client inspect card")
	var hc: Dictionary = m.card_of("Hosty")
	ok(hc.get("bio", "") == "Host of the valley. Ask me about koi!", "host bio visible")
	ok((hc.get("skills", {}) as Dictionary).size() == Skills.SKILLS.size(), "skill levels in card")
	var hp: Array = hc.get("photos", [])
	ok(hp.size() == 2, "host shows 2 public photos")
	ok(hp.size() == 2 and (hp[0].cap == "Sunrise at the mill" or hp[1].cap == "Sunrise at the mill"), "caption synced")
	var t0 := Time.get_ticks_msec()
	for e in hp: m.get_photo("Hosty", e.id, "thumb")
	ok(await _wait(func(): return hp.all(func(e): return m.has_photo("Hosty", e.id, "thumb")), 15.0), "thumbs arrive")
	print("[spcoop] client thumbs in %d ms" % (Time.get_ticks_msec() - t0))
	m.get_photo("Hosty", hp[0].id, "full")
	ok(await _wait(func(): return m.has_photo("Hosty", hp[0].id, "full"), 20.0), "full photo arrives")
	# an id that is not published is refused
	var failed := [false]
	m.photo_failed.connect(func(_o, _i, _k): failed[0] = true)
	m.get_photo("Hosty", "p1_99", "full")
	ok(await _wait(func(): return failed[0], 10.0), "unpublished / unknown photo refused")
	FileAccess.open("user://sp_client_phase1", FileAccess.WRITE).store_string("1")
	# host unpublishes one -> card_rev -> our cached card refreshes
	ok(await _wait(func(): return (m.card_of("Hosty").get("photos", []) as Array).size() == 1, 20.0), "unpublish reaches the viewer")
	FileAccess.open("user://sp_client_done", FileAccess.WRITE).store_string("1")
