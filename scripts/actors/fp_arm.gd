class_name FPArm
extends MeshInstance3D
## One first-person arm: 9k triangles, 17 bones, each finger bends at its own three joints.

const F := [[Vector3(0, -0.097, -0.0305), Vector3(-0.00653, -0.13748, -0.0315), Vector3(-0.01713, -0.16122, -0.03213)],
	[Vector3(0, -0.103, -0.010), Vector3(-0.01004, -0.14789, -0.01037), Vector3(-0.02445, -0.17306, -0.0106)],
	[Vector3(0, -0.097, 0.0105), Vector3(-0.0108, -0.13759, 0.01085), Vector3(-0.02532, -0.15975, 0.01108)],
	[Vector3(0, -0.082, 0.029), Vector3(-0.00784, -0.11405, 0.02977), Vector3(-0.0182, -0.13058, 0.03022)]]
const T := [Vector3(-0.010, -0.027, -0.028), Vector3(-0.0175, -0.059, -0.048), Vector3(-0.024, -0.0845, -0.061)]
# [index 3 joints, other fingers 3 joints, thumb flex (z), thumb swing (x)], or with the outer thumb joints spelled out too
const POSES := {
	"trigger": [[0.42, 0.62, 0.35], [0.95, 1.05, 0.62], 0.10, 0.10],
	"support": [[0.80, 0.95, 0.55], [0.85, 1.00, 0.60], 0.05, 0.05],
	"grip": [[1.05, 1.15, 0.65], [1.08, 1.18, 0.70], 0.55, -0.20],
	"pinch": [[0.55, 0.62, 0.30], [0.70, 0.75, 0.40], 0.42, -0.25],
	"cup": [[0.42, 0.50, 0.28], [0.45, 0.52, 0.30], 0.20, 0.0],
	"fist": [[1.42, 1.62, 0.95], [1.45, 1.66, 0.98], 0.83, -0.43, -0.36, -0.44],
	"relax": [[0.10, 0.12, 0.08], [0.16, 0.18, 0.10], 0.0, 0.0],
}
var side := 1.0
var mat: ShaderMaterial
var cur: Array = []
var pose := "relax"
var hand := Transform3D.IDENTITY      # wrist, in the arm root's space
var elbow := Vector3(0.3, -0.4, 0.2)
var _b := PackedVector4Array()

func setup(s: float, skin: Color, sleeve: Color) -> FPArm:
	side = s
	mesh = Models.raw("fp_r" if s > 0 else "fp_l")
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/char.gdshader")
	var n := "fp_r_" if s > 0 else "fp_l_"
	for k in ["a", "n", "m"]: mat.set_shader_parameter("tex_" + k, Models.tex(n + k))
	mat.set_shader_parameter("skin", skin)
	mat.set_shader_parameter("top", sleeve)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	lod_bias = 6.0
	_b.resize(99)
	cur = _flat("relax")
	return self

func _flat(p: String) -> Array:
	var q: Array = POSES[p]
	if q.size() > 4: return q[0] + q[1] + q.slice(2)
	return q[0] + q[1] + [q[2] * 0.5, q[3], q[2] * 0.8, -absf(q[2]) * 0.35]

func _put(i: int, m: Transform3D) -> void:
	var b := m.basis
	_b[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, m.origin.x)
	_b[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, m.origin.y)
	_b[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, m.origin.z)

func update(delta: float, squeeze := 0.0) -> void:
	var want := _flat(pose)
	for i in 10: cur[i] = lerpf(cur[i], want[i], minf(1.0, delta * 14.0))
	_put(1, hand)
	var y := (elbow - hand.origin).normalized()
	var z := hand.basis.z
	var x := y.cross(z).normalized()
	z = x.cross(y).normalized()
	_put(0, Transform3D(Basis(x, y, z), hand.origin))
	var mir := Vector3(side, 1, 1)
	for f in 4:
		var t := hand
		var prev := Vector3.ZERO
		for k in 3:
			var p: Vector3 = F[f][k] * mir
			var a: float = cur[k] if f == 0 else cur[3 + k] * (1.0 + 0.05 * (f - 2))
			if f == 0 and k == 1: a += squeeze * 0.35
			t = t * Transform3D(Basis(Vector3.FORWARD, a * side), p - prev)
			prev = p
			_put(2 + f * 3 + k, t * Transform3D(Basis.IDENTITY, -p))
	var th := hand
	var pt := Vector3.ZERO
	for k in 3:
		var p: Vector3 = T[k] * mir
		var bz := Basis(Vector3.FORWARD, (cur[6] if k == 0 else cur[8] * (1.0 if k == 1 else 0.875)) * side) * Basis(Vector3.RIGHT, cur[7] if k == 0 else cur[9])
		th = th * Transform3D(bz, p - pt)
		pt = p
		_put(14 + k, th * Transform3D(Basis.IDENTITY, -p))
	mat.set_shader_parameter("bones", _b)
	mat.set_shader_parameter("reach", clampf(((elbow - hand.origin).length() * 1.12 - 0.27) / 0.16, 0.0, 8.0))

static func grip_local(s: float, off := Vector3.ZERO, rake := 0.0) -> Transform3D:
	## Where a held item sits relative to the wrist
	return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + rake), Vector3(-0.030 * s, -0.074, 0.002) + Vector3(off.x * s, off.y, off.z))
