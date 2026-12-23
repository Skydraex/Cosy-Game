class_name WorldPerf
extends Node
const PerfSpans = preload("res://src/debug/perf_spans.gd")   # telemetry per-system time (Performance, P33)
## Render budget for the World (v0.2.1, Performance specialist). Measured with tests/perf_profile.gd; numbers in
## team/inbox/producer.md. WorldBuilder adds one node once the world is built:
##     var perf := WorldPerf.new(); add_child(perf); perf.tune(self)
## What it does (standard Godot techniques only, nothing is removed from the scene):
## 1. Walk-in village buildings (Interiors' VillageBuilding): the static shell (kit walls, floors, roofs, tiles, upper storey,
##    shadow shell) is merged into one mesh per material (HLOD proxy) with generated LODs and a single-draw shadow mesh. The real
##    pieces stay in the tree (cut-away, colliders, doors and every script keep working on them) and take over whenever the
##    local player is inside the building. The proxy uses the very same material objects, so the cut-away fade still shows.
## 2. Interior furniture (VillageBuilding.fixtures_root) is hidden unless the player is inside or the camera is near a door
##    or open archway of that building.
## 3. Small props, decor and furniture: distance fade (visibility_range) by size, and no sun shadow for the smallest ones.
## Off switch for A/B checks: run with `-- --no-world-perf`.

const FIXTURE_SHOW_R := 16.0       # camera within this of a door / archway -> the building's furniture shows
const TICK := 0.2
const FIXTURE_HIDE_R := 20.0       # hysteresis. Radii are from the PLAYER, so turning or tilting the camera never changes them
const FIXTURE_FADE := 0.45         # seconds: furniture fades in / out, never snaps
## [max size (m), visibility_range_end (m), casts sun shadow]. Size = longest side of the world AABB.
## P50: nothing within 40 m of the player may stop drawing, so the shortest range is 45 m (camera up to ~5 m behind the player).
const PROP_TIERS := [[0.6, 45.0, false], [1.3, 60.0, false], [3.0, 90.0, true], [8.0, 180.0, true]]
const COMPRESS := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES   # 16-bit positions / octahedral normals, as the imported kit uses
const SHADOW_LOD_BIAS := 0.5      # shadow-only meshes may pick a coarser LOD (the 4096 shadow map hides it)
const FIXTURE_NO_SHADOW := 0.6     # interior furniture smaller than this casts no sun shadow (it is lit by room lights)

var _sites: Array = []             # {b, proxies: Array[MeshInstance3D], sources: Array[GeometryInstance3D], detail: bool, fix: int}
var _t := 0.0
var stats := {}
static var force_headless := false   # tests: run the render-side tuning in a headless run too

func tune(world: Node3D) -> void:
	# Render-only work: a headless run (tests, a dedicated server) draws nothing, so it skips the merge and its memory.
	var args := OS.get_cmdline_user_args()
	if args.has("--no-world-perf") or (DisplayServer.get_name() == "headless" and not args.has("--world-perf-headless") and not force_headless):
		set_process(false)
		return
	var t0 := Time.get_ticks_msec()
	_phase("start")
	var buildings: Array = []
	for n in world.find_children("*", "Node3D", true, false):
		if n is VillageBuilding:
			buildings.append(n)
	var props := 0
	var shadows_off := 0
	for g in world.find_children("*", "GeometryInstance3D", true, false):
		if _skip_generic(g as GeometryInstance3D, world):
			continue
		var r := _tune_prop(g as GeometryInstance3D)
		props += r[0]
		shadows_off += r[1]
	_phase("ranges")
	var mm := _multimesh_props(world)
	_phase("multimesh")
	var twins := 0
	for g in world.find_children("*", "MeshInstance3D", true, false):
		if not _skip_generic(g as GeometryInstance3D, world, true) and _shadow_twin(g as MeshInstance3D):
			twins += 1
	_phase("shadow twins")
	var merged := 0
	var proxy_surf := 0
	for b in buildings:
		var site := _build_proxy(b)
		_split_fixtures(site)
		_sites.append(site)
		merged += (site.sources as Array).size()
		for p in site.proxies:
			proxy_surf += ((p as MeshInstance3D).mesh as Mesh).get_surface_count()
		if b.get("fixtures_root"):
			for g in (b.fixtures_root as Node).find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and _size(gi) < FIXTURE_NO_SHADOW:
					gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					shadows_off += 1
	_cache_prune()
	_phase("building proxies (merge %d ms, LODs %d ms, cache %d hit / %d new)" % [_merge_us / 1000, _lod_us / 1000, _cache_hits, _cache_misses])
	stats = {"buildings": buildings.size(), "merged_pieces": merged, "proxy_surfaces": proxy_surf, "props_ranged": props, "shadow_twins": twins, "multimesh": mm,
		"shadows_off": shadows_off, "ms": Time.get_ticks_msec() - t0, "phases": _phases}
	print("[world_perf] ", stats)
	_update(true)

