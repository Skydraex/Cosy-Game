extends Control
## Small world-anchored health bar over a gatherable node (DESIGN v14).
## Appears on a hit, flashes the removed chunk white and drains it, shows tick marks for the hits you still
## need with your tool, then fades a few seconds after the last hit. One bar per node; all bars live on one
## CanvasLayer. Purely a view: the health itself is host-authoritative (ResourceManager.apply_hit).
## No class_name on purpose (no class-cache dependency): `const NodeHealthBar := preload("res://src/gameplay/node_health_bar.gd")`
##   NodeHealthBar.show_for(node, height, frac, chunk, hint)

const W := 148.0
const H := 20.0
const LAYER_NAME := "NodeHealthBars"
const SELF_PATH := "res://src/gameplay/node_health_bar.gd"

static var _layer: CanvasLayer

var target: Node3D
var height := 2.0
var frac := 1.0            # health shown as fill (0..1)
var ghost := 1.0           # white "chunk just removed" edge, eases down to frac after a short hold
var chunk := 0.0           # fraction one hit of the local player's tool removes (0 = no ticks)
var hint := ""             # "Needs Copper Axe (Woodcutting 3)"
var _ghost_hold := 0.0
var _idle := 0.0
var _alpha := 0.0
var _punch := 0.0
var _shake := 0.0
var _t := 0.0
var _closing := false

static func layer() -> CanvasLayer:
	if _layer and is_instance_valid(_layer):
		return _layer
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	_layer = CanvasLayer.new()
	_layer.name = LAYER_NAME
	_layer.layer = 3
	tree.root.add_child(_layer)
	return _layer

## Shows (or updates) the bar of `node`. `new_frac` 0..1; `chunk_frac` = one hit of the local player's tool.
static func show_for(node: Node3D, bar_height: float, new_frac: float, chunk_frac := 0.0, hint_text := "") -> Control:
	if node == null or not node.is_inside_tree():
		return null
	var bar = node.get_meta("health_bar") if node.has_meta("health_bar") else null
	if bar == null or not is_instance_valid(bar) or bar._closing:
		var l := layer()
		if l == null:
			return null
		bar = (load(SELF_PATH) as Script).new()
		bar.target = node
		bar.frac = 1.0
		bar.ghost = 1.0
		l.add_child(bar)
		node.set_meta("health_bar", bar)
	bar.height = bar_height
	bar.set_health(new_frac, chunk_frac, hint_text)
	return bar

static func hide_for(node: Node3D, instant := false) -> void:
	if node and node.has_meta("health_bar"):
		var bar = node.get_meta("health_bar")
		if is_instance_valid(bar):
			bar.close(instant)
		node.remove_meta("health_bar")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H + 30.0)
	size = custom_minimum_size
	pivot_offset = Vector2(W / 2.0, H / 2.0)
	modulate.a = 0.0

func set_health(new_frac: float, chunk_frac: float, hint_text: String) -> void:
	new_frac = clampf(new_frac, 0.0, 1.0)
	if new_frac > frac + 0.001:        # healed / reset: no chunk animation
		ghost = new_frac
	elif new_frac < frac - 0.001:
		ghost = maxf(ghost, frac)
		_ghost_hold = float(GameplayNodeDefs.TUNING.bar_chunk_delay)
		_punch = 1.0
	frac = new_frac
	chunk = chunk_frac
	if hint_text != "" or new_frac < 1.0 or hint == "":
		hint = hint_text
	if hint_text != "":
		_shake = 1.0
	_idle = 0.0
	queue_redraw()

func close(instant := false) -> void:
	_closing = true
	if instant:
		queue_free()

