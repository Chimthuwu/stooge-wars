extends RefCounted
# The far layer: one batch of plain shapes standing in for everything beyond the built
# chunks. It is made from the same numbers as the real pieces and is cut away wherever
# the real ones are, so a silhouette turns into the thing itself as you come up to it.

const CODE := """
shader_type spatial;
// Both sides: a shape cut part away must not show as a see-through shell.
render_mode cull_disabled;

uniform vec3 near_min = vec3(0.0);
uniform vec3 near_max = vec3(0.0);
uniform vec3 tint = vec3(1.0);
uniform vec4 mixes = vec4(0.0);  // jungle, rave, glitch, rain: each eased 0 to 1 by the world
uniform vec4 mixes2 = vec4(0.0); // snow, psychedelic, arcade, horror

varying vec2 deck_uv;
varying vec3 at;
varying vec3 size;
varying float high;
varying float flat_face;
varying vec4 body;
varying vec3 real_at;  // before the biome bends it: the cut follows the real thing
varying float dist;    // metres from the camera (VERTEX alone is only the size of the unit box)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	body = INSTANCE_CUSTOM;
	deck_uv = VERTEX.xz;
	vec3 point = VERTEX;
	// Each look is a push away from the plain shape, scaled by its weight, so a change of
	// biome slides from one skyline to the next instead of snapping.
	if (mixes.x > 0.001) {
		// Distant towers taper like giant trunks, while smaller silhouettes rise into crowns.
		float height = clamp(VERTEX.y + 0.5, 0.0, 1.0);
		vec3 trunk = VERTEX;
		if (body.a > 0.5 && body.a < 1.5) {
			trunk.xz *= mix(0.38, 1.38, height);
			trunk.y *= 1.48;
		} else if (body.a < 0.5) {
			trunk.xz *= mix(0.45, 1.32, height);
			trunk.y *= 1.35;
		} else {
			trunk.y *= 1.12;
		}
		point += (trunk - VERTEX) * mixes.x;
	}
	if (mixes.y > 0.001) {
		// Rave skylines break into offset horizontal bands.
		float band = floor((VERTEX.y + 0.5) * 5.0);
		point.x += sin(band * 2.4 + body.r * 9.0) * 0.2 * mixes.y;
		point.z += cos(band * 2.1 + body.b * 8.0) * 0.2 * mixes.y;
	}
	if (mixes.z > 0.001) {
		// Glitch skylines shear at different heights, like a stack of displaced slices.
		float band = floor((VERTEX.y + 0.5) * 6.0);
		float cut = hash(vec2(body.r * 17.0, band));
		if (cut > 0.22) {
			point.x += sign(VERTEX.x + 0.001) * 0.3 * mixes.z;
			point.z -= sign(VERTEX.z + 0.001) * 0.24 * mixes.z;
		}
	}
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	at = (MODEL_MATRIX * vec4(point, 1.0)).xyz;
	real_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	high = point.y * size.y;
	flat_face = abs(NORMAL.y);
	// Where a real wall stands over the same surface (the ring of chunks kept just past the cut,
	// and chunks still being built) the real one must win the depth test, or the two fight and
	// the wall flickers between their looks. Slide every point back along its own line of sight:
	// it lands on the same pixel, only deeper, so nothing moves on screen.
	vec3 ray = real_at - CAMERA_POSITION_WORLD;
	float away = max(length(ray), 0.001);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (ray / away) * (0.7 + away * 0.012);
}

void fragment() {
	if (all(greaterThan(real_at, near_min)) && all(lessThan(real_at, near_max))) {
		discard;
	}
	vec3 silhouette = body.rgb;
	silhouette = mix(silhouette, vec3(0.07, 0.11, 0.06), 0.6 * mixes.x);
	if (mixes.y > 0.001) {
		float stripe = step(0.5, fract(at.y * 0.025 + body.b));
		silhouette = mix(silhouette, mix(vec3(0.14, 0.07, 0.13), vec3(0.07, 0.06, 0.08), stripe), 0.6 * mixes.y);
	}
	if (mixes.z > 0.001) {
		float tear = step(0.5, hash(floor(at.xz * 0.04)));
		silhouette = mix(silhouette, mix(vec3(0.24, 0.28, 0.27), vec3(0.1, 0.11, 0.11), tear), 0.6 * mixes.z);
	}
	// Rain: wet, dark and cool, as the near walls are.
	silhouette *= mix(1.0, 0.7, mixes.w);
	silhouette = mix(silhouette, vec3(0.55, 0.62, 0.7), 0.6 * mixes2.x);
	silhouette = mix(silhouette, mix(vec3(0.3, 0.08, 0.3), vec3(0.08, 0.28, 0.3), step(0.5, fract(at.y * 0.012 + body.b))), 0.6 * mixes2.y);
	silhouette = mix(silhouette, mix(vec3(0.02, 0.05, 0.25), vec3(0.015, 0.015, 0.08), step(0.5, fract(at.y * 0.03))), 0.7 * mixes2.z);
	silhouette = mix(silhouette, vec3(0.1, 0.025, 0.025), 0.7 * mixes2.w);
	// Weathering: floor seams and blotchy stains, so a wall is never one flat colour.
	float stain = mix(hash(floor(vec2(at.x + at.z, at.y) / vec2(3.0, 7.0))), 0.5, smoothstep(60.0, 260.0, dist));
	// Fine detail fades with distance so it does not crawl and shimmer.
	float fade = smoothstep(60.0, 260.0, dist);
	float seam = mix(step(0.07, fract(at.y / 3.5)), 0.85, fade);
	ALBEDO = silhouette * tint * mix(0.72, 1.12, stain) * mix(0.62, 1.0, seam);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 light = vec3(0.0);
	if (flat_face < 0.5) {
		// A neon line round the top, where the real roof has its rim.
		// Thin close to, as the real one is, and thicker far off so it still shows.
		if (size.y * 0.5 - high < clamp(dist * 0.0011, 0.14, 0.9)) {
			light = COLOR.rgb * COLOR.a * 0.6;
		}
		// Scattered lit windows, which are what give the distance its size.
		if (body.a > 0.5 && body.a < 1.5) {
			vec2 cell = vec2(floor((at.x + at.z) / 2.5), floor(at.y / 3.5));
			if (fade >= 0.5) {
				light += vec3(0.42, 0.28, 0.12) * 0.03;  // far off: a steady faint glow
			} else if (hash(cell) > 0.985 && fract(at.y / 3.5) < 0.4) {
				light += vec3(0.42, 0.28, 0.12);
			}
		}
	}
	if (body.a > 1.5 && body.a < 2.5) {  // a lamp: lit all over
		light = COLOR.rgb * COLOR.a;
	}
	if (body.a >= 3.0 && flat_face > 0.5 && high > 0.0) {
		float count = floor(body.a - 3.0 + 0.5);
		float x = deck_uv.x / 0.14 + (count - 1.0) * 0.5;
		if (count > 0.0 && x >= -0.22 && x <= count - 0.78 && abs(fract(x + 0.5) - 0.5) < 0.22 && abs(deck_uv.y) < 0.29) light = COLOR.rgb;
	}
	EMISSION = light * tint;
}
"""

