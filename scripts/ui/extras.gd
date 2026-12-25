class_name Extras
extends Node
## Casino games, the graffiti canvas, pickpocketing, the arcade and bulk sales. Built on Panels.open().

var P: Panels
const SYM := [["CHERRY", "ff5a5a", 5], ["LEMON", "ffe45a", 5], ["BELL", "ffb52e", 4], ["BAR", "dfe6ea", 3], ["DUCK", "7dffb0", 2], ["777", "ff5ac8", 1]]
const PAY3 := [8, 10, 18, 40, 100, 500]
const BETS := [5, 25, 100, 500]

func _bet_row(st: Dictionary, on := true) -> Control:
	var r := UI.row([UI.lab("Bet", 14, UI.DIM)])
	for n in BETS: r.add_child(UI.btn(Game.money(n), func(): st.bet = n; P.re(), UI.GOLD if st.bet == n else Color.WHITE, 74, on))
	r.add_child(UI.space())
	r.add_child(UI.lab("Cash %s" % Game.money(Game.S.cash), 15, UI.GREEN))
	return r

func _win(n: int, bet: int) -> void:
	Game.earn(n)
	Game.S.stats.earned -= bet
	if n > bet: Game.quest("casino"); Game.haptic(60, 0.8)

# ------------------------------------------------------------------ slots
func slots() -> void:
	var st := {"bet": 25, "r": [4, 5, 4], "busy": false, "msg": "Three of a kind pays. So do two cherries.", "c": UI.DIM, "cells": []}
	P.open("Lucky Duck Slots", Vector2(660, 370), func(b):
		var row := UI.row([], 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		st.cells = []
		for k in 3:
			var l := UI.lab(SYM[st.r[k]][0], 32, Color(SYM[st.r[k]][1]))
			l.custom_minimum_size = Vector2(172, 96)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			st.cells.append(l)
			var c := UI.card(l, Color(0, 0, 0, 0.55))
			c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			row.add_child(c)
		b.add_child(row)
		b.add_child(UI.lab(st.msg, 17, st.c))
		b.add_child(_bet_row(st, not st.busy))
		b.add_child(UI.btn("SPIN", func(): _spin(st), Color("ffb052"), 0, not st.busy))
		b.add_child(UI.lab("Cherry x8   Lemon x10   Bell x18   Bar x40   Duck x100   777 x500   two cherries x1.5", 12, UI.DIM)))

func _spin(st: Dictionary) -> void:
	if st.busy or not Game.pay(st.bet, false, true): return
	st.busy = true
	var bet: int = st.bet
	for k in 3:
		var x := randi() % 20
		for i in SYM.size():
			x -= SYM[i][2]
			if x < 0: st.r[k] = i; break
	P.re()
	var tw := create_tween()
	tw.tween_method(func(t: float):
		for k in 3:
			if not is_instance_valid(st.cells[k]): return
			var s: int = st.r[k] if t > 0.45 + k * 0.27 else randi() % 6
			st.cells[k].text = SYM[s][0]
			st.cells[k].add_theme_color_override("font_color", Color(SYM[s][1])), 0.0, 1.0, 1.7)
	for k in 3: get_tree().create_timer(0.78 + k * 0.45).timeout.connect(func(): Sfx.play("pick"))
	tw.tween_callback(func():
		st.busy = false
		var r: Array = st.r
		var won := 0
		if r[0] == r[1] and r[1] == r[2]: won = bet * PAY3[r[0]]
		elif r.count(0) == 2: won = int(bet * 1.5)
		if won > 0: _win(won, bet); st.msg = "%s! You win %s" % ["JACKPOT" if won >= bet * 40 else "Winner", Game.money(won)]; st.c = UI.GREEN
		else: st.msg = ["So close.", "The duck is laughing.", "It has to hit eventually. (It doesn't.)"][randi() % 3]; st.c = UI.DIM
		P.re())

# ------------------------------------------------------------------ cards
class Card extends Control:
	var c := 0
	var up := true
	static func make(c_: int, up_ := true) -> Card:
		var k := Card.new()
		k.c = c_; k.up = up_
		k.custom_minimum_size = Vector2(62, 86)
		return k
	func _draw() -> void:
		draw_style_box(UI.box(Color("f7f3e8") if up else Color("8a2f3a"), 7, 0, 2, Color(0, 0, 0, 0.35)), Rect2(Vector2.ZERO, size))
		if not up:
			for i in 5: draw_arc(size * 0.5, 6.0 + i * 5.0, 0, TAU, 20, Color(1, 1, 1, 0.25), 1.5)
			return
		var s := c / 13
		var col := Color("c0282f") if s < 2 else Color("1d1f24")
		var t: String = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"][c % 13]
		draw_string(get_theme_default_font(), Vector2(7, 24), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, col)
		var o := Vector2(size.x * 0.55, size.y * 0.64)
		match s:
			0: _heart(o, 13, col, 1.0)
			1: draw_colored_polygon(PackedVector2Array([o + Vector2(0, -17), o + Vector2(12, 0), o + Vector2(0, 17), o + Vector2(-12, 0)]), col)
			2:
				_heart(o - Vector2(0, 2), 13, col, -1.0)
				draw_colored_polygon(PackedVector2Array([o, o + Vector2(6, 17), o + Vector2(-6, 17)]), col)
			3:
				for q in [Vector2(0, -8), Vector2(-8, 4), Vector2(8, 4)]: draw_circle(o + q, 7.5, col)
				draw_colored_polygon(PackedVector2Array([o, o + Vector2(6, 17), o + Vector2(-6, 17)]), col)
	func _heart(o: Vector2, r: float, col: Color, f: float) -> void:
		for x in [-0.5, 0.5]: draw_circle(o + Vector2(x * r, -0.35 * r * f), r * 0.56, col)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-r * 1.02, -0.12 * r * f), o + Vector2(r * 1.02, -0.12 * r * f), o + Vector2(0, 1.1 * r * f)]), col)

