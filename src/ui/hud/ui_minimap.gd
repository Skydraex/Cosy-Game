class_name UiMinimap
extends Control
## Round minimap centred on the local player (north up). The valley texture is rendered once from the
## World node (height, water, paths, trees) + Layout (village, plots, biomes); markers are drawn live:
## stations, farm plots (yours in gold), other players' dots and your heading arrow.

const MapGrid = preload("res://src/ui/ui_map_grid.gd")   # SPEC v16 grid (Systems)
const WORLD_PATH := "/root/Main/WorldRoot/World"
const RES := 320
const SHADER := """
shader_type canvas_item;
uniform sampler2D map_tex : filter_linear, repeat_disable;
uniform vec2 center_uv = vec2(0.5);
uniform float span = 0.4;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d);
	vec2 uv = center_uv + d * span;
	vec4 c = texture(map_tex, uv);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) c = vec4(0.47, 0.66, 0.38, 1.0);
	float edge = smoothstep(0.5, 0.49, r);
	float vign = smoothstep(0.2, 0.5, r) * 0.18;
	COLOR = vec4(c.rgb * (1.0 - vign), edge);
}
"""

var view_m := 150.0          # metres across the visible circle
var _tex: ImageTexture
var _map: ColorRect
var _marks: Control
var _mat: ShaderMaterial
var _player_pos := Vector3(Layout.SPAWN)
var _heading := 0.0
var _built := false
var _label: Label
var _waypoints := {}   # id -> {pos: Vector3, color: Color}
var _pulse := 0.0

## Public (Quests/Events): a soft pulsing pin; clamped to the rim when off-map.
var _station_pins: Dictionary = {}

func set_waypoint(id: String, world_pos: Vector3, color: Color = UiStyle.GOLD) -> void:
	_waypoints[id] = {"pos": world_pos, "color": color}

func clear_waypoint(id: String) -> void:
	_waypoints.erase(id)

