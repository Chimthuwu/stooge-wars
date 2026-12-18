extends Node
# Dustbowl Divide's day: late afternoon, sunset, night, and back again. It
# owns the arena's sky, key light, ambient and fog while the map is up, and gives the sky back after.

const PERIOD := 1200.0
const LOOK_PERIOD := 420.0
# [seconds into the loop, look]. Between two stops the looks are blended.
const STOPS := [[0.0, 0], [55.0, 0], [125.0, 1], [185.0, 2], [310.0, 2], [365.0, 1], [420.0, 0]]
const LOOKS := [
	{"from": Vector3(-14, -124, 0), "sun": Color(1.0, 0.55, 0.28), "power": 0.95, "ambient": Color(0.46, 0.33, 0.32), "fill": 0.62,
		"fog": Color(0.40, 0.22, 0.15), "haze": 0.0030, "exposure": 0.86, "zenith": Color(0.20, 0.17, 0.30), "horizon": Color(0.86, 0.40, 0.19), "night": 0.0},
	{"from": Vector3(-4, -116, 0), "sun": Color(1.0, 0.33, 0.22), "power": 0.45, "ambient": Color(0.33, 0.22, 0.39), "fill": 0.66,
		"fog": Color(0.21, 0.09, 0.15), "haze": 0.0032, "exposure": 0.92, "zenith": Color(0.055, 0.045, 0.15), "horizon": Color(0.58, 0.15, 0.17), "night": 0.5},
	{"from": Vector3(-38, 40, 0), "sun": Color(0.50, 0.61, 1.0), "power": 0.42, "ambient": Color(0.19, 0.23, 0.43), "fill": 0.72,
		"fog": Color(0.035, 0.040, 0.090), "haze": 0.0026, "exposure": 1.0, "zenith": Color(0.006, 0.009, 0.028), "horizon": Color(0.055, 0.060, 0.14), "night": 1.0},
]
const SKY_CODE := """
shader_type sky;
uniform vec3 zenith; uniform vec3 horizon; uniform vec3 sun_colour; uniform float night;
float hash(vec3 p) { p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(up, 0.5));
	col = mix(col, horizon * 0.35, clamp(-EYEDIR.y * 4.0, 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		float d = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += sun_colour * (pow(d, 7.0) * 0.30 * (1.0 - night * 0.75) + smoothstep(0.99935, 0.9997, d) * 2.2);
	}
	vec3 cell = floor(EYEDIR * 520.0);
	float star = step(0.9990, hash(cell)) * smoothstep(0.04, 0.25, EYEDIR.y) * smoothstep(0.55, 1.0, night);
	COLOR = col + vec3(0.75, 0.8, 1.0) * star * (0.35 + 0.65 * hash(cell + vec3(7.0)));
}
"""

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
	var shader := Shader.new()
	shader.code = SKY_CODE
	material.shader = shader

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
