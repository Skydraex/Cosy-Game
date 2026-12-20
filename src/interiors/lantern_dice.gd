class_name LanternDice
extends RefCounted
## "Lantern Dice": Hearthvale's tavern dice game (original push-your-luck rules, pure logic so it can be tested).
## On your turn roll two dice and add them to your turn pot ("the flame"). Roll again to grow it, or bank it.
##  - a single 1 is a GUST: the flame blows out, the pot is lost and the turn passes
##  - double 1 is LIGHTS OUT: the pot and everything you had banked are lost
## First to TARGET banked points wins. 2-4 players.

const TARGET := 50

var players: Array = []        # [{id, name, score, ai: bool, nerve: int}]
var turn := 0
var pot := 0
var last_roll := Vector2i.ZERO
var last_event := ""           # "" | "roll" | "gust" | "lights_out" | "bank" | "win"
var winner := -1
var rng := RandomNumberGenerator.new()

func _init(seed_value := 0) -> void:
	if seed_value != 0: rng.seed = seed_value
	else: rng.randomize()

func add_player(id: String, name: String, ai := true, nerve := 16) -> void:
	players.append({"id": id, "name": name, "score": 0, "ai": ai, "nerve": nerve})

func current() -> Dictionary:
	return players[turn] if not players.is_empty() else {}

func is_over() -> bool:
	return winner >= 0

## Roll for the current player. Returns the event.
func roll(forced := Vector2i.ZERO) -> String:
	if is_over() or players.is_empty(): return ""
	last_roll = forced if forced != Vector2i.ZERO else Vector2i(rng.randi_range(1, 6), rng.randi_range(1, 6))
	if last_roll.x == 1 and last_roll.y == 1:
		players[turn].score = 0
		pot = 0
		last_event = "lights_out"
		_next()
	elif last_roll.x == 1 or last_roll.y == 1:
		pot = 0
		last_event = "gust"
		_next()
	else:
		pot += last_roll.x + last_roll.y
		last_event = "roll"
	return last_event

## Bank the pot for the current player.
func bank() -> String:
	if is_over() or players.is_empty() or pot <= 0: return ""
	players[turn].score = int(players[turn].score) + pot
	pot = 0
	if int(players[turn].score) >= TARGET:
		winner = turn
		last_event = "win"
	else:
		last_event = "bank"
		_next()
	return last_event

func _next() -> void:
	turn = (turn + 1) % players.size()

## What a villager does on its turn: true = roll, false = bank.
func ai_wants_roll() -> bool:
	var p: Dictionary = current()
	if pot <= 0: return true
	var score := int(p.score)
	if score + pot >= TARGET: return false
	var best_other := 0
	for i in players.size():
		if i != turn: best_other = maxi(best_other, int(players[i].score))
	var nerve := int(p.get("nerve", 16))
	if best_other >= TARGET - 10: nerve += 8      # someone is about to win: push harder
	return pot < nerve
