class_name FishingManager
extends Node3D
const FishingFindModels := preload("res://src/fishing/fishing_find_models.gd")
const FishingFinds := preload("res://src/fishing/fishing_finds.gd")
const FishingPoolTypes := preload("res://src/fishing/fishing_pool_types.gd")
const FishingAim := preload("res://src/fishing/fishing_aim.gd")
## Fishing entry point: node "Fishing" under /root/Main/WorldRoot (see scenes/world_root.gd).
##
## - Fish anywhere along the water: an invisible interactable (FishingCastTarget) sits on the water
##   in front of the local player while a rod is selected (or on a rare pool they face) -> "[E] Cast Line".
## - Rods 1-5 cap the fish tier and strengthen the reel; baits (worm..moonbait) are equipped from the
##   inventory (use the item, or Q while holding a rod) and consumed per catch.
## - Rare bubbling pools: host-authoritative, stored in GameState.world.fishing.pools, drift slowly and
##   relocate every 1-2 in-game hours or after a few catches; casting into one = higher-tier fish.
## - Hooks: signal fish_caught(item_id, size_cm) for Quests, spawn_special_pool(params) for Events.
## - Ambient fish jumps + spot ripples, a bait HUD chip, and the Fishing Journal (F).

signal fish_caught(item_id: String, size_cm: float)
signal fish_landed(info: Dictionary)
signal quest_fish_caught(fish_id: String, from_pool: bool, bait_id: String)   # Quests' requested shape          # full detail: {id, size, xp, stars, tier, pool, water, new_species, new_best}
signal pools_changed
signal pool_spawned(pool_id: String, kind: String, pos: Vector3)
signal pool_removed(pool_id: String)
signal pool_depleted(pool_id: String)          # SPEC v23: charges hit 0 (it lingers in its grace window, then moves)
signal find_landed(find: Dictionary)           # SPEC v23: a find came up instead of a fish (FishingFinds.roll_find shape)

## Set false once Gameplay has removed its legacy fishing (see team/inbox/gameplay.md).
const DISABLE_LEGACY_GAMEPLAY_FISHING := true
## Read by Gameplay's resource_manager to skip its own fish spots / rod handling.
const OWNS_FISHING := true
const POOL_COUNT := 4
const POOL_RADIUS := 1.8
## P67: pools live a while (game minutes = real seconds), then move elsewhere through a respawn timer, like nodes.
const POOL_MIN_MINUTES := 360.0
const POOL_MAX_MINUTES := 720.0
## P67a: depletion is PER PLAYER. Each player lands up to POOL_PER_PLAYER pool catches, then the pool is gone FOR THEM
## (hidden on their screen, refused by the host); everyone else still sees it. POOL_CHARGES caps the total across players.
const POOL_PER_PLAYER := 3
const POOL_CHARGES := 12
## P67c: small rings fitted to the water body (radius clamped to this range and to the open water around the spot).
const POOL_RADIUS_MIN := 1.5
const POOL_RADIUS_MAX := 2.5
const POOL_SPACING := 16.0
## DESIGN v5: an exhausted pool lingers (fading) for this many game minutes (= real seconds, 1 s = 1 min)
## so every OTHER player who hasn't fished it yet can still land one pool catch; then it despawns and a
## new pool appears elsewhere after RESPAWN_MIN..MAX game minutes (queued in GameState.world.fishing.respawn_at).
const POOL_GRACE_MINUTES := 60.0
const POOL_RESPAWN_MIN := 60.0
const POOL_RESPAWN_MAX := 120.0
## SPEC v23: the bobber must land inside the ring. Membership = within radius + this slack (the bobber's own size).
const POOL_BOBBER_SLACK := 0.15
## A depleted pool comes back somewhere else: at least this far from its last few spots.
const POOL_MOVE_MIN := 12.0
const POOL_RECENT := 4
const FIND_XP := 4
const ANIMS := {
	"cast": ["hv/fish_cast", "hv/Fishing_Cast", "Fishing_Cast", "1H_Ranged_Shoot"],
	"wait": ["hv/fish_wait", "hv/Fishing_Idle", "Fishing_Idle", "1H_Ranged_Aiming"],
	"reel": ["hv/fish_reel", "hv/Fishing_Reel", "Fishing_Reel", "1H_Ranged_Aiming"],
	"land": ["hv/fish_catch", "hv/Fishing_Land", "Fishing_Land", "1H_Ranged_Reload"],
	"show": ["hv/fish_show", "hv/Fishing_Show", "Fishing_Show", "Cheer"],
	# catch showcase (DESIGN v14): gather the fish in, turn and present it in both hands, hold, tuck it away
	"lift": ["hv/fish_lift", "hv/fish_show", "Cheer"],
	"present": ["hv/fish_present", "hv/fish_show", "Cheer"],
	"hold": ["hv/fish_present_hold", "hv/fish_show", "Cheer"],
	"tuck": ["hv/fish_tuck", "Interact", "Idle"],
}   # (the showcase keeps its own copy of the last four in FishingShowcase.CLIPS)
const FishingShowcase := preload("res://src/fishing/fishing_showcase.gd")

var session: FishingSession
var cast_target: FishingCastTarget
var ambience: FishingAmbience
var hud: Node
var journal_ui: Node
var debug_fast := false                 # tests: short waits
var spots: Array = []                   # fish_spot Vector3s
var pool_nodes: Dictionary = {}         # pool_id -> FishingPoolVisual
var _ready_peers: Dictionary = {}       # host: peers whose world is built
var _remote_lines: Dictionary = {}      # peer_id -> FishingLine (friends' casts)
var _rng := RandomNumberGenerator.new()
var _last_rod_warn := ""
var _anim_cache: Dictionary = {}
var _scan_t := 0.0
var _world: Node
# ---- SPEC v23 aimed cast (local player)
var aim: FishingAim                     # the indicator while aiming (null otherwise)
var aim_hold := 0.0                     # seconds held
var aim_dir := Vector3.FORWARD
var aim_rod: Dictionary = {}
var debug_no_scatter := false           # tests: land exactly on the aimed point
var debug_aim_dir := Vector3.ZERO       # tests / review shots: fixed aim direction instead of the camera's
var _aim_send_t := 0.0
var _aim_bend = null                    # FishingRodBend while winding up
var _rod_tilt: Node3D = null            # held rod tipped forward during the hold (AD round 79), restored after
var _rod_tilt_orig := Transform3D()
const WINDUP_TIP_LOWER_DEG := 20.0
var _aim_token := -1
## P66: you can walk while aiming. Standing still = the wind-up pose; walking = the rod stays in hand, the arc and ring
## keep updating, and the wind-up comes back when you stop. Releasing while walking plays the normal cast swing.
var _aim_posed := false
var _aim_still_t := 0.0
var _remote_aims: Dictionary = {}       # peer_id -> FishingAim (friends aiming)
var _cast_seq := 0
var _cast_pools: Dictionary = {}        # host: peer -> pool id their last validated cast landed in ("" = open water)
var _depleted_seen: Dictionary = {}     # pool ids we already announced as depleted
const RodBend := preload("res://src/fishing/fishing_rod_bend.gd")

func _ready() -> void:
	add_to_group("fishing")
	_rng.randomize()
	_world = get_node_or_null("../World")
	FishingItems.ensure_registered()
	register_find_recipes()
	_ensure_inputs()
	_disable_legacy()
	spots = _spawn_points("fish_spot")
	if not GameState.world.has("fishing") or not (GameState.world.fishing is Dictionary):
		GameState.world["fishing"] = {"pools": {}, "seq": 0, "next_spawn": 0.0, "respawn_at": []}
	cast_target = FishingCastTarget.new()
	cast_target.name = "CastTarget"
	cast_target.manager = self
	add_child(cast_target)
	ambience = FishingAmbience.new()
	ambience.name = "Ambience"
	ambience.manager = self
	ambience.spots = spots
	add_child(ambience)
	hud = load("res://src/fishing/fishing_hud.gd").new()
	hud.name = "FishingHud"
	hud.manager = self
	add_child(hud)
	_sync_pool_visuals()
	Events.time_changed.connect(_on_time_changed)
	Events.use_item.connect(_on_use_item)
	Events.ui_panel_toggled.connect(_on_panel_toggled)
	GameState.world_loaded.connect(_sync_pool_visuals)
	Net.peer_ready.connect(_on_peer_ready)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	_hook_npcs.call_deferred()
	if Net.is_host():
		_host_tick.call_deferred()

func _ensure_inputs() -> void:
	for a in [["fishing_journal", KEY_F], ["fishing_bait", KEY_Q]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)

## Transitional: Gameplay still spawns its own fish spots + handles the rod. Until their copy is
## removed (inbox: gameplay.md) we hide theirs so spots aren't doubled and only one fishing runs.
func _disable_legacy() -> void:
	if not DISABLE_LEGACY_GAMEPLAY_FISHING: return
	var res := get_node_or_null("../Resources")
	if res == null: return
	var holder := res.get_node_or_null("FishSpots")
	if holder:
		for c in holder.get_children():
			c.remove_from_group("interactable")
			c.remove_from_group("fish_spot")
		holder.queue_free()
	if "fish_spots" in res:
		res.fish_spots = []

