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
	if ba == bb:
		# both inside the same building: round the furniture (Systems QA v2); both outside: nothing to add
		return ba.inside_path(a, b) if ba != null and ba.has_method("inside_path") else out
	if ba != null and bb == null:
		var e: Array = ba.entry_points(a)
		# inside -> (aisles round the furniture) -> threshold -> outside; a normal route from there is taken by the next repath
		out.append_array(ba.inside_path(a, e[1]))
		out.append(e[0]); out.append(b)
		return out
	if bb != null and ba == null:
		var e2: Array = bb.entry_points(b)
		out.append(e2[0])
		out.append(e2[1])
		var tail: PackedVector3Array = bb.inside_path(e2[1], b)
		out.append_array(tail)
		return out
	var ea: Array = ba.entry_points(a)
	var eb: Array = bb.entry_points(b)
	out.append_array(ba.inside_path(a, ea[1]))
	out.append(ea[0]); out.append(eb[0]); out.append(eb[1])
	out.append_array(bb.inside_path(eb[1], b))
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
	var rest := [5, 3]     # faces showing before anyone has rolled (the side card shows the same, AD r80)
	for i in 2:
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.1      # readable on the baize from the table camera
		d.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_texture = _pip_atlas(Color("fff3d6") if i == 0 else Color("f2cf7a"))
		m.roughness = 0.45
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		d.material_override = m
		d.position = Vector3(-0.1 + i * 0.2, 0.81, -0.05 + i * 0.06)
		d.rotation = _face_up(int(rest[i])) + Vector3(0, 0.4 + i, 0)
		holder.add_child(d)
		dice.append(d)
	_dice = {"table": holder, "dice": dice, "t": 0.0, "cd": 4.0, "roll": 0.0, "rest": rest}

## The faces showing on the table dice right now ([a, b], each 1..6).
func dice_faces() -> Array:
	var r: Array = _dice.get("rest", [])
	return r if r.size() == 2 else [5, 3]

## Godot's BoxMesh lays its six faces out in a 3x2 atlas: (+X, -X, +Y / -Y, +Z, -Z) by column/row. Painting the pips
## into that layout gives real dice; _face_up() turns a die so a given value is on top.
const FACE_OF := {"px": 3, "nx": 4, "py": 1, "ny": 6, "pz": 2, "nz": 5}
static var _atlas_cache: Dictionary = {}

