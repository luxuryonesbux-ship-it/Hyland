class_name Property
extends Node3D
## A walk-in safehouse: shell, door, bed, storage shelf, wage briefcase and N station slots.

var pid := ""
var def: Dictionary
var f := 1.0
var c := Vector3.ZERO
var slot_pos: Array[Vector3] = []
var nodes: Array = []
var door: Node3D
var light: OmniLight3D
var sx := 0.0
var sz := 0.0
var trash_n: Array = []
var _dirty := true
var marks: Array = []

func build(id: String, city: City) -> void:
	pid = id
	def = Data.PROPS[id]
	f = Data.lot_face(def.lot)
	sx = def.size[0]
	sz = def.size[1]
	c = Data.lot_center(def.lot) + Vector3(0, 0, -f * 1.5)
	if def.has("at"): c = def.at; f = 1.0
	if id == "motel": c += Vector3(0.0, 0, 0)
	var m := MeshKit.new()
	var body := city._body()
	var h := 3.2 if id in ["motel", "sweat", "bungalow", "storage", "office"] else 4.6
	var wc: Color = {"motel": Color("c9b28a"), "sweat": Color("8a5a44"), "bungalow": Color("c9d6da"), "barn": Color("a83c32"), "ware": Color("7a8a92"), "storage": Color("c98a2e"), "office": Color("6f7268"), "manor": Color("e6dcc8")}[id]
	var wp: float = {"motel": 11, "sweat": 1, "bungalow": 2, "barn": 9, "ware": 10, "storage": 10, "office": 1, "manor": 11}[id]
	var ic: Color = {"motel": Color("cbbf9c"), "sweat": Color("a8a498"), "bungalow": Color("e0d9c6"), "barn": Color("b58a5a"), "ware": Color("9aa3a8"), "storage": Color("b9bdb8"), "office": Color("a8a68e"), "manor": Color("d9c9a8")}[id]
	var T := 0.22
	var dw := 1.7 if id in ["motel", "sweat", "bungalow", "storage", "office", "manor"] else 3.2
	var segs := [
		[Vector3(0, h * 0.5, -f * sz * 0.5), Vector3(sx, h, T)],
		[Vector3(-sx * 0.5, h * 0.5, 0), Vector3(T, h, sz)], [Vector3(sx * 0.5, h * 0.5, 0), Vector3(T, h, sz)],
		[Vector3(-(sx + dw) * 0.25, h * 0.5, f * sz * 0.5), Vector3((sx - dw) * 0.5, h, T)], [Vector3((sx + dw) * 0.25, h * 0.5, f * sz * 0.5), Vector3((sx - dw) * 0.5, h, T)],
		[Vector3(0, h * 0.5 + 1.25, f * sz * 0.5), Vector3(dw, h - 2.5, T)],
	]
	for s in segs:
		m.pat = wp
		var out: Vector3 = s[0]
		m.box(c + out, s[1], wc)
		city.col_box(c + out, s[1], 0, body)
		# inner skin
		m.pat = 11
		var inn: Vector3 = s[1] - Vector3(0.02, 0.0, 0.02)
		var push := Vector3(-signf(out.x) if s[1].x < 1.0 else 0.0, 0, -signf(out.z) if s[1].z < 1.0 else 0.0)
		m.box(c + out + push * 0.02, inn, ic)
	m.pat = 9 if id in ["motel", "bungalow", "barn"] else 7
	m.quad(c + Vector3(-sx, 0, -sz) * 0.5 + Vector3(0, 0.034, 0), c + Vector3(sx, 0, -sz) * 0.5 + Vector3(0, 0.034, 0), c + Vector3(sx, 0, sz) * 0.5 + Vector3(0, 0.034, 0), c + Vector3(-sx, 0, sz) * 0.5 + Vector3(0, 0.034, 0), Vector3.UP, Color("9c7a54") if m.pat == 9.0 else Color("8c8a82"))
	m.pat = 0
	m.quad(c + Vector3(-sx * 0.5, h, -sz * 0.5), c + Vector3(sx * 0.5, h, -sz * 0.5), c + Vector3(sx * 0.5, h, sz * 0.5), c + Vector3(-sx * 0.5, h, sz * 0.5), Vector3.DOWN, ic.darkened(0.25))
	city.col_box(c + Vector3(0, h + 0.15, 0), Vector3(sx + 0.4, 0.3, sz + 0.4), 0, body)
	if id in ["ware", "sweat", "storage", "office"]:
		m.box(c + Vector3(0, h + 0.26, 0), Vector3(sx + 0.5, 0.4, sz + 0.5), wc.darkened(0.3), true)
		if id != "office": m.rbox(c + Vector3(2, h + 0.9, 1), Vector3(1.8, 1.0, 1.4), 0.06, Color("b9bdc0"))
	else:
		m.pat = 6
		m.prism(c + Vector3(0, h + 0.05, 0), sx + 1.0, sz + 1.0, 1.4 if id == "motel" else (5.0 if id == "barn" else (0.5 if id == "manor" else 2.6)), Color("4a4744") if id != "barn" else Color("5a5f66"), sx >= sz, wc)
		m.pat = 0
		m.box(c + Vector3(0, h + 0.04, 0), Vector3(sx + 1.05, 0.12, sz + 1.05), Color("d9d6cc"), true)
	if id == "manor":      # upper floor, portico, chimneys and the goose
		var up := c + Vector3(0, h + 0.1, -f * 1.4)
		m.pat = wp
		m.box(up + Vector3(0, 2.0, 0), Vector3(sx * 0.78, 4.0, sz * 0.66), wc)
		m.pat = 6
		m.prism(up + Vector3(0, 4.0, 0), sx * 0.78 + 1.2, sz * 0.66 + 1.2, 3.4, Color("3f4a52"), true, wc)
		m.pat = 1
		for s in [-1.0, 1.0]: m.box(up + Vector3(s * sx * 0.27, 6.4, 0), Vector3(1.2, 5.0, 1.2), Color("96503a"))
		m.pat = 0
		m.box(up + Vector3(0, 4.0, 0), Vector3(sx * 0.78 + 1.25, 0.2, sz * 0.66 + 1.25), Color("f2ead8"), true)
		for k in 5:
			for s in [-1.0, 1.0]: city._win(m, up + Vector3((k - 2) * sx * 0.145, 2.1, s * sz * 0.33), Vector3.RIGHT, Vector3(0, 0, s), 1.3, 1.9)
		var pf := c + Vector3(0, 0, f * (sz * 0.5 + 1.9))
		for x in [-4.2, -1.6, 1.6, 4.2]:
			m.lathe(pf + Vector3(x, 0, 0), pf + Vector3(x, 5.0, 0), [[0.0, 0], [0.42, 0.001], [0.42, 0.04], [0.30, 0.07], [0.26, 0.93], [0.42, 0.96], [0.42, 1.0], [0.0, 1.0]], Color("f4eee0"), 14)
			city.col_box(pf + Vector3(x, 2.5, 0), Vector3(0.6, 5, 0.6), 0, body)
		m.box(pf + Vector3(0, 5.2, -f * 0.7), Vector3(10.4, 0.5, 3.4), Color("f4eee0"), true)
		m.prism(pf + Vector3(0, 5.45, -f * 0.7), 10.6, 3.6, 1.7, Color("f4eee0"), false, Color("e6dcc8"))
		m.pat = 7
		m.box(pf + Vector3(0, 0.05, -f * 0.6), Vector3(10.2, 0.1, 3.2), Color("cfc6b2"))
		m.pat = 0
		for s in [-1.0, 1.0]:      # stone geese guard the path
			var g := pf + Vector3(s * 6.4, 0, f * 1.6)
			m.rbox(g + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), 0.06, Color("a9a69d"))
			m.ball(g + Vector3(0, 1.32, 0), Vector3(0.34, 0.32, 0.52), Color("d9d6cc"), 14, 9)
			m.capsule(g + Vector3(0, 1.42, f * 0.36), g + Vector3(0, 2.12, f * 0.46), 0.11, 0.08, Color("d9d6cc"), 10, 4)
			m.ball(g + Vector3(0, 2.2, f * 0.52), Vector3(0.12, 0.11, 0.15), Color("d9d6cc"), 10, 7)
			m.cyl(g + Vector3(0, 2.18, f * 0.62), g + Vector3(0, 2.15, f * 0.84), 0.05, 0.015, Color("b08d2e"), 7)
			city.col_box(g + Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 1.0), 0, body)
	var wn := maxi(1, int(sx / 5.0))
	for k in wn:
		var x := (k + 0.5 - wn * 0.5) * (sx / wn)
		city._win(m, c + Vector3(x, 1.8, -f * (sz * 0.5 + T * 0.5)), Vector3.RIGHT, Vector3(0, 0, -f), 1.2, 1.2)
		city._win(m, c + Vector3(x, 1.8, -f * (sz * 0.5 - T * 0.5 - 0.03)), Vector3.RIGHT, Vector3(0, 0, f), 1.2, 1.2)
	for s in [-1.0, 1.0]:
		if sx > 9: city._win(m, c + Vector3(s * (sx + dw) * 0.25, 1.8, f * (sz * 0.5 + T * 0.5)), Vector3.RIGHT, Vector3(0, 0, f), 1.4, 1.2)
	MeshKit.inst(m.mesh(MeshKit.world_mat()), self)
	# door
	door = Node3D.new()
	door.position = c + Vector3(0, 0, f * sz * 0.5)
	add_child(door)
	var dm := MeshKit.new()
	dm.rbox(Vector3(0, 1.25, 0), Vector3(dw, 2.5, 0.12), 0.03, Color("3f6f8a") if id != "barn" else Color("e6e2d6"))
	dm.ball(Vector3(dw * 0.36, 1.1, f * 0.1), Vector3(0.06, 0.06, 0.06), Color("ffd24a"), 7, 4)
	MeshKit.inst(dm.mesh(), door)
	var db := StaticBody3D.new()
	db.collision_layer = 1
	var dcs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(dw, 2.5, 0.2)
	dcs.shape = bx
	dcs.position.y = 1.25
	db.add_child(dcs)
	door.add_child(db)
	light = OmniLight3D.new()
	light.position = c + Vector3(0, h - 0.4, 0)
	light.omni_range = maxf(sx, sz) * 1.1
	light.light_energy = 2.9 * maxf(1.0, sx / 9.0)
	light.light_color = Color("ffe2b8")
	light.omni_attenuation = 0.8
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 8.0
	add_child(light)
	# furniture
	var fr := f * (sz * 0.5)
	bed_pos = c + Vector3(-sx * 0.5 + 1.35, 0, fr - f * 0.85)
	var bed := MeshKit.inst(Props.get_mesh("bedm", Color("a8453a") if id == "motel" else Color("4a7fa8")), self, bed_pos)
	bed.rotation.y = PI * 0.5
	city.col_box(bed_pos + Vector3(0, 0.3, 0), Vector3(2.0, 0.6, 1.1), 0, body)
	shelf_pos = c + Vector3(sx * 0.5 - 1.15, 0, fr - f * 0.5)
	var sh := MeshKit.inst(Props.get_mesh("shelf"), self, shelf_pos)
	sh.rotation.y = 0.0 if f < 0 else PI
	city.col_box(shelf_pos + Vector3(0, 1, 0), Vector3(1.7, 2, 0.6), 0, body)
	case_pos = c + Vector3(-sx * 0.5 + 0.4, 0, fr - f * 2.0)
	if def.staff > 0: MeshKit.inst(Props.get_mesh("case"), self, case_pos)
	# slots
	var N: int = def.slots
	var R := maxi(1, int((sz - 3.4) / 2.5) + 1)
	var C := int(ceil(float(N) / R))
	var gx := minf(2.6, (sx - 2.6) / maxf(1.0, C - 1.0))
	for k in N:
		var col := k % C
		var row := k / C
		slot_pos.append(c + Vector3((col - (C - 1) * 0.5) * gx, 0, -f * (sz * 0.5 - 1.0 - row * 2.5)))
		nodes.append(null)
		var mk := MeshInstance3D.new()
		mk.mesh = Props.get_mesh("gum", Color("8fd0ff"))
		mk.scale = Vector3(6.5, 0.6, 14)
		mk.position = slot_pos[k] + Vector3(0, 0.03, 0)
		mk.material_override = MeshKit.glow(Color("8fd0ff"), 1.0, 0.35)
		mk.visible = false
		add_child(mk)
		marks.append(mk)
	Game.prop_changed.connect(func(p): if p == pid: _dirty = true)

