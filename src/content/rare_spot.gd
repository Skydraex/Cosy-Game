class_name ContentRareSpot
extends Node3D
const _CD = preload("res://src/content/content_defs.gd")
## Base for rare nodes that are not Gameplay ResourceNodes (bug swarm, creature). Same lifecycle as SPEC v5:
## READY -> GRACE (shared harvest window: everyone who hasn't harvested may take one share) -> GONE (moves + respawns).
## State changes come only from ContentManager (host-authoritative).

enum { READY, GRACE, GONE }
var node_id := ""
var family := ""
var state := READY
var harvested_by: Array = []
var _aura: Node3D

func setup(id: String, fam_id: String) -> void:
	node_id = id
	family = fam_id
	name = id

func fam() -> Dictionary:
	return _CD.FAMILIES[family]

func display_name() -> String:
	return String(fam().name)

func set_state(s: int, _instant := false) -> void:
	state = s
	visible = s != GONE
	if _aura:
		_aura.visible = s == READY
	_on_state()

func _on_state() -> void:
	pass

func roll_loot() -> Dictionary:
	var f := fam()
	return {"items": [[String(f.material), randi_range(int(f.mat_min), int(f.mat_max))]], "rares": [],
		"skill": String(f.skill), "xp": int(f.get("xp", 20))}

func can_take(peer: int) -> bool:
	return state == READY or (state == GRACE and not (peer in harvested_by))
