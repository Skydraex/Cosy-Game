extends RefCounted
## SPEC v17 (owner, 23 Dec): there are no in-game seasons and no day counter. Seasonal looks and seasonal events follow
## REAL-LIFE calendar dates (UTC), so everyone on every server shares them and nobody who joins "late" has missed anything.
## Content and look switches ask:   const SeasonCalendar = preload("res://src/events/season_calendar.gd")
##   SeasonCalendar.is_active("winter")       SeasonCalendar.active()  -> ["winter"]
##   SeasonCalendar.is_active("halloween", SeasonCalendar.date(2026, 10, 31))   (tests: pass a date dict)
## Also: date_label(unix) -> "23 Dec" for anything that records when something happened (never "Day N").
## Season content itself is not built yet; this only answers "is it on today?".

## id -> [start month, start day, end month, end day] inclusive. A window may wrap the new year (winter).
const WINDOWS := {
	"winter": [12, 1, 1, 6],             # Frostlight: snow, lights, the winter festival
	"spring_blossom": [3, 20, 4, 30],    # blossom season in the orchards
	"summer_festival": [6, 21, 7, 31],   # midsummer lanterns, long evenings
	"harvest_fair": [9, 15, 10, 15],     # pumpkins, the harvest fair
	"halloween": [10, 20, 11, 2],        # spooky week
}
const NAMES := {"winter": "Frostlight", "spring_blossom": "Blossom Season", "summer_festival": "Midsummer Festival",
	"harvest_fair": "Harvest Fair", "halloween": "Hallowed Eve"}
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Today's UTC date as {year, month, day}.
static func today() -> Dictionary:
	return Time.get_date_dict_from_system(true)

static func date(y: int, m: int, d: int) -> Dictionary:
	return {"year": y, "month": m, "day": d}

static func ids() -> Array:
	return WINDOWS.keys()

## True when `season_id` is on for `when` (default: today, UTC). Unknown ids are never active.
static func is_active(season_id: String, when: Dictionary = {}) -> bool:
	if not WINDOWS.has(season_id): return false
	var d := when if not when.is_empty() else today()
	var w: Array = WINDOWS[season_id]
	var x := int(d.month) * 100 + int(d.day)
	var a := int(w[0]) * 100 + int(w[1])
	var b := int(w[2]) * 100 + int(w[3])
	if a <= b: return x >= a and x <= b
	return x >= a or x <= b              # wraps the new year

## Every season on for `when` (default today).
static func active(when: Dictionary = {}) -> Array:
	return WINDOWS.keys().filter(func(id): return is_active(String(id), when))

static func display_name(season_id: String) -> String:
	return String(NAMES.get(season_id, season_id.capitalize()))

## "23 Dec" (local time) for a unix timestamp; "" for 0/unknown. Use for "caught on", "completed on", log rows.
static func date_label(unix: float) -> String:
	if unix <= 0.0: return ""
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + _tz_offset())
	return "%d %s" % [int(d.day), MONTHS[clampi(int(d.month) - 1, 0, 11)]]

## "23 Dec 14:05" for a unix timestamp.
static func date_time_label(unix: float) -> String:
	if unix <= 0.0: return ""
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + _tz_offset())
	return "%s %02d:%02d" % [date_label(unix), int(d.hour), int(d.minute)]

static func now() -> int:
	return int(Time.get_unix_time_from_system())

static func _tz_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60
