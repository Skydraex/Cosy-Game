class_name ContentLoot
extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
const _CP = preload("res://src/content/content_party.gd")
const _CPi = preload("res://src/content/content_pity.gd")
## SPEC v21 loot rules for every gathering node (normal and rare).
##  - Individual rolls: every contributor in a node's shared harvest window (SPEC v5) gets their OWN roll.
##    Non-party players never receive copies of each other's drops.
##  - Party duplication: within a party ONE member rolls (the lowest peer id among the party's contributors) and
##    every party member who is present (a contributor, or within TUNING.party_range_m of the node) receives the
##    IDENTICAL result. Nothing is split or halved. XP goes to contributors only (standing nearby gives items, not XP).
##    A party member who received a copy is marked as harvested, so they can't take a second share in the window.
##  - Hunting leniency: see ContentManager.report_shot (a near miss inside `leniency` m makes you a contributor).
## Hooks (one line each in Gameplay's resource_manager.gd): on_deplete(node, who, finisher) from apply_deplete and
## on_grace_take(node, peer) from apply_grace_take. They replace node.grant_rewards() there.

## Result shape: {"items": [[id, qty], ...], "rares": [id, ...], "skill": String, "xp": int}
static func roll(src) -> Dictionary:
	if src != null and src.has_method("roll_loot"):
		return src.roll_loot()
	return base_roll(src)

static func base_roll(src) -> Dictionary:
	var out := {"items": [], "rares": [], "skill": "", "xp": 0}
	if src is ResourceNode:
		var n: ResourceNode = src
		for r in n.roll_rare():
			out.rares.append(String(r))
		for d in n.roll_drops():
			out.items.append([String(d[0]), int(d[1])])
		out.skill = String(n.def.get("skill", ""))
		out.xp = int(n.def.get("xp", 5))
	return out

## Puts a result into the local player's bag (+ juice). `with_xp` false for party members who only stood nearby.
static func grant(result: Dictionary, pos: Vector3, with_xp := true, shared_from := "") -> void:
	for r in result.get("rares", []):
		if Inventory.add(String(r), 1) == 0:
			GameplayFx.burst(pos + Vector3(0, 1.6, 0), "sparkle", Color("ffe08a"), 18, 1.2)
			Sfx.play("sparkle", pos)
			Events.toast.emit("Rare find! You got %s." % ResourceNode._a(ItemDB.display_name(String(r))), "good")
	for it in result.get("items", []):
		var id := String(it[0])
		var q := int(it[1])
		if q <= 0 or not ItemDB.has(id):
			continue
		Inventory.add(id, q)
		if bool(ItemDB.get_item(id).get("rare_material", false)):
			_CPi.note_find(_CPi.family_for_material(id), "party" if shared_from != "" else "own")
			GameplayFx.burst(pos + Vector3(0, 1.4, 0), "sparkle", Color("cfe8ff"), 16, 1.1)
			Events.toast.emit("Rare material: %s x%d" % [ItemDB.display_name(id), q], "good")
	var skill := String(result.get("skill", ""))
	if with_xp and Skills.SKILLS.has(skill) and int(result.get("xp", 0)) > 0:
		Skills.add_xp(skill, int(result.xp))
	if shared_from != "":
		Events.toast.emit("Party share from %s" % shared_from, "info")
	var prog := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Main/WorldRoot/Progression")   # v24 accomplishments
	if prog and prog.has_method("on_loot"): prog.on_loot(result, with_xp)
	Sfx.play("pickup", pos)

## The peer that rolls for `me`'s group among the contributors `who` (me if solo).
static func roller(me: int, who: Array) -> int:
	var best := me
	for p in who:
		if _CP.same_party(me, int(p)) and int(p) < best:
			best = int(p)
	return best

## Host: who gets a copy of `sharer`'s result. positions: peer -> Vector3. Returns [[peer, with_xp], ...].
static func recipients(sharer: int, who: Array, pos: Vector3, positions: Dictionary) -> Array:
	var out: Array = []
	var rng := float(_CD.TUNING.party_range_m)
	for m in _CP.members(sharer):
		if int(m) == sharer:
			continue
		var contributed := int(m) in who
		var near := positions.has(m) and (positions[m] as Vector3).distance_to(pos) <= rng
		if contributed or near:
			out.append([int(m), contributed])
	return out

# ------------------------------------------------------------------ hooks (every peer)
## A node was felled / broken / emptied. who = contributors, finisher = last hitter.
static func on_deplete(n: Node, who: Array, _finisher: int) -> void:
	var me := Net.my_id()
	if not (me in who):
		return
	if roller(me, who) != me:
		return            # a party mate rolls for us; ContentManager delivers the copy
	_roll_and_share(n, who)

## `peer` took their share during the shared harvest window.
static func on_grace_take(n: Node, peer: int) -> void:
	if peer != Net.my_id():
		return
	_roll_and_share(n, [peer])

static func _roll_and_share(n: Node, who: Array) -> void:
	var res := roll(n)
	var pos: Vector3 = (n as Node3D).global_position if n is Node3D else Vector3.ZERO
	grant(res, pos, true)
	if _CP.in_party(Net.my_id()):
		var mgr := _cm()
		if mgr:
			mgr.share_loot(String(n.get("node_id")), res, who, pos)

static func _cm() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.get_first_node_in_group("content_manager") if t else null
