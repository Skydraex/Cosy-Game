class_name StartingKit
extends RefCounted
## What a brand-new character starts with. Called once by the character creator (and smoke test).

const KIT := [
	["axe", 1], ["pickaxe", 1], ["hoe", 1], ["watering_can", 1], ["fishing_rod", 1],
	["bug_net", 1], ["hammer", 1], ["seed_carrot", 15], ["seed_potato", 10], ["worm", 10],
]
const COINS := 200

static func give() -> void:
	Inventory.clear()
	for k in KIT:
		Inventory.add(k[0], k[1])
	Inventory.add_coins(COINS)
	Inventory.select(0)
