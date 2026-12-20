extends UiPanel
## The chef's pass in the Lantern Kitchen (DESIGN v13): learn cooking recipes for coins, gated by Cooking level and
## friendship with the chef. Starter and quest recipes are not sold here.

var _list: VBoxContainer
var _head: Label

func _init() -> void:
	super()
	title = "Lantern Kitchen"
	window_size = Vector2(820, 600)

func _build() -> void:
	_head = UiStyle.label("", 16, UiStyle.INK_SOFT)
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	win.body.add_child(_head)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.custom_minimum_size = Vector2(740, 430)
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(sc)
	_list = UiStyle.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)

func _chef() -> Array:
	var n := get_tree().get_first_node_in_group("interiors")
	if n and n.has_method("chef_info"): return n.chef_info()
	return ["", "the chef", 1]

func refresh() -> void:
	if _list == null: return
	var chef: Array = _chef()
	var lvl: int = chef[2]
	_head.text = "%s teaches a new dish when your Cooking and your friendship are ready. Cooking %d  ·  Friendship %d  ·  %s coins" % [
		String(chef[1]), Skills.level("cooking"), lvl, UiStyle.format_num(Inventory.coins)]
	UiStyle.clear(_list)
	var ids: Array = ToolWear.CHEF_RECIPES.keys()
	ids.sort_custom(func(a, b): return int(ToolWear.CHEF_RECIPES[a].level) < int(ToolWear.CHEF_RECIPES[b].level))
	for id in ids:
		var r: Dictionary = Recipes.get_recipe(id)
		if r.is_empty(): continue
		var d: Dictionary = ToolWear.CHEF_RECIPES[id]
		var block: String = ToolWear.chef_block(id, lvl)
		var card := UiStyle.card(10)
		var h := UiStyle.hbox(12)
		card.add_child(h)
		var ic := UiItemIcon.new(String(r.output.item))
		ic.custom_minimum_size = Vector2(56, 56)
		h.add_child(ic)
		var v := UiStyle.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiStyle.label(String(r.name), 20, UiStyle.INK, "bold"))
		var parts: Array = []
		for k in r.inputs: parts.append("%d %s" % [int(r.inputs[k]), ItemDB.display_name(k)])
		v.add_child(UiStyle.label("Needs " + ", ".join(parts), 15, UiStyle.INK_SOFT))
		var reqs := UiStyle.hbox(6)
		reqs.add_child(UiStyle.req_badge("Cooking %d" % int(d.level), Skills.level("cooking") >= int(d.level)))
		reqs.add_child(UiStyle.req_badge("Friendship %d" % int(d.friend), lvl >= int(d.friend)))
		v.add_child(reqs)
		h.add_child(v)
		if block == "Known":
			h.add_child(UiStyle.req_badge("Learned", true))
		else:
			h.add_child(UiStyle.label("%d coins" % int(d.price), 16, UiStyle.INK))
			var btn := UiStyle.button("Learn", "PrimaryButton", 120)
			btn.disabled = block != ""
			if block != "": btn.tooltip_text = block
			btn.pressed.connect(func():
				if ToolWear.learn_recipe(id, lvl):
					UiStyle.sfx("buy")
					Events.toast.emit("Learned to cook %s!" % String(r.name), "good")
					var n := get_tree().get_first_node_in_group("interiors")
					if n and n.has_signal("recipe_learned"): n.emit_signal("recipe_learned", id)
				refresh())
			h.add_child(btn)
		_list.add_child(card)
	var tip := UiStyle.label("Cook at either range behind the pass. Dishes you already know are in the Cooking list.", 15, UiStyle.INK_SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(tip)
