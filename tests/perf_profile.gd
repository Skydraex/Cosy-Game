extends SceneTree
## Performance profile (v0.2.1, Performance specialist). Loads the World only (no players / NPCs / UI) and reports, from fixed
## gameplay-camera views, the frame's draw calls, primitives and objects (RenderingServer.get_rendering_info), split into the
## camera pass and the shadow pass, plus a per-subtree breakdown found by hiding one subtree at a time (delta = cost of it).
## Needs a real renderer (draw-call counters are zero under --headless). On the studio box:
##   cd /tmp/perfcopy && HV_OWNER=perf xvfb-run -a -s "-screen 0 1600x900x24" /home/claude/tools/godot.bin --audio-driver Dummy \
##     --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 -s res://tests/perf_profile.gd \
##     -- [--views=plaza,street] [--no-split] [--tag=before]
## Output: "[perf] ..." lines and a markdown table at /tmp/perf_<tag>.md.
## Categories: int_shell / int_fixtures (walk-in VillageBuilding walls+roof / furniture), buildings (Lookdev building GLBs),
## trees (scenery + landmark trees), props (village decor, lamps, stalls, KayKit props), scatter (scenery MultiMesh rocks,
## bushes, flowers), grass (near-camera mat), water, terrain, other (sky, clouds, fx), lights (omni / spot lights).

const CATS := ["int_shell", "int_fixtures", "buildings", "trees", "props", "scatter", "grass", "water", "terrain", "other", "lights"]

var w: Node3D
var cam: Camera3D
var cats := {}            # name -> Array of nodes
var _tri_cache := {}      # Mesh -> int
var _lod_cache := {}      # Mesh -> int (LOD levels on surface 0)

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return def

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 4:
		await process_frame
	print("[perf] world built in %.1f s, renderer=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, RenderingServer.get_current_rendering_method()])
	cam = Camera3D.new()
	cam.fov = 58.0          # player_camera.gd
	cam.far = 900.0
	root.add_child(cam)
	cam.current = true
	_classify()
	var inv := _inventory()
	var tag := _arg("tag", "run")
	var only := _arg("views", "").split(",", false)
	var split := not OS.get_cmdline_user_args().has("--no-split")
	var split_views := _arg("split-views", "").split(",", false)     # only these views get the per-subtree breakdown
	if OS.get_cmdline_user_args().has("--list"):
		_list_cats()
	var o2 := []
	OS.execute("grep", ["-E", "VmRSS", "/proc/%d/status" % OS.get_process_id()], o2)
	print("[perf] after world build: ", String(o2[0]).strip_edges() if o2.size() > 0 else "")
	var wp = w.get_node_or_null("WorldPerf")
	if wp:
		print("[perf] WorldPerf active: ", wp.get("stats"))
	var M: Dictionary = w.markers()
	# gameplay camera: 5.2 m behind and 1.1 m right of a figure, 2.1 m up, looking 9 m ahead (tests/world_shots.gd)
	var views := {
		"plaza": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 12.0],
		"street": [Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0), 12.0],       # World's 14k-draw-call view (south street into the plaza)
		"meadow": [Vector3(66, 0, 38), Vector3(100, 0, 90), 12.0],
		"lake": [Vector3(-90, 0, 86), Vector3(-125, 0, 115), 12.0],
		"street_night": [Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0), 21.5],
	}
	var rows := []
	for key in views:
		if only.size() > 0 and not only.has(key):
			continue
		var v: Array = views[key]
		var fpos: Vector3 = v[0]
		fpos.y = w.height_at(fpos.x, fpos.z)
		var fwd: Vector3 = (v[1] as Vector3) - fpos
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP)
		var cpos := fpos - fwd * 5.2 + right * 1.1
		cam.global_position = Vector3(cpos.x, maxf(w.height_at(cpos.x, cpos.z), fpos.y) + 2.1, cpos.z)
		cam.look_at(fpos + fwd * 9.0 + Vector3(0, 3.0, 0), Vector3.UP)
		w.sky.force_hour(v[2])
		if w.scenery.grass:
			w.scenery.grass.fill_now(cam.global_position)
		for i in 6:
			await process_frame
		var full: Dictionary = await _measure()
		var vis := _visible_counts()
		root.get_texture().get_image().save_png("/tmp/perf_%s_%s.png" % [tag, key])     # same frame for the look check
		print("[perf] view=%s TOTAL draw=%d prims=%.2fM objects=%d | camera pass draw=%d prims=%.2fM objs=%d | shadow pass draw=%d prims=%.2fM objs=%d | visible instances=%d" % [
			key, full.dc, full.pr / 1e6, full.ob, full.vdc, full.vpr / 1e6, full.vob, full.sdc, full.spr / 1e6, full.sob, vis.get("_all", 0)])
		var row := {"view": key, "full": full, "cats": {}, "vis": vis}
		if OS.get_cmdline_user_args().has("--sun-ab"):
			await _sun_ab(key)
		if split and (split_views.is_empty() or split_views.has(key)):
			for c in CATS:
				if (cats[c] as Array).is_empty():
					continue
				var saved := []
				for n in cats[c]:
					saved.append(n.visible)
					n.visible = false
				for i in 2:
					await process_frame
				var m: Dictionary = await _measure()
				var i2 := 0
				for n in cats[c]:
					n.visible = saved[i2]
					i2 += 1
				var d := {"dc": full.dc - m.dc, "pr": full.pr - m.pr, "ob": full.ob - m.ob, "sdc": full.sdc - m.sdc}
				row.cats[c] = d
				print("[perf] view=%s cat=%-12s draw=%6d (shadow %5d) prims=%6.2fM objects=%5d visible instances=%d" % [
					key, c, d.dc, d.sdc, d.pr / 1e6, d.ob, vis.get(c, 0)])
			for i in 2:
				await process_frame
		rows.append(row)
	_write_md(tag, inv, rows)
	var out := []
	OS.execute("grep", ["-E", "VmHWM", "/proc/%d/status" % OS.get_process_id()], out)
	print("[perf] done in %.1f s, static mem %.0f MB, %s" % [(Time.get_ticks_msec() - t0) / 1000.0, OS.get_static_memory_usage() / 1048576.0, String(out[0]).strip_edges() if out.size() > 0 else ""])
	quit()

