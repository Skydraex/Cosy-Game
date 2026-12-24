extends RefCounted
## (No class_name: users preload it as `const MapGrid = preload("res://src/ui/ui_map_grid.gd")`.)
## SPEC v16 (P38): the map's coordinate grid, so players can say "Starfall Shower at K11" and others find it.
## AD r97: lettered columns west->east (A..Z), NUMBERED rows north->south (1..26). A cell reads column then row: "K11"
## (two letters like "KK" read as debug codes).
## The playable valley (Layout.WORLD_HALF, about -400..400 m) is split into CELLS x CELLS squares of CELL_M metres
## (26 x 26 cells, A-Z: ~31 m on the 800 m map - a short walk across). Shared by the world map (M), the minimap and chat /where.

const CELLS := 26
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

static func cell_m() -> float:
	return Layout.WORLD_HALF * 2.0 / float(CELLS)

static func letter(i: int) -> String:
	return LETTERS[clampi(i, 0, CELLS - 1)]

## Row label: 1..CELLS.
static func row_label(i: int) -> String:
	return str(clampi(i, 0, CELLS - 1) + 1)

## Column / row index of a world position (clamped to the grid).
static func cell_index(p: Vector3) -> Vector2i:
	var half := Layout.WORLD_HALF
	var c := int(floor((p.x + half) / cell_m()))
	var r := int(floor((p.z + half) / cell_m()))
	return Vector2i(clampi(c, 0, CELLS - 1), clampi(r, 0, CELLS - 1))

## "K11" for a world position (column letter, then row number).
static func cell_name(p: Vector3) -> String:
	var i := cell_index(p)
	return letter(i.x) + row_label(i.y)

## Centre of a cell ("K11", case-insensitive) in world space (y = 0), or Vector3.INF when the name is not a cell.
static func cell_center(cell: String) -> Vector3:
	var s := cell.strip_edges().to_upper()
	if s.length() < 2 or s.length() > 3: return Vector3.INF
	var c := LETTERS.find(s[0])
	var num := s.substr(1)
	if not num.is_valid_int(): return Vector3.INF
	var r := int(num) - 1
	if c < 0 or r < 0 or c >= CELLS or r >= CELLS: return Vector3.INF
	var half := Layout.WORLD_HALF
	return Vector3(-half + (c + 0.5) * cell_m(), 0.0, -half + (r + 0.5) * cell_m())

static func in_valley(p: Vector3) -> bool:
	return absf(p.x) <= Layout.WORLD_HALF + 1.0 and absf(p.z) <= Layout.WORLD_HALF + 1.0

## Where the local player is, for /where and the map card: {cell, place, home: bool}.
## Inside an instanced home plot (far outside the valley) the cell is the Home Gate's cell.
static func where(tree: SceneTree) -> Dictionary:
	var me := Net.local_player()
	var p: Vector3 = me.global_position if me else Vector3(Layout.SPAWN)
	var hp := tree.get_first_node_in_group("home_plots") if tree else null
	if hp and hp.has_method("current_pid") and int(hp.current_pid()) >= 0:
		var owner := String(hp.plot_owner(int(hp.current_pid()))) if hp.has_method("plot_owner") else ""
		var mine := owner != "" and owner == String(GameState.profile.get("name", ""))
		var gate := home_gate_position(tree)
		return {"cell": cell_name(gate), "place": "Your home plot" if mine else ("%s's home plot" % owner if owner != "" else "A home plot"),
			"home": true}
	if not in_valley(p):
		return {"cell": cell_name(p), "place": "Beyond the valley", "home": false}
	return {"cell": cell_name(p), "place": area_name(p), "home": false}

static func home_gate_position(tree: SceneTree) -> Vector3:
	var hm: Node = tree.get_first_node_in_group("home_plots") if tree else null
	if hm and hm.has_method("valley_gate_position"):       # SPEC v34: the garden gate, not the archway
		var gp: Vector3 = hm.valley_gate_position()
		if gp != Vector3.INF: return gp
	var w: Node = tree.root.get_node_or_null("Main/WorldRoot/World") if tree else null
	if w and w.has_method("markers"):
		var m: Dictionary = w.markers()
		for k in ["home_gate", "plots_path"]:
			if m.has(k): return m[k]
	return Vector3(-30, 0, 0)

static func area_name(p: Vector3) -> String:
	var v := Vector2(p.x, p.z)
	if v.distance_to(Vector2(Layout.VILLAGE.x, Layout.VILLAGE.z)) < Layout.VILLAGE_RADIUS + 6: return "Hearthvale Village"
	for b in [[Layout.FOREST, "Whisperwood Forest"], [Layout.QUARRY, "Copperback Quarry"], [Layout.LAKE, "Mirror Lake"], [Layout.MEADOW, "Sunpatch Meadow"]]:
		if v.distance_to(Vector2(b[0].center.x, b[0].center.z)) < float(b[0].radius): return b[1]
	return "The Valley"