var _phases := []
var _phase_t := 0
## Build-time cost per step (ms, process RSS MB) for the boot-cost report; reads /proc only on Linux.
func _phase(name: String) -> void:
	var now := Time.get_ticks_msec()
	var rss := -1
	if OS.get_name() == "Linux":
		var out := []
		OS.execute("grep", ["VmRSS", "/proc/%d/status" % OS.get_process_id()], out)
		if out.size() > 0:
			rss = int(String(out[0]).split(":")[1].strip_edges().split(" ")[0]) / 1024
	_phases.append("%s %d ms %d MB" % [name, now - _phase_t if _phase_t > 0 else 0, rss])
	_phase_t = now

# ------------------------------------------------------------------ small props / decor
func _skip_generic(g: GeometryInstance3D, world: Node3D, ranged_ok := false) -> bool:
	if not ranged_ok and (g.visibility_range_end > 0.0 or g.visibility_range_begin > 0.0):
		return true                                    # already budgeted by its owner (World's MultiMesh batches)
	var p: Node = g
	while p and p != world:
		if p is VillageBuilding or p is TerrainChunks or p is WorldWater or p is CanvasLayer:
			return true
		if p.name == "Batches" or (p is Node3D and p.get_script() == preload("res://src/world/world_grass.gd")):
			return true
		p = p.get_parent()
	return false

func _tune_prop(g: GeometryInstance3D) -> Array:
	if g is GPUParticles3D or g is CPUParticles3D or _is_glow(g):
		return [0, 0]                                  # fires, lanterns, bulbs and window glow read from far away at night
	var s := _size(g)
	for tier in PROP_TIERS:
		if s <= float(tier[0]):
			g.visibility_range_end = float(tier[1])
			g.visibility_range_end_margin = float(tier[1]) * 0.35      # P72: a long dither fade, no pop ring
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			var off := 0
			if not bool(tier[2]) and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				off = 1
			return [1, off]
	return [0, 0]

static func _is_glow(g: GeometryInstance3D) -> bool:
	var mats: Array = [g.material_override]
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for s in (g as MeshInstance3D).mesh.get_surface_count():
			mats.append((g as MeshInstance3D).get_active_material(s))
	for m in mats:
		if m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled:
			return true
		if m is ShaderMaterial:
			var e = (m as ShaderMaterial).get_shader_parameter("emission_energy")
			if e != null and float(e) > 0.0:
				return true
	return false

static func _size(g: GeometryInstance3D) -> float:
	var a: AABB = g.global_transform * g.get_aabb()
	return maxf(a.size.x, maxf(a.size.y, a.size.z))

# ------------------------------------------------------------------ repeated props -> MultiMesh
const MM_CELL := 48.0              # one MultiMesh per mesh per 48 m cell, so frustum and distance culling still work
const MM_MIN := 3                  # a mesh placed fewer times than this stays a plain MeshInstance3D

