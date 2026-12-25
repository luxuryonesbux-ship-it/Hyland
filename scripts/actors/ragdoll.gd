class_name Ragdoll
extends Node3D
## Hands a CharRig's skeleton over to 11 jointed rigid bodies. The skin keeps deforming, and severed
## limbs are cut out of the same mesh in the shader. Capped by Fx (max 7 alive).

const LINKS := {"head": "torso", "torso": "pelvis", "arm_l": "torso", "fore_l": "arm_l", "arm_r": "torso", "fore_r": "arm_r", "leg_l": "pelvis", "shin_l": "leg_l", "leg_r": "pelvis", "shin_r": "leg_r"}
const MASS := {"head": 5.0, "torso": 22.0, "pelvis": 12.0, "arm_l": 3.0, "fore_l": 2.0, "arm_r": 3.0, "fore_r": 2.0, "leg_l": 7.0, "shin_l": 4.0, "leg_r": 7.0, "shin_r": 4.0}
var bodies := {}
var t := 0.0
var bleed := 0.0
var _pooled := false
var npc: Node = null
var rig: CharRig
var limbs: Array = []       # [material] of severed pieces
var _sc := Vector3.ONE
var _neck = null             # head pose relative to the neck, kept only when the head comes off

func build(rig_: CharRig, vel: Vector3, hit_zone: String, impulse: Vector3, sever: Array) -> void:
	rig = rig_
	rig.reparent(self, true)
	_sc = rig.global_transform.basis.get_scale()
	var sc: float = _sc.y
	for f in rig.fx_nodes: f.queue_free()
	rig.fx_nodes.clear()
	for z in CharRig.ZONES:
		var gt: Transform3D = rig.part[z].global_transform
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 4
		rb.mass = MASS[z]
		rb.angular_damp = 3.0
		rb.linear_damp = 0.15
		rb.continuous_cd = z == "head"
		var h: Array = rig.zone[z]
		var a: Vector3 = h[0] * sc
		var b: Vector3 = h[1] * sc
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = h[2] * sc * 0.86
		cap.height = maxf(cap.radius * 2.05, (b - a).length() + cap.radius * 2.0)
		cs.shape = cap
		cs.position = (a + b) * 0.5
		if (b - a).length() > 0.02 and absf((b - a).normalized().y) < 0.5: cs.rotation.z = PI * 0.5
		rb.add_child(cs)
		add_child(rb)
		rb.global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
		rb.linear_velocity = vel
		rb.set_meta("ragdoll", self)
		rb.set_meta("zone", z)
		bodies[z] = rb
	for z in LINKS:
		if sever.has(z):
			_stump(z, sc)
			continue
		var j: Joint3D
		if z in ["shin_l", "shin_r", "fore_l", "fore_r"]:
			var hj := HingeJoint3D.new()
			hj.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			var knee: bool = z.begins_with("shin")
			hj.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -0.1 if knee else -2.2)
			hj.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, 2.2 if knee else 0.1)
			j = hj
		else:
			var cj := ConeTwistJoint3D.new()
			cj.swing_span = 0.5 if z in ["head", "torso"] else 1.1
			cj.twist_span = 0.4
			j = cj
		add_child(j)
		j.global_transform = bodies[z].global_transform
		if j is HingeJoint3D: j.global_transform.basis = bodies[z].global_transform.basis * Basis(Vector3.UP, PI * 0.5)
		else: j.global_transform.basis = bodies[z].global_transform.basis * Basis(Vector3.FORWARD, PI * 0.5)
		j.node_a = j.get_path_to(bodies[LINKS[z]])
		j.node_b = j.get_path_to(bodies[z])
	if bodies.has(hit_zone):
		bodies[hit_zone].apply_central_impulse(impulse * 5.0)
		bodies.torso.apply_central_impulse(impulse * 9.0)
		bodies.torso.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * impulse.length())
	if sever.has("head") and rig.part.has("neck"): _neck = rig.part.neck.global_transform.affine_inverse() * rig.part.head.global_transform
	var ha := 0
	var hb := 0
	for z in sever:
		var c := rig.cut_mask(z)
		ha |= c.x; hb |= c.y
		var lm := rig.mat.duplicate() as ShaderMaterial
		lm.set_shader_parameter("hide_a", 0x3FFFFFFF & ~c.x)
		lm.set_shader_parameter("hide_b", 7 & ~c.y)
		lm.set_shader_parameter("gore", 1.0)
		var piece := rig.body.duplicate() as MeshInstance3D
		piece.material_override = lm
		rig.add_child(piece)
		limbs.append(lm)
	if ha | hb != 0:
		rig.mat.set_shader_parameter("hide_a", ha)
		rig.mat.set_shader_parameter("hide_b", hb)
		rig.mat.set_shader_parameter("gore", 1.0)
	for z in sever:
		var out: Vector3 = (bodies[z].global_position - bodies.pelvis.global_position).normalized() + Vector3.UP * 0.8
		bodies[z].apply_central_impulse(out * bodies[z].mass * randf_range(2.5, 5.0) + impulse * 1.5)
		bodies[z].apply_torque_impulse(Vector3(randf(), randf(), randf()) * 0.6)

