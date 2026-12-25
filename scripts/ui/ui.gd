class_name UI
extends RefCounted
## Shared look for menus: flat dark translucent cards, thin white lines, big touch targets.

const BG := Color(0.07, 0.08, 0.1, 0.88)
const CARD := Color(1, 1, 1, 0.07)
const GREEN := Color("7be07a")
const BLUE := Color("6fb7ff")
const GOLD := Color("ffcf5a")
const RED := Color("ff7a6a")
const DIM := Color(1, 1, 1, 0.6)
static var _theme: Theme

static func box(c: Color, r := 10, pad := 8, border := 0, bc := Color.WHITE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	s.set_border_width_all(border)
	s.border_color = bc
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Google Sans", "Roboto", "Open Sans", "Noto Sans", "sans-serif"])
	f.font_weight = 600
	t.default_font = f
	t.default_font_size = 15
	t.set_stylebox("normal", "Button", box(Color(1, 1, 1, 0.11), 9, 9))
	t.set_stylebox("hover", "Button", box(Color(1, 1, 1, 0.15), 9, 9))
	t.set_stylebox("pressed", "Button", box(Color(1, 1, 1, 0.3), 9, 9))
	t.set_stylebox("disabled", "Button", box(Color(1, 1, 1, 0.04), 9, 9))
	t.set_stylebox("focus", "Button", box(Color(1, 1, 1, 0.0), 9, 9, 1, Color(1, 1, 1, 0.5)))
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_stylebox("panel", "PanelContainer", box(BG, 16, 14))
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.45), 8, 8, 1, Color(1, 1, 1, 0.3)))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0.45), 8, 8, 1, Color(1, 1, 1, 0.8)))
	t.set_constant("separation", "VBoxContainer", 7)
	t.set_constant("separation", "HBoxContainer", 7)
	t.set_constant("h_separation", "GridContainer", 7)
	t.set_constant("v_separation", "GridContainer", 7)
	var g := box(Color(1, 1, 1, 0.35), 4, 0)
	t.set_stylebox("grabber", "VScrollBar", g)
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.05), 4, 2))
	_theme = t
	return t

static func lab(t: String, size := 15, c := Color.WHITE, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func btn(t: String, cb: Callable, c := Color.WHITE, mw := 0.0, on := true) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(mw, 40)
	b.disabled = not on
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", c)
	b.add_theme_color_override("font_pressed_color", c)
	b.pressed.connect(func():
		Sfx.play("tap", -6)
		Game.haptic(8, 0.35)
		cb.call())
	return b

static func row(kids: Array, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for k in kids: h.add_child(k)
	return h

static func col(kids: Array, sep := 7) -> VBoxContainer:
	var h := VBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in kids: h.add_child(k)
	return h

static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func card(kid: Control, c := CARD) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(c, 10, 8))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(kid)
	return p

static func scroll(kid: Control, sz: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = sz
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 12
	kid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(kid)
	return s

static func space() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func bar(v: float, c := Color.WHITE, h := 5.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.001
	p.value = v
	p.custom_minimum_size = Vector2(60, h)
	p.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.18), 2, 0))
	p.add_theme_stylebox_override("fill", box(c, 2, 0))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

static func fx_line(l: Array) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if l.is_empty(): f.add_child(lab("No effects", 12, DIM))
	for e in l: f.add_child(lab("• %s  " % Data.EFFECTS[e].n, 12, Data.EFFECTS[e].c.lightened(0.15)))
	return f
