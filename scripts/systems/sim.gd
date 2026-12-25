class_name Sim
extends Node
## Everything that advances with the in-game clock: stations, orders, dealers, staff, laundering.

var _hour := -1

func _ready() -> void:
	Game.sim = self
	Game.ticked.connect(_tick)
	Game.day_started.connect(_new_day)

func _tick() -> void:
	var S: Dictionary = Game.S
	for pid in S.props:
		if S.props[pid].own: _tick_prop(pid, S.props[pid])
	_tick_orders()
	for i in range(S.deliveries.size() - 1, -1, -1):
		var d: Dictionary = S.deliveries[i]
		if Game.abs_min() >= d.at:
			var lost := 0
			for it in d.items: lost += Game.put_in(S.props[d.p].stash, it)
			S.deliveries.remove_at(i)
			Game.text_msg("Haul-It Delivery", "Dropped off at %s, in the storage shelf.%s" % [Data.PROPS[d.p].n, "" if lost == 0 else " %d items didn't fit and went home with me." % lost])
	for d in S.drops:
		if not d.ready and Game.abs_min() >= d.at:
			d.ready = true
			Game.text_msg("The Supplier", "Your stuff is %s. Don't be weird about it." % Data.DROPS[d.i].n)
			if Game.world: Game.world.refresh_drops()
	S.heat = maxf(0.0, S.heat - 0.012)
	var h := int(Game.clock) / 60
	if h != _hour:
		_hour = h
		_hourly(h)

# ------------------------------------------------------------------ stations
func light_mult(slots: Array, i: int) -> float:
	# A grow light boosts the pots right next to it (2 slots either side).
	var m := 1.0
	for k in range(maxi(0, i - 2), mini(slots.size(), i + 3)):
		if slots[k] != null and Data.STATIONS[slots[k].t].k == "light": m = maxf(m, Data.STATIONS[slots[k].t].spd)
	return m

func near_kind(slots: Array, i: int, kind: String) -> bool:
	for k in range(maxi(0, i - 5), mini(slots.size(), i + 6)):
		if slots[k] != null and Data.STATIONS[slots[k].t].k == kind and absi(k - i) <= int(Data.STATIONS[slots[k].t].get("reach", 2)): return true
	return false

func _tick_prop(pid: String, p: Dictionary) -> void:
	var upd := false
	for i in p.slots.size():
		var s = p.slots[i]
		if s == null: continue
		var def: Dictionary = Data.STATIONS[s.t]
		match def.k:
			"pot":
				if s.soil <= 0 and near_kind(p.slots, i, "pourer"):
					for x in ["soil3", "soil2", "soil1"]:
						if s.soil <= 0 and Game.take_from(p.stash, x): s.soil = {"soil1": 1, "soil2": 2, "soil3": 3}[x]; upd = true
				if s.get("seed", "") == "": continue
				if near_kind(p.slots, i, "sprinkler"): s.water = maxf(s.water, 0.8)
				if s.water > 0.0 and s.grow < 1.0:
					s.water = maxf(0.0, s.water - 0.0038 * def.evap)
					s.grow = minf(1.0, s.grow + def.spd * light_mult(p.slots, i) * s.get("fspd", 1.0) / 260.0)
					if s.grow >= 1.0: Game.say("%s: a plant is ready to harvest" % Data.PROPS[pid].n, Color("a8f08a"))
					upd = true
			"mush":
				if s.get("seed", "") == "": continue
				if s.grow < 1.0:
					s.grow = minf(1.0, s.grow + (1.0 if near_kind(p.slots, i, "ac") else 0.35) / 280.0)
					upd = true
			"mix", "chem", "oven", "cauldron", "rack", "spawn":
				if s.get("left", 0.0) > 0.0:
					s.left = maxf(0.0, s.left - 1.0)
					if s.left <= 0.0:
						Game.say("%s finished" % def.n, Color("a8f08a"))
						Sfx.play("ding")
					upd = true
	if upd: Game.prop_changed.emit(pid)

