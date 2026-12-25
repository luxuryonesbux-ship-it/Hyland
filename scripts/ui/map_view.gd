class_name MapView
extends Control
## Full map for the phone. Tap anywhere to set a waypoint.

var hud: HUD

func _k() -> float: return minf(size.x / (Data.HX * 2 + 40), size.y / (Data.HZ * 2 + 40))
func _to(p: Vector3) -> Vector2: return size * 0.5 + Vector2(p.x, p.z) * _k()

func _process(_d: float) -> void: if Engine.get_process_frames() % 15 == 0: queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var q: Vector2 = (e.position - size * 0.5) / _k()
		Game.S.way = Vector3(q.x, 0, q.y)
		Sfx.play("tap"); Game.haptic(10, 0.4)
		queue_redraw()

func _draw() -> void:
	var f := get_theme_default_font()
	var k := _k()
	draw_style_box(UI.box(Color("26323a"), 10, 0), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(_to(Vector3(-Data.HX - 5, 0, -Data.HZ - 5)), Vector2(Data.HX * 2 + 10, Data.HZ * 2 + 10) * k), Color("4a4f58"))
	for i in Data.COLS:
		for j in Data.ROWS:
			var c := Data.block_center(i, j)
			var d := Data.district_at(c)
			var open_: bool = Game.S.lvl >= d.lvl
			draw_rect(Rect2(_to(c - Vector3(31, 0, 31)), Vector2(62, 62) * k), d.col.darkened(0.45 if open_ else 0.75))
	for d in Data.DISTRICTS:
		var c := Vector3(-Data.HX + (d.c + 0.5) * Data.D * Data.S, 0, -Data.HZ + (d.r + 0.5) * Data.D * Data.S)
		var lock: bool = Game.S.lvl < d.lvl
		draw_string(f, _to(c) + Vector2(-90, 0), d.n.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 180, 15, Color(1, 1, 1, 0.55))
		if not lock and Game.events.active(d.id): draw_string(f, _to(c) + Vector2(-90, 16), "Marmaduke %d%%" % int(ceil(Game.S.inf[d.id] * 100)), HORIZONTAL_ALIGNMENT_CENTER, 180, 11, Color("d8a8ff"))
		if lock: draw_string(f, _to(c) + Vector2(-90, 16), "needs " + Data.lv_name(d.lvl), HORIZONTAL_ALIGNMENT_CENTER, 180, 11, Color(1, 0.6, 0.5, 0.8))
	var used: Array = []
	for m in hud.map_marks():
		var p := _to(m[0])
		draw_circle(p, 5.5, Color(0, 0, 0, 0.7)); draw_circle(p, 4.2, m[1])
		var w := f.get_string_size(m[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 4
		for dy in [16.0, -8.0, 27.0, -19.0]:   # first free spot around the dot
			var r := Rect2(p.x - w * 0.5, p.y + dy - 9, w, 11)
			if used.any(func(u): return u.intersects(r)): continue
			used.append(r)
			draw_string_outline(f, r.position + Vector2(0, 9), m[2], HORIZONTAL_ALIGNMENT_CENTER, w, 10, 3, Color(0, 0, 0, 0.75))
			draw_string(f, r.position + Vector2(0, 9), m[2], HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(1, 1, 1, 0.9))
			break
	for n in get_tree().get_nodes_in_group("npc"): if n.role == "cop" and n.alive: draw_circle(_to(n.global_position), 2.6, UI.BLUE)
	var P: Player = Game.player
	var q := _to(P.global_position)
	var d := Vector2(-sin(P.yaw), -cos(P.yaw))
	draw_colored_polygon(PackedVector2Array([q + d * 11, q - d * 7 + d.orthogonal() * 7, q - d * 7 - d.orthogonal() * 7]), Color.WHITE)
