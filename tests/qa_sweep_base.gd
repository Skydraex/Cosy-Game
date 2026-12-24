extends Node
## World QA & polish sweeper: shared boot, object index, ground probe and finding log for the qa_*_sweep tests.
## Each sweep extends this file. Run one on its own:
##   tools/godot.sh --headless res://tests/qa_floating_sweep.tscn
## or all four after a single world boot (cheaper on the 2-CPU box):
##   tools/godot.sh --headless res://tests/qa_sweep_all.tscn
## Findings go to <out>/<sweep>.json (default /tmp/qa_sweep; pass `-- --qa-out=DIR`) and are summarised on stdout.
## tools/qa/qa_report.py turns the JSON into team/qa/QA_SWEEP_v<N>.md.
## RUN IT UNDER GL COMPATIBILITY, NOT --headless: the headless renderer can't read MultiMesh transforms back (all World
## scatter, trees and boulders would sit at the origin) and headless skips the navmesh bake. Nothing is drawn (3D is off
## while sweeping), so it is cheap:
##   xvfb-run -a -s "-screen 0 640x360x24" /home/claude/tools/godot.bin --audio-driver Dummy --path <repo> \
##     --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 320x180 res://tests/qa_sweep_all.tscn \
##     -- --qa-out=/tmp/qa_out --no-world-perf
## WorldPerf's PerfMultiMesh copies and HLOD proxies are skipped by name; the originals are measured.

const MapGrid := preload("res://src/ui/ui_map_grid.gd")

var sweep_name := "qa"
var findings: Array = []
var stats := {}
var booted := false
var world: Node = null          # WorldBuilder (group "world")
var wroot: Node = null          # /root/Main/WorldRoot
var space: PhysicsDirectSpaceState3D
var player: Node3D = null
var _vert_cache := {}           # mesh instance id -> PackedVector3Array (sampled local vertices)
var _objects: Array = []        # cached object index (see objects())

# --------------------------------------------------------------------------------------------- boot / finish
func _ready() -> void:
	if get_parent() == get_tree().root and get_tree().current_scene == self:
		_standalone.call_deferred()

func _standalone() -> void:
	await boot()
	await sweep()
	write_out()
	get_tree().quit(0)

## Boots main.tscn as a solo host (same as npc_grounding_test) and waits for the world, villagers and the navmesh.
func boot() -> void:
	if booted: return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "QaSweeper", "appearance": {}}
	main.start_host(false, "QaSweepWorld", false)
	var t := 0.0
	while Net.local_player() == null and t < 180.0:
		await wait(0.5)
		t += 0.5
	world = get_tree().get_first_node_in_group("world")
	wroot = get_tree().root.get_node_or_null("Main/WorldRoot")
	player = Net.local_player()
	t = 0.0
	while world and world.has_method("is_nav_ready") and not world.is_nav_ready() and t < 120.0:
		await wait(0.5)
		t += 0.5
	await wait(3.0)          # stations, pets, late spawns
	get_viewport().disable_3d = true      # non-headless runs (MultiMesh readback needs a real renderer): don't draw while sweeping
	for i in 4: await get_tree().physics_frame
	space = (wroot as Node3D).get_world_3d().direct_space_state if wroot else null
	booted = true
	if not OS.get_cmdline_user_args().has("--no-world-perf"):
		print("[qa] NOTE: run with -- --no-world-perf so WorldPerf's merged copies don't stand in for the real props")
	print("[qa] world booted (nav ready=%s) player=%s" % [world.is_nav_ready() if world and world.has_method("is_nav_ready") else "?", player.global_position if player else "none"])

static func cleanup_saves() -> void:
	DirAccess.remove_absolute("user://characters/QaSweeper.json")
	DirAccess.remove_absolute("user://worlds/QaSweepWorld.json")

func sweep() -> void:
	pass

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func out_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa-out="): return a.substr(9)
	return "/tmp/qa_sweep"

