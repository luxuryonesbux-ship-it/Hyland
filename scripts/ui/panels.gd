class_name Panels
extends Node
## Every menu: shops, stations, storage, phone, settings. One modal at a time.

var hud: HUD
var _re: Callable            # rebuilds the open panel after a change
var _body: Control
var app := "Messages"
var tick := 0.0
var live: Callable
var x: Extras

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	x = Extras.new()
	x.P = self
	add_child(x)
	Game.prop_changed.connect(func(_p): if live.is_valid() and hud.modal(): live.call())

func _process(d: float) -> void:
	tick -= d
	if tick <= 0.0:
		tick = 0.5
		if live.is_valid() and hud.modal(): live.call()

func open(title: String, sz: Vector2, build: Callable, pause_ := false) -> void:
	hud.release_all()
	hud.close_modal()
	live = Callable()
	if hud.kb: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var vs := hud.get_viewport().get_visible_rect().size
	sz = sz.min(vs - Vector2(40, 24))
	var p := PanelContainer.new()
	p.custom_minimum_size = sz
	p.size = sz
	p.position = (vs - sz) * 0.5
	hud.modal_root.add_child(p)
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(UI.col([UI.row([UI.lab(title, 20), UI.space(), UI.btn("  X  ", close)]), body]))
	_body = body
	_re = func():
		for c in body.get_children(): body.remove_child(c); c.queue_free()
		build.call(body)
	_re.call()
	if pause_: get_tree().paused = true

func close() -> void:
	live = Callable()
	hud.close_modal()

func re() -> void: if _re.is_valid() and hud.modal(): _re.call()

# ------------------------------------------------------------------ main menu + pause
func menu() -> void:
	hud.close_modal()
	hud.modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var vs := hud.get_viewport().get_visible_rect().size
	var v := UI.col([], 9)
	v.position = Vector2(hud.safe.position.x + 54, vs.y * 0.5 - 168)
	v.custom_minimum_size = Vector2(330, 0)
	var t := UI.lab("SCHEDULE\nZERO", 58)
	t.add_theme_constant_override("line_spacing", -14)
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.16))
	v.add_child(t)
	v.add_child(UI.lab("Harlow Bay. Population: questionable.", 14, Color(1, 1, 1, 0.8)))
	if Game.has_save(): v.add_child(UI.btn("Continue", func(): Game.world.start(true), UI.GREEN))
	v.add_child(UI.btn("New Game", func(): _new_game(), Color.WHITE))
	v.add_child(UI.btn("Settings", func(): settings(true)))
	for c in v.get_children(): if c is Button: c.add_theme_stylebox_override("normal", UI.box(Color(0.07, 0.08, 0.1, 0.78), 9, 9)); c.custom_minimum_size.y = 44
	hud.modal_root.add_child(v)

func _new_game() -> void:
	if not Game.has_save(): Game.world.start(false); return
	open("Start over?", Vector2(420, 170), func(b):
		b.add_child(UI.lab("Your current save is replaced the next time you sleep or save.", 14, UI.DIM, true))
		b.add_child(UI.row([UI.btn("Start new game", func(): Game.world.start(false), UI.RED, 180), UI.btn("Back", menu, Color.WHITE, 120)])))

func pause() -> void:
	open("Paused", Vector2(380, 330), func(b):
		b.add_child(UI.btn("Resume", close, UI.GREEN))
		b.add_child(UI.btn("Save game", func(): Game.say("Game saved." if Game.save_game() else "Save failed.", UI.GREEN); close()))
		b.add_child(UI.btn("Settings", func(): settings(false)))
		b.add_child(UI.btn("Customize HUD", func(): close(); hud.edit_hud()))
		b.add_child(UI.btn("Save and quit to menu", func(): Game.save_game(); close(); hud.on = false; Game.running = false; Game.world.menu_cam.current = true; Game.world.pop.reset(); menu(), UI.RED)), true)

func settings(from_menu: bool) -> void:
	var s: Dictionary = Game.settings
	open("Settings", Vector2(720, 500), func(b):
		var v := UI.col([])
		var opt := func(n: String, k: String, names: Array, vals: Array) -> void:
			var r := UI.row([UI.grow(UI.lab(n, 14))], 5)
			for i in names.size():
				var sel: bool = str(s.get(k)) == str(vals[i])
				r.add_child(UI.btn(names[i], func(): s[k] = vals[i]; Game.save_settings(); Game.world.apply_settings(); hud.refresh_layout(); re(), UI.GOLD if sel else UI.DIM, 74))
			v.add_child(UI.card(r))
		var sl := func(n: String, k: String, lo: float, hi: float) -> void:
			var h := HSlider.new()
			h.min_value = lo; h.max_value = hi; h.step = 0.01; h.value = s[k]
			h.custom_minimum_size = Vector2(300, 34)
			var l := UI.lab("%.2f" % s[k], 14, UI.GOLD)
			l.custom_minimum_size.x = 50
			h.value_changed.connect(func(x): s[k] = x; l.text = "%.2f" % x)
			h.drag_ended.connect(func(_c): Game.save_settings(); Game.world.apply_settings())
			v.add_child(UI.card(UI.row([UI.grow(UI.lab(n, 14)), h, l])))
		opt.call("Gore level", "gore", ["Off", "Low", "High", "Ultra"], [0, 1, 2, 3])
		opt.call("Graphics preset", "preset", ["Battery", "Balanced", "Pixel Ultra"], [0, 1, 2])
		opt.call("Frame rate", "fps", ["30", "60", "120"], [30, 60, 120])
		opt.call("Render scale", "scale", ["60%", "75%", "100%"], [0.6, 0.75, 1.0])
		opt.call("Shadows", "shadows", ["Off", "On"], [false, true])
		opt.call("Fire layout", "claw", ["2 Thumb", "3 Claw", "4 Claw"], [0, 1, 2])
		opt.call("Gyro aim", "gyro", ["Off", "ADS only", "Always"], [0, 1, 2])
		opt.call("Aim assist", "assist", ["Off", "Low", "Medium", "High"], [0, 1, 2, 3])
		opt.call("Aim button", "ads_hold", ["Toggle", "Hold"], [false, true])
		opt.call("Auto-sprint on outer ring", "autosprint", ["Off", "On"], [false, true])
		opt.call("Tilt steering", "tilt", ["Off", "On"], [false, true])
		opt.call("Invert look", "invert", ["Off", "On"], [false, true])
		opt.call("Haptics", "haptics", ["Off", "On"], [false, true])
		sl.call("Look sensitivity", "sens", 0.2, 3.0)
		sl.call("ADS sensitivity", "ads_sens", 0.1, 1.5)
		sl.call("Look acceleration", "accel", 0.0, 1.0)
		sl.call("Gyro sensitivity", "gyro_sens", 0.2, 3.0)
		sl.call("Button opacity", "opacity", 0.2, 1.0)
		sl.call("Field of view", "fov", 60.0, 95.0)
		sl.call("Volume", "vol", 0.0, 1.0)
		b.add_child(UI.scroll(v, Vector2(680, 360)))
		if from_menu: b.add_child(UI.btn("Back", menu)), not from_menu)

# ------------------------------------------------------------------ storage
func _grid(list: Array, cb: Callable, cols := 5, hide_i := -1) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	for i in list.size(): g.add_child(Slot.make(list[i], func(): cb.call(i), 54, i == hide_i))
	return g

