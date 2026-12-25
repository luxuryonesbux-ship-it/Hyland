class_name Grass
extends MultiMeshInstance3D
## A carpet of grass tufts that follows the camera. The grid wraps around (toroidal), so walking only
## re-seeds the row that just scrolled into view; paths, courts, buildings and roads stay clear.

const CELL := 0.62
const BLADES := 9
var w: Node3D
var n := 0
var _at := Vector2i(99999, 99999)
var _mat: ShaderMaterial
var _tick := 0

func setup(world: Node3D) -> void:
	w = world
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/grass.gdshader")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-600, -1, -600), Vector3(1200, 3, 1200))
	set_quality(Game.settings.preset)

func set_quality(p: int) -> void:
	var want: int = [0, 44, 60][p]
	if want == n and multimesh: return
	n = want
	visible = n > 0
	if n == 0:
		multimesh = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tuft()
	mm.instance_count = n * n
	multimesh = mm
	_mat.set_shader_parameter("reach", n * CELL * 0.5)
	_at = Vector2i(99999, 99999)

func _tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var nn := PackedVector3Array()
	for i in BLADES:
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.36)
		var f := rng.randf() * TAU
		var s := Vector3(cos(f), 0, sin(f)) * rng.randf_range(0.011, 0.019)
		var h := rng.randf_range(0.10, 0.23)
		var lean := Vector3(-sin(f), 0, cos(f)) * h * rng.randf_range(0.15, 0.6)
		for p in [[o - s, 0.0], [o + s, 0.0], [o + lean + Vector3(0, h, 0), 1.0]]:
			v.append(p[0]); u.append(Vector2(0.5, p[1])); nn.append(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_NORMAL] = nn
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, _mat)
	return m

func _grows(p: Vector3, sp: PhysicsDirectSpaceState3D) -> bool:
	if not w.on_grass(p): return false
	if absf(p.x) < Data.HX and absf(p.z) < Data.HZ:
		var b := Vector2i(int((p.x + Data.HX) / Data.S), int((p.z + Data.HZ) / Data.S))
		for r in w.city.slabs.get(b, []): if r.grow(0.32).has_point(Vector2(p.x, p.z)): return false
		for id in w.props:
			var q: Property = w.props[id]
			if absf(p.x - q.c.x) < q.sx * 0.5 + 0.4 and absf(p.z - q.c.z) < q.sz * 0.5 + 0.4: return false
	elif p.x > 0.0 and p.z > Data.HZ - 5.0 or p.x > Data.HX and p.z > -20.0: return false      # the quay
	var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 14, 0), p - Vector3(0, 0.5, 0), 1))
	return not hit.is_empty() and hit.position.y < 0.08

func _seed(cx: int, cz: int, sp: PhysicsDirectSpaceState3D) -> void:
	var h := hash(Vector2i(cx, cz))
	var p := Vector3((cx + 0.5 + ((h & 255) / 255.0 - 0.5) * 0.9) * CELL, 0.0, (cz + 0.5 + ((h >> 8 & 255) / 255.0 - 0.5) * 0.9) * CELL)
	var i := posmod(cx, n) * n + posmod(cz, n)
	if not _grows(p, sp):
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
		return
	var s := 0.75 + (h >> 16 & 255) / 255.0 * 0.75
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (h >> 4 & 1023) * 0.0061).scaled(Vector3(s, s * (0.8 + (h >> 20 & 63) / 90.0), s)), p))
	var g := Color("5f7f3c")
	if absf(p.x) < Data.HX and absf(p.z) < Data.HZ: g = Color(City.DSTYLE[Data.district_at(p).id].g)
	else: g = Color("4d6b3a")
	multimesh.set_instance_color(i, g.lerp(Color("a8a04e"), (h >> 12 & 255) / 255.0 * 0.28))

func _physics_process(_d: float) -> void:
	if n == 0 or w == null or w.player == null: return
	_tick += 1
	if _tick % 3 != 0: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := Vector2i(int(floor(cam.global_position.x / CELL)), int(floor(cam.global_position.z / CELL)))
	_mat.set_shader_parameter("centre", cam.global_position)
	if c == _at: return
	var sp := get_world_3d().direct_space_state
	var h := n / 2
	var full := absi(c.x - _at.x) >= n or absi(c.y - _at.y) >= n
	for x in range(c.x - h, c.x + n - h):
		var new_x := full or x < _at.x - h or x >= _at.x + n - h
		if new_x:
			for z in range(c.y - h, c.y + n - h): _seed(x, z, sp)
		else:
			for z in (range(_at.y + n - h, c.y + n - h) if c.y > _at.y else range(c.y - h, _at.y - h)): _seed(x, z, sp)
	_at = c
