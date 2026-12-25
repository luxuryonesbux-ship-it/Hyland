class_name IconBaker
extends SubViewport
## Renders each item's real 3D mesh into a small texture the first time it is needed.

static var me: IconBaker
var cache := {}
var queue: Array = []
var mi: MeshInstance3D
var cam: Camera3D
var _busy := false
signal baked

func _ready() -> void:
	me = self
	size = Vector2i(112, 112)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	mi = MeshInstance3D.new()
	add_child(mi)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.8, -0.6, 0)
	l.light_energy = 1.3
	add_child(l)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c8d4e6")
	e.ambient_light_energy = 0.75
	we.environment = e
	add_child(we)

static func key(it) -> String:
	return str(it.id) + str(it.get("s", "")) + str(it.get("pk", ""))

static func tex(it) -> Texture2D:
	var k := key(it)
	if me.cache.has(k): return me.cache[k]
	if not me.queue.any(func(q): return key(q) == k): me.queue.append(it.duplicate())
	return null

func _process(_d: float) -> void:
	if _busy or queue.is_empty(): return
	_busy = true
	var it = queue.pop_front()
	var m := Props.item_mesh(it)
	mi.mesh = m
	var bb := m.get_aabb()
	var c := bb.get_center()
	var r := bb.size.length() * 0.5
	var kind := Data.kind(it.id)
	var d := Vector3(0.55, 0.5, 1.0) if kind != "weapon" else (Vector3(1, 0.05, 0.02) if Data.WEAPONS[it.id].k == "gun" else Vector3(0.7 if it.id == "machete" else 0.1, 0.1, 1))
	if kind == "board": d = Vector3(1, 0.7, 0.5)
	mi.rotation = Vector3.ZERO
	if kind == "weapon":   # lay weapons across the diagonal so they fill the square
		var g: bool = Data.WEAPONS[it.id].k == "gun"
		mi.rotation = Vector3(0.6, 0, 0) if g else Vector3(0, 0, -0.75)
		c = mi.basis * c
	cam.position = c + d.normalized() * (r * 3.0 + 0.3)
	cam.look_at(c, Vector3.UP)
	cam.size = r * (1.75 if kind != "weapon" else 1.62)
	cam.near = 0.01
	cam.far = r * 8 + 2
	render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := get_texture().get_image()
	if img and not img.is_empty(): cache[key(it)] = ImageTexture.create_from_image(img)
	_busy = false
	if queue.is_empty(): baked.emit()
