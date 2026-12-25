extends Node3D
## Root scene: builds everything, runs day/night, and owns world-level interactions.

var city: City
var pop: Population
var props := {}
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var lamp_l: Array[OmniLight3D] = []
var interacts: Array = []        # {p, r, t: Callable, f: Callable, alt: Callable}
var litter: Array = []
var drop_nodes: Array = []
var player: Player
var hud: HUD
var menu_cam: Camera3D
var _lt := 0.0
var rain_mm: MultiMeshInstance3D
var broken_nodes := {}
var grass: Grass
var sewer: Sewer
var events: Events
var wx := {"grey": 0.0, "fog": 0.0042, "wet": 0.0, "rain": 0.0}
var _amb := 1.0

func _ready() -> void:
	Game.world = self
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud = HUD.new()
	add_child(hud)
	hud.loading("Paving roads...")
	await get_tree().process_frame
	await get_tree().process_frame
	_environment()
	city = City.new()
	add_child(city)
	city.build()
	hud.loading("Digging sewers...")
	await get_tree().process_frame
	sewer = Sewer.new()
	add_child(sewer)
	sewer.build(city)
	hud.loading("Furnishing motels...")
	await get_tree().process_frame
	for id in Data.PROPS:
		var p := Property.new()
		add_child(p)
		p.build(id, city)
		props[id] = p
	Fx.setup(self)
	add_child(Sim.new())
	add_child(Police.new())
	pop = Population.new()
	add_child(pop)
	hud.loading("Hiring weirdos...")
	await get_tree().process_frame
	_clerks()
	_litter()
	_rain()
	grass = Grass.new()
	add_child(grass)
	grass.setup(self)
	_interactions()
	events = Events.new()
	add_child(events)
	events.register()
	player = Player.new()
	add_child(player)
	player.teleport(props.motel.c + Vector3(1.6, 0, props.motel.f * 12.0))
	menu_cam = Camera3D.new()
	menu_cam.far = 600
	menu_cam.fov = 55
	add_child(menu_cam)
	menu_cam.current = true
	Game.clock = 1115.0
	apply_settings()
	hud.main_menu()

func start(cont: bool) -> void:
	if cont and Game.load_game():
		pass
	else:
		Game.new_state()
	pop.reset()
	for v in get_tree().get_nodes_in_group("car"): v.queue_free()
	for id in props: props[id].refresh_owner()
	player.hp = 100.0
	player.dead = false
	player.rebuild_look()
	if Game.S.pos != null: player.teleport(Game.S.pos[0], Game.S.pos[1])
	else: player.teleport(props.motel.c + Vector3(1.6, 0, props.motel.f * (props.motel.sz * 0.5 + 6.0)), 0.0 if props.motel.f > 0 else PI)
	player.pitch = 0.0
	player.cam.current = true
	Game.running = true
	spawn_cars()
	respawn_staff()
	refresh_drops()
	Game.changed.emit()
	Game.quest_changed.emit()
	events.begin()
	for k in 30: _lt = 0.0; _sky(Game.clock)
	hud.in_game()

func apply_settings() -> void:
	var s: Dictionary = Game.settings
	Engine.max_fps = s.fps
	get_viewport().scaling_3d_scale = s.scale
	var pr: int = s.preset
	sun.shadow_enabled = s.shadows and pr > 0
	sun.directional_shadow_max_distance = [0.0, 48.0, 75.0][pr]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][pr]
	pop.civs = [8, 15, 20][pr]
	pop.cars = [4, 6, 8][pr]
	for i in lamp_l.size(): lamp_l[i].set_meta("on", i < [2, 4, 5][pr])
	if grass: grass.set_quality(pr)
	for b in city.blocks: b.visibility_range_end = [230.0, 310.0, 380.0][pr]
	Sfx.volume()

# ------------------------------------------------------------------ sky + light
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	sky = ShaderMaterial.new()
	sky.shader = load("res://shaders/sky.gdshader")
	sk.sky_material = sky
	sk.radiance_size = Sky.RADIANCE_SIZE_32
	sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.tonemap_white = 1.7
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 2.6
	sun.shadow_blur = 1.2
	add_child(sun)
	for i in 5:
		var l := OmniLight3D.new()
		l.omni_range = 11.0
		l.light_color = Color("ffb765")
		l.omni_attenuation = 1.1
		l.visible = false
		l.set_meta("on", true)
		add_child(l)
		lamp_l.append(l)