func clear_waypoints() -> void:
	_waypoints.clear()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(220, 220)
	_map = ColorRect.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_map.material = _mat
	add_child(_map)
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_label = UiStyle.label("", 15, Color.WHITE, "bold")
	UiStyle.outlined(_label, UiStyle.WOOD_DARK, 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_label.position.y = size.y + 2
	add_child(_label)
	_build_texture.call_deferred()
	tooltip_text = "Scroll to zoom"

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			view_m = clampf(view_m * 0.85, 60.0, 400.0)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view_m = clampf(view_m / 0.85, 60.0, 400.0)
			accept_event()

func _world() -> Node:
	return get_node_or_null(WORLD_PATH)

# ------------------------------------------------------------------ texture
func _build_texture() -> void:
	var w := _world()
	var has_h := w != null and w.has_method("height_at")
	var has_w := w != null and w.has_method("is_water")
	var gen = w.get("gen") if w else null
	var has_path: bool = gen != null and gen.has_method("path_dist_at")
	var img := Image.create(RES, RES, false, Image.FORMAT_RGB8)
	var half := Layout.WORLD_HALF
	var cell := half * 2.0 / RES
	var heights := PackedFloat32Array()
	heights.resize(RES * RES)
	var lo := 1e9
	var hi := -1e9
	for y in RES:
		for x in RES:
			var wx := -half + (x + 0.5) * cell
			var wz := -half + (y + 0.5) * cell
			var h := float(w.height_at(wx, wz)) if has_h else 0.0
			heights[y * RES + x] = h
			lo = minf(lo, h)
			hi = maxf(hi, h)
	var rng := maxf(hi - maxf(lo, Layout.WATER_Y), 1.0)
	var grass := Color("8dc766")
	var grass_hi := Color("6fa852")
	var rock := Color("b3a58c")
	var snow := Color("e6dfd2")
	var meadow := Color("b4d86c")
	var forest := Color("5f9a48")
	var quarry := Color("b9a07c")
	var water := Color("79c2e6")
	var path_c := Color("e6cf9c")
	for y in RES:
		for x in RES:
			var wx := -half + (x + 0.5) * cell
			var wz := -half + (y + 0.5) * cell
			var h := heights[y * RES + x]
			var t := clampf((h - maxf(lo, 0.0)) / rng, 0.0, 1.0)
			var c := grass.lerp(grass_hi, smoothstep(0.05, 0.35, t))
			c = c.lerp(rock, smoothstep(0.35, 0.65, t))
			c = c.lerp(snow, smoothstep(0.8, 1.0, t))
			c = c.lerp(forest, _biome(wx, wz, Layout.FOREST) * 0.6 * (1.0 - smoothstep(0.4, 0.7, t)))
			c = c.lerp(meadow, _biome(wx, wz, Layout.MEADOW) * 0.55)
			c = c.lerp(quarry, _biome(wx, wz, Layout.QUARRY) * 0.45)
			# hillshade (light from north-west)
			var hx := heights[y * RES + mini(x + 1, RES - 1)] - heights[y * RES + maxi(x - 1, 0)]
			var hz := heights[mini(y + 1, RES - 1) * RES + x] - heights[maxi(y - 1, 0) * RES + x]
			var shade := clampf(-(hx + hz) * 0.08, -0.25, 0.22)
			c = c.lightened(shade) if shade > 0 else c.darkened(-shade)
			if has_path and float(gen.path_dist_at(wx, wz)) < 2.2:
				c = path_c
			if (has_w and w.is_water(wx, wz)) or (not has_w and _river_dist(wx, wz) < 6.0):
				c = water
				if has_w:
					# a slightly lighter rim along shores
					var near: bool = not w.is_water(wx + cell * 1.5, wz) or not w.is_water(wx - cell * 1.5, wz) \
						or not w.is_water(wx, wz + cell * 1.5) or not w.is_water(wx, wz - cell * 1.5)
					if near: c = Color("a4d8ee")
			# village plaza
			var vd := Vector2(wx - Layout.VILLAGE.x, wz - Layout.VILLAGE.z).length()
			if vd < Layout.VILLAGE_RADIUS:
				c = c.lerp(Color("ead6aa"), 0.85 if vd < Layout.VILLAGE_RADIUS - 1.5 else 0.5)
			img.set_pixel(x, y, c)
	# plots (soil squares with a fence-coloured border)
	for i in Layout.PLOTS.size():
		var r := Layout.plot_rect(i)
		var x0 := int((r.position.x + half) / cell)
		var y0 := int((r.position.y + half) / cell)
		var n := int(r.size.x / cell)
		for yy in n:
			for xx in n:
				var border := xx == 0 or yy == 0 or xx == n - 1 or yy == n - 1
				var px := clampi(x0 + xx, 0, RES - 1)
				var py := clampi(y0 + yy, 0, RES - 1)
				img.set_pixel(px, py, Color("8f6a45") if border else Color("c9a16e"))
	# trees as soft dark dots
	if w and w.has_method("get_spawn_points"):
		var pts: Array = w.get_spawn_points("tree")
		for p in pts:
			var px := int((p.x + half) / cell)
			var py := int((p.z + half) / cell)
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var q: Vector2i = Vector2i(px, py) + o
				if q.x >= 0 and q.y >= 0 and q.x < RES and q.y < RES:
					img.set_pixelv(q, img.get_pixelv(q).darkened(0.32))
	_tex = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("map_tex", _tex)
	_built = true

static func _biome(x: float, z: float, b: Dictionary) -> float:
	var d := Vector2(x - b.center.x, z - b.center.z).length()
	return 1.0 - smoothstep(float(b.radius) * 0.6, float(b.radius) * 1.1, d)

static func _river_dist(x: float, z: float) -> float:
	var best := 1e9
	var p := Vector2(x, z)
	for i in Layout.RIVER.size() - 1:
		var a := Vector2(Layout.RIVER[i].x, Layout.RIVER[i].z)
		var b := Vector2(Layout.RIVER[i + 1].x, Layout.RIVER[i + 1].z)
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	var lake := Vector2(x - Layout.LAKE.center.x, z - Layout.LAKE.center.z).length() - float(Layout.LAKE.radius) * 0.7
	return minf(best, lake)

# ------------------------------------------------------------------ live
var _pools: Array = []
var _pool_t := 0.0

func _process(delta: float) -> void:
	_pulse += delta
	_pool_t -= delta
	if _pool_t <= 0.0:
		_pool_t = 1.0
		var fm := get_node_or_null("/root/Main/WorldRoot/Fishing")
		_pools = fm.get_pools() if fm and fm.has_method("get_pools") else []
	var me := Net.local_player()
	if me:
		_player_pos = me.global_position
	var cam := get_viewport().get_camera_3d()
	if cam:
		var f := -cam.global_transform.basis.z
		_heading = atan2(f.x, -f.z)
	# v12: inside an instanced home plot the valley map means nothing (the plot is far outside it): show a Home card
	_home = _home_info()
	_map.visible = _home.is_empty()
	if not _home.is_empty():
		_label.text = _home.title
		_label.size.x = size.x
		_label.position = Vector2(0, size.y - 6)
		_marks.queue_redraw()
		return
	var half := Layout.WORLD_HALF
	_mat.set_shader_parameter("center_uv", Vector2((_player_pos.x + half) / (half * 2), (_player_pos.z + half) / (half * 2)))
	_mat.set_shader_parameter("span", view_m / (half * 2))
	# AD r97 / producer: "Area · K11" (r78 had dropped the cell while it read like a debug code "KK"; the K11 form is the
	# one players type in chat). The caption may be wider than the disc: widen it around the centre, never clip it.
	var cell_txt := "%s  ·  %s" % [_area_name(_player_pos), MapGrid.cell_name(_player_pos)]
	if _label.text != cell_txt: _label.text = cell_txt
	var lw := maxf(size.x, _label.get_combined_minimum_size().x)
	_label.size.x = lw
	_label.position = Vector2((size.x - lw) * 0.5, size.y - 6)
	_marks.queue_redraw()

var _home: Dictionary = {}

## {} in the valley; inside a home plot {pid, owner, title, center: Vector3, half: float, mine: bool, node}.
func _home_info() -> Dictionary:
	if not is_inside_tree(): return {}
	var hp := get_tree().get_first_node_in_group("home_plots")
	if hp == null or not hp.has_method("current_pid"): return {}
	var pid := int(hp.current_pid())
	if pid < 0: return {}
	var owner := String(hp.plot_owner(pid)) if hp.has_method("plot_owner") else ""
	var me := String(GameState.profile.get("name", ""))
	var c: Vector3 = hp.plot_center(pid) if hp.has_method("plot_center") else _player_pos
	return {"pid": pid, "owner": owner, "mine": owner == me and owner != "", "center": c, "half": Layout.PLOT_SIZE * 0.5,
		"title": "Your Home" if owner == me and owner != "" else (("%s's Home" % owner) if owner != "" else "Home Plot"), "node": hp}

## Home card: a soft parchment disc with the plot square, a house badge, everyone who is in this plot and your arrow.
func _draw_home() -> void:
	var ci := _marks
	var c := size * 0.5
	var r := size.x * 0.5
	ci.draw_circle(c, r - 2, Color("f3e6c6"))
	ci.draw_circle(c, r - 2, Color(UiStyle.LEAF_LIGHT, 0.35))
	var half: float = float(_home.half)
	var sc := (r * 0.62) / maxf(half, 1.0)          # plot square fits inside the disc
	var sq := Rect2(c - Vector2(half, half) * sc, Vector2(half, half) * 2.0 * sc)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("a9d08a")
	sb.set_corner_radius_all(10)
	sb.border_color = UiStyle.GOLD if _home.mine else UiStyle.WOOD_LIGHT
	sb.set_border_width_all(3)
	ci.draw_style_box(sb, sq)
	# entrance (south edge) and the house badge at the top
	ci.draw_rect(Rect2(Vector2(c.x - 7, sq.end.y - 3), Vector2(14, 8)), UiStyle.WOOD)
	_pin(ci, Vector2(c.x, sq.position.y + 14), UiStyle.GOLD if _home.mine else UiStyle.WOOD_LIGHT, "home")
	var centre: Vector3 = _home.center
	var to_card := func(p: Vector3) -> Vector2:
		var v := c + Vector2(p.x - centre.x, p.z - centre.z) * sc
		if v.distance_to(c) > r - 12: v = c + (v - c).normalized() * (r - 12)
		return v
	var hp: Node = _home.node
	var my_id := Net.my_id()
	for pid in Net.player_nodes:
		if pid == my_id: continue
		if hp and hp.has_method("same_instance") and not hp.same_instance(pid, my_id): continue
		var n: Node3D = Net.player_nodes[pid]
		if is_instance_valid(n): _dot(ci, to_card.call(n.global_position), _peer_color(pid), 6.0)
	var mp: Vector2 = to_card.call(_player_pos)
	var fwd := Vector2(sin(_heading), -cos(_heading))
	var side := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([mp + fwd * 11, mp - fwd * 7 + side * 8, mp - fwd * 2.5, mp - fwd * 7 - side * 8])
	var outline := PackedVector2Array()
	for p in pts: outline.append(mp + (p - mp) * 1.3)
	ci.draw_colored_polygon(outline, Color.WHITE)
	ci.draw_colored_polygon(pts, UiStyle.BERRY)
	ci.draw_arc(c, r - 3, 0, TAU, 64, UiStyle.CREAM, 7.0, true)
	ci.draw_arc(c, r - 0.5, 0, TAU, 64, UiStyle.WOOD, 2.5, true)

func _area_name(p: Vector3) -> String:
	var v := Vector2(p.x, p.z)
	if v.distance_to(Vector2(Layout.VILLAGE.x, Layout.VILLAGE.z)) < Layout.VILLAGE_RADIUS + 6: return "Hearthvale Village"
	var pid := Layout.plot_at(p)
	if pid >= 0:
		var owner := String(GameState.world.get("plots", {}).get(str(pid), {}).get("owner", ""))
		return ("%s's Home" % owner) if owner != "" else "Home Plot"
	for b in [[Layout.FOREST, "Whisperwood Forest"], [Layout.QUARRY, "Copperback Quarry"], [Layout.LAKE, "Mirror Lake"], [Layout.MEADOW, "Sunpatch Meadow"]]:
		if v.distance_to(Vector2(b[0].center.x, b[0].center.z)) < float(b[0].radius): return b[1]
	return "The Valley"

func _to_map(p: Vector3) -> Vector2:
	var scale := size.x / view_m
	return size * 0.5 + Vector2(p.x - _player_pos.x, p.z - _player_pos.z) * scale

func _inside(m: Vector2, margin: float = 6.0) -> bool:
	return m.distance_to(size * 0.5) < size.x * 0.5 - margin

func _draw_marks() -> void:
	if not _home.is_empty():
		_draw_home()
		return
	var ci := _marks
	var c := size * 0.5
	var r := size.x * 0.5
	# plots
	var my_name := String(GameState.profile.get("name", ""))
	var plots: Dictionary = GameState.world.get("plots", {})
	for i in Layout.PLOTS.size():
		var m := _to_map(Layout.PLOTS[i])
		if not _inside(m, 10): continue
		var owner := String(plots.get(str(i), {}).get("owner", ""))
		if owner == my_name and owner != "":
			_pin(ci, m, UiStyle.GOLD, "home")
		elif owner != "":
			_pin(ci, m, UiStyle.WOOD_LIGHT, "home")
		else:
			_pin(ci, m, Color("d8c39f"), "plot")
	# stations
	for s in [[Layout.SHOP, UiStyle.GOLD, "shop"], [Layout.WARDROBE, UiStyle.PLUM, "wardrobe"], [Layout.WORKBENCH, UiStyle.WOOD, "bench"],
			[Layout.COOKING, UiStyle.BERRY, "cook"], [Layout.NOTICE_BOARD, UiStyle.SKY, "notice"]]:
		var sp: Vector3 = s[0]
		# v13 interiors hook: stations live inside village buildings now; pin their markers instead of the old plaza spots
		var mk: String = {"shop": "market_stall", "wardrobe": "wardrobe", "bench": "smithy_anvil", "cook": "cooking_station"}.get(s[2], "")
		var w := get_node_or_null("/root/Main/WorldRoot/World")
		if mk != "" and w and w.has_method("markers") and VillageInteriors.replaces_outdoor_stations():
			if _station_pins.is_empty(): _station_pins = w.markers()
			sp = _station_pins.get(mk, sp)
		var m2 := _to_map(sp)
		if _inside(m2): _dot(ci, m2, s[1], 6.0)
	# other players
	var my_id := Net.my_id()
	for pid in Net.player_nodes:
		if pid == my_id: continue
		var n: Node3D = Net.player_nodes[pid]
		if not is_instance_valid(n): continue
		var m3 := _to_map(n.global_position)
		if not _inside(m3):
			m3 = c + (m3 - c).normalized() * (r - 8)
		_dot(ci, m3, _peer_color(pid), 7.0)
	# rare fishing pools (sparkles)
	for pool in _pools:
		var pm := _to_map(pool.get("pos", Vector3.ZERO))
		if not _inside(pm, 8): continue
		var pc: Color = UiStyle.GOLD if pool.get("kind", "") == "golden" else (UiStyle.PLUM if pool.get("kind", "") == "moon" else Color("bfefff"))
		var tw := 0.6 + 0.4 * sin(_pulse * 5.0 + pm.x)
		ci.draw_circle(pm, 7.0, Color(pc, 0.35 * tw))
		for k in 4:
			var a := k * PI * 0.5 + _pulse
			ci.draw_line(pm, pm + Vector2(cos(a), sin(a)) * 6.0 * tw, Color.WHITE, 2.0, true)
		ci.draw_circle(pm, 2.5, pc)
	# waypoints
	for wid in _waypoints:
		var wp: Dictionary = _waypoints[wid]
		var m4 := _to_map(wp.pos)
		var off := not _inside(m4, 12)
		if off: m4 = c + (m4 - c).normalized() * (r - 14)
		var pr := 9.0 + sin(_pulse * 4.0) * 2.0
		ci.draw_circle(m4, pr + 6, Color(wp.color, 0.25 + 0.15 * sin(_pulse * 4.0)))
		ci.draw_circle(m4 + Vector2(0, 1.5), pr + 2, Color(0, 0, 0, 0.25))
		ci.draw_circle(m4, pr + 2, Color.WHITE)
		ci.draw_circle(m4, pr, wp.color)
		ci.draw_circle(m4, pr * 0.35, Color.WHITE)
	# me: heading arrow
	var fwd := Vector2(sin(_heading), -cos(_heading))
	var side := Vector2(-fwd.y, fwd.x)
	var tip := c + fwd * 13
	var pts := PackedVector2Array([tip, c - fwd * 8 + side * 9, c - fwd * 3, c - fwd * 8 - side * 9])
	var outline := PackedVector2Array()
	for p in pts: outline.append(c + (p - c) * 1.3)
	ci.draw_colored_polygon(outline, Color.WHITE)
	ci.draw_colored_polygon(pts, UiStyle.BERRY)
	# frame + north
	ci.draw_arc(c, r - 3, 0, TAU, 64, UiStyle.CREAM, 7.0, true)
	ci.draw_arc(c, r - 0.5, 0, TAU, 64, UiStyle.WOOD, 2.5, true)
	ci.draw_arc(c, r - 6.5, 0, TAU, 64, Color(UiStyle.WOOD_DARK, 0.35), 1.5, true)
	var npos := c + Vector2(0, -r + 4)
	ci.draw_circle(npos, 13, UiStyle.BERRY)
	ci.draw_arc(npos, 13, 0, TAU, 24, UiStyle.CREAM, 2.5, true)
	var f := UiStyle.font("bold")
	var nw := f.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	ci.draw_string(f, npos + Vector2(-nw * 0.5, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _dot(ci: CanvasItem, p: Vector2, col: Color, rad: float) -> void:
	ci.draw_circle(p + Vector2(0, 1.5), rad + 2, Color(0, 0, 0, 0.25))
	ci.draw_circle(p, rad + 2, Color.WHITE)
	ci.draw_circle(p, rad, col)

func _pin(ci: CanvasItem, p: Vector2, col: Color, kind: String) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(5)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(2)
	ci.draw_style_box(sb, Rect2(p - Vector2(9, 9), Vector2(18, 18)))
	if kind == "home":
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(0, -5), p + Vector2(5, 0)]), Color.WHITE)
		ci.draw_rect(Rect2(p + Vector2(-3.5, 0), Vector2(7, 5)), Color.WHITE)

static func _peer_color(pid: int) -> Color:
	var cols := [UiStyle.SKY, UiStyle.PLUM, UiStyle.LEAF, UiStyle.GOLD, UiStyle.BERRY, Color("4fc1b0"), Color("e889b5"), Color("8fa6ff")]
	return cols[absi(pid) % cols.size()]
