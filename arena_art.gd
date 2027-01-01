extends RefCounted
# The look of the three city arenas (Lowline, Blackwater Lock, Vice District). The maps are built
# from plain boxes; dress() gives each box a surface by its shape, in world space, so nothing moves
# and no collision changes. sky() and grade() are the air round them.

const BuildClock := preload("res://build_clock.gd")

const CODE := """
shader_type spatial;
uniform vec3 tint;
uniform bool tint_vertex = false; // the skin is batched: its tint arrives in UV/UV2 as floats
uniform int mode = 2; // 0 ground, 1 building front, 2 concrete, 3 steel
uniform int variant = 0;
uniform float lamp_level = 1.0; // the districts with weather turn this down by day
uniform int theme_id = 0; // 0 lowline, 1 blackwater, 2 vice
uniform vec3 win_a;
uniform vec3 win_b;
uniform vec3 pool;
uniform sampler2D concrete_tex : source_color, filter_linear_mipmap_anisotropic;
// Two photographed sets per mode (surface/, Poly Haven CC0), chosen by _material: for the ground the
// asphalt and the pavement, for concrete its floor and its wall, for steel its plate and its sheet.
// Each is colour, normal and packed AO / roughness, at its real size in metres. Organic sets are
// sampled twice, turned and shifted, and blended by a slow noise, so no tile repeats in sight.
uniform sampler2D set_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D set_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D set_r : filter_linear_mipmap;
uniform vec3 set_mean = vec3(0.3);
uniform float set_size = 3.0;
uniform bool set_organic = true;
uniform sampler2D set2_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D set2_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D set2_r : filter_linear_mipmap;
uniform vec3 set2_mean = vec3(0.3);
uniform float set2_size = 2.0;
uniform bool set2_organic = false;
uniform float decay = 0.0;   // the Zombie Apocalypse (surface/surface.gd sets it)
uniform float alien = 0.0;   // the Invasion
uniform sampler2D facade_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D facade_b : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D facade_c : source_color, filter_linear_mipmap_anisotropic;
// Baked over the district, 1 m a texel: where the roads run, and the neon thrown at street and sewer level.
uniform bool has_roads = false;
uniform sampler2D road_map : filter_linear, repeat_disable;
uniform sampler2D glow_street : filter_linear, repeat_disable;
uniform sampler2D glow_under : filter_linear, repeat_disable;
const vec2 MAP_ORIGIN = vec2(-250.0, -210.0);
const vec2 MAP_SIZE = vec2(500.0, 420.0);
varying vec3 wp;
varying vec3 wn;
varying vec3 piece_tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// One set at one place: its colour over its own mean (so a builder's tint keeps its brightness), the
// normal as a bend in the plane, and the AO / roughness.
vec3 sample_set(sampler2D sa, sampler2D sn, sampler2D sr, vec3 mean, vec2 uv, bool organic, out vec2 bend, out vec2 ar) {
	vec3 c = texture(sa, uv).rgb;
	vec3 nm = texture(sn, uv).rgb;
	vec3 r = texture(sr, uv).rgb;
	if (organic) {
		float w = smoothstep(0.38, 0.62, noise(uv * 0.37 + 1.7));
		if (w > 0.002) {
			mat2 turn = mat2(vec2(0.799, -0.602), vec2(0.602, 0.799));
			vec2 uv2 = turn * uv * 0.87 + vec2(0.31, 0.57);
			vec3 c2 = texture(sa, uv2).rgb;
			vec3 n2 = texture(sn, uv2).rgb;
			vec2 b2 = transpose(turn) * (n2.xy * 2.0 - 1.0);
			c = mix(c, c2, w);
			nm = mix(nm, vec3(b2 * 0.5 + 0.5, n2.z), w);
			r = mix(r, texture(sr, uv2).rgb, w);
		}
	}
	bend = nm.xy * 2.0 - 1.0;
	ar = r.rg;
	return clamp(c / max(mean, vec3(0.02)), vec3(0.0), vec3(3.0));
}
uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	piece_tint = vec3(UV.x, UV.y, UV2.x);
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}
void fragment() {
	vec3 T = tint_vertex ? piece_tint : tint;
	vec3 an = abs(wn);
	bool flat_face = an.y > 0.7;
	vec2 uv = flat_face ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	float near = clamp(1.0 - length(VERTEX) / 90.0, 0.0, 1.0);
	float n = noise(uv * 0.3);
	vec3 col = T;
	float rough = 0.85;
	vec3 glow = vec3(0.0);
	float metal = 0.0;
	float wet = 0.0;
	vec3 bump = vec3(0.0);
	if (mode == 0 && flat_face) {
		vec2 b; vec2 ar;
		// The old greyscale asphalt averaged 0.47; the photographed one keeps that, a little of its own colour
		// and its repairs, wear and cracks, and fresher and older stretches across the district.
		vec3 asphalt = sample_set(set_a, set_n, set_r, set_mean, uv / set_size, set_organic, b, ar);
		asphalt = mix(vec3(dot(asphalt, vec3(0.333))), asphalt, 0.45) * 0.47;
		asphalt *= 0.82 + 0.36 * smoothstep(0.3, 0.7, noise(uv * 0.021 + 4.0));
		bump = vec3(b, 1.0);
		float asphalt_ao = ar.r;
		float asphalt_rough = ar.g;
		vec2 map = texture(road_map, (uv - MAP_ORIGIN) / MAP_SIZE).rg;
		float d = wp.y > -0.5 ? abs(map.r) : 1000.0;
		float along = map.g > 0.5 ? uv.x : uv.y;
		if (!has_roads || d < 7.6 || wp.y < -0.5) {
			col = asphalt * T * 1.5 * mix(1.0, asphalt_ao, 0.6);
			rough = clamp(asphalt_rough * 0.95, 0.45, 0.95);
			if (has_roads && wp.y > -0.5) {
				float dash = step(abs(d), 0.16) * step(fract(along / 6.0), 0.55);
				float edge = step(abs(d - 7.0), 0.13);
				col = mix(col, vec3(0.75, 0.55, 0.12), dash * 0.85);
				col = mix(col, vec3(0.55, 0.56, 0.62), edge * 0.8);
			}
		} else if (d < 8.3) {
			col = vec3(0.34, 0.33, 0.36) * texture(concrete_tex, uv / 2.0).rgb * 1.4;   // kerb
		} else {
			// Paving slabs, with darker patches of bare ground between the blocks.
			// Paving: each district its own (surface: estate slabs, flood-works concrete, the strip's herringbone),
			// at the old pavement's brightness (0.24), with bare patches between the blocks.
			vec2 pb; vec2 par;
			vec3 slab = sample_set(set2_a, set2_n, set2_r, set2_mean, uv / set2_size, set2_organic, pb, par);
			slab = mix(vec3(dot(slab, vec3(0.333))), slab, 0.6) * 0.24 * mix(1.0, par.r, 0.7);
			float patch_ = theme_id == 2 ? 0.12 * noise(uv * 0.13) : smoothstep(0.35, 0.65, noise(uv * 0.045));
			col = mix(slab, asphalt * 0.55, patch_) * (T * 2.0 + 0.45);
			bump = mix(vec3(pb, 1.0), bump, patch_);
			rough = clamp(mix(par.g, 0.8, patch_), 0.4, 0.95);
		}
		wet = theme_id == 2 ? smoothstep(0.68, 0.82, noise(uv * 0.19) * 0.7 + noise(uv * 0.57) * 0.3) : smoothstep(0.52, 0.68, noise(uv * 0.09) * 0.75 + noise(uv * 0.4) * 0.25);
		col *= 1.0 - (theme_id == 2 ? 0.13 : 0.45) * wet;
		rough = mix(rough, theme_id == 2 ? 0.22 : 0.08, wet);
		bump = mix(bump, vec3(0.0, 0.0, 1.0), wet);
	} else if (mode == 1 && !flat_face) {
		// Photographed fronts in several families: tower blocks, narrow tenements, ribbon-window estates.
		vec3 photo;
		vec2 size;
		vec2 grid;
		float lit = 0.72;
		if (variant == 0) { size = vec2(20.0, 20.0); grid = vec2(6.0, 6.0); photo = texture(facade_a, vec2(uv.x, -uv.y) / size).rgb; }
		else if (variant == 1) { size = vec2(24.0, 24.0); grid = vec2(8.0, 8.0); photo = texture(facade_b, vec2(uv.x, -uv.y) / size).rgb; }
		else if (variant == 2) { size = vec2(30.0, 30.0); grid = vec2(10.0, 10.0); photo = texture(facade_c, vec2(uv.x, -uv.y) / size).rgb; }
		else if (variant == 3) { size = vec2(18.0, 26.0); grid = vec2(5.0, 11.0); photo = texture(facade_b, vec2(uv.x, -uv.y) / size).rgb; lit = 0.66; }
		else if (variant == 4) { size = vec2(36.0, 17.0); grid = vec2(12.0, 4.0); photo = texture(facade_c, vec2(uv.x, -uv.y) / size).rgb; lit = 0.78; }
		else { size = vec2(16.0, 28.0); grid = vec2(4.0, 9.0); photo = texture(facade_a, vec2(uv.x, -uv.y) / size).rgb; lit = 0.62; }
		vec2 cell = vec2(uv.x, -uv.y) / size * grid;
		vec2 c = floor(cell);
		vec2 f = fract(cell);
		col = photo * (T * 1.6 + 0.25);
		rough = 0.6;
		bool glass = variant == 0 ? photo.b > photo.r * 1.05 : (variant == 4 ? (f.x > 0.08 && f.x < 0.92 && f.y > 0.3 && f.y < 0.72) : (f.x > 0.12 && f.x < 0.88 && f.y > 0.18 && f.y < 0.86));
		if (glass) {
			rough = 0.12;
			if (wp.y > 3.0 && hash(c + floor(wp.xz / 40.0) + float(variant)) > lit) {
				vec3 w = hash(c + 7.0) > 0.82 ? win_a : (hash(c + 9.0) > 0.6 ? win_b : vec3(1.0, 0.72, 0.4));
				glow = w * (photo * 2.5 + 0.12) * (0.35 + 0.65 * hash(c + 3.0));
			}
		}
		if (wp.y < 3.5) col *= 0.6;
		// Horizontal floor bands break the vertical wall into storeys, and rain leaves streaks below them.
		float floor_band = smoothstep(0.0, 0.04, abs(fract((-wp.y) / (size.y / grid.y)) - 0.06));
		col *= 0.82 + 0.18 * floor_band;
		col *= 0.75 + 0.5 * noise(vec2(uv.x * 0.7, uv.y * 0.08));      // weathering down the wall
		if (theme_id == 0) {
			float damp = smoothstep(0.62, 0.86, noise(vec2(uv.x * 0.9, wp.y * 0.22))) * smoothstep(11.0, 4.0, wp.y);
			col = mix(col, col * vec3(0.52, 0.56, 0.54), damp * 0.55);
		}
	} else if (mode == 3) {
		vec2 mb; vec2 mar;
		vec3 piece = flat_face ? sample_set(set_a, set_n, set_r, set_mean, uv / set_size, set_organic, mb, mar)
			: sample_set(set2_a, set2_n, set2_r, set2_mean, vec2(uv.x, -uv.y) / set2_size, set2_organic, mb, mar);
		// The old plate averaged 0.64 and the old steel 0.41.
		col = piece * (flat_face ? 0.64 : 0.41) * mix(1.0, mar.r, 0.6);
		bump = vec3(mb, 1.0);
		col *= T * 1.5 + 0.3;
		if (flat_face) {
			vec2 cell = uv * 4.0;
			vec2 p = fract(cell) - 0.5;
			p = mat2(vec2(0.707, -0.707), vec2(0.707, 0.707)) * p;
			if (mod(floor(cell.x) + floor(cell.y), 2.0) < 1.0) p = p.yx;
			col *= 1.0 + 0.6 * (1.0 - smoothstep(0.7, 1.0, length(p / vec2(0.42, 0.11)))) * near;
		}
		rough = clamp(mar.g * 0.75, 0.2, 0.8);
		metal = 0.7;
	} else {
		vec2 cb; vec2 car;
		vec3 conc = flat_face ? sample_set(set_a, set_n, set_r, set_mean, uv / set_size, set_organic, cb, car)
			: sample_set(set2_a, set2_n, set2_r, set2_mean, vec2(uv.x, -uv.y) / set2_size, set2_organic, cb, car);
		// The old concrete averaged 0.72; the sets keep that and carry their own pours, joints and stains.
		conc = mix(vec3(dot(conc, vec3(0.333))), conc, 0.5) * 0.72 * mix(1.0, car.r, 0.6);
		col = conc * T * 1.7;
		bump = vec3(cb, 1.0);
		rough = clamp(car.g, 0.5, 0.95);
		vec2 panel = fract(uv / vec2(4.0, 3.0));
		col *= 1.0 - 0.45 * max(step(panel.x, 0.012), step(panel.y, 0.016)) * near;
		if (!flat_face) col *= 1.0 - 0.45 * smoothstep(0.45, 0.85, noise(vec2(uv.x * 1.3, uv.y * 0.12)));
		if (theme_id == 1) {
			// Flood engineering: saturated lower walls, tide lines, mineral bloom and rust runs.
			float low = smoothstep(-1.0, -9.5, wp.y);
			if (!flat_face) {
				col = mix(col, col * vec3(0.36, 0.45, 0.45), low * 0.85);
				float tide_line = 0.0;
				for (float m = -8.4; m < -2.0; m += 2.1) tide_line = max(tide_line, 1.0 - smoothstep(0.0, 0.11, abs(wp.y - m)));
				col = mix(col, vec3(0.50, 0.54, 0.48), tide_line * 0.65);
				float run = smoothstep(0.58, 0.82, noise(vec2(uv.x * 1.7, wp.y * 0.07 + 3.0)));
				col = mix(col, col * vec3(0.62, 0.52, 0.40), run * smoothstep(12.0, 1.0, wp.y) * 0.55);
				float moss = smoothstep(0.7, 0.9, noise(vec2(uv.x * 0.6, wp.y * 0.5)));
				col = mix(col, col * vec3(0.62, 0.78, 0.58), moss * low * 0.45);
			} else {
				float slick = smoothstep(0.45, 0.72, noise(uv * 0.16) * 0.7 + noise(uv * 0.5) * 0.3);
				col = mix(col, col * vec3(0.46, 0.55, 0.56), slick * 0.55);
				rough = mix(rough, 0.16, slick * 0.7);
			}
		}
		rough = clamp(rough, 0.08, 0.95);
	}
	// The Zombie Apocalypse: soot up the walls from the street, dried blood on the ground, dead neglect.
	if (decay > 0.0) {
		float soot = smoothstep(0.55, 0.85, noise(vec2(uv.x * 0.12, wp.y * 0.05) + 3.0)) * (1.0 - smoothstep(0.0, 7.0, wp.y)) * (flat_face ? 0.0 : 1.0);
		col *= (1.0 - decay * 0.6 * soot) * (1.0 - decay * 0.15);
		float spot = smoothstep(0.78, 0.86, noise(uv * 0.33 + 17.0) * 0.6 + noise(uv * 1.1) * 0.4) * smoothstep(0.45, 0.6, noise(uv * 0.05 + 3.0)) * (flat_face ? 1.0 : 0.0);
		col = mix(col, vec3(0.16, 0.02, 0.015), spot * decay * 0.85);
		rough = mix(rough, 0.35, spot * decay);
	}
	// The Invasion: something growing in veins over the ground and the foot of the walls, softly lit.
	if (alien > 0.0) {
		float vein = 1.0 - abs(noise(uv * 0.21 + 5.0) * 1.4 + noise(uv * 0.63) * 0.6 - 1.0);
		vein = smoothstep(0.86, 0.97, vein) * smoothstep(0.35, 0.6, noise(uv * 0.03 + 9.0));
		vein *= flat_face ? 1.0 : 1.0 - smoothstep(0.0, 5.0, wp.y);
		col = mix(col, vec3(0.08, 0.05, 0.09), vein * alien);
		glow += vec3(0.35, 0.9, 0.55) * vein * alien * 0.22;
	}
	// The colour of every sign and lamp nearby, thrown onto the surface. Wet ground mirrors it.
	vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 mirror = reflect(normalize(wp - eye), wn);
	// Walls take the light from just in front of them, fading with height.
	vec2 at = (wp.xz + wn.xz * 2.0 - MAP_ORIGIN) / MAP_SIZE;
	vec3 spill = wp.y < -0.9 ? texture(glow_under, at).rgb : texture(glow_street, at).rgb * exp(-max(wp.y - 3.0, 0.0) / 9.0);
	if (wet > 0.01) {
		vec3 seen = vec3(0.0);
		for (float k = 1.0; k < 4.5; k += 1.0) {
			vec2 far_at = (wp.xz + mirror.xz / max(mirror.y, 0.08) * k * 1.6 - MAP_ORIGIN) / MAP_SIZE;
			seen = max(seen, texture(glow_street, far_at).rgb);
		}
		spill += seen * wet * 1.6;
	}
	if (theme_id == 2 && wp.y < -9.0) { spill *= 0.51; }
	glow += spill * col * (mode == 0 ? 2.6 : 1.6) + spill * (mode == 0 ? 0.09 : 0.03) * (1.0 + 2.0 * wet);
	vec3 bent = normalize(wn + (flat_face ? vec3(bump.x, 0.0, -bump.y) : (an.x > an.z ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0))) * 0.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow * lamp_level;
}
"""

