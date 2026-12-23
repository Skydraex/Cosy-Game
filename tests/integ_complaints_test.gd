extends Node
## Integration: owner playtest complaints checked in the REAL world (headless). Fixes nothing; reports.
##   tools/godot.sh --headless res://tests/integ_complaints_test.tscn
## P23  lake: you swim in deep water; Unstuck from deep water lands on standable, dry, collision-free shore; the same from
##      points round the lake rim (also below the surface) and at the waterfall pool.
## P18  no floating text: no Label3D under the village stations / signposts, and no world Label3D readable from behind
##      (double-sided, not billboarded) outside player/villager tags and speech bubbles.
## P12  no floating lights at the Trading Post / Help Board site: every light sits on or in a mesh.
## Prints "[cmp] PASS|FAIL <id> ..." and "[cmp] RESULT fails=N checks=M".
var fails := 0
var checks := 0
var me: Node3D

func check(ok: bool, id: String, what: String) -> void:
	checks += 1
	if not ok: fails += 1
	print("[cmp] %s %s %s" % ["PASS" if ok else "FAIL", id, what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "Complaints", "appearance": {}}
	Inventory.clear(); Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "IntegComplaints", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5); t += 0.5
	me = Net.local_player()
	check(me != null, "boot", "player spawned (%.0f s)" % t)
	if me == null: return _finish()
	await wait(3.0)
	await _p23()
	_p18()
	_p12()
	_finish()

func _finish() -> void:
	print("[cmp] RESULT fails=%d checks=%d" % [fails, checks])
	get_tree().quit(1 if fails else 0)

# ------------------------------------------------------------------ P23
func _put(p: Vector3) -> void:
	me.global_position = p
	if "velocity" in me: me.velocity = Vector3.ZERO

func _landed_ok(tag: String, from: Vector3) -> void:
	var w := part("World")
	var p := me.global_position
	var dry: bool = not w.is_water(p.x, p.z)
	var stand: bool = me._standable(Vector3(p.x, p.y, p.z))
	var free: bool = not me._is_embedded()
	check(dry and stand and free and not me.is_swimming(), "P23",
		"%s: Unstuck from %s -> %s (dry=%s standable=%s free=%s swimming=%s, %.1f m)" % [tag, _v(from), _v(p), dry, stand, free,
		me.is_swimming(), Vector2(p.x - from.x, p.z - from.z).length()])

func _v(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z]

func _unstuck_from(tag: String, p: Vector3) -> void:
	_put(p)
	await wait(0.6)
	me.unstuck()
	var t := 0.0
	while me._rescue_busy and t < 6.0:
		await wait(0.2); t += 0.2
	await wait(0.4)
	_landed_ok(tag, p)

func _p23() -> void:
	var w := part("World")
	var lake: Vector3 = Layout.LAKE.center
	var deep := Vector3(lake.x, Layout.WATER_Y - 0.6, lake.z)
	check(w.water != null and w.water.is_deep(lake.x, lake.z), "P23", "lake centre is deep water (depth %.1f m)" % (w.water.depth_at(lake.x, lake.z) if w.water else -1.0))
	_put(deep)
	var rescued := []
	me.rescued.connect(func(r): rescued.append(r))
	var t := 0.0
	while not me.is_swimming() and t < 5.0:
		await wait(0.2); t += 0.2
	check(me.is_swimming(), "P23", "jumping into the real lake: the player swims (%.1f s)" % t)
	await wait(3.0)
	check(rescued.is_empty() and w.is_water(me.global_position.x, me.global_position.z), "P23",
		"still swimming after 3 s, no forced rescue (rescues %s, at %s)" % [rescued, _v(me.global_position)])
	await _unstuck_from("deep lake centre", me.global_position)
	# round the rim, in the water just off the bank: at the surface and 1 m under it (under/inside geometry)
	var n := 0
	for i in 12:
		var a := TAU * float(i) / 12.0
		for r in [Layout.LAKE.radius - 3.0, Layout.LAKE.radius - 8.0]:
			var q := lake + Vector3(cos(a) * r, 0, sin(a) * r)
			if not w.is_water(q.x, q.z): continue
			n += 1
			await _unstuck_from("rim %d r%.0f" % [i, r], Vector3(q.x, Layout.WATER_Y - (1.0 if n % 2 == 0 else 0.2), q.z))
			break
	check(n >= 8, "P23", "rim sample points in water: %d" % n)
	for q in [WorldFeatures.FALLS + Vector3(1.3, 0, 0), WorldFeatures.FALLS_POOL, WorldFeatures.FALLS_POOL + Vector3(2.0, 0, 2.5)]:
		await _unstuck_from("waterfall %s" % _v(q), Vector3(q.x, Layout.WATER_Y - 0.8, q.z))

# ------------------------------------------------------------------ P18
func _p18() -> void:
	var root := get_tree().root.get_node_or_null("Main/WorldRoot")
	var station_labels := []
	var backface := []
	var total := 0
	for l in root.find_children("*", "Label3D", true, false):
		var path := String(root.get_path_to(l))
		if path.begins_with("Players") or path.begins_with("NPCs") or path.begins_with("HUD"): continue
		total += 1
		var anc: Node = l.get_parent()
		while anc and anc != root:
			if anc.get_script() and String(anc.get_script().resource_path).ends_with("stations.gd"):
				station_labels.append(path)
				break
			anc = anc.get_parent()
		if l.billboard == BaseMaterial3D.BILLBOARD_DISABLED and l.double_sided and l.visible and l.text.strip_edges() != "":
			backface.append("%s '%s'" % [path, l.text.left(20)])
	check(station_labels.is_empty(), "P18", "no text labels on village stations/signposts (%d found: %s)" % [station_labels.size(), station_labels.slice(0, 4)])
	check(backface.is_empty(), "P18", "no world text readable from the back (double-sided, not billboarded): %d of %d labels %s" % [backface.size(), total, backface.slice(0, 6)])

# ------------------------------------------------------------------ P12
func _p12() -> void:
	var soc := part("Social")
	if soc == null:
		check(false, "P12", "Social part missing")
		return
	var meshes: Array = soc.find_children("*", "MeshInstance3D", true, false)
	var lights: Array = soc.find_children("*", "OmniLight3D", true, false)
	var floating := []
	for l in lights:
		var lp: Vector3 = l.global_position
		var ok := false
		for m in meshes:
			if not (m as MeshInstance3D).mesh: continue
			var bb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).mesh.get_aabb()
			if bb.grow(0.6).has_point(lp):
				ok = true
				break
		if not ok: floating.append(_v(lp))
	check(lights.size() > 0, "P12", "trading post / help board site has lights (%d)" % lights.size())
	check(floating.is_empty(), "P12", "every site light sits on or in a mesh (floating: %d %s)" % [floating.size(), floating.slice(0, 6)])
