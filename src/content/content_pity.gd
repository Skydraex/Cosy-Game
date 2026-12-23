class_name ContentPity
extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
const _CT = preload("res://src/content/content_tonics.gd")
## Local player's soft-pity meters and rare-find telemetry (SPEC v19.1).
## Active gathering time per family grows while the player earns XP in that skill (gaps longer than
## TUNING.activity_window_s don't count). ContentManager reports it to the host once a minute past
## pity_start_s; the host may then spawn a rare in the player's wider area (never in view).
## A rare-material find resets the meter and writes one telemetry row:
##   <perf_logs dir>/rare_finds_<stamp>.csv  unix_time,player,family,secs_since_last_find,active_gather_s,tonic,source
## (exported builds: next to the game like perf_*.csv; test/editor runs only with `-- --perf-log`).

static var active_s: Dictionary = {}      # family -> active gathering seconds since the last find
static var _last_xp: Dictionary = {}      # family -> ticks seconds of the last XP gain
static var _last_find: Dictionary = {}    # family -> unix seconds of the last find (session)
static var _session_start := 0.0
static var _file_path := ""
static var log_rows: Array = []           # last rows (tests read these)

static func family_for_skill(skill: String) -> String:
	for f in _CD.FAMILIES:
		if String(_CD.FAMILIES[f].skill) == skill:
			return f
	return ""

static func family_for_material(item_id: String) -> String:
	for f in _CD.FAMILIES:
		if String(_CD.FAMILIES[f].material) == item_id:
			return f
	return ""

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + _CT.clock_offset

## Events.xp_gained hook.
static func note_xp(skill: String) -> void:
	var fam := family_for_skill(skill)
	if fam == "":
		return
	var t := now()
	if _last_xp.has(fam):
		active_s[fam] = float(active_s.get(fam, 0.0)) + minf(t - float(_last_xp[fam]), float(_CD.TUNING.activity_window_s))
	_last_xp[fam] = t

static func note_find(family: String, source := "own") -> void:
	if family == "":
		return
	_CT.note_find(family)
	var unix := Time.get_unix_time_from_system() + _CT.clock_offset
	if _session_start == 0.0:
		_session_start = unix
	var since := unix - float(_last_find.get(family, _session_start))
	var row := [int(unix), String(GameState.profile.get("name", "")), family, int(since), int(active_s.get(family, 0.0)),
		1 if _CT.is_active(family) else 0, source]
	log_rows.append(row)
	if log_rows.size() > 64:
		log_rows.pop_front()
	_write(row)
	_last_find[family] = unix
	active_s[family] = 0.0

static func _write(row: Array) -> void:
	var args := OS.get_cmdline_user_args()
	if "--no-perf-log" in args or not (OS.has_feature("template") or "--perf-log" in args):
		return
	if _file_path == "":
		var dirs: Array = []
		if OS.has_feature("template"):
			dirs.append(OS.get_executable_path().get_base_dir().path_join("perf_logs"))
		dirs.append("user://perf_logs")
		for d in dirs:
			if DirAccess.make_dir_recursive_absolute(d) == OK:
				var p: String = d.path_join("rare_finds_%s.csv" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_"))
				var f := FileAccess.open(p, FileAccess.WRITE)
				if f:
					f.store_line("unix_time,player,family,secs_since_last_find,active_gather_s,tonic,source")
					f.close()
					_file_path = p
					break
		if _file_path == "":
			return
	var fa := FileAccess.open(_file_path, FileAccess.READ_WRITE)
	if fa:
		fa.seek_end()
		fa.store_line(",".join(row.map(func(v): return str(v).replace(",", " "))))
		fa.close()