func _spawn_points(kind: String) -> Array:
	if _world and _world.has_method("get_spawn_points"):
		return Array(_world.get_spawn_points(kind))
	return []

# ======================================================================================== world queries
func world_height(x: float, z: float) -> float:
	if _world and _world.has_method("height_at"): return _world.height_at(x, z)
	return 0.0

func is_water(x: float, z: float) -> bool:
	if _world and _world.has_method("is_water"): return _world.is_water(x, z)
	return false

## Water at least `depth` m deep (castable, bobber floats).
func is_deep_water(x: float, z: float, depth := 0.35) -> bool:
	return is_water(x, z) and world_height(x, z) < Layout.WATER_Y - depth

## "lake" | "river" | "pond" | "waterfall"
func water_kind_at(x: float, z: float) -> String:
	if _world and _world.has_method("water_kind_at"):
		var k := String(_world.water_kind_at(x, z))
		if k != "": return k
	if _world and _world.has_method("markers"):
		var ms: Dictionary = _world.markers()
		for n in ms:
			var p: Vector3 = ms[n]
			var d := Vector2(p.x - x, p.z - z).length()
			if "waterfall" in String(n) and d < 16.0: return "waterfall"
			if "pond" in String(n) and d < 14.0: return "pond"
	var L: Dictionary = Layout.LAKE
	if Vector2(x - L.center.x, z - L.center.z).length() < L.radius * 1.25: return "lake"
	var best := INF
	var poly: Array = Layout.RIVER
	var gen = _world.get("gen") if _world else null
	if gen and "river_polyline" in gen:
		poly = Array(gen.river_polyline).map(func(v): return Vector3(v.x, 0, v.y))
	for i in poly.size() - 1:
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(x - a.x, z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, Vector2(x - a.x, z - a.z).distance_to(ab * t))
	return "river" if best < 16.0 else "pond"

func current_weather() -> String:
	var w := get_node_or_null("../Weather")
	if w:
		for m in ["current", "get_weather", "current_weather", "get_state"]:
			if w.has_method(m): return FishingSpecies.normalize_weather(String(w.call(m)))
		if "state" in w and w.state is String: return FishingSpecies.normalize_weather(w.state)
	var gw = GameState.world.get("weather", null)
	if gw is String: return FishingSpecies.normalize_weather(gw)
	if gw is Dictionary: return FishingSpecies.normalize_weather(String(gw.get("state", gw.get("current", "clear"))))
	return "clear"

## Weather team's spawn multipliers: "fish_bite", "rare_pools" (1.0 when there is no Weather node).
func weather_mult(kind: String) -> float:
	var w := get_node_or_null("../Weather")
	if w and w.has_method("spawn_mult"): return float(w.spawn_mult(kind))
	return 1.0

func _weather_fish_mults() -> Dictionary:
	var w := get_node_or_null("../Weather")
	if w == null or not w.has_method("fish_weight"): return {}
	var out := {}
	for id in FishingSpecies.ids(): out[id] = float(w.fish_weight(id))
	return out

func anim(kind: String) -> String:
	var list: Array = ANIMS.get(kind, ["Idle"])
	if not _anim_cache.has(kind):
		_anim_cache[kind] = list[list.size() - 1]
		for a in list:
			if CharacterModel.has_animation(a):
				_anim_cache[kind] = a
				break
	return _anim_cache[kind]

# ======================================================================================== rods + bait
## Best rod in the bag that your Fishing level allows. {} if none.
func usable_rod() -> Dictionary:
	var lvl := Skills.level("fishing")
	var best := {}
	var blocked := {}
	for s in Inventory.slots:
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if it.get("tool", "") != "rod": continue
		var tier := FishingSpecies.rod_tier(s.id)
		if tier == 0: tier = int(it.get("tier", 1))
		if lvl < int(FishingSpecies.ROD_LEVEL.get(tier, 1)):
			if tier > int(blocked.get("tier", 0)): blocked = {"id": s.id, "tier": tier}
			continue
		if tier > int(best.get("tier", 0)): best = {"id": String(s.id), "tier": tier, "name": it.get("name", s.id)}
	if not blocked.is_empty() and int(blocked.tier) > int(best.get("tier", 0)) and _last_rod_warn != blocked.id:
		_last_rod_warn = blocked.id
		Events.toast.emit("Your %s needs Fishing %d." % [ItemDB.display_name(blocked.id), FishingSpecies.ROD_LEVEL[int(blocked.tier)]], "warn")
	return best

func has_any_rod() -> bool:
	return not Inventory.best_tool("rod").is_empty()

func holding_rod() -> bool:
	return ItemDB.get_item(Inventory.selected_id()).get("tool", "") == "rod"

## Equipped bait id if you still have some, else "".
func equipped_bait() -> String:
	var b := FishingJournal.equipped_bait()
	if b != "" and Inventory.count(b) > 0: return b
	return ""

func equip_bait(id: String, announce := true) -> void:
	if id != "" and not FishingItems.is_bait(id): return
	FishingJournal.set_bait(id)
	if announce:
		if id == "": Events.toast.emit("Fishing without bait.", "info")
		else: Events.toast.emit("Bait: %s (%d)" % [ItemDB.display_name(id), Inventory.count(id)], "good")
	if hud: hud.refresh()

## Q while holding a rod: none -> worm -> cricket -> ... (only baits you own).
func cycle_bait() -> void:
	var owned: Array = [""]
	for b in FishingSpecies.bait_ids():
		if Inventory.count(b) > 0: owned.append(b)
	if owned.size() == 1:
		Events.toast.emit("You have no bait. The shop sells worms and crickets.", "info")
		return
	var i := owned.find(equipped_bait())
	equip_bait(owned[(i + 1) % owned.size()])
	FishingFx.sound("ui_click")

# ======================================================================================== casting
func cast_range(rod_tier: int) -> float:
	return 7.0 + (rod_tier - 1) * 1.0

## Where the local player would cast right now. {} = nowhere.
## {pos: Vector3 on the water surface, pool_id, text, water}
func find_cast(player: Node3D) -> Dictionary:
	if player == null: return {}
	var rod := usable_rod()
	var have_rod := not rod.is_empty()
	var rng := cast_range(int(rod.get("tier", 1)))
	var origin := player.global_position
	var fwd: Vector3 = player.get_forward() if player.has_method("get_forward") else -player.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	# 1) a rare pool in front of you
	var best_pool := ""
	var best_d := INF
	var best_pos := Vector3.ZERO
	for id in GameState.world.fishing.pools:
		if not can_fish_pool(id): continue
		var p := pool_pos(id)
		var to := Vector3(p.x - origin.x, 0, p.z - origin.z)
		var d := to.length()
		if d < 1.5 or d > rng + POOL_RADIUS + 1.0: continue
		if fwd.dot(to / d) < 0.55: continue
		if d < best_d:
			best_d = d
			best_pool = id
			best_pos = p
	if best_pool != "":
		var pd: Dictionary = GameState.world.fishing.pools[best_pool]
		var title := "Golden Shoal" if pd.get("kind", "") == "golden" else String(pd.get("label", "Shimmering Pool"))
		if pd.get("exhausted", false): title = "fading " + title
		var text := ("Cast into the %s" % title) if have_rod else ("%s  (needs a Fishing Rod)" % title)
		var pos := Vector3(best_pos.x, Layout.WATER_Y, best_pos.z)
		if best_d > rng:       # pool edge within reach: aim at its near rim
			pos = origin + (best_pos - origin).normalized() * rng
			pos.y = Layout.WATER_Y
		return {"pos": pos, "pool_id": best_pool, "text": text, "water": water_kind_at(pos.x, pos.z)}
	# 2) open water ahead (only while holding a rod)
	if not (have_rod and holding_rod()): return {}
	for ang in [0.0, 0.3, -0.3, 0.55, -0.55]:
		var dir := fwd.rotated(Vector3.UP, ang)
		var first := -1.0
		var d := 1.5
		while d <= rng:
			var q := origin + dir * d
			if is_deep_water(q.x, q.z, 0.3):
				first = d
				break
			d += 0.5
		if first < 0.0: continue
		var want := minf(first + 3.0, rng)
		while want > first:
			var q2 := origin + dir * want
			if is_deep_water(q2.x, q2.z, 0.35): break
			want -= 0.5
		var pos := origin + dir * want
		pos.y = Layout.WATER_Y
		return {"pos": pos, "pool_id": "", "text": "Cast Line", "water": water_kind_at(pos.x, pos.z)}
	return {}

