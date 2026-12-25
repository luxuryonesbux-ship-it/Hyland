extends Node
## Pooled effects: blood droplets, 256-slot decal ring buffer, gibs, shells, sparks, ragdolls, hitstop.

const MAX_DECALS := 256
const MAX_DROPS := 320
const MAX_RAG := 7
const BLOOD := Color(0.42, 0.012, 0.02)

var root: Node3D
var dec_mm: MultiMesh
var drop_mm: MultiMesh
var smoke_mm: MultiMesh
var _di := 0
var _grow: Array = []           # [index, t, dur, custom.y]
var _dp: Array = []             # droplets [pos, vel, size, life, kind]
var _sm: Array = []             # smoke/muzzle puffs [pos, vel, t, dur, size, col]
var _gibs: Array[RigidBody3D] = []
var _gi := 0
var _shells: Array[RigidBody3D] = []
var _si := 0
var rags: Array = []
var shake := 0.0
var _stop := 0.0
var flash: OmniLight3D
var _splats := 0

func setup(parent: Node3D) -> void:
	root = Node3D.new()
	parent.add_child(root)
	_dp.clear(); _sm.clear(); _grow.clear(); _gibs.clear(); _shells.clear(); rags.clear()
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/blood.gdshader")
	q.material = bm
	dec_mm = _mm(q, MAX_DECALS, true)
	drop_mm = _mm(null, MAX_DROPS, false)
	var s := MeshKit.new()
	s.ball(Vector3.ZERO, Vector3(0.011, 0.011, 0.011), Color.WHITE, 7, 5)
	var wet := StandardMaterial3D.new()       # dark and wet, without the pale rim a glossy material picks up from the sky
	wet.vertex_color_use_as_albedo = true
	wet.vertex_color_is_srgb = true
	wet.roughness = 0.32
	wet.metallic_specular = 0.25
	drop_mm.mesh = s.mesh(wet)
	drop_mm.instance_count = MAX_DROPS
	var p := QuadMesh.new()
	p.size = Vector2(3.0, 3.0)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/puff.gdshader")
	p.material = pm
	smoke_mm = _mm(p, 64, false)
	for mm in [drop_mm, smoke_mm]:
		for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	for i in MAX_DECALS: dec_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	for i in 26: _gibs.append(_body(0.055, 12.0))
	for i in 18: _shells.append(_body(0.012, 5.0))
	flash = OmniLight3D.new()
	flash.light_color = Color("ffcf7a")
	flash.omni_range = 9.0
	flash.light_energy = 0.0
	flash.visible = false
	root.add_child(flash)

func _mm(mesh: Mesh, n: int, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	if mesh:
		mm.mesh = mesh
		mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-400, -5, -400), Vector3(800, 60, 800))
	root.add_child(mi)
	return mm

func _body(r: float, _life: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 0.3
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = r
	cs.shape = sp
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	b.add_child(mi)
	b.freeze = true
	b.visible = false
	b.position = Vector3(0, -40, 0)
	root.add_child(b)
	return b

func gore() -> int: return Game.settings.gore

# ------------------------------------------------------------------ blood
func decal(pos: Vector3, nn: Vector3, size: float, pool_ := false, col := BLOOD) -> void:
	if gore() == 0 or root == null: return
	var x := nn.cross(Vector3.FORWARD if absf(nn.z) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(x, nn, x.cross(nn)).rotated(nn, randf() * TAU).scaled(Vector3.ONE * size)
	var i := _di
	_di = (_di + 1) % (MAX_DECALS if gore() == 3 else (160 if gore() == 2 else 60))
	_grow = _grow.filter(func(g): return g[0] != i)
	dec_mm.set_instance_transform(i, Transform3D(b, pos + nn * (0.035 + 0.0006 * (i % 40))))
	dec_mm.set_instance_color(i, Color(col.r, col.g, col.b, randf()))
	dec_mm.set_instance_custom_data(i, Color(0.05 if pool_ else 1.0, 1.0 if pool_ else 0.0, 0, 0))
	if pool_: _grow.append([i, 0.0, 6.0])

func pool(pos: Vector3, size := 1.0) -> void:
	decal(Vector3(pos.x, 0.0, pos.z) if pos.y < 1.6 else pos, Vector3.UP, randf_range(1.5, 2.3) * size, true)

func drops(pos: Vector3, vel: Vector3, n: int, spread := 1.5, col := BLOOD) -> void:
	if gore() == 0: return
	n = int(n * [0, 0.35, 0.75, 1.3][gore()]) + (1 if randf() < 0.5 else 0)
	for i in n:
		if _dp.size() >= MAX_DROPS: break
		_dp.append([pos, vel * randf_range(0.35, 1.2) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1.2), randf_range(-1, 1)) * spread, randf_range(0.6, 2.2), 2.0, col])

