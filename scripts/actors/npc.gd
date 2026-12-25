class_name NPC
extends CharacterBody3D
## Every person in town except the player. Behaviour is picked by role + state.

var role := "civ"            # civ, cop, swat, goon, dealer, staff, clerk
var nm := ""                 # customer / dealer / vendor id
var rig: CharRig
var alive := true
var hp := 100.0
var state := "walk"
var dest := Vector3.ZERO
var path: PackedVector3Array = []
var node := -1
var weapon := ""
var cool := 0.0
var t := 0.0
var sees := false
var last_seen := Vector3.ZERO
var threat := Vector3.ZERO
var angry := false
var rag: Ragdoll
var loot := 0
var looted := false
var walk_spd := 1.5
var bubble: Label3D
var _bt := 0.0
var order: Dictionary = {}
var home := Vector3.ZERO
var home_rot := 0.0
var fx_t := 0.0
var boom_t := -1.0
var job := {}
var staff: Dictionary = {}
var pid := ""
var _tick := randi() % 10
var _stuck := 0.0
var _arrest := 0.0
var _lp := Vector3.ZERO
var raid := false

func setup(role_: String, seed_: int, name_ := "") -> NPC:
	role = role_
	nm = name_
	rig = CharRig.new()
	add_child(rig)
	rig.setup(CharRig.rand_look(seed_, role_))
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	add_to_group("npc")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28; cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.87
	add_child(cs)
	walk_spd = randf_range(1.2, 1.9)
	loot = randi_range(4, 60)
	match role:
		"cop": hp = 120; weapon = "baton"; loot = randi_range(20, 90)
		"swat": hp = 170; weapon = "shotgun"; loot = randi_range(150, 400)
		"goon": hp = 110; weapon = ["bat", "machete", "revolver"][randi() % 3]; loot = randi_range(80, 320); state = "chase"
		"rival": hp = 110; loot = randi_range(70, 260)
		"gremlin": hp = 45; loot = randi_range(5, 40); state = "chase"; walk_spd = 3.0
		"clerk": state = "static"; hp = 150
		"staff": state = "work"
		"dealer": state = "static"
	if weapon != "": rig.hold(Props.get_mesh(weapon))
	return self

func say(s: String, dur := 3.0) -> void:
	if bubble == null:
		bubble = Label3D.new()
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.font_size = 40
		bubble.pixel_size = 0.003
		bubble.outline_size = 14
		bubble.outline_modulate = Color(0, 0, 0, 0.75)
		bubble.no_depth_test = true
		bubble.position.y = 2.15
		bubble.width = 520
		bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bubble.visibility_range_end = 24.0
		add_child(bubble)
	bubble.text = s
	bubble.visible = true
	_bt = dur

func eye() -> Vector3: return global_position + Vector3(0, 1.55 * rig.height / 1.8, 0)

