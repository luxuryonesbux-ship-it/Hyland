extends Node
## Global state: inventory, money, rank, clock, orders, save/load.

signal changed                      # money / inventory / rank changed
signal toast(text: String, col: Color)
signal ticked                       # every in-game minute
signal day_started
signal prop_changed(pid: String)
signal quest_changed

const SAVE := "user://save.json"
const BACKUP := "user://save.bak.json"
const SETTINGS := "user://settings.json"
const INV := 8

var S: Dictionary = {}
var settings: Dictionary = {
	"gore": 3, "fps": 60, "scale": 1.0, "preset": 1, "sens": 1.0, "ads_sens": 0.6, "accel": 0.25,
	"gyro": 1, "gyro_sens": 1.0, "assist": 2, "haptics": true, "vol": 0.8, "opacity": 0.55, "tilt": false,
	"invert": false, "hud": {}, "shadows": true, "fov": 72.0, "autosprint": true,
}
var running := false
var clock := 480.0
var time_scale := 1.0               # in-game minutes per real second
var weather := "clear"
var world: Node3D
var player: Node3D
var police: Node
var hud: CanvasLayer
var sim: Node
var events: Node
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	load_settings()
	new_state()

func new_state() -> void:
	S = {
		"v": 2, "cash": 120, "bank": 0, "xp": 0, "lvl": 0, "day": 1, "clock": 480.0, "week_dep": 0,
		"inv": [], "sel": 0, "strains": {}, "cust": {}, "orders": [], "msgs": [], "props": {}, "biz": {},
		"dealers": {}, "cars": [], "heat": 0.0, "raid_cd": 3, "quest": 0, "drops": [], "deliveries": [],
		"trash": 0, "stats": {"sold": 0, "deals": 0, "kills": 0, "earned": 0, "raids": 0}, "looks": {"shirt": "3f6d9e", "pants": "33394a", "skin": "cc906a", "hair": 1, "hc": "5a3a22", "hat": 0},
		"broken": {}, "pos": null, "weather": "clear", "hp": 100.0, "dep_total": 0, "packed": 0,
	}
	S.merge(Events.defaults())
	for i in INV: S.inv.append(null)
	for id in Data.BASES:
		var b: Dictionary = Data.BASES[id]
		S.strains[id] = {"n": b.n, "b": id, "fx": b.fx.duplicate(), "known": id == "swamp", "list": id == "swamp", "price": 0}
		S.strains[id].price = market(id)
	for d in Data.CUST_NAMES:
		var k := 0
		for n in Data.CUST_NAMES[d]:
			var h: int = absi(hash(n))
			var fxs: Array = Data.EFFECTS.keys().filter(func(e): return not Data.EFFECTS[e].has("bad"))
			var pref: Array = []
			for q in 3: pref.append(fxs[(h / (q * 7 + 1)) % fxs.size()])
			S.cust[n] = {"d": d, "on": d == "north" and k < 2, "rel": 1.5 if k < 2 and d == "north" else 0.0, "pref": pref, "add": 0.1, "min_q": clampi(k / 2 + (1 if d in ["burbs", "up"] else 0), 0, 3), "last": 0, "dead": 0}
			k += 1
	for id in Data.PROPS:
		var p: Dictionary = Data.PROPS[id]
		var sl: Array = []
		for i in p.slots: sl.append(null)
		var st: Array = []
		for i in p.stash: st.append(null)
		S.props[id] = {"own": false, "slots": sl, "stash": st, "staff": [], "safe": 0, "trash": 0}
	for id in Data.BIZ: S.biz[id] = {"own": false, "wash": 0}
	for id in Data.DEALERS: S.dealers[id] = {"own": false, "stock": [], "cash": 0, "sold": 0, "cust": 0}
	add_item(mk_prod("swamp", 2, 6, "bag"))
	S.msgs.append({"w": "Nana Vee", "t": "Welcome to Harlow Bay, sweetie. I left 6 baggies of Swamp Lettuce in your pocket. Get a room, answer your texts, and don't get arrested before dinner.", "d": 1, "m": 480})
	clock = 480.0
	weather = "clear"