## Repeated village pieces (urn planters, lamp globes, flower clumps, bunting, signposts, lamp posts, kit parts...) become
## MultiMeshInstance3D per mesh, material set and cell. Same mesh and material objects, so sway shaders and World's night
## glow changes still apply. The originals stay in the tree, range-hidden (visibility_range_begin = 1e9), lights and other
## children untouched. Left alone: anything World shows or hides at runtime (fountain water), scripted or uniform-driven pieces.
func _multimesh_props(world: Node3D) -> Dictionary:
	var village: Node3D = null
	var sc = world.get("scenery")
	if sc and sc.get("village") and sc.village.get("root"):
		village = sc.village.root
	if village == null:
		return {}
	var skip_under: Array = []
	var fw = sc.village.get("fountain_water")
	if fw is Node:
		skip_under.append(fw)
	var groups := {}        # key -> {mesh, mats, override, cast, end, items: Array[MeshInstance3D]}
	for n in village.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not _mm_ok(mi, village, skip_under):
			continue
		var mats := []
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(si)
			mats.append(m if m else mi.mesh.surface_get_material(si))
		var ids := []
		for m in mats:
			ids.append(m.get_instance_id() if m else 0)
		var ov_id: int = mi.material_override.get_instance_id() if mi.material_override else 0
		var key := "%d|%s|%d|%d|%d" % [mi.mesh.get_instance_id(), str(ids), ov_id, mi.cast_shadow, int(mi.visibility_range_end)]
		if not groups.has(key):
			groups[key] = {"mesh": mi.mesh, "mats": mats, "override": mi.material_override, "cast": mi.cast_shadow,
				"end": mi.visibility_range_end, "items": []}
		groups[key].items.append(mi)
	var holder := Node3D.new()
	holder.name = "PerfMultiMesh"
	world.add_child(holder)
	var inv := holder.global_transform.affine_inverse()
	var nodes := 0
	var pieces := 0
	for key in groups:
		var g: Dictionary = groups[key]
		if (g.items as Array).size() < MM_MIN:
			continue
		var cells := {}
		for mi in g.items:
			var o: Vector3 = (mi as MeshInstance3D).global_position
			var c := Vector2i(floori(o.x / MM_CELL), floori(o.z / MM_CELL))
			if not cells.has(c):
				cells[c] = []
			cells[c].append(mi)
		var mesh: Mesh = _mesh_with(g.mesh, g.mats)
		for c in cells:
			var list: Array = cells[c]
			if list.size() < 2:
				continue
			var mmr := MultiMesh.new()
			mmr.transform_format = MultiMesh.TRANSFORM_3D
			mmr.mesh = mesh
			mmr.instance_count = list.size()
			for i in list.size():
				mmr.set_instance_transform(i, inv * (list[i] as MeshInstance3D).global_transform)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mmr
			mmi.material_override = g.override
			mmi.cast_shadow = g.cast
			if float(g.end) > 0.0:
				mmi.visibility_range_end = float(g.end) + MM_CELL * 0.7
				mmi.visibility_range_end_margin = mmi.visibility_range_end * 0.35
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			holder.add_child(mmi)
			for mi in list:
				(mi as MeshInstance3D).visibility_range_begin = 1.0e9
			nodes += 1
			pieces += list.size()
	return {"nodes": nodes, "pieces": pieces}

func _mm_ok(mi: MeshInstance3D, village: Node3D, skip_under: Array) -> bool:
	if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_script() != null or mi.material_overlay != null:
		return false
	if mi.visibility_range_begin > 0.0 or mi.skeleton != NodePath("") and mi.skin != null:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	if not _no_instance_uniforms(mi):
		return false
	var p: Node = mi.get_parent()
	while p and p != village:
		if p is VillageBuilding or skip_under.has(p) or p.get_script() != null:
			return false
		# whole buildings stay their own instances: World tints and swaps their roofs and walls per building after build
		if String(p.scene_file_path).contains("/buildings/"):
			return false
		p = p.get_parent()
	return p == village

## The mesh with these materials on its surfaces (Lookdev sets them as per-instance overrides). Shared per combination.
static var _mesh_mats := {}
static func _mesh_with(mesh: Mesh, mats: Array) -> Mesh:
	var same := true
	for si in mats.size():
		if mesh.surface_get_material(si) != mats[si]:
			same = false
	if same:
		return mesh
	var key := "%d|%s" % [mesh.get_instance_id(), str(mats.map(func(m): return m.get_instance_id() if m else 0))]
	if not _mesh_mats.has(key):
		var cp: Mesh = mesh.duplicate()
		for si in mats.size():
			cp.surface_set_material(si, mats[si])
		_mesh_mats[key] = cp
	return _mesh_mats[key]

