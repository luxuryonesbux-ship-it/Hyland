class_name City
extends Node3D
## Builds Harlow Bay: 96 blocks, 384 lots, merged into one mesh + one static body per block.

const DSTYLE := {
	"north": {"walls": [["b05a3c", 1], ["c9b28a", 11], ["8d9aa3", 2], ["a8744c", 1]], "fl": [1, 2], "g": "5f7a45", "house": 0.25},
	"west": {"walls": [["8a5a44", 1], ["a39a8a", 11], ["6f7f8a", 2], ["b98a5a", 1]], "fl": [1, 3], "g": "6a7448", "house": 0.3},
	"down": {"walls": [["b4a58c", 11], ["96503a", 1], ["8f8a80", 7], ["6a7480", 7]], "fl": [3, 6], "g": "8a8a84", "house": 0.0},
	"docks": {"walls": [["7a8a92", 10], ["a3604a", 1], ["8a8f86", 10], ["b09a6a", 11]], "fl": [1, 2], "g": "7d7b70", "house": 0.0},
	"burbs": {"walls": [["dfe3dc", 2], ["c9d6da", 2], ["e6d6b4", 2], ["b8c7b0", 2]], "fl": [1, 2], "g": "5b8a3f", "house": 1.0},
	"up": {"walls": [["e9e2d2", 11], ["c7b9a0", 11], ["a85f48", 1], ["dcd8d0", 11]], "fl": [2, 4], "g": "4f8a42", "house": 0.55},
}
var astar := AStar3D.new()
var lamps: PackedVector3Array = []
var pines: Array = []
var bushes: Array = []
var spots := {}              # misc named positions
var atms: Array = []
var vends: Array = []
var recyclers: Array = []
var meet: Dictionary = {}    # district -> [positions]
var used := {}
var rng := RandomNumberGenerator.new()
var slabs := {}              # block -> [Rect2] of paths, courts and floors
var _cs: StaticBody3D
var blocks: Array[MeshInstance3D] = []
var hills: MeshInstance3D
var tags: Array = []         # graffiti walls [{p, d}]
var ladders: Array = []      # [foot, roof]
var phones: Array = []
var manholes := {}           # district -> position
var slot_machines: Array = []

const FILL := {"north": ["park", "play", "trailers"], "west": ["skate", "parking", "site", "trailers"], "down": ["plaza", "parking", "plaza"], "docks": ["containers", "silos", "site", "containers"], "burbs": ["park", "play", "pond"], "up": ["plaza", "park", "pond"]}

func build() -> void:
	rng.seed = 41177
	for id in Data.PROPS: used[str(Data.PROPS[id].lot)] = ["prop", id]
	for id in Data.BIZ: used[str(Data.BIZ[id].lot)] = ["biz", id]
	for id in Data.SHOPS: used[str(Data.SHOPS[id].lot)] = ["shop", id]
	used[str([1, 2, 1])] = ["court", ""]
	used[str([10, 7, 0])] = ["chapel", ""]
	used[str([6, 6, 0])] = ["police", ""]
	used[str([5, 6, 2])] = ["hospital", ""]
	used[str([5, 7, 1])] = ["arcade", ""]
	used[str([6, 7, 0])] = ["garage", ""]
	for l in [[11, 7, 0], [11, 7, 1], [11, 7, 3], [10, 7, 3]]: used[str(l)] = ["containers", ""]
	for l in [[5, 2, 2], [1, 2, 2], [6, 6, 2], [10, 1, 0]]: used[str(l)] = ["park", ""]
	used[str(Data.CASINO)] = ["casino", ""]
	_ground()
	for i in Data.COLS:
		for j in Data.ROWS: _block(i, j)
	_nav()
	_forest()
	_multi()

func _body() -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	add_child(b)
	return b

func col_box(c: Vector3, s: Vector3, rot := 0.0, body: StaticBody3D = null) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = s
	cs.shape = bx
	cs.position = c
	cs.rotation.y = rot
	(body if body else _cs).add_child(cs)

func _ground() -> void:
	var b := _body()
	col_box(Vector3(0, -1, 0), Vector3(1500, 2, 1200), 0, b)
	var ex := Data.HX + 26.0
	var ez := Data.HZ + 26.0
	for s in [-1.0, 1.0]:
		col_box(Vector3(s * ex, 10, 0), Vector3(1, 60, 1000), 0, b)
		col_box(Vector3(0, 10, s * ez), Vector3(1200, 60, 1), 0, b)
	var m := MeshKit.new()
	m.pat = 5
	var g := Color("4d6b3a")
	var X := Data.HX + 5.0
	var Z := Data.HZ + 5.0
	var far := 620.0
	m.quad(Vector3(-far, -0.02, -far), Vector3(X, -0.02, -far), Vector3(X, -0.02, -Z), Vector3(-far, -0.02, -Z), Vector3.UP, g)
	m.quad(Vector3(X, -0.02, -far), Vector3(X + 40, -0.02, -far), Vector3(X + 40, -0.02, 0), Vector3(X, -0.02, 0), Vector3.UP, g)
	m.quad(Vector3(-far, -0.02, -Z), Vector3(-X, -0.02, -Z), Vector3(-X, -0.02, Z), Vector3(-far, -0.02, Z), Vector3.UP, g)
	m.quad(Vector3(-far, -0.02, Z), Vector3(0, -0.02, Z), Vector3(0, -0.02, far), Vector3(-far, -0.02, far), Vector3.UP, g)
	m.pat = 3      # outer half of the ring road, with a kerb
	for s in [-1.0, 1.0]:
		var xa: float = s * Data.HX
		var xb: float = s * X
		m.quad(Vector3(minf(xa, xb), 0, -Z), Vector3(maxf(xa, xb), 0, -Z), Vector3(maxf(xa, xb), 0, Z), Vector3(minf(xa, xb), 0, Z), Vector3.UP, Color("66686f"))
		var za: float = s * Data.HZ
		var zb: float = s * Z
		m.quad(Vector3(-Data.HX, 0, minf(za, zb)), Vector3(Data.HX, 0, minf(za, zb)), Vector3(Data.HX, 0, maxf(za, zb)), Vector3(-Data.HX, 0, maxf(za, zb)), Vector3.UP, Color("66686f"))
	m.pat = 0
	for s in [-1.0, 1.0]:
		m.box(Vector3(s * X, 0.04, 0), Vector3(0.24, 0.12, Z * 2.0), Color("c2beb2")); m.box(Vector3(0, 0.04, s * Z), Vector3(X * 2.0, 0.12, 0.24), Color("c2beb2"))
	m.pat = 7
	m.quad(Vector3(X, -0.02, 0), Vector3(X + 22, -0.02, 0), Vector3(X + 22, -0.02, Z + 18), Vector3(X, -0.02, Z + 18), Vector3.UP, Color("8c8a82"))
	m.quad(Vector3(0, -0.02, Z), Vector3(X, -0.02, Z), Vector3(X, -0.02, Z + 18), Vector3(0, -0.02, Z + 18), Vector3.UP, Color("8c8a82"))
	m.box(Vector3(X + 22.4, -0.3, (Z + 18) * 0.5), Vector3(0.8, 0.9, Z + 18), Color("6f6d66"))
	m.box(Vector3(X * 0.5 + 11, -0.3, Z + 18.4), Vector3(X + 23, 0.9, 0.8), Color("6f6d66"))
	MeshKit.inst(m.mesh(MeshKit.world_mat()), self, Vector3.ZERO, false)
	m = MeshKit.new()      # hazy mountains: a ring that travels with the camera
	for k in 26:
		var a := TAU * k / 26.0
		var r := 420.0 + 40.0 * sin(k * 2.7)
		var h := 46.0 + 34.0 * absf(sin(k * 1.9))
		if cos(a) > 0.3 and sin(a) > -0.2: continue
		m.cyl(Vector3(cos(a) * r, -4, sin(a) * r), Vector3(cos(a) * r, h, sin(a) * r), 78, 7, Color("5d7567"), 7, false)
	hills = MeshKit.inst(m.mesh(MeshKit.world_mat()), self, Vector3.ZERO, false)
	hills.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 120, 1000))
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600, 1600)
	w.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	w.material_override = wm
	w.position = Vector3(X * 0.5 + 400, -0.9, Z * 0.5 + 400)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)

