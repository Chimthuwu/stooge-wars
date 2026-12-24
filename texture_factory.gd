extends RefCounted

# Shared immutable textures; materials remain independent for animated effects.
const SIZE := 256
static var surfaces: Dictionary = {}
static var skies: Dictionary = {}
static var sprites: Dictionary = {}
static var quake_surfaces: Dictionary = {}

# Shared RGBA sprites, generated deterministically and used by unshaded quads.
static func sprite(kind: String) -> ImageTexture:
	if sprites.has(kind):
		return sprites[kind]
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(256):
			var p := Vector2((x - 127.5) / 128.0, (y - 127.5) / 128.0)
			var r := p.length()
			var angle := atan2(p.y, p.x)
			var noise := float((x * 37 + y * 71 + x * y * 13) % 31) / 31.0
			var color := Color.WHITE
			var alpha := 0.0
			if kind.begins_with("hud_"):
				var art := _hud_pixel(kind, x, y)
				color = art
				alpha = art.a
			elif kind == "drum":
				var art := _hud_pixel("hud_drum", x, y)
				color = art
				alpha = art.a
			elif kind == "shard":
				var edge := 0.67 - absf(p.y) * 0.48 + sin(p.y * 23.0) * 0.09
				if absf(p.x) < edge and absf(p.y) < 0.85:
					alpha = 1.0
					color = Color(1.0, 0.78, 0.32) if p.x < -0.12 else Color(0.72, 0.23, 0.06)
			elif kind == "spark":
				alpha = clampf((1.0 - absf(p.x) * 3.4 - absf(p.y) * 0.9) * 4.0, 0.0, 1.0)
				color = Color(1.0, 0.55, 0.12).lerp(Color.WHITE, clampf(1.0 - r * 3.0, 0.0, 1.0))
			elif kind == "hook":
				var stem := absf(p.x) < 0.12 and p.y > -0.15 and p.y < 0.75
				var prongs := p.y < 0.15 and p.y > -0.75 and (absf(p.x) < 0.09 or absf(absf(p.x) - (0.15 - p.y * 0.55)) < 0.09)
				if stem or prongs:
					alpha = 1.0
					color = Color(0.517, 0.152, 0.068) if p.x > 0.0 else Color(0.906, 0.871, 0.81)
			elif kind == "cyan_flash" or kind == "amber_flash":
				var rays := pow(absf(cos(angle * 4.0)), 7.0)
				alpha = clampf((1.0 - r) * (0.18 + rays * 3.5) + exp(-r * 5.0), 0.0, 1.0)
				color = Color(0.68, 0.2, 0.09) if kind == "cyan_flash" else Color(1.0, 0.50, 0.12)
				color = color.lerp(Color.WHITE, exp(-r * 4.0))
			elif kind == "glow" or kind == "tracer":
				alpha = pow(maxf(0.0, 1.0 - (absf(p.y) if kind == "tracer" else r)), 2.5)
			elif kind == "fireball":
				var edge := r + sin(angle * 7.0 + r * 14.0) * 0.12 + (noise - 0.5) * 0.18
				alpha = clampf((1.0 - edge) * 4.0, 0.0, 1.0)
				color = Color(1.0, 0.22, 0.025).lerp(Color(1.0, 0.91, 0.48), clampf(1.0 - r * 1.3, 0.0, 1.0))
			elif kind == "smoke":
				var edge := r + sin(angle * 6.0) * 0.1 + (noise - 0.5) * 0.12
				alpha = clampf((1.0 - edge) * 2.2, 0.0, 0.78)
				color = Color(0.20, 0.16, 0.14)
			else:
				var edge := r + sin(angle * 9.0) * 0.10 + (noise - 0.5) * 0.12
				alpha = clampf((1.0 - edge) * 2.5, 0.0, 1.0) * (0.78 if kind == "scorch" else 0.95)
				color = Color(0.009, 0.008, 0.007).lerp(Color(0.12, 0.075, 0.045), clampf(r + (noise - 0.5) * 0.35, 0.0, 1.0))
			image.set_pixel(x, y, Color(color.r, color.g, color.b, alpha))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	sprites[kind] = texture
	return texture