static func _pip_atlas(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _atlas_cache.has(key): return _atlas_cache[key]
	var cell := 96
	var img := Image.create(cell * 3, cell * 2, false, Image.FORMAT_RGBA8)
	img.fill(base)
	var order := atlas_order()     # read from BoxMesh's own UVs (the hand-written layout put a 1 where a 3 belonged)
	for k in 6:
		var ox := (k % 3) * cell
		var oy := (k / 3) * cell
		var edge := base.darkened(0.18)
		for x in cell:
			for y in [0, 1, 2, cell - 3, cell - 2, cell - 1]:
				img.set_pixel(ox + x, oy + y, edge)
				img.set_pixel(ox + y, oy + x, edge)
		var v: int = FACE_OF[order[k]]
		var pip := Color("b44c38") if v == 1 else Color("4a3426")
		for c in _pip_points(v):
			var cx := ox + cell / 2 + int(c.x * cell * 0.27)
			var cy := oy + cell / 2 + int(c.y * cell * 0.27)
			var r := 9 if v != 1 else 13
			for dx in range(-r, r + 1):
				for dy in range(-r, r + 1):
					if dx * dx + dy * dy <= r * r: img.set_pixel(cx + dx, cy + dy, pip)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_atlas_cache[key] = t
	return t

## Which face ("px", "nx", "py", "ny", "pz", "nz") each 3x2 atlas cell maps to on a BoxMesh, cell k = row * 3 + col,
## measured from the mesh's normals and UVs.
static var _atlas_order: Array = []

static func atlas_order() -> Array:
	if not _atlas_order.is_empty(): return _atlas_order
	var out := ["px", "nx", "py", "ny", "pz", "nz"]
	var arr: Array = BoxMesh.new().get_mesh_arrays()
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var sums := {}
	for i in nrm.size():
		var nv: Vector3 = nrm[i]
		var key := ""
		if nv.x > 0.9: key = "px"
		elif nv.x < -0.9: key = "nx"
		elif nv.y > 0.9: key = "py"
		elif nv.y < -0.9: key = "ny"
		elif nv.z > 0.9: key = "pz"
		elif nv.z < -0.9: key = "nz"
		if key == "": continue
		var acc: Array = sums.get(key, [Vector2.ZERO, 0])
		sums[key] = [(acc[0] as Vector2) + uv[i], int(acc[1]) + 1]
	if sums.size() == 6:
		var cells := ["", "", "", "", "", ""]
		for key in sums:
			var m: Vector2 = (sums[key][0] as Vector2) / float(sums[key][1])
			var k := clampi(int(m.y * 2.0), 0, 1) * 3 + clampi(int(m.x * 3.0), 0, 2)
			cells[k] = key
		if not cells.has(""): out = cells
	_atlas_order = out
	return out

static func _pip_points(v: int) -> Array:
	match v:
		1: return [Vector2.ZERO]
		2: return [Vector2(-1, -1), Vector2(1, 1)]
		3: return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5: return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
		6: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
	return []

## Euler rotation that brings face value v to the top (+Y).
static func _face_up(v: int) -> Vector3:
	match v:
		1: return Vector3.ZERO                       # +Y already on top
		6: return Vector3(PI, 0, 0)
		3: return Vector3(0, 0, PI * 0.5)            # +X -> +Y
		4: return Vector3(0, 0, -PI * 0.5)           # -X -> +Y
		2: return Vector3(-PI * 0.5, 0, 0)           # +Z -> +Y
		5: return Vector3(PI * 0.5, 0, 0)            # -Z -> +Y
	return Vector3.ZERO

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

func dice_show_roll(a: int, b: int) -> void:
	if _dice.is_empty(): return
	_dice.faces = [a, b]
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
		if wm.has("tavern_dice_seat"):
			var at: Vector3 = wm["tavern_dice_seat"][0]     # the stool centre (P51: the hips snap onto it)
			if me.has_method("sit_on_seat"): me.sit_on_seat(at, table.global_position)
			table_view(true, table.global_position, at, table_cam_variant)
			_table_pose(me, at, table.global_position)
		elif me.has_method("face_towards"):
			me.face_towards(table.global_position)
	else:
		table_view(false, table.global_position, Vector3.ZERO)
		_end_table_pose(me)
		if me.has_method("is_sitting") and me.is_sitting() and me.has_method("_stand_up"):
			me._stand_up()

# ------------------------------------------------------------------ table view (P30): seated over-the-shoulder camera
## While a table game is open the view moves to a camera behind the player's shoulder, low and close, looking across the
## table so you see yourself, the table and the other players. It eases in from the gameplay camera and back out.
var _table_cam: Camera3D = null
var _prev_cam: Camera3D = null
var _table_tw: Tween = null

## Seated table cameras. -1: the r73 over-the-shoulder view (Lantern Pairs). 0..2: AD r80 "see your character" views from
## across the table, 3/4 onto the player's face and upper body: [side, across, height, aim_right, fov]. side moves the
## camera round the table, across is past the table centre (away from the player), aim_right pushes the player left of
## the side card.
const TABLE_CAMS := [
	[0.95, 1.25, 1.6, 0.42, 46.0, -10.0],     # [.., yaw_deg] AD r82: swung ~10 deg right so the villager across reads
	[-0.95, 1.25, 1.6, 0.42, 46.0],
	[0.45, 1.5, 1.78, 0.36, 42.0],
]
var table_cam_variant := 0

## [Transform3D, fov] for a seated table view.
func table_cam_xf(table: Vector3, seat: Vector3, variant: int) -> Array:
	var dir := table - seat
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, -1)
	var side := Vector3(-dir.z, 0, dir.x)
	if variant < 0 or variant >= TABLE_CAMS.size():
		# behind and above the right shoulder, looking past the player to the far side of the table (AD r73)
		var p0 := seat - dir * 1.45 + side * 0.95 + Vector3(0, 1.5, 0)
		var l0 := table + dir * 0.55 - side * 0.1 + Vector3(0, 0.62, 0)
		return [Transform3D(Basis.looking_at(l0 - p0, Vector3.UP), p0), 52.0]
	var c: Array = TABLE_CAMS[variant]
	var pos := Vector3(table.x, seat.y, table.z) + dir * float(c[1]) + side * float(c[0]) + Vector3(0, float(c[2]), 0)
	var chest := seat + Vector3(0, 0.98, 0) + dir * 0.12
	var f := chest - pos
	f.y = 0.0
	var right := f.normalized().cross(Vector3.UP)
	var look := chest + right * float(c[3])
	var b := Basis.looking_at(look - pos, Vector3.UP)
	if c.size() > 5: b = Basis(Vector3.UP, deg_to_rad(float(c[5]))) * b     # optional yaw_deg (< 0 swings right)
	return [Transform3D(b, pos), float(c[4])]