func storage(title: String, list: Array) -> void:
	open(title, Vector2(720, 440), func(b):
		b.add_child(UI.lab("Tap a stack to move it.", 13, UI.DIM))
		var mv := func(a: Array, c: Array, i: int) -> void:
			if a[i] == null: return
			var l := Game.put_in(c, a[i])
			if l == 0: a[i] = null
			else: a[i].n = l; Game.say("No room.", UI.RED)
			Game.changed.emit(); re()
		b.add_child(UI.row([UI.col([UI.lab("Pockets", 14, UI.GOLD), _grid(Game.S.inv, func(i): mv.call(Game.S.inv, list, i))]), UI.col([UI.lab(title, 14, UI.GOLD), UI.scroll(_grid(list, func(i): mv.call(list, Game.S.inv, i)), Vector2(330, 300))])], 20)))

func safe(pid: String) -> void:
	open("Wage Briefcase", Vector2(460, 260), func(b):
		var p: Dictionary = Game.S.props[pid]
		var need := 0
		for st in p.staff: need += Data.STAFF[st.r].wage
		b.add_child(UI.lab("Inside: %s     Daily wages here: %s" % [Game.money(p.safe), Game.money(need)], 15))
		b.add_child(UI.lab("Employees collect their pay each morning. Anyone unpaid does nothing.", 13, UI.DIM, true))
		var r := UI.row([])
		for n in [100, 500, 2000]: r.add_child(UI.btn("Add %s" % Game.money(n), func():
			if Game.pay(n, false, true): p.safe += n; _pay_now(p); re()))
		r.add_child(UI.btn("Take all", func(): Game.earn(p.safe); Game.S.stats.earned -= p.safe; p.safe = 0; re()))
		b.add_child(r))

func _pay_now(p: Dictionary) -> void:
	for st in p.staff:
		if not st.get("paid", false) and st.get("jail", 0) < Game.S.day and p.safe >= Data.STAFF[st.r].wage: p.safe -= Data.STAFF[st.r].wage; st.paid = true

# ------------------------------------------------------------------ shops
func _buy_row(id: String, discount := 1.0) -> Control:
	var d := Data.info(id)
	var p := int(ceil(d.p * discount))
	var ok: bool = Game.S.lvl >= d.get("lvl", 0)
	var sub := Game.money(p) if ok else "Needs %s" % Data.lv_name(d.lvl)
	if id == "barrel" and not Game.S.ready: ok = false; sub = "\"Come back when you've earned a grudge.\""
	if Data.MIXERS.has(id): sub += "   adds " + Data.EFFECTS[d.e].n
	var buy := func(n: int) -> void:
		var it := Game.mk(id, n)
		if not Game.can_fit(it): Game.say("Pockets are full!", UI.RED); return
		if Game.pay(p * n): Game.add_item(it); Game.quest("buy_" + id); Game.haptic(15, 0.5); re()
	var r := UI.row([Slot.make(Game.mk(id), func(): pass, 44), UI.col([UI.lab(d.n, 15), UI.lab(sub, 12, UI.GREEN if ok else UI.RED)], 0), UI.btn("Buy 1", buy.bind(1), Color.WHITE, 66, ok)])
	if Data.stack_max(id) > 1 and d.p < 500: r.add_child(UI.btn("x5", buy.bind(5), Color.WHITE, 46, ok))
	if Data.stack_max(id) >= 20: r.add_child(UI.btn("x20", buy.bind(20), Color.WHITE, 46, ok))
	return UI.card(r)

func shop(title: String, stock: Array, _id: String) -> void:
	open(title, Vector2(780, 490), func(b):
		var g := GridContainer.new()
		g.columns = 2
		var other := UI.col([])
		for id in stock:
			match id:
				"@mixers": for m in Data.MIXERS: g.add_child(_buy_row(m))
				"@sell": other.add_child(_sell_list())
				"@props":
					for pid in Data.PROPS:
						var d: Dictionary = Data.PROPS[pid]
						other.add_child(UI.card(UI.row([UI.col([UI.lab(d.n, 16), UI.lab("%d station slots, %d employees, %d cars, %s" % [d.slots, d.staff, d.cars, Data.district_at(Data.lot_center(d.lot)).n if not d.has("at") else "the sewers"], 12, UI.DIM)], 0), UI.btn("Owned" if Game.S.props[pid].own else ("Occupied" if d.has("beat") and not Game.S.beat else "Buy " + Game.money(d.p) + (" (bank)" if d.bank else "")), func(): Game.world.buy_prop(pid); re(), UI.GREEN, 190, not Game.S.props[pid].own and (Game.S.beat or not d.has("beat")))])))
					for bid in Data.BIZ: other.add_child(_biz_row(bid))
				"@cars":
					for v in Data.VEHICLES:
						var d: Dictionary = Data.VEHICLES[v]
						var ok: bool = Game.S.lvl >= d.lvl
						other.add_child(UI.card(UI.row([UI.col([UI.lab(d.n, 16), UI.lab("%d trunk slots, top speed %d mph%s" % [d.slots, int(d.spd * 2.9), "" if ok else ", needs " + Data.lv_name(d.lvl)], 12, UI.DIM if ok else UI.RED)], 0), UI.btn("Buy %s (bank)" % Game.money(d.p), func():
							if Game.pay(d.p, true): Game.world.buy_car(v); Game.say("Your %s is parked out front." % d.n, UI.GREEN); Game.add_xp(100); close(), UI.GREEN, 190, ok)])))
				"@paint":
					if Game.S.cars.is_empty(): other.add_child(UI.lab("Lou only paints cars you own.", 15, UI.DIM))
					for i in Game.S.cars.size():
						var r := UI.row([UI.grow(UI.lab(Data.VEHICLES[Game.S.cars[i].id].n, 15))])
						for c in ["e6e2d6", "26262c", "a83c32", "38546e", "5da36a", "ff8a1f", "8b62b8", "ffcb3c"]:
							r.add_child(_swatch(c, func():
								if Game.pay(150):
									Game.S.cars[i].col = c
									for v in get_tree().get_nodes_in_group("car"): if v.owned == i: v.get_child(0).mesh = Props.car(v.vid, Color(c))))
						other.add_child(UI.card(r))
				"@clothes":
					for part in [["Shirt ($40)", "shirt", ["3f7bbf", "d6564a", "e8b23c", "5da36a", "8b62b8", "e6e2d6", "26262c", "ff7ac0"]], ["Pants ($40)", "pants", ["3a3f4c", "4b4238", "26262c", "6b5a44", "e6e2d6", "38546e"]]]:
						var r := UI.row([UI.grow(UI.lab(part[0], 15))])
						for c in part[2]: r.add_child(_swatch(c, func(): if Game.pay(40): Game.S.looks[part[1]] = c; Game.player.rebuild_look()))
						other.add_child(UI.card(r))
					other.add_child(_look_row("Hat ($60)", "hat", ["None", "Bucket", "Beanie", "Bandana"], [0, 1, 2, 5], 60))
				"@hair":
					other.add_child(_look_row("Hair ($25)", "hair", ["Bald", "Short", "Curly", "Mohawk", "Long", "Bun", "Sides"], [0, 1, 2, 3, 4, 5, 6], 25))
					other.add_child(_look_row("Beard ($15)", "beard", ["None", "Stache", "Chin", "Fancy"], [0, 1, 2, 3], 15))
					var r := UI.row([UI.grow(UI.lab("Dye ($20)", 15))])
					for c in ["2a1e16", "5a3a22", "a86b32", "d9b25a", "b5452a", "4ab0a8", "ff5ac8"]: r.add_child(_swatch(c, func(): if Game.pay(20): Game.S.looks.hc = c; Game.player.rebuild_look()))
					other.add_child(UI.card(r))
				"@tattoo":
					other.add_child(_look_row("Design ($80)", "tat", Data.TATTOOS, range(Data.TATTOOS.size()), 80))
					var r := UI.row([UI.grow(UI.lab("Ink ($20)", 15))])
					for c in ["1c2a3a", "1a1a1c", "7a1f26", "1f5a3a", "3f3f9e", "c98a2e"]: r.add_child(_swatch(c, func(): if Game.pay(20): Game.S.looks.ink = c; Game.player.rebuild_look()))
					other.add_child(UI.card(r))
				"@staff": other.add_child(_hire())
				_: g.add_child(_buy_row(id))
		var v := UI.col([])
		if g.get_child_count() > 0: v.add_child(g)
		v.add_child(other)
		b.add_child(UI.row([UI.lab("Cash %s" % Game.money(Game.S.cash), 14, UI.GREEN), UI.lab("Bank %s" % Game.money(Game.S.bank), 14, UI.BLUE)], 20))
		b.add_child(UI.scroll(v, Vector2(745, 370))))

