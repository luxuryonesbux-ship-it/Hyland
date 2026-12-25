extends Node
## CI gate: every script, shader and scene must load with autoloads present.
## Run: godot --headless --path . res://tools/validate.tscn
func _ready() -> void:
	var bad := 0
	for f in _walk("res://"):
		if f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".gdshader"):
			var r = load(f)
			if r == null or (r is GDScript and not r.can_instantiate()):
				printerr("INVALID: ", f)
				bad += 1
	print("Validation finished, %d problem(s)" % bad)
	get_tree().quit(1 if bad > 0 else 0)

func _walk(d: String) -> Array:
	var o: Array = []
	for x in DirAccess.get_directories_at(d): if not x.begins_with("."): o.append_array(_walk(d.path_join(x)))
	for x in DirAccess.get_files_at(d): o.append(d.path_join(x))
	return o
