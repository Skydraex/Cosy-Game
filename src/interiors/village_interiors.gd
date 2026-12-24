class_name VillageInteriors
extends RefCounted
## DESIGN v13: walk-in village buildings. Site table (rooms, fixtures, stations, markers) + the builder WorldVillage calls.
## Plan and floor plans: team/INTERIORS_V13_PLAN.md. Runtime (inside detection, cut-away, panels): interiors_manager.gd.
##
## Coordinates in a site are per room, relative to the ROOM CENTRE on the floor: +x is the building's local +X (your left as
## you walk in through the front door), -z is toward the back wall, +z toward the plaza (the front).
## Interior half-width of a room = size * 0.75 - 0.3 (3.45 m for 5, 7.2 m for 10, 1.95 m for 3).
## Fixture models face -Z (the side a customer stands on); "wall": "N|E|S|W" + "t" (metres along that wall from its
## centre) puts a wall piece flat on that wall.

const DIR := "res://assets/custom/interiors/"

## Lookdev model name in WorldVillage.RING -> site id.
const MODEL_SITE := {"blacksmith": "smithy", "tavern": "tavern", "general_store": "store", "tailor": "tailor", "cottage_rose": "boutique"}

## Stages can be switched off here while they are being built.
const ENABLED := {"smithy": true, "tavern": true, "store": true, "tailor": true, "boutique": true}

## Wood palettes (AD r62): three values per room (dark joists, mid floor, lighter furniture), different per building.
## part -> {kit surface: [albedo, saturation, (texture taken from this surface)]}. Kit surfaces: hs_floor (floor boards),
## hs_door (ceiling planks), hs_timber (beams, posts, dark furniture parts), hs_wood (wainscot, furniture), hs_pine.
const PAL_SMITHY := {
	"ceil": {"hs_door": [Color(0.4, 0.37, 0.37), 0.5], "hs_timber": [Color(0.42, 0.38, 0.38), 0.6]},
	"walls": {"hs_wood": [Color(0.5, 0.45, 0.43), 0.6], "hs_timber": [Color(0.5, 0.45, 0.44), 0.7]},
	"furn": {"hs_wood": [Color(0.62, 0.56, 0.52), 0.7], "hs_pine": [Color(0.8, 0.74, 0.66), 0.65], "hs_timber": [Color(0.5, 0.45, 0.44), 0.7]},
}
const PAL_TAVERN := {
	"floor": {"hs_floor": [Color(0.5, 0.41, 0.36), 0.75]},
	"ceil": {"hs_door": [Color(0.36, 0.32, 0.32), 0.55], "hs_timber": [Color(0.4, 0.35, 0.34), 0.7]},
	"walls": {"hs_wood": [Color(0.46, 0.38, 0.34), 0.75], "hs_timber": [Color(0.5, 0.43, 0.41), 0.75]},
	"furn": {"hs_wood": [Color(0.7, 0.58, 0.5), 0.8], "hs_pine": [Color(0.92, 0.82, 0.7), 0.7], "hs_timber": [Color(0.55, 0.46, 0.43), 0.75]},
}
const PAL_DINING := {
	"floor": {"hs_floor": [Color(0.58, 0.5, 0.46), 0.7]},
	"ceil": {"hs_door": [Color(0.5, 0.46, 0.45), 0.5], "hs_timber": [Color(0.5, 0.44, 0.42), 0.7]},
	"walls": {"hs_wood": [Color(0.95, 0.9, 0.82), 0.35, "hs_paint"]},
	"furn": {"hs_wood": [Color(0.8, 0.7, 0.62), 0.75], "hs_pine": [Color(1.0, 0.94, 0.84), 0.6]},
}
const PAL_KITCHEN := {
	"floor": {"hs_floor": [Color(1.0, 0.96, 0.9), 0.4]},
	"ceil": {"hs_door": [Color(0.8, 0.78, 0.76), 0.4], "hs_timber": [Color(0.62, 0.56, 0.54), 0.6]},
	"walls": {"hs_wood": [Color(1.0, 0.98, 0.94), 0.25, "hs_paint"]},
	"furn": {"hs_wood": [Color(0.95, 0.9, 0.82), 0.5], "hs_pine": [Color(1.15, 1.12, 1.05), 0.45], "hs_timber": [Color(0.7, 0.64, 0.6), 0.6]},
}
const PAL_STORE := {
	"floor": {"hs_floor": [Color(0.8, 0.75, 0.68), 0.5]},
	"ceil": {"hs_door": [Color(0.56, 0.52, 0.5), 0.5], "hs_timber": [Color(0.52, 0.46, 0.44), 0.7]},
	"walls": {"hs_wood": [Color(0.62, 0.78, 0.74), 0.7, "hs_paint"]},
	"furn": {"hs_wood": [Color(0.6, 0.78, 0.74), 0.75, "hs_paint"], "hs_pine": [Color(1.05, 0.98, 0.86), 0.7], "hs_timber": [Color(0.42, 0.6, 0.58), 0.7, "hs_paint"]},
}
const PAL_TAILOR := {
	"floor": {"hs_floor": [Color(1.0, 0.9, 0.78), 0.55]},
	"ceil": {"hs_door": [Color(0.72, 0.68, 0.66), 0.45], "hs_timber": [Color(0.62, 0.55, 0.52), 0.6]},
	"walls": {"hs_wood": [Color(0.98, 0.86, 0.86), 0.5, "hs_paint"]},
	"furn": {"hs_wood": [Color(1.0, 0.92, 0.82), 0.55], "hs_pine": [Color(1.12, 1.06, 0.98), 0.5], "hs_timber": [Color(0.8, 0.7, 0.64), 0.6]},
}
## Kit armchair cloth is pastel teal: multiply it to another colour per room.
const CLOTH_RUST := {"hs_cloth": [Color(1.9, 0.62, 0.42), 0.85]}
const CLOTH_MUSTARD := {"hs_cloth": [Color(1.95, 1.15, 0.38), 0.85]}
const CLOTH_PLUM := {"hs_cloth": [Color(1.5, 0.62, 0.95), 0.8]}
const WOOD_NATURAL := {"hs_wood": [Color(0.84, 0.74, 0.62), 0.8], "hs_timber": [Color(0.6, 0.5, 0.44), 0.75], "hs_pine": [Color(1.05, 0.96, 0.84), 0.7]}

