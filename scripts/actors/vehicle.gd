class_name Vehicle
extends CharacterBody3D
## Arcade car. Driven by the player, by grid-following traffic AI, or by the police.

var vid := "rust"
var col := Color.WHITE
var police := false
var ai := ""                 # "", "traffic", "cop"
var owned := -1              # index into S.cars
var spd := 0.0
var steer := 0.0
var driver: Node = null
var def: Dictionary
var _wheels: Array = []
var _gi := Vector2i.ZERO     # last intersection
var _dir := Vector2i(1, 0)
var _siren: Array = []
var _sl: OmniLight3D
var siren_on := false
var _t := 0.0
var _head: Array = []
var _hit_cd := 0.0
var stopped := false
var _stuck := 0.0

func setup(id: String, c: Color, pol := false) -> Vehicle:
	vid = id; col = c; police = pol
	def = Data.VEHICLES[id]
	collision_layer = 4
	collision_mask = 1 | 4 | 16
	add_to_group("car")
	MeshKit.inst(Props.car(id, c, pol), self)
	for s in [-1.0, 1.0]:
		for z in [-0.32, 0.32]:
			var w := MeshKit.inst(Props.wheel(), self, Vector3(s * 0.82, 0.34, z * def.len))
			_wheels.append(w)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, def.h * 0.8, def.len)
	cs.shape = bx
	cs.position.y = def.h * 0.5 + 0.12
	add_child(cs)
	var hm := MeshKit.new()
	for s in [-1.0, 1.0]: hm.cyl(Vector3(s * 0.6, 0.62, -def.len * 0.5 - 0.05), Vector3(s * 0.8, 0.2, -def.len * 0.5 - 7.0), 0.1, 1.3, Color.WHITE, 9, false)
	var hb := MeshKit.inst(hm.mesh(), self, Vector3.ZERO, false)
	hb.material_override = MeshKit.glow(Color("fff0c4"), 0.8, 0.09)
	hb.visible = false
	_head.append(hb)
	if pol:
		for s in [-1.0, 1.0]:
			var sm := MeshKit.new()
			sm.rbox(Vector3(s * 0.28, def.h + 0.36, -def.len * 0.12), Vector3(0.4, 0.13, 0.2), 0.04, Color.WHITE)
			_siren.append(MeshKit.inst(sm.mesh(), self, Vector3.ZERO, false))
		_sl = OmniLight3D.new()
		_sl.position = Vector3(0, def.h + 0.8, 0)
		_sl.omni_range = 16.0
		_sl.visible = false
		add_child(_sl)
	return self

static func cross_pos(g: Vector2i) -> Vector3:
	return Vector3(-Data.HX + g.x * Data.S, 0, -Data.HZ + g.y * Data.S)

func start_ai(kind: String, g: Vector2i, d: Vector2i) -> void:
	ai = kind; _gi = g; _dir = d
	var dv := Vector3(d.x, 0, d.y)
	global_position = cross_pos(g) + dv * 14.0 + Vector3(-dv.z, 0, dv.x) * 2.6
	rotation.y = atan2(-dv.x, -dv.z)

func eject_driver() -> void:
	ai = ""

func _physics_process(delta: float) -> void:
	_t += delta
	_hit_cd -= delta
	var pd := 0.0
	if Game.player: pd = Game.player.global_position.distance_to(global_position)
	_head[0].visible = Game.clock > 1140 and (driver != null or ai != "")
	if police:
		var blink := fmod(_t * 5.0, 2.0) < 1.0
		_siren[0].material_override = MeshKit.glow(Color("ff2a2a"), 2.6 if siren_on and blink else 0.45)
		_siren[1].material_override = MeshKit.glow(Color("2a5aff"), 2.6 if siren_on and not blink else 0.45)
		_sl.visible = siren_on and pd < 60.0
		_sl.light_color = Color("ff3030") if blink else Color("3060ff")
		_sl.light_energy = 4.0
	if driver != null: _drive(delta)
	elif ai != "": _ai(delta)
	else:
		spd = move_toward(spd, 0.0, delta * 8.0)
		if absf(spd) > 0.1:
			velocity = -global_basis.z * spd
			move_and_slide()
	for i in 4:
		_wheels[i].rotation.x -= spd * delta / 0.34
		if i % 2 == 0: _wheels[i].rotation.y = -steer * 0.45
	if absf(spd) > 5.0 and _hit_cd <= 0.0: _run_over()

