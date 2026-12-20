class_name QuestRewardChips
extends RefCounted
## Builds a row of soft reward chips (coins, items, XP, recipes, blueprints) for the journal + fanfare.
## Accepts a quest's normalised "rewards" dict or the "granted" dict from QuestManager (same shape).

static func build(r: Dictionary, mgr: QuestManager, big := false) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var isz := 34.0 if big else 28.0
	var fs := 18 if big else 16
	if int(r.get("coins", 0)) > 0:
		var ic := UiModeIcon.new()
		ic.kind = "coin"
		ic.ring = false
		ic.custom_minimum_size = Vector2(isz, isz)
		flow.add_child(_chip(ic, "+%s" % UiStyle.format_num(int(r.coins)), Color("fff1cc"), UiStyle.GOLD, fs))
	for id in r.get("items", {}):
		var q := int(r.items[id])
		if q <= 0 or not ItemDB.has(id): continue
		var ic := UiItemIcon.new(id)
		ic.custom_minimum_size = Vector2(isz, isz)
		ic.tooltip_text = ItemDB.display_name(id)
		flow.add_child(_chip(ic, "%s ×%d" % [ItemDB.display_name(id), q] if big else "×%d" % q, Color("fffbf2"), UiStyle.CREAM_3, fs, ItemDB.display_name(id)))
	for sk in r.get("xp", {}):
		if not Skills.SKILLS.has(sk): continue
		var b := UiSkillBadge.new()
		b.skill = sk
		b.custom_minimum_size = Vector2(isz, isz)
		flow.add_child(_chip(b, "+%d %s XP" % [int(r.xp[sk]), Skills.SKILLS[sk].name], Color("f3f8ec"), UiStyle.skill_color(sk).lightened(0.4), fs))
	for rid in r.get("recipes", []):
		var out := String(Recipes.get_recipe(rid).get("output", {}).get("item", rid))
		var ic := UiItemIcon.new(out)
		ic.custom_minimum_size = Vector2(isz, isz)
		var nm: String = mgr.recipe_name(rid) if mgr else String(rid)
		flow.add_child(_chip(ic, "Recipe: %s" % nm, Color("fdf0ff"), UiStyle.PLUM.lightened(0.4), fs))
	for bp in r.get("blueprints", []):
		var ic := UiItemIcon.new(bp)
		ic.custom_minimum_size = Vector2(isz, isz)
		var nm: String = mgr.blueprint_name(bp) if mgr else String(bp)
		flow.add_child(_chip(ic, "Blueprint: %s" % nm, Color("eef7fd"), UiStyle.SKY.lightened(0.35), fs))
	var tk := int(r.get("tokens", r.get("hearth_tokens", 0)))
	if tk > 0:
		var h := QuestCheck.new("ember", isz * 0.85)
		flow.add_child(_chip(h, "+%d Hearth Tokens" % tk if big else "+%d" % tk, Color("fff4e0"), UiStyle.GOLD.lightened(0.2), fs, "Hearth Tokens"))
	var title := String(r.get("title", ""))
	if title != "":
		var h := QuestCheck.new("star", isz * 0.8)
		flow.add_child(_chip(h, "Title: %s" % title, Color("fdf0ff"), UiStyle.PLUM.lightened(0.4), fs))
	for n in r.get("friendship", {}):
		if int(r.friendship[n]) <= 0: continue
		var h := QuestCheck.new("heart", isz * 0.8)
		var nm: String = mgr.npc_name(n) if mgr else String(n).capitalize()
		flow.add_child(_chip(h, "%s +%d" % [nm, int(r.friendship[n])], Color("fff0f0"), UiStyle.BERRY.lightened(0.45), fs, "Friendship"))
	return flow

static func _chip(icon: Control, text: String, bg: Color, border: Color, fs: int, tip := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = tip
	var sb := UiStyle.box(bg, 14, border, 2, 0, 6)
	sb.content_margin_left = 8
	sb.content_margin_right = 12
	p.add_theme_stylebox_override("panel", sb)
	var h := UiStyle.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var l := UiStyle.label(text, fs, UiStyle.INK, "body")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	p.add_child(h)
	return p