const SITES := {
	# ------------------------------------------------------------------------------------------ Ironbell Smithy
	"smithy": {
		"name": "Ironbell Smithy", "front_r": 27.5, "sign": "hammer",
		"roof": Color("#6d8fa8"), "plaster": Color("#bfb09c"), "style": 1,
		# mood: the forge is the key light, the room is dim and warm, cool daylight only at the windows
		"ambient": 0.3, "palette": PAL_SMITHY,
		"rooms": {
			"forge": {"size": 5, "gx": 0, "gz": 0, "fireplace": false, "upper": true},
			"store": {"size": 3, "gx": 5, "gz": 1},
		},
		"front": ["forge", "S", 2],
		"arches": [["store", "W", 1]],
		"fixtures": [
			{"m": "forge_floor", "room": "forge", "x": 0.0, "z": 0.0, "solid": false},
			{"m": "forge", "room": "forge", "x": 0.0, "z": -0.4, "fx": "forge",
				"station": {"label": "Smelt at the Forge", "panel": "crafting", "data": {"station": "workbench", "groups": ["Smelting"], "title": "Forge"}, "radius": 2.1, "focus": Vector3(0, 1.0, 0)}},
			{"m": "bellows", "room": "forge", "x": -1.85, "z": -0.4, "fx": "bellows"},
			{"m": "anvil", "room": "forge", "x": 1.55, "z": 1.0, "r": 20,
				"station": {"label": "Make Tools at the Anvil", "panel": "crafting", "data": {"station": "workbench", "groups": ["Tools"], "title": "Anvil"}, "radius": 1.7, "focus": Vector3(0, 0.9, 0)}},
			{"m": "quench_trough", "room": "forge", "x": 2.2, "z": -2.95, "fx": "steam"},
			{"m": "bucket", "room": "forge", "x": 2.85, "z": 1.15},   # out of the store arch (P47) {"m": "bucket_empty", "room": "forge", "x": 0.95, "z": -2.9, "r": 40},
			{"m": "grindstone", "room": "forge", "x": -0.6, "z": -2.85, "r": 90},
			{"m": "ingot_stack", "room": "forge", "x": 2.75, "z": 1.9, "r": 90},
			{"m": "counter_smith", "room": "forge", "x": -2.45, "z": 1.52, "r": -90,     # QA v3: 0.18 off the cask stack
				"station": {"label": "Tool Repairs and Manuals", "panel": "smith", "radius": 1.9, "focus": Vector3(0, 1.1, -0.5)}},
			{"m": "stool", "room": "forge", "x": -3.05, "z": 2.75, "s": 0.8},
			{"m": "tool_rack", "room": "forge", "wall": "N", "t": 0.0},
			{"m": "tool_rack", "room": "forge", "wall": "W", "t": -0.1},
			{"m": "apron_peg", "room": "forge", "wall": "E", "t": -2.9, "solid": false},
			{"m": "apron_peg", "room": "forge", "wall": "S", "t": 2.95, "solid": false},
			{"m": "coal_bin", "room": "forge", "x": -2.75, "z": -2.85},
			{"m": "ore_crates", "room": "forge", "x": 2.6, "z": 2.85, "r": 180},
			{"m": "cask_stack", "room": "forge", "x": -2.7, "z": 3.05, "s": 0.75},
			{"m": "rush_mat", "room": "forge", "x": 0.0, "z": 2.75, "y": 0.23, "solid": false},
			{"m": "lantern", "room": "forge", "x": -2.2, "z": 1.9, "y": 3.3, "light": 0.8},
			{"m": "lantern", "room": "forge", "x": 2.3, "z": 2.2, "y": 3.3, "light": 0.7},
			{"m": "smithy_chimney", "room": "forge", "outwall": "W", "t": -1.2, "fx": "chimney"},
			{"m": "workbench_smith", "room": "store", "x": 1.5, "z": 0.0, "r": 90,
				"station": {"label": "Craft at the Workbench", "panel": "crafting", "data": {"station": "workbench"}, "radius": 1.7, "focus": Vector3(0, 1.0, 0)}},
			{"m": "sack_pile", "room": "store", "x": -0.6, "z": 1.35, "s": 0.8},
			{"m": "ingot_stack", "room": "store", "x": -0.9, "z": -1.45, "s": 0.9},
			{"m": "apron_peg", "room": "store", "wall": "N", "t": 1.3, "solid": false},
			{"m": "lantern", "room": "store", "x": 0.0, "z": 0.0, "y": 3.3, "light": 0.9},
			{"m": "rush_mat", "room": "store", "x": -0.2, "z": 0.0, "r": 90, "s": 0.9, "solid": false},
		],
		"markers": {
			"smithy_anvil": ["forge", 1.65, 0.05, Vector2(0, 1)],
			"smithy_forge": ["forge", 0.0, 1.05, Vector2(0, -1)],     # QA v3: work contact within 0.15 of the forge face, so NPC stations don't add a second forge
			"smithy_counter": ["forge", -3.08, 1.52, Vector2(1, 0)],
			"smithy_visit": ["forge", -1.35, 1.72, Vector2(-1, 0)],
			"workbench": ["store", 0.6, 0.0, Vector2(1, 0)],
		},
		# [room, x, y, z, energy, range, (colour)]: weak warm fill + cool lavender daylight by the windows
		"lights": [["forge", 0.0, 2.7, 2.4, 0.15, 6.0], ["forge", -2.9, 1.9, -1.5, 0.4, 3.4, Color(0.68, 0.7, 1.0)], ["forge", 2.9, 1.9, 1.5, 0.35, 3.4, Color(0.68, 0.7, 1.0)],
			["forge", -2.9, 2.2, 2.9, 0.22, 3.0, Color(0.66, 0.66, 0.95)], ["forge", 2.9, 2.2, -2.9, 0.22, 3.0, Color(0.66, 0.66, 0.95)],
			["store", 0.0, 2.6, 0.0, 0.45, 4.5]],
	},
	# ------------------------------------------------------------------------------------------ The Snug Lantern + Lantern Kitchen
	"tavern": {
		"name": "The Snug Lantern", "front_r": 25.0, "sign": "hearth_lantern", "sign2": ["dining", "veggie_stew"],
		"roof": Color("#c77b52"), "plaster": Color("#ecd6ae"), "style": 2,
		# mood: warm and dim in the hall (hearth, candles, lanterns); bright copper kitchen; soft dining room
		"ambient": 0.32, "room_ambient": {"kitchen": 0.95, "dining": 0.6}, "palette": PAL_TAVERN, "room_palette": {"kitchen": PAL_KITCHEN, "dining": PAL_DINING}, "tiles_max": 5, "room_plaster": {"kitchen": Color("#fff6e6"), "dining": Color("#f6e3c4")},
		"rooms": {
			"hall": {"size": 10, "gx": 0, "gz": 0, "upper": true},
			"dining": {"size": 5, "gx": 10, "gz": 5, "style": 2, "upper": true},
			"kitchen": {"size": 5, "gx": 10, "gz": 0, "fireplace": false, "style": 2},
		},
		"front": ["hall", "S", 4],
		"arches": [["dining", "W", 2], ["dining", "N", 2], ["kitchen", "W", 2], ["dining", "S", 2]],
		"fixtures": [
			# --- hall: bar along the west wall
			{"m": "porch", "room": "hall", "outwall": "S", "t": 0.75, "solid": false, "paint": Color("#d9b77a")},
			{"m": "smithy_chimney", "room": "hall", "outwall": "W", "t": -4.5},
			{"m": "backbar", "room": "hall", "wall": "W", "t": -2.5},
			{"m": "bar", "room": "hall", "x": -5.25, "z": -2.5, "r": -90},
			# bar stools 0.67 m off the bar so the r96 standing point (stool + 0.40 toward the bar) is clear of it (QA v3)
			{"m": "stool", "room": "hall", "x": -4.0, "z": -4.0}, {"m": "stool", "room": "hall", "x": -4.0, "z": -3.0},
			{"m": "stool", "room": "hall", "x": -4.0, "z": -2.0}, {"m": "stool", "room": "hall", "x": -4.0, "z": -1.0},
			{"m": "cask_stack", "room": "hall", "x": -6.35, "z": -6.3},
			{"m": "cask_stack", "room": "hall", "x": -6.3, "z": 6.2, "r": 90},
			# --- hearth corner (the kit fireplace sits on the back wall at x = 0.75)
			{"m": "rug_tavern", "room": "hall", "x": 0.75, "z": -4.9, "solid": false},
			{"m": "rug_tavern", "room": "hall", "x": 0.7, "z": 0.3, "s": 1.25, "r": 90, "solid": false},
			{"k": "furn_armchair", "room": "hall", "x": -0.75, "z": -5.3, "r": 150, "pal": CLOTH_RUST},
			{"k": "furn_armchair", "room": "hall", "x": 2.25, "z": -5.3, "r": 210, "pal": CLOTH_RUST},
			{"k": "decor_basket", "room": "hall", "x": 2.3, "z": -6.6},
			# --- trestle tables with benches
			{"m": "trestle_table", "room": "hall", "x": 4.0, "z": -2.2},
			{"m": "bench", "room": "hall", "x": 4.0, "z": -2.98}, {"m": "bench", "room": "hall", "x": 4.0, "z": -1.42},
			{"m": "trestle_table_b", "room": "hall", "x": 4.0, "z": 1.9},
			{"m": "bench", "room": "hall", "x": 4.0, "z": 1.12}, {"m": "bench", "room": "hall", "x": 4.0, "z": 2.68},
			{"m": "trestle_table_b", "room": "hall", "x": -4.4, "z": 3.3, "r": 90,
				"station": {"label": "Play Lantern Pairs", "panel": "pairs", "radius": 1.9, "focus": Vector3(0, 0.9, 0)}},
			{"m": "bench", "room": "hall", "x": -5.18, "z": 3.3, "r": 90}, {"m": "bench", "room": "hall", "x": -3.62, "z": 3.3, "r": 90},
			# --- front half of the hall: a fourth table, wall benches, casks, a runner from the door
			{"m": "trestle_table", "room": "hall", "x": 4.2, "z": 5.3},
			{"m": "bench", "room": "hall", "x": 4.2, "z": 4.52}, {"m": "bench", "room": "hall", "x": 4.2, "z": 6.08},
			{"m": "bench", "room": "hall", "x": -4.4, "z": 6.95}, {"m": "bench", "room": "hall", "x": 2.9, "z": 6.95, "s": 0.9},
			{"m": "cask_stack", "room": "hall", "x": 6.45, "z": 2.0, "r": 90, "s": 0.9},
			{"m": "hat_stand", "room": "hall", "x": -1.0, "z": 6.8},
			{"m": "rush_mat", "room": "hall", "x": 0.75, "z": 5.6, "r": 90, "s": 1.5, "solid": false},
			{"m": "rush_mat", "room": "hall", "x": -2.6, "z": -2.5, "r": 90, "s": 1.6, "solid": false},
			{"m": "sideboard", "room": "hall", "wall": "E", "t": 0.2, "paint": Color("#8a5a3c")},
			{"m": "lantern", "room": "hall", "x": 4.2, "z": 5.3, "y": 3.3, "light": 0.9},
			{"m": "lantern", "room": "hall", "x": 6.4, "z": -1.8, "y": 3.3, "light": 0.7},
			# --- dice table in the middle of the room
			{"m": "dice_table", "room": "hall", "x": 0.7, "z": 0.3, "fx": "dice",
				"station": {"label": "Join the Dice Table", "panel": "dice", "radius": 1.9, "focus": Vector3(0, 0.9, 0)}},
			{"m": "stool", "room": "hall", "x": 0.7, "z": -0.75, "s": 0.7, "solid": false}, {"m": "stool", "room": "hall", "x": 1.75, "z": 0.3, "s": 0.7, "solid": false},
			{"m": "stool", "room": "hall", "x": -0.35, "z": 0.3, "s": 0.7, "solid": false}, {"m": "stool", "room": "hall", "x": 0.7, "z": 1.23, "s": 0.7, "solid": false},     # player's stool, 0.12 in: forearms reach the table (AD r80)
			# --- stage corner
			{"m": "stage", "room": "hall", "x": 5.9, "z": -5.85, "r": 90, "light": 0.6, "box": Vector3(2.6, 0.28, 2.2)},
			# --- lights and wall clutter
			{"m": "chandelier", "room": "hall", "x": 0.7, "z": 0.3, "y": 3.34, "light": 1.1},
			{"m": "chandelier", "room": "hall", "x": 4.0, "z": -0.2, "y": 3.34, "light": 0.95},
			{"m": "chandelier", "room": "hall", "x": -4.2, "z": 2.6, "y": 3.34, "light": 0.95},
			{"m": "lantern", "room": "hall", "x": -5.9, "z": -2.5, "y": 3.3, "light": 1.0},
			{"m": "lantern", "room": "hall", "x": 0.75, "z": 6.0, "y": 3.3, "light": 0.9},
			{"k": "decor_frame_a", "room": "hall", "wall": "N", "t": -3.75}, {"k": "decor_frame_b", "room": "hall", "wall": "N", "t": 3.75},
			{"k": "decor_shelf_books", "room": "hall", "wall": "E", "t": -6.2}, {"k": "decor_clock", "room": "hall", "wall": "S", "t": -3.75},
			{"k": "decor_frame_b", "room": "hall", "wall": "S", "t": 3.75}, {"k": "decor_herbs", "room": "hall", "wall": "W", "t": 0.75},
			{"k": "decor_frame_a", "room": "hall", "wall": "W", "t": 6.75}, {"k": "decor_plant", "room": "hall", "x": 6.6, "z": 6.6},
			{"k": "decor_plant", "room": "hall", "x": -2.2, "z": 6.7},
			# --- dining room
			{"m": "dining_table", "room": "dining", "x": -1.9, "z": 1.85}, {"m": "dining_table", "room": "dining", "x": 1.9, "z": 1.85},
			{"m": "dining_table", "room": "dining", "x": 1.9, "z": -1.75},
			{"k": "furn_chair", "room": "dining", "x": -2.95, "z": 1.85, "r": 90}, {"k": "furn_chair", "room": "dining", "x": -1.05, "z": 1.85, "r": -90},
			{"k": "furn_chair", "room": "dining", "x": 1.05, "z": 1.85, "r": 90}, {"k": "furn_chair", "room": "dining", "x": 2.95, "z": 1.85, "r": -90},
			{"k": "furn_chair", "room": "dining", "x": 1.9, "z": -2.6, "r": 0}, {"k": "furn_chair", "room": "dining", "x": 1.9, "z": -0.9, "r": 180},
			{"m": "sideboard", "room": "dining", "wall": "E", "t": 0.0, "paint": Color("#f1e6d0")},
			{"m": "rug_tavern", "room": "dining", "x": -1.5, "z": -1.8, "s": 0.8, "solid": false},
			{"k": "furn_armchair", "room": "dining", "x": -2.55, "z": -2.55, "r": 135, "pal": CLOTH_PLUM},   # clear of the hall arch (P47)
			{"m": "lantern", "room": "dining", "x": 0.0, "z": 0.0, "y": 3.3, "light": 1.2},
			{"k": "decor_frame_a", "room": "dining", "wall": "W", "t": 2.6}, {"k": "decor_plant", "room": "dining", "x": 3.0, "z": 3.0},
			# --- kitchen
			{"m": "range", "room": "kitchen", "wall": "N", "t": 0.0, "fx": "range", "light": 0.5,
				"station": {"label": "Cook at the Range", "panel": "crafting", "data": {"station": "cooking"}, "radius": 1.9, "focus": Vector3(0, 1.0, -0.6)}},
			{"m": "range", "room": "kitchen", "wall": "E", "t": 0.0, "fx": "range", "light": 0.5,
				"station": {"label": "Cook at the Range", "panel": "crafting", "data": {"station": "cooking"}, "radius": 1.9, "focus": Vector3(0, 1.0, -0.6)}},
			{"m": "pantry_shelf", "room": "kitchen", "wall": "N", "t": 2.25, "d": 0.12},     # QA v2 S2: its back sat 8 mm into the wall collider
			{"m": "sink", "room": "kitchen", "wall": "N", "t": -2.75},
			{"m": "prep_table", "room": "kitchen", "x": 1.2, "z": 0.75, "r": 90},
			{"m": "pot_rack", "room": "kitchen", "x": 1.2, "z": 0.75, "y": 3.34, "r": 90, "solid": false},
			{"m": "rug_kitchen", "room": "kitchen", "x": 0.0, "z": -1.75, "solid": false},
			{"m": "counter_pass", "room": "kitchen", "x": -2.1, "z": 2.1, "r": -90,
				"station": {"label": "Learn Recipes from the Chef", "panel": "chef", "radius": 1.9, "focus": Vector3(0, 1.1, -0.5)}},
			{"m": "sack_pile", "room": "kitchen", "x": 2.5, "z": 2.75, "s": 0.75, "r": 180},
			{"m": "lantern", "room": "kitchen", "x": -1.2, "z": -0.6, "y": 3.3, "light": 1.2},
			{"k": "decor_herbs", "room": "kitchen", "wall": "W", "t": -2.4}, {"k": "decor_shelf_books", "room": "kitchen", "wall": "W", "t": 2.3},
		],
		"markers": {
			"tavern_bar": ["hall", -6.15, -2.5, Vector2(1, 0)],
			"tavern_hearth": ["hall", -0.75, -5.3, Vector2(0.5, -0.87)],
			"tavern_inside_spot": ["hall", -1.5, 4.5, Vector2(0, -1)],
			"tavern_seat_1": ["hall", 3.5, -2.98, Vector2(0, 1)], "tavern_seat_2": ["hall", 4.6, -1.42, Vector2(0, -1)],
			"tavern_seat_3": ["hall", 3.5, 1.12, Vector2(0, 1)], "tavern_seat_4": ["hall", 4.6, 2.68, Vector2(0, -1)],
			"tavern_seat_5": ["hall", -5.18, 2.8, Vector2(1, 0)], "tavern_seat_6": ["hall", -3.62, 3.8, Vector2(-1, 0)],
			"tavern_seat_7": ["hall", 2.25, -5.3, Vector2(-0.5, -0.87)], "tavern_seat_8": ["hall", 4.6, -2.98, Vector2(0, 1)],
			"tavern_dice_1": ["hall", 0.7, -0.75, Vector2(0, 1)], "tavern_dice_2": ["hall", 1.75, 0.3, Vector2(-1, 0)],
			"tavern_dice_3": ["hall", -0.35, 0.3, Vector2(1, 0)], "tavern_dice_seat": ["hall", 0.7, 1.23, Vector2(0, -1)],
			"tavern_stool_1": ["hall", -4.4, -3.0, Vector2(-1, 0)], "tavern_stool_2": ["hall", -4.4, -1.0, Vector2(-1, 0)],     # r96: stool + 0.40 toward the bar
			"tavern_stage": ["hall", 5.7, -5.85, Vector2(-1, 0), 0.28],
			"kitchen_range": ["kitchen", 0.0, -2.1, Vector2(0, -1)],
			"cooking_station": ["kitchen", 0.0, -2.1, Vector2(0, -1)],
			"kitchen_pass": ["kitchen", -2.85, 2.1, Vector2(1, 0)],
			# r96 seat rule (QA v3): marker = chair centre + 0.40 m along the facing, so the hips land on the seat. The two
			# chairs are pulled out 0.2 m so that standing point is at the table edge, not inside the table
			"dining_seat_1": ["dining", -2.55, 1.85, Vector2(1, 0)], "dining_seat_2": ["dining", 2.55, 1.85, Vector2(-1, 0)],
		},
		"lights": [["hall", -2.5, 2.7, -3.0, 0.3, 9.0], ["hall", 3.5, 2.7, 3.5, 0.3, 9.0], ["dining", 0.0, 2.6, 0.0, 0.6, 7.0], ["kitchen", 0.0, 2.6, 0.5, 1.3, 7.5, Color(1.0, 0.9, 0.74)]],
	},
	# ------------------------------------------------------------------------------------------ Pennywhistle Provisions
	"store": {
		"name": "Pennywhistle Provisions", "front_r": 28.0, "sign": "seed_carrot", "sign_dx": 3.2,
		"roof": Color("#c9744a"), "plaster": Color("#f7e2a6"), "style": 0, "ambient": 0.8, "palette": PAL_STORE,
		"rooms": {"shop": {"size": 5, "gx": 0, "gz": 0, "fireplace": false, "upper": true}},
		"front": ["shop", "S", 2],
		"arches": [],
		"fixtures": [
			{"m": "awning", "room": "shop", "outwall": "S", "t": 1.6, "solid": false, "awn": [Color("#d9534a"), Color("#fbf3df")]},
			{"m": "awning", "room": "shop", "outwall": "S", "t": -1.6, "solid": false, "awn": [Color("#d9534a"), Color("#fbf3df")]},
			{"m": "produce_stand", "room": "shop", "outwall": "S", "t": -2.3, "pal": WOOD_NATURAL},
			{"m": "cask_stack", "room": "shop", "outwall": "S", "t": 2.7, "out": 0.6, "s": 0.8, "pal": WOOD_NATURAL},
			{"m": "goods_shelf", "room": "shop", "wall": "N", "t": 0.0},
			{"m": "counter_shop", "room": "shop", "x": 0.0, "z": -1.9, "r": 180, "pal": WOOD_NATURAL,
				"station": {"label": "Buy and Sell", "panel": "shop", "radius": 2.1, "focus": Vector3(0, 1.1, -0.5)}},
			{"m": "seed_rack", "room": "shop", "wall": "W", "t": 0.0},
			{"m": "goods_shelf_b", "room": "shop", "wall": "E", "t": 0.0},
			{"m": "produce_stand", "room": "shop", "x": -2.35, "z": 3.4, "pal": WOOD_NATURAL},
			{"m": "sack_pile", "room": "shop", "x": 2.3, "z": 2.75, "s": 0.85, "r": 180, "pal": WOOD_NATURAL},
			{"m": "cask_stack", "room": "shop", "x": 2.75, "z": -2.8, "s": 0.8, "pal": WOOD_NATURAL},
			{"m": "ore_crates", "room": "shop", "x": -2.75, "z": -2.8, "s": 0.8, "pal": WOOD_NATURAL},
			{"m": "rug_store", "room": "shop", "x": 0.0, "z": 0.9, "s": 1.2, "solid": false},
			{"k": "decor_basket", "room": "shop", "x": 1.9, "z": -1.7},
			# cheerful clutter: goods stacked in front of the counter and along the walls, things to walk round
			{"m": "ore_crates", "room": "shop", "x": -1.75, "z": -1.15, "s": 0.75, "r": 20, "pal": WOOD_NATURAL},
			{"m": "sack_pile", "room": "shop", "x": -2.7, "z": 1.35, "s": 0.7, "r": 90, "pal": WOOD_NATURAL},
			{"m": "cask_stack", "room": "shop", "x": 2.85, "z": 1.3, "s": 0.7, "r": 90, "pal": WOOD_NATURAL},
			{"m": "bucket_empty", "room": "shop", "x": 1.55, "z": -1.05, "s": 0.9}, {"m": "bucket", "room": "shop", "x": -0.95, "z": -1.0, "s": 0.8},
			{"k": "decor_basket", "room": "shop", "x": -1.2, "z": 2.4},     # (the shop plant is gone: no room for it beside the sack pile, QA v3 S1)
			{"m": "apron_peg", "room": "shop", "wall": "S", "t": -3.0, "solid": false},     # QA v1: a wall peg needs no collider (it boxed the produce stand)
			{"m": "lantern", "room": "shop", "x": 0.0, "z": -2.3, "y": 3.3, "light": 0.9},
			{"m": "lantern", "room": "shop", "x": -1.5, "z": 0.6, "y": 3.3, "light": 1.1},
			{"m": "lantern", "room": "shop", "x": 1.5, "z": 0.6, "y": 3.3, "light": 1.1},
			{"k": "decor_herbs", "room": "shop", "wall": "S", "t": 3.0}, {"k": "decor_clock", "room": "shop", "wall": "E", "t": 2.9},
			{"k": "decor_frame_b", "room": "shop", "wall": "W", "t": -2.9},
		],
		"markers": {
			"market_stall": ["shop", 0.0, -2.62, Vector2(0, 1)],
			"shop": ["shop", 0.0, -2.62, Vector2(0, 1)],
			"store_counter": ["shop", 0.0, -0.9, Vector2(0, -1)],
		},
		"lights": [["shop", 0.0, 2.6, 0.0, 1.0, 7.5]],
	},
	# ------------------------------------------------------------------------------------------ Thimble & Thread
	"tailor": {
		"name": "Thimble & Thread", "front_r": 26.5, "sign": "hearthkeeper_sash", "sign_dx": 3.2,
		"roof": Color("#c29db0"), "plaster": Color("#f6dcdc"), "style": 1, "ambient": 0.75, "palette": PAL_TAILOR,
		"rooms": {"shop": {"size": 5, "gx": 0, "gz": 0, "upper": true}},
		"front": ["shop", "S", 2],
		"arches": [],
		"fixtures": [
			{"m": "awning", "room": "shop", "outwall": "S", "t": 1.6, "solid": false, "awn": [Color("#a77f98"), Color("#f6e8e2")], "scallop": true},
			{"m": "mannequin", "room": "shop", "outwall": "S", "t": -2.5, "out": 0.7},
			{"m": "mirror", "room": "shop", "x": -3.0, "z": 0.0, "r": -90, "fx": "mirror",
				"station": {"label": "Change Outfit at the Mirror", "panel": "wardrobe", "radius": 2.2, "focus": Vector3(0, 1.2, -0.6)}},
			{"k": "decor_rug", "room": "shop", "x": -1.6, "z": 0.0, "s": 1.0, "solid": false},
			{"m": "fabric_shelf", "room": "shop", "wall": "E", "t": 0.0},
			{"m": "counter_tailor", "room": "shop", "x": 2.0, "z": 0.0, "r": 90},
			{"m": "sewing_table", "room": "shop", "x": 2.3, "z": -2.75, "r": 180},
			{"m": "stool", "room": "shop", "x": 2.3, "z": -2.0, "s": 0.65},
			{"m": "mannequin", "room": "shop", "x": -1.5, "z": 2.9, "r": 180},
			{"m": "mannequin_b", "room": "shop", "x": 1.5, "z": 2.9, "r": 180},
			{"m": "changing_screen", "room": "shop", "x": -2.3, "z": -2.5, "r": 150},
			{"m": "hat_stand", "room": "shop", "x": -2.9, "z": 2.9},
			{"k": "furn_armchair", "room": "shop", "x": 0.75, "z": -1.7, "r": 200, "pal": CLOTH_MUSTARD},
			{"k": "decor_basket", "room": "shop", "x": -1.0, "z": -2.3},     # was in the N wall collider (lab wall-prop check)
			{"m": "lantern", "room": "shop", "x": -1.2, "z": 0.8, "y": 3.3, "light": 1.2},
			{"m": "lantern", "room": "shop", "x": 1.0, "z": 1.6, "y": 3.3, "light": 1.0},
			{"k": "decor_frame_a", "room": "shop", "wall": "W", "t": -2.9}, {"k": "decor_frame_b", "room": "shop", "wall": "W", "t": 2.9},
			{"k": "decor_curtains", "room": "shop", "wall": "S", "t": -1.5}, {"k": "decor_curtains", "room": "shop", "wall": "S", "t": 1.5},
		],
		"markers": {
			"wardrobe": ["shop", 2.85, 0.0, Vector2(-1, 0)],
			"tailor_mirror": ["shop", -1.8, 0.0, Vector2(-1, 0)],
		},
		"lights": [["shop", 0.0, 2.6, 0.3, 1.0, 7.5]],
	},
	# ------------------------------------------------------------------------------------------ boutique (closed)
	"boutique": {
		"name": "Boutique (opening soon)", "front_r": 27.0, "sign": "starheart", "locked": true,
		"roof": Color("#a892d6"), "plaster": Color("#fff8f0"), "style": 1,
		"rooms": {"shop": {"size": 3, "gx": 0, "gz": 0, "upper": true}},
		"front": ["shop", "S", 1],
		"arches": [],
		"fixtures": [
			{"m": "mannequin_b", "room": "shop", "x": -1.1, "z": 1.2, "r": 180},
			{"m": "lantern", "room": "shop", "x": 0.0, "z": 0.6, "y": 3.3, "light": 0.8},
			{"m": "easel_sign", "room": "shop", "x": 1.55, "z": 3.3, "r": 195, "outside": true, "fx": "soon"},
		],
		"markers": {"boutique_door": ["shop", 0.0, 3.6, Vector2(0, -1), -0.2]},
		"lights": [["shop", 0.0, 2.4, 0.0, 0.6, 4.5]],
	},
}

