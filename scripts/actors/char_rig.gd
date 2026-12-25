class_name CharRig
extends Node3D
## A sculpted ~15k-triangle person with five-fingered hands, driven by 33 bones.
## Bones are plain Node3Ds; their matrices go straight to the skin shader (no Skeleton3D),
## so nothing touches the GPU-skinning path that misbehaves on the Pixel 10's PowerVR driver.

const ZONES := ["head", "torso", "pelvis", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]
const BONES := ["pelvis", "torso", "chest", "neck", "head",
	"arm_l", "fore_l", "hand_l", "idx1_l", "idx2_l", "fin1_l", "fin2_l", "thumb_l", "leg_l", "shin_l", "foot_l", "eye_l", "lid_l", "brow_l",
	"arm_r", "fore_r", "hand_r", "idx1_r", "idx2_r", "fin1_r", "fin2_r", "thumb_r", "leg_r", "shin_r", "foot_r", "eye_r", "lid_r", "brow_r"]
const SUB := {"head": ["neck", "head", "eye_l", "lid_l", "brow_l", "eye_r", "lid_r", "brow_r"], "arm_l": ["arm_l", "fore_l", "hand_l", "idx1_l", "idx2_l", "fin1_l", "fin2_l", "thumb_l"], "fore_l": ["fore_l", "hand_l", "idx1_l", "idx2_l", "fin1_l", "fin2_l", "thumb_l"],
	"arm_r": ["arm_r", "fore_r", "hand_r", "idx1_r", "idx2_r", "fin1_r", "fin2_r", "thumb_r"], "fore_r": ["fore_r", "hand_r", "idx1_r", "idx2_r", "fin1_r", "fin2_r", "thumb_r"], "leg_l": ["leg_l", "shin_l", "foot_l"], "shin_l": ["shin_l", "foot_l"], "leg_r": ["leg_r", "shin_r", "foot_r"], "shin_r": ["shin_r", "foot_r"]}
const APOSE := 0.70
const EYE := Vector3(0.0405, 1.692, -0.0775)
static var _cache := {}
static var _rest_inv: Array[Transform3D] = []
static var _sh: Shader

var look: Dictionary
var part := {}          # bone / zone -> Node3D
var mi := {}            # kept for callers that hide the whole person
var zone := {}          # zone -> [local a, local b, radius]
var body: MeshInstance3D
var mat: ShaderMaterial
var hair_n: MeshInstance3D
var beard_n: MeshInstance3D
var phase := 0.0
var spd := 0.0
var pose := "idle"      # idle, aim, hands, melee, sit, board, carry, work, talk, guard
var act := 0.0          # one-shot swing timer 1..0
var fx: Array = []
var fx_nodes: Array = []
var held_node: MeshInstance3D
var _t := randf() * 10.0
var neck := 0.0
var height := 1.86
var mood := 0.0         # -1 angry .. 1 scared
var gaze := Vector2.ZERO
var _blink := randf() * 4.0
var _bones := PackedVector4Array()
var _nodes: Array[Node3D] = []
var _far := false
var grip := 0.0
var wounds: Array = []