# Flat, deterministic pixel illustrations, with transparent space around the silhouette.
static func _hud_pixel(kind: String, x: int, y: int) -> Color:
	var clear := Color(0, 0, 0, 0)
	var iron := Color(0.158, 0.152, 0.141)
	var steel := Color(0.351, 0.337, 0.314)
	var bronze := Color(0.65, 0.39, 0.18)
	var cyan := Color(0.68, 0.2, 0.09)
	var amber := Color(1.0, 0.57, 0.16)
	if kind == "hud_drum":
		if x > 42 and x < 214 and y > 78 and y < 207:
			if x < 51 or x > 204 or y < 88 or y > 197:
				return bronze
			if y > 170 or x % 38 < 7:
				return Color(0.30, 0.09, 0.045)
			return Color(0.72, 0.14, 0.055) if y > 100 else amber
		for center in [76, 128, 180]:
			if abs(x - center) < 18 and y > 47 and y <= 80:
				return Color(1.0, 0.78, 0.36) if y < 58 else bronze
	elif kind == "hud_health":
		if (x >= 93 and x < 163 and y >= 35 and y < 221) or (x >= 35 and x < 221 and y >= 93 and y < 163):
			return Color(0.928, 0.892, 0.83) if x > 43 and y > 43 else cyan
	elif kind == "hud_ammo":
		if x >= 82 and x < 174 and y >= 54 and y < 215:
			return bronze if y > 176 or x < 96 else (Color(1.0, 0.87, 0.48) if x < 108 else amber)
		if y >= 25 and y < 54 and abs(x - 128) < (y - 20):
			return steel
	elif kind == "hud_frag":
		var d := Vector2(x - 128, y - 128).length()
		if (d > 72 and d < 91) or (abs(x - 128) < 10 and abs(y - 128) < 115) or (abs(y - 128) < 10 and abs(x - 128) < 115):
			return amber if d > 84 else bronze
		if d < 28:
			return Color(0.85, 0.91, 0.91)
	elif kind == "hud_emblem":
		if y > 30 and y < 218 and abs(x - 128) < (218 - y) * 0.55:
			if abs(x - 128) < 14 or (y > 80 and y < 101):
				return cyan
			return bronze if abs(x - 128) > (218 - y) * 0.40 else iron
	elif kind == "hud_flak":
		if x > 20 and x < 100 and y > 120 and y < 152 and x + y > 152:
			return steel
		if x > 62 and x < 92 and y >= 145 and y < 202 and x + y < 265:
			return iron
		if Vector2(x - 132, y - 157).length() < 30:
			return amber if Vector2(x - 132, y - 157).length() > 19 else bronze
		if x > 82 and x < 176 and y > 94 and y < 151:
			return steel if y < 104 else iron
		if x >= 163 and x < 238 and y > 98 and y < 143:
			return bronze if x > 219 or x < 181 else steel
		if x > 175 and x < 219 and y >= 144 and y < 158:
			return bronze
	elif kind == "hud_rifle" or kind == "hud_launcher":
		var launcher := kind == "hud_launcher"
		# Muzzle points right; stock and grip anchor the left.
		if x > 20 and x < 106 and y > 116 and y < 151 and x + y > 150:
			return steel
		if x > 57 and x < 90 and y >= 145 and y < 203 and x + y < 265:
			return iron
		if x > 77 and x < 176 and y > 96 and y < 158:
			if y < 104 or y > 149:
				return steel
			if x > 107 and x < 153 and y > 113 and y < 130:
				return amber if launcher else cyan
			return iron
		if x >= 165 and x < 238 and y > (90 if launcher else 109) and y < (154 if launcher else 140):
			if x > 224:
				return steel
			if launcher:
				return bronze if x < 183 else iron
			return bronze if x % 17 < 5 else steel
		if launcher and Vector2(x - 135, y - 160).length() < 29:
			return bronze if Vector2(x - 135, y - 160).length() > 18 else iron
	return clear

