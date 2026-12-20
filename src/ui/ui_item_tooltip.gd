class_name UiItemTooltip
extends RefCounted
## Rich item tooltip content (name, category chip, description, sell value, food energy).

static func make(id: String, qty: int = 0, source: String = "bag") -> Control:
	var it := ItemDB.get_item(id)
	if it.is_empty(): return null
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.custom_minimum_size.x = 240
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(44, 44)
	head.add_child(ic)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.add_child(UiStyle.label(String(it.get("name", id)), 21, UiStyle.INK, "head"))
	var cat := String(it.get("category", ""))
	var chip := UiStyle.label(UiStyle.CATEGORY_NAMES.get(cat, cat.capitalize()), 14, UiStyle.category_color(cat).darkened(0.35), "bold")
	hv.add_child(chip)
	head.add_child(hv)
	v.add_child(head)
	var desc := String(it.get("desc", ""))
	if desc != "":
		var d := UiStyle.label(desc, 16, UiStyle.INK_SOFT, "text")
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
		var f := UiStyle.label("  •  ".join(facts), 15, UiStyle.WOOD, "bold")
		v.add_child(f)
	var req := UiStyle.requirement(it)
	if not req.is_empty():
		v.add_child(UiStyle.req_badge(UiStyle.requirement_text(it), req.met))
	var bn := UiItemIcon.bundle_names(id)
	if UiItemIcon.bundle_needed(id):
		v.add_child(UiStyle.label("Needed for: " + (", ".join(bn) if bn.size() > 0 else "a bundle"), 15, UiStyle.GOLD_DARK, "bold"))
	var hint := ""
	if source == "bag":
		if cat == "food": hint = "Right-click to eat"
		elif cat in ["furniture", "building", "decor", "soil"]: hint = "Right-click to place"
		elif cat in ["tool", "seed"]: hint = "Right-click to equip"
	if hint != "":
		v.add_child(UiStyle.label(hint, 14, Color(UiStyle.INK_SOFT, 0.8), "text"))
	return v