## Buildings built for the current world (VillageBuilding nodes). Cleared when a new village is built.
static var buildings: Array = []
static var _scenes: Dictionary = {}

static func site_for_model(model: String) -> String:
	var id := String(MODEL_SITE.get(model, ""))
	return id if id != "" and bool(ENABLED.get(id, false)) and SITES.has(id) else ""

static func handles(model: String) -> bool:
	return site_for_model(model) != "" and ResourceLoader.exists("res://assets/custom/housing/wall_plain_a.glb")

static func reset() -> void:
	buildings.clear()

## True when the outdoor stall / booth / workbench / stove are replaced by buildings in this world (stage 5).
static func replaces_outdoor_stations() -> bool:
	for id in ["smithy", "tavern", "store", "tailor"]:
		if not bool(ENABLED.get(id, false)): return false
	return ResourceLoader.exists("res://assets/custom/housing/wall_plain_a.glb") and ResourceLoader.exists(DIR + "forge.glb")

## Builds the site for a ring building. `angle` = ring angle (radians, atan2(z, x)); the front door faces the plaza centre.
## Returns the VillageBuilding (already in the tree under `parent`).
static func build_site(model: String, angle: float, parent: Node3D, ground_y := 0.0) -> Node3D:
	var id := site_for_model(model)
	var site: Dictionary = SITES[id]
	var b: Node3D = load("res://src/interiors/village_building.gd").new()
	b.name = "Interior_" + id
	var r: float = float(site.front_r)
	var to_c := -Vector3(cos(angle), 0, sin(angle))
	b.position = Vector3(cos(angle) * r, ground_y, sin(angle) * r)
	b.rotation.y = atan2(to_c.x, to_c.z)        # local +Z looks at the plaza centre
	parent.add_child(b)
	begin_static_kit()
	b.call("build_site", id, site)
	end_static_kit()
	buildings.append(b)
	return b