func _swatch(c: String, cb: Callable) -> Button:
	var b := UI.btn("", cb, Color.WHITE, 38)
	b.add_theme_stylebox_override("normal", UI.box(Color(c), 8, 4, 2, Color(1, 1, 1, 0.4)))
	return b

func _look_row(t: String, k: String, names: Array, vals: Array, cost: int) -> Control:
	var r := UI.row([UI.grow(UI.lab(t, 15))], 4)
	for i in names.size(): r.add_child(UI.btn(names[i], func(): if Game.pay(cost): Game.S.looks[k] = vals[i]; Game.player.rebuild_look(); re(), UI.GOLD if Game.S.looks.get(k, 0) == vals[i] else Color.WHITE, 66))
	return UI.card(r)

func _sell_list() -> Control:
	var v := UI.col([UI.lab("Sell to Mort (half price)", 14, UI.GOLD)])
	for i in Game.S.inv.size():
		var it = Game.S.inv[i]
		if it == null or it.id == "prod": continue
		var p := int(Data.info(it.id).p * 0.5)
		if p <= 0: continue
		v.add_child(UI.card(UI.row([Slot.make(it, func(): pass, 40), UI.grow(UI.lab(Game.item_name(it), 15)), UI.btn("Sell 1 (%s)" % Game.money(p), func(): Game.take_slot(Game.S.inv, i, 1); Game.earn(p); re(), UI.GREEN)])))
	return v

func _hire() -> Control:
	var v := UI.col([UI.lab("Pick a role, then the property they work at.", 13, UI.DIM)])
	for r in Data.STAFF:
		var d: Dictionary = Data.STAFF[r]
		var row := UI.row([UI.col([UI.lab(d.n, 16, d.c.lightened(0.25)), UI.lab("Signing fee %s, then %s a day" % [Game.money(d.fee), Game.money(d.wage)], 12, UI.DIM)], 0)])
		for pid in Data.PROPS:
			var p: Dictionary = Game.S.props[pid]
			if not p.own or Data.PROPS[pid].staff == 0: continue
			row.add_child(UI.btn("%s %d/%d" % [Data.PROPS[pid].n, p.staff.size(), Data.PROPS[pid].staff], func():
				if Game.pay(d.fee, false, true):
					var names := ["Gertie", "Bubba", "Lyle", "Fern", "Duane", "Trixie", "Cletus", "Mabel", "Ozzy", "Pearl", "Rufus", "Inez"]
					var st := {"r": r, "n": "%s %s" % [names[randi() % 12], ["B.", "K.", "T.", "W.", "Z."][randi() % 5]], "paid": false}
					p.staff.append(st)
					Game.world.add_staff(pid, st)
					Game.quest("hire"); Game.add_xp(80)
					Game.say("%s starts at %s. Leave their wage in the briefcase." % [st.n, Data.PROPS[pid].n], UI.GREEN)
					re(), Color.WHITE, 130, p.staff.size() < Data.PROPS[pid].staff))
		v.add_child(UI.card(row))
	if not Data.PROPS.keys().any(func(k): return Game.S.props[k].own and Data.PROPS[k].staff > 0): v.add_child(UI.lab("You need a property with staff room first (Sweatshop or better).", 14, UI.RED))
	return v

func _biz_row(id: String) -> Control:
	var d: Dictionary = Data.BIZ[id]
	var o: Dictionary = Game.S.biz[id]
	return UI.card(UI.row([UI.col([UI.lab(d.n, 16), UI.lab("Launders up to %s a day" % Game.money(d.cap), 12, UI.DIM)], 0), UI.btn("Owned" if o.own else "Buy %s (bank)" % Game.money(d.p), func():
		if Game.pay(d.p, true): o.own = true; Game.quest("biz"); Game.add_xp(200); Sfx.play("rank"); re(), UI.GREEN, 190, not o.own)]))

func biz(id: String) -> void:
	var d: Dictionary = Data.BIZ[id]
	open(d.n, Vector2(560, 270), func(b):
		var o: Dictionary = Game.S.biz[id]
		if not o.own: b.add_child(_biz_row(id)); b.add_child(UI.lab("Put dirty cash in, get clean bank money the next morning. No weekly ATM limit.", 13, UI.DIM, true)); return
		b.add_child(UI.lab("In the wash: %s of %s today" % [Game.money(o.wash), Game.money(d.cap)], 16))
		b.add_child(UI.bar(float(o.wash) / d.cap, UI.BLUE, 8))
		var r := UI.row([])
		for n in [500, 1000, d.cap]:
			r.add_child(UI.btn("Max" if n == d.cap else Game.money(n), func():
				var x := mini(mini(n, d.cap - int(o.wash)), int(Game.S.cash))
				if x > 0: Game.S.cash -= x; o.wash += x; Sfx.play("cash"); Game.changed.emit(); re(), UI.GREEN, 110))
		b.add_child(r)
		b.add_child(UI.lab("Lands in your bank after you sleep.", 13, UI.DIM)))

func atm() -> void:
	open("ATM", Vector2(520, 270), func(b):
		b.add_child(UI.row([UI.lab("Cash %s" % Game.money(Game.S.cash), 17, UI.GREEN), UI.lab("Bank %s" % Game.money(Game.S.bank), 17, UI.BLUE)], 24))
		b.add_child(UI.lab("Weekly deposits: %s of $10,000" % Game.money(Game.S.week_dep), 13, UI.DIM))
		b.add_child(UI.bar(Game.S.week_dep / 10000.0, UI.BLUE, 6))
		var r := UI.row([UI.lab("Deposit", 14)])
		var q := UI.row([UI.lab("Withdraw", 14)])
		for n in [100, 500, 1000, 1000000]:
			r.add_child(UI.btn("Max" if n > 9999 else Game.money(n), func(): Game.deposit(n); re(), UI.BLUE, 84))
			q.add_child(UI.btn("Max" if n > 9999 else Game.money(n), func(): Game.withdraw(n); re(), UI.GREEN, 84))
		b.add_child(r); b.add_child(q))

