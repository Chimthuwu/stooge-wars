extends RefCounted
# The far layer: one batch of plain shapes standing in for everything beyond the built
# chunks. It is made from the same numbers as the real pieces and is cut away wherever
# the real ones are, so a silhouette turns into the thing itself as you come up to it.

# One elevation for a solid chunk and its distant stand-in. Coordinates are in metres
# from the tower centreline and world datum, so a storey continues across chunk cuts.
const FACADE := """
varying vec3 elevation; // horizontal distance, face width, design
vec3 facade_vertex(vec3 point, vec3 axis, vec3 origin, vec2 span) {
	vec2 across = abs(axis.zx);
	return vec3(dot(point.xz - origin.xz, across), dot(span, across), hash(floor(origin.xz)));
}

float facade(float height, float distance_m, float weight, inout vec3 stone, inout vec3 light) {
	float style = elevation.z;
	float width = max(elevation.y, 1.0);
	float bays = max(2.0, floor(width / mix(2.6, 4.2, style)));
	vec2 cell = vec2((elevation.x / width + 0.5) * bays, height / 3.5);
	vec2 f = fract(cell);
	vec2 edge = min(f, 1.0 - f);
	float detail = 1.0 - smoothstep(120.0, 425.0, distance_m);
	float pier = smoothstep(0.04, 0.065, edge.x);
	float belt = step(0.5, mod(floor(cell.y), floor(5.0 + style * 5.0)));
	float recess = pier * belt * smoothstep(0.14, 0.19, edge.y);
	float glass = recess * smoothstep(mix(0.10, 0.27, style), mix(0.13, 0.30, style), edge.x)
			* smoothstep(0.22, 0.25, edge.y);
	float mullion = 1.0 - smoothstep(0.012, 0.033, abs(f.x - 0.5));
	glass *= 1.0 - mullion * (1.0 - smoothstep(25.0, 95.0, distance_m));
	float room = hash(floor(cell) + floor(style * 197.0));
	float occupied = smoothstep(0.75, 0.87, room);
	vec3 lamp = mix(vec3(0.95, 0.55, 0.22), vec3(0.35, 0.66, 0.87), step(0.54, style));
	vec3 pane = vec3(0.033, 0.056, 0.078) * (0.7 + f.y * 0.9 + room * 0.4);
	float lip = smoothstep(0.04, 0.09, f.y) * (1.0 - smoothstep(0.09, 0.15, f.y));
	vec3 frame = stone * (1.08 - 0.47 * recess - 0.23 * (1.0 - belt) + 0.38 * lip);
	stone = mix(stone, mix(frame, pane, glass), detail * weight);
	// At long range, whole banks of floors replace subpixel windows.
	float bank = smoothstep(0.72, 0.87, hash(vec2(floor(height / 15.0), floor(style * 197.0))));
	float distant = (0.006 + bank * 0.076) * (1.0 - smoothstep(530.0, 1300.0, distance_m));
	light += lamp * weight * mix(distant, glass * occupied * (0.27 + 0.20 * f.y), detail);
	return glass * weight * detail;
}
"""

