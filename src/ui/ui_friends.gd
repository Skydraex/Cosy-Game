class_name UiFriends
extends RefCounted
## Simple friends list (SPEC v12): character names, saved with the character in GameState.profile["friends"].
## Local and one-sided for now (no requests, no server); the Visiting Board lists these next to players on the server.

static func list() -> Array:
	if not (GameState.profile.get("friends", null) is Array): GameState.profile["friends"] = []
	return GameState.profile.friends

static func is_friend(who: String) -> bool:
	return who in list()

## Returns "" on success or a short reason.
static func add(who: String) -> String:
	who = who.strip_edges()
	if who == "": return "Type a name first."
	if who.length() > 20: return "That name is too long."
	if who == String(GameState.profile.get("name", "")): return "That's you!"
	if who in list(): return "%s is already your friend." % who
	list().append(who)
	list().sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
	return ""

static func remove(who: String) -> void:
	list().erase(who)

static func online_names() -> Array:
	var out := []
	var me := String(GameState.profile.get("name", ""))
	for id in Net.players:
		var n := String(Net.players[id].get("name", ""))
		if n != "" and n != me and not n in out: out.append(n)
	out.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
	return out