static func building(site_id: String) -> Node3D:
	for b in buildings:
		if is_instance_valid(b) and String(b.get("site_id")) == site_id: return b
	return null

## The building whose interior contains a world position (null if none).
static func building_at(pos: Vector3, grow := 0.0) -> Node3D:
	for b in buildings:
		if is_instance_valid(b) and b.is_inside_tree() and bool(b.call("contains", pos, grow)): return b
	return null

## Floor height at a world position: the interior floor inside a building, else -INF.
static func floor_y(x: float, z: float) -> float:
	for b in buildings:
		if is_instance_valid(b) and b.is_inside_tree():
			var p: Vector3 = b.global_position
			if absf(x - p.x) > 30.0 or absf(z - p.z) > 30.0: continue
			if bool(b.call("contains", Vector3(x, p.y + 1.0, z), 0.25)): return p.y + HouseKit.FLOOR_Y
	return -INF

## World-space footprint corner lists (4 corners per room), for scenery keep-outs.
static func footprints() -> Array:
	var out: Array = []
	for b in buildings:
		if is_instance_valid(b): out.append_array(b.call("footprint_corners"))
	return out

## Interior-only surface variants (glTF material names starting "iv_"): [HouseKit base surface, texture set ("" = keep), colour].
const VARIANTS := {
	"iv_hearth": ["hs_stone", "", Color(0.72, 0.64, 0.54)],        # warm fieldstone #A6957F-ish, soot comes from vertex colour
	"iv_flag": ["hs_stone", "flagstone", Color(0.62, 0.58, 0.55)],  # forge-room flags
	"iv_leather": ["hs_cloth", "leather_dark", Color(0.75, 0.62, 0.5)],
}
static var _variant_mats: Dictionary = {}