static func new_station(t: String) -> Dictionary:
	var s := {"t": t}
	match Data.STATIONS[t].k:
		"pot": s.merge({"soil": 0, "seed": "", "water": 0.0, "grow": 0.0, "q": 0, "yb": 0, "fspd": 1.0, "fed": []})
		"mush": s.merge({"soil": 0, "seed": "", "grow": 0.0, "q": 1})
		"mix", "chem", "oven", "cauldron", "rack", "spawn": s.merge({"left": 0.0, "out": null})
		"store":
			var bx: Array = []
			for i in Data.STATIONS[t].cap: bx.append(null)
			s.box = bx
	return s

func add_trash(pid: String, n := 1) -> void:
	Game.S.props[pid].trash = mini(40, Game.S.props[pid].trash + n)
	Game.prop_changed.emit(pid)

# ------------------------------------------------------------------ orders
func _tick_orders() -> void:
	var S: Dictionary = Game.S
	for i in range(S.orders.size() - 1, -1, -1):
		var o: Dictionary = S.orders[i]
		if o.st == "new" and Game.abs_min() > o.at + 240:
			S.orders.remove_at(i)
		elif o.st == "ok":
			var end: int = o.day * 1440 + Data.WIN_T[o.w][1]
			if Game.abs_min() >= end:
				Game.text_msg(o.c, "I waited forever. Thanks for nothing.")
				S.cust[o.c].rel = maxf(0.0, S.cust[o.c].rel - 0.5)
				S.orders.remove_at(i)

func active_customers() -> Array:
	var out: Array = []
	for n in Game.S.cust:
		var c: Dictionary = Game.S.cust[n]
		if c.on and c.get("dl", "") == "" and c.dead < Game.S.day and Game.S.lvl >= Data.district(c.d).lvl: out.append(n)
	return out

func listed() -> Array:
	return Game.S.strains.keys().filter(func(k): return Game.S.strains[k].known and Game.S.strains[k].list)

func _hourly(h: int) -> void:
	var S: Dictionary = Game.S
	var prods := listed()
	if not prods.is_empty() and h < 26:
		for n in active_customers():
			var c: Dictionary = S.cust[n]
			if c.get("dl", "") != "": continue                                   # one of your dealers looks after them
			if Game.rng.randf() < float(S.inf.get(c.d, 0.0)) * 0.25: continue     # bought from the Marmadukes instead
			var busy: bool = S.orders.any(func(o): return o.c == n)
			var gap := Game.abs_min() - int(c.last)
			if not busy and gap > 300 and Game.rng.randf() < 0.22 + c.add * 0.4 + c.rel * 0.03: make_order(n, prods)
		if S.orders.is_empty() and S.stats.deals < 3 and not active_customers().is_empty(): make_order(active_customers()[Game.rng.randi() % active_customers().size()], prods)
	for id in S.dealers:
		var d: Dictionary = S.dealers[id]
		if d.own and not d.stock.is_empty(): _dealer_sell(id, d)
	if h >= 18 and Game.police: Game.police.raid_roll(h)

func make_order(n: String, prods: Array) -> void:
	var S: Dictionary = Game.S
	var c: Dictionary = S.cust[n]
	var best := ""
	var bs := -1.0
	for sid in prods:
		var sc := Game.appeal(sid, 2, c) * Game.rng.randf_range(0.7, 1.3)
		if sc > bs: bs = sc; best = sid
	var pay: float = Data.district(c.d).pay
	var units := clampi(1 + Game.rng.randi() % (2 + int(c.rel) + S.lvl / 5), 1, 30)
	var w := Game.window_now()
	var day: int = S.day
	if Game.clock > Data.WIN_T[w][1] - 90:
		w += 1
		if w > 3: return
	c.last = Game.abs_min()
	S.orders.append({"c": n, "s": best, "u": units, "p": int(maxf(1, S.strains[best].price * units * lerpf(1.0, pay, 0.8))), "w": w, "day": day, "at": Game.abs_min(), "st": "new", "loc": Game.rng.randi() % (8 if S.stats.deals < 4 else 32)})
	Game.text_msg(n, ["Hey, can I get %d %s?", "Need %d %s, it's an emergency (it's not).", "You got %d %s? My aunt is visiting."][Game.rng.randi() % 3] % [units, S.strains[best].n])

