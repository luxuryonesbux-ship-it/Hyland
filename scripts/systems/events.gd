class_name Events
extends Node
## What keeps the town busy: Marmaduke territory, graffiti, special customers, checkpoints,
## changing weather, the sewer, the manor job, IOUs and achievements.

const NEXT := {"clear": ["clear", "clear", "overcast", "fog"], "overcast": ["clear", "drizzle", "rain", "fog"], "fog": ["clear", "overcast"], "drizzle": ["rain", "overcast", "clear"], "rain": ["storm", "drizzle", "overcast"], "storm": ["rain", "drizzle"]}
const RAINY := ["drizzle", "rain", "storm"]
const TW := 256
const CLEAR := Color(0.62, 0.60, 0.56, 0.0)   # see-through, but wall-coloured so edges don't glow
const TH := 128
var W: Node3D
var _t := 0.0
var _bolt := 9.0
var _grem := 25.0
var _guard := -1
var flash := 0.0
var bomb := -1.0
var tag_n: Array = []
var shroom_n: Array = []
var group: Array = []
var tagger: NPC
var cp := {}                 # live checkpoint {node, pos, t, seen, ok}
var stolen = null
var _rival_tex: ImageTexture

func _ready() -> void:
	Game.events = self
	W = Game.world
	Game.ticked.connect(_minute)
	Game.day_started.connect(_new_day)

static func defaults() -> Dictionary:
	var inf := {}
	for d in Data.DISTRICTS: inf[d.id] = {"north": 0.4, "west": 0.6, "down": 0.8}.get(d.id, 1.0)
	return {"inf": inf, "tags": [], "truce": 0, "beat": false, "ready": false, "tribute": {}, "group": {}, "debt": 0, "debt_day": 0, "credit": false, "cp": [6, 5], "ach": [], "shroom": [], "wx_left": 260, "noodle": 0, "nana": 0}

func begin() -> void:
	## Called whenever a game starts or loads
	var S: Dictionary = Game.S
	for i in range(S.tags.size(), W.city.tags.size()): S.tags.append({"by": "rival" if i % 3 != 2 and not S.beat else "", "png": ""})
	for n in tag_n: n.queue_free()
	tag_n.clear()
	for i in W.city.tags.size():
		var q := QuadMesh.new()
		q.size = Vector2(4.6, 2.3)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = W.city.tags[i].p
		mi.rotation.y = PI * 0.5
		mi.visibility_range_end = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		W.add_child(mi)
		tag_n.append(mi)
		show_tag(i)
	for n in shroom_n: n.queue_free()
	shroom_n.clear()
	for p in W.sewer.shrooms:
		var mi := MeshInstance3D.new()
		mi.mesh = Props.plant("wiggle", 1.0)
		mi.position = p
		mi.visibility_range_end = 40.0
		W.add_child(mi)
		shroom_n.append(mi)
	_show_shrooms()
	_end_checkpoint()
	group.clear()
	bomb = -1.0

func _show_shrooms() -> void:
	for i in shroom_n.size(): shroom_n[i].visible = not Game.S.shroom.has(i)