func _physics_process(delta: float) -> void:
	_scan_t -= delta
	if _scan_t > 0.0: return
	_scan_t = 0.08
	var me := Net.local_player()
	if me == null or session != null or (me.has_method("is_busy") and me.is_busy()) \
			or (me.has_method("is_input_locked") and me.is_input_locked()):
		cast_target.info = {}
		return
	# SPEC v21/v23: no "[E] Cast Line" prompt any more. Left click with the rod aims (see _input).
	cast_target.info = {}

# ======================================================================================== SPEC v23 aimed cast
## Left mouse with a rod selected: hold to aim, release to cast, right click (or Esc) cancels.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and aim == null and _can_aim():
				begin_aim()
				get_viewport().set_input_as_handled()
			elif not mb.pressed and aim != null:
				release_aim()
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and aim != null:
			cancel_aim()
			get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_ESCAPE and aim != null:
		cancel_aim()
		get_viewport().set_input_as_handled()

func _can_aim() -> bool:
	if session != null or not holding_rod(): return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not debug_fast: return false
	var me := Net.local_player()
	if me == null: return false
	for m in ["is_input_locked", "is_busy", "is_sitting", "is_swimming", "is_airborne"]:
		if me.has_method(m) and bool(me.call(m)): return false
	if bool(me.get("_build_mode")): return false
	if usable_rod().is_empty():
		Events.toast.emit("You need a Fishing Rod you can use.", "warn")
		return false
	return true

## Horizontal aim direction: the camera's facing (the character turns with it), else the character's.
func _aim_direction(me: Node3D) -> Vector3:
	if debug_aim_dir != Vector3.ZERO: return Vector3(debug_aim_dir.x, 0, debug_aim_dir.z).normalized()
	var cam := get_viewport().get_camera_3d()
	var d := Vector3.ZERO
	if cam: d = -cam.global_transform.basis.z
	d.y = 0.0
	if d.length_squared() < 0.0001:
		d = me.get_forward() if me.has_method("get_forward") else -me.global_transform.basis.z
		d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD

func aim_point_now() -> Vector3:
	var me := Net.local_player()
	if me == null: return Vector3.ZERO
	return FishingAim.aim_point(me.global_position, aim_dir, FishingAim.distance_for(aim_hold, int(aim_rod.get("tier", 1))))

func can_land(p: Vector3) -> bool:
	return FishingAim.can_land(_world, p)

## Starts the hold: wind-up pose, rod flex, indicator.
func begin_aim() -> void:
	var me := Net.local_player()
	if me == null: return
	aim_rod = usable_rod()
	aim_hold = 0.0
	aim_dir = _aim_direction(me)
	aim = FishingAim.new()
	aim.player = me
	aim.rod_tier = int(aim_rod.get("tier", 1))
	add_child(aim)
	_windup_pose(me, String(aim_rod.get("id", "fishing_rod")))
	_aim_posed = true
	_aim_still_t = 0.0
	_update_aim(0.0)
	FishingFx.sound("ui_click", me.global_position, -10.0, 0.8)
	cosmetic("aim", [aim.rod_tier, String(aim_rod.get("id", "fishing_rod"))])

## Wind-up: start the cast clip, ease into the back-swing, then hold it there until release.
func _windup_pose(p: Node3D, rod_id: String) -> void:
	if p == null or not p.has_method("_start_action"): return
	var clip := anim("cast")
	# lock_move false (P66): the player may walk away from the pose; FishingManager drops it as soon as they do
	var token := int(p.call("_start_action", clip, false, FishingModels.rod_model(rod_id), false))
	if p == Net.local_player(): _aim_token = token
	var model = p.get("model")
	if model == null or not model.has_method("set_action_speed"): return
	model.set_action_speed(0.9)
	var meta: Dictionary = CharacterModel.anim_meta(clip)
	var rel := float(meta.get("events", {}).get("release", meta.get("impact", 0.4)))
	var t_hold := maxf(0.12, CharacterModel.anim_length(clip) * rel - 0.16)
	get_tree().create_timer(t_hold / 0.9).timeout.connect(func() -> void:
		if is_instance_valid(p) and int(p.get("_action_token")) == token and model and is_instance_valid(model):
			model.set_action_speed(0.02))

func _update_aim(delta: float) -> void:
	var me := Net.local_player()
	if aim == null or me == null: return
	aim_hold += delta
	aim_dir = _aim_direction(me)
	var v = me.get("velocity")
	var moving: bool = v is Vector3 and Vector2((v as Vector3).x, (v as Vector3).z).length() > 0.4
	if moving:
		_aim_still_t = 0.0
		if _aim_posed: _drop_windup(me)
	else:
		_aim_still_t += delta
		if not _aim_posed and _aim_still_t > 0.12:
			_windup_pose(me, String(aim_rod.get("id", "fishing_rod")))
			_aim_posed = true
			cosmetic("aim_pose", [true, String(aim_rod.get("id", "fishing_rod"))])
		if me.has_method("face_towards"): me.face_towards(me.global_position + aim_dir)
	var p := aim_point_now()
	var ok := can_land(p)
	var pid := pool_at(p) if ok else ""
	aim.set_aim(p, ok, int(aim_rod.get("tier", 1)), pool_color(pid) if pid != "" else Color(0, 0, 0, 0))
	# AD round 79: the wind-up held the rod straight up; tip it ~20 degrees forward and down while aiming
	if _aim_posed and _rod_tilt == null and me.has_method("get_held_node"):
		var h = me.get_held_node()
		if h is Node3D and (h as Node3D).is_inside_tree():
			_rod_tilt = h
			_rod_tilt_orig = _rod_tilt.transform
			var tip0: Vector3 = _rod_tilt.global_transform * Vector3(0, 2.45, 0)
			var best := 0.0
			var best_score := -INF
			for sgn in [1.0, -1.0]:
				_rod_tilt.transform = _rod_tilt_orig
				_rod_tilt.rotate_object_local(Vector3.RIGHT, sgn * deg_to_rad(WINDUP_TIP_LOWER_DEG))
				var d: Vector3 = (_rod_tilt.global_transform * Vector3(0, 2.45, 0)) - tip0
				var score := d.dot(aim_dir) - d.y
				if score > best_score:
					best_score = score
					best = sgn
			_rod_tilt.transform = _rod_tilt_orig
			_rod_tilt.rotate_object_local(Vector3.RIGHT, best * deg_to_rad(WINDUP_TIP_LOWER_DEG))
	# rod flex: the tip bows back further as you wind up
	if _aim_posed and _aim_bend == null:
		var b = RodBend.new()
		_aim_bend = b if b.attach(me) else false
	if _aim_bend is RefCounted:
		var k := clampf(aim_hold / float(FishingAim.TUNING.fill_time), 0.0, 1.0)
		_aim_bend.set_bend(0.12 + 0.3 * k + 0.02 * sin(aim_hold * 9.0), -aim_dir)
	_aim_send_t -= delta
	if _aim_send_t <= 0.0:
		_aim_send_t = 0.12
		cosmetic("aimpt", [p.x, p.z, ok])

## Walking while aiming (P66): leave the wind-up, keep the rod in hand (the arc and ring stay live).
func _drop_windup(me: Node3D) -> void:
	if _rod_tilt and is_instance_valid(_rod_tilt): _rod_tilt.transform = _rod_tilt_orig
	_rod_tilt = null
	if _aim_bend is RefCounted: _aim_bend.release()
	_aim_bend = null
	if me.has_method("_end_action"): me.call("_end_action", true)
	var model = me.get("model")
	if model and model.has_method("set_held"): model.set_held(FishingModels.rod_model(String(aim_rod.get("id", "fishing_rod"))))
	_aim_posed = false
	cosmetic("aim_pose", [false, String(aim_rod.get("id", "fishing_rod"))])

func _end_aim_visuals() -> void:
	if aim and is_instance_valid(aim): aim.queue_free()
	aim = null
	if _rod_tilt and is_instance_valid(_rod_tilt): _rod_tilt.transform = _rod_tilt_orig
	_rod_tilt = null
	if _aim_bend is RefCounted: _aim_bend.release()
	_aim_bend = null

func cancel_aim() -> void:
	if aim == null: return
	_end_aim_visuals()
	var me := Net.local_player()
	if me and me.has_method("cancel_action"): me.cancel_action()
	if me and not _aim_posed:
		var model = me.get("model")
		if model and model.has_method("set_held"): model.set_held("")
	_aim_posed = false
	cosmetic("aim_end", [])

