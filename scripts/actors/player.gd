class_name Player
extends CharacterBody3D
## First/third-person controller, combat, skateboards, product effects.

var cam: Camera3D
var arm: Node3D              # view-model root
var gun: MeshInstance3D
var arm_l: FPArm
var arm_r: FPArm
var rig: CharRig
var yaw := 0.0
var pitch := 0.0
var tp := false
var hp := 100.0
var stamina := 1.0
var crouch := false
var dead := false
var busy := false            # menus / fades that should freeze the world's interest in us
var vehicle: Vehicle = null
var board := ""
var stun := 0.0
var dealing := 0.0
var break_free := false
var _mash := 0
var ads := 0.0
var want_ads := false
var trigger := false
var _trig_prev := false
var cool := 0.0
var reload_t := 0.0
var kick := 0.0
var _bob := 0.0
var _step_t := 0.0
var _prev := Vector3.ZERO
var _cur := Vector3.ZERO
var _eye := 1.62
var _reg := 0.0
var fx := {}                 # effect -> seconds left
var _boom := -1.0
var _swing := 0.0
var _held_key := ""
var _beat := 0.0
var _roll := 0.0
var board_mi: MeshInstance3D
var _bspd := 0.0
var last_spot := Vector3.ZERO
var tool_col := Color("ff8a2a")
var flash_on := false
var torch: SpotLight3D

func _ready() -> void:
	Game.player = self
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_snap_length = 0.2
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32; cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.86
	add_child(cs)
	cam = Camera3D.new()
	cam.top_level = true
	cam.near = 0.06
	cam.far = 620.0
	cam.fov = Game.settings.fov
	add_child(cam)
	cam.current = true
	torch = SpotLight3D.new()
	torch.spot_range = 22.0; torch.spot_angle = 30.0; torch.light_energy = 2.6; torch.light_color = Color("fff2d0"); torch.visible = false
	cam.add_child(torch)
	arm = Node3D.new()
	cam.add_child(arm)
	gun = MeshInstance3D.new()
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm.add_child(gun)
	rebuild_look()

func rebuild_look() -> void:
	if rig: rig.queue_free()
	var l: Dictionary = Game.S.looks
	rig = CharRig.new()
	add_child(rig)
	var look := {"body": "man_hood", "skin": Color(l.get("skin", "cc906a")), "hair": HAIRS[clampi(l.hair, 0, 6)], "hc": Color(l.hc), "shirt": Color(l.shirt), "pants": Color(l.pants), "hat": {0: "", 1: "bucket", 2: "beanie", 5: "bandana"}.get(int(l.hat), ""), "beard": ["", "stache", "beard", "beard"][clampi(l.get("beard", 0), 0, 3)], "brow": -0.05, "wide": 1.0, "tall": 1.0}
	rig.setup(look)
	rig.visible = tp
	for c in [arm_l, arm_r]: if c: c.queue_free()
	arm_r = FPArm.new()
	arm_l = FPArm.new()
	arm.add_child(arm_r)
	arm.add_child(arm_l)
	arm_r.setup(1.0, look.skin, look.shirt)
	arm_l.setup(-1.0, look.skin, look.shirt)
	for q in [rig.mat, arm_r.mat, arm_l.mat]:
		q.set_shader_parameter("tat", int(l.get("tat", 0)))
		q.set_shader_parameter("ink", Color(l.get("ink", "1c2a3a")))
	_held_key = "?"

const HAIRS := ["", "short", "curly", "swept", "long", "bun", "sides"]

func save_pos() -> Array: return [global_position, yaw]

func teleport(p: Vector3, y := INF) -> void:
	if vehicle: exit_car()
	global_position = p + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	if y != INF: yaw = y
	_prev = global_position
	_cur = global_position
	board = ""

func has_fx(e: String) -> bool: return fx.has(e)

# ------------------------------------------------------------------ look
func look(d: Vector2) -> void:
	var s: float = Game.settings.sens * (lerpf(1.0, Game.settings.ads_sens, ads))
	yaw -= d.x * 0.0052 * s
	pitch = clampf(pitch - d.y * 0.0046 * s * (-1.0 if Game.settings.invert else 1.0), -1.45, 1.4)

func fwd() -> Vector3: return -Basis.from_euler(Vector3(pitch, yaw, 0)).z