func _district(i: int, j: int) -> String:
	for d in Data.DISTRICTS:
		if d.c == i / Data.D and d.r == j / Data.D: return d.id
	return "north"

func _block(i: int, j: int) -> void:
	var did := _district(i, j)
	var st: Dictionary = DSTYLE[did]
	var c := Data.block_center(i, j)
	var m := MeshKit.new()
	_cs = _body()
	var H := Data.S * 0.5
	m.pat = 3
	m.quad(c + Vector3(-H, 0, -H), c + Vector3(H, 0, -H), c + Vector3(H, 0, H), c + Vector3(-H, 0, H), Vector3.UP, Color("66686f"))
	m.pat = 7
	m.quad(c + Vector3(-31, 0.018, -31), c + Vector3(31, 0.018, -31), c + Vector3(31, 0.018, 31), c + Vector3(-31, 0.018, 31), Vector3.UP, Color("a9a69d"))
	m.pat = 0
	for s in [-1.0, 1.0]:   # kerbs
		m.box(c + Vector3(0, 0.02, s * 31.0), Vector3(62.3, 0.09, 0.22), Color("c2beb2"))
		m.box(c + Vector3(s * 31.0, 0.02, 0), Vector3(0.22, 0.09, 62.3), Color("c2beb2"))
	m.pat = 7 if did in ["down", "docks"] else 5
	var gc := Color(st.g)
	m.quad(c + Vector3(-28, 0.026, -28), c + Vector3(28, 0.026, -28), c + Vector3(28, 0.026, 28), c + Vector3(-28, 0.026, 28), Vector3.UP, gc)
	m.pat = 0
	# lane dashes, edge lines and zebra crossings on the west + north road of this block
	var wh := Color("dcdad0")
	var ye := Color("d9b23c")
	for k in 9:
		var o := -28.0 + k * 7.0
		_mark(m, c + Vector3(-H, 0, o), 0.16, 3.0, ye)
		_mark(m, c + Vector3(o, 0, -H), 3.0, 0.16, ye)
	for s in [-1.0, 1.0]:
		_mark(m, c + Vector3(s * 31.45, 0, 0), 0.1, 58.0, wh)
		_mark(m, c + Vector3(0, 0, s * 31.45), 58.0, 0.1, wh)
		for k in 5:
			_mark(m, c + Vector3(-H - 4.0 + k * 2.0, 0, s * 30.0), 0.9, 2.2, wh)
			_mark(m, c + Vector3(s * 30.0, 0, -H - 4.0 + k * 2.0), 2.2, 0.9, wh)
	for k in 4: _lot(m, [i, j, k], did, st)
	# street furniture
	for s in [[-29.6, -29.6, 0.8], [29.6, 29.6, 3.9], [0.0, -29.8, 1.57], [0.0, 29.8, -1.57], [-29.8, 0.0, 3.14], [29.8, 0.0, 0.0]]:
		var p := c + Vector3(s[0], 0, s[1])
		_inst(Props.get_mesh("lamp"), Transform3D(Basis(Vector3.UP, s[2]), p), 150.0)
		lamps.append(p + Basis(Vector3.UP, s[2]) * Vector3(1.45, 5.3, 0))
		col_box(p + Vector3(0, 2, 0), Vector3(0.2, 4, 0.2))
	if (i + j) % 2 == 0:
		_prop(m, "atm", c + Vector3(-9, 0, 28.9), 0.0, Vector3(0.8, 1.8, 0.6)); atms.append(c + Vector3(-9, 0, 29.4))
	else:
		_prop(m, "vend", c + Vector3(9, 0, 28.9), 0.0, Vector3(1, 1.9, 0.8), [Color("3f7bff"), Color("d6322f"), Color("5da36a")][(i * 3 + j) % 3]); vends.append(c + Vector3(9, 0, 29.4))
	if i % 2 == 0 and j % 2 == 1:
		_prop(m, "recycle", c + Vector3(20, 0, -28.7), PI, Vector3(1.2, 1.8, 0.9)); recyclers.append(c + Vector3(20, 0, -29.3))
	_prop(m, "bin", c + Vector3(-20, 0, 29.3), 0.0, Vector3(0.6, 1, 0.6))
	_prop(m, "bench", c + Vector3(16, 0, 28.6), 0.0, Vector3(1.7, 0.9, 0.6))
	_prop(m, "bench", c + Vector3(-16, 0, -28.6), PI, Vector3(1.7, 0.9, 0.6))
	if not meet.has(did): meet[did] = []
	meet[did].append(c + Vector3(16, 0, 26.6))
	meet[did].append(c + Vector3(-2.0, 0, 2.0))
	_extras(m, i, j, did, c)
	slabs[Vector2i(i, j)] = m.flat
	blocks.append(MeshKit.inst(m.mesh(MeshKit.world_mat()), self))

func _extras(m: MeshKit, i: int, j: int, did: String, c: Vector3) -> void:
	## One graffiti wall on three of the blocks, plus a payphone and a manhole, in the heart of each district.
	var o := Vector2i(i, j) - Data.heart(Data.district(did))
	if o in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		var p := c + Vector3(27.3, 0, 7.0)
		m.pat = 7
		m.box(p + Vector3(0, 1.35, 0), Vector3(0.26, 2.7, 5.2), Color("b3aea2"))
		m.box(p + Vector3(0, 2.76, 0), Vector3(0.36, 0.12, 5.3), Color("8d897e"))
		m.pat = 0
		col_box(p + Vector3(0, 1.4, 0), Vector3(0.3, 2.8, 5.2))
		tags.append({"p": p + Vector3(0.15, 1.42, 0), "d": did})
	if o == Vector2i(0, 0):
		_prop(m, "booth", c + Vector3(-23.5, 0, 28.9), 0.0, Vector3(0.9, 2.3, 0.9)); phones.append(c + Vector3(-23.5, 0, 29.3))
	if o == Vector2i(1, 0):
		_prop(m, "manhole", c + Vector3(-22, 0.03, 29.9), 0.0); manholes[did] = c + Vector3(-22, 0, 29.9)

func _mark(m: MeshKit, p: Vector3, sx: float, sz: float, col: Color) -> void:
	m.quad(p + Vector3(-sx * 0.5, 0.012, -sz * 0.5), p + Vector3(sx * 0.5, 0.012, -sz * 0.5), p + Vector3(sx * 0.5, 0.012, sz * 0.5), p + Vector3(-sx * 0.5, 0.012, sz * 0.5), Vector3.UP, col)