# ------------------------------------------------------------------ things you can walk up to
func register() -> void:
	var c: City = W.city
	for i in c.tags.size(): W._add(c.tags[i].p, 2.7, func(): return tag_label(i), func(): tag_use(i))
	for l in c.ladders:
		W._add(l[0] + Vector3(0, 1.4, 0), 1.7, func(): return "Climb to the roof", func(): W.player.teleport(l[1]); Sfx.play("step"))
		W._add(l[1] + Vector3(0, 1.1, 0), 2.0, func(): return "Climb down", func(): W.player.teleport(l[0]); Sfx.play("step"))
	for p in c.phones: W._add(p + Vector3(0, 1.3, 0), 2.0, func(): return "Call Nana Vee", nana)
	for d in c.manholes:
		W._add(c.manholes[d] + Vector3(0, 0.3, 0), 2.2, func(): return "Climb down the manhole" if Game.count("sewer_key") > 0 else "Locked manhole (needs a Sewer Key)", func():
			if Game.count("sewer_key") == 0: Sfx.play("deny"); return
			travel(W.sewer.exits[d], "The sewers. Smells like Tuesday."); Game.quest("sewer"))
		W._add(W.sewer.exits[d] + Vector3(0, 1.4, 0), 2.1, func(): return "Climb up to %s" % Data.district(d).n, func(): travel(c.manholes[d] + Vector3(0, 0, 0.9), "Fresh air. Sort of."))
	for i in c.slot_machines.size(): W._add(c.slot_machines[i], 1.7, func(): return casino_label("Play the slots"), func(): casino_use(W.hud.panels.x.slots))
	W._add(c.spots.blackjack, 2.2, func(): return casino_label("Play Blackjack"), func(): casino_use(W.hud.panels.x.blackjack))
	W._add(c.spots.tram, 2.2, func(): return casino_label("Play Miss the Tram"), func(): casino_use(W.hud.panels.x.tram))
	W._add(c.spots.mike + Vector3(0, 1.2, 0.5), 2.6, func(): return "Trade with Mushroom Mags", func(): W.hud.panels.shop("Mushroom Mags", Data.MIKE, "mike"))
	for i in W.sewer.shrooms.size():
		W._add(W.sewer.shrooms[i] + Vector3(0, 0.3, 0), 1.9, func(): return "" if Game.S.shroom.has(i) else "Pick wild Wigglecaps", func():
			if Game.S.shroom.has(i): return
			Game.S.strains.wiggle.known = true
			if Game.add_item(Game.mk_prod("wiggle", 1 + randi() % 3, 2 + randi() % 3), false) == 0: Game.S.shroom.append(i); _show_shrooms(); Sfx.play("rustle"); Game.add_xp(10))
	for who in [["mike", "Mags"], ["ace", "Ace"], ["bea", "Bea"]]: W._clerk(who[0], who[1])

func travel(p: Vector3, line: String) -> void:
	W.player.busy = true
	W.hud.close_modal()
	W.hud.fade("", line, func():
		W.player.teleport(p); W.player.busy = false; W._lt = 0.0)

func casino_label(t: String) -> String: return t if Game.clock >= 840 else "The casino opens at 2 PM"
func casino_use(f: Callable) -> void:
	if Game.clock >= 840: f.call()
	else: Sfx.play("deny")

func nana() -> void:
	var S: Dictionary = Game.S
	Sfx.play("ping")
	var next: String = Data.QUESTS[S.quest].t if S.quest < Data.QUESTS.size() else "Nothing left to teach you, sweetie. Come visit."
	if S.nana != S.day:
		S.nana = S.day
		Game.earn(10, false); Game.add_xp(5)
	Game.text_msg("Nana Vee", "%s Now: %s" % [Data.TIPS[randi() % Data.TIPS.size()], next])
	W.hud.panels.open("Payphone", Vector2(560, 210), func(b): b.add_child(UI.lab(Game.S.msgs[0].t, 17, Color.WHITE, true)); b.add_child(UI.lab("Nana slips $10 down the coin slot once a day.", 13, UI.DIM)))

# ------------------------------------------------------------------ territory
func active(d: String) -> bool: return not Game.S.beat and Game.S.inf.get(d, 0.0) > 0.0

func cut(d: String, amt: float) -> void:
	var S: Dictionary = Game.S
	if not active(d): return
	S.inf[d] = maxf(0.0, S.inf[d] - amt)
	var nm: String = Data.district(d).n
	if S.inf[d] < 0.005:
		S.inf[d] = 0.0
		Game.say("%s is yours. The Marmaduke Boys are gone from here." % nm, UI.GOLD)
		Sfx.play("rank"); Game.add_xp(250); Game.quest("clear_" + d)
		if not S.ready and S.inf.values().all(func(v): return v <= 0.0):
			S.ready = true
			Game.text_msg("Dutch", "You cleared them all out. Only the manor in Uptown is left. I have a Party Barrel with their name on it. $5,000, Night Market.")
	else: Game.say("Marmaduke hold on %s: %d%%" % [nm, int(ceil(S.inf[d] * 100))], Color("c79bff"))

