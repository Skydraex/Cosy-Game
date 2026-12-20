class_name FarmPerms
extends RefCounted
## Co-op plot permissions (SPEC DESIGN v7 / v7.1) — pure data helpers; the host enforces them in Farm.
##
## plots[id].perms = {"<character name>": {flag: bool, ...}, "_default": {...}}
## Flags (v7.1 removed "storage": chests are personal, everyone has their own compartment):
##   farm      till / plant / water / harvest
##   place     put down own items, furniture, decor, soil
##   move      reposition existing objects
##   remove    pick objects up (goes to the owner's / placer's Returned box, never the remover's bag)
##   build     attach / remove house rooms (Housing calls Farm.can(pid, name, "build"))
##   stations  use workbench / stove / well on the plot

const FLAGS := ["farm", "place", "move", "remove", "build", "stations"]
const PRESET_ORDER := ["visitor", "helper", "friend", "coowner"]
const PRESETS := {
	"visitor": {"farm": false, "place": false, "move": false, "remove": false, "build": false, "stations": true},
	"helper":  {"farm": true,  "place": false, "move": false, "remove": false, "build": false, "stations": true},
	"friend":  {"farm": true,  "place": true,  "move": true,  "remove": false, "build": false, "stations": true},
	"coowner": {"farm": true,  "place": true,  "move": true,  "remove": true,  "build": true,  "stations": true},
}
const PRESET_NAMES := {"visitor": "Visitor", "helper": "Helper", "friend": "Friend", "coowner": "Co-owner"}
const FLAG_NAMES := {"farm": "farm", "place": "place", "move": "move", "remove": "remove", "build": "build", "stations": "use stations"}
const DEFAULT_PRESET := "helper"
const LOG_MAX := 200
const UNDO_WINDOW_MIN := 1440          # owner can restore removals/moves by others for one in-game day
const DEFAULT_SHARE := 0.5             # owner's share of helpers' harvests

static func preset(name: String) -> Dictionary:
	return PRESETS.get(name, PRESETS[DEFAULT_PRESET]).duplicate()

## A clean perms dict (all flags present, booleans).
static func normalize(d) -> Dictionary:
	var out := preset(DEFAULT_PRESET)
	if d is Dictionary:
		for f in FLAGS:
			if d.has(f): out[f] = bool(d[f])
	return out

## Which preset these flags match exactly ("" = custom).
static func preset_of(d: Dictionary) -> String:
	var n := normalize(d)
	for p in PRESET_ORDER:
		if PRESETS[p] == n: return p
	return ""

## "farm · place · move" style summary for banners/UI.
static func summary(d: Dictionary) -> String:
	var n := normalize(d)
	var parts := []
	for f in FLAGS:
		if n[f]: parts.append(FLAG_NAMES[f])
	return " · ".join(parts) if not parts.is_empty() else "look around"
