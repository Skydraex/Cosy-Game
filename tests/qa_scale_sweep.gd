extends "res://tests/qa_sweep_base.gd"
## QA sweep 4: world-space size of every gatherable node type, bug, pet, NPC, fishing pool and prop category against the
## player (owner v0.2.2 P64: giant bugs, nodes and rocks; P59 dog taller than the player; P67 pools covering the lake).
##   tools/godot.sh --headless res://tests/qa_scale_sweep.tscn      (or qa_sweep_all.tscn)
## Heights are the top of the visible model above its base (world AABB of the visible meshes, at spawn). Bugs use their
## longest side. Fishing pools use their radius on the water. Each category has an expected band relative to a 1.7 m
## player (team/STYLE_GUIDE + P64/P67 targets); categories whose median, or individual pieces, fall outside are findings.

## category -> [min m, max m, measure, owner, note]. measure: "h" height, "long" longest side, "r" horizontal radius.
const BANDS := {
	"rock_node": [0.45, 0.95, "h", "content", "P64: knee to hip at most"],
	"tree_node": [6.0, 24.0, "h", "content", "choppable trees (owner P64: trees are fine)"],
	"forage_node": [0.12, 1.1, "h", "content", "berries, fibergrass, wildflowers, herbs, mushrooms"],
	"other_node": [0.1, 2.5, "h", "content", ""],
	"bug": [0.03, 0.2, "long", "content", "P64 + AD r83: storybook 1.5x real-insect scale (node_scale.gd BUG_SIZE x BUG_STORYBOOK)"],
	"pet": [0.3, 0.7, "h", "systems", "P59: corgi/shiba 0.35-0.45 m at the shoulder"],
	"npc_adult": [1.45, 2.05, "h", "systems", ""],
	"npc_child": [0.95, 1.45, "h", "systems", ""],
	"fishing_pool": [1.0, 2.8, "r", "content", "P67: 1.5-2.5 m rings (Fishing team)"],
	"bench": [0.4, 1.3, "h", "props", "backless benches 0.45 m"], "chair": [0.75, 1.25, "h", "props", ""], "stool": [0.4, 0.85, "h", "props", ""],
	"table": [0.65, 1.1, "h", "props", ""], "barrel": [0.7, 1.3, "h", "props", ""], "crate": [0.3, 1.6, "h", "props", "stacks up to 1.6 m"],
	"lamp": [0.3, 4.6, "h", "props", "lamp posts 2.4-4 m, table lamps 0.3-0.7 m"], "sign": [0.5, 3.0, "h", "props", ""],
	"planter": [0.25, 1.6, "h", "props", "with its plants"], "fence": [0.5, 1.6, "h", "props", ""],
	"door": [1.9, 2.8, "h", "props", ""], "bed": [0.4, 1.5, "h", "housing", ""], "well": [1.2, 4.0, "h", "props", ""],
	"basket": [0.15, 0.7, "h", "props", ""], "pot": [0.1, 1.0, "h", "props", ""], "cart": [0.8, 2.2, "h", "props", ""],
	"boulder": [0.3, 3.0, "h", "world", "scenery boulders; P64: rocks look too big"],
	"rock": [0.2, 2.5, "h", "world", "scenery rocks"],
	"bush": [0.3, 2.2, "h", "world", ""],
	"scenery_tree": [5.0, 26.0, "h", "lookdev", ""],
}

var player_h := 1.7

func _init() -> void:
	sweep_name = "scale"