static func rand_look(seed_: int, role := "civ") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var skins := [Color("dba888"), Color("cc906a"), Color("a86e49"), Color("7d4f36"), Color("e0b498"), Color("5a3827")]
	var hairs := [Color("1f1712"), Color("4b3020"), Color("8a5a30"), Color("c9a25a"), Color("8d8a86"), Color("9c4426")]
	var shirts := [Color("a8443c"), Color("3f6d9e"), Color("c9983c"), Color("4f8a5b"), Color("6d5290"), Color("d8d3c6"), Color("33393f"), Color("bd7140"), Color("3f8d88"), Color("a14b72")]
	var pants := [Color("33435f"), Color("4d4437"), Color("2a2c32"), Color("6b5d49"), Color("3f4a3c")]
	var bodies := ["man_tee", "man_hood", "woman", "woman", "man_big", "man_tee"]
	var b: String = bodies[r.randi() % 6]
	var fem := b == "woman"
	var l := {"body": b, "skin": skins[r.randi() % 6], "hair": ["short", "curly", "swept", "sides", "", "short"][r.randi() % 6] if not fem else ["long", "bun", "long", "curly"][r.randi() % 4], "hc": hairs[r.randi() % 6], "shirt": shirts[r.randi() % 10], "pants": pants[r.randi() % 5],
		"hat": "", "beard": "" if fem else ["", "", "beard", "stache", ""][r.randi() % 5], "brow": r.randf_range(-0.2, 0.25), "wide": r.randf_range(0.95, 1.07), "tall": r.randf_range(0.93, 1.03) * (0.95 if fem else 1.0)}
	if r.randf() < 0.2 and not fem: l.hat = ["beanie", "bucket"][r.randi() % 2]
	match role:
		"cop": l.merge({"body": "cop", "shirt": Color("2f456f"), "pants": Color("20273a"), "hat": "policecap", "beard": ["", "stache", "", "stache"][r.randi() % 4], "hair": "short"}, true)
		"swat": l.merge({"body": "swat", "shirt": Color("23272d"), "pants": Color("23272d"), "hat": "helmet", "beard": "", "hair": ""}, true)
		"goon": l.merge({"body": "goon", "shirt": Color("4a1f26"), "pants": Color("1f2024"), "hat": "bandana", "brow": -0.3, "hair": ""}, true)
		"rival": l.merge({"body": "goon", "shirt": Color("5a2f86"), "pants": Color("26262c"), "hat": ["bandana", "beanie"][r.randi() % 2], "brow": -0.25, "hair": ""}, true)
		"gremlin": l.merge({"body": "man_big", "skin": Color("6fa04a"), "shirt": Color("4a4f34"), "pants": Color("3a3026"), "hat": "", "hair": "", "beard": "", "brow": -0.35, "tall": 0.56, "wide": 1.18}, true)
		"dealer": l.merge({"body": "man_hood", "shirt": Color("352d45"), "hat": "beanie"}, true)
		"clerk": if not fem: l.body = "man_big" if r.randf() < 0.5 else "man_tee"
	if role in ["man_tee", "man_hood", "woman", "man_big"]: l.body = role
	return l

