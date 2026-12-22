class_name InteriorsManager
extends Node3D
## Runtime for the walk-in village buildings (DESIGN v13). World part "Interiors" (/root/Main/WorldRoot/Interiors, group
## `interiors`). The buildings themselves are built by WorldVillage through VillageInteriors.build_site().
##  - which building the local player is in: cut-away fade, camera interior mode, indoor audio
##  - registers the smith / chef / dice panels with the HUD and the keeper services in villager talk
##  - NPC door routing + floor height hooks
##  - the tailor's live mirror, the tavern dice table (dice on the table, villagers playing, the player's seat)
## Everything here acts on the local player's own bag and profile (inventories are client-owned, like the shop).

signal entered_building(site_id: String)
signal left_building(site_id: String)
signal tool_repaired(item_id: String)
signal manual_bought(tier: int)
signal recipe_learned(recipe_id: String)
signal dice_game_finished(won: bool)

const KEEPERS := {"smithy": "brann", "store": "fennick", "tailor": "posy", "tavern": "marigold"}
const CHEF_IDS := ["tansy", "chef", "marigold"]
const NEAR := 70.0

var current: Node3D = null             # VillageBuilding the local player is inside
var _excluded: Array = []
var _night_cd := 0.0
var _night := 0.0
var _panels_done := false
var _mirror: Dictionary = {}           # {vp, cam, glass, holder}
var _dice: Dictionary = {}             # {table: Node3D, a: MeshInstance3D, b: MeshInstance3D, t, cd}
var _sitting := false

func _ready() -> void:
	add_to_group("interiors")
	NpcPlaces.portal_hook = Callable(self, "_portal")
	NpcPlaces.floor_hook = VillageInteriors.floor_y
	NpcManager.service_hook = Callable(self, "_services")
	Events.world_ready.connect(_on_world_ready)
	Events.ui_panel_toggled.connect(_on_panel_toggled)
	_setup_fixtures.call_deferred()

func _exit_tree() -> void:
	if NpcPlaces.portal_hook.get_object() == self: NpcPlaces.portal_hook = Callable()
	if NpcManager.service_hook.get_object() == self: NpcManager.service_hook = Callable()
	NpcPlaces.floor_hook = Callable()

func buildings() -> Array:
	return VillageInteriors.buildings.filter(func(b): return is_instance_valid(b) and b.is_inside_tree())

func _on_world_ready() -> void:
	_register_panels()

func _register_panels() -> void:
	if _panels_done: return
	var hud := get_node_or_null("../HUD")
	if hud == null or not hud.has_method("register_panel"): return
	hud.register_panel("smith", "res://src/interiors/ui/ui_smith_panel.gd")
	hud.register_panel("chef", "res://src/interiors/ui/ui_chef_panel.gd")
	hud.register_panel("dice", "res://src/interiors/ui/ui_dice_panel.gd")
	hud.register_panel("pairs", "res://src/interiors/ui/ui_pairs_panel.gd")
	_panels_done = true

func local_player() -> Node3D:
	var me := Net.local_player() as Node3D
	if me == null:   # labs and tests: a stand-in in group local_player
		me = get_tree().get_first_node_in_group("local_player") as Node3D
	return me

func is_inside(pos: Vector3) -> bool:
	return VillageInteriors.building_at(pos) != null

func site_at(pos: Vector3) -> String:
	var b := VillageInteriors.building_at(pos)
	return String(b.get("site_id")) if b else ""

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if not _panels_done: _register_panels()
	_night_cd -= delta
	if _night_cd <= 0.0:
		_night_cd = 1.0
		_update_night()
	var me := local_player()
	var now: Node3D = null
	if me:
		var p := me.global_position
		for b in buildings():
			if b.global_position.distance_to(p) > NEAR: continue
			if b.contains(p, 0.1 if b == current else -0.1):
				now = b
				break
	if now != current:
		_set_current(now)
	var cam := get_viewport().get_camera_3d()
	var focus: Vector3 = me.global_position + Vector3(0, 1.0, 0) if me else Vector3.ZERO
	for b in buildings():
		if b == current or (me and b.global_position.distance_to(me.global_position) < NEAR):
			b.update_cutaway(delta, cam, focus)
	_update_mood(delta, me)
	_update_mirror(me)
	_update_dice(delta)