func on_down(n: NPC) -> void:
	var d: String = Data.district_at(n.global_position).id
	match n.role:
		"rival":
			cut(d, 0.10); Game.add_xp(60)
			if n == tagger: tagger = null
		"goon": cut(d, 0.04)
		"gremlin":
			Game.add_xp(40)
			if stolen != null: Game.add_item(stolen, false); Game.say("Got your stuff back!", UI.GREEN); stolen = null

func steal(n: NPC) -> void:
	var full: Array = range(Game.S.inv.size()).filter(func(i): return Game.S.inv[i] != null and Game.S.inv[i].id != "sewer_key")
	Sfx.play("rustle"); Game.haptic(60, 0.8)
	if full.is_empty(): n.say("Nothing?! Loser."); 
	else:
		var i: int = full[randi() % full.size()]
		stolen = Game.S.inv[i]
		Game.S.inv[i] = null
		Game.changed.emit()
		Game.say("The Sewer Gremlin stole your %s! Get it back before it escapes." % Game.item_name(stolen), UI.RED)
		n.say("YOINK!")
	n.state = "flee"; n.threat = W.player.global_position; n.t = 0.0; n.path = []
	n.set_meta("gone", 9.0)

# ------------------------------------------------------------------ graffiti
static func stamp(im: Image, c: Vector2, r: float, col: Color) -> void:
	for dy in range(-int(r), int(r) + 1):
		var h := int(sqrt(maxf(0.0, r * r - dy * dy)))
		im.fill_rect(Rect2i(int(c.x) - h, int(c.y) + dy, h * 2 + 1, 1), col)

static func stroke(im: Image, a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var n := int(a.distance_to(b) / maxf(0.7, r * 0.18)) + 1
	for i in n + 1: stamp(im, a.lerp(b, float(i) / n), r, col)

func rival_tex() -> ImageTexture:
	if _rival_tex: return _rival_tex
	var im := Image.create(TW, TH, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.11, 0.06, 0.14, 0.0))
	for pass_ in [[9.0, Color("1c1024")], [5.5, Color("a05be0")]]:      # outlined crown over a fat M
		var l: Array = [[60, 108, 74, 44], [74, 44, 100, 84], [100, 84, 126, 44], [126, 44, 140, 108], [160, 60, 214, 60], [160, 60, 152, 30], [152, 30, 172, 44], [172, 44, 187, 22], [187, 22, 202, 44], [202, 44, 222, 30], [222, 30, 214, 60], [156, 84, 220, 80], [160, 102, 206, 99]]
		for s in l: stroke(im, Vector2(s[0], s[1]), Vector2(s[2], s[3]), pass_[0], pass_[1])
	for q in [[84, 108, 22], [126, 108, 14], [187, 104, 18]]: im.fill_rect(Rect2i(q[0], q[1], 3, mini(q[2], TH - q[1] - 1)), Color("a05be0"))
	_rival_tex = ImageTexture.create_from_image(im)
	return _rival_tex

func tag_image(i: int) -> Image:
	var im := Image.create(TW, TH, false, Image.FORMAT_RGBA8)
	im.fill(CLEAR)
	var b: String = Game.S.tags[i].png
	if b != "":
		var x := Image.new()
		if x.load_png_from_buffer(Marshalls.base64_to_raw(b)) == OK: x.convert(Image.FORMAT_RGBA8); return x
	return im

func show_tag(i: int) -> void:
	var by: String = Game.S.tags[i].by
	tag_n[i].visible = by != ""
	if by == "": return
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.8
	m.albedo_color = Color(0.68, 0.68, 0.68)
	m.albedo_texture = rival_tex() if by == "rival" else ImageTexture.create_from_image(tag_image(i))
	tag_n[i].material_override = m

func tag_label(i: int) -> String:
	if i >= Game.S.tags.size(): return ""
	var by: String = Game.S.tags[i].by
	if Game.count("spray") == 0: return "" if by == "me" else "Graffiti wall (bring Spray Paint)"
	return {"me": "Repaint your tag", "rival": "Spray over the Marmaduke tag"}.get(by, "Spray graffiti")

