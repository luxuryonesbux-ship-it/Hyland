class_name MeshKit
extends RefCounted
## Tiny procedural mesh builder. Everything in the game is generated through it,
## vertex-coloured, and drawn with two shared materials (world + toon props).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var idx := PackedInt32Array()
var xf := Transform3D.IDENTITY
var pat := 0.0      # world shader pattern id
var pv := 0.0       # per-vertex pattern parameter
var flat: Array = []   # Rect2 of every slab laid on the ground, so grass can grow around it

static var _world: ShaderMaterial
static var _toon: StandardMaterial3D
static var _shiny: StandardMaterial3D
static var _glow := {}

static func world_mat() -> ShaderMaterial:
	if _world == null:
		_world = ShaderMaterial.new()
		_world.shader = load("res://shaders/world.gdshader")
	return _world

static func toon() -> StandardMaterial3D:
	if _toon == null:
		_toon = StandardMaterial3D.new()
		_toon.vertex_color_use_as_albedo = true
		_toon.vertex_color_is_srgb = true
		_toon.roughness = 0.72
		_toon.metallic_specular = 0.35
	return _toon

static func shiny() -> StandardMaterial3D:
	if _shiny == null:
		_shiny = StandardMaterial3D.new()
		_shiny.vertex_color_use_as_albedo = true
		_shiny.vertex_color_is_srgb = true
		_shiny.roughness = 0.28
		_shiny.metallic = 0.25
		_shiny.metallic_specular = 0.7
	return _shiny

static func glow(col: Color, energy := 1.6, alpha := 1.0) -> StandardMaterial3D:
	var k := "%s_%.2f_%.2f" % [col.to_html(), energy, alpha]
	if not _glow.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, alpha)
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow[k] = m
	return _glow[k]

func _vert(p: Vector3, nn: Vector3, col: Color) -> void:
	v.append(xf * p)
	n.append((xf.basis * nn).normalized())
	c.append(col)
	uv.append(Vector2(pat, pv))

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, nn := Vector3.ZERO) -> void:
	if nn == Vector3.ZERO: nn = (d - a).cross(b - a).normalized()
	if (b - a).cross(d - a).dot(nn) > 0.0:
		var t := b; b = d; d = t
	var i := v.size()
	_vert(a, nn, col); _vert(b, nn, col); _vert(d, nn, col)
	idx.append_array([i, i + 1, i + 2])

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, col: Color) -> void:
	## a,b,d,e go around the quad; winding is fixed up from the normal.
	if (b - a).cross(d - a).dot(nn) > 0.0:
		var t := b; b = e; e = t
	if nn == Vector3.UP and a.y > 0.0275 and a.y < 0.5:
		var lo := (xf * a).min(xf * d)
		var hi := (xf * a).max(xf * d)
		flat.append(Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z))
	var i := v.size()
	_vert(a, nn, col); _vert(b, nn, col); _vert(d, nn, col); _vert(e, nn, col)
	idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

func box(ce: Vector3, s: Vector3, col: Color, bottom := false) -> void:
	var h := s * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			if ax == 1 and sg < 0 and not bottom: continue
			var nn := Vector3.ZERO
			nn[ax] = sg
			var u := Vector3.ZERO; u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var w := Vector3.ZERO; w[(ax + 2) % 3] = h[(ax + 2) % 3]
			var o := ce + nn * h[ax]
			quad(o - u - w, o + u - w, o + u + w, o - u + w, nn, col)

func rbox(ce: Vector3, s: Vector3, r: float, col: Color) -> void:
	## Box with soft chamfered edges (smooth-shaded so it reads as rounded).
	var h := s * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var base := v.size()
	for k in 8:
		var sg := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
		for ax in 3:
			var p := sg * (h - Vector3(r, r, r))
			p[ax] = sg[ax] * h[ax]
			var nn := sg * 0.28
			nn[ax] = sg[ax]
			_vert(ce + p, nn.normalized(), col)
	for ax in 3:
		var b := (ax + 1) % 3
		var d := (ax + 2) % 3
		for s0 in 2:
			var q: Array = []
			for pr in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				q.append(base + ((s0 << ax) | (pr[0] << b) | (pr[1] << d)) * 3 + ax)
			var nn := Vector3.ZERO; nn[ax] = 1.0 if s0 else -1.0
			_iq(q[0], q[1], q[2], q[3], nn)
		for s1 in 2:
			for s2 in 2:    # edges running along ax, between faces b and d
				var k0 := (s1 << b) | (s2 << d)
				var k1 := k0 | (1 << ax)
				var nn := Vector3.ZERO
				nn[b] = 1.0 if s1 else -1.0
				nn[d] = 1.0 if s2 else -1.0
				_iq(base + k0 * 3 + b, base + k1 * 3 + b, base + k1 * 3 + d, base + k0 * 3 + d, nn)
	for k in 8:
		var nn := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
		_it(base + k * 3, base + k * 3 + 1, base + k * 3 + 2, nn)

func _it(a: int, b: int, d: int, nn: Vector3) -> void:
	if (v[b] - v[a]).cross(v[d] - v[a]).dot(xf.basis * nn) > 0.0: idx.append_array([a, d, b])
	else: idx.append_array([a, b, d])

func _iq(a: int, b: int, d: int, e: int, nn: Vector3) -> void:
	_it(a, b, d, nn)
	_it(a, d, e, nn)