func _inst(mesh: Mesh, t: Transform3D, far := 110.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = t
	mi.visibility_range_end = far
	add_child(mi)
	return mi

func _prop(_m: MeshKit, id: String, p: Vector3, rot: float, cs := Vector3.ZERO, col := Color.WHITE) -> void:
	_inst(Props.get_mesh(id, col if col != Color.WHITE else {"atm": Color("2f5fa8"), "recycle": Color("28603a"), "bin": Color("33493e"), "dumpster": Color("20492f")}.get(id, Color.WHITE)), Transform3D(Basis(Vector3.UP, rot), p))
	if cs != Vector3.ZERO: col_box(p + Vector3(0, cs.y * 0.5, 0), cs, rot)

# ------------------------------------------------------------------ lots
func _lot(m: MeshKit, l: Array, did: String, st: Dictionary) -> void:
	var c := Data.lot_center(l)
	var f := Data.lot_face(l)
	var u: Array = used.get(str(l), ["", ""])
	var w: Array = st.walls[rng.randi() % st.walls.size()]
	match u[0]:
		"prop":
			var g := Color("9b978c")
			m.pat = 7
			m.quad(c + Vector3(-1.6, 0.03, 0), c + Vector3(1.6, 0.03, 0), c + Vector3(1.6, 0.03, f * 14.2), c + Vector3(-1.6, 0.03, f * 14.2), Vector3.UP, g)
			if Data.PROPS[u[1]].cars > 0: m.quad(c + Vector3(6, 0.031, 0), c + Vector3(12.5, 0.031, 0), c + Vector3(12.5, 0.031, f * 14.2), c + Vector3(6, 0.031, f * 14.2), Vector3.UP, g)
			_yard(c, f, 9.0)
			if u[1] == "motel":   # rest of the motel strip next to the room
				_building(m, c + Vector3(-9.5, 0, -f * 1.5), 9.4, 8.0, 1, f, ["c9b28a", 11], "motel")
			return
		"shop", "biz":
			var d: Dictionary = Data.SHOPS[u[1]] if u[0] == "shop" else Data.BIZ[u[1]]
			_shop(m, c, f, d, u[0], u[1])
			return
		"court":
			m.pat = 7
			m.quad(c + Vector3(-12, 0.032, -10), c + Vector3(12, 0.032, -10), c + Vector3(12, 0.032, 10), c + Vector3(-12, 0.032, 10), Vector3.UP, Color("b5613a"))
			m.pat = 0
			for q in [[0, 0, 0.12, 20], [0, -9.8, 24, 0.12], [0, 9.8, 24, 0.12], [-11.8, 0, 0.12, 20], [11.8, 0, 0.12, 20], [-7, 0, 0.12, 6], [7, 0, 0.12, 6]]: _mark(m, c + Vector3(q[0], 0.026, q[1]), q[2], q[3], Color("eae6da"))
			for s in [-1.0, 1.0]:
				m.cyl(c + Vector3(s * 12.4, 0, 0), c + Vector3(s * 12.4, 3.4, 0), 0.09, 0.09, Color("3a3d42"), 7)
				m.box(c + Vector3(s * 11.9, 3.3, 0), Vector3(0.08, 1.1, 1.7), Color("eef0ee"), true)
				m.torus(c + Vector3(s * 11.5, 2.95, 0), Vector3.UP, 0.26, 0.025, Color("ff7a2a"))
				col_box(c + Vector3(s * 12.4, 1.7, 0), Vector3(0.2, 3.4, 0.2))
			_fence(m, c + Vector3(-13, 0, -11), c + Vector3(13, 0, -11))
			spots.bat = c + Vector3(6, 0, -10.6)
			return
		"chapel":
			_building(m, c + Vector3(4, 0, 0), 9, 15, 1, f, ["e6e2d6", 2], "chapel")
			for k in 14:
				var p := c + Vector3(-11.5 + (k % 4) * 2.7, 0, -9 + (k / 4) * 4.2)
				m.rbox(p + Vector3(0, 0.42, 0), Vector3(0.7, 0.9, 0.18), 0.12, Color("9aa09a"))
				col_box(p + Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.2))
			pines.append(c + Vector3(-12, 0, 11)); pines.append(c + Vector3(12, 0, -11))
			return
		"police": _building(m, c + Vector3(0, 0, -f * 1.5), 22, 15, 2, f, ["5f7f9a", 7], "sign", "HARLOW BAY POLICE", Color("2f5fa8")); spots.police = c + Vector3(0, 0, f * 12); return
		"hospital": _building(m, c + Vector3(0, 0, -f * 1.5), 22, 16, 3, f, ["e6eaec", 11], "sign", "BAY GENERAL HOSPITAL", Color("d6322f")); spots.hospital = c + Vector3(0, 0, f * 12.5); return
		"arcade": _building(m, c + Vector3(0, 0, -f * 1.5), 20, 16, 2, f, ["4a3a6a", 11], "sign", "PIXEL PALACE ARCADE", Color("ff5ac8")); return
		"garage":
			m.pat = 7
			for k in 4:
				m.box(c + Vector3(0, 3.0 * k + 0.0, 0), Vector3(23, 0.35, 21), Color("a39f94"), true)
				if k > 0:
					for s in [-1.0, 1.0]: m.box(c + Vector3(0, 3.0 * k + 0.5, s * 10.4), Vector3(23, 0.9, 0.2), Color("b8b4a8"))
			for x in [-11.0, -3.6, 3.6, 11.0]:
				for z in [-10.0, 0.0, 10.0]:
					m.box(c + Vector3(x, 4.5, z), Vector3(0.6, 9, 0.6), Color("8d897e"))
					col_box(c + Vector3(x, 4.5, z), Vector3(0.6, 9, 0.6))
			m.pat = 0
			return
		"containers":
			var cc := [Color("b0452f"), Color("2f6b8a"), Color("c98a2e"), Color("4a7a4a")]
			for k in 6:
				var p := c + Vector3(-8.5 + (k % 3) * 8.0, 0, -7 + (k / 3) * 8.0)
				var rot: float = 0.0 if k % 2 == 0 else 1.57
				var hi := 1 + rng.randi() % 2
				for y in hi:
					m.pat = 10
					var o := m.xf
					m.xf = Transform3D(Basis(Vector3.UP, rot), p + Vector3(0, y * 2.6, 0))
					m.box(Vector3(0, 1.3, 0), Vector3(6, 2.6, 2.4), cc[(k + y + l[2]) % 4])
					m.xf = o
				col_box(p + Vector3(0, hi * 1.3, 0), Vector3(6, hi * 2.6, 2.4), rot)
			m.pat = 0
			return
		"casino": _casino(m, c, f); return
		"plaza":
			m.pat = 7
			m.quad(c + Vector3(-13, 0.03, -13), c + Vector3(13, 0.03, -13), c + Vector3(13, 0.03, 13), c + Vector3(-13, 0.03, 13), Vector3.UP, Color("c2b8a0"))
			m.lathe(c, c + Vector3(0, 0.75, 0), [[0.0, 0], [4.2, 0.001], [4.2, 1.0], [3.7, 1.0], [3.7, 0.55], [0.0, 0.55]], Color("d9d2c2"), 20)
			m.pat = 0
			m.cyl(c + Vector3(0, 0.42, 0), c + Vector3(0, 0.46, 0), 3.7, 3.7, Color("3f8fb0"), 20)
			m.lathe(c + Vector3(0, 0.4, 0), c + Vector3(0, 2.8, 0), [[0.5, 0], [0.3, 0.3], [0.3, 0.55], [1.5, 0.68], [1.6, 0.72], [0.2, 0.74], [0.16, 1.0], [0.0, 1.0]], Color("cfc6b2"), 14)
			col_box(c + Vector3(0, 0.6, 0), Vector3(7.4, 1.2, 7.4))
			for q in [[-9, -9], [9, -9], [-9, 9], [9, 9]]:
				m.rbox(c + Vector3(q[0], 0.35, q[1]), Vector3(3.0, 0.7, 3.0), 0.08, Color("a9a08c")); col_box(c + Vector3(q[0], 0.35, q[1]), Vector3(3, 0.7, 3))
				bushes.append(c + Vector3(q[0], 0.55, q[1]))
				_prop(m, "bench", c + Vector3(q[0], 0, q[1] * 0.62), 0.0 if q[1] < 0 else PI, Vector3(1.7, 0.9, 0.6))
			return
		"play":
			m.pat = 5
			m.quad(c + Vector3(-9, 0.03, -8), c + Vector3(9, 0.03, -8), c + Vector3(9, 0.03, 8), c + Vector3(-9, 0.03, 8), Vector3.UP, Color("c9a86a"))
			m.pat = 0
			for x in [-6.5, -1.5]:
				for z in [-1.0, 1.0]: m.cyl(c + Vector3(x, 0, z), c + Vector3(x, 2.6, 0), 0.06, 0.06, Color("d6322f"), 7)
			m.cyl(c + Vector3(-6.5, 2.6, 0), c + Vector3(-1.5, 2.6, 0), 0.06, 0.06, Color("d6322f"), 7)
			for x in [-5.2, -2.8]:
				for s in [-0.25, 0.25]: m.cyl(c + Vector3(x + s, 2.6, 0), c + Vector3(x + s, 0.6, 0), 0.015, 0.015, Color("8d949b"), 4)
				m.box(c + Vector3(x, 0.58, 0), Vector3(0.6, 0.05, 0.26), Color("26262c"), true)
			m.box(c + Vector3(3.4, 1.7, 0), Vector3(1.5, 0.12, 1.5), Color("ffcb3c"), true)
			for q in [[2.7, -0.7], [4.1, -0.7], [2.7, 0.7], [4.1, 0.7]]: m.cyl(c + Vector3(q[0], 0, q[1]), c + Vector3(q[0], 3.2, q[1]), 0.06, 0.06, Color("3f7bbf"), 6)
			m.prism(c + Vector3(3.4, 3.2, 0), 2.0, 2.0, 0.9, Color("d6322f"))
			m.quad(c + Vector3(4.15, 1.75, -0.4), c + Vector3(4.15, 1.75, 0.4), c + Vector3(7.4, 0.2, 0.4), c + Vector3(7.4, 0.2, -0.4), Vector3(0.43, 0.9, 0), Color("5da36a"))
			col_box(c + Vector3(3.4, 1.0, 0), Vector3(1.6, 2.0, 1.6))
			for k in 5: pines.append(c + Vector3(rng.randf_range(-13, 13), 0, [-12.0, 12.0][k % 2]))
			return
		"skate":
			m.pat = 7
			m.quad(c + Vector3(-13, 0.03, -12), c + Vector3(13, 0.03, -12), c + Vector3(13, 0.03, 12), c + Vector3(-13, 0.03, 12), Vector3.UP, Color("b5b1a6"))
			for q in [[-9.0, 0.0, 1.0, 14.0], [9.0, 0.0, -1.0, 14.0], [0.0, -7.0, 1.0, 5.0], [0.0, 7.0, -1.0, 5.0]]:   # kickers you can ride up
				var hx: Vector3 = c + Vector3(q[0], 0, q[1])
				var L: float = q[3] * 0.5
				var pts := PackedVector3Array([Vector3(-1.9, 0, -L), Vector3(1.9, 0, -L), Vector3(-1.9 * q[2], 1.25, -L), Vector3(-1.9, 0, L), Vector3(1.9, 0, L), Vector3(-1.9 * q[2], 1.25, L)])
				var g := Color("9a968a")
				m.quad(hx + Vector3(1.9 * q[2], 0.02, -L), hx + Vector3(1.9 * q[2], 0.02, L), hx + Vector3(-1.9 * q[2], 1.25, L), hx + Vector3(-1.9 * q[2], 1.25, -L), Vector3(0.31 * q[2], 0.95, 0), g)
				m.quad(hx + Vector3(-1.9 * q[2], 0, -L), hx + Vector3(-1.9 * q[2], 0, L), hx + Vector3(-1.9 * q[2], 1.25, L), hx + Vector3(-1.9 * q[2], 1.25, -L), Vector3(-q[2], 0, 0), g.darkened(0.25))
				for s in [-1.0, 1.0]: m.tri(hx + Vector3(1.9 * q[2], 0, s * L), hx + Vector3(-1.9 * q[2], 0, s * L), hx + Vector3(-1.9 * q[2], 1.25, s * L), g.darkened(0.15), Vector3(0, 0, s))
				var sh := ConvexPolygonShape3D.new()
				sh.points = pts
				var cs := CollisionShape3D.new()
				cs.shape = sh; cs.position = hx
				_cs.add_child(cs)
			m.pat = 0
			m.cyl(c + Vector3(-4, 0.5, 2.6), c + Vector3(4, 0.5, 2.6), 0.04, 0.04, Color("d6a03c"), 7)
			for x in [-4.0, 0.0, 4.0]: m.cyl(c + Vector3(x, 0, 2.6), c + Vector3(x, 0.5, 2.6), 0.03, 0.03, Color("8d949b"), 5)
			_fence(m, c + Vector3(-13.4, 0, -f * 12.6), c + Vector3(13.4, 0, -f * 12.6))
			return
		"trailers":
			for k in 3:
				var p := c + Vector3(-8.5 + k * 8.5, 0, rng.randf_range(-2, 2))
				var tc: Color = [Color("d9d2c0"), Color("9fc0c8"), Color("d6b48a")][(k + l[0]) % 3]
				m.pat = 2
				m.box(p + Vector3(0, 1.75, 0), Vector3(3.4, 2.5, 10.5), tc, true)
				m.pat = 0
				m.box(p + Vector3(0, 3.08, 0), Vector3(3.7, 0.16, 10.8), tc.darkened(0.35), true)
				m.box(p + Vector3(0, 0.3, 0), Vector3(3.1, 0.45, 10.0), Color("4a4744"))
				for z in [-3.0, 0.2, 3.2]: _win(m, p + Vector3(1.7, 1.95, z), Vector3.BACK, Vector3.RIGHT, 1.1, 0.9, Color("5a6068")); _win(m, p + Vector3(-1.7, 1.95, z), Vector3.BACK, Vector3.LEFT, 1.1, 0.9, Color("5a6068"))
				m.rbox(p + Vector3(1.72, 1.45, 4.4), Vector3(0.08, 1.9, 0.85), 0.02, Color("7a3b2e"))
				col_box(p + Vector3(0, 1.6, 0), Vector3(3.5, 3.2, 10.6))
			for s in [-1.0, 1.0]: pines.append(c + Vector3(s * 12.8, 0, -f * 11.5))
			return
		"parking":
			m.pat = 3
			m.quad(c + Vector3(-13, 0.03, -13), c + Vector3(13, 0.03, -13), c + Vector3(13, 0.03, 13), c + Vector3(-13, 0.03, 13), Vector3.UP, Color("5c5e65"))
			m.pat = 0
			for k in 9:
				for z in [-9.4, 9.4]: _mark(m, c + Vector3(-12 + k * 3.0, 0.026, z), 0.12, 5.4, Color("dcdad0"))
			for k in 16: if rng.randf() < 0.42: _parked(m, c + Vector3(-10.5 + (k % 8) * 3.0, 0, 9.2 if k > 7 else -9.2), 0.0)
			return
		"site":
			m.pat = 5
			m.quad(c + Vector3(-13, 0.03, -13), c + Vector3(13, 0.03, -13), c + Vector3(13, 0.03, 13), c + Vector3(-13, 0.03, 13), Vector3.UP, Color("8a7352"))
			m.pat = 7
			for y in 3:
				m.box(c + Vector3(-2, 3.2 * y + 0.12, 0), Vector3(15, 0.24, 13), Color("a9a69d"), true)
				if y < 2:
					for x in [-9.0, -2.0, 5.0]:
						for z in [-6.0, 0.0, 6.0]: m.box(c + Vector3(x, 3.2 * y + 1.75, z), Vector3(0.5, 3.0, 0.5), Color("9a978c")); if y == 0: col_box(c + Vector3(x, 1.7, z), Vector3(0.5, 3.4, 0.5))
			m.pat = 0
			var cr := c + Vector3(10.2, 0, -8)
			for s in [[-0.6, -0.6], [0.6, -0.6], [-0.6, 0.6], [0.6, 0.6]]: m.box(cr + Vector3(s[0], 11, s[1]), Vector3(0.14, 22, 0.14), Color("e8a13a"))
			for k in 14: m.box(cr + Vector3(0, 0.8 + k * 1.6, 0), Vector3(1.3, 0.09, 1.3), Color("d6902e"), true)
			m.box(cr + Vector3(-7, 22.2, 0), Vector3(24, 0.8, 0.8), Color("e8a13a"), true); m.rbox(cr + Vector3(4.2, 21.6, 0), Vector3(2.2, 1.6, 1.3), 0.05, Color("6d7278")); m.rbox(cr + Vector3(-0.2, 20.8, 1.0), Vector3(1.4, 1.7, 1.2), 0.08, Color("dfe6ea"))
			m.cyl(cr + Vector3(-13, 21.8, 0), cr + Vector3(-13, 11, 0), 0.04, 0.04, Color("26262c"), 4)
			col_box(cr + Vector3(0, 3, 0), Vector3(1.6, 6, 1.6))
			for k in 4: _prop(m, "barrier", c + Vector3(-10 + k * 6.0, 0, f * 12.9), 0.0, Vector3(2.4, 1.0, 0.5))
			return
		"silos":
			m.pat = 10
			for k in 3:
				var p := c + Vector3(-8 + k * 8.0, 0, -f * 3.0)
				m.cyl(p, p + Vector3(0, 11, 0), 3.2, 3.2, Color("b9bdc0"), 18); m.cyl(p + Vector3(0, 11, 0), p + Vector3(0, 13, 0), 3.3, 0.5, Color("8d949b"), 18)
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = 3.2; cy.height = 11
				cs.shape = cy; cs.position = p + Vector3(0, 5.5, 0)
				_cs.add_child(cs)
			m.pat = 0
			m.cyl(c + Vector3(-8, 13.2, -f * 3.0), c + Vector3(8, 13.2, -f * 3.0), 0.22, 0.22, Color("c98a2e"), 8)
			m.pat = 7
			m.quad(c + Vector3(-13, 0.03, -13), c + Vector3(13, 0.03, -13), c + Vector3(13, 0.03, 13), c + Vector3(-13, 0.03, 13), Vector3.UP, Color("908c82"))
			_prop(m, "dumpster", c + Vector3(9, 0, f * 8.0), 0.3, Vector3(2.2, 1.4, 1.2))
			return
		"pond":
			var ring := 14
			for k in ring:
				var a := TAU * k / ring
				var r := 8.0 + 1.2 * sin(k * 2.0)
				m.ball(c + Vector3(cos(a) * r, 0.05, sin(a) * r * 0.8), Vector3(0.7, 0.4, 0.6) * rng.randf_range(0.7, 1.3), Color("8f8b80"), 7, 4, 0.0)
			m.cyl(c + Vector3(0, 0.0, 0), c + Vector3(0, 0.05, 0), 7.2, 7.2, Color("3f7f96"), 22)
			m.flat.append(Rect2(c.x - 7.2, c.z - 6.4, 14.4, 12.8))
			for k in 7: pines.append(c + Vector3(cos(k * 0.9) * 12.0, 0, sin(k * 0.9) * 12.0))
			for k in 6: bushes.append(c + Vector3(cos(k * 1.05 + 0.4) * 10.2, 0, sin(k * 1.05 + 0.4) * 9.6))
			return
		"park":
			for k in 9: pines.append(c + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))
			for k in 5: bushes.append(c + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)))
			m.pat = 7
			m.quad(c + Vector3(-1, 0.03, -14), c + Vector3(1, 0.03, -14), c + Vector3(1, 0.03, 14), c + Vector3(-1, 0.03, 14), Vector3.UP, Color("b9ae94"))
			return
	if u[0] == "" and rng.randf() < 0.24:      # every district gets its own kind of open space
		var kinds: Array = FILL[did]
		used[str(l)] = [kinds[rng.randi() % kinds.size()], ""]
		_lot(m, l, did, st)
		return
	if rng.randf() < st.house:
		var fl := 1 + rng.randi() % 2
		_building(m, c + Vector3(rng.randf_range(-1.5, 1.5), 0, -f * 1.5), rng.randf_range(10, 14) * (1.25 if did == "up" else 1.0), rng.randf_range(9, 11), fl, f, w, "house")
		m.pat = 7
		m.quad(c + Vector3(8.5, 0.03, 0), c + Vector3(12, 0.03, 0), c + Vector3(12, 0.03, f * 14.2), c + Vector3(8.5, 0.03, f * 14.2), Vector3.UP, Color("a5a298"))
		_yard(c, f, 9.5)
		if rng.randf() < 0.6: _parked(m, c + Vector3(10.2, 0, f * 8.0), 0.0)
	else:
		var fr: Array = st.fl
		var fl: int = fr[0] + rng.randi() % (fr[1] - fr[0] + 1)
		var sx := rng.randf_range(16, 23)
		_building(m, c + Vector3(0, 0, -f * 1.0), sx, rng.randf_range(14, 19), fl, f, w, "block")
		if rng.randf() < 0.3 and sx < 21.0:      # fire ladder up to the roof
			var H := fl * 3.1 + 0.4
			var lp := c + Vector3(sx * 0.5 + 0.14, 0, -f * 1.0)
			for z in [-0.24, 0.24]: m.box(lp + Vector3(0, H * 0.5 + 0.5, z), Vector3(0.05, H + 0.8, 0.05), Color("4a4f55"))
			for k in int(H / 0.32): m.box(lp + Vector3(0, 0.4 + k * 0.32, 0), Vector3(0.04, 0.035, 0.46), Color("5a6068"), true)
			ladders.append([lp + Vector3(0.55, 0, 0), lp + Vector3(-1.4, H + 0.3, 0)])
		if rng.randf() < 0.7: _prop(m, "dumpster", c + Vector3(-9, 0, -f * 12.2), 0.0, Vector3(2.2, 1.4, 1.2))
		if did in ["north", "west"]: pines.append(c + Vector3(12.4, 0, f * 11.5)); pines.append(c + Vector3(-12.4, 0, f * 12))

