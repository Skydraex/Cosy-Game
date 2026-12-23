extends Node
## P54 / P61 (owner v0.2.2): villagers floated (Maple walking in the air, Pip and the elder sitting on nothing).
## Runs every villager through the whole day in the real world: for each hour 6:00-23:00 the schedule is resynced and the
## villagers are left to walk/settle for a few seconds while their feet are sampled.
##  - feet within 5 cm of the solid surface under them (terrain, path, steps, deck, floor)
##  - anyone in a seated pose has a real seat under the hips (bench / stool / ledge); otherwise ground-sit or stand
##   tools/godot.sh --headless res://tests/npc_grounding_test.tscn

const TOL := 0.05
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[npcground] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "Groundskeeper", "appearance": {}}
	main.start_host(false, "NpcGroundTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var npcs: Node = get_tree().root.get_node_or_null("Main/WorldRoot/NPCs")
	ok(npcs != null and not npcs.villagers.is_empty(), "world booted with villagers (%d)" % (npcs.villagers.size() if npcs else 0))
	if npcs == null: return _finish()
	await wait(2.0)
	var me := Net.local_player()
	# P58: every job loop happens at a real station (tool contact within 0.15 m of a surface)
	var WS = load("res://src/npc/npc_work_stations.gd")
	for i in 20:
		if bool(npcs.get("_stations_done")): break
		await wait(0.5)
	var space := (npcs.world as Node3D).get_world_3d().direct_space_state
	var spots: Array = WS.checked_spots(npcs)
	ok((npcs.stations_placed as Array).all(func(x): return WS.prop_allowed(String(x.place))), "no station prop on a porch / patio / bench / lawn (P58)")
	ok(spots.size() >= 3, "%d outdoor work spots in the schedules (placed %d station props)" % [spots.size(), (npcs.stations_placed as Array).size()])
	for sp in spots:
		var c: Vector3 = WS.contact_point(sp.feet, float(sp.yaw), String(sp.kind))
		var gap: float = WS.surface_gap(space, c, float(sp.yaw))
		ok(gap <= WS.TOL, "%s at %s (%s): tool meets a surface (gap %.2f m)" % [sp.id, sp.place, sp.kind, gap])
	var worst := {}          # id -> [err, where]
	var air_sits := {}       # id -> where
	var samples := 0
	for h in range(6, 24):
		GameState.set_time(GameState.day(), h * 60)
		npcs.resync()
		for k in 8:
			await wait(0.5)
			for id in npcs.villagers:
				var v: Node3D = npcs.villagers[id]
				if not is_instance_valid(v) or not v.visible or bool(v.get("net_hidden")): continue
				if v.get("state") == "standup": continue
				var p := v.global_position
				var top := _surface_under(p, me)
				if top == -INF: continue
				samples += 1
				# the terrain mesh/collider and the analytic height can differ by a few cm on curves: take the closer one
				var w: Node = npcs.get("world")
				var hy: float = w.height_at(p.x, p.z) if w and w.has_method("height_at") else top
				var err := minf(absf(p.y - top), absf(p.y - hy) if absf(top - hy) < 0.15 else INF)
				if err > float(worst.get(id, [0.0])[0]): worst[id] = [err, "%02d:00 %s state=%s anim=%s" % [h, p, v.get("state"), v.get("net_anim")]]
				if bool(v.get("_sitting")) and v.get("state") == "act" and not v.has_seat_at(p, float(v.get("_yaw"))):
					air_sits[id] = "%02d:00 %s" % [h, p]
	ok(samples > 200, "sampled %d villager positions across the day" % samples)
	for id in npcs.villagers:
		var w: Array = worst.get(id, [0.0, ""])
		ok(float(w[0]) <= TOL, "%s: feet on the ground all day (worst %.3f m %s)" % [id, float(w[0]), w[1]])
	ok(air_sits.is_empty(), "nobody sits on air %s" % [air_sits])
	_finish()

## Top of the solid surface under p (rays ignore villagers' and the player's capsules). -INF when nothing is there.
func _surface_under(p: Vector3, me: Node) -> float:
	var space := (get_tree().root.get_node("Main/WorldRoot") as Node).get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.45, 0), p + Vector3(0, -1.5, 0), 1)
	if me: q.exclude = [me.get_rid()]
	var hit := space.intersect_ray(q)
	var tries := 0
	while not hit.is_empty() and hit.collider is AnimatableBody3D and tries < 4:
		q.exclude = q.exclude + [hit.rid]
		hit = space.intersect_ray(q)
		tries += 1
	if hit.is_empty() or hit.collider is AnimatableBody3D: return -INF
	return (hit.position as Vector3).y

func _finish() -> void:
	print("[npcground] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/Groundskeeper.json")
	DirAccess.remove_absolute("user://worlds/NpcGroundTest.json")
	get_tree().quit(1 if fails else 0)
