class_name Crafting
extends RefCounted
## Crafting / cooking for the local player. UI calls Crafting.craft(recipe_id) from the crafting panel.

## Items still needed for a recipe: {item: missing_qty}. Empty = have everything.
static func missing(recipe_id: String) -> Dictionary:
	var r := Recipes.get_recipe(recipe_id)
	var out := {}
	for item in r.get("inputs", {}):
		var need: int = r.inputs[item]
		var have := Inventory.count(item)
		if have < need:
			out[item] = need - have
	return out

static func level_ok(recipe_id: String) -> bool:
	var r := Recipes.get_recipe(recipe_id)
	return not r.is_empty() and Skills.level(r.skill) >= int(r.level) and Recipes.is_learned(recipe_id)

## "" or why it's locked: "Learned from a quest" / "Woodcutting 3".
static func lock_reason(recipe_id: String) -> String:
	var r := Recipes.get_recipe(recipe_id)
	if r.is_empty(): return "Unknown recipe"
	if not Recipes.is_learned(recipe_id):
		var tag := String(r.get("unlock", ""))   # v13 interiors hook
		if tag.begins_with("tooltier_"): return "Needs %s (Brann, at the smithy)" % ToolWear.MANUALS[int(tag.trim_prefix("tooltier_"))].name
		if tag == "chef": return "Taught by the chef in the Lantern Kitchen"
		return "Learned from a quest"
	if Skills.level(r.skill) < int(r.level):
		return "%s %d" % [Skills.SKILLS[r.skill].name, r.level]
	return ""

static func can_craft(recipe_id: String) -> bool:
	return level_ok(recipe_id) and missing(recipe_id).is_empty()

## How many times the recipe could be crafted right now.
static func max_crafts(recipe_id: String) -> int:
	var r := Recipes.get_recipe(recipe_id)
	if r.is_empty() or not level_ok(recipe_id):
		return 0
	var n := 999
	for item in r.inputs:
		n = mini(n, Inventory.count(item) / int(r.inputs[item]))
	return n

static func craft(recipe_id: String) -> bool:
	var r := Recipes.get_recipe(recipe_id)
	if r.is_empty():
		return false
	if not level_ok(recipe_id):
		Events.toast.emit("Locked: %s." % lock_reason(recipe_id), "warn")
		Sfx.play("fail")
		return false
	if not missing(recipe_id).is_empty():
		Events.toast.emit("You're missing some ingredients.", "warn")
		Sfx.play("fail")
		return false
	for item in r.inputs:
		Inventory.remove(item, int(r.inputs[item]))
	var out_item: String = r.output.item
	var out_qty: int = r.output.qty
	var left := Inventory.add(out_item, out_qty)
	if left > 0:
		# Bag full: undo so nothing is lost.
		if left < out_qty:
			Inventory.remove(out_item, out_qty - left)
		for item in r.inputs:
			Inventory.add(item, int(r.inputs[item]))
		Events.toast.emit("Make some room in your bag first.", "warn")
		return false
	if ToolWear.is_tool(out_item):
		ToolWear.reset(out_item)   # v13: a freshly made tool is in perfect condition
	Skills.add_xp(r.skill, int(r.xp))
	var cooking: bool = r.station == "cooking"
	Sfx.play("cook" if cooking else "craft")
	var label := ItemDB.display_name(out_item) + ("" if out_qty == 1 else " ×%d" % out_qty)
	Events.toast.emit(("Cooked %s!" if cooking else "Crafted %s!") % label, "good")
	_animate(float(r.get("time", 1.4)), out_item, out_qty)
	var res := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Main/WorldRoot/Resources")
	if res and res.has_signal("crafted"):
		res.emit_signal("crafted", recipe_id, out_item, out_qty)
	return true

static func _animate(secs: float, _item: String, _qty: int) -> void:
	var me := Net.local_player()
	if me == null:
		return
	if me.has_method("play_action"):
		me.play_action("Interact", secs)
	GameplayFx.burst(me.global_position + Vector3(0, 1.3, 0), "sparkle", Color("ffe9a8"), 8, 0.7)