# ------------------------------------------------------------------ walk-in building proxies (HLOD)
## Pieces are grouped by their height in the building (house / toon shaders read the object-space height for the dirt band,
## gradient and window view), so each proxy sits at that height and every vertex keeps its object-space y.
## Plain opaque casters render without shadow; their shape goes into one single-surface shadow-only mesh instead
## (a draw per shadow split, not one per material).
func _build_proxy(b: Node3D) -> Dictionary:
	var site := {"b": b, "proxies": [], "sources": [], "detail": true, "fix": -1}
	var fix: Node = b.get("fixtures_root")
	var buckets := {}       # key -> {st, mat, cast, y}
	var shadows := {}       # room -> accumulator
	var inv := b.global_transform.affine_inverse()
	for n in b.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not _mergeable(mi, b, fix):
			continue
		var rel: Transform3D = inv * mi.global_transform
		if not rel.basis.y.is_equal_approx(Vector3.UP) or absf(rel.basis.x.y) > 0.001 or absf(rel.basis.z.y) > 0.001:
			continue                                      # tilted or y-scaled piece: object-space height would change
		var ylev := snappedf(rel.origin.y, 0.01)
		var room := _room_of(mi, b)                    # one proxy per room and height: culls and LODs like a room, not a whole shop
		var xf := Transform3D(rel.basis, rel.origin - Vector3(0, ylev, 0))
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				_shadow_add(shadows, room, mi.mesh, s, rel)
				continue
			var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				if _plain_caster(mat):
					_shadow_add(shadows, room, mi.mesh, s, rel)
				else:
					cast = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var fmt := -1                                  # PrimitiveMesh: one fixed format
			if mi.mesh is ArrayMesh:
				fmt = (mi.mesh as ArrayMesh).surface_get_format(s) & (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2)
			var pk := "%s|%.2f|%d" % [room, ylev, cast]
			var key := "%s|%d|%d" % [pk, mat.get_instance_id() if mat else 0, fmt]
			if not buckets.has(key):
				buckets[key] = {"acc": _acc_new(), "mat": mat, "cast": cast, "y": ylev, "pk": pk}
			_acc_add(buckets[key].acc, mi.mesh, s, xf)
		site.sources.append(mi)
	if site.sources.is_empty():
		return site
	var per := {}           # pk -> [y, cast, bucket keys]: one proxy is built (and its scratch freed) before the next
	for key in buckets:
		var e: Dictionary = buckets[key]
		if not per.has(e.pk):
			per[e.pk] = [e.y, e.cast, []]
		per[e.pk][2].append(key)
	for pk in per:
		var mats: Array = []
		var accs: Array = []
		for key in per[pk][2]:
			mats.append(buckets[key].mat)
			accs.append(buckets[key].acc)
		var pm := MeshInstance3D.new()
		pm.name = "PerfProxy"
		pm.mesh = _cached_mesh("proxy", accs, mats, func() -> ArrayMesh:
			var im := ImporterMesh.new()
			for i in accs.size():
				var c := _acc_commit(accs[i])
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c[0], [], {}, mats[i], "", COMPRESS)
			var tl := Time.get_ticks_usec()
			im.generate_lods(60.0, 25.0, [])
			_lod_us += Time.get_ticks_usec() - tl
			return im.get_mesh())
		pm.position = Vector3(0, float(per[pk][0]), 0)
		pm.cast_shadow = per[pk][1]
		b.add_child(pm)
		site.proxies.append(pm)
	for room in shadows:
		var sm := MeshInstance3D.new()
		sm.name = "PerfShadowProxy"
		var sacc: Dictionary = shadows[room]
		sm.mesh = _cached_mesh("shadow", [sacc], [null], func() -> ArrayMesh: return _shadow_mesh(sacc))
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sm.lod_bias = SHADOW_LOD_BIAS
		b.add_child(sm)
		site.proxies.append(sm)
	return site

# ------------------------------------------------------------------ merge cache (user://perf_cache)
## Merged meshes are saved once, without materials, under a key made from everything that shapes them (source mesh, surface,
## transform, grouping, this file's MERGE_VERSION). Later boots load them and put the live material objects back on.
## Any change to a piece, its placement or the grouping gives a new key, so a stale entry is never used.
const MERGE_VERSION := 3          # 3: keys include each source file's content hash (P50: a re-exported GLB kept old merges)
const CACHE_DIR := "user://perf_cache"
const BAKE_DIR := "res://assets/perf_cache"      # baked before export (tools/perf_bake.sh), read-only in the game