## Interior mood: while the local player is inside, the outdoor ambient light is scaled down to the room's level so the
## fire, lamps and candles carry the scene (smithy and tavern dim, kitchen bright). Restored on leaving. The sky cycle
## rewrites the ambient energy as time passes, so we scale whatever value it last set.
var _mood := 1.0
var _amb_written := -1.0
var _amb_base := -1.0

var _env_cache: Environment = null

func _environment() -> Environment:
	if _env_cache: return _env_cache
	var w := get_node_or_null("../World")
	var sky = w.get("sky") if w else null
	if sky and sky.get("env") is Environment:
		_env_cache = sky.get("env")
		return _env_cache
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if (we as WorldEnvironment).environment:
			_env_cache = (we as WorldEnvironment).environment
			return _env_cache
	return null

func _update_mood(delta: float, me: Node3D) -> void:
	var want := 1.0
	if current and me: want = float(current.ambient_at(me.global_position))
	if is_equal_approx(_mood, 1.0) and is_equal_approx(want, 1.0) and _amb_written < 0.0: return
	_mood = move_toward(_mood, want, delta * 0.9)
	var env := _environment()
	if env == null: return
	if _amb_written < 0.0 or not is_equal_approx(env.ambient_light_energy, _amb_written):
		_amb_base = env.ambient_light_energy          # someone else (sky cycle, weather) set a new value
	if is_equal_approx(_mood, 1.0) and is_equal_approx(want, 1.0):
		env.ambient_light_energy = _amb_base
		_amb_written = -1.0
		return
	_amb_written = _amb_base * _mood
	env.ambient_light_energy = _amb_written

func _set_current(b: Node3D) -> void:
	var old := current
	if old and is_instance_valid(old): old.inside = false
	var cam = _player_camera()
	if cam and cam.has_method("set_interior") and old != null:
		cam.set_interior(false, _excluded)
	_excluded.clear()
	current = b
	if (b != null) != (old != null):
		HouseFx.audio("set_indoors", [b != null])
	if old: left_building.emit(String(old.get("site_id")))
	if b:
		b.inside = true
		if cam and cam.has_method("set_interior"):
			for body in b.bodies(): _excluded.append((body as StaticBody3D).get_rid())
			cam.set_interior(true, _excluded)
		entered_building.emit(String(b.get("site_id")))

func _player_camera() -> Node:
	var me := local_player()
	return me.get("camera") as Node if me else null

func _update_night() -> void:
	var h := GameState.hour_float()
	_night = clampf(smoothstep(17.6, 19.4, h) + (1.0 - smoothstep(5.4, 7.0, h)), 0.0, 1.0)
	var w := get_node_or_null("../World")
	if w and w.has_method("is_night") and _night < 0.05 and w.is_night(): _night = 1.0
	if get_node_or_null("../Housing") == null:
		HouseKit.set_night(_night)      # window glow (the Housing manager does this in the full world)
	for b in buildings():
		b.set_night(_night)

# ------------------------------------------------------------------ NPC hooks
## Route helper: when exactly one end of a walk is inside a building, pass through its nearest entrance.
func _portal(a: Vector3, b: Vector3) -> PackedVector3Array:
	var ba := VillageInteriors.building_at(a, 0.3)
	var bb := VillageInteriors.building_at(b, 0.3)
	var out := PackedVector3Array()
	if ba == bb: return out
	if ba != null and bb == null:
		var e: Array = ba.entry_points(a)
		# inside -> threshold -> outside, then a normal route from there is taken by the next repath
		out.append(e[1]); out.append(e[0]); out.append(b)
		return out
	if bb != null and ba == null:
		var e2: Array = bb.entry_points(b)
		out.append(e2[0]); out.append(e2[1]); out.append(b)
		return out
	var ea: Array = ba.entry_points(a)
	var eb: Array = bb.entry_points(b)
	out.append(ea[1]); out.append(ea[0]); out.append(eb[0]); out.append(eb[1]); out.append(b)
	return out