func write_out() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir())
	var f := FileAccess.open(out_dir().path_join(sweep_name + ".json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sweep": sweep_name, "stats": stats, "findings": findings}, "  "))
		f.close()
	var by_sev := {}
	for x in findings: by_sev[x.sev] = int(by_sev.get(x.sev, 0)) + 1
	print("[qa] %s: %d findings %s stats %s -> %s" % [sweep_name, findings.size(), by_sev, stats, out_dir()])
	if sweep_name != "qa": cleanup_saves()

# --------------------------------------------------------------------------------------------- findings
## sev: S1 (owner will see it at once), S2 (visible on a look), S3 (minor / check).
func add(sev: String, kind: String, node_path: String, pos: Vector3, owner_team: String, detail: String, value := 0.0) -> void:
	findings.append({"sev": sev, "kind": kind, "path": node_path, "x": snappedf(pos.x, 0.01), "y": snappedf(pos.y, 0.01),
		"z": snappedf(pos.z, 0.01), "cell": MapGrid.cell_name(pos), "owner": owner_team, "detail": detail, "value": snappedf(value, 0.001) if is_finite(value) else -1.0})

func short_path(n: Node) -> String:
	if n == null: return ""
	var p := String(n.get_path())
	return p.replace("/root/Main/WorldRoot/", "")

# --------------------------------------------------------------------------------------------- ownership
## Suspected owner team for a node path / kind (team/inbox/<team>.md). Heuristic, reviewed in the report.
func owner_for(path: String, kind := "") -> String:
	var p := path.to_lower()
	var k := kind.to_lower()
	if p.begins_with("npcs") or "villager" in p or "pet" in k or "npc" in k: return "systems"
	if p.begins_with("events"): return "systems"
	if p.begins_with("resources") or "bug" in k or "node" in k or "forage" in k: return "content"
	if p.begins_with("fishing"): return "content"
	if p.begins_with("interiors") or "/fixtures/" in p: return "interiors"
	if p.begins_with("housing") or p.begins_with("home") or p.begins_with("farm"): return "housing"
	if "batches" in p:          # World's MultiMesh scatter: trees are Lookdev's models, placement of the rest is World's
		for t in ["tree", "fir", "pine", "willow", "blossom", "broadleaf", "autumn", "trunk", "crown"]:
			if t in k: return "lookdev"
		return "world"
	if "bridge" in p or "bridge" in k or "pier" in k or "dock" in k: return "world"
	if p.begins_with("world/station_"): return "systems"     # NPC work stations auto-placed at World markers (Interiors' v1 reply)
	if p.begins_with("social"): return "props"
	if "tree" in k or "crown" in k or "waterfall" in p or "waterfall" in k: return "lookdev"
	if "/features" in p: return "world"
	if "boulder" in k or "rock" in k or "cliff" in k or "pier" in p or "dock" in p or "terrain" in p or "scatter" in k: return "world"
	if "/village" in p or "/scenery" in p or "plotsurrounds" in p or "prop" in k: return "props"
	return "world"

# --------------------------------------------------------------------------------------------- geometry
const SKIP_NAMES := ["WorldGrade", "Clouds", "Sky", "Water", "Terrain", "PerfMultiMesh", "HUD", "WorldLoading", "Audio",
	"Weather", "Backdrop", "DistantRange", "LightPools", "Hlod", "HLOD", "Proxy", "ShadowShell", "ShadowTwin", "Grass", "Fx", "FX"]

func skip_node(n: Node) -> bool:
	var nm := String(n.name)
	for s in SKIP_NAMES:
		if nm.begins_with(s): return true
	if n is GPUParticles3D or n is CPUParticles3D or n is Light3D or n is Camera3D or n is Label3D: return true
	if n is CanvasItem or n is CanvasLayer: return true
	return false