# ------------------------------------------------------------------ people
func pitch(n: NPC) -> void:
	var c: Dictionary = Game.S.cust[n.nm]
	open("Pitch to %s" % n.nm, Vector2(600, 400), func(b):
		b.add_child(UI.lab("Relationship %.1f / 5     Expects %s or better" % [c.rel, Data.QUALITY[c.min_q]], 13, UI.DIM))
		b.add_child(UI.row([UI.lab("Loves:", 13, UI.DIM), UI.fx_line(c.pref)]))
		var v := UI.col([])
		for i in Game.S.inv.size():
			var it = Game.S.inv[i]
			if it == null or it.id != "prod" or it.pk == "" or it.pk == "brick": continue
			var u: int = Data.PACK_UNITS[it.pk]
			var p := int(Game.S.strains[it.s].price * u)
			var fair = Game.unit_value(it.s, it.q) * u * Data.district(c.d).pay
			var ch := clampf(Game.appeal(it.s, it.q, c) * 1.25 - (p / maxf(1.0, fair) - 1.0) * 1.1 - (0.5 if Game.abs_min() - int(c.last) < 180 else 0.0), 0.03, 0.97)
			v.add_child(UI.card(UI.row([Slot.make(it, func(): pass, 46), UI.col([UI.lab(Game.item_name(it), 15), UI.lab("%d%% chance" % int(ch * 100), 12, UI.GOLD)], 0), UI.btn("Offer at %s" % Game.money(p), func():
				Game.player.dealing = 2.5
				var used := Game.take_slot(Game.S.inv, i, 1)
				close()
				if randf() < ch:
					Game.earn(p); Game.add_xp(10 + u * 4); c.rel = minf(5.0, c.rel + 0.2); c.last = Game.abs_min()
					Game.S.stats.deals += 1; Game.S.stats.sold += u
					n.say("Deal. Pleasure."); if is_instance_valid(n): n.consume(used.s)
				else:
					Game.add_item(used); c.last = Game.abs_min() - 60
					n.say("Hard pass."), UI.GREEN, 140)])))
		if v.get_child_count() == 0: v.add_child(UI.lab("You have nothing packaged. Baggies and jars only.", 14, UI.RED))
		b.add_child(UI.scroll(v, Vector2(560, 230))))

func dealer(id: String) -> void:
	var d: Dictionary = Game.S.dealers[id]
	open(Data.DEALERS[id].n, Vector2(720, 430), func(b):
		b.add_child(UI.row([UI.grow(UI.lab("Sold %d units. Keeps 20%%." % d.sold, 14, UI.DIM)), UI.btn("Collect %s" % Game.money(d.cash), func(): Game.earn(d.cash); d.cash = 0; re(), UI.GREEN, 160, d.cash > 0)]))
		var give := func(i: int) -> void:
			var it = Game.S.inv[i]
			if it == null or it.id != "prod" or it.pk == "": Game.say("Dealers only take packaged product.", UI.GOLD); return
			if d.stock.size() >= 10: Game.say("Their coat is full.", UI.RED); return
			d.stock.append(it); Game.S.inv[i] = null
			Game.changed.emit(); re()
		var back := func(i: int) -> void:
			if i < d.stock.size() and Game.can_fit(d.stock[i]): Game.add_item(d.stock[i]); d.stock.remove_at(i); re()
		var st: Array = d.stock.duplicate()
		while st.size() < 10: st.append(null)
		b.add_child(UI.row([UI.col([UI.lab("Pockets", 14, UI.GOLD), _grid(Game.S.inv, give)]), UI.col([UI.lab("Their stock", 14, UI.GOLD), _grid(st, back)])], 20)))

func search(cop: NPC) -> void:
	var st := {"t": 0.0, "h": -1}
	open("Body search in progress...", Vector2(560, 270), func(b):
		b.add_child(UI.lab("Tap ONE item to palm it. Anything illegal they find gets you arrested.", 14, UI.DIM, true))
		b.add_child(_grid(Game.S.inv, func(i): st.h = i; re(), 8, st.h))
		var p := UI.bar(st.t, Color.WHITE, 7)
		b.add_child(p)
		st.p = p)
	var tw := create_tween()
	tw.tween_method(func(x): st.t = x; if is_instance_valid(st.p): st.p.value = x, 0.0, 1.0, 5.5)
	tw.tween_callback(func(): close(); Game.police.finish_search(cop, st.h))
	hud.modal_root.get_child(0).tree_exited.connect(func(): if tw.is_running() and Game.police.searching and st.t < 0.99: tw.kill(); Game.police.finish_search(cop, st.h))

# ------------------------------------------------------------------ stations
func station(pid: String, i: int) -> void:
	var p: Dictionary = Game.S.props[pid]
	if not p.own or p.slots[i] == null: return
	var s: Dictionary = p.slots[i]
	var d: Dictionary = Data.STATIONS[s.t]
	open(d.n, Vector2(560, 330), func(b):
		var busy: bool = s.get("seed", "") != "" or s.get("out", null) != null or (s.has("box") and s.box.any(func(q): return q != null))
		if d.k in ["pot", "mush"]:
			b.add_child(UI.lab("Soil uses left: %d" % s.soil, 14))
			if s.seed != "":
				b.add_child(UI.lab("%s, %d%% grown, quality %s" % [Game.S.strains[s.seed].n, int(s.grow * 100), Data.QUALITY[clampi(2 + int(s.q), 0, 4)]], 14))
				b.add_child(UI.bar(s.grow, UI.GREEN, 7))
			if d.k == "pot": b.add_child(UI.row([UI.lab("Water", 13), UI.bar(s.water, UI.BLUE, 7)]))
			b.add_child(UI.lab("Extras in this grow: %s" % ("none" if s.get("fed", []).is_empty() else ", ".join(s.fed.map(func(f): return Data.ITEMS[f].n))), 13, UI.DIM))
		if d.k == "mix":
			b.add_child(UI.lab("Chemist recipe: which mixer should staff add here?", 13, UI.DIM))
			var f := HFlowContainer.new()
			for m in [""] + Data.MIXERS.keys(): f.add_child(UI.btn("None" if m == "" else Data.MIXERS[m].n, func(): s.auto = m; re(), UI.GOLD if s.get("auto", "") == m else Color.WHITE))
			b.add_child(UI.scroll(f, Vector2(520, 130)))
		b.add_child(UI.btn("Pick up station" if not busy else "Empty it before moving it", func():
			var it := Game.mk(s.t)
			if not Game.can_fit(it): Game.say("Pockets are full!", UI.RED); return
			Game.add_item(it); p.slots[i] = null; Game.prop_changed.emit(pid); close(), UI.RED, 0, not busy)))