func aiming_at(n: NPC) -> bool:
	var h = Game.held()
	if h == null or not Data.WEAPONS.has(h.id) or Data.WEAPONS[h.id].k != "gun" or h.get("ammo", 0) <= 0: return false
	return not n.rig.hit_test(cam.global_position, fwd(), 14.0).is_empty()

func _aim_assist(delta: float) -> void:
	var lv: int = Game.settings.assist
	var w = weapon()
	if lv == 0 or w.k != "gun" or vehicle: return
	var best: NPC = null
	var ba: float = [0.0, 0.045, 0.075, 0.11][lv] * (1.35 if ads > 0.5 else 0.8)
	var f := fwd()
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or not (n.role in ["cop", "swat", "goon"] or n.angry): continue
		var d: Vector3 = n.global_position + Vector3(0, 1.15, 0) - cam.global_position
		if d.length() > 45.0: continue
		var a := f.angle_to(d)
		if a < ba: ba = a; best = n
	if best:
		var d := best.global_position + Vector3(0, 1.2, 0) - cam.global_position
		var ty := atan2(-d.x, -d.z)
		var tp_ := atan2(d.y, Vector2(d.x, d.z).length())
		var k: float = delta * [0.0, 1.4, 2.6, 4.2][lv]
		yaw += wrapf(ty - yaw, -PI, PI) * minf(1.0, k)
		pitch += (tp_ - pitch) * minf(1.0, k * 0.6)

# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if not Game.running:
		return
	var st: Dictionary = Game.settings
	if not get_tree().paused and Game.hud and not Game.hud.modal() and not dead:
		if int(st.gyro) == 2 or (int(st.gyro) == 1 and ads > 0.5):
			var g := Input.get_gyroscope()
			if vehicle == null:
				yaw += g.y * delta * st.gyro_sens * 0.9
				pitch = clampf(pitch + g.x * delta * st.gyro_sens * 0.9, -1.45, 1.4)
		if absf(Game.hud.move.length()) > 0.1 or ads > 0.3: _aim_assist(delta)
	var a := Engine.get_physics_interpolation_fraction()
	var p := _prev.lerp(_cur, a)
	_eye = lerpf(_eye, (1.05 if crouch else 1.62) + (0.12 if board != "" else 0.0), minf(1.0, delta * 12.0))
	if has_fx("shrinking"): _eye = minf(_eye, 0.95)
	if has_fx("long_faced"): _eye = maxf(_eye, 2.15)
	kick = lerpf(kick, 0.0, minf(1.0, delta * 9.0))
	ads = move_toward(ads, 1.0 if want_ads and weapon().k == "gun" and vehicle == null else 0.0, delta * 6.5)
	var sh := Fx.shake * Fx.shake
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * sh * 0.14
	var hz := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hz > 0.6 and board == "": _bob += delta * (5.0 + hz * 1.1)
	var b := Vector3(sin(_bob) * 0.022, absf(cos(_bob)) * 0.035, 0) * minf(1.0, hz / 4.0)
	var tilt := 0.0
	if has_fx("disorient") or has_fx("scrambled"): tilt = sin(Time.get_ticks_msec() * 0.0012) * 0.16
	_roll = lerpf(_roll, tilt + (-Game.hud.move.x * 0.05 if board != "" else 0.0), minf(1.0, delta * 5.0))
	var B := Basis.from_euler(Vector3(pitch + kick * 0.03, yaw, _roll))
	if vehicle:
		var vb := vehicle.global_basis
		var vp := vehicle.global_position
		if tp:
			var B2 := Basis.from_euler(Vector3(clampf(pitch, -0.9, 0.25) - 0.16, yaw, 0))
			var want := vp + Vector3(0, 1.5, 0) + B2.z * 6.6
			cam.global_transform = Transform3D(B2, _clip(vp + Vector3(0, 1.5, 0), want) + off)
		else:
			cam.global_transform = Transform3D(B, vp + vb * Vector3(-0.38, vehicle.def.h * 0.5 + 0.62, -0.1) + off)
	elif tp:
		var piv := p + Vector3(0, _eye + 0.05, 0) + B.x * lerpf(0.42, 0.62, ads)
		cam.global_transform = Transform3D(B, _clip(p + Vector3(0, _eye, 0), piv + B.z * lerpf(3.1, 1.5, ads)) + off)
	else:
		cam.global_transform = Transform3D(B, p + Vector3(0, _eye, 0) + B * (b + off))
	cam.fov = lerpf(st.fov, st.fov * (0.62 if not tp else 0.75), ads) + (sin(Time.get_ticks_msec() * 0.002) * 7.0 if has_fx("scrambled") else 0.0) + clampf((absf(vehicle.spd) if vehicle else _bspd) * 0.35, 0, 9)
	rig.visible = tp and vehicle == null and not dead
	arm.visible = not tp and vehicle == null and not dead
	rig.rotation.y = 0.0
	rotation.y = yaw
	_viewmodel(delta, b)
	torch.visible = flash_on
	if hp < 30.0 and not dead:
		_beat -= delta
		if _beat <= 0.0: _beat = 0.9; Sfx.play("heart"); Game.haptic(25, 0.5)

