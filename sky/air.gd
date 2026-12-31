extends RefCounted
const Horizon := preload("res://horizon/horizon.gd")
const Surfaces := preload("res://surface/surface.gd")
# The air over the sky worlds: a brooding dusk with cloud above and below, which thins
# into black space and stars only when you climb. Arenas get their own settings back.

const SKY_CODE := """
shader_type sky;

uniform vec3 zenith;
uniform vec3 band;
uniform vec3 haze;
uniform vec3 cloud;
uniform vec3 ribbon;
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float space = 0.0;
uniform float open_sky = 0.0;
uniform float forest = 0.0;
uniform float wild = 0.0;  // sky/journey.gd: how much of the strange shows
uniform vec3 trip_a = vec3(0.4, 0.05, 0.3);
uniform vec3 trip_b = vec3(0.4, 0.18, 0.02);
uniform float event_kind = 0.0;
uniform float event_amount = 0.0;
uniform float event_time = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float speck(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.03 + 7.0) * 0.27 + noise(p * 4.1 + 19.0) * 0.15 + noise(p * 8.3) * 0.08;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	float around = atan(d.x, d.z);
	vec3 color = mix(haze, zenith, smoothstep(0.0, 0.5, up));
	// The last of the light, stronger on one side of the compass than the other.
	float side = 0.6 + 0.4 * sin(around + 2.2) + 0.15 * sin(around * 3.0);
	color += band * exp(-abs(up - 0.035) * 10.0) * side;
	if (up > 0.0) {
		vec2 p = d.xz / (up + 0.16);
		float n = fbm(p * vec2(0.9, 1.6) + vec2(TIME * 0.008, 0.0));
		float cover = smoothstep(0.46, 0.72, n) * smoothstep(0.005, 0.07, up) * (1.0 - smoothstep(0.4, 0.85, up));
		vec3 lit = cloud + band * 0.9 * exp(-up * 7.0) * side;
		// Dark bellies with a bright lip.
		float lip = 1.0 - smoothstep(0.0, 0.09, abs(n - 0.52));
		color = mix(color, lit, cover * 0.85) + band * lip * cover * 0.5;
		// Slow ribbons of wrong-coloured light.
		float wave = sin(p.x * 2.3 + fbm(p * 0.8 + TIME * 0.025) * 8.0);
		color += ribbon * 0.6 * wild * wild * (1.0 - forest) * pow(max(wave, 0.0), 14.0) * smoothstep(0.1, 0.35, up) * (1.0 - smoothstep(0.6, 0.95, up)) * (1.0 - cover);
	} else {
		// A sea of cloud far below.
		vec2 p = d.xz / (0.12 - up);
		float n = fbm(p * 1.4 + vec2(TIME * 0.006, 3.0));
		vec3 sea = mix(haze * 0.3, haze * 1.25 + band * 0.12, smoothstep(0.35, 0.75, n));
		color = mix(color, sea, smoothstep(0.0, 0.12, -up));
	}
	// The forest's own sky, low down: thick mist, and ranks of treetops all round.
	float low = forest * (1.0 - open_sky);
	if (low > 0.001) {
		vec2 ring = vec2(sin(around), cos(around));
		color = mix(color, haze * 1.5, low * exp(-abs(up) * 5.0) * 0.7);
		for (int i = 0; i < 3; i++) {
			float depth = float(i);
			float ridge = 0.2 - depth * 0.07 + (noise(ring * (9.0 + depth * 5.0) + depth * 17.0) - 0.5) * 0.14
				+ (noise(ring * (38.0 + depth * 11.0)) - 0.5) * 0.045;
			float inside = (1.0 - smoothstep(ridge - 0.004, ridge + 0.004, up)) * smoothstep(-0.25, -0.02, up);
			color = mix(color, haze * (1.05 - depth * 0.34), inside * low);
		}
	}
	// Climbing out into open air: clear, and lighter along the horizon.
	if (open_sky > 0.001) {
		vec3 clear = mix(vec3(0.2, 0.17, 0.17), vec3(0.055, 0.058, 0.07), smoothstep(-0.05, 0.6, up));
		color = mix(color, clear + band * 0.2 * exp(-abs(up) * 8.0), open_sky * 0.75 * smoothstep(-0.2, 0.05, up));
	}
	if (space > 0.001) {
		float high = space * smoothstep(-0.12, 0.3, up);
		vec3 cell = floor(d * 220.0);
		float star = step(0.9965, speck(cell));
		vec3 black = vec3(0.004, 0.002, 0.008) + ribbon * 0.1 * smoothstep(0.55, 0.85, fbm(d.xz * 2.5 + d.y));
		color = mix(color, black + vec3(0.75) * star, high);
	}
	// A wound in the sky: spiral arms turning round a dark pupil that breathes.
	vec3 wound = normalize(vec3(-0.6, 0.55, -0.55));
	vec3 across = normalize(cross(wound, vec3(0.0, 1.0, 0.0)));
	float r = acos(clamp(dot(d, wound), -1.0, 1.0));
	float turn = atan(dot(d, cross(wound, across)), dot(d, across));
	float breath = 1.0 + 0.18 * sin(TIME * 0.6);
	float arms = sin(turn * 5.0 + r * 15.0 / breath - TIME * 0.9 + sin(r * 7.0 + TIME * 0.3) * 1.5);
	color += mix(trip_a, trip_b, 0.5 + 0.5 * sin(r * 9.0 - TIME * 0.8)) * smoothstep(0.25, 0.95, arms) * exp(-r * 1.7) * (0.12 + 0.88 * wild);
	color *= 0.15 + 0.85 * smoothstep(0.07, 0.12, r / breath);
	color += trip_b * exp(-abs(r / breath - 0.12) * 60.0) * (0.25 + 0.75 * wild);
	// Rings crawling round the whole sky.
	float ring = sin(up * 24.0 + sin(around * 3.0 + TIME * 0.2) * 2.5 + sin(around * 7.0 - TIME * 0.33) - TIME * 0.6);
	color += mix(trip_a, trip_b, 0.5 + 0.5 * sin(around * 2.0 + TIME * 0.17)) * pow(max(ring, 0.0), 12.0) * 0.4 * wild * wild * smoothstep(-0.1, 0.2, up);
	// Now and then something happens up there (sky/wonder.gd keeps the time).
	if (event_amount > 0.001) {
		int what = int(event_kind + 0.5);
		float t = event_time;
		if (what == 0) {  // an eye as wide as a quarter of the sky
			vec3 gaze = normalize(vec3(0.55, 0.42, -0.72));
			vec3 east = normalize(cross(gaze, vec3(0.0, 1.0, 0.0)));
			vec3 north = cross(east, gaze);
			vec2 p = vec2(dot(d, east), dot(d, north)) / 0.42;
			if (dot(d, gaze) > 0.0 && abs(p.x) < 1.2) {
				float open = smoothstep(1.0, 5.0, t) * (1.0 - 0.9 * exp(-pow((t - 9.0) * 5.0, 2.0)));
				float lid = max(0.0, 1.0 - p.x * p.x) * 0.52 * open;
				float inside = 1.0 - smoothstep(lid - 0.012, lid, abs(p.y));
				vec2 q = p - vec2(sin(t * 0.9) * 0.2, sin(t * 1.4) * 0.05);
				float r = length(q);
				float fibre = 0.6 + 0.4 * sin(atan(q.y, q.x) * 34.0 + noise(q * 11.0) * 6.0);
				vec3 ball = vec3(0.34, 0.3, 0.2) * (1.0 - 0.6 * abs(p.x));
				ball = mix(ball, mix(trip_a, vec3(0.45, 0.4, 0.12), r * 2.2) * fibre * 1.2, 1.0 - smoothstep(0.36, 0.38, r));
				ball = mix(ball, vec3(0.0), 1.0 - smoothstep(0.1, 0.12, length(q * vec2(2.6, 0.8))));
				color = mix(color, ball, inside * event_amount);
				color += vec3(0.4, 0.04, 0.03) * exp(-abs(abs(p.y) - lid) * 38.0) * step(abs(p.x), 1.0) * event_amount;
			}
		} else if (what == 1) {  // streaks of falling light
			vec2 p = vec2(around * 26.0 + up * 22.0, up * 9.0 + t * 2.6);
			vec2 c = floor(p);
			vec2 f = fract(p);
			float born = step(0.86, hash(c));
			float streak = born * exp(-abs(f.x - 0.5) * 14.0) * smoothstep(1.0, 0.1, f.y) * smoothstep(0.0, 0.1, f.y);
			vec3 hue = mix(vec3(0.4, 1.0, 0.15), vec3(1.0, 0.15, 0.7), hash(c + 7.0));
			color += hue * streak * 1.5 * event_amount * smoothstep(0.02, 0.2, up);
		} else if (what == 2) {  // a flower of colour opening overhead
			float rr = length(d.xz) / (up + 0.55);
			float petals = abs(sin(around * 6.0 + t * 0.3 + sin(rr * 5.0 - t) * 0.8));
			float rings = 0.5 + 0.5 * sin(rr * 17.0 - t * 2.4 + petals * 3.0);
			vec3 hue = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + rr * 5.0 - t * 0.8);
			float grown = 1.0 - smoothstep(t * 0.28, t * 0.28 + 0.35, rr);
			color += hue * vec3(1.0, 0.85, 0.7) * pow(rings, 4.0) * (0.35 + 0.65 * petals) * grown * 0.6 * event_amount * smoothstep(0.0, 0.2, up);
		} else {  // curtains of light rolling round the whole horizon
			float fold = sin(around * 9.0 + sin(around * 4.0 + t * 0.7) * 2.5 + t * 0.9);
			float top = 0.42 + 0.3 * noise(vec2(sin(around) * 5.0 + t * 0.3, cos(around) * 5.0));
			float curtain = pow(0.5 + 0.5 * fold, 3.0) * smoothstep(top, 0.03, up) * smoothstep(-0.05, 0.05, up);
			float threads = 0.65 + 0.35 * sin(around * 160.0 + t * 3.0);
			color += mix(vec3(0.4, 1.0, 0.06), vec3(0.95, 0.03, 0.45), step(top * 0.4, up)) * curtain * threads * 0.9 * event_amount;
		}
	}
	float toward = max(dot(d, moon_dir), 0.0);
	color += vec3(0.3, 0.34, 0.24) * (pow(toward, 60.0) * 0.4 + pow(toward, 700.0) * 0.4);
	COLOR = color;
}
"""

