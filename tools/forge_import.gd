extends Node
## Turns sculpted .raw files (tools/forge/*.py) into ArrayMesh resources with automatic LODs.
## godot --headless --path . res://tools/forge_import.tscn -- /tmp/forge
func _ready() -> void:
	var src: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(src):
		if not f.ends_with(".raw"): continue
		var b := FileAccess.get_file_as_bytes(src.path_join(f))
		var nv := b.decode_s32(0); var nf := b.decode_s32(4); var skin := b.decode_s32(8) == 1
		var o := 12
		var fl := func(n: int, at: int) -> PackedFloat32Array: return b.slice(at, at + n * 4).to_float32_array()
		var v3 := func(p: PackedFloat32Array) -> PackedVector3Array:
			var r := PackedVector3Array(); r.resize(p.size() / 3)
			for i in r.size(): r[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
			return r
		var a: Array = []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v3.call(fl.call(nv * 3, o)); o += nv * 12
		a[Mesh.ARRAY_NORMAL] = v3.call(fl.call(nv * 3, o)); o += nv * 12
		var u: PackedFloat32Array = fl.call(nv * 2, o); o += nv * 8
		var uv := PackedVector2Array(); uv.resize(nv)
		for i in nv: uv[i] = Vector2(u[i * 2], u[i * 2 + 1])
		a[Mesh.ARRAY_TEX_UV] = uv
		var w: PackedFloat32Array = fl.call(nv * 4, o); o += nv * 16
		var flags := 0
		if skin:
			a[Mesh.ARRAY_CUSTOM0] = w
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		a[Mesh.ARRAY_INDEX] = b.slice(o, o + nf * 12).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "s", flags)
		im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		var out := "res://assets/models/%s.res" % f.get_basename()
		ResourceSaver.save(m, out, ResourceSaver.FLAG_COMPRESS)
		var l := []
		for i in im.get_surface_lod_count(0): l.append(im.get_surface_lod_indices(0, i).size() / 3)
		print(f, "  ", nf, " tris, LODs ", l)
	get_tree().quit()
