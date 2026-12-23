extends "res://src/gameplay/node_rock.gd"
const _CD = preload("res://src/content/content_defs.gd")
const _CRL = preload("res://src/content/rare_look.gd")
## Rare vein (SPEC v19, mining family): Gameplay's rock with the rare dressing and the family's material in its loot.
## Cracks, chips, health bar and the shared harvest window are Gameplay's, unchanged.

var family := "mining"
var _aura: Node3D

func _build_visual() -> void:
	super()
	var f: Dictionary = _CD.FAMILIES[family]
	for c in visual.get_children():
		if c is Node3D and not (c is Light3D):
			_CRL.add_rim(c, Color(f.tint), 0.65)
	_aura = _CRL.add_aura(self, Color(f.glow), maxf(1.2, _top), maxf(0.8, _size))

func roll_loot() -> Dictionary:
	return _CRL.roll_with_material(self, family)

func set_state(new_state: int, instant := false, finisher_peer := 0) -> void:
	super(new_state, instant, finisher_peer)
	if _aura:
		_aura.visible = state == READY
