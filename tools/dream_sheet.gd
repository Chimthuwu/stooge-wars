extends SceneTree
# A contact sheet of every baked piece (dream/chunks). Needs a window: --screen 1.
#   godot --screen 1 --resolution 480x300 --path . --script res://tools/dream_sheet.gd -- <out folder>
const Cuts := preload("res://dream/cuts.gd")
var at := -1
var wait := 0
var shown: Node3D
var camera: Camera3D
var sheet: Image
func _initialize() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.32, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	root.add_child(sun)
	camera = Camera3D.new()
	camera.far = 1000.0
	root.add_child(camera)
	sheet = Image.create(6 * 480, ceili(Cuts.LIST.size() / 6.0) * 300, false, Image.FORMAT_RGB8)
func _process(_d: float) -> bool:
	wait += 1
	if wait < 4: return false
	wait = 0
	if at >= 0:
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(480, 300)
		sheet.blit_rect(image, Rect2i(0, 0, 480, 300), Vector2i((at % 6) * 480, (at / 6) * 300))
		if shown: shown.free()
	at += 1
	if at >= Cuts.LIST.size():
		sheet.save_jpg(OS.get_cmdline_user_args()[0] + "/chunks.jpg", 0.85)
		return true
	var path: String = "res://dream/chunks/%s.scn" % Cuts.LIST[at].name
	shown = load(path).instantiate() if ResourceLoader.exists(path) else Node3D.new()
	root.add_child(shown)
	var h: float = Cuts.LIST[at].half
	camera.look_at_from_position(Vector3(h * 1.7, h * 1.5, h * 1.9), Vector3(0, 2, 0))
	return false