static func variant_material(mname: String) -> ShaderMaterial:
	var key := ""
	for k in VARIANTS:
		if mname.begins_with(k): key = k
	if key == "": return null
	if _variant_mats.has(key): return _variant_mats[key]
	var d: Array = VARIANTS[key]
	var m: ShaderMaterial = HouseKit.surface_material(String(d[0])).duplicate()
	var set_name := String(d[1])
	var tres := HouseKit.TEX_DIR + "%s/%s.tres" % [set_name, set_name]
	if set_name != "" and ResourceLoader.exists(tres):
		var sm := load(tres) as StandardMaterial3D
		if sm and sm.albedo_texture:
			m.set_shader_parameter("albedo_tex", sm.albedo_texture)
			m.set_shader_parameter("use_albedo_tex", true)
			m.set_shader_parameter("use_normal_tex", sm.normal_texture != null)
			if sm.normal_texture: m.set_shader_parameter("normal_tex", sm.normal_texture)
			m.set_shader_parameter("use_roughness_tex", sm.roughness_texture != null)
			if sm.roughness_texture: m.set_shader_parameter("roughness_tex", sm.roughness_texture)
			m.set_shader_parameter("use_ao_tex", sm.ao_texture != null)
			if sm.ao_texture: m.set_shader_parameter("ao_tex", sm.ao_texture)
			m.set_shader_parameter("uv1_scale", sm.uv1_scale)
	m.set_shader_parameter("albedo", d[2])
	m.set_shader_parameter("tint_mode", 0)
	_variant_mats[key] = m
	return m

