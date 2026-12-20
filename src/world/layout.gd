class_name Layout
extends RefCounted
## Shared world layout. EVERY team reads positions from here so the pieces line up.
## Units: metres. +X east, -Z north, Y up. Flat play areas sit at y = 0.

const WORLD_HALF := 200.0               # playable terrain spans -200..200 on X and Z
const WATER_Y := -1.2                   # lake/river surface height
const SEED := 20261220

# Village: flat plaza at y=0, radius 28. Public stations live here.
const VILLAGE := Vector3(0, 0, 0)
const VILLAGE_RADIUS := 28.0
const SPAWN := Vector3(0, 0, 10)
const SHOP := Vector3(0, 0, -12)        # market stall (buy seeds/tools, sell goods)
const WARDROBE := Vector3(14, 0, -6)    # changing booth (edit appearance)
const WORKBENCH := Vector3(-14, 0, -6)  # public crafting bench
const COOKING := Vector3(-16, 0, 6)     # public cooking station
const NOTICE_BOARD := Vector3(8, 0, 12) # how-to-play board

# Home plots (DESIGN v12): there are NO plots on the shared map. Every character has an instanced plot far outside the
# valley (see the home section at the end of this file). A plot is a PLOT_SIZE square with a grid of 2 m tiles (16x16).
const PLOT_SIZE := 32.0
const TILE := 2.0
const PLOTS := []                        # retired: kept empty so old loops do nothing. Use plot_center(pid).
const LEGACY_PLOTS := [                  # where the four shared plots used to be (save migration only)
	Vector3(-70, 0, 30),
	Vector3(-70, 0, -15),
	Vector3(-30, 0, 70),
	Vector3(15, 0, 70),
]

# Biomes (centre, radius). World team shapes terrain + scenery, and returns spawn points here.
const FOREST := {"center": Vector3(-85, 0, -105), "radius": 70.0}   # dense trees, bushes, mushrooms
const QUARRY := {"center": Vector3(110, 0, -95), "radius": 55.0}    # hills, rocks, ore
const LAKE := {"center": Vector3(-120, 0, 115), "radius": 42.0}     # fishing
const MEADOW := {"center": Vector3(105, 0, 95), "radius": 60.0}     # flowers, bugs, berries
const RIVER := [Vector3(-120, 0, 115), Vector3(-40, 0, 140), Vector3(60, 0, 150), Vector3(200, 0, 175)]  # polyline

static func plot_rect(id: int) -> Rect2:
	var c := plot_center(id)
	return Rect2(c.x - PLOT_SIZE / 2.0, c.z - PLOT_SIZE / 2.0, PLOT_SIZE, PLOT_SIZE)

## Plot whose build square contains pos (-1 = none, e.g. anywhere in the valley).
static func plot_at(pos: Vector3) -> int:
	var id := home_cell_at(pos)
	if id >= 0 and plot_rect(id).has_point(Vector2(pos.x, pos.z)):
		return id
	return -1

## Tile coords (0..15, 0..15) inside a plot -> world centre of that tile.
static func tile_center(plot_id: int, tx: int, tz: int) -> Vector3:
	var r := plot_rect(plot_id)
	return Vector3(r.position.x + (tx + 0.5) * TILE, 0, r.position.y + (tz + 0.5) * TILE)

static func tile_at(plot_id: int, pos: Vector3) -> Vector2i:
	var r := plot_rect(plot_id)
	return Vector2i(floori((pos.x - r.position.x) / TILE), floori((pos.z - r.position.y) / TILE))

# ---------------------------------------------------------------- home plots (DESIGN v12, team/PLOTS_V12_PLAN.md)
# Every character's plot is its own instance, far outside the valley. An instance is the same PLOT_SIZE square with the
# 2 m grid around home_center(pid); ground is flat at y = 0. Rows alternate either side of z = 0 to keep numbers small.
const HOME_ORIGIN_X := 3072.0
const HOME_SPACING := 256.0
const HOME_COLS := 16
const HOME_WALK_RADIUS := 40.0           # players stay inside this circle around the centre
const HOME_ARRIVE := Vector3(0, 0, 19.5) # where you appear (relative to the centre), facing north towards the house
const HOME_RETURN_GATE := Vector3(0, 0, 23.0)
const HOME_BOARD := Vector3(4.6, 0, 19.2)

static func home_center(pid: int) -> Vector3:
	var col := posmod(pid, HOME_COLS)
	var row := maxi(pid, 0) / HOME_COLS
	var zr := (row + 1) / 2 * (1 if row % 2 == 1 else -1)
	return Vector3(HOME_ORIGIN_X + col * HOME_SPACING, 0, zr * HOME_SPACING)

## True for any point in the far-away region that holds the home instances (the valley is never there).
static func in_home_space(x: float, _z: float) -> bool:
	return x > HOME_ORIGIN_X - HOME_SPACING

## Instance (pid) whose cell contains pos, -1 in the valley. The cell is the whole 256 m square, not just the build area.
static func home_cell_at(pos: Vector3) -> int:
	if not in_home_space(pos.x, pos.z): return -1
	var col := int(round((pos.x - HOME_ORIGIN_X) / HOME_SPACING))
	if col < 0 or col >= HOME_COLS: return -1
	var zr := int(round(pos.z / HOME_SPACING))
	var row := 0 if zr == 0 else (2 * zr - 1 if zr > 0 else -2 * zr)
	return row * HOME_COLS + col

## Centre of a plot (= its home instance).
static func plot_center(id: int) -> Vector3:
	return home_center(id)