func counter(o: Dictionary, units: int, price: int) -> bool:
	var c: Dictionary = Game.S.cust[o.c]
	var fair: float = Game.market(o.s) * units * Data.district(c.d).pay
	var chance := clampf(1.9 - 1.25 * price / maxf(1.0, fair) + c.rel * 0.06 + Game.S.lvl * 0.004, 0.0, 1.0)
	if units > o.u * 2 + 1: chance *= 0.4
	if Game.rng.randf() <= chance:
		o.u = units; o.p = price
		return true
	return false

# What the player hands over: finds packaged product covering `units` of a strain.
func find_goods(list: Array, sid: String, units: int) -> Array:
	var picks: Array = []
	var need := units
	for pk in ["jar", "bag"]:
		for i in list.size():
			var s = list[i]
			if need <= 0 or s == null or s.id != "prod" or s.s != sid or s.pk != pk: continue
			var per: int = Data.PACK_UNITS[pk]
			var t := mini(int(s.n), need / per)
			if t > 0:
				picks.append([i, t, s.q]); need -= t * per
	return picks if need <= 0 else []

func complete_order(o: Dictionary) -> Dictionary:
	## Returns {ok, q, msg}
	var S: Dictionary = Game.S
	var picks := find_goods(S.inv, o.s, o.u)
	if picks.is_empty(): return {"ok": false, "msg": "You need %d packaged %s." % [o.u, S.strains[o.s].n]}
	var q := 9
	for p in picks:
		q = mini(q, p[2])
		Game.take_slot(S.inv, p[0], p[1])
	var c: Dictionary = S.cust[o.c]
	var pay: int = o.p
	var good: bool = q >= int(c.min_q)
	var ap := Game.appeal(o.s, q, c)
	if good: pay += int(o.p * clampf(ap - 0.6, 0.0, 0.3))
	else: pay = int(pay * 0.7)
	var wet: bool = Game.weather in Events.RAINY
	if wet: pay = int(pay * 1.1); Game.say("Rainy day bonus: +10%", UI.BLUE)
	c.rel = clampf(c.rel + (0.35 if good else -0.15) + ap * 0.2, 0.0, 5.0)
	c.add = clampf(c.add + 0.05, 0.0, 1.0)
	S.orders.erase(o)
	S.stats.deals += 1; S.stats.sold += o.u
	S.heat = minf(100.0, S.heat + 0.8 + o.u * 0.15)
	Game.earn(pay)
	Game.add_xp(14 + o.u * 5 + int(pay * 0.05))
	Game.quest("deal")
	return {"ok": true, "q": q, "pay": pay, "good": good}

func give_sample(n: String) -> Dictionary:
	var S: Dictionary = Game.S
	for i in S.inv.size():
		var s = S.inv[i]
		if s != null and s.id == "prod" and s.pk == "bag":
			var c: Dictionary = S.cust[n]
			var ap := Game.appeal(s.s, s.q, c)
			var used := Game.take_slot(S.inv, i, 1)
			Game.changed.emit()
			var ok := Game.rng.randf() < ap + 0.25
			if ok:
				c.on = true
				c.rel = 1.0
				Game.add_xp(35)
				Game.quest("sample")
			return {"ok": ok, "s": used.s}
	return {"ok": false, "s": "", "none": true}

