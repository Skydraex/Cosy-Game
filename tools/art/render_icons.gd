extends SceneTree
## Renders a 128x128 transparent PNG icon for every item id into res://assets/icons/<id>.png.
## Ids = every item in ItemDB's table (src/gameplay/item_data.gd) + every key of tools/art/item_models.json.
## Model per id: item_models.json first, else the item's own "model" field.
## Run (needs a display):
##   flock /tmp/hearthvale_godot.lock xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot --audio-driver Dummy \
##     --path /home/claude/hearthvale --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tools/art/render_icons.gd
## Optional: -- --only=axe,carrot   (render a subset)   --sheet=/tmp/icons.png (also write a contact sheet)

const SIZE := 128
const SS := 2                     # supersampling factor
const OUT_DIR := "res://assets/icons/"
const MAP := "res://tools/art/item_models.json"

var vp: SubViewport
var cam: Camera3D
var holder: Node3D


func _init() -> void:
	call_deferred("_run")


func _ids_and_models() -> Dictionary:
	var models := {}
	var f := FileAccess.open(MAP, FileAccess.READ)
	var art: Dictionary = JSON.parse_string(f.get_as_text()) if f else {}
	var data = load("res://src/gameplay/item_data.gd")
	if data and data.has_method("items"):
		for d in data.items():
			var id: String = d.get("id", "")
			if id != "":
				models[id] = art.get(id, d.get("model", ""))
	for id in art:
		models[id] = art[id]
	return models


func _setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE * SS, SIZE * SS)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.84, 0.95)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()           # warm soft key from upper-left-front
	key.light_color = Color(1.0, 0.95, 0.86)
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-48, -38, 0)
	key.shadow_enabled = false
	vp.add_child(key)
	var rim := DirectionalLight3D.new()           # cool rim from behind-right
	rim.light_color = Color(0.75, 0.85, 1.0)
	rim.light_energy = 0.9
	rim.rotation_degrees = Vector3(-20, 150, 0)
	vp.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.9, 0.95)
	fill.light_energy = 0.35
	fill.rotation_degrees = Vector3(-10, 60, 0)
	vp.add_child(fill)
	cam = Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)


func _aabb(n: Node, xform: Transform3D, acc: Array, pts: Array) -> void:
	var t := xform
	if n is Node3D:
		t = xform * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh:
		var la: AABB = (n as MeshInstance3D).mesh.get_aabb()
		for k in 8:
			pts.append(t * la.get_endpoint(k))
		var b: AABB = t * la
		if acc.is_empty():
			acc.append(b)
		else:
			acc[0] = (acc[0] as AABB).merge(b)
	for c in n.get_children():
		_aabb(c, t, acc, pts)


func _pose_for(id: String, path: String) -> Basis:
	## Orientation of the model inside the icon. Models face -Z (Godot); we show a 3/4 view.
	var custom := "/custom/" in path and not ("/custom/housing/" in path)   # housing furniture faces +Z like KayKit
	var front := PI if custom else 0.0     # custom models face -Z, KayKit ones face +Z
	if id in ["painting_meadow", "painting_harbour", "wall_clock"]:
		front += PI   # Housing wall pieces hang facing -Z (the room side when placed against a wall)
	var b := Basis(Vector3.UP, front + deg_to_rad(-35.0))
	if "/tools/" in path:
		# tools: lean diagonally (head top-right) so the long handle fills the square
		b = Basis(Vector3(0, 0, 1), deg_to_rad(-38.0)) * Basis(Vector3.UP, deg_to_rad(-75.0))
		if id.begins_with("watering_can"):
			b = Basis(Vector3.UP, deg_to_rad(-60.0))
	elif "/fish/" in path:
		b = Basis(Vector3(0, 0, 1), deg_to_rad(12.0)) * Basis(Vector3.UP, deg_to_rad(90.0))
	elif "/bugs/" in path:
		b = Basis(Vector3.UP, PI + deg_to_rad(-25.0))
		if id in ["butterfly", "starwing"]:
			# open wings: tip the bug's back toward the camera so the wings read face-on, not edge-on (AD r68)
			b = Basis(Vector3.RIGHT, deg_to_rad(38.0)) * b
	if id == "strawberry":
		# the item model lies on its side (cap toward -X): stand it up, cap on top and leaning back, tip toward the camera
		b = Basis(Vector3.UP, deg_to_rad(-20.0)) * Basis(Quaternion(Vector3(-0.935, -0.355, 0.014).normalized(), Vector3(0, 0.86, -0.5).normalized()))
	return b


