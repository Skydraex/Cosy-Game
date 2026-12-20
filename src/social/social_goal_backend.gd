class_name SocialGoalBackend
extends RefCounted
## Interface for Community Goal aggregation (DESIGN v10). SocialCore only talks to this, so a future online
## backend (server-wide goals summed over every world) can replace SocialGoalsLocal without touching the board,
## the UI or the handshake. Implementations must be host-side and deterministic for a given state.
##
## Goal view dictionary (what the UI shows):
##   {id, def, title, desc, kind: "donate"|"activity", activity, accept: {items:[], categories:[]},
##    progress, target, ends (total game minute), top: [[name, amount], ...], reward: {...}, scope: "world"|"server"}

signal goal_completed(goal: Dictionary, contributors: Dictionary)   # contributors: {name: amount}

## Currently running goals.
func goals_view() -> Array:
	return []

## Recently finished goals, newest first: {def, title, done: bool, t, top}.
func history_view() -> Array:
	return []

## Can this item be donated to this goal?
func accepts_item(_goal_id: String, _item: String) -> bool:
	return false

## How much more the goal can take (a donation above this is handed back).
func remaining(_goal_id: String) -> int:
	return 0

## Credit `amount` to `who`. Returns the amount actually accepted (0 if the goal isn't running / is full).
func contribute(_who: String, _goal_id: String, _amount: int) -> int:
	return 0

## Credit an activity (fish_caught, crop_planted, ...) to every running goal that counts it. Returns accepted total.
func report_activity(_who: String, _activity: String, _amount: int) -> int:
	return 0

## Advance time: finish/expire/rotate goals.
func tick(_now: int) -> void:
	pass

## Permanent village unlocks earned by finished goals (decoration / upgrade ids).
func unlocked() -> Array:
	return []