func _process(delta: float) -> void:
	_t += delta
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	_idle += delta
	var hold := float(GameplayNodeDefs.TUNING.bar_hold_seconds)
	var fade := float(GameplayNodeDefs.TUNING.bar_fade_seconds)
	if frac <= 0.0:
		hold = 0.12                     # emptied: gone at once, the node is breaking
		fade = 0.15
	var want := 0.0 if (_closing or _idle > hold) else 1.0
	_alpha = move_toward(_alpha, want, delta / (0.12 if want > _alpha else fade))
	if _alpha <= 0.0 and want == 0.0:
		if target.has_meta("health_bar") and target.get_meta("health_bar") == self:
			target.remove_meta("health_bar")
		queue_free()
		return
	if _ghost_hold > 0.0:
		_ghost_hold -= delta
	elif ghost > frac:
		ghost = maxf(frac, ghost - delta * maxf(0.5, (ghost - frac) * 5.0))
	_punch = maxf(0.0, _punch - delta * 6.0)
	_shake = maxf(0.0, _shake - delta * 3.2)
	_place()
	queue_redraw()

func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		visible = false
		return
	var wp := target.global_position + Vector3(0, height, 0)
	var dist := cam.global_position.distance_to(wp)
	if cam.is_position_behind(wp) or dist > float(GameplayNodeDefs.TUNING.bar_max_distance):
		visible = false
		return
	visible = true
	var sp := cam.unproject_position(wp)
	var s := clampf(9.0 / maxf(dist, 1.0), 0.6, 1.15) * (1.0 + 0.10 * _punch * _punch)
	scale = Vector2(s, s)
	position = sp - Vector2(W / 2.0, H / 2.0) + Vector2(sin(_t * 46.0) * 5.0 * _shake, 0)
	modulate.a = _alpha * clampf((float(GameplayNodeDefs.TUNING.bar_max_distance) - dist) / 6.0, 0.0, 1.0)

static func fill_color(f: float) -> Color:
	if f > 0.5:
		return UiStyle.GOLD.lerp(UiStyle.LEAF, (f - 0.5) * 2.0)
	return UiStyle.BERRY.lerp(UiStyle.GOLD, f * 2.0)

func _sb(fill: Color, radius: int, border := Color.TRANSPARENT, bw := 0, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0:
		sb.shadow_color = UiStyle.SHADOW
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.5)
	return sb

func _draw() -> void:
	# plaque: cream body with a wood rim, like the HUD chips
	draw_style_box(_sb(UiStyle.CREAM, 10, UiStyle.WOOD_DARK, 2, 5), Rect2(0, 0, W, H))
	var inner := Rect2(5, 5, W - 10, H - 10)
	draw_style_box(_sb(Color(UiStyle.WOOD_DARK, 0.30), 5), inner)
	if ghost > 0.002:
		draw_style_box(_sb(Color(1, 1, 1, 0.95), 5), Rect2(inner.position, Vector2(maxf(6.0, inner.size.x * ghost), inner.size.y)))
	if frac > 0.002:
		var fr := Rect2(inner.position, Vector2(maxf(6.0, inner.size.x * frac), inner.size.y))
		draw_style_box(_sb(fill_color(frac), 5), fr)
		draw_style_box(_sb(Color(1, 1, 1, 0.32), 2), Rect2(fr.position + Vector2(3, 1.5), Vector2(maxf(2.0, fr.size.x - 6.0), 3.0)))
	# ticks: where the next hits with your tool will land
	if chunk > 0.02 and frac > 0.0:
		var k := 1
		while frac - chunk * k > 0.012 and k < 24:
			var x := inner.position.x + inner.size.x * (frac - chunk * k)
			draw_line(Vector2(x, inner.position.y + 1.0), Vector2(x, inner.end.y - 1.0), Color(UiStyle.WOOD_DARK, 0.55), 1.5, true)
			k += 1
	if hint != "":
		var f := UiStyle.font("bold")
		var fs := 14
		var tw := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := Rect2((W - tw) / 2.0 - 10.0, H + 5.0, tw + 20.0, 22.0)
		draw_style_box(_sb(UiStyle.BERRY, 9, UiStyle.BERRY_DARK, 2, 3), r)
		draw_string(f, Vector2(r.position.x + 10.0, r.position.y + 16.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