func _clip(a: Vector3, b: Vector3) -> Vector3:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return b if r.is_empty() else a.lerp(r.position, 0.88)

func weapon() -> Dictionary:
	var h = Game.held()
	if h != null and Data.WEAPONS.has(h.id): return Data.WEAPONS[h.id]
	return Data.WEAPONS.fists

const EL_R := Vector3(0.36, -0.46, 0.06)
const EL_L := Vector3(-0.34, -0.50, 0.04)

func _guard(s: float, at: Vector3, el: Vector3) -> Transform3D:
	## Fist in line with the forearm, back of the hand towards the camera
	var y := (el - at).normalized()
	var th := Vector3(-s * 0.72, 0.69, 0.0)
	var z := -(th - y * th.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)

func _viewmodel(delta: float, b: Vector3) -> void:
	var h = Game.held()
	var key := "fists" if h == null else (str(h.id) + str(h.get("s", "")) + str(h.get("pk", "")))
	if key != _held_key:
		_held_key = key
		reload_t = 0.0
		cool = maxf(cool, 0.25)
		gun.mesh = Props.item_mesh(h) if h != null else null
		rig.hold(gun.mesh)
		arm.position.y = -0.3
	_swing = maxf(0.0, _swing - delta * 3.4)
	var w := weapon()
	var base := Vector3(0.17, -0.17, -0.36)
	var rot := Vector3.ZERO
	var isgun: bool = w.k == "gun" and h != null
	var k := sin(_swing * PI)
	gun.position = Vector3.ZERO
	gun.rotation = Vector3.ZERO
	gun.scale = Vector3.ONE
	var two := false
	arm_r.pose = "grip"
	arm_l.pose = "relax"
	var gl := FPArm.grip_local(1.0)
	var lh := Transform3D(Basis.IDENTITY, Vector3(-0.42, -0.55, 0.1))     # left wrist, parked out of view
	var sq := clampf(kick * 0.3, 0.0, 1.0)
	if isgun:
		var y := {"revolver": -0.119, "shotgun": -0.104}.get(h.id, -0.106) as float
		base = Vector3(0.115, -0.150, -0.33 if h.id != "shotgun" else -0.30).lerp(Vector3(0, y, -0.27 if h.id != "shotgun" else -0.22), ads)
		arm_r.pose = "trigger"
		two = true
		gl = FPArm.grip_local(1.0, Vector3(0, 0.004, 0), 0.24)
		rot = Vector3(kick * 0.09, 0.0, 0.0)
		base.z += kick * 0.018
		if h.id == "shotgun":
			gl = FPArm.grip_local(1.0, Vector3(0.0, -0.004, 0.02), 0.42) * Transform3D(Basis.IDENTITY, Vector3(0, -0.035, -0.150))
			var pz := -0.355 + (0.075 * sin(clampf((cool - 0.15) / 0.45, 0.0, 1.0) * PI) if h.ammo >= 0 and reload_t <= 0.0 else 0.0)
			var bh := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)) * Basis(Vector3.UP, 0.25)
			lh = Transform3D(bh, Vector3(0, 0.050, pz) - bh * Vector3(0.034, -0.074, 0.0))
			arm_l.pose = "cup"
		else:
			var g := FPArm.grip_local(-1.0, Vector3(-0.020, 0.012, 0.006), 0.42)
			lh = g.affine_inverse()
			arm_l.pose = "support"
		if reload_t > 0.0:
			var q := sin(clampf(reload_t / w.reload, 0.0, 1.0) * PI)
			base.y -= 0.05 * q
			rot += Vector3(0.35, 0.25, 0.45) * q
			lh.origin += Vector3(-0.05, -0.16, 0.07) * q
	elif h == null:
		arm_r.pose = "fist"; arm_l.pose = "fist"
		var up := 0.0 if cool < -1.5 else 1.0
		base = Vector3(0.0, -0.66 + 0.46 * up, -0.42)     # hands drop out of view when nothing is happening
		gl = Transform3D(Basis.IDENTITY, Vector3.ZERO)
		two = true
	elif Data.WEAPONS.has(h.id):
		gun.rotation = Vector3(-0.42, 0.15, 0.22)
		base = Vector3(0.20, -0.24, -0.38) + Vector3(-0.20 * k, 0.10 * k, -0.12 * k)
		rot = Vector3(-k * 1.35, k * 0.75, k * 0.45)
	else:
		var kd := Data.kind(h.id)
		arm_r.pose = "pinch"
		base = Vector3(0.17, -0.20, -0.36)
		if kd == "station":
			gun.scale = Vector3.ONE * 0.16
			gl = Transform3D(Basis(Vector3.RIGHT, -2.2), Vector3(-0.045, -0.10, 0.03))
			arm_r.pose = "cup"
		elif kd == "board":
			gun.rotation = Vector3(0, 0, 1.45)
			gl = FPArm.grip_local(1.0, Vector3(-0.03, 0.0, 0.0))
			base = Vector3(0.26, -0.24, -0.36)
		else:
			gun.position = Vector3(0, -0.045, 0)
			gun.rotation = Vector3(0.12, -0.35, 0)
			gl = FPArm.grip_local(1.0, Vector3(-0.012, -0.012, 0))
	var t := base + b * 0.8
	arm.position = arm.position.lerp(t, minf(1.0, delta * 16.0))
	arm.rotation = arm.rotation.lerp(rot, minf(1.0, delta * 22.0))
	# wrists are solved from the item, so the fingers always sit on the grip
	var G := gun.transform.orthonormalized()
	var ai := arm.transform.affine_inverse()
	if h == null:
		arm_r.hand = _guard(1.0, Vector3(0.15, 0, 0) + Vector3(-0.12, 0.10, -0.36) * k, ai * EL_R)
		arm_l.hand = _guard(-1.0, Vector3(-0.15, 0.015, -0.03), ai * EL_L)
	else:
		arm_r.hand = G * gl.affine_inverse()
		arm_l.hand = (G * lh) if two else lh
	arm_l.visible = two
	arm_r.elbow = ai * EL_R
	arm_l.elbow = ai * EL_L
	arm_r.update(delta, sq)
	if two: arm_l.update(delta)