func sweep() -> void:
	var t0 := Time.get_ticks_msec()
	if player:
		var pb := world_aabb(player)
		if pb.size.y > 1.0 and pb.size.y < 2.5: player_h = pb.size.y
	stats["player_height"] = snappedf(player_h, 0.01)
	var cats := {}       # cat -> [[value, path, pos, label]]
	for o in objects():
		var cat_label := _category(o)
		if cat_label.is_empty(): continue
		var cat: String = cat_label[0]
		var bb: AABB = o.aabb
		if absf(bb.get_center().x) > 440.0 or absf(bb.get_center().z) > 440.0: continue
		var band: Array = BANDS[cat]
		var v := 0.0
		match String(band[2]):
			"h": v = bb.size.y
			"long": v = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
			"r": v = maxf(bb.size.x, bb.size.z) * 0.5
		if cat == "pet" or cat.begins_with("npc"):
			v = bb.end.y - (o.node as Node3D).global_position.y if o.node is Node3D else bb.size.y
		if v <= 0.001: continue
		if not cats.has(cat): cats[cat] = []
		cats[cat].append([v, o.path, Vector3(bb.get_center().x, bb.position.y, bb.get_center().z), cat_label[1]])
	# World MultiMesh boulders and bushes (every 4th instance)
	for pair in mm_nodes():
		var tag: String = pair[1]
		if not (tag in ["boulder", "rock", "stone", "bush"]): continue
		var mmi: MultiMeshInstance3D = pair[0]
		var i := 0
		while i < mmi.multimesh.instance_count:
			var o := mm_object(mmi, tag, i)
			var bb: AABB = o.aabb
			i += 4
			if absf(bb.get_center().x) > 440.0 or absf(bb.get_center().z) > 440.0: continue
			var cat := "bush" if tag == "bush" else "boulder"
			if not cats.has(cat): cats[cat] = []
			cats[cat].append([bb.size.y, o.path, Vector3(bb.get_center().x, bb.position.y, bb.get_center().z), String(mmi.multimesh.mesh.resource_name) if String(mmi.multimesh.mesh.resource_name) != "" else tag])
	# bugs only exist near the player at some times of day: spawn one of every species far from everything and measure its model
	var bug_script = load("res://src/gameplay/bug_critter.gd")
	var spawner: Node = null
	for n in get_tree().root.find_children("*", "Node", true, false):
		if script_name(n) == "bug_spawner.gd":
			spawner = n
			break
	if bug_script and bug_script.get_script_constant_map().has("SPECIES"):
		for sp in bug_script.get_script_constant_map()["SPECIES"]:
			var b: Node3D = bug_script.new()
			b.set("species", sp)
			b.set("spawner", spawner)
			b.set("home", Vector3(0, 300, 0))
			add_child(b)
			b.global_position = Vector3(0, 300, 0)
			await get_tree().process_frame
			var model = b.get("_model")
			var bb := world_aabb(model if model is Node3D else b)
			if not cats.has("bug"): cats["bug"] = []
			cats["bug"].append([maxf(bb.size.x, maxf(bb.size.y, bb.size.z)), "BugCritter.new(%s) (model only, no glint)" % sp, Vector3.ZERO, String(sp)])
			b.queue_free()
	# villagers inside buildings and their pets are hidden at spawn: measure their meshes whatever their visibility
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		var scr := script_name(n)
		if scr != "npc_villager.gd" and scr != "npc_pet.gd": continue
		var bb := _aabb_any(n)
		if bb.size.y < 0.05: continue
		var h := bb.end.y - (n as Node3D).global_position.y
		var cat := "pet" if scr == "npc_pet.gd" else ("npc_child" if h < 1.4 else "npc_adult")
		if not cats.has(cat): cats[cat] = []
		var dup := false
		for e in cats[cat]:
			if e[1] == short_path(n): dup = true
		if not dup: cats[cat].append([h, short_path(n), (n as Node3D).global_position, String(n.name)])
	# fishing pools are not interactables/objects of their own in every build: look for them by name
	var fishing := get_tree().root.get_node_or_null("Main/WorldRoot/Fishing")
	if fishing:
		for n in fishing.find_children("*", "Node3D", true, false):
			var nm := String(n.name).to_lower()
			if ("pool" in nm or "bubble" in nm) and not ("ui" in nm) and (n as Node3D).is_visible_in_tree():
				var bb := world_aabb(n)
				if bb.size.x < 0.05: continue
				if not cats.has("fishing_pool"): cats["fishing_pool"] = []
				cats["fishing_pool"].append([maxf(bb.size.x, bb.size.z) * 0.5, short_path(n), bb.get_center(), String(n.name)])
	var table := {}
	for cat in cats:
		var vals: Array = cats[cat]
		vals.sort_custom(func(a, b): return a[0] < b[0])
		var band: Array = BANDS[cat]
		var med: float = vals[vals.size() / 2][0]
		var labels := {}
		for e in vals: labels[e[3]] = int(labels.get(e[3], 0)) + 1
		table[cat] = {"n": vals.size(), "min": snappedf(vals[0][0], 0.01), "median": snappedf(med, 0.01), "max": snappedf(vals[vals.size() - 1][0], 0.01),
			"band": [band[0], band[1]], "measure": band[2], "vs_player_median": snappedf(med / player_h, 0.01), "types": labels, "note": band[4]}
		var lo: float = band[0]
		var hi: float = band[1]
		if med < lo or med > hi:
			add("S1" if (med > hi * 1.5 or med < lo * 0.6) else "S2", "scale_category", "category:" + cat, vals[vals.size() / 2][2], band[3],
				"%s median %s %.2f m (%.2fx the player) is outside %.2f-%.2f m %s (n=%d, %.2f-%.2f)" % [cat, band[2], med, med / player_h, lo, hi, band[4], vals.size(), vals[0][0], vals[vals.size() - 1][0]], med)
		# per-type outliers (each sub-type once: worst piece)
		var worst := {}
		for e in vals:
			var val: float = e[0]
			var off := 0.0
			if val > hi: off = val / hi
			elif val < lo: off = lo / maxf(val, 0.001)
			if off > 1.15 and (not worst.has(e[3]) or off > float(worst[e[3]][0])): worst[e[3]] = [off, e]
		for t in worst:
			var e: Array = worst[t][1]
			var off: float = worst[t][0]
			var count := 0
			for x in vals:
				if x[3] == t and (x[0] > hi * 1.15 or x[0] < lo / 1.15): count += 1
			add("S1" if off > 1.8 else ("S2" if off > 1.35 else "S3"), "scale_outlier", e[1], e[2], band[3],
				"%s '%s' %s %.2f m (%.2fx the player); expected %.2f-%.2f m; %d of this type outside" % [cat, t, band[2], e[0], e[0] / player_h, lo, hi, count], e[0])
	stats["categories"] = table
	stats["ms"] = Time.get_ticks_msec() - t0
	for cat in table: print("[qa scale] %-14s %s" % [cat, table[cat]])