func lathe(a: Vector3, b: Vector3, prof: Array, col: Color, seg := 10, squash := Vector2.ONE) -> void:
	## Revolves [radius, t] pairs around the a->b axis (t is 0..1 along it, may overshoot).
	var ax := b - a
	var ln := ax.length()
	if ln < 0.0001: return
	var y := ax / ln
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	var base := v.size()
	var m := prof.size()
	for i in m:
		var r0: Array = prof[maxi(0, i - 1)]
		var r1: Array = prof[mini(m - 1, i + 1)]
		var tan := Vector2(r1[0] - r0[0], (r1[1] - r0[1]) * ln)
		var nr := Vector2(tan.y, -tan.x).normalized()
		if tan.length() < 0.00001: nr = Vector2(1, 0)
		for k in seg + 1:
			var an := TAU * k / seg
			var dir := x * cos(an) * squash.x + z * sin(an) * squash.y
			var nd := (x * cos(an) / squash.x + z * sin(an) / squash.y).normalized()
			_vert(a + y * (prof[i][1] * ln) + dir * prof[i][0], nd * nr.x + y * nr.y, col)
	for i in m - 1:
		for k in seg:
			var p := base + i * (seg + 1) + k
			idx.append_array([p, p + 1, p + seg + 1, p + 1, p + seg + 2, p + seg + 1])

func cyl(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, seg := 10, caps := true) -> void:
	lathe(a, b, [[ra, 0.0], [rb, 1.0]], col, seg)
	if caps:
		if ra > 0.001: lathe(a, b, [[0.0001, 0.0], [ra, 0.0001]], col, seg)
		if rb > 0.001: lathe(a, b, [[rb, 0.9999], [0.0001, 1.0]], col, seg)

func capsule(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, seg := 9, rings := 3) -> void:
	var ln := maxf(0.001, (b - a).length())
	var pr: Array = []
	for i in rings + 1:
		var t := PI * 0.5 * (1.0 - float(i) / rings)
		pr.append([maxf(0.0005, cos(t) * ra), -sin(t) * ra / ln])
	for i in rings + 1:
		var t := PI * 0.5 * float(i) / rings
		pr.append([maxf(0.0005, cos(t) * rb), 1.0 + sin(t) * rb / ln])
	lathe(a, b, pr, col, seg)

func ball(ce: Vector3, r: Vector3, col: Color, seg := 12, rings := 8, y0 := -1.0, y1 := 1.0) -> void:
	## Ellipsoid. y0/y1 clip it (for caps, hair, bowls).
	var base := v.size()
	var t0 := asin(clampf(y0, -1, 1))
	var t1 := asin(clampf(y1, -1, 1))
	for i in rings + 1:
		var t := lerpf(t0, t1, float(i) / rings)
		for k in seg + 1:
			var an := TAU * k / seg
			var d := Vector3(cos(t) * cos(an), sin(t), cos(t) * sin(an))
			_vert(ce + d * r, d / r, col)
	for i in rings:
		for k in seg:
			var p := base + i * (seg + 1) + k
			idx.append_array([p, p + 1, p + seg + 1, p + 1, p + seg + 2, p + seg + 1])

func torus(ce: Vector3, axis: Vector3, r: float, t: float, col: Color, seg := 14, sub := 6) -> void:
	var y := axis.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var base := v.size()
	for i in seg + 1:
		var a := TAU * i / seg
		var d := x * cos(a) + z * sin(a)
		for k in sub + 1:
			var b := TAU * k / sub
			var nn := d * cos(b) + y * sin(b)
			_vert(ce + d * r + nn * t, nn, col)
	for i in seg:
		for k in sub:
			var p := base + i * (sub + 1) + k
			_it(p, p + 1, p + sub + 2, n[p])
			_it(p, p + sub + 2, p + sub + 1, n[p])

func prism(a: Vector3, sx: float, sz: float, h: float, col: Color, along_x := true, ends := Color(0, 0, 0, 0)) -> void:
	## Gable roof sitting on point a (centre of its base).
	if along_x:
		var r0 := a + Vector3(-sx * 0.5, h, 0)
		var r1 := a + Vector3(sx * 0.5, h, 0)
		for s in [-1.0, 1.0]:
			var e0 := a + Vector3(-sx * 0.5, 0, sz * 0.5 * s)
			var e1 := a + Vector3(sx * 0.5, 0, sz * 0.5 * s)
			quad(e0, e1, r1, r0, Vector3(0, sz * 0.5, h * s).normalized(), col)
		var op := pat
		if ends.a > 0.0: pat = 2.0
		var ec := ends if ends.a > 0.0 else col
		tri(a + Vector3(-sx * 0.5, 0, -sz * 0.5), a + Vector3(-sx * 0.5, 0, sz * 0.5), r0, ec, Vector3.LEFT)
		tri(a + Vector3(sx * 0.5, 0, -sz * 0.5), a + Vector3(sx * 0.5, 0, sz * 0.5), r1, ec, Vector3.RIGHT)
		pat = op
	else:
		var o := xf
		xf = xf * Transform3D(Basis(Vector3.UP, PI * 0.5), a)
		prism(Vector3.ZERO, sz, sx, h, col, true, ends)
		xf = o

func merge(m: ArrayMesh, t: Transform3D) -> void:
	var a := m.surface_get_arrays(0)
	var i := v.size()
	var tx := xf * t
	for p in a[Mesh.ARRAY_VERTEX]: v.append(tx * p)
	for q in a[Mesh.ARRAY_NORMAL]: n.append((tx.basis * q).normalized())
	c.append_array(a[Mesh.ARRAY_COLOR])
	for q in a[Mesh.ARRAY_TEX_UV]: uv.append(Vector2(pat, pv))
	for k in a[Mesh.ARRAY_INDEX]: idx.append(i + k)

func mesh(mat: Material = null) -> ArrayMesh:
	var am := ArrayMesh.new()
	if v.is_empty(): return am
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, mat if mat else toon())
	return am

static func inst(m: Mesh, parent: Node = null, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent: parent.add_child(mi)
	return mi
