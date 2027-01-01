extends RefCounted
# What a biome does to every surface in the open world: one overlay drawn over the baked pieces, the
# rocks and the steps, spreading as a wave from where you landed. Nothing is drawn in the plain world.

const CODE := """
shader_type spatial;
render_mode cull_back, shadows_disabled;
uniform vec3 origin;
uniform float reach = 0.0;      // how far the new biome has spread
uniform int kind = 0;           // the new one, inside the wave
uniform int was = 0;            // the old one, outside it
uniform sampler2D photo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;       // what the new one lays over things
uniform sampler2D photo_was : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 wash = vec4(0.0);   // one colour the whole coat leans to, and how far
varying vec3 at;
varying vec3 up;
//HOLES
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX += NORMAL * (0.007 / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));      // over any surface seams.gd has raised
}
float h(vec3 p) { p = fract(p * 0.3183 + vec3(0.1, 0.17, 0.13)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
vec3 hue(float t) { return 0.5 + 0.5 * cos(6.2832 * (t + vec3(0.0, 0.33, 0.67))); }
// rgb: colour, a: how much of the surface it takes. lit: how much of it glows by itself.
vec3 pic(sampler2D t, float fine) {
	vec3 k = pow(abs(up), vec3(5.0)); k /= k.x + k.y + k.z;
	return texture(t, at.zy * fine).rgb * k.x + texture(t, at.xz * fine).rgb * k.y + texture(t, at.xy * fine).rgb * k.z;
}
float grey(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
// c: the photograph. wet: how much it shines.
vec4 look(int k, vec3 c, vec3 broad, out float lit, out float wet) {
	float top = smoothstep(0.35, 0.8, up.y);
	vec2 face = abs(up.y) > 0.6 ? at.xz : (abs(up.x) > abs(up.z) ? at.zy : at.xy);
	float patches = smoothstep(0.30, 0.62, n(at * 0.16) * 0.65 + n(at * 0.9) * 0.35);
	lit = 0.0;
	wet = 0.05;
	if (k == 1) {  // jungle: leaf litter and moss on what is flat, damp and creepers on what stands
		float m = n(at * 0.45) * 0.6 + n(at * 2.3) * 0.4;
		// Shaded forest floor: brown and damp, not a carpet of yellow leaves that nothing can be made out on.
		vec3 floor_ = mix(mix(c, vec3(grey(c)), 0.35) * vec3(0.50, 0.46, 0.36), vec3(0.075, 0.12, 0.045) * (0.4 + 2.2 * grey(c)), smoothstep(0.30, 0.60, m));
		float creep = smoothstep(0.52, 0.60, n(vec3(face.x * 0.55, at.y * 0.16, 7.0)) * 0.7 + n(at * 1.9) * 0.32) * (1.0 - top);
		vec3 wall = mix(vec3(0.07, 0.08, 0.05), vec3(0.09, 0.15, 0.04) * (0.3 + 2.6 * grey(c)), creep);
		wet = 0.2;
		return vec4(mix(wall, floor_, top), mix(0.34 + 0.62 * creep, 0.74 + 0.24 * patches, top));
	} else if (k == 2) {  // rave: the lights are down, and coloured lamps go over everything there is
		float wide = n(vec3(face * 0.045, TIME * 0.16));
		float other = n(vec3(face * 0.055 + 40.0, TIME * 0.13 + 9.0));
		float a_ = smoothstep(0.56, 0.74, wide);
		float b_ = smoothstep(0.56, 0.74, other);
		vec3 lamp = vec3(1.0, 0.07, 0.42) * a_ + vec3(0.05, 0.50, 1.0) * b_;
		// One thin tube along each storey.
		float tube = (1.0 - smoothstep(0.035, 0.05, abs(fract(at.y / 9.0) - 0.5) * 9.0)) * step(0.4, h(floor(vec3(face.x / 12.0, at.y / 9.0, 2.0)))) * (1.0 - top);
		float beat = 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TIME * 2.6 + at.y * 0.05), 4.0);
		vec3 dark = vec3(0.060, 0.055, 0.080) * (0.4 + 2.0 * grey(c));
		lit = clamp(max(a_, b_) * 0.55 + tube * 2.2 * beat, 0.0, 2.5);
		wet = 0.9;
		return vec4(mix(dark + lamp * (0.05 + 0.75 * grey(c)), vec3(1.0, 0.62, 0.32), tube), mix(0.60, 0.80, top) + 0.4 * tube);
	} else if (k == 3) {  // glitch: the city is all there, but pieces of it did not load
		vec3 cell = floor(at * vec3(0.22, 0.34, 0.22));
		float still = h(cell);
		float now_ = h(cell + floor(TIME * 0.5 + still * 7.0));
		// Most of it only gone cold.
		vec3 cold = vec3(0.30, 0.345, 0.36) * (0.35 + 1.7 * grey(c));
		float cover = 0.42;
		if (still > 0.66) {
			// The picture has run: one line of it pulled down the whole wall.
			float column = floor((abs(up.y) > 0.6 ? at.x : face.x) * 9.0);
			float tone = h(vec3(column, cell.y, cell.z + 3.0));
			float soft = n(vec3(column * 0.21, cell.x, cell.z));
			cold = mix(vec3(0.05, 0.065, 0.08), vec3(0.62, 0.60, 0.55), smoothstep(0.25, 0.95, soft * 0.7 + tone * 0.3));
			cold = mix(cold, tone > 0.985 ? vec3(0.80, 0.06, 0.12) : vec3(0.05, 0.50, 0.50), step(0.95, tone));
			lit = step(0.95, tone) * 0.5;
			cover = 0.92;
		}
		if (now_ > 0.945) {
			// And some is not there yet: the wire it is drawn on.
			vec2 g = abs(fract(face * 0.5) - 0.5);
			float wire = smoothstep(0.482, 0.492, max(g.x, g.y)) + smoothstep(0.012, 0.004, abs(fract(face.x * 0.5) - fract(face.y * 0.5)));
			cold = mix(vec3(0.012, 0.015, 0.02), vec3(0.45, 0.95, 0.90), clamp(wire, 0.0, 1.0));
			lit = clamp(wire, 0.0, 1.0) * 0.8;
			cover = 1.0;
		}
		wet = 0.35;
		return vec4(cold, cover);
	} else if (k == 4) {  // rain: soaked through, and standing in the hollows
		float run = smoothstep(0.55, 0.85, n(vec3(face.x * 3.0, at.y * 0.35 + TIME * 1.4, 1.0))) * (1.0 - top);
		float pool = top * smoothstep(0.48, 0.60, n(at * vec3(0.14, 0.05, 0.14)) * 0.7 + n(at * vec3(0.6, 0.1, 0.6)) * 0.3);
		float drop = pool * smoothstep(0.80, 0.98, n(vec3(at.xz * 4.0, TIME * 6.0)));
		wet = mix(0.55, 0.97, max(pool, run));
		return vec4(mix(vec3(0.19, 0.235, 0.255) * (0.4 + 1.6 * grey(c)), vec3(0.24, 0.29, 0.33), run * 0.4 + drop * 0.5), mix(0.42, 0.72, pool));
	} else if (k == 5) {  // snow: blown into ridges on what is flat, frost on the rest
		float ridge = n(vec3(at.x * 0.55 + at.z * 0.2, at.y * 0.3, at.z * 0.16)) * 0.6 + n(at * 2.6) * 0.25 + grey(c) * 0.5;
		vec3 lying = mix(vec3(0.42, 0.52, 0.66), vec3(0.80, 0.85, 0.90), smoothstep(0.30, 0.95, ridge));
		float worn = smoothstep(0.20, 0.36, patches * 0.7 + ridge * 0.3);
		float frost = smoothstep(0.50, 0.75, n(at * 0.8) * 0.5 + n(at * 3.7) * 0.5);
		wet = 0.25;
		return vec4(lying * mix(0.85, 1.0, top), mix(0.16 + 0.55 * frost, 0.62 + 0.36 * worn, smoothstep(0.1, 0.5, up.y)));
	} else if (k == 6) {  // psychosis: everything has turned to one great cut stone, and the bands in it move
		vec3 q = at * 0.045 + vec3(sin(at.y * 0.06 + TIME * 0.13), TIME * 0.018, cos(at.x * 0.05 - TIME * 0.11));
		float v = n(q * 1.7 + n(q * 2.3) * 1.9) * 0.8 + n(q * 5.0) * 0.2;
		float band = v * 15.0 - TIME * 0.10;
		float thin = 1.0 - smoothstep(0.0, 0.10, abs(fract(band) - 0.5));
		float tone = h(vec3(floor(band + 0.5), 1.0, 2.0));
		vec3 stone = mix(vec3(0.045, 0.060, 0.115), vec3(0.20, 0.065, 0.125), smoothstep(0.2, 0.7, tone));
		stone = mix(stone, vec3(0.42, 0.34, 0.33), smoothstep(0.80, 0.90, tone));
		// Mother-of-pearl between the bands: its colour depends on how you look at it.
		vec3 pearl = mix(vec3(0.72, 0.58, 0.40), hue(v * 1.3 + up.x * 0.25 + up.z * 0.2 + TIME * 0.02) * 0.8, 0.45);
		lit = thin * 0.28;
		wet = 0.92;
		float walls = mix(0.50, 0.86, smoothstep(0.35, 0.60, n(at * 0.10 + 3.0)));
		return vec4(mix(stone * (0.55 + 1.3 * grey(c)), pearl, thin * 0.85), mix(walls, 0.90, top));
	} else if (k == 7) {  // arcade: a pier at midnight; black polished ground, and bulbs along everything
		float storey = floor(at.y / 4.5);
		float side = h(vec3(storey, 3.0, floor(face.x / 14.0)));
		vec2 b_ = vec2(fract(face.x * 1.5) - 0.5, (fract(at.y / 4.5) - 0.12) * 4.5 * 1.5);
		float bulb = (1.0 - smoothstep(0.10, 0.17, length(b_))) * (1.0 - top) * step(0.30, side);
		float halo = exp(-abs(b_.y) * 2.2) * (1.0 - top) * step(0.30, side);
		float chase = 0.35 + 0.65 * step(0.5, fract(floor(face.x * 1.5) / 3.0 - TIME * 0.8 + storey * 0.5));
		vec3 warm = side > 0.86 ? vec3(1.0, 0.18, 0.12) : (side > 0.72 ? vec3(0.20, 0.75, 1.0) : vec3(1.0, 0.66, 0.26));
		vec3 paint = mix(vec3(0.055, 0.075, 0.135), vec3(0.14, 0.045, 0.06), step(0.7, h(floor(vec3(face / 14.0, 6.0))))) * (0.5 + 2.0 * grey(c));
		// Chips of glass in the black.
		vec2 chip = floor(face * 7.0);
		float r = h(vec3(chip, 4.0));
		float in_ = 1.0 - smoothstep(0.25, 0.42, length(fract(face * 7.0) - 0.5));
		vec3 ground = vec3(0.045, 0.048, 0.060) * (0.4 + 2.0 * grey(c));
		ground = mix(ground, r > 0.965 ? vec3(0.75, 0.42, 0.14) : (r > 0.93 ? vec3(0.14, 0.42, 0.50) : vec3(0.50, 0.12, 0.14)), in_ * step(0.90, r) * 0.8);
		lit = bulb * 2.6 * chase + halo * 0.35 * chase;
		wet = mix(0.45, 0.93, top);
		return vec4(mix(mix(paint, warm, clamp(bulb + halo * 0.35, 0.0, 1.0)), ground, top), mix(max(0.62, bulb), 0.88, top));
	} else if (k == 8) {  // horror: burned to ash, and something under the ash still alight, and still alive
		float v = abs(n(at * 0.42 + n(at * 0.3) * 1.6) - 0.5);
		float deep_ = smoothstep(0.45, 0.70, n(at * 0.11 + 8.0));
		float vein = smoothstep(0.020, 0.003, v) * deep_;
		float raw = smoothstep(0.60, 0.74, n(at * 0.20 + 5.0) * 0.6 + n(at * 1.3) * 0.4);
		float drip = smoothstep(0.66, 0.74, n(vec3(face.x * 1.7, at.y * 0.10, 2.0))) * (1.0 - top);
		float soot = smoothstep(0.35, 0.70, n(vec3(face.x * 0.3, at.y * 0.12, 5.0)));
		vec3 ash = mix(vec3(0.30, 0.285, 0.275), vec3(0.060, 0.055, 0.055), max(soot * (1.0 - top), 0.35)) * (0.35 + 1.9 * grey(c));
		vec3 meat = vec3(0.24, 0.035, 0.030) * (0.3 + 2.6 * grey(c));
		vec3 out_ = mix(ash, meat, raw * 0.9);
		out_ = mix(out_, vec3(0.075, 0.006, 0.005), drip * 0.92);
		out_ = mix(out_, vec3(1.0, 0.30, 0.05), vein);
		wet = max(raw * 0.8, drip * 0.9);
		lit = vein * (1.1 + 0.6 * sin(TIME * 1.3 + at.x * 0.2 - at.y * 0.15));
		return vec4(out_, mix(0.80, 0.92, top));
	}
	return vec4(0.0);
}
void fragment() {
	//CUT
	float ragged = distance(at, origin) + (n(at * 0.35) - 0.5) * 9.0;
	bool in_wave = ragged < reach;
	int now = in_wave ? kind : was;
	if (now == 0 && reach > 900.0) discard;
	float lit;
	float wet;
	float fine = now == 5 ? 0.12 : (now == 8 ? 0.16 : 0.24);
	vec3 shot = in_wave ? pic(photo, fine) : pic(photo_was, fine);
	vec4 c = look(now, shot, shot, lit, wet);
	c.rgb = mix(c.rgb, wash.rgb * (0.12 + dot(c.rgb, vec3(0.333)) * 2.6), wash.a);
	float front = smoothstep(5.0, 0.0, abs(ragged - reach)) * step(reach, 900.0) * step(1.0, reach);
	c.rgb = mix(c.rgb, vec3(1.0, 0.95, 0.85), front);
	ALPHA = max(c.a, front * 0.9);
	if (ALPHA < 0.01) discard;
	ALBEDO = c.rgb;
	EMISSION = c.rgb * max(lit, front);
	ROUGHNESS = clamp(1.0 - wet * 0.85, 0.06, 1.0);
	SPECULAR = 0.15 + 0.4 * wet;
}
"""
const PHOTOS := ["concrete_moss", "forest_leaves_02", "metal_plate", "concrete_slab_wall", "worn_asphalt", "coast_sand_01", "brown_mud_02", "dirty_carpet", "burned_ground_01"]
const SPEED := 85.0