func mix(pid: String, i: int) -> void:
	if Game.S.props[pid].slots[i] == null: return
	var s: Dictionary = Game.S.props[pid].slots[i]
	var d: Dictionary = Data.STATIONS[s.t]
	var st := {"a": -1, "b": -1, "nm": Game.random_name()}
	open(d.n, Vector2(860, 470), func(b):
		var inv: Array = Game.S.inv
		if st.a >= 0 and (inv[st.a] == null or inv[st.a].id != "prod"): st.a = -1
		if st.b >= 0 and inv[st.b] == null: st.b = -1
		var A = inv[st.a] if st.a >= 0 else null
		var B = inv[st.b] if st.b >= 0 else null
		var res := {}
		var n := 0
		if A != null and B != null: res = Game.mix_result(A.s, B.id); n = mini(mini(A.n, B.n), d.cap)
		var known: bool = not res.is_empty() and Game.S.strains.has(res.id)
		var cl := UI.col([UI.lab("Product", 13, UI.DIM), Slot.make(A, func(): st.a = -1; re(), 78)])
		var cm := UI.col([UI.lab("Mixer", 13, UI.DIM), Slot.make(B, func(): st.b = -1; re(), 78)])
		var out = null
		if not res.is_empty():
			if not known: Game.S.strains["_p"] = {"n": "?", "b": res.b, "fx": res.fx, "known": false, "list": false, "price": 0}; IconBaker.me.cache.erase("prod_p")
			out = Game.mk_prod(res.id if known else "_p", A.q, n)
		var co := UI.col([UI.lab("Result", 13, UI.DIM), Slot.make(out, func(): pass, 78)])
		for c in [cl, cm, co]: c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var info := UI.col([])
		if A != null: info.add_child(UI.lab(Game.S.strains[A.s].n, 14)); info.add_child(UI.fx_line(Game.S.strains[A.s].fx))
		if not res.is_empty():
			info.add_child(UI.lab("becomes", 12, UI.DIM)); info.add_child(UI.fx_line(res.fx))
			var m := 1.0
			for e in res.fx: m += Data.EFFECTS[e].m
			info.add_child(UI.lab("Market value %s each (was %s)" % [Game.money(Data.BASES[res.b].p * m), Game.money(Game.market(A.s))], 14, UI.GREEN))
		b.add_child(UI.row([cl, UI.lab("+", 26), cm, UI.lab("→", 26), co, info], 14))
		if not res.is_empty():
			if known: b.add_child(UI.lab("Known strain: %s" % Game.S.strains[res.id].n, 15, UI.GOLD))
			else:
				var le := LineEdit.new()
				le.text = st.nm; le.max_length = 24
				le.custom_minimum_size = Vector2(300, 40)
				le.text_changed.connect(func(t): st.nm = t)
				b.add_child(UI.row([UI.lab("New strain! Name it:", 15, UI.GOLD), le, UI.btn("Random", func(): st.nm = Game.random_name(); le.text = st.nm)]))
		var loose: Array = []
		b.add_child(UI.lab("Tap a loose product and a mixer from your pockets:", 13, UI.DIM))
		b.add_child(_grid(inv, func(k):
			var it = inv[k]
			if it == null: return
			if it.id == "prod" and it.pk == "": st.a = k
			elif Data.MIXERS.has(it.id): st.b = k
			elif it.id == "prod": Game.say("Only loose product can be mixed.", UI.GOLD)
			re(), 8))
		loose.clear()
		b.add_child(UI.btn("BEGIN (%d units, %d min)" % [n, int(n * d.spd)] if n > 0 else "BEGIN", func():
			Game.S.strains.erase("_p")
			Game.sim.start_mix(pid, i, inv, A.s, A.q, B.id, n, st.nm.strip_edges())
			Sfx.play("smash", -12); Game.haptic(60, 0.7); close(), Color("ffb052"), 0, n > 0)))

func pack(pid: String, _i: int, press: bool) -> void:
	open("Brick Press" if press else "Packing Table", Vector2(700, 440), func(b):
		var inv: Array = Game.S.inv
		b.add_child(UI.lab("20 loose units make 1 brick for your dealers." if press else "Baggies: %d     Jars: %d" % [Game.count("baggie"), Game.count("jar")], 14, UI.DIM))
		var v := UI.col([])
		for k in inv.size():
			var it = inv[k]
			if it == null or it.id != "prod" or it.pk != "": continue
			var r := UI.row([Slot.make(it, func(): pass, 48), UI.col([UI.lab(Game.item_name(it), 15), UI.lab(Data.QUALITY[it.q], 12, Data.QCOL[it.q])], 0)])
			var go := func(pk: String, times: int) -> void:
				var done := 0
				for t in times:
					if not Game.sim.pack(inv, it.s, it.q, pk): break
					done += 1
				if done > 0: Sfx.play("rustle"); Game.haptic(12, 0.4); Game.add_xp(done)
				else: Sfx.play("deny"); Game.say({"bag": "Need baggies (Gulp 'n' Go sells them).", "jar": "Needs 5 loose units and a jar.", "brick": "Needs 20 loose units."}[pk], UI.GOLD)
				Sim_trash(pid, done); re()
			if press: r.add_child(UI.btn("Press brick", go.bind("brick", 1), Color.WHITE, 120))
			else:
				r.add_child(UI.btn("Bag 1", go.bind("bag", 1), Color.WHITE, 70)); r.add_child(UI.btn("Bag all", go.bind("bag", 20), Color.WHITE, 80))
				r.add_child(UI.btn("Jar 1", go.bind("jar", 1), Color.WHITE, 70)); r.add_child(UI.btn("Jar all", go.bind("jar", 4), Color.WHITE, 80))
			v.add_child(UI.card(r))
		if v.get_child_count() == 0: v.add_child(UI.lab("No loose product in your pockets.", 15, UI.RED))
		b.add_child(UI.scroll(v, Vector2(660, 300))))

func Sim_trash(pid: String, n: int) -> void:
	if n >= 5: Game.sim.add_trash(pid, 1)

func harvest(pid: String, i: int) -> void:
	var s: Dictionary = Game.S.props[pid].slots[i]
	var left := {"n": 6}
	open("Snip every bud", Vector2(520, 380), func(b):
		var area := Control.new()
		area.custom_minimum_size = Vector2(480, 290)
		area.draw.connect(func():
			var c := Vector2(240, 280)
			area.draw_line(c, c - Vector2(0, 240), Color("4f7a35"), 9)
			for k in 10:
				var a := -PI / 2 + (k - 4.5) * 0.3
				area.draw_line(c - Vector2(0, 40 + k * 18), c - Vector2(0, 40 + k * 18) + Vector2.from_angle(a) * 85, Color("5f9a45"), 5)
			)
		b.add_child(area)
		var col: Color = Data.BASES[s.seed].c
		for k in 6:
			var bt := UI.btn("", func(): pass, Color.WHITE, 58)
			bt.custom_minimum_size = Vector2(58, 58)
			bt.add_theme_stylebox_override("normal", UI.box(col.lightened(0.1), 29, 0, 3, col.lightened(0.45)))
			bt.position = Vector2(240 + (110 if k % 2 == 0 else -170) * (0.55 + 0.15 * (k / 2)), 215 - k * 38)
			bt.pressed.connect(func():
				bt.queue_free()
				left.n -= 1
				Sfx.play("rustle"); Game.haptic(18, 0.6)
				if left.n <= 0:
					var n: int = Game.sim.harvest(pid, i, Game.S.inv)
					if n > 0: Game.say("Harvested %d units" % n, UI.GREEN); Game.quest("harvest"); Game.add_xp(20)
					else: Game.say("Pockets are full! Make room, then harvest.", UI.RED)
					close())
			area.add_child(bt))