# ------------------------------------------------------------------ physics
func _physics_process(delta: float) -> void:
	if not Game.running or dead: return
	_prev = _cur
	for e in fx.keys():
		fx[e] -= delta
		if fx[e] <= 0.0:
			fx.erase(e)
			_apply_look()
	if _boom > 0.0:
		_boom -= delta
		if Engine.get_physics_frames() % 20 == 0: Sfx.play("tick")
		if _boom <= 0.0: _boom = -1.0; Fx.boom(global_position + Vector3.UP, 4.0); hurt(80, global_position + Vector3.UP)
	dealing = maxf(0.0, dealing - delta)
	stun = maxf(0.0, stun - delta)
	cool -= delta
	_reg += delta
	if _reg > 7.0 and hp < 100.0: hp = minf(100.0, hp + delta * 4.0)
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0: _finish_reload()
	if vehicle:
		global_position = vehicle.global_position + Vector3(0, 0.2, 0)
		velocity = Vector3.ZERO
		_cur = global_position
		if tp or true:   # camera follows the car's turning
			var dy := wrapf(vehicle.rotation.y - _vy, -PI, PI)
			yaw += dy
			_vy = vehicle.rotation.y
		return
	var mv: Vector2 = Game.hud.move if not Game.hud.modal() else Vector2.ZERO
	if stun > 0.0: mv = Vector2.ZERO
	if has_fx("disorient"): mv = mv.rotated(sin(Time.get_ticks_msec() * 0.001) * 0.7)
	var sprint: bool = Game.hud.sprint and mv.y < -0.3 and stamina > 0.02 and not crouch and ads < 0.3
	var sp := 3.4
	if sprint: sp = 6.2
	if crouch: sp = 1.9
	if ads > 0.5: sp = 2.2
	sp *= (1.15 if has_fx("energizing") else 1.0) * (1.3 if has_fx("athletic") else 1.0) * (0.75 if has_fx("calorie") else 1.0) * (0.7 if has_fx("zombie") else 1.0)
	if has_fx("laxative"): sp *= 1.25
	stamina = clampf(stamina + delta * (-0.09 if sprint and board == "" else 0.14) * (0.3 if has_fx("athletic") and sprint else 1.0), 0.0, 1.0)
	var B := Basis(Vector3.UP, yaw)
	var dir := B * Vector3(mv.x, 0, mv.y)
	var grav := 15.0 * (0.32 if has_fx("anti_gravity") else 1.0)
	if board != "":
		var bd: Dictionary = Data.BOARDS[board]
		var push_ := -mv.y
		_bspd = move_toward(_bspd, bd.spd * maxf(0.0, push_), delta * (4.5 if push_ > 0.1 else (9.0 if push_ < -0.3 else 1.6)))
		yaw -= mv.x * delta * 1.9 * clampf(_bspd / 3.0, 0.3, 1.0)
		dir = -B.z
		velocity.x = lerpf(velocity.x, dir.x * _bspd, minf(1.0, delta * 5.0))
		velocity.z = lerpf(velocity.z, dir.z * _bspd, minf(1.0, delta * 5.0))
		if is_on_wall() and _bspd > 4.0:
			if _bspd > 9.0: hurt(6, global_position); Fx.add_shake(0.4)
			_bspd = 1.0
			Sfx.play("thud")
	else:
		_bspd = 0.0
		var ac := 12.0 if is_on_floor() else 3.0
		velocity.x = lerpf(velocity.x, dir.x * sp, minf(1.0, delta * ac))
		velocity.z = lerpf(velocity.z, dir.z * sp, minf(1.0, delta * ac))
	if not is_on_floor(): velocity.y -= grav * delta
	var was := is_on_floor()
	var vy := velocity.y
	move_and_slide()
	if is_on_floor() and not was:
		Sfx.play("land", -6)
		if board != "": Game.haptic(20, 0.6)
		if vy < -11.0: hurt((-vy - 11.0) * 6.0, global_position)
	if global_position.y < -60.0 or global_position.y < -5.0 and global_position.y > -30.0: teleport(Game.world.city.spots.hospital)
	_cur = global_position
	# steps
	var hz := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hz > 1.0:
		_step_t -= delta * hz
		if _step_t <= 0.0:
			_step_t = 2.1 if board == "" else 1.4
			var ins: String = Game.world.inside_prop(global_position)
			var pat_ := "step_wood" if ins != "" else ("step_grass" if Game.world.on_grass(global_position) else "step")
			Sfx.play("roll" if board != "" else pat_, (-10 if crouch else -4))
	if tp:
		rig.pose = "board" if board != "" else ("aim" if weapon().k == "gun" and (ads > 0.1 or cool > -1.2) else "idle")
		rig.animate(delta, hz if board == "" else 0.0)
	_attack(delta)
	if Engine.get_physics_frames() % 10 == 0: _litter()