func _render(id: String, path: String) -> Image:
	for c in holder.get_children():
		c.queue_free()
	var ps = load(path)
	if ps == null or not (ps is PackedScene):
		return null
	var inst := Node3D.new()
	holder.add_child(inst)
	var main: Node3D = null
	if HouseKit.is_kit_path(path):
		main = HouseKit.furniture(path)   # textured furniture: HouseKit binds the texture sets
	if main == null:
		main = (ps as PackedScene).instantiate()
	inst.add_child(main)
	if id.begins_with("seed_"):
		# seed packet + a little of the produce in front so each seed reads at a glance
		var crop_path := "res://assets/custom/crops/%s_item.glb" % id.substr(5)
		if ResourceLoader.exists(crop_path):
			var crop: Node3D = (load(crop_path) as PackedScene).instantiate()
			crop.scale = Vector3.ONE * 0.62
			crop.position = Vector3(0.2, 0.0, -0.2)
			inst.add_child(crop)
	inst.transform.basis = _pose_for(id, path)
	var acc := []
	var pts := []
	_aabb(inst, Transform3D.IDENTITY, acc, pts)
	if acc.is_empty():
		return null
	var box: AABB = acc[0]
	inst.position = -box.get_center()
	var radius: float = box.size.length() * 0.5
	# camera: elevated 3/4 view, distance fits the bounding sphere
	var dir := Vector3(0, 0.55, 1).normalized()
	var dist: float = radius / sin(deg_to_rad(cam.fov * 0.5)) * 0.92
	cam.position = dir * dist
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.near = max(0.01, dist - radius * 2.0)
	cam.far = dist + radius * 2.0
	# refine: fit the projected bounding box corners to the frame (tighter than the sphere)
	for _i in 2:
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for q in pts:
			var p: Vector2 = cam.unproject_position((q as Vector3) - box.get_center())
			mn = mn.min(p)
			mx = mx.max(p)
		var vs := Vector2(vp.size)
		var ext: float = max((mx - mn).x / vs.x, (mx - mn).y / vs.y)
		var centre: Vector2 = (mn + mx) * 0.5 - vs * 0.5
		var cam_right := cam.global_transform.basis.x
		var cam_up := cam.global_transform.basis.y
		var px_to_world: float = 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) / vs.y
		var target := cam_right * centre.x * px_to_world - cam_up * centre.y * px_to_world
		dist *= ext / 0.86
		cam.position = target + dir * dist
		cam.look_at(target, Vector3.UP)
		cam.near = max(0.01, dist - radius * 2.0)
		cam.far = dist + radius * 2.0
	await process_frame
	await process_frame
	await process_frame
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return img


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only := []
	var sheet_path := ""
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--sheet="):
			sheet_path = a.substr(8)
	_setup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var models := _ids_and_models()
	var ids := models.keys()
	ids.sort()
	var done := []
	var missing := []
	for id in ids:
		if not only.is_empty() and not (id in only):
			continue
		var path: String = models[id]
		if path == "" or not ResourceLoader.exists(path):
			missing.append(id)
			continue
		var img: Image = await _render(id, path)
		if img == null:
			missing.append(id)
			continue
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + id + ".png"))
		done.append(id)
	print("icons rendered: ", done.size())
	if not missing.is_empty():
		print("icons missing a model: ", ", ".join(missing))
	if sheet_path != "":
		var cols := 12
		var rows := int(ceil(done.size() / float(cols)))
		var sheet := Image.create(cols * SIZE, rows * SIZE, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.93, 0.89, 0.8))
		for i in done.size():
			var im := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + done[i] + ".png"))
			sheet.blend_rect(im, Rect2i(0, 0, SIZE, SIZE), Vector2i((i % cols) * SIZE, (i / cols) * SIZE))
		sheet.save_png(sheet_path)
		print("sheet: ", sheet_path, "  order: ", ", ".join(done))
	quit()
