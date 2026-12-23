extends Control
## Node health bar v2 (Skill-feel, after DESIGN v14 and the owner's reference note): a small, slim pill in one soft colour,
## no numbers and no ticks. On each landed hit (it is driven by the host's apply_hit, so it moves on the same frame as the
## chips and the camera kick) it squashes and flashes a touch, the fill eases down over ~0.25 s and a pale ghost segment
## trails it. It fades in on the first hit and out ~1.5 s after the last. Near the end it goes quietly warm and breathes.
## A too-weak tool shows one small line of text under it ("Needs Copper Axe (Woodcutting 3)").
## Three placements for the Art Director to pick from (TUNING.bar_style): "node" (over the node), "strike" (smaller, at the
## strike point on the trunk/rock) and "player" (screen space, low under your character; one bar at a time).
## One bar per node; all bars live on one CanvasLayer. Purely a view: health is host-authoritative (ResourceManager.apply_hit),
## so co-op players see one shared value.
## No class_name on purpose (no class-cache dependency): `const NodeHealthBar := preload("res://src/gameplay/node_health_bar.gd")`
##   NodeHealthBar.show_for(node, height, frac, chunk, hint)

const LAYER_NAME := "NodeHealthBars"
const SELF_PATH := "res://src/gameplay/node_health_bar.gd"
const STYLES := {
	"node": {"w": 104.0, "h": 7.0},
	"strike": {"w": 72.0, "h": 5.0},
	"player": {"w": 120.0, "h": 7.0},
}
const FILL := Color("f2dca0")          # one soft warm cream-gold
const FILL_LOW := Color("f1b98e")      # "almost done": a quiet apricot
const GHOST := Color(1.0, 0.97, 0.90, 0.80)
const TRACK := Color(0.13, 0.085, 0.05, 0.55)
const RIM := Color("6b4527")           # AD r80: thin warm-brown rim so it reads on pale birch bark
const RIM_W := 1.5
const TEXT_SIZE := 13
const ICON_SIZE := 15.0
const HINT_GAP := 5.0

static var _layer: CanvasLayer
static var _front: Control             # "player" style: only the most recently hit bar is shown
static var style_override := ""        # tests / the lab force a variant

var target: Node3D
var height := 2.0
var frac := 1.0            # health (0..1), the value the fill eases to
var ghost := 1.0           # pale trailing segment, eases down to frac after a short hold
var shown := 1.0           # what the fill draws right now
var chunk := 0.0           # fraction one hit of the local player's tool removes (kept for callers; v2 draws no ticks)
var hint := ""             # "Needs Copper Axe (Woodcutting 3)"
var hint_icon := ""        # the tool's icon, drawn before the hint (AD r80)
var _icon_tex: Texture2D
var _icon_path := ""
var style := "node"
var _from := 1.0
var _drain_t := 1.0
var _ghost_from := 1.0
var _ghost_t := 1.0
var _ghost_hold := 0.0
var _idle := 0.0
var _alpha := 0.0
var _punch := 0.0
var _shake := 0.0
var _t := 0.0
var _closing := false
var _delay := 0.0          # P68: drain waits out the hit-stop
var _dip := 0.0            # px, downward knock (spring)
var _dip_v := 0.0
var _pop := 0.0            # 1 -> 0 over the final-hit pop
var _flakes: Array = []    # P68: the removed chunk breaks off and drops: {x0, x1, y, vy, vx, life, max, speck}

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

static func current_style() -> String:
	var s := style_override if style_override != "" else String(GameplayNodeDefs.TUNING.get("bar_style", "node"))
	return s if STYLES.has(s) else "node"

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
		bar.style = current_style()
		l.add_child(bar)
		node.set_meta("health_bar", bar)
	bar.height = bar_height
	bar.set_health(new_frac, chunk_frac, hint_text)
	_front = bar
	return bar

static func hide_for(node: Node3D, instant := false) -> void:
	if node and node.has_meta("health_bar"):
		var bar = node.get_meta("health_bar")
		if is_instance_valid(bar):
			bar.close(instant)
		node.remove_meta("health_bar")

