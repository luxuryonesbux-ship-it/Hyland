class_name HUD
extends CanvasLayer
## In-game overlay: multi-touch controls, hotbar, prompts, meters, minimap. Menus live in Panels.

var move := Vector2.ZERO
var sprint := false
var panels: Panels
var layer_: Control          # custom-drawn overlay
var modal_root: Control
var fader: ColorRect
var ftitle: Label
var fsub: Label
var trip: ColorRect
var toasts: VBoxContainer
var load_l: Control
var on := false
var touch := true
var fingers := {}            # index -> {k, id, s, p}
var joy_c := Vector2.ZERO
var joy_v := Vector2.ZERO
var btns := {}               # id -> {p, r}
var editing := false
var pressed := {}            # id -> true
var cur := {}                # current interaction
var hold_t := -1.0
var prog := ["", -1.0, 0.0]
var banner := ""
var hm_t := 0.0
var hm_head := false
var hm_kill := false
var dmg: Array = []
var wheel := false
var wheel_i := -1
var _it := 0.0
var _mt := 0.0
var safe := Rect2(0, 0, 1212, 540)
var font: Font
var kb := false
var _look_v := Vector2.ZERO
var flash := 0.0
var drag_btn := ""
var edit_sel := ""

const PRE := {   # HUD presets: [x from right(+)/left(-), y from bottom, radius]
	"thumb": {"fire": [104, 146, 45], "ads": [202, 88, 32], "jump": [54, 246, 31], "crouch": [196, 172, 27], "reload": [278, 92, 25], "interact": [308, 196, 38], "alt": [386, 150, 23], "wheel": [130, 250, 25], "fire2": [-60, 372, 0], "ride": [-56, 262, 28], "view": [118, 508, 18], "torch": [168, 508, 18], "pause": [66, 508, 18]},
	"claw3": {"fire": [104, 146, 41], "ads": [70, 330, 32], "jump": [54, 236, 31], "crouch": [196, 172, 27], "reload": [278, 92, 25], "interact": [308, 196, 38], "alt": [386, 150, 23], "wheel": [130, 250, 25], "fire2": [-214, 420, 38], "ride": [-56, 262, 28], "view": [118, 508, 18], "torch": [168, 508, 18], "pause": [66, 508, 18]},
	"claw4": {"fire": [104, 146, 36], "ads": [120, 392, 36], "jump": [54, 236, 29], "crouch": [-60, 330, 28], "reload": [210, 380, 26], "interact": [250, 170, 38], "alt": [330, 130, 23], "wheel": [140, 240, 24], "fire2": [-214, 420, 40], "ride": [-56, 252, 26], "view": [118, 508, 18], "torch": [168, 508, 18], "pause": [66, 508, 18]},
	"drive": {"gas": [84, 142, 46], "brake": [190, 100, 38], "hand": [96, 250, 28], "horn": [230, 190, 24], "exit": [310, 120, 30], "left": [-90, 130, 46], "right": [-206, 130, 46], "view": [118, 508, 18], "torch": [168, 508, 18], "pause": [66, 508, 18]},
}

func _ready() -> void:
	Game.hud = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	add_child(IconBaker.new())
	trip = ColorRect.new()
	trip.set_anchors_preset(Control.PRESET_FULL_RECT)
	trip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/trip.gdshader")
	trip.material = tm
	trip.visible = false
	add_child(trip)
	layer_ = Control.new()
	layer_.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_.theme = UI.theme()
	add_child(layer_)
	layer_.draw.connect(_draw_hud)
	font = UI.theme().default_font
	toasts = VBoxContainer.new()
	toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toasts.position = Vector2(-190, 92)
	toasts.custom_minimum_size = Vector2(380, 0)
	toasts.add_theme_constant_override("separation", 4)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.theme = UI.theme()
	add_child(toasts)
	modal_root = Control.new()
	modal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_root.theme = UI.theme()
	add_child(modal_root)
	panels = Panels.new()
	panels.hud = self
	add_child(panels)
	fader = ColorRect.new()
	fader.color = Color(0, 0, 0, 0)
	fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fader.theme = UI.theme()
	add_child(fader)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fader.add_child(v)
	ftitle = UI.lab("", 46)
	fsub = UI.lab("", 17, UI.DIM)
	for l in [ftitle, fsub]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	Game.toast.connect(_toast)
	Game.changed.connect(refresh)
	Game.quest_changed.connect(refresh)
	get_viewport().size_changed.connect(refresh_layout)
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	kb = not touch
	refresh_layout()

func loading(t: String) -> void:
	fader.color.a = 1.0
	ftitle.text = "SCHEDULE ZERO"
	fsub.text = t

func main_menu() -> void:
	on = false
	create_tween().tween_property(fader, "color:a", 0.0, 0.7)
	ftitle.text = ""; fsub.text = ""
	panels.menu()

func in_game() -> void:
	close_modal()
	on = true
	refresh_layout()
	if kb: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func modal() -> bool: return modal_root.get_child_count() > 0 and not modal_root.get_child(0).is_queued_for_deletion()

func close_modal() -> void:
	for c in modal_root.get_children(): modal_root.remove_child(c); c.queue_free()
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().paused = false
	if kb and on: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func release_all() -> void:
	fingers.clear(); pressed.clear()
	move = Vector2.ZERO; joy_v = Vector2.ZERO; sprint = false; wheel = false; hold_t = -1.0
	if Game.player: Game.player.trigger = false

# ------------------------------------------------------------------ layout
func _preset() -> String:
	if Game.player and Game.player.vehicle: return "drive"
	return ["thumb", "claw3", "claw4"][int(Game.settings.get("claw", 0))]

