extends Node
## Local player's skill XP. Level curve: level n needs XP_BASE * n^1.6 cumulative-ish.

const SKILLS := {
	"woodcutting": {"name": "Woodcutting", "tool": "axe"},
	"mining":      {"name": "Mining",      "tool": "pickaxe"},
	"foraging":    {"name": "Foraging",    "tool": ""},
	"fishing":     {"name": "Fishing",     "tool": "rod"},
	"bug_catching":{"name": "Bug Catching","tool": "net"},
	"farming":     {"name": "Farming",     "tool": "hoe"},
	"building":    {"name": "Building",    "tool": "hammer"},
	"cooking":     {"name": "Cooking",     "tool": ""},
}
const MAX_LEVEL := 50
const XP_BASE := 60.0

var xp: Dictionary = {}

func _ready() -> void:
	reset()

func reset() -> void:
	for k in SKILLS: xp[k] = 0

func xp_for_level(level: int) -> int:
	# total XP needed to reach `level` (level 1 = 0)
	return int(XP_BASE * pow(level - 1, 1.6) * 3.0)

func level(skill: String) -> int:
	var x: int = xp.get(skill, 0)
	var l := 1
	while l < MAX_LEVEL and x >= xp_for_level(l + 1):
		l += 1
	return l

func progress(skill: String) -> float:
	var l := level(skill)
	if l >= MAX_LEVEL: return 1.0
	var a := xp_for_level(l)
	var b := xp_for_level(l + 1)
	return float(xp.get(skill, 0) - a) / float(b - a)

func add_xp(skill: String, amount: int) -> void:
	if not SKILLS.has(skill) or amount <= 0: return
	var before := level(skill)
	xp[skill] = xp.get(skill, 0) + amount
	Events.xp_gained.emit(skill, amount, xp[skill])
	var after := level(skill)
	if after > before:
		Events.level_up.emit(skill, after)
		Events.toast.emit("%s reached level %d!" % [SKILLS[skill].name, after], "level")

func to_dict() -> Dictionary:
	return xp.duplicate()

func from_dict(d: Dictionary) -> void:
	reset()
	for k in d:
		if SKILLS.has(k): xp[k] = int(d[k])