## Sun shadow variants (World / Lookdev decide): the shadow pass is most of the primitives.
func _sun_ab(key: String) -> void:
	var sun: DirectionalLight3D = w.sky.sun
	var keep := [sun.directional_shadow_mode, sun.directional_shadow_max_distance]
	for v in [[DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, 90.0], [DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 130.0], [DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 90.0]]:
		sun.directional_shadow_mode = v[0]
		sun.directional_shadow_max_distance = v[1]
		for i in 2:
			await process_frame
		var m: Dictionary = await _measure()
		print("[perf] view=%s sun splits=%d max_distance=%d: draw=%d prims=%.2fM (camera %.2fM, shadow %.2fM)" % [key,
			4 if v[0] == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS else 2, v[1], m.dc, m.pr / 1e6, m.vpr / 1e6, m.spr / 1e6])
	sun.directional_shadow_mode = keep[0]
	sun.directional_shadow_max_distance = keep[1]
	for i in 2:
		await process_frame

func _measure(n := 3) -> Dictionary:
	var r := {"dc": 0.0, "pr": 0.0, "ob": 0.0, "vdc": 0.0, "vpr": 0.0, "vob": 0.0, "sdc": 0.0, "spr": 0.0, "sob": 0.0}
	for i in n:
		await RenderingServer.frame_post_draw
		r.dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		r.pr += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		r.ob += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		r.vdc += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		r.vpr += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		r.vob += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
		r.sdc += root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		r.spr += root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		r.sob += root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	for k in r:
		r[k] = r[k] / n
	return r

# ------------------------------------------------------------------ classification
func _classify() -> void:
	for c in CATS:
		cats[c] = []
	var grass: Node = w.scenery.grass
	for n in w.find_children("*", "VisualInstance3D", true, false):
		if n is Light3D:
			if not (n is DirectionalLight3D):
				cats.lights.append(n)
			continue
		if not (n is GeometryInstance3D):
			continue
		cats[_cat_of(n, grass)].append(n)

