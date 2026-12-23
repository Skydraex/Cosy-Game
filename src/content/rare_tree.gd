extends "res://src/gameplay/node_tree.gd"
const _CD = preload("res://src/content/content_defs.gd")
const _CRL = preload("res://src/content/rare_look.gd")
## Rare tree (SPEC v19, woodcutting family): Gameplay's tree with the rare dressing, the family's material in its
## loot, and a spot that moves after each respawn (ContentManager). Chopping feel, health bar and the shared
## harvest window are Gameplay's, unchanged.

var family := "woodcutting"
var _aura: Node3D

func _build_visual() -> void:
	super()
	var f: Dictionary = _CD.FAMILIES[family]
	if _model:
		_CRL.add_rim(_model, Color(f.tint), 0.5)
	_aura = _CRL.add_aura(self, Color(f.glow), _height * 0.8, 1.6)

func roll_loot() -> Dictionary:
	return _CRL.roll_with_material(self, family)

func set_state(new_state: int, instant := false, finisher_peer := 0) -> void:
	super(new_state, instant, finisher_peer)
	if _aura:
		_aura.visible = state == READY