func can_see(p: Vector3, mx: float, fov := 0.25) -> bool:
	var d := p - eye()
	var l := d.length()
	if l > mx: return false
	if l > 2.5 and (-global_basis.z).dot(d / l) < fov: return false
	var q := PhysicsRayQueryParameters3D.create(eye(), p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ------------------------------------------------------------------ damage
func hit(zone: String, dmg: float, dir: Vector3, force: float, lethal: bool, point: Vector3, heavy := false, by_player := true) -> bool:
	## Returns true when this hit takes the target down.
	if not alive: return false
	hp -= dmg
	Fx.blood_hit(point, dir, force, lethal)
	if lethal and Game.settings.gore > 0 and rig.part.has(zone):
		rig.wound(zone, point, 0.020)                    # entry
		rig.wound(zone, point + dir * 0.24, 0.036)       # exit
	if by_player:
		if hp > 0: _react()
		if Game.police: Game.police.crime("kill" if hp <= 0 and lethal else "assault", global_position, self)
	if hp > 0:
		rig.part.torso.rotation.x += 0.3
		velocity += dir * force * 0.35
		return false
	down(zone, dir, force, lethal, heavy, by_player)
	return true

func down(zone: String, dir: Vector3, force: float, lethal: bool, heavy: bool, by_player := true) -> void:
	alive = false
	state = "down"
	t = 0.0
	collision_layer = 0
	if bubble: bubble.visible = false
	var sever: Array = []
	if lethal and heavy and Game.settings.gore >= 2 and zone in ["head", "fore_l", "fore_r", "arm_l", "arm_r", "shin_l", "shin_r", "leg_l", "leg_r"]:
		sever.append(zone)
		Fx.gibs(rig.part[zone].global_position, dir, 9 if zone == "head" else 5)
		Fx.drops(rig.part[zone].global_position, Vector3.UP * 3.0 + dir * 2.0, 26, 1.6)
		Sfx.at("splat", global_position, 1.0)
	if rig.held_node: rig.held_node.visible = false
	rig.mood = 1.0
	rag = Fx.spawn_ragdoll(rig, velocity * 0.6, zone, dir * force, sever, lethal)
	rag.npc = self
	if by_player:
		Fx.hitstop(50 if heavy else 32)
		if lethal: Game.S.stats.kills += 1
		if nm != "" and Game.S.cust.has(nm):
			Game.S.cust[nm].dead = Game.S.day + (3 if lethal else 1)
			Game.S.cust[nm].rel = maxf(0.0, Game.S.cust[nm].rel - 2.0)
			for i in range(Game.S.orders.size() - 1, -1, -1):
				if Game.S.orders[i].c == nm: Game.S.orders.remove_at(i)
		if role == "goon": Game.add_xp(60)
		if Game.events: Game.events.on_down(self)
	if raid and Game.police: Game.police.raid_down()

func _react() -> void:
	if role in ["cop", "swat"]: return
	if role == "clerk" and nm != "arms": rig.pose = "hands"; say("Take it easy!"); return
	if role in ["staff", "dealer"]: say("Ow! We're on the same team!"); return
	if role == "rival": weapon = ["bat", "machete", "bat"][randi() % 3]; rig.hold(Props.get_mesh(weapon)); last_seen = Game.player.global_position; say("You're dead, pal!")
	if nm == "arms" or role in ["goon", "rival"]: angry = true; state = "chase"; return
	if role == "gremlin": return
	if randf() < 0.14 and hp > 40: angry = true; state = "chase"; say("Oh, it's ON.")
	else: scare(Game.player.global_position)

func scare(from: Vector3) -> void:
	if not alive or role in ["cop", "swat", "goon", "clerk", "staff", "dealer", "gremlin"] or angry: return
	if state != "flee": say(["AAAAH!", "Not the face!", "I have a dentist appointment!", "Help! HELP!", "Nope nope nope"][randi() % 5], 2.0)
	state = "flee"
	threat = from
	t = 0.0

func consume(sid: String) -> void:
	var fxl: Array = Game.S.strains[sid].fx
	rig.apply_fx(fxl)
	fx_t = 45.0
	if fxl.has("explosive"): boom_t = 6.0; say("Is it me or am I ticking?")
	elif fxl.has("laxative"): say("Oh no. Oh NO.")
	elif fxl.has("zombie"): say("Braaaains... or a sandwich.")
	elif fxl.has("shrinking"): say("Why is everything so TALL")
	elif fxl.has("long_faced"): say("Is my neck supposed to do that?")
	elif fxl.has("spicy"): say("HOT HOT HOT HOT")
	else: say(["Ohhh that's the stuff.", "My teeth can hear colors.", "I just met God. He owes me ten bucks."][randi() % 3])

# ------------------------------------------------------------------ brain
func _physics_process(delta: float) -> void:
	t += delta
	_tick += 1
	if _bt > 0.0:
		_bt -= delta
		if _bt <= 0.0 and bubble: bubble.visible = false
	if not alive: return
	if Game.player == null: return
	var pd := global_position.distance_to(Game.player.global_position)
	visible = pd < 110.0
	if fx_t > 0.0:
		fx_t -= delta
		if fx_t <= 0.0: rig.apply_fx([])
	if boom_t > 0.0:
		boom_t -= delta
		if _tick % 20 == 0: Sfx.at("tick", global_position, 1.0)
		if boom_t <= 0.0:
			boom_t = -1.0
			var bp := global_position
			hit("torso", 999, Vector3.UP, 14.0, true, eye(), true, false)
			Fx.boom(bp + Vector3.UP, 4.5)
			return
	cool -= delta
	var v := Vector3.ZERO
	match state:
		"walk": v = _walk(delta)
		"goto": v = _follow(delta, walk_spd * 1.15)
		"wait": _wait(pd)
		"static": _static(pd)
		"flee": v = _flee()
		"chase": v = _chase(delta, pd)
		"search": v = _search(delta, pd)
		"work": v = _work(delta)
	if state in ["walk", "goto"] and pd < 2.2 and not Game.player.crouch and Game.player.vehicle == null and role == "civ" and t > 0.5:
		v *= 0.15
		_face(Game.player.global_position, delta)
	var far := pd > 55.0
	if v.length() > 0.05:
		var tb := atan2(-v.x, -v.z)
		if not (state == "chase" and pd < 9.0): rotation.y = lerp_angle(rotation.y, tb, minf(1.0, delta * 9.0))
	velocity.x = lerpf(velocity.x, v.x, minf(1.0, delta * 10.0))
	velocity.z = lerpf(velocity.z, v.z, minf(1.0, delta * 10.0))
	if far or role == "staff" or role == "clerk":
		velocity.y = 0.0
		if v != Vector3.ZERO: global_position += Vector3(velocity.x, 0, velocity.z) * delta
		global_position.y = home.y
	else:
		velocity.y = velocity.y - 14.0 * delta if not is_on_floor() else -0.5
		if v == Vector3.ZERO and velocity.length() < 0.6 and is_on_floor(): velocity = Vector3(0, -0.5, 0)
		move_and_slide()
	rig.mood = move_toward(rig.mood, 1.0 if state == "flee" else (-1.0 if state in ["chase", "search"] else 0.0), delta * 4.0)
	if pd < 9.0:   # eyes follow the player
		var ey = rig.part.head.global_transform.affine_inverse() * (Game.player.global_position + Vector3(0, 1.55, 0))
		rig.gaze = rig.gaze.lerp(Vector2(clampf(atan2(-ey.x, -ey.z), -0.45, 0.45), clampf(ey.y * 0.25, -0.25, 0.25)) if ey.z < 0.0 else Vector2.ZERO, 0.12)
	var step := 1 if pd < 26.0 else (2 if pd < 45.0 else 4)
	if pd < 80.0 and _tick % step == 0: rig.animate(delta * step, Vector2(velocity.x, velocity.z).length() if v != Vector3.ZERO else 0.0, pd > 13.0)

func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 8.0))