func _cat_of(n: Node, grass: Node) -> String:
	var scene_path := ""
	var p: Node = n
	var under_fixtures := false
	while p and p != w:
		if p == grass:
			return "grass"
		if p.name == "PerfMultiMesh":
			return "props"
		if p is WorldWater:
			return "water"
		if p is TerrainChunks:
			return "terrain"
		if p.name == "Fixtures" and p.get_parent() is VillageBuilding:
			under_fixtures = true
		if p is VillageBuilding:
			return "int_fixtures" if under_fixtures else "int_shell"
		if scene_path == "" and p.scene_file_path != "":
			scene_path = p.scene_file_path
		if p.name == "Village":
			return _by_path(scene_path, "props")
		p = p.get_parent()
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
		var mp := (n as MultiMeshInstance3D).multimesh.mesh.resource_path
		if mp.contains("/trees/") or mp.contains("tree") or mp.contains("fir") or mp.contains("willow"):
			return "trees"
		return "scatter"
	if scene_path != "":
		return _by_path(scene_path, "props")
	return "other"

func _by_path(path: String, def: String) -> String:
	if path.contains("/buildings/"):
		return "buildings"
	if path.contains("/trees/") or path.contains("tree"):
		return "trees"
	return def

## What each subtree is made of: surfaces (= draw calls per pass) by source scene or parent name, largest first.
func _list_cats() -> void:
	for c in CATS:
		var by := {}
		for n in cats[c]:
			var k := _src_name(n)
			if not by.has(k):
				by[k] = [0, 0]
			by[k][0] += 1
			if n is GeometryInstance3D:
				by[k][1] += int(_geom_info(n)[2])
		var keys := by.keys()
		keys.sort_custom(func(a, b): return by[a][1] > by[b][1])
		var parts := []
		for k in keys.slice(0, 14):
			parts.append("%s x%d (%d surf)" % [k, by[k][0], by[k][1]])
		print("[perf] list %s: %s" % [c, ", ".join(parts)])

func _src_name(n: Node) -> String:
	var p: Node = n
	while p and p != w:
		if p.scene_file_path != "":
			return p.scene_file_path.get_file().get_basename()
		p = p.get_parent()
	return "%s/%s" % [n.get_parent().name, String(n.name).rstrip("0123456789")]

# ------------------------------------------------------------------ static inventory
func _tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	if _tri_cache.has(mesh):
		return _tri_cache[mesh]
	var t := 0
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh:
			var il := (mesh as ArrayMesh).surface_get_array_index_len(s)
			t += (il if il > 0 else (mesh as ArrayMesh).surface_get_array_len(s)) / 3
		else:
			var a := mesh.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			t += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	_tri_cache[mesh] = t
	return t

