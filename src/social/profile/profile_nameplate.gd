extends RefCounted
## Title + name flair on another player's 3D nameplate (SPEC v22). Works on top of the Player team's "NameTag"
## Label3D without changing player.gd: tints the name, adds a smaller title line above it, a flair icon to its left
## and, for frame flairs, a plate behind it.

const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const ART := preload("res://src/social/profile/flair_art.gd")
const DEFAULT_COLOR := Color(1.0, 0.98, 0.92)
const DEFAULT_OUTLINE := Color(0.22, 0.16, 0.1, 0.85)

static func apply(player: Node, tag: Dictionary) -> void:
	var name_tag := player.get_node_or_null("NameTag") as Label3D
	if name_tag == null: return
	var fl := UNLOCKS.flair_look(String(tag.get("flair", "")))
	var plain: bool = fl.plain
	name_tag.modulate = DEFAULT_COLOR if plain else fl.color
	name_tag.outline_modulate = DEFAULT_OUTLINE if plain else Color(fl.outline, 0.9)
	# title line above the name
	var tid := String(tag.get("title", ""))
	var title := "" if tid == UNLOCKS.PLAIN_TITLE else UNLOCKS.title_text(tid)
	var tl := name_tag.get_node_or_null("ProfileTitle") as Label3D
	if title == "":
		if tl: tl.queue_free()
	else:
		if tl == null:
			tl = Label3D.new()
			tl.name = "ProfileTitle"
			tl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tl.font = name_tag.font
			tl.font_size = int(name_tag.font_size * 0.62)
			tl.outline_size = int(name_tag.outline_size * 0.7)
			tl.pixel_size = name_tag.pixel_size
			tl.position = Vector3(0, name_tag.font_size * name_tag.pixel_size * 0.78, 0)
			name_tag.add_child(tl)
		tl.text = "« %s »" % title if _has_glyph(name_tag.font, "«") else "~ %s ~" % title
		tl.modulate = Color(name_tag.modulate, 0.92).lerp(Color(1, 1, 1, 0.92), 0.35)
		tl.outline_modulate = name_tag.outline_modulate
	# flair icon left of the name
	var icon_tex := ART.icon(String(fl.get("icon", "")))
	var ic := name_tag.get_node_or_null("FlairIcon") as Sprite3D
	if icon_tex == null:
		if ic: ic.queue_free()
	else:
		if ic == null:
			ic = Sprite3D.new()
			ic.name = "FlairIcon"
			ic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			ic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			name_tag.add_child(ic)
		ic.texture = icon_tex
		var h := name_tag.font_size * name_tag.pixel_size
		ic.pixel_size = h * 0.95 / ART.SIZE
		ic.position = Vector3(-(_text_width(name_tag) * 0.5 + h * 0.62), h * 0.04, 0)
	# frame plate behind the name
	var plate := name_tag.get_node_or_null("FlairPlate") as Sprite3D
	if not fl.plate:
		if plate: plate.queue_free()
	else:
		if plate == null:
			plate = Sprite3D.new()
			plate.name = "FlairPlate"
			plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			plate.render_priority = -1
			name_tag.add_child(plate)
		plate.texture = ART.plate()
		plate.modulate = fl.color
		var w := _text_width(name_tag) + name_tag.font_size * name_tag.pixel_size * (2.2 if icon_tex else 0.9)
		plate.pixel_size = name_tag.font_size * name_tag.pixel_size * 1.5 / 64.0
		plate.scale = Vector3(maxf(1.0, w / (256.0 * plate.pixel_size)), 1, 1)
		plate.position = Vector3(-(name_tag.font_size * name_tag.pixel_size * 0.6 if icon_tex else 0.0), 0, -0.01)

static func _text_width(l: Label3D) -> float:
	var f: Font = l.font if l.font else ThemeDB.fallback_font
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size

static func _has_glyph(f: Font, ch: String) -> bool:
	if f == null: return false
	return f.has_char(ch.unicode_at(0))