const TEXTURES := {"concrete_tex": "concrete", "facade_a": "facade_a", "facade_b": "facade_b", "facade_c": "facade_c"}

# The two sets each mode samples, per district (art/surface/, surface/sets.gd).
const SETS := {
	0: {"lowline": ["asphalt_02", "concrete_pavement"], "blackwater": ["worn_asphalt", "concrete_floor_worn_001"], "vice": ["asphalt_02", "herringbone_pavement"]},
	2: {"lowline": ["concrete_floor_worn_001", "concrete_slab_wall"], "blackwater": ["concrete_moss", "concrete_slab_wall"], "vice": ["concrete_floor_worn_001", "concrete_slab_wall"]},
	3: {"lowline": ["metal_plate", "box_profile_metal_sheet"], "blackwater": ["metal_grate_rusty", "rusty_metal_02"], "vice": ["metal_plate", "rusty_metal_shutter"]},
}
const SurfaceSets := preload("res://surface/sets.gd")
const SurfaceProfiles := preload("res://surface/profiles.gd")

const THEMES := {
	"lowline": {"street": Color(0.20, 0.21, 0.24), "win_a": Color(1.0, 0.68, 0.30), "win_b": Color(0.45, 0.85, 1.0), "pool": Color(1.0, 0.62, 0.28), "facades": true, "id": 0,
		"zenith": Color(0.05, 0.07, 0.17), "horizon": Color(0.55, 0.28, 0.22), "city": Color(0.09, 0.07, 0.11), "lift": 1.7},
	"blackwater": {"street": Color(0.30, 0.34, 0.36), "win_a": Color(1.0, 0.45, 0.30), "win_b": Color(0.80, 0.92, 1.0), "pool": Color(0.75, 0.88, 1.0), "facades": false, "id": 1,
		"zenith": Color(0.05, 0.11, 0.16), "horizon": Color(0.30, 0.48, 0.52), "city": Color(0.07, 0.11, 0.14), "lift": 1.15},
	"vice": {"street": Color(0.17, 0.14, 0.24), "win_a": Color(1.0, 0.25, 0.70), "win_b": Color(0.30, 0.55, 1.0), "pool": Color(0.75, 0.30, 1.0), "facades": true, "id": 2,
		"zenith": Color(0.07, 0.03, 0.18), "horizon": Color(0.55, 0.14, 0.52), "city": Color(0.08, 0.03, 0.14), "lift": 3.2},
}