## Release: cast exactly at the ring (with the tier's small scatter), or a gentle "can't cast here".
func release_aim() -> FishingSession:
	if aim == null: return null
	var me := Net.local_player()
	var aimed := aim_point_now()
	var ok := can_land(aimed)
	_end_aim_visuals()
	if me == null or not ok:
		if me and me.has_method("cancel_action"): me.cancel_action()
		cosmetic("aim_end", [])
		if me:
			FishingFx.popup(aimed + Vector3(0, 0.8, 0), "Can't cast here", Color("f0b8a8"), 90, 0.3)
			FishingFx.sound("fail", aimed, -8.0)
		return null
	var landing := aimed if debug_no_scatter else FishingAim.scatter(aimed, int(aim_rod.get("tier", 1)), _rng)
	if not can_land(landing): landing = aimed
	var posed := _aim_posed
	_aim_posed = false
	if posed and "_action_lock_move" in me: me.set("_action_lock_move", true)    # plant the feet for the strike
	elif not posed:
		var model = me.get("model")
		if model and model.has_method("set_held"): model.set_held("")
	return start_fishing(me, {"pos": landing, "aimed": aimed, "pool_id": pool_at(landing), "water": water_kind_at(landing.x, landing.z),
		"from_aim": posed, "hold": aim_hold})

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("fishing_journal") and not e.is_echo():
		var me := Net.local_player()
		if journal_ui == null or not is_instance_valid(journal_ui):
			if me and me.has_method("is_input_locked") and me.is_input_locked(): return
			journal_ui = load("res://src/fishing/fishing_journal_ui.gd").new()
			get_tree().root.add_child(journal_ui)
		else:
			journal_ui.close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("fishing_bait") and not e.is_echo() and holding_rod() and session == null:
		var me2 := Net.local_player()
		if me2 and me2.has_method("is_input_locked") and me2.is_input_locked(): return
		cycle_bait()
		get_viewport().set_input_as_handled()

## Starts the cast flow for the local player. `info` from find_cast (or {} to look it up now).
func start_fishing(player: Node3D, info: Dictionary = {}) -> FishingSession:
	if session != null or player == null: return null
	if info.is_empty(): info = find_cast(player)
	if info.is_empty():
		Events.toast.emit("Face open water to cast your line.", "info")
		return null
	var rod := usable_rod()
	if rod.is_empty():
		Events.toast.emit("You need a Fishing Rod. The market stall sells them.", "warn")
		FishingFx.sound("fail")
		return null
	var s := FishingSession.new()
	s.manager = self
	s.player = player
	s.target = info.pos
	s.from_aim = bool(info.get("from_aim", false))
	s.pool_id = String(info.get("pool_id", ""))
	if s.pool_id != "":
		s.pool_type = pool_type(s.pool_id)
	s.water = String(info.get("water", water_kind_at(info.pos.x, info.pos.z)))
	s.at_spot = _near_spot(info.pos)
	s.rod_id = rod.id
	s.rod_tier = int(rod.tier)
	ToolWear.use(String(rod.id))   # v13 interiors hook: each cast wears the rod a little (Brann mends it; never breaks)
	s.bait_id = equipped_bait()
	s.bait_tier = FishingSpecies.bait_tier(s.bait_id)
	session = s
	s.ended.connect(_on_session_ended.bind(s))
	add_child(s)
	# SPEC v23: the host decides whether the landing point is fair and which pool (if any) it is in.
	_cast_seq += 1
	s.cast_seq = _cast_seq
	if Net.is_host() or not _net_active():
		var r := host_validate_cast(player.global_position, s.target, s.rod_tier, String(GameState.profile.get("name", "")))
		if not bool(info.get("from_aim", false)) and String(info.get("pool_id", "")) != "" and String(r.pool_id) == "":
			r.pool_id = String(info.pool_id)    # scripted casts (find_cast) aim at the pool centre themselves
		_apply_cast_result(s, bool(r.ok) or not bool(info.get("from_aim", false)), String(r.pool_id))
	else:
		_req_cast.rpc_id(1, s.cast_seq, s.target, s.rod_tier)
	s.run()
	if hud: hud.refresh()
	return s

func _on_session_ended(_result: String, s: FishingSession) -> void:
	if session == s: session = null
	if hud: hud.refresh()

func _near_spot(p: Vector3) -> bool:
	for s in spots:
		if Vector2(s.x - p.x, s.z - p.z).length() < 4.0: return true
	return false

func roll_fish(water: String, rod_tier: int, bait_tier: int, pool_bonus: int, ptype := "", table: Dictionary = {}) -> Dictionary:
	var sm := FishingPoolTypes.species_mult(ptype) if ptype != "" else {}
	for id in table.get("species", {}):
		sm[id] = float(sm.get(id, 1.0)) * float(table.species[id])
	return FishingSpecies.roll({"water": water, "hour": GameState.hour_float(), "weather": current_weather(),
		"rod_tier": rod_tier, "bait_tier": bait_tier, "pool_bonus": pool_bonus, "weather_mult": _weather_fish_mults(),
		"species_mult": sm}, _rng)

## Rolls the catch (size, XP, new species / personal best) WITHOUT granting anything. The catch showcase shows
## this, then grant_catch(info) puts it in the bag when the showcase ends (also when skipped or interrupted).
func prepare_catch(id: String, bait_id: String, pool_id: String, water: String) -> Dictionary:
	var sp := FishingSpecies.get_fish(id)
	var in_pool := pool_id != ""
	var size := FishingSpecies.roll_size(sp, FishingSpecies.bait_tier(bait_id), in_pool, _rng)
	if in_pool:   # SPEC v23: heavy pools grow bigger fish
		var sb := float(FishingPoolTypes.get_type(pool_type(pool_id)).get("size_bonus", 0.0))
		if sb > 0.0: size = snappedf(minf(float(sp.size[1]), size * (1.0 + sb)), 0.1)
	var xp := FishingSpecies.xp_for(sp, size, in_pool)
	var prev := FishingJournal.best(id)
	var new_species := FishingJournal.count(id) == 0
	return {"id": id, "size": size, "xp": xp, "stars": int(sp.stars), "tier": int(sp.tier), "in_pool": in_pool,
		"pool_id": pool_id, "water": water, "new_species": new_species, "new_best": size > prev and not new_species,
		"previous_best": prev, "bait": bait_id, "granted": false}

## Puts a prepared catch into the local player's bag: item, bait use, XP, journal, pool charge, signals.
## Idempotent per info dictionary (info.granted). Returns the info.
func grant_catch(info: Dictionary) -> Dictionary:
	if bool(info.get("granted", false)):
		return info
	info["granted"] = true
	var id := String(info.id)
	var bait_id := String(info.get("bait", ""))
	var pool_id := String(info.get("pool_id", ""))
	var in_pool := bool(info.get("in_pool", false))
	Inventory.add(id, 1)
	if bait_id != "": Inventory.remove(bait_id, 1)
	Skills.add_xp("fishing", int(info.xp))
	var rec := FishingJournal.record(id, float(info["size"]))
	info["new_species"] = rec.new_species
	info["new_best"] = rec.new_best
	info["previous_best"] = rec.previous_best
	if in_pool:
		if Net.is_host(): _host_pool_catch(pool_id)
		elif _net_active(): _req_pool_catch.rpc_id(1, pool_id)
	if bait_id != "" and Inventory.count(bait_id) == 0:
		Events.toast.emit("That was your last %s." % ItemDB.display_name(bait_id), "warn")
	fish_caught.emit(id, float(info["size"]))
	quest_fish_caught.emit(id, in_pool, bait_id)
	fish_landed.emit(info)
	if hud: hud.refresh()
	return info

## Rolls and grants in one go (no showcase): tests and scripted catches. Returns the info.
func complete_catch(id: String, bait_id: String, pool_id: String, water: String) -> Dictionary:
	var info := prepare_catch(id, bait_id, pool_id, water)
	FishingFx.sound("catch_rare" if (bool(info.in_pool) or int(info.stars) >= 3) else "catch")
	return grant_catch(info)

## The hooked fish leaps from the water into the player's arms. Awaitable.
func leap_fish_to(player: Node3D, from: Vector3, id: String) -> void:
	var sp := FishingSpecies.get_fish(id)
	var length := clampf(lerpf(float(sp.size[0]), float(sp.size[1]), 0.5) / 100.0 * 1.2, 0.3, 1.1)
	var m := FishingModels.fish(id, length)
	add_child(m)
	m.global_position = from
	FishingFx.splash(from + Vector3(0, 0.2, 0), 16, 1.0)
	FishingFx.sound("splash", from)
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(player) or not is_instance_valid(m): return
		var fwd: Vector3 = player.get_forward() if player.has_method("get_forward") else Vector3.ZERO
		var to := player.global_position + Vector3(0, 1.15, 0) + fwd * 0.35      # into the waiting hands
		var p := from.lerp(to, t)
		p.y += 1.9 * 4.0 * t * (1.0 - t)
		m.global_position = p
		m.rotation.y += 0.16 * (1.0 - t)
		m.rotation.z = sin(t * 20.0) * 0.3 * (1.0 - t * 0.6), 0.0, 1.0, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(m.queue_free)      # the catch showcase shows the fish from here on
	await tw.finished
	if is_instance_valid(player):
		FishingFx.splash(player.global_position + Vector3(0, 1.15, 0), 6, 0.5)