var _vy := 0.0
var _tp_walk := false

func _litter() -> void:
	# Walking over litter with a grabber or bag picks it up.
	Game.world.collect_litter(global_position, 1.3 if Game.count("grabber") > 0 or (Game.held() != null and Game.held().id == "grabber") else 0.0)

func jump() -> void:
	if dead or vehicle: return
	_mash += 1
	if _mash >= 9: _mash = 0; break_free = true
	if is_on_floor() and stun <= 0.0:
		velocity.y = 5.4 * (1.35 if has_fx("anti_gravity") else 1.0) * (1.15 if has_fx("athletic") else 1.0) * (Data.BOARDS[board].get("jump", 1.1) if board != "" else 1.0)
		Sfx.play("jump", -4)

func toggle_board() -> void:
	if vehicle or dead: return
	if board != "":
		board = ""
		if board_mi: board_mi.queue_free(); board_mi = null
		return
	var best := ""
	var h = Game.held()
	if h != null and Data.BOARDS.has(h.id): best = h.id
	else:
		for s in Game.S.inv:
			if s != null and Data.BOARDS.has(s.id) and (best == "" or Data.BOARDS[s.id].spd > Data.BOARDS[best].spd): best = s.id
	if best == "":
		Game.say("You don't own a skateboard. Pogo sells them at Grind House.", Color("ffd24a"))
		return
	board = best
	crouch = false
	_bspd = Vector2(velocity.x, velocity.z).length()
	board_mi = MeshKit.inst(Props.get_mesh("board", Data.BOARDS[best].c), self, Vector3(0, 0.02, 0))
	board_mi.scale = Vector3.ONE * 1.06
	Sfx.play("land")