## Up to 256 local-space vertices of a mesh (all surfaces, strided), cached per mesh resource.
func mesh_verts(mesh: Mesh) -> PackedVector3Array:
	if mesh == null: return PackedVector3Array()
	var key := mesh.get_instance_id()
	if _vert_cache.has(key): return _vert_cache[key]
	var all := PackedVector3Array()
	var total := 0
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s) if mesh is ArrayMesh else (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else []
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			all.append_array(arr[Mesh.ARRAY_VERTEX])
			total += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if mesh is PrimitiveMesh: break
	var out := PackedVector3Array()
	if all.size() <= 256:
		out = all
	else:
		var stride := float(all.size()) / 256.0
		# keep the extreme-low vertices: they define the base
		var lo := INF
		var lo_i := 0
		for i in all.size():
			if all[i].y < lo:
				lo = all[i].y
				lo_i = i
		out.append(all[lo_i])
		for i in 255: out.append(all[int(i * stride)])
		# plus every vertex in the bottom 3% of the height, up to 64 more
		var bb := mesh.get_aabb()
		var band := bb.position.y + bb.size.y * 0.03
		var extra := 0
		for i in all.size():
			if all[i].y <= band and extra < 64 and i % 3 == 0:
				out.append(all[i])
				extra += 1
	_vert_cache[key] = out
	return out

## World-space sampled vertices of every visible mesh under `n` (MeshInstance3D only).
func world_verts(n: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in meshes_under(n):
		var xf := (mi as MeshInstance3D).global_transform
		for v in mesh_verts((mi as MeshInstance3D).mesh): out.append(xf * v)
	return out

func meshes_under(n: Node) -> Array:
	var out: Array = []
	var st: Array = [n]
	while not st.is_empty():
		var c: Node = st.pop_back()
		if c != n and skip_node(c): continue
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).is_visible_in_tree():
			var gi := c as GeometryInstance3D
			# WorldPerf range-hides originals it copied into PerfMultiMesh (begin = 1e9): they still count as placed objects
			if (gi.visibility_range_begin < 1e8 or absf(gi.visibility_range_begin - 1e9) < 1.0) and gi.transparency < 0.99 and not ((c as MeshInstance3D).mesh is QuadMesh and _is_billboard(c)):
				out.append(c)
		for k in c.get_children(): st.push_back(k)
	return out

func _is_billboard(c: MeshInstance3D) -> bool:
	var m := c.material_override
	return m is StandardMaterial3D and (m as StandardMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED

func world_aabb(n: Node) -> AABB:
	var have := false
	var bb := AABB()
	for mi in meshes_under(n):
		var a := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		bb = a if not have else bb.merge(a)
		have = true
	return bb if have else AABB((n as Node3D).global_position if n is Node3D else Vector3.ZERO, Vector3.ZERO)

func bodies_under(n: Node) -> Array:
	var out: Array = []
	var st: Array = [n]
	while not st.is_empty():
		var c: Node = st.pop_back()
		if c is CollisionObject3D: out.append((c as CollisionObject3D).get_rid())
		for k in c.get_children(): st.push_back(k)
	return out

# --------------------------------------------------------------------------------------------- ground probe
func terrain_h(x: float, z: float) -> float:
	return float(world.height_at(x, z)) if world and world.has_method("height_at") else 0.0

## Top of the supporting surface under (x, y, z): the highest of a downward ray hit (static colliders, excluding
## `exclude`) starting `above` m over y, and the analytic terrain if that is under the ray start. -INF if none.
func ground_under(p: Vector3, exclude: Array = [], above := 0.3, mask := 0xFFFFFFFF) -> float:
	var th := terrain_h(p.x, p.z)
	var start_y := p.y + above
	var best := th if th <= start_y + 0.5 else -INF       # sunk under terrain: terrain is still the support
	if space:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, start_y, p.z), Vector3(p.x, p.y - 4.0, p.z), mask)
		q.exclude = exclude
		q.collide_with_areas = false
		var tries := 0
		var hit := space.intersect_ray(q)
		while not hit.is_empty() and tries < 4 and (hit.collider is CharacterBody3D or hit.collider is RigidBody3D or hit.collider is AnimatableBody3D):
			q.exclude = q.exclude + [hit.rid]
			hit = space.intersect_ray(q)
			tries += 1
		if not hit.is_empty() and not (hit.collider is CharacterBody3D):
			best = maxf(best, (hit.position as Vector3).y)
	return best

