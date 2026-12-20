extends RefCounted
## Quest data for the Quests engine (src/quests/quest_db.gd loads this by path). Format = Quests team's schema.
## Source: res://src/story/data/quests.json (edit that, not this file).

const _S := preload("res://src/story/story.gd")

static func chapters() -> Array:
	return _S.main_chapters()

static func quests() -> Array:
	return _S.quests()

static func npc_names() -> Dictionary:
	var d = _S.quest_data().get("npc_names", {})
	return d if d is Dictionary else {}

## Hearthlight Ledger bundle groups (src/story/data/bundles.json), per character. See Story.bundle_* helpers.
static func bundle_groups() -> Array:
	return _S.bundle_groups()
