extends RefCounted
# Deck 16's surfaces, drawn here: futuristic plating with neon lines. The importer asks this for
# every material instead of loading the original game's textures, so none of those end up in the
# scene. A texture's name is only used to tell a floor from a wall from a light; the level's own
# UVs decide where each tile falls.

const SIZE := 256
const CYAN := Color(0.05, 0.85, 1.0)
const MAGENTA := Color(1.0, 0.08, 0.62)
const ACID := Color(0.45, 1.0, 0.12)
const AMBER := Color(1.0, 0.5, 0.06)

# kind: [plate colour, panels across, panels down, neon colour, neon layout, neon strength]
# Neon is an accent, not the surface: floors, walls and ceilings are plain plating, and the glow is
# kept to trims, the foot of a base, pillars, crate frames and lamps.
const KINDS := {
	"floor": [Color(0.34, 0.35, 0.40), 2, 2, CYAN, "none", 0.0],
	"wall": [Color(0.29, 0.28, 0.37), 2, 3, MAGENTA, "low", 0.65],
	"base": [Color(0.26, 0.28, 0.35), 2, 2, CYAN, "low", 0.8],
	"trim": [Color(0.40, 0.41, 0.47), 4, 1, MAGENTA, "middle", 1.0],
	"ceiling": [Color(0.17, 0.17, 0.23), 3, 3, MAGENTA, "none", 0.0],
	"crate": [Color(0.36, 0.33, 0.40), 1, 1, AMBER, "frame", 0.7],
	"pillar": [Color(0.33, 0.33, 0.43), 1, 4, MAGENTA, "spine", 0.9],
	"light": [Color(0.55, 0.78, 0.88), 1, 4, CYAN, "lamp", 1.3],
	"window": [Color(0.26, 0.16, 0.30), 3, 3, MAGENTA, "lamp", 0.6],
}

# Kinds that are bare metal, and how each is finished.
const METAL := {"floor": "tread", "trim": "brushed", "pillar": "brushed", "crate": "brushed", "base": "brushed"}

# Brightness of a metal tile at (u, v), and how high the surface stands there.
static func _metal(finish: String, u: float, v: float, noise: FastNoiseLite) -> Vector2:
	if finish == "tread":
		# Diamond plate: short raised bars, turning a quarter from each square to the next.
		var cell := Vector2(u * 8.0, v * 8.0)
		var p := Vector2(fposmod(cell.x, 1.0) - 0.5, fposmod(cell.y, 1.0) - 0.5).rotated(PI * 0.25)
		if (floori(cell.x) + floori(cell.y)) % 2 == 0:
			p = Vector2(p.y, p.x)
		var bar := 1.0 - smoothstep(0.7, 1.0, Vector2(p.x / 0.42, p.y / 0.11).length())
		return Vector2(1.25 + 0.3 * bar + 0.14 * noise.get_noise_2d(u * 900.0, v * 40.0), 0.35 + 0.65 * bar)
	# Brushed: fine streaks along one way, under two broad soft highlights.
	var streak := 0.22 * noise.get_noise_2d(u * 12.0, v * 2200.0) + 0.12 * noise.get_noise_2d(u * 40.0, v * 900.0)
	var sheen := 0.55 * pow(maxf(0.0, sin((u * 0.7 + v) * TAU)), 4.0)
	return Vector2(1.35 + streak + sheen, 1.0)

static func kind_of(tex_name: String) -> String:
	var n := tex_name.to_lower()
	if n.contains("lit") or n.contains("light") or n.contains("panel"):
		return "light"
	if n.contains("window"):
		return "window"
	if n.contains("flr"):
		return "floor"
	if n.contains("clg") or n.contains("ceil"):
		return "ceiling"
	if n.contains("box"):
		return "crate"
	if n.contains("plr"):
		return "pillar"
	if n.contains("trm"):
		return "trim"
	if n.contains("bs") or n.contains("base"):
		return "base"
	return "wall"

static func _lit(layout: String, u: float, v: float) -> bool:
	match layout:
		"edge":
			return minf(u, 1.0 - u) < 0.009 or minf(v, 1.0 - v) < 0.009
		"low":
			return absf(v - 0.86) < 0.012
		"middle":
			return absf(v - 0.5) < 0.035
		"frame":
			return absf(minf(minf(u, 1.0 - u), minf(v, 1.0 - v)) - 0.07) < 0.016
		"spine":
			return absf(u - 0.5) < 0.025
		"lamp":
			return minf(u, 1.0 - u) > 0.12 and fposmod(v * 4.0, 1.0) > 0.18 and fposmod(v * 4.0, 1.0) < 0.82
	return false