func _hand(l: Array, hide := false) -> Control:
	var r := UI.row([], 6)
	for i in l.size(): r.add_child(Card.make(l[i], not (hide and i == 1)))
	return r

static func total(l: Array) -> int:
	var t := 0
	var aces := 0
	for c in l:
		var v := mini(10, c % 13 + 1)
		if v == 1: aces += 1
		t += v
	return t + 10 if aces > 0 and t <= 11 else t

func _deck() -> Array:
	var d: Array = range(52)
	d.shuffle()
	return d

func blackjack() -> void:
	var st := {"bet": 25, "ph": "bet", "me": [], "dl": [], "deck": [], "msg": "Dealer stands on 17. Blackjack pays 3 to 2.", "c": UI.DIM, "stake": 0}
	var finish := func() -> void:
		while Extras.total(st.dl) < 17 and Extras.total(st.me) <= 21: st.dl.append(st.deck.pop_back())
		var a := Extras.total(st.me)
		var d := Extras.total(st.dl)
		st.ph = "bet"
		if a > 21: st.msg = "Bust with %d." % a; st.c = UI.RED; Sfx.play("deny")
		elif a == 21 and st.me.size() == 2 and not (d == 21 and st.dl.size() == 2): st.msg = "BLACKJACK! +%s" % Game.money(int(st.stake * 1.5)); st.c = UI.GOLD; _win(int(st.stake * 2.5), st.stake)
		elif d > 21 or a > d: st.msg = "You win %s. (%d to %d)" % [Game.money(st.stake), a, d]; st.c = UI.GREEN; _win(st.stake * 2, st.stake)
		elif a == d: st.msg = "Push at %d. Bet returned." % a; st.c = Color.WHITE; _win(st.stake, st.stake)
		else: st.msg = "Dealer wins, %d to %d." % [d, a]; st.c = UI.RED; Sfx.play("deny")
		P.re()
	P.open("Blackjack", Vector2(680, 440), func(b):
		var play: bool = st.ph == "play"
		b.add_child(UI.lab("Ace, the dealer%s" % ("" if play or st.dl.is_empty() else ": %d" % Extras.total(st.dl)), 13, UI.DIM))
		b.add_child(_hand(st.dl, play) if not st.dl.is_empty() else UI.lab("Place a bet and deal.", 17))
		b.add_child(UI.lab("You%s" % ("" if st.me.is_empty() else ": %d" % Extras.total(st.me)), 13, UI.GOLD))
		if not st.me.is_empty(): b.add_child(_hand(st.me))
		b.add_child(UI.lab(st.msg, 16, st.c))
		if play:
			b.add_child(UI.row([UI.btn("Hit", func():
					st.me.append(st.deck.pop_back()); Sfx.play("rustle", -6)
					if Extras.total(st.me) >= 21: finish.call()
					else: P.re(), UI.GREEN, 130),
				UI.btn("Stand", func(): finish.call(), UI.GOLD, 130),
				UI.btn("Double", func():
					if Game.pay(st.stake, false, true): st.stake *= 2; st.me.append(st.deck.pop_back()); finish.call(), Color.WHITE, 130, st.me.size() == 2)]))
		else:
			b.add_child(_bet_row(st))
			b.add_child(UI.btn("DEAL", func():
				if not Game.pay(st.bet, false, true): return
				st.stake = st.bet; st.deck = _deck(); st.me = [st.deck.pop_back(), st.deck.pop_back()]; st.dl = [st.deck.pop_back(), st.deck.pop_back()]
				st.ph = "play"; st.msg = "Hit or stand?"; st.c = Color.WHITE; Sfx.play("rustle")
				if Extras.total(st.me) == 21: finish.call()
				else: P.re(), Color("ffb052"))))