func lab(pid: String, i: int) -> void:
	var st := {"r": 0, "s": 0, "x": 0.0, "g": 0.5}
	open(Data.STATIONS[Game.S.props[pid].slots[i].t].n, Vector2(560, 300), func(b):
		b.add_child(UI.lab("Stop the needle in the green zone (%d of 3)" % (st.r + 1), 15))
		var a := Control.new()
		a.custom_minimum_size = Vector2(520, 110)
		st.g = randf_range(0.25, 0.8)
		var w = 0.17 - st.r * 0.03
		var t0 := Time.get_ticks_msec()
		a.draw.connect(func():
			st.x = 0.5 + 0.5 * sin((Time.get_ticks_msec() - t0) * 0.0024 * (1.0 + st.r * 0.35))
			a.draw_rect(Rect2(0, 40, 520, 26), Color(1, 1, 1, 0.14))
			a.draw_rect(Rect2((st.g - w) * 520, 40, w * 1040, 26), Color(UI.GREEN, 0.55))
			a.draw_rect(Rect2((st.g - w * 0.35) * 520, 40, w * 0.7 * 520, 26), UI.GREEN)
			a.draw_rect(Rect2(st.x * 520 - 3, 28, 6, 50), Color.WHITE))
		a.set_script(load("res://scripts/ui/redraw.gd"))
		b.add_child(a)
		b.add_child(UI.btn("STOP", func():
			var e := absf(st.x - st.g)
			if e < w * 0.35: st.s += 2; Sfx.play("ding"); Game.haptic(30, 0.8)
			elif e < w: st.s += 1; Sfx.play("pick")
			else: Sfx.play("deny")
			st.r += 1
			if st.r >= 3:
				var q := int(round(st.s / 6.0 * 3.0))
				if Game.sim.start_lab(pid, i, Game.S.inv, q): Game.say("Batch started. Quality: %s" % Data.QUALITY[q], Data.QCOL[q]); Game.add_xp(25)
				close()
			else: re(), Color("ffb052"))))

# ------------------------------------------------------------------ phone
const APPS := ["Messages", "Products", "Map", "Supplier", "Delivery", "Bank", "Contacts", "Dealers", "Properties", "Journal"]

func phone() -> void:
	open("Phone  %s" % Game.clock_text(), Vector2(1000, 500), func(b):
		var side := UI.col([], 4)
		side.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for a in APPS: side.add_child(UI.btn(a, func(): app = a; re(), UI.GOLD if a == app else Color.WHITE, 126))
		var v := UI.col([])
		var r := UI.row([UI.scroll(side, Vector2(134, 410))], 14)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if app == "Map":
			var m := MapView.new()
			m.hud = hud
			m.custom_minimum_size = Vector2(790, 408)
			r.add_child(UI.grow(m))
		else:
			call("_app_" + app.to_lower(), v)
			r.add_child(UI.grow(UI.scroll(v, Vector2(790, 408))))
		b.add_child(r))

func _app_messages(v: Control) -> void:
	if not Game.S.tribute.is_empty():
		v.add_child(UI.card(UI.row([UI.col([UI.lab("Boss Marmaduke demands %s" % Game.money(Game.S.tribute.amt), 15), UI.lab("Pay for four quiet days, or expect a visit. Expires tonight.", 12, UI.DIM)], 0), UI.btn("Pay", func(): Game.events.pay_tribute(); re(), UI.GOLD, 80), UI.btn("Refuse", func(): Game.events.refuse(); re(), UI.RED, 90)]), Color(0.7, 0.4, 1.0, 0.18)))
	if Game.events.group_live():
		var g: Dictionary = Game.S.group
		v.add_child(UI.card(UI.row([UI.col([UI.lab("%s want %d units" % [Data.GROUPS[g.g].n, g.want], 15), UI.lab("%s, until 11 PM today" % Data.district(g.d).n, 12, UI.DIM)], 0), UI.btn("GPS", func(): Game.S.way = Game.events.group_pos(); Game.say("Waypoint set."))]), Color(0.4, 0.95, 0.7, 0.14)))
	for o in Game.S.orders:
		var c: Dictionary = Game.S.cust[o.c]
		var have := 0
		for s in Game.S.inv: if s != null and s.id == "prod" and s.s == o.s and s.pk in ["bag", "jar"]: have += s.n * Data.PACK_UNITS[s.pk]
		var info := UI.col([UI.lab("%s wants %d %s for %s" % [o.c, o.u, Game.S.strains[o.s].n, Game.money(o.p)], 15),
			UI.lab("%s, %s, %s or better. You have %d." % [Data.WINDOWS[o.w], Data.district(c.d).n, Data.QUALITY[c.min_q], have], 12, UI.DIM)], 0)
		if o.st == "ok":
			v.add_child(UI.card(UI.row([info, UI.lab("Accepted" if o.day == Game.S.day else "Tomorrow", 14, UI.GREEN), UI.btn("GPS", func(): Game.S.way = Game.world.pop.meet_pos(o); Game.say("Waypoint set.")), UI.btn("Cancel", func(): Game.S.orders.erase(o); c.rel = maxf(0, c.rel - 0.3); re(), UI.RED)]), Color(0.4, 0.9, 0.5, 0.1)))
		else: v.add_child(UI.card(UI.row([info, UI.btn("Accept", func(): _accept(o), UI.GREEN), UI.btn("Counter", func(): _counter(o), UI.GOLD), UI.btn("Reject", func(): Game.S.orders.erase(o); re(), UI.RED)]), Color(0.45, 0.7, 1.0, 0.14)))
	if Game.S.orders.is_empty(): v.add_child(UI.lab("No open orders. Customers text during the day.", 14, UI.DIM))
	v.add_child(UI.lab("Inbox", 14, UI.GOLD))
	for m in Game.S.msgs.slice(0, 14): v.add_child(UI.card(UI.col([UI.row([UI.lab(m.w, 13, UI.BLUE), UI.space(), UI.lab("Day %d, %s" % [m.d, Game.clock_text(m.m)], 11, UI.DIM)]), UI.lab(m.t, 13, Color(1, 1, 1, 0.88), true)], 1)))

func _accept(o: Dictionary) -> void:
	open("When?", Vector2(560, 200), func(b):
		b.add_child(UI.lab("Pick a delivery window for %s." % o.c, 14, UI.DIM))
		var r := UI.row([])
		for w in 4:
			var late: bool = Game.clock > Data.WIN_T[w][1] - 40
			r.add_child(UI.btn(Data.WINDOWS[w] + ("\ntomorrow" if late else ""), func():
				o.w = w; o.day = Game.S.day + (1 if late else 0); o.st = "ok"
				Game.quest("accept"); Game.S.way = Game.world.pop.meet_pos(o)
				Game.say("Meet %s in %s, %s%s" % [o.c, Data.district(Game.S.cust[o.c].d).n, Data.WINDOWS[w].to_lower(), " tomorrow" if late else ""], UI.GREEN)
				phone(), UI.GREEN if w == Game.window_now() else Color.WHITE, 122))
		b.add_child(r))

func _counter(o: Dictionary) -> void:
	var st := {"u": int(o.u), "p": int(o.p)}
	open("Counter-offer to %s" % o.c, Vector2(560, 270), func(b):
		var step := maxi(5, int(o.p * 0.05))
		b.add_child(UI.row([UI.grow(UI.lab("Units", 15)), UI.btn("-", func(): st.u = maxi(1, st.u - 1); re(), Color.WHITE, 50), UI.lab("  %d  " % st.u, 19), UI.btn("+", func(): st.u += 1; re(), Color.WHITE, 50)]))
		b.add_child(UI.row([UI.grow(UI.lab("Total price", 15)), UI.btn("-", func(): st.p = maxi(1, st.p - step); re(), Color.WHITE, 50), UI.lab("  %s  " % Game.money(st.p), 19, UI.GREEN), UI.btn("+", func(): st.p += step; re(), Color.WHITE, 50)]))
		b.add_child(UI.lab("Fair price is about %s. One shot: a bad offer loses the order." % Game.money(Game.market(o.s) * st.u * Data.district(Game.S.cust[o.c].d).pay), 13, UI.DIM, true))
		b.add_child(UI.btn("Send offer", func():
			if Game.sim.counter(o, st.u, st.p): Game.say("%s: fine, deal." % o.c, UI.GREEN); Game.add_xp(8); _accept(o)
			else: Game.S.orders.erase(o); Sfx.play("deny"); Game.say("%s: lol no." % o.c, UI.RED); phone(), UI.GOLD)))