## Fixtures never cut away, so they must not use house.gdshader's instance uniforms: every instance of a material with
## instance uniforms takes a slot in a small engine buffer, and a village full of furniture overflowed it at world boot
## ("Too many instances using shader instance variables"). This returns a twin of a kit material on a copy of the shader
## where roof_tint / plaster_tint / fade / cut_y are ordinary uniforms, with the tints baked in. Cached per source + tint.
static var _static_shader: Shader = null
static var _static_mats: Dictionary = {}

## `group`: materials made for a named group are private to it, so the group's owner can drive `fade` / `cut_y` / `night`
## on them (a building fades one wall side, its roof or its upper storey by setting one uniform on a handful of materials).
static func static_material(src: Material, roof: Color, plaster: Color, group := "") -> Material:
	HouseKit._ensure_mats()
	var sm := source_of(src) as ShaderMaterial      # a twin made earlier resolves to the kit material it came from
	if sm == null or sm.shader != HouseKit._shader: return src
	var tm = sm.get_shader_parameter("tint_mode")
	var mode := int(tm) if tm != null else 0
	var id := "%d/%s/%s" % [sm.get_instance_id(), roof.to_html() if mode == 2 else (plaster.to_html() if mode == 1 else ""), group]
	if _static_mats.has(id): return _static_mats[id]
	if _static_shader == null:
		_static_shader = Shader.new()
		# village roofs (AD r72): fewer, larger, softer moss patches than the cottage kit's, blended at most a quarter of the way
		_static_shader.code = HouseKit._shader.code.replace("instance uniform", "uniform") \
			.replace("float n = ld_fbm3(ld_wpos * 1.3);", "float n = ld_fbm3(ld_wpos * 0.45);") \
			.replace("float m = smoothstep(0.55, 0.75, n * creep * (0.6 + moss_amount));", "float m = smoothstep(0.5, 0.95, n * creep * (0.45 + moss_amount));") \
			.replace("m * 0.6);", "m * 0.25);")
	var m := ShaderMaterial.new()
	m.shader = _static_shader
	for u in sm.shader.get_shader_uniform_list():
		var v = sm.get_shader_parameter(String(u.name))
		if v != null: m.set_shader_parameter(String(u.name), v)
	m.set_shader_parameter("roof_tint", roof.srgb_to_linear())
	m.set_shader_parameter("plaster_tint", plaster.srgb_to_linear())
	m.set_shader_parameter("fade", 0.0)
	m.set_shader_parameter("cut_y", -1000.0)
	if mode == 2:
		# roofs are big flat planes: Lookdev's hard toon highlight is all-or-nothing on a flat normal, so with a low sun
		# behind the camera a whole roof slope flashed white (seen under gl_compatibility, where the normal map does not
		# break it up). Roof tiles keep their texture sheen, just no toon spot.
		m.set_shader_parameter("ld_spec_strength", 0.0)
	_static_mats[id] = m
	_static_src[m] = sm
	return m