static func surface(kind: String) -> Dictionary:
	if surfaces.has(kind):
		return surfaces[kind]
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in range(SIZE):
		for x in range(SIZE):
			var noise := float((x * 37 + y * 71 + x * y * 13) % 29) / 29.0
			var h := 0.52 + (noise - 0.5) * 0.08
			var tint := Color(0.80, 0.82, 0.83)
			var px := x % 128
			var py := y % 128
			if kind == "panel" or kind == "clean":
				var edge := minf(minf(px, 127 - px), minf(py, 127 - py))
				if edge < 4:
					h = 0.07
				elif edge < 9:
					h = 0.80
				var rivet_x := minf(abs(x % 32 - 8), abs(x % 32 - 24))
				var rivet_y := minf(abs(py - 10), abs(py - 117))
				if rivet_x * rivet_x + rivet_y * rivet_y < 12:
					h = 1.0
				var rust := maxf(0.0, sin(float(x) * 0.19) * sin(float(x) * 0.051 + 1.0)) * (0.36 if py > 20 else 0.10)
				if kind == "clean":
					rust = 0.0
				tint = Color(0.78 + rust, 0.80 - rust * 0.65, 0.79 - rust)
			elif kind == "tread":
				var tx := x % 32 - 16
				var ty := y % 32 - 16
				if abs(tx + ty) < 4 and abs(tx - ty) < 14:
					h = 0.98
				elif abs(tx + ty) < 6 and abs(tx - ty) < 16:
					h = 0.12
			elif kind == "bronze":
				var corrosion := maxf(0.0, sin(x * 0.11) * sin(y * 0.09)) * 0.22
				tint = Color(0.95 - corrosion, 0.75 - corrosion * 0.35, 0.53 - corrosion * 0.15)
				if x % 64 < 3:
					h = 0.08
				elif x % 64 < 6:
					h = 0.85
			elif kind == "hazard":
				tint = Color(0.94, 0.66, 0.24) if ((x + y) % 64) < 32 else Color(0.119, 0.114, 0.106)
				var chip := ((x * 17 + y * 31 + x * y * 3) % 53) < 5
				if chip:
					tint = Color(0.18, 0.16, 0.13)
					h = 0.22
				tint *= 0.76 + noise * 0.24
			elif kind == "grime":
				var streak := maxf(0.0, sin(x * 0.17) * sin(x * 0.043))
				tint = Color(0.76 + streak * 0.16, 0.76 - streak * 0.24, 0.72 - streak * 0.28)
			else:
				h += sin(float(y) * 1.7) * 0.09
			var shade := clampf(0.46 + h * 0.65 + noise * 0.07, 0.0, 1.0)
			image.set_pixel(x, y, tint * shade)
			heights.set_pixel(x, y, Color(h, h, h))
	var normal := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in range(SIZE):
		for x in range(SIZE):
			var dx := heights.get_pixel((x + 1) % SIZE, y).r - heights.get_pixel((x + SIZE - 1) % SIZE, y).r
			var dy := heights.get_pixel(x, (y + 1) % SIZE).r - heights.get_pixel(x, (y + SIZE - 1) % SIZE).r
			var n := Vector3(-dx * 1.3, dy * 1.3, 1.0).normalized()
			normal.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	image.generate_mipmaps()
	normal.generate_mipmaps(true)
	var result := {"albedo": ImageTexture.create_from_image(image), "normal": ImageTexture.create_from_image(normal)}
	surfaces[kind] = result
	return result

static func sky(choice: int) -> ImageTexture:
	if skies.has(choice):
		return skies[choice]
	var image := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(512):
			var u := float(x) / 512.0
			var v := float(y) / 256.0
			var clouds := 0.5 + 0.25 * sin(u * TAU * 3.0 + sin(v * 19.0)) + 0.25 * sin(u * TAU * 7.0 - v * 27.0)
			var horizon := exp(-absf(v - 0.5) * 17.0)
			var color: Color
			if choice == 0:
				color = Color(0.045, 0.043, 0.04) + Color(0.133, 0.128, 0.119) * clouds * (1.0 - v * 0.5) + Color(0.55, 0.17, 0.045) * horizon
			elif choice == 1:
				color = Color(0.035, 0.018, 0.022) + Color(0.19, 0.055, 0.025) * clouds + Color(0.38, 0.09, 0.018) * horizon
			elif choice == 3:
				var band := pow(maxf(0.0, 0.5 + 0.5 * sin(u * TAU * 3.0 + v * 11.0 + sin(u * TAU * 5.0))), 3.0) * exp(-absf(v - 0.36) * 5.0)
				color = Color(0.011, 0.01, 0.008) + Color(0.111, 0.107, 0.1) * band * clouds + Color(0.106, 0.102, 0.095) * horizon
				if (x * 1973 + y * 9277 + x * y * 37) % 3067 < 3:
					color += Color(0.748, 0.72, 0.669)
			elif choice == 4:
				var murk := 0.5 + 0.25 * sin(u * TAU * 3.0 + sin(v * 19.0)) + 0.25 * sin(u * TAU * 6.0 - v * 23.0)
				color = Color(0.062, 0.07, 0.046) + Color(0.156, 0.162, 0.101) * murk * (1.0 - v * 0.35)
				color += Color(0.048, 0.052, 0.03) * exp(-absf(v - 0.5) * 17.0)
			else:
				var nebula := pow(maxf(0.0, sin(u * TAU * 2.0 + v * 7.0) * 0.5 + 0.5), 4.0) * exp(-absf(v - 0.38) * 5.0)
				color = Color(0.013, 0.012, 0.012) + Color(0.124, 0.12, 0.111) * nebula * clouds
				if (x * 1973 + y * 9277 + x * y * 37) % 2053 < 3:
					color += Color(0.767, 0.737, 0.686)
			color *= (0.48 + 0.52 * v) * (0.82 + clouds * 0.25)
			if choice != 4:
				color += (Color(0.185, 0.178, 0.165) if choice >= 2 else Color(0.28, 0.07, 0.015)) * exp(-absf(v - 0.52) * 65.0)
			image.set_pixel(x, y, color)
	var texture := ImageTexture.create_from_image(image)
	skies[choice] = texture
	return texture

