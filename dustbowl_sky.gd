extends Node
# Dustbowl Divide's day: late afternoon, sunset, night, and back again. It
# owns the arena's sky, key light, ambient and fog while the map is up, and gives the sky back after.

const PERIOD := 1200.0
const LOOK_PERIOD := 420.0
# [seconds into the loop, look]. Between two stops the looks are blended.
const STOPS := [[0.0, 0], [55.0, 0], [125.0, 1], [185.0, 2], [310.0, 2], [365.0, 1], [420.0, 0]]
const LOOKS := [
	{"from": Vector3(-55, -124, 0), "sun": Color(1.0, 0.82, 0.60), "power": 1.05, "ambient": Color(0.49, 0.43, 0.40), "fill": 0.75,
		"fog": Color(0.55, 0.43, 0.34), "haze": 0.0025, "exposure": 0.90, "zenith": Color(0.19, 0.30, 0.46), "horizon": Color(0.76, 0.59, 0.42), "night": 0.0},
	{"from": Vector3(-4, -116, 0), "sun": Color(1.0, 0.33, 0.22), "power": 0.45, "ambient": Color(0.33, 0.22, 0.39), "fill": 0.66,
		"fog": Color(0.21, 0.09, 0.15), "haze": 0.0032, "exposure": 0.92, "zenith": Color(0.055, 0.045, 0.15), "horizon": Color(0.58, 0.15, 0.17), "night": 0.5},
	{"from": Vector3(-38, 40, 0), "sun": Color(0.50, 0.61, 1.0), "power": 0.42, "ambient": Color(0.19, 0.23, 0.43), "fill": 0.72,
		"fog": Color(0.035, 0.040, 0.090), "haze": 0.0026, "exposure": 1.0, "zenith": Color(0.006, 0.009, 0.028), "horizon": Color(0.055, 0.060, 0.14), "night": 1.0},
]
# The sky itself is horizon/sky.gdshader: this clock drives its day uniforms, horizon/profiles.gd the rest.
const SKY_SHADER := preload("res://horizon/sky.gdshader")

var clock := 0.0
@export_range(60.0, 7200.0, 1.0) var cycle_seconds := PERIOD
var frozen := false           # screenshots and tests hold one moment
var game: Node
var material := ShaderMaterial.new()
var before: Material
var wait := 0.0

func _ready() -> void:
	var at := get_parent()
	while at and not ("world_environment" in at):
		at = at.get_parent()
	game = at
	material.shader = SKY_SHADER

func look_at_time(seconds: float) -> Dictionary:
	var t := fposmod(seconds, maxf(cycle_seconds, 1.0)) * LOOK_PERIOD / maxf(cycle_seconds, 1.0)
	for i in STOPS.size() - 1:
		if t <= STOPS[i + 1][0]:
			var k := smoothstep(0.0, 1.0, (t - STOPS[i][0]) / (STOPS[i + 1][0] - STOPS[i][0]))
			var a: Dictionary = LOOKS[STOPS[i][1]]
			var b: Dictionary = LOOKS[STOPS[i + 1][1]]
			var out := {}
			for key in a:
				out[key] = lerp(a[key], b[key], k)
			# The key light turns from the setting sun to the moon as a direction, not as angles.
			var qa := Quaternion.from_euler(a["from"] * PI / 180.0)
			var qb := Quaternion.from_euler(b["from"] * PI / 180.0)
			out["turn"] = qa.slerp(qb, k)
			return out
	return LOOKS[0]

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.world_environment):
		return
	if not frozen:
		if game.mp.connected():
			clock = game.mp.match_clock
		else:
			clock += delta
	var look := look_at_time(clock)
	var environment: Environment = game.world_environment.environment
	var key: DirectionalLight3D = game.arena_key_light
	key.quaternion = look.get("turn", key.quaternion)
	key.light_color = look["sun"]
	key.light_energy = look["power"]
	environment.ambient_light_color = look["ambient"]
	environment.ambient_light_energy = look["fill"]
	environment.fog_light_color = look["fog"]
	environment.fog_density = look["haze"]
	environment.tonemap_exposure = look["exposure"]
	if environment.sky == null:
		return
	if environment.sky.sky_material != material:
		before = environment.sky.sky_material
		environment.sky.sky_material = material
		wait = 0.0
	wait -= delta
	if wait <= 0.0:
		# Changing a sky re-renders its radiance map, so not every frame.
		wait = 0.0 if frozen else 0.25
		for name in ["zenith", "horizon"]:
			var c: Color = look[name]
			material.set_shader_parameter(name, Vector3(c.r, c.g, c.b))
		var s: Color = look["sun"]
		material.set_shader_parameter("sun_colour", Vector3(s.r, s.g, s.b))
		material.set_shader_parameter("night", look["night"])

func _exit_tree() -> void:
	if game and is_instance_valid(game.world_environment):
		var environment: Environment = game.world_environment.environment
		if environment and environment.sky and environment.sky.sky_material == material and before:
			environment.sky.sky_material = before