# ------------------------------------------------------------------ clock
func _process(delta: float) -> void:
	if not running or get_tree().paused: return
	if clock < Data.DAY_END:
		var before := int(clock)
		clock = minf(clock + delta * time_scale, Data.DAY_END)
		for _m in range(before, int(clock)):
			S.clock = clock
			ticked.emit()
		if clock >= Data.DAY_END: say("It's 4:00 AM. Time stands still until you sleep.", Color("8fb8ff"))

func clock_text(m: float = -1.0) -> String:
	var t := int(clock if m < 0 else m) % 1440
	var h := t / 60
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, t % 60, "AM" if h < 12 else "PM"]

func window_now() -> int:
	for i in 4:
		if clock >= Data.WIN_T[i][0] and clock < Data.WIN_T[i][1]: return i
	return 3

func is_night() -> bool:
	return clock >= Data.CURFEW

func abs_min() -> int:
	return int(S.day) * 1440 + int(clock)

func sleep() -> void:
	S.day += 1
	clock = Data.DAY_START
	S.clock = clock
	if int(S.day) % 7 == 1: S.week_dep = 0
	S.broken = {}
	S.heat = maxf(0.0, S.heat - 12.0)
	S.hp = 100.0
	weather = ["clear", "clear", "clear", "overcast", "fog", "drizzle", "rain"][rng.randi() % 7]
	S.weather = weather
	day_started.emit()
	changed.emit()
	save_game()

# ------------------------------------------------------------------ feedback
func say(t: String, c := Color.WHITE) -> void:
	toast.emit(t, c)

func haptic(ms: int, amp := 0.5) -> void:
	if settings.haptics and OS.has_feature("mobile"): Input.vibrate_handheld(ms, amp)

func text_msg(who: String, t: String) -> void:
	S.msgs.push_front({"w": who, "t": t, "d": S.day, "m": int(clock)})
	if S.msgs.size() > 40: S.msgs.resize(40)
	Sfx.play("ping")
	haptic(18, 0.4)
	say("%s: %s" % [who, t if t.length() < 62 else t.left(60) + "..."], Color("9fd0ff"))

# ------------------------------------------------------------------ money
func money(n: float) -> String:
	var s := str(absi(int(n)))
	var o := ""
	while s.length() > 3:
		o = "," + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-$" if n < 0 else "$") + s + o

func earn(n: int, snd := true) -> void:
	S.cash += n
	if n > 0: S.stats.earned += n
	if snd: Sfx.play("cash"); haptic(12, 0.4)
	changed.emit()

func pay(n: int, bank_only := false, cash_only := false) -> bool:
	if bank_only:
		if S.bank < n: return _broke("bank balance")
		S.bank -= n
	elif cash_only:
		if S.cash < n: return _broke("cash")
		S.cash -= n
	elif S.cash >= n: S.cash -= n
	elif S.bank >= n: S.bank -= n
	else: return _broke("money")
	Sfx.play("cash")
	haptic(10, 0.3)
	changed.emit()
	return true

func _broke(w: String) -> bool:
	Sfx.play("deny")
	say("Not enough %s." % w, Color("ff8a7a"))
	return false

func deposit(n: int) -> void:
	n = mini(n, mini(int(S.cash), 10000 - int(S.week_dep)))
	if n <= 0:
		say("Weekly deposit limit reached. Launder the rest through a business." if S.week_dep >= 10000 else "No cash to deposit.", Color("ff8a7a"))
		return
	S.cash -= n; S.bank += n; S.week_dep += n; S.dep_total += n
	if S.dep_total >= 1000: quest("dep1000")
	Sfx.play("cash"); changed.emit()

func withdraw(n: int) -> void:
	n = mini(n, int(S.bank))
	if n <= 0: return
	S.bank -= n; S.cash += n
	Sfx.play("cash"); changed.emit()

# ------------------------------------------------------------------ rank
func add_xp(n: int) -> void:
	S.xp += n
	while S.lvl < 54 and S.xp >= Data.xp_for(S.lvl):
		S.xp -= Data.xp_for(S.lvl)
		S.lvl += 1
		Sfx.play("rank")
		say("Rank up! You are now %s" % Data.lv_name(S.lvl), Color("ffd24a"))
		for d in Data.DISTRICTS:
			if d.lvl == S.lvl: text_msg("Nana Vee", "%s is open for business now. Go make friends." % d.n)
		if S.lvl == Data.NIGHT_LVL: text_msg("Nana Vee", "The Night Market in the Docks will let you in now. 6 PM to 4 AM, cash only.")
	changed.emit()

