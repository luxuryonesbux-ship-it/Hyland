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
	var t0 := Time.get_ticks_msec()
	W = load("res://scenes/main.tscn").instantiate()
	add_child(W)
	while W.player == null: await get_tree().process_frame
	print("  town built in %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await wait(2.0)
	await shot("menu")
	Game.new_state()
	W.start(false)
	P = W.player
	Game.settings.gore = 3
	await wait(1.5)
	for t in ["spawn", "loop", "npcs", "ui", "town", "extras", "gore", "night", "car", "police", "raid", "save"]:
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
	var d := p - (P.global_position + Vector3(0, 1.62, 0))
	P.yaw = atan2(-d.x, -d.z); P.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func t_spawn() -> void:
	await wait(1.0); await shot("spawn")
	var a := P.global_position
	W.hud.touch = false; W.hud.kb = false
	W.hud.move = Vector2(0, -1); await wait(1.2); W.hud.move = Vector2.ZERO
	check(P.global_position.distance_to(a) > 1.5, "player walks")
	P.jump(); await wait(0.15); check(P.global_position.y > 0.1, "player jumps"); await wait(0.8)
	Game.add_item(Game.mk("board1")); P.teleport(Vehicle.cross_pos(Vector2i(2, 2)) + Vector3(-30, 0, 1), -PI / 2); P.toggle_board(); W.hud.move = Vector2(0, -1); P.tp = true; await wait(1.6); W.hud.touch = true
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
	for a in ["Messages", "Products", "Map", "Supplier", "Delivery", "Bank", "Contacts", "Dealers", "Properties", "Journal"]:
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

func t_town() -> void:
	## Look at every kind of place in the bigger town
	Game.clock = 660; W._lt = 0
	print("  blocks %d, lots %d, graffiti walls %d, ladders %d, manholes %d, phones %d, tunnels %d" % [W.city.blocks.size(), Data.COLS * Data.ROWS * 4, W.city.tags.size(), W.city.ladders.size(), W.city.manholes.size(), W.city.phones.size(), W.sewer.open.size()])
	check(W.city.tags.size() == 18 and W.city.manholes.size() == 6 and W.city.ladders.size() > 8, "town features placed")
	var ok := true
	for id in Data.SHOPS.keys() + Data.BIZ.keys(): if id != "night" and not W.city.spots.has(id): ok = false; print("    no counter: ", id)
	check(ok, "every shop has a counter")
	var seen := {}
	for l in W.city.used: seen[W.city.used[l][0]] = l
	print("  lot kinds: ", seen.keys())
	for k in ["plaza", "skate", "play", "trailers", "parking", "site", "silos", "pond"]:
		if not seen.has(k): continue
		var l: Array = str_to_var(seen[k])
		var c := Data.lot_center(l)
		var f := Data.lot_face(l)
		P.teleport(c + Vector3(7, 0, f * 17.5)); face(c + Vector3(0, 1.5, 0)); P.cool = -9.0; await wait(0.9); await shot("lot_" + k)
	var lad: Array = W.city.ladders[0]
	P.teleport(lad[1]); await wait(0.6); check(P.global_position.y > 3.0, "stand on a roof (%.1f m up)" % P.global_position.y); P.pitch = -0.12; await shot("roof")

func t_extras() -> void:
	var S: Dictionary = Game.S
	var E: Events = W.events
	var X: Extras = W.hud.panels.x
	for i in 8: S.inv[i] = null
	S.cash = 90000; S.bank = 400000; Game.clock = 900; P.hp = 100
	# graffiti
	var q: Dictionary = W.city.tags[0]
	S.tags[0] = {"by": "rival", "png": ""}; E.show_tag(0)
	P.teleport(Vector3(q.p.x + 3.4, 0, q.p.z + 0.8)); face(q.p); await wait(0.8); await shot("tag_rival")
	Game.add_item(Game.mk("spray", 2)); check(E.tag_label(0).begins_with("Spray over"), "rival tag offers a respray")
	X.spray(0); await wait(0.3)
	var im: Image = E.tag_image(0)
	for k in 5: Events.stroke(im, Vector2(20 + k * 44, 100), Vector2(50 + k * 44, 26), 9, Color(["ff5ac8", "ffcb3c", "7dff5a", "4cc4ff", "d6322f"][k]))
	# paint through real pointer events, the way a finger would
	var cv: Control = W.hud.modal_root.find_children("*", "TextureRect", true, false)[0]
	for k in 5:
		var a: Vector2 = cv.global_position + Vector2(60 + k * 125, 290)
		var z: Vector2 = cv.global_position + Vector2(140 + k * 125, 70)
		var dn := InputEventMouseButton.new(); dn.button_index = MOUSE_BUTTON_LEFT; dn.pressed = true; dn.position = a; dn.global_position = a; get_viewport().push_input(dn, true)
		for w9 in 9: var mv := InputEventMouseMotion.new(); mv.position = a.lerp(z, (w9 + 1) / 9.0); mv.global_position = mv.position; mv.button_mask = MOUSE_BUTTON_MASK_LEFT; get_viewport().push_input(mv, true)
		var up := InputEventMouseButton.new(); up.button_index = MOUSE_BUTTON_LEFT; up.position = z; up.global_position = z; get_viewport().push_input(up, true)
	await wait(0.2)
	var px: Color = cv.texture.get_image().get_pixel(int(100 * 256 / 720.0), int(180 * 128 / 360.0)); if dir != "": check(px.a > 0.9, "finger painting works")
	await shot("spray"); W.hud.close_modal()
	var before: float = S.inf[q.d]
	E.tagged(0, im); check(S.tags[0].by == "me" and S.inf[q.d] < before and Game.count("spray") == 1, "tagging takes the wall and cuts their hold"); await wait(0.5); await shot("tag_mine"); Game.police.wanted = 0; Game.police._clear()
	# territory
	var r: NPC = W.pop.spawn("rival", P.global_position + Vector3(2, 0, -1.5)); await wait(0.3); await shot("rival")
	before = S.inf[Data.district_at(P.global_position).id]; r.hit("torso", 999, Vector3(0, 0, 1), 5, true, r.eye()); await wait(0.2); check(S.inf[Data.district_at(P.global_position).id] < before, "dropping a rival cuts their hold"); Game.police.wanted = 0; Game.police._clear()
	S.tribute = {"amt": 500}; E.pay_tribute(); check(S.truce > S.day and S.tribute.is_empty(), "tribute buys a truce")
	# pickpocket
	var n: NPC = W.pop.spawn("civ", P.global_position + Vector3(0, 0, -1.2)); n.state = "wait"; n.rotation.y = 0.0; P.crouch = true; await wait(0.2); n.rotation.y = 0.0
	check(E.can_pick(n), "can pickpocket from behind"); X.pickpocket(n); await wait(0.3); await shot("pickpocket"); W.hud.close_modal(); P.crouch = false; n.queue_free()
	# casino
	S.inv = S.inv.map(func(_x): return null)
	P.teleport(W.city.spots.casino); face(W.city.spots.casino + Vector3(0, 2.6, -8)); await wait(0.9); await shot("casino_out")
	var cf: float = Data.lot_face(Data.CASINO); P.teleport(W.city.spots.casino - Vector3(0, 0, cf * 5.0)); face(W.city.spots.casino - Vector3(1.5, -1.0, cf * 14)); await wait(1.0); await shot("casino_in"); check(E.casino_label("x") == "x", "casino open in the afternoon")
	X.slots(); var stx := {"bet": 5, "r": [0, 0, 0], "busy": false, "msg": "", "c": Color.WHITE, "cells": [Label.new(), Label.new(), Label.new()]}
	X._spin(stx)
	for k in 40: if stx.busy: await wait(0.25)
	check(not stx.busy, "slots spin and settle"); await shot("slots")
	X.blackjack(); await wait(0.2); await shot("blackjack"); X.tram(); await wait(0.2); X.noodle(); await wait(0.5); await shot("noodle"); W.hud.close_modal()
	check(Extras.total([0, 12]) == 21 and Extras.total([0, 0, 8]) == 21 and Extras.total([9, 10, 5]) == 26, "card totals")
	var bank := 0.0
	for k in 60000:
		var rr := [0, 0, 0]
		for j in 3:
			var x := randi() % 20
			for i in 6: x -= X.SYM[i][2]; if x < 0: rr[j] = i; break
		if rr[0] == rr[1] and rr[1] == rr[2]: bank += X.PAY3[rr[0]]
		elif rr.count(0) == 2: bank += 1.5
	print("  slot machine pays back %.0f%%" % (bank / 600.0))
	# sewer
	Game.add_item(Game.mk("sewer_key")); P.teleport(W.sewer.exits.north); P.yaw = -PI / 2; P.pitch = 0; W._lt = 0; await wait(1.4); check(absf(P.global_position.y + 40.0) < 0.5, "stand in the sewer"); await shot("sewer")
	P.teleport(Sewer.at(18.5, 9)); face(W.props.office.c + Vector3(0, 1.5, 0)); await wait(0.8); await shot("sewer_office")
	P.teleport(W.city.spots.mike + Vector3(0, 0, -2.2)); face(W.city.spots.mike + Vector3(0, 1.3, 1.5)); await wait(0.8); await shot("mike")
	S.shroom = []; Game.add_item(Game.mk("coffee")); E.stolen = null
	var g: NPC = W.pop.spawn("gremlin", P.global_position + Vector3(0, 0, -2.6)); g.state = "wait"; g.rotation.y = PI; face(g.global_position + Vector3(0, 0.7, 0)); await wait(0.7); await shot("gremlin"); g.state = "chase"; g.last_seen = P.global_position
	var t := 0.0
	while E.stolen == null and t < 6.0: await wait(0.3); t += 0.3
	check(E.stolen != null, "gremlin steals something"); if is_instance_valid(g) and g.alive: g.hit("torso", 999, Vector3(0, 0, 1), 5, true, g.eye())
	await wait(0.3); check(E.stolen == null, "beating the gremlin returns it"); W.buy_prop("office"); check(S.props.office.own, "sewer office for sale")
	# furniture and new stations
	S.props.office.slots[0] = Sim.new_station("safe"); S.props.office.slots[1] = Sim.new_station("spawn"); S.props.office.slots[2] = Sim.new_station("pourer"); S.props.office.slots[3] = Sim.new_station("pot1"); S.props.office.slots[4] = Sim.new_station("juke"); S.props.office.slots[5] = Sim.new_station("gtoilet"); S.props.office.slots[6] = Sim.new_station("bigsprink"); S.props.office.slots[7] = Sim.new_station("arcade"); S.props.office.slots[8] = Sim.new_station("closet1"); S.props.office.slots[9] = Sim.new_station("gclock")
	Game.put_in(S.props.office.stash, Game.mk("soil2", 3)); Game.add_item(Game.mk("grain")); Game.add_item(Game.mk("syringe")); Game.prop_changed.emit("office")
	for i in 10: W.slot_label("office", i)
	W.slot_use("office", 1); W.slot_use("office", 4); W.slot_use("office", 0); await wait(0.2); W.hud.close_modal()
	for k in 130: Game.sim._tick()
	check(S.props.office.slots[3].soil > 0, "soil pourer fills pots"); W.slot_use("office", 1); check(Game.count("spores") >= 4, "spawn station makes spores"); Sfx.music(0, Vector3.ZERO)
	P.teleport(W.props.office.c + Vector3(0, 0, 3.4)); face(W.props.office.c + Vector3(0, 0.7, -4)); await wait(1.0); await shot("office_in")
	# special customers
	S.group = {"g": "hogs", "d": "north", "k": 0, "want": 5, "day": S.day}; P.teleport(E.group_pos() + Vector3(0, 0, 20)); await wait(1.6); check(E.group.size() == 4, "special customers show up")
	P.teleport(E.group_pos() + Vector3(0.6, 0, 4.2)); face(E.group_pos() + Vector3(0, 1.3, 0)); await wait(0.7); await shot("group"); Game.add_item(Game.mk_prod("hedge", 3, 6, "bag")); X.sell_group(); await wait(0.4); await shot("group_sell"); W.hud.close_modal()
	# checkpoint, credit, assignment, weather
	S.lvl = maxi(S.lvl, 6); S.cp = [3, 3]; P.teleport(E._cp_pos() + Vector3(2, 0, 70))
	for k in 30: if E.cp.is_empty(): await wait(0.25)
	check(not E.cp.is_empty(), "vehicle checkpoint set up"); P.teleport(E._cp_pos() + Vector3(1.5, 0, 13)); face(E._cp_pos() + Vector3(0, 1, 0)); await wait(0.8); await shot("checkpoint"); E._end_checkpoint()
	S.cust["Wendell"].on = true; S.cust["Wendell"].dl = "fitz"; S.orders.clear(); for k in 40: Game.sim._hourly(12)
	check(not S.orders.any(func(o): return o.c == "Wendell"), "assigned customers stop texting"); S.cust["Wendell"].dl = ""; S.orders.clear()
	for w in ["storm", "fog", "clear"]:
		Game.weather = w
		for k in 60: W._sky(Game.clock)
		if w == "storm": P.teleport(Vehicle.cross_pos(Vector2i(5, 5)) + Vector3(-20, 0, 6), -1.2); P.pitch = 0.05; await wait(0.8); check(W.rain_mm.visible, "it rains"); await shot("storm")
	S.looks.tat = 5; S.looks.shirt = "26262c"; P.rebuild_look(); P.cool = 0.2; Game.S.sel = -1; await wait(0.5); await shot("tattoo"); S.looks.tat = 0; P.rebuild_look()
	# the manor
	for d in S.inf: E.cut(d, 2.0)
	check(S.ready, "clearing every district unlocks the job"); S.inv[0] = Game.mk("barrel"); P.teleport(W.props.manor.c + Vector3(5, 0, W.props.manor.f * 27)); face(W.props.manor.c + Vector3(0, 3.6, 0)); await wait(0.7); await shot("manor"); E.manor_use(); E.bomb = 0.2; await wait(1.1); await shot("manor_boom"); check(S.beat, "manor destroyed, crew gone"); W.buy_prop("manor"); check(S.props.manor.own, "manor can be bought")
	# old saves
	var v := Data.from_v1(Vector3(-216.0 + 72 * 0.5 + 14, 0, -144.0 + 72 * 0.5 + 14)); check(v.distance_to(Data.lot_center([1, 1, 3])) < 0.1, "old save positions land on the same lots")
	for i in 8: S.inv[i] = null
	Game.police.wanted = 0; Game.police._clear(); await wait(0.3)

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
	Game.clock = 1115; W._lt = 0; P.teleport(Vehicle.cross_pos(Vector2i(6, 6)) + Vector3(-30, 0, 3), 0.9); P.pitch = 0.05; await wait(1.6); await shot("sunset")
	Game.clock = 1390; W._lt = 0; await wait(1.6); await shot("night")
	P.teleport(W.city.spots.arms + Vector3(4, 0, 4)); face(W.city.spots.arms + Vector3(0, 1.5, -2)); await wait(1.4); await shot("market"); Game.clock = 720; W._lt = 0

func t_car() -> void:
	W.buy_car("zapp"); var v: Vehicle = null
	for x in get_tree().get_nodes_in_group("car"): if x.owned == 0: v = x
	v.global_position = Vehicle.cross_pos(Vector2i(3, 3)) + Vector3(2.6, 0, -12); v.rotation.y = 0
	P.enter_car(v); P.tp = true; W.hud.pressed["gas"] = true; await wait(2.6); await shot("drive")
	check(v.spd > 6.0, "car drives (%.1f m/s)" % v.spd); W.hud.pressed.clear(); W.hud.pressed["brake"] = true; await wait(1.0); W.hud.pressed.clear(); P.exit_car(); P.tp = false; check(P.vehicle == null, "exit car")

func t_police() -> void:
	Game.S.lvl = 12; P.teleport(Vehicle.cross_pos(Vector2i(2, 2)) + Vector3(30, 0, 5)); P.hp = 100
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
