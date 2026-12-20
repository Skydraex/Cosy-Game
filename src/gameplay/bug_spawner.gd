class_name BugSpawner
extends Node3D
## Keeps a few bugs alive around spawn points near the local player. Bugs are local per client
## (cosmetic); catching grants the local player only, so nothing can be double-rewarded.
## Day: butterflies / ladybugs (meadow), beetles / ladybugs (forest), dragonflies (near water).
## Night: fireflies and moths everywhere.

const NEAR := 60.0
const FAR := 80.0
const COOLDOWN_MIN := 150      # in-game minutes before a point repopulates after a catch
const REACH := 2.7

var points: Array = []
var habitats: Array = []
var _bugs: Dictionary = {}       # point index -> Array[BugCritter]
var _cooldown: Dictionary = {}   # point index -> total minute when it may respawn
var _tick := 0.0
var _was_night := false
var _swinging := false
var _last_pos := Vector3.ZERO
var player_speed := 0.0

func setup(pts: Array) -> void:
	points = pts
	habitats.clear()
	for p in pts:
		habitats.append(_habitat(p))
	_was_night = GameplayAssets.is_night()

func _habitat(p: Vector3) -> String:
	var w := GameplayAssets.world()
	var near_water := false
	if w and w.has_method("is_water"):
		for o in [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
			if w.is_water(p.x + o.x, p.z + o.z):
				near_water = true
				break
	var lake_c: Vector3 = Layout.LAKE.center
	if near_water or Vector2(p.x - lake_c.x, p.z - lake_c.z).length() < Layout.LAKE.radius + 15.0:
		return "water"
	var f: Vector3 = Layout.FOREST.center
	if Vector2(p.x - f.x, p.z - f.z).length() < Layout.FOREST.radius:
		return "forest"
	return "meadow"

const MIX := {
	"night": [["firefly", 0.45], ["moth", 0.4], ["starwing", 0.15]],
	"water": [["dragonfly", 0.6], ["butterfly", 0.4]],
	"forest": [["beetle", 0.4], ["ladybug", 0.3], ["jewel_beetle", 0.15], ["butterfly", 0.15]],
	"meadow": [["butterfly", 0.55], ["ladybug", 0.35], ["dragonfly", 0.1]],
}

func _weather() -> Node:
	var w := get_node_or_null("/root/Main/WorldRoot/Weather")
	return w

## Weighted pick, with the Weather team's per-bug multipliers (rain → beetles, rainbow → starwings …).
func _species_for(i: int, night: bool) -> String:
	var mix: Array = MIX["night"] if night else MIX[habitats[i]]
	var w := _weather()
	var weights: Array = []
	var total := 0.0
	for e in mix:
		var k: float = e[1]
		if w and w.has_method("bug_weight"):
			k *= float(w.bug_weight(e[0]))
		weights.append(k)
		total += k
	var r := randf() * total
	for j in mix.size():
		r -= weights[j]
		if r <= 0.0:
			return mix[j][0]
	return mix[0][0]

func _bug_count_mult() -> float:
	var w := _weather()
	if w and w.has_method("spawn_mult"):
		return float(w.spawn_mult("bugs"))
	return 1.0

func _center() -> Vector3:
	var me := Net.local_player()
	if me:
		return me.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3.ZERO

func _process(delta: float) -> void:
	var me := Net.local_player()
	if me:
		var p := me.global_position
		var d := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
		player_speed = lerpf(player_speed, d / maxf(delta, 0.001), 0.25) if d < 5.0 else 0.0
		_last_pos = p
		_scare_check(me)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	var night := GameplayAssets.is_night()
	if night != _was_night:
		_was_night = night
		for i in _bugs.keys():   # dusk/dawn: swap the cast
			_despawn(i)
	var c := _center()
	var now := GameState.total_minutes()
	for i in points.size():
		var p: Vector3 = points[i]
		var d := p.distance_to(c)
		if _bugs.has(i):
			_bugs[i] = _bugs[i].filter(func(b): return is_instance_valid(b) and not b.is_caught())
			if _bugs[i].is_empty():
				_bugs.erase(i)
			elif d > FAR:
				_despawn(i)
			continue
		if d < NEAR and now >= int(_cooldown.get(i, 0)):
			_spawn(i, night)

func _spawn(i: int, night: bool) -> void:
	var list: Array = []
	var n := 2 if (night or randf() < 0.5) else 1
	var m := _bug_count_mult()
	if m < 1.0 and randf() > m:
		_cooldown[i] = GameState.total_minutes() + 60   # bad weather: this spot stays quiet for an hour
		return
	for k in n:
		var b := BugCritter.new()
		b.species = _species_for(i, night)
		b.spawner = self
		b.point_index = i
		var p: Vector3 = points[i]
		b.home = p + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		add_child(b)
		list.append(b)
	_bugs[i] = list

func _despawn(i: int) -> void:
	for b in _bugs.get(i, []):
		if is_instance_valid(b):
			b.queue_free()
	_bugs.erase(i)

func active_bugs() -> Array:
	var out := []
	for i in _bugs:
		for b in _bugs[i]:
			if is_instance_valid(b) and not b.is_caught():
				out.append(b)
	return out

## Running close startles bugs; walking slowly (sneaking) lets you get right up to them.
func _scare_check(me: Node3D) -> void:
	if player_speed < 2.6:
		return
	var radius := 4.5 if player_speed > 4.5 else 2.4
	for b in active_bugs():
		if b.global_position.distance_to(me.global_position) < radius:
			b.startle(me.global_position)

func nearest_bug(pos: Vector3, max_dist: float) -> BugCritter:
	var best: BugCritter = null
	var bd := max_dist
	for b in active_bugs():
		var d: float = b.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = b
	return best

## Net swing. Success if the bug is still within reach when the swing lands.
func swing(player: Node3D, target: BugCritter = null) -> void:
	if _swinging or player == null:
		return
	var net := GameplayTiers.best_usable("net")
	if net.is_empty():
		Events.toast.emit("You need a Bug Net to catch bugs.", "warn")
		return
	ToolWear.use(String(net.get("id", "")))   # v13 interiors hook: each swing wears the net (never breaks)
	if target:
		var need: int = BugCritter.SPECIES[target.species].get("tier", 1)
		if int(net.get("tier", 1)) < need:
			Events.toast.emit("You need %s for %s." % [ResourceNode._a(GameplayTiers.requirement_text("net", need)), ItemDB.display_name(target.species)], "warn")
			Sfx.play("fail")
			return
	_swinging = true
	var tier: int = int(net.get("tier", 1))
	var reach := REACH + (tier - 1) * 0.3
	if target == null:
		target = nearest_bug(player.global_position, reach + 1.5)
	if target and player.has_method("face_towards"):
		player.face_towards(target.global_position)
	var sneaking := player_speed < 2.6
	# A bold approach may spook the bug before the net lands; sneaking keeps it calm.
	var dodge_chance := 0.0 if sneaking else 0.45
	dodge_chance = maxf(0.0, dodge_chance - Skills.level("bug_catching") * 0.02)
	if target and randf() < dodge_chance:
		get_tree().create_timer(0.15).timeout.connect(func() -> void:
			if is_instance_valid(target): target.startle(player.global_position))
	Sfx.play("net", player.global_position)
	var aim: Vector3 = target.global_position if target else player.global_position - player.global_transform.basis.z * 2.0
	if player.has_method("play_tool_swing") and player.has_signal("tool_impact"):
		# resolve exactly on the swing's impact frame
		var nargs := 0
		for sig in player.get_signal_list():
			if sig.name == "tool_impact":
				nargs = sig.args.size()
		var cb := Callable(self, "_resolve").bind(player, target, reach).unbind(nargs)
		player.connect("tool_impact", cb, CONNECT_ONE_SHOT)
		await player.play_tool_swing("net", aim, net.get("model", ""))
		if player.is_connected("tool_impact", cb):
			player.disconnect("tool_impact", cb)
	else:
		get_tree().create_timer(0.4).timeout.connect(_resolve.bind(player, target, reach))
		if player.has_method("play_action"):
			await player.play_action("1H_Melee_Attack_Slice_Horizontal", -1, net.get("model", ""))
		else:
			await get_tree().create_timer(1.07).timeout
	_swinging = false

func _resolve(player: Node3D, target, reach: float) -> void:
	if not is_instance_valid(player):
		return
	var front := player.global_position + Vector3(0, 1.0, 0)
	if not is_instance_valid(target) or target.is_caught():
		target = nearest_bug(front, reach)
	if not is_instance_valid(target):
		return
	var d: Vector3 = target.global_position - player.global_position
	var flat := Vector2(d.x, d.z).length()
	if flat > reach or d.y > 3.0:
		GameplayFx.burst(target.global_position, "leaves", Color(1, 1, 1, 0.5), 3, 0.3)
		return
	var sp: String = target.species
	if int(BugCritter.SPECIES[sp].get("tier", 1)) > GameplayTiers.usable_tier("net"):
		target.startle(player.global_position)
		return
	var xp: int = BugCritter.SPECIES[sp].xp
	var first_time := not (GameState.profile.get("collection", {}) is Dictionary and (GameState.profile.get("collection", {}) as Dictionary).has(sp))
	target.caught(player)
	_cooldown[target.point_index] = GameState.total_minutes() + COOLDOWN_MIN
	var left := Inventory.add(sp, 1)
	if left > 0:
		return
	Skills.add_xp("bug_catching", xp)
	GameplayFx.burst(target.global_position, "leaves", Color(0.75, 0.9, 0.55, 0.8), 4, 0.4)
	GameplayFx.burst(target.global_position, "sparkle", Color("fff0a8"), 10, 0.8)
	Sfx.play("bug_catch", target.global_position)
	var res := get_parent()
	if res and res.has_signal("bug_caught"):
		res.emit_signal("bug_caught", sp)
	if first_time:
		_show_new_species.call_deferred(player, sp)     # DESIGN v14: a short show-the-catch beat, no card
	else:
		GameplayFx.popup(player.global_position + Vector3(0, 2.6, 0), "+1 %s" % ItemDB.display_name(sp))

const RARITY_STARS := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4, "legendary": 5}
const CatchShowcase := preload("res://src/fishing/fishing_showcase.gd")