# ======================================================================================== items used
func _on_use_item(item_id: String, player: Node3D) -> void:
	if player == null or player != Net.local_player(): return
	if FishingItems.is_bait(item_id):
		equip_bait(item_id)
	elif FishingFinds.is_find_item(item_id):
		use_find_item(item_id)
	# Rod with nothing in focus: Gameplay toasts "look for water" (legacy) — once they hand over,
	# we answer here instead.
	elif ItemDB.get_item(item_id).get("tool", "") == "rod" and not DISABLE_LEGACY_GAMEPLAY_FISHING:
		Events.toast.emit("Face open water to cast your line.", "info")

func _on_panel_toggled(_panel: String, open: bool) -> void:
	if open and session != null and session.state in ["cast", "wait", "bite"]:
		session.abort()

# ======================================================================================== rare pools (host-authoritative)
func _pools() -> Dictionary:
	return GameState.world.fishing.pools

func _now() -> float:
	return GameState.day() * 1440.0 + GameState.hour_float() * 60.0

## Current (drifting) position of a pool. Deterministic from shared state, same on every peer.
func pool_pos(id: String) -> Vector3:
	var d: Dictionary = _pools().get(id, {})
	if d.is_empty(): return Vector3.ZERO
	var a := Vector3(float(d.ax), Layout.WATER_Y, float(d.az))
	var b := Vector3(float(d.bx), Layout.WATER_Y, float(d.bz))
	var t := (_now() - float(d.born)) / maxf(1.0, float(d.period))
	return a.lerp(b, 0.5 - 0.5 * cos(t * TAU))

## SPEC v23: strictly inside the ring (radius + the bobber's size). Just outside = ordinary water.
func pool_contains(id: String, p: Vector3) -> bool:
	if not _pools().has(id): return false
	var c := pool_pos(id)
	return Vector2(p.x - c.x, p.z - c.z).length() <= float(_pools()[id].get("radius", POOL_RADIUS)) + POOL_BOBBER_SLACK

## The pool whose ring contains p ("" = ordinary water). `who` (character name) skips pools that player can't fish
## any more (exhausted and already fished in its grace window). Nearest centre wins if rings overlap.
func pool_at(p: Vector3, who := "") -> String:
	var best := ""
	var best_d := INF
	if who == "": who = String(GameState.profile.get("name", ""))
	for id in _pools():
		if not pool_contains(id, p) or not _can_fish_pool_as(id, who): continue
		var c := pool_pos(id)
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func pool_type(id: String) -> String:
	var d: Dictionary = _pools().get(id, {})
	var t := String(d.get("ptype", ""))
	return t if t != "" else FishingPoolTypes.default_for_kind(String(d.get("kind", "shimmer")))

func pool_table(id: String) -> Dictionary:
	var t = _pools().get(id, {}).get("table", {})
	return t if t is Dictionary else {}

func pool_finds_mult(id: String) -> float:
	var d: Dictionary = _pools().get(id, {})
	return float(d.get("finds_mult", FishingPoolTypes.get_type(pool_type(id)).get("finds_mult", 1.0)))


func pool_bonus(id: String) -> int:
	return int(_pools().get(id, {}).get("bonus", 1)) if _pools().has(id) else 0

func pool_is_special(id: String) -> bool:
	return bool(_pools().get(id, {}).get("special", false))

func pool_color(id: String) -> Color:
	if _pools().has(id) and String(_pools()[id].get("ptype", "")) != "":
		return FishingPoolTypes.tint(String(_pools()[id].ptype))
	var k := String(_pools().get(id, {}).get("kind", "shimmer"))
	return FishingPoolVisual.KIND_COLORS.get(k, FishingPoolVisual.KIND_COLORS.shimmer)

## Public: [{id, pos, kind, label, special}] for minimap/quests/events.
func get_pools() -> Array:
	var out := []
	for id in _pools():
		var d: Dictionary = _pools()[id]
		out.append({"id": id, "pos": pool_pos(id), "kind": d.get("kind", "shimmer"), "label": d.get("label", ""), "special": d.get("special", false),
			"ptype": pool_type(id), "radius": float(d.get("radius", POOL_RADIUS)), "charges": int(d.get("charges", 0)), "exhausted": bool(d.get("exhausted", false)),
			"fishable": can_fish_pool(id)})       # false: this player has fished it out (hidden for them, P67a)
	return out

## EVENTS HOOK (host only). params (all optional):
##   kind "golden"|"shimmer"|"moon", pos Vector3 (snapped to water), radius 2.6, minutes 90,
##   charges 12, bonus 2 (tiers above bait), label "Golden Shoal", water "lake"|"river"|... (pick spot there)
## Returns the pool id ("" if not host or no water found).
func spawn_special_pool(params: Dictionary = {}) -> String:
	if not Net.is_host(): return ""
	var kind := String(params.get("kind", "golden"))
	var anchor = params.get("pos", null)
	var d := _make_pool(anchor, clampf(float(params.get("radius", 2.2)), POOL_RADIUS_MIN, POOL_RADIUS_MAX), String(params.get("water", "")))
	if d.is_empty(): return ""
	d.kind = kind
	d.special = true
	d.bonus = int(params.get("bonus", 2))
	d.charges = int(params.get("charges", 12))
	d.per_player = int(params.get("per_player", maxi(1, mini(int(d.charges), POOL_PER_PLAYER))))
	d.until = _now() + float(params.get("minutes", 90.0))
	d.label = String(params.get("label", "Golden Shoal" if kind == "golden" else "Shimmering Pool"))
	d.ptype = String(params.get("ptype", FishingPoolTypes.default_for_kind(kind)))
	if params.get("table", null) is Dictionary: d.table = params.table
	if params.has("finds_mult"): d.finds_mult = float(params.finds_mult)
	_pools()[d.id] = d
	_broadcast_pools()
	return d.id

## Events: end a special pool early (host only).
func remove_pool(id: String) -> void:
	if not Net.is_host() or not _pools().has(id): return
	_pools().erase(id)
	_broadcast_pools()

func _make_pool(anchor, radius: float, water := "", avoid_recent := true) -> Dictionary:
	var fs: Dictionary = GameState.world.fishing
	var candidates: Array = []
	if anchor is Vector3:
		candidates = [anchor]
	else:
		candidates = spots.duplicate()
		candidates.shuffle()
	for c in candidates:
		if water != "" and water_kind_at(c.x, c.z) != water: continue
		var clash := false
		for id in _pools():
			var p := pool_pos(id)
			if Vector2(p.x - c.x, p.z - c.z).length() < POOL_SPACING: clash = true
		if not (anchor is Vector3) and avoid_recent:     # SPEC v23: a depleted pool moves, so not where one just ran dry
			for r in fs.get("recent", []):
				if Vector2(float(r[0]) - c.x, float(r[1]) - c.z).length() < POOL_MOVE_MIN: clash = true
		if clash and not (anchor is Vector3): continue
		for attempt in 14:
			var a: Vector3 = c + Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-3.0, 3.0))
			if attempt == 13: a = c
			if not is_deep_water(a.x, a.z, 0.5): continue
			var dir := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
			var b := a + dir * _rng.randf_range(2.5, 5.0)
			var mid := (a + b) * 0.5
			if not (is_deep_water(b.x, b.z, 0.5) and is_deep_water(mid.x, mid.z, 0.5)):
				b = a
			if not (anchor is Vector3) and avoid_recent and _near_recent((a + b) * 0.5): continue
			var pt := FishingPoolTypes.pick_for_water(water_kind_at(a.x, a.z), _rng)
			var want_r := radius
			if not (anchor is Vector3) and radius == POOL_RADIUS:
				want_r = float(FishingPoolTypes.get_type(pt).get("radius", POOL_RADIUS))
			# P67c: the ring must sit in open water at both ends of its drift, and stays small on small water
			var fit := minf(_open_water(a), _open_water(b))
			var r_fit := clampf(minf(want_r, fit * 0.35), POOL_RADIUS_MIN, POOL_RADIUS_MAX)
			if fit < r_fit + 0.5 and attempt < 13: continue
			fs.seq = int(fs.get("seq", 0)) + 1
			radius = r_fit
			return {"id": "pool_%d" % fs.seq, "ptype": pt, "ax": a.x, "az": a.z, "bx": b.x, "bz": b.z, "born": _now(),
				"period": _rng.randf_range(40.0, 80.0), "until": _now() + _rng.randf_range(POOL_MIN_MINUTES, POOL_MAX_MINUTES),
				"kind": "shimmer", "bonus": 1, "charges": POOL_CHARGES, "per_player": POOL_PER_PLAYER, "radius": radius, "special": false,
				"label": "Shimmering Pool"}
	return {}

## Metres of deep water around p (up to 12 m), the shortest of 8 directions: how big a ring fits here.
func _open_water(p: Vector3) -> float:
	var best := 12.0
	for i in 8:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
		var d := 0.5
		while d < best:
			var q := p + dir * d
			if not is_deep_water(q.x, q.z, 0.4):
				break
			d += 0.5
		best = minf(best, d)
	return best

