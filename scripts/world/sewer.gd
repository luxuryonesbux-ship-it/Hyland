class_name Sewer
extends Node3D
## The tunnels under Harlow Bay. One ladder per district, a cavern with an office for sale,
## a mushroom salesman, wild Wigglecaps, and something small and green that steals.

const CELL := 4.0
const Y := -40.0
const H := 4.0
var open := {}               # cell -> 1 tunnel, 2 cavern
var exits := {}              # district -> standing spot under the ladder
var shrooms: Array = []

static func at(x: float, z: float) -> Vector3: return Vector3((x - 15.0) * CELL, Y, (z - 7.0) * CELL)

func build(city: City) -> void:
	for x in range(1, 30):
		open[Vector2i(x, 2)] = 1; open[Vector2i(x, 12)] = 1
	for z in range(2, 13):
		for x in [2, 15, 28]: open[Vector2i(x, z)] = 1
	for x in range(15, 19): open[Vector2i(x, 7)] = 1
	for x in range(18, 25):
		for z in range(4, 11): open[Vector2i(x, z)] = 2
	for q in [[8, 3], [9, 3], [8, 4], [9, 4]]: open[Vector2i(q[0], q[1])] = 2
	var body := city._body()
	city.col_box(Vector3(0, Y - 0.5, 0), Vector3(140, 1, 80), 0, body)
	var chunks := {}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for k in open:
		var ck := Vector2i(k.x / 6, k.y / 6)
		if not chunks.has(ck): chunks[ck] = MeshKit.new()
		var m: MeshKit = chunks[ck]
		var c := at(k.x, k.y)
		var r := CELL * 0.5
		m.pat = 7
		m.quad(c + Vector3(-r, 0, -r), c + Vector3(r, 0, -r), c + Vector3(r, 0, r), c + Vector3(-r, 0, r), Vector3.UP, Color("6f6d62") if (k.x + k.y) % 2 == 0 else Color("67655b"))
		m.quad(c + Vector3(-r, H, -r), c + Vector3(r, H, -r), c + Vector3(r, H, r), c + Vector3(-r, H, r), Vector3.DOWN, Color("4a4a42"))
		for d in dirs:
			var n := Vector3(d.x, 0, d.y)
			var s := Vector3(-d.y, 0, d.x)
			if open.has(k + d):
				if open[k] == 1 and open[k + d] == 1:      # the drain down the middle
					m.pat = 0
					var w := s * 0.7
					m.quad(c - w + Vector3(0, 0.012, 0), c + w + Vector3(0, 0.012, 0), c + w + n * r + Vector3(0, 0.012, 0), c - w + n * r + Vector3(0, 0.012, 0), Vector3.UP, Color("3d5630"))
				continue
			m.pat = 1
			var e := c + n * r
			m.quad(e - s * r, e + s * r, e + s * r + Vector3(0, H, 0), e - s * r + Vector3(0, H, 0), -n, Color("7a6a5a"))
			m.pat = 7
			m.box(e - n * 0.09 + Vector3(0, 0.18, 0), Vector3(0.18 + absf(s.x) * (CELL - 0.18), 0.36, 0.18 + absf(s.z) * (CELL - 0.18)), Color("5a584e"))
			m.pat = 0
			var py := H - 0.55
			m.cyl(e - n * 0.24 - s * r + Vector3(0, py, 0), e - n * 0.24 + s * r + Vector3(0, py, 0), 0.13, 0.13, Color("8a5a3a"), 8, false)
			if (k.x * 3 + k.y) % 4 == 0: m.torus(e - n * 0.24 + Vector3(0, py, 0), s, 0.15, 0.035, Color("5a3a26"), 10, 5)
			city.col_box(e + n * 0.2 + Vector3(0, H * 0.5, 0), Vector3(0.4 + absf(s.x) * CELL, H, 0.4 + absf(s.z) * CELL), 0, body)
	for ck in chunks: MeshKit.inst(chunks[ck].mesh(MeshKit.world_mat()), self)
	for q in [[2, 2], [9, 3], [15, 2], [22, 2], [28, 2], [28, 7], [28, 12], [22, 12], [15, 12], [8, 12], [2, 12], [2, 7], [15, 7], [19, 8], [23, 8]]:
		var p := at(q[0], q[1]) + Vector3(0, H - 0.35, 0)
		var l := OmniLight3D.new()
		l.position = p - Vector3(0, 0.35, 0)
		l.omni_range = 17.0; l.light_energy = 5.5; l.omni_attenuation = 0.9
		l.light_color = Color("cfe39a") if (q[0] + q[1]) % 3 != 0 else Color("ffc98a")
		l.distance_fade_enabled = true; l.distance_fade_begin = 34.0; l.distance_fade_length = 10.0
		add_child(l)
		var b := MeshKit.new()
		b.rbox(Vector3.ZERO, Vector3(0.9, 0.12, 0.22), 0.04, Color.WHITE)
		MeshKit.inst(b.mesh(), self, p, false).material_override = MeshKit.glow(l.light_color, 1.6)
	var lad := MeshKit.new()
	for x in [-0.24, 0.24]: lad.box(Vector3(x, H * 0.5, 0), Vector3(0.05, H, 0.05), Color("8d949b"))
	for i in 12: lad.box(Vector3(0, 0.3 + i * 0.32, 0), Vector3(0.46, 0.035, 0.04), Color("a8afb5"), true)
	var lm := lad.mesh()
	for d in Data.DISTRICTS:
		var c := at([2, 15, 28][d.c], [2, 12][d.r])
		var s := -1.0 if d.r == 0 else 1.0
		exits[d.id] = c
		MeshKit.inst(lm, self, c + Vector3(0, 0, s * 1.86))
		var t := Label3D.new()
		t.text = d.n.to_upper()
		t.font_size = 72; t.pixel_size = 0.005; t.modulate = Color("ffe9a8"); t.outline_size = 0
		t.position = c + Vector3(0, 2.75, s * 1.72)
		t.rotation.y = 0.0 if s < 0 else PI
		t.visibility_range_end = 30.0
		add_child(t)
	for q in [[6, 2, 1.4, -1.3], [11, 12, -1.2, 1.4], [22, 2, 1.0, 1.4], [25, 12, 1.3, -1.4], [2, 8, 1.4, 0.8], [28, 5, -1.4, 0.4], [15, 10, 1.4, 1.0], [23, 10, 1.2, 1.2]]:
		shrooms.append(at(q[0], q[1]) + Vector3(q[2], 0, q[3]))
	# Mike's corner
	var mp := at(8.5, 4)
	city.spots["clerk_mike"] = [mp + Vector3(0, 0, 0.7), -1.0]
	city.spots["mike"] = mp + Vector3(0, 0, -0.9)
	var mk := MeshKit.new()
	mk.rbox(mp + Vector3(0, 0.5, -0.2), Vector3(3.2, 1.0, 0.7), 0.04, Color("6b4a2e"))
	mk.rbox(mp + Vector3(0, 1.03, -0.2), Vector3(3.4, 0.07, 0.85), 0.02, Color("8a6240"))
	MeshKit.inst(mk.mesh(), self)
	city.col_box(mp + Vector3(0, 0.5, -0.2), Vector3(3.2, 1.0, 0.7), 0, body)
	for x in [-1.1, 0.9]:
		var pl := MeshInstance3D.new()
		pl.mesh = Props.plant("wiggle", 0.9)
		pl.position = mp + Vector3(x, 1.06, -0.2)
		pl.scale = Vector3.ONE * 0.6
		add_child(pl)