func _app_products(v: Control) -> void:
	for id in Game.S.strains:
		var s: Dictionary = Game.S.strains[id]
		if not s.known: continue
		var step := maxi(1, int(Game.market(id) * 0.05))
		v.add_child(UI.card(UI.row([Slot.make(Game.mk_prod(id, 2, 1), func(): pass, 50), UI.col([UI.lab(s.n, 16), UI.fx_line(s.fx)], 0), UI.col([UI.lab("Market %s" % Game.money(Game.market(id)), 11, UI.DIM), UI.row([UI.btn("-", func(): s.price = maxi(1, s.price - step); re(), Color.WHITE, 38), UI.lab(Game.money(s.price), 16, UI.GREEN), UI.btn("+", func(): s.price = mini(s.price + step, Game.market(id) * 2); re(), Color.WHITE, 38)], 5)], 0), UI.btn("Listed" if s.list else "Unlisted", func(): s.list = not s.list; re(), UI.GREEN if s.list else UI.DIM, 92)])))

func _app_supplier(v: Control) -> void:
	var S: Dictionary = Game.S
	var lim: int = 150 + S.lvl * 150
	v.add_child(UI.lab("Shipments land at a dead drop in about an hour.", 13, UI.DIM))
	v.add_child(UI.card(UI.row([UI.btn("Pay cash" if not S.credit else "Pay later", func(): S.credit = not S.credit; re(), UI.BLUE if S.credit else UI.GREEN, 110), UI.grow(UI.lab("You owe %s of %s credit%s" % [Game.money(S.debt), Game.money(lim), "" if S.debt == 0 else ", due by day %d" % (S.debt_day + 5)], 13, UI.DIM if S.debt == 0 else UI.GOLD)), UI.btn("Pay it off", func():
		if Game.pay(S.debt, false, true): S.debt = 0; Game.say("Debt cleared.", UI.GREEN); re(), UI.GOLD, 110, S.debt > 0)])))
	for id in Data.SUPPLIER:
		var d: Dictionary = Data.ITEMS[id]
		var ok: bool = Game.S.lvl >= d.lvl
		var buy := func(n: int) -> void:
			if Game.S.drops.size() >= 4: Game.say("Too many shipments waiting. Go pick some up.", UI.RED); return
			var paid := false
			if S.credit:
				if S.debt + d.p * n > lim: Game.say("That's over your credit limit.", UI.RED); return
				if S.debt == 0: S.debt_day = S.day
				S.debt += d.p * n; paid = true
			else: paid = Game.pay(d.p * n, false, true)
			if paid:
				var open_: Array = range(Data.DROPS.size()).filter(func(k): return not Game.S.drops.any(func(x): return x.i == k))
				var cheap: bool = Game.S.stats.deals < 6
				Game.S.drops.append({"i": open_[randi() % open_.size()] if not cheap else ([0, 4].filter(func(k): return k in open_) + open_)[0], "at": Game.abs_min() + (25 if cheap else 60), "ready": false, "items": [Game.mk(id, n)]})
				Game.quest("supplier")
				Game.say("Ordered. Watch for a text.", UI.GREEN); re()
		v.add_child(UI.card(UI.row([Slot.make(Game.mk(id), func(): pass, 46), UI.col([UI.lab(d.n, 15), UI.lab("%s, makes %s" % [Game.money(d.p), Data.BASES[d.s].n] if ok else "Needs %s" % Data.lv_name(d.lvl), 12, UI.GREEN if ok else UI.RED)], 0), UI.btn("1", buy.bind(1), Color.WHITE, 46, ok), UI.btn("5", buy.bind(5), Color.WHITE, 46, ok), UI.btn("10", buy.bind(10), Color.WHITE, 46, ok)])))

func _app_delivery(v: Control) -> void:
	var own: Array = Game.S.props.keys().filter(func(k): return Game.S.props[k].own)
	if own.is_empty(): v.add_child(UI.lab("Buy a property first.", 15, UI.RED)); return
	if not cart.has("p") or not cart.p in own: cart = {"p": own[-1], "i": {}}
	var r := UI.row([UI.lab("Deliver to", 14)])
	for p in own: r.add_child(UI.btn(Data.PROPS[p].n, func(): cart.p = p; re(), UI.GOLD if cart.p == p else Color.WHITE))
	v.add_child(r)
	var tot := 0
	var g := GridContainer.new()
	g.columns = 2
	for id in Data.DELIVERY:
		var d := Data.info(id)
		var n: int = cart.i.get(id, 0)
		var ok: bool = Game.S.lvl >= d.get("lvl", 0)
		tot += n * d.p
		var stp := 5 if d.p < 60 else 1
		g.add_child(UI.card(UI.row([Slot.make(Game.mk(id), func(): pass, 38), UI.col([UI.lab(d.n, 13), UI.lab(Game.money(d.p) if ok else Data.lv_name(d.lvl), 11, UI.GREEN if ok else UI.RED)], 0), UI.btn("-", func(): cart.i[id] = maxi(0, n - stp); re(), Color.WHITE, 36), UI.lab(str(n), 15), UI.btn("+", func(): cart.i[id] = mini(40, n + stp); re(), Color.WHITE, 36, ok)])))
	v.add_child(g)
	v.add_child(UI.btn("Order: %s + $200 fee" % Game.money(tot), func():
		if Game.pay(tot + 200):
			var items: Array = []
			for id in cart.i:
				var n: int = cart.i[id]
				while n > 0: items.append(Game.mk(id, mini(n, Data.stack_max(id)))); n -= Data.stack_max(id)
				if cart.i[id] > 0: Game.quest("buy_" + id)
			Game.S.deliveries.append({"p": cart.p, "at": Game.abs_min() + 60, "items": items})
			cart.i = {}
			Game.say("Truck arrives in about an hour.", UI.GREEN); re(), UI.GREEN, 0, tot > 0))
	for d in Game.S.deliveries: v.add_child(UI.lab("On the way to %s: %d stacks" % [Data.PROPS[d.p].n, d.items.size()], 13, UI.DIM))
var cart := {}

func _app_bank(v: Control) -> void:
	v.add_child(UI.row([UI.lab("Cash %s" % Game.money(Game.S.cash), 20, UI.GREEN), UI.lab("Bank %s" % Game.money(Game.S.bank), 20, UI.BLUE)], 30))
	v.add_child(UI.lab("Weekly ATM deposits: %s of $10,000. Resets every 7 days." % Game.money(Game.S.week_dep), 13, UI.DIM))
	v.add_child(UI.bar(Game.S.week_dep / 10000.0, UI.BLUE, 8))
	v.add_child(UI.lab("Over the limit? Launder through a front business.", 14, UI.GOLD))
	for id in Data.BIZ:
		var o: Dictionary = Game.S.biz[id]
		v.add_child(UI.card(UI.row([UI.col([UI.lab(Data.BIZ[id].n, 15), UI.lab("In the wash %s of %s" % [Game.money(o.wash), Game.money(Data.BIZ[id].cap)] if o.own else "Not owned (%s)" % Game.money(Data.BIZ[id].p), 12, UI.DIM)], 0), UI.btn("GPS", func(): Game.S.way = Game.world.city.spots[id]; Game.say("Waypoint set."))])))