# minute, top, mid, horizon, sun colour, sun energy, ambient, ambient energy, fog, night
const KEYS := [
	[360, "4a5d86", "c79a8c", "f2b98a", "ffc9a0", 0.75, "a99aa6", 0.6, "d8a78c", 0.25],
	[450, "5f8fc4", "b9cbd6", "f0d9b8", "fff0d8", 1.15, "b4bcc6", 0.72, "cfd0c8", 0.0],
	[720, "4f8acb", "a9c8dd", "dfe6e2", "fffaf0", 1.35, "b8c4d0", 0.8, "c8d3d6", 0.0],
	[960, "5389c4", "b4c8d2", "e6e2d0", "fff2dc", 1.32, "b9c0c6", 0.78, "ccd0c8", 0.0],
	[1050, "5b86b8", "d0c6b0", "f4d2a0", "ffe4b8", 1.22, "c0b8ac", 0.72, "dcc8a6", 0.0],
	[1110, "6d7f9f", "eeb48a", "ffb878", "ffb878", 1.0, "c4a494", 0.62, "e8b088", 0.12],
	[1190, "4a4f78", "c97b6d", "ff9a5c", "ff8f58", 0.55, "9a8494", 0.52, "c08470", 0.6],
	[1260, "161d36", "2f3a5c", "56506a", "8fa4d8", 0.28, "56648c", 0.46, "3a4260", 1.0],
	[1500, "0a1024", "182240", "2c3654", "8fa4e0", 0.26, "46567e", 0.42, "26304c", 1.0],
	[1680, "141c38", "2c3a5e", "5a5a78", "9fb0e0", 0.26, "50608a", 0.44, "38405e", 1.0],
]

func _sky(m: float) -> void:
	var a: Array = KEYS[0]
	var b: Array = KEYS[0]
	for i in KEYS.size() - 1:
		if m >= KEYS[i][0]: a = KEYS[i]; b = KEYS[i + 1]
	var t := clampf((m - a[0]) / maxf(1.0, b[0] - a[0]), 0.0, 1.0)
	var c := func(i: int) -> Color: return Color(a[i]).lerp(Color(b[i]), t)
	var f := func(i: int) -> float: return lerpf(a[i], b[i], t)
	var to: Array = {"clear": [0.0, 0.0046, 0.0, 0.0], "overcast": [0.55, 0.0062, 0.0, 0.0], "fog": [0.45, 0.02, 0.1, 0.0], "drizzle": [0.6, 0.0075, 0.6, 0.35], "rain": [0.72, 0.0095, 1.0, 0.75], "storm": [0.92, 0.012, 1.0, 1.0]}[Game.weather]
	var i_ := 0
	for k in wx: wx[k] = lerpf(wx[k], to[i_], 0.09); i_ += 1      # weather rolls in instead of snapping
	var grey: float = wx.grey
	var gc := Color("9aa3a8").darkened(f.call(9) * 0.75)
	var hor: Color = c.call(3).lerp(gc, grey)
	sky.set_shader_parameter("top", c.call(1).lerp(gc.darkened(0.2), grey))
	sky.set_shader_parameter("mid", c.call(2).lerp(gc, grey))
	sky.set_shader_parameter("hor", hor)
	sky.set_shader_parameter("ground", c.call(8).lerp(gc, grey).darkened(0.2))
	sky.set_shader_parameter("stars", smoothstep(0.7, 1.0, f.call(9)) * (1.0 - grey))
	sky.set_shader_parameter("cloud", 0.35 + grey * 0.7)
	var night: float = f.call(9)
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("wet", wx.wet)
	sun.light_color = c.call(4).lerp(gc.lightened(0.3), grey * 0.6)
	sun.light_energy = f.call(5) * 0.92 * (1.0 - grey * 0.55)
	env.ambient_light_color = c.call(6).lerp(gc, grey * 0.4)
	env.ambient_light_energy = f.call(7) * (0.84 + 0.55 * night)
	env.fog_light_color = c.call(8).lerp(gc, grey)
	env.fog_density = wx.fog
	_amb = env.ambient_light_energy
	var under: bool = player != null and player.global_position.y < -10.0 and not menu_cam.current
	sun.visible = not under
	if under:
		env.ambient_light_color = Color("9aa585"); env.ambient_light_energy = 0.95; _amb = 0.95
		env.fog_light_color = Color("2c3628"); env.fog_density = 0.011
	var ang := remap(m, 330.0, 1230.0, 0.0, PI)
	if m > 1230.0: sun.rotation = Vector3(-0.95, 0.7, 0)
	else: sun.rotation = Vector3(-clampf(sin(ang), 0.16, 0.92), lerpf(-1.9, 1.9, ang / PI) + 0.35, 0)