# ------------------------------------------------------------------ dealers
func _dealer_sell(id: String, d: Dictionary) -> void:
	var dist: Dictionary = Data.district(Data.DEALERS[id].d)
	var mine: int = Game.S.cust.values().filter(func(c): return c.get("dl", "") == id).size()
	var n := (Game.rng.randi() % 2) + (1 if mine == 0 else ceili(mine * 0.6))
	for k in n:
		if d.stock.is_empty(): break
		var i = Game.rng.randi() % d.stock.size()
		var s: Dictionary = d.stock[i]
		var units: int = Data.PACK_UNITS[s.pk]
		d.cash += int(Game.unit_value(s.s, s.q) * units * dist.pay * 0.8)
		d.sold += units
		s.n -= 1
		if s.n <= 0: d.stock.remove_at(i)
		Game.S.stats.sold += units
	if d.stock.is_empty(): Game.text_msg(Data.DEALERS[id].n, "I'm all out. Come grab your %s and bring more." % Game.money(d.cash))

# ------------------------------------------------------------------ staff
## A staffer asks for work. Returns {} or {slot, dur, do: Callable, label}
func find_job(pid: String, st: Dictionary) -> Dictionary:
	var p: Dictionary = Game.S.props[pid]
	if not st.get("paid", false): return {}
	var stash: Array = p.stash
	if st.r == "cleaner":
		if p.trash > 0: return {"slot": -1, "dur": 2.5, "label": "Sweeping", "do": func(): p.trash = maxi(0, p.trash - 4); Game.prop_changed.emit(pid)}
		return {}
	var cap: int = Data.STAFF[st.r].max
	var seen := 0
	for i in p.slots.size():
		var s = p.slots[i]
		if s == null: continue
		var k: String = Data.STATIONS[s.t].k
		match st.r:
			"botanist":
				if k != "pot" and k != "mush": continue
				seen += 1
				if seen > cap: break
				if s.grow >= 1.0: return {"slot": i, "dur": 4.0, "label": "Harvesting", "do": func(): harvest(pid, i, stash)}
				if s.seed == "":
					var seed_id := ""
					for x in stash:
						if x != null and Data.ITEMS.has(x.id) and Data.ITEMS[x.id].has("s") and ((k == "pot" and x.id.begins_with("seed")) or (k == "mush" and x.id == "spores")): seed_id = x.id; break
					var soil := ""
					for x in (["soil3", "soil2", "soil1"] if k == "pot" else ["substrate"]):
						if Game.count_in(stash, x) > 0: soil = x; break
					if seed_id != "" and (s.soil > 0 or soil != ""):
						return {"slot": i, "dur": 4.0, "label": "Planting", "do": func():
							if s.soil <= 0 and Game.take_from(stash, soil): s.soil = {"soil1": 1, "soil2": 2, "soil3": 3, "substrate": 1}[soil]
							if s.soil > 0 and s.seed == "" and Game.take_from(stash, seed_id): s.seed = Data.ITEMS[seed_id].s; s.grow = 0.0
							Game.prop_changed.emit(pid)}
				elif k == "pot" and s.water < 0.25: return {"slot": i, "dur": 2.5, "label": "Watering", "do": func(): s.water = 1.0; Game.prop_changed.emit(pid)}
				elif k == "pot":
					for f in ["speed_grow", "fertilizer", "growth_boost"]:
						if not s.fed.has(f) and Game.count_in(stash, f) > 0:
							return {"slot": i, "dur": 2.0, "label": "Feeding", "do": func(): if Game.take_from(stash, f): feed(s, f); Game.prop_changed.emit(pid)}
			"handler":
				if k == "pack":
					for x in stash.size():
						var it = stash[x]
						if it != null and it.id == "prod" and it.pk == "":
							if it.n >= 5 and Game.count_in(stash, "jar") > 0: return {"slot": i, "dur": 3.0, "label": "Packing jars", "do": func(): pack(stash, it.s, it.q, "jar")}
							if Game.count_in(stash, "baggie") > 0: return {"slot": i, "dur": 2.0, "label": "Packing bags", "do": func(): pack(stash, it.s, it.q, "bag")}
			"chemist":
				if not k in ["mix", "chem", "oven", "cauldron"]: continue
				seen += 1
				if seen > cap: break
				if s.left > 0.0: continue
				if s.out != null: return {"slot": i, "dur": 2.0, "label": "Unloading", "do": func(): if s.out != null and Game.put_in(stash, s.out) == 0: s.out = null; Game.prop_changed.emit(pid)}
				if k == "mix" and s.get("auto", "") != "":
					var mx: String = s.auto
					for x in stash.size():
						var it = stash[x]
						if it != null and it.id == "prod" and it.pk == "" and Game.count_in(stash, mx) > 0 and not (s.get("skip", []).has(it.s)):
							var n := mini(mini(it.n, Game.count_in(stash, mx)), Data.STATIONS[s.t].cap)
							return {"slot": i, "dur": 4.0, "label": "Mixing", "do": func(): start_mix(pid, i, stash, it.s, it.q, mx, n, "")}
				elif k in ["chem", "oven", "cauldron"]:
					var r := lab_input(k, stash)
					if r != "": return {"slot": i, "dur": 5.0, "label": "Cooking", "do": func(): start_lab(pid, i, stash, 2)}
	if st.r == "handler":
		for id in Game.S.dealers:
			var d: Dictionary = Game.S.dealers[id]
			if d.own and st.get("ship", false) and d.stock.size() < 5:
				for x in stash.size():
					var it = stash[x]
					if it != null and it.id == "prod" and it.pk != "":
						return {"slot": -1, "dur": 3.0, "label": "Shipping to %s" % Data.DEALERS[id].n, "do": func():
							if stash[x] != null and stash[x].id == "prod": d.stock.append(Game.take_slot(stash, x, 20)); Game.prop_changed.emit(pid)}
	return {}