func is_water_at(x: float, z: float) -> bool:
	return world != null and world.has_method("is_water") and bool(world.is_water(x, z))

func water_y(x: float, z: float) -> float:
	if world and world.has_method("water_surface_at"): return float(world.water_surface_at(x, z))
	return float(world.water_level()) if world and world.has_method("water_level") else 0.0

## Lowest-band vertices of a vertex cloud: those within `band` m of the minimum y, thinned to at most `k`
## spread around the footprint.
static func base_band(verts: PackedVector3Array, band: float, k := 12) -> PackedVector3Array:
	var lo := INF
	for v in verts: lo = minf(lo, v.y)
	var sel := PackedVector3Array()
	for v in verts:
		if v.y <= lo + band: sel.append(v)
	if sel.size() <= k: return sel
	var c := Vector3.ZERO
	for v in sel: c += v
	c /= sel.size()
	var buckets := {}
	for v in sel:
		var a := int(floor((atan2(v.z - c.z, v.x - c.x) + PI) / TAU * k)) % k
		if not buckets.has(a) or v.y < (buckets[a] as Vector3).y: buckets[a] = v
	var out := PackedVector3Array()
	for a in buckets: out.append(buckets[a])
	return out

# --------------------------------------------------------------------------------------------- object index
## Placed objects in the world. Each entry: {node, path, kind, aabb, owner, mm (bool), xf, mesh}.
## Object root rule: scripted gameplay objects (villager, pet, resource node, bug, station, interactable, VillageBuilding)
## are one object each; otherwise the highest Node3D under a world part whose geometry spans <= 30 m in x and z.
## Lights, leaves, lamp globes and hanging signs therefore stay with their parent object.
## MultiMesh scatter (World's Batches) is listed per instance (mm = true).
const OBJ_MAX_SPAN := 30.0
const SCRIPTED_ROOTS := ["npc_villager.gd", "npc_pet.gd", "resource_node.gd", "node_tree.gd", "node_rock.gd", "node_forage.gd",
	"bug_critter.gd", "station.gd", "village_building.gd", "interior_station.gd", "social_spot.gd", "farm_building.gd",
	"farm_sign.gd", "home_gate.gd", "home_board.gd", "ledger_spot.gd", "house_bed.gd", "fishing_cast_target.gd", "ev_interact.gd",
	"rare_bug.gd", "wl_bird.gd", "wl_flock.gd", "wl_critter.gd"]

func script_name(n: Node) -> String:
	var s = n.get_script()
	return String(s.resource_path.get_file()) if s else ""

## Node objects only (MultiMesh instances are streamed with mm_instances(), to keep memory low on the 7 GB box).
func objects() -> Array:
	if not _objects.is_empty(): return _objects
	if wroot == null: return _objects
	for part in wroot.get_children():
		if skip_node(part) or String(part.name) in ["Players", "HUD", "Audio", "Weather", "Emotes", "Quests", "Progression"]: continue
		_collect(part, String(part.name))
	return _objects

func _collect(n: Node, part: String) -> void:
	for c in n.get_children():
		if skip_node(c): continue
		if not (c is Node3D):
			_collect(c, part)
			continue
		var scr := script_name(c)
		if scr in SCRIPTED_ROOTS:
			_add_obj(c, scr.get_basename(), part)
			if scr == "village_building.gd" and c.get("fixtures_root") != null:
				_collect(c.get("fixtures_root"), part)
			continue
		var bb := world_aabb(c)
		if bb.size == Vector3.ZERO and meshes_under(c).is_empty():
			_collect(c, part)            # pure container without geometry right now (or nothing visible)
			continue
		if bb.size.x <= OBJ_MAX_SPAN and bb.size.z <= OBJ_MAX_SPAN and c.get_child_count() < 400:
			_add_obj(c, _kind_guess(c), part)
		else:
			_collect(c, part)