func _yard(c: Vector3, f: float, r: float) -> void:
	for k in 4:
		var p := c + Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-13, 13))
		if absf(p.x - c.x) < r and absf(p.z - c.z) < 11.0: continue
		if absf(p.x - c.x) < 12.8 and p.x > c.x + 5 and (p.z - c.z) * f > -2: continue
		pines.append(p)
	for k in 4: bushes.append(c + Vector3(-7 + k * 2.2 - (0.0 if k < 2 else -5.5), 0, f * 5.6))

func _fence(m: MeshKit, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 2.6)
	for k in n + 1: m.box(a.lerp(b, float(k) / n) + Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), Color("6d7278"))
	for y in [0.3, 0.75, 1.2, 1.65, 2.1]: m.box((a + b) * 0.5 + Vector3(0, y, 0), Vector3(absf(b.x - a.x) + 0.04, 0.03, 0.03 + absf(b.z - a.z)), Color("8d949b"), true)
	var fb := _body()
	fb.collision_layer = 16   # stops people and cars, lets bullets and blood through
	col_box((a + b) * 0.5 + Vector3(0, 1.1, 0), Vector3(absf(b.x - a.x) + 0.1, 2.2, absf(b.z - a.z) + 0.1), 0.0, fb)

func _parked(_m: MeshKit, p: Vector3, rot: float) -> void:
	var id: String = ["rust", "grunt", "moose", "duchess"][rng.randi() % 4]
	var col: Color = [Color("7aa05a"), Color("a83c32"), Color("d9d4c6"), Color("38546e"), Color("5a5f66"), Color("c98a2e")][rng.randi() % 6]
	var x := Transform3D(Basis(Vector3.UP, rot), p)
	_inst(Props.car(id, col), x, 170.0)
	var L: float = Data.VEHICLES[id].len
	for s in [-1.0, 1.0]:
		for z in [-0.32, 0.32]: _inst(Props.wheel(), x * Transform3D(Basis.IDENTITY, Vector3(s * 0.82, 0.34, z * L)), 60.0)
	col_box(p + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, L), rot)