func feed(s: Dictionary, f: String) -> void:
	s.fed.append(f)
	match f:
		"speed_grow": s.fspd = s.get("fspd", 1.0) * 1.5; s.q -= 1
		"fertilizer": s.q += 1
		"growth_boost": s.yb = s.get("yb", 0) + 4; s.q -= 1

func harvest(pid: String, i: int, dest: Array) -> int:
	## Returns the number harvested, 0 when there was no room.
	var s: Dictionary = Game.S.props[pid].slots[i]
	if s.seed == "" or s.grow < 1.0: return 0
	var n: int = Data.STATIONS[s.t].yld + int(s.get("yb", 0))
	var it := Game.mk_prod(s.seed, clampi(2 + int(s.q), 0, 4), n)
	var tmp: Array = dest.duplicate(true)
	if Game.put_in(tmp, it) > 0: return 0
	Game.put_in(dest, it)
	Game.S.strains[s.seed].known = true
	s.seed = ""; s.grow = 0.0; s.soil -= 1
	if s.has("fed"): s.fed = []; s.q = 0; s.yb = 0; s.fspd = 1.0; s.water = 0.0
	add_trash(pid, 1)
	Game.changed.emit()
	Game.prop_changed.emit(pid)
	return n

func pack(list: Array, sid: String, q: int, pk: String) -> bool:
	var per: int = Data.PACK_UNITS[pk]
	var sup: String = {"bag": "baggie", "jar": "jar", "brick": ""}[pk]
	if sup != "" and Game.count_in(list, sup) < 1: return false
	var have := 0
	for x in list:
		if x != null and x.id == "prod" and x.s == sid and x.q == q and x.pk == "": have += x.n
	if have < per: return false
	if sup != "": Game.take_from(list, sup, 1)
	var need := per
	for i in list.size():
		var x = list[i]
		if need > 0 and x != null and x.id == "prod" and x.s == sid and x.q == q and x.pk == "":
			var t := mini(need, x.n)
			Game.take_slot(list, i, t); need -= t
	var left := Game.put_in(list, Game.mk_prod(sid, q, 1, pk))
	if left > 0:
		Game.put_in(list, Game.mk_prod(sid, q, per))
		if sup != "": Game.put_in(list, Game.mk(sup))
		return false
	Game.S.packed += 1
	if Game.S.packed >= 5: Game.quest("pack5")
	Game.changed.emit()
	return true

