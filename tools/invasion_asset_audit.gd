extends SceneTree
## Static and motion measurements for every candidate creature, as JSON.
##   godot_console --headless --path . --script res://tools/invasion_asset_audit.gd -- --out=Z:/path/audit.json [files...]
## Without file arguments it audits every entry in tools/invasion_manifest.json.

const Lib := preload("res://tools/invasion_lib.gd")

var _capture := Lib.Capture.new()


func _init() -> void:
	OS.add_logger(_capture)
	_run.call_deferred()


func _run() -> void:
	var out_path := ""
	var list: Array = []
	var files: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
		elif arg.begins_with("--list="):
			for line in FileAccess.get_file_as_string(arg.substr(7)).split("\n", false):
				files.append(line.strip_edges())
		else:
			files.append(arg)
	if files.is_empty():
		list = Lib.read_manifest()
	else:
		for f: String in files:
			list.append({"id": f, "path": f})
	var results: Array = []
	for entry: Dictionary in list:
		_capture.take()
		var r := await _audit(entry)
		r.messages = _capture.take()
		results.append(r)
		print("%-3s %-70s bones=%-3d clips=%-3d deform=%.3f %s" % [r.grade, r.id, r.get("bones", 0),
			r.get("clip_count", 0), r.get("best_deform", 0.0), "" if r.messages.is_empty() else "(%d msgs)" % r.messages.size()])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(results, " "))
		f.close()
		print("wrote ", out_path)
	quit(0 if not results.is_empty() else 1)


func _audit(entry: Dictionary) -> Dictionary:
	var path: String = entry.path
	var r := {"id": entry.get("id", path), "path": path, "grade": "E", "format": path.get_extension().to_lower()}
	var model := Lib.load_entry(entry)
	if model == null:
		return r
	root.add_child(model)
	await process_frame
	Lib.static_stats(model, r)
	Lib.motion_stats(model, entry, r)
	r.grade = Lib.grade(r)
	model.queue_free()
	await process_frame
	return r