func blood_hit(pos: Vector3, dir: Vector3, force: float, exit := true) -> void:
	if gore() == 0:
		puff(pos, Vector3.UP * 0.4, 0.12, 0.25, Color(1, 1, 1, 0.5))
		return
	drops(pos, dir * force * 0.75, int(8 + force * 2.0), 1.3)
	drops(pos, -dir * 1.6, 5, 0.9)
	for i in 3 + int(force * 0.4): puff(pos + dir * 0.1 * i, dir * randf_range(0.6, 2.4) + Vector3.UP * 0.3, randf_range(0.05, 0.16), 0.35, Color(0.5, 0.02, 0.03, 0.55))
	if exit:   # splatter whatever is behind the victim
		var sp := root.get_world_3d().direct_space_state
		for i in (1 if gore() < 2 else 3):
			var d := (dir + Vector3(randf_range(-0.22, 0.22), randf_range(-0.28, 0.08), randf_range(-0.22, 0.22))).normalized()
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(pos, pos + d * 5.5, 1))
			if r: decal(r.position, r.normal, randf_range(0.35, 0.5 + force * 0.07))

func gibs(pos: Vector3, dir: Vector3, n: int) -> void:
	if gore() < 2: return
	for i in n:
		var b := _gibs[_gi]
		_gi = (_gi + 1) % _gibs.size()
		var mi: MeshInstance3D = b.get_child(1)
		mi.mesh = Models.get_model("gib")
		mi.scale = Vector3.ONE * randf_range(0.55, 1.25)
		b.freeze = false
		b.visible = true
		b.global_position = pos + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1))
		b.linear_velocity = dir * randf_range(1.5, 5.0) + Vector3(randf_range(-2, 2), randf_range(1, 4.5), randf_range(-2, 2))
		b.angular_velocity = Vector3(randf(), randf(), randf()) * 12.0

func shell(pos: Vector3, right: Vector3, big := false) -> void:
	var b := _shells[_si]
	_si = (_si + 1) % _shells.size()
	(b.get_child(1) as MeshInstance3D).mesh = Props.get_mesh("shell12" if big else "shell")
	b.freeze = false; b.visible = true
	b.global_position = pos
	b.linear_velocity = right * randf_range(1.6, 2.6) + Vector3.UP * randf_range(1.6, 2.6)
	b.angular_velocity = Vector3(randf(), randf(), randf()) * 25.0
	get_tree().create_timer(0.55).timeout.connect(func(): Sfx.at("shell", pos, 0.5))

# ------------------------------------------------------------------ generic
func puff(pos: Vector3, vel: Vector3, size: float, dur: float, col: Color) -> void:
	if _sm.size() < 64: _sm.append([pos, vel, 0.0, dur, size, col])

func muzzle(pos: Vector3, dir: Vector3, big := 1.0) -> void:
	flash.global_position = pos
	flash.light_energy = 3.5 * big
	flash.visible = true
	puff(pos + dir * 0.05, dir * 1.5, 0.09 * big, 0.05, Color(2.0, 1.6, 0.7, 1.0))
	puff(pos + dir * 0.18, dir * 2.0, 0.05 * big, 0.05, Color(2.0, 1.2, 0.4, 1.0))
	for i in 3: puff(pos + dir * 0.1 * i, dir * randf_range(0.6, 1.6) + Vector3.UP * 0.4, 0.05 * big, 0.5, Color(0.8, 0.8, 0.8, 0.25))

func impact(pos: Vector3, nn: Vector3) -> void:
	for i in 4: puff(pos + nn * 0.05, nn * randf_range(0.5, 2.0) + Vector3(randf_range(-0.6, 0.6), randf_range(0, 0.8), randf_range(-0.6, 0.6)), 0.05, 0.35, Color(0.75, 0.7, 0.62, 0.55))
	decal_hole(pos, nn)

func decal_hole(pos: Vector3, nn: Vector3) -> void:
	if gore() > 0: decal(pos, nn, 0.09, false, Color(0.03, 0.03, 0.03))

