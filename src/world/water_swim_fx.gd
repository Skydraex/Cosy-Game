class_name WaterSwimFx
extends Node3D
## Water VFX for one character (Water specialist): wake rings while moving through water, a splash burst on entry/exit.
## Make it with  WorldWater.attach_swim_fx(player) (returns this node; states are fx.DRY / fx.WADE / fx.SWIM)  (it becomes a child of the player and follows it by itself).
## Then, only when the state CHANGES (no per-frame calls needed):
##   fx.set_state(WaterSwimFx.DRY | WADE | SWIM, moving: bool)
##   fx.splash(strength 0..1)            # jumping in, climbing out, a rescue landing
## Everything is GPU particles pinned to the water surface in their shader, so the node can sit at the feet or the hips.

enum { DRY, WADE, SWIM }

const RING_SHADER := preload("res://src/world/shaders/water_ring.gdshader")
const RING_PROCESS := preload("res://src/world/shaders/water_ring_process.gdshader")

var water_y := Layout.WATER_Y
var _wake: GPUParticles3D
var _idle: GPUParticles3D
var _state := DRY
var _moving := false

func _ready() -> void:
	_wake = _ring_emitter(10, 2.0, 0.6, 3.2, 1.0)       # moving: a trail of widening rings = the wake
	_idle = _ring_emitter(3, 2.4, 0.5, 2.2, 0.55)        # still in the water: slow bobbing rings
	add_child(_wake)
	add_child(_idle)
	_apply()

func _ring_emitter(amount: int, life: float, s0: float, s1: float, strength: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-14, -6, -14), Vector3(28, 12, 28))
	var pm := ShaderMaterial.new()
	pm.shader = RING_PROCESS
	pm.set_shader_parameter("water_y", water_y)
	pm.set_shader_parameter("start_size", s0)
	pm.set_shader_parameter("end_size", s1)
	p.process_material = pm
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	var dm := ShaderMaterial.new()
	dm.shader = RING_SHADER
	dm.set_shader_parameter("strength", strength)
	dm.render_priority = -10          # after the water surface (-20), before other transparent things
	q.material = dm
	p.draw_pass_1 = q
	return p

## state: DRY / WADE / SWIM. moving: true while the character has speed. Call when either changes.
func set_state(state: int, moving: bool) -> void:
	if state == _state and moving == _moving:
		return
	_state = state
	_moving = moving
	_apply()

func _apply() -> void:
	if _wake == null:
		return
	var wet := _state != DRY
	_wake.emitting = wet and _moving
	_wake.amount_ratio = 1.0 if _state == SWIM else 0.6
	_idle.emitting = wet and not _moving

## A burst of droplets and two rings where the character is. strength 0..1 (0.4 stepping in, 1.0 jumping in).
func splash(strength: float = 1.0) -> void:
	load("res://src/world/world_water.gd").splash_at(self, Vector3(global_position.x, water_y, global_position.z), strength)