static var dust: ImageTexture

# Pitted grey ground for the moon: speckle and many small craters, tiling.
static func moon_dust() -> ImageTexture:
	if dust:
		return dust
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var image := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in range(256):
		for x in range(256):
			var shade := 0.86 + rng.randf_range(-0.09, 0.09) + 0.05 * sin(x * TAU / 64.0) * sin(y * TAU / 85.333)
			image.set_pixel(x, y, Color(shade, shade, shade))
	for i in 130:
		var middle := Vector2(rng.randf() * 256.0, rng.randf() * 256.0)
		var radius := 2.0 + pow(rng.randf(), 3.0) * 20.0
		var reach := ceili(radius * 1.3)
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var d := Vector2(dx, dy).length() / radius
				if d > 1.3:
					continue
				var x := posmod(int(middle.x) + dx, 256)
				var y := posmod(int(middle.y) + dy, 256)
				# Shadowed on one side inside, bright round the lip.
				var change := (dx + dy) / radius * 0.17 - 0.07 if d < 0.85 else 0.16 * maxf(0.0, 1.0 - absf(d - 1.0) * 4.0)
				var shade := clampf(image.get_pixel(x, y).r + change, 0.3, 1.0)
				image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	dust = ImageTexture.create_from_image(image)
	return dust

static func quake_surface(kind: String) -> ImageTexture:
	if quake_surfaces.has(kind):
		return quake_surfaces[kind]
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var mortar := Color(0.20, 0.18, 0.16)
	var brick_palette := [Color(0.40, 0.22, 0.15), Color(0.34, 0.19, 0.13), Color(0.46, 0.27, 0.18)]
	for y in range(64):
		for x in range(64):
			var h := (x * 37 + y * 71 + x * y * 13) % 97
			var color := Color(0.25, 0.24, 0.23)
			match kind:
				"brick":
					var row := y / 8
					var local_y := y % 8
					var bx := (x + (8 if row % 2 else 0)) % 16
					var block_hash := ((x / 16) * 53 + row * 29 + (row % 2) * 11) % 3
					if local_y == 0 or bx == 0:
						color = mortar
					else:
						color = brick_palette[block_hash]
						if local_y == 1: color = color.lightened(0.12)
				"stone":
					var bx := x / 32
					var by := y / 32
					var block := (bx * 17 + by * 31) % 4
					var stone_palette := [Color(0.36, 0.34, 0.31), Color(0.32, 0.31, 0.29), Color(0.40, 0.37, 0.33), Color(0.31, 0.32, 0.26)]
					color = mortar if x % 32 == 0 or y % 32 == 0 else stone_palette[block]
					if x % 32 < 3 and y % 32 < 3: color = color.lightened(0.22)
				"floor":
					var flag := ((x / 16) * 7 + (y / 16) * 13) % 3
					var floor_palette := [Color(0.25, 0.24, 0.23), Color(0.28, 0.27, 0.25), Color(0.22, 0.22, 0.21)]
					color = mortar if x % 16 == 0 or y % 16 == 0 else floor_palette[flag]
				"rust":
					color = Color(0.30, 0.27, 0.24)
					if y % 32 < 2: color = Color(0.12, 0.11, 0.10)
					elif h % 23 < 3: color = Color(0.55, 0.27, 0.10)
				"tech":
					color = Color(0.255, 0.246, 0.228)
					if x % 32 < 2 or y % 32 < 2: color = Color(0.132, 0.127, 0.118)
					elif y % 16 < 2: color = Color(0.612, 0.18, 0.081)
					elif x % 13 < 2 and y % 16 > 4: color = Color(0.124, 0.12, 0.111)
					if x > 51 and y < 13 and h % 3 == 0: color = Color(0.95, 0.24, 0.08)
				"wood", "crate":
					var plank := (x + h % 3) % 16
					color = Color(0.25, 0.12, 0.065) if plank < 2 else Color(0.30, 0.17, 0.09) * (0.82 + float(h % 22) / 100.0)
					if kind == "crate" and (x < 4 or x > 59 or y < 4 or y > 59 or abs(x - y) < 3 or abs(x + y - 63) < 3):
						color = Color(0.48, 0.29, 0.15)
				"trim":
					color = Color(0.24, 0.20, 0.16) if y % 16 > 12 else Color(0.58, 0.43, 0.27)
					if y % 16 == 0: color = Color(0.82, 0.64, 0.36)
				"lava":
					var vein := sin(float(x) * 0.29 + sin(float(y) * 0.21) * 2.0) + sin(float(y) * 0.34 + float(x) * 0.11)
					color = Color(0.12, 0.025, 0.008) if vein < 0.65 else Color(0.95, 0.20 + float(h % 35) / 100.0, 0.015)
					if vein > 1.45: color = Color(1.0, 0.72, 0.12)
				"slime":
					var vein := sin(float(x) * 0.24 + sin(float(y) * 0.17)) + sin(float(y) * 0.31)
					color = Color(0.067, 0.064, 0.06) if vein < 0.3 else Color(0.258, 0.409, 0.159)
			if kind != "lava" and kind != "slime":
				# Speckle, damp streaks and the odd crack, so no two blocks look stamped.
				var grain := 0.8 + float((x * 113 + y * 241 + x * y * 7) % 61) / 160.0
				if (x * 7) % 64 < 9:
					grain -= 0.22 * maxf(0.0, sin(y * TAU / 64.0 + x))
				if absi(x - 20 - int(sin(y * 0.55) * 3.0 + y * 0.4)) < 1 and y > 6 and y < 44:
					grain *= 0.55
				color = Color(color.r * grain, color.g * grain, color.b * grain)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	quake_surfaces[kind] = texture
	return texture