static func _cached_mesh(kind: String, accs: Array, mats: Array, build: Callable) -> ArrayMesh:
	var parts := PackedStringArray([kind, str(MERGE_VERSION), str(COMPRESS)])
	for acc in accs:
		parts.append("|")
		for it in acc.items:
			var m: Mesh = it[0]
			var src := m.resource_path if m.resource_path != "" else "%s%s" % [m.get_class(), str(m.get_aabb())]
			src += "#" + _file_hash(m.resource_path)
			var xf: Transform3D = it[2]
			parts.append("%s#%d@%s" % [src, it[1], str(xf).md5_text().left(12)])
	var fname := "%s_%s.res" % [kind, "".join(parts).md5_text()]
	_cache_used[fname] = true
	var baking := OS.get_cmdline_user_args().has("--perf-bake")
	var path := "%s/%s" % [CACHE_DIR, fname]
	if baking:
		path = "%s/%s" % [ProjectSettings.globalize_path(BAKE_DIR), fname]
	elif ResourceLoader.exists("%s/%s" % [BAKE_DIR, fname]):
		path = "%s/%s" % [BAKE_DIR, fname]
	var mesh: ArrayMesh = null
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		mesh = ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if mesh and mesh.get_surface_count() == mats.size():
			_cache_hits += 1
			for acc in accs:
				acc.items.clear()
		else:
			mesh = null
	if mesh == null:
		mesh = build.call()
		if not baking:
			path = "%s/%s" % [CACHE_DIR, fname]
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, null)           # runtime materials are not stored
		var shadow := mesh.shadow_mesh
		ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		mesh.shadow_mesh = shadow
		_cache_misses += 1
	for i in mini(mats.size(), mesh.get_surface_count()):
		mesh.surface_set_material(i, mats[i])
	return mesh

## Content hash of the file a mesh comes from (the imported scene): a re-exported or re-imported GLB gets a new cache key even
## though its resource path is unchanged. Hashed once per file per boot.
static var _file_md5 := {}
static func _file_hash(res_path: String) -> String:
	var f := res_path.get_slice("::", 0)
	if f == "" or not f.begins_with("res://"): return ""
	if not _file_md5.has(f):
		_file_md5[f] = FileAccess.get_md5(f) if FileAccess.file_exists(f) else ""
	return _file_md5[f]

static var _cache_used := {}
static var _cache_hits := 0

## Drop cache files this boot did not use (content or grouping changed since): the folder never grows past one world's merges.
static func _cache_prune() -> void:
	var baking := OS.get_cmdline_user_args().has("--perf-bake")
	var d := DirAccess.open(ProjectSettings.globalize_path(BAKE_DIR) if baking else CACHE_DIR)
	if d == null or _cache_used.is_empty():
		return
	for f in d.get_files():
		if f.ends_with(".res") and not _cache_used.has(f):
			d.remove(f)
static var _cache_misses := 0

static func _shadow_add(shadows: Dictionary, room: String, mesh: Mesh, s: int, xf: Transform3D) -> void:
	if not shadows.has(room):
		shadows[room] = _acc_new()
	_acc_add(shadows[room], mesh, s, xf)

static func _room_of(n: Node, b: Node) -> String:
	var p: Node = n
	while p and p != b:
		if p is HouseRoom:
			return String(p.name)
		p = p.get_parent()
	return "_"

# ------------------------------------------------------------------ merge accumulators
## Merged surfaces get LODs generated on the merged mesh (ImporterMesh.generate_lods). Reusing each kit piece's imported LOD
## lists was tried: Godot 4.5.1 RenderingServer.mesh_get_surface() hands GDScript a self-referencing "lods" array, so those
## index lists cannot be read from script.
## Accumulators only list their pieces; the SurfaceTool is made, filled and dropped inside _acc_commit, one merged surface at
## a time. (SurfaceTool keeps ~250 bytes per vertex; holding every bucket's tool at once cost ~480 MB of RSS at boot.)
static func _acc_new() -> Dictionary:
	return {"items": []}

static func _acc_add(acc: Dictionary, mesh: Mesh, s: int, xf: Transform3D) -> void:
	acc.items.append([mesh, s, xf])

## [arrays, lods Dictionary (always empty: callers generate LODs)]
static var _lod_us := 0
static var _merge_us := 0
static func _acc_commit(acc: Dictionary) -> Array:
	var tm := Time.get_ticks_usec()
	var st := SurfaceTool.new()
	for it in acc.items:
		st.append_from(it[0], it[1], it[2])
	var arrays := st.commit_to_arrays()
	st.clear()
	acc.items.clear()
	_merge_us += Time.get_ticks_usec() - tm
	return [arrays, {}]