# ------------------------------------------------------------------ frame
func _process(delta: float) -> void:
	if city == null or player == null: return
	_lt -= delta
	var cp := get_viewport().get_camera_3d().global_position
	if menu_cam.current:
		var a := Time.get_ticks_msec() * 0.00004
		var mc := Data.block_center(5, 6)
		menu_cam.position = mc + Vector3(cos(a) * 95, 24, sin(a) * 70)
		menu_cam.look_at(mc + Vector3(20, 5, -20))
		cp = Vector3(menu_cam.position.x, 0, menu_cam.position.z)
	if _lt <= 0.0:
		_lt = 0.4
		_sky(Game.clock)
		var night := clampf((Game.clock - 1130.0) / 90.0, 0.0, 1.0)
		var near: Array = []
		for p in city.lamps: near.append([p.distance_squared_to(cp), p])
		near.sort_custom(func(x, y): return x[0] < y[0])
		for i in lamp_l.size():
			lamp_l[i].visible = night > 0.02 and lamp_l[i].get_meta("on") and near[i][0] < 3600.0
			lamp_l[i].position = near[i][1] - Vector3(0, 0.3, 0)
			lamp_l[i].light_energy = 2.2 * night
	city.hills.position = Vector3(cp.x, 0, cp.z)
	if events and events.flash > 0.0: env.ambient_light_energy = _amb + events.flash * 2.4
	elif events: env.ambient_light_energy = _amb
	rain_mm.visible = wx.rain > 0.04 and cp.y > -10.0
	if rain_mm.visible: rain_mm.multimesh.visible_instance_count = int(700 * wx.rain)
	if rain_mm.visible: rain_mm.position = Vector3(cp.x, cp.y - fmod(Time.get_ticks_msec() * 0.016, 8.0), cp.z)

func inside_prop(p: Vector3) -> String:
	for id in props: if props[id].inside(p): return id
	return ""

func on_grass(p: Vector3) -> bool:
	if absf(p.x) > Data.HX or absf(p.z) > Data.HZ: return true
	var lx := fposmod(p.x + Data.HX, Data.S) - Data.S * 0.5
	var lz := fposmod(p.z + Data.HZ, Data.S) - Data.S * 0.5
	return absf(lx) < 28 and absf(lz) < 28 and not Data.district_at(p).id in ["down", "docks"]

func _rain() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var b := BoxMesh.new()
	b.size = Vector3(0.008, 0.55, 0.008)
	b.material = MeshKit.glow(Color("b8c8d8"), 0.8, 0.35)
	mm.mesh = b
	mm.instance_count = 700
	for i in 700: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf_range(-11, 11), randf_range(-4, 14), randf_range(-11, 11))))
	rain_mm = MultiMeshInstance3D.new()
	rain_mm.multimesh = mm
	rain_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_mm.visible = false
	add_child(rain_mm)

# ------------------------------------------------------------------ litter
func _litter() -> void:
	for i in 190:
		var id := randi() % (Data.COLS * Data.ROWS * 4)
		var p: Vector3 = city.astar.get_point_position(id) + Vector3(randf_range(-24, 24) if randf() < 0.5 else randf_range(-1, 1), 0.03, randf_range(-1.2, 1.2))
		var n := MeshKit.inst(Props.get_mesh(["litter", "litter2"][i % 2]), self, p, false)
		n.rotation.y = randf() * TAU
		n.visibility_range_end = 45.0
		n.scale = Vector3.ONE * 1.4
		litter.append(n)

func collect_litter(p: Vector3, r: float) -> void:
	if r <= 0.0 or player.vehicle: return
	var cap := 20 if Game.count("trash_bag") == 0 else 60
	for n in litter:
		if n.visible and n.position.distance_to(p) < r + 0.4:
			if Game.S.trash >= cap:
				Game.say("Trash is full (%d). Find a green recycler, or carry a Trash Bag." % cap, Color("ffd24a"))
				return
			n.visible = false
			Game.S.trash += 1
			Sfx.play("rustle", -4)
			Game.haptic(8, 0.3)
			hud.refresh()
			get_tree().create_timer(150.0).timeout.connect(func(): if is_instance_valid(n): n.visible = true)