func refresh_layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	safe = Rect2(Vector2.ZERO, vs)
	if OS.has_feature("mobile"):   # keep clear of the punch-hole camera and gesture bar
		var sr := DisplayServer.get_display_safe_area()
		var ss := Vector2(DisplayServer.window_get_size())
		if ss.x > 0 and sr.size.x > 0:
			var k := vs / ss
			safe = Rect2(Vector2(sr.position) * k, Vector2(sr.size) * k).intersection(Rect2(Vector2.ZERO, vs))
	safe = safe.grow_individual(-8, -4, -8, -4)
	btns.clear()
	var set_ := _preset()
	var custom: Dictionary = Game.settings.hud.get(set_, {})
	for id in PRE[set_]:
		var a: Array = PRE[set_][id]
		if a[2] <= 0 and not custom.has(id): continue
		var p := Vector2(safe.end.x - a[0] if a[0] > 0 else safe.position.x - a[0], safe.end.y - a[1])
		p.y = maxf(p.y, safe.position.y + 26)
		var r: float = maxf(a[2], 34.0 if id == "fire2" else 0.0)
		if custom.has(id):
			p = Vector2(custom[id][0], custom[id][1]) * vs
			r *= custom[id][2]
		btns[id] = {"p": p, "r": r}
	layer_.queue_redraw()

func hotbar_rect(i: int) -> Rect2:
	var s := 44.0
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.5 - (Game.INV * (s + 4)) * 0.5 + i * (s + 4), safe.end.y - s - 2, s, s)

func phone_rect() -> Rect2:
	var r := hotbar_rect(0)
	return Rect2(r.position - Vector2(54, 0), r.size)

# ------------------------------------------------------------------ input
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.35):
		if touch: touch = false; layer_.queue_redraw()
	elif e is InputEventScreenTouch and not touch and not "--desktop" in OS.get_cmdline_user_args(): touch = true; kb = false
	if editing: _edit_input(e); return
	if not on or fader.color.a > 0.5: return
	if e.is_action_pressed("ui_cancel") or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START):
		if modal(): close_modal()
		else: panels.pause()
		get_viewport().set_input_as_handled()
		return
	if modal(): return
	if e is InputEventScreenTouch:
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index, e.position)
	elif e is InputEventScreenDrag: _drag(e.index, e.position, e.relative)
	elif kb: _kb(e)
	if e is InputEventJoypadButton and e.pressed: _pad(e.button_index)

func _down(i: int, p: Vector2) -> void:
	for k in Game.INV:
		if hotbar_rect(k).grow(2).has_point(p): select(k); fingers[i] = {"k": "none"}; return
	if phone_rect().grow(4).has_point(p): fingers.clear(); release_all(); panels.phone(); return
	var best := ""
	var bd := 1e9
	for id in btns:
		if (id == "interact" and cur.is_empty()) or (id == "alt" and not cur.get("alt", Callable()).is_valid()): continue
		var d: float = btns[id].p.distance_to(p)
		if d < btns[id].r * 1.22 and d / btns[id].r < bd: bd = d / btns[id].r; best = id
	if best != "":
		fingers[i] = {"k": "btn", "id": best, "s": p, "p": p}
		pressed[best] = true
		_press(best)
	elif p.x < get_viewport().get_visible_rect().size.x * 0.45 and not Game.player.vehicle and not fingers.values().any(func(f): return f.k == "move"):
		fingers[i] = {"k": "move"}
		joy_c = p
		joy_v = Vector2.ZERO
	else: fingers[i] = {"k": "look", "p": p}

func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	match f.k:
		"move":
			var d := p - joy_c
			var R := 58.0
			if d.length() > R * 1.5: joy_c += d.normalized() * (d.length() - R * 1.5)   # stick follows the thumb
			joy_v = (p - joy_c).limit_length(R) / R
			var m := joy_v.length()
			move = joy_v.normalized() * smoothstep(0.12, 0.85, m) if m > 0.12 else Vector2.ZERO
			sprint = Game.settings.autosprint and d.length() > R * 1.12 and joy_v.y < -0.55
		"look": _look(rel)
		"btn":
			if f.id in ["fire", "fire2", "ads"]: _look(rel)
			elif f.id == "wheel":
				var d := p - _wheel_c()
				wheel_i = int(fposmod(d.angle() + PI / 2 + PI / Game.INV, TAU) / TAU * Game.INV) if d.length() > 34 else -1

func _look(rel: Vector2) -> void:
	var a: float = Game.settings.accel
	var k := 1.0 + a * clampf(rel.length() / 14.0, 0.0, 2.2)
	if Game.player: Game.player.look(rel * k)