func _drive(delta: float) -> void:
	var inp: Dictionary = Game.hud.drive_input()
	var mx: float = def.spd * (1.15 if Game.player.has_fx("energizing") else 1.0)
	var th: float = inp.gas - inp.brake
	if inp.gas > 0.0: spd = move_toward(spd, mx, delta * def.acc * inp.gas * (1.6 if spd < 0 else 1.0))
	elif inp.brake > 0.0: spd = move_toward(spd, -6.0, delta * (18.0 if spd > 0 else def.acc * 0.7) * inp.brake)
	else: spd = move_toward(spd, 0.0, delta * 3.5)
	if inp.hand > 0.0: spd = move_toward(spd, 0.0, delta * 14.0)
	steer = lerpf(steer, inp.steer, minf(1.0, delta * 8.0))
	var grip := clampf(absf(spd) / 6.0, 0.0, 1.0) * clampf(1.25 - absf(spd) / (mx * 1.9), 0.55, 1.0)
	rotation.y -= steer * grip * signf(spd) * delta * (2.0 if inp.hand <= 0 else 3.0)
	var want := -global_basis.z * spd
	var slip := 9.0 if inp.hand <= 0 else 2.2
	velocity = velocity.lerp(want, minf(1.0, delta * slip))
	velocity.y = 0.0
	var before := velocity.length()
	move_and_slide()
	global_position.y = 0.0
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		if absf(n.y) < 0.5:
			var into := absf(want.normalized().dot(n)) * before
			if into > 5.0:
				Sfx.at("crash", global_position, clampf(into / 18.0, 0.3, 1.0))
				Fx.add_shake(into * 0.03)
				Game.haptic(60, 0.9)
				if into > 14.0: Game.player.hurt(into * 0.9, global_position)
			spd *= clampf(1.0 - into / 14.0, -0.15, 1.0)

func _near_block() -> bool:
	var fw := -global_basis.z
	for g in ["npc", "car", "player"]:
		for n in get_tree().get_nodes_in_group(g):
			if n == self or not is_instance_valid(n): continue
			if g == "player" and n.vehicle != null: continue
			if n is NPC and (not n.alive or n.position.y < -5): continue
			var d: Vector3 = n.global_position - global_position
			var ah := d.dot(fw)
			if ah > 0.5 and ah < 5.5 + spd * 0.7 and (d - fw * ah).length() < 1.7: return true
	return false

func _ai(delta: float) -> void:
	if stopped:
		spd = move_toward(spd, 0.0, delta * 16.0)
		global_position += -global_basis.z * spd * delta
		return
	var chase: bool = ai == "cop" and siren_on
	var tgt := cross_pos(_gi + _dir)
	var dv := Vector3(_dir.x, 0, _dir.y)
	var right := Vector3(-dv.z, 0, dv.x)
	var goal := tgt + right * 2.6
	var ah := (goal - global_position).dot(dv)
	var mx := 17.0 if chase else 8.5
	if ah < 14.0 and not chase: mx = 5.5
	var blocked := Engine.get_physics_frames() % 6 != 0 and _stuck > 0.0
	if Engine.get_physics_frames() % 6 == 0:
		var nb := _near_block() and not chase
		_stuck = (_stuck + 0.1) if nb else 0.0
		blocked = nb
	if blocked and _stuck < 9.0: mx = 0.0
	if blocked and _stuck > 2.0 and _stuck < 2.12: Sfx.at("horn", global_position, 0.6)
	spd = move_toward(spd, mx, delta * (16.0 if mx < spd else 6.0))
	if ah < 3.5:
		_gi += _dir
		var opts: Array = []
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = _gi + o
			if o == -_dir or q.x < 0 or q.y < 0 or q.x > Data.COLS or q.y > Data.ROWS: continue
			opts.append(o)
		if opts.is_empty(): opts = [-_dir]
		if chase:
			opts.sort_custom(func(a, b): return cross_pos(_gi + a).distance_to(Game.player.global_position) < cross_pos(_gi + b).distance_to(Game.player.global_position))
			_dir = opts[0]
		else: _dir = opts[randi() % opts.size()]
		return
	var look := goal - dv * maxf(0.0, ah - 7.0)
	var to := look - global_position
	to.y = 0
	if to.length() > 0.3:
		var ang := atan2(-to.x, -to.z)
		var df := wrapf(ang - rotation.y, -PI, PI)
		rotation.y += clampf(df, -1, 1) * minf(1.0, delta * (4.0 if chase else 2.6)) * clampf(spd / 4.0, 0.0, 1.0)
		steer = clampf(-df, -1, 1)
	global_position += -global_basis.z * spd * delta
	global_position.y = 0.0

func _run_over() -> void:
	var fw := -global_basis.z * signf(spd)
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or n.role == "clerk": continue
		var d: Vector3 = n.global_position - global_position
		if d.length() > 4.0: continue
		if d.dot(fw) > 0 and d.dot(fw) < def.len * 0.5 + 0.9 and absf(d.dot(global_basis.x)) < 1.25:
			_hit_cd = 0.12
			var force := absf(spd)
			n.hit("pelvis", force * 11.0, (fw + Vector3.UP * 0.45).normalized(), force * 0.9, force > 10.0, n.global_position + Vector3.UP * 0.8, false, driver != null)
			Sfx.at("thud", n.global_position, 1.0)
			spd *= 0.86
			if driver != null: Game.haptic(50, 1.0)
	if driver == null and Game.player and Game.player.vehicle == null:
		var p: Vector3 = Game.player.global_position - global_position
		if p.dot(fw) > 0 and p.dot(fw) < def.len * 0.5 + 0.7 and absf(p.dot(global_basis.x)) < 1.2 and p.y < 1.4:
			_hit_cd = 1.0
			Game.player.hurt(absf(spd) * 3.0, global_position)
			Game.player.push(fw * absf(spd) * 0.8 + Vector3.UP * 3.0)
			spd *= 0.3