static func photo(of: int) -> Texture2D: return load("res://art/surface/%s_a.jpg" % PHOTOS[clampi(of, 0, 8)])

static var shader: Shader
var material: ShaderMaterial
var own: Array = []              # the same coat with holes in it, for ground that opens
var nodes: Array = []            # everything that wears it
var worn := false
var reach := 0.0
var kind := 0
var was := 0
var origin := Vector3.ZERO

func _init() -> void:
	if shader == null:
		shader = Shader.new()
		shader.code = CODE
	material = ShaderMaterial.new()
	material.shader = shader

# Ground with loose paving (dream/weave.gd): its coat is left out where the paving is, or it lies over every
# hole like a sheet of glass and nobody can see that there is one.
static var holed: Shader
func ground(node: MeshInstance3D, loose: Texture2D, back: Transform3D) -> void:
	if node.has_meta("coat"): return
	if holed == null:
		holed = Shader.new()
		# And seen from below as well: a city's ground is the sky of whoever is under it.
		holed.code = CODE.replace("cull_back", "cull_disabled").replace("//HOLES", """uniform sampler2D loose : filter_nearest, hint_default_black;
uniform mat4 back;
bool cut(vec2 p) {
	vec2 g = vec2(p.x / 2.625, p.y / 3.031089 - p.x / 5.25);
	vec3 q = vec3(g, -g.x - g.y);
	vec3 s = floor(q + 0.5);
	vec3 d = abs(s - q);
	if (d.x > d.y && d.x > d.z) s.x = -s.y - s.z; else if (d.y > d.z) s.y = -s.x - s.z;
	return texelFetch(loose, clamp(ivec2(s.xy) + 128, ivec2(0), ivec2(255)), 0).r > 0.5;
}
""").replace("//CUT", "if (cut((back * vec4(at, 1.0)).xz)) discard;")
	var made := ShaderMaterial.new()
	made.shader = holed
	made.set_shader_parameter("loose", loose)
	made.set_shader_parameter("back", Projection(back))
	own.append(made)
	node.set_meta("coat", made)

