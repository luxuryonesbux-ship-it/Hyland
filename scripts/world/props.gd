class_name Props
extends RefCounted
## Cached procedural meshes for items, weapons, stations, vehicles and street furniture.

static var _c := {}
const W := Color("eef0ee")
const DK := Color("23262b")
const WOOD := Color("a3784a")
const STEEL := Color("9aa3ab")
const LEAF := Color("4f9a3a")

static func get_mesh(id: String, col := Color.WHITE) -> ArrayMesh:
	if Models.has_model(id): return Models.get_model(id, [col] if id != "gold1911" else [])
	var k := id + col.to_html(false)
	if not _c.has(k): _c[k] = _make(id, col)
	return _c[k]

static func item_mesh(it) -> ArrayMesh:
	if it.id == "prod":
		var col: Color = Game.strain_color(it.s)
		return Models.get_model({"": "bud", "bag": "bag", "jar": "jar", "brick": "brick"}[it.pk], [col, Color("4cc4ff")])
	var d := Data.info(it.id)
	match Data.kind(it.id):
		"weapon": return get_mesh(it.id)
		"board": return get_mesh("board", d.c)
		"station": return get_mesh(d.get("mesh", d.k), d.c)
	return get_mesh(d.get("i", "box"), d.c)

static func _leafy(m: MeshKit, at: Vector3, r: float, col: Color, cnt := 7, up := 0.5) -> void:
	for i in cnt:
		var a := TAU * i / cnt + at.y * 3.0
		var stem := Vector3(cos(a), up, sin(a)).normalized()
		var hub := at + stem * r * 0.42
		m.cyl(at, hub, 0.004, 0.003, col.darkened(0.2), 4, false)
		var right := stem.cross(Vector3.UP).normalized()
		for l in 5:     # leaflets fan out from the hub
			var fa := (l - 2) * 0.52
			var d := (stem * cos(fa) + right * sin(fa)).normalized()
			var s := d.cross(Vector3.UP).normalized()
			var ln := r * (0.62 - 0.10 * absf(l - 2.0))
			var c := col.lerp(Color("8fd05a"), 0.10 * (2 - absf(l - 2.0)))
			var prev: Array = []
			for k in 5:
				var t := k / 4.0
				var w := ln * 0.16 * sin(PI * minf(1.0, t * 0.86 + 0.14)) * (1.0 if k % 2 == 0 else 1.18)
				var o := hub + d * ln * t + Vector3.DOWN * ln * 0.42 * t * t
				var cur := [o, o + s * w + Vector3.UP * w * 0.45, o - s * w + Vector3.UP * w * 0.45]
				if not prev.is_empty():
					var nl := (Vector3.UP - s * 0.5 + d * t * 0.5).normalized()
					var nr := (Vector3.UP + s * 0.5 + d * t * 0.5).normalized()
					m.quad(prev[0], cur[0], cur[1], prev[1], nl, c)
					m.quad(prev[0], cur[0], cur[2], prev[2], nr, c.darkened(0.06))
					m.quad(prev[0], cur[0], cur[1], prev[1], -nl, c.darkened(0.3))
					m.quad(prev[0], cur[0], cur[2], prev[2], -nr, c.darkened(0.3))
				prev = cur

