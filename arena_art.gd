extends RefCounted
# The look of the three city arenas (Lowline, Blackwater Lock, Vice District). The maps are built
# from plain boxes; dress() gives each box a surface by its shape, in world space, so nothing moves
# and no collision changes. sky() and grade() are the air round them.

const CODE := """
shader_type spatial;
uniform vec3 tint;
uniform int mode = 2; // 0 street, 1 facade with windows, 2 concrete, 3 polished metal
uniform vec3 win_a;
uniform vec3 win_b;
uniform vec3 pool;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 an = abs(wn);
	bool flat_face = an.y > 0.7;
	vec2 uv = flat_face ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	// Fine detail fades with distance so it does not shimmer.
	float near = clamp(1.0 - length(VERTEX) / 90.0, 0.0, 1.0);
	float n = noise(uv * 0.3) * 0.6 + noise(uv * 2.6) * 0.4 * near + 0.2 * (1.0 - near);
	vec3 col = tint * (0.7 + 0.6 * n);
	float rough = 0.85;
	vec3 glow = vec3(0.0);
	float metal = 0.0;
	if (mode == 0 && flat_face) {
		vec2 seam = abs(fract(uv / 6.0) - 0.5);
		col *= 1.0 - 0.3 * step(0.49, max(seam.x, seam.y)) * near;
		float wet = smoothstep(0.55, 0.9, noise(uv * 0.07));
		col *= 1.0 - 0.18 * wet;
		rough = mix(0.8, 0.4, wet);
		vec2 g = (fract(uv / 30.0) - 0.5) * 30.0;
		glow = pool * pow(clamp(1.0 - length(g) / 10.0, 0.0, 1.0), 2.0) * 0.22 * (0.7 + n * 0.6);
	} else if (mode == 1 && !flat_face) {
		vec2 cell = vec2(3.4, 3.5);
		vec2 c = floor(uv / cell);
		vec2 f = fract(uv / cell);
		float frame = step(0.16, f.x) * step(f.x, 0.84) * step(0.26, f.y) * step(f.y, 0.80);
		float inner = step(0.21, f.x) * step(f.x, 0.79) * step(0.32, f.y) * step(f.y, 0.75);
		if (wp.y > 1.2 && frame > 0.5) {
			col = tint * 0.35;
			if (inner > 0.5) {
				col = vec3(0.02, 0.03, 0.05);
				rough = 0.15;
				if (hash(c + floor(wp.xz / 40.0)) > 0.66) {
					vec3 w = hash(c + 7.0) > 0.5 ? win_a : win_b;
					float blind = 0.55 + 0.45 * step(0.5 + 0.25 * hash(c + 2.0), f.y);
					glow = w * blind * (0.35 + 0.65 * hash(c + 3.0));
				}
			}
		}
		col *= 1.0 + 0.5 * step(f.y, 0.07);        // floor ledges
		col *= 1.0 - 0.25 * step(f.x, 0.035);      // pilaster joints
		if (wp.y < 1.0) col *= 0.55;
	} else if (mode == 3) {
		// Brushed plate with a painted-on reflection, so it shines without screen-space reflections.
		float streak = noise(vec2(uv.x * 0.5, uv.y * 38.0)) - 0.5;
		col = tint * (1.05 + 0.45 * streak * near);
		vec2 panel = fract(uv / vec2(2.0, 2.0));
		float seam = max(step(panel.x, 0.012), step(panel.y, 0.012));
		if (flat_face) {
			vec2 cell = uv * 4.0;
			vec2 p = fract(cell) - 0.5;
			p = mat2(vec2(0.707, -0.707), vec2(0.707, 0.707)) * p;
			if (mod(floor(cell.x) + floor(cell.y), 2.0) < 1.0) p = p.yx;
			col *= 1.0 + 0.5 * (1.0 - smoothstep(0.7, 1.0, length(p / vec2(0.42, 0.11)))) * near;
		}
		col *= 1.0 - 0.5 * seam * near;
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float band = pow(max(0.0, sin(r.y * 7.0 + r.x * 3.0 + streak * 0.6)), 6.0);
		glow = (col * 0.5 + pool * 0.25) * band * 0.55 + pool * smoothstep(-0.1, 0.5, r.y) * 0.05;
		rough = 0.2;
		metal = 0.7;
	} else {
		vec2 panel = fract(uv / vec2(4.0, 3.0));
		col *= 1.0 - 0.35 * max(step(panel.x, 0.015), step(panel.y, 0.02)) * near;
		if (!flat_face) col *= 1.0 - 0.4 * smoothstep(0.45, 0.85, noise(vec2(uv.x * 1.3, uv.y * 0.12)));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
"""