func _step(p: Vector3, sp: float) -> Vector3:
	var d := p - global_position
	d.y = 0
	return d.normalized() * sp if d.length() > 0.05 else Vector3.ZERO

func _walk(_d: float) -> Vector3:
	if path.is_empty():
		var r: Array = Game.world.city.random_walk(global_position, node)
		node = r[2]
		path = PackedVector3Array([r[1]])
	if Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 1.0: path.remove_at(0); return velocity * 0.9
	return _step(path[0], walk_spd * (1.8 if rig.fx.has("energizing") or rig.fx.has("athletic") else 1.0))

func go(p: Vector3, st := "goto") -> void:
	dest = p
	path = Game.world.city.path(global_position, p)
	state = st

func _follow(_d: float, sp: float) -> Vector3:
	if path.is_empty():
		state = "wait"; home = global_position; t = 0.0
		return Vector3.ZERO
	if Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 0.8: path.remove_at(0)
	return Vector3.ZERO if path.is_empty() else _step(path[0], sp)

func _wait(pd: float) -> void:
	rig.pose = "talk" if pd < 4.0 else "idle"
	if pd < 9.0 and not Game.player.crouch and not has_meta("tag"): _face(Game.player.global_position, get_physics_process_delta_time())

func _static(pd: float) -> void:
	if pd < 7.0: _face(Game.player.global_position, get_physics_process_delta_time())
	else: rotation.y = lerp_angle(rotation.y, home_rot, 0.05)
	if nm == "arms" and pd < 8.0 and Game.player.aiming_at(self) and not angry:
		angry = true
		weapon = "shotgun"
		hp = 220
		role = "goon"
		state = "chase"
		rig.hold(Props.get_mesh("shotgun"))
		say("You point that at ME?!")