static func _tile(mat: StandardMaterial3D, kind: String, cache: Dictionary) -> void:
	var key := "skin:" + kind
	if not cache.has(key):
		var spec: Array = KINDS[kind]
		var base: Color = spec[0]
		var cols: int = spec[1]
		var rows: int = spec[2]
		var neon: Color = spec[3]
		var rng := RandomNumberGenerator.new()
		rng.seed = kind.hash()
		var noise := FastNoiseLite.new()
		noise.seed = kind.hash()
		noise.frequency = 0.025
		var tones: Array[float] = []
		for i in cols * rows:
			tones.append(rng.randf_range(0.78, 1.14))
		var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		var glow := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		var bump := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for y in SIZE:
			var v := (y + 0.5) / SIZE
			for x in SIZE:
				var u := (x + 0.5) / SIZE
				var pu := fposmod(u * cols, 1.0)
				var pv := fposmod(v * rows, 1.0)
				var edge := minf(minf(pu, 1.0 - pu) * SIZE / cols, minf(pv, 1.0 - pv) * SIZE / rows)
				var h := clampf(edge / 3.5, 0.0, 1.0)
				var tone: float = tones[mini(int(v * rows), rows - 1) * cols + mini(int(u * cols), cols - 1)]
				var grime := 0.84 + 0.26 * noise.get_noise_2d(x * 2.5, y * 0.7) + 0.14 * noise.get_noise_2d(x, y)
				var k := tone * grime * lerpf(0.32, 1.0, h)
				var c := Color(base.r * k, base.g * k, base.b * k)
				var e := Color.BLACK
				if METAL.has(kind):
					var finish := _metal(METAL[kind], u, v, noise)
					c = Color(c.r * finish.x, c.g * finish.x, c.b * finish.x)
					h *= finish.y
				if _lit(spec[4], u, v):
					c = neon.lerp(Color.WHITE, 0.3)
					e = neon
					h = 1.0
				albedo.set_pixel(x, y, c)
				glow.set_pixel(x, y, e)
				bump.set_pixel(x, y, Color(h, h, h))
		bump.bump_map_to_normal_map(2.2)
		var made: Array = []
		for image: Image in [albedo, glow, bump]:
			image.generate_mipmaps()
			made.append(ImageTexture.create_from_image(image))
		cache[key] = made
	var maps: Array = cache[key]
	mat.albedo_texture = maps[0]
	mat.normal_enabled = true
	mat.normal_texture = maps[2]
	mat.roughness = 0.5
	mat.metallic = 0.25
	if METAL.has(kind):
		# Shiny, but not a full mirror: these rooms have little sky to reflect.
		mat.roughness = 0.22
		mat.metallic = 0.6
		mat.metallic_specular = 0.9
	if float(KINDS[kind][5]) > 0.0:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		mat.emission = Color.BLACK
		mat.emission_texture = maps[1]
		mat.emission_energy_multiplier = KINDS[kind][5]

static func material(tex_name: String, surf: Dictionary, cache: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bool(surf.get("two_sided", false)):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if bool(surf.get("masked", false)):
		# A grating: steel bars with the gaps cut out.
		var grate := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				grate.set_pixel(x, y, Color(0.38, 0.40, 0.55, 1.0 if x % 16 < 4 or y % 16 < 4 else 0.0))
		grate.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(grate)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	elif bool(surf.get("translucent", false)):
		var slime := tex_name == "Goop3"
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.32, 0.85, 0.08, 0.80) if slime else Color(CYAN, 0.45)
		mat.roughness = 0.12
		mat.emission_enabled = true
		mat.emission = ACID if slime else CYAN
		mat.emission_energy_multiplier = 1.0
	else:
		if bool(surf.get("modulated", false)):
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		_tile(mat, kind_of(tex_name), cache)
	if bool(surf.get("unlit", false)):
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

# The level's lamps keep their places, ranges and strengths and take a neon colour, in districts.
static func lamp_color(pos: Vector3) -> Color:
	var district := posmod(floori(pos.x / 22.0) + floori(pos.z / 22.0), 2)
	return (CYAN if district == 0 else MAGENTA).lerp(Color.WHITE, 0.72)
