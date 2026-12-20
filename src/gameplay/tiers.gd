class_name GameplayTiers
extends RefCounted
## Five tool tiers (SPEC DESIGN v2 §B). Tier N is usable (and craftable) at the skill level in TIERS.
## Other teams: use GameplayTiers.best_usable("hoe") / ("watering_can") instead of Inventory.best_tool
## so a tool the player isn't skilled enough for yet isn't used.

const TIERS := [
	{"tier": 1, "name": "Worn", "suffix": "", "level": 1, "color": Color("a58a6a")},
	{"tier": 2, "name": "Copper", "suffix": "_copper", "level": 3, "color": Color("e08a4a")},
	{"tier": 3, "name": "Iron", "suffix": "_iron", "level": 6, "color": Color("9fb0c8")},
	{"tier": 4, "name": "Gold", "suffix": "_gold", "level": 10, "color": Color("f2c94c")},
	{"tier": 5, "name": "Starsteel", "suffix": "_starsteel", "level": 15, "color": Color("9b8cff")},
]

## base item id -> [display noun, Inventory tool kind, skill]
const TOOLS := {
	"axe": ["Axe", "axe", "woodcutting"],
	"pickaxe": ["Pickaxe", "pickaxe", "mining"],
	"fishing_rod": ["Fishing Rod", "rod", "fishing"],
	"bug_net": ["Bug Net", "net", "bug_catching"],
	"watering_can": ["Watering Can", "watering_can", "farming"],
	"hoe": ["Hoe", "hoe", "farming"],
}
## tool kind (ItemDB "tool" field) -> base id
const KIND_BASE := {"axe": "axe", "pickaxe": "pickaxe", "rod": "fishing_rod", "net": "bug_net",
	"watering_can": "watering_can", "hoe": "hoe"}

static func info(tier: int) -> Dictionary:
	return TIERS[clampi(tier, 1, 5) - 1]

static func level_for(tier: int) -> int:
	return int(info(tier).level)

static func tool_id(base: String, tier: int) -> String:
	return base + String(info(tier).suffix)

## "Copper Axe" (tier 1 = plain "Axe").
static func tool_name(base: String, tier: int) -> String:
	var noun: String = TOOLS.get(base, [base.capitalize()])[0]
	return noun if tier <= 1 else "%s %s" % [info(tier).name, noun]

static func skill_for_kind(kind: String) -> String:
	var base: String = KIND_BASE.get(kind, kind)
	return TOOLS[base][2] if TOOLS.has(base) else ""

## Highest-tier tool of `kind` in the bag that the player is skilled enough to use. {} if none.
static func best_usable(kind: String) -> Dictionary:
	var skill := skill_for_kind(kind)
	var lvl := Skills.level(skill) if skill != "" else 99
	var best := {}
	for s in Inventory.slots:
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if it.get("tool", "") != kind: continue
		var t := int(it.get("tier", 1))
		if t > int(best.get("tier", 0)) and lvl >= level_for(t):
			best = it
	return best

static func usable_tier(kind: String) -> int:
	return int(best_usable(kind).get("tier", 0))

## Friendly requirement line, e.g. "Copper Axe (Woodcutting 3)".
static func requirement_text(kind: String, tier: int) -> String:
	var base: String = KIND_BASE.get(kind, kind)
	var skill := skill_for_kind(kind)
	return "%s (%s %d)" % [tool_name(base, tier), Skills.SKILLS.get(skill, {}).get("name", skill), level_for(tier)]