func boom(pos: Vector3, r := 5.0) -> void:
	Sfx.at("boom", pos, 1.0)
	flash.global_position = pos + Vector3.UP; flash.light_energy = 9.0; flash.visible = true
	for i in 22: puff(pos + Vector3(randf_range(-0.6, 0.6), randf(), randf_range(-0.6, 0.6)), Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4)), randf_range(0.4, 0.9), randf_range(0.3, 0.9), [Color(2, 1.1, 0.3, 0.9), Color(0.25, 0.25, 0.27, 0.7), Color(1.6, 0.5, 0.1, 0.8)][i % 3])
	add_shake(0.7)
	for n in get_tree().get_nodes_in_group("npc"):
		var d: float = n.global_position.distance_to(pos)
		if d < r and n.alive: n.hit("torso", 160.0 * (1.0 - d / r), (n.global_position - pos + Vector3.UP).normalized(), 14.0, true, n.global_position + Vector3.UP, true)
	if Game.player:
		var d2: float = Game.player.global_position.distance_to(pos)
		if d2 < r: Game.player.hurt(70.0 * (1.0 - d2 / r), pos)

func add_shake(a: float) -> void: shake = minf(1.0, shake + a)

func hitstop(ms: float) -> void:
	_stop = ms / 1000.0
	Engine.time_scale = 0.06

func spawn_ragdoll(rig: CharRig, vel: Vector3, z: String, imp: Vector3, sever: Array, lethal: bool) -> Ragdoll:
	while rags.size() >= MAX_RAG:
		var o = rags.pop_front()
		if is_instance_valid(o): o.queue_free()
	var r := Ragdoll.new()
	root.add_child(r)
	r.set_meta("lethal", lethal)
	r.build(rig, vel, z, imp, sever if gore() >= 2 else [])
	rags.append(r)
	return r

func _process(delta: float) -> void:
	if _stop > 0.0:
		_stop -= delta / maxf(0.01, Engine.time_scale)
		if _stop <= 0.0: Engine.time_scale = 1.0
	if root == null or not is_instance_valid(root): return
	shake = maxf(0.0, shake - delta * 2.2)
	if flash.visible:
		flash.light_energy = move_toward(flash.light_energy, 0.0, delta * 60.0)
		if flash.light_energy <= 0.01: flash.visible = false
	for i in range(_grow.size() - 1, -1, -1):
		var g: Array = _grow[i]
		g[1] += delta
		dec_mm.set_instance_custom_data(g[0], Color(1.0 - pow(1.0 - minf(1.0, g[1] / g[2]), 2.0) * 0.9, 1.0, 0, 0))
		if g[1] >= g[2]: _grow.remove_at(i)
	var hid := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	if not _dp.is_empty() or drop_mm.visible_instance_count != 0:
		var w := 0
		_splats = 0
		for i in range(_dp.size() - 1, -1, -1):
			var d: Array = _dp[i]
			d[1].y -= 11.0 * delta
			d[0] += d[1] * delta
			d[3] -= delta
			if d[0].y < 0.04 or d[3] <= 0.0:
				if d[0].y < 0.04 and _splats < 5 and randf() < (0.55 if gore() == 3 else 0.3):
					_splats += 1
					decal(Vector3(d[0].x, 0.0, d[0].z), Vector3.UP, 0.1 + d[2] * 0.11)
				_dp[i] = _dp[_dp.size() - 1]
				_dp.pop_back()
		for d in _dp:
			var vv: Vector3 = d[1]
			var ln := vv.length()
			var y := vv / ln if ln > 0.1 else Vector3.UP
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			drop_mm.set_instance_transform(w, Transform3D(Basis(x * d[2], y * d[2] * (1.0 + ln * 0.22), x.cross(y) * d[2]), d[0]))
			drop_mm.set_instance_color(w, d[4])
			w += 1
		drop_mm.visible_instance_count = w
	var k := 0
	for i in range(_sm.size() - 1, -1, -1):
		var s: Array = _sm[i]
		s[2] += delta
		if s[2] >= s[3]: _sm.remove_at(i); continue
		s[0] += s[1] * delta
		s[1] *= 1.0 - delta * 3.0
	for s in _sm:
		var f: float = s[2] / s[3]
		smoke_mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s[4] * (0.6 + f * 1.4)), s[0]))
		var c: Color = s[5]
		c.a *= 1.0 - f
		smoke_mm.set_instance_color(k, c)
		k += 1
	smoke_mm.visible_instance_count = k