## [category, sub-type label] or [] when the object isn't measured.
func _category(o: Dictionary) -> Array:
	var kind: String = o.kind
	var n: Node = o.node
	if not is_instance_valid(n): return []
	match kind:
		"bug_critter": return ["bug", String(n.get("species"))]
		"npc_villager", "npc_pet":
			return []        # measured below, visible or not
		"resource_node", "node_rock", "node_tree", "node_forage":
			var k := String(n.get("kind")).to_lower()
			var scr := script_name(n)
			if "rock" in k or "ore" in k or scr == "node_rock.gd" or "stone" in k or "crystal" in k: return ["rock_node", k]
			if "tree" in k or scr == "node_tree.gd": return ["tree_node", k]
			if scr == "node_forage.gd" or k in ["berry_bush", "mushroom", "flower", "herb", "fiber", "moonpetal"] or "berr" in k or "flower" in k: return ["forage_node", k]
			return ["other_node", k]
	if o.mm:
		match kind:
			"boulder", "rock", "stone": return ["boulder", kind]
			"bush": return ["bush", kind]
			"tree", "fir", "pine", "willow", "blossom", "broadleaf", "autumn":
				return []        # MultiMesh tree parts: whole-tree heights come from the part regrouping in the floating sweep
		return []
	var words := (String(n.name) + " " + String(o.get("label", ""))).to_lower()
	if "rack" in words or "cottage" in words or "waystone" in words or "house" in words or "step" in words or "rune" in words: return []
	if kind in BANDS and String(BANDS[kind][3]) != "content":
		return [kind, String((n.scene_file_path if n.scene_file_path != "" else String(n.name))).get_file().get_basename()]
	if kind in ["boulder", "rock", "stone"]: return ["rock", String(n.name)]
	return []

## Merged AABB of every mesh under n, visible or not (bubbles, labels and glints excluded).
func _aabb_any(n: Node) -> AABB:
	var have := false
	var bb := AABB()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var path := String(n.get_path_to(m)).to_lower()
		if "bubble" in path or "label" in path or "glint" in path or "marker" in path or "shadow" in path: continue
		var a := m.global_transform * m.get_aabb()
		bb = a if not have else bb.merge(a)
		have = true
	return bb
