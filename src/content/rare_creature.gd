extends "res://src/content/rare_spot.gd"
const _CRL = preload("res://src/content/rare_look.gd")
## Moonhare (SPEC v19 hunting family) — PENDING: hunting is not built yet. Data, spawn slots, compass tracking and
## the SPEC v21 leniency hook (ContentManager.report_shot) exist; the family is disabled in ContentDefs until a
## hunting weapon ships. The creature idles in place with the rare glow.

var _model: Node3D
var _t := 0.0

func _ready() -> void:
	add_to_group("rare_node")
	var f := fam()
	_model = GameplayAssets.instance(String(f.get("model", "")))
	if _model:
		add_child(_model)
		_CRL.add_rim(_model, Color(f.tint), 0.7)
	_aura = _CRL.add_aura(self, Color(f.glow), 0.8, 0.6, 0.6)

func _process(delta: float) -> void:
	if state != READY or _model == null:
		return
	_t += delta
	_model.position.y = maxf(0.0, sin(_t * 3.0)) * 0.05