const CLOUD_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 haze;
uniform vec3 band;

varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = at.xz * 0.0042 + vec2(TIME * 0.008, at.y);
	// Folded over on itself, so it billows instead of streaking, and lit from one side.
	vec2 fold = vec2(noise(p * 1.3 + 3.1), noise(p * 1.3 + 17.7)) - 0.5;
	vec2 b = p + fold * 1.1;
	float n = noise(b) * 0.52 + noise(b * 2.3 + 5.0) * 0.26 + noise(b * 5.1) * 0.14 + noise(b * 11.0) * 0.08;
	vec2 l = b + vec2(0.16, 0.11);
	float toward = noise(l) * 0.52 + noise(l * 2.3 + 5.0) * 0.26 + noise(l * 5.1) * 0.14;
	float lit = clamp(0.5 + (n - toward) * 2.6, 0.0, 1.0);
	float away = distance(at.xz, CAMERA_POSITION_WORLD.xz);
	float fade = smoothstep(900.0, 2600.0, away);
	ALBEDO = mix(mix(haze * 0.72, haze * 1.35 + band * 0.42, lit), haze, fade);
	// Thin out close up, so passing through it is a mist and not a floor.
	ALPHA = smoothstep(0.42, 0.68, n) * 0.46 * (1.0 - smoothstep(2000.0, 2900.0, away))
		* smoothstep(2.0, 40.0, abs(CAMERA_POSITION_WORLD.y - at.y));
}
"""

# One look per sky world: the tower city under a bruised violet dusk, the tree under a
# sick green one.
const LOOKS := [
	{"zenith": Color(0.032, 0.03, 0.034), "band": Color(0.24, 0.13, 0.09), "haze": Color(0.115, 0.1, 0.095),
		"cloud": Color(0.07, 0.062, 0.06), "ribbon": Color(0.1, 0.14, 0.07), "ambient": Color(0.52, 0.49, 0.46),
		"sun": Color(0.86, 0.76, 0.66)},
	{"zenith": Color(0.065, 0.08, 0.072), "band": Color(0.16, 0.16, 0.09), "haze": Color(0.13, 0.15, 0.12),
		"cloud": Color(0.13, 0.145, 0.13), "ribbon": Color(0.2, 0.1, 0.18), "ambient": Color(0.48, 0.52, 0.44),
		"sun": Color(0.82, 0.82, 0.68)},
]
# The moon's sky: the one place near home where colour is let loose.
const EARNED := {"zenith": Color(0.04, 0.0, 0.09), "band": Color(0.6, 0.05, 0.45), "haze": Color(0.1, 0.02, 0.15),
	"cloud": Color(0.08, 0.02, 0.14), "ribbon": Color(0.15, 1.0, 0.4)}
const FOG := 0.0004
# The two colours of the sky's moving shapes: per world, then plain, jungle, rave, glitch.
const TRIPS := [
	[[Color(0.2, 0.05, 0.03), Color(0.3, 0.16, 0.06)], [Color(0.16, 0.3, 0.04), Color(0.2, 0.18, 0.05)],
		[Color(0.4, 0.04, 0.28), Color(0.2, 0.04, 0.2)], [Color(0.22, 0.4, 0.38), Color(0.35, 0.38, 0.36)]],
	[[Color(0.16, 0.08, 0.04), Color(0.2, 0.24, 0.07)], [Color(0.16, 0.3, 0.04), Color(0.2, 0.18, 0.05)],
		[Color(0.4, 0.04, 0.28), Color(0.2, 0.04, 0.2)], [Color(0.22, 0.4, 0.38), Color(0.35, 0.38, 0.36)]],
]

# Held for the life of the game, so each shader is built only once.
static var skies: Array = [null, null]
static var clouds: Array = [null, null]
static var shaders: Dictionary = {}

static func _make(code: String, world: int, keys: Array) -> ShaderMaterial:
	if not shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		shaders[code] = shader
	var material := ShaderMaterial.new()
	material.shader = shaders[code]
	for key in keys:
		var color: Color = LOOKS[world][key]
		material.set_shader_parameter(key, Vector3(color.r, color.g, color.b))
	material.set_shader_parameter("forest", float(world))
	return material

static func sky_material(world: int) -> ShaderMaterial:
	if not skies[world]:
		skies[world] = _make(SKY_CODE, world, ["zenith", "band", "haze", "cloud", "ribbon"])
	return skies[world]

static func cloud_material(world: int) -> ShaderMaterial:
	if not clouds[world]:
		clouds[world] = _make(CLOUD_CODE, world, ["haze", "band"])
	return clouds[world]

# Sets up the air for a freshly chosen level, or puts the arenas' back.
static func apply(game, choice: int) -> void:
	var environment: Environment = game.world_environment.environment
	var up_there: bool = choice >= game.SKY
	var world: int = 1 if choice - game.SKY == 1 else 0   # Journey has the second look; the others start from the first
	environment.sky.sky_material = sky_material(world) if up_there else game.arena_sky_material
	environment.ambient_light_sky_contribution = 0.0 if up_there else 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if up_there else Environment.REFLECTION_SOURCE_BG
	environment.fog_sky_affect = 0.0 if up_there else 0.15
	environment.adjustment_saturation = 0.9 if up_there else 0.55
	environment.adjustment_contrast = 1.02
	environment.adjustment_brightness = 1.04
	game.arena_key_light.shadow_enabled = not up_there and game.settings.shadows > 0  # nothing up there casts one
	if is_instance_valid(game.camera):
		game.camera.far = 10000.0 if up_there else 4000.0
	if not up_there:
		# The arena's own sky and horizon (horizon/horizon.gd), once its root is built this frame.
		if Horizon.has_profile(choice) and game.is_inside_tree():
			game.get_tree().process_frame.connect(func():
				if is_instance_valid(game) and game.arena_choice == choice and game.offline_map.is_empty():
					Horizon.attach(game, game.arena_root, choice), CONNECT_ONE_SHOT)
		# Its ground and walls (surface/surface.gd), on the same frame.
		if Surfaces.has_profile(choice) and game.is_inside_tree():
			game.get_tree().process_frame.connect(func():
				if is_instance_valid(game) and game.arena_choice == choice and game.offline_map.is_empty():
					Surfaces.attach(game, game.arena_root, choice), CONNECT_ONE_SHOT)
		return
	var look: Dictionary = LOOKS[world]
	environment.ambient_light_color = look.ambient
	environment.ambient_light_energy = 1.35
	environment.tonemap_exposure = 1.05
	environment.glow_intensity = 0.3
	environment.glow_hdr_threshold = 1.1
	environment.fog_light_color = look.haze
	environment.fog_density = FOG
	game.arena_key_light.rotation_degrees = Vector3(-28, 55 if world == 0 else -40, 0)
	game.arena_key_light.light_energy = 0.9
	game.arena_key_light.light_color = look.sun