const CODE := """
shader_type spatial;
// Both sides: a shape cut part away must not show as a see-through shell.
render_mode cull_disabled;

uniform vec3 near_min = vec3(0.0);
uniform vec3 near_max = vec3(0.0);
uniform vec3 column_min = vec3(0.0);   // a second cut: the tall column built over you as you look up
uniform vec3 column_max = vec3(0.0);
uniform vec3 tint = vec3(1.0);
uniform vec4 mixes = vec4(0.0);  // jungle, rave, glitch, rain: each eased 0 to 1 by the world
uniform vec4 mixes2 = vec4(0.0); // snow, psychedelic, arcade, horror

varying vec2 deck_uv;
varying vec3 at;
varying vec3 size;
varying float high;
varying float flat_face;
varying vec4 body;
varying float leafy;   // 0 bark to 1 leaf: the crown of a jungle tower
varying vec3 real_at;  // before the biome bends it: the cut follows the real thing
varying float dist;    // metres from the camera (VERTEX alone is only the size of the unit box)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

""" + FACADE + """
void vertex() {
	body = INSTANCE_CUSTOM;
	deck_uv = VERTEX.xz;
	vec3 point = VERTEX;
	vec3 drawn = VERTEX;
	// Each look is a push away from the plain shape, scaled by its weight, so a change of
	// biome slides from one skyline to the next instead of snapping.
	leafy = 0.0;
	if (mixes.x > 0.001) {
		float tall = length(MODEL_MATRIX[1].xyz);
		if (body.a > 0.5 && body.a < 1.5) {
			// A tower becomes a tree, in the same proportions as the near one: a round trunk
			// a half again as wide as the tower, flared at the foot, under a domed canopy.
			// The subdivided mesh has its rings gathered at both ends, and they are spread in
			// metres here: 60 m of flare at the foot (rings at 0, 6 and 12% of the mesh), 24 m of crown at the top (88 and 94%).
			float hv = VERTEX.y + 0.5;
			float up = hv;
			float m = 1.45;
			if (hv < 0.3) {
				float d = hv / 0.12 * 60.0;
				up = min(d / tall, 0.45);
				m = 1.45 * (1.0 + 0.3 * exp(-d / 45.0));
			} else if (hv > 0.7) {
				// Keep joined faces together by using the same seed at shared
				// corners. Uneven boughs break up rows of identical crowns.
				vec2 seed = MODEL_MATRIX[3].xz * 0.13;
				float reach = hash(seed + VERTEX.xz * 4.0);
				float d = (1.0 - hv) / 0.12 * 24.0;
				up = max(1.0 - d * (0.85 + 0.5 * reach) / tall, 0.55);
				float spread = 2.05 + 0.55 * hash(seed) + 0.62 * reach;
				m = mix(1.35 + reach * 0.4, spread, smoothstep(0.0, 11.0, d));
				m = mix(m, 1.45, smoothstep(12.0, 24.0, d));
				leafy = 1.0 - smoothstep(18.0, 26.0, d);
			}
			float edge = max(abs(VERTEX.x), abs(VERTEX.z));
			vec2 round_xz = length(VERTEX.xz) > 0.0001 ? normalize(VERTEX.xz) * edge * m : vec2(0.0);
			vec3 tree = vec3(round_xz.x, up - 0.5, round_xz.y);
			point = mix(VERTEX, tree, mixes.x);
			drawn = point;
		} else if (body.a < 0.5) {
			vec3 trunk = VERTEX;
			float height = clamp(VERTEX.y + 0.5, 0.0, 1.0);
			trunk.xz *= mix(0.45, 1.32, height);
			trunk.y *= 1.35;
			point += (trunk - VERTEX) * mixes.x;
		}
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
	elevation = facade_vertex(real_at, NORMAL, MODEL_MATRIX[3].xyz, size.xz);
	flat_face = abs(NORMAL.y);
	// Where a real wall stands over the same surface (the ring of chunks kept just past the cut,
	// and chunks still being built) the real one must win the depth test, or the two fight and
	// the wall flickers between their looks. Slide every point back along its own line of sight:
	// it lands on the same pixel, only deeper, so nothing moves on screen.
	// Apply the crown to the silhouette itself, keeping the streaming cut
	// in the original tower coordinates and the depth bias on the drawn ray.
	VERTEX = drawn;
	vec3 ray = (MODEL_MATRIX * vec4(drawn, 1.0)).xyz - CAMERA_POSITION_WORLD;
	float away = max(length(ray), 0.001);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (ray / away) * (0.7 + away * 0.012);
}

void fragment() {
	if (all(greaterThan(real_at, near_min)) && all(lessThan(real_at, near_max))) {
		discard;
	}
	if (all(greaterThan(real_at, column_min)) && all(lessThan(real_at, column_max))) {
		discard;
	}
	vec3 silhouette = body.rgb;
	if (mixes.x > 0.001) {
		// Deep, cool undersides keep bright paths legible across the canopy.
		float sun = smoothstep(0.0, 18.0, 18.0 + high - size.y * 0.5);
		float patch = hash(floor(at.xz * 0.22 + at.y * 0.13));
		vec3 leaf = mix(vec3(0.045, 0.135, 0.080), vec3(0.17, 0.295, 0.078), sun * (0.48 + 0.52 * patch));
		vec3 bark = mix(body.rgb, vec3(0.235, 0.155, 0.105), 0.90);
		vec3 forest = mix(bark, leaf, leafy);
		forest = mix(forest, vec3(0.12, 0.18, 0.165), 0.66 * smoothstep(90.0, 540.0, dist));
		silhouette = mix(silhouette, forest, mixes.x);
	}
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
	// Psychosis: ash-violet towers with their floors out of step, not rainbow ones.
	silhouette = mix(silhouette, mix(vec3(0.10, 0.095, 0.13), vec3(0.055, 0.07, 0.08), step(0.5, fract(at.y * 0.012 + body.b))), 0.8 * mixes2.y);
	silhouette = mix(silhouette, mix(vec3(0.02, 0.05, 0.25), vec3(0.015, 0.015, 0.08), step(0.5, fract(at.y * 0.03))), 0.7 * mixes2.z);
	// Hellscape: charred silhouettes, a dull red still in them.
	silhouette = mix(silhouette, mix(vec3(0.085, 0.055, 0.05), vec3(0.04, 0.028, 0.026), step(0.5, fract(at.y * 0.03 + body.b))), 0.88 * mixes2.w);
	// Weathering: floor seams and blotchy stains, so a wall is never one flat colour.
	float stain = mix(hash(floor(vec2(at.x + at.z, at.y) / vec2(3.0, 7.0))), 0.5, smoothstep(60.0, 260.0, dist));
	// Fine detail fades with distance so it does not crawl and shimmer.
	float fade = smoothstep(60.0, 260.0, dist);
	float seam = mix(step(0.07, fract(at.y / 3.5)), 0.85, fade);
	// Coarse soiling and a dark foot, which survive past the distance where the fine seams fade: a
	// tower a kilometre off is still two or three tones, never one flat slab.
	float grain = hash(floor(vec2(at.x + at.z, at.y) / vec2(9.0, 26.0)) + vec2(0.37, 0.61)) * 0.62;
	grain += hash(floor(vec2(at.x + at.z, at.y) / vec2(3.0, 7.0)) + vec2(2.1, 0.0)) * 0.38;
	silhouette *= mix(0.82, 1.1, grain) * mix(0.78, 1.0, smoothstep(0.0, 70.0, at.y));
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
		if (body.a > 0.5 && body.a < 1.5) {
			float plain = max(0.0, 1.0 - mixes.x - mixes.y - mixes.z - mixes2.y - mixes2.z - mixes2.w);
			float d = length(real_at - CAMERA_POSITION_WORLD);
			float glass = facade(real_at.y, d, plain, ALBEDO, light);
			ROUGHNESS -= glass * 0.65;
			SPECULAR += glass * 0.42;
			// Cool, low-contrast silhouettes on the horizon. Leave the biome fog in charge.
			float haze = smoothstep(330.0, 1250.0, d) * plain;
			ALBEDO = mix(ALBEDO, vec3(0.14, 0.15, 0.19) * tint, haze * 0.62);
			light += vec3(0.018, 0.025, 0.044) * haze;
		}
	}
	// A burnt skyline still has heat in it: embers scattered through the distance, sparse and dull.
	if (mixes2.w > 0.5) {
		light += vec3(0.9, 0.28, 0.05) * 0.16 * step(0.93, hash(floor(at.xz * 0.06) + floor(at.y * 0.12))) * (1.0 - smoothstep(120.0, 1400.0, dist));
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

# A box with its rings gathered toward both ends (and two columns across every face), so a
# tower in the far layer can be shaped into a trunk, a flared foot and a crown by the shader.
# On its own it is exactly a unit box, so the far layer only uses it while the world is jungle
# (the plain box has far fewer triangles). Cached: built once.
static var _tower_mesh: Mesh

static func tower_box() -> Mesh:
	if _tower_mesh:
		return _tower_mesh
	var rings := [0.0, 0.06, 0.12, 0.5, 0.88, 0.94, 1.0]
	var cols := 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var normal := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		for r in rings.size() - 1:
			for c in cols:
				var p0: Vector2 = a.lerp(b, float(c) / cols)
				var p1: Vector2 = a.lerp(b, float(c + 1) / cols)
				var y0: float = rings[r] - 0.5
				var y1: float = rings[r + 1] - 0.5
				_quad(tool, Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y), normal)
	for top in [true, false]:
		var y := 0.5 if top else -0.5
		var normal := Vector3.UP if top else Vector3.DOWN
		for i in cols:
			for j in cols:
				var x0 := -0.5 + float(i) / cols
				var x1 := -0.5 + float(i + 1) / cols
				var z0 := -0.5 + float(j) / cols
				var z1 := -0.5 + float(j + 1) / cols
				if top:
					_quad(tool, Vector3(x0, y, z0), Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), normal)
				else:
					_quad(tool, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), normal)
	_tower_mesh = tool.commit()
	return _tower_mesh

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	for corner in [a, b, c, a, c, d]:
		tool.set_normal(normal)
		tool.add_vertex(corner)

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
