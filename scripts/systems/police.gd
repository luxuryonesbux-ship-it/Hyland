class_name Police
extends Node
## Detection meter, wanted level, searches, checkpoints, raids, cartel ambushes, arrests.

var wanted := 0              # 0..3
var meter := 0.0             # 0..1 "?"
var lost := 0.0
var searching := false
var _cd := 0.0
var _wave := 0.0
var cruisers: Array = []
var checkpoints: Array = []  # [{pos, npcs}]
# raid
var raid := {}               # {pid, phase, t, left}
var _next_search := 60.0
var _ambush := 240.0

func _ready() -> void:
	Game.police = self

func spotted() -> void: lost = 0.0

func suspicious() -> float:
	var P = Game.player
	if P == null or P.dead or P.busy: return 0.0
	var h = Game.held()
	var s := 0.0
	if P.vehicle == null and h != null:
		if h.id == "prod": s = 0.9
		elif Data.WEAPONS.has(h.id): s = 1.0 if Data.WEAPONS[h.id].k == "gun" else 0.55
	if P.dealing > 0.0: s = maxf(s, 1.3)
	if Game.is_night() and Game.world.inside_prop(P.global_position) == "" and P.vehicle == null: s = maxf(s, 0.45)
	if s > 0.0:
		if P.crouch: s *= 0.6
		if P.has_fx("sneaky"): s *= 0.5
		if P.has_fx("glowing") or P.has_fx("bright_eyed"): s *= 1.3
	return s

func _physics_process(delta: float) -> void:
	if not Game.running or Game.player == null or Game.player.dead: return
	_raid(delta)
	_cd -= delta
	if Engine.get_physics_frames() % 6 != 0: return
	var dt := delta * 6.0
	var P = Game.player
	var sus := suspicious()
	var seen := false
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or not (n.role in ["cop", "swat"]): continue
		if wanted > 0 and n.state != "chase" and n.global_position.distance_to(P.global_position) < 70.0:
			n.state = "chase"; n.last_seen = P.global_position; n.path = []
		if wanted == 0 and sus > 0.0 and n.can_see(P.global_position + Vector3(0, 1.2, 0), 24.0 if not Game.is_night() else 20.0, 0.2):
			seen = true
			var d: float = n.global_position.distance_to(P.global_position)
			meter += dt * sus * clampf(1.5 - d / 20.0, 0.3, 1.4) * 0.42
			n._face(P.global_position, dt)
	if wanted == 0:
		if not seen: meter = maxf(0.0, meter - dt * 0.22)
		if meter >= 1.0:
			meter = 0.0
			raise(1)
			Game.S.heat = minf(100.0, Game.S.heat + 6.0)
		_next_search -= dt
		if _next_search <= 0.0 and sus == 0.0 and not searching and raid.is_empty(): _try_search()
	else:
		lost += dt
		if lost > 9.0 + wanted * 7.0:
			wanted -= 1 if wanted == 1 else wanted
			lost = 0.0
			_clear()
			Game.say("You lost them. Stay low.", Color("a8f08a"))
		_wave -= dt
		if _wave <= 0.0 and raid.is_empty(): _reinforce()
	_ambush -= dt
	if _ambush <= 0.0:
		_ambush = randf_range(260, 520)
		if Game.S.lvl >= 6 and randf() < 0.35 and wanted == 0 and Game.world.inside_prop(P.global_position) == "": ambush()

func raise(lv: int) -> void:
	lv = clampi(lv, 0, 3)
	lost = 0.0
	if lv <= wanted: return
	if wanted == 0: _wave = 5.0
	wanted = lv
	Sfx.play("wanted")
	Game.haptic(120, 1.0)
	Game.say(["", "WANTED: Under arrest. Run or surrender.", "WANTED: Armed response!", "WANTED: Lethal force authorized!"][lv], Color("ff6a5a"))