func _tell(key: String, value: Variant) -> void:
	material.set_shader_parameter(key, value)
	for one in own: one.set_shader_parameter(key, value)

func add(node: Node) -> void:
	# What is smaller than your arm is left as it is: the coat is a second drawing of everything it is on.
	if node is GeometryInstance3D and not node.has_meta("leaves") and not node.has_meta("mist") and not node.has_meta("own_biome") and not (node is MeshInstance3D and node.mesh and (node.mesh.get_aabb().size * node.scale).length() < 0.9): nodes.append(node)
	for child in node.get_children(): add(child)

func change(next: int, from: Vector3) -> void:
	was = kind
	origin = from
	_tell("was", kind)
	_tell("kind", next)
	_tell("photo", photo(next))
	_tell("photo_was", photo(was))
	_tell("origin", from)
	kind = next
	reach = 1.0
	_wear(true)

func update(delta: float) -> void:
	if reach <= 0.0: return
	reach += SPEED * delta * (1.0 + reach * 0.006)
	_tell("reach", reach)
	if reach > 2600.0:
		reach = 0.0
		was = kind
		_tell("reach", 5000.0)
		if kind == 0: _wear(false)

func _wear(on: bool) -> void:
	if on == worn: return
	worn = on
	for node in nodes:
		if is_instance_valid(node) and not node.has_meta("cloud"): (node as GeometryInstance3D).material_overlay = node.get_meta("coat", material) if on else null

# Whether the wave has passed a place yet.
func reached(at: Vector3, from: Vector3) -> bool:
	return reach <= 0.0 or at.distance_to(from) < reach