func tag_use(i: int) -> void:
	if Game.count("spray") == 0: Sfx.play("deny")
	else: W.hud.panels.x.spray(i)

func tagged(i: int, im: Image) -> void:
	var S: Dictionary = Game.S
	if not Game.take("spray"): return
	var was: String = S.tags[i].by
	S.tags[i] = {"by": "me", "png": Marshalls.raw_to_base64(im.save_png_to_buffer())}
	show_tag(i)
	Game.quest("tag")
	Game.add_xp(50 if was != "me" else 5)
	if was != "me": cut(W.city.tags[i].d, 0.12 if was == "rival" else 0.05)
	Game.police.crime("vandal", W.city.tags[i].p)

# ------------------------------------------------------------------ special customers
func group_label() -> String:
	var g: Dictionary = Game.S.group
	return "" if g.is_empty() or g.want <= 0 else "Sell to %s (%d units wanted)" % [Data.GROUPS[g.g].n, g.want]

func group_pos() -> Vector3:
	var g: Dictionary = Game.S.group
	var l: Array = W.city.meet[g.d]
	return l[int(g.k) % l.size()] + Vector3(0, 0, -1.5)

func group_live() -> bool:
	var g: Dictionary = Game.S.group
	return not g.is_empty() and g.day == Game.S.day and g.want > 0 and Game.clock >= 660 and Game.clock < 1380

# ------------------------------------------------------------------ the manor
func manor_label() -> String:
	if bomb >= 0.0: return "RUN."
	if Game.S.ready: return "Hold: light the Party Barrel" if Game.count("barrel") > 0 else "Marmaduke Manor (needs a Party Barrel)"
	return "Marmaduke Manor. Clear every district first."

func manor_use() -> void:
	if bomb >= 0.0 or not Game.S.ready or Game.count("barrel") == 0: Sfx.play("deny"); return
	Game.take("barrel")
	bomb = 9.0
	Game.say("The fuse is lit. RUN!", UI.RED)

func _blow() -> void:
	var p: Property = W.props.manor
	for k in 7:
		var o := Vector3(randf_range(-0.5, 0.5) * p.sx, randf_range(0.5, 4.0), randf_range(-0.5, 0.5) * p.sz)
		get_tree().create_timer(k * 0.14).timeout.connect(func(): Fx.boom(p.c + o, 7.0); Sfx.at("boom", p.c + o, 1.0))
	Fx.add_shake(1.0)
	var S: Dictionary = Game.S
	S.beat = true
	for d in S.inf: S.inf[d] = 0.0
	for i in S.tags.size():
		if S.tags[i].by == "rival": S.tags[i].by = ""; show_tag(i)
	for n in get_tree().get_nodes_in_group("npc"): if n.role == "rival" and n.alive: n.scare(p.c)
	Game.quest("beat")
	Game.add_xp(1500)
	Game.text_msg("Boss Marmaduke", "My MANOR. My GOOSE COLLECTION. Fine. The town is yours. We're moving to Ohio.")
	Game.text_msg("Rhonda's Realty", "So, a manor just came on the market. Slight smoke smell. $100,000.")

# ------------------------------------------------------------------ clockwork
func _minute() -> void:
	var S: Dictionary = Game.S
	S.wx_left -= 1
	if S.wx_left <= 0:
		S.wx_left = randi_range(110, 300)
		var was: String = Game.weather
		Game.weather = NEXT[was][randi() % NEXT[was].size()]
		S.weather = Game.weather
		if Game.weather in RAINY and not was in RAINY: Game.say("Rain's coming down. Deals pay 10% extra until it stops.", UI.BLUE)
	if int(Game.clock) % 60 == 0: _badges()