func try_break(p: Vector3) -> bool:
	for set_ in [["atm", city.atms, 20, 80], ["vend", city.vends, 10, 40]]:
		for i in set_[1].size():
			var q: Vector3 = set_[1][i]
			if Vector2(q.x - p.x, q.z - p.z).length() < 1.5:
				var k := "%s%d" % [set_[0], i]
				if Game.S.broken.get(k, 0) >= 3:
					Game.say("Already busted. It gets fixed overnight."); return true
				Game.S.broken[k] = Game.S.broken.get(k, 0) + 1
				Sfx.play("smash" if Game.S.broken[k] >= 3 else "thud")
				Game.haptic(50, 1.0)
				Fx.add_shake(0.3)
				Fx.impact(q + Vector3(0, 1.1, 0.1), Vector3(0, 0.2, 1).normalized())
				if Game.S.broken[k] >= 3:
					Game.earn(randi_range(set_[2], set_[3]))
					Game.add_xp(5)
					Game.police.crime("vandal", q)
				return true
	return false

# ------------------------------------------------------------------ people with fixed jobs
func _clerk(id: String, nm: String) -> void:
	var sp: Array = city.spots["clerk_" + id]
	var n: NPC = pop.spawn("clerk", sp[0], nm, absi(hash(nm + "x")))
	n.home_rot = PI if sp[1] > 0 else 0.0
	n.rotation.y = n.home_rot

func _clerks() -> void:
	for id in Data.SHOPS: if id != "night": _clerk(id, Data.SHOPS[id].who)
	for id in Data.BIZ: _clerk(id, id)
	for id in Data.NIGHT_VENDORS: _clerk(id, id)
	for id in Data.DEALERS:
		var d := Data.district(Data.DEALERS[id].d)
		var hb := Data.heart(d)
		var c := Data.block_center(hb.x, hb.y) + Vector3(6.0, 0, 1.0)
		var n: NPC = pop.spawn("dealer", c, id, absi(hash(id)))
		n.home_rot = 0.6

func respawn_staff() -> void:
	for n in get_tree().get_nodes_in_group("npc"): if n.role == "staff": n.queue_free()
	for pid in Game.S.props:
		for st in Game.S.props[pid].staff: add_staff(pid, st)

func add_staff(pid: String, st: Dictionary) -> void:
	var p: Property = props[pid]
	var i: int = Game.S.props[pid].staff.find(st)
	var n: NPC = pop.spawn("staff", p.c + Vector3(-p.sx * 0.5 + 1.4 + (i % 6) * 0.9, 0, p.f * (p.sz * 0.5 - 2.2)), st.n, absi(hash(st.n)))
	n.staff = st
	n.pid = pid
	n.rig.look.shirt = Data.STAFF[st.r].c
	n.rig.apply_fx([])

func spawn_cars() -> void:
	for i in Game.S.cars.size():
		var c: Dictionary = Game.S.cars[i]
		var v := Vehicle.new()
		add_child(v)
		v.setup(c.id, Color(c.col))
		v.owned = i
		v.global_position = c.pos
		v.rotation.y = c.rot

func buy_car(id: String) -> void:
	var sp: Vector3 = city.spots.auto + Vector3(6.5, 0, Data.lot_face(Data.SHOPS.auto.lot) * 4.0)
	Game.S.cars.append({"id": id, "col": Data.VEHICLES[id].c.to_html(false), "trunk": _nulls(Data.VEHICLES[id].slots), "pos": sp, "rot": 0.0})
	var v := Vehicle.new()
	add_child(v)
	v.setup(id, Data.VEHICLES[id].c)
	v.owned = Game.S.cars.size() - 1
	v.global_position = sp

func _nulls(n: int) -> Array:
	var a: Array = []
	for i in n: a.append(null)
	return a

func refresh_drops() -> void:
	for n in drop_nodes: n.queue_free()
	drop_nodes.clear()
	for d in Game.S.drops:
		if d.ready:
			var n := MeshKit.inst(Props.get_mesh("crate"), self, drop_pos(d.i))
			var b := MeshKit.new()
			b.cyl(Vector3.ZERO, Vector3(0, 9, 0), 0.25, 0.05, Color.WHITE, 8, false)
			MeshKit.inst(b.mesh(), n, Vector3.ZERO, false).material_override = MeshKit.glow(Color("7dffb0"), 1.0, 0.22)
			drop_nodes.append(n)

func drop_pos(i: int) -> Vector3:
	return Data.lot_center(Data.DROPS[i].lot) + Data.DROPS[i].o + Vector3(0, 0.03, 0)

# ------------------------------------------------------------------ fixed interactions
func _add(p: Vector3, r: float, t: Callable, f: Callable, alt := Callable()) -> void:
	interacts.append({"p": p, "r": r, "t": t, "f": f, "alt": alt})