## One surface, positions + normals only, with LODs: the shape a sun shadow needs.
static func _shadow_mesh(acc: Dictionary) -> ArrayMesh:
	var c := _acc_commit(acc)
	var a: Array = c[0]
	for i in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		a[i] = null
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], c[1], null, "", COMPRESS)
	if (c[1] as Dictionary).is_empty():
		im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()

## Opaque, back-face culled, no vertex animation, no alpha cut-out: a default-material depth pass draws the same shadow.
static var _plain_cache := {}
static func _plain_caster(m: Material) -> bool:
	if m == null:
		return true
	if _plain_cache.has(m):
		return _plain_cache[m]
	var ok := false
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		ok = bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and bm.cull_mode == BaseMaterial3D.CULL_BACK \
			and bm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not bm.grow
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		var sc = (m as ShaderMaterial).get_shader_parameter("alpha_scissor")
		ok = not code.contains("cull_disabled") and not code.contains("cull_front") and not code.contains("VERTEX +=") \
			and not code.contains("VERTEX =") and not code.contains("ALPHA") and not (sc != null and float(sc) > 0.0)
	_plain_cache[m] = ok
	return ok

## Shadow twin for a multi-material static mesh outside the walk-in buildings (Lookdev building GLBs, big decor):
## the visible mesh stops casting and a single-surface twin casts instead. Shared per mesh resource.
static var _twin_cache := {}
func _shadow_twin(mi: MeshInstance3D) -> bool:
	var mesh := mi.mesh
	if mesh == null or mesh.get_surface_count() < 3 or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return false
	if mi.visibility_range_begin > 0.0:
		return false                                   # drawn by a PerfMultiMesh now
	if mi.get_script() != null or mi.skeleton != NodePath("") and mi.skin != null:
		return false
	if mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	for s in mesh.get_surface_count():
		if not _plain_caster(mi.get_active_material(s)):
			return false
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	if not _twin_cache.has(mesh):
		var acc := _acc_new()
		for s in mesh.get_surface_count():
			_acc_add(acc, mesh, s, Transform3D.IDENTITY)
		_twin_cache[mesh] = _shadow_mesh(acc)
	var tw := MeshInstance3D.new()
	tw.name = "PerfShadowTwin"
	tw.mesh = _twin_cache[mesh]
	tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	tw.lod_bias = SHADOW_LOD_BIAS
	tw.visibility_range_end = mi.visibility_range_end
	tw.visibility_range_end_margin = mi.visibility_range_end_margin
	mi.add_child(tw)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

func _mergeable(mi: MeshInstance3D, b: Node3D, fix: Node) -> bool:
	if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_script() != null:
		return false
	if mi.material_overlay != null or mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	if mi.skeleton != NodePath("") and mi.skin != null:
		return false
	for s in mi.mesh.get_surface_count():
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	if not _no_instance_uniforms(mi):
		return false
	var p: Node = mi
	while p and p != b:
		if p == fix or p.is_queued_for_deletion():
			return false
		if p != mi and p.get_script() != null and not (p is HouseRoom):
			return false                                   # doors, animated or scripted parts stay live
		p = p.get_parent()
	return p == b

## Per-instance shader values cannot be carried into a merged mesh: leave such pieces live.
static func _no_instance_uniforms(g: GeometryInstance3D) -> bool:
	var rid := g.get_instance()
	if not rid.is_valid():
		return true
	for u in RenderingServer.instance_geometry_get_shader_parameter_list(rid):
		var nm: StringName = (u as Dictionary).get("name", &"")
		var v = g.get_instance_shader_parameter(nm)
		if v != null and not _same(v, RenderingServer.instance_geometry_get_shader_parameter_default_value(rid, nm)):
			return false
	return true

static func _same(a, b) -> bool:
	if a is Color: a = Vector4(a.r, a.g, a.b, a.a)
	if b is Color: b = Vector4(b.r, b.g, b.b, b.a)
	if typeof(a) != typeof(b): return false
	return a == b

# ------------------------------------------------------------------ per tick
func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_body(delta)
	PerfSpans.add("world_perf", Time.get_ticks_usec() - t0)

