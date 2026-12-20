class_name UiSkillBadge
extends Control
## Round skill badge in the skill's colour with its tool icon (or the skill's initial).

var skill := "woodcutting":
	set(v):
		skill = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(56, 56)

func _draw() -> void:
	var col := UiStyle.skill_color(skill)
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	draw_circle(c + Vector2(0, s * 0.04), r - 1, col.darkened(0.35))
	draw_circle(c, r - 1, col)
	draw_circle(c, r - s * 0.08, col.lightened(0.18))
	var tex := UiItemIcon.icon_for(UiStyle.SKILL_ICON_ITEMS.get(skill, ""))
	if tex:
		var isz := s * 0.66
		draw_texture_rect(tex, Rect2(c - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false)
	else:
		var f := UiStyle.font("bold")
		var fs := int(s * 0.45)
		var t := String(Skills.SKILLS.get(skill, {}).get("name", skill)).left(1)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := c + Vector2(-w * 0.5, fs * 0.36)
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, col.darkened(0.45))
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
