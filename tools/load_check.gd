extends SceneTree

# Every game script must load. tools/release.sh runs this first: friends update automatically, so a
# script that doesn't parse must never be published.
func _initialize() -> void:
	var passed := 0
	var failed := 0
	for dir in ["res://", "res://sky/"]:
		for name in DirAccess.get_files_at(dir):
			if not name.ends_with(".gd"):
				continue
			var script = load(dir + name)
			if script is GDScript and script.can_instantiate():
				passed += 1
			else:
				failed += 1
				print("CHECK FAIL %s does not load" % (dir + name))
	print("RESULT load_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