func tram() -> void:
	## Four guesses, each worth more. Cash out before you are wrong.
	var st := {"bet": 25, "n": -1, "l": [], "deck": [], "stake": 0, "msg": "Guess four cards in a row. Cash out any time.", "c": UI.DIM}
	const MUL := [0, 2, 3, 5, 20]
	var guess := func(k: String) -> void:
		var c: int = st.deck.pop_back()
		var v := c % 13
		var ok := false
		match k:
			"red": ok = c / 13 < 2
			"black": ok = c / 13 >= 2
			"high": ok = v > st.l[0] % 13
			"low": ok = v < st.l[0] % 13
			"in", "out":
				var a: int = mini(st.l[0] % 13, st.l[1] % 13)
				var z: int = maxi(st.l[0] % 13, st.l[1] % 13)
				ok = (v > a and v < z) if k == "in" else (v < a or v > z)
			_: ok = c / 13 == int(k)
		st.l.append(c)
		Sfx.play("rustle")
		if not ok: st.n = -1; st.msg = "Missed the tram. Bet gone."; st.c = UI.RED; Sfx.play("deny")
		else:
			st.n += 1
			if st.n == 4: _win(st.stake * 20, st.stake); st.msg = "ALL ABOARD! You win %s" % Game.money(st.stake * 20); st.c = UI.GOLD; st.n = -1
			else: st.msg = "Right! Worth %s now." % Game.money(st.stake * MUL[st.n]); st.c = UI.GREEN; Sfx.play("ding")
		P.re()
	P.open("Miss the Tram", Vector2(680, 380), func(b):
		b.add_child(_hand(st.l) if not st.l.is_empty() else UI.lab("Red or black x2, higher or lower x3, inside or outside x5, the exact suit x20.", 14, UI.DIM, true))
		b.add_child(UI.lab(st.msg, 17, st.c))
		if st.n < 0:
			b.add_child(_bet_row(st))
			b.add_child(UI.btn("PLAY", func():
				if Game.pay(st.bet, false, true): st.stake = st.bet; st.deck = _deck(); st.l = []; st.n = 0; st.msg = "First card: red or black?"; st.c = Color.WHITE; P.re(), Color("ffb052")))
			return
		var r := UI.row([])
		for o in [[["Red", "red"], ["Black", "black"]], [["Higher", "high"], ["Lower", "low"]], [["Inside", "in"], ["Outside", "out"]], [["Hearts", "0"], ["Diamonds", "1"], ["Spades", "2"], ["Clubs", "3"]]][st.n]:
			r.add_child(UI.btn(o[0], func(): guess.call(o[1]), Color.WHITE, 120))
		b.add_child(r)
		if st.n > 0: b.add_child(UI.btn("Cash out %s" % Game.money(st.stake * MUL[st.n]), func(): _win(st.stake * MUL[st.n], st.stake); st.msg = "Cashed out."; st.c = UI.GREEN; st.n = -1; P.re(), UI.GREEN)))