func _stump(z: String, sc: float) -> void:
	# caps on both sides of the cut
	var parent: RigidBody3D = bodies[LINKS[z]]
	var r: float = {"head": 0.062, "arm_l": 0.058, "arm_r": 0.058, "leg_l": 0.088, "leg_r": 0.088, "shin_l": 0.062, "shin_r": 0.062}.get(z, 0.044) * sc
	for b in [parent, bodies[z]]:
		var s := MeshKit.inst(Models.get_model("stump"), b)
		s.global_position = bodies[z].global_position
		s.global_basis = bodies[z].global_basis * (Basis.IDENTITY if (b == bodies[z]) != (z == "head") else Basis(Vector3.RIGHT, PI))
		s.scale = Vector3.ONE * r / 0.052
	bleed = 2.2
	set_meta("src", [parent, bodies[z]])

func _process(_d: float) -> void:
	if not is_physics_processing() or not is_instance_valid(rig): return
	for z in ORDER:
		var bt: Transform3D = bodies[z].global_transform
		rig.part[z].global_transform = Transform3D(bt.basis.orthonormalized().scaled_local(_sc), bt.origin)
	if _neck != null:      # the neck leaves with the head, or the collar stretches between the two
		var ht: Transform3D = rig.part.head.global_transform
		rig.part.neck.global_transform = ht * _neck.affine_inverse()
		rig.part.head.global_transform = ht
	rig.push_bones()
	for m in limbs: m.set_shader_parameter("bones", rig._bones)

const ORDER := ["pelvis", "torso", "head", "arm_l", "fore_l", "arm_r", "fore_r", "leg_l", "shin_l", "leg_r", "shin_r"]

func _physics_process(delta: float) -> void:
	t += delta
	if bleed > 0.0 and Game.settings.gore > 0:
		bleed -= delta
		for b in get_meta("src", []):
			if is_instance_valid(b) and randf() < 0.55: Fx.drops(b.global_position, Vector3.UP * 1.6 + b.linear_velocity * 0.4, 2, 0.9)
	if not _pooled and t > 1.6 and get_meta("lethal", false):
		_pooled = true
		Fx.pool(bodies.torso.global_position, 1.0)
	if t > 7.0:
		set_physics_process(false)
		for b in bodies.values():
			if is_instance_valid(b): b.freeze = true

func shove(z: String, imp: Vector3) -> void:
	if t > 7.0:
		for b in bodies.values(): b.freeze = false
	t = minf(t, 3.0)
	set_physics_process(true)
	if bodies.has(z): bodies[z].apply_central_impulse(imp * 3.0)
