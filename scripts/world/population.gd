class_name Population
extends Node
## Keeps a small bubble of people and cars alive around the player.

var _t := 0.0
var civs := 15
var cars := 6

func spawn(role: String, pos: Vector3, name_ := "", seed_ := -1) -> NPC:
	var n := NPC.new()
	n.setup(role, seed_ if seed_ >= 0 else randi(), name_)
	Game.world.add_child(n)
	n.global_position = pos
	n.home = pos
	n.rotation.y = randf() * TAU
	return n

func find(name_: String) -> NPC:
	for n in get_tree().get_nodes_in_group("npc"):
		if n.nm == name_ and n.alive: return n
	return null

func _ring(mn: float, mx: float) -> Vector3:
	var pp: Vector3 = Game.player.global_position
	for k in 12:      # aim for a point in the ring, then snap it to the nearest pavement corner
		var a := randf() * TAU
		var p: Vector3 = Game.world.city.astar.get_point_position(Game.world.city.astar.get_closest_point(Vector3(pp.x, 0, pp.z) + Vector3(cos(a), 0, sin(a)) * lerpf(mn, mx, randf())))
		var d := p.distance_to(pp)
		if d > mn and d < mx: return p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	return Vector3.INF

func reset() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role in ["civ", "cop", "swat", "goon", "rival", "gremlin"]: n.queue_free()

func _process(delta: float) -> void:
	if Game.player == null: return
	_t -= delta
	if _t > 0.0: return
	_t = 0.45
	var pp: Vector3 = Game.player.global_position
	if pp.y < -10.0: return
	var night := Game.is_night()
	var nc := 0
	var np := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role in ["clerk", "staff", "dealer"]: continue
		var d: float = n.global_position.distance_to(pp)
		if n.alive:
			if n.raid: continue
			if d > 105.0 and n.order.is_empty(): n.queue_free(); continue
			if n.role == "civ": nc += 1
			elif n.role == "cop": np += 1
		elif n.t > 45.0 or d > 90.0:
			if is_instance_valid(n.rag): Fx.rags.erase(n.rag); n.rag.queue_free()
			n.queue_free()
	var want := int(civs * (0.45 if night else 1.0) * (0.6 if Game.weather in Events.RAINY else 1.0))
	for k in 2:
		if nc >= want: break
		var p := _ring(28.0 if Game.running else 0.0, 88.0)
		if p == Vector3.INF: break
		var did: String = Data.district_at(p).id
		var nm := ""
		var sd := -1
		if randf() < 0.55:
			var names: Array = Data.CUST_NAMES[did]
			var c: String = names[randi() % names.size()]
			if find(c) == null and Game.S.cust[c].dead < Game.S.day: nm = c; sd = absi(hash(c))
		spawn("civ", p, nm, sd)
		nc += 1
	var dist := Data.district_at(pp)
	var wp: int = {"north": 2, "west": 2, "down": 3, "docks": 3, "burbs": 3, "up": 4}[dist.id] + (3 if night else 0)
	if np < wp:
		var p := _ring(34.0, 88.0)
		if p != Vector3.INF: spawn("cop", p)
	# customers with accepted orders head for the meeting point during their window
	for o in Game.S.orders:
		if o.st != "ok" or o.day != Game.S.day or o.w != Game.window_now(): continue
		var n := find(o.c)
		var mp := meet_pos(o)
		if n == null:
			if mp.distance_to(pp) < 100.0: n = spawn("civ", mp, o.c, absi(hash(o.c))); n.state = "wait"
			else: continue
		if n.order.is_empty():
			n.order = o
			if n.state in ["walk", "wait"]:
				if n.global_position.distance_to(mp) > 70.0: n.global_position = mp; n.state = "wait"
				else: n.go(mp)
		elif n.state == "walk": n.go(mp)
	var ct := 0
	for v in get_tree().get_nodes_in_group("car"):
		if v.ai == "traffic" or (v.ai == "cop" and not v.has_meta("resp")):
			ct += 1
			if v.global_position.distance_to(pp) > 125.0: v.queue_free()
		elif v.ai == "" and v.owned < 0 and v.driver == null and v.global_position.distance_to(pp) > 80.0: v.queue_free()
	if ct < (cars if not night else 4):
		var g := Vector2i(clampi(roundi((pp.x + Data.HX) / Data.S) + randi_range(-2, 2), 0, Data.COLS), clampi(roundi((pp.z + Data.HZ) / Data.S) + randi_range(-2, 2), 0, Data.ROWS))
		var d := Vehicle.cross_pos(g).distance_to(pp)
		if d > 60.0 and d < 118.0:
			var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].filter(func(q): var e: Vector2i = g + q; return e.x >= 0 and e.y >= 0 and e.x <= Data.COLS and e.y <= Data.ROWS)
			var v := Vehicle.new()
			Game.world.add_child(v)
			var cop: bool = randf() < (0.35 if night else 0.12)
			v.setup("duchess" if cop else ["rust", "rust", "grunt", "moose", "haul", "duchess"][randi() % 6], Color("1f2937") if cop else [Color("7aa05a"), Color("a83c32"), Color("d9d4c6"), Color("38546e"), Color("5a5f66"), Color("c98a2e"), Color("4ab0a8")][randi() % 7], cop)
			v.start_ai("cop" if cop else "traffic", g, dirs[randi() % dirs.size()])

func meet_pos(o: Dictionary) -> Vector3:
	var l: Array = Game.world.city.meet[Game.S.cust[o.c].d]
	return l[int(o.loc) % l.size()]