func _interactions() -> void:
	for id in Data.SHOPS:
		if id == "night": continue
		var d: Dictionary = Data.SHOPS[id]
		_add(city.spots[id] + Vector3(0, 1.3, -Data.lot_face(d.lot) * 0.7), 2.6, func(): return "Shop at %s" % d.n if _open(d) else "Closed (opens %s)" % Game.clock_text(d.h[0]),
			func(): _use_shop(d.n, d.stock, id, _open(d)))
	for id in Data.NIGHT_VENDORS:
		var v: Dictionary = Data.NIGHT_VENDORS[id]
		_add(city.spots[id] + Vector3(0, 1.3, -Data.lot_face(Data.SHOPS.night.lot) * 0.7), 2.6, func(): return "Trade with %s" % v.n if _night_ok() else "Night Market: 6 PM - 4 AM, rank %s" % Data.lv_name(Data.NIGHT_LVL),
			func(): _use_shop(v.n, v.stock, id, _night_ok()))
	for id in Data.BIZ:
		_add(city.spots[id] + Vector3(0, 1.3, -Data.lot_face(Data.BIZ[id].lot) * 0.7), 2.6, func(): return ("Manage %s" if Game.S.biz[id].own else "Buy %s (" + Game.money(Data.BIZ[id].p) + ")") % Data.BIZ[id].n, func(): hud.panels.biz(id))
	for a in city.atms: _add(a + Vector3(0, 1.2, 0), 1.9, func(): return "Use ATM" if Game.S.broken.get("atm%d" % city.atms.find(a), 0) < 3 else "", func(): hud.panels.atm())
	for a in city.vends: _add(a + Vector3(0, 1.2, 0), 1.7, func(): return "Buy a snack ($3)" if Game.S.broken.get("vend%d" % city.vends.find(a), 0) < 3 else "", func():
		if Game.pay(3): player.hp = minf(100, player.hp + 12); player.stamina = 1.0; Sfx.play("munch"))
	for a in city.recyclers: _add(a + Vector3(0, 1.2, 0), 2.1, func(): return "Recycle %d trash (+%s)" % [Game.S.trash, Game.money(Game.S.trash * 2)] if Game.S.trash > 0 else "Cash-for-Trash (bring litter)", func():
		if Game.S.trash > 0: Game.earn(Game.S.trash * 2); Game.add_xp(Game.S.trash); Game.S.trash = 0; hud.refresh())
	_add(city.spots.bat + Vector3(0, 1.0, 0), 2.0, func(): return "" if Game.S.get("bat", false) else "Take the baseball bat", func():
		if Game.can_fit(Game.mk("bat")): Game.S.bat = true; Game.add_item(Game.mk("bat"), false))
	for id in props:
		var p: Property = props[id]
		_add(p.door.position + Vector3(0, 1.4, p.f * 0.4), 2.4, func(): return "" if Game.S.props[id].own else (events.manor_label() if p.def.has("beat") and not Game.S.beat else "Buy %s (%s%s)" % [p.def.n, Game.money(p.def.p), ", bank" if p.def.bank else ""]), func(): if p.def.has("beat") and not Game.S.beat: events.manor_use() else: buy_prop(id))
		_add(p.bed_pos + Vector3(0, 0.7, 0), 2.0, func(): return "" if not Game.S.props[id].own else ("Sleep until 6 AM" if Game.clock >= 1080 else "Too early to sleep (after 6 PM)"), func():
			if Game.clock < 1080: Sfx.play("deny"); return
			if Game.police.wanted > 0 or not Game.police.raid.is_empty(): Game.say("Not while the cops are after you.", Color("ff8a7a")); return
			fade_event("DAY %d" % (Game.S.day + 1), "Wages paid. Laundry settled. Coffee acquired.", func(): Game.sleep(); player.hp = 100.0))
		_add(p.shelf_pos + Vector3(0, 1.2, 0), 2.0, func(): return "Open storage" if Game.S.props[id].own else "", func(): hud.panels.storage("%s Storage" % p.def.n, Game.S.props[id].stash))
		if p.def.staff > 0: _add(p.case_pos + Vector3(0, 0.4, 0), 1.6, func(): return "Wage briefcase (%s)" % Game.money(Game.S.props[id].safe) if Game.S.props[id].own else "", func(): hud.panels.safe(id))
		for i in p.slot_pos.size():
			_add(p.slot_pos[i] + Vector3(0, 0.8, 0), 1.75, func(): return slot_label(id, i), func(): slot_use(id, i), func(): hud.panels.station(id, i))

func _use_shop(n: String, stock: Array, id: String, ok: bool) -> void:
	if ok: hud.panels.shop(n, stock, id)
	else: Sfx.play("deny")