func _app_contacts(v: Control) -> void:
	for d in Data.DISTRICTS:
		v.add_child(UI.lab(d.n, 14, UI.GOLD if Game.S.lvl >= d.lvl else UI.DIM))
		for n in Data.CUST_NAMES[d.id]:
			var c: Dictionary = Game.S.cust[n]
			var st: String = "Customer" if c.on else ("Not a customer yet" if Game.S.lvl >= d.lvl else "Needs " + Data.lv_name(d.lvl))
			if c.on and c.get("dl", "") != "": st = "Served by " + Data.DEALERS[c.dl].n
			if c.dead >= Game.S.day: st = "In the hospital"
			v.add_child(UI.card(UI.row([UI.col([UI.lab(n, 15), UI.lab("%s, wants %s or better" % [st, Data.QUALITY[c.min_q]], 12, UI.GREEN if c.on else UI.DIM), UI.fx_line(c.pref)], 0), UI.col([UI.lab("Trust", 11, UI.DIM), UI.bar(c.rel / 5.0, Color("ff7ac0"), 7), UI.lab("Hooked", 11, UI.DIM), UI.bar(c.add, UI.GOLD, 7)], 2)])))

func _assign(id: String) -> void:
	var d: String = Data.DEALERS[id].d
	open("Who does %s look after?" % Data.DEALERS[id].n, Vector2(640, 420), func(b):
		var mine: int = Game.S.cust.values().filter(func(c): return c.get("dl", "") == id).size()
		b.add_child(UI.lab("Assigned customers stop texting you and buy from %s instead. %d of 10 taken." % [Data.DEALERS[id].n, mine], 13, UI.DIM, true))
		var v := UI.col([])
		for n in Game.S.cust:
			var c: Dictionary = Game.S.cust[n]
			if not c.on or c.d != d: continue
			var on: bool = c.get("dl", "") == id
			v.add_child(UI.card(UI.row([UI.grow(UI.lab(n, 15)), UI.btn("Assigned" if on else "Assign", func(): c.dl = "" if on else id; re(), UI.GREEN if on else Color.WHITE, 110, on or mine < 10)])))
		if v.get_child_count() == 0: v.add_child(UI.lab("No customers in %s yet. Hand out samples there first." % Data.district(d).n, 14, UI.RED))
		b.add_child(UI.scroll(v, Vector2(600, 280))))

func _app_dealers(v: Control) -> void:
	for id in Data.DEALERS:
		var d: Dictionary = Data.DEALERS[id]
		var o: Dictionary = Game.S.dealers[id]
		var units := 0
		for s in o.stock: units += s.n * Data.PACK_UNITS[s.pk]
		v.add_child(UI.card(UI.row([UI.col([UI.lab("%s, %s" % [d.n, Data.district(d.d).n], 15), UI.lab("%d units in stock, %d sold" % [units, o.sold] if o.own else "Hire for %s at %s" % [Game.money(d.fee), Data.lv_name(d.lvl)], 12, UI.DIM)], 0), UI.lab(Game.money(o.cash) if o.own else "", 16, UI.GREEN), UI.btn("Customers", func(): _assign(id), UI.BLUE, 100, o.own), UI.btn("GPS", func(): var n: NPC = Game.world.pop.find(id); if n: Game.S.way = n.global_position; Game.say("Waypoint set."))])))

func _app_properties(v: Control) -> void:
	for pid in Data.PROPS:
		var p: Dictionary = Game.S.props[pid]
		var d: Dictionary = Data.PROPS[pid]
		var c := UI.col([UI.row([UI.grow(UI.lab(d.n, 16, UI.GOLD if p.own else UI.DIM)), UI.lab("Briefcase %s" % Game.money(p.safe) if p.own and d.staff > 0 else ("" if p.own else Game.money(d.p)), 13, UI.GREEN), UI.btn("GPS", func(): Game.S.way = Game.world.props[pid].c; Game.say("Waypoint set."))])])
		for st in p.staff:
			var jail: bool = st.get("jail", 0) >= Game.S.day
			var r := UI.row([UI.grow(UI.lab("%s (%s) %s" % [st.n, Data.STAFF[st.r].n, "in jail" if jail else ("working" if st.get("paid", false) else "unpaid")], 13))])
			if jail: r.add_child(UI.btn("Bail $500", func(): if Game.pay(500): st.jail = 0; re(), UI.RED))
			if st.r == "handler": r.add_child(UI.btn("Ships to dealers: %s" % ("on" if st.get("ship", false) else "off"), func(): st.ship = not st.get("ship", false); re(), UI.GREEN if st.get("ship", false) else Color.WHITE))
			var room: Array = Data.PROPS.keys().filter(func(k): return k != pid and Game.S.props[k].own and Game.S.props[k].staff.size() < Data.PROPS[k].staff)
			if not room.is_empty() and not jail: r.add_child(UI.btn("Move to %s" % Data.PROPS[room[0]].n, func(): p.staff.erase(st); Game.S.props[room[0]].staff.append(st); Game.world.respawn_staff(); re()))
			r.add_child(UI.btn("Fire", func(): p.staff.erase(st); Game.world.respawn_staff(); re(), UI.RED))
			c.add_child(r)
		v.add_child(UI.card(c))
	v.add_child(UI.lab("Staff take supplies from the storage shelf and put finished goods back there. Set a chemist's recipe with the ••• button at a Mixing Station.", 12, UI.DIM, true))

func _app_journal(v: Control) -> void:
	var S: Dictionary = Game.S
	v.add_child(UI.lab("%s     XP %d / %d" % [Data.lv_name(S.lvl), S.xp, Data.xp_for(S.lvl)], 16, UI.GOLD))
	for i in range(maxi(0, S.quest - 2), mini(Data.QUESTS.size(), S.quest + 3)):
		var q: Dictionary = Data.QUESTS[i]
		v.add_child(UI.card(UI.row([UI.grow(UI.lab(q.t, 14, UI.GREEN if i < S.quest else (Color.WHITE if i == S.quest else UI.DIM), true)), UI.lab("Done" if i < S.quest else "+%d XP%s" % [q.xp, "  " + Game.money(q.r) if q.r > 0 else ""], 12, UI.DIM)])))
	v.add_child(UI.lab("Deals %d    Units sold %d    Earned %s    Raids repelled %d    Heat %d%%" % [S.stats.deals, S.stats.sold, Game.money(S.stats.earned), S.stats.raids, int(S.heat)], 13, UI.DIM, true))
	v.add_child(UI.btn("Save game", func(): Game.say("Game saved." if Game.save_game() else "Save failed.", UI.GREEN), Color.WHITE, 150))
	var bl: Array = Game.events.badges()
	v.add_child(UI.lab("Achievements  %d / %d" % [S.ach.size(), bl.size()], 14, UI.GOLD))
	var ag := GridContainer.new()
	ag.columns = 2
	for a in bl: ag.add_child(UI.card(UI.col([UI.lab(a[0], 14, UI.GOLD if S.ach.has(a[0]) else UI.DIM), UI.lab(a[1], 11, UI.DIM)], 0)))
	v.add_child(ag)
	v.add_child(UI.lab("District unlocks", 14, UI.GOLD))
	for d in Data.DISTRICTS: v.add_child(UI.lab("%s: %s" % [d.n, "open" if S.lvl >= d.lvl else "needs " + Data.lv_name(d.lvl)], 13, UI.GREEN if S.lvl >= d.lvl else UI.DIM))