const THEMES := {
	"lowline": {"street": Color(0.20, 0.21, 0.24), "win_a": Color(1.0, 0.68, 0.30), "win_b": Color(0.45, 0.85, 1.0), "pool": Color(1.0, 0.62, 0.28), "facades": true,
		"zenith": Color(0.05, 0.07, 0.17), "horizon": Color(0.55, 0.28, 0.22), "city": Color(0.09, 0.07, 0.11), "lift": 1.7},
	"blackwater": {"street": Color(0.22, 0.25, 0.27), "win_a": Color(1.0, 0.45, 0.30), "win_b": Color(0.80, 0.92, 1.0), "pool": Color(0.75, 0.88, 1.0), "facades": false,
		"zenith": Color(0.04, 0.09, 0.13), "horizon": Color(0.24, 0.40, 0.44), "city": Color(0.05, 0.08, 0.10), "lift": 1.6},
	"vice": {"street": Color(0.17, 0.14, 0.24), "win_a": Color(1.0, 0.25, 0.70), "win_b": Color(0.30, 0.55, 1.0), "pool": Color(0.75, 0.30, 1.0), "facades": true,
		"zenith": Color(0.07, 0.03, 0.18), "horizon": Color(0.55, 0.14, 0.52), "city": Color(0.08, 0.03, 0.14), "lift": 3.2},
}

static var _shader: Shader
static var _mats := {}
static var _skies := {}

static func _material(tint: Color, mode: int, theme: String) -> ShaderMaterial:
	var key := [tint, mode, theme]
	if not _mats.has(key):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = CODE
		var t: Dictionary = THEMES[theme]
		var m := ShaderMaterial.new()
		m.shader = _shader
		for p in [["tint", tint], ["win_a", t.win_a], ["win_b", t.win_b], ["pool", t.pool]]:
			var c: Color = p[1]
			m.set_shader_parameter(p[0], Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("mode", mode)
		_mats[key] = m
	return _mats[key]

# Every solid and trim box that does not glow gets a surface chosen by its shape.
static func dress(root: Node3D, theme: String) -> void:
	var t: Dictionary = THEMES[theme]
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat := piece.material_override as StandardMaterial3D
		if mat == null or mat.emission_enabled or not piece.mesh is BoxMesh:
			continue
		var size: Vector3 = (piece.mesh as BoxMesh).size
		var at := piece.position
		if piece.get_parent() != root:
			at += (piece.get_parent() as Node3D).position
		var top := at.y + size.y * 0.5
		var tint := mat.albedo_color * float(t.lift)
		tint.a = 1.0
		var mode := 2
		if size.x >= 14.0 and size.z >= 14.0 and top <= 0.5:
			mode = 0
			tint = t.street
		elif t.facades and size.y >= 9.0 and maxf(size.x, size.z) >= 8.0:
			mode = 1
		elif mat.metallic >= 0.5 and minf(size.x, size.z) <= 8.0:
			mode = 3
			tint = tint.lerp(Color(0.62, 0.64, 0.70), 0.35)
		piece.material_override = _material(tint, mode, theme)

# A night sky with a glowing horizon and a far skyline of lit towers.
static func sky(theme: String) -> Texture2D:
	if _skies.has(theme):
		return _skies[theme]
	var t: Dictionary = THEMES[theme]
	var w := 1024
	var h := 512
	var image := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = theme.hash()
	var zenith: Color = t.zenith
	var horizon: Color = t.horizon
	for y in h:
		var up := clampf(1.0 - float(y) / (h * 0.5), 0.0, 1.0)
		var col := horizon.lerp(zenith, pow(up, 0.45)) if y <= h / 2 else horizon.darkened(0.35).lerp(t.city, clampf((float(y) / h - 0.5) * 6.0, 0.0, 1.0))
		image.fill_rect(Rect2i(0, y, w, 1), col)
	for i in 700:
		image.set_pixel(rng.randi_range(0, w - 1), rng.randi_range(0, int(h * 0.36)), Color(0.75, 0.8, 0.9) * rng.randf_range(0.3, 1.0))
	for layer in 2:
		var x := 0
		while x < w:
			var wide := rng.randi_range(8, 30)
			var tall := rng.randi_range(8, 34 if layer == 0 else 20) + (rng.randi_range(10, 30) if rng.randf() < 0.12 else 0)
			var body: Color = (t.city as Color).lerp(horizon, 0.35 if layer == 0 else 0.0)
			image.fill_rect(Rect2i(x, h / 2 - tall, mini(wide, w - x), tall), body)
			for wy in range(h / 2 - tall + 2, h / 2 - 1, 3):
				for wx in range(x + 1, mini(x + wide - 1, w), 3):
					if rng.randf() < 0.16:
						image.set_pixel(wx, wy, t.win_a if rng.randf() < 0.6 else t.win_b)
			x += wide + rng.randi_range(0, 4)
	var texture := ImageTexture.create_from_image(image)
	_skies[theme] = texture
	return texture
