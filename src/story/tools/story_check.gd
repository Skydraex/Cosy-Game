extends SceneTree

const _S := preload("res://src/story/story.gd")
const _DB := preload("res://src/story/story_db.gd")
## Headless sanity check for the Narrative loaders:
##   tools/godot.sh --headless --script=res://src/story/tools/story_check.gd

func _init() -> void:
	var ok := true
	var v := _S.villagers()
	print("[story_check] villagers: ", v.size())
	ok = ok and v.size() == 10
	var dbv := _DB.villagers()
	ok = ok and dbv.size() == 10 and dbv[0].talk.size() == 5
	print("[story_check] maple Dawnday sun: ", _S.schedule("maple", 1, "clear").size(), " entries; rain: ",
		_S.schedule("maple", 1, "rain").size(), "; restday: ", _S.schedule("maple", 7, "clear").size())
	print("[story_check] greeting: ", _S.greeting("barnaby", 6.0, "rain", 2))
	print("[story_check] gift: ", _S.gift_reaction("brann", "gold_bar"))
	print("[story_check] event line: ", _S.event_line("pip", "lost_pet"))
	var convs := _DB.conversations()
	print("[story_check] conversations (expanded): ", convs.size())
	ok = ok and convs.size() >= 40
	var q = load("res://src/story/quest_data.gd")
	var quests: Array = q.quests()
	var chapters: Array = q.chapters()
	print("[story_check] quests: ", quests.size(), " chapters: ", chapters.size())
	ok = ok and quests.size() > 50 and chapters.size() == 5
	print("[story_check] dialogues: ", _DB.dialogues().size(), " smalltalk: ", _DB.smalltalk().size())
	print("[story_check] notices ch1 rain: ", _S.notices(1, "rain", 1).size(), " letters: ", _S.letters().size())
	print("[story_check] flavour starfall: ", _S.event_flavour("starfall").get("name", "?"), " npc lines: ",
		_S.event_flavour("starfall").get("npc_lines", {}).size())
	print("[story_check] weekday name day 4: ", _S.weekday_name(4), " level(300): ", _S.friendship_level(300))
	print("[story_check] ", "OK" if ok else "FAILED")
	quit(0 if ok else 1)