static var _shader: Shader
static var _mats := {}
static var _skies := {}

static func _material(tint: Color, mode: int, theme: String, variant: int = 0) -> ShaderMaterial:
	var key := [tint, mode, theme, variant]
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
		m.set_shader_parameter("variant", variant)
		m.set_shader_parameter("theme_id", int(t.get("id", 0)))
		# The tint as data, so the static join can batch every colour of a mode under one skin.
		m.set_meta("art_tint", Color(tint.r, tint.g, tint.b, 1.0))
		for name in TEXTURES:
			m.set_shader_parameter(name, load("res://art/tex/%s.jpg" % TEXTURES[name]))
		var pair: Array = SETS.get(mode, SETS[2])[theme]
		for k in 2:
			var slot := "set_" if k == 0 else "set2_"
			var set_name: String = pair[k]
			m.set_shader_parameter(slot + "a", load("res://art/surface/%s_a.jpg" % set_name))
			m.set_shader_parameter(slot + "n", load("res://art/surface/%s_n.jpg" % set_name))
			m.set_shader_parameter(slot + "r", load("res://art/surface/%s_r.jpg" % set_name))
			m.set_shader_parameter(slot + "mean", SurfaceSets.SETS[set_name].mean)
			m.set_shader_parameter(slot + "size", SurfaceSets.SETS[set_name].size)
			m.set_shader_parameter(slot + "organic", not (set_name in SurfaceProfiles.REGULAR))
		_mats[key] = m
	return _mats[key]