func _npcs() -> Node:
	return get_node_or_null("../NPCs")

## Keeper services offered in talk, only while the keeper is in (or at the door of) their own building.
func _services(npc_id: String) -> Array:
	var out: Array = []
	var npcs := _npcs()
	var v: Node3D = npcs.get_npc(npc_id) if npcs and npcs.has_method("get_npc") else null
	if v == null: return out
	var site := ""
	var b := VillageInteriors.building_at(v.global_position, 1.2)
	if b: site = String(b.get("site_id"))
	if npc_id == KEEPERS.smithy and site == "smithy":
		out.append({"text": "Can you repair my tools?", "panel": "smith", "data": {"tab": "repair"}})
		out.append({"text": "Show me your tool manuals.", "panel": "smith", "data": {"tab": "manuals"}})
	elif npc_id == KEEPERS.store and site == "store":
		out.append({"text": "I'd like to buy something.", "panel": "shop", "data": {"tab": "buy"}})
		out.append({"text": "I have things to sell.", "panel": "shop", "data": {"tab": "sell"}})
	elif npc_id == KEEPERS.tailor and site == "tailor":
		out.append({"text": "I'd like a new look.", "panel": "wardrobe", "data": {}})
	if npc_id == chef_id() and site == "tavern":
		out.append({"text": "Teach me a recipe.", "panel": "chef", "data": {}})
	return out

func chef_id() -> String:
	var npcs := _npcs()
	if npcs and npcs.has_method("npc_ids"):
		var ids: Array = npcs.npc_ids()
		for c in CHEF_IDS:
			if c in ids: return c
	return ""

## [npc id, display name, friendship level 1..5] of whoever teaches recipes.
func chef_info() -> Array:
	var id := chef_id()
	var npcs := _npcs()
	if id == "" or npcs == null: return ["", "The chef", 1]
	var d: Dictionary = npcs.npc_data(id) if npcs.has_method("npc_data") else {}
	return [id, String(d.get("name", "The chef")).get_slice(" ", 0), int(npcs.friendship_level(id))]

# ------------------------------------------------------------------ fixtures that need runtime (mirror, dice)
func _setup_fixtures() -> void:
	for b in buildings():
		for k in b.fixture_nodes:
			var holder: Node3D = b.fixture_nodes[k]
			if holder.has_meta("mirror"): _setup_mirror(holder)
			if holder.has_meta("dice_table"): _setup_dice(holder)

## Live mirror: a low-resolution camera behind the glass, mirrored about the glass plane, shown on the glass.
## Only renders while the local player is within 7 m and in front of it.
func _setup_mirror(holder: Node3D) -> void:
	var glass := holder.find_child("Glass*", true, false) as MeshInstance3D
	if glass == null: return
	var vp := SubViewport.new()
	vp.name = "MirrorView"
	vp.size = Vector2i(288, 576)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.05
	cam.far = 14.0
	vp.add_child(cam)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D view : source_color, filter_linear;
