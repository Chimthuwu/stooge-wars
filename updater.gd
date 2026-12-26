extends CanvasLayer
## The Windows game keeps itself up to date. At start it asks GitHub for the latest release; a newer
## one is downloaded beside the exe, checked against GitHub's SHA-256, and swapped in. In the menu it
## restarts at once; during a match it waits and swaps as the game closes.
##
## A release is tagged build-<number>-<sha> and its build carries the same number in version.txt
## (tools/release.sh does both). No version.txt, no updating: editor and test runs are left alone.
##
## The pack is inside the exe and Godot reopens it by path, so nothing may be loaded after the swap:
## it happens only immediately before quitting.

const API := "https://api.github.com/repos/Chimthuwu/stooge-wars/releases/latest"
const ASSET := "StoogeWars-windows.zip"
const PAGE := "https://stooge-wars.pages.dev"

var version := 0
var exe := ""
var _check: HTTPRequest
var _fetch: HTTPRequest
var _label: Label
var _digest := ""
var _ready_file := ""       # the new exe, unpacked and waiting

func _ready() -> void:
	layer = 100
	set_process(false)
	if not OS.has_feature("windows") or OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	exe = OS.get_executable_path()
	DirAccess.remove_absolute(exe + ".old")
	DirAccess.remove_absolute(exe + ".new")
	version = current_version()
	if version <= 0:
		return
	_stamp_version()
	_check = HTTPRequest.new()
	_check.timeout = 15.0
	add_child(_check)
	_check.request_completed.connect(_checked)
	_check.request(API, ["User-Agent: StoogeWars", "Accept: application/vnd.github+json"])

static func current_version() -> int:
	if not FileAccess.file_exists("res://version.txt"):
		return 0
	return FileAccess.get_file_as_string("res://version.txt").strip_edges().to_int()

static func number_of(tag: String) -> int:
	var parts := tag.split("-")
	return parts[1].to_int() if parts.size() == 3 and parts[0] == "build" and parts[1].is_valid_int() else 0

# The download to make, or nothing: only a higher number, with the right file and its digest.
static func pick(release: Variant, mine: int) -> Dictionary:
	if not release is Dictionary or number_of(str(release.get("tag_name", ""))) <= mine:
		return {}
	for asset in release.get("assets", []):
		if str(asset.get("name", "")) == ASSET and str(asset.get("digest", "")).begins_with("sha256:"):
			return {"url": str(asset.browser_download_url), "sha256": str(asset.digest).trim_prefix("sha256:")}
	return {}

# The game inside the zip, written to `to`.
static func unpack(zip: String, to: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return false
	var done := false
	for name in reader.get_files():
		if name.ends_with(".exe"):
			var file := FileAccess.open(to, FileAccess.WRITE)
			if file:
				done = file.store_buffer(reader.read_file(name))
				file.close()
			break
	reader.close()
	return done

# Windows lets a running exe be renamed, not overwritten. Puts the old one back if the new won't move.
static func swap(target: String, fresh: String) -> bool:
	DirAccess.remove_absolute(target + ".old")
	if DirAccess.rename_absolute(target, target + ".old") != OK:
		return false
	if DirAccess.rename_absolute(fresh, target) != OK:
		DirAccess.rename_absolute(target + ".old", target)
		return false
	return true

func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return   # offline or GitHub busy: just play
	var found := pick(JSON.parse_string(body.get_string_from_utf8()), version)
	if found.is_empty():
		return
	var probe := FileAccess.open(exe + ".new", FileAccess.WRITE)
	if probe == null:
		_say("UPDATE AVAILABLE  •  get it from %s" % PAGE)
		return
	probe.close()
	DirAccess.remove_absolute(exe + ".new")
	_digest = found.sha256
	_fetch = HTTPRequest.new()
	_fetch.use_threads = true
	_fetch.download_file = exe + ".zip"
	_fetch.download_chunk_size = 1 << 20
	add_child(_fetch)
	_fetch.request_completed.connect(_fetched)
	if _fetch.request(found.url, ["User-Agent: StoogeWars"]) == OK:
		set_process(true)

func _process(_delta: float) -> void:
	var total := _fetch.get_body_size()
	_say("DOWNLOADING UPDATE  %d%%" % (100 * _fetch.get_downloaded_bytes() / total) if total > 0 else "DOWNLOADING UPDATE")

func _fetched(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	set_process(false)
	var zip := exe + ".zip"
	var good := result == HTTPRequest.RESULT_SUCCESS and code == 200 and FileAccess.get_sha256(zip) == _digest \
		and unpack(zip, exe + ".new")
	DirAccess.remove_absolute(zip)
	if not good:
		_say("UPDATE FAILED  •  it will try again next time")
		return
	_ready_file = exe + ".new"
	if not _in_menu():
		_say("UPDATE READY  •  it installs when you close the game")
		return
	_say("UPDATED  •  RESTARTING")
	await get_tree().create_timer(1.5).timeout
	if _in_menu() and swap(exe, _ready_file):
		_ready_file = ""
		OS.create_process(exe, OS.get_cmdline_args())
		get_tree().quit()

func _in_menu() -> bool:
	var scene := get_tree().current_scene
	return scene != null and str(scene.get("game_state")) == "title"

# The build number, always to hand in the corner: the main menu is where a new player
# looks first, and support asks "which build?" wherever the trouble happened.
func _stamp_version() -> void:
	var tag := Label.new()
	tag.text = "BUILD %d" % version
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", Color(0.62, 0.6, 0.52, 0.85))
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 4)
	tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tag.offset_left = 14.0
	tag.offset_top = -30.0
	tag.offset_bottom = -8.0
	add_child(tag)

func _exit_tree() -> void:
	if _ready_file != "":
		swap(exe, _ready_file)

func _say(text: String) -> void:
	if _label == null:
		_label = Label.new()
		_label.add_theme_font_size_override("font_size", 22)
		_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.offset_top = -48
		_label.offset_bottom = -16
		add_child(_label)
	_label.text = text