func _open(d: Dictionary) -> bool: return Game.clock >= d.h[0] and Game.clock < d.h[1]
func _night_ok() -> bool: return Game.clock >= 1080 and Game.S.lvl >= Data.NIGHT_LVL

func buy_prop(id: String) -> void:
	var d: Dictionary = Data.PROPS[id]
	if d.has("beat") and not Game.S.beat: Game.say("The Marmaduke Boys still live there.", Color("ff8a7a")); return
	if not Game.pay(d.p, d.bank): return
	Game.S.props[id].own = true
	props[id].refresh_owner()
	Sfx.play("rank")
	Game.say("You own the %s!" % d.n, Color("ffd24a"))
	Game.add_xp(50 + d.p / 100)
	Game.quest("own_" + id)

# ------------------------------------------------------------------ stations
func slot_label(id: String, i: int) -> String:
	var p: Dictionary = Game.S.props[id]
	if not p.own: return ""
	var s = p.slots[i]
	var h = Game.held()
	if s == null: return "Place %s" % Data.STATIONS[h.id].n if h != null and Data.kind(h.id) == "station" else ""
	var d: Dictionary = Data.STATIONS[s.t]
	match d.k:
		"pot", "mush":
			var dirt: Array = ["soil3", "soil2", "soil1"] if d.k == "pot" else ["substrate"]
			if s.soil <= 0: return "Hold: pour %s" % _first(dirt, true) if _first(dirt) != "" else "Needs %s" % ("dirt" if d.k == "pot" else "substrate")
			if s.seed == "": return "Hold: plant %s" % Game.S.strains[Data.ITEMS[_seed(d.k)].s].n if _seed(d.k) != "" else "Needs a seed (phone > Supplier)"
			if s.grow >= 1.0: return "Harvest %s" % Game.S.strains[s.seed].n
			if d.k == "pot":
				if h != null and h.id in ["fertilizer", "speed_grow", "growth_boost"] and not s.fed.has(h.id): return "Hold: add %s" % Data.ITEMS[h.id].n
				if s.water < 0.5: return "Hold: water plant (%d%% grown)" % int(s.grow * 100)
			return "Growing %d%%%s" % [int(s.grow * 100), "  water %d%%" % int(s.water * 100) if d.k == "pot" else ""]
		"mix", "chem", "oven", "cauldron", "rack":
			if s.left > 0.0: return "%s: %d min left" % [d.n, int(ceil(s.left))]
			if s.out != null: return "Collect %d %s" % [s.out.n, Game.S.strains[s.out.s].n]
			return "Use %s" % d.n
		"pack", "press": return "Use %s" % d.n
		"game": return "Play Noodle on the %s" % d.n
		"store": return "Open %s" % d.n
		"juke": return "Change the music"
		"toilet": return "Flush: %s" % Game.item_name(h) if h != null else "Sit and think"
		"show": return "Admire the %s" % d.n
		"spawn":
			if s.left > 0.0: return "%s: %d min left" % [d.n, int(ceil(s.left))]
			return "Collect Wiggle Spores" if s.out != null else ("Hold: inject a grain bag" if Game.count("grain") > 0 and Game.count("syringe") > 0 else "Needs a Grain Bag and a Spore Syringe")
	return d.n

func _first(ids: Array, name_ := false) -> String:
	for x in ids: if Game.count(x) > 0: return Data.ITEMS[x].n if name_ else x
	return ""

func _seed(k: String) -> String:
	if k == "mush": return "spores" if Game.count("spores") > 0 else ""
	var h = Game.held()
	if h != null and str(h.id).begins_with("seed_"): return h.id
	return _first(["seed_thunder", "seed_purple", "seed_hedge", "seed_swamp"])