# Signs and lamp heads already in the map become the lights the surfaces catch: [position, colour, reach].
static func _lights(root: Node3D) -> Array:
	var lights: Array = root.get_meta("vice_screen_spill", []).duplicate()
	for label: Label3D in root.find_children("*", "Label3D", true, false):
		if label.has_meta("painted"):
			continue
		var tall := label.pixel_size * label.font_size
		if tall >= 0.5 and absf(label.position.x) < 245.0 and absf(label.position.z) < 206.0:
			var out := Vector3(sin(label.rotation.y), 0, cos(label.rotation.y))
			lights.append([label.position + out * 1.5, label.modulate.darkened(0.2), 7.0 + tall * 6.0])
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat := piece.material_override as StandardMaterial3D
		if mat != null and mat.emission_enabled and piece.mesh is BoxMesh:
			var size: Vector3 = (piece.mesh as BoxMesh).size
			var y := piece.position.y
			# Lamp heads, and the low glowing bits of shops, clubs and tunnels.
			if size.y < 1.0 and size.x > 0.8 and size.x < 20.0 and size.z < 3.0 and (y < 8.0 or (size.x < 2.0)):
				lights.append([piece.position, mat.emission, 9.0 if y < 3.5 else 15.0])
	return lights

static func _bake(root: Node3D, roads: PackedVector4Array) -> Array:
	BuildClock.begin("lighting textures: bake")
	const W := 500
	const H := 420
	var road := Image.create(W, H, false, Image.FORMAT_RGF)
	var far := PackedFloat32Array()
	far.resize(W * H)
	far.fill(100.0)
	road.fill(Color(100.0, 0.0, 0.0))
	for r in roads:
		var a := Vector2(r.x, r.y)
		var b := Vector2(r.z, r.w)
		var eastwest := 1.0 if absf(b.x - a.x) > absf(b.y - a.y) else 0.0
		var x0 := maxi(0, floori(minf(a.x, b.x) + 240.0))
		var x1 := mini(W, ceili(maxf(a.x, b.x) + 260.0))
		for j in range(maxi(0, floori(minf(a.y, b.y) + 200.0)), mini(H, ceili(maxf(a.y, b.y) + 220.0))):
			for i in range(x0, x1):
				var p := Vector2(i - 249.5, j - 209.5)
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				var off := p - Geometry2D.get_closest_point_to_segment(p, a, b)
				if d < far[j * W + i]:
					far[j * W + i] = d
					# Signed by side, so the lane line between two texels still reads as zero.
					road.set_pixel(i, j, Color(-d if (off.y if eastwest > 0.5 else off.x) < 0.0 else d, eastwest, 0.0))
	var layers: Array = [Image.create(W, H, false, Image.FORMAT_RGBF), Image.create(W, H, false, Image.FORMAT_RGBF)]
	var vice := root.has_meta("vice_screen_spill")
	for light in _lights(root):
		var at: Vector3 = light[0]
		var color: Color = light[1]
		var reach: float = light[2]
		var image: Image = layers[1 if at.y < -0.5 else 0]
		var cx := floori(at.x + 250.0)
		var cz := floori(at.z + 210.0)
		for j in range(maxi(0, cz - int(reach)), mini(H, cz + int(reach) + 1)):
			for i in range(maxi(0, cx - int(reach)), mini(W, cx + int(reach) + 1)):
				var k := 1.0 - Vector2(i - cx, j - cz).length() / reach
				if k > 0.0:
					var old := image.get_pixel(i, j)
					var add := color * (k * k * 0.7)
					if vice:
						# Preserve hue and surface contrast under groups of bright signs.
						var sum := old + add
						image.set_pixel(i, j, sum)
						continue
					image.set_pixel(i, j, Color(minf(old.r + add.r, 1.3), minf(old.g + add.g, 1.3), minf(old.b + add.b, 1.3)))
	if vice:
		for image: Image in layers:
			for j in H:
				for i in W:
					var pixel := image.get_pixel(i, j)
					image.set_pixel(i, j, pixel / (1.0 + pixel.v * 1.24))
	# Rooms are not the street: their own small glows would stack up and the pavement's spill
	# would light them, so the baked light is nearly put out inside each.
	for room: Rect2 in root.get_meta("indoors", []):
		for j in range(maxi(0, floori(room.position.y + 210.0)), mini(H, ceili(room.end.y + 210.0))):
			for i in range(maxi(0, floori(room.position.x + 250.0)), mini(W, ceili(room.end.x + 250.0))):
				var lit: Color = layers[0].get_pixel(i, j)
				layers[0].set_pixel(i, j, Color(lit.r * 0.18, lit.g * 0.18, lit.b * 0.18))
	BuildClock.end()
	return [ImageTexture.create_from_image(road), ImageTexture.create_from_image(layers[0]), ImageTexture.create_from_image(layers[1])]