static var _static_src: Dictionary = {}      # twin -> the kit (instance-uniform) material it was made from

static func source_of(m: Material) -> Material:
	return _static_src.get(m, m)

const DEFAULT_PAINT := Color("#7fb3ad")
const DEFAULT_PLASTER := Color("#f5ebd6")

## The engine gives a mesh instance its instance-uniform slot the moment it is created, from the mesh's own surface
## materials, and there are only 256 slots in the whole game. So while a village building is being assembled the kit
## meshes carry plain-uniform twins (begin_static_kit), and get their real materials back afterwards (end_static_kit)
## for the player houses, which do use the per-instance cut-away. The building then overrides every surface it placed.
static var _kit_swaps: Array = []        # [[Mesh, surface, original Material]]
static var _kit_meshes: Dictionary = {}  # piece name -> Array of Mesh

static func _kit_names() -> Array:
	var names := ["wall_plain_a", "wall_plain_b", "wall_window", "wall_arch", "wall_door", "corner", "fireplace", "door_leaf", "porch_light"]
	for n in [3, 5, 10]:
		names.append("floor_%d" % n)
		names.append("ceil_%d" % n)
		names.append("roof_%d_shingle" % n)
		names.append("roof_%d_thatch" % n)
	for id in SITES:
		for f in SITES[id].get("fixtures", []):
			var k := String((f as Dictionary).get("k", ""))
			if k != "" and not k in names: names.append(k)
	return names