static var grime_texture: ImageTexture

# A ragged, blotchy dirt patch that fades out well before its edges.
static func grime() -> ImageTexture:
	if grime_texture:
		return grime_texture
	var noise := FastNoiseLite.new()
	noise.seed = 313
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2(x - 63.5, y - 63.5) / 64.0
			var blot := noise.get_noise_2d(x, y)
			var streak := noise.get_noise_2d(x * 5.0, y * 0.6)
			var alpha := clampf((1.0 - p.length() + blot * 0.9) * 1.4, 0.0, 1.0) * clampf(0.45 + blot * 1.4 + streak * 0.7, 0.0, 1.0)
			alpha *= clampf((1.0 - maxf(absf(p.x), absf(p.y))) * 4.0, 0.0, 1.0)
			var color := Color(0.012, 0.01, 0.008).lerp(Color(0.14, 0.07, 0.03), clampf(streak * 1.6, 0.0, 1.0))
			image.set_pixel(x, y, Color(color.r, color.g, color.b, alpha * 0.55))
	image.generate_mipmaps()
	grime_texture = ImageTexture.create_from_image(image)
	return grime_texture

# Joint profiles share the colour tile's exact period. The roughness and
# tangent-space normal textures are data, sampled without sRGB conversion.
static var masonry_maps := {}

static func masonry(kind: String) -> Array:
	if masonry_maps.has(kind):
		return masonry_maps[kind]
	var relief := Image.create(256, 256, false, Image.FORMAT_RF)
	var finish := Image.create(256, 256, false, Image.FORMAT_R8)
	var grid := Vector2i(128, 128) if kind == "stone" else Vector2i(64, 32 if kind == "brick" else 64)
	var grain := FastNoiseLite.new()
	grain.seed = 116
	grain.frequency = 0.18
	for y in 256:
		var dy := absi((y + grid.y / 2 - 2) % grid.y - grid.y / 2)
		var offset := 32 if kind == "brick" and (y / 32) % 2 else 0
		for x in 256:
			var dx := absi((x + offset + grid.x / 2 - 2) % grid.x - grid.x / 2)
			var n := grain.get_noise_2d(x,y)
			var top := smoothstep(1.0, 5.5, minf(dx, dy) + n)
			var h := top * 0.6 + n * (0.055 if kind == "floor" else 0.16)
			relief.set_pixel(x, y, Color(h, h, h))
			finish.set_pixel(x, y, Color(0.97 - top * (0.31 if kind == "floor" else 0.13) + n * 0.12, 0, 0))
	relief.bump_map_to_normal_map(2.5)
	relief.generate_mipmaps(true)
	finish.generate_mipmaps()
	masonry_maps[kind] = [ImageTexture.create_from_image(relief), ImageTexture.create_from_image(finish)]
	return masonry_maps[kind]
