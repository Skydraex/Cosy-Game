class_name WildSpecies
extends RefCounted
## Tuning table for every critter. Hours are game hours (0..24); a range that wraps midnight is fine
## (e.g. [17.0, 9.0] = dusk until morning). "rain": what the species does in rain:
## "hide" (goes to shelter / leaves), "stay", "more" (comes out more, e.g. frogs).

const GROUND := {
	"rabbit": {
		"models": ["rabbit", "rabbit", "rabbit_grey", "rabbit_cream"], "scale": 1.3,
		"walk_gait": "hop", "run_gait": "hop", "hop_len": 0.38, "hop_time": 0.3, "hop_h": 0.12,
		"run_len": 1.35, "run_time": 0.3, "run_h": 0.34, "pause": [0.12, 0.5],
		"alert": 7.0, "flee": 3.2, "flee_run": 10.0, "flee_secs": [1.8, 3.0], "home_r": 9.0,
		"hours": [5.0, 21.5], "rain": "hide", "actions": {"graze": 4, "situp": 2, "groom": 1, "sniff": 2},
		"sound_flee": "thump", "sound_idle": "", "group": [1, 3],
	},
	"squirrel": {
		"models": ["squirrel"], "scale": 1.45,
		"walk_gait": "hop", "run_gait": "hop", "hop_len": 0.32, "hop_time": 0.2, "hop_h": 0.08,
		"run_len": 0.85, "run_time": 0.19, "run_h": 0.16, "pause": [0.05, 0.6],
		"alert": 6.0, "flee": 3.0, "flee_run": 9.0, "flee_secs": [1.5, 2.4], "home_r": 7.0,
		"hours": [6.0, 20.0], "rain": "hide", "actions": {"nibble": 4, "situp": 3, "sniff": 2, "tailflick": 2},
		"sound_flee": "squeak", "sound_idle": "squeak", "group": [1, 2],
	},
	"hedgehog": {
		"models": ["hedgehog"], "scale": 1.45,
		"walk_gait": "trot", "run_gait": "trot", "walk_speed": 0.32, "run_speed": 0.32, "stride": 0.07, "leg_amp": 0.7,
		"alert": 3.5, "flee": 2.6, "flee_run": 5.0, "flee_secs": [3.0, 4.5], "home_r": 6.0, "curls": true,
		"hours": [17.0, 9.5], "rain": "stay", "actions": {"sniff": 5, "graze": 3},
		"sound_flee": "squeak", "sound_idle": "", "group": [1, 1],
	},
	"fox": {
		"models": ["fox"], "scale": 1.15,
		"walk_gait": "trot", "run_gait": "trot", "walk_speed": 0.9, "run_speed": 5.5, "stride": 0.42, "leg_amp": 0.55,
		"alert": 11.0, "flee": 7.0, "flee_run": 14.0, "flee_secs": [3.0, 4.0], "home_r": 14.0,
		"hours": [17.0, 21.5], "hours2": [4.5, 7.0], "rain": "hide", "actions": {"sniff": 3, "sit": 3, "pounce": 2, "headtilt": 2},
		"sound_flee": "", "sound_idle": "fox_yip", "group": [1, 1],
	},
	"deer": {
		"models": ["deer"], "scale": 1.15,
		"walk_gait": "trot", "run_gait": "hop", "walk_speed": 0.75, "stride": 0.6, "leg_amp": 0.4,
		"run_len": 3.2, "run_time": 0.55, "run_h": 0.75, "pause": [0.3, 0.6],
		"alert": 15.0, "flee": 9.0, "flee_run": 18.0, "flee_secs": [3.5, 5.0], "home_r": 16.0,
		"hours": [5.0, 10.0], "hours2": [16.0, 20.5], "rain": "hide", "actions": {"graze": 6, "sniff": 2, "earflick": 2},
		"sound_flee": "deer_snort", "sound_idle": "", "group": [1, 2],
	},
}

const BIRDS := {
	"songbird": {"models": ["bird_robin", "bird_blue", "bird_yellow"], "scale": 1.6},
	"magpie": {"models": ["magpie"], "scale": 1.45},
	"owl": {"models": ["owl"], "scale": 1.55},
}

const WATER := {
	"duck": {"models": ["duck_male", "duck_female"], "scale": 1.35},
	"duckling": {"models": ["duckling"], "scale": 1.35},
	"frog": {"models": ["frog"], "scale": 1.7},
}

static func hour_in(h: float, r: Array) -> bool:
	var a: float = r[0]
	var b: float = r[1]
	if a <= b:
		return h >= a and h < b
	return h >= a or h < b

static func active(sp: Dictionary, h: float) -> bool:
	if hour_in(h, sp.hours):
		return true
	return sp.has("hours2") and hour_in(h, sp.hours2)
