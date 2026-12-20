class_name WildRig
extends RefCounted
## Procedural rig over a critter model's named parts (Body, Head, EarL/EarR, EyeL/EyeR, Tail,
## LegFL/LegFR/LegBL/LegBR, FootL/FootR, WingL/WingR, Throat). Each part's origin sits on its joint,
## so poses are small rotations/offsets on top of the rest transform.
## Conventions (Godot, critter faces -Z): +X rot = nose/leg forward-up, +Y rot = turn left.

const NAMES := ["Body", "Head", "EarL", "EarR", "EyeL", "EyeR", "Tail", "LegFL", "LegFR", "LegBL", "LegBR",
	"FootL", "FootR", "WingL", "WingR", "Throat", "Flower"]

var model: Node3D
var parts := {}
var rest := {}

func _init(m: Node3D) -> void:
	model = m
	for nm in NAMES:
		var n := WildAssets.find(m, nm)
		if n:
			parts[nm] = n
			rest[nm] = n.transform

func has(nm: String) -> bool:
	return parts.has(nm)

## Euler rotation (radians, YXZ) + offset (parent space) + scale on top of rest.
func pose(nm: String, rot := Vector3.ZERO, offset := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var n: Node3D = parts.get(nm)
	if n == null:
		return
	var r: Transform3D = rest[nm]
	n.transform = Transform3D(Basis.from_euler(rot) * r.basis.scaled(scl), r.origin + offset)

## Full basis (parent space) on top of rest.
func pose_basis(nm: String, b: Basis, offset := Vector3.ZERO) -> void:
	var n: Node3D = parts.get(nm)
	if n == null:
		return
	var r: Transform3D = rest[nm]
	n.transform = Transform3D(b * r.basis, r.origin + offset)

## Wing pose: spread 0 (folded) .. 1 (fully out), flap angle (radians, + = up), side -1 left / +1 right.
func wing(nm: String, side: float, spread: float, flap: float) -> void:
	if not parts.has(nm):
		return
	var b := Basis(Vector3.BACK, side * (flap - 0.1) * spread)
	b = b * Basis(Vector3.UP, side * deg_to_rad(80.0) * spread)
	b = b * Basis(Vector3.BACK, side * deg_to_rad(88.0) * spread)
	pose_basis(nm, b)

func blink(amount: float) -> void:
	var s := Vector3(1.0, maxf(0.08, 1.0 - amount), 1.0)
	pose("EyeL", Vector3.ZERO, Vector3.ZERO, s)
	pose("EyeR", Vector3.ZERO, Vector3.ZERO, s)