func _host_tick() -> void:
	if not Net.is_host(): return
	var fs: Dictionary = GameState.world.fishing
	var now := _now()
	var changed := false
	if not fs.has("respawn_at") or not (fs.respawn_at is Array): fs["respawn_at"] = []
	for id in _pools().keys():
		var pd: Dictionary = _pools()[id]
		if pd.get("exhausted", false):
			if float(pd.get("grace_until", 0.0)) <= now:
				_pools().erase(id)
				_remember_spot(pd)
				if not pd.get("special", false):
					fs.respawn_at.append(now + _rng.randf_range(POOL_RESPAWN_MIN, POOL_RESPAWN_MAX))
				changed = true
		elif float(pd.get("until", 0.0)) <= now:
			_pools().erase(id)
			if not pd.get("special", false):     # P67b: like a node: a timer, then somewhere else
				_remember_spot(pd)
				fs.respawn_at.append(now + _rng.randf_range(POOL_RESPAWN_MIN, POOL_RESPAWN_MAX))
			changed = true
	# respawn timers that are still running hold their slot empty
	var pending: Array = fs.respawn_at.filter(func(t): return float(t) > now)
	if pending.size() != fs.respawn_at.size():
		fs.respawn_at = pending
	var normal := pending.size()
	for id in _pools():
		if not _pools()[id].get("special", false): normal += 1
	var first_fill := normal == 0 and float(fs.get("next_spawn", 0.0)) == 0.0
	var rate := weather_mult("rare_pools")
	var want := mini(POOL_COUNT + (1 if rate >= 1.5 else 0), spots.size())
	while normal < want and now >= float(fs.get("next_spawn", 0.0)):
		var d := _make_pool(null, POOL_RADIUS)
		if d.is_empty(): d = _make_pool(null, POOL_RADIUS, "", false)    # small water: anywhere free beats nothing
		if d.is_empty(): break
		if first_fill:   # stagger lifetimes so they don't all move at once
			d.until = now + _rng.randf_range(20.0, POOL_MAX_MINUTES)
		_pools()[d.id] = d
		normal += 1
		changed = true
		if not first_fill:
			fs.next_spawn = now + _rng.randf_range(3.0, 12.0) / maxf(0.5, rate)
	if first_fill: fs.next_spawn = now
	if changed: _broadcast_pools()

## Host: someone (`who` = character name) landed a fish in pool `id`. Returns false if the catch doesn't count as a pool
## catch: pool gone, that player already took their POOL_PER_PLAYER catches (P67a), or it ran dry and they already had theirs.
func _host_pool_catch(id: String, who: String = "") -> bool:
	if not _pools().has(id): return false
	if who == "": who = String(GameState.profile.get("name", "host"))
	if not _can_fish_pool_as(id, who): return false
	var d: Dictionary = _pools()[id]
	if not (d.get("fished", null) is Dictionary): d["fished"] = {}
	d.fished[who] = _fished_by(d, who) + 1
	if not (d.get("fishers", null) is Dictionary): d["fishers"] = {}
	d.fishers[who] = true            # (kept for old readers: "has fished here")
	if not d.get("exhausted", false):
		d.charges = int(d.get("charges", 1)) - 1
		if int(d.charges) <= 0:
			d.exhausted = true
			d.grace_until = _now() + POOL_GRACE_MINUTES
	_broadcast_pools(id)
	return true

## Pool catches `who` has landed in this pool (old saves: "fishers" = one each).
static func _fished_by(d: Dictionary, who: String) -> int:
	var f = d.get("fished", null)
	if f is Dictionary and (f as Dictionary).has(who): return int(f[who])
	var o = d.get("fishers", null)
	return 1 if (o is Dictionary and (o as Dictionary).has(who)) else 0

func _near_recent(p: Vector3) -> bool:
	for r in GameState.world.fishing.get("recent", []):
		if Vector2(float(r[0]) - p.x, float(r[1]) - p.z).length() < POOL_MOVE_MIN: return true
	return false

## Last few spots where pools ran dry (a new pool won't appear within POOL_MOVE_MIN of them).
func _remember_spot(pd: Dictionary) -> void:
	var fs: Dictionary = GameState.world.fishing
	if not (fs.get("recent", null) is Array): fs["recent"] = []
	fs.recent.append([(float(pd.get("ax", 0)) + float(pd.get("bx", 0))) * 0.5, (float(pd.get("az", 0)) + float(pd.get("bz", 0))) * 0.5])
	while fs.recent.size() > POOL_RECENT: fs.recent.pop_front()

@rpc("any_peer", "call_remote", "reliable")
func _req_pool_catch(id: String) -> void:
	if Net.is_host():
		var peer := multiplayer.get_remote_sender_id()
		# SPEC v27: a catch takes a cast + a fight (several seconds) and happens within rod range of the pool
		if not Authority.rate(peer, "pool_catch", 0.34, 2.0, "fishing"): return
		var pd: Dictionary = _pools().get(id, {})
		if pd.has("ax"):
			var c := Vector3((float(pd.get("ax", 0)) + float(pd.get("bx", 0))) * 0.5, 0.0, (float(pd.get("az", 0)) + float(pd.get("bz", 0))) * 0.5)
			if not Authority.near(peer, c, 40.0, "fishing"): return
		host_claim_pool_catch(peer, id, Net.player_name(peer))

## Host: a remote player claims a pool catch. Only the pool their last host-validated cast landed in counts, once per cast
## (no claiming a pool you never cast into, no replaying one cast for many catches), and only while they still have
## catches left in it (P67a, per player). Returns whether it counted.
func host_claim_pool_catch(peer: int, id: String, who: String) -> bool:
	if String(_cast_pools.get(peer, "")) != id or id == "": return false
	_cast_pools.erase(peer)
	return _host_pool_catch(id, who)

## Host: remember which pool a validated cast landed in (tests use it to stand in for _req_cast).
func host_note_cast(peer: int, pool_id: String) -> void:
	_cast_pools[peer] = pool_id

## Local view: would a fish landed in this pool right now count as a pool catch for me?
func can_fish_pool(id: String) -> bool:
	return _can_fish_pool_as(id, String(GameState.profile.get("name", "")))

func _can_fish_pool_as(id: String, who: String) -> bool:
	if not _pools().has(id): return false
	var d: Dictionary = _pools()[id]
	var n := _fished_by(d, who)
	if not d.get("exhausted", false):
		return n < int(d.get("per_player", POOL_PER_PLAYER))
	return n == 0      # ran dry: anyone who never fished it still gets one catch in the grace window (SPEC v5)

func pool_is_exhausted(id: String) -> bool:
	return bool(_pools().get(id, {}).get("exhausted", false))

func _broadcast_pools(flash_id := "") -> void:
	var json := JSON.stringify(_pools())
	_apply_pools(json, flash_id)
	if _net_active():
		for pid in _ready_peers:
			_rpc_pools.rpc_id(pid, json, flash_id)

@rpc("authority", "call_remote", "reliable")
func _rpc_pools(json: String, flash_id: String) -> void:
	_apply_pools(json, flash_id)

func _apply_pools(json: String, flash_id := "") -> void:
	var d = JSON.parse_string(json)
	if d is Dictionary:
		GameState.world.fishing.pools = d
	for id in _pools():
		if bool(_pools()[id].get("exhausted", false)) and not _depleted_seen.has(id):
			_depleted_seen[id] = true
			pool_depleted.emit(id)
	_sync_pool_visuals()
	if flash_id != "" and pool_nodes.has(flash_id):
		pool_nodes[flash_id].flash()
	pools_changed.emit()

func _sync_pool_visuals() -> void:
	if not GameState.world.has("fishing"):
		GameState.world["fishing"] = {"pools": {}, "seq": 0, "next_spawn": 0.0}
	var pools := _pools()
	for id in pool_nodes.keys():
		if not pools.has(id):
			if is_instance_valid(pool_nodes[id]): pool_nodes[id].vanish()
			pool_nodes.erase(id)
			pool_removed.emit(id)
	for id in pool_nodes.keys():      # P67a: a pool I've fished out is gone for me (others still see it)
		if pools.has(id) and not can_fish_pool(id):
			if is_instance_valid(pool_nodes[id]): pool_nodes[id].vanish()
			pool_nodes.erase(id)
			pool_removed.emit(id)
	for id in pools:
		if not can_fish_pool(id): continue
		if pool_nodes.has(id) and is_instance_valid(pool_nodes[id]):
			pool_nodes[id].set_exhausted(bool(pools[id].get("exhausted", false)))
		if not pool_nodes.has(id):
			var d: Dictionary = pools[id]
			var v := FishingPoolVisual.new()
			v.setup(id, String(d.get("kind", "shimmer")), float(d.get("radius", POOL_RADIUS)), pool_type(id))
			v.name = id
			add_child(v)
			v.set_exhausted(bool(d.get("exhausted", false)))
			v.global_position = pool_pos(id) + Vector3(0, 0.0, 0)
			pool_nodes[id] = v
			pool_spawned.emit(id, String(d.get("kind", "shimmer")), v.global_position)