func _new_day() -> void:
	var S: Dictionary = Game.S
	S.shroom = []
	_show_shrooms()
	for d in S.inf: if S.inf[d] > 0.0 and not S.beat: S.inf[d] = minf(1.0, S.inf[d] + 0.02)
	S.cp = [randi_range(1, Data.COLS - 1), randi_range(1, Data.ROWS - 2)]
	_end_checkpoint()
	S.group = {}
	if S.lvl >= 5 and randf() < 0.55:
		var open_: Array = Data.DISTRICTS.filter(func(d): return S.lvl >= d.lvl)
		var gk: Array = Data.GROUPS.keys()
		var g: String = gk[randi() % (2 if S.lvl < 15 else gk.size())]
		var d: Dictionary = open_[randi() % open_.size()]
		S.group = {"g": g, "d": d.id, "k": randi() % 16, "want": 10 + randi() % 12 + S.lvl, "day": S.day}
		Game.text_msg("Nana Vee", "%s are in %s today, 11 AM to 11 PM. They want %d units and they pay well." % [Data.GROUPS[g].n, d.n, S.group.want])
	if not S.tribute.is_empty(): refuse()
	elif S.lvl >= 5 and not S.beat and S.inf.values().any(func(v): return v > 0.0) and S.day % 5 == 4:
		S.tribute = {"amt": 200 + S.lvl * 130}
		Game.text_msg("Boss Marmaduke", "Nice little business. Pay us %s today and nobody trips on anything. See your Messages." % Game.money(S.tribute.amt))
	if S.debt > 0 and S.day - S.debt_day >= 5:
		S.debt = int(S.debt * 1.1)
		Game.text_msg("The Supplier", "You owe me %s. My nephews are on their way." % Game.money(S.debt))
		Game.police._ambush = 12.0

func pay_tribute() -> void:
	var S: Dictionary = Game.S
	if S.tribute.is_empty() or not Game.pay(S.tribute.amt): return
	S.truce = S.day + 4
	S.tribute = {}
	for d in S.inf: if S.inf[d] > 0.0: S.inf[d] = minf(1.0, S.inf[d] + 0.03)
	Game.text_msg("Boss Marmaduke", "Smart. Four days of peace.")

func refuse() -> void:
	Game.S.tribute = {}
	Game.police._ambush = 25.0
	Game.text_msg("Boss Marmaduke", "Bad answer. The Boys will be by to discuss it.")

func _badges() -> void:
	var S: Dictionary = Game.S
	for a in badges():
		if a[2] and not S.ach.has(a[0]):
			S.ach.append(a[0])
			Game.say("Achievement: %s" % a[0], UI.GOLD); Sfx.play("rank"); Game.add_xp(75)

func badges() -> Array:
	var S: Dictionary = Game.S
	var own: Callable = func(l: Dictionary) -> int: return l.values().filter(func(x): return x.own).size()
	return [["Baby's First Felony", "Make a deal", S.stats.deals >= 1], ["Regulars", "Make 50 deals", S.stats.deals >= 50], ["Mad Scientist", "Discover 10 strains", S.strains.size() >= Data.BASES.size() + 10],
		["Six Figures", "Earn $100,000", S.stats.earned >= 100000], ["Seven Figures", "Earn $1,000,000", S.stats.earned >= 1000000], ["Landlord", "Own 4 properties", own.call(S.props) >= 4],
		["Squeaky Clean", "Own every front business", own.call(S.biz) == Data.BIZ.size()], ["Middle Manager", "Hire every dealer", own.call(S.dealers) == Data.DEALERS.size()], ["Local Artist", "Hold 9 graffiti walls", S.tags.filter(func(t): return t.by == "me").size() >= 9],
		["Not Today, Officer", "Repel a raid", S.stats.raids >= 1], ["Goose Down", "Blow up Marmaduke Manor", S.beat], ["Noodle Master", "Score 20 in Noodle", S.noodle >= 20], ["Kingpin", "Reach Kingpin I", S.lvl >= 50]]