func _lods(mesh: Mesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0 or not (mesh is ArrayMesh):
		return 0
	if _lod_cache.has(mesh):
		return _lod_cache[mesh]
	var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var l: int = (d.get("lods", []) as Array).size()
	_lod_cache[mesh] = l
	return l

func _geom_info(g: GeometryInstance3D) -> Array:   # [tris, instances, surfaces, mesh]
	if g is MeshInstance3D:
		var m := (g as MeshInstance3D).mesh
		return [_tris(m), 1, m.get_surface_count() if m else 0, m]
	if g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			return [0, 0, 0, null]
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		return [_tris(mm.mesh) * cnt, cnt, mm.mesh.get_surface_count(), mm.mesh]
	return [0, 1, 1, null]

func _inventory() -> Dictionary:
	var inv := {}
	for c in CATS:
		var d := {"nodes": 0, "inst": 0, "tris": 0, "surf": 0, "shadow": 0, "visrange": 0, "big_nolod": 0, "big": 0}
		for n in cats[c]:
			d.nodes += 1
			if n is Light3D:
				d.shadow += 1 if (n as Light3D).shadow_enabled else 0
				d.visrange += 1 if (n as Light3D).distance_fade_enabled else 0
				continue
			var g := n as GeometryInstance3D
			var gi := _geom_info(g)
			d.tris += gi[0]
			d.inst += gi[1]
			d.surf += gi[2]
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				d.shadow += 1
			if g.visibility_range_end > 0.0:
				d.visrange += 1
			if gi[3] != null and _tris(gi[3]) > 5000:
				d.big += 1
				if _lods(gi[3]) == 0:
					d.big_nolod += 1
		inv[c] = d
		print("[perf] inventory %-12s nodes=%5d instances=%6d surfaces=%5d tris=%7.2fM shadow_casters=%5d with_vis_range=%5d meshes>5k_tris=%d (no LOD %d)" % [
			c, d.nodes, d.inst, d.surf, d.tris / 1e6, d.shadow, d.visrange, d.big, d.big_nolod])
	return inv

# ------------------------------------------------------------------ frustum / range test (CPU side estimate)
func _visible_counts() -> Dictionary:
	var planes := cam.get_frustum()
	var cp := cam.global_position
	var out := {"_all": 0}
	for c in CATS:
		var k := 0
		for n in cats[c]:
			if not (n is GeometryInstance3D) or not n.is_visible_in_tree():
				continue
			var g := n as GeometryInstance3D
			var aabb: AABB = g.global_transform * g.get_aabb()
			if not _in_frustum(planes, aabb):
				continue
			if g.visibility_range_end > 0.0 and cp.distance_to(aabb.get_center()) > g.visibility_range_end + g.visibility_range_end_margin:
				continue
			k += _geom_info(g)[1]
		out[c] = k
		out._all += k
	return out

static func _in_frustum(planes: Array, a: AABB) -> bool:
	for pl in planes:
		var p: Plane = pl
		var v := Vector3(a.position.x if p.normal.x > 0 else a.end.x, a.position.y if p.normal.y > 0 else a.end.y, a.position.z if p.normal.z > 0 else a.end.z)
		if p.distance_to(v) > 0.0:
			return false
	return true

# ------------------------------------------------------------------ report
func _write_md(tag: String, inv: Dictionary, rows: Array) -> void:
	var f := FileAccess.open("/tmp/perf_%s.md" % tag, FileAccess.WRITE)
	f.store_line("# perf_profile %s (%s)" % [tag, RenderingServer.get_current_rendering_method()])
	f.store_line("")
	f.store_line("| view | draw calls | (shadow) | primitives | objects | visible inst |")
	f.store_line("|---|---:|---:|---:|---:|---:|")
	for r in rows:
		f.store_line("| %s | %d | %d | %.2f M | %d | %d |" % [r.view, r.full.dc, r.full.sdc, r.full.pr / 1e6, r.full.ob, r.vis.get("_all", 0)])
	f.store_line("")
	for r in rows:
		if (r.cats as Dictionary).is_empty():
			continue
		f.store_line("## %s: cost per subtree (hide it, measure the drop)" % r.view)
		f.store_line("| subtree | draw calls | (shadow) | primitives | objects | visible inst |")
		f.store_line("|---|---:|---:|---:|---:|---:|")
		for c in r.cats:
			var d: Dictionary = r.cats[c]
			f.store_line("| %s | %d | %d | %.2f M | %d | %d |" % [c, d.dc, d.sdc, d.pr / 1e6, d.ob, r.vis.get(c, 0)])
		f.store_line("")
	f.store_line("## Inventory (whole world)")
	f.store_line("| subtree | nodes | instances | surfaces | tris | shadow casters | with visibility range | meshes >5k tris (no LOD) |")
	f.store_line("|---|---:|---:|---:|---:|---:|---:|---:|")
	for c in CATS:
		var d: Dictionary = inv[c]
		f.store_line("| %s | %d | %d | %d | %.2f M | %d | %d | %d (%d) |" % [c, d.nodes, d.inst, d.surf, d.tris / 1e6, d.shadow, d.visrange, d.big, d.big_nolod])
	f.close()
