extends RefCounted
## TerrainCache (Performance, P32 boot regression): TerrainGen.generate() is pure GDScript over an 897x897 grid (map v31,
## 800 m) and runs every boot. Its result depends only on the World scripts (deterministic, seeded by Layout.SEED), so it is
## saved once and loaded on later boots.
##   gen = TerrainGen.new(); TerrainCache.generate(gen)      # instead of gen.generate()
## Key: MD5 of every src/world/*.gd source plus this file's VERSION. Any edit to World code builds a fresh cache. In an
## exported build the .gd sources can't be read; the baked copy in res://assets/perf_cache (tools/perf_bake.sh, made from
## the same sources at export) is used, and otherwise it falls back to generating and caching per build in user://.
## What is saved: every script variable of the TerrainGen except the noise objects (rebuilt identically by its _init).
## Off switch: `-- --no-terrain-cache`.

const VERSION := 1
const USER_DIR := "user://perf_cache"
const BAKE_DIR := "res://assets/perf_cache"
const FILE := "terrain_%s.bin"

static var last_ms := 0
static var last_source := ""

static func generate(gen: Object) -> void:
	var t0 := Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	if args.has("--no-terrain-cache"):
		gen.generate()
		last_source = "generated (cache off)"
		last_ms = Time.get_ticks_msec() - t0
		return
	var key := _key()
	var baking := args.has("--perf-bake")
	var user_path := "%s/%s" % [USER_DIR, FILE % key]
	var bake_path := "%s/%s" % [BAKE_DIR, FILE % key]
	for p in ([] if baking else [bake_path, user_path]):
		if _load(gen, p):
			last_source = p
			last_ms = Time.get_ticks_msec() - t0
			return
	gen.generate()
	var out := ProjectSettings.globalize_path(bake_path) if baking else user_path
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	_save(gen, out)
	_prune(out.get_base_dir(), out.get_file())
	last_source = "generated, saved " + out
	last_ms = Time.get_ticks_msec() - t0

static func _key() -> String:
	var parts := PackedStringArray([str(VERSION)])
	var d := DirAccess.open("res://src/world")
	var readable := false
	if d:
		var files := Array(d.get_files())
		files.sort()
		for f in files:
			if not String(f).ends_with(".gd"): continue
			var src := FileAccess.get_file_as_string("res://src/world/" + String(f))
			if src != "":
				readable = true
				parts.append(String(f) + ":" + src.md5_text())
	if not readable:                    # exported build: one key per build (baked file first, see header)
		parts.append("export:" + str(ProjectSettings.get_setting("application/config/version", "")) + ":" + str(Engine.get_version_info().hash))
	return "".join(parts).md5_text().left(16)

static func _vars(gen: Object) -> Array:
	var out := []
	for p in gen.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
		var v = gen.get(p.name)
		if v is Object: continue           # noise generators: rebuilt by TerrainGen._init
		out.append(String(p.name))
	return out

static func _save(gen: Object, path: String) -> void:
	var data := {}
	for n in _vars(gen):
		data[n] = gen.get(n)
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: return
	f.store_var(data, false)
	f.close()

static func _load(gen: Object, path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null: return false
	var data = f.get_var(false)
	f.close()
	if not (data is Dictionary): return false
	var names := _vars(gen)
	for n in names:
		if not (data as Dictionary).has(n): return false     # a variable was added since: rebuild
	for n in names:
		gen.set(n, data[n])
	return true

static func _prune(dir: String, keep: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if String(f).begins_with("terrain_") and String(f) != keep: d.remove(f)
