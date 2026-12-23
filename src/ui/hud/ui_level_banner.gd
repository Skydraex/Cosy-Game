class_name UiLevelBanner
extends PanelContainer
## Level-up card (AD round 76): a small centred card in the HUD style. Skill badge, "Woodcutting  Level 5", a thin
## progress line that fills once, and a quiet sparkle around the badge. No ribbon, no sticker outlines, no confetti.
## Slides in, holds ~3 s, fades out and removes itself.

var skill := "woodcutting"
var level := 2
var _t := 0.0
var _badge: UiSkillBadge
var _bar: ProgressBar
const LIFE := 3.4

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.hud_card()
	sb.content_margin_left = UiStyle.SP_3
	sb.content_margin_right = UiStyle.SP_5
	sb.content_margin_top = UiStyle.SP_2
	sb.content_margin_bottom = UiStyle.SP_2
	add_theme_stylebox_override("panel", sb)
	var col := UiStyle.skill_color(skill)
	var h := UiStyle.hbox(UiStyle.SP_3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	_badge = UiSkillBadge.new()
	_badge.skill = skill
	_badge.custom_minimum_size = Vector2(UiStyle.ICON_LG + 4, UiStyle.ICON_LG + 4)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_badge)
	var v := UiStyle.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var kicker := UiStyle.label("LEVEL UP", UiStyle.CAPTION, col.darkened(0.35), "bold")
	kicker.name = "Kicker"
	v.add_child(kicker)
	var line := UiStyle.hbox(UiStyle.SP_2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	line.add_child(UiStyle.label(String(Skills.SKILLS.get(skill, {}).get("name", skill)), UiStyle.HEADER, UiStyle.INK, "head"))
	var lv := UiStyle.label("Level %d" % level, UiStyle.HEADER, col.darkened(0.3), "head")
	lv.name = "Level"
	line.add_child(lv)
	_bar = UiStyle.progress(col, 4)
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.custom_minimum_size.x = 200
	v.add_child(_bar)
	modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(_bar, "value", 1.0, 0.9).set_delay(0.15)

func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE - 0.5:
		modulate.a = clampf((LIFE - _t) / 0.5, 0.0, 1.0)
	queue_redraw()
	if _t > LIFE: queue_free()

## Quiet sparkle: four small four-point stars that twinkle around the badge for the first second.
func _draw() -> void:
	if _badge == null or _t > 1.4: return
	var c := _badge.position + _badge.size * 0.5 + Vector2(get_theme_stylebox("panel").get_margin(SIDE_LEFT), get_theme_stylebox("panel").get_margin(SIDE_TOP))
	var a := clampf(1.0 - _t / 1.4, 0.0, 1.0)
	for i in 4:
		var ang := TAU * i / 4.0 + 0.6 + _t * 0.8
		var p := c + Vector2(cos(ang), sin(ang)) * (26.0 + _t * 10.0)
		var r := 3.0 + 1.5 * sin(_t * 9.0 + i)
		var col := Color(UiStyle.GOLD, a)
		draw_line(p - Vector2(r, 0), p + Vector2(r, 0), col, 1.5, true)
		draw_line(p - Vector2(0, r), p + Vector2(0, r), col, 1.5, true)
