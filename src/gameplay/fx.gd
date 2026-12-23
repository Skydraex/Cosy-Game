class_name GameplayFx
extends RefCounted
## One-shot visual effects: particle bursts, floating "+1 Log" labels, water ripples.
## All effects free themselves. CPUParticles3D is used so it renders identically in Forward+ and
## the Compatibility renderer.

static var _quad: QuadMesh
static var _chip: BoxMesh
static var _mats: Dictionary = {}

static func _parent() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return null
	var r := tree.root.get_node_or_null("/root/Main/WorldRoot/Resources")
	if r: return r
	return tree.current_scene if tree.current_scene else tree.root

static var _soft: Texture2D

## Soft round particle sprite (radial gradient), shared by dust/steam/splash/sparks.
static func soft_texture() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.45, Color(1, 1, 1, 0.75))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft = t
	return _soft

static func _pmat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9
	if kind in ["sparks", "sparkle", "glow"]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	elif kind in ["splash", "dust"]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if kind in ["sparks", "sparkle", "glow", "splash", "dust"]:
		m.albedo_texture = soft_texture()
		if kind != "dust":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if kind != "splash" else BaseMaterial3D.BLEND_MODE_MIX
	else:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[kind] = m
	return m

## kind: chips (wood), leaves, stone, sparks, dust, splash, petals, sparkle
## dir/spread (optional): throw the particles in a cone, e.g. wood chips back toward the chopper.
static func burst(pos: Vector3, kind: String, color: Color, amount := 14, scale := 1.0, dir := Vector3.ZERO, spread := -1.0) -> void:
	var parent := _parent()
	if parent == null: return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.explosiveness = 0.92
	p.lifetime = 1.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 2.0 * scale
	p.initial_velocity_max = 4.5 * scale
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.6 * scale
	p.scale_amount_max = 1.2 * scale
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	grad.add_point(0.75, color)
	p.color_ramp = grad
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.8, 0.9))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	if _chip == null:
		_chip = BoxMesh.new()
		_chip.size = Vector3(0.12, 0.05, 0.08)
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.12, 0.12)
	match kind:
		"chips":
			p.mesh = _chip
		"stone":
			var bm := BoxMesh.new()
			bm.size = Vector3(0.14, 0.11, 0.12)
			p.mesh = bm
			p.initial_velocity_max = 5.0 * scale
		"leaves", "petals":
			p.mesh = _quad
			p.gravity = Vector3(0, -2.0, 0)
			p.damping_min = 2.0
			p.damping_max = 3.5
			p.lifetime = 1.8
			p.initial_velocity_min = 1.0 * scale
			p.initial_velocity_max = 3.0 * scale
		"sparks", "sparkle":
			var qm := QuadMesh.new()
			qm.size = Vector2(0.16, 0.16)
			p.mesh = qm
			p.gravity = Vector3(0, -6.0 if kind == "sparks" else 0.5, 0)
			p.lifetime = 0.55 if kind == "sparks" else 1.2
			p.initial_velocity_min = 3.0 * scale
			p.initial_velocity_max = 6.5 * scale
			p.damping_min = 1.0
			p.damping_max = 3.0
			if kind == "sparkle":
				p.initial_velocity_min = 0.4
				p.initial_velocity_max = 1.4
				p.spread = 180.0
		"dust":
			var qm2 := QuadMesh.new()
			qm2.size = Vector2(0.8, 0.8)
			p.mesh = qm2
			p.gravity = Vector3(0, 0.3, 0)
			p.spread = 90.0
			p.initial_velocity_min = 0.6 * scale
			p.initial_velocity_max = 1.8 * scale
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.lifetime = 0.9          # quick: dust must not sit in front of what just happened
			p.direction = Vector3(0, 0.2, 0)
			var c2 := Curve.new()
			c2.add_point(Vector2(0, 0.5))
			c2.add_point(Vector2(1, 1.6))
			p.scale_amount_curve = c2
		"splash":
			var qm3 := QuadMesh.new()
			qm3.size = Vector2(0.22, 0.22)
			p.mesh = qm3
			p.spread = 25.0
			p.initial_velocity_min = 2.5 * scale
			p.initial_velocity_max = 4.5 * scale
			p.lifetime = 0.8
	if dir != Vector3.ZERO:
		p.direction = dir.normalized()
	if spread >= 0.0:
		p.spread = spread
	p.material_override = _pmat(kind)
	p.preprocess = 0.03      # first drawn frame already has its colours (Forward+ showed one black frame without this)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tree := parent.get_tree()
	tree.create_timer(p.lifetime + 0.4).timeout.connect(p.queue_free)