func crime(kind: String, pos: Vector3, victim = null) -> void:
	if not raid.is_empty(): Game.S.heat = minf(100.0, Game.S.heat + 1.0)
	var vr: String = victim.role if victim else ""
	if vr in ["goon", "rival", "gremlin"] and kind != "shots": return
	var cop_near := false
	var wit := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if not n.alive or n == victim: continue
		var d: float = n.global_position.distance_to(pos)
		if n.role in ["cop", "swat"] and d < (75.0 if kind == "shots" else 35.0): cop_near = true
		elif n.role == "civ" and d < 28.0:
			wit += 1
			n.scare(pos)
	Game.S.heat = minf(100.0, Game.S.heat + {"shots": 0.25, "assault": 1.2, "kill": 6.0, "theft": 3.0, "vandal": 2.0}.get(kind, 1.0))
	if vr in ["cop", "swat"]: raise(3 if kind == "kill" else 2); return
	if cop_near or randf() < wit * {"shots": 0.03, "assault": 0.12, "kill": 0.4, "theft": 0.2, "vandal": 0.1}.get(kind, 0.1):
		raise({"shots": 2, "assault": 1, "kill": 3 if wanted >= 2 else 2, "theft": 1, "vandal": 1}.get(kind, 1))

func _reinforce() -> void:
	_wave = 16.0 - wanted * 3.0
	var cops := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.alive and n.role in ["cop", "swat"] and n.global_position.distance_to(Game.player.global_position) < 80: cops += 1
	if cops >= 2 + wanted * 2: return
	cruisers = cruisers.filter(func(c): return is_instance_valid(c))
	if cruisers.size() >= 3: return
	var pp: Vector3 = Game.player.global_position
	var best := Vector2i.ZERO
	var bd := 1e9
	for i in Data.COLS + 1:
		for j in Data.ROWS + 1:
			var d := absf(Vehicle.cross_pos(Vector2i(i, j)).distance_to(pp) - 85.0) + randf() * 25.0
			if d < bd: bd = d; best = Vector2i(i, j)
	var v := Vehicle.new()
	Game.world.add_child(v)
	v.setup("duchess", Color("1f2937"), true)
	var dir := Vector2i(1 if best.x == 0 else -1, 0)
	if absf(pp.z - Vehicle.cross_pos(best).z) > absf(pp.x - Vehicle.cross_pos(best).x): dir = Vector2i(0, 1 if pp.z > Vehicle.cross_pos(best).z else -1)
	elif best.x > 0 and best.x < Data.COLS: dir = Vector2i(1 if pp.x > Vehicle.cross_pos(best).x else -1, 0)
	if best.y + dir.y < 0 or best.y + dir.y > Data.ROWS or best.x + dir.x < 0 or best.x + dir.x > Data.COLS: dir = -dir
	v.start_ai("cop", best, dir)
	v.siren_on = true
	v.set_meta("resp", true)
	cruisers.append(v)
	Sfx.play("siren", -8)

func _process(_d: float) -> void:
	for c in cruisers:
		if not is_instance_valid(c) or not c.has_meta("resp"): continue
		if not c.stopped and Game.player and c.global_position.distance_to(Game.player.global_position) < 24.0:
			c.stopped = true
			for s in [-1.0, 1.0]:
				var n: NPC = Game.world.pop.spawn("cop", c.global_position + c.global_basis.x * s * 1.9)
				n.state = "chase"
				n.last_seen = Game.player.global_position
			if wanted == 3:   # roadblock dressing
				for k in 2: MeshKit.inst(Props.get_mesh("barrier"), c, Vector3((k * 2 - 1) * 2.6, 0, -1.0))

func _clear() -> void:
	meter = 0.0
	for c in cruisers:
		if is_instance_valid(c):
			c.siren_on = false
			get_tree().create_timer(12.0).timeout.connect(func(): if is_instance_valid(c) and c.driver == null: c.queue_free())
	cruisers = []