func _flee() -> Vector3:
	if t > 9.0:
		state = "walk"; path = []
		return Vector3.ZERO
	var away := global_position - threat
	away.y = 0
	if role == "gremlin": return _step(global_position + away, 3.6)
	if path.is_empty() or _stuck > 0.5:
		_stuck = 0.0
		var best := -1.0
		var bp := global_position + away.normalized() * 10.0
		var id: int = Game.world.city.astar.get_closest_point(global_position)
		for n in Game.world.city.astar.get_point_connections(id):
			var p: Vector3 = Game.world.city.astar.get_point_position(n)
			if p.distance_to(threat) > best: best = p.distance_to(threat); bp = p
		path = PackedVector3Array([bp])
	if Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 1.2: path.remove_at(0); return velocity
	if is_on_wall(): _stuck += 0.02
	return _step(path[0], 4.6)

# --- fighting: cops, raid squad, goons and offended civilians
func _chase(delta: float, pd: float) -> Vector3:
	var P = Game.player
	if P.dead or P.busy:
		if role in ["goon", "civ", "rival"]: state = "walk"; angry = false
		return Vector3.ZERO
	var tp: Vector3 = P.global_position
	if _tick % 8 == 0:
		sees = can_see(tp + Vector3(0, 1.1, 0), 55.0, -1.0 if pd < 14 else 0.0)
		if sees:
			last_seen = tp
			if role in ["cop", "swat"]: Game.police.spotted()
	if role in ["cop", "swat"] and not raid:
		if Game.police.wanted == 0:
			state = "walk"; path = []; rig.pose = "idle"; _arrest = 0.0
			weapon = "baton"; rig.hold(Props.get_mesh("baton"))
			return Vector3.ZERO
		var want: String = ["baton", "baton", "m1911", "shotgun"][Game.police.wanted] if role == "cop" else "shotgun"
		if want != weapon: weapon = want; rig.hold(Props.get_mesh(want))
	if role == "goon" and pd > 60.0: return Vector3.ZERO
	var gun := weapon in ["m1911", "revolver", "shotgun"]
	rig.pose = "aim" if gun and sees and pd < 30 else "guard" if pd < 8 else "idle"
	if pd < 9.0 and sees: _face(tp, delta)
	if gun and sees and pd < (13.0 if weapon == "shotgun" else 26.0):
		_face(tp, delta)
		if cool <= 0.0 and P.stun <= 0.0 or cool <= -0.6: _shoot(pd)
		var strafe := global_basis.x * sin(t * 1.3 + float(get_instance_id() % 7)) * 1.6
		return strafe + (_step(tp, 1.6) if pd > 9.0 else Vector3.ZERO)
	if role == "cop" and Game.police.wanted == 1:
		if sees and pd < 8.5 and pd > 2.0 and cool <= 0.0 and P.vehicle == null:
			cool = 5.0
			Sfx.at("taser", global_position, 1.0)
			if randf() < 0.55:
				P.taser()
				Fx.puff(tp + Vector3.UP, Vector3.UP, 0.3, 0.3, Color(0.6, 0.9, 1.6, 0.8))
		if pd < 1.9:
			_arrest += delta * (2.2 if P.stun > 0 else 1.0)
			Game.hud.progress("Being arrested - mash JUMP to break free", _arrest / 2.2)
			if P.break_free: _arrest = 0.0; P.break_free = false; cool = 1.6; P.push((tp - global_position).normalized() * 6.0)
			if _arrest > 2.2: _arrest = 0.0; Game.police.bust()
			return Vector3.ZERO
		if _arrest > 0.0: _arrest = maxf(0.0, _arrest - delta); Game.hud.progress("", -1)
	elif pd < 1.9 and P.vehicle == null and role == "gremlin":
		Game.events.steal(self)
		return Vector3.ZERO
	elif pd < 1.9 and P.vehicle == null:
		if cool <= 0.0:
			cool = 0.9
			rig.swing()
			Sfx.at("swing", global_position, 0.7)
			P.hurt({"machete": 22, "bat": 14, "baton": 11}.get(weapon, 7) * randf_range(0.8, 1.2), global_position)
		return Vector3.ZERO
	var goal: Vector3 = last_seen if last_seen != Vector3.ZERO else tp
	var sp := 4.7 if role != "civ" else 4.0
	if raid: goal = tp
	if sees or global_position.distance_to(goal) < 13.0:
		if is_on_wall():
			_stuck += delta
			if _stuck > 0.4:
				if _stuck > 1.6: _stuck = 0.0
				return (_step(goal, sp).rotated(Vector3.UP, 1.3 if int(t) % 2 == 0 else -1.3))
		else: _stuck = maxf(0.0, _stuck - delta)
		if not sees and global_position.distance_to(goal) < 1.5: last_seen = goal + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
		return _step(goal, sp)
	if path.is_empty() or t > 2.5:
		t = 0.0
		path = Game.world.city.path(global_position, goal)
	if not path.is_empty() and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 1.2: path.remove_at(0)
	return _step(path[0], sp) if not path.is_empty() else Vector3.ZERO

