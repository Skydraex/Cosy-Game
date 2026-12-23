extends RefCounted
## Who-has-which-profile registry (SPEC v22). In host/join co-op the HOST keeps one of these in memory; a future
## dedicated server or online backend implements the same four calls and stores cards durably.
##   put(name, card) -> tag      (card already sanitised + moderated by the caller)
##   card(name) -> Dictionary    ({} = unknown)
##   tags() -> {name: tag}       (compact nameplate data for everyone in the session)
##   remove(name)
## Moderation hooks a server would add: run TextFilter (or a stronger service) in put() and on each published photo
## before it is served; reports land in report() (local queue today, see profile_manager.gd).

const STORE := preload("res://src/social/profile/profile_store.gd")

var _cards: Dictionary = {}

func put(name: String, card: Dictionary) -> Dictionary:
	_cards[name] = card
	return STORE.tag_of(card)

func card(name: String) -> Dictionary:
	return _cards.get(name, {})

func has(name: String) -> bool:
	return _cards.has(name)

func remove(name: String) -> void:
	_cards.erase(name)

func tags() -> Dictionary:
	var out := {}
	for n in _cards: out[n] = STORE.tag_of(_cards[n])
	return out

func names() -> Array:
	return _cards.keys()