# ------------------------------------------------------------------ stop and search
func _try_search() -> void:
	_next_search = randf_range(45, 100)
	var P = Game.player
	if P.vehicle != null or Game.world.inside_prop(P.global_position) != "": return
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role == "cop" and n.alive and n.state == "walk" and n.global_position.distance_to(P.global_position) < 11.0 and n.can_see(P.global_position + Vector3.UP, 12.0, -0.3):
			n.state = "search"
			n.say("Hold it. Random search.")
			Game.say("A cop wants to search you. Stay put, or run.", Color("ffd24a"))
			return

func begin_search(cop: NPC) -> void:
	if searching: return
	searching = true
	Game.hud.open_search(cop)

func finish_search(cop: NPC, hidden: int) -> void:
	searching = false
	var bad := false
	for i in Game.S.inv.size():
		var s = Game.S.inv[i]
		if s == null or i == hidden: continue
		if s.id == "prod" or Data.WEAPONS.has(s.id): bad = true
	if bad:
		if is_instance_valid(cop): cop.say("Well, well, well.")
		raise(1)
	else:
		if is_instance_valid(cop):
			cop.say("Fine. Move along.")
			cop.state = "walk"; cop.path = []
			cop.rig.pose = "idle"
		Game.add_xp(10)

func bust() -> void:
	var P = Game.player
	if P.dead or P.busy: return
	var S: Dictionary = Game.S
	var lost_n := 0
	for i in S.inv.size():
		var s = S.inv[i]
		if s != null and (s.id == "prod" or Data.WEAPONS.has(s.id)):
			lost_n += s.n; S.inv[i] = null
	var fine := mini(int(S.cash), 100 + int(S.lvl) * 60 + int(wanted) * 150)
	S.cash -= fine
	wanted = 0
	_clear()
	if not raid.is_empty(): _raid_lost()
	Game.world.fade_event("BUSTED", "Fine: %s. Confiscated: %d items." % [Game.money(fine), lost_n], func():
		Game.sleep()
		P.teleport(Game.world.city.spots.police))

# ------------------------------------------------------------------ raids
func raid_roll(h: int) -> void:
	# Called once per in-game hour from 6 PM; the per-day chance lands between 2 and 5 percent.
	var S: Dictionary = Game.S
	if not raid.is_empty() or S.raid_cd > 0 or h > 27: return
	var big: bool = S.props.bungalow.own or S.props.barn.own or S.props.ware.own
	if S.heat < 45.0 and not big: return
	var daily := clampf(0.02 + S.heat * 0.0003, 0.02, 0.05)
	if randf() < daily / 10.0: start_raid()

func start_raid(pid := "") -> void:
	if pid == "":
		var here: String = Game.world.inside_prop(Game.player.global_position)
		var own: Array = Game.S.props.keys().filter(func(k): return Game.S.props[k].own)
		if own.is_empty(): return
		pid = here if here != "" and Game.S.props[here].own else own[-1]
	raid = {"pid": pid, "phase": 0, "t": randf_range(30, 45), "left": 0, "squad": []}
	Game.text_msg("Unknown Number", "Cops are rolling on %s RIGHT NOW. Stash it, run, or get ready." % Data.PROPS[pid].n)
	Sfx.play("wanted")
	Sfx.play("siren", -14)
	Game.haptic(200, 1.0)

