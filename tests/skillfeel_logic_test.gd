extends Node
## Headless logic tests for DESIGN v14 skill feel: node health bar maths, weak-tool hits, crack stages,
## and (see _fishing) the catch showcase flow.
##   tools/godot.sh --headless res://tests/skillfeel_logic_test.tscn

const NodeHealthBar := preload("res://src/gameplay/node_health_bar.gd")
const D := preload("res://src/gameplay/node_defs.gd")

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func near(a: float, b: float, what: String, eps := 0.001) -> void:
	ok(absf(a - b) <= eps, "%s (got %s, want %s)" % [what, a, b])

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var Inv = get_tree().root.get_node("Inventory")
	var SkillsN = get_tree().root.get_node("Skills")
	var GS = get_tree().root.get_node("GameState")
	# ---------------------------------------------------------- damage maths
	near(D.hit_damage(1, 1, 1), 1.0, "worn tool, level 1")
	near(D.hit_damage(2, 1, 1), 1.6, "copper")
	near(D.hit_damage(5, 1, 1), 3.4, "starsteel")
	near(D.hit_damage(1, 1, 11), 1.3, "level 11 adds 30%")
	near(D.hit_damage(2, 2, 3, 1.25), 1.6 * 1.06 * 1.25, "tier x level x buff")
	near(D.hit_damage(1, 2, 20), float(D.TUNING.weak_tool_damage), "tool below the node tier is weak")
	ok(D.hits_left(4.0, 1.0) == 4 and D.hits_left(4.0, 1.6) == 3 and D.hits_left(0.2, 1.0) == 1, "hits left")
	ok(D.hits_left(3.0, 1.0) == 3 and D.hits_left(0.0, 1.0) == 0, "hits left exact")
	ok(D.hits_left(4.0, 0.0) == -1, "a tool that does no damage never finishes")
	near(D.chunk_fraction("tree_birch", 1.0), 0.25, "worn axe removes a quarter of a birch")
	near(D.chunk_fraction("tree_birch", 9.0), 1.0, "chunk is capped at the whole bar")
	var prev := 0.0
	for tier in range(1, 6):
		var c := D.chunk_fraction("tree_birch", D.hit_damage(tier, 1, 1))
		ok(c > prev + 0.05, "tier %d removes a visibly bigger chunk than tier %d (%.2f)" % [tier, tier - 1, c])
		prev = c
	for kind in D.DEFS:
		var d: Dictionary = D.DEFS[kind]
		if String(d.get("tool", "")) == "":
			continue
		var t := int(d.tier)
		var n := D.hits_left(float(d.hp), D.hit_damage(t, t, int(d.level)))
		ok(n >= 3 and n <= 5, "%s: matching tool at the gate level needs %d hits" % [kind, n])
		if t < 5:
			ok(D.hits_left(float(d.hp), D.hit_damage(t + 1, t, int(d.level))) <= n, "%s: a tier above never needs more hits" % kind)
			ok(D.chunk_fraction(kind, D.hit_damage(t + 1, t, int(d.level))) > D.chunk_fraction(kind, D.hit_damage(t, t, int(d.level))) + 0.04,
				"%s: a tier above removes a visibly bigger chunk" % kind)
		if t > 1:
			ok(D.hits_left(float(d.hp), D.hit_damage(t - 1, t, 20)) == -1, "%s: a tier below makes no progress" % kind)
	# ---------------------------------------------------------- crack stages
	var Rock: Script = load("res://src/gameplay/node_rock.gd")
	ok(Rock.crack_stage(1.0) == 0 and Rock.crack_stage(0.75) == 1 and Rock.crack_stage(0.74) == 2, "crack stages start")
	ok(Rock.crack_stage(0.5) == 2 and Rock.crack_stage(0.2) == 4 and Rock.crack_stage(0.0) == 4, "crack stages end")
	# ---------------------------------------------------------- bar on real nodes (host flow)
	GS.new_world("SkillFeelTest")
	StartingKit.give()
	Inv.add("axe_copper", 1)
	SkillsN.add_xp("woodcutting", SkillsN.xp_for_level(3))
	var mgr: Node3D = load("res://src/gameplay/resource_manager.gd").new()
	mgr.name = "Resources"
	get_tree().root.add_child(mgr)
	await get_tree().process_frame
	var birch = mgr.nodes["tree_birch_0"]
	near(birch.chunk_fraction(), 1.6 * 1.06 / 4.0, "birch chunk with a copper axe at Woodcutting 3")
	ok(not birch.has_meta("health_bar"), "no bar before the first hit")
	mgr.send_hit("tree_birch_0", birch.hit_damage())
	near(birch.hp_frac, 1.0 - 1.6 * 1.06 / 4.0, "host applied the hit: shared fraction")
	ok(birch.has_meta("health_bar"), "bar appears on hit")
	var bar = birch.get_meta("health_bar")
	near(bar.frac, birch.hp_frac, "bar shows the node's health")
	near(bar.ghost, 1.0, "the removed chunk is still shown (ghost) right after the hit")
	near(bar.shown, 1.0, "the fill starts from where it was (eases, no jump)")
	near(bar.chunk, birch.chunk_fraction(), "the bar knows the local player's damage")
	ok(bar.hint == "", "no hint with a good enough tool")
	ok(bar._punch > 0.9, "a hit squashes / flashes the bar")
	ok(bar._flakes.size() >= 2 and bar._pop == 0.0, "a sliver of the removed chunk breaks off (no final pop yet)")
	bar._process(0.1)
	ok(bar.shown < 1.0 and bar.shown > bar.frac + 0.005, "fill is easing down after 0.1 s (%.3f)" % bar.shown)
	near(bar.ghost, 1.0, "ghost still holds after 0.1 s")
	for i in 5:
		bar._process(0.05)
	near(bar.shown, bar.frac, "fill landed by 0.35 s (holds through the hit-stop, then dips)", 0.002)
	ok(absf(bar._dip) < 1.5, "the knock-down dip has sprung back (%.2f px)" % bar._dip)
	ok(bar._punch < 0.05, "squash settled")
	for i in 6:
		bar._process(0.05)
	near(bar.ghost, bar.frac, "ghost caught up by 0.6 s", 0.002)
	ok(bar._alpha > 0.9, "bar still up 0.6 s after the hit")
	for i in 14:
		bar._process(0.05)
	ok(bar._alpha > 0.9, "bar still up 1.3 s after the hit")
	for i in 20:
		bar._process(0.05)
	ok(not is_instance_valid(bar) or bar.is_queued_for_deletion() or bar._alpha < 0.05, "bar fades about 1.5 s after the last hit")
	ok(NodeHealthBar.ease_out_cubic(0.0) == 0.0 and NodeHealthBar.ease_out_cubic(1.0) == 1.0 and NodeHealthBar.ease_out_cubic(0.5) > 0.8, "cubic ease-out")
	for st in ["node", "strike", "player"]:
		NodeHealthBar.style_override = st
		ok(NodeHealthBar.current_style() == st, "bar variant %s selectable" % st)
	NodeHealthBar.style_override = ""
	# a second player's hit (peer 7) moves the same shared bar on this peer
	mgr._host_hit("tree_birch_0", 1.0, 7)
	near(birch.hp_frac, 1.0 - (1.6 * 1.06 + 1.0) / 4.0, "co-op: one shared health value")
	ok(birch.has_meta("health_bar") and is_instance_valid(birch.get_meta("health_bar")), "bar re-appears for a friend's hit")
	mgr.send_hit("tree_birch_0", 4.0)
	ok(birch.state == ResourceNode.GRACE and birch.hp_frac == 0.0, "felled: health 0, harvest window")
	var last_bar = birch.get_meta("health_bar") if birch.has_meta("health_bar") else null
	ok(last_bar != null and last_bar._pop > 0.9 and last_bar._flakes.size() >= 8, "the final hit pops the bar")
	# healing after the idle time resets what the bar would show
	var oak = mgr.nodes["tree_oak_0"]
	mgr.send_hit("tree_oak_0", 1.0)
	ok(oak.hp_frac < 1.0, "oak damaged")
	oak._hp_ms -= int(D.TUNING.hit_heal_ms) + 10
	near(oak.current_frac(), 1.0, "bar resets when the host's idle heal has passed")
	# ---------------------------------------------------------- too-weak tool
	var elder = mgr.nodes["tree_elder_0"]
	ok(elder.blocked_requirement() == "Gold Axe (Woodcutting 10)" and elder.can_weak_swing(), "elder is above a copper axe, but you may swing")
	elder._on_tool_impact(null, elder._swing_token)
	ok(not mgr._hp.has("tree_elder_0") and elder.hp_frac == 1.0, "weak swing does no damage")
	ok(elder.has_meta("health_bar") and elder.get_meta("health_bar").hint == "Needs Gold Axe (Woodcutting 10)", "bar shows the tool hint")
	ok(String(elder.get_meta("health_bar").hint_icon).ends_with("/axe.png"), "the hint line carries the axe icon")
	var crystal = mgr.nodes["rock_crystal_0"]
	Inv.remove("pickaxe", 1)
	ok(not crystal.can_weak_swing(), "no pickaxe at all: no swing (toast instead)")
	Inv.add("pickaxe", 1)
	# ---------------------------------------------------------- rock: cracks + break
	var stone = mgr.nodes["rock_stone_0"]
	mgr.send_hit("rock_stone_0", 1.0)
	ok(stone._crack_mat != null and stone.visual.scale == stone._base_scale, "rock cracks and does not shrink")
	mgr.send_hit("rock_stone_0", 10.0)
	ok(stone.state == ResourceNode.GRACE and not stone.visual.visible and stone._rubble.visible, "broken: rubble for the harvest window")
	var copper = mgr.nodes["rock_copper_0"]
	mgr.send_hit("rock_copper_0", 10.0)
	mgr.send_hit("rock_copper_0", 10.0)
	ok(copper.state == ResourceNode.GRACE and copper._glint != null, "ore glints on the rubble during the window")
	mgr.apply_despawn("rock_copper_0", GS.total_minutes() + 10)
	ok(copper._glint == null and copper._rubble.visible, "window closed: plain rubble")
	mgr.apply_respawn("rock_copper_0")
	ok(copper.state == ResourceNode.READY and copper.visual.visible and copper.hp_frac == 1.0 and copper._crack_mat == null, "regrown clean")
	mgr.apply_respawn("tree_birch_0")
	ok(birch.visual.visible and birch._notch == null and birch.hp_frac == 1.0, "tree regrown without a notch")
	await _gather_v21(mgr)
	await _fishing()
	print("[skillfeel-test] %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)

class MockPlayer extends Node3D:
	var locked := false
	var actions: Array = []
	func set_input_locked(v: bool) -> void: locked = v
	func play_action(anim: String, _dur: float = -1.0, _held: String = "", _lock := true) -> void: actions.append(anim)
	func get_forward() -> Vector3: return Vector3(0, 0, -1)
	func is_busy() -> bool: return false
	var whiffed := false
	func mark_whiff() -> void: whiffed = true

## Runs a showcase's timeline by hand (dt steps) until it ends or `until` seconds have passed.
func _spin(sc: Node, until := 30.0, dt := 0.05) -> float:
	var t := 0.0
	while is_instance_valid(sc) and not sc.done and t < until:
		sc._process(dt)
		t += dt
	return t

func _fishing() -> void:
	var Showcase: Script = load("res://src/fishing/fishing_showcase.gd")
	var root := Node3D.new()
	root.name = "FakeWorldRoot"
	get_tree().root.add_child(root)
	GameState.new_world("ShowcaseTest")
	GameState.profile = {"name": "Tester", "appearance": {}}
	Inventory.clear()
	Skills.reset()
	var m := FishingManager.new()
	m.name = "Fishing"
	root.add_child(m)
	await get_tree().process_frame
	Inventory.add("fishing_rod", 1)
	Inventory.add("worm", 5)
	var landed := []
	m.fish_landed.connect(func(i): landed.append(i))
	# ---------------------------------------------------------- prepare / grant split
	var info: Dictionary = m.prepare_catch("perch", "worm", "", "lake")
	ok(Inventory.count("perch") == 0 and Inventory.count("worm") == 5 and landed.is_empty(), "prepare_catch grants nothing")
	ok(bool(info.new_species) and float(info["size"]) > 0.0 and int(info.stars) == 1, "prepared info: new species, size, stars")
	var xp0: int = Skills.xp.fishing
	m.grant_catch(info)
	m.grant_catch(info)
	ok(Inventory.count("perch") == 1 and Inventory.count("worm") == 4 and landed.size() == 1, "grant_catch grants exactly once")
	ok(Skills.xp.fishing == xp0 + int(info.xp) and FishingJournal.count("perch") == 1, "xp + journal on grant")
	# ---------------------------------------------------------- showcase: item arrives only after it ends
	var player := MockPlayer.new()
	root.add_child(player)
	var info2: Dictionary = m.prepare_catch("perch", "worm", "", "lake")
	ok(not bool(info2.new_species), "second perch is not a new species")
	info2["new_best"] = false      # a plain repeat catch (a personal best would get the full showcase)
	# decided before the showcase runs: granting rewrites new_best from the journal (a random size can beat the best)
	ok(not Showcase.is_full(info2), "a repeat catch of a common fish gets the quick lift")
	var want: float = Showcase.total_seconds(info2)
	var sc = Showcase.start(m, player, info2)
	var ended := [0]
	sc.finished.connect(func(): ended[0] += 1)
	ok(sc != null and player.locked and sc.phase == "lift", "showcase starts: input locked, lift phase")
	sc._process(0.3)
	ok(Inventory.count("perch") == 1 and not sc.granted, "fish is not in the bag while it is being shown")
	var took := _spin(sc) + 0.3
	ok(want < 1.5, "quick lift is short (%.2f s)" % want)
	ok(absf(took - want) < 0.2, "showcase length %.2f s (expected %.2f)" % [took, want])
	ok(Inventory.count("perch") == 2 and ended[0] == 1 and not player.locked, "after the showcase: fish in the bag, input back, finished once")
	ok(player.actions.size() == 4, "four clips played: lift, present, hold, tuck (%s)" % str(player.actions))
	await get_tree().process_frame
	# ---------------------------------------------------------- skipped
	var koi_info: Dictionary = m.prepare_catch("koi", "worm", "", "lake")
	ok(Showcase.is_full(koi_info) and absf(Showcase.total_seconds(koi_info) - 3.0) < 0.2, "a new, rare fish gets the full showcase (about 3 s)")
	var sc2 = Showcase.start(m, player, koi_info)
	sc2._process(0.3)
	sc2.skip()
	ok(sc2.phase == "lift", "cannot skip in the first %.1f s" % float(Showcase.TUNING.skip_after))
	sc2._process(0.4)
	sc2.skip()
	ok(sc2.phase == "tuck" and Inventory.count("koi") == 0, "skip jumps to the tuck; fish not yet in the bag")
	var took2 := _spin(sc2)
	ok(took2 <= float(Showcase.TUNING.skip_tuck) + 0.11 and Inventory.count("koi") == 1, "skipped: short tuck (%.2f s), fish in the bag" % took2)
	await get_tree().process_frame
	# ---------------------------------------------------------- interrupted: freed from outside
	var sc3 = Showcase.start(m, player, m.prepare_catch("perch", "worm", "", "lake"))
	sc3._process(0.2)
	sc3.free()
	ok(Inventory.count("perch") == 3 and not player.locked, "showcase freed mid-way: fish still granted, input unlocked")
	# ---------------------------------------------------------- interrupted: the player leaves
	var p2 := MockPlayer.new()
	root.add_child(p2)
	var sc4 = Showcase.start(m, p2, m.prepare_catch("perch", "", "", "lake"))
	sc4._process(0.2)
	p2.free()
	sc4._process(0.05)
	ok(sc4.done and Inventory.count("perch") == 4, "player gone mid-showcase: fish still granted")
	await get_tree().process_frame
	# ---------------------------------------------------------- session safety net
	var ses := FishingSession.new()
	ses.manager = m
	ses.player = player
	root.add_child(ses)
	ses.catch_info = m.prepare_catch("carp", "", "", "lake")
	ses.state = "landed"
	ses.abort()
	ok(Inventory.count("carp") == 1, "session aborted between the reel and the showcase: fish granted")
	var worms: int = Inventory.count("worm")
	ok(worms == 1, "bait used once per landed fish (%d left)" % worms)
	# ---------------------------------------------------------- spectators never grant
	var before: int = Inventory.count("koi")
	var spec = Showcase.start(m, player, {"id": "koi", "size": 60.0}, true)
	ok(not player.locked, "a friend's showcase does not lock my input")
	_spin(spec)
	ok(Inventory.count("koi") == before and landed.size() == 6, "a friend's showcase gives me nothing")
	# ---------------------------------------------------------- presentation data
	ok(Showcase.total_seconds({"id": "perch", "new_species": true}) > Showcase.total_seconds({"id": "perch"}) + 1.0, "first catch gets the full showcase")
	ok(Showcase.total_seconds({"id": "sunscale"}) > Showcase.total_seconds({"id": "salmon"}), "legendary fish are held a little longer")
	ok(Showcase.is_full({"id": "perch", "new_best": true}) and Showcase.is_full({"id": "perch", "in_pool": true}), "personal bests and pool catches get the full showcase")
	near(Showcase.display_length(1.0), float(Showcase.TUNING.min_length), "tiny fish clamp")
	ok(Showcase.display_length(60.0) > Showcase.display_length(30.0) + 0.1, "a bigger catch is shown bigger")
	near(Showcase.display_length(400.0), float(Showcase.TUNING.max_length), "huge fish clamp")
	var last := {}
	for st in range(1, 6):
		var fx: Dictionary = Showcase.fx_for(st)
		if not last.is_empty():
			ok(float(fx.shimmer) >= float(last.shimmer) and float(fx.rim) >= float(last.rim) and int(fx.sparkles) >= int(last.sparkles) and float(fx.halo) > float(last.halo), "effects grow with rarity (%d stars)" % st)
		last = fx
	ok(int(Showcase.fx_for(1).sparkles) == 0 and float(Showcase.fx_for(1).halo) == 0.0 and not bool(Showcase.fx_for(4).rays) and bool(Showcase.fx_for(5).rays), "common fish are plain, only legendary fish get rays")
	var cap: Dictionary = Showcase.caption_text({"id": "koi", "size": 62.5, "new_species": true})
	ok(cap.name == "Koi" and cap.badge == "New!" and cap.stars == 4 and cap["size"] == "62.5 cm" and cap.rarity == "Epic", "caption: " + str(cap))
	ok(Showcase.caption_text({"id": "koi", "size": 62.5, "new_best": true}).badge == "Best!", "caption badge for a personal best")
	# ---------------------------------------------------------- reel: species patterns keep the fight fair
	print("[skillfeel-test] reel bot success by species pattern (matching rod, 120 fights)")
	for f in FishingSpecies.FISH:
		var pat := FishingReelSim.pattern_for(String(f.id))
		var diff := FishingSpecies.reel_difficulty(f)
		var plain := FishingReelSim.bot_success_rate(diff, int(f.tier), 120)
		var with := FishingReelSim.bot_success_rate(diff, int(f.tier), 120, 1, pat)
		print("   %-9s %-7s plain %.0f%%  pattern %.0f%%" % [f.id, pat, plain * 100.0, with * 100.0])
		ok(with >= plain - 0.25 and with >= 0.3, "%s (%s) stays catchable: %.2f vs plain %.2f" % [f.id, pat, with, plain])
	var sim := FishingReelSim.new()
	sim.setup(0.5, 3, 1, false, 42)
	sim.fish_x = 0.5
	sim.zone_x = 0.5 - sim.zone_w * 0.5
	sim.overlap = true
	var calm := sim.tension()
	sim.zone_x = 0.0
	sim.fish_x = 0.95
	sim.overlap = false
	ok(sim.tension() > calm + 0.3 and calm < 0.45, "line strain is low in the zone, high outside it")

## SPEC v21: left-click swings land only where the tool really meets the node (tree, rock, net); gentle aim assist;
## host reach check and hit_confirmed.
func _gather_v21(mgr: Node) -> void:
	const GatherSwing := preload("res://src/gameplay/gather_swing.gd")
	print("[skillfeel-test] v21 contact: facing / 90 degrees away / out of reach")
	var pick := func(kind: String) -> ResourceNode:
		for n in mgr.nodes.values():
			var used: bool = GameState.world.nodes.has(n.node_id) or mgr.grace().has(n.node_id) or mgr._hp.has(n.node_id)
			if String(n.def.get("tool", "")) == kind and n.state == ResourceNode.READY and int(n.def.get("tier", 1)) == 1 and n.hp_frac == 1.0 and not used:
				return n
		return null
	var tree: ResourceNode = pick.call("axe")
	var rock: ResourceNode = pick.call("pickaxe")
	ok(tree != null and rock != null, "a fresh tier-1 tree and rock to swing at")
	if tree == null or rock == null:
		return
	ok(not tree.is_in_group("interactable") and not rock.is_in_group("interactable"), "trees and rocks have no Press E prompt")
	var forage: ResourceNode = null
	for n in mgr.nodes.values():
		if String(n.def.get("tool", "")) == "":
			forage = n
			break
	ok(forage == null or forage.is_in_group("interactable"), "forage keeps its simple pick (E)")
	ok(mgr.get_node_or_null("GatherSwing") != null, "GatherSwing lives under Resources")
	for pair in [[tree, "axe"], [rock, "pickaxe"]]:
		var n: ResourceNode = pair[0]
		var kind: String = pair[1]
		var z: Array = GatherSwing.strike_zone(n)
		var c: Vector3 = z[0]
		var r: float = z[1]
		var side := Vector3(1, 0, 0)
		var pos := Vector3(c.x, n.global_position.y, c.z) + side * (r + 0.6)
		var face := -side
		ok(GatherSwing.contact_node(pos, face, kind, [n]) == n, "%s: facing it in reach hits" % kind)
		ok(GatherSwing.contact_node(pos, face.rotated(Vector3.UP, PI * 0.5), kind, [n]) == null, "%s: facing 90 degrees away misses" % kind)
		ok(GatherSwing.contact_node(pos, face.rotated(Vector3.UP, -PI * 0.5), kind, [n]) == null, "%s: facing 90 degrees the other way misses" % kind)
		var far := Vector3(c.x, n.global_position.y, c.z) + side * (r + 3.0)
		ok(GatherSwing.contact_node(far, face, kind, [n]) == null, "%s: out of reach misses" % kind)
		ok(GatherSwing.contact_node(pos, face, "pickaxe" if kind == "axe" else "axe", [n]) == null, "%s: the wrong tool never lands" % kind)
		ok(GatherSwing.assist_target(pos, face.rotated(Vector3.UP, deg_to_rad(25.0)), kind, [n]) == n, "%s: aim assist inside its cone" % kind)
		ok(GatherSwing.assist_target(pos, face.rotated(Vector3.UP, deg_to_rad(50.0)), kind, [n]) == null, "%s: no assist outside the cone" % kind)
		ok(GatherSwing.assist_target(Vector3(c.x, 0, c.z) + side * (r + 3.5), face, kind, [n]) == null, "%s: no long-range assist" % kind)
		# a whiff: soft whoosh, no damage, no bar, and the swing loses its hit-stop / camera kick
		var mp := MockPlayer.new()
		mgr.add_child(mp)
		mp.global_position = pos
		mp.look_at(pos + face.rotated(Vector3.UP, PI * 0.5), Vector3.UP)
		var gs: Node = mgr.get_node("GatherSwing")
		gs._contact(mp, kind, [n])
		ok(mp.whiffed and n.hp_frac == 1.0 and not n.has_meta("health_bar"), "%s: a whiff does nothing to the node" % kind)
		# host reach check: a far-away swinger's hit is refused, a close one is accepted and confirmed
		var heard: Array = []
		var cb := func(id: String, pid: int, at: Vector3) -> void: heard.append([id, pid, at])
		mgr.hit_confirmed.connect(cb)
		var peer := 9 if kind == "axe" else 10     # one peer per node: SPEC v27 rate-limits a single peer's hits
		mp.global_position = far + side * 6.0
		Net.register_player_node(peer, mp)
		mgr._host_hit(n.node_id, 1.0, peer)
		ok(n.hp_frac == 1.0 and heard.is_empty(), "%s: host refuses a hit from out of reach" % kind)
		mp.global_position = pos
		mgr._host_hit(n.node_id, 1.0, peer)
		ok(n.hp_frac < 1.0 and heard.size() == 1 and heard[0][0] == n.node_id and heard[0][1] == peer, "%s: host accepts a hit in reach and confirms it (%s frac %.2f heard %d)" % [kind, n.node_id, n.hp_frac, heard.size()])
		if heard.size() == 1:
			var at: Vector3 = heard[0][2]
			ok(Vector2(at.x - c.x, at.z - c.z).length() <= r + 0.01 and (at - c).dot(side) > 0.0, "%s: hit point is on the swinger's side" % kind)
		mgr.hit_confirmed.disconnect(cb)
		Net.unregister_player_node(peer)
		mp.queue_free()
	# ---------------------------------------------------------- net sweep
	var Bugs := preload("res://src/gameplay/bug_spawner.gd")
	var o := Vector3(3, 0, 4)
	var f := Vector3(0, 0, -1)
	var bug := o + f * 1.2 + Vector3(0, 0.9, 0)
	ok(Bugs.in_sweep(o, f, bug, 1.6), "net: facing the bug in reach catches")
	ok(not Bugs.in_sweep(o, f.rotated(Vector3.UP, PI * 0.5), bug, 1.6), "net: facing 90 degrees away misses")
	ok(not Bugs.in_sweep(o, f, o + f * 4.0 + Vector3(0, 0.9, 0), 1.6), "net: out of reach misses")
	ok(not Bugs.in_sweep(o, f, o + f * 1.0 + Vector3(0, 3.5, 0), 1.6), "net: a bug high overhead misses")
