extends SceneTree

# The self-updater's decisions and its file swap, on throwaway files. No network.
const Updater := preload("res://updater.gd")

var passed := 0
var failed := 0

func _check(label: String, ok: bool) -> void:
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", label])
	if ok:
		passed += 1
	else:
		failed += 1

func _initialize() -> void:
	var release := {"tag_name": "build-200-abc1234", "assets": [{"name": "StoogeWars-windows.zip", "digest": "sha256:ff", "browser_download_url": "https://x/y.zip"}]}
	_check("a higher build number is taken", Updater.pick(release, 199).get("url") == "https://x/y.zip")
	_check("the same or an older one is not", Updater.pick(release, 200).is_empty() and Updater.pick(release, 201).is_empty())
	_check("an old-style tag is ignored", Updater.pick({"tag_name": "build-0013da8", "assets": release.assets}, 1).is_empty())
	_check("no digest, no download", Updater.pick({"tag_name": "build-300-a", "assets": [{"name": "StoogeWars-windows.zip", "browser_download_url": "u"}]}, 1).is_empty())
	var dir := ProjectSettings.globalize_path("user://update_check")
	DirAccess.make_dir_recursive_absolute(dir)
	var zip := ZIPPacker.new()
	zip.open(dir + "/u.zip")
	zip.start_file("StoogeWars/StoogeWars.exe")
	zip.write_file("new game".to_utf8_buffer())
	zip.close_file()
	zip.close()
	var exe := dir + "/Game.exe"
	var file := FileAccess.open(exe, FileAccess.WRITE)
	file.store_string("old game")
	file.close()
	_check("the zip unpacks", Updater.unpack(dir + "/u.zip", exe + ".new"))
	_check("the new game takes the old one's name", Updater.swap(exe, exe + ".new") and FileAccess.get_file_as_string(exe) == "new game" and FileAccess.get_file_as_string(exe + ".old") == "old game")
	_check("a missing download leaves the game alone", not Updater.swap(exe, exe + ".nothing") and FileAccess.get_file_as_string(exe) == "new game")
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + name)
	DirAccess.remove_absolute(dir)
	print("RESULT update_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