static func ease_out_cubic(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

static func ease_in_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: Dictionary = STYLES[style]
	custom_minimum_size = Vector2(float(st.w), float(st.h) + HINT_GAP + TEXT_SIZE + 6.0)
	size = custom_minimum_size
	pivot_offset = Vector2(float(st.w) / 2.0, float(st.h) / 2.0)
	modulate.a = 0.0

func set_health(new_frac: float, chunk_frac: float, hint_text: String) -> void:
	new_frac = clampf(new_frac, 0.0, 1.0)
	if new_frac > frac + 0.001:        # healed / reset: no drain animation
		ghost = new_frac
		shown = new_frac
		_from = new_frac
		_drain_t = 1.0
		_ghost_t = 1.0
	elif new_frac < frac - 0.001:
		_from = shown
		_drain_t = 0.0
		_delay = float(GameplayNodeDefs.TUNING.get("bar_drain_delay", 0.0))
		_dip_v = float(GameplayNodeDefs.TUNING.get("bar_dip_px", 4.0)) * 28.0
		_spawn_flakes(new_frac, frac, new_frac <= 0.0)
		ghost = maxf(ghost, frac)
		_ghost_from = ghost
		_ghost_t = 0.0
		_ghost_hold = float(GameplayNodeDefs.TUNING.bar_chunk_delay)
		_punch = 1.0
	frac = new_frac
	chunk = chunk_frac
	if hint_text != "" or new_frac < 1.0 or hint == "":
		hint = hint_text
	if hint_text != "":
		_shake = 1.0
		_punch = maxf(_punch, 0.6)
	_idle = 0.0
	queue_redraw()

## P68: a sliver of the removed chunk breaks off and drops (plus a few specks); the final hit bursts the whole bar.
func _spawn_flakes(lo: float, hi: float, final: bool) -> void:
	var w := float(STYLES[style].w)
	_flakes.append({"x0": w * lo, "x1": w * hi, "y": 0.0, "vy": -40.0, "vx": 0.0, "life": 0.0, "max": 0.32, "speck": false})
	var n := 10 if final else 3
	for i in n:
		var x := lerpf(w * lo, w * hi, randf()) if not final else randf() * w
		var ang := randf_range(-PI * 0.9, -PI * 0.1)
		var sp := randf_range(40.0, 110.0) * (1.4 if final else 1.0)
		_flakes.append({"x0": x, "x1": x, "y": 0.0, "vy": sin(ang) * sp, "vx": cos(ang) * sp, "life": 0.0, "max": randf_range(0.22, 0.38), "speck": true})
	if final:
		_pop = 1.0

func close(instant := false) -> void:
	_closing = true
	if instant:
		queue_free()

func almost_done() -> bool:
	return frac > 0.0 and frac <= float(GameplayNodeDefs.TUNING.bar_almost_done)

func _process(delta: float) -> void:
	_t += delta
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	_idle += delta
	var tu: Dictionary = GameplayNodeDefs.TUNING
	var hold := float(tu.bar_hold_seconds)
	var fade := float(tu.bar_fade_seconds)
	if frac <= 0.0:
		hold = float(tu.get("bar_drain_delay", 0.0)) + float(tu.get("bar_pop_seconds", 0.24))   # emptied: pop, then go
		fade = 0.12
	var want := 0.0 if (_closing or _idle > hold) else 1.0
	_alpha = move_toward(_alpha, want, delta / (float(tu.bar_fade_in_seconds) if want > _alpha else fade))
	if _alpha <= 0.0 and want == 0.0:
		if target.has_meta("health_bar") and target.get_meta("health_bar") == self:
			target.remove_meta("health_bar")
		queue_free()
		return
	# fill: cubic ease-out from where it was to the new health
	var ddt := delta
	if _delay > 0.0:        # the hold uses up only its own share of the frame
		var used := minf(_delay, ddt)
		_delay -= used
		ddt -= used
	_drain_t = minf(1.0, _drain_t + ddt / maxf(0.01, float(tu.bar_drain_seconds)))
	shown = lerpf(_from, frac, ease_out_cubic(_drain_t))
	# ghost: holds, then eases after the fill
	if _ghost_hold > 0.0:
		_ghost_hold -= delta
	else:
		_ghost_t = minf(1.0, _ghost_t + delta / maxf(0.01, float(tu.bar_ghost_seconds)))
		ghost = maxf(frac, lerpf(_ghost_from, frac, ease_in_out(_ghost_t)))
	_punch = maxf(0.0, _punch - delta * 7.0)
	# dip: a stiff, well-damped spring (one small bounce)
	var steps := int(ceil(delta / (1.0 / 120.0)))      # small steps keep the spring stable at any frame time
	var sdt := delta / float(maxi(1, steps))
	for i in steps:
		_dip_v += (-_dip * 520.0 - _dip_v * 26.0) * sdt
		_dip += _dip_v * sdt
	_pop = maxf(0.0, _pop - delta / maxf(0.05, float(tu.get("bar_pop_seconds", 0.24))))
	for f in _flakes:
		f.life += delta
		f.vy += 420.0 * delta
		f.y += f.vy * delta
		f.x0 += f.vx * delta
		f.x1 += f.vx * delta
	_flakes = _flakes.filter(func(f) -> bool: return f.life < f.max)
	_shake = maxf(0.0, _shake - delta * 3.5)
	_place()
	queue_redraw()

func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		visible = false
		return
	var st: Dictionary = STYLES[style]
	var w := float(st.w)
	var h := float(st.h)
	var wp := target.global_position + Vector3(0, height, 0)
	if style == "strike":
		wp = target.global_position + Vector3(0, minf(height * 0.55, 1.3), 0)
	var sp := Vector2.ZERO
	var s := 1.0
	var dist := cam.global_position.distance_to(wp)
	if style == "player":
		var me: Node3D = Net.local_player()
		if _front != self or me == null:
			visible = false
			return
		var feet := me.global_position
		if cam.is_position_behind(feet):
			visible = false
			return
		sp = cam.unproject_position(feet) + Vector2(0, 34.0)
		var vp := get_viewport_rect().size
		sp.y = minf(sp.y, vp.y - 150.0)     # stays above the bottom HUD band (hotbar)
	else:
		if cam.is_position_behind(wp) or dist > float(GameplayNodeDefs.TUNING.bar_max_distance):
			visible = false
			return
		sp = cam.unproject_position(wp)
		s = clampf(9.0 / maxf(dist, 1.0), 0.75, 1.1)
	visible = true
	# squash on the hit: a touch wider and flatter, back within ~0.15 s
	var p := _punch * _punch
	var pop := sin(clampf(1.0 - _pop, 0.0, 1.0) * PI) * 0.22 if _pop > 0.0 else 0.0    # final hit: swell and let go
	scale = Vector2(s * (1.0 + 0.05 * p + pop), s * (1.0 - 0.28 * p + pop * 0.6))
	position = sp - Vector2(w / 2.0, h / 2.0) + Vector2(sin(_t * 46.0) * 3.0 * _shake, _dip)
	var far := 1.0 if style == "player" else clampf((float(GameplayNodeDefs.TUNING.bar_max_distance) - dist) / 6.0, 0.0, 1.0)
	modulate.a = _alpha * far

## The fill colour right now: one soft colour, warming quietly near the end, flashing toward white on a hit.
func fill_now() -> Color:
	var c := FILL
	if almost_done():
		c = FILL.lerp(FILL_LOW, 0.85)
		c.a = 0.86 + 0.14 * (0.5 + 0.5 * sin(_t * TAU * 0.9))    # slow, quiet breathing
	return c.lerp(Color(1, 1, 1, c.a), 0.55 * _punch)

func _pill(r: Rect2, c: Color) -> void:
	if r.size.x <= 0.5:
		return
	var rad := minf(r.size.y, r.size.x) / 2.0
	if r.size.x <= r.size.y:
		draw_circle(r.get_center(), rad, c, true, -1.0, true)
		return
	draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(r.size.x - rad * 2.0, r.size.y)), c, true)
	draw_circle(r.position + Vector2(rad, rad), rad, c, true, -1.0, true)
	draw_circle(Vector2(r.end.x - rad, r.position.y + rad), rad, c, true, -1.0, true)