func _shoot(pd: float) -> void:
	var w: Dictionary = Data.WEAPONS[weapon]
	cool = randf_range(0.7, 1.5) + (0.7 if weapon == "shotgun" else 0.0)
	var muzzle := eye() - global_basis.z * 0.7 + global_basis.x * 0.15
	var aim: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	Fx.muzzle(muzzle, (aim - muzzle).normalized(), 0.8)
	Sfx.at(w.snd, global_position, 0.9)
	var ps: float = Game.player.velocity.length() if Game.player.vehicle == null else absf(Game.player.vehicle.spd)
	var acc := clampf(0.72 - pd * 0.018 - ps * 0.045, 0.08, 0.75)
	if randf() < acc: Game.player.hurt((17.0 if weapon == "shotgun" else 12.0) * randf_range(0.8, 1.2) * clampf(1.2 - pd / 40.0, 0.4, 1.0), global_position)
	else:
		var d := (aim - muzzle).normalized() + Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.08), randf_range(-0.08, 0.08))
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(muzzle, muzzle + d * 45.0, 1))
		if r: Fx.impact(r.position, r.normal)

# --- stop-and-search
func _search(_delta: float, pd: float) -> Vector3:
	_face(Game.player.global_position, _delta)
	if pd > 13.0:
		say("HEY! Get back here!")
		Game.police.raise(1)
		state = "chase"
		return Vector3.ZERO
	if pd > 2.0: return _step(Game.player.global_position, 3.4)
	Game.police.begin_search(self)
	state = "wait"
	return Vector3.ZERO

# --- employees
func _work(delta: float) -> Vector3:
	var prop: Property = Game.world.props[pid]
	if staff.is_empty(): return Vector3.ZERO
	if staff.get("jail", 0) >= Game.S.day: visible = false; return Vector3.ZERO
	if job.is_empty():
		rig.pose = "idle"
		if _tick % 60 == 0: job = Game.sim.find_job(pid, staff)
		if job.is_empty():
			if global_position.distance_to(home) > 0.6: return _step(home, 1.6)
			return Vector3.ZERO
		t = 0.0
	var spot: Vector3 = home
	if job.slot >= 0: spot = prop.slot_pos[job.slot] + Vector3(0, 0, prop.f * 0.95)
	elif job.label == "Sweeping": spot = prop.c + Vector3(sin(float(_tick / 200)) * prop.sx * 0.3, 0, cos(float(_tick / 170)) * prop.sz * 0.25)
	else: spot = prop.shelf_pos + Vector3(-0.2, 0, -prop.f * 0.9)
	if global_position.distance_to(spot) > 0.5 and t < 9.0:
		return _step(spot, 2.2)
	if rig.pose != "work":
		rig.pose = "work"; t = 10.0
		_face(prop.slot_pos[job.slot] if job.slot >= 0 else prop.c, 1.0)
		say(job.label, 1.6)
	if t > 10.0 + job.dur:
		job.do.call()
		job = {}
		rig.pose = "idle"
	return Vector3.ZERO