func push(v: Vector3) -> void: velocity += v

func taser() -> void:
	stun = 1.8
	Fx.add_shake(0.8)
	Game.haptic(400, 1.0)
	if board != "": toggle_board()

# ------------------------------------------------------------------ vehicles
func enter_car(v: Vehicle) -> void:
	if board != "": toggle_board()
	if v.ai != "":
		var pos := v.global_position - v.global_basis.x * 1.8
		var was_cop := v.ai == "cop"
		v.eject_driver()
		v.siren_on = false
		var n: NPC = Game.world.pop.spawn("cop" if was_cop else "civ", pos)
		if was_cop: Game.police.raise(2)
		else: n.scare(global_position); n.say("MY CAR!")
		Game.police.crime("theft", v.global_position)
	_tp_walk = tp
	tp = true
	vehicle = v
	v.driver = self
	v.stopped = false
	_vy = v.rotation.y
	yaw = v.rotation.y
	pitch = -0.05
	crouch = false
	collision_layer = 0
	Sfx.play("door")
	Game.hud.refresh_layout()

func exit_car() -> void:
	if vehicle == null: return
	var v := vehicle
	var side := -v.global_basis.x * 1.7
	var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP, v.global_position + Vector3.UP + side * 1.3, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): side = -side
	vehicle = null
	tp = _tp_walk
	v.driver = null
	collision_layer = 2
	global_position = v.global_position + side + Vector3(0, 0.05, 0)
	_prev = global_position; _cur = global_position
	velocity = Vector3.ZERO
	if v.owned >= 0:
		Game.S.cars[v.owned].pos = v.global_position
		Game.S.cars[v.owned].rot = v.rotation.y
	Sfx.play("door")
	Game.hud.refresh_layout()

# ------------------------------------------------------------------ combat
func _attack(_delta: float) -> void:
	var press := trigger and not _trig_prev
	_trig_prev = trigger
	if stun > 0.0 or Game.hud.modal(): return
	var h = Game.held()
	var w := weapon()
	if h != null and not Data.WEAPONS.has(h.id):
		if press: use_item()
		return
	if w.k == "melee":
		if trigger and cool <= 0.0: _melee(w)
		return
	if not press or cool > 0.0: return
	if h.get("ammo", 0) <= 0:
		if reload_t <= 0.0: Sfx.play("empty"); reload()
		return
	if reload_t > 0.0:
		if w.has("shells") and h.ammo > 0: reload_t = 0.0
		else: return
	_shoot(h, w)

func _shoot(h: Dictionary, w: Dictionary) -> void:
	h.ammo -= 1
	cool = w.rate
	kick = w.recoil * (0.75 if ads > 0.5 else 1.0)
	pitch = minf(1.4, pitch + w.recoil * 0.0042)
	yaw += randf_range(-1, 1) * w.recoil * 0.0014
	Fx.add_shake(w.recoil * 0.032)
	Game.haptic(38 if w.recoil < 6 else 70, 1.0)
	Sfx.play(w.snd)
	var f := fwd()
	var B := cam.global_basis
	var mz := cam.global_position + B * (Vector3(0.21, -0.12, -0.8).lerp(Vector3(0, -0.03, -0.8), ads)) if not tp else global_position + Vector3(0, 1.4, 0) + f * 0.8
	Fx.muzzle(mz, f, 1.0 if w.recoil < 6 else 1.7)
	Fx.shell(mz - f * 0.45, B.x, h.id == "shotgun")
	if h.id == "shotgun": get_tree().create_timer(0.42).timeout.connect(func(): Sfx.play("pump"))
	elif h.id == "revolver": get_tree().create_timer(0.3).timeout.connect(func(): Sfx.play("cock", -5))
	var sp: float = deg_to_rad(w.spread) * lerpf(1.0, 0.35, ads) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.12)
	if h.id == "shotgun": sp = deg_to_rad(w.spread) * lerpf(1.0, 0.75, ads)
	var from := cam.global_position
	if tp: from += f * (cam.global_position.distance_to(global_position + Vector3(0, _eye, 0)))
	var killed := false
	for i in w.get("pellets", 1):
		var d := (f + B.x * randfn(0, sp * 0.55) + B.y * randfn(0, sp * 0.55)).normalized()
		if _ray(from, d, 120.0, w): killed = true
	Game.police.crime("shots", global_position)
	Game.changed.emit()
	if h.ammo <= 0 and not w.has("shells"): get_tree().create_timer(0.35).timeout.connect(func(): if Game.held() == h: reload())