# ------------------------------------------------------------------ graffiti canvas
func spray(i: int) -> void:
	var im: Image = Game.events.tag_image(i)
	var tex := ImageTexture.create_from_image(im)
	var st := {"c": "ff5ac8", "r": 5.0, "undo": [], "last": Vector2.INF, "n": 0}
	P.open("Paint something beautiful", Vector2(960, 510), func(b):
		var wall := ColorRect.new()
		wall.color = Color("a9a498")
		wall.custom_minimum_size = Vector2(720, 360)
		wall.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = Vector2(720, 360)
		wall.add_child(tr)
		tr.gui_input.connect(func(e):
			var k := Vector2(Events.TW / 720.0, Events.TH / 360.0)
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					if st.undo.size() >= 8: st.undo.pop_front()
					st.undo.append(im.duplicate()); st.last = e.position * k
					Events.stamp(im, st.last, st.r, Color(st.c)); st.n += 1; tex.update(im); Sfx.play("pour", -16)
				else: st.last = Vector2.INF
			elif e is InputEventMouseMotion and st.last != Vector2.INF:
				var p: Vector2 = e.position * k
				Events.stroke(im, st.last, p, st.r, Color(st.c)); st.last = p; st.n += 1; tex.update(im))
		var side := UI.col([UI.lab("Size", 13, UI.DIM)], 6)
		side.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var sr := UI.row([], 5)
		for q in [[2.0, "S"], [5.0, "M"], [9.0, "L"], [16.0, "XL"]]: sr.add_child(UI.btn(q[1], func(): st.r = q[0]; P.re(), UI.GOLD if st.r == q[0] else Color.WHITE, 40))
		side.add_child(sr)
		side.add_child(UI.lab("Colour", 13, UI.DIM))
		var g := GridContainer.new()
		g.columns = 4
		for c in ["ff5ac8", "d6322f", "ff8a1f", "ffcb3c", "7dff5a", "3f9e4d", "4cc4ff", "3f5bbf", "8b62b8", "f7f3e8", "8d949b", "1c1e22"]:
			var s: Button = P._swatch(c, func(): st.c = c; P.re())
			if st.c == c: s.add_theme_stylebox_override("normal", UI.box(Color(c), 8, 4, 4, Color.WHITE))
			g.add_child(s)
		side.add_child(g)
		side.add_child(UI.row([UI.btn("Undo", func(): if not st.undo.is_empty(): im.copy_from(st.undo.pop_back()); tex.update(im), Color.WHITE, 82), UI.btn("Clear", func(): st.undo.append(im.duplicate()); im.fill(Events.CLEAR); tex.update(im), UI.RED, 82)]))
		side.add_child(UI.btn("DONE", func():
			if st.n < 3: Game.say("That's barely a dot. Paint more.", UI.GOLD); return
			P.close(); Game.events.tagged(i, im), UI.GREEN, 172))
		b.add_child(UI.row([wall, side], 14)))