# ------------------------------------------------------------------ around the player
func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 3.2)
	if not Game.running or W.player == null: return
	if Game.weather == "storm" and W.player.global_position.y > -10.0:
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = randf_range(6.0, 17.0)
			flash = 1.0
			get_tree().create_timer(randf_range(0.4, 1.8)).timeout.connect(func(): Sfx.play("thunder", -3))
	if bomb >= 0.0:
		var b := int(ceil(bomb))
		bomb -= delta
		W.hud.raid_banner("PARTY BARREL IN %d" % ceil(maxf(0.0, bomb)))
		if int(ceil(bomb)) != b: Sfx.play("tick")
		if bomb < 0.0:
			bomb = -1.0
			W.hud.raid_banner("")
			if W.player.global_position.distance_to(W.props.manor.c) < 20.0: W.player.hurt(90, W.props.manor.c)
			_blow()
	if not cp.is_empty(): _checkpoint(delta)
	_t -= delta
	if _t > 0.0: return
	_t = 0.5
	if W.player.dead or W.player.busy: return
	var pp: Vector3 = W.player.global_position
	if pp.y < -10.0: _sewer(); return
	_rivals(pp)
	_visit(pp)
	_find_checkpoint(pp)

func _sewer() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		if n.role == "gremlin" and n.alive:
			if n.has_meta("gone"):
				n.set_meta("gone", n.get_meta("gone") - 0.5)
				if n.get_meta("gone") <= 0.0: Fx.puff(n.global_position + Vector3.UP, Vector3.UP, 0.5, 0.4, Color(0.5, 0.8, 0.4, 0.7)); n.queue_free(); stolen = null
			return
	if W.inside_prop(W.player.global_position) != "": return
	_grem -= 0.5
	if _grem > 0.0: return
	_grem = randf_range(50, 110)
	var best := Vector3.INF
	for k in W.sewer.open:
		var p := Sewer.at(k.x, k.y)
		var d := p.distance_to(W.player.global_position)
		if d > 13.0 and d < 24.0 and (best == Vector3.INF or randf() < 0.3): best = p
	if best == Vector3.INF: return
	var g: NPC = W.pop.spawn("gremlin", best)
	g.last_seen = W.player.global_position
	g.say("Heheheheh.", 4.0)

func _rivals(pp: Vector3) -> void:
	var S: Dictionary = Game.S
	var d: String = Data.district_at(pp).id
	if S.beat: return
	if tagger != null and (not is_instance_valid(tagger) or not tagger.alive): tagger = null
	if tagger != null and Game.abs_min() > int(tagger.get_meta("until")):
		var i: int = tagger.get_meta("tag")
		S.tags[i] = {"by": "rival", "png": ""}
		show_tag(i)
		tagger.state = "walk"; tagger.path = []
		tagger = null
	var mp: Property = W.props.manor
	if _guard != S.day and pp.distance_to(mp.c) < 24.0 and not S.ready:
		_guard = S.day
		for k in 3:
			var g: NPC = W.pop.spawn("goon", mp.c + Vector3((k - 1) * 2.0, 0, mp.f * (mp.sz * 0.5 + 2.5)))
			g.last_seen = pp
			if k == 1: g.say("Private property! Get 'em!")
	if S.inf[d] <= 0.05 or S.lvl < 2: return
	var here := 0
	for n in get_tree().get_nodes_in_group("npc"): if n.role == "rival" and n.alive: here += 1
	if here >= 2: return
	if tagger == null and randf() < 0.05:
		for i in W.city.tags.size():
			var q: Dictionary = W.city.tags[i]
			var l: float = q.p.distance_to(pp)
			if q.d == d and S.tags[i].by != "rival" and l > 18.0 and l < 60.0:
				tagger = W.pop.spawn("rival", Vector3(q.p.x + 0.9, 0, q.p.z))
				tagger.state = "wait"; tagger.rotation.y = PI * 0.5
				tagger.set_meta("tag", i); tagger.set_meta("until", Game.abs_min() + 40)
				tagger.say("Pssssht.", 20.0)
				Game.say("A Marmaduke is tagging a wall nearby. Stop him!", Color("c79bff"))
				Game.S.way = q.p
				return
	if randf() < 0.03 + 0.05 * float(S.inf[d]):
		var p: Vector3 = W.pop._ring(26.0, 75.0)
		if p != Vector3.INF: W.pop.spawn("rival", p)