var bed_pos := Vector3.ZERO
var shelf_pos := Vector3.ZERO
var case_pos := Vector3.ZERO

func inside(p: Vector3) -> bool:
	return absf(p.x - c.x) < sx * 0.5 and absf(p.z - c.z) < sz * 0.5 and absf(p.y - c.y) < 6.0

func state() -> Dictionary: return Game.S.props[pid]

func refresh_owner() -> void:
	var own: bool = state().own
	door.get_child(1).collision_layer = 0 if own else 1
	if own:
		door.get_child(0).position = Vector3(-0.85, 0, -f * 0.85)
		door.get_child(0).rotation.y = PI * 0.5
	else:
		door.get_child(0).position = Vector3.ZERO
		door.get_child(0).rotation.y = 0
	_dirty = true

func _process(_d: float) -> void:
	if Game.player == null: return
	var dist: float = Game.player.global_position.distance_to(c)
	light.visible = dist < 45.0
	if dist < 40.0:
		var h = Game.held()
		var show: bool = h != null and Data.kind(h.id) == "station" and state().own
		for i in marks.size(): marks[i].visible = show and state().slots[i] == null
	if _dirty and dist < 70.0:
		_dirty = false
		_rebuild()

func _rebuild() -> void:
	var s: Array = state().slots
	for i in s.size():
		var want: String = s[i].t if s[i] != null else ""
		var n = nodes[i]
		if n != null and n.get_meta("t") != want:
			n.queue_free(); nodes[i] = null; n = null
		if want == "": continue
		var def_: Dictionary = Data.STATIONS[want]
		if n == null:
			n = Node3D.new()
			n.set_meta("t", want)
			n.position = slot_pos[i]
			n.rotation.y = 0.0 if f > 0 else PI
			add_child(n)
			MeshKit.inst(Props.get_mesh(def_.get("mesh", def_.k), def_.c), n)
			if def_.k in ["pot", "mush"]:
				var soil := MeshKit.new()
				if def_.k == "pot": soil.cyl(Vector3(0, 0.36, 0), Vector3(0, 0.385, 0), 0.335, 0.335, Color.WHITE, 12)
				else: soil.box(Vector3(0, 0.43, 0), Vector3(1.10, 0.02, 0.70), Color.WHITE)
				var sm := MeshKit.inst(soil.mesh(), n)
				sm.name = "soil"
				var pl := MeshInstance3D.new()
				pl.name = "plant"
				pl.position.y = 0.38 if def_.k == "pot" else 0.44
				n.add_child(pl)
			if def_.k == "light":
				var o := MeshKit.new()
				o.cyl(Vector3(0, 1.87, 0), Vector3(0, 0.1, 0), 0.3, 1.0, Color.WHITE, 10, false)
				MeshKit.inst(o.mesh(), n, Vector3.ZERO, false).material_override = MeshKit.glow(def_.c, 0.7, 0.07)
			nodes[i] = n
		if def_.k in ["pot", "mush"]:
			var st: Dictionary = s[i]
			var soil_n: MeshInstance3D = n.get_node("soil")
			soil_n.visible = st.soil > 0
			soil_n.material_override = _soil_mat(st.get("water", 1.0))
			var pn: MeshInstance3D = n.get_node("plant")
			pn.visible = st.seed != ""
			if st.seed != "":
				pn.mesh = Props.plant(st.seed, st.grow)
				pn.scale = Vector3.ONE * (0.85 + 0.25 * st.grow)
	for t in trash_n: t.queue_free()
	trash_n.clear()
	for k in mini(8, int(ceil(state().trash / 5.0))):
		var p := c + Vector3(sin(k * 2.3 + 1.0) * sx * 0.38, 0.03, f * (sz * 0.5 - 1.6 - absf(sin(k * 1.7)) * sz * 0.55))
		trash_n.append(MeshKit.inst(Props.get_mesh("trashpile"), self, p, false))

static var _sm := {}
static func _soil_mat(w: float) -> StandardMaterial3D:
	var k := int(w * 4.0)
	if not _sm.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("9a7350").lerp(Color("35200f"), k / 4.0)
		m.roughness = 0.9 - k * 0.12
		_sm[k] = m
	return _sm[k]