func _draw() -> void:
	var st: Dictionary = STYLES[style]
	var w := float(st.w)
	var h := float(st.h)
	# soft drop shadow, rim, track
	_pill(Rect2(Vector2(0, 1.5), Vector2(w, h)), Color(0.10, 0.06, 0.03, 0.22))
	_pill(Rect2(Vector2(-RIM_W, -RIM_W), Vector2(w + RIM_W * 2.0, h + RIM_W * 2.0)), RIM)
	_pill(Rect2(Vector2.ZERO, Vector2(w, h)), TRACK)
	if ghost > shown + 0.002:
		_pill(Rect2(Vector2.ZERO, Vector2(w * ghost, h)), GHOST)
	if shown > 0.002:
		_pill(Rect2(Vector2.ZERO, Vector2(maxf(h, w * shown), h)), fill_now())
	if _pop > 0.0:      # final hit: the empty bar flashes warm-white as it swells
		_pill(Rect2(Vector2.ZERO, Vector2(w, h)), Color(1.0, 0.96, 0.86, 0.85 * _pop))
	for f in _flakes:
		var a: float = 1.0 - float(f.life) / float(f.max)
		if f.speck:
			draw_rect(Rect2(Vector2(f.x0 - 1.0, f.y + h * 0.5 - 1.0), Vector2(2.5, 2.5)), Color(FILL, a), true)
		else:
			_pill(Rect2(Vector2(f.x0, f.y), Vector2(maxf(h, f.x1 - f.x0), h)), Color(GHOST, 0.9 * a))
	if hint != "":
		var f := UiStyle.font("bold")
		var tw := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		if hint_icon != _icon_path:
			_icon_path = hint_icon
			_icon_tex = load(hint_icon) as Texture2D if hint_icon != "" and ResourceLoader.exists(hint_icon) else null
		var iw := ICON_SIZE + 4.0 if _icon_tex else 0.0
		var pos := Vector2((w - tw - iw) / 2.0 + iw, h + HINT_GAP + TEXT_SIZE)
		if _icon_tex:
			draw_texture_rect(_icon_tex, Rect2(Vector2(pos.x - iw, pos.y - TEXT_SIZE + 0.5), Vector2(ICON_SIZE, ICON_SIZE)), false)
		draw_string_outline(f, pos, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 4, Color(0.13, 0.08, 0.05, 0.85))
		draw_string(f, pos, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, UiStyle.CREAM)