func _win(m: MeshKit, p: Vector3, right: Vector3, nn: Vector3, w: float, h: float, frame := Color("e9e6dc")) -> void:
	var u := Vector3.UP
	m.pat = 0
	var o := p + nn * 0.03
	m.quad(o - right * (w * 0.5 + 0.1) - u * (h * 0.5 + 0.1), o + right * (w * 0.5 + 0.1) - u * (h * 0.5 + 0.1), o + right * (w * 0.5 + 0.1) + u * (h * 0.5 + 0.1), o - right * (w * 0.5 + 0.1) + u * (h * 0.5 + 0.1), nn, frame)
	m.pat = 4
	m.pv = rng.randf()
	o = p + nn * 0.05
	m.quad(o - right * w * 0.5 - u * h * 0.5, o + right * w * 0.5 - u * h * 0.5, o + right * w * 0.5 + u * h * 0.5, o - right * w * 0.5 + u * h * 0.5, nn, Color("6d8894"))
	m.pv = 0.0
	m.pat = 0
	o = p + nn * 0.06
	m.quad(o - right * 0.03 - u * h * 0.5, o + right * 0.03 - u * h * 0.5, o + right * 0.03 + u * h * 0.5, o - right * 0.03 + u * h * 0.5, nn, frame)
	m.quad(o - right * w * 0.5 - u * 0.03, o + right * w * 0.5 - u * 0.03, o + right * w * 0.5 + u * 0.03, o - right * w * 0.5 + u * 0.03, nn, frame)