func _up(i: int, _p: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	if f.k == "move": move = Vector2.ZERO; joy_v = Vector2.ZERO; sprint = false
	elif f.k == "btn":
		pressed.erase(f.id)
		_release(f.id)

func _press(id: String) -> void:
	var P: Player = Game.player
	Game.haptic(7, 0.3)
	match id:
		"fire", "fire2": P.trigger = true
		"ads": P.want_ads = not P.want_ads if not Game.settings.get("ads_hold", false) else true
		"jump": P.jump()
		"crouch": P.crouch = not P.crouch
		"reload": P.reload()
		"interact": start_interact()
		"alt": if cur.get("alt", Callable()).is_valid(): cur.alt.call()
		"wheel": wheel = true; wheel_i = -1
		"ride": P.toggle_board()
		"view": P.tp = not P.tp
		"torch": P.flash_on = not P.flash_on; Sfx.play("tap")
		"pause": release_all(); panels.pause()
		"exit": P.exit_car()
		"horn": Sfx.play("horn"); _horn()

func _horn() -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		if n.alive and n.global_position.distance_to(Game.player.global_position) < 9.0: n.scare(Game.player.global_position)

func _release(id: String) -> void:
	match id:
		"fire", "fire2": Game.player.trigger = false
		"ads": if Game.settings.get("ads_hold", false): Game.player.want_ads = false
		"interact": hold_t = -1.0; prog[1] = -1.0
		"wheel":
			wheel = false
			if wheel_i >= 0: select(wheel_i)

func select(k: int) -> void:
	if Game.S.sel == k and Game.S.inv[k] != null and Game.S.inv[k].id != "prod" and not Data.WEAPONS.has(Game.S.inv[k].id): Game.S.sel = -1
	else: Game.S.sel = -1 if Game.S.sel == k else k
	Sfx.play("tap", -8)
	Game.haptic(8, 0.3)
	layer_.queue_redraw()

func drive_input() -> Dictionary:
	var o := {"gas": 0.0, "brake": 0.0, "steer": 0.0, "hand": 0.0}
	if modal(): return o
	o.gas = 1.0 if pressed.has("gas") else 0.0
	o.brake = 1.0 if pressed.has("brake") else 0.0
	o.hand = 1.0 if pressed.has("hand") else 0.0
	o.steer = (1.0 if pressed.has("right") else 0.0) - (1.0 if pressed.has("left") else 0.0)
	if Game.settings.tilt and touch: o.steer = clampf(Input.get_accelerometer().y / 4.0, -1, 1) if o.steer == 0.0 else o.steer
	if kb:
		o.gas = maxf(o.gas, float(Input.is_physical_key_pressed(KEY_W)))
		o.brake = maxf(o.brake, float(Input.is_physical_key_pressed(KEY_S)))
		o.hand = maxf(o.hand, float(Input.is_physical_key_pressed(KEY_SPACE)))
		o.steer += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	if not Input.get_connected_joypads().is_empty():
		var j: int = Input.get_connected_joypads()[0]
		o.gas = maxf(o.gas, Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT))
		o.brake = maxf(o.brake, Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT))
		var x := Input.get_joy_axis(j, JOY_AXIS_LEFT_X)
		if absf(x) > 0.15: o.steer += x
	return o

func _kb(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Game.player.look(e.relative * 0.5)
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT: Game.player.trigger = e.pressed
			MOUSE_BUTTON_RIGHT: Game.player.want_ads = e.pressed
			MOUSE_BUTTON_WHEEL_UP: if e.pressed: Game.S.sel = posmod(Game.S.sel - 1, Game.INV); layer_.queue_redraw()
			MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: Game.S.sel = posmod(Game.S.sel + 1, Game.INV); layer_.queue_redraw()
	elif e is InputEventKey and not e.echo:
		var k: int = e.physical_keycode
		if k == KEY_E:
			if not e.pressed: _release("interact")
			elif Game.player.vehicle: Game.player.exit_car()
			else: start_interact()
		if not e.pressed: return
		if k >= KEY_1 and k <= KEY_8: select(k - KEY_1); return
		match k:
			KEY_SPACE: Game.player.jump()
			KEY_CTRL, KEY_C: Game.player.crouch = not Game.player.crouch
			KEY_R: Game.player.reload()
			KEY_Q: Game.player.toggle_board()
			KEY_V: Game.player.tp = not Game.player.tp
			KEY_F: Game.player.flash_on = not Game.player.flash_on
			KEY_TAB: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; panels.phone()
			KEY_G: if cur.get("alt", Callable()).is_valid(): cur.alt.call()

func _pad(b: int) -> void:
	match b:
		JOY_BUTTON_A: Game.player.jump()
		JOY_BUTTON_B: Game.player.crouch = not Game.player.crouch
		JOY_BUTTON_X:
			if Game.player.vehicle: Game.player.exit_car()
			else: start_interact()
		JOY_BUTTON_Y: Game.player.toggle_board()
		JOY_BUTTON_BACK: panels.phone()
		JOY_BUTTON_RIGHT_SHOULDER: Game.S.sel = posmod(Game.S.sel + 1, Game.INV)
		JOY_BUTTON_LEFT_SHOULDER: Game.S.sel = posmod(Game.S.sel - 1, Game.INV)
		JOY_BUTTON_LEFT_STICK: sprint = not sprint
		JOY_BUTTON_RIGHT_STICK: Game.player.tp = not Game.player.tp
		JOY_BUTTON_DPAD_UP: if cur.get("alt", Callable()).is_valid(): cur.alt.call()
		JOY_BUTTON_DPAD_DOWN: Game.player.reload()
		JOY_BUTTON_DPAD_LEFT: Game.player.flash_on = not Game.player.flash_on

# ------------------------------------------------------------------ interactions
func start_interact() -> void:
	if cur.is_empty(): return
	if str(cur.label).begins_with("Hold: "): hold_t = 0.0
	else: cur.f.call(); _it = 0.0

func _scan() -> void:
	cur = {}
	var P: Player = Game.player
	if P == null or P.dead or P.busy or P.vehicle: return
	var o := P.global_position + Vector3(0, 1.2, 0)
	var f := P.fwd()
	var best := -1.0
	var W = Game.world
	for it in W.interacts:
		var d: Vector3 = it.p - o
		var l := d.length()
		if l > it.r + 0.4: continue
		var s = d.normalized().dot(f) + (it.r - l) * 0.15
		if l > 0.7 and d.normalized().dot(f) < 0.35: continue
		if s > best:
			var t: String = it.t.call()
			if t != "": best = s; cur = {"p": it.p, "label": t, "f": it.f, "alt": it.alt}
	for n in get_tree().get_nodes_in_group("npc"):
		var np: Vector3 = n.global_position + Vector3(0, 1.3, 0)
		if not n.alive:
			if not is_instance_valid(n.rag) or n.looted: continue
			np = n.rag.bodies.torso.global_position
		var d := np - o
		if d.length() > 2.7: continue
		var s := d.normalized().dot(f) + 0.25
		if s > maxf(best, 0.75):
			var t: String = W.npc_label(n)
			if t != "": best = s; cur = {"p": np + Vector3(0, 0.1, 0), "label": t, "f": func(): W.npc_use(n), "alt": Callable()}
	for i in Game.S.drops.size():
		var dr: Dictionary = Game.S.drops[i]
		if dr.ready and W.drop_pos(dr.i).distance_to(P.global_position) < 2.4: cur = {"p": W.drop_pos(dr.i) + Vector3(0, 0.6, 0), "label": "Collect shipment", "f": func(): _take_drop(dr), "alt": Callable()}; best = 5
	if best < 0.6:
		for v in get_tree().get_nodes_in_group("car"):
			if v.global_position.distance_to(P.global_position) < 3.3 and v.driver == null:
				cur = {"p": v.global_position + Vector3(0, 1.1, 0), "label": W.car_label(v), "f": func(): P.enter_car(v), "alt": (func(): panels.storage("%s Trunk" % v.def.n, Game.S.cars[v.owned].trunk)) if v.owned >= 0 else Callable()}

func _take_drop(d: Dictionary) -> void:
	var rest: Array = []
	for it in d.items:
		var l := Game.add_item(it, false)
		if l > 0: it.n = l; rest.append(it)
	d.items = rest
	if rest.is_empty(): Game.S.drops.erase(d); Game.quest("drop"); Game.add_xp(12)
	Game.world.refresh_drops()

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if not on: return
	var P: Player = Game.player
	if kb and not modal():
		move = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1)
		sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	if not touch and not Input.get_connected_joypads().is_empty():
		var j: int = Input.get_connected_joypads()[0]
		var l := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		var r := Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y))
		if not kb or l.length() > 0.2: move = l if l.length() > 0.18 else Vector2.ZERO
		if r.length() > 0.14 and not modal(): P.look(r * r.length() * delta * 560.0)
		if not kb:
			P.trigger = Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.4
			P.want_ads = Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > 0.4
	_it -= delta
	if _it <= 0.0: _it = 0.12; if hold_t < 0.0: _scan()
	if hold_t >= 0.0:
		hold_t += delta / 1.0
		progress(str(cur.get("label", "")).trim_prefix("Hold: ").capitalize(), hold_t)
		if hold_t >= 1.0:
			hold_t = -1.0; prog[1] = -1.0
			if not cur.is_empty(): cur.f.call()
			_it = 0.05
	if P.reload_t > 0.0 and prog[1] < 0.0: prog = ["Reloading...", 1.0 - P.reload_t / P.weapon().get("reload", 1.0), 0.06]
	if prog[2] > 0.0:
		prog[2] -= delta
		if prog[2] <= 0.0: prog[1] = -1.0
	hm_t = maxf(0.0, hm_t - delta * 4.0)
	flash = maxf(0.0, flash - delta * 2.5)
	for d in dmg: d[1] -= delta
	dmg = dmg.filter(func(x): return x[1] > 0.0)
	var tr: float = P.fx.get("_trip", 0.0)
	trip.visible = tr > 0.0 or P.hp < 35.0 or flash > 0.0
	if trip.visible:
		trip.material.set_shader_parameter("amt", clampf(tr / 6.0, 0.0, 1.0))
		trip.material.set_shader_parameter("hurt", clampf((35.0 - P.hp) / 35.0, 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.007)) + flash * 0.7)
	_mt -= delta
	layer_.queue_redraw()

