class_name Models
extends RefCounted
## Loads sculpted meshes + baked maps from assets/models and hands out shared materials.

static var _mesh := {}
static var _mat := {}
static var _tex := {}
static var _ps: Shader
const HAIR := ["short", "curly", "swept", "long", "bun", "sides", "beard", "stache"]

static func has_model(n: String) -> bool: return ResourceLoader.exists("res://assets/models/%s.res" % n)

static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := "res://assets/models/%s.png" % n
		_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _tex[n]

static func raw(n: String) -> ArrayMesh:
	if not _mesh.has(n): _mesh[n] = load("res://assets/models/%s.res" % n)
	return _mesh[n]

static func mat(n: String, tints: Array = []) -> ShaderMaterial:
	## tints: up to four colours that recolour the masked zones of the model
	var k := n
	for c in tints: k += c.to_html(false)
	if not _mat.has(k):
		if _ps == null: _ps = load("res://shaders/prop.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _ps
		m.set_shader_parameter("tex_a", tex(n + "_a"))
		m.set_shader_parameter("tex_n", tex(n + "_n"))
		if tex(n + "_m"):
			m.set_shader_parameter("tex_m", tex(n + "_m"))
			m.set_shader_parameter("has_m", true)
		if n in HAIR: m.set_shader_parameter("hair", true)
		for i in tints.size(): m.set_shader_parameter("t%d" % i, tints[i])
		_mat[k] = m
	return _mat[k]

static func get_model(n: String, tints: Array = []) -> ArrayMesh:
	## Mesh with its material already on it (cached per tint set)
	var k := n + "|"
	for c in tints: k += c.to_html(false)
	if not _mesh.has(k):
		var m: ArrayMesh = raw(n).duplicate()
		m.surface_set_material(0, mat(n, tints))
		_mesh[k] = m
	return _mesh[k]