func _building(m: MeshKit, c: Vector3, sx: float, sz: float, fl: int, f: float, wall: Array, kind: String, sign_ := "", scol := Color.WHITE) -> void:
	var fh := 3.1
	var H := fl * fh + 0.4
	var wc := Color(wall[0])
	m.pat = wall[1]
	m.box(c + Vector3(0, H * 0.5, 0), Vector3(sx, H, sz), wc)
	col_box(c + Vector3(0, H * 0.5, 0), Vector3(sx, H, sz))
	m.pat = 7
	m.box(c + Vector3(0, 0.2, 0), Vector3(sx + 0.16, 0.4, sz + 0.16), wc.darkened(0.45))
	m.pat = 0
	# windows
	var trim := Color("e9e6dc") if wc.get_luminance() < 0.6 else Color("5a6068")
	for lv in fl:
		var y := lv * fh + 1.95
		var nx := maxi(1, int(sx / 3.4))
		for k in nx:
			var x := (k + 0.5 - nx * 0.5) * (sx / nx)
			for s in [-1.0, 1.0]:
				if lv == 0 and s == f and absf(x) < 1.5: continue
				if lv == 0 and s == f and sign_ != "": continue
				_win(m, c + Vector3(x, y, s * sz * 0.5), Vector3.RIGHT, Vector3(0, 0, s), 1.25, 1.45, trim)
		var nz := maxi(1, int(sz / 4.2))
		for k in nz:
			for s in [-1.0, 1.0]: _win(m, c + Vector3(s * sx * 0.5, y, (k + 0.5 - nz * 0.5) * (sz / nz)), Vector3.BACK, Vector3(s, 0, 0), 1.2, 1.45, trim)
	# door + step
	var dz := f * (sz * 0.5 + 0.05)
	m.box(c + Vector3(0, 1.12, dz), Vector3(1.35, 2.3, 0.1), trim)
	m.rbox(c + Vector3(0, 1.1, dz + f * 0.05), Vector3(1.1, 2.1, 0.1), 0.02, [Color("7a3b2e"), Color("2f4f6a"), Color("3f5f3f"), Color("4a3b30")][int(absf(c.x * 3.0 + c.z)) % 4])
	m.ball(c + Vector3(0.4, 1.05, dz + f * 0.13), Vector3(0.05, 0.05, 0.05), Color("ffd24a"), 6, 4)
	m.box(c + Vector3(0, 0.08, dz + f * 0.5), Vector3(1.8, 0.16, 1.0), Color("a9a69d"))
	# roof
	var rc: Color = [Color("4a4744"), Color("5a4038"), Color("3f4a52")][int(absf(c.x)) % 3]
	if kind in ["house", "chapel", "motel"]:
		m.pat = 6
		var ax := sx > sz
		m.prism(c + Vector3(0, H, 0), sx + 0.9, sz + 0.9, (3.0 if kind != "chapel" else 5.0) if kind != "motel" else 1.3, rc, ax, wc)
		m.pat = 0
		m.box(c + Vector3(0, H, 0), Vector3(sx + 0.95, 0.16, sz + 0.95), Color("d9d6cc"), true)
		if kind == "house":
			m.pat = 1
			m.box(c + Vector3(sx * 0.28, H + 1.8, -sz * 0.16), Vector3(0.8, 2.8, 0.8), Color("96503a"))
			m.pat = 9
			m.box(c + Vector3(0, 2.75, dz + f * 0.9), Vector3(3.2, 0.14, 1.9), rc, true)
			m.pat = 0
			for s in [-1.4, 1.4]: m.box(c + Vector3(s, 1.4, dz + f * 1.7), Vector3(0.14, 2.7, 0.14), Color("e9e6dc"))
		elif kind == "chapel":
			m.pat = 2
			m.box(c + Vector3(0, H + 2.5, f * (sz * 0.5 - 1.5)), Vector3(2.6, 7, 2.6), wc)
			m.pat = 6
			m.cyl(c + Vector3(0, H + 6, f * (sz * 0.5 - 1.5)), c + Vector3(0, H + 11, f * (sz * 0.5 - 1.5)), 1.95, 0.02, rc, 4, false)
			m.pat = 0
	else:
		m.box(c + Vector3(0, H + 0.12, 0), Vector3(sx + 0.5, 0.28, sz + 0.5), wc.darkened(0.25), true)
		for s in [-1.0, 1.0]:
			m.box(c + Vector3(0, H + 0.5, s * (sz * 0.5 + 0.06)), Vector3(sx + 0.36, 0.55, 0.24), wc.darkened(0.12))
			m.box(c + Vector3(s * (sx * 0.5 + 0.06), H + 0.5, 0), Vector3(0.24, 0.55, sz + 0.1), wc.darkened(0.12))
		m.rbox(c + Vector3(sx * 0.2, H + 0.75, sz * 0.12), Vector3(1.8, 1.1, 1.4), 0.06, Color("b9bdc0"))
		if fl > 3: m.box(c + Vector3(-sx * 0.22, H + 1.3, -sz * 0.18), Vector3(3.2, 2.4, 3.0), wc.darkened(0.2))
	if sign_ != "":
		m.pat = 8
		m.box(c + Vector3(0, 3.25, dz + f * 0.12), Vector3(minf(sx - 1.0, sign_.length() * 0.52 + 1.4), 0.95, 0.24), scol.darkened(0.45))
		m.pat = 0
		label(sign_, c + Vector3(0, 3.25, dz + f * 0.26), f, 0.0068, Color.WHITE)