func setup(l: Dictionary) -> CharRig:
	look = l
	var add := func(n: String, par: Node3D, pos: Vector3) -> Node3D:
		var p := Node3D.new()
		p.position = pos
		par.add_child(p)
		part[n] = p
		return p
	add.call("pelvis", self, Vector3(0, 0.95, 0))
	add.call("torso", part.pelvis, Vector3(0, 0.10, 0))
	add.call("chest", part.torso, Vector3(0, 0.17, 0))
	add.call("neck", part.chest, Vector3(0, 0.25, 0.012))
	add.call("head", part.neck, Vector3(0, 0.08, 0))
	for q in [["_l", -1.0], ["_r", 1.0]]:
		var s: String = q[0]
		var x: float = q[1]
		add.call("arm" + s, part.chest, Vector3(x * 0.182, 0.185, 0.008))
		add.call("fore" + s, part["arm" + s], Vector3(0, -0.275, 0))
		add.call("hand" + s, part["fore" + s], Vector3(0, -0.25, 0))
		# palm side is -x on the right hand, +x on the left
		add.call("idx1" + s, part["hand" + s], Vector3(0, -0.097, -0.0305))
		add.call("idx2" + s, part["idx1" + s], Vector3(-x * 0.0065, -0.0405, -0.0003))
		add.call("fin1" + s, part["hand" + s], Vector3(0, -0.099, 0.008))
		add.call("fin2" + s, part["fin1" + s], Vector3(-x * 0.010, -0.0400, 0.0003))
		add.call("thumb" + s, part["hand" + s], Vector3(-x * 0.012, -0.048, -0.038))
		add.call("leg" + s, part.pelvis, Vector3(x * 0.094, -0.05, 0))
		add.call("shin" + s, part["leg" + s], Vector3(x * 0.010, -0.40, 0))
		add.call("foot" + s, part["shin" + s], Vector3(x * 0.004, -0.41, 0.012))
		var e := Vector3(x * EYE.x, EYE.y - 1.55, EYE.z - 0.012)
		add.call("eye" + s, part.head, e)
		add.call("lid" + s, part.head, e)
		add.call("brow" + s, part.head, Vector3(x * 0.043, 1.738 - 1.55, -0.118))
	for b in BONES: _nodes.append(part[b])
	if _rest_inv.is_empty():
		part.arm_l.rotation.z = -APOSE
		part.arm_r.rotation.z = APOSE
		for b in BONES: _rest_inv.append(_chain(part[b]).affine_inverse())
	_bones.resize(99)
	zone = {"head": [Vector3(0, 0.08, -0.01), Vector3(0, 0.19, 0), 0.125], "torso": [Vector3(0, 0.10, 0), Vector3(0, 0.36, 0), 0.165], "pelvis": [Vector3(-0.06, 0, 0), Vector3(0.06, 0, 0), 0.15]}
	for s in ["_l", "_r"]:
		zone["arm" + s] = [Vector3.ZERO, Vector3(0, -0.26, 0), 0.065]
		zone["fore" + s] = [Vector3.ZERO, Vector3(0, -0.36, 0), 0.055]
		zone["leg" + s] = [Vector3.ZERO, Vector3(0, -0.38, 0), 0.095]
		zone["shin" + s] = [Vector3.ZERO, Vector3(0, -0.42, 0), 0.075]
	if _sh == null: _sh = load("res://shaders/char.gdshader")
	mat = ShaderMaterial.new()
	mat.shader = _sh
	body = MeshInstance3D.new()
	body.custom_aabb = AABB(Vector3(-1.6, -0.6, -1.6), Vector3(3.2, 3.6, 3.2))
	add_child(body)
	mi.torso = body
	_dress(l)
	scale = Vector3(l.get("wide", 1.0), 1.0, l.get("wide", 1.0)) * l.get("tall", 1.0)
	animate(0.01, 0.0)
	return self