uniform float on = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	// glass quad: x -0.48..0.48, y 0.2..2.1 (model space); flip u so it reads as a mirror
	vec2 uv = vec2(0.5 - lp.x / 0.96, 1.0 - (lp.y - 0.2) / 1.9);
	vec3 refl = texture(view, clamp(uv, 0.0, 1.0)).rgb;
	vec3 idle = mix(vec3(0.62, 0.74, 0.8), vec3(0.8, 0.88, 0.9), uv.y);
	float sheen = smoothstep(0.35, 0.0, abs(uv.x + uv.y * 0.6 - 0.75)) * 0.08;
	ALBEDO = mix(idle, refl * 0.94 + vec3(0.03, 0.04, 0.05), on) + sheen;
}"""
	m.shader = sh
	m.set_shader_parameter("view", vp.get_texture())
	glass.material_override = m
	_mirror = {"vp": vp, "cam": cam, "glass": glass, "holder": holder, "mat": m, "on": 0.0}

func _update_mirror(me: Node3D) -> void:
	if _mirror.is_empty(): return
	var holder: Node3D = _mirror.holder
	if not is_instance_valid(holder): return
	var vp: SubViewport = _mirror.vp
	var want := false
	var gp := holder.to_global(Vector3(0, 1.15, -0.03))
	var normal := -(holder.global_transform.basis.z).normalized()      # the glass faces the model's -Z
	if me and me.global_position.distance_to(gp) < 7.0 and (me.global_position - gp).dot(normal) > 0.1 and current != null:
		want = true
		# virtual eye: the main camera reflected through the glass plane would need an oblique frustum; a fixed eye
		# behind the glass looking out along the normal gives a stable, flattering full-length view.
		var cam: Camera3D = _mirror.cam
		var eye := gp - normal * 2.6
		cam.global_transform = Transform3D(Basis.looking_at(normal, Vector3.UP), eye)
		cam.near = 2.62
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want else SubViewport.UPDATE_DISABLED
	_mirror.on = move_toward(float(_mirror.on), 1.0 if want else 0.0, get_process_delta_time() * 3.0)
	(_mirror.mat as ShaderMaterial).set_shader_parameter("on", float(_mirror.on))

func _setup_dice(holder: Node3D) -> void:
	var dice: Array = []
	for i in 2:
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.07
		d.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("fff3d6") if i == 0 else Color("e9c46a")
		m.roughness = 0.5
		d.material_override = m
		d.position = Vector3(-0.08 + i * 0.16, 0.76 + 0.045, -0.05 + i * 0.06)
		d.rotation.y = 0.4 + i
		holder.add_child(d)
		dice.append(d)
	_dice = {"table": holder, "dice": dice, "t": 0.0, "cd": 4.0, "roll": 0.0}

## Villagers sitting at the dice table right now: [{id, name, nerve}].
func dice_opponents() -> Array:
	var out: Array = []
	var npcs := _npcs()
	if npcs == null or _dice.is_empty(): return out
	var table: Node3D = _dice.table
	for id in npcs.npc_ids():
		var v: Node3D = npcs.get_npc(id)
		if v == null or not v.visible: continue
		var d := v.global_position.distance_to(table.global_position)
		if d < 1.7 and out.size() < 3:
			var nd: Dictionary = npcs.npc_data(id)
			out.append({"id": id, "name": String(nd.get("name", id)).get_slice(" ", 0), "nerve": 12 + (hash(id) % 10)})
	return out

func dice_show_roll(_a: int, _b: int) -> void:
	if _dice.is_empty(): return
	_dice.roll = 0.55
	HouseFx.sound("dice_roll", (_dice.table as Node3D).global_position)

func dice_sit(on: bool) -> void:
	_sitting = on
	var me := local_player()
	if me == null or _dice.is_empty(): return
	var table: Node3D = _dice.table
	if on:
		var tav := VillageInteriors.building("tavern")
		var wm: Dictionary = tav.world_markers() if tav else {}
		if wm.has("tavern_dice_seat") and me.has_method("sit_on_seat"):
			me.sit_on_seat(wm["tavern_dice_seat"][0], table.global_position)
		elif me.has_method("face_towards"):
			me.face_towards(table.global_position)
	elif me.has_method("is_sitting") and me.is_sitting() and me.has_method("_stand_up"):
		me._stand_up()

func dice_finished(won: bool, opponent_ids: Array) -> void:
	table_game_finished(won, opponent_ids, "dice")

## A table game ended (dice or pairs). The first finished game of the day warms the table to you; no stakes.
func table_game_finished(won: bool, opponent_ids: Array, _game := "dice") -> void:
	dice_game_finished.emit(won)
	var today := GameState.day()
	if int(GameState.profile.get("dice_day", -1)) == today:
		Events.toast.emit("A good game!" if won else "Better luck next round.", "info")
		return
	GameState.profile["dice_day"] = today
	var npcs := _npcs()
	for id in opponent_ids:
		if npcs and npcs.has_method("add_friendship"): npcs.add_friendship(String(id), 8 if won else 5)
	if opponent_ids.is_empty():
		Events.toast.emit("You won the table!" if won else "Old Wick takes the round. Come back this evening when the villagers play.", "good" if won else "info")
	else:
		Events.toast.emit("A good game. The table warms to you." if won else "They enjoyed the game. So did you.", "good")
	GameState.save_character()

## Villagers sitting at the card table (the west trestle table) right now: [{id, name, wits}].
func pairs_opponents() -> Array:
	var out: Array = []
	var npcs := _npcs()
	var tav := VillageInteriors.building("tavern")
	if npcs == null or tav == null: return out
	var wm: Dictionary = tav.world_markers()
	if not wm.has("tavern_seat_5"): return out
	var c: Vector3 = ((wm["tavern_seat_5"][0] as Vector3) + (wm["tavern_seat_6"][0] as Vector3)) * 0.5
	for id in npcs.npc_ids():
		var v: Node3D = npcs.get_npc(id)
		if v and v.visible and v.global_position.distance_to(c) < 1.8:
			var nd: Dictionary = npcs.npc_data(id)
			out.append({"id": id, "name": String(nd.get("name", id)).get_slice(" ", 0), "wits": 0.45 + float(hash(id) % 40) / 100.0})
	return out

func _on_panel_toggled(panel: String, open: bool) -> void:
	if panel == "dice" and not open:
		dice_sit(false)

## Dice on the table tumble when the player rolls, and now and then while villagers are playing each other.
func _update_dice(delta: float) -> void:
	if _dice.is_empty(): return
	var table: Node3D = _dice.table
	if not is_instance_valid(table): return
	var me := local_player()
	if me == null or me.global_position.distance_to(table.global_position) > 25.0: return
	_dice.cd = float(_dice.cd) - delta
	if float(_dice.cd) <= 0.0:
		_dice.cd = randf_range(4.0, 7.0)
		if not _sitting and dice_opponents().size() >= 2:
			_dice.roll = 0.55
			_villager_dice_bark()
	var r := float(_dice.roll)
	if r > 0.0:
		r = maxf(0.0, r - delta)
		_dice.roll = r
		var k := r / 0.55
		for i in 2:
			var d: MeshInstance3D = _dice.dice[i]
			d.position.y = 0.805 + absf(sin(k * PI * 3.0)) * 0.12 * k
			d.rotation += Vector3(11.0, 7.0, 9.0) * delta * (0.4 + k) * (1.0 if i == 0 else -1.0)
			if r <= 0.0:
				d.position = Vector3(randf_range(-0.2, 0.2), 0.805, randf_range(-0.2, 0.15))
				d.rotation = Vector3(0, randf() * TAU, 0)

const DICE_BARKS := ["Feed the flame!", "A gust! No!", "Bank it, bank it...", "Double ones. Lights out for me.", "One more roll.", "Ha! Thirty already.", "Your throw."]

func _villager_dice_bark() -> void:
	var npcs := _npcs()
	if npcs == null or not npcs.has_method("say") or randf() < 0.45: return
	var ops := dice_opponents()
	if ops.is_empty(): return
	var who: Dictionary = ops[randi() % ops.size()]
	if multiplayer.is_server():
		npcs.say(String(who.id), DICE_BARKS[randi() % DICE_BARKS.size()], 2.6)