static func _make(id: String, col: Color) -> ArrayMesh:
	var m := MeshKit.new()
	var mat: Material = null
	match id:
		"pine":
			m.cyl(Vector3.ZERO, Vector3(0, 6.2, 0), 0.2, 0.03, Color("4f3a28"), 6, false)
			for t in 8:
				var f := t / 7.0
				var y := 0.75 + f * 5.1
				var r := lerpf(1.95, 0.42, pow(f, 0.85))
				var g := Color("23452a").lerp(Color("47793c"), f)
				var sg := 11
				for i in sg:   # overlapping drooping boughs, lighter at the tips
					var a0 := TAU * (i + t * 0.37) / sg
					var am := a0 + TAU * 0.5 / sg
					var a1 := a0 + TAU / sg
					var rr := r * (0.84 + 0.30 * absf(sin(i * 4.7 + t * 2.3)))
					var top := Vector3(0, y + 1.15 - f * 0.25, 0)
					var p0 := Vector3(cos(a0) * rr * 0.66, y + 0.30, sin(a0) * rr * 0.66)
					var p1 := Vector3(cos(a1) * rr * 0.66, y + 0.30, sin(a1) * rr * 0.66)
					var pm := Vector3(cos(am) * rr, y - 0.18 * (1.0 - f * 0.5), sin(am) * rr)
					var tip := g.lightened(0.16)
					var v0 := m.v.size()
					for q in [[top, 0.0, g.darkened(0.35)], [p0, -0.3, g], [pm, 0.0, tip], [p1, 0.3, g.darkened(0.06)]]:
						var an: float = am + q[1]
						m._vert(q[0], Vector3(cos(an), 0.8, sin(an)), q[2])
					m.idx.append_array([v0, v0 + 1, v0 + 2, v0, v0 + 2, v0 + 3])
					m.tri(p0, pm, p1, g.darkened(0.55), Vector3.DOWN)
		"bush":
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			for b in [[Vector3(0, 0.42, 0), Vector3(0.72, 0.50, 0.62), 150], [Vector3(0.42, 0.33, 0.18), Vector3(0.44, 0.36, 0.44), 70], [Vector3(-0.40, 0.30, -0.12), Vector3(0.40, 0.32, 0.42), 60]]:
				m.ball(b[0], b[1] * 0.84, Color("22381c"), 8, 5)
				for i in b[2]:
					var y := rng.randf_range(-0.55, 1.0)
					var a := rng.randf() * TAU
					var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
					var o: Vector3 = b[0] + d * b[1] * rng.randf_range(0.86, 1.04)
					var side := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1))).normalized()
					var up := (side.cross(d) + d * 0.55).normalized()
					var s := rng.randf_range(0.075, 0.125)
					var col2 := Color("37592b").lerp(Color("5f8440"), clampf(0.45 + d.y * 0.4 + rng.randf_range(-0.2, 0.2), 0.0, 1.0))
					var v0 := m.v.size()
					for q in [[o - up * s, col2.darkened(0.35)], [o + side * s * 0.5, col2], [o + up * s, col2.lightened(0.10)], [o - side * s * 0.5, col2]]: m._vert(q[0], (d + Vector3.UP * 0.35).normalized(), q[1])
					m.idx.append_array([v0, v0 + 1, v0 + 2, v0, v0 + 2, v0 + 3, v0, v0 + 2, v0 + 1, v0, v0 + 3, v0 + 2])
		"lamp":
			m.cyl(Vector3.ZERO, Vector3(0, 5.2, 0), 0.09, 0.06, Color("4b4f55"), 6)
			m.cyl(Vector3(0, 5.1, 0), Vector3(1.3, 5.5, 0), 0.05, 0.05, Color("4b4f55"), 5)
			m.rbox(Vector3(1.45, 5.48, 0), Vector3(0.7, 0.14, 0.3), 0.05, Color("3a3d42"))
			m.box(Vector3(1.45, 5.4, 0), Vector3(0.5, 0.04, 0.22), Color("fff0c4"), true)
		"pole":
			m.cyl(Vector3.ZERO, Vector3(0, 8, 0), 0.14, 0.1, Color("5b4230"), 6)
			m.box(Vector3(0, 7.4, 0), Vector3(2.0, 0.12, 0.12), Color("5b4230"), true)
		"dumpster":
			m.rbox(Vector3(0, 0.7, 0), Vector3(2.2, 1.2, 1.2), 0.08, Color("2f6b45"))
			m.rbox(Vector3(0, 1.36, 0.05), Vector3(2.26, 0.12, 1.26), 0.05, Color("262a2e"))
		"bin":
			m.lathe(Vector3.ZERO, Vector3(0, 0.95, 0), [[0.0, 0], [0.26, 0.001], [0.32, 1.0], [0.0, 1.05]], Color("3d5a4a"), 9)
		"bench":
			for z in [-0.12, 0.12]: m.rbox(Vector3(0, 0.45, z), Vector3(1.7, 0.06, 0.2), 0.02, WOOD)
			m.rbox(Vector3(0, 0.78, -0.26), Vector3(1.7, 0.2, 0.06), 0.02, WOOD)
			for x in [-0.7, 0.7]: m.box(Vector3(x, 0.22, 0), Vector3(0.08, 0.44, 0.44), DK)
		"atm":
			m.rbox(Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.6), 0.06, Color("2f5fa8"))
			m.rbox(Vector3(0, 1.25, 0.3), Vector3(0.52, 0.4, 0.06), 0.02, Color("9fe0ff"))
			m.rbox(Vector3(0, 0.85, 0.32), Vector3(0.4, 0.22, 0.1), 0.02, STEEL)
			m.box(Vector3(0, 1.68, 0.31), Vector3(0.6, 0.14, 0.02), Color("ffd24a"))
		"vend":
			m.rbox(Vector3(0, 0.95, 0), Vector3(0.95, 1.9, 0.75), 0.05, col)
			m.rbox(Vector3(-0.12, 1.15, 0.36), Vector3(0.56, 1.1, 0.06), 0.02, Color("1d2430"))
			for y in 4:
				for x in 3: m.cyl(Vector3(-0.3 + x * 0.17, 0.72 + y * 0.26, 0.4), Vector3(-0.3 + x * 0.17, 0.9 + y * 0.26, 0.4), 0.05, 0.05, [Color("ff6f91"), Color("6fbf4b"), Color("ffd24a"), Color("4cc4ff")][(x + y) % 4], 6)
			m.rbox(Vector3(-0.05, 0.35, 0.37), Vector3(0.6, 0.2, 0.05), 0.02, DK)
		"recycle":
			m.rbox(Vector3(0, 0.9, 0), Vector3(1.2, 1.8, 0.9), 0.08, Color("3f9e4d"))
			m.ball(Vector3(0, 1.2, 0.45), Vector3(0.28, 0.28, 0.06), DK, 12, 4)
			m.rbox(Vector3(0, 0.55, 0.46), Vector3(0.7, 0.24, 0.05), 0.02, W)
		"cone": m.cyl(Vector3.ZERO, Vector3(0, 0.7, 0), 0.22, 0.04, Color("ff7a2a"), 8); m.box(Vector3(0, 0.03, 0), Vector3(0.5, 0.06, 0.5), Color("ff7a2a"))
		"barrier":
			m.box(Vector3(0, 0.8, 0), Vector3(2.4, 0.3, 0.08), W, true)
			for i in 4: m.box(Vector3(-0.9 + i * 0.6, 0.8, 0), Vector3(0.28, 0.31, 0.1), Color("e2342b"), true)
			for x in [-0.9, 0.9]: m.box(Vector3(x, 0.4, 0), Vector3(0.08, 0.8, 0.5), STEEL)
		"litter":
			m.cyl(Vector3(-0.09, 0.05, 0), Vector3(0.09, 0.05, 0.03), 0.05, 0.05, Color("d6322f"), 6)
		"litter2":
			m.box(Vector3(0, 0.05, 0), Vector3(0.22, 0.1, 0.16), Color("d9c9a4")); m.box(Vector3(0.05, 0.11, 0), Vector3(0.1, 0.03, 0.1), Color("c0522d"))
		"trashpile":
			m.ball(Vector3(0, 0.2, 0), Vector3(0.36, 0.26, 0.32), Color("30343a"), 8, 5)
			m.ball(Vector3(0.3, 0.14, 0.14), Vector3(0.2, 0.16, 0.2), Color("3d4249"), 7, 4)
			m.box(Vector3(-0.28, 0.07, 0.2), Vector3(0.2, 0.14, 0.16), Color("d9c9a4"))
		"crate": m.rbox(Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.5), 0.02, Color("c79a5e")); m.box(Vector3(0, 0.5, 0), Vector3(0.12, 0.02, 0.51), Color("e8d9b0"))
		# --- items
		"bud":
			for i in 5: m.ball(Vector3(sin(i * 2.4) * 0.03, 0.02 + i * 0.022, cos(i * 2.4) * 0.03), Vector3(0.045, 0.04, 0.045), col.lightened(0.05 * i), 7, 4)
		"bag":
			m.rbox(Vector3(0, 0.07, 0), Vector3(0.13, 0.15, 0.035), 0.017, Color("e6eef2").lerp(col, 0.2))
			m.ball(Vector3(0, 0.05, 0.004), Vector3(0.05, 0.045, 0.024), col, 8, 5)
			m.box(Vector3(0, 0.138, 0), Vector3(0.13, 0.014, 0.038), Color("4cc4ff"))
		"jar":
			m.lathe(Vector3.ZERO, Vector3(0, 0.15, 0), [[0.0, 0], [0.06, 0.001], [0.062, 0.85], [0.045, 1.0]], col.lerp(Color("cfe6f2"), 0.25), 10)
			m.cyl(Vector3(0, 0.148, 0), Vector3(0, 0.18, 0), 0.055, 0.055, Color("e8a13a"), 10)
		"brick": m.rbox(Vector3(0, 0.06, 0), Vector3(0.24, 0.1, 0.14), 0.02, col); m.box(Vector3(0, 0.06, 0), Vector3(0.05, 0.104, 0.144), Color("e8d9b0"), true)
		"can":
			m.cyl(Vector3.ZERO, Vector3(0, 0.14, 0), 0.036, 0.036, col, 10); m.cyl(Vector3(0, 0.05, 0), Vector3(0, 0.09, 0), 0.0365, 0.0365, W, 10, false)
		"banana":
			for i in 5: m.capsule(Vector3(-0.08 + i * 0.032, 0.05 + pow(i - 2.5, 2) * 0.008, 0), Vector3(-0.048 + i * 0.032, 0.05 + pow(i - 1.5, 2) * 0.008, 0), 0.022, 0.022, col, 7, 2)
		"donut": m.torus(Vector3(0, 0.03, 0), Vector3.UP, 0.05, 0.03, Color("c98a4a")); m.torus(Vector3(0, 0.04, 0), Vector3.UP, 0.05, 0.027, col)
		"bottle": m.lathe(Vector3.ZERO, Vector3(0, 0.2, 0), [[0.0, 0], [0.045, 0.001], [0.045, 0.6], [0.018, 0.78], [0.018, 0.86]], col, 10); m.cyl(Vector3(0, 0.17, 0), Vector3(0, 0.2, 0), 0.024, 0.024, W, 8); m.cyl(Vector3(0, 0.04, 0), Vector3(0, 0.09, 0), 0.046, 0.046, W, 10, false)
		"jug":
			m.rbox(Vector3(0, 0.1, 0), Vector3(0.14, 0.2, 0.09), 0.03, col); m.cyl(Vector3(-0.035, 0.19, 0), Vector3(-0.035, 0.235, 0), 0.022, 0.022, DK, 8); m.torus(Vector3(0.045, 0.19, 0), Vector3.FORWARD, 0.032, 0.01, col.darkened(0.15), 10, 5)
		"chili": m.capsule(Vector3(-0.07, 0.03, 0), Vector3(0.05, 0.04, 0), 0.008, 0.026, col, 8, 2); m.cyl(Vector3(0.06, 0.045, 0), Vector3(0.1, 0.07, 0), 0.01, 0.006, LEAF, 5)
		"battery": m.cyl(Vector3.ZERO, Vector3(0, 0.12, 0), 0.034, 0.034, DK, 10); m.cyl(Vector3(0, 0.08, 0), Vector3(0, 0.121, 0), 0.035, 0.035, col, 10); m.cyl(Vector3(0, 0.12, 0), Vector3(0, 0.135, 0), 0.012, 0.012, STEEL, 6)
		"stick": m.capsule(Vector3(-0.08, 0.03, 0), Vector3(0.08, 0.05, 0), 0.016, 0.016, col, 8, 2)
		"bean": m.ball(Vector3(0, 0.05, 0), Vector3(0.07, 0.045, 0.045), col, 10, 6); m.ball(Vector3(0.04, 0.075, 0), Vector3(0.03, 0.02, 0.03), col.lightened(0.3), 6, 4)
		"gum": m.rbox(Vector3(0, 0.02, 0), Vector3(0.16, 0.025, 0.06), 0.008, col)
		"cable": m.torus(Vector3(0, 0.03, 0), Vector3.UP, 0.07, 0.014, col); m.torus(Vector3(0, 0.055, 0), Vector3.UP, 0.06, 0.014, DK)
		"tank": m.capsule(Vector3(0, 0.05, 0), Vector3(0, 0.15, 0), 0.045, 0.045, col, 10); m.cyl(Vector3(0, 0.19, 0), Vector3(0, 0.22, 0), 0.015, 0.015, STEEL, 6)
		"meat": m.ball(Vector3(0, 0.04, 0), Vector3(0.09, 0.035, 0.06), col, 10, 5); m.ball(Vector3(0.02, 0.05, 0), Vector3(0.03, 0.03, 0.025), W, 7, 4)
		"seed": m.rbox(Vector3(0, 0.06, 0), Vector3(0.09, 0.12, 0.02), 0.008, Color("e8d9b0")); m.ball(Vector3(0, 0.06, 0.012), Vector3(0.026, 0.034, 0.008), col, 8, 4)
		"leaf": _leafy(m, Vector3(0, 0.02, 0), 0.12, col, 6)
		"sack": m.rbox(Vector3(0, 0.12, 0), Vector3(0.2, 0.24, 0.12), 0.05, col); m.box(Vector3(0, 0.12, 0.061), Vector3(0.12, 0.09, 0.004), W)
		"ammo": m.rbox(Vector3(0, 0.04, 0), Vector3(0.14, 0.08, 0.09), 0.01, col); m.box(Vector3(0, 0.04, 0.046), Vector3(0.1, 0.04, 0.003), DK)
		"tool": m.cyl(Vector3(0, 0, 0), Vector3(0, 0.7, 0), 0.012, 0.012, col, 6); m.box(Vector3(0, 0.72, 0), Vector3(0.1, 0.05, 0.03), DK, true); m.box(Vector3(0.04, 0.78, 0), Vector3(0.02, 0.1, 0.03), DK, true); m.box(Vector3(-0.04, 0.78, 0), Vector3(0.02, 0.1, 0.03), DK, true)
		"med": m.rbox(Vector3(0, 0.05, 0), Vector3(0.16, 0.1, 0.1), 0.02, W); m.box(Vector3(0, 0.05, 0.051), Vector3(0.06, 0.02, 0.003), Color("e2342b")); m.box(Vector3(0, 0.05, 0.051), Vector3(0.02, 0.06, 0.004), Color("e2342b"))
		"box": m.rbox(Vector3(0, 0.08, 0), Vector3(0.16, 0.16, 0.16), 0.02, col)
		"board":
			m.rbox(Vector3(0, 0.12, 0), Vector3(0.24, 0.025, 0.62), 0.012, col)
			for s in [-1.0, 1.0]:
				var o := m.xf
				m.xf = Transform3D(Basis(Vector3.RIGHT, -s * 0.38), Vector3(0, 0.145, s * 0.37))
				m.rbox(Vector3.ZERO, Vector3(0.23, 0.024, 0.18), 0.012, col.darkened(0.1))
				m.xf = o
				for x in [-0.09, 0.09]: m.cyl(Vector3(x - 0.02, 0.04, s * 0.24), Vector3(x + 0.02, 0.04, s * 0.24), 0.04, 0.04, W, 8)
				m.box(Vector3(0, 0.075, s * 0.24), Vector3(0.18, 0.04, 0.04), STEEL, true)
		# --- weapons: grip at origin, barrel toward -Z
		"bat": m.lathe(Vector3(0, -0.08, 0), Vector3(0, 0.78, 0), [[0.0, 0], [0.03, 0.001], [0.018, 0.04], [0.017, 0.4], [0.037, 0.8], [0.034, 0.97], [0.0, 1.0]], Color("c89a5a"), 9); m.cyl(Vector3(0, -0.05, 0), Vector3(0, 0.18, 0), 0.02, 0.02, DK, 8, false)
		"pan": m.capsule(Vector3(0, -0.06, 0), Vector3(0, 0.26, 0), 0.018, 0.015, DK, 7, 2); m.lathe(Vector3(0, 0.42, -0.02), Vector3(0, 0.42, 0.04), [[0.0, 0], [0.13, 0.001], [0.17, 1.0], [0.15, 1.0], [0.12, 0.3], [0.0, 0.3]], Color("4a4e55"), 14); mat = MeshKit.shiny()
		"machete":
			m.rbox(Vector3(0, 0.02, 0), Vector3(0.035, 0.16, 0.045), 0.012, Color("3b2616"))
			m.quad(Vector3(0.006, 0.1, 0.025), Vector3(0.006, 0.1, -0.03), Vector3(0.006, 0.62, -0.06), Vector3(0.006, 0.6, 0.025), Vector3.RIGHT, STEEL.lightened(0.2))
			m.quad(Vector3(-0.006, 0.1, 0.025), Vector3(-0.006, 0.1, -0.03), Vector3(-0.006, 0.62, -0.06), Vector3(-0.006, 0.6, 0.025), Vector3.LEFT, STEEL.lightened(0.2))
			m.quad(Vector3(0.006, 0.1, -0.03), Vector3(-0.006, 0.1, -0.03), Vector3(-0.006, 0.62, -0.06), Vector3(0.006, 0.62, -0.06), Vector3.FORWARD, W); mat = MeshKit.shiny()
		"revolver":
			var g := Color("7b828a")
			m.rbox(Vector3(0, 0.075, -0.17), Vector3(0.032, 0.036, 0.22), 0.01, g); m.rbox(Vector3(0, 0.05, -0.17), Vector3(0.02, 0.02, 0.2), 0.008, g.darkened(0.2))
			m.cyl(Vector3(0, 0.062, -0.075), Vector3(0, 0.062, 0.0), 0.036, 0.036, g.darkened(0.12), 8); m.rbox(Vector3(0, 0.062, 0.0), Vector3(0.03, 0.09, 0.06), 0.01, g)
			var o := m.xf; m.xf = Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, -0.03, 0.035)); m.rbox(Vector3.ZERO, Vector3(0.036, 0.13, 0.05), 0.014, Color("6b4226")); m.xf = o
			m.box(Vector3(0, 0.12, 0.03), Vector3(0.014, 0.03, 0.02), DK, true); m.torus(Vector3(0, 0.02, -0.035), Vector3.RIGHT, 0.024, 0.005, g, 9, 4); m.box(Vector3(0, 0.1, -0.27), Vector3(0.008, 0.018, 0.02), DK, true); mat = MeshKit.shiny()
		"m1911", "gold1911":
			var g := Color("4a5058") if id == "m1911" else Color("ffc83a")
			m.rbox(Vector3(0, 0.08, -0.09), Vector3(0.034, 0.042, 0.24), 0.008, g); m.rbox(Vector3(0, 0.05, -0.07), Vector3(0.03, 0.026, 0.19), 0.006, g.darkened(0.18))
			for i in 4: m.box(Vector3(0, 0.08, 0.005 + i * 0.008), Vector3(0.036, 0.03, 0.003), g.darkened(0.4), true)
			var o := m.xf; m.xf = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.015, 0.02)); m.rbox(Vector3.ZERO, Vector3(0.034, 0.13, 0.05), 0.01, g.darkened(0.15)); m.rbox(Vector3(0, 0, 0), Vector3(0.038, 0.09, 0.036), 0.01, Color("5a3a22") if id == "m1911" else W); m.xf = o
			m.torus(Vector3(0, 0.02, -0.035), Vector3.RIGHT, 0.024, 0.005, g, 9, 4); m.box(Vector3(0, 0.106, -0.2), Vector3(0.006, 0.012, 0.012), DK, true); mat = MeshKit.shiny()
		"shotgun":
			m.cyl(Vector3(0, 0.075, 0.02), Vector3(0, 0.075, -0.62), 0.017, 0.017, Color("3b4048"), 8); m.cyl(Vector3(0, 0.043, 0.0), Vector3(0, 0.043, -0.52), 0.014, 0.014, Color("2a2d33"), 8)
			m.rbox(Vector3(0, 0.06, 0.06), Vector3(0.042, 0.075, 0.22), 0.012, Color("3b4048")); m.rbox(Vector3(0, 0.04, -0.3), Vector3(0.048, 0.046, 0.18), 0.016, Color("7a4f2c"))
			var o := m.xf; m.xf = Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 0.0, 0.3)); m.rbox(Vector3.ZERO, Vector3(0.042, 0.1, 0.32), 0.018, Color("7a4f2c")); m.xf = o
		"baton": m.cyl(Vector3(0, -0.08, 0), Vector3(0, 0.5, 0), 0.018, 0.018, DK, 8)
		"shell": m.cyl(Vector3.ZERO, Vector3(0, 0.03, 0), 0.007, 0.007, Color("e0b04a"), 6)
		"shell12": m.cyl(Vector3.ZERO, Vector3(0, 0.05, 0), 0.012, 0.012, Color("d6322f"), 7); m.cyl(Vector3(0, -0.001, 0), Vector3(0, 0.014, 0), 0.013, 0.013, Color("e0b04a"), 7)
		# --- stations (about 1.4 m footprint, front +Z)
		"pot": m.lathe(Vector3.ZERO, Vector3(0, 0.42, 0), [[0.0, 0], [0.27, 0.001], [0.36, 0.85], [0.4, 0.86], [0.4, 1.0], [0.34, 1.0], [0.33, 0.9], [0.0, 0.9]], col, 14)
		"mush": m.rbox(Vector3(0, 0.25, 0), Vector3(1.2, 0.4, 0.8), 0.04, WOOD); m.box(Vector3(0, 0.44, 0), Vector3(1.08, 0.04, 0.68), Color("4a3524"))
		"light":
			for x in [-0.45, 0.45]: m.cyl(Vector3(x, 0, 0), Vector3(x, 1.95, 0), 0.025, 0.025, DK, 6)
			m.rbox(Vector3(0, 1.95, 0), Vector3(1.1, 0.12, 0.4), 0.04, DK); m.box(Vector3(0, 1.88, 0), Vector3(0.96, 0.02, 0.3), col.lightened(0.4), true)
		"sprinkler": m.cyl(Vector3.ZERO, Vector3(0, 1.1, 0), 0.04, 0.03, col, 8); m.torus(Vector3(0, 1.1, 0), Vector3.UP, 0.2, 0.025, col); m.cyl(Vector3.ZERO, Vector3(0, 0.05, 0), 0.25, 0.25, DK, 10)
		"rack":
			for x in [-0.6, 0.6]:
				for z in [-0.25, 0.25]: m.box(Vector3(x, 0.9, z), Vector3(0.05, 1.8, 0.05), WOOD)
			for y in [0.4, 0.9, 1.4, 1.8]: m.box(Vector3(0, y, 0), Vector3(1.24, 0.04, 0.55), WOOD.lightened(0.1), true)
		"ac": m.rbox(Vector3(0, 0.8, 0), Vector3(0.7, 1.6, 0.5), 0.06, W); m.rbox(Vector3(0, 1.2, 0.24), Vector3(0.5, 0.4, 0.05), 0.02, Color("b9c2c9")); m.box(Vector3(0.2, 0.7, 0.255), Vector3(0.08, 0.04, 0.01), Color("7dff5a"))
		"mix":
			m.rbox(Vector3(0, 0.42, 0), Vector3(1.35, 0.84, 0.8), 0.04, W); m.rbox(Vector3(0, 0.86, 0), Vector3(1.45, 0.07, 0.9), 0.02, col)
			for x in [-0.32, 0.32]: m.cyl(Vector3(x, 0.88, -0.12), Vector3(x, 1.75, -0.12), 0.05, 0.05, STEEL, 9)
			m.rbox(Vector3(0, 1.78, -0.02), Vector3(0.9, 0.26, 0.5), 0.08, STEEL.darkened(0.2)); m.lathe(Vector3(0, 0.88, 0.05), Vector3(0, 1.2, 0.05), [[0.0, 0.02], [0.16, 0.021], [0.27, 0.8], [0.28, 1.0], [0.25, 1.0], [0.14, 0.15], [0.0, 0.15]], STEEL, 14)
			m.cyl(Vector3(0, 1.7, 0.05), Vector3(0, 1.1, 0.05), 0.02, 0.02, DK, 6); m.torus(Vector3(0, 1.1, 0.05), Vector3.FORWARD, 0.1, 0.015, STEEL, 10, 5)
			for x in [-0.6, -0.48]: m.rbox(Vector3(x, 1.02, 0.2), Vector3(0.1, 0.22, 0.14), 0.03, W)
		"pack":
			m.rbox(Vector3(0, 0.82, 0), Vector3(1.35, 0.07, 0.75), 0.02, col)
			for x in [-0.6, 0.6]:
				for z in [-0.3, 0.3]: m.box(Vector3(x, 0.4, z), Vector3(0.07, 0.8, 0.07), col.darkened(0.2))
			m.rbox(Vector3(0.4, 0.95, -0.1), Vector3(0.36, 0.2, 0.3), 0.03, Color("5c7a8a")); m.rbox(Vector3(-0.35, 0.9, 0), Vector3(0.4, 0.08, 0.3), 0.02, Color("e8d9b0")); m.cyl(Vector3(0.0, 0.86, 0.15), Vector3(0.0, 1.0, 0.15), 0.05, 0.05, Color("cfe6f2"), 8)
		"press":
			m.rbox(Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 0.8), 0.05, DK)
			for x in [-0.38, 0.38]: m.cyl(Vector3(x, 0.8, 0), Vector3(x, 1.7, 0), 0.05, 0.05, STEEL, 8)
			m.rbox(Vector3(0, 1.7, 0), Vector3(1.0, 0.2, 0.5), 0.05, col); m.cyl(Vector3(0, 1.6, 0), Vector3(0, 1.15, 0), 0.07, 0.07, STEEL, 8); m.rbox(Vector3(0, 1.1, 0), Vector3(0.5, 0.1, 0.4), 0.02, col)
		"chem":
			m.rbox(Vector3(0, 0.45, 0), Vector3(1.35, 0.9, 0.75), 0.04, W); m.lathe(Vector3(-0.3, 0.9, 0), Vector3(-0.3, 1.5, 0), [[0.0, 0], [0.16, 0.05], [0.24, 0.35], [0.12, 0.7], [0.06, 0.8], [0.06, 1.0]], Color("9fe0ff"), 12)
			m.lathe(Vector3(0.3, 0.9, 0), Vector3(0.3, 1.35, 0), [[0.0, 0], [0.18, 0.02], [0.05, 0.75], [0.05, 1.0]], Color("ff9bd2"), 12); m.torus(Vector3(0, 1.42, 0), Vector3.FORWARD, 0.28, 0.018, Color("cfe6f2"), 14, 5)
		"oven": m.rbox(Vector3(0, 0.7, 0), Vector3(1.0, 1.4, 0.8), 0.05, col); m.rbox(Vector3(0, 0.65, 0.4), Vector3(0.7, 0.6, 0.05), 0.02, Color("3a2414")); m.cyl(Vector3(-0.3, 1.05, 0.45), Vector3(0.3, 1.05, 0.45), 0.02, 0.02, DK, 6); m.box(Vector3(0, 1.25, 0.41), Vector3(0.3, 0.1, 0.01), Color("7dff5a"))
		"cauldron": m.lathe(Vector3(0, 0.12, 0), Vector3(0, 0.95, 0), [[0.0, 0], [0.35, 0.02], [0.52, 0.4], [0.46, 0.85], [0.52, 0.95], [0.5, 1.0], [0.42, 0.95], [0.4, 0.8], [0.0, 0.8]], col, 16); m.cyl(Vector3(0, 0.76, 0), Vector3(0, 0.79, 0), 0.41, 0.41, Color("bff0d0"), 14)
		"deco": m.box(Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.45), WOOD); m.rbox(Vector3(0, 0.8, 0), Vector3(0.75, 0.55, 0.4), 0.05, DK); m.rbox(Vector3(-0.06, 0.8, 0.2), Vector3(0.5, 0.42, 0.03), 0.02, Color("6fb8d8"))
		"shelf":
			for x in [-0.8, 0.8]: m.box(Vector3(x, 1.0, 0), Vector3(0.06, 2.0, 0.55), STEEL)
			for y in [0.15, 0.75, 1.35, 1.95]: m.box(Vector3(0, y, 0), Vector3(1.66, 0.05, 0.55), STEEL.lightened(0.1), true)
			for i in 6: m.rbox(Vector3(-0.55 + (i % 3) * 0.5, 0.36 + (i / 3) * 0.6, 0), Vector3(0.38, 0.36, 0.4), 0.02, [Color("c79a5e"), Color("b98a50"), Color("dfe6ea")][i % 3])
		"bedm":
			m.rbox(Vector3(0, 0.22, 0), Vector3(1.05, 0.2, 2.0), 0.04, WOOD.darkened(0.25)); m.rbox(Vector3(0, 0.42, 0), Vector3(1.0, 0.24, 1.95), 0.08, W); m.rbox(Vector3(0, 0.5, 0.35), Vector3(1.04, 0.16, 1.3), 0.06, col); m.rbox(Vector3(0, 0.6, -0.7), Vector3(0.7, 0.16, 0.38), 0.07, W); m.rbox(Vector3(0, 0.55, -1.0), Vector3(1.1, 1.0, 0.08), 0.03, WOOD.darkened(0.25))
		"case": m.rbox(Vector3(0, 0.16, 0), Vector3(0.6, 0.3, 0.2), 0.04, Color("5a3a22")); m.torus(Vector3(0, 0.33, 0), Vector3.FORWARD, 0.07, 0.015, DK, 9, 4)
		"store":
			for x in [-0.6, 0.6]: m.box(Vector3(x, 0.85, 0), Vector3(0.06, 1.7, 0.5), col)
			for y in [0.12, 0.62, 1.12, 1.66]: m.box(Vector3(0, y, 0), Vector3(1.26, 0.05, 0.5), col.lightened(0.12), true)
			for i in 4: m.rbox(Vector3(-0.3 + (i % 2) * 0.55, 0.30 + (i / 2) * 0.5, 0), Vector3(0.40, 0.30, 0.34), 0.02, [Color("c79a5e"), Color("dfe6ea")][i % 2])
		"closet":
			m.rbox(Vector3(0, 1.0, 0), Vector3(1.2, 2.0, 0.6), 0.03, col)
			for x in [-0.29, 0.29]:
				m.rbox(Vector3(x, 1.0, 0.30), Vector3(0.55, 1.86, 0.04), 0.015, col.lightened(0.10))
				for k in 4: m.box(Vector3(x, 1.62 + k * 0.05, 0.323), Vector3(0.32, 0.018, 0.01), col.darkened(0.5))
				m.cyl(Vector3(x * 0.25, 0.9, 0.34), Vector3(x * 0.25, 1.1, 0.34), 0.012, 0.012, STEEL, 6)
		"safe":
			m.rbox(Vector3(0, 0.45, 0), Vector3(0.85, 0.88, 0.7), 0.05, col); m.rbox(Vector3(0, 0.45, 0.35), Vector3(0.70, 0.72, 0.05), 0.02, col.lightened(0.12))
			m.torus(Vector3(-0.08, 0.46, 0.41), Vector3.BACK, 0.11, 0.018, STEEL, 16, 6); m.cyl(Vector3(-0.08, 0.46, 0.36), Vector3(-0.08, 0.46, 0.42), 0.035, 0.035, STEEL, 10); m.cyl(Vector3(0.2, 0.40, 0.40), Vector3(0.2, 0.54, 0.40), 0.018, 0.018, Color("ffcb3c"), 7)
		"pourer":
			m.rbox(Vector3(0, 0.08, 0), Vector3(0.9, 0.12, 0.7), 0.03, DK); m.cyl(Vector3(0.3, 0.1, 0), Vector3(0.3, 1.6, 0), 0.05, 0.05, STEEL, 8)
			m.lathe(Vector3(0.05, 0.95, 0), Vector3(0.05, 1.75, 0), [[0.07, 0], [0.09, 0.1], [0.36, 0.6], [0.38, 1.0], [0.33, 1.0], [0.3, 0.62], [0.0, 0.5]], col, 14); m.ball(Vector3(0.05, 1.62, 0), Vector3(0.32, 0.12, 0.32), Color("5d3f26"), 12, 5, 0.0)
		"spawn":
			m.rbox(Vector3(0, 0.45, 0), Vector3(1.3, 0.88, 0.7), 0.04, WOOD); m.rbox(Vector3(0, 0.92, 0), Vector3(1.36, 0.06, 0.76), 0.02, col)
			m.rbox(Vector3(-0.1, 1.28, -0.05), Vector3(0.85, 0.62, 0.55), 0.05, Color("bfe0ea")); m.box(Vector3(-0.1, 1.24, 0.235), Vector3(0.62, 0.34, 0.02), Color("23262b"))
			for x in [-0.28, 0.08]: m.torus(Vector3(x, 1.22, 0.25), Vector3.BACK, 0.085, 0.016, Color("3f7bbf"), 12, 5)
			m.cyl(Vector3(0.5, 0.95, 0.1), Vector3(0.5, 1.2, 0.1), 0.07, 0.07, Color("d9604c"), 10)
		"juke":
			m.rbox(Vector3(0, 0.75, 0), Vector3(0.95, 1.5, 0.6), 0.09, col); m.cyl(Vector3(0, 1.35, -0.28), Vector3(0, 1.35, 0.28), 0.46, 0.46, col.darkened(0.2), 20)
			for r in [0.40, 0.33]: m.torus(Vector3(0, 1.35, 0.30), Vector3.BACK, r, 0.028, Color("ffcb3c") if r > 0.35 else Color("ff5a7a"), 24, 6)
			m.rbox(Vector3(0, 1.28, 0.29), Vector3(0.5, 0.36, 0.04), 0.03, Color("bfe8ff")); m.rbox(Vector3(0, 0.55, 0.31), Vector3(0.62, 0.62, 0.03), 0.04, Color("3a2414"))
			for x in [-0.4, 0.4]: m.cyl(Vector3(x, 0.15, 0.28), Vector3(x, 1.25, 0.28), 0.05, 0.05, Color("7dffb0") if x < 0 else Color("6fd3ff"), 8)
		"arcade":
			m.rbox(Vector3(0, 0.55, 0), Vector3(0.75, 1.1, 0.75), 0.03, col); m.rbox(Vector3(0, 1.45, -0.12), Vector3(0.75, 0.85, 0.5), 0.03, col.darkened(0.15)); m.rbox(Vector3(0, 1.4, 0.14), Vector3(0.6, 0.5, 0.03), 0.02, Color("7dffb0"))
			m.rbox(Vector3(0, 1.1, 0.25), Vector3(0.72, 0.06, 0.36), 0.02, DK); m.cyl(Vector3(-0.18, 1.12, 0.26), Vector3(-0.18, 1.24, 0.26), 0.012, 0.012, STEEL, 6); m.ball(Vector3(-0.18, 1.26, 0.26), Vector3.ONE * 0.032, Color("d6322f"), 9, 6)
			for x in [0.08, 0.2]: m.cyl(Vector3(x, 1.12, 0.28), Vector3(x, 1.145, 0.28), 0.028, 0.028, Color("ffcb3c"), 9)
			m.rbox(Vector3(0, 1.78, 0.06), Vector3(0.75, 0.2, 0.3), 0.03, Color("ff5ac8"))
		"toilet":
			m.lathe(Vector3(0, 0, 0.08), Vector3(0, 0.42, 0.08), [[0.0, 0], [0.17, 0.01], [0.13, 0.45], [0.22, 0.9], [0.23, 1.0], [0.16, 1.0], [0.1, 0.7], [0.0, 0.65]], col, 16); m.torus(Vector3(0, 0.44, 0.08), Vector3.UP, 0.18, 0.035, col.lightened(0.1), 18, 7)
			m.rbox(Vector3(0, 0.62, -0.26), Vector3(0.46, 0.44, 0.2), 0.04, col); m.rbox(Vector3(0, 0.86, -0.26), Vector3(0.5, 0.05, 0.24), 0.02, col.lightened(0.08)); m.cyl(Vector3(-0.16, 0.74, -0.15), Vector3(-0.08, 0.74, -0.14), 0.014, 0.014, STEEL, 6)
		"fern":
			m.lathe(Vector3.ZERO, Vector3(0, 0.38, 0), [[0.0, 0], [0.16, 0.001], [0.23, 0.9], [0.25, 0.92], [0.25, 1.0], [0.2, 1.0], [0.0, 0.9]], col, 14)
			for q in 3: _leafy(m, Vector3(0, 0.36, 0), 0.5 - q * 0.08, Color("4f8a3a").lightened(q * 0.05), 8, 0.6 + q * 0.7)
		"lava":
			m.lathe(Vector3.ZERO, Vector3(0, 0.16, 0), [[0.0, 0], [0.13, 0.001], [0.07, 1.0], [0.0, 1.0]], STEEL, 14); m.lathe(Vector3(0, 0.16, 0), Vector3(0, 0.62, 0), [[0.07, 0], [0.11, 0.35], [0.05, 1.0], [0.0, 1.0]], col, 14)
			m.lathe(Vector3(0, 0.62, 0), Vector3(0, 0.74, 0), [[0.055, 0], [0.03, 1.0], [0.0, 1.0]], STEEL, 14)
			for q in [[0.02, 0.28, 0.05], [-0.03, 0.42, 0.038], [0.01, 0.53, 0.025]]: m.ball(Vector3(q[0], q[1], 0.05), Vector3.ONE * q[2], Color("ffcb3c"), 9, 6)
		"art":
			m.cyl(Vector3(0, 0, 0), Vector3(0, 0.9, -0.1), 0.02, 0.02, WOOD, 6); m.cyl(Vector3(-0.35, 0, 0.15), Vector3(0, 1.7, -0.1), 0.02, 0.02, WOOD, 6); m.cyl(Vector3(0.35, 0, 0.15), Vector3(0, 1.7, -0.1), 0.02, 0.02, WOOD, 6)
			m.rbox(Vector3(0, 1.15, 0.04), Vector3(0.86, 0.98, 0.05), 0.015, Color("b08d2e")); m.box(Vector3(0, 1.15, 0.07), Vector3(0.74, 0.86, 0.012), col)
			m.ball(Vector3(-0.03, 0.98, 0.08), Vector3(0.22, 0.15, 0.02), W, 14, 7); m.capsule(Vector3(0.12, 1.02, 0.085), Vector3(0.15, 1.34, 0.085), 0.045, 0.035, W, 9, 3); m.ball(Vector3(0.16, 1.38, 0.09), Vector3(0.06, 0.05, 0.02), W, 10, 6); m.box(Vector3(0.24, 1.37, 0.09), Vector3(0.08, 0.03, 0.02), Color("ff8a2a")); m.ball(Vector3(0.17, 1.395, 0.112), Vector3.ONE * 0.009, DK, 6, 4)
		"gclock":
			m.rbox(Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 0.4), 0.03, col); m.rbox(Vector3(0, 1.0, 0), Vector3(0.44, 1.3, 0.3), 0.02, col.lightened(0.05)); m.rbox(Vector3(0, 1.85, 0), Vector3(0.6, 0.55, 0.38), 0.05, col); m.prism(Vector3(0, 2.12, 0), 0.62, 0.4, 0.2, col.darkened(0.1), false)
			m.cyl(Vector3(0, 1.86, 0.18), Vector3(0, 1.86, 0.205), 0.2, 0.2, Color("f2ead2"), 20); m.box(Vector3(0, 1.93, 0.212), Vector3(0.014, 0.14, 0.006), DK); m.box(Vector3(0.05, 1.86, 0.212), Vector3(0.1, 0.014, 0.006), DK)
			m.box(Vector3(0, 0.95, 0.155), Vector3(0.28, 0.95, 0.01), Color("2a1c12")); m.cyl(Vector3(0, 1.3, 0.165), Vector3(0, 0.8, 0.165), 0.008, 0.008, Color("ffcb3c"), 5); m.cyl(Vector3(0, 0.75, 0.16), Vector3(0, 0.75, 0.175), 0.07, 0.07, Color("ffcb3c"), 14)
		"goldbar":
			m.rbox(Vector3(0, 0.06, 0), Vector3(1.0, 0.12, 0.7), 0.02, WOOD)
			for l in 3:
				for q in (4 - l): m.rbox(Vector3((q - (3 - l) * 0.5) * 0.23, 0.17 + l * 0.1, 0), Vector3(0.2, 0.09, 0.5), 0.02, col)
		"key": m.torus(Vector3(0, 0.03, -0.05), Vector3.UP, 0.035, 0.012, col, 14, 6); m.cyl(Vector3(0, 0.03, -0.015), Vector3(0, 0.03, 0.1), 0.01, 0.01, col, 7); m.box(Vector3(0.02, 0.03, 0.08), Vector3(0.035, 0.012, 0.012), col, true); m.box(Vector3(0.016, 0.03, 0.055), Vector3(0.028, 0.012, 0.012), col, true)
		"booth":
			for x in [-0.42, 0.42]:
				for z in [-0.42, 0.42]: m.box(Vector3(x, 1.15, z), Vector3(0.08, 2.3, 0.08), Color("b8322a"))
			m.rbox(Vector3(0, 2.38, 0), Vector3(1.04, 0.22, 1.04), 0.05, Color("b8322a")); m.box(Vector3(0, 0.06, 0), Vector3(0.98, 0.12, 0.98), Color("5a5f66")); m.box(Vector3(0, 1.2, -0.42), Vector3(0.8, 2.0, 0.03), Color("9fc0c8"))
			m.rbox(Vector3(0, 1.35, -0.30), Vector3(0.36, 0.52, 0.18), 0.03, DK); m.capsule(Vector3(-0.23, 1.22, -0.24), Vector3(-0.23, 1.5, -0.24), 0.03, 0.03, Color("30343a"), 8, 3); m.rbox(Vector3(0.03, 1.32, -0.2), Vector3(0.18, 0.2, 0.02), 0.01, STEEL)
		"manhole":
			m.cyl(Vector3(0, 0, 0), Vector3(0, 0.025, 0), 0.58, 0.56, Color("4a4d52"), 24)
			for k in 5: m.box(Vector3(0, 0.03, -0.32 + k * 0.16), Vector3(0.7 - absf(k - 2) * 0.13, 0.012, 0.05), Color("6d7278"))
		"slotm":
			m.rbox(Vector3(0, 0.45, 0), Vector3(0.85, 0.9, 0.7), 0.04, col.darkened(0.3)); m.rbox(Vector3(0, 1.25, -0.06), Vector3(0.85, 0.8, 0.56), 0.05, col); m.rbox(Vector3(0, 1.3, 0.22), Vector3(0.66, 0.34, 0.04), 0.02, W)
			for x in [-0.2, 0.0, 0.2]: m.box(Vector3(x, 1.3, 0.245), Vector3(0.17, 0.26, 0.01), Color("fff6dc")); m.ball(Vector3(x, 1.3, 0.25), Vector3(0.05, 0.05, 0.012), [Color("d6322f"), Color("ffcb3c"), Color("5da36a")][int(x * 5.0 + 1.0)], 10, 6)
			m.rbox(Vector3(0, 0.92, 0.26), Vector3(0.82, 0.06, 0.3), 0.02, STEEL); m.rbox(Vector3(0, 1.8, -0.02), Vector3(0.7, 0.3, 0.4), 0.1, Color("ffcb3c")); m.cyl(Vector3(0.46, 1.1, 0), Vector3(0.52, 1.5, 0.06), 0.018, 0.018, STEEL, 7); m.ball(Vector3(0.52, 1.53, 0.06), Vector3.ONE * 0.05, Color("d6322f"), 10, 7)
		"bjtable":
			m.cyl(Vector3(0, 0, 0), Vector3(0, 0.82, 0), 0.32, 0.24, Color("3a2414"), 14); m.rbox(Vector3(0, 0.88, 0), Vector3(2.4, 0.12, 1.3), 0.05, Color("5a3a22")); m.box(Vector3(0, 0.945, 0), Vector3(2.16, 0.012, 1.08), col)
			for x in [-0.6, 0.0, 0.6]: m.rbox(Vector3(x, 0.957, 0.22), Vector3(0.12, 0.008, 0.17), 0.003, W); m.rbox(Vector3(x + 0.08, 0.963, 0.24), Vector3(0.12, 0.008, 0.17), 0.003, W)
			for q in 5: m.cyl(Vector3(-0.9 + q * 0.12, 0.95, -0.3), Vector3(-0.9 + q * 0.12, 1.0 + (q % 3) * 0.03, -0.3), 0.045, 0.045, [Color("d6322f"), Color("3f7bff"), Color("26262c"), Color("5da36a"), Color("ffcb3c")][q], 12)
		"container": m.pat = 10; m.box(Vector3(0, 1.3, 0), Vector3(6, 2.6, 2.4), col); mat = MeshKit.world_mat()
	return m.mesh(mat)