func label(t: String, p: Vector3, f: float, px := 0.006, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 96
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.position = p
	l.rotation.y = 0.0 if f > 0 else PI
	l.visibility_range_end = 95.0
	add_child(l)
	return l

func _shop(m: MeshKit, c: Vector3, f: float, d: Dictionary, kind: String, id: String) -> void:
	var sc: Color = d.c
	var sx := 18.0
	var sz := 12.0
	if id == "night":
		sx = 24.0; sz = 14.0
		for s in [-1.0, 1.0]:      # work lights over the stalls
			var l := OmniLight3D.new()
			l.position = c + Vector3(s * 6.0, 4.2, f * 6.5)
			l.omni_range = 11.0; l.light_energy = 3.2; l.light_color = Color("ffcf8f")
			l.distance_fade_enabled = true; l.distance_fade_begin = 40.0; l.distance_fade_length = 12.0
			add_child(l)
	var bc := c + Vector3(0, 0, -f * 4.0)
	var H := 4.4 if id != "night" else 6.5
	m.pat = 10 if id == "night" else (11 if kind == "shop" else 1)
	m.box(bc + Vector3(0, H * 0.5, 0), Vector3(sx, H, sz), Color("d9d2c0") if id != "night" else Color("6a7078"))
	col_box(bc + Vector3(0, H * 0.5, 0), Vector3(sx, H, sz))
	m.pat = 0
	var fz := bc + Vector3(0, 0, f * sz * 0.5)
	m.box(bc + Vector3(0, H + 0.1, 0), Vector3(sx + 0.6, 0.35, sz + 0.6), sc, true)
	m.box(bc + Vector3(0, H + 0.36, 0), Vector3(sx + 0.7, 0.18, sz + 0.7), sc.lightened(0.35))
	if id != "night":
		for x in [-6.4, 6.4]: _win(m, fz + Vector3(x, 1.6, 0), Vector3.RIGHT, Vector3(0, 0, f), 3.6, 2.1)
		# service hatch
		m.box(fz + Vector3(0, 1.7, f * 0.02), Vector3(5.2, 2.5, 0.08), Color("3a2f28"))
		for k in 8: m.quad(fz + Vector3(-3.2 + k * 0.8, 3.15, f * 0.05), fz + Vector3(-2.4 + k * 0.8, 3.15, f * 0.05), fz + Vector3(-2.4 + k * 0.8, 2.75, f * 2.6), fz + Vector3(-3.2 + k * 0.8, 2.75, f * 2.6), Vector3(0, 1, f * 0.15).normalized(), sc if k % 2 == 0 else Color("f2efe6"))
		for k in 8: m.quad(fz + Vector3(-3.2 + k * 0.8, 3.14, f * 0.05), fz + Vector3(-2.4 + k * 0.8, 3.14, f * 0.05), fz + Vector3(-2.4 + k * 0.8, 2.74, f * 2.6), fz + Vector3(-3.2 + k * 0.8, 2.74, f * 2.6), Vector3(0, -1, 0), (sc if k % 2 == 0 else Color("f2efe6")).darkened(0.3))
		m.pat = 9
		m.rbox(fz + Vector3(0, 0.5, f * 1.7), Vector3(4.6, 1.0, 0.6), 0.03, Color("8a5f3a"))
		m.pat = 0
		m.rbox(fz + Vector3(0, 1.03, f * 1.7), Vector3(4.9, 0.09, 0.8), 0.03, sc)
		m.rbox(fz + Vector3(1.6, 1.2, f * 1.65), Vector3(0.4, 0.28, 0.35), 0.04, Color("3a3d42"))
		col_box(fz + Vector3(0, 0.6, f * 1.7), Vector3(4.9, 1.2, 0.8))
		spots["clerk_" + id] = [fz + Vector3(0, 0, f * 0.85), f]
		spots[id] = fz + Vector3(0, 0, f * 2.7)
	else:
		for x in [-7.5, 0.0, 7.5]:
			m.pat = 10
			m.box(fz + Vector3(x, 2.0, f * 0.05), Vector3(5.2, 4.0, 0.12), Color("3a3d42"))
			m.pat = 0
			m.rbox(fz + Vector3(x, 0.5, f * 2.6), Vector3(3.2, 1.0, 0.7), 0.04, Color("5a4a3a"))
			col_box(fz + Vector3(x, 0.6, f * 2.6), Vector3(3.2, 1.2, 0.7))
		var k2 := 0
		for v in Data.NIGHT_VENDORS:
			var x := -7.5 + k2 * 7.5
			spots["clerk_" + v] = [fz + Vector3(x, 0, f * 1.6), f]
			spots[v] = fz + Vector3(x, 0, f * 3.7)
			label(Data.NIGHT_VENDORS[v].n, fz + Vector3(x, 3.0, f * 0.16), f, 0.004, Color("ffd9a0"))
			k2 += 1
	m.pat = 8
	m.box(fz + Vector3(0, H - 0.35, f * 0.16), Vector3(d.n.length() * 0.46 + 1.2, 0.95, 0.3), sc.darkened(0.4))
	m.pat = 0
	label(d.n.to_upper(), fz + Vector3(0, H - 0.35, f * 0.33), f, 0.0062)
	m.pat = 7
	m.quad(c + Vector3(-9, 0.03, f * 2.0), c + Vector3(9, 0.03, f * 2.0), c + Vector3(9, 0.03, f * 14.2), c + Vector3(-9, 0.03, f * 14.2), Vector3.UP, Color("9b988e"))
	m.pat = 0
	if id in ["gas", "gas2"]:
		for s in [-1.0, 1.0]:
			m.box(c + Vector3(s * 5.6, 1.9, f * 9.5), Vector3(0.3, 3.8, 0.3), Color("e6e2d6"))
			col_box(c + Vector3(s * 5.6, 1.9, f * 9.5), Vector3(0.9, 3.8, 0.9))
			m.rbox(c + Vector3(s * 5.6, 0.8, f * 9.5), Vector3(0.7, 1.6, 0.5), 0.05, sc)
			m.rbox(c + Vector3(s * 5.6, 1.2, f * 9.5), Vector3(0.45, 0.35, 0.54), 0.02, Color("26333d"))
		m.box(c + Vector3(0, 4.0, f * 9.5), Vector3(15, 0.5, 6.5), Color("f2efe6"), true)
		m.box(c + Vector3(0, 4.05, f * 9.5), Vector3(15.1, 0.22, 6.6), sc, true)
		m.box(c + Vector3(12, 3.2, f * 12), Vector3(0.24, 6.4, 0.24), Color("5a5f66"))
		m.pat = 8
		m.box(c + Vector3(12, 5.6, f * 12), Vector3(2.4, 2.4, 0.3), sc)
		m.pat = 0
		label("GULP\n'N' GO", c + Vector3(12, 5.6, f * 12.17), f, 0.0062)
	elif id == "auto":
		for k in 4: _parked(m, c + Vector3(-10.5 + k * 5.0 + (3.0 if k > 1 else 0.0), 0, f * 9.0), 0.5)
	else:
		for s in [-1.0, 1.0]: bushes.append(c + Vector3(s * 10.5, 0, f * 4.0))
	pines.append(c + Vector3(-12.6, 0, -f * 11)); pines.append(c + Vector3(12.6, 0, -f * 11.5))
	_prop(m, "dumpster", c + Vector3(-11.2, 0, -f * 3.0), 1.57, Vector3(2.2, 1.4, 1.2))

func _casino(m: MeshKit, c: Vector3, f: float) -> void:
	var sx := 23.0
	var sz := 16.0
	var h := 5.0
	var o := c + Vector3(0, 0, -f * 3.0)
	var wc := Color("7a3352")
	var ic := Color("b0584a")
	var dw := 3.2
	for s in [[Vector3(0, h * 0.5, -f * sz * 0.5), Vector3(sx, h, 0.24)], [Vector3(-sx * 0.5, h * 0.5, 0), Vector3(0.24, h, sz)], [Vector3(sx * 0.5, h * 0.5, 0), Vector3(0.24, h, sz)],
		[Vector3(-(sx + dw) * 0.25, h * 0.5, f * sz * 0.5), Vector3((sx - dw) * 0.5, h, 0.24)], [Vector3((sx + dw) * 0.25, h * 0.5, f * sz * 0.5), Vector3((sx - dw) * 0.5, h, 0.24)], [Vector3(0, h * 0.5 + 1.5, f * sz * 0.5), Vector3(dw, h - 3.0, 0.24)]]:
		m.pat = 11
		m.box(o + s[0], s[1], wc)
		col_box(o + s[0], s[1])
		var push := Vector3(-signf(s[0].x) if s[1].x < 1.0 else 0.0, 0, -signf(s[0].z) if s[1].z < 1.0 else 0.0)
		m.box(o + s[0] + push * 0.02, s[1] - Vector3(0.02, 0, 0.02), ic)
	m.pat = 0
	m.quad(o + Vector3(-sx, 0.068, -sz) * 0.5, o + Vector3(sx, 0.068, -sz) * 0.5, o + Vector3(sx, 0.068, sz) * 0.5, o + Vector3(-sx, 0.068, sz) * 0.5, Vector3.UP, Color("6a1f2a"))
	for k in 5: m.box(o + Vector3(-9 + k * 4.5, 0.036, 0), Vector3(0.5, 0.012, sz - 1.0), Color("b08d2e"))
	m.quad(o + Vector3(-sx * 0.5, h, -sz * 0.5), o + Vector3(sx * 0.5, h, -sz * 0.5), o + Vector3(sx * 0.5, h, sz * 0.5), o + Vector3(-sx * 0.5, h, sz * 0.5), Vector3.DOWN, Color("3a2430"))
	m.box(o + Vector3(0, h + 0.25, 0), Vector3(sx + 0.6, 0.45, sz + 0.6), wc.darkened(0.35), true)
	col_box(o + Vector3(0, h + 0.2, 0), Vector3(sx + 0.4, 0.3, sz + 0.4))
	m.pat = 8
	m.box(o + Vector3(0, h + 1.3, f * (sz * 0.5 - 0.2)), Vector3(14, 1.9, 0.4), Color("ffb52e"))
	m.box(o + Vector3(0, 3.55, f * (sz * 0.5 + 1.2)), Vector3(6.4, 0.3, 2.6), Color("ff5a7a"), true)
	m.pat = 7
	m.quad(o + Vector3(-3, 0.03, f * sz * 0.5), o + Vector3(3, 0.03, f * sz * 0.5), o + Vector3(3, 0.03, f * 17.2), o + Vector3(-3, 0.03, f * 17.2), Vector3.UP, Color("9b978c"))
	m.pat = 0
	label("LUCKY DUCK CASINO", o + Vector3(0, h + 1.3, f * (sz * 0.5 + 0.02)), f, 0.0115, Color("3a1420"))
	for k in 6:
		var p := o + Vector3(-8.75 + k * 3.5, 0, -f * (sz * 0.5 - 0.75))
		_prop(m, "slotm", p, 0.0 if f > 0 else PI, Vector3(0.9, 1.9, 0.8), [Color("d6322f"), Color("3f7bff"), Color("7a4fc0")][k % 3])
		slot_machines.append(p + Vector3(0, 1.2, f * 0.4))
	for s in [-1.0, 1.0]:
		var p := o + Vector3(s * 6.2, 0, f * 1.6)
		_prop(m, "bjtable", p, 0.0 if f > 0 else PI, Vector3(2.4, 0.95, 1.3), Color("2f7a4a") if s < 0 else Color("2f4f8a"))
		spots["blackjack" if s < 0 else "tram"] = p + Vector3(0, 1.0, f * 0.9)
		spots["clerk_ace" if s < 0 else "clerk_bea"] = [p + Vector3(0, 0, -f * 1.15), f]
		var l := OmniLight3D.new()
		l.position = o + Vector3(s * 6.0, h - 0.7, 0)
		l.omni_range = 16.0; l.light_energy = 5.0; l.light_color = Color("ffdcb4"); l.omni_attenuation = 0.8
		l.distance_fade_enabled = true; l.distance_fade_begin = 38.0; l.distance_fade_length = 10.0
		add_child(l)
	spots.casino = o + Vector3(0, 0, f * (sz * 0.5 + 3.0))

# ------------------------------------------------------------------ nav graph on pavements
func node_id(i: int, j: int, k: int) -> int: return (j * Data.COLS + i) * 4 + k

func _nav() -> void:
	for i in Data.COLS:
		for j in Data.ROWS:
			var c := Data.block_center(i, j)
			for k in 4: astar.add_point(node_id(i, j, k), c + Vector3(-29.4 if k % 2 == 0 else 29.4, 0, -29.4 if k < 2 else 29.4))
			for e in [[0, 1], [2, 3], [0, 2], [1, 3]]: astar.connect_points(node_id(i, j, e[0]), node_id(i, j, e[1]))
			if i > 0:
				astar.connect_points(node_id(i, j, 0), node_id(i - 1, j, 1)); astar.connect_points(node_id(i, j, 2), node_id(i - 1, j, 3))
			if j > 0:
				astar.connect_points(node_id(i, j, 0), node_id(i, j - 1, 2)); astar.connect_points(node_id(i, j, 1), node_id(i, j - 1, 3))

func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	if a.distance_to(b) < 16.0: return PackedVector3Array([b])
	var p := astar.get_point_path(astar.get_closest_point(a), astar.get_closest_point(b))
	if p.size() > 1 and p[1].distance_to(a) < p[1].distance_to(p[0]): p.remove_at(0)
	p.append(b)
	return p

func random_walk(pos: Vector3, prev: int) -> Array:
	var id := astar.get_closest_point(pos)
	var c := astar.get_point_connections(id)
	var o: Array = []
	for x in c: if x != prev: o.append(x)
	var n: int = o[randi() % o.size()] if not o.is_empty() else id
	var jit := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
	return [n, astar.get_point_position(n) + jit, id]

# ------------------------------------------------------------------ instanced foliage
func _forest() -> void:
	for k in 2300:
		var x := rng.randf_range(-Data.HX - 95, Data.HX + 24)
		var z := rng.randf_range(-Data.HZ - 95, Data.HZ + 95)
		if x > -Data.HX - 9 and x < Data.HX + 9 and z > -Data.HZ - 9 and z < Data.HZ + 9: continue
		if x > 0 and z > Data.HZ - 5: continue
		if x > Data.HX and z > -20: continue
		pines.append(Vector3(x, 0, z))

func _multi() -> void:
	# keep meeting points, doors and paths clear of trunks
	var keep: Array = []
	for d in meet: keep.append_array(meet[d])
	pines = pines.filter(func(p): return not keep.any(func(k): return k.distance_to(p) < 5.0))
	bushes = bushes.filter(func(p): return not keep.any(func(k): return k.distance_to(p) < 2.5))
	# Bucket trees into 6x4 cells so the frustum can throw most of them away.
	for set_ in [[pines, "pine", 0.75, 1.5, 230.0], [bushes, "bush", 0.7, 1.1, 90.0]]:
		var cells := {}
		for p in set_[0]:
			var k := Vector2i(int(floor(p.x / 80.0)), int(floor(p.z / 80.0)))
			if not cells.has(k): cells[k] = []
			cells[k].append(p)
		for k in cells:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Props.get_mesh(set_[1])
			mm.instance_count = cells[k].size()
			var i := 0
			for p in cells[k]:
				var s := rng.randf_range(set_[2], set_[3])
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), p))
				i += 1
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.visibility_range_end = set_[4]
			add_child(mi)
	var tb := _body()
	for p in pines:
		if absf(p.x) < Data.HX + 26 and absf(p.z) < Data.HZ + 26:
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = 0.28; cy.height = 4.0
			cs.shape = cy
			cs.position = p + Vector3(0, 2, 0)
			tb.add_child(cs)
	# warm light puddles under every street lamp (additive, faded in at night)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = Vector2(13, 13)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/lamp.gdshader")
	q.material = sm
	mm.mesh = q
	mm.instance_count = lamps.size()
	for i in lamps.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(lamps[i].x, 0.034, lamps[i].z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var hm := MultiMesh.new()
	hm.transform_format = MultiMesh.TRANSFORM_3D
	var hq := QuadMesh.new()
	hq.size = Vector2(2.6, 2.6)
	var h2 := ShaderMaterial.new()
	h2.shader = load("res://shaders/halo.gdshader")
	hq.material = h2
	hm.mesh = hq
	hm.instance_count = lamps.size()
	for i in lamps.size(): hm.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i]))
	var hi := MultiMeshInstance3D.new()
	hi.multimesh = hm
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hi)