func progress(t: String, v: float) -> void: prog = [t, v, 0.25]
func raid_banner(t: String) -> void: banner = t
func refresh() -> void: if layer_: layer_.queue_redraw()
func hitmark(head: bool, kill: bool) -> void: hm_t = 1.0; hm_head = head; hm_kill = kill
func damage_from(p: Vector3) -> void: dmg.append([p, 1.2]); flash = 1.0
func open_search(cop: NPC) -> void: release_all(); panels.search(cop)

func fade(t: String, s: String, mid: Callable) -> void:
	release_all()
	ftitle.text = t; fsub.text = s
	ftitle.modulate.a = 0; fsub.modulate.a = 0
	var w := create_tween()
	w.tween_property(fader, "color:a", 1.0, 0.5)
	w.parallel().tween_property(ftitle, "modulate:a", 1.0, 0.5)
	w.parallel().tween_property(fsub, "modulate:a", 1.0, 0.5)
	w.tween_callback(mid)
	w.tween_interval(1.3)
	w.tween_property(fader, "color:a", 0.0, 0.7)
	w.parallel().tween_property(ftitle, "modulate:a", 0.0, 0.4)
	w.parallel().tween_property(fsub, "modulate:a", 0.0, 0.4)

func _toast(t: String, c: Color) -> void:
	for x in toasts.get_children(): if x.get_meta("t") == t: return
	while toasts.get_child_count() >= 3: var o := toasts.get_child(0); toasts.remove_child(o); o.queue_free()
	var l := UI.lab(t, 13, c, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", UI.box(Color(0.05, 0.06, 0.08, 0.62), 8, 4))
	l.set_meta("t", t)
	toasts.add_child(l)
	var w := l.create_tween()
	w.tween_interval(3.4)
	w.tween_property(l, "modulate:a", 0.0, 0.5)
	w.tween_callback(l.queue_free)

# ------------------------------------------------------------------ drawing
func _txt(p: Vector2, t: String, s: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	layer_.draw_string_outline(font, p, t, al, w, s, 5, Color(0, 0, 0, 0.55 * c.a))
	layer_.draw_string(font, p, t, al, w, s, c)

func _rr(r: Rect2, c: Color, rad := 7, b := 0, bc := Color.WHITE) -> void:
	layer_.draw_style_box(_sb(c, rad, b, bc), r)
var _sbc := {}
func _sb(c: Color, rad: int, b: int, bc: Color) -> StyleBoxFlat:
	var k := [c, rad, b, bc]
	if not _sbc.has(k): _sbc[k] = UI.box(c, rad, 0, b, bc)
	return _sbc[k]

func _draw_hud() -> void:
	if not on or Game.player == null: return
	var P: Player = Game.player
	var L := layer_
	var vs := L.size
	if editing: _draw_edit(); return
	if modal(): return
	# hotbar
	var pr := phone_rect()
	_rr(pr, Color(0.08, 0.09, 0.11, 0.62), 7, 1, Color(1, 1, 1, 0.2))
	L.draw_style_box(_sb(Color(0, 0, 0, 0), 4, 2, Color(1, 1, 1, 0.85)), Rect2(pr.get_center() - Vector2(8, 13), Vector2(16, 26)))
	L.draw_circle(pr.get_center() + Vector2(0, 9), 1.5, Color.WHITE)
	var nn: int = Game.S.orders.filter(func(o): return o.st == "new").size()
	if nn > 0:
		L.draw_circle(pr.position + Vector2(40, 5), 8, UI.RED); _txt(pr.position + Vector2(33, 10), str(nn), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 14)
	for i in Game.INV:
		var r := hotbar_rect(i)
		var s: bool = Game.S.sel == i
		_rr(r, Color(0.08, 0.09, 0.11, 0.62), 7, 2 if s else 1, Color(1, 1, 1, 0.95 if s else 0.18))
		Slot.draw_item(L, Game.S.inv[i], r, font)
	var hr := hotbar_rect(Game.INV - 1)
	var cx := hr.end.x + 10
	for q in [[Color(0.16, 0.32, 0.18, 0.75), UI.GREEN, Game.money(Game.S.cash), 0], [Color(0.13, 0.25, 0.4, 0.75), UI.BLUE, Game.money(Game.S.bank), 1]]:
		var r := Rect2(cx, hr.position.y, 78, 44)
		_rr(r, q[0], 7)
		if q[3] == 0:
			L.draw_rect(Rect2(cx + 26, r.position.y + 7, 26, 14), Color("8fe08a")); L.draw_circle(Vector2(cx + 39, r.position.y + 14), 4, Color("3f7a42"))
		else:
			L.draw_rect(Rect2(cx + 26, r.position.y + 6, 26, 16), Color("bfe0ff")); L.draw_rect(Rect2(cx + 26, r.position.y + 10, 26, 3), Color("2f5fa8"))
		_txt(Vector2(cx, r.end.y - 6), q[2], 13, q[1], HORIZONTAL_ALIGNMENT_CENTER, 78)
		cx += 82
	if Game.S.sel >= 0 and Game.held() != null:
		_txt(Vector2(vs.x * 0.5 - 200, hr.position.y - 20), Game.item_name(Game.held()), 13, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 400)
	# health + stamina: thin white bars
	var bw := 200.0
	var by := hr.position.y - 12
	if P.hp < 99.5: _bar(Rect2(vs.x * 0.5 - bw * 0.5, by, bw, 5), P.hp / 100.0, UI.RED if P.hp < 35 else Color.WHITE)
	if P.stamina < 0.98: _bar(Rect2(vs.x * 0.5 - bw * 0.5, by + 7, bw, 2), P.stamina, Color(1, 1, 1, 0.7))
	_minimap()
	_top()
	# crosshair
	var c := vs * 0.5
	if P.vehicle == null and not wheel:
		var gun: bool = P.weapon().k == "gun" and Game.held() != null
		if gun and P.ads < 0.5 or P.tp:
			var g := 7.0 + P.kick * 1.4 + Vector2(P.velocity.x, P.velocity.z).length()
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: L.draw_line(c + d * g, c + d * (g + 7), Color(1, 1, 1, 0.85), 2.0)
		if P.ads < 0.6: L.draw_circle(c, 2.0, Color(1, 1, 1, 0.8))
	if hm_t > 0.0:
		var hc := (UI.RED if hm_kill else (UI.GOLD if hm_head else Color.WHITE)) * Color(1, 1, 1, hm_t)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: L.draw_line(c + d * 7, c + d * (15 if hm_kill else 12), hc, 2.5)
	for d in dmg:
		var to: Vector3 = d[0] - P.global_position
		var a := wrapf(atan2(-to.x, -to.z) - P.yaw, -PI, PI)
		L.draw_arc(c, 92, -PI / 2 - a - 0.32, -PI / 2 - a + 0.32, 12, Color(1, 0.25, 0.2, d[1] * 0.8), 7.0)
	# world prompt
	if not cur.is_empty():
		var cam := get_viewport().get_camera_3d()
		var sp := cam.unproject_position(cur.p) if not cam.is_position_behind(cur.p) else c
		sp = sp.clamp(Vector2(190, 110), vs - Vector2(190, 150))
		var t: String = str(cur.label).trim_prefix("Hold: ")
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 22
		_rr(Rect2(sp.x - w * 0.5, sp.y - 15, w, 28), Color(0.05, 0.06, 0.08, 0.66), 8)
		L.draw_string(font, sp + Vector2(-w * 0.5, 5), t, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color.WHITE)
	if prog[1] >= 0.0:
		var r := Rect2(vs.x * 0.5 - 150, vs.y * 0.66, 300, 6)
		_txt(Vector2(r.position.x - 60, r.position.y - 10), prog[0], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 420)
		_bar(r, prog[1], Color.WHITE)
	if touch: _draw_touch()
	if wheel: _draw_wheel()
	if P.vehicle: _txt(Vector2(vs.x * 0.5 - 100, hr.position.y - 40), "%d mph" % int(absf(P.vehicle.spd) * 2.9), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 200)

func _bar(r: Rect2, v: float, c: Color) -> void:
	layer_.draw_rect(r, Color(1, 1, 1, 0.22))
	layer_.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)

func _top() -> void:
	var S: Dictionary = Game.S
	var x := safe.position.x + 134
	var y := safe.position.y + 20
	_txt(Vector2(x, y), "%s" % Game.clock_text(), 19)
	_txt(Vector2(x + 92, y), "Day %d" % S.day, 13, UI.DIM)
	_txt(Vector2(x, y + 19), Data.lv_name(S.lvl), 13, UI.GOLD)
	_bar(Rect2(x, y + 25, 130, 4), float(S.xp) / Data.xp_for(S.lvl), UI.GOLD)
	_txt(Vector2(x, y + 45), Data.district_at(Game.player.global_position).n if Game.player.global_position.y > -10.0 else "The Sewers", 12, UI.DIM)
	if S.trash > 0: _txt(Vector2(x + 92, y + 45), "Trash %d" % S.trash, 12, UI.GREEN)
	if S.quest < Data.QUESTS.size():
		var qh := font.get_multiline_string_size(Data.QUESTS[S.quest].t, HORIZONTAL_ALIGNMENT_LEFT, 240, 13, 3).y
		_rr(Rect2(safe.position.x + 2, safe.position.y + 128, 256, qh + 12), Color(0.05, 0.06, 0.08, 0.5), 8)
		layer_.draw_multiline_string(font, Vector2(safe.position.x + 4, safe.position.y + 146), "› " + Data.QUESTS[S.quest].t, HORIZONTAL_ALIGNMENT_LEFT, 250, 13, 3, Color(1, 1, 1, 0.82))
	var cx := layer_.size.x * 0.5
	var ty := safe.position.y + 16
	var pol: Police = Game.police
	if pol.wanted > 0:
		for i in 3:
			var c := Vector2(cx - 34 + i * 34, ty + 8)
			var pts := PackedVector2Array()
			for k in 10: pts.append(c + Vector2.from_angle(-PI / 2 + k * TAU / 10) * (13.0 if k % 2 == 0 else 5.6))
			var hot: bool = i < pol.wanted
			layer_.draw_colored_polygon(pts, (UI.RED if fmod(Time.get_ticks_msec() * 0.004, 2.0) < 1.0 else UI.BLUE) if hot else Color(1, 1, 1, 0.18))
		_txt(Vector2(cx - 100, ty + 36), "Lose them: %d" % maxi(0, int(9 + pol.wanted * 7 - pol.lost)), 12, UI.DIM, HORIZONTAL_ALIGNMENT_CENTER, 200)
	elif pol.meter > 0.02:
		var c := Vector2(cx, ty + 12)
		layer_.draw_arc(c, 17, 0, TAU, 28, Color(1, 1, 1, 0.25), 4.0)
		layer_.draw_arc(c, 17, -PI / 2, -PI / 2 + TAU * pol.meter, 28, UI.GOLD.lerp(UI.RED, pol.meter), 4.0)
		_txt(c + Vector2(-20, 8), "?", 23, UI.GOLD.lerp(UI.RED, pol.meter), HORIZONTAL_ALIGNMENT_CENTER, 40)
	if banner != "": _txt(Vector2(cx - 300, ty + 56), banner, 19, UI.RED if fmod(Time.get_ticks_msec() * 0.003, 2.0) < 1.0 else UI.BLUE, HORIZONTAL_ALIGNMENT_CENTER, 600)

func _minimap() -> void:
	var o := safe.position + Vector2(2, 4)
	var sz := 118.0
	var c := o + Vector2(sz, sz) * 0.5
	var P: Player = Game.player
	_rr(Rect2(o, Vector2(sz, sz)), Color(0.12, 0.14, 0.17, 0.72), 10, 1, Color(1, 1, 1, 0.3))
	var k := 0.72
	var pp := Vector2(P.global_position.x, P.global_position.z)
	var clip := Rect2(o + Vector2(2, 2), Vector2(sz - 4, sz - 4))
	for i in Data.COLS:
		for j in Data.ROWS:
			var b := Data.block_center(i, j)
			var r := Rect2(c + (Vector2(b.x, b.z) - pp - Vector2(30, 30)) * k, Vector2(60, 60) * k).intersection(clip)
			if r.size.x > 0 and r.size.y > 0: layer_.draw_rect(r, Data.district_at(b).col.darkened(0.35) * Color(1, 1, 1, 0.75))
	for m in map_marks():
		var q: Vector2 = c + (Vector2(m[0].x, m[0].z) - pp) * k
		if m.size() > 3 and m[3]: q = q.clamp(clip.position + Vector2(4, 4), clip.end - Vector2(4, 4))
		if clip.has_point(q): layer_.draw_circle(q, 4.2, Color(0, 0, 0, 0.6)); layer_.draw_circle(q, 3.2, m[1])
	for n in get_tree().get_nodes_in_group("npc"):
		if n.alive and (n.role in ["cop", "swat"] or n.angry or n.role in ["goon", "rival", "gremlin"]):
			var q := c + (Vector2(n.global_position.x, n.global_position.z) - pp) * k
			if clip.has_point(q): layer_.draw_circle(q, 2.6, UI.BLUE if n.role in ["cop", "swat"] else UI.RED)
	var d := Vector2(-sin(P.yaw), -cos(P.yaw))
	layer_.draw_colored_polygon(PackedVector2Array([c + d * 8, c - d * 5 + d.orthogonal() * 5, c - d * 5 - d.orthogonal() * 5]), Color.WHITE)

func map_marks() -> Array:
	## [pos, colour, name, important]
	var out: Array = []
	var W = Game.world
	for id in Data.SHOPS: out.append([Data.lot_center(Data.SHOPS[id].lot), Data.SHOPS[id].c.lightened(0.2), Data.SHOPS[id].n, false])
	for id in Data.PROPS: if Game.S.props[id].own or Game.S.lvl > 2 or id == "motel": out.append([W.props[id].c, Color.WHITE if Game.S.props[id].own else Color("8a8f98"), Data.PROPS[id].n, Game.S.quest == 0 and id == "motel"])
	for d in Game.S.drops: out.append([W.drop_pos(d.i), Color("7dffb0"), "Dead drop" if d.ready else "Dead drop (on the way)", d.ready])
	for o in Game.S.orders: if o.st == "ok": out.append([W.pop.meet_pos(o), UI.GOLD, "%s (%s)" % [o.c, Data.WINDOWS[o.w]], o.w == Game.window_now() and o.day == Game.S.day])
	for id in Game.S.dealers: if Game.S.dealers[id].own: out.append([W.pop.find(id).global_position if W.pop.find(id) else Vector3.ZERO, Color("c79bff"), Data.DEALERS[id].n, false])
	out.append([W.city.spots.casino, Color("ff5a7a"), "Lucky Duck Casino", false])
	if Game.count("sewer_key") > 0:
		for d in W.city.manholes: out.append([W.city.manholes[d], Color("a8935a"), "Manhole", false])
	if Game.count("spray") > 0:
		for i in W.city.tags.size(): if Game.S.tags.size() > i and Game.S.tags[i].by != "me": out.append([W.city.tags[i].p, Color("a05be0"), "Graffiti wall", false])
	if W.events.group_live(): out.append([W.events.group_pos(), Color("7dffb0"), Data.GROUPS[Game.S.group.g].n, true])
	for i in Game.S.cars.size(): out.append([Game.S.cars[i].pos, Color("6fe0ff"), Data.VEHICLES[Game.S.cars[i].id].n, false])
	if Game.S.has("way"): out.append([Game.S.way, Color("ff5ac8"), "Waypoint", true])
	return out

func _draw_touch() -> void:
	var L := layer_
	var op: float = Game.settings.opacity
	var P: Player = Game.player
	if P.vehicle == null:
		var act := fingers.values().any(func(f): return f.k == "move")
		var jc := joy_c if act else Vector2(safe.position.x + 118, safe.end.y - 118)
		L.draw_arc(jc, 58, 0, TAU, 40, Color(1, 1, 1, op * (0.75 if act else 0.4)), 2.0)
		if sprint: L.draw_arc(jc, 66, -PI * 0.75, -PI * 0.25, 16, Color(UI.GOLD, 0.9), 4.0)
		L.draw_circle(jc + joy_v * 58, 24, Color(1, 1, 1, op * (0.5 if act else 0.25)))
	for id in btns:
		if id == "interact" and cur.is_empty(): continue
		if id == "alt" and not cur.get("alt", Callable()).is_valid(): continue
		var isgun: bool = P.weapon().k == "gun" and Game.held() != null
		if id in ["ads", "reload"] and not isgun: continue
		var b: Dictionary = btns[id]
		var down: bool = pressed.has(id) or (id == "crouch" and P.crouch) or (id == "ads" and P.want_ads) or (id == "torch" and P.flash_on)
		var hot: bool = id == "interact"
		L.draw_circle(b.p, b.r, Color(1, 1, 1, 0.3 if down else (0.14 if hot else 0.07)) * Color(1, 1, 1, op / 0.55))
		L.draw_arc(b.p, b.r, 0, TAU, 40, Color(1, 1, 1, minf(1.0, op * (1.5 if hot else 1.2))), 2.0)
		if hot and hold_t >= 0.0: L.draw_arc(b.p, b.r + 5, -PI / 2, -PI / 2 + TAU * hold_t, 40, UI.GOLD, 5.0)
		glyph(L, id, b.p, b.r * 0.5, Color(1, 1, 1, minf(1.0, op * 1.7)))

func glyph(L: Control, id: String, p: Vector2, s: float, c: Color) -> void:
	var w := maxf(2.0, s * 0.13)
	match id:
		"fire", "fire2":
			L.draw_arc(p, s * 0.72, 0, TAU, 24, c, w)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: L.draw_line(p + d * s * 0.45, p + d * s, c, w)
		"ads": L.draw_arc(p, s * 0.85, 0, TAU, 24, c, w); L.draw_circle(p, s * 0.2, c)
		"jump": L.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.6, s * 0.1), p + Vector2(0, -s * 0.6), p + Vector2(s * 0.6, s * 0.1)]), c, w); L.draw_line(p + Vector2(-s * 0.6, s * 0.6), p + Vector2(s * 0.6, s * 0.6), c, w)
		"crouch": L.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.6, -s * 0.2), p + Vector2(0, s * 0.45), p + Vector2(s * 0.6, -s * 0.2)]), c, w)
		"reload": L.draw_arc(p, s * 0.65, -PI * 0.3, PI * 1.3, 20, c, w); L.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.1, -s * 0.85), p + Vector2(s * 0.75, -s * 0.55), p + Vector2(s * 0.2, -s * 0.2)]), c)
		"interact":
			L.draw_circle(p + Vector2(0, s * 0.3), s * 0.42, c)
			for k in 4: L.draw_line(p + Vector2(-s * 0.36 + k * s * 0.24, s * 0.1), p + Vector2(-s * 0.36 + k * s * 0.24, -s * (0.5 + 0.18 * float(k in [1, 2]))), c, s * 0.19)
			L.draw_line(p + Vector2(s * 0.3, s * 0.4), p + Vector2(s * 0.72, -s * 0.02), c, s * 0.19)
		"alt": for k in 3: L.draw_circle(p + Vector2((k - 1) * s * 0.55, 0), s * 0.17, c)
		"wheel": for k in 6: L.draw_circle(p + Vector2.from_angle(k * TAU / 6) * s * 0.65, s * 0.18, c)
		"ride":
			L.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.95, -s * 0.2), p + Vector2(-s * 0.6, s * 0.08), p + Vector2(s * 0.6, s * 0.08), p + Vector2(s * 0.95, -s * 0.2)]), c, w * 1.3)
			for x in [-0.45, 0.45]: L.draw_circle(p + Vector2(x * s, s * 0.36), s * 0.17, c)
		"view": L.draw_rect(Rect2(p - Vector2(s, s * 0.6), Vector2(s * 1.4, s * 1.2)), c, false, w); L.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.5, 0), p + Vector2(s, -s * 0.45), p + Vector2(s, s * 0.45)]), c)
		"torch": L.draw_circle(p - Vector2(0, s * 0.2), s * 0.5, c); L.draw_rect(Rect2(p + Vector2(-s * 0.25, s * 0.35), Vector2(s * 0.5, s * 0.45)), c)
		"pause": for x in [-0.4, 0.4]: L.draw_line(p + Vector2(x * s, -s * 0.7), p + Vector2(x * s, s * 0.7), c, w * 1.7)
		"gas": L.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.8), p + Vector2(s * 0.75, s * 0.5), p + Vector2(-s * 0.75, s * 0.5)]), c)
		"brake": L.draw_colored_polygon(PackedVector2Array([p + Vector2(0, s * 0.8), p + Vector2(s * 0.75, -s * 0.5), p + Vector2(-s * 0.75, -s * 0.5)]), c)
		"left": L.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.8, 0), p + Vector2(s * 0.45, -s * 0.7), p + Vector2(s * 0.45, s * 0.7)]), c)
		"right": L.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.8, 0), p + Vector2(-s * 0.45, -s * 0.7), p + Vector2(-s * 0.45, s * 0.7)]), c)
		"hand": L.draw_arc(p, s * 0.8, 0, TAU, 24, c, w); L.draw_string(font, p + Vector2(-s, s * 0.35), "P", HORIZONTAL_ALIGNMENT_CENTER, s * 2, int(s * 1.1), c)
		"horn": L.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.7, -s * 0.2), p + Vector2(0, -s * 0.2), p + Vector2(s * 0.6, -s * 0.7), p + Vector2(s * 0.6, s * 0.7), p + Vector2(0, s * 0.2), p + Vector2(-s * 0.7, s * 0.2)]), c)
		"exit": L.draw_rect(Rect2(p + Vector2(-s * 0.7, -s * 0.8), Vector2(s * 0.8, s * 1.6)), c, false, w); L.draw_line(p + Vector2(-s * 0.1, 0), p + Vector2(s * 0.9, 0), c, w); L.draw_polyline(PackedVector2Array([p + Vector2(s * 0.5, -s * 0.35), p + Vector2(s * 0.9, 0), p + Vector2(s * 0.5, s * 0.35)]), c, w)