func _ray(from: Vector3, d: Vector3, rng_: float, w: Dictionary) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + d * rng_, 1 | 4 | 8)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var mx := rng_ if r.is_empty() else from.distance_to(r.position)
	var best: NPC = null
	var hb := {}
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or not n.visible: continue
		var to: Vector3 = n.global_position + Vector3(0, 1, 0) - from
		var al := to.dot(d)
		if al < -1.0 or al > mx + 1.0 or (to - d * al).length() > 1.7: continue
		var h: Dictionary = n.rig.hit_test(from, d, mx)
		if not h.is_empty(): mx = h.t; hb = h; best = n
	if best:
		var head: bool = hb.zone == "head"
		var dmg: float = randf_range(w.dmg[0], w.dmg[1])
		if w.k == "gun":
			if head: dmg *= w.head
			elif not hb.zone in ["torso", "pelvis"]: dmg *= 0.75
			if w.has("pellets"): dmg *= clampf(1.35 - mx / 22.0, 0.25, 1.0)
		elif head: dmg *= 1.4
		var heavy: bool = w.has("pellets") or (w.k == "gun" and head) or w.has("sharp")
		var k := best.hit(hb.zone, dmg, d, w.force, w.lethal, hb.point, heavy)
		Game.hud.hitmark(head, k)
		Sfx.play("headshot" if head and w.k == "gun" else "hit", -3)
		return k
	if r.is_empty(): return false
	var co = r.collider
	if co is RigidBody3D and co.has_meta("ragdoll"):
		co.get_meta("ragdoll").shove(co.get_meta("zone"), d * w.force)
		if w.lethal: Fx.blood_hit(r.position, d, w.force * 0.7)
	else:
		Fx.impact(r.position, r.normal)
		Sfx.at("ric", r.position, 0.5)
	return false

