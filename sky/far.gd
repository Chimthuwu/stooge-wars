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
uniform int biome = 0;

varying vec2 deck_uv;
varying vec3 at;
varying vec3 size;
varying float high;
varying float flat_face;
varying vec4 body;
varying vec3 real_at;  // before the biome bends it: the cut follows the real thing

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	body = INSTANCE_CUSTOM;
	deck_uv = VERTEX.xz;
	vec3 point = VERTEX;
	if (biome == 1) {
		// Distant towers taper like giant trunks, while smaller silhouettes rise into crowns.
		if (body.a > 0.5 && body.a < 1.5) {
			float height = clamp(VERTEX.y + 0.5, 0.0, 1.0);
			point.xz *= mix(0.38, 1.38, height);
			point.y *= 1.48;
		} else if (body.a < 0.5) {
			float height = clamp(VERTEX.y + 0.5, 0.0, 1.0);
			point.xz *= mix(0.45, 1.32, height);
			point.y *= 1.35;
		} else {
			point.y *= 1.12;
		}
	} else if (biome == 2) {
		// Rave skylines break into offset horizontal bands.
		float band = floor((VERTEX.y + 0.5) * 5.0);
		point.x += sin(band * 2.4 + body.r * 9.0) * 0.2;
		point.z += cos(band * 2.1 + body.b * 8.0) * 0.2;
	} else if (biome == 3) {
		// Glitch skylines shear at different heights, like a stack of displaced slices.
		float band = floor((VERTEX.y + 0.5) * 6.0);
		float cut = hash(vec2(body.r * 17.0, band));
		if (cut > 0.22) {
			point.x += sign(VERTEX.x + 0.001) * 0.3;
			point.z -= sign(VERTEX.z + 0.001) * 0.24;
		}
	}
	at = (MODEL_MATRIX * vec4(point, 1.0)).xyz;
	real_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	high = point.y * size.y;
	flat_face = abs(NORMAL.y);
}

void fragment() {
	if (all(greaterThan(real_at, near_min)) && all(lessThan(real_at, near_max))) {
		discard;
	}
	vec3 silhouette = body.rgb;
	if (biome == 1) {
		silhouette = mix(silhouette, vec3(0.07, 0.11, 0.06), 0.6);
	} else if (biome == 2) {
		float stripe = step(0.5, fract(at.y * 0.025 + body.b));
		silhouette = mix(silhouette, mix(vec3(0.14, 0.07, 0.13), vec3(0.07, 0.06, 0.08), stripe), 0.6);
	} else if (biome == 3) {
		float tear = step(0.5, hash(floor(at.xz * 0.04)));
		silhouette = mix(silhouette, mix(vec3(0.24, 0.28, 0.27), vec3(0.1, 0.11, 0.11), tear), 0.6);
	}
	// Weathering: floor seams and blotchy stains, so a wall is never one flat colour.
	float stain = hash(floor(vec2(at.x + at.z, at.y) / vec2(3.0, 7.0)));
	float seam = step(0.07, fract(at.y / 3.5));
	ALBEDO = silhouette * tint * mix(0.72, 1.12, stain) * mix(0.62, 1.0, seam);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 light = vec3(0.0);
	if (flat_face < 0.5) {
		// A neon line round the top, where the real roof has its rim.
		// Thin close to, as the real one is, and thicker far off so it still shows.
		if (size.y * 0.5 - high < clamp(length(VERTEX) * 0.0011, 0.14, 0.9)) {
			light = COLOR.rgb * COLOR.a * 0.6;
		}
		// Scattered lit windows, which are what give the distance its size.
		if (body.a > 0.5 && body.a < 1.5) {
			vec2 cell = vec2(floor((at.x + at.z) / 2.5), floor(at.y / 3.5));
			if (hash(cell) > 0.985 && fract(at.y / 3.5) < 0.4) {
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
