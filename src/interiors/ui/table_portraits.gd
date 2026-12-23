extends RefCounted
## Face portraits for the table-game plates (AD r77). Each face is rendered once offscreen (CharacterModel head shot,
## like the dialogue box), cut to a circle, cached as an ImageTexture and the viewport freed. With no renderer
## (headless), nothing is cached and the plates keep their colour medallion.

const SIZE := 112
static var _cache: Dictionary = {}       # key -> ImageTexture
static var _busy: Dictionary = {}        # key -> Array[Callable] waiting

static func cached(key: String) -> Texture2D:
	return _cache.get(key, null)

## Calls `done(tex)` once the face for `key` is ready (straight away if cached). id "player" uses the local profile.
static func request(host: Node, key: String, appearance: Dictionary, done: Callable) -> void:
	if _cache.has(key):
		done.call(_cache[key])
		return
	if DisplayServer.get_name() == "headless" or host == null or not host.is_inside_tree(): return
	if _busy.has(key):
		(_busy[key] as Array).append(done)
		return
	_busy[key] = [done]
	_render(host, key, appearance)

static func appearance_for(id: String) -> Dictionary:
	if id == "player" or id == "":
		return GameState.profile.get("appearance", {}) if id == "player" else {}
	for v in StoryDB.villagers():
		if String(v.get("id", "")) == id: return v.get("appearance", {})
	return {}

static func _render(host: Node, key: String, appearance: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(SIZE * 2, SIZE * 2)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe9d6")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key_l := DirectionalLight3D.new()
	key_l.light_color = Color("fff1dc")
	key_l.light_energy = 1.25
	key_l.rotation_degrees = Vector3(-28, 30, 0)
	vp.add_child(key_l)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("ffb36b")       # warm lantern rim, the table's light
	rim.light_energy = 0.9
	rim.rotation_degrees = Vector3(-15, 160, 0)
	vp.add_child(rim)
	var model := CharacterModel.new()
	model.allow_child = key != "player"      # SPEC v15: only villagers may use the child build
	vp.add_child(model)
	model.set_appearance(appearance)
	model.set_held("")
	model.play_locomotion()
	var cam := Camera3D.new()
	cam.fov = 22
	vp.add_child(cam)
	cam.current = true
	var tree := host.get_tree()
	await tree.process_frame
	if not is_instance_valid(vp): return
	var hy := model.head_position().y
	if hy < 0.6 or hy > 4.0: hy = 1.65
	cam.position = Vector3(0.0, hy + 0.04, 1.6)
	cam.look_at(Vector3(0, hy - 0.06, 0), Vector3.UP)
	for i in 3: await tree.process_frame
	if not is_instance_valid(vp): return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		_busy.erase(key)
		return
	img.convert(Image.FORMAT_RGBA8)
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var r := SIZE * 0.5
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			if d > r - 1.0:
				var c := img.get_pixel(x, y)
				c.a *= clampf(r - d, 0.0, 1.0)
				img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	var waiting: Array = _busy.get(key, [])
	_busy.erase(key)
	for cb in waiting:
		if (cb as Callable).is_valid(): (cb as Callable).call(tex)