func table_view(on: bool, table: Vector3, seat: Vector3, variant := -1) -> void:
	if on:
		if _table_cam: return
		var vp_cam := get_viewport().get_camera_3d()
		_prev_cam = vp_cam
		_table_cam = Camera3D.new()
		_table_cam.name = "TableCamera"
		_table_cam.near = 0.05
		add_child(_table_cam)
		var xf: Array = table_cam_xf(table, seat, variant)
		var end_xf: Transform3D = xf[0]
		_table_cam.fov = float(xf[1])
		_table_cam.global_transform = vp_cam.global_transform if vp_cam else end_xf
		_table_cam.make_current()
		if _table_tw: _table_tw.kill()
		_table_tw = create_tween()
		_table_tw.tween_property(_table_cam, "global_transform", end_xf, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		if _table_cam == null: return
		var cam := _table_cam
		_table_cam = null
		if _table_tw: _table_tw.kill()
		if _prev_cam and is_instance_valid(_prev_cam):
			_table_tw = create_tween()
			_table_tw.tween_property(cam, "global_transform", _prev_cam.global_transform, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_table_tw.tween_callback(func():
				if is_instance_valid(_prev_cam): _prev_cam.make_current()
				cam.queue_free())
		else:
			cam.queue_free()

## Win flourish at the table: sparks over the table and a cheer from the player (and claps from the villagers).
func table_flourish(won: bool) -> void:
	var c: Vector3 = (_dice.table as Node3D).global_position if not _dice.is_empty() else Vector3.ZERO
	if not _sitting:
		var tav := VillageInteriors.building("tavern")
		if tav:
			var wm: Dictionary = tav.world_markers()
			if wm.has("tavern_seat_5"): c = ((wm["tavern_seat_5"][0] as Vector3) + (wm["tavern_seat_6"][0] as Vector3)) * 0.5
	# AD r80: the table camera now looks back across the table, so the burst goes up over the player's head (over the
	# table it sat between the lens and her face)
	# AD r82: no 3D burst under the across-the-table dice camera (it read as a grey steam blob over her head); the card's
	# confetti and her cheer carry the win. Lantern Pairs (r73 shoulder view) keeps the sparkle over the table.
	if not (_sitting and table_cam_variant >= 0 and _table_cam):
		GameplayFx.burst(c + Vector3(0, 1.1, 0), "sparkle", Color("ffd36b") if won else Color("fff3d6"), 22 if won else 10, 1.1)
	if won: player_table_react("win")      # upper body only: the player stays seated
	table_react("lose" if won else "win")

func table_view_active() -> bool:
	return _table_cam != null

## Sit the player at the Lantern Pairs table (west trestle table) and frame it.
func pairs_sit(on: bool) -> void:
	var me := local_player()
	var tav := VillageInteriors.building("tavern")
	if me == null or tav == null: return
	var wm: Dictionary = tav.world_markers()
	if not wm.has("tavern_seat_6"): return
	var table: Vector3 = ((wm["tavern_seat_5"][0] as Vector3) + (wm["tavern_seat_6"][0] as Vector3)) * 0.5
	if on:
		if me.has_method("sit_on_seat"): me.sit_on_seat(wm["tavern_seat_6"][0], table)
		table_view(true, table, wm["tavern_seat_6"][0])
		_table_pose(me, wm["tavern_seat_6"][0], table)
	else:
		table_view(false, table, Vector3.ZERO)
		_end_table_pose(me)
		if me.has_method("is_sitting") and me.is_sitting() and me.has_method("_stand_up"): me._stand_up()

## A table-game moment the seated villagers react to: "gust", "lights_out", "bank", "win", "lose", "match".
const REACT_LINES := {
	"gust": ["Ooh, a gust!", "Hold your hat!", "There goes the flame."],
	"lights_out": ["Lights out! Ha!", "Double ones. Ouch.", "Back to the start for you."],
	"bank": ["Sensible.", "Banked it. Wise.", "Safe as houses."],
	"win": ["Well played!", "Another round?", "The table is yours tonight."],
	"lose": ["Ha! Got you this time.", "Better luck next round, friend."],
	"match": ["Good memory!", "How did you know?"],
}

func table_react(kind: String, who_id := "") -> void:
	var npcs := _npcs()
	if npcs == null or not REACT_LINES.has(kind): return
	var ops: Array = dice_opponents() if _sitting else pairs_opponents()
	if ops.is_empty(): return
	var pick: Dictionary = ops[randi() % ops.size()]
	if who_id != "":
		for o in ops:
			if String(o.id) != who_id: pick = o     # somebody else comments on it
	var lines: Array = REACT_LINES[kind]
	if npcs.has_method("say"): npcs.say(String(pick.id), lines[randi() % lines.size()], 2.4)
	var v: Node3D = npcs.get_npc(String(pick.id)) if npcs.has_method("get_npc") else null
	if v and v.get("model") and kind in ["win", "lights_out", "match"]:
		var m = v.model
		if m and m.has_method("play_upper"):
			var clip := "hv/emote_dance" if kind != "lights_out" else "hv/emote_shrug"
			if NpcVillager.model_has(m, clip): m.play_upper(clip, false)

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
	if panel == "pairs" and not open:
		pairs_sit(false)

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
			d.position.y = 0.81 + absf(sin(k * PI * 3.0)) * 0.12 * k
			d.rotation += Vector3(11.0, 7.0, 9.0) * delta * (0.4 + k) * (1.0 if i == 0 else -1.0)
			if r <= 0.0:
				d.position = Vector3(randf_range(-0.2, 0.2), 0.81, randf_range(-0.2, 0.15))
				var fv: Array = _dice.get("faces", [])
				var face: int = int(fv[i]) if fv.size() > i else randi_range(1, 6)
				d.rotation = _face_up(face) + Vector3(0, randf() * TAU, 0)
				var ra: Array = _dice.get("rest", [])
				if ra.size() > i: ra[i] = face
		if r <= 0.0: _dice.erase("faces")

const DICE_BARKS := ["Feed the flame!", "A gust! No!", "Bank it, bank it...", "Double ones. Lights out for me.", "One more roll.", "Ha! Thirty already.", "Your throw."]

func _villager_dice_bark() -> void:
	var npcs := _npcs()
	if npcs == null or not npcs.has_method("say") or randf() < 0.45: return
	var ops := dice_opponents()
	if ops.is_empty(): return
	var who: Dictionary = ops[randi() % ops.size()]
	if multiplayer.is_server():
		npcs.say(String(who.id), DICE_BARKS[randi() % DICE_BARKS.size()], 2.6)

# ------------------------------------------------------------------ the player at the table (AD r80)
## Seated at a game: forearms on the table (hv/sit_table_idle) once the sit-down has played, and small reactions.
## P51 (Housing seats): once the table idle has blended in, the hips are moved onto the seat anchor (the stool or bench
## centre, flat), facing the table; while seated the sitter ignores the seat's own collider so physics never nudges them.
func _table_pose(me: Node, anchor: Vector3, look: Vector3) -> void:
	var tok := randi()
	set_meta("table_pose_tok", tok)
	_seat_exceptions(me, anchor, true)
	get_tree().create_timer(1.05).timeout.connect(func():
		if not is_instance_valid(me) or get_meta("table_pose_tok", 0) != tok: return
		if not (me.has_method("is_sitting") and me.is_sitting()): return
		var m = me.get("model")
		if m and CharacterModel.has_animation("hv/sit_table_idle"): m.play("hv/sit_table_idle", true)
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(me) and get_meta("table_pose_tok", 0) == tok: snap_hips(me, anchor, look)))

## Move a seated body so its hips sit on `anchor` (flat), keeping the facing. Returns the remaining flat offset.
func snap_hips(me: Node, anchor: Vector3, look: Vector3) -> float:
	if not (me is Node3D) or not (me.has_method("is_sitting") and me.is_sitting()): return -1.0
	if me.has_method("face_now"): me.face_now(look)
	var hp: Variant = FarmManager.hips_of(me)
	if hp == null: return -1.0
	var d := Vector3(anchor.x - (hp as Vector3).x, 0.0, anchor.z - (hp as Vector3).z)
	if d.length() > 0.8: return d.length()     # no pose yet: leave it
	(me as Node3D).global_position += d
	return 0.0

var _seat_ex: Array = []     # seat colliders the sitter currently ignores

func _seat_exceptions(me: Node, anchor: Vector3, on: bool) -> void:
	if not (me is PhysicsBody3D): return
	var pb := me as PhysicsBody3D
	for b in _seat_ex:
		if is_instance_valid(b): pb.remove_collision_exception_with(b)
	_seat_ex.clear()
	if not on: return
	var bld := VillageInteriors.building_at(anchor, 0.5)
	if bld == null: return
	for b in bld.get("_extra_bodies"):
		var sb := b as PhysicsBody3D
		if sb == null or not is_instance_valid(sb): continue
		var cs := sb.get_child(0) as Node3D
		var at: Vector3 = cs.global_position if cs else sb.global_position
		if Vector2(at.x - anchor.x, at.z - anchor.z).length() < 0.75:
			pb.add_collision_exception_with(sb)
			_seat_ex.append(sb)

func _end_table_pose(me: Node) -> void:
	set_meta("table_pose_tok", 0)
	if me == null: return
	_seat_exceptions(me, Vector3.ZERO, false)
	if "seat_lean" in me: me.seat_lean = 0.0
	var m = me.get("model")
	if m:
		m.look_at_point(null)
		m.stop_upper()

## kind: "roll" (lean in to watch the dice), "bank" (a small cheer), "gust" (slump and shrug), "win" (cheer).
func player_table_react(kind: String) -> void:
	var me := local_player()
	if me == null or not (me.has_method("is_sitting") and me.is_sitting()): return
	var m = me.get("model")
	if m == null: return
	var dice_at: Vector3 = (_dice.table as Node3D).global_position + Vector3(0, 0.8, 0) if not _dice.is_empty() and is_instance_valid(_dice.table) else me.global_position + Vector3(0, 0.6, 0)
	var clip := ""
	var lean := 0.0
	var hold := 0.9
	match kind:
		"roll":
			lean = 0.13
			hold = 0.85
			m.look_at_point(dice_at)
		"bank":
			clip = "hv/emote_thumbsup"
			lean = -0.03
		"gust":
			clip = "hv/emote_shrug"
			lean = 0.09
			hold = 1.5
			m.look_at_point(dice_at - Vector3(0, 0.25, 0))
		"win":
			clip = "hv/emote_cheer" if CharacterModel.has_animation("hv/emote_cheer") else "Cheer"
			lean = -0.04
	if "seat_lean" in me: me.seat_lean = lean
	if clip != "" and CharacterModel.has_animation(clip):
		m.play_upper(clip, false)
		hold = maxf(hold, CharacterModel.anim_length(clip) - 0.1)
	var tok := randi()
	set_meta("table_react_tok", tok)
	get_tree().create_timer(hold).timeout.connect(func():
		if get_meta("table_react_tok", 0) != tok or not is_instance_valid(me): return
		if "seat_lean" in me: me.seat_lean = 0.0
		if is_instance_valid(m):
			m.look_at_point(null)
			if clip != "": m.stop_upper())
