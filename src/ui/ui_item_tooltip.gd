class_name UiItemTooltip
extends RefCounted
## Rich item tooltip content (name, category chip, description, sell value, food energy).

static func make(id: String, qty: int = 0, source: String = "bag") -> Control:
	var it := ItemDB.get_item(id)
	if it.is_empty(): return null
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.custom_minimum_size.x = 240
	v.add_theme_constant_override("separation", UiStyle.SP_1)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(UiStyle.ICON_LG, UiStyle.ICON_LG)
	head.add_child(ic)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(UiStyle.label(String(it.get("name", id)), UiStyle.HEADER, UiStyle.INK, "head"))
	var cat := String(it.get("category", ""))
	var chip := UiStyle.label(UiStyle.CATEGORY_NAMES.get(cat, cat.capitalize()), UiStyle.CAPTION, UiStyle.category_color(cat).darkened(0.4), "bold")
	hv.add_child(chip)
	head.add_child(hv)
	v.add_child(head)
	var desc := String(it.get("desc", ""))
	if desc != "":
		var d := UiStyle.label(desc, UiStyle.SMALL, UiStyle.INK_SOFT, "text")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 260
		v.add_child(d)
	var facts := PackedStringArray()
	if int(it.get("energy", 0)) > 0: facts.append("Restores %d energy" % int(it.energy))
	if int(it.get("tier", 0)) > 0 and cat == "tool":
		var tn := String(it.get("tier_name", ""))
		facts.append(("Tier %d • %s" % [int(it.tier), tn]) if tn != "" else "Tier %d" % int(it.tier))
	var sell := int(it.get("sell", 0))
	if sell > 0:
		facts.append("Sells for %d coins%s" % [sell, (" (x%d = %d)" % [qty, sell * qty]) if qty > 1 else ""])
	if facts.size() > 0:
		var f := UiStyle.label("  ·  ".join(facts), UiStyle.CAPTION, UiStyle.WOOD_DARK, "bold")
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.custom_minimum_size.x = 260
		v.add_child(f)
	# tool condition (v13 ToolWear): shown in every tooltip, the character screen's tool rack included
	if cat == "tool" and ToolWear.wears(id):
		var c := ToolWear.condition(id)
		var cl := UiStyle.label("Condition: %s (%d%%)" % [ToolWear.state_name(id), roundi(c * 100.0)], UiStyle.CAPTION,
			UiStyle.LEAF_DARK if c >= ToolWear.WORN else (UiStyle.GOLD_DARK if c >= ToolWear.BAD else UiStyle.BERRY_DARK), "bold")
		v.add_child(cl)
	var req := UiStyle.requirement(it)
	if not req.is_empty():
		v.add_child(UiStyle.req_badge(UiStyle.requirement_text(it), req.met))
	var bn := UiItemIcon.bundle_names(id)
	if UiItemIcon.bundle_needed(id):
		v.add_child(UiStyle.label("Needed for: " + (", ".join(bn) if bn.size() > 0 else "a bundle"), UiStyle.CAPTION, UiStyle.GOLD_DARK, "bold"))
	var hint := ""
	if source == "bag":
		hint = "Right-click for options"
	elif source == "tool":
		hint = "Click to put it in your hand"
	if hint != "":
		v.add_child(UiStyle.label(hint, UiStyle.CAPTION, Color(UiStyle.INK_SOFT, 0.85), "text"))
	return v
