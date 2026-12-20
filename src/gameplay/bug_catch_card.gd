class_name BugCatchCard
extends CanvasLayer
## "You caught a Jewel Beetle!" pop-up with the item's 3D model spinning in a little window.
## Shown for uncommon+ bugs. Frees itself after a few seconds.

const RARITY_STARS := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4, "legendary": 5}
const RARITY_COLORS := {"common": Color("8fbf6a"), "uncommon": Color("5fa8d8"), "rare": Color("b07ad8"),
	"epic": Color("f2b33d"), "legendary": Color("ff8a5c")}

const CREAM := Color("fff7e8")
const WOOD := Color("9a6a43")
const INK := Color("4a3426")

static var _active: BugCatchCard = null

static func show_item(item_id: String, xp: int, skill: String, fallback_color := Color("9fae7a")) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	if _active and is_instance_valid(_active):
		_active.queue_free()
	var c := BugCatchCard.new()
	c._item_id = item_id
	c._xp = xp
	c._skill = skill
	c._fallback_color = fallback_color
	tree.root.add_child(c)
	_active = c

var _item_id := ""
var _xp := 0
var _skill := "bug_catching"
var _fallback_color := Color.WHITE
var _model: Node3D
var _card: PanelContainer

func _ready() -> void:
	layer = 61
	var it := ItemDB.get_item(_item_id)
	var font := GameplayAssets.ui_font()
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(22)
	sb.border_color = WOOD
	sb.set_border_width_all(4)
	sb.shadow_color = Color(0.24, 0.14, 0.06, 0.3)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	_card.add_theme_stylebox_override("panel", sb)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	_card.add_child(v)
	# 3D preview
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(260, 150)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(260, 150)
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.6, 0)
	light.light_energy = 1.3
	vp.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff1d6")
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	_model = Node3D.new()
	vp.add_child(_model)
	var m := GameplayAssets.instance(it.get("model", ""))
	if m == null:
		m = GameplayAssets.build_bug(_fallback_color, Color(1, 1, 1, 0.8))
	_model.add_child(m)
	# frame the model
	var bb := GameplayAssets.local_aabb(_model)
	var r := maxf(0.05, bb.size.length() * 0.5)
	m.position = -bb.get_center()
	cam.position = Vector3(0, r * 0.55, r * 3.4)
	cam.look_at(Vector3.ZERO)
	# texts
	var title := Label.new()
	title.text = "You caught a %s!" % it.get("name", _item_id)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", INK)
	if font: title.add_theme_font_override("font", font)
	v.add_child(title)
	var rarity: String = it.get("rarity", "common")
	var stars := Label.new()
	var n: int = RARITY_STARS.get(rarity, 1)
	stars.text = "★".repeat(n) + "☆".repeat(5 - n) + "   " + rarity.capitalize()
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.add_theme_font_size_override("font_size", 20)
	stars.add_theme_color_override("font_color", RARITY_COLORS.get(rarity, INK))
	if font: stars.add_theme_font_override("font", font)
	v.add_child(stars)
	var xp := Label.new()
	xp.text = "+%d %s XP" % [_xp, Skills.SKILLS.get(_skill, {}).get("name", _skill.capitalize())]
	xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp.add_theme_font_size_override("font_size", 17)
	xp.add_theme_color_override("font_color", Color(INK, 0.7))
	if font: xp.add_theme_font_override("font", font)
	v.add_child(xp)
	# animate in, hold, out
	await get_tree().process_frame
	_layout()
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.4, 0.4)
	_card.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)
	tw.chain().tween_interval(2.6)
	tw.chain().tween_property(_card, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(queue_free)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_card.position = Vector2((vs.x - _card.size.x) / 2.0, vs.y * 0.16)

func _process(delta: float) -> void:
	if _model:
		_model.rotation.y += delta * 1.4
		_model.rotation.z = sin(Time.get_ticks_msec() / 300.0) * 0.12