func quest(k: String) -> void:
	# Quests can be finished out of order: remember every key that has been hit.
	if not S.has("qdone"): S.qdone = {}
	S.qdone[k] = true
	while S.quest < Data.QUESTS.size() and S.qdone.has(Data.QUESTS[S.quest].k):
		var q: Dictionary = Data.QUESTS[S.quest]
		S.quest += 1
		say("Objective done: %s" % q.t, Color("a8f08a"))
		if q.r > 0: earn(q.r, false)
		add_xp(q.xp)
	quest_changed.emit()

# ------------------------------------------------------------------ items
func mk(id: String, n := 1) -> Dictionary:
	var it := {"id": id, "n": n}
	if Data.WEAPONS.has(id) and Data.WEAPONS[id].has("mag"): it.ammo = Data.WEAPONS[id].mag
	return it

func mk_prod(strain: String, q: int, n: int, pk := "") -> Dictionary:
	return {"id": "prod", "n": n, "s": strain, "q": q, "pk": pk}

func same(a, b) -> bool:
	if a == null or b == null: return false
	if a.id != b.id: return false
	if a.id == "prod": return a.s == b.s and a.q == b.q and a.pk == b.pk
	return Data.stack_max(a.id) > 1

func item_name(it) -> String:
	if it == null: return "Empty"
	if it.id == "prod":
		var nm: String = S.strains[it.s].n if S.strains.has(it.s) else "Mystery"
		return nm + {"": "", "bag": " (Baggie)", "jar": " (Jar)", "brick": " (Brick)"}[it.pk]
	return Data.info(it.id).n

func put_in(list: Array, it: Dictionary) -> int:
	## Adds a stack to a slot list. Returns how many did not fit.
	var left: int = it.n
	var mx := Data.stack_max(it.id)
	for s in list:
		if left > 0 and same(s, it) and s.n < mx:
			var t := mini(left, mx - int(s.n))
			s.n += t; left -= t
	for i in list.size():
		if left <= 0: break
		if list[i] == null:
			var c := it.duplicate(true)
			c.n = mini(left, mx)
			left -= c.n
			list[i] = c
	return left

func add_item(it: Dictionary, quiet := true) -> int:
	var left := put_in(S.inv, it)
	if not quiet:
		if left < it.n: say("+%d %s" % [it.n - left, item_name(it)], Color("d8e8ff")); Sfx.play("pick")
		if left > 0: say("Pockets are full!", Color("ff8a7a"))
	changed.emit()
	return left

func count_in(list: Array, id: String) -> int:
	var c := 0
	for s in list:
		if s != null and s.id == id: c += s.n
	return c

func count(id: String) -> int:
	return count_in(S.inv, id)

func take_from(list: Array, id: String, n := 1) -> bool:
	if count_in(list, id) < n: return false
	for i in list.size():
		if n <= 0: break
		if list[i] != null and list[i].id == id:
			var t := mini(n, list[i].n)
			list[i].n -= t; n -= t
			if list[i].n <= 0: list[i] = null
	return true

func take(id: String, n := 1) -> bool:
	var ok := take_from(S.inv, id, n)
	changed.emit()
	return ok

func take_slot(list: Array, i: int, n: int) -> Dictionary:
	var s: Dictionary = list[i].duplicate(true)
	n = mini(n, s.n)
	s.n = n
	list[i].n -= n
	if list[i].n <= 0: list[i] = null
	return s

func held():
	return S.inv[S.sel] if S.sel >= 0 and S.sel < S.inv.size() else null

func can_fit(it: Dictionary) -> bool:
	var tmp: Array = S.inv.duplicate(true)
	return put_in(tmp, it) == 0

# ------------------------------------------------------------------ products
func market(sid: String) -> int:
	var st: Dictionary = S.strains[sid]
	var m := 1.0
	for e in st.fx: m += Data.EFFECTS[e].m
	return int(round(Data.BASES[st.b].p * m))

func unit_value(sid: String, q: int) -> float:
	return market(sid) * Data.QMUL[q]

