class_name LanternPairs
extends RefCounted
## "Lantern Pairs": the tavern's card-matching game (pure logic). Cards lie face down; on your turn flip two.
## A matching pair is yours and you go again; otherwise they turn back and the turn passes. Most pairs wins.

const FACES := ["carrot", "berry_pie", "hearth_lantern", "starlight_tea", "golden_scale", "star_sap", "pumpkin_soup", "seed_carrot",
	"copper_bar", "hammer", "starheart", "veggie_stew"]

var cards: Array = []          # face id per position
var taken: Array = []          # owner index per position, -1 = still on the table
var players: Array = []        # [{id, name, pairs, ai, wits}]
var turn := 0
var first := -1                # position of the first card flipped this turn
var second := -1               # second card of a pair that did not match (shown until clear_miss())
var seen: Dictionary = {}      # position -> face, cards that have been shown (what an attentive player could remember)
var rng := RandomNumberGenerator.new()

func _init(pairs := 8, seed_value := 0) -> void:
	if seed_value != 0: rng.seed = seed_value
	else: rng.randomize()
	var faces: Array = FACES.duplicate()
	# Fisher-Yates with our own rng so a seed gives the same deal
	for i in range(faces.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = faces[i]; faces[i] = faces[j]; faces[j] = t
	for i in mini(pairs, faces.size()):
		cards.append(faces[i]); cards.append(faces[i])
	for i in range(cards.size() - 1, 0, -1):
		var j2 := rng.randi_range(0, i)
		var t2 = cards[i]; cards[i] = cards[j2]; cards[j2] = t2
	for i in cards.size(): taken.append(-1)

func add_player(id: String, name: String, ai := true, wits := 0.6) -> void:
	players.append({"id": id, "name": name, "pairs": 0, "ai": ai, "wits": wits})

func current() -> Dictionary:
	return players[turn] if not players.is_empty() else {}

func left() -> int:
	return taken.count(-1)

func is_over() -> bool:
	return left() == 0

func can_flip(pos: int) -> bool:
	return pos >= 0 and pos < cards.size() and taken[pos] == -1 and pos != first and second == -1 and not is_over()

## Flip a card for the current player. Returns "first" | "match" | "miss" | "" (not allowed).
## After "miss" both cards stay face up until clear_miss() (so the UI can show them), then the turn passes.
func flip(pos: int) -> String:
	if not can_flip(pos): return ""
	seen[pos] = cards[pos]
	if first == -1:
		first = pos
		return "first"
	if cards[pos] == cards[first]:
		taken[pos] = turn
		taken[first] = turn
		seen.erase(pos); seen.erase(first)
		players[turn].pairs = int(players[turn].pairs) + 1
		first = -1
		return "match"
	second = pos
	return "miss"

func clear_miss() -> void:
	if second == -1: return
	first = -1
	second = -1
	turn = (turn + 1) % players.size()

func is_face_up(pos: int) -> bool:
	return taken[pos] != -1 or pos == first or pos == second

## Winner index, or -1 for a draw / not over.
func winner() -> int:
	if not is_over(): return -1
	var best := -1
	var bp := -1
	var tie := false
	for i in players.size():
		var p := int(players[i].pairs)
		if p > bp:
			bp = p; best = i; tie = false
		elif p == bp:
			tie = true
	return -1 if tie else best

## The card a villager flips next. It remembers each shown card with probability `wits`.
func ai_pick() -> int:
	var wits := float(current().get("wits", 0.6))
	var open: Array = []
	for i in cards.size():
		if taken[i] == -1 and i != first: open.append(i)
	if open.is_empty(): return -1
	if first != -1:
		for p in seen:
			if p != first and taken[p] == -1 and seen[p] == cards[first] and rng.randf() < wits: return p
	else:
		var by_face := {}
		for p in seen:
			if taken[p] != -1: continue
			if by_face.has(seen[p]) and rng.randf() < wits: return p
			by_face[seen[p]] = p
	# otherwise a card nobody has seen yet, if there is one
	var unseen: Array = open.filter(func(i): return not seen.has(i))
	var pool: Array = unseen if not unseen.is_empty() else open
	return pool[rng.randi_range(0, pool.size() - 1)]
