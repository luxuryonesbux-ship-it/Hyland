class_name Slot
extends Button
## Inventory square with icon, stack count and a quality dot.

var item = null
var price := ""

static func make(it, cb: Callable, sz := 52.0, on := false) -> Slot:
	var s := Slot.new()
	s.item = it
	s.custom_minimum_size = Vector2(sz, sz)
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_stylebox_override("normal", UI.box(Color(0.1, 0.11, 0.13, 0.75), 7, 2, 2 if on else 1, Color(1, 1, 1, 0.95 if on else 0.22)))
	s.add_theme_stylebox_override("hover", UI.box(Color(0.2, 0.21, 0.24, 0.8), 7, 2, 1, Color(1, 1, 1, 0.5)))
	s.pressed.connect(func(): Sfx.play("tap", -6); Game.haptic(8, 0.35); cb.call())
	return s

func _ready() -> void:
	if IconBaker.me: IconBaker.me.baked.connect(queue_redraw)

func _draw() -> void:
	draw_item(self, item, Rect2(Vector2.ZERO, size), get_theme_default_font())

static func draw_item(ci: CanvasItem, it, r: Rect2, f: Font) -> void:
	if it == null: return
	var t := IconBaker.tex(it)
	var p := r.size.x * 0.08
	if t: ci.draw_texture_rect(t, Rect2(r.position + Vector2(p, p * 0.6), r.size - Vector2(p, p) * 2), false)
	var fs := int(r.size.x * 0.24)
	if int(it.n) > 1 or it.id == "prod": ci.draw_string_outline(f, r.position + Vector2(0, r.size.y - 4), "%dx" % it.n, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4, fs, 4, Color(0, 0, 0, 0.7)); ci.draw_string(f, r.position + Vector2(0, r.size.y - 4), "%dx" % it.n, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4, fs, UI.GOLD)
	if it.has("ammo"): ci.draw_string(f, r.position + Vector2(0, r.size.y - 4), "%d" % it.ammo, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 4, fs, Color.WHITE)
	if it.id == "prod":
		var c := r.position + Vector2(r.size.x * 0.17, r.size.y * 0.17)
		var s := r.size.x * 0.095
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), Data.QCOL[it.q])