# ------------------------------------------------------------------ pickpocketing
func pickpocket(n: NPC) -> void:
	var st := {"x": 0.0, "g": randf_range(0.2, 0.8), "k": 0, "got": []}
	var t0 := Time.get_ticks_msec()
	var fail := func() -> void:
		P.close()
		if not is_instance_valid(n) or not n.alive: return
		n.set_meta("picked", true)
		if n.role == "cop": n.say("HEY!"); Game.police.raise(1); return
		n.say("Thief! THIEF!")
		if n.role == "rival" or randf() < 0.35: n.angry = true; n.state = "chase"; n.last_seen = Game.player.global_position
		else: n.scare(Game.player.global_position)
		Game.police.crime("theft", n.global_position, n)
	P.open("Easy... easy...", Vector2(600, 250), func(b):
		b.add_child(UI.lab("Grab when the hand is over a pocket. %d so far. Leave any time." % st.k, 14, UI.DIM))
		var a := Control.new()
		a.custom_minimum_size = Vector2(560, 74)
		var w := maxf(0.05, 0.12 - st.k * 0.025)
		a.draw.connect(func():
			st.x = 0.5 + 0.5 * sin((Time.get_ticks_msec() - t0) * 0.0026 * (1.0 + st.k * 0.3))
			a.draw_rect(Rect2(0, 24, 560, 26), Color(1, 1, 1, 0.14))
			a.draw_rect(Rect2((st.g - w) * 560, 24, w * 1120, 26), Color(UI.GREEN, 0.6))
			a.draw_circle(Vector2(st.x * 560, 37), 11, Color("ffd9b0")))
		a.set_script(load("res://scripts/ui/redraw.gd"))
		b.add_child(a)
		b.add_child(UI.row([UI.btn("GRAB", func():
			if not is_instance_valid(n) or not n.alive or n.global_position.distance_to(Game.player.global_position) > 5.0: P.close(); return
			if absf(st.x - st.g) > w: fail.call(); return
			st.k += 1; st.g = randf_range(0.15, 0.85)
			n.set_meta("picked", true)
			Sfx.play("pick"); Game.haptic(20, 0.6); Game.add_xp(12)
			var r := randf()
			if r < 0.09 and Game.count("sewer_key") == 0: Game.add_item(Game.mk("sewer_key"), false); Game.say("A Sewer Key!", UI.GOLD)
			elif r < 0.30: Game.add_item(Game.mk(["burger", "coffee", "medkit", "spray", "baggie", "energy_drink"][randi() % 6]), false)
			elif r < 0.45 and n.role != "cop": Game.add_item(Game.mk_prod("swamp", 1 + randi() % 2, 1 + randi() % 2, "bag"), false)
			else: Game.earn(randi_range(8, 45) * (3 if n.role != "civ" else 1))
			if st.k >= 3: Game.say("Cleaned them out.", UI.GREEN); P.close()
			else: P.re(), Color("ffb052"), 180), UI.btn("Slip away", func(): P.close(), Color.WHITE, 130)])))

# ------------------------------------------------------------------ bulk sale to a visiting group
func sell_group() -> void:
	var g: Dictionary = Game.S.group
	if not Game.events.group_live(): return
	var d: Dictionary = Data.GROUPS[g.g]
	P.open(d.n, Vector2(680, 430), func(b):
		b.add_child(UI.lab("They want %d more units, %s or better. They pay %d%% of market, plus extra for effects they love." % [g.want, Data.QUALITY[d.q], int(d.pay * 100)], 13, UI.DIM, true))
		b.add_child(UI.row([UI.lab("Loves:", 13, UI.DIM), UI.fx_line(d.love)]))
		var v := UI.col([])
		for i in Game.S.inv.size():
			var it = Game.S.inv[i]
			if it == null or it.id != "prod" or it.pk == "": continue
			var s: Dictionary = Game.S.strains[it.s]
			var per: int = Data.PACK_UNITS[it.pk]
			var ok: bool = it.q >= d.q and Data.BASES[s.b].line in d.line
			var hits: int = s.fx.filter(func(e): return e in d.love).size()
			var n := mini(int(it.n), ceili(float(g.want) / per))
			var pay := int(Game.unit_value(it.s, it.q) * per * n * d.pay * (1.0 + 0.15 * hits))
			v.add_child(UI.card(UI.row([Slot.make(it, func(): pass, 46), UI.col([UI.lab(Game.item_name(it), 15), UI.lab("%d effect%s they love" % [hits, "" if hits == 1 else "s"] if ok else ("Not good enough" if it.q < d.q else "Not their kind of thing"), 12, UI.GOLD if ok else UI.RED)], 0),
				UI.btn("Sell %d for %s" % [n, Game.money(pay)], func():
					Game.take_slot(Game.S.inv, i, n)
					g.want = maxi(0, g.want - n * per)
					Game.earn(pay); Game.add_xp(20 + n * per * 3)
					Game.S.stats.deals += 1; Game.S.stats.sold += n * per
					Game.player.dealing = 2.5
					for x in Game.events.group: if is_instance_valid(x) and randf() < 0.6: x.consume(it.s)
					if g.want <= 0: Game.say("%s are stocked up. Pleasure." % d.n, UI.GREEN); P.close()
					else: P.re(), UI.GREEN, 190, ok and n > 0)])))
		if v.get_child_count() == 0: v.add_child(UI.lab("Bring packaged product: baggies, jars or bricks.", 14, UI.RED))
		b.add_child(UI.scroll(v, Vector2(640, 260))))

