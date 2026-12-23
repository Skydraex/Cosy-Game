extends Node
## SPEC v21: natural left-click tool use with real hits (Skill-feel). No class_name (no class-cache dependency):
##   const GatherSwing := preload("res://src/gameplay/gather_swing.gd")
## Left click with an axe or pickaxe selected ALWAYS swings, whatever is in front of you. On the clip's contact frame
## (Player.tool_impact) the tool's contact arc is tested against the gatherable nodes' real footprints: a hit damages
## the node (or takes your share of a felled tree / broken rock in its harvest window); anything else is a whiff
## (whoosh, no impact VFX, no damage, no health bar). Gentle aim assist: if a node is inside a narrow cone and in reach,
## the character turns toward it over the wind-up. Never long range, never a snap.
## Holding the button keeps swinging. Nets stay with BugSpawner (same contact rule), rods with Fishing (SPEC v23).
## Node "GatherSwing" under Resources.

const TUNING := {
	"axe": {"reach": 1.15, "height": 1.0, "arc": [-28.0, -10.0, 8.0], "slack": 0.28},
	"pickaxe": {"reach": 1.0, "height": 0.45, "arc": [-8.0, 0.0, 8.0], "slack": 0.30},
	"assist_cone_deg": 34.0,   # aim assist only inside this half-angle ...
	"assist_extra_reach": 0.9, # ... and within reach + this (m)
	"grace_radius": 1.25,      # a felled log / broken rock in its harvest window counts as this round (m) around its spot
}

var manager: Node            # Resources (ResourceManager)
var _busy := false

func _ready() -> void:
	name = "GatherSwing"
	Events.use_item.connect(_on_use_item)

static func is_gather_tool(item_id: String) -> String:
	var k := String(ItemDB.get_item(item_id).get("tool", ""))
	return k if k in ["axe", "pickaxe"] else ""

func _on_use_item(item_id: String, player: Node3D) -> void:
	if player == null or player != Net.local_player():
		return
	var kind := is_gather_tool(item_id)
	if kind == "" or _busy:
		return
	_busy = true
	while is_instance_valid(player):
		await swing(player, kind)
		# hold to keep swinging (released, opened a panel, or moved away: stop)
		if not (InputMap.has_action("use_tool") and Input.is_action_pressed("use_tool")):
			break
		if player.has_method("is_input_locked") and player.is_input_locked():
			break
		if is_gather_tool(Inventory.selected_id()) != kind:
			break
	_busy = false

## One swing: aim assist, the clip, and the contact test on its impact frame.
func swing(player: Node3D, kind: String) -> void:
	var nodes: Array = manager.nodes.values() if manager else []
	var target: Node3D = assist_target(player.global_position, _forward(player), kind, nodes)
	if target and player.has_method("face_towards"):
		# turn over the wind-up with the body's normal smoothed, rate-limited turn (no snap); the contact test
		# below uses wherever the body actually faces on the contact frame
		player.face_towards(strike_zone(target)[0])
	var on_imp := func(_k, _p) -> void:
		_contact(player, kind, nodes)
	player.connect("tool_impact", on_imp, CONNECT_ONE_SHOT)
	await player.play_tool_swing(kind, Vector3.INF)
	if player.is_connected("tool_impact", on_imp):
		player.disconnect("tool_impact", on_imp)

func _contact(player: Node3D, kind: String, nodes: Array) -> void:
	var hit: ResourceNode = contact_node(player.global_position, _forward(player), kind, nodes)
	if hit == null:
		whiff(player, kind)
		return
	hit.tool_hit(player)

## The longest contact distance any swing kind reaches past a node's footprint (host reach check).
static func max_reach() -> float:
	var m := 0.0
	for k in ["axe", "pickaxe"]:
		m = maxf(m, float(TUNING[k].reach) + float(TUNING[k].slack))
	return m

static func _forward(player: Node3D) -> Vector3:
	var f: Vector3 = player.get_forward() if player.has_method("get_forward") else -player.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3(0, 0, -1)

## Where a node can be struck and how big it is there: [centre (y ignored), radius]. Felled trees and broken rocks in
## their harvest window are struck at their remains.
static func strike_zone(n: ResourceNode) -> Array:
	if n.state == ResourceNode.GRACE:
		var p := n.get_interact_position()
		return [Vector3(p.x, n.global_position.y, p.z), float(TUNING.grace_radius)]
	var c := n.global_position
	if "_trunk_c" in n:
		c += n.get("_trunk_c")
	return [c, n.footprint_radius()]

static func strikeable(n: ResourceNode, kind: String) -> bool:
	if n == null or not is_instance_valid(n) or n.state == ResourceNode.GONE:
		return false
	if String(n.def.get("tool", "")) != kind:
		return false
	if n.state == ResourceNode.GRACE and not n.can_grace_harvest():
		return false
	return true

## The node the tool's contact arc touches (nearest), or null for a whiff. Pure geometry: headless-testable.
static func contact_node(pos: Vector3, fwd: Vector3, kind: String, nodes: Array) -> ResourceNode:
	var tu: Dictionary = TUNING.get(kind, TUNING.axe)
	var best: ResourceNode = null
	var best_d := INF
	for n in nodes:
		if not strikeable(n, kind):
			continue
		var z: Array = strike_zone(n)
		var c: Vector3 = z[0]
		var r: float = float(z[1]) + float(tu.slack)
		if Vector2(c.x - pos.x, c.z - pos.z).length() > float(tu.reach) + r + 0.5:
			continue
		for deg in tu.arc:
			var p := pos + fwd.rotated(Vector3.UP, deg_to_rad(float(deg))) * float(tu.reach)
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			if d <= r and d < best_d:
				best_d = d
				best = n
	return best

## A node worth turning toward: in front within the assist cone and close enough. null = swing straight ahead.
static func assist_target(pos: Vector3, fwd: Vector3, kind: String, nodes: Array) -> ResourceNode:
	var tu: Dictionary = TUNING.get(kind, TUNING.axe)
	var cone := cos(deg_to_rad(float(TUNING.assist_cone_deg)))
	var best: ResourceNode = null
	var best_score := INF
	for n in nodes:
		if not strikeable(n, kind):
			continue
		var z: Array = strike_zone(n)
		var to: Vector3 = z[0] - pos
		to.y = 0.0
		var surface := to.length() - float(z[1])
		if surface > float(tu.reach) + float(TUNING.assist_extra_reach) or to.length() < 0.05:
			continue
		var dot := fwd.dot(to.normalized())
		if dot < cone:
			continue
		var score := surface + (1.0 - dot) * 3.0
		if score < best_score:
			best_score = score
			best = n
	return best

## A swing that met nothing: a soft whoosh, nothing else.
static func whiff(player: Node3D, kind: String) -> void:
	if player.has_method("mark_whiff"):
		player.mark_whiff()
	Sfx.play("swoosh", player.global_position + Vector3(0, 1.0, 0), -6.0, 0.9 if kind == "pickaxe" else 1.05)