func start_mix(pid: String, i: int, list: Array, sid: String, q: int, mixer: String, n: int, nm: String) -> void:
	var s: Dictionary = Game.S.props[pid].slots[i]
	if s.out != null or n <= 0 or Game.count_in(list, mixer) < n: return
	var got := 0
	for x in list.size():
		if got < n and list[x] != null and list[x].id == "prod" and list[x].s == sid and list[x].q == q and list[x].pk == "":
			got += Game.take_slot(list, x, n - got).n
	if got <= 0: return
	Game.take_from(list, mixer, got)
	var res := Game.mix_result(sid, mixer)
	Game.learn(res, nm if nm != "" else Game.random_name())
	s.out = Game.mk_prod(res.id, q, got)
	s.left = float(got) * Data.STATIONS[s.t].spd
	if not s.has("skip"): s.skip = []
	if not s.skip.has(res.id): s.skip.append(res.id)
	add_trash(pid, 1)
	Game.changed.emit()
	Game.prop_changed.emit(pid)

func lab_input(k: String, list: Array) -> String:
	match k:
		"chem": return "blue_goo" if Game.count_in(list, "blue_goo") >= 1 else ""
		"cauldron": return "fizz_leaf" if Game.count_in(list, "fizz_leaf") >= 1 else ""
		"oven":
			for x in list:
				if x != null and x.id == "prod" and x.pk == "" and x.s == "raz" and x.q < 3 and x.n >= 5: return "raz"
	return ""

func start_lab(pid: String, i: int, list: Array, score: int) -> bool:
	var s: Dictionary = Game.S.props[pid].slots[i]
	var k: String = Data.STATIONS[s.t].k
	var inp := lab_input(k, list)
	if inp == "" or s.out != null: return false
	match k:
		"chem":
			Game.take_from(list, "blue_goo"); s.out = Game.mk_prod("raz", clampi(score, 0, 3), 10); s.left = 150.0
			Game.S.strains.raz.known = true
		"cauldron":
			Game.take_from(list, "fizz_leaf"); s.out = Game.mk_prod("sparkle", clampi(score, 0, 4), 10); s.left = 220.0
			Game.S.strains.sparkle.known = true
		"oven":
			for x in list.size():
				var it = list[x]
				if it != null and it.id == "prod" and it.pk == "" and it.s == "raz" and it.q < 3 and it.n >= 5:
					var t := Game.take_slot(list, x, 10)
					t.q = mini(4, t.q + 1)
					s.out = t; s.left = 60.0
					break
	add_trash(pid, 2)
	Game.changed.emit()
	Game.prop_changed.emit(pid)
	return true

# ------------------------------------------------------------------ new day
func _new_day() -> void:
	var S: Dictionary = Game.S
	_hour = -1
	for pid in S.props:
		var p: Dictionary = S.props[pid]
		if not p.own: continue
		for i in p.slots.size():   # plants keep growing for the two hours you sleep
			var s = p.slots[i]
			if s != null and s.has("grow") and s.get("seed", "") != "" and s.get("water", 1.0) > 0.0: s.grow = minf(1.0, s.grow + 0.35)
			if s != null and s.get("left", 0.0) > 0.0: s.left = maxf(0.0, s.left - 120.0)
		for st in p.staff:
			if st.get("jail", 0) >= S.day: st.paid = false; continue
			var w: int = Data.STAFF[st.r].wage
			st.paid = p.safe >= w
			if st.paid: p.safe -= w
			else: Game.text_msg(st.n, "My briefcase is empty at %s. No pay, no work." % Data.PROPS[pid].n)
		Game.prop_changed.emit(pid)
	for id in S.biz:
		var b: Dictionary = S.biz[id]
		if b.own and b.wash > 0:
			S.bank += b.wash
			Game.text_msg(Data.BIZ[id].n, "%s cleaned and sent to your bank." % Game.money(b.wash))
			b.wash = 0
	if S.raid_cd > 0: S.raid_cd -= 1
