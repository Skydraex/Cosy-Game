extends SceneTree
## Headless audio check:  tools/godot.sh --headless -s res://tools/audio/audio_test.gd
## Loads every SFX variant, music track and ambience bed, checks lengths, then plays a burst of sounds through
## the real Audio API (2D, 3D, UI, footsteps, stinger, music crossfade, beds) and reports any problem.

const Bank := preload("res://src/audio/sound_bank.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := 0
	var n := 0
	var total_len := 0.0
	for name in Bank.SFX:
		for p in Bank.SFX[name].paths:
			var st = load(p)
			n += 1
			if st == null or not (st is AudioStream) or st.get_length() <= 0.01:
				print("BAD sfx ", name, " ", p)
				bad += 1
			else:
				total_len += st.get_length()
	for k in Bank.ALIASES:
		if not Bank.SFX.has(Bank.ALIASES[k]):
			print("BAD alias ", k)
			bad += 1
	for dict in [Bank.MUSIC, Bank.AMBIENCE]:
		for k in dict:
			var st = load(dict[k])
			n += 1
			if st == null or st.get_length() < 5.0:
				print("BAD loop ", k)
				bad += 1
			else:
				print("  loop %-12s %6.1fs" % [k, st.get_length()])
	print("[audio_test] loaded %d files (%.1fs of SFX), %d problems" % [n, total_len, bad])
	# exercise the runtime
	var cam := Camera3D.new()
	root.add_child(cam)
	Audio.play("chop_oak", Vector3(2, 0, -3))
	Audio.play("coin")
	Audio.play_ui("ui_click")
	Audio.footstep("plank", Vector3.ZERO)
	Audio.footstep("", Vector3(0, 0, 0))
	Audio.stinger("level_up")
	Audio.music("day", 0.5)
	Audio.ambience("birds", 1.0, 5.0)
	for k in 5:
		await process_frame
	var d := AudioDirector.get_instance()
	for s in ["mine_crystal", "tree_fall", "talk", "bark", "hearth_blaze", "quack", "fishing_cast", "fail", "level", "hoot", "nonexistent_x"]:
		var node = Audio.play(s, Vector3(1, 1, 1))
		print("  play %-14s -> %s" % [s, "ok" if node != null else ("unknown" if not Audio.has_sound(s) else "null")])
	for k in 60:
		await process_frame
	print("  music=", d.current_music(), " birds=", snapped(d.bed_level("birds"), 0.01),
		" buses=", [AudioServer.get_bus_index("Music"), AudioServer.get_bus_index("SFX"), AudioServer.get_bus_index("Ambience"), AudioServer.get_bus_index("UI")])
	Audio.music("night", 0.3)
	for k in 30:
		await process_frame
	print("  music now=", d.current_music(), "  detect(0,0,0)=", Audio.detect_surface(Vector3.ZERO), " detect plot=", Audio.detect_surface(Layout.PLOTS[0]))
	print("[audio_test] done, problems=", bad)
	quit(1 if bad else 0)
