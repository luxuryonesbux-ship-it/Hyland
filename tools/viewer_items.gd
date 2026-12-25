extends Node3D
## Contact sheet of props: -- --out=x.png [--cols=4] name[:rrggbb] ...
func _ready() -> void:
	var names: Array = []; var out := ""; var cols := 4; var side := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--cols="): cols = int(a.trim_prefix("--cols="))
		elif a == "--side": side = true
		elif not a.begins_with("--"): names.append(a)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("7f8f99"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("c4ccd6"); e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure = 0.95
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.8, 0.5, 0); s.light_energy = 0.85; s.light_color = Color("fff0d8"); add_child(s)
	var cam := Camera3D.new(); add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rows := int(ceil(names.size() / float(cols))); var i := 0
	for q in names:
		var p: PackedStringArray = q.split(":")
		var t: Array = []
		for k in range(1, p.size()): t.append(Color(p[k]))
		var m := MeshInstance3D.new(); m.mesh = Models.get_model(p[0], t); m.lod_bias = 8.0
		var b := m.mesh.get_aabb(); var h := Node3D.new(); add_child(h); h.add_child(m); m.position = -b.get_center()
		var sz := b.size.length(); h.scale = Vector3.ONE * (0.92 / sz)
		h.rotation = Vector3(0.12, PI * 0.5 + 0.22, 0) if side else Vector3(0.42, 0.55, 0)
		h.position = Vector3(i % cols - (cols - 1) * 0.5, -(i / cols) * 0.72 + (rows - 1) * 0.36, 0); i += 1
	cam.position.z = 5; cam.size = rows * 0.74; cam.keep_aspect = Camera3D.KEEP_HEIGHT
	for k in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out); get_tree().quit()