## First catch of a species: once the swing has finished, the character cups the bug in both hands and holds it
## up for a moment with a small caption. Skippable; nothing else is blocked.
func _show_new_species(player: Node3D, sp: String) -> void:
	var guard := 0.0
	while _swinging and guard < 2.5:
		await get_tree().process_frame
		guard += get_process_delta_time()
	if not is_instance_valid(player) or not is_inside_tree():
		return
	var it := ItemDB.get_item(sp)
	var spec: Dictionary = BugCritter.SPECIES.get(sp, {})
	var m := GameplayAssets.instance(it.get("model", ""))
	if m == null:
		m = GameplayAssets.build_bug(spec.get("color", Color("c0392b")), spec.get("wing", Color.WHITE))
	var bb := GameplayAssets.local_aabb(m)
	var biggest := maxf(0.01, maxf(bb.size.x, maxf(bb.size.y, bb.size.z)))
	m.scale *= 0.2 / biggest            # bugs are shown a little larger than life so they read
	var rarity := String(it.get("rarity", "common"))
	var stars := int(RARITY_STARS.get(rarity, 1))
	CatchShowcase.start(self, player, {"custom": true, "id": sp, "model": m, "name": ItemDB.display_name(sp), "stars": stars,
		"rarity": rarity.capitalize(), "badge": "New!", "camera": false,
		"times": {"lift": 0.3, "present": 0.55, "hold": 1.0 + 0.3 * (stars - 1), "tuck": 0.45}})
	Sfx.play("sparkle", player.global_position, -4.0)