func _melee(w: Dictionary) -> void:
	cool = w.rate
	_swing = 1.0
	rig.swing()
	Sfx.play("swing", -3)
	get_tree().create_timer(0.12).timeout.connect(func():
		if dead or vehicle: return
		var f := fwd()
		var o := global_position + Vector3(0, _eye, 0)
		var hit_ := false
		for a in [0.0, -0.16, 0.16, -0.32, 0.32]:
			var d := f.rotated(Vector3.UP, a)
			for n in get_tree().get_nodes_in_group("npc"):
				if hit_ or not n.alive or n.global_position.distance_to(global_position) > w.reach + 0.8: continue
				var h: Dictionary = n.rig.hit_test(o, d, w.reach)
				if h.is_empty(): continue
				hit_ = true
				var dmg: float = randf_range(w.dmg[0], w.dmg[1]) * (1.4 if h.zone == "head" else 1.0)
				var k: bool = n.hit(h.zone, dmg, (d + Vector3(0, 0.15, 0)).normalized(), w.force, w.lethal, h.point, w.has("sharp"))
				Game.hud.hitmark(h.zone == "head", k)
				Sfx.play("slash" if w.has("sharp") else "punch")
				Game.haptic(45, 0.9)
				Fx.add_shake(0.2)
				if not k: Fx.hitstop(24)
			if hit_: break
		if hit_: return
		if w.has("breaks") and Game.world.try_break(o + f * 1.2): return
		var q := PhysicsRayQueryParameters3D.create(o, o + f * w.reach, 1 | 4 | 8)
		q.exclude = [get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r:
			if r.collider is RigidBody3D and r.collider.has_meta("ragdoll"):
				r.collider.get_meta("ragdoll").shove(r.collider.get_meta("zone"), f * w.force * 1.5)
				Sfx.play("punch")
				if w.lethal: Fx.blood_hit(r.position, f, 4.0)
			else: Sfx.play("thud", -6); Fx.add_shake(0.12))

func reload() -> void:
	var h = Game.held()
	var w := weapon()
	if h == null or w.k != "gun" or reload_t > 0.0 or h.ammo >= w.mag: return
	if Game.count(w.ammo) <= 0:
		Game.say("Out of %s" % Data.ITEMS[w.ammo].n, Color("ff8a7a"))
		return
	reload_t = w.reload
	Sfx.play("reload")
	Game.haptic(15, 0.5)

func _finish_reload() -> void:
	var h = Game.held()
	var w := weapon()
	if h == null or w.k != "gun": return
	if w.has("shells"):
		# one box = 5 shells; keep the remainder on the weapon itself
		if h.get("spare", 0) <= 0:
			if not Game.take(w.ammo): return
			h.spare = 5
		h.spare -= 1
		h.ammo += 1
		Sfx.play("shell_in"); Game.haptic(12, 0.5)
		if h.ammo < w.mag and (h.spare > 0 or Game.count(w.ammo) > 0): reload_t = w.reload
		else: Sfx.play("pump")
	elif Game.take(w.ammo):
		h.ammo = w.mag
		Sfx.play("cock"); Game.haptic(20, 0.6)
	Game.changed.emit()

func use_item() -> void:
	var h = Game.held()
	if h == null: return
	match h.id:
		"prod":
			if h.pk == "brick": Game.say("That's a brick. Give it to a dealer.", Color("ffd24a")); return
			var sid: String = h.s
			if h.pk == "jar":
				h.pk = "bag"   # open the jar: becomes loose bags
				h.n = h.n * 5
				Game.changed.emit()
				Game.say("Opened the jar into baggies.")
				return
			Game.take_slot(Game.S.inv, Game.S.sel, 1)
			consume(sid)
		"medkit": Game.take("medkit"); hp = minf(100.0, hp + 55.0); Sfx.play("pick"); Game.say("Patched up.", Color("a8f08a"))
		"coffee": Game.take("coffee"); fx["energizing"] = 90.0; stamina = 1.0; Sfx.play("munch"); Game.say("Buzzing.", Color("a8f08a"))
		"soup": Game.take("soup"); hp = minf(100.0, hp + 45.0); Sfx.play("munch"); Game.say(["Tastes like Tuesday.", "Crunchy. Soup should not be crunchy."][randi() % 2])
		"spray": Game.say("Find a graffiti wall. There are three in the middle of every district.")
		"sewer_key": Game.say("Opens every manhole in town. Look for them on the map.")
		"barrel": Game.say("Best kept away from open flames until you reach Marmaduke Manor.")
		"burger": Game.take("burger"); hp = minf(100.0, hp + 20.0); stamina = 1.0; Sfx.play("munch")
		_:
			if Data.BOARDS.has(h.id): toggle_board()
			elif Data.kind(h.id) == "station": Game.say("Stand on a glowing floor marker in your property to place this.")
	Game.changed.emit()

func consume(sid: String) -> void:
	Sfx.play("munch")
	var l: Array = Game.S.strains[sid].fx
	for e in l: fx[e] = 60.0
	fx["_trip"] = 60.0
	if l.has("explosive"): _boom = 6.0; Game.say("You feel... tick... tick... ticky.", Color("ff6a5a"))
	else: Game.say("You feel: " + ", ".join(l.map(func(e): return Data.EFFECTS[e].n)), Color("d8b8ff"))
	if l.has("toxic"): hurt(15, global_position)
	_apply_look()

func _apply_look() -> void:
	rig.apply_fx(fx.keys().filter(func(e): return Data.EFFECTS.has(e)))

# ------------------------------------------------------------------ damage
func hurt(d: float, from: Vector3) -> void:
	if dead or busy or d <= 0.0: return
	hp -= d
	_reg = 0.0
	Fx.add_shake(0.25 + d * 0.01)
	Game.haptic(60, 1.0)
	Sfx.play("ouch", -4)
	Game.hud.damage_from(from)
	if Game.settings.gore > 0: Fx.drops(global_position + Vector3(0, 1.2, 0), Vector3.UP, 6, 1.4)
	if hp <= 0.0: die()

func die() -> void:
	dead = true
	if vehicle: exit_car()
	if board != "": toggle_board()
	var bill := mini(int(Game.S.cash), 150 + int(Game.S.lvl) * 40)
	Game.S.cash -= bill
	Game.police.wanted = 0
	Game.police._clear()
	if not Game.police.raid.is_empty(): Game.police._raid_lost()
	Fx.pool(global_position, 1.2)
	Game.world.fade_event("YOU DIED", "Hospital bill: %s" % Game.money(bill), func():
		Game.sleep()
		hp = 100.0
		dead = false
		fx.clear()
		_boom = -1.0
		_apply_look()
		teleport(Game.world.city.spots.hospital))