func _process(delta: float) -> void:
	if aim != null:
		if session != null or not holding_rod() or Net.local_player() == null:
			cancel_aim()
		else:
			_update_aim(delta)
	for id in pool_nodes:
		var v: Node3D = pool_nodes[id]
		if is_instance_valid(v): v.global_position = pool_pos(id)

func _on_time_changed(_day: int, _minute: int) -> void:
	if Net.is_host(): _host_tick()

func _on_peer_ready(peer_id: int) -> void:
	if peer_id == Net.my_id() or peer_id == multiplayer.get_unique_id(): return
	_ready_peers[peer_id] = true
	_rpc_pools.rpc_id(peer_id, JSON.stringify(_pools()), "")

func _on_peer_gone(peer_id: int) -> void:
	_ready_peers.erase(peer_id)
	_remote_aim_end(peer_id)
	if _remote_lines.has(peer_id):
		if is_instance_valid(_remote_lines[peer_id]): _remote_lines[peer_id].queue_free()
		_remote_lines.erase(peer_id)

func _net_active() -> bool:
	var mp := multiplayer.multiplayer_peer
	return mp != null and not (mp is OfflineMultiplayerPeer) and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# ======================================================================================== co-op cosmetics
## Lets friends see your bobber, line, bite splash and the fish leaping out. Relayed by the host.
func cosmetic(kind: String, args: Array) -> void:
	if not _net_active(): return
	if Net.is_host():
		for pid in _ready_peers:
			_rpc_cosmetic_down.rpc_id(pid, Net.my_id(), kind, args)
	else:
		_rpc_cosmetic_up.rpc_id(1, kind, args)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_cosmetic_up(kind: String, args: Array) -> void:
	if not Net.is_host(): return
	var sender := multiplayer.get_remote_sender_id()
	_show_cosmetic(sender, kind, args)
	for pid in _ready_peers:
		if pid != sender: _rpc_cosmetic_down.rpc_id(pid, sender, kind, args)

@rpc("authority", "call_remote", "reliable")
func _rpc_cosmetic_down(peer_id: int, kind: String, args: Array) -> void:
	_show_cosmetic(peer_id, kind, args)

func _show_cosmetic(peer_id: int, kind: String, args: Array) -> void:
	if peer_id == Net.my_id(): return
	var p: Node3D = Net.player_nodes.get(peer_id, null)
	if p == null or not is_instance_valid(p): return
	var line: FishingLine = _remote_lines.get(peer_id, null)
	match kind:
		"aim":       # a friend starts winding up: wind-up pose + their indicator
			_remote_aim_end(peer_id)
			var ra := FishingAim.new()
			ra.player = p
			ra.rod_tier = int(args[0])
			ra.set_aim(p.global_position, false, int(args[0]))
			ra.visible = false
			add_child(ra)
			_remote_aims[peer_id] = ra
			_windup_pose(p, String(args[1]) if args.size() > 1 else "fishing_rod")
			return
		"aim_pose":   # a friend walks while aiming (pose off, rod in hand) or stops again (wind-up back)
			if bool(args[0]):
				_windup_pose(p, String(args[1]))
			else:
				if p.has_method("_end_action"): p.call("_end_action", false)
				var pm2 = p.get("model")
				if pm2 and pm2.has_method("set_held"): pm2.set_held(FishingModels.rod_model(String(args[1])))
			return
		"aimpt":
			var a2: FishingAim = _remote_aims.get(peer_id, null)
			if a2 and is_instance_valid(a2):
				a2.visible = true
				a2.set_aim(Vector3(float(args[0]), Layout.WATER_Y, float(args[1])), bool(args[2]), a2.rod_tier)
			return
		"aim_end":
			_remote_aim_end(peer_id)
			if p.has_method("_end_action"): p.call("_end_action", false)
			return
		"cast":
			_remote_aim_end(peer_id)
			var pm = p.get("model")
			if pm and pm.has_method("set_action_speed"): pm.set_action_speed(1.4)
			if line and is_instance_valid(line): line.queue_free()
			line = FishingLine.new()
			line.setup(p)
			add_child(line)
			_remote_lines[peer_id] = line
			var to := Vector3(float(args[0]), float(args[1]), float(args[2]))
			get_tree().create_timer(0.42).timeout.connect(func() -> void:
				if is_instance_valid(line): line.cast_to(to, 0.5))
		"bite":
			if line and is_instance_valid(line): line.bite()
		"fight":
			if line and is_instance_valid(line): line.fight()
		"catch":
			if line and is_instance_valid(line):
				var from := line.bobber.global_position
				line.reel_in(0.5)
				leap_fish_to(p, from, String(args[0]))
		"find":   # a friend shows off a find (boot, chest, bottle...): pose + the object, no camera or caption for us
			FishingShowcase.start(self, p, {"custom": true, "model": FishingFindModels.model(String(args[0]), String(args[1])),
				"name": "", "stars": 1, "camera": false}, true)
		"show":   # a friend presents their catch: the fish in their hands with its effects, no camera or caption for us
			FishingShowcase.start(self, p, {"id": String(args[0]), "size": float(args[1])}, true)
		"end":
			if line and is_instance_valid(line):
				var l := line
				_remote_lines.erase(peer_id)
				if l.state in ["float", "fight", "fly"]:
					await l.reel_in(0.45)
				if is_instance_valid(l): l.queue_free()

func _remote_aim_end(peer_id: int) -> void:
	if _remote_aims.has(peer_id):
		if is_instance_valid(_remote_aims[peer_id]): _remote_aims[peer_id].queue_free()
		_remote_aims.erase(peer_id)

# ======================================================================================== SPEC v23 host validation
## Host: is this landing point fair, and which pool is it in? peer_pos = the caster's position on the host.
## Fair = a bobber can float there and it is within the rod's max range (+ scatter + a little lag slack).
func host_validate_cast(peer_pos: Vector3, landing: Vector3, rod_tier: int, who := "") -> Dictionary:
	var reach := FishingAim.range_for(rod_tier).y + FishingAim.scatter_radius(rod_tier) + 1.5
	var dist := Vector2(landing.x - peer_pos.x, landing.z - peer_pos.z).length()
	var ok := can_land(landing) and dist <= reach
	return {"ok": ok, "pool_id": pool_at(landing, who) if ok else ""}

@rpc("any_peer", "call_remote", "reliable")
func _req_cast(seq: int, landing: Vector3, rod_tier: int) -> void:
	if not Net.is_host(): return
	var sender := multiplayer.get_remote_sender_id()
	# SPEC v27: a cast takes a wind-up and a flight; more than ~1 a second is not a person casting
	if not Authority.rate(sender, "fish_cast", 1.0, 3.0, "fishing"):
		_rpc_cast_result.rpc_id(sender, seq, false, "")
		return
	var pnode: Node3D = Net.player_nodes.get(sender, null)
	var pos: Vector3 = pnode.global_position if pnode and is_instance_valid(pnode) else landing
	var r := host_validate_cast(pos, landing, clampi(rod_tier, 1, 5), Net.player_name(sender))
	_cast_pools[sender] = String(r.pool_id)          # the one pool this cast may claim a catch from
	_rpc_cast_result.rpc_id(sender, seq, bool(r.ok), String(r.pool_id))

@rpc("authority", "call_remote", "reliable")
func _rpc_cast_result(seq: int, ok: bool, pool_id: String) -> void:
	if session and session.cast_seq == seq:
		_apply_cast_result(session, ok, pool_id)

func _apply_cast_result(s: FishingSession, ok: bool, pool_id: String) -> void:
	s.validated = true
	s.valid = ok
	s.pool_id = pool_id
	s.pool_type = pool_type(pool_id) if pool_id != "" else ""

# ======================================================================================== SPEC v23 finds
func _finds_data() -> Dictionary:
	FishingJournal.equipped_bait()     # makes sure profile.fishing exists
	var fd = GameState.profile.get("fishing", null)
	if not (fd is Dictionary): return {}
	if not (fd.get("finds", null) is Dictionary): fd["finds"] = {}
	var f: Dictionary = fd.finds
	for k in ["count", "notes", "returned"]:
		if not (f.get(k, null) is Dictionary): f[k] = {}
	return f

## Context for FishingFinds.roll: seasons on today, lost items still findable, recipes not learned, notes unseen.
func finds_context(in_pool: bool, pool_id: String, bait_tier: int) -> Dictionary:
	var fd := _finds_data()
	var returned: Dictionary = fd.get("returned", {})
	var seen: Dictionary = fd.get("notes", {})
	var lost_open: Array = []
	for l in FishingFinds.LOST_ITEMS:
		if not returned.has(l[0]) and Inventory.count(String(l[0])) == 0:
			lost_open.append(String(l[0]))
	var recipes_open: Array = []
	for r in FishingFinds.BOTTLE_RECIPES:
		if not Recipes.is_learned(String(r[0])) and Inventory.count("recipe_card_" + String(r[0])) == 0:
			recipes_open.append(String(r[0]))
	var unseen: Array = []
	for n in FishingFinds.BOTTLE_NOTES:
		if not seen.has(n[0]) and Inventory.count("bottle_" + String(n[0])) == 0: unseen.append(String(n[0]))
	return {"in_pool": in_pool, "finds_mult": pool_finds_mult(pool_id) if in_pool else 1.0, "bait_tier": bait_tier,
		"seasons": FishingFinds.active_seasons(), "lost_open": lost_open, "recipes_open": recipes_open, "notes_unseen": unseen}