func _wheel_c() -> Vector2: return layer_.size * 0.5

func _draw_wheel() -> void:
	var c := _wheel_c()
	layer_.draw_circle(c, 168, Color(0, 0, 0, 0.45))
	for i in Game.INV:
		var a := -PI / 2 + i * TAU / Game.INV
		var p := c + Vector2.from_angle(a) * 118
		layer_.draw_circle(p, 38, Color(1, 1, 1, 0.28 if i == wheel_i else 0.08))
		layer_.draw_arc(p, 38, 0, TAU, 30, Color(1, 1, 1, 0.9 if i == wheel_i else 0.3), 2.0)
		Slot.draw_item(layer_, Game.S.inv[i], Rect2(p - Vector2(26, 26), Vector2(52, 52)), font)
	if wheel_i >= 0: _txt(c + Vector2(-80, 5), Game.item_name(Game.S.inv[wheel_i]), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 160)

# ------------------------------------------------------------------ HUD customizer
func edit_hud() -> void:
	close_modal()
	editing = true
	get_tree().paused = true
	edit_sel = ""
	refresh_layout()

func _edit_input(e: InputEvent) -> void:
	var vs := layer_.size
	var set_ := _preset()
	if e is InputEventScreenTouch or (e is InputEventMouseButton and kb):
		if e.pressed:
			var y := 40.0
			for q in [["done", 0], ["reset", 1], ["-", 2], ["+", 3]]:
				if Rect2(vs.x * 0.5 - 210 + q[1] * 106, y, 100, 42).has_point(e.position):
					match q[0]:
						"done": editing = false; get_tree().paused = false; Game.save_settings(); release_all(); refresh_layout()
						"reset": Game.settings.hud.erase(set_); refresh_layout()
						_: if edit_sel != "": _store(edit_sel, btns[edit_sel].p, 0.9 if q[0] == "-" else 1.1)
					layer_.queue_redraw()
					return
			drag_btn = ""
			for id in btns: if btns[id].p.distance_to(e.position) < btns[id].r + 10: drag_btn = id; edit_sel = id
		else: drag_btn = ""
	elif (e is InputEventScreenDrag or (e is InputEventMouseMotion and kb)) and drag_btn != "": _store(drag_btn, e.position, 1.0)
	layer_.queue_redraw()