# ------------------------------------------------------------------ Noodle (the TV and the arcade cabinet)
class Noodle extends Control:
	const GX := 26
	const GY := 13
	var body: Array = [Vector2i(6, 6), Vector2i(5, 6), Vector2i(4, 6)]
	var dir := Vector2i(1, 0)
	var next := Vector2i(1, 0)
	var food := Vector2i(16, 6)
	var t := 0.0
	var over := false
	var from := Vector2.INF
	func _ready() -> void: custom_minimum_size = Vector2(GX, GY) * 25.0
	func turn(d: Vector2i) -> void:
		if over: body = [Vector2i(6, 6), Vector2i(5, 6), Vector2i(4, 6)]; dir = Vector2i(1, 0); next = dir; over = false; return
		if d != -dir: next = d
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton: from = e.position if e.pressed else Vector2.INF; if e.pressed and over: turn(Vector2i.ZERO)
		elif e is InputEventMouseMotion and from != Vector2.INF and e.position.distance_to(from) > 22.0:
			var v: Vector2 = e.position - from
			from = e.position
			turn(Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y))))
	func _process(d: float) -> void:
		for k in [[KEY_LEFT, Vector2i(-1, 0)], [KEY_RIGHT, Vector2i(1, 0)], [KEY_UP, Vector2i(0, -1)], [KEY_DOWN, Vector2i(0, 1)]]: if Input.is_physical_key_pressed(k[0]) and not over: turn(k[1])
		t += d
		if t < maxf(0.07, 0.16 - body.size() * 0.003) or over: return
		t = 0.0
		dir = next
		var h: Vector2i = body[0] + dir
		if h.x < 0 or h.y < 0 or h.x >= GX or h.y >= GY or body.has(h):
			over = true
			Sfx.play("deny")
			Game.S.noodle = maxi(int(Game.S.noodle), body.size() - 3)
		else:
			body.push_front(h)
			if h == food:
				Sfx.play("munch", -6)
				while body.has(food): food = Vector2i(randi() % GX, randi() % GY)
			else: body.pop_back()
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0f1a14"))
		var c := 25.0
		for i in body.size(): draw_style_box(UI.box(Color("ffe08a").lerp(Color("d6903a"), float(i) / body.size()), 8, 0), Rect2(Vector2(body[i]) * c + Vector2.ONE, Vector2.ONE * (c - 2)))
		draw_circle((Vector2(food) + Vector2.ONE * 0.5) * c, 9, Color("d6322f"))
		var f := get_theme_default_font()
		draw_string(f, Vector2(10, 22), "Length %d    Best %d" % [body.size() - 3, Game.S.noodle], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7))
		if over: draw_string(f, Vector2(0, size.y * 0.5), "NOODLE DOWN. Tap to retry.", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color.WHITE)

func noodle() -> void:
	P.open("Noodle", Vector2(860, 420), func(b):
		var n := Noodle.new()
		var pad := UI.col([UI.lab("Swipe or tap", 12, UI.DIM)], 6)
		pad.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for r in [[["Up", Vector2i(0, -1)]], [["Left", Vector2i(-1, 0)], ["Right", Vector2i(1, 0)]], [["Down", Vector2i(0, 1)]]]:
			var row := UI.row([], 6)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			for q in r: row.add_child(UI.btn(q[0], func(): n.turn(q[1]), Color.WHITE, 66))
			pad.add_child(row)
		b.add_child(UI.row([n, pad], 12)))