static func plant(strain: String, grow: float) -> ArrayMesh:
	var step := int(grow * 5.0)
	var k := "plant%s%d" % [strain, step]
	if _c.has(k): return _c[k]
	var m := MeshKit.new()
	var col: Color = Data.BASES[strain].c
	var h := 0.12 + step * 0.2
	if Data.BASES[strain].line == "fun":
		for i in 9:
			var p := Vector3((i % 3 - 1) * 0.34 + sin(i * 7.0) * 0.06, 0, (i / 3 - 1) * 0.2)
			var s := (0.25 + step * 0.16) * (0.8 + 0.3 * absf(sin(i * 3.0)))
			m.cyl(p, p + Vector3(0, 0.2 * s, 0), 0.035 * s, 0.03 * s, Color("f2e8d8"), 6)
			m.ball(p + Vector3(0, 0.2 * s, 0), Vector3(0.12, 0.1, 0.12) * s, col, 8, 4, -0.1)
	else:
		m.cyl(Vector3.ZERO, Vector3(0, h, 0), 0.02, 0.012, Color("4f7a35"), 5)
		for t in step + 1:
			_leafy(m, Vector3(0, h * (0.25 + 0.75 * t / (step + 1.0)), 0), 0.16 + 0.34 * grow * (1.0 - 0.5 * t / (step + 1.0)), LEAF.lerp(col, 0.35), 6, 0.45)
		if step >= 4:
			for i in 7:     # dense knobbly colas
				var o := Vector3(cos(i * 2.4) * 0.13 * float(i > 0), h * (1.0 - 0.09 * i), sin(i * 2.4) * 0.13 * float(i > 0))
				for q in 9: m.ball(o + Vector3(cos(q * 2.4) * 0.026, (q - 4) * 0.017, sin(q * 2.4) * 0.026), Vector3(0.027, 0.024, 0.027), col.lightened(0.05 + 0.03 * (q % 3)), 7, 4)
	_c[k] = m.mesh()
	return _c[k]

static func car(id: String, col: Color, police := false) -> ArrayMesh:
	return Models.get_model("police" if police else id, [col])

static func wheel() -> ArrayMesh:
	if Models.has_model("wheel"): return Models.get_model("wheel", [])
	if not _c.has("wheel"):
		var m := MeshKit.new()
		m.cyl(Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), 0.34, 0.34, Color("1c1e22"), 14)
		m.cyl(Vector3(-0.125, 0, 0), Vector3(0.125, 0, 0), 0.19, 0.19, STEEL, 8)
		_c["wheel"] = m.mesh()
	return _c["wheel"]