func _visit(pp: Vector3) -> void:
	group = group.filter(func(n): return is_instance_valid(n) and n.alive)
	if not group_live():
		for n in group: n.remove_meta("group"); n.state = "walk"; n.path = []
		group.clear()
		return
	var c := group_pos()
	if group.size() > 0 or c.distance_to(pp) > 95.0 or c.distance_to(pp) < 6.0: return
	var g: Dictionary = Data.GROUPS[Game.S.group.g]
	for k in 4:
		var n: NPC = W.pop.spawn("civ", c + Vector3(cos(k * 1.57), 0, sin(k * 1.57)) * 1.5, "", 900 + k + absi(hash(Game.S.group.g)) % 500)
		n.state = "wait"
		n.set_meta("group", true)
		n.rig.look.shirt = Color(g.shirt[k])
		n.rig.apply_fx([])
		group.append(n)
	group[0].say(g.say[randi() % g.say.size()], 6.0)

# ------------------------------------------------------------------ vehicle checkpoints
func _cp_pos() -> Vector3: return Vehicle.cross_pos(Vector2i(Game.S.cp[0], Game.S.cp[1])) + Vector3(0, 0, 36)

func _find_checkpoint(pp: Vector3) -> void:
	var p := _cp_pos()
	var d := p.distance_to(pp)
	if not cp.is_empty() or Game.S.lvl < 3 or d > 105.0 or d < 45.0: return
	var r := Node3D.new()
	W.add_child(r)
	r.global_position = p
	for s in [-1.0, 1.0]:
		var b := MeshKit.inst(Props.get_mesh("barrier"), r, Vector3(s * 4.3, 0, s * 1.6))
		b.rotation.y = s * 0.35
	var car := MeshKit.inst(Props.car("duchess", Color("1f2937"), true), r, Vector3(-5.9, 0, -4.5))
	car.rotation.y = 0.35
	var l := Label3D.new()
	l.text = "CHECKPOINT\nSTOP"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 60; l.pixel_size = 0.006; l.position.y = 3.6; l.modulate = Color("ffd24a"); l.outline_size = 16; l.visibility_range_end = 60.0
	r.add_child(l)
	cp = {"node": r, "pos": p, "t": 0.0, "seen": false, "ok": false}
	for s in [-1.0, 1.0]:
		var n: NPC = W.pop.spawn("cop", p + Vector3(s * 3.9, 0, 0.3))
		n.state = "wait"

func _end_checkpoint() -> void:
	if cp.has("node") and is_instance_valid(cp.node): cp.node.queue_free()
	cp = {}

func _checkpoint(delta: float) -> void:
	var pp: Vector3 = W.player.global_position
	var d := pp.distance_to(cp.pos)
	if d > 130.0: _end_checkpoint(); return
	var v = W.player.vehicle
	if v == null or cp.ok or Game.police.wanted > 0: return
	if d < 10.0:
		if not cp.seen: cp.seen = true; Game.say("Police checkpoint. Stop here for a trunk search.", UI.GOLD)
		if absf(v.spd) < 1.3:
			cp.t += delta
			W.hud.progress("Trunk search...", cp.t / 3.0)
			if cp.t >= 3.0:
				cp.ok = true
				var hot: Array = Game.S.inv.filter(func(s): return s != null and (s.id == "prod" or Data.WEAPONS.has(s.id)))
				if v.owned >= 0: hot.append_array(Game.S.cars[v.owned].trunk.filter(func(s): return s != null and (s.id == "prod" or Data.WEAPONS.has(s.id))))
				if not hot.is_empty() and randf() < 0.7: Game.say("They found something!", UI.RED); Game.police.raise(2)
				else: Game.say("All clear. Drive safe, citizen.", UI.GREEN); Game.add_xp(20)
	elif cp.seen and d > 15.0:
		cp.ok = true
		Game.say("You ran the checkpoint!", UI.RED)
		Game.police.raise(1)

# ------------------------------------------------------------------ pickpocketing
func can_pick(n: NPC) -> bool:
	var P = W.player
	if not P.crouch or not n.alive or n.has_meta("picked") or not n.role in ["civ", "cop", "rival"] or not n.state in ["walk", "wait", "goto"]: return false
	return (-n.global_basis.z).dot((P.global_position - n.global_position).normalized()) < 0.15