func _store(id: String, p: Vector2, k: float) -> void:
	var set_ := _preset()
	if not Game.settings.hud.has(set_): Game.settings.hud[set_] = {}
	var vs := layer_.size
	var old: Array = Game.settings.hud[set_].get(id, [0, 0, 1.0])
	Game.settings.hud[set_][id] = [p.x / vs.x, p.y / vs.y, clampf(old[2] * k, 0.5, 2.0)]
	refresh_layout()

func _draw_edit() -> void:
	var vs := layer_.size
	layer_.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
	_txt(Vector2(0, 28), "Drag buttons to move them. Tap one, then use - / + to resize.", 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var n := 0
	for t in ["Done", "Reset", "-", "+"]:
		_rr(Rect2(vs.x * 0.5 - 210 + n * 106, 40, 100, 42), Color(1, 1, 1, 0.18), 9)
		_txt(Vector2(vs.x * 0.5 - 210 + n * 106, 67), t, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100)
		n += 1
	for id in btns:
		var b: Dictionary = btns[id]
		layer_.draw_circle(b.p, b.r, Color(1, 1, 1, 0.12))
		layer_.draw_arc(b.p, b.r, 0, TAU, 40, UI.GOLD if id == edit_sel else Color.WHITE, 2.5)
		glyph(layer_, id, b.p, b.r * 0.5, Color.WHITE)
