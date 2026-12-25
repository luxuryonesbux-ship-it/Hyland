extends Node3D
## Model review: godot --path . res://tools/viewer.tscn -- --out=/tmp/view/x.png --kind=char man_tee cop ...
func _ready() -> void:
	var names: Array = []; var out := ""; var kind := "char"; var cams := "full"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--kind="): kind = a.trim_prefix("--kind=")
		elif a.begins_with("--cam="): cams = a.trim_prefix("--cam=")
		elif not a.begins_with("--"): names.append(a)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("8fa6b5"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("b8c4d0"); e.ambient_light_energy = 0.56; e.tonemap_exposure = 0.92; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.75, 0.6 + PI, 0); s.light_energy = 0.78; s.light_color = Color("fff0d8"); s.shadow_enabled = true; add_child(s)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 30
	var i := 0
	for n in names:
		var x := (i - (names.size() - 1) * 0.5)
		if kind == "char":
			var r := CharRig.new(); add_child(r); r.setup(CharRig.rand_look(i * 7 + 3, n)); r.position.x = x * (0.95 if cams != "near" else 0.52); r.rotation.y = PI + 0.25
			r.pose = "aim" if cams == "aim" else "idle"; r.animate(0.3, 0.0 if cams != "walk" else 2.0); r.animate(0.3, 0.0 if cams != "walk" else 2.0); r.body.lod_bias = 4.0
			if cams == "bind": r.bind()
		else:
			var m := MeshInstance3D.new(); m.mesh = Models.get_model(n); add_child(m); m.position.x = x * 0.3
		i += 1
	var w := names.size()
	match cams:
		"face": cam.position = Vector3(0, 1.66, 1.5 + 1.6 * w * 0.62); cam.look_at(Vector3(0, 1.66, 0)); cam.fov = 20 if w > 1 else 14
		"near": cam.position = Vector3(0, 1.70, 0.62 + 0.30 * w); cam.look_at(Vector3(0, 1.66, 0)); cam.fov = 34
		"hand": cam.position = Vector3(-0.9, 1.0, 1.2); cam.look_at(Vector3(-0.24, 0.80, 0.03)); cam.fov = 13
		_: cam.position = Vector3(0, 1.05, 1.2 + w * 0.62); cam.look_at(Vector3(0, 0.95, 0))
	for k in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out); get_tree().quit()