func _process_body(delta: float) -> void:
	for site in _sites:
		if float(site.fade) != float(site.fade_to):
			_step_fade(site, delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	_update(false)

## Furniture is split once: pieces standing inside the footprint are the interior (culled when nobody can see in); anything
## outside it (casks, lanterns, awnings, signs on the street side) is exterior and is never touched.
func _split_fixtures(site: Dictionary) -> void:
	site.inner = []
	site.inner_geoms = []
	site.fade = 1.0
	site.fade_to = 1.0
	var b = site.b
	var fix: Node = b.get("fixtures_root")
	if fix == null:
		return
	for h in fix.get_children():
		if not (h is Node3D):
			continue
		if b.has_method("contains") and b.contains((h as Node3D).global_position, -0.3):
			site.inner.append(h)
			for g in (h as Node).find_children("*", "GeometryInstance3D", true, false):
				site.inner_geoms.append(g)
			if h is GeometryInstance3D:
				site.inner_geoms.append(h)

func _update(force: bool) -> void:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	for site in _sites:
		var b: Node3D = site.b
		if not is_instance_valid(b):
			continue
		var inside: bool = bool(b.get("inside"))
		# proxy whenever the player is outside this building; the live pieces when inside (cut-away, doors)
		var detail := inside or (site.proxies as Array).is_empty()
		if detail != bool(site.detail) or force:
			site.detail = detail
			for p in site.proxies:
				if is_instance_valid(p):
					(p as MeshInstance3D).visible = not detail
			for g in site.sources:
				if is_instance_valid(g):
					(g as GeometryInstance3D).visibility_range_begin = 0.0 if detail else 1.0e9
		if (site.inner as Array).is_empty():
			continue
		var shown: bool = float(site.fade_to) > 0.5
		var fp = _focus(cam)
		var show: bool = inside or fp == null or _sees_in(b, fp, FIXTURE_HIDE_R if shown else FIXTURE_SHOW_R) \
			or (cam != null and _over_footprint(b, cam.global_position, 6.0 if shown else 1.0))
		if show != shown or force:
			site.fade_to = 1.0 if show else 0.0
			if force:
				site.fade = site.fade_to
				_apply_fade(site)

## A camera that has swung into or over a building (narrow streets) sees its rooms: plan view, any height.
static func _over_footprint(b, pos: Vector3, grow: float) -> bool:
	var rooms = b.get("rooms")
	if not (rooms is Dictionary):
		return false
	var p: Vector3 = (b as Node3D).to_local(pos)
	for r in rooms.values():
		var h: float = HouseKit.half(r.size) + grow
		var c: Vector3 = r.position
		if absf(p.x - c.x) <= h and absf(p.z - c.z) <= h:
			return true
	return false

var focus_override = null          # tests: stand-in player position
## The local player's position (camera-independent); the camera's position only when there is no player (world-only tools).
func _focus(cam: Camera3D):
	if focus_override != null:
		return focus_override
	var im := get_tree().get_first_node_in_group("interiors")
	if im and im.has_method("local_player"):
		var me = im.local_player()
		if me is Node3D:
			return (me as Node3D).global_position
	return cam.global_position if cam else null

## Player (or camera) can look in: inside or at the footprint, or within `r` of a door / open archway and on its street side.
func _sees_in(b, cp: Vector3, r: float) -> bool:
	if b.has_method("contains") and b.contains(cp, 3.0):
		return true
	var c: Vector3 = (b as Node3D).global_position
	if b.has_method("centre_and_radius"):
		c = b.centre_and_radius()[0]
	var ents: Array = b.entrances_world() if b.has_method("entrances_world") else [b.door_out_world()]
	for e in ents:
		var ev: Vector3 = e
		if cp.distance_to(ev) > r:
			continue
		var out := Vector3(ev.x - c.x, 0, ev.z - c.z).normalized()
		if Vector3(cp.x - ev.x, 0, cp.z - ev.z).dot(out) > -1.0:      # in front of the opening (or beside it)
			return true
	return false

func _step_fade(site: Dictionary, delta: float) -> void:
	site.fade = move_toward(float(site.fade), float(site.fade_to), delta / FIXTURE_FADE)
	_apply_fade(site)

func _apply_fade(site: Dictionary) -> void:
	var f: float = site.fade
	for h in site.inner:
		if is_instance_valid(h):
			(h as Node3D).visible = f > 0.0
	for g in site.inner_geoms:
		if is_instance_valid(g) and not (g is GPUParticles3D or g is CPUParticles3D):
			(g as GeometryInstance3D).transparency = 1.0 - f
