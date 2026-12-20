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

# Farm plots: flat squares at y=0, claimable one per player. Grid of 2m tiles (16x16).
const PLOT_SIZE := 32.0
const TILE := 2.0
const PLOTS := [                         # plot centres; id = index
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
	var c: Vector3 = PLOTS[id]
	return Rect2(c.x - PLOT_SIZE / 2.0, c.z - PLOT_SIZE / 2.0, PLOT_SIZE, PLOT_SIZE)

static func plot_at(pos: Vector3) -> int:
	for i in PLOTS.size():
		if plot_rect(i).has_point(Vector2(pos.x, pos.z)):
			return i
	return -1

## Tile coords (0..15, 0..15) inside a plot -> world centre of that tile.
static func tile_center(plot_id: int, tx: int, tz: int) -> Vector3:
	var r := plot_rect(plot_id)
	return Vector3(r.position.x + (tx + 0.5) * TILE, 0, r.position.y + (tz + 0.5) * TILE)

static func tile_at(plot_id: int, pos: Vector3) -> Vector2i:
	var r := plot_rect(plot_id)
	return Vector2i(floori((pos.x - r.position.x) / TILE), floori((pos.z - r.position.y) / TILE))