## Floating pickup feedback, e.g. "+2 Log".
static func popup(pos: Vector3, text: String, color := Color("fff6df"), size := 64, rise := 1.3) -> void:
	var parent := _parent()
	if parent == null: return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.0045
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.25, 0.15, 0.07, 0.9)
	l.render_priority = 10
	l.outline_render_priority = 9
	var f := GameplayAssets.ui_font()
	if f: l.font = f
	parent.add_child(l)
	l.global_position = pos
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position", pos + Vector3(0, rise, 0), 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(1.0)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.45).set_delay(1.0)
	tw.chain().tween_callback(l.queue_free)

## Expanding water ring.
static func ripple(pos: Vector3, radius := 1.2, secs := 1.4, alpha := 0.55) -> void:
	var parent := _parent()
	if parent == null: return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, alpha)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.15, 0.05, 0.15)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.05, radius), secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "albedo_color:a", 0.0, secs).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## Squash/shake a node briefly (hit feedback).
static func shake(n: Node3D, strength := 0.08, secs := 0.35) -> void:
	if n == null or not n.is_inside_tree(): return
	var base_rot := n.rotation
	var tw := n.create_tween()
	var steps := 6
	for i in steps:
		var k := strength * (1.0 - float(i) / steps)
		var sgn := 1.0 if i % 2 == 0 else -1.0
		tw.tween_property(n, "rotation", base_rot + Vector3(k * sgn, 0, k * 0.6 * -sgn), secs / steps)
	tw.tween_property(n, "rotation", base_rot, secs / steps)

static func punch_scale(n: Node3D, amount := 0.08, secs := 0.25) -> void:
	if n == null or not n.is_inside_tree(): return
	var base := n.scale
	var tw := n.create_tween()
	tw.tween_property(n, "scale", base * Vector3(1.0 + amount, 1.0 - amount, 1.0 + amount), secs * 0.35)
	tw.tween_property(n, "scale", base, secs * 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## A short push away and back (no rotation, no scale): the struck thing takes the blow and is still again.
## Critically damped feel: fast out, eased return, nothing left over.
## `rebound` > 0 adds a small damped shake: it swings back past rest by that share of the push, then settles.
static func jolt(n: Node3D, offset: Vector3, secs := 0.16, rebound := 0.0) -> void:
	if n == null or not n.is_inside_tree(): return
	var base: Vector3 = n.get_meta("jolt_base") if n.has_meta("jolt_base") else n.position
	n.set_meta("jolt_base", base)
	if n.has_meta("jolt_tw"):
		var old = n.get_meta("jolt_tw")
		if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	n.position = base
	var tw := n.create_tween()
	tw.tween_property(n, "position", base + offset, secs * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if rebound > 0.0:
		tw.tween_property(n, "position", base - offset * rebound, secs * 0.26).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "position", base + offset * rebound * 0.35, secs * 0.22).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "position", base, secs * 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(n, "position", base, secs * 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	n.set_meta("jolt_tw", tw)

## Quick damped shiver about the node's rest rotation (leaf canopies, bushes). Settles within `secs`.
static func shiver(n: Node3D, strength := 0.02, secs := 0.3, axis := Vector3(1, 0, 0.6)) -> void:
	if n == null or not n.is_inside_tree(): return
	var base: Vector3 = n.get_meta("shiver_base") if n.has_meta("shiver_base") else n.rotation
	n.set_meta("shiver_base", base)
	if n.has_meta("shiver_tw"):
		var old = n.get_meta("shiver_tw")
		if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	n.rotation = base
	var tw := n.create_tween()
	var steps := 4
	for i in steps:
		var k := strength * pow(0.45, i) * (1.0 if i % 2 == 0 else -1.0)
		tw.tween_property(n, "rotation", base + axis * k, secs / (steps + 1)).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "rotation", base, secs / (steps + 1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	n.set_meta("shiver_tw", tw)

## Camera kick for the local player if they are within `radius` of `pos` (falls off with distance).
static func kick_near(pos: Vector3, strength := 0.16, radius := 22.0) -> void:
	var me = Net.local_player()
	if me == null or not is_instance_valid(me): return
	var d: float = (me as Node3D).global_position.distance_to(pos)
	if d > radius: return
	var cam = me.get("camera")
	if cam and cam.has_method("kick"):
		cam.kick(strength * (1.0 - d / radius))