func slot_use(id: String, i: int) -> void:
	var p: Dictionary = Game.S.props[id]
	var s = p.slots[i]
	var h = Game.held()
	if s == null:
		if h != null and Data.kind(h.id) == "station":
			p.slots[i] = Sim.new_station(h.id)
			Game.take_slot(Game.S.inv, Game.S.sel, 1)
			Sfx.play("land"); Game.haptic(30, 0.7)
			Game.changed.emit(); Game.prop_changed.emit(id)
		return
	var d: Dictionary = Data.STATIONS[s.t]
	match d.k:
		"pot", "mush":
			var dirt: Array = ["soil3", "soil2", "soil1"] if d.k == "pot" else ["substrate"]
			if s.soil <= 0:
				var x := _first(dirt)
				if x != "" and Game.take(x): s.soil = {"soil1": 1, "soil2": 2, "soil3": 3, "substrate": 1}[x]; Sfx.play("pour")
				else: Sfx.play("deny")
			elif s.seed == "":
				var x := _seed(d.k)
				if x != "" and Game.take(x): s.seed = Data.ITEMS[x].s; s.grow = 0.0; Sfx.play("rustle"); Game.quest("plant"); Game.add_xp(8)
				else: Sfx.play("deny")
			elif s.grow >= 1.0: hud.panels.harvest(id, i)
			elif d.k == "pot":
				if h != null and h.id in ["fertilizer", "speed_grow", "growth_boost"] and not s.fed.has(h.id):
					var x: String = h.id
					if Game.take(x): Game.sim.feed(s, x); Sfx.play("pour")
				elif s.water < 0.5: s.water = 1.0; Sfx.play("pour")
			Game.prop_changed.emit(id)
		"mix":
			if s.left > 0.0: Sfx.play("deny")
			elif s.out != null: _collect(id, s)
			else: hud.panels.mix(id, i)
		"rack":
			if s.left > 0.0: Sfx.play("deny")
			elif s.out != null: _collect(id, s)
			else:
				for k in Game.S.inv.size():
					var it = Game.S.inv[k]
					if it != null and it.id == "prod" and it.pk == "" and it.q < 4 and Data.BASES[Game.S.strains[it.s].b].line != "lab":
						s.out = Game.take_slot(Game.S.inv, k, 20); s.out.q += 1; s.left = 180.0
						Sfx.play("rustle"); Game.changed.emit(); Game.prop_changed.emit(id)
						Game.say("Drying %d %s. Quality goes up one tier." % [s.out.n, Game.S.strains[s.out.s].n])
						return
				Game.say("Needs loose (unpackaged) plant product.", Color("ffd24a"))
		"chem", "oven", "cauldron":
			if s.left > 0.0: Sfx.play("deny")
			elif s.out != null: _collect(id, s)
			elif Game.sim.lab_input(d.k, Game.S.inv) == "": Game.say({"chem": "Needs Blue Goo (phone > Supplier).", "oven": "Needs 5+ loose Blue Raz Regret.", "cauldron": "Needs Fizz Leaves (phone > Supplier)."}[d.k], Color("ffd24a"))
			else: hud.panels.lab(id, i)
		"pack": hud.panels.pack(id, i, false)
		"press": hud.panels.pack(id, i, true)
		"game": hud.panels.x.noodle()
		"store": hud.panels.storage(d.n, s.box)
		"juke":
			var nx := (Sfx.song + 1) % 4
			Sfx.music(nx, props[id].slot_pos[i] + Vector3(0, 1, 0))
			Game.say(["Jukebox off.", "Now playing: Lettuce Turn Up", "Now playing: Goose on the Loose", "Now playing: Harlow Bay Blues"][nx], Color("c79bff"))
		"toilet":
			Sfx.play("pour")
			if h != null: Game.say("Goodbye, %s." % Game.item_name(h)); Game.S.inv[Game.S.sel] = null; Game.changed.emit()
			else: Game.say(["You feel lighter. Spiritually.", "Nothing. Just thoughts.", "A great idea arrives and leaves."][randi() % 3])
		"show": Game.say({"fern": "It's doing its best.", "lava": "Blob. Blob. ... Blob.", "art": "The goose sees through you.", "gclock": "It's late. It's always late.", "goldbar": "Heavy. Shiny. Suspicious."}.get(s.t, "Lovely."))
		"spawn":
			if s.left > 0.0: Sfx.play("deny")
			elif s.out != null: _collect(id, s)
			elif Game.count("grain") > 0 and Game.count("syringe") > 0: Game.take("grain"); Game.take("syringe"); s.out = Game.mk("spores", 4); s.left = 120.0; Sfx.play("pour"); Game.prop_changed.emit(id)
			else: Sfx.play("deny")

func _collect(id: String, s: Dictionary) -> void:
	var left := Game.add_item(s.out, false)
	if left > 0: s.out.n = left
	else: s.out = null
	Game.prop_changed.emit(id)

