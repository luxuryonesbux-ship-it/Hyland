extends Node
## Plays through the core loop automatically and fails loudly if anything breaks.
## Headless:     godot --headless --path . res://tools/smoke.tscn
## Screenshots:  godot --path . res://tools/smoke.tscn -- --touch --shots=/tmp/shots
var W: Node3D
var P: Player
var dir := ""
var fails := 0
var only := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): dir = a.trim_prefix("--shots=")
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
	W = load("res://scenes/main.tscn").instantiate()
	add_child(W)
	await wait(1.0)
	while W.player == null: await wait(0.2)
	await wait(2.0)
	await shot("menu")
	Game.new_state()
	W.start(false)
	P = W.player
	Game.settings.gore = 3
	await wait(1.5)
	for t in ["spawn", "loop", "npcs", "ui", "gore", "night", "car", "police", "raid", "save"]:
		if only != "" and not t in only.split(","): continue
		print("== ", t)
		await call("t_" + t)
	print("SMOKE %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)

func wait(s: float) -> void: await get_tree().create_timer(s, true, false, true).timeout
func check(c: bool, n: String) -> void:
	if not c: fails += 1
	print(("  ok   " if c else "  FAIL ") + n)
func shot(n: String) -> void:
	if dir == "": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
func face(p: Vector3) -> void:
	var d := p - P.cam.global_position
	P.yaw = atan2(-d.x, -d.z); P.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func t_spawn() -> void:
	await wait(1.0); await shot("spawn")
	var a := P.global_position
	W.hud.touch = false; W.hud.kb = false
	W.hud.move = Vector2(0, -1); await wait(1.2); W.hud.move = Vector2.ZERO
	check(P.global_position.distance_to(a) > 1.5, "player walks")
	P.jump(); await wait(0.15); check(P.global_position.y > 0.1, "player jumps"); await wait(0.8)
	Game.add_item(Game.mk("board1")); P.teleport(Vector3(-150, 0, -71), -PI / 2); P.toggle_board(); W.hud.move = Vector2(0, -1); P.tp = true; await wait(1.6); W.hud.touch = true
	await shot("board"); check(P.board != "" and P._bspd > 2.0, "skateboard rolls"); P.toggle_board(); W.hud.move = Vector2.ZERO; P.tp = false

func t_loop() -> void:
	var S: Dictionary = Game.S
	S.cash = 60000; S.bank = 200000
	W.buy_prop("motel"); check(S.props.motel.own, "buy motel")
	for it in ["pot1", "pack1", "mix1", "light1"]: Game.add_item(Game.mk(it, 2 if it == "pot1" else 1))
	for id in ["seed_swamp", "soil1", "baggie", "banana"]: Game.add_item(Game.mk(id, 20))
	var order := [["pot1", 0], ["light1", 1], ["pot1", 2], ["mix1", 3], ["pack1", 4]]
	for o in order:
		for i in 8: if S.inv[i] != null and S.inv[i].id == o[0]: S.sel = i
		W.slot_use("motel", o[1])
	check(S.props.motel.slots[4] != null, "stations placed")
	for i in [0, 2]:
		W.slot_use("motel", i); W.slot_use("motel", i); W.slot_use("motel", i)
	check(S.props.motel.slots[0].seed == "swamp" and S.props.motel.slots[0].water > 0.9, "pot planted + watered")
	for k in 120: Game.sim._tick()
	var pm: Property = W.props.motel
	P.teleport(pm.c + Vector3(2.4, 0, pm.f * (pm.sz * 0.5 - 1.6))); await wait(0.6); face(pm.slot_pos[1] + Vector3(-0.6, 0.6, 0)); await wait(0.8); await shot("motel")
	for k in 400: Game.sim._tick(); S.props.motel.slots[0].water = 1.0; S.props.motel.slots[2].water = 1.0
	check(S.props.motel.slots[0].grow >= 1.0, "plant grew"); await wait(0.8); await shot("motel_grown")
	var n: int = Game.sim.harvest("motel", 0, S.inv); check(n > 0, "harvest %d" % n)
	for i in 8: if S.inv[i] != null and S.inv[i].id in ["board1", "soil1", "pot1"]: S.inv[i] = null
	Game.add_item(Game.mk("banana", 9)); Game.add_item(Game.mk("baggie", 9))
	var loose = S.inv.filter(func(s): return s != null and s.id == "prod" and s.pk == "")[0]
	Game.sim.start_mix("motel", 3, S.inv, "swamp", loose.q, "banana", 4, "Test Goose")
	check(S.props.motel.slots[3].out != null, "mixing started")
	for k in 20: Game.sim._tick()
	W.slot_use("motel", 3); check(S.strains.size() > 7, "new strain learned: %s" % S.strains.values()[-1].n)
	check(Game.sim.pack(S.inv, "swamp", loose.q, "bag"), "packaging")
	S.orders.clear(); Game.sim.make_order("Wendell", ["swamp"]); check(S.orders.size() == 1, "order created")
	if S.orders.size() > 0:
		var o: Dictionary = S.orders[0]
		o.u = 1; o.st = "ok"; o.w = Game.window_now(); o.day = S.day
		var mp: Vector3 = W.pop.meet_pos(o)
		P.teleport(mp + Vector3(1.6, 0, 1.6)); await wait(2.2)
		var c: NPC = W.pop.find("Wendell"); check(c != null, "customer shows up")
		if c:
			face(c.eye()); await wait(0.6); print("    prompt: ", W.hud.cur.get("label", "none")); await shot("deal")
			var before: int = S.cash; W.npc_use(c); check(S.cash > before, "deal paid %d" % (S.cash - before))
	W._use_shop("x", ["bat"], "pawn", true); W.hud.close_modal()
	Game.S.inv[7] = null; Game.add_item(Game.mk_prod("swamp", 2, 5, "bag"))
	for i in 8: if S.inv[i] != null and S.inv[i].id == "prod" and S.inv[i].pk == "bag": S.sel = i
	P.use_item(); check(P.fx.has("_trip"), "player consumes product"); await wait(0.7); await shot("trip"); P.fx.clear(); P._apply_look()

func t_npcs() -> void:
	P.teleport(W.city.spots.gas + Vector3(3.5, 0, 4)); face(W.city.spots.gas + Vector3(0, 1.3, -1)); await wait(1.5); await shot("gas")
	var base := P.global_position + Vector3(0, 0, -5)
	var i := 0
	for e in [["long_faced"], ["shrinking"], ["thought", "spicy"], ["calorie", "ginger"], ["zombie"], ["glowing", "bright_eyed"]]:
		var n: NPC = W.pop.spawn("civ", base + Vector3(-3.5 + i * 1.4, 0, -absf(i - 2.5) * 0.3), "", 100 + i); n.state = "wait"; n.rig.apply_fx(e); n.fx_t = 60; n.rotation.y = PI
		i += 1
	var cop: NPC = W.pop.spawn("cop", base + Vector3(5.2, 0, 1)); cop.state = "wait"
	face(base + Vector3(0.5, 1.0, 0)); await wait(1.2); await shot("effects")
	P.teleport(cop.global_position + cop.global_basis.z * -2.0); face(cop.eye()); await wait(0.6); await shot("cop")
	cop.queue_free()

func t_ui() -> void:
	for a in ["Messages", "Products", "Map", "Supplier", "Delivery", "Bank", "Dealers", "Properties", "Journal"]:
		W.hud.panels.app = a; W.hud.panels.phone(); await wait(0.5)
		if a in ["Messages", "Map", "Products"]: await shot("phone_" + a.to_lower())
	for w in Data.WEAPONS: if w != "fists": IconBaker.tex(Game.mk(w))
	Game.add_item(Game.mk_prod("swamp", 3, 9)); Game.add_item(Game.mk("chili", 9))
	W.hud.panels.mix("motel", 3); await wait(0.9); await shot("mix")
	for sh in Data.SHOPS: W.hud.panels.shop(Data.SHOPS[sh].n, Data.SHOPS[sh].stock, sh); await wait(0.15)
	W.hud.panels.shop(Data.SHOPS.gas.n, Data.SHOPS.gas.stock, "gas"); await wait(1.2); await shot("shop")
	for v in Data.NIGHT_VENDORS: W.hud.panels.shop("v", Data.NIGHT_VENDORS[v].stock, v); await wait(0.6); if v == "arms": await wait(1.0); await shot("arms")
	W.hud.panels.settings(false); await wait(0.4); await shot("settings"); W.hud.panels.atm(); W.hud.panels.biz("taco"); W.hud.panels.safe("sweat")
	W.hud.panels.storage("t", Game.S.props.motel.stash); W.hud.panels.pack("motel", 4, false); W.hud.panels.pack("motel", 4, true); W.hud.panels.station("motel", 3); W.hud.panels.dealer("fitz")
	Game.S.props.motel.slots[2].grow = 1.0; Game.S.props.motel.slots[2].seed = "swamp"; W.hud.panels.harvest("motel", 2); await wait(0.3); await shot("harvest")
	W.hud.panels.lab("motel", 3); await wait(0.3); W.hud.panels.pause(); await wait(0.2); W.hud.close_modal()
	W.hud.edit_hud(); await wait(0.3); await shot("hud_edit"); W.hud.editing = false; get_tree().paused = false
	check(not W.hud.modal(), "all menus open and close")

func t_gore() -> void:
	Game.S.lvl = 40; Game.clock = 700
	P.teleport(W.city.spots.bat + Vector3(-4, 0, 6)); await wait(0.5)
	for w in ["shotgun", "revolver", "m1911", "machete", "bat"]:
		Game.S.inv[0] = Game.mk(w); Game.S.sel = 0
		var n: NPC = W.pop.spawn("goon", P.global_position + Vector3(0, 0, -3.2 if Data.WEAPONS[w].k == "gun" else -1.5), "", 77); n.state = "wait"; n.rotation.y = PI
		await wait(0.5); face(n.rig.part.head.global_position + Vector3(0, 0.2 if w != "m1911" else -0.2, 0)); P.hp = 100
		var tries := 0
		while n.alive and tries < 8:
			P.cool = 0; P.trigger = true; await wait(0.12); P.trigger = false
			if tries == 0: await shot("fire_" + w)
			await wait(0.35); tries += 1
			if n.alive: face(n.rig.part.torso.global_position + Vector3(0, 0.3, 0))
		check(not n.alive, "%s drops target in %d" % [w, tries])
		if w in ["shotgun", "machete"]:
			await wait(1.8)
			if is_instance_valid(n.rag): var tp_: Vector3 = n.rag.bodies.torso.global_position; var ho := P.global_position; P.teleport(Vector3(tp_.x + 0.9, 0, tp_.z + 1.3)); await wait(0.2); face(tp_); await wait(0.5); await shot("gore_" + w); P.teleport(ho); await wait(0.2)
	Game.police.wanted = 0; Game.police._clear()
	check(Fx.rags.size() <= Fx.MAX_RAG, "ragdoll cap"); await wait(3.0)
	P.pitch = -0.4; await wait(0.3); await shot("gore_end")

func t_night() -> void:
	print("  perf: %d draw calls, %dk tris, %d nodes" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	Game.S.inv[0] = null; Game.S.sel = -1
	Game.clock = 1115; W._lt = 0; P.teleport(Vector3(-36, 0, 3), 0.9); P.pitch = 0.05; await wait(1.6); await shot("sunset")
	Game.clock = 1390; W._lt = 0; await wait(1.6); await shot("night")
	P.teleport(W.city.spots.arms + Vector3(4, 0, 4)); face(W.city.spots.arms + Vector3(0, 1.5, -2)); await wait(1.4); await shot("market"); Game.clock = 720; W._lt = 0

func t_car() -> void:
	W.buy_car("zapp"); var v: Vehicle = null
	for x in get_tree().get_nodes_in_group("car"): if x.owned == 0: v = x
	v.global_position = Vehicle.cross_pos(Vector2i(1, 2)) + Vector3(2.6, 0, -12); v.rotation.y = 0
	P.enter_car(v); P.tp = true; W.hud.pressed["gas"] = true; await wait(2.6); await shot("drive")
	check(v.spd > 6.0, "car drives (%.1f m/s)" % v.spd); W.hud.pressed.clear(); W.hud.pressed["brake"] = true; await wait(1.0); W.hud.pressed.clear(); P.exit_car(); P.tp = false; check(P.vehicle == null, "exit car")

func t_police() -> void:
	Game.S.lvl = 12; P.teleport(Vector3(-100, 0, -40)); P.hp = 100
	Game.police.raise(2); Game.police._wave = 0.0; var t := 0.0
	while t < 14.0 and get_tree().get_nodes_in_group("npc").filter(func(n): return n.role == "cop" and n.state == "chase").is_empty(): await wait(0.5); t += 0.5; P.hp = 100
	check(t < 14.0, "police respond in %.1fs" % t); await wait(1.0); P.hp = 100; await shot("chase")
	Game.police.wanted = 1; Game.police.bust(); await wait(3.4); check(Game.police.wanted == 0 and not P.busy, "busted flow, day %d" % Game.S.day)

func t_raid() -> void:
	Game.S.props.sweat.own = true; W.props.sweat.refresh_owner(); Game.S.props.sweat.staff.append({"r": "botanist", "n": "Gertie B.", "paid": true}); W.respawn_staff()
	Game.S.props.sweat.slots[2] = Sim.new_station("pot1"); for id in ["seed_swamp", "soil1"]: Game.put_in(Game.S.props.sweat.stash, Game.mk(id, 5))
	Game.prop_changed.emit("sweat")
	var ps: Property = W.props.sweat; P.teleport(ps.c + Vector3(0, 0, ps.f * 2)); face(ps.c - Vector3(0, -1, ps.f * 4)); var t := 0.0
	while t < 40.0 and Game.S.props.sweat.slots[2].seed == "": await wait(0.5); t += 0.5
	check(Game.S.props.sweat.slots[2].seed != "", "botanist plants by herself (%.0fs)" % t); await shot("staff")
	Game.police.start_raid("sweat"); check(Game.police.raid.t >= 30.0, "raid countdown %.0fs" % Game.police.raid.t)
	Game.police.raid.t = 0.05; face(ps.door.global_position + Vector3(0, 1.2, 0)); 
	for k in 13: await wait(0.2); P.hp = 100
	await shot("raid"); check(Game.police.raid.get("phase", 0) == 1 and Game.police.raid.left > 3, "breach squad in")
	for n in Game.police.raid.squad.duplicate(): if is_instance_valid(n): n.hit("torso", 999, Vector3(0, 0, 1), 8, true, n.eye())
	await wait(0.6); check(Game.police.raid.is_empty() and Game.S.stats.raids == 1, "raid repelled"); Game.police.wanted = 0; Game.police._clear()

func t_save() -> void:
	Game.S.cash = 4321; check(Game.save_game(), "save"); check(Game.save_game(), "save twice (backup)")
	var f := FileAccess.open(Game.SAVE, FileAccess.WRITE); f.store_string("{broken"); f.close()
	Game.S.cash = 1; check(Game.load_game() and Game.S.cash == 4321, "corrupt save falls back to backup")
	Game.S.cash = 2; Game.save_game(); check(Game.load_game() and typeof(Game.S.cash) == TYPE_INT, "types survive the round trip")
	DirAccess.remove_absolute(Game.SAVE); DirAccess.remove_absolute(Game.BACKUP)
