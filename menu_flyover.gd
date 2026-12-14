extends Node
# The picture behind the main menu: the real City to Moon, seen from the air in heavy rain.
#
# The city is the open world's own (sky/city_world.gd), built behind the menu. A camera of its own drifts
# round a closed loop over the dense core at a fixed isometric heading, so it never jumps; the player is
# parked under it so the world streams the same chunks it would for them. Over the top, and nothing else
# in the world touched: heavy rain in two layers, a storm grade on the air, and lightning now and then.
# The weather overrides run late in the frame so they win over the biome blend, and stop with the menu.
#
# What this is not: the city's own materials are not made wet. The wet look is the rain, the dark storm air,
# the fog and the lightning, not reflections in puddles.

const LOOP := 900.0         # seconds for one full circuit
const RADIUS := Vector2(150.0, 105.0)
const PITCH := -37.0
const YAW := -48.0
const DISTANCE := 520.0
const LIFT := -70.0          # the loop's height relative to the home roof

var game
var camera: Camera3D
var focus: Node3D
var rain_near: GPUParticles3D
var rain_far: GPUParticles3D
var active := false
var clock := 0.0
var next_flash := 5.0
var strike_left := 0.0
var flash := 0.0

func _init() -> void:
	process_priority = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func setup(owner_game) -> void:
	game = owner_game
	focus = Node3D.new()
	add_child(focus)
	camera = Camera3D.new()
	camera.fov = 32.0
	camera.near = 20.0
	camera.far = 6000.0
	focus.add_child(camera)
	rain_near = _rain(3600, 0.12, 4.6, 80.0, Color(0.82, 0.88, 1.0, 0.5), 1.5)
	rain_far = _rain(4200, 0.08, 3.0, 60.0, Color(0.62, 0.7, 0.88, 0.26), 2.2)
	rain_near.emitting = false
	rain_far.emitting = false

func _rain(amount: int, width: float, length: float, speed: float, colour: Color, life: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.preprocess = life
	particles.visibility_aabb = AABB(Vector3(-420, -300, -420), Vector3(840, 420, 840))
	particles.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.particle_flag_align_y = true
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(330, 6, 330)
	process.direction = Vector3(-0.1, -1, -0.05)     # the wind leans it over
	process.spread = 2.5
	process.initial_velocity_min = speed * 0.9
	process.initial_velocity_max = speed * 1.1
	process.gravity = Vector3(-5, -30, -2)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_scale = 6.0
	particles.process_material = process
	var streak := BoxMesh.new()
	streak.size = Vector3(width, length, width)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = colour
	streak.material = material
	particles.draw_pass_1 = streak
	particles.position = Vector3(0, 150, 0)
	focus.add_child(particles)
	return particles

# Shown while the menu is over the city: true takes the view, false gives it back.
func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	rain_near.emitting = on
	rain_far.emitting = on
	if on:
		camera.make_current()
	elif is_instance_valid(game.camera):
		game.camera.make_current()

# Where the camera's focus is at a given point of the loop.
func spot(t: float) -> Vector3:
	var home: Vector3 = game.sky_world.home
	var a := TAU * t / LOOP
	return home + Vector3(cos(a) * RADIUS.x, LIFT + 14.0 * sin(a * 2.0), sin(a) * RADIUS.y)

func _process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(game.sky_world) or game.arena_choice != game.CITY:
		return
	clock += delta
	var at := spot(clock)
	focus.global_position = at
	var basis := Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0))
	camera.transform = Transform3D(basis, basis * Vector3(0, 0, DISTANCE))
	# The world streams round the player, so the player stays under the camera's focus, still.
	if is_instance_valid(game.player):
		game.player.global_position = at
		game.player.velocity = Vector3.ZERO
	_weather(delta)

func _weather(delta: float) -> void:
	var environment: Environment = game.world_environment.environment
	next_flash -= delta
	if next_flash <= 0.0:
		strike_left = 0.8
		next_flash = 9.0 + fmod(clock * 7.31, 8.0)
	strike_left = maxf(0.0, strike_left - delta)
	flash = 0.0
	if strike_left > 0.0:
		var u := 1.0 - strike_left / 0.8
		flash = maxf(maxf(0.0, 1.0 - absf(u - 0.05) * 16.0), maxf(0.0, 0.7 - absf(u - 0.24) * 6.0)) * 0.7 + 0.3 * maxf(0.0, 1.0 - u)
	# Storm air: low, cold, close.
	environment.fog_enabled = true
	environment.fog_light_color = environment.fog_light_color.lerp(Color(0.07, 0.09, 0.13), minf(1.0, delta * 2.0))
	environment.fog_density = lerpf(environment.fog_density, 0.0022, minf(1.0, delta * 2.0))
	environment.ambient_light_energy = 0.8 + flash * 1.6
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color(0.34, 0.4, 0.55), minf(1.0, delta * 2.0))
	var key: DirectionalLight3D = game.arena_key_light
	key.light_color = key.light_color.lerp(Color(0.55, 0.66, 0.95), minf(1.0, delta * 2.0))
	key.light_energy = 0.5 + flash * 2.4
