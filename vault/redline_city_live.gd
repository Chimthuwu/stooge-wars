extends "res://vault/live.gd"
# What moves and glows in Redline City: the lamps' pools of light, the eye over the tachometer,
# the club's beams and the sounds. Cosmetic only; the weather sits on top of this.

var spinners: Array[Node3D] = []
var neon: ShaderMaterial      # every tube and lamp poured by the city kit
var weather

func setup():
	var builder = preload("res://arena_builder.gd")
	eye(Vector3(15, 56, 100), 14.0, Color("ff2f7d"))
	eye(Vector3(-180, 8.6, -309), 4.0, Color("9a5cff"))
	# The maps show only so many lamps at once, so the pools go where people stop.
	for p: Array in [[Vector3(-20, 6, 300), "ffb060"], [Vector3(150, 6, 0), "2fe6ff"], [Vector3(226, 4.6, 196), "c8ffb0"], [Vector3(-150, 6, 250), "ffd0f0"],
			[Vector3(19, 5, 252), "a8d8ff"], [Vector3(-382, 6, 114), "ff2f7d"], [Vector3(-180, 6, -312), "9a5cff"], [Vector3(372, 8, -150), "ffb52f"],
			[Vector3(232, 3.6, -20), "2fe6ff"], [Vector3(15, 8, 112), "ff2f7d"], [Vector3(-440, 5.5, 50), "ffd8a0"], [Vector3(-440, 5.5, 130), "a8d8ff"]]:
		light_pool(p[0], Color(p[1]), 26.0, 2.2)
	for i in 5:
		var rig := Node3D.new()
		rig.position = Vector3(-396.0 + (i % 2) * 22.0, 8.4, 70.0 + i * 22.0)
		var beam := StandardMaterial3D.new()
		beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam.albedo_color = Color(Color("ff4fa0") if i % 2 else Color("55e6ff"), 0.08)
		builder.add_detail_cylinder(rig, "Beam", Vector3(0, -3.6, 0), 0.08, 1.4, 7.2, beam)
		add_child(rig)
		spinners.append(rig)
	sound(Vector3(-382, 4, 114), [55, 0, 55, 110, 55, 0, 65, 130, 55, 0, 55, 165, 98, 0, 65, 0], 0.27, true, "Music")
	sound(Vector3(226, 4, 196), [660, 0, 0, 0, 880, 0, 0, 0], 0.8)
	sound(Vector3(372, 8, -150), [62, 0, 58, 0, 0, 0], 0.7)

func _process(delta):
	super(delta)
	if neon == null:
		var blocks = game.arena_root.find_child("Blocks", true, false)
		if blocks != null and blocks.has_meta("neon"):
			neon = blocks.get_meta("neon")
	if not is_instance_valid(weather):
		weather = game.arena_root.find_child("DistrictWeather", true, false)
	elif neon != null:
		neon.set_shader_parameter("level", lerpf(0.28, 1.0, weather.look.get("dark", 1.0)))
	var t: float = game.mp.match_clock
	for i in spinners.size():
		spinners[i].rotation = Vector3(sin(t * 0.9 + i * 1.6) * 0.5, 0, cos(t * 0.7 + i * 2.1) * 0.5)

static func grade() -> Dictionary:
	# Dusk over sodium and neon: indigo above, a warm band at the horizon, a thin haze.
	return {"sky": Color("141438"), "horizon": Color("b8506a"), "identity": 1.0, "ambient": Color("8c86b8"), "fog": Color("5a4470"), "fog_density": 0.0007, "exposure": 1.0, "ambient_mul": 0.62, "sky_mul": 0.9, "light_a": Color("ff9a78"), "light_energy": 0.85}