## Called when a bite is hooked: {} = a fish, else the find that is on the line.
var debug_force_find: Dictionary = {}   # tests / screenshots: the next hooked bite is this find

func roll_find(in_pool: bool, pool_id: String, bait_tier: int) -> Dictionary:
	if not debug_force_find.is_empty():
		var f := debug_force_find.duplicate(true)
		debug_force_find = {}
		return f
	return FishingFinds.roll(finds_context(in_pool, pool_id, bait_tier), _rng)

## Showcase info for a find (FishingShowcase custom mode: own model, caption and pose timings; it grants nothing).
func find_showcase_info(f: Dictionary) -> Dictionary:
	var pose: Dictionary = f.get("pose", {})
	var stars: int = {"junk": 1, "lost": 2, "seasonal": 3, "bottle": 3, "treasure": 4}.get(String(f.get("cat", "junk")), 1)
	return {"custom": true, "id": String(f.get("id", "")), "model": FishingFindModels.model(String(f.get("model", "")), String(f.get("id", ""))),
		"name": String(f.get("name", "")), "stars": stars, "rarity": String(f.get("caption", "")) if String(f.get("caption", "")) != "" else String(pose.get("line", "")),
		"badge": String(pose.get("badge", "")), "camera": true, "times": pose.get("times", {}),
		"tilt_to_camera": true, "no_halo": true}     # AD round 79: push in for every find, tilt it to the camera, no glow behind

## Puts a find into the local player's bag (and party copies, SPEC v21). Idempotent per dict (f.granted).
func grant_find(f: Dictionary, pos := Vector3.ZERO) -> Dictionary:
	if bool(f.get("granted", false)): return f
	f["granted"] = true
	for it in f.get("items", []):
		if ItemDB.has(String(it[0])): Inventory.add(String(it[0]), int(it[1]))
	Skills.add_xp("fishing", FIND_XP)
	var fd := _finds_data()
	if not fd.is_empty():
		fd.count[String(f.id)] = int(fd.count.get(String(f.id), 0)) + 1
	var bait_id := String(f.get("bait", ""))
	if bait_id != "": Inventory.remove(bait_id, 1)
	match String(f.get("cat", "")):
		"bottle":
			if String(f.get("note_id", "")) != "":
				Events.toast.emit("A note in a bottle! Use it from your bag to read it.", "good")
			elif String(f.get("recipe", "")) != "":
				Events.toast.emit("A recipe card! Use it from your bag to learn it.", "good")
		"lost":
			var l := FishingFinds.lost_item(String(f.id))
			if not l.is_empty():
				Events.toast.emit("This belongs to someone. Give it back to %s." % _npc_name(String(l[1])), "info")
		"treasure":
			Events.toast.emit("Treasure! %s" % String(f.get("caption", "")), "good")
	find_landed.emit(f)
	_share_find(f, pos)
	if hud: hud.refresh()
	return f

## SPEC v21 via Content's shared loot relay: party members present get identical items (individual otherwise).
func _share_find(f: Dictionary, pos: Vector3) -> void:
	const CM := "res://src/content/content_manager.gd"
	const CP := "res://src/content/content_party.gd"
	if not _net_active() or not ResourceLoader.exists(CM) or not ResourceLoader.exists(CP): return
	if not load(CP).in_party(Net.my_id()): return
	var cm = load(CM).instance()
	if cm and cm.has_method("share_loot"):
		cm.share_loot("find:" + String(f.get("id", "")), {"items": f.get("items", []), "rares": [], "skill": "fishing", "xp": 0}, [Net.my_id()], pos)

## Using a find-related item from the bag: count a coin pouch, read a bottle note, learn a recipe card.
func use_find_item(item_id: String) -> void:
	var it := ItemDB.get_item(item_id)
	if item_id == "old_coin_pouch":
		if Inventory.remove(item_id, 1):
			Inventory.add_coins(int(it.get("coins", 60)))
			Events.toast.emit("You count out %d old coins." % int(it.get("coins", 60)), "good")
	elif item_id.begins_with("recipe_card_"):
		learn_card(item_id)
	elif item_id.begins_with("bottle_note_"):
		var nid := item_id.trim_prefix("bottle_")
		var n := FishingFinds.note(nid)
		if n.is_empty(): return
		var fd := _finds_data()
		if not fd.is_empty(): fd.notes[nid] = int(Time.get_unix_time_from_system())
		show_note(String(n[1]), String(n[2]))
	elif not FishingFinds.lost_item(item_id).is_empty():
		Events.toast.emit("This belongs to %s. Give it to them as a gift." % _npc_name(String(FishingFinds.lost_item(item_id)[1])), "info")

func learn_card(item_id: String) -> bool:
	var rid := item_id.trim_prefix("recipe_card_")
	if Recipes.is_learned(rid):
		Events.toast.emit("You already know this recipe.", "info")
		return false
	if not Inventory.remove(item_id, 1): return false
	if not (GameState.profile.get("unlocks", null) is Dictionary): GameState.profile["unlocks"] = {}
	var unl: Dictionary = GameState.profile.unlocks
	if not (unl.get("recipes", null) is Array): unl["recipes"] = []
	if not (rid in unl.recipes): unl.recipes.append(rid)
	var r := FishingFinds.bottle_recipe(rid)
	Events.toast.emit("Recipe learned: %s" % (ItemDB.display_name(String(r[3])) if not r.is_empty() else rid), "good")
	FishingFx.sound("catch_rare")
	return true

## A small paper note on screen (bottle notes). Click or any key closes it.
func show_note(title: String, text: String) -> void:
	var n = load("res://src/fishing/fishing_note_ui.gd").new()
	n.title = title
	n.body = text
	get_tree().root.add_child(n)

func _npc_mgr() -> Node:
	var m := get_tree().get_first_node_in_group("npc_manager")
	return m if m else get_node_or_null("../NPCs")

func _npc_name(npc_id: String) -> String:
	var m := _npc_mgr()
	if m and m.has_method("npc_data"):
		var full := String((m.npc_data(npc_id) as Dictionary).get("name", ""))
		if full != "": return full.split(" ")[0]
	return npc_id.capitalize()

func _hook_npcs() -> void:
	var m := _npc_mgr()
	if m and m.has_signal("gift_given") and not m.is_connected("gift_given", _on_gift_given):
		m.connect("gift_given", _on_gift_given)

## A lost item given back to its owner: a small favour (friendship, coins or a little gift, a thank-you).
func _on_gift_given(npc_id: String, item_id: String, _reaction: String) -> void:
	return_lost_item(npc_id, item_id, true)

## Returns true if this was that villager's lost item. `consumed` = the gift already took it from the bag.
func return_lost_item(npc_id: String, item_id: String, consumed := false) -> bool:
	var l := FishingFinds.lost_item(item_id)
	if l.is_empty() or String(l[1]) != npc_id: return false
	var fd := _finds_data()
	if fd.is_empty() or (fd.returned as Dictionary).has(item_id): return false
	if not consumed and not Inventory.remove(item_id, 1): return false
	fd.returned[item_id] = int(Time.get_unix_time_from_system())
	var reward: Dictionary = l[5]
	var m := _npc_mgr()
	if m and m.has_method("add_friendship"): m.add_friendship(npc_id, int(reward.get("friendship", 0)))
	if int(reward.get("coins", 0)) > 0: Inventory.add_coins(int(reward.coins))
	for it in reward.get("items", []):
		if ItemDB.has(String(it[0])): Inventory.add(String(it[0]), int(it[1]))
	if m and m.has_method("say") and not consumed: m.say(npc_id, String(l[4]))   # via the talk menu the dialogue box shows it
	Events.toast.emit("%s is so glad to have it back." % _npc_name(npc_id), "good")
	return true

## SPEC v23: bottle recipes + junk recycling (workbench "Recycling") join Gameplay's recipe list at runtime, so their
## file needs no edit. Skips ids that already exist (Fisherman's Stew is already a quest recipe) and missing items.
static func register_find_recipes() -> int:
	var n := 0
	Recipes.all()
	for r in FishingFinds.recipes():
		if Recipes._by_id.has(r.id): continue
		var ok := ItemDB.has(String(r.output.item))
		for k in r.inputs:
			if not ItemDB.has(String(k)): ok = false
		if not ok: continue
		r["name"] = ItemDB.display_name(String(r.output.item))
		Recipes._all.append(r)
		Recipes._by_id[r.id] = r
		n += 1
	return n