func _chain(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != self:
		t = n.transform * t
		n = n.get_parent()
	return t

func _dress(l: Dictionary) -> void:
	var b: String = l.get("body", "man_tee")
	body.mesh = Models.raw(b)
	body.material_override = mat
	for k in ["a", "n", "m"]: mat.set_shader_parameter("tex_" + k, Models.tex(b + "_" + k))
	mat.set_shader_parameter("skin", l.skin)
	mat.set_shader_parameter("top", l.shirt)
	mat.set_shader_parameter("bottom", l.pants)
	mat.set_shader_parameter("accent", l.hc)
	for n in [hair_n, beard_n]: if n: n.queue_free()
	hair_n = null
	beard_n = null
	var top: String = l.get("hat", "")
	if top == "": top = l.get("hair", "")
	if top != "" and Models.has_model(top):
		var tint: Color = l.hc if l.get("hat", "") == "" else {"beanie": l.shirt.darkened(0.3), "bucket": l.shirt.lightened(0.15), "bandana": Color("9c2430") if l.shirt != Color("5a2f86") else Color("7a3fc0"), "policecap": Color("1c2844"), "helmet": Color("20242a")}.get(top, l.shirt)
		hair_n = MeshKit.inst(Models.get_model(top, [tint]), part.head, Vector3(0, -1.55, -0.012))
	if l.get("beard", "") != "" and Models.has_model(l.beard):
		beard_n = MeshKit.inst(Models.get_model(l.beard, [l.hc]), part.head, Vector3(0, -1.55, -0.012), false)

func bind() -> void:
	## A-pose, for checking the sculpt
	for b in _nodes: b.rotation = Vector3.ZERO
	part.pelvis.position.y = 0.95
	part.arm_l.rotation.z = -APOSE
	part.arm_r.rotation.z = APOSE
	push_bones()

func _ready() -> void:
	push_bones()

func push_bones() -> void:
	if _nodes.is_empty() or not is_inside_tree(): return
	var inv := global_transform.affine_inverse()
	var last := Transform3D.IDENTITY
	for i in 33:
		var m: Transform3D
		if _far and (i >= 8 and i <= 12 or i >= 16 and i <= 18 or i >= 22 and i <= 26 or i >= 30): m = last if i < 16 or i > 18 and i < 30 else inv * _nodes[4].global_transform * _rest_inv[4]
		else:
			m = inv * _nodes[i].global_transform * _rest_inv[i]
			last = m
		var b := m.basis
		var o := m.origin
		_bones[i * 3] = Vector4(b.x.x, b.y.x, b.z.x, o.x)
		_bones[i * 3 + 1] = Vector4(b.x.y, b.y.y, b.z.y, o.y)
		_bones[i * 3 + 2] = Vector4(b.x.z, b.y.z, b.z.z, o.z)
	mat.set_shader_parameter("bones", _bones)

func cut_mask(z: String) -> Vector2i:
	var a := 0
	var b := 0
	for n in SUB.get(z, []):
		var i := BONES.find(n)
		if i < 30: a |= 1 << i
		else: b |= 1 << (i - 30)
	return Vector2i(a, b)

func wound(z: String, world: Vector3, r: float) -> void:
	## Paints a bullet hole / gash into the skin itself, in rest space, so it moves with the body.
	if wounds.size() >= 8: return
	var i := BONES.find(z)
	if i < 0: return
	var p = _rest_inv[i].affine_inverse() * (part[z].global_transform.affine_inverse() * world)
	wounds.append(Vector4(p.x, p.y, p.z, r))
	var a := PackedVector4Array(wounds)
	a.resize(8)
	mat.set_shader_parameter("wounds", a)
	mat.set_shader_parameter("nw", wounds.size())
	mat.set_shader_parameter("gore", 1.0)

func hold(m: Mesh, _two := false) -> void:
	if held_node == null:
		held_node = MeshInstance3D.new()
		part.hand_r.add_child(held_node)
		held_node.position = Vector3(-0.030, -0.074, -0.004)
		held_node.rotation = Vector3(-PI * 0.5, 0, 0)
	held_node.mesh = m
	held_node.visible = m != null
	grip = 1.0 if m != null else 0.0

func swing() -> void: act = 1.0

func animate(delta: float, speed: float, far := false) -> void:
	_far = far
	_t += delta
	spd = lerpf(spd, speed, minf(1.0, delta * 9.0))
	phase += delta * (2.6 + spd * 1.75) * (1.0 if spd > 0.15 else 0.0)
	act = maxf(0.0, act - delta * 3.2)
	var run := clampf((spd - 1.8) / 4.0, 0.0, 1.0)
	var amp := clampf(spd * 0.34, 0.0, 0.62) + run * 0.32
	var s := sin(phase)
	var c := cos(phase)
	var on := minf(1.0, amp * 2.5)
	var P := part
	# legs: hip swing, knee lift on the forward pass, ankle keeps the sole near the ground
	P.leg_l.rotation = Vector3(s * amp + run * 0.12, 0, 0)
	P.leg_r.rotation = Vector3(-s * amp + run * 0.12, 0, 0)
	var kl := maxf(0.0, c) * amp * 1.5 + 0.05 + run * 0.25
	var kr := maxf(0.0, -c) * amp * 1.5 + 0.05 + run * 0.25
	P.shin_l.rotation.x = -kl
	P.shin_r.rotation.x = -kr
	P.foot_l.rotation.x = clampf(kl - s * amp, -0.35, 0.6) * 0.55
	P.foot_r.rotation.x = clampf(kr + s * amp, -0.35, 0.6) * 0.55
	var br := sin(_t * 1.9)
	P.pelvis.position = Vector3(sin(_t * 0.7) * 0.006 * (1.0 - on), 0.95 - 0.035 * amp + absf(c) * 0.035 * on + br * 0.002, 0)
	P.pelvis.rotation = Vector3(-0.03 - run * 0.12, s * 0.14 * amp, s * 0.05 * on)
	P.torso.rotation = Vector3(-0.02 - run * 0.10, -s * 0.12 * amp, -s * 0.04 * on)
	P.chest.rotation = Vector3(-0.02 + br * 0.012, -s * 0.16 * amp, 0)
	P.neck.rotation = Vector3(0.03 + run * 0.10, 0, 0)
	P.head.rotation = Vector3(0.02 + run * 0.10 + sin(_t * 1.3) * 0.015, sin(_t * 0.5) * 0.10 * (1.0 - on), 0)
	P.arm_l.rotation = Vector3(-s * amp * 0.85, 0, -0.13 - run * 0.06)
	P.arm_r.rotation = Vector3(s * amp * 0.85, 0, 0.13 + run * 0.06)
	P.fore_l.rotation = Vector3(0.22 + run * 1.15 + maxf(0.0, -s) * amp * 0.4, 0, 0)
	P.fore_r.rotation = Vector3(0.22 + run * 1.15 + maxf(0.0, s) * amp * 0.4, 0, 0)
	P.hand_l.rotation = Vector3(0, 0, 0)
	P.hand_r.rotation = Vector3(0, 0, 0)
	var curl_l := 0.12 + run * 0.8
	var curl_r := maxf(0.12 + run * 0.8, grip * 0.95)
	var trig := curl_r
	match pose:
		"aim":
			P.chest.rotation.y += 0.10
			P.arm_r.rotation = Vector3(1.32, 0.28, 0.10); P.fore_r.rotation = Vector3(0.26, 0, 0); P.hand_r.rotation = Vector3(-0.02, 0, 0)
			P.arm_l.rotation = Vector3(1.22, -0.62, -0.05); P.fore_l.rotation = Vector3(0.52, 0, 0)
			curl_l = 0.95; curl_r = 1.0; trig = 0.45
		"hands":
			P.arm_l.rotation = Vector3(0.35, 0, -2.45 + sin(_t * 9.0) * 0.04); P.arm_r.rotation = Vector3(0.35, 0, 2.45 - sin(_t * 9.0) * 0.04)
			P.fore_l.rotation = Vector3(0.5, 0, 0.35); P.fore_r.rotation = Vector3(0.5, 0, -0.35)
			curl_l = -0.15; curl_r = -0.15; trig = -0.15
		"sit":
			P.pelvis.position.y = 0.52
			P.pelvis.rotation = Vector3(0.1, 0, 0)
			P.leg_l.rotation = Vector3(1.45, 0, 0); P.leg_r.rotation = Vector3(1.45, 0, 0); P.shin_l.rotation.x = -1.2; P.shin_r.rotation.x = -1.2
			P.arm_l.rotation = Vector3(0.95, 0, -0.1); P.arm_r.rotation = Vector3(0.95, 0, 0.1); P.fore_l.rotation.x = 0.5; P.fore_r.rotation.x = 0.5
			curl_l = 1.0; curl_r = 1.0; trig = 1.0
		"board":
			P.pelvis.rotation.y = 1.05
			P.pelvis.position.y = 0.94
			P.leg_l.rotation = Vector3(0.45, 0, -0.32); P.leg_r.rotation = Vector3(0.45, 0, 0.32); P.shin_l.rotation.x = -0.75; P.shin_r.rotation.x = -0.75; P.foot_l.rotation.x = 0.3; P.foot_r.rotation.x = 0.3
			P.torso.rotation = Vector3(-0.25, 0, 0)
			P.arm_l.rotation = Vector3(0.1, 0, -0.95 + sin(_t * 3.0) * 0.1); P.arm_r.rotation = Vector3(0.1, 0, 0.95 + sin(_t * 3.0) * 0.1)
			P.neck.rotation.y = -0.45; P.head.rotation = Vector3(0.2, -0.5, 0)
		"work":
			P.arm_l.rotation = Vector3(0.75 + sin(_t * 8.0) * 0.18, 0.2, -0.05); P.arm_r.rotation = Vector3(0.75 - sin(_t * 8.0) * 0.18, -0.2, 0.05); P.fore_l.rotation.x = 0.75; P.fore_r.rotation.x = 0.75
			P.torso.rotation.x = -0.22; P.neck.rotation.x = -0.2; curl_l = 0.6; curl_r = 0.6; trig = 0.6
		"talk":
			P.arm_r.rotation = Vector3(0.42 + sin(_t * 4.0) * 0.12, 0, 0.18); P.fore_r.rotation = Vector3(1.25 + sin(_t * 5.0) * 0.25, 0, 0.1); P.hand_r.rotation.z = -0.5
			curl_r = 0.15 + sin(_t * 5.0) * 0.12; trig = -0.05
		"guard":
			P.arm_r.rotation = Vector3(0.85, 0, 0.2); P.fore_r.rotation.x = 1.45; P.arm_l.rotation = Vector3(0.95, 0, -0.15); P.fore_l.rotation.x = 1.5
			curl_l = 1.15; curl_r = 1.15; trig = 1.15
	if act > 0.0:
		var k := sin(act * PI)
		P.arm_r.rotation = Vector3(lerpf(0.5, 2.4, act), 0, 0.2 - k * 0.5)
		P.fore_r.rotation.x = 0.35 + k * 0.7
		P.chest.rotation.y = lerpf(0.45, -0.45, act)
		curl_r = 1.1; trig = 1.1
	if neck > 0.0: P.neck.position.y = 0.25
	if not far:
		for q in [["_l", 1.0, curl_l, curl_l], ["_r", -1.0, curl_r, trig]]:
			var n: String = q[0]
			var x: float = q[1]
			P["fin1" + n].rotation.z = x * q[2] * 1.05
			P["fin2" + n].rotation.z = x * q[2] * 1.15
			P["idx1" + n].rotation.z = x * q[3] * 1.0
			P["idx2" + n].rotation.z = x * q[3] * 1.05
			P["thumb" + n].rotation = Vector3(q[2] * 0.25, 0, x * q[2] * 0.45)
		_blink -= delta
		if _blink < -0.16: _blink = randf_range(1.4, 5.0)
		var bl := clampf(1.0 - absf(_blink + 0.08) / 0.08, 0.0, 1.0) if _blink < 0.0 else 0.0
		var g := gaze + Vector2(sin(_t * 0.83) * 0.12, sin(_t * 1.31) * 0.05)
		for n in ["_l", "_r"]:
			P["eye" + n].rotation = Vector3(g.y, g.x, 0)
			P["lid" + n].rotation.x = -bl * 1.15 - maxf(0.0, -mood) * 0.22
			P["brow" + n].position.y = 0.188 + mood * 0.007
			P["brow" + n].rotation.z = (look.get("brow", 0.0) * 0.6 + mood * 0.28) * (-1.0 if n == "_l" else 1.0) * -1.0
	for f in fx_nodes:
		if f.has_meta("flame"): f.scale = Vector3.ONE * (0.85 + 0.25 * sin(_t * 23.0 + f.position.x * 9.0)); f.rotation.y = _t * 3.0
		elif f.has_meta("spark"): f.rotation = Vector3(_t * 7.0, _t * 11.0, 0); f.visible = fmod(_t * 9.0, 1.0) < 0.6
		elif f.has_meta("fog"): f.rotation.y = _t * 0.4
	push_bones()

# ------------------------------------------------------------------ product effects
static func _cached(k: String, f: Callable) -> ArrayMesh:
	if not _cache.has(k):
		var m := MeshKit.new()
		f.call(m)
		_cache[k] = m.mesh()
	return _cache[k]

func apply_fx(list: Array) -> void:
	for f in fx_nodes: f.queue_free()
	fx_nodes.clear()
	fx = list
	neck = 0.0
	var l: Dictionary = look.duplicate()
	var hs := 1.0
	var bs := Vector3.ONE
	var sc := 1.0
	var gl := Color(0, 0, 0, 0)
	for e in list:
		match e:
			"long_faced": neck = 0.42
			"shrinking": sc *= 0.55
			"thought": hs *= 1.7
			"calorie": bs *= Vector3(1.5, 1.0, 1.55)
			"balding": l.hair = ""; l.hat = ""
			"ginger": l.hc = Color("e0561a"); l.hat = ""; l.hair = "curly" if l.hair == "" else l.hair; l.beard = "beard" if l.body != "woman" else ""
			"zombie": l.skin = Color("6f9a55"); mood = -0.4
			"toxic": l.skin = Color("a9b850")
			"glowing": gl = Color(0.35, 1.0, 0.25, 1.0)
			"spicy":
				for i in 5: _fxn(_cached("flame", _flame), part.head, Vector3(cos(i * 1.26) * 0.075, 0.27, sin(i * 1.26) * 0.075), "flame", MeshKit.glow(Color("ff8a2a"), 2.2))
			"bright_eyed":
				for s in [-1.0, 1.0]:
					_fxn(_cached("beam", func(m: MeshKit): m.cyl(Vector3.ZERO, Vector3(0, 0, -2.4), 0.024, 0.42, Color.WHITE, 12, false)), part.head, Vector3(s * EYE.x, EYE.y - 1.55, -0.115), "beam", MeshKit.glow(Color("fff29a"), 1.3, 0.16))
			"foggy":
				_fxn(_cached("fogc", func(m: MeshKit):
					for i in 7: m.ball(Vector3(cos(i * 0.9) * 0.5, 0.4 + (i % 4) * 0.4, sin(i * 0.9) * 0.5), Vector3(0.45, 0.32, 0.45), Color.WHITE, 10, 7)), self, Vector3.ZERO, "fog", MeshKit.glow(Color("dfe6ea"), 0.8, 0.16))
			"electrifying":
				for i in 4: _fxn(_cached("spark", _spark), part.torso, Vector3(cos(i * 1.6) * 0.3, 0.1 + i * 0.13, sin(i * 1.6) * 0.3), "spark", MeshKit.glow(Color("7ad7ff"), 2.4))
	var keep := look
	_dress(l)
	look = keep
	mat.set_shader_parameter("glow", gl)
	part.head.position.y = 0.08 + neck
	part.head.scale = Vector3(hs, hs * (1.28 if neck > 0 else 1.0), hs)
	# fatten the trunk without inflating what hangs off it
	part.torso.scale = bs
	part.chest.scale = Vector3.ONE
	var ib := Vector3.ONE / bs
	part.neck.scale = ib
	for s in ["arm_l", "arm_r"]: part[s].scale = ib
	var w: float = look.get("wide", 1.0)
	scale = Vector3(w, 1.0, w) * look.get("tall", 1.0) * sc
	height = 1.86 * sc
	push_bones()

func _fxn(m: Mesh, par: Node3D, pos: Vector3, tag: String, mt: Material) -> void:
	var x := MeshKit.inst(m, par, pos, false)
	x.material_override = mt
	x.set_meta(tag, true)
	fx_nodes.append(x)

static func _flame(m: MeshKit) -> void:
	m.lathe(Vector3.ZERO, Vector3(0, 0.24, 0), [[0.0005, 0], [0.055, 0.2], [0.043, 0.5], [0.0005, 1.0]], Color.WHITE, 9)

static func _spark(m: MeshKit) -> void:
	for i in 3: m.box(Vector3(i * 0.05 - 0.05, (i % 2) * 0.05, 0), Vector3(0.07, 0.014, 0.014), Color.WHITE, true)

# ------------------------------------------------------------------ hit test
func hit_test(from: Vector3, dir: Vector3, mx: float) -> Dictionary:
	## Ray vs the 11 zone capsules. Returns {} or {zone, t, point}.
	var best := {}
	var bt := mx
	for z in ZONES:
		if not part.has(z) or not is_instance_valid(part[z]): continue
		var h: Array = zone[z]
		var gt: Transform3D = part[z].global_transform
		var a := gt * (h[0] as Vector3)
		var b := gt * (h[1] as Vector3)
		var r: float = h[2] * gt.basis.get_scale().y
		var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * bt, a, b)
		var d := pts[0].distance_to(pts[1])
		if d < r:
			var t := maxf(0.0, (pts[0] - from).dot(dir) - sqrt(maxf(0.0, r * r - d * d)))
			if t < bt:
				bt = t
				best = {"zone": z, "t": t, "point": from + dir * t}
	return best