func _add_obj(c: Node3D, kind: String, part: String) -> void:
	var bb := world_aabb(c)
	var path := short_path(c)
	var label := obj_label(c)
	if "@" in String(c.name) and label != "": path = path + " {" + label + "}"
	_objects.append({"node": c, "path": path, "kind": kind, "aabb": bb, "owner": owner_for(path, kind), "mm": false, "part": part, "label": label})

## Human name for auto-named nodes: the instanced scene's file, else the first mesh's resource name / file.
func obj_label(c: Node) -> String:
	if String(c.scene_file_path) != "": return String(c.scene_file_path).get_file().get_basename()
	for mi in meshes_under(c):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if String(m.resource_name) != "": return String(m.resource_name)
		if String(m.resource_path) != "" and not ("::" in String(m.resource_path)): return String(m.resource_path).get_file().get_basename()
		var p: Node = mi
		while p and p != c:
			if String(p.scene_file_path) != "": return String(p.scene_file_path).get_file().get_basename()
			p = p.get_parent()
		if not ("@" in String(mi.name)): return String(mi.name)
		if m is PrimitiveMesh: return m.get_class().replace("Mesh", "").to_lower()
	return ""

func _kind_guess(c: Node) -> String:
	var nm := String(c.name).to_lower()
	var src := String(c.scene_file_path).to_lower()
	var s := nm + " " + src.get_file() + " " + obj_label(c).to_lower()
	for k in ["tree", "rock", "boulder", "stone", "bench", "lamp", "planter", "sign", "fence", "barrel", "crate", "cart",
			"well", "fountain", "bush", "hedge", "flower", "pier", "dock", "hut", "shack", "bridge", "waterfall", "cliff", "stall",
			"board", "table", "chair", "stool", "bed", "shelf", "lantern", "torch", "pot", "basket", "door", "gate", "fence"]:
		if k in s: return k
	return "prop"

## World's MultiMesh scatter (trees, boulders, bushes): the MultiMeshInstance3D nodes to stream, with their tag.
## Grass and tiny flowers (mesh under 0.6 m and more than 400 instances) are left out.
func mm_nodes() -> Array:
	var out: Array = []
	var st: Array = [wroot]
	while not st.is_empty():
		var c: Node = st.pop_back()
		if c != wroot and skip_node(c) and not String(c.name).begins_with("Batches"): continue
		if c is MultiMeshInstance3D and not String(c.get_parent().name).begins_with("PerfMultiMesh"):
			var mmi := c as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm and mm.mesh and mm.instance_count > 0 and mmi.is_visible_in_tree():
				if not (mm.mesh.get_aabb().size.y < 0.6 and mm.instance_count > 400):
					out.append([mmi, _mm_tag(mmi)])
		for k in c.get_children(): st.push_back(k)
	return out

## One transient object dict for instance i of a MultiMeshInstance3D (same keys as objects()).
func mm_object(mmi: MultiMeshInstance3D, tag: String, i: int) -> Dictionary:
	var xf := mmi.global_transform * mmi.multimesh.get_instance_transform(i)
	var sp := short_path(mmi)
	return {"node": mmi, "path": sp + "#%d" % i, "kind": tag, "aabb": xf * mmi.multimesh.mesh.get_aabb(),
		"owner": owner_for(sp, tag), "mm": true, "xf": xf, "mesh": mmi.multimesh.mesh, "idx": i, "part": "World"}

func _mm_tag(mmi: MultiMeshInstance3D) -> String:
	var m := mmi.multimesh.mesh
	var nm := (String(m.resource_name) + " " + String(m.resource_path.get_file()) + " " + String(mmi.name)).to_lower()
	for k in ["tree", "fir", "pine", "willow", "blossom", "broadleaf", "autumn", "trunk", "crown", "boulder", "rock", "stone", "bush", "reed", "lily", "flower", "fern", "mushroom", "log", "stump"]:
		if k in nm: return k
	var bb := m.get_aabb()
	if bb.size.y > 4.0: return "tree"
	return "scatter"