static func begin_static_kit() -> void:
	if not _kit_swaps.is_empty(): return
	for nm in _kit_names():
		if not _kit_meshes.has(nm):
			var meshes: Array = []
			var probe: Node3D = HouseKit.piece(nm)
			if probe:
				var mis: Array = probe.find_children("*", "MeshInstance3D", true, false)
				if probe is MeshInstance3D: mis.append(probe)
				for mi in mis:
					var mesh: Mesh = (mi as MeshInstance3D).mesh
					if mesh and not mesh in meshes: meshes.append(mesh)
				probe.free()
			_kit_meshes[nm] = meshes
		for mesh in _kit_meshes[nm]:
			for si in (mesh as Mesh).get_surface_count():
				var orig: Material = (mesh as Mesh).surface_get_material(si)
				var st := static_material(orig, DEFAULT_PAINT, DEFAULT_PLASTER)
				if st != orig:
					(mesh as Mesh).surface_set_material(si, st)
					_kit_swaps.append([mesh, si, orig])

static func end_static_kit() -> void:
	for e in _kit_swaps:
		(e[0] as Mesh).surface_set_material(int(e[1]), e[2])
	_kit_swaps.clear()

static var _bound_meshes: Dictionary = {}   # Mesh -> true once its surfaces carry our materials

## Binds kit / variant / plain-uniform materials onto a model's meshes. Meshes are shared between instances, so this runs
## once per mesh: binding an already-bound mesh again would read our twins' (unnamed) materials as "hs_main" and turn,
## for example, Lookdev's roof tiles white wherever a second building used the same roof size.
static func _bind(n: Node) -> void:
	var fresh := false
	var all_mi: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: all_mi.append(n)
	for mi0 in all_mi:
		var me0: Mesh = (mi0 as MeshInstance3D).mesh
		if me0 and not _bound_meshes.has(me0): fresh = true
	if not fresh: return
	# remember the glTF material names, let HouseKit bind its surfaces, then put our variants on the "iv_" ones
	var mine: Array = []
	var mis: Array = []
	if n is MeshInstance3D: mis.append(n)
	for c in n.find_children("*", "MeshInstance3D", true, false): mis.append(c)
	for mi in mis:
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		for si in mesh.get_surface_count():
			var mat := mesh.surface_get_material(si)
			var nm := String(mat.resource_name) if mat else ""
			if nm.begins_with("iv_"): mine.append([mesh, si, nm])
	HouseKit._ensure_mats()
	HouseKit._swap_materials(n)
	for e in mine:
		var vm := variant_material(String(e[2]))
		if vm: (e[0] as Mesh).surface_set_material(int(e[1]), vm)
	# our models are only ever used in village buildings: give the shared meshes plain-uniform twins for good, so
	# instancing one never takes an instance-uniform slot
	for mi2 in mis:
		var mesh2: Mesh = (mi2 as MeshInstance3D).mesh
		if mesh2 == null: continue
		for si2 in mesh2.get_surface_count():
			var orig: Material = mesh2.surface_get_material(si2)
			var st := static_material(orig, DEFAULT_PAINT, DEFAULT_PLASTER)
			if st != orig: mesh2.surface_set_material(si2, st)
		_bound_meshes[mesh2] = true

## Instance a fixture: `m` names assets/custom/interiors/<m>.glb (materials bound through HouseKit), null if missing.
static func fixture(model: String) -> Node3D:
	var path := DIR + model + ".glb"
	if not _scenes.has(path):
		var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
		_scenes[path] = ps
		if ps:
			var probe: Node = ps.instantiate()
			_bind(probe)     # meshes are shared resources: binding once covers every instance
			probe.free()
	var s: PackedScene = _scenes[path]
	return s.instantiate() as Node3D if s else null