# Every solid and trim box that does not glow gets a surface chosen by its shape. `roads` are the
# vehicle routes ([x0, z0, x1, z1]), painted onto the ground.
static func dress(root: Node3D, theme: String, roads: PackedVector4Array = PackedVector4Array()) -> void:
	BuildClock.begin("materials: dress")
	var t: Dictionary = THEMES[theme]
	var maps := _bake(root, roads)
	var used := {}
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat := piece.material_override as StandardMaterial3D
		if mat == null or mat.emission_enabled or not piece.mesh is BoxMesh or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var size: Vector3 = (piece.mesh as BoxMesh).size
		var at := piece.position
		if piece.get_parent() != root:
			at += (piece.get_parent() as Node3D).position
		var top := at.y + size.y * 0.5
		var tint := mat.albedo_color * float(t.lift)
		tint.a = 1.0
		var mode := 2
		var variant := 0
		if size.x * size.z >= 60.0 and minf(size.x, size.z) >= 2.0 and (absf(top) <= 0.05 or (top < -4.0 and size.y <= 2.5)):
			mode = 0
			tint = t.street
		elif t.facades and not piece.get_parent().has_meta("modelled_facade") and size.y >= 9.0 and maxf(size.x, size.z) >= 8.0:
			mode = 1
			variant = int(piece.get_meta("facade_variant", posmod(int(at.x * 0.37) + int(at.z * 0.73), 6 if theme == "lowline" else 3)))
		elif mat.metallic >= 0.5 and minf(size.x, size.z) <= 8.0:
			mode = 3
			tint = tint.lerp(Color(0.62, 0.64, 0.70), 0.35)
		var skin := _material(tint, mode, theme, variant)
		used[skin] = true
		piece.material_override = skin
	for skin: ShaderMaterial in used:
		skin.set_shader_parameter("has_roads", not roads.is_empty())
		skin.set_shader_parameter("road_map", maps[0])
		skin.set_shader_parameter("glow_street", maps[1])
		skin.set_shader_parameter("glow_under", maps[2])
	BuildClock.end()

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