# ------------------------------------------------------------------ npc interactions
func npc_label(n: NPC) -> String:
	if not n.alive: return "Search body" if not n.looted and n.t > 0.6 else ""
	if events.can_pick(n): return "Pick their pocket"
	if n.has_meta("group"): return events.group_label()
	if n.role == "dealer":
		var d: Dictionary = Data.DEALERS[n.nm]
		if Game.S.dealers[n.nm].own: return "Restock %s (%s to collect)" % [d.n, Game.money(Game.S.dealers[n.nm].cash)]
		return "Hire %s as your dealer (%s)" % [d.n, Game.money(d.fee)] if Game.S.lvl >= d.lvl else "%s won't talk below %s" % [d.n, Data.lv_name(d.lvl)]
	if n.role == "staff": return "%s, %s%s" % [n.staff.n, Data.STAFF[n.staff.r].n, "" if n.staff.get("paid", false) else " (unpaid)"]
	if n.role != "civ" or n.state in ["flee", "chase"]: return ""
	if n.nm == "": return "Chat"
	if not n.order.is_empty() and Game.S.orders.has(n.order) and n.state in ["wait", "goto"]: return "Hold: deal %d %s to %s (%s)" % [n.order.u, Game.S.strains[n.order.s].n, n.nm, Game.money(n.order.p)]
	var c: Dictionary = Game.S.cust[n.nm]
	if c.on: return "Pitch a sale to %s" % n.nm
	if Game.S.lvl < Data.district(c.d).lvl: return "%s: needs rank %s" % [n.nm, Data.lv_name(Data.district(c.d).lvl)]
	return "Hold: give %s a free sample" % n.nm

func npc_use(n: NPC) -> void:
	if not n.alive:
		if n.looted: return
		n.looted = true
		Game.earn(n.loot)
		if n.role == "cop": Game.add_item(Game.mk("ammo_pis"), false)
		elif n.role == "swat": Game.add_item(Game.mk("ammo_sho"), false)
		elif n.role == "goon" and randf() < 0.3: Game.add_item(Game.mk(n.weapon), false)
		elif n.role == "rival": Game.add_item(Game.mk_prod(["swamp", "hedge", "purple"][randi() % 3], 1 + randi() % 2, 2 + randi() % 5, "bag"), false)
		return
	if events.can_pick(n): hud.panels.x.pickpocket(n); return
	if n.has_meta("group"): hud.panels.x.sell_group(); return
	if n.role == "dealer":
		var d: Dictionary = Data.DEALERS[n.nm]
		if Game.S.dealers[n.nm].own: hud.panels.dealer(n.nm)
		elif Game.S.lvl >= d.lvl and Game.pay(d.fee, false, true):
			Game.S.dealers[n.nm].own = true
			Game.quest("dealer"); Game.add_xp(100)
			n.say("Pleasure doing crimes with you.")
		return
	if n.role == "staff": n.say("Working on it, boss." if n.staff.get("paid", false) else "Put my wage in the briefcase."); return
	if n.nm == "": n.say(["Lovely day for minding my own business.", "Have you seen my goose?", "I'm not a cop. Are you a cop?", "This town used to have a mall.", "My mixtape is about soup."][randi() % 5]); return
	n._face(player.global_position, 1.0)
	if not n.order.is_empty() and Game.S.orders.has(n.order):
		var o: Dictionary = n.order
		player.dealing = 2.5
		var r: Dictionary = Game.sim.complete_order(o)
		if not r.ok: Game.say(r.msg, Color("ffd24a")); Sfx.play("deny"); return
		n.order = {}
		n.say(["Pleasure, neighbor.", "You're a lifesaver. A terrible one.", "Nobody saw anything."][randi() % 3] if r.good else "This is kinda mid, man.")
		if randf() < 0.55: get_tree().create_timer(1.8).timeout.connect(func(): if is_instance_valid(n) and n.alive: n.consume(o.s))
		n.state = "walk"; n.path = []
		n.rig.pose = "idle"
		return
	var c: Dictionary = Game.S.cust[n.nm]
	if c.on: hud.panels.pitch(n); return
	if Game.S.lvl < Data.district(c.d).lvl: Sfx.play("deny"); return
	player.dealing = 2.0
	var r: Dictionary = Game.sim.give_sample(n.nm)
	if r.has("none"): Game.say("You need a baggie of something.", Color("ffd24a")); return
	n.consume(r.s)
	if r.ok: Game.say("%s is now a customer!" % n.nm, Color("a8f08a")); Sfx.play("ding")
	else: Game.say("%s wasn't impressed. Try something they'd like more." % n.nm)

func car_label(v: Vehicle) -> String:
	if v.owned >= 0: return "Drive %s" % v.def.n
	return "Steal %s" % ("police cruiser" if v.police else v.def.n)

# ------------------------------------------------------------------ full-screen events
func fade_event(title: String, sub: String, mid: Callable) -> void:
	player.busy = true
	hud.close_modal()
	hud.fade(title, sub, func():
		mid.call()
		pop.reset()
		player.busy = false)