static var shader: Shader

static func material() -> ShaderMaterial:
	if not shader:
		shader = Shader.new()
		shader.code = CODE
	var made := ShaderMaterial.new()
	made.shader = shader
	return made

static func box() -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh

static func drum(sides: int = 9) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.38
	mesh.height = 1.0
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

# A stand-in for something that glows.
static func lamp(at: Vector3, size: Vector3, color: Color) -> Array:
	return [Transform3D(Basis.from_scale(size), at), color, Color(0, 0, 0, 2.0)]

# One shape: where, how big, its colour, its turn, the neon round its top, lit windows.
static func item(at: Vector3, size: Vector3, color: Color, turn: float = 0.0, rim: Color = Color(0, 0, 0, 0), windows: bool = false) -> Array:
	return [Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), at), rim,
		Color(color.r, color.g, color.b, 1.0 if windows else 0.0)]

static func deck(at: Vector3, size: Vector3, color: Color, turn: float, fate: int) -> Array:
	var entry := item(at, size, color, turn, preload("res://sky/journey.gd").SIGNATURE[fate])
	entry[2].a = 3.0 + fate
	return entry

static func batch(parent: Node3D, mesh: Mesh, shared: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.material_override = shared
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("mesh", mesh)
	parent.add_child(node)
	return node

static func fill(node: MultiMeshInstance3D, items: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = node.get_meta("mesh")
	many.instance_count = items.size()
	for i in items.size():
		many.set_instance_transform(i, items[i][0])
		many.set_instance_color(i, items[i][1])
		many.set_instance_custom_data(i, items[i][2])
	node.multimesh = many