func _raid(delta: float) -> void:
	if raid.is_empty(): return
	raid.t -= delta
	var prop: Property = Game.world.props[raid.pid]
	var near: bool = Game.player.global_position.distance_to(prop.c) < 45.0
	match raid.phase:
		0:
			Game.hud.raid_banner("RAID ON %s IN %d" % [Data.PROPS[raid.pid].n.to_upper(), ceil(raid.t)])
			if int(raid.t * 2) % 14 == 0 and _cd <= 0.0: _cd = 3.0; Sfx.at("siren", prop.c, 1.0)
			if raid.t <= 0.0:
				raid.phase = 1
				raid.t = 75.0
				Sfx.at("boom", prop.door.global_position, 1.0)
				Fx.boom(prop.door.global_position + Vector3(0, 0, prop.f * 1.5), 0.1)
				var n := 4 + mini(4, Game.S.lvl / 10)
				raid.left = n
				for k in n:
					var s: NPC = Game.world.pop.spawn("swat", prop.door.global_position + Vector3((k % 3 - 1) * 1.1, 0, prop.f * (2.5 + (k / 3) * 1.4)))
					s.raid = true
					s.state = "chase"
					s.last_seen = prop.c
					s.cool = randf_range(1.2, 3.0)      # a beat to react before the shooting starts
					var fl := SpotLight3D.new()
					fl.position = Vector3(0.15, 1.3, -0.4)
					fl.spot_range = 14.0; fl.spot_angle = 22.0; fl.light_energy = 3.0
					fl.visible = k < 2
					s.add_child(fl)
					var bm := MeshKit.new()
					bm.cyl(Vector3.ZERO, Vector3(0, 0, -6), 0.04, 0.9, Color.WHITE, 9, false)
					MeshKit.inst(bm.mesh(), s, Vector3(0.15, 1.3, -0.4), false).material_override = MeshKit.glow(Color("eaf4ff"), 0.9, 0.08)
					raid.squad.append(s)
				raise(2)
				if near: Game.say("BREACH! Fight, slip out, or surrender (hold still next to them).", Color("ff6a5a"))
		1:
			Game.hud.raid_banner("RAID: %d OFFICERS LEFT" % raid.left)
			lost = 0.0
			if raid.left <= 0:
				Game.say("Raid repelled!", Color("a8f08a"))
				Game.S.stats.raids += 1
				Game.S.heat = minf(100.0, Game.S.heat + 25.0)
				Game.earn(1500 + Game.S.lvl * 80)
				for it in ["ammo_sho", "ammo_pis"]: Game.add_item(Game.mk(it, 3), false)
				Game.add_xp(300)
				Game.quest("raid")
				_raid_end()
				raise(3)
			elif raid.t <= 0.0 or not near:
				if not near: raid.t -= delta * 3.0
				if raid.t <= 0.0:
					_raid_lost()
					Game.quest("raid")

func raid_down() -> void:
	if not raid.is_empty(): raid.left -= 1

func _raid_lost() -> void:
	var p: Dictionary = Game.S.props[raid.pid]
	var gone := 0
	for i in p.slots.size():
		if p.slots[i] != null and not Data.STATIONS[p.slots[i].t].has("proof") and randf() < 0.35: p.slots[i] = null; gone += 1
	for i in p.stash.size():
		if p.stash[i] != null and (p.stash[i].id == "prod" or randf() < 0.4): gone += p.stash[i].n; p.stash[i] = null
	for s in p.staff: s.jail = Game.S.day + 1
	Game.text_msg("Unknown Number", "They cleaned out %s. %d items seized.%s" % [Data.PROPS[raid.pid].n, gone, " Your crew is in a cell until tomorrow. Bail is in the Properties app." if not p.staff.is_empty() else ""])
	Game.S.heat = maxf(0.0, Game.S.heat - 40.0)
	_raid_end()

func _raid_end() -> void:
	for s in raid.get("squad", []):
		if is_instance_valid(s) and s.alive: s.queue_free()
	Game.prop_changed.emit(raid.pid)
	raid = {}
	Game.S.raid_cd = randi_range(4, 7)
	Game.hud.raid_banner("")

# ------------------------------------------------------------------ rival crew
func ambush() -> void:
	var P = Game.player
	if Game.S.beat or Game.S.day < Game.S.truce or P.global_position.y < -10.0: return
	var n = 1 + randi() % (2 + Game.S.lvl / 15)
	var a := randf() * TAU
	for k in n:
		var g: NPC = Game.world.pop.spawn("goon", Game.world.city.astar.get_point_position(Game.world.city.astar.get_closest_point(P.global_position + Vector3(cos(a), 0, sin(a)) * 32.0)) + Vector3(k * 1.2, 0, 0))
		g.last_seen = P.global_position
		if k == 0: g.say("The Marmaduke Boys send their regards!", 5.0)
	Game.say("Rival crew ambush!", Color("ff9b5a"))
	Sfx.play("wanted")