func strain_color(sid: String) -> Color:
	var st: Dictionary = S.strains.get(sid, {})
	if st.is_empty(): return Color.GRAY
	var c: Color = Data.BASES[st.b].c
	for e in st.fx: c = c.lerp(Data.EFFECTS[e].c, 0.16)
	return c

func mix_result(sid: String, mixer: String) -> Dictionary:
	var st: Dictionary = S.strains[sid]
	var fx: Array = Data.mix_effects(st.fx, mixer)
	var key: Array = fx.duplicate()
	key.sort()
	return {"fx": fx, "id": "%s:%s" % [st.b, "+".join(key)], "b": st.b}

const NAME_A := ["Soggy", "Cosmic", "Uncle's", "Nuclear", "Wobbly", "Forbidden", "Turbo", "Moist", "Haunted", "Greasy", "Velvet", "Crusty", "Electric", "Sleepy", "Angry", "Diet"]
const NAME_B := ["Mitten", "Goose", "Pancake", "Possum", "Waffle", "Trombone", "Pickle", "Casserole", "Badger", "Noodle", "Lawnmower", "Biscuit", "Walrus", "Cabbage", "Slipper", "Moose"]
func random_name() -> String:
	return "%s %s" % [NAME_A[rng.randi() % NAME_A.size()], NAME_B[rng.randi() % NAME_B.size()]]

func learn(res: Dictionary, name_: String) -> bool:
	if S.strains.has(res.id): return false
	S.strains[res.id] = {"n": name_, "b": res.b, "fx": res.fx, "known": true, "list": true, "price": 0}
	S.strains[res.id].price = market(res.id)
	add_xp(60 + 10 * res.fx.size())
	quest("mix")
	return true

func appeal(sid: String, q: int, c: Dictionary) -> float:
	var a: float = 0.45 + 0.12 * (q - int(c.min_q)) + c.rel * 0.06
	for e in S.strains[sid].fx:
		if c.pref.has(e): a += 0.2
		if Data.EFFECTS[e].has("bad"): a -= 0.12
	return clampf(a, 0.05, 1.0)

# ------------------------------------------------------------------ save
func save_game() -> bool:
	if player and is_instance_valid(player): S.pos = player.save_pos()
	S.clock = clock
	var body := JSON.stringify(JSON.from_native(S))
	var out := JSON.stringify({"v": 1, "sum": body.md5_text(), "body": body})
	if FileAccess.file_exists(SAVE) and not _read(SAVE).is_empty():
		DirAccess.copy_absolute(SAVE, BACKUP)
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return false
	f.store_string(out)
	f.close()
	return DirAccess.rename_absolute(SAVE + ".tmp", SAVE) == OK

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK: return {}
	var d = j.data
	if not (d is Dictionary) or not d.has("body") or str(d.body).md5_text() != d.get("sum", ""): return {}
	var k := JSON.new()
	if k.parse(d.body) != OK: return {}
	var n = JSON.to_native(k.data)
	return n if n is Dictionary else {}

func has_save() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(BACKUP)

func load_game() -> bool:
	var d := _read(SAVE)
	if d.is_empty():
		d = _read(BACKUP)
		if d.is_empty(): return false
		say("Main save was damaged. Restored the backup.", Color("ffd24a"))
	new_state()
	if int(d.get("v", 1)) < 2:      # the town grew: move everything to the same corner of the new map
		if d.get("pos") != null: d.pos[0] = Data.from_v1(d.pos[0])
		for c in d.get("cars", []): c.pos = Data.from_v1(c.pos)
		if d.has("way"): d.way = Data.from_v1(d.way)
		d.v = 2
	for k in d:
		if S.get(k) is Dictionary and d[k] is Dictionary and k in ["props", "biz", "dealers", "cust", "strains", "stats", "looks", "inf"]:
			for q in S[k]: if not d[k].has(q): d[k][q] = S[k][q]      # things added since this save was made
		S[k] = d[k]
	clock = S.clock
	weather = S.weather
	return true

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(JSON.from_native(settings)))

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS): return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(SETTINGS)) != OK: return
	var d = JSON.to_native(j.data)
	if d is Dictionary:
		for k in d: settings[k] = d[k]

func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_PAUSED and running and S.get("hp", 0) > 0: save_game()
