extends RefCounted
# DUSTBOWL DIVIDE: sun-bleached canyon country split by a dry river, about 500 m by 420 m of play.
# Original layout, built for the hover car, the hover bike and people on foot.
#
#   x  west (-) to east (+), z  north (-) to south (+). Plain at 0 m.
#
#   -205 / +205  the two bases: walled compounds with a garage bay (1 car, 2 bikes each), a hall
#                with an inside stair to its roof, a sniper tower off the roof, an armoury, three gates
#   -9 m         the riverbed, winding north to south through the middle: the sunken lane. It ends
#                north in a plunge pool under the arch and fords out shallow (-3 m) in the south
#   +14 m        the north mesa and its road: two long ramps up, a natural rock arch over the gorge,
#                a cave stair up through the cliff on each side (on foot only), lookouts at the ends
#   +3 m         the broken dam across the middle: crest road with a 14 m breach to jump at boost
#                speed; the riverbed runs through the breach below, so a miss is not a death
#   south        badlands: buttes, hoodoos and a bike-wide slot, a track from base to base over the ford
#   mid          west: a ruined pump house, a water tower and a wind pump; east: a wrecked drilling rig
#                and its pump shed; in the river basin south of the dam, a buried stone head whose one
#                carved eye watches the dam
#
# Terrain is one HeightMapShape3D (2 m grid) with a matching mesh; strata on every steep face come
# from the rock shader (by world height), so cliffs need no per-layer geometry. Everything else is
# boxes and prisms batched per material and 130 m patch.

const Props := preload("res://destruction/props.gd")
const Builder := preload("res://arena_builder.gd")
const Navigation := preload("res://arena_navigation.gd")
const Eyes := preload("res://sky/eyes.gd")
const PortBars := preload("res://spaceport_bars.gd")
const PortExpansion := preload("res://port_expansion.gd")
const Civilians := preload("res://civilians.gd")

const STEP := 2.0
const HALF := 260.0
const SIDE := 261
const EDGE := Vector2(250.0, 208.0)
const DAM_STAIR_W := Vector2(2.0, 32.0)
const DAM_STAIR_E := Vector2(4.0, -31.0)
const BED_Y := -9.0
const MESA_Y := 14.0
const CREST_Y := 3.0
const VOID_Y := -16.0
const BASE_X := 205.0
const ARCH_Z := -172.0
const HEAD := Vector3(2.0, 0.0, 95.0)
const PUMP := Vector2(-100.0, -38.0)
const RIG := Vector2(100.0, 40.0)
const TUNNEL_X := 95.0
const PORT := Rect2(40, -122, 50, 42)
const TRENCH := Rect2(60, -120, 26, 12)
const MESA_RAMP_X := 150.0
const LOOKOUT := Vector2(205.0, -182.0)

# The river's centre line, north to south (x, z).
const RIVER := [Vector2(-5, -262), Vector2(-5, -196), Vector2(-7, -150), Vector2(12, -96),
	Vector2(-12, -42), Vector2(5, 0), Vector2(18, 44), Vector2(2, 95), Vector2(-14, 142),
	Vector2(0, 188), Vector2(4, 262)]

const SAND := Color(0.86, 0.72, 0.53)
const DUST := Color(0.78, 0.58, 0.40)
const MUD := Color(0.86, 0.72, 0.58)
const TRACK := Color(0.64, 0.50, 0.36)
const SLAB := Color(0.80, 0.78, 0.72)
const CONCRETE := Color(0.84, 0.79, 0.70)
const WORN := Color(0.70, 0.65, 0.57)
const STAIN := Color(0.50, 0.46, 0.40)
const RUST := Color(0.46, 0.22, 0.12)
const STEEL := Color(0.24, 0.23, 0.22)
const OCHRE := Color(0.78, 0.62, 0.28)
const CANVAS := Color(0.70, 0.62, 0.46)
const WOOD := Color(0.44, 0.32, 0.22)
const ROCK := Color(0.80, 0.64, 0.46)
const TEAM := [Color(0.34, 0.55, 0.58), Color(0.68, 0.30, 0.21)]

static var heights := PackedFloat32Array()
static var _corridor_list: Array = []
static var _butte_list: Array = []
static var _lanes: Array = []
static var _textures: Dictionary = {}

# ------------------------------------------------------------------ the look the game applies

static func grade() -> Dictionary:
	return {
		"sky_energy": 1.5,
		"ambient": Color(0.56, 0.47, 0.38),
		"fog": Color(0.66, 0.52, 0.38),
		"fog_density": 0.0021,
		"exposure": 1.05,
		"glow": 0.5,
		"light_a": Color(1.0, 0.74, 0.48),
		"light_energy": 2.1,
		# A low sun from the west-north-west: long shadows across the lanes.
		"light_rotation": Vector3(-25.0, -124.0, 0.0),
		# Bleached noon: the sand keeps its heat and the haze stays dusty, not grey.
		"identity": 0.55, "exposure_mul": 0.9, "key_mul": 0.9, "sky_mul": 0.62,
	}

# A hazy desert sky: pale blue overhead, amber at the horizon, the sun's glare where the key light is.
static func sky() -> Texture2D:
	if _textures.has("sky"):
		return _textures["sky"]
	var w := 512
	var h := 256
	var image := Image.create(w, h, false, Image.FORMAT_RGB8)
	var sun := Vector3(-0.75, 0.42, -0.5).normalized()
	for y in h:
		var v := (float(y) + 0.5) / h
		var polar := v * PI
		for x in w:
			var u := (float(x) + 0.5) / w
			var lon := (u - 0.5) * TAU
			var dir := Vector3(sin(lon) * sin(polar), cos(polar), -cos(lon) * sin(polar))
			var up := dir.y
			var col: Color
			if up >= 0.0:
				col = Color(1.0, 0.80, 0.56).lerp(Color(0.56, 0.64, 0.74), pow(clampf(up, 0.0, 1.0), 0.6))
				var streak := pow(maxf(0.0, sin(lon * 3.0 + sin(polar * 9.0) * 0.8) * sin(polar * 23.0 + lon)), 6.0) * smoothstep(0.02, 0.25, up) * (1.0 - smoothstep(0.4, 0.8, up))
				col = col.lerp(Color(1.0, 0.92, 0.82), streak * 0.35)
			else:
				col = Color(0.62, 0.47, 0.34).lerp(Color(0.40, 0.30, 0.22), clampf(-up * 3.0, 0.0, 1.0))
			var glare := maxf(0.0, dir.dot(sun))
			col += Color(1.0, 0.72, 0.40) * (pow(glare, 64.0) * 1.2 + pow(glare, 8.0) * 0.28)
			image.set_pixel(x, y, col)
	var texture := ImageTexture.create_from_image(image)
	_textures["sky"] = texture
	return texture

# ------------------------------------------------------------------ the height field

static func _smooth(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

static func _river(x: float, z: float) -> Vector3:
	var best := INF
	var zc := z
	var side := 1.0
	var p := Vector2(x, z)
	for i in RIVER.size() - 1:
		var a: Vector2 = RIVER[i]
		var b: Vector2 = RIVER[i + 1]
		if z < minf(a.y, b.y) - 70.0 or z > maxf(a.y, b.y) + 70.0:
			continue
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var c := a + ab * t
		var d := p.distance_to(c)
		if d < best:
			best = d
			zc = c.y
			side = 1.0 if ab.x * (p.y - a.y) - ab.y * (p.x - a.x) < 0.0 else -1.0
	return Vector3(best, zc, side)

# The river's centre x at a given z (the polyline is monotonic in z).
static func river_x(z: float) -> float:
	for i in RIVER.size() - 1:
		var a: Vector2 = RIVER[i]
		var b: Vector2 = RIVER[i + 1]
		if z >= a.y and z <= b.y:
			return lerpf(a.x, b.x, (z - a.y) / (b.y - a.y))
	return 0.0

static func _bed_half(zc: float, side: float) -> float:
	var w := 17.0 + 15.0 * exp(-pow((zc - 95.0) / 24.0, 2.0)) + 8.0 * exp(-pow((zc + 196.0) / 14.0, 2.0))
	w += 5.0 * _smooth(160.0, 185.0, zc)
	w += 1.3 * sin(zc * 0.13 + (0.0 if side > 0.0 else 2.1)) + 0.7 * sin(zc * 0.31 + side)
	return w

static func _bed_y(zc: float) -> float:
	return BED_Y + 6.0 * clampf((zc - 128.0) / 48.0, 0.0, 1.0)

static func _bank_k(zc: float) -> float:
	return lerpf(3.2, 0.24, _smooth(148.0, 172.0, zc))

static func mesa_edge(x: float) -> float:
	return -134.0 + 5.0 * sin(x * 0.027 + 0.6) + 3.0 * sin(x * 0.083 + 2.0)

static func _und(x: float, z: float) -> float:
	return 0.9 * sin(x * 0.043 + 1.3) * sin(z * 0.037 - 0.4) + 0.45 * sin((x + z) * 0.071) * cos(z * 0.052 - x * 0.023)

# 0 where the ground is laid flat (the compounds, the pump house, the rig), 1 in the open.
static func _und_mask(x: float, z: float) -> float:
	var m := 1.0
	for sx: float in [-1.0, 1.0]:
		var dx := absf(x - sx * BASE_X) - 52.0
		var dz := absf(z) - 54.0
		m = minf(m, clampf(maxf(dx, dz) / 22.0, 0.0, 1.0))
	m = minf(m, clampf((Vector2(x, z).distance_to(PUMP) - 26.0) / 14.0, 0.0, 1.0))
	m = minf(m, clampf((Vector2(x, z).distance_to(RIG) - 28.0) / 14.0, 0.0, 1.0))
	for sx: float in [-1.0, 1.0]:
		m = minf(m, clampf((Vector2(x, z).distance_to(Vector2(sx * TUNNEL_X, -126.0)) - 12.0) / 10.0, 0.0, 1.0))
	return m

static func _sd_box(p: Vector2, c: Vector2, half: Vector2, rot: float, r: float) -> float:
	var q := (p - c).rotated(-rot)
	var d := Vector2(absf(q.x), absf(q.y)) - half + Vector2(r, r)
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0) - r

static func buttes() -> Array:
	if not _butte_list.is_empty():
		return _butte_list
	# [centre x, centre z, half x, half z, rotation, height]
	var west := [
		[-205.0, 152.0, 26.0, 15.0, 0.25, 10.0],
		[-152.0, 182.0, 18.0, 11.0, -0.3, 9.0],
		[-84.0, 126.0, 11.0, 14.0, 0.0, 8.5],
		[-56.0, 126.0, 11.0, 14.0, 0.0, 7.5],
		[-88.0, 206.0, 30.0, 9.0, 0.05, 7.0],
		[-236.0, 196.0, 16.0, 14.0, 0.4, 12.0],
	]
	for b in west:
		_butte_list.append(b)
		# The east side is the west reflected, a little taller and turned the other way.
		_butte_list.append([-b[0], b[1] + 3.0, b[2], b[3], -b[4], b[5] + 1.0])
	return _butte_list

# Straight graded cuts and fills: [a, b, half width, shoulder, end taper]. They override the land.
static func corridors() -> Array:
	if not _corridor_list.is_empty():
		return _corridor_list
	var c: Array = []
	for sx: float in [-1.0, 1.0]:
		# Up onto the mesa.
		c.append([Vector3(sx * MESA_RAMP_X, 0.0, -80.0), Vector3(sx * MESA_RAMP_X, MESA_Y, -150.0), 8.0, 6.0, 6.0])
		# The cave stair's cleft: carved to the plain's level, the stair inside is built.
		var foot := mesa_edge(sx * TUNNEL_X)
		c.append([Vector3(sx * TUNNEL_X, 0.0, foot + 8.0), Vector3(sx * TUNNEL_X, 0.0, -168.0), 4.6, 1.0, 0.2])
	# The dam's two approaches and the flat ends its crest stands on.
	c.append([Vector3(-78.0, 0.0, 0.0), Vector3(-42.0, CREST_Y, 0.0), 7.5, 5.0, 6.0])
	c.append([Vector3(-42.0, CREST_Y, 0.0), Vector3(-26.0, CREST_Y, 0.0), 7.5, 3.0, 0.5])
	c.append([Vector3(88.0, 0.0, 0.0), Vector3(52.0, CREST_Y, 0.0), 7.5, 5.0, 6.0])
	c.append([Vector3(52.0, CREST_Y, 0.0), Vector3(36.0, CREST_Y, 0.0), 7.5, 3.0, 0.5])
	# Four ways down into the riverbed, cut into the banks.
	c.append([Vector3(-58.0, 0.0, -72.0), Vector3(-14.0, BED_Y, -57.0), 7.0, 4.0, 6.0])
	c.append([Vector3(58.0, 0.0, -66.0), Vector3(10.0, BED_Y, -84.0), 7.0, 4.0, 6.0])
	c.append([Vector3(56.0, 0.0, 32.0), Vector3(16.0, BED_Y, 24.0), 7.0, 4.0, 6.0])
	c.append([Vector3(-58.0, 0.0, 52.0), Vector3(-2.0, BED_Y, 68.0), 7.0, 4.0, 6.0])
	_corridor_list = c
	return c

static func height_at(x: float, z: float) -> float:
	# Level the port apron and cut the buried conduit in the same grid used by physics.
	var p := Vector2(x, z)
	if TRENCH.grow(0.01).has_point(p):
		return -4.6
	var grade_distance := maxf(absf(x - PORT.get_center().x) - PORT.size.x * 0.5, absf(z - PORT.get_center().y) - PORT.size.y * 0.5)
	var plain := _und(x, z) * _und_mask(x, z) * smoothstep(0.0, 6.0, grade_distance)
	var w := clampf((mesa_edge(x) - z) / 2.4, 0.0, 1.0)
	var land := lerpf(plain, MESA_Y, w)
	if z > 90.0:
		for b in buttes():
			var sd := _sd_box(Vector2(x, z), Vector2(b[0], b[1]), Vector2(b[2], b[3]), b[4], 4.0)
			if sd > 0.5:
				continue
			sd += 0.9 * sin(x * 0.31) * sin(z * 0.27)
			var top: float = b[5] + 0.5 * sin(x * 0.13 + z * 0.09)
			land = maxf(land, plain + clampf(-sd * 2.6, 0.0, top))
	var r := _river(x, z)
	var zc := r.y
	var carved := _bed_y(zc) + 0.3 * sin(x * 0.19 + 1.0) * sin(z * 0.15) + maxf(0.0, r.x - _bed_half(zc, r.z)) * _bank_k(zc)
	var h := minf(land, carved)
	for k in corridors():
		var a: Vector3 = k[0]
		var b: Vector3 = k[1]
		var half: float = k[2]
		var shoulder: float = k[3]
		var taper: float = k[4]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var length := ab.length()
		var dir := ab / length
		var rel := Vector2(x - a.x, z - a.z)
		var t := rel.dot(dir)
		if t < -taper or t > length + taper:
			continue
		var perp := absf(rel.x * dir.y - rel.y * dir.x)
		if perp > half + shoulder:
			continue
		var weight := clampf((half + shoulder - perp) / shoulder, 0.0, 1.0)
		if t < 0.0:
			weight *= clampf(1.0 + t / taper, 0.0, 1.0)
		elif t > length:
			weight *= clampf(1.0 - (t - length) / taper, 0.0, 1.0)
		var along := lerpf(a.y, b.y, clampf(t / length, 0.0, 1.0))
		h = lerpf(h, along, weight)
	var excess := maxf(absf(x) - EDGE.x, absf(z) - EDGE.y)
	if excess > 0.0:
		h = maxf(h, minf(-12.0 + excess * 7.0, 36.0 + 5.0 * sin(x * 0.047 + z * 0.031)))
	return h

static func _index(i: int, j: int) -> int:
	return i * SIDE + j

static func _compute_heights() -> void:
	if heights.size() == SIDE * SIDE:
		return
	heights.resize(SIDE * SIDE)
	for i in SIDE:
		var z := -HALF + i * STEP
		for j in SIDE:
			heights[_index(i, j)] = height_at(-HALF + j * STEP, z)

# The ground under a point, the way the collision shape triangulates it.
static func ground(x: float, z: float) -> float:
	_compute_heights()
	var fx := (x + HALF) / STEP
	var fz := (z + HALF) / STEP
	var j := clampi(floori(fx), 0, SIDE - 2)
	var i := clampi(floori(fz), 0, SIDE - 2)
	var u := clampf(fx - j, 0.0, 1.0)
	var v := clampf(fz - i, 0.0, 1.0)
	var h00 := heights[_index(i, j)]
	var h10 := heights[_index(i, j + 1)]
	var h01 := heights[_index(i + 1, j)]
	var h11 := heights[_index(i + 1, j + 1)]
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)

static func on_ground(x: float, z: float, lift: float = 0.2) -> Vector3:
	return Vector3(x, ground(x, z) + lift, z)

# ------------------------------------------------------------------ materials

static func _grain_texture() -> Texture2D:
	if _textures.has("grain"):
		return _textures["grain"]
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var u := TAU * x / size
			var v := TAU * y / size
			var s := 0.5 + 0.16 * sin(v * 9.0 + sin(u * 2.0) * 1.4) + 0.09 * sin(v * 23.0 + u * 3.0 + sin(u * 5.0)) \
				+ 0.07 * sin(u * 6.0 + v * 2.0) * sin(v * 5.0 - u) + 0.05 * sin(u * 31.0 + v * 17.0)
			var hash := float((x * 7919 + y * 104729 + x * y * 31) % 1009) / 1009.0
			s += (hash - 0.5) * 0.22
			image.set_pixel(x, y, Color(s, s, s))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_textures["grain"] = texture
	return texture

static func _concrete_texture() -> Texture2D:
	if _textures.has("concrete"):
		return _textures["concrete"]
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var u := TAU * x / size
			var v := TAU * y / size
			var s := 0.78 + 0.05 * sin(u * 3.0 + sin(v * 2.0)) * sin(v * 4.0) + 0.04 * sin(u * 11.0 + v * 7.0)
			# Board-form lines every quarter, tie holes, and long weather streaks.
			if y % 64 < 2:
				s -= 0.16
			if (x % 64 - 32) * (x % 64 - 32) + (y % 64 - 32) * (y % 64 - 32) < 5:
				s -= 0.3
			s -= 0.12 * maxf(0.0, sin(u * 5.0 + sin(u * 13.0))) * (0.5 + 0.5 * sin(v))
			var hash := float((x * 7919 + y * 104729 + x * y * 31) % 1009) / 1009.0
			s += (hash - 0.5) * 0.12
			image.set_pixel(x, y, Color(s, s, s))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_textures["concrete"] = texture
	return texture

static func _rust_texture() -> Texture2D:
	if _textures.has("rust"):
		return _textures["rust"]
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var u := TAU * x / size
			var v := TAU * y / size
			var s := 0.75 + 0.12 * sin(u * 2.0 + sin(v * 3.0) * 2.0) * sin(v * 3.0 + u) + 0.08 * sin(u * 9.0 + v * 6.0)
			# Corrugation.
			s += 0.1 * sin(u * 16.0)
			var hash := float((x * 7919 + y * 104729 + x * y * 31) % 1009) / 1009.0
			s += (hash - 0.5) * 0.18
			image.set_pixel(x, y, Color(s, s, s))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_textures["rust"] = texture
	return texture

const ROCK_SHADER := """
shader_type spatial;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.09;
uniform float steep_from = 0.55;
uniform float side_tint = 0.0;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + 3.1) * 43758.5453);
}

// Sedimentary layers: formations a few metres thick, each its own hue, split into thin beds that
// differ a little in shade, with dark desert varnish running down from the cliff tops.
vec3 strata(float y, vec2 xz) {
	float warp = sin(xz.x * 0.031 + xz.y * 0.017) * 1.4 + sin(xz.y * 0.053 - xz.x * 0.011) * 0.8;
	float yy = y + warp;
	float formation = floor(yy / 4.3);
	float f = hash1(formation);
	vec3 red = vec3(0.66, 0.36, 0.24);
	vec3 ochre = vec3(0.80, 0.58, 0.37);
	vec3 cream = vec3(0.88, 0.80, 0.66);
	vec3 rust = vec3(0.56, 0.35, 0.24);
	vec3 c = mix(red, ochre, smoothstep(0.2, 0.5, f));
	c = mix(c, cream, smoothstep(0.66, 0.86, f));
	c = mix(c, rust, smoothstep(0.93, 0.99, f));
	// The next formation bleeds into this one over its top metre.
	float g = hash1(formation + 1.0);
	vec3 next = mix(mix(red, ochre, smoothstep(0.2, 0.5, g)), cream, smoothstep(0.66, 0.86, g));
	c = mix(c, next, smoothstep(3.3, 4.3, fract(yy / 4.3) * 4.3) * 0.5);
	// Thin beds.
	float bed = floor(yy / 0.62);
	c *= 0.9 + 0.16 * hash1(bed + 17.0);
	float seam = fract(yy / 0.62);
	c *= 0.93 + 0.07 * smoothstep(0.0, 0.12, seam);
	// Varnish streaks: dark, vertical, strongest high on the face.
	float streak = sin(xz.x * 0.73 + sin(xz.y * 0.29) * 2.3) * sin(xz.y * 0.61 + xz.x * 0.17);
	streak = smoothstep(0.55, 0.95, streak) * smoothstep(-6.0, 8.0, y);
	c *= 1.0 - 0.22 * streak;
	// Lower down the rock is redder and darker; up top it bleaches.
	c *= mix(vec3(0.9, 0.8, 0.76), vec3(1.05, 1.03, 1.0), clamp((y + 10.0) / 30.0, 0.0, 1.0));
	return c;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float gx = texture(grain, wpos.zy * scale * vec2(1.0, 2.6)).r;
	float gy = texture(grain, wpos.xz * scale).r;
	float gz = texture(grain, wpos.xy * scale * vec2(1.0, 2.6)).r;
	float g = gx * w.x + gy * w.y + gz * w.z;
	float steep = 1.0 - smoothstep(steep_from, steep_from + 0.22, n.y);
	vec3 side = strata(wpos.y, wpos.xz) * mix(vec3(1.0), COLOR.rgb * 1.3, side_tint);
	vec3 col = mix(COLOR.rgb, side, steep);
	// Break the regular grain across the flats with wind-scoured ripples.
	float drift = texture(grain, wpos.xz * 0.013 + vec2(0.19, 0.41)).r;
	float ripple = sin(dot(wpos.xz, vec2(1.5, 4.9)) + 9.0 * drift + 1.7 * g);
	float sand = (1.0 - steep) * (1.0 - side_tint);
	ALBEDO = col * (0.76 + 0.42 * g + sand * (0.32 * (drift - 0.5) + 0.055 * ripple));
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
"""

static func materials() -> Dictionary:
	if _textures.has("materials"):
		return _textures["materials"]
	var shader := Shader.new()
	shader.code = ROCK_SHADER
	var terrain := ShaderMaterial.new()
	terrain.shader = shader
	terrain.set_shader_parameter("grain", _grain_texture())
	terrain.set_shader_parameter("scale", 0.07)
	terrain.set_shader_parameter("steep_from", 0.5)
	terrain.set_shader_parameter("side_tint", 0.0)
	var rock := ShaderMaterial.new()
	rock.shader = shader
	rock.set_shader_parameter("grain", _grain_texture())
	rock.set_shader_parameter("scale", 0.11)
	rock.set_shader_parameter("steep_from", 0.55)
	rock.set_shader_parameter("side_tint", 1.0)
	var concrete := StandardMaterial3D.new()
	concrete.vertex_color_use_as_albedo = true
	concrete.albedo_texture = _concrete_texture()
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	concrete.uv1_scale = Vector3.ONE * 0.22
	concrete.roughness = 0.92
	concrete.metallic = 0.0
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.albedo_texture = _rust_texture()
	metal.uv1_triplanar = true
	metal.uv1_world_triplanar = true
	metal.uv1_scale = Vector3.ONE * 0.6
	metal.roughness = 0.68
	metal.metallic = 0.3
	var lamp := Builder.create_material(Color(0.45, 0.25, 0.08), 0.0, 0.6, Color(1.0, 0.62, 0.28), 2.4)
	var made := {"terrain": terrain, "rock": rock, "concrete": concrete, "metal": metal, "lamp": lamp,
		"blink": Builder.dress_material("blink"),
		"neon_cyan": Builder.dress_material("cyan"), "neon_magenta": Builder.dress_material("magenta")}
	_textures["materials"] = made
	return made

# ------------------------------------------------------------------ batched geometry

class Geo extends RefCounted:
	const PATCH := 130.0
	var groups: Dictionary = {}

	func _arrays(mat: String, at: Vector3) -> Array:
		var key := "%s|%d|%d" % [mat, floori(at.x / PATCH), floori(at.z / PATCH)]
		if not groups.has(key):
			groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), mat]
		if Props.recording():
			Props.touch(groups[key], key)
		return groups[key]

	func tri(arr: Array, a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
		var n := (c - a).cross(b - a)
		if n.dot((a + b + c) / 3.0 - inside) < 0.0:
			var t := b
			b = c
			c = t
			n = -n
		n = n.normalized()
		var verts: PackedVector3Array = arr[0]
		var norms: PackedVector3Array = arr[1]
		var cols: PackedColorArray = arr[2]
		verts.append(a)
		verts.append(b)
		verts.append(c)
		for k in 3:
			norms.append(n)
			cols.append(col)
		arr[0] = verts
		arr[1] = norms
		arr[2] = cols

	func box(mat: String, center: Vector3, size: Vector3, col: Color, basis: Basis = Basis()) -> void:
		var arr := _arrays(mat, center)
		var h := size * 0.5
		var x := basis.x * h.x
		var y := basis.y * h.y
		var z := basis.z * h.z
		var faces := [[x, y, z], [-x, z, y], [y, z, x], [-y, x, z], [z, x, y], [-z, y, x]]
		for f in faces:
			var n: Vector3 = f[0]
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var c := center + n
			var p0 := c - u + v
			var p1 := c + u + v
			var p2 := c + u - v
			var p3 := c - u - v
			tri(arr, p0, p1, p2, col, center)
			tri(arr, p0, p2, p3, col, center)

	# A prism standing on `base` (bottom centre) with `sides` faces, tapering from r0 to r1.
	func prism(mat: String, base: Vector3, r0: float, r1: float, height: float, sides: int, col: Color, basis: Basis = Basis(), turn: float = 0.0, cap_col: Color = Color(-1, 0, 0)) -> void:
		var arr := _arrays(mat, base)
		var up := basis.y * height
		var mid := base + up * 0.5
		var top_col := col if cap_col.r < 0.0 else cap_col
		for k in sides:
			var a0 := turn + TAU * k / sides
			var a1 := turn + TAU * (k + 1) / sides
			var d0 := basis.x * cos(a0) + basis.z * sin(a0)
			var d1 := basis.x * cos(a1) + basis.z * sin(a1)
			var b0 := base + d0 * r0
			var b1 := base + d1 * r0
			var t0 := base + up + d0 * r1
			var t1 := base + up + d1 * r1
			tri(arr, b0, t0, t1, col, mid)
			tri(arr, b0, t1, b1, col, mid)
			tri(arr, base + up, t0, t1, top_col, mid)
			tri(arr, base, b0, b1, col, mid)

	func tube(mat: String, from: Vector3, to: Vector3, radius: float, col: Color, sides: int = 6) -> void:
		var along := to - from
		var length := along.length()
		if length < 0.01:
			return
		var up := along / length
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		var basis := Basis(side, up, side.cross(up))
		prism(mat, from, radius, radius, length, sides, col, basis)

	# A lumpy rock: a squashed sphere with every vertex pushed in or out a little.
	func blob(mat: String, center: Vector3, radii: Vector3, col: Color, seed_value: int, yaw: float = 0.0, segs: int = 9, rings: int = 6, rough: float = 0.18) -> void:
		var arr := _arrays(mat, center)
		var basis := Basis(Vector3.UP, yaw)
		var points: Array = []
		for r in rings + 1:
			var row: Array = []
			var polar := PI * r / rings
			for s in segs:
				var lon := TAU * s / segs
				var dir := Vector3(sin(polar) * cos(lon), cos(polar), sin(polar) * sin(lon))
				var hash := float(absi((r * 73 + s * 151 + seed_value * 977) * 2654435761) % 1000) / 1000.0
				var scale := 1.0 + (hash - 0.5) * 2.0 * rough
				if r == 0 or r == rings:
					scale = 1.0
				row.append(center + basis * (dir * radii * scale))
			points.append(row)
		for r in rings:
			for s in segs:
				var a: Vector3 = points[r][s]
				var b: Vector3 = points[r][(s + 1) % segs]
				var c: Vector3 = points[r + 1][s]
				var d: Vector3 = points[r + 1][(s + 1) % segs]
				var shade := col * (0.9 + 0.2 * float((r * 3 + s * 5 + seed_value) % 7) / 7.0)
				shade.a = 1.0
				if r > 0:
					tri(arr, a, b, d, shade, center)
				if r < rings - 1:
					tri(arr, a, d, c, shade, center)

	func commit(root: Node3D, mats: Dictionary, shadowless: Array) -> int:
		var count := 0
		for key in groups:
			var arr: Array = groups[key]
			var verts: PackedVector3Array = arr[0]
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = arr[1]
			arrays[Mesh.ARRAY_COLOR] = arr[2]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var node := MeshInstance3D.new()
			node.name = "Batch_" + str(arr[3])
			node.mesh = mesh
			node.material_override = mats[arr[3]]
			if arr[3] in shadowless:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
			arr.append(node)
			count += 1
		return count

# Everything a build accumulates: geometry, collision, and the metadata it hands back.
class Site extends RefCounted:
	var root: Node3D
	var geo := Geo.new()
	var bodies: Dictionary = {}
	var shapes := 0
	var spawns: Array = []
	var pickups: Array = []
	var spots: Array = []
	var ramps: Array = []
	var stairs: Array = []
	var nav: Dictionary = {}
	var edges: Array = []
	var vnodes: Dictionary = {}
	var vedges: Array = []
	var vspawns: Array = []
	var jumps: Array = []
	var builder

	func body(group: String) -> StaticBody3D:
		if not bodies.has(group):
			var b := StaticBody3D.new()
			b.name = group
			root.add_child(b)
			bodies[group] = b
		return bodies[group]

	func solid(center: Vector3, size: Vector3, basis: Basis = Basis(), group: String = "Solid") -> void:
		var shape := BoxShape3D.new()
		shape.size = size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = Transform3D(basis, center)
		(Props.solid() if Props.recording() else body(group)).add_child(col)
		shapes += 1

	func solid_cyl(base: Vector3, radius: float, height: float, group: String = "Solid") -> void:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = base + Vector3(0, height * 0.5, 0)
		(Props.solid() if Props.recording() else body(group)).add_child(col)
		shapes += 1

	func box(mat: String, center: Vector3, size: Vector3, col: Color, solid_too: bool = true, yaw: float = 0.0) -> void:
		var basis := Basis(Vector3.UP, yaw)
		geo.box(mat, center, size, col, basis)
		if solid_too:
			solid(center, size, basis)

	# A box from two corners.
	func brush(mat: String, a: Vector3, b: Vector3, col: Color, solid_too: bool = true) -> void:
		var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
		var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
		box(mat, (lo + hi) * 0.5, hi - lo, col, solid_too)

	func grapple(center: Vector3, size: Vector3, col: Color, basis: Basis = Basis()) -> void:
		geo.box("metal", center, size, col, basis)
		var b := body("GrappleAnchors")
		b.collision_layer = builder.GRAPPLE_LAYER
		b.collision_mask = 0
		b.set_meta("grapple", true)
		var shape := BoxShape3D.new()
		shape.size = size
		var c := CollisionShape3D.new()
		c.shape = shape
		c.transform = Transform3D(basis, center)
		b.add_child(c)
		shapes += 1

	# A walkable slab from `entry` to `landing`, any heading: add_ramp's geometry (the APRON buried
	# under the floor at the foot, stopping dead at the landing), batched instead of a node each.
	func slab(mat: String, entry: Vector3, landing: Vector3, width: float, col: Color, register: bool = true, visible: bool = true) -> void:
		builder._warn_ramp("Dustbowl ramp", entry, landing)
		var d := landing - entry
		var run := Vector2(d.x, d.z).length()
		var yaw := atan2(d.x, d.z)
		var pitch := -atan2(d.y, run)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var slope := basis.z
		var normal := basis.y
		var length: float = d.length() + builder.APRON
		var center: Vector3 = (entry + landing) * 0.5 - normal * 0.2 - slope * (builder.APRON * 0.5 - 0.05)
		if visible:
			geo.box(mat, center, Vector3(width, 0.4, length), col, basis)
		solid(center, Vector3(width, 0.4, length), basis)
		if register:
			ramps.append({"entry": entry, "landing": landing})

	# Stairs: treads to look at, and the hidden slab underneath that is what is walked.
	func flight(mat: String, bottom: Vector3, top: Vector3, width: float, col: Color, register: bool = true) -> void:
		slab(mat, bottom, top, width, col, false, false)
		var d := top - bottom
		var count := maxi(1, roundi(d.y / 0.28))
		var yaw := atan2(d.x, d.z)
		var basis := Basis(Vector3.UP, yaw)
		var run := Vector2(d.x, d.z).length()
		for k in count:
			var a := bottom + d * (float(k) / count)
			var b := bottom + d * (float(k + 1) / count)
			var tread_h := b.y - bottom.y + 0.05
			var center := Vector3((a.x + b.x) * 0.5, bottom.y + tread_h * 0.5 - 0.05, (a.z + b.z) * 0.5)
			geo.box(mat, center, Vector3(width, tread_h, run / count + 0.02), col.darkened(0.06 * (k % 2)), basis)
		if register:
			stairs.append({"entry": bottom, "landing": top})

	func light(pos: Vector3, color: Color, radius: float) -> void:
		builder.add_arena_fill(root, pos, color, radius)

	func node(id: String, at: Vector3) -> void:
		nav[id] = at

	func link(a: String, b: String) -> void:
		edges.append([a, b])

	func chain(ids: Array) -> void:
		for i in ids.size() - 1:
			link(ids[i], ids[i + 1])

	func vnode(id: String, at: Vector3) -> void:
		vnodes[id] = at

	func vlink(a: String, b: String) -> void:
		vedges.append([a, b])

	func vchain(ids: Array) -> void:
		for i in ids.size() - 1:
			vlink(ids[i], ids[i + 1])

# ------------------------------------------------------------------ the build

static func build(root: Node3D) -> Dictionary:
	_compute_heights()
	var site := Site.new()
	site.root = root
	site.builder = Builder
	var mats := materials()
	_terrain(site, mats)
	_port_deck(site)
	for k in 2:
		_base(site, k)
	_dam(site)
	_mesa(site)
	_arch(site)
	_tunnels(site)
	_riverbed(site)
	_head(site)
	_cliff_eye(site)
	_pump_house(site)
	_rig(site)
	_badlands(site)
	_plain(site)
	_horizon(site)
	_graph(site)
	_power_line(site)
	_town(site)
	load("res://dustbowl_folk.gd").build(root, on_ground, root.get_node("PortCivilians"))
	load("res://dustbowl_works.gd").build(root)
	load("res://dustbowl_bases.gd").build(root, site)
	site.geo.commit(root, mats, ["lamp", "blink", "neon_cyan", "neon_magenta"])
	var day: Node = load("res://dustbowl_sky.gd").new()
	day.name = "DustbowlSky"
	root.add_child(day)
	var fence := Builder.Fence.new()
	fence.name = "Fence"
	fence.half = EDGE
	fence.top = 90.0
	root.add_child(fence)
	var life := Builder.Life.new()
	life.name = "DustbowlLife"
	life.set_meta("blink", Builder.dress_material("blink"))
	life.set_meta("flicker", Builder.dress_material("flicker"))
	root.add_child(life)
	_wind_wheel(site, life)
	root.set_meta("collision_shapes", site.shapes)
	root.set_meta("dust_nodes", root.find_children("*", "", true, false).size())

	return {
		"player_spawn": site.spawns[0], "bot_spawn": site.spawns[1], "spawn_points": site.spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [],
		"ramps": site.ramps,
		"stairs": site.stairs,
		"pickups": site.pickups,
		"portal_spot": on_ground(-60.0, -14.0, 0.8),
		"weapon_spots": site.spots,
		"nav_reach": 1.6, "nav_replan": 0.5,
		"nav_nodes": site.nav, "nav_edges": site.edges,
		# The legacy tier heuristics in bot.gd assume a floor at y 0 (a player under 2.2 m is "on the
		# ground"). Here the riverbed is 9 m down and the mesa 14 m up, so the graph is the only guide.
		"strict_nav_graph": true,
		"void_y": VOID_Y,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
		"vehicle_spawns": site.vspawns, "loose_ground": true,
		"vehicle_nodes": site.vnodes,
		"vehicle_edges": site.vedges,
		# Not driven edges: the dam breach, cleared at boost speed. [take-off node, landing node].
		"vehicle_jumps": site.jumps,
		"vehicle_respawn": 20.0,
		"large": true,
	}

# ------------------------------------------------------------------ terrain

static func lanes() -> Array:
	if not _lanes.is_empty():
		return _lanes
	# Tracks worn into the ground: drawn darker so a driver can read the routes.
	_lanes = [
		[Vector2(-150, 0), Vector2(-78, 0)], [Vector2(150, 0), Vector2(88, 0)],
		[Vector2(-179, -56), Vector2(-150, -80)], [Vector2(179, -56), Vector2(150, -80)],
		[Vector2(-150, -150), Vector2(-125, -178), Vector2(-62, -186), Vector2(-40, -172)], [Vector2(150, -150), Vector2(125, -178), Vector2(62, -186), Vector2(28, -172)],
		[Vector2(-179, 56), Vector2(-150, 108), Vector2(-112, 150), Vector2(-60, 176), Vector2(-36, 186)],
		[Vector2(179, 56), Vector2(150, 108), Vector2(112, 150), Vector2(60, 176), Vector2(36, 186)],
		[Vector2(-150, 0), Vector2(-100, -14), Vector2(-58, -72)], [Vector2(150, 0), Vector2(100, 14), Vector2(56, 32)],
		[Vector2(-150, 0), Vector2(-100, 30), Vector2(-58, 52)], [Vector2(150, 0), Vector2(100, -30), Vector2(58, -66)],
		[Vector2(-150, -80), Vector2(-100, -14)], [Vector2(150, -80), Vector2(100, 14)],
	]
	return _lanes

# The ground is not one sheet of pale sand: it is wind-scoured dust over hardpan, with darker
# gravel washes, sun-cracked clay in the low basins and dry scrub clinging to the lee of every rise.
# Two noise fields at different scales keep it from reading as a gradient.
static func _ground_colour(x: float, z: float, h: float) -> Color:
	var n := 0.5 + 0.5 * sin(x * 0.021 + sin(z * 0.017) * 2.0) * sin(z * 0.025 - 0.7)
	var col := SAND.lerp(DUST, n * 0.8)
	# A coarse second field: gravel fans and scoured patches, the thing that reads from the air.
	var g := 0.5 + 0.5 * sin(x * 0.083 + 1.9) * sin(z * 0.071 - 0.4)
	var patch := smoothstep(0.62, 0.9, g)
	col = col.lerp(Color(0.52, 0.40, 0.29), patch * 0.55)
	# Fine grain, so no metre of it is the same value as its neighbour.
	var fine := 0.5 + 0.5 * sin(x * 0.41 + z * 0.37) * sin(z * 0.29 - x * 0.11)
	col = col.darkened((fine - 0.5) * 0.14)
	if z < mesa_edge(x) - 1.0:
		col = col.lerp(Color(0.80, 0.56, 0.40), 0.5)
	if h < -4.0:
		var damp := 0.5 + 0.5 * sin(x * 0.11 + z * 0.07) * sin(z * 0.13)
		col = MUD.lerp(Color(0.66, 0.56, 0.45), smoothstep(0.55, 0.9, damp))
		# Cracked clay in the riverbed: a dark polygon network, dry all year.
		var crack := absf(sin(x * 0.33 + sin(z * 0.27) * 1.7) * sin(z * 0.31 - 0.9))
		col = col.darkened((1.0 - smoothstep(0.0, 0.16, crack)) * 0.3)
	var p := Vector2(x, z)
	var road := 0.0
	for lane in lanes():
		for i in lane.size() - 1:
			var a: Vector2 = lane[i]
			var b: Vector2 = lane[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			road = maxf(road, 1.0 - smoothstep(2.5, 5.5, d))
	# Wheel-worn track: darker in the two ruts, bleached to the crown between them.
	col = col.lerp(TRACK.darkened(0.18), road * 0.83)
	for sx: float in [-1.0, 1.0]:
		if absf(x - sx * BASE_X) < 43.0 and absf(z) < 44.0:
			col = SLAB.lerp(WORN, 0.3 + 0.3 * n)
	# Dry scrub: sparse dark tufts off the lanes, greener where the ground holds water.
	var scrub := 0.5 + 0.5 * sin(x * 0.19 + 4.1) * sin(z * 0.17 - 2.3)
	var tuft := smoothstep(0.86, 0.97, scrub) * (1.0 - road)
	if tuft > 0.0:
		var green := Color(0.33, 0.34, 0.19) if h > -4.0 else Color(0.30, 0.36, 0.24)
		col = col.lerp(green, tuft * 0.7)
	return col

static func _terrain(site: Site, mats: Dictionary) -> void:
	var root := site.root
	# Collision: the 2 m grid at half height, scaled up by two.
	var data := PackedFloat32Array()
	data.resize(SIDE * SIDE)
	for k in SIDE * SIDE:
		data[k] = heights[k] * 0.5
	var shape := HeightMapShape3D.new()
	shape.map_width = SIDE
	shape.map_depth = SIDE
	shape.map_data = data
	var body := StaticBody3D.new()
	body.name = "Terrain"
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3.ONE * STEP
	body.add_child(col)
	root.add_child(body)
	site.shapes += 1
	# The mesh, in 4 x 4 pieces, triangulated the way the collision shape is.
	var chunks := 4
	var cells := (SIDE - 1) / chunks
	for ci in chunks:
		for cj in chunks:
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols := PackedColorArray()
			var index := PackedInt32Array()
			for i in range(ci * cells, ci * cells + cells + 1):
				for j in range(cj * cells, cj * cells + cells + 1):
					var x := -HALF + j * STEP
					var z := -HALF + i * STEP
					var h := heights[_index(i, j)]
					verts.append(Vector3(x, h, z))
					var hl := heights[_index(i, maxi(j - 1, 0))]
					var hr := heights[_index(i, mini(j + 1, SIDE - 1))]
					var hu := heights[_index(maxi(i - 1, 0), j)]
					var hd := heights[_index(mini(i + 1, SIDE - 1), j)]
					norms.append(Vector3(hl - hr, 2.0 * STEP, hu - hd).normalized())
					cols.append(_ground_colour(x, z, h))
			var row := cells + 1
			for a in cells:
				for b in cells:
					var p00 := a * row + b
					var p10 := p00 + 1
					var p01 := p00 + row
					var p11 := p01 + 1
					index.append_array([p00, p10, p01, p10, p11, p01])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_INDEX] = index
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var node := MeshInstance3D.new()
			node.name = "TerrainMesh"
			node.mesh = mesh
			node.material_override = mats["terrain"]
			root.add_child(node)

# ------------------------------------------------------------------ the bases

# Local base coordinates: u toward the middle of the map, v along z. Base 0 is west, 1 is east.
static func _bx(k: int) -> float:
	return -BASE_X if k == 0 else BASE_X

static func _bs(k: int) -> float:
	return 1.0 if k == 0 else -1.0

static func _w(k: int, u: float, v: float, y: float) -> Vector3:
	return Vector3(_bx(k) + _bs(k) * u, y, v)

static func _lb(site: Site, k: int, mat: String, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, col: Color, solid: bool = true) -> void:
	site.brush(mat, _w(k, u0, v0, y0), _w(k, u1, v1, y1), col, solid)

# A wall along u (fixed v band) or along v (fixed u band) with openings [lo, hi, top, sill].
static func _lwall(site: Site, k: int, along_u: bool, f0: float, f1: float, s0: float, s1: float, y0: float, y1: float, openings: Array, col: Color) -> void:
	var spans: Array = []
	var at := s0
	for o in openings:
		if o[0] > at:
			spans.append([at, o[0], y0, y1])
		if o.size() > 3 and o[3] > y0:
			spans.append([o[0], o[1], y0, o[3]])
		if o[2] < y1:
			spans.append([o[0], o[1], o[2], y1])
		at = o[1]
	if at < s1:
		spans.append([at, s1, y0, y1])
	for s in spans:
		if along_u:
			_lb(site, k, "concrete", s[0], s[1], f0, f1, s[2], s[3], col)
		else:
			_lb(site, k, "concrete", f0, f1, s[0], s[1], s[2], s[3], col)

static func _base(site: Site, k: int) -> void:
	var team: Color = TEAM[k]
	var paint := team.lerp(CONCRETE, 0.35)
	var tag := "w" if k == 0 else "e"
	# ---- the compound wall: 7 m, a front gate (18 m) and north and south gates (16 m)
	_lwall(site, k, false, 41.0, 43.0, -44.0, 44.0, -1.0, 7.0, [[-9.0, 9.0, 99.0]], CONCRETE)
	_lwall(site, k, false, -43.0, -41.0, -44.0, 44.0, -1.0, 7.0, [], CONCRETE)
	_lwall(site, k, true, -44.0, -42.0, -41.0, 41.0, -1.0, 7.0, [[18.0, 34.0, 99.0]], CONCRETE)
	_lwall(site, k, true, 42.0, 44.0, -41.0, 41.0, -1.0, 7.0, [[18.0, 34.0, 99.0]], CONCRETE)
	# Faded team band round the outside and inside, a dark foot of dust, merlons on top.
	for f in [[43.0, 43.06], [40.94, 41.0]]:
		for span in [[-44.0, -9.0], [9.0, 44.0]]:
			_lb(site, k, "concrete", f[0], f[1], span[0], span[1], 2.2, 3.4, paint, false)
	for f in [[-44.06, -44.0], [-42.0, -41.94], [41.94, 42.0], [44.0, 44.06]]:
		for span in [[-43.0, 18.0], [34.0, 43.0]]:
			_lb(site, k, "concrete", span[0], span[1], f[0], f[1], 2.2, 3.4, paint, false)
	for i in 22:
		var t := -42.0 + i * 4.0
		if absf(t) > 10.0:
			_lb(site, k, "concrete", 41.0, 43.0, t - 0.8, t + 0.8, 7.0, 7.8, WORN, false)
		if t + 2.0 < 18.0 or t - 2.0 > 34.0:
			for f in [[-44.0, -42.0], [42.0, 44.0]]:
				_lb(site, k, "concrete", t - 0.8, t + 0.8, f[0], f[1], 7.0, 7.8, WORN, false)
	# Corner bastions.
	for cu: float in [-43.0, 43.0]:
		for cv: float in [-44.0, 44.0]:
			_lb(site, k, "concrete", cu - 3.0, cu + 3.0, cv - 3.0, cv + 3.0, -1.0, 8.6, WORN)
			_lb(site, k, "concrete", cu - 3.3, cu + 3.3, cv - 3.3, cv + 3.3, 8.6, 9.0, STAIN, false)
	# ---- gates: pillars and a gantry with a lamp each side
	for gv: float in [-1.0, 1.0]:
		_lb(site, k, "concrete", 40.5, 45.5, gv * 9.0, gv * 12.5, -1.0, 9.6, WORN)
		_lb(site, k, "concrete", 40.4, 45.6, gv * 9.0 - 0.05 * gv, gv * 12.6, 3.0, 3.6, paint, false)
		site.geo.box("lamp", _w(k, 45.7, gv * 10.8, 7.4), Vector3(0.3, 0.5, 0.9), Color.WHITE)
	_lb(site, k, "metal", 42.0, 44.0, -12.5, 12.5, 8.4, 9.4, RUST, false)
	_lb(site, k, "metal", 41.9, 44.1, -6.0, 6.0, 9.4, 10.8, STEEL, false)
	_lb(site, k, "metal", 41.85, 41.9, -5.4, 5.4, 9.6, 10.6, paint, false)
	for gu: float in [18.0, 34.0]:
		for gv: float in [-1.0, 1.0]:
			_lb(site, k, "concrete", gu - 1.6, gu + 1.6, gv * 41.0, gv * 46.0, -1.0, 8.4, WORN)
	# ---- the garage bay: open toward the yard, 32 m wide, the vehicles inside
	_lwall(site, k, true, -17.0, -16.0, -41.0, -26.0, -1.0, 7.0, [], CONCRETE)
	_lwall(site, k, true, 16.0, 17.0, -41.0, -26.0, -1.0, 7.0, [], CONCRETE)
	_lb(site, k, "concrete", -42.0, -24.5, -17.0, 17.0, 7.0, 7.6, WORN)
	_lb(site, k, "metal", -25.5, -24.5, -17.0, 17.0, 6.4, 7.0, STEEL)
	_lb(site, k, "metal", -25.6, -25.5, -15.0, 15.0, 6.5, 6.9, paint, false)
	for bay in [-9.0, 0.0, 9.0]:
		# Painted bay lines, a lamp over each bay, oil stains.
		_lb(site, k, "concrete", -40.0, -27.0, bay - 3.6, bay - 3.4, 0.0, 0.03, OCHRE, false)
		_lb(site, k, "concrete", -40.0, -27.0, bay + 3.4, bay + 3.6, 0.0, 0.03, OCHRE, false)
		site.geo.box("lamp", _w(k, -33.0, bay, 6.9), Vector3(3.0, 0.12, 0.5), Color.WHITE)
		site.geo.blob("concrete", _w(k, -34.0, bay + 0.8, 0.0), Vector3(1.4, 0.02, 1.0), STAIN, 3 + int(bay))
	# Racks, tool chests and tyres along the back wall.
	for v in [-14.0, -4.5, 4.5, 14.0]:
		_lb(site, k, "metal", -41.0, -39.6, v - 1.2, v + 1.2, 0.0, 2.2, STEEL)
		_lb(site, k, "metal", -39.6, -39.5, v - 1.0, v + 1.0, 1.4, 1.6, OCHRE, false)
	site.light(_w(k, -32.0, 0.0, 5.5), Color(1.0, 0.75, 0.45), 16.0)
	# ---- the hall: an interior to fight in, stairs inside up to the roof
	var hall_doors := [[-30.0, -26.0, 3.2], [-20.0, -14.0, 3.4, 2.2], [-8.0, -4.0, 3.2]]
	_lwall(site, k, true, -23.0, -22.0, -38.0, 6.0, -1.0, 6.6, hall_doors, CONCRETE)
	_lwall(site, k, false, -38.0, -37.0, -42.0, -23.0, -1.0, 6.6, [], CONCRETE)
	_lwall(site, k, false, 5.0, 6.0, -42.0, -23.0, -1.0, 6.6, [[-30.0, -26.0, 3.2]], CONCRETE)
	# The roof, with a slot open to the sky over the whole flight: light falls down the stairwell.
	_lb(site, k, "concrete", -38.5, -6.0, -43.0, -41.0, 6.6, 7.2, WORN)
	_lb(site, k, "concrete", -38.5, -6.0, -38.0, -21.0, 6.6, 7.2, WORN)
	_lb(site, k, "concrete", -6.0, 6.5, -43.0, -21.0, 6.6, 7.2, WORN)
	# Parapet: south and west edges (the compound wall is the north one), gaps for the ramp foot.
	_lb(site, k, "concrete", -38.5, 6.5, -21.6, -21.0, 7.2, 8.2, CONCRETE)
	_lb(site, k, "concrete", -38.5, -37.9, -43.0, -21.6, 7.2, 8.2, CONCRETE)
	_lb(site, k, "concrete", -38.5, 6.5, -21.62, -21.58, 7.4, 7.9, paint, false)
	_lb(site, k, "concrete", -37.9, -6.0, -38.2, -38.0, 7.2, 8.0, STAIN)
	# The stairs: 7.2 m over 22 m along the north wall.
	site.flight("concrete", _w(k, -28.0, -39.5, 0.0), _w(k, -6.0, -39.5, 7.2), 3.0, WORN)
	# Pillars, cover and lamps inside.
	for pu: float in [-22.0, -10.0]:
		_lb(site, k, "concrete", pu - 0.6, pu + 0.6, -30.6, -29.4, 0.0, 6.6, WORN)
		_lb(site, k, "concrete", pu - 0.65, pu + 0.65, -30.65, -29.35, 1.2, 1.8, paint, false)
	for c in [[-34.0, -26.0, 2.4, 1.2], [-15.0, -26.5, 1.8, 1.2], [-2.0, -37.0, 1.6, 2.8], [-35.0, -36.5, 1.0, 1.0]]:
		_lb(site, k, "metal", c[0] - c[2], c[0] + c[2], c[1] - c[3], c[1] + c[3], 0.0, 1.2, OCHRE.darkened(0.3))
	for lu in [-30.0, -16.0, -2.0]:
		site.geo.box("lamp", _w(k, lu, -32.0, 6.5), Vector3(2.4, 0.1, 0.4), Color.WHITE)
	site.light(_w(k, -16.0, -32.0, 5.0), Color(1.0, 0.7, 0.4), 18.0)
	# ---- the tower: a solid stack beside the hall, its roost at 15 m, a ramp up from the hall roof
	_lb(site, k, "concrete", 6.0, 16.0, -42.0, -32.0, -1.0, 15.0, CONCRETE)
	_lb(site, k, "concrete", 15.95, 16.05, -41.5, -32.5, 9.0, 11.0, paint, false)
	_lb(site, k, "concrete", 6.0, 16.0, -32.05, -31.95, 9.0, 11.0, paint, false)
	for b in [[6.0, 16.0, -42.0, -41.4], [6.0, 16.0, -32.6, -32.0], [15.4, 16.0, -42.0, -32.0], [6.0, 6.6, -42.0, -37.6], [6.0, 6.6, -33.4, -32.0]]:
		_lb(site, k, "concrete", b[0], b[1], b[2], b[3], 15.0, 16.2, WORN)
	for pu: float in [6.3, 15.7]:
		for pv: float in [-41.7, -32.3]:
			_lb(site, k, "metal", pu - 0.15, pu + 0.15, pv - 0.15, pv + 0.15, 16.2, 19.8, STEEL, false)
	_lb(site, k, "metal", 5.6, 16.4, -42.4, -31.6, 19.8, 20.2, RUST)
	site.geo.box("blink", _w(k, 11.0, -37.0, 20.4), Vector3(0.5, 0.4, 0.5), Color.WHITE)
	site.slab("concrete", _w(k, -20.0, -35.5, 7.2), _w(k, 6.0, -35.5, 15.0), 4.0, WORN)
	# Under the low end of the ramp: closed off, so nobody is pinned under the slab.
	_lb(site, k, "concrete", -18.0, -12.0, -37.6, -37.4, 7.2, 8.6, STAIN)
	_lb(site, k, "concrete", -18.0, -12.0, -33.6, -33.4, 7.2, 8.6, STAIN)
	_lb(site, k, "concrete", -12.2, -12.0, -37.6, -33.4, 7.2, 9.4, STAIN)
	# ---- the armoury: a low block on the south side, two doors
	_lwall(site, k, true, 24.0, 25.0, -20.0, 10.0, -1.0, 5.0, [[-14.0, -10.0, 3.0], [0.0, 4.0, 3.0]], CONCRETE)
	_lwall(site, k, false, -20.0, -19.0, 25.0, 42.0, -1.0, 5.0, [], CONCRETE)
	_lwall(site, k, false, 9.0, 10.0, 25.0, 42.0, -1.0, 5.0, [], CONCRETE)
	_lb(site, k, "concrete", -20.5, 10.5, 23.5, 42.0, 5.0, 5.6, WORN)
	_lb(site, k, "concrete", -20.5, 10.5, 23.44, 23.5, 3.6, 4.4, paint, false)
	for c in [[-16.0, 38.5, 2.5, 1.2], [5.0, 38.5, 3.0, 1.2], [-6.0, 29.0, 1.4, 1.4]]:
		_lb(site, k, "metal", c[0] - c[2], c[0] + c[2], c[1] - c[3], c[1] + c[3], 0.0, 1.4, STEEL)
	site.geo.box("lamp", _w(k, -5.0, 33.0, 4.9), Vector3(4.0, 0.1, 0.4), Color.WHITE)
	site.light(_w(k, -5.0, 33.0, 3.8), Color(1.0, 0.7, 0.4), 13.0)
	# ---- the yard: fuel tanks, barriers, sandbags, a pad
	for t in [[-34.0, 28.0], [-34.0, 36.0]]:
		var p := _w(k, t[0], t[1], 0.0)
		site.geo.prism("metal", p + Vector3(0, 0.0, 0), 3.0, 3.0, 5.0, 10, OCHRE.lerp(CONCRETE, 0.4), Basis(), 0.0, WORN)
		site.solid_cyl(p, 3.0, 5.0)
		site.geo.box("metal", p + Vector3(0, 2.6, 0), Vector3(6.2, 0.3, 0.3), RUST)
	for b in [[34.0, -20.0], [34.0, 20.0]]:
		_lb(site, k, "concrete", b[0] - 0.4, b[0] + 0.4, b[1] - 3.0, b[1] + 3.0, 0.0, 1.1, WORN)
	for s in [[37.0, -28.0], [37.0, 28.0]]:
		_lb(site, k, "concrete", s[0] - 2.5, s[0] + 2.5, s[1] - 0.7, s[1] + 0.7, 0.0, 1.2, CANVAS)
	# The pad: a faded ring and a cross.
	var pad := _w(k, 10.0, 0.0, 0.03)
	for i in 16:
		var a := TAU * i / 16.0
		site.geo.box("concrete", pad + Vector3(cos(a) * 7.0, 0, sin(a) * 7.0), Vector3(0.5, 0.04, 2.6), paint, Basis(Vector3.UP, -a))
	site.geo.box("concrete", pad, Vector3(6.0, 0.04, 0.6), paint)
	site.geo.box("concrete", pad, Vector3(0.6, 0.04, 6.0), paint)
	# A flagpole with a sun-rotted flag.
	var pole := _w(k, 36.0, -36.0, 0.0)
	site.geo.tube("metal", pole, pole + Vector3(0, 12.0, 0), 0.12, STEEL)
	site.geo.box("concrete", pole + Vector3(_bs(k) * -1.6, 10.6, 0), Vector3(3.0, 1.8, 0.04), paint.lerp(CANVAS, 0.3))
	site.solid(pole + Vector3(0, 3.0, 0), Vector3(0.3, 6.0, 0.3))
	# Outside the front gate: tank traps either side of the lane, a berm, sandbags.
	for i in 6:
		for side: float in [-1.0, 1.0]:
			var at := _w(k, 52.0 + (i % 3) * 7.0, side * (14.0 + (i / 3) * 6.0 + (i % 2) * 2.0), 0.0)
			at.y = ground(at.x, at.z)
			for r in 3:
				var basis := Basis(Vector3.UP, r * PI / 3.0 + i) * Basis(Vector3.RIGHT, 0.9)
				site.geo.box("metal", at + Vector3(0, 0.9, 0), Vector3(0.3, 2.6, 0.3), RUST, basis)
			site.solid(at + Vector3(0, 0.8, 0), Vector3(1.6, 1.6, 1.6))
	# ---- spawns, pickups, weapon spots, vehicles
	var gy := 0.6
	site.spawns.append(_w(k, -38.0, -13.0, gy))
	site.pickups.append({"pos": _w(k, -18.0, -32.0, 0.8), "kind": "health"})
	site.pickups.append({"pos": _w(k, 11.0, -37.0, 15.8), "kind": "sniper", "fixed": true})
	site.pickups.append({"pos": _w(k, -5.0, 36.0, 0.8), "kind": "shotgun", "fixed": true})
	# Each side keeps what suits it: the Company has the clean guns, the Saltmen the loud ones.
	site.pickups.append({"pos": _w(k, -28.0, -31.5, 0.8), "kind": ["laser", "nailer"][k], "fixed": true})
	site.pickups.append({"pos": _w(k, -12.0, 37.5, 0.8), "kind": ["lightning", "grenade"][k], "fixed": true})
	site.pickups.append({"pos": _w(k, -30.0, -12.0, 0.8), "kind": "health"})
	site.pickups.append({"pos": _w(k, 0.0, -26.0, 7.9), "kind": "ammo"})
	site.spots.append(_w(k, 11.0, -35.0, 15.7))
	site.spots.append(_w(k, -26.0, -33.0, 0.7))
	site.spots.append(_w(k, -10.0, 32.0, 0.7))
	site.spots.append(_w(k, -30.0, -28.0, 7.9))
	var yaw := -PI * 0.5 if k == 0 else PI * 0.5
	site.vspawns.append({"kind": "car", "pos": _w(k, -34.0, 0.0, 0.0), "yaw": yaw})
	site.vspawns.append({"kind": "bike", "pos": _w(k, -34.0, -9.0, 0.0), "yaw": yaw})
	site.vspawns.append({"kind": "bike", "pos": _w(k, -34.0, 9.0, 0.0), "yaw": yaw})
	site.light(_w(k, 10.0, 0.0, 6.0), team.lerp(Color(1.0, 0.8, 0.6), 0.6), 14.0)

static func _base_spawns_extra(site: Site, k: int) -> void:
	for p in [[-30.0, -31.0], [-2.0, -29.0], [-4.0, 33.0], [37.0, 36.0], [-30.0, 22.0]]:
		site.spawns.append(_w(k, p[0], p[1], 0.6))

# ------------------------------------------------------------------ the dam

static func _dam(site: Site) -> void:
	var top := CREST_Y + 0.05
	# Two halves of a concrete gravity dam, 14 m apart at the breach.
	for half in [[-34.0, -2.0], [12.0, 44.0]]:
		site.brush("concrete", Vector3(half[0], -10.5, -7.0), Vector3(half[1], top, 7.0), CONCRETE)
		# Battered downstream and upstream footings, below the crest line.
		site.brush("concrete", Vector3(half[0] + 6.0, -10.5, 7.0), Vector3(half[1] - 1.0, -4.0, 10.0), WORN)
		site.brush("concrete", Vector3(half[0] + 6.0, -10.5, -10.0), Vector3(half[1] - 1.0, -6.0, -7.0), WORN)
		# Parapets along both edges, with gaps for the stairs.
		for edge: float in [-1.0, 1.0]:
			var z0 := edge * 6.4
			var z1 := edge * 7.0
			var x0: float = half[0]
			var x1: float = half[1]
			var gap := -9.0 if half[0] < 0.0 else 19.0
			if (edge > 0.0 and half[0] < 0.0) or (edge < 0.0 and half[0] > 0.0):
				site.brush("concrete", Vector3(x0, top, z0), Vector3(gap - 2.0, top + 1.0, z1), WORN)
				site.brush("concrete", Vector3(gap + 2.0, top, z0), Vector3(x1, top + 1.0, z1), WORN)
			else:
				site.brush("concrete", Vector3(x0, top, z0), Vector3(x1, top + 1.0, z1), WORN)
		# Sun-bleached hazard boards at each lip, set on the parapet.
		var direction := 1.0 if half[0] < 0 else -1.0
		for edge in [-1, 1]:
			var post := Vector3(half[1] - 1 if direction > 0 else half[0] + 1, top, edge * 6.7)
			site.geo.box("metal", post + Vector3.UP * 2.6, Vector3(0.45, 5.2, 0.48), RUST)
			site.geo.box("metal", post + Vector3.UP * 3.1, Vector3(0.62, 3.6, 1.24), OCHRE)
			for j in 4:
				site.geo.box("metal", post + Vector3(0, 1.84 + j * 0.8, 0), Vector3(0.66, 0.31, 1.16), STEEL, Basis(Vector3.RIGHT, 0.38 * edge))
			site.geo.box("lamp", post + Vector3.UP * 5.2, Vector3(0.7, 0.23, 0.76), Color.WHITE)
		# Faded gauge marks and sluice frames on the faces.
		for face: float in [-1.0, 1.0]:
			var fz := face * 7.03
			for i in 4:
				var x: float = half[0] + 4.0 + i * 7.5
				if x > half[1] - 2.0:
					continue
				site.geo.box("metal", Vector3(x, -3.0, fz), Vector3(3.2, 4.0, 0.1), STEEL)
				for y in 5:
					site.geo.box("metal", Vector3(x, -1.5 - y * 0.65, fz + face * 0.1), Vector3(3.4, 0.16, 0.2), WORN)
				for dx in [-1.8, 1.8]:
					site.geo.box("metal", Vector3(x + dx, -2.54, fz), Vector3(0.31, 3.64, 0.36), RUST)
				site.geo.box("metal", Vector3(x, -0.8, fz + face * 0.05), Vector3(3.6, 0.3, 0.1), RUST)
			site.geo.box("concrete", Vector3((half[0] + half[1]) * 0.5, 1.6, fz + face * 0.01), Vector3(half[1] - half[0] - 4.0, 0.5, 0.05), TEAM[0 if half[0] < 0.0 else 1].lerp(CONCRETE, 0.55))
		# Lamp posts on the crest.
		for x in [half[0] + 6.0, half[1] - 6.0]:
			var p := Vector3(x, top, -6.7)
			site.geo.tube("metal", p, p + Vector3(0, 5.5, 0), 0.12, STEEL)
			site.geo.box("lamp", p + Vector3(0, 5.5, 0.6), Vector3(0.4, 0.2, 1.0), Color.WHITE)
	# Kickers at the lips: 0.9 m over 6 m, so a car at boost leaves the crest climbing.
	site.slab("concrete", Vector3(-8.0, top, 0.0), Vector3(-2.0, top + 0.9, 0.0), 10.0, WORN)
	site.slab("concrete", Vector3(18.0, top, 0.0), Vector3(12.0, top + 0.9, 0.0), 10.0, WORN)
	for x: float in [-2.0, 12.0]:
		site.geo.box("concrete", Vector3(x, top + 0.95, 0.0), Vector3(0.3, 0.08, 10.0), OCHRE)
	# The broken faces: rebar and slumped chunks either side of the breach (the middle is clear).
	for face in [[-2.0, 1.0], [12.0, -1.0]]:
		for i in 9:
			var y := -6.0 + i * 1.1
			var z := -6.0 + float((i * 5) % 12)
			site.geo.tube("metal", Vector3(face[0], y, z), Vector3(face[0] + face[1] * (1.0 + (i % 3) * 0.6), y + 0.6, z + 0.3), 0.06, RUST, 4)
		site.box("concrete", Vector3(face[0] + face[1] * 0.9, BED_Y + 0.9, -2.0), Vector3(1.8, 2.4, 4.0), WORN, true, 0.15)
		site.box("concrete", Vector3(face[0] + face[1] * 0.8, BED_Y + 0.7, 4.5), Vector3(1.6, 1.8, 3.0), STAIN, true, -0.1)
	# Two gantry pylons at the breach with broken beams: grapple anchors over the gap.
	for p in [[-4.0, 1.0], [14.0, -1.0]]:
		var base := Vector3(p[0], top, -6.0)
		site.box("metal", base + Vector3(0, 6.5, 0), Vector3(1.4, 13.0, 1.4), OCHRE.darkened(0.25))
		for i in 6:
			site.geo.box("metal", base + Vector3(0, 1.0 + i * 2.0, 0.72), Vector3(1.2, 0.12, 0.05), STEEL)
		site.grapple(base + Vector3(p[1] * 3.2, 12.6, 0.0), Vector3(6.0, 0.8, 0.9), RUST)
		site.geo.tube("metal", base + Vector3(p[1] * 6.0, 12.4, 0.0), base + Vector3(p[1] * 6.6, 8.0, 0.4), 0.05, STEEL, 4)
		site.geo.box("blink", base + Vector3(0, 13.2, 0), Vector3(0.4, 0.3, 0.4), Color.WHITE)
	# Stairs from the riverbed up to each half's crest: downstream on the west, upstream on the east.
	site.flight("concrete", Vector3(DAM_STAIR_W.x, BED_Y, DAM_STAIR_W.y), Vector3(-9.0, top, 7.0), 3.0, WORN)
	site.flight("concrete", Vector3(DAM_STAIR_E.x, BED_Y, DAM_STAIR_E.y), Vector3(19.0, top, -7.0), 3.0, WORN)
	# Piers under the flights.
	for st in [[Vector3(-9.0, top, 7.0), DAM_STAIR_W], [Vector3(19.0, top, -7.0), DAM_STAIR_E]]:
		var a: Vector3 = st[0]
		var b2: Vector2 = st[1]
		for t: float in [0.3, 0.62]:
			var p := Vector3(lerpf(a.x, b2.x, t), 0.0, lerpf(a.z, b2.y, t))
			var y := lerpf(a.y, BED_Y, t) - 0.5
			site.box("concrete", Vector3(p.x, (y + BED_Y - 0.5) * 0.5, p.z), Vector3(1.4, y - BED_Y + 0.5, 1.4), STAIN)
	# A sign that has lost most of its paint.
	var label := Label3D.new()
	label.text = "DIVIDE DAM  No. 7"
	label.modulate = Color(0.5, 0.42, 0.34, 0.8)
	label.font_size = 96
	label.pixel_size = 0.03
	label.outline_size = 0
	label.position = Vector3(-24.0, -2.0, 7.08)
	label.double_sided = false
	label.visibility_range_end = 140.0
	site.root.add_child(label)
	site.jumps.append(["dam_wl", "dam_el"])
	site.pickups.append({"pos": Vector3(-24.0, top + 0.8, -3.0), "kind": "launcher", "fixed": true})
	site.pickups.append({"pos": Vector3(30.0, top + 0.8, 3.0), "kind": "health"})
	site.spots.append(Vector3(-16.0, top + 0.7, 3.0))
	site.spots.append(Vector3(34.0, top + 0.7, -3.0))

# ------------------------------------------------------------------ the mesa

static func _mesa(site: Site) -> void:
	# Two lookouts at the far ends of the mesa road: a mud-brick post on the west, a tin shack and a
	# dead water truck on the east. Each has a mast with a red lamp.
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * LOOKOUT.x, 0.0, LOOKOUT.y)
		c.y = ground(c.x, c.z)
		var y0 := c.y - 1.0
		if sx < 0.0:
			# Walls 3.4 m with a door east and windows; a roof of beams only.
			var rows := [[c + Vector3(-6, 0, -4), c + Vector3(6, 0, -3.3)], [c + Vector3(-6, 0, 3.3), c + Vector3(-1.2, 0, 4)],
				[c + Vector3(1.2, 0, 3.3), c + Vector3(6, 0, 4)], [c + Vector3(-6, 0, -3.3), c + Vector3(-5.3, 0, 3.3)],
				[c + Vector3(5.3, 0, -3.3), c + Vector3(6, 0, -1.0)], [c + Vector3(5.3, 0, 1.0), c + Vector3(6, 0, 3.3)]]
			for r in rows:
				var a: Vector3 = r[0]
				var b: Vector3 = r[1]
				site.brush("concrete", Vector3(a.x, y0, a.z), Vector3(b.x, c.y + 3.4, b.z), CANVAS.darkened(0.1))
			for i in 4:
				site.geo.box("concrete", c + Vector3(-4.5 + i * 3.0, 3.5, 0), Vector3(0.3, 0.3, 8.6), WOOD)
			site.box("concrete", c + Vector3(-3.0, 0.6, -1.5), Vector3(2.0, 1.2, 1.2), WOOD)
		else:
			site.brush("metal", c + Vector3(-5, -1, -3.5), c + Vector3(5, 3.2, -3.0), RUST)
			site.brush("metal", c + Vector3(-5, -1, -3.5), c + Vector3(-4.5, 3.2, 3.5), RUST)
			site.brush("metal", c + Vector3(-5, -1, 3.0), c + Vector3(1.0, 3.2, 3.5), RUST)
			site.brush("metal", c + Vector3(-5.2, 3.2, -3.7), c + Vector3(5.2, 3.5, 3.7), STEEL)
			# The truck: cab and tank on its side.
			var t := c + Vector3(-14.0, 0, 6.0)
			site.box("metal", t + Vector3(0, 1.4, 0), Vector3(3.0, 2.8, 2.6), OCHRE.darkened(0.2), true, 0.3)
			site.geo.prism("metal", t + Vector3(5.6, 1.4, 1.9), 1.5, 1.5, 7.0, 10, STEEL.lerp(RUST, 0.5), Basis(Vector3.UP, 0.3) * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.0))
			site.solid(t + Vector3(4.6, 1.5, 1.2), Vector3(7.0, 3.0, 3.0), Basis(Vector3.UP, 0.3))
		var mast := c + Vector3(sx * -4.0, 0, -6.0)
		site.geo.tube("metal", mast, mast + Vector3(0, 18.0, 0), 0.18, STEEL)
		for i in 5:
			site.geo.tube("metal", mast + Vector3(0, 3.0 + i * 3.0, 0), mast + Vector3(1.2, 3.0 + i * 3.0, 0.8), 0.04, STEEL, 4)
		site.grapple(mast + Vector3(0, 16.0, 0), Vector3(2.4, 0.5, 2.4), RUST)
		site.geo.box("blink", mast + Vector3(0, 18.2, 0), Vector3(0.4, 0.4, 0.4), Color.WHITE)
		site.solid(mast + Vector3(0, 8.0, 0), Vector3(0.4, 16.0, 0.4))
		site.pickups.append({"pos": c + Vector3(0, 0.8, 0), "kind": "sniper", "fixed": true})
		site.spots.append(c + Vector3(sx * 3.0, 0.7, -1.5))
		# Boulders and slabs on the mesa top for cover along the road.
		var stones := [Vector2(72, -204), Vector2(112, -158), Vector2(114, -201), Vector2(140, -196), Vector2(176, -146), Vector2(182, -204)]
		for i in 6:
			var p := Vector3(sx * stones[i].x, 0, stones[i].y)
			p.y = ground(p.x, p.z)
			var r := Vector3(2.4 + (i % 3), 1.6 + (i % 2), 2.0 + ((i + 1) % 3))
			site.geo.blob("rock", p + Vector3(0, r.y * 0.4, 0), r, ROCK, i * 11 + int(sx * 5.0))
			site.solid(p + Vector3(0, r.y * 0.4, 0), r * 1.4)
	# Strata buttresses along the mesa cliff either side of each ramp cut, for the eye to sit on.
	for sx: float in [-1.0, 1.0]:
		for off in [-24.0, -15.0, 15.0, 24.0, 50.0, -50.0]:
			var x: float = sx * MESA_RAMP_X + off
			var z := mesa_edge(x)
			var depth := 9.0
			site.box("rock", Vector3(x, 6.0, z - depth * 0.5 + 1.2), Vector3(8.0, 14.0, depth), ROCK)

# ------------------------------------------------------------------ the arch

# Old wind pumps mark the mesa crossing. The small ones stand on the
# solid arch kerbs, the larger skeletal towers beyond the northern rim.
static func _wind_pumps(site: Site, west: float, east: float, top: float) -> void:
	for i in 6:
		var near := i < 2
		var base := Vector3(lerpf(west + 6, east - 6, float(i)), top, ARCH_Z - 7.4) if near else Vector3(-174 + (i - 2) * 98, 0, -238 - 12 * (i % 3))
		var h := 9.5 if near else 61.0 + 9 * (i % 3)
		var radius := h * 0.23
		var hub := base + Vector3.UP * h
		for sign_x in [-1, 1]:
			var foot := base + Vector3(sign_x * 0.14 * h, 0, 0)
			site.geo.tube("metal", foot, hub, h * 0.018, STEEL)
			for j in 5:
				var a := foot.lerp(hub, j * 0.18)
				var b := foot.lerp(hub, (j + 1) * 0.18)
				b.x = 2 * hub.x - b.x
				site.geo.tube("metal", a, b, h * 0.008, RUST, 4)
		var axis := Vector3(0.8, 0, 0.6)
		site.geo.tube("metal", hub - axis * radius, hub + axis * radius * 0.55, radius * 0.14, RUST)
		var rotor := hub + axis * radius * 0.45
		for j in 12:
			if (i + j * 5) % 17 == 1:
				continue
			var turn := Basis(Vector3.UP, atan2(axis.x, axis.z)) * Basis(Vector3.BACK, TAU * j / 12 + i * 0.39)
			site.geo.tube("metal", rotor, rotor + turn.y * radius * 0.5, radius * 0.025, STEEL, 4)
			site.geo.box("metal", rotor + turn.y * radius * 0.69, Vector3(0.19, 0.62, 0.043) * radius, RUST if j % 3 == 0 else CANVAS, turn * Basis(Vector3.UP, 0.32))
		if near:
			site.geo.box("lamp", base + Vector3.UP * 3.5, Vector3(1.6, 0.25, 0.34), Color.WHITE)

static func _arch(site: Site) -> void:
	# Where the gorge's rims are at the arch's line.
	var rx := river_x(ARCH_Z)
	var west := rx
	var east := rx
	while ground(west, ARCH_Z) < MESA_Y - 0.4 and west > rx - 60.0:
		west -= 0.5
	while ground(east, ARCH_Z) < MESA_Y - 0.4 and east < rx + 60.0:
		east += 0.5
	west -= 8.0
	east += 8.0
	var top := MESA_Y + 0.05
	_wind_pumps(site, west, east, top)
	var width := 16.0
	site.brush("rock", Vector3(west, top - 4.0, ARCH_Z - width * 0.5), Vector3(east, top, ARCH_Z + width * 0.5), ROCK)
	# The span's underside: a thick curve of rock from wall to wall, and ragged lips on its edges.
	var span := east - west
	for i in 13:
		var t := float(i) / 12.0
		var x := lerpf(west + 4.0, east - 4.0, t)
		var sag := 4.0 + 9.0 * pow(absf(t - 0.5) * 2.0, 2.2)
		site.geo.blob("rock", Vector3(x, top - 3.0 - sag * 0.5, ARCH_Z + sin(i * 1.7) * 1.2), Vector3(span / 10.0, sag * 0.6 + 1.5, width * 0.48), ROCK, 40 + i, i * 0.4, 8, 5, 0.22)
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var x := lerpf(west + 6.0, east - 6.0, float(i) / 8.0)
			var r := Vector3(2.6 + (i % 3) * 0.8, 0.9 + (i % 2) * 0.4, 1.2)
			var p := Vector3(x, top + r.y * 0.35, ARCH_Z + side * (width * 0.5 - 0.6))
			site.geo.blob("rock", p, r, ROCK, 70 + i + int(side * 9.0), 0.0, 7, 4, 0.25)
			site.solid(p, Vector3(r.x * 1.5, r.y * 1.2, 1.6))
		# The arch's legs merge into the gorge walls.
		for x in [west + 2.0, east - 2.0]:
			site.geo.blob("rock", Vector3(x, 2.0, ARCH_Z + side * 3.0), Vector3(7.0, 12.0, 8.0), ROCK, 90 + int(x) + int(side), 0.3, 8, 6, 0.2)
	# Hanging fins under the arch, on the grapple layer.
	for i in 4:
		var x := lerpf(west + 14.0, east - 14.0, float(i) / 3.0)
		site.grapple(Vector3(x, top - 8.5 - (i % 2) * 1.5, ARCH_Z + (i % 2) * 3.0 - 1.5), Vector3(2.2, 3.4, 1.8), ROCK.darkened(0.35))
	site.pickups.append({"pos": Vector3(rx, top + 0.8, ARCH_Z), "kind": "glaive", "fixed": true})
	site.spots.append(Vector3(rx - 6.0, top + 0.7, ARCH_Z + 3.0))
	site.set_meta("arch", Vector2(west, east))

# ------------------------------------------------------------------ the cave stairs

static func _tunnels(site: Site) -> void:
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * TUNNEL_X
		var edge := mesa_edge(x)
		var foot := Vector3(x, 0.05, edge + 5.0)
		var head := Vector3(x, MESA_Y + 0.05, -170.2)
		# A slab under the foot and a landing at the top, so neither end meets bare ground.
		site.brush("rock", Vector3(x - 2.4, -1.0, foot.z), Vector3(x + 2.4, foot.y, foot.z + 4.0), ROCK)
		site.brush("rock", Vector3(x - 2.4, 8.0, head.z - 4.0), Vector3(x + 2.4, head.y, head.z), ROCK)
		site.flight("rock", foot, head, 3.0, ROCK.darkened(0.1))
		# The cleft's walls and the cave roof over its lower half.
		for side: float in [-1.0, 1.0]:
			site.brush("rock", Vector3(x + side * 1.6, -1.0, edge + 2.0), Vector3(x + side * 4.8, MESA_Y + 0.05, -168.0), ROCK)
		var roof_from := edge - 1.0
		var roof_to := edge - 21.0
		site.brush("rock", Vector3(x - 4.8, MESA_Y - 2.0, roof_to), Vector3(x + 4.8, MESA_Y + 0.05, roof_from), ROCK)
		# Rocks round the open top of the cleft, so a car on the mesa does not drop in.
		for i in 5:
			var z := lerpf(roof_to - 2.0, -169.0, float(i) / 4.0)
			for side: float in [-1.0, 1.0]:
				var p := Vector3(x + side * 3.4, MESA_Y + 0.5, z)
				site.geo.blob("rock", p, Vector3(1.4, 1.1, 2.0), ROCK, 120 + i + int(side * 4.0))
				site.solid(p, Vector3(1.8, 1.8, 3.0))
		site.light(Vector3(x, 5.0, edge - 10.0), Color(1.0, 0.6, 0.3), 12.0)
		site.geo.box("lamp", Vector3(x + 1.5, 6.0, edge - 10.0), Vector3(0.1, 0.4, 0.4), Color.WHITE)
		site.geo.box("lamp", Vector3(x - 1.5, 2.0, edge - 2.0), Vector3(0.1, 0.4, 0.4), Color.WHITE)
		site.pickups.append({"pos": Vector3(x, 0.85, edge + 9.0), "kind": "shotgun", "fixed": true})
		site.spots.append(Vector3(x, MESA_Y + 0.75, -174.0))
		site.spawns.append(Vector3(x, 0.65, edge + 12.0))

# ------------------------------------------------------------------ the riverbed

static func _riverbed(site: Site) -> void:
	# Boulders along the bed's edges (the middle is the lane), a wrecked bus, a pipeline overhead.
	for i in 26:
		var z := -186.0 + i * 15.0
		if absf(z) < 14.0 or absf(z - 95.0) < 22.0 or z > 176.0:
			continue
		var near_cut := false
		for cut in [Vector2(-14, -57), Vector2(10, -84), Vector2(16, 24), Vector2(-2, 68)]:
			if Vector2(river_x(z), z).distance_to(cut) < 16.0:
				near_cut = true
		if near_cut:
			continue
		var rx := river_x(z)
		var r := _river(rx, z)
		var side := -1.0 if i % 2 == 0 else 1.0
		var half := _bed_half(z, side) - 3.0
		var p := Vector3(rx + side * half, 0, z + float((i * 7) % 9) - 4.0)
		p.y = ground(p.x, p.z)
		var size := Vector3(2.0 + (i % 3), 1.4 + (i % 4) * 0.5, 1.8 + ((i + 2) % 3))
		site.geo.blob("rock", p + Vector3(0, size.y * 0.3, 0), size, ROCK, 200 + i, i * 0.7)
		site.solid(p + Vector3(0, size.y * 0.3, 0), size * 1.3)
	var bus := on_ground(river_x(-118.0) - 9.0, -118.0, 0.0)
	site.box("metal", bus + Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 11.0), OCHRE.darkened(0.15), true, 0.35)
	site.geo.box("metal", bus + Vector3(0, 2.7, 0), Vector3(2.8, 0.2, 10.6), RUST, Basis(Vector3.UP, 0.35))
	for i in 5:
		site.geo.box("metal", bus + Vector3(sin(0.35) * (-4.0 + i * 2.0) + 1.52 * cos(0.35), 1.9, cos(0.35) * (-4.0 + i * 2.0) - 1.52 * sin(0.35)), Vector3(0.05, 0.9, 1.4), STEEL, Basis(Vector3.UP, 0.35))
	# The pipeline on trestles across the bed, 8 m over it: a beam to hook.
	var pz := -128.0
	var px := river_x(pz)
	var pipe_y := BED_Y + 8.0
	site.geo.tube("metal", Vector3(px - 30.0, pipe_y, pz), Vector3(px + 30.0, pipe_y, pz), 0.6, RUST, 8)
	site.grapple(Vector3(px, pipe_y, pz), Vector3(10.0, 1.2, 1.2), RUST)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(px + side * 26.0, 0, pz)
		foot.y = ground(foot.x, foot.z)
		site.geo.box("metal", Vector3(foot.x, (foot.y + pipe_y) * 0.5, pz), Vector3(0.5, pipe_y - foot.y + 0.6, 0.5), STEEL)
	# The plunge pool: a dry fall at the north end, its lip of hanging rock.
	var pool := Vector3(river_x(-200.0), BED_Y, -200.0)
	for i in 6:
		var p := pool + Vector3(-18.0 + i * 7.0, 0, -6.0 - (i % 2) * 2.0)
		p.y = ground(p.x, p.z)
		site.geo.blob("rock", p + Vector3(0, 1.0, 0), Vector3(2.5, 2.0, 2.0), ROCK, 300 + i)
		site.solid(p + Vector3(0, 1.0, 0), Vector3(3.6, 3.0, 3.0))
	site.pickups.append({"pos": on_ground(pool.x, pool.z + 6.0, 0.8), "kind": "flak", "fixed": true})
	site.spots.append(on_ground(pool.x + 6.0, pool.z + 10.0, 0.7))
	site.spots.append(on_ground(river_x(-60.0), -60.0, 0.7))

# ------------------------------------------------------------------ the stone head

static func _head(site: Site) -> void:
	var base := Vector3(HEAD.x, ground(HEAD.x, HEAD.z), HEAD.z)
	# It faces north, up the river at the dam: the face is on the -z side.
	var face := base + Vector3(0, 0, -6.0)
	site.geo.blob("rock", base + Vector3(0, 10.0, 0), Vector3(8.0, 13.0, 7.0), ROCK.lightened(0.05), 501, 0.0, 12, 9, 0.06)
	# Brow, nose, lips and chin: broad weathered planes.
	site.geo.box("rock", face + Vector3(0, 15.0, -1.2), Vector3(13.0, 2.2, 3.0), ROCK, Basis(Vector3.RIGHT, 0.15))
	site.geo.box("rock", face + Vector3(0, 9.0, -2.2), Vector3(2.8, 6.0, 2.6), ROCK, Basis(Vector3.RIGHT, -0.25))
	site.geo.box("rock", face + Vector3(0, 5.2, -1.6), Vector3(6.0, 1.0, 2.0), ROCK.darkened(0.15))
	site.geo.box("rock", face + Vector3(0, 4.2, -1.5), Vector3(5.4, 0.9, 2.0), ROCK)
	site.geo.blob("rock", face + Vector3(0, 1.5, -0.8), Vector3(5.5, 3.0, 3.5), ROCK, 502)
	# Long ears, hollow cheeks, a flat weathered crown.
	for side: float in [-1.0, 1.0]:
		site.geo.box("rock", base + Vector3(side * 8.0, 11.0, 0.5), Vector3(1.6, 9.0, 3.2), ROCK.darkened(0.08), Basis(Vector3.FORWARD, side * 0.06))
		site.geo.box("rock", face + Vector3(side * 4.6, 7.8, -0.2), Vector3(2.6, 5.0, 2.0), ROCK.darkened(0.12), Basis(Vector3.UP, side * 0.45))
	site.geo.box("rock", base + Vector3(0, 21.6, 0.3), Vector3(13.4, 2.4, 11.0), ROCK.lightened(0.04), Basis(Vector3.RIGHT, -0.05))
	# Its topknot fell off long ago and lies behind it, half buried.
	var knot := base + Vector3(10.0, 1.6, 11.0)
	site.geo.prism("rock", knot + Vector3(0, 0, -2.0), 3.4, 3.0, 4.0, 12, Color(0.6, 0.34, 0.24), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5))
	site.solid(knot, Vector3(7.0, 4.0, 5.0), Basis(Vector3.UP, 0.5))
	# Sunk to the shoulders in the bed.
	for side: float in [-1.0, 1.0]:
		site.geo.blob("rock", base + Vector3(side * 11.0, 1.0, 3.0), Vector3(7.0, 3.5, 7.0), ROCK.darkened(0.05), 520 + int(side))
	# The carved socket and the eye in it.
	site.geo.blob("rock", face + Vector3(0, 12.6, -1.4), Vector3(3.6, 2.2, 1.0), Color(0.18, 0.12, 0.1), 530, 0.0, 10, 5, 0.05)
	var eye := Eyes.mounted(5.6, Color(0.55, 0.95, 0.8))
	eye.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 5.6), face + Vector3(0, 12.6, -2.5))
	site.root.add_child(eye)
	site.light(face + Vector3(0, 12.0, -5.0), Color(0.5, 1.0, 0.85), 11.0)
	# The rock: only the head, no more.
	site.solid(base + Vector3(0, 8.0, 0), Vector3(14.0, 20.0, 12.0))
	site.solid(base + Vector3(0, 20.5, 0.3), Vector3(13.4, 4.6, 11.0))
	for side: float in [-1.0, 1.0]:
		site.solid(base + Vector3(side * 11.0, 1.0, 3.0), Vector3(10.0, 4.5, 9.0))
	site.pickups.append({"pos": on_ground(HEAD.x, HEAD.z - 14.0, 0.8), "kind": "flak", "fixed": true})
	site.spots.append(on_ground(HEAD.x - 18.0, HEAD.z - 4.0, 0.7))
	site.spots.append(on_ground(HEAD.x + 20.0, HEAD.z + 6.0, 0.7))

# ------------------------------------------------------------------ the eye in the mesa

# The map's great eye, cut into a buttress of the mesa cliff and looking south over the divide:
# carved lids and brow, rust weeping from the lower lid, lamps at its foot for after dark.
const CLIFF_EYE_X := -86.0

static func _cliff_eye(site: Site) -> void:
	var front := mesa_edge(CLIFF_EYE_X) + 7.0
	var w := 32.0
	var h := 14.0
	var c := Vector3(CLIFF_EYE_X, 19.0, front)
	var stone := Color(0.80, 0.68, 0.52)
	var dark := Color(0.15, 0.10, 0.08)
	# The buttress, in strata, stepping back as it rises.
	var y := ground(CLIFF_EYE_X, front) - 3.0
	var layer := 0
	while y < 34.0:
		var tall := 3.2 + float((layer * 5) % 3) * 0.7
		var over := y > c.y + h * 0.5 + 3.0
		var back := 1.5 if over else 0.0
		var wide := 54.0 - (8.0 if over else 0.0)
		var width := wide + float(layer % 2) * 1.4
		var colour := ROCK.darkened(0.16 if layer % 3 == 1 else 0.03)
		if y < 12.0:
			# The west cave stair predates the eye. Leave a real passage through
			# the lower rock courses instead of sealing its entrance.
			for span in [[c.x - width * 0.5, -97.2], [-92.8, c.x + width * 0.5]]:
				site.box("rock", Vector3((span[0] + span[1]) * 0.5, y + tall * 0.5, front - back - 7.0), Vector3(span[1] - span[0], tall, 14.0), colour)
		else:
			site.box("rock", Vector3(c.x, y + tall * 0.5, front - back - 7.0), Vector3(width, tall, 14.0), colour)
		y += tall
		layer += 1
	for side: float in [-1.0, 1.0]:
		site.geo.blob("rock", Vector3(c.x + side * 28.0, 12.0, front - 5.0), Vector3(8.0, 15.0, 8.0), ROCK, 610 + int(side))
	# The socket, then lids and brow as carved blocks along the two arcs.
	for i in 24:
		var u := -1.0 + 2.0 * (i + 0.5) / 24.0
		var top := h * 0.5 * (1.0 - u * u)
		site.geo.box("rock", c + Vector3(u * w * 0.5, top * 0.075, 0.12), Vector3(w / 24.0 + 0.06, maxf(top * 1.85, 0.1), 0.25), dark)
	for arc in [[1.0, 1.25, 1.8], [-0.85, 1.1, 1.4], [1.0, 2.0, 1.2]]:
		var sgn: float = arc[0]
		var grow: float = arc[1]
		for i in 16:
			var u0 := -1.0 + 2.0 * i / 16.0
			var u1 := -1.0 + 2.0 * (i + 1) / 16.0
			var p0 := Vector3(u0 * w * 0.5 * (1.0 + (grow - 1.0) * 0.3), sgn * h * 0.5 * grow * (1.0 - u0 * u0), 0)
			var p1 := Vector3(u1 * w * 0.5 * (1.0 + (grow - 1.0) * 0.3), sgn * h * 0.5 * grow * (1.0 - u1 * u1), 0)
			var mid := (p0 + p1) * 0.5
			var depth := 1.3 if grow < 2.0 else 2.1
			site.geo.box("rock", c + mid + Vector3(0, 0, depth * 0.5), Vector3((p1 - p0).length() + 0.25, arc[2], depth), stone.darkened(0.12 if i % 3 == 0 else 0.0), Basis(Vector3.BACK, atan2(p1.y - p0.y, p1.x - p0.x)))
	for i in 7:
		var x := -9.6 + i * 3.2
		var lid := -h * 0.5 * 0.85 * (1.0 - pow(x / (w * 0.5), 2.0))
		var long := 3.5 + float((i * 7) % 5) * 1.5
		site.geo.box("rock", c + Vector3(x, lid - long * 0.5 - 0.8, 0.12), Vector3(0.65, long, 0.2), RUST)
	for i in 9:
		var u := -0.8 + 1.6 * i / 8.0
		var p := Vector3(u * w * 0.5 * 1.08, h * 0.5 * 1.25 * (1.0 - u * u) + 1.4, 0)
		site.geo.box("rock", c + p + Vector3(0, 0, 0.55), Vector3(0.6, 2.5, 1.1), stone.darkened(0.2), Basis(Vector3.BACK, -u * 0.6))
	var eye := Eyes.mounted(15.0, Color(0.95, 0.62, 0.25))
	eye.name = "DustbowlEye"
	eye.transform = Transform3D(Basis().scaled(Vector3.ONE * 24.5), c + Vector3(0, 0.2, 0.32))
	site.root.add_child(eye)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(c.x + side * 11.0, 0, front + 12.0)
		foot.y = ground(foot.x, foot.z)
		var head_y := foot.y + 9.0
		site.geo.box("metal", Vector3(foot.x, foot.y + 4.5, foot.z), Vector3(0.35, 9.0, 0.35), STEEL)
		site.geo.box("lamp", Vector3(foot.x, head_y, foot.z - 0.3), Vector3(1.3, 0.7, 0.3), Color(1.0, 0.78, 0.5))
		site.solid(Vector3(foot.x, foot.y + 4.5, foot.z), Vector3(0.35, 9.0, 0.35))
		site.light(Vector3(foot.x, head_y + 2.0, foot.z - 3.0), Color(1.0, 0.68, 0.4), 26.0)

# ------------------------------------------------------------------ the port town

# Low domed houses, moisture towers and signs scattered over the open ground, in clusters: what makes
# the divide a place people live in. Nothing is put where a route, a spawn or a pickup already is.
static func _town_clear(site: Site, p: Vector2, room: float) -> bool:
	if PORT.grow(room + 2.0).has_point(p) or p.distance_to(Vector2(54, -156)) < 13.0 + room or p.distance_to(Vector2(226, -155)) < 11.0 + room:
		return false
	if absf(p.x) > EDGE.x - 14.0 or absf(p.y) > EDGE.y - 14.0:
		return false
	var h := ground(p.x, p.y)
	for offset in [Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)]:
		if absf(ground(p.x + offset.x, p.y + offset.y) - h) > 1.3:
			return false
	for sx: float in [-1.0, 1.0]:
		if absf(p.x - sx * BASE_X) < 56.0 and absf(p.y) < 58.0:
			return false
	if p.distance_to(PUMP) < 30.0 + room or p.distance_to(RIG) < 32.0 + room or p.distance_to(Vector2(HEAD.x, HEAD.z)) < 28.0:
		return false
	if absf(p.x - CLIFF_EYE_X) < 36.0 and p.y < -88.0:
		return false
	for point in site.spawns:
		if Vector2(point.x, point.z).distance_to(p) < room + 4.0:
			return false
	for item in site.pickups:
		if Vector2(item.pos.x, item.pos.z).distance_to(p) < room + 3.0:
			return false
	for point in site.spots:
		if Vector2(point.x, point.z).distance_to(p) < room + 2.5:
			return false
	for graph in [[site.nav, site.edges, 2.2], [site.vnodes, site.vedges, 4.5]]:
		var nodes: Dictionary = graph[0]
		for edge in graph[1]:
			var a: Vector3 = nodes[edge[0]]
			var b: Vector3 = nodes[edge[1]]
			var flat_a := Vector2(a.x, a.z)
			var ab := Vector2(b.x, b.z) - flat_a
			var t := clampf((p - flat_a).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
			if p.distance_to(flat_a + ab * t) < room + float(graph[2]):
				return false
	return true

static func _town(site: Site) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90417
	var centres := [Vector2(-135, 62), Vector2(135, -62), Vector2(-70, 110), Vector2(70, -105), Vector2(-135, -72), Vector2(135, 78),
		Vector2(55, 120), Vector2(-48, -112), Vector2(-178, 130), Vector2(178, -128), Vector2(182, 138), Vector2(-188, -105)]
	var taken: Array = []
	var built: Array = []
	var index := 0
	var bars := 0
	var bar_centres: Array = []
	var crowd := Civilians.new()
	crowd.name = "PortCivilians"
	site.root.add_child(crowd)
	PortExpansion.build(site, crowd)
	for centre: Vector2 in centres:
		var made := 0
		for attempt in 140:
			if made >= 7:
				break
			var want_bar: bool = bars < 3 and made == 0
			var r := 6.4 if want_bar else rng.randf_range(3.7, 5.3)
			var p := centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 23.0)
			if not _town_clear(site, p, r + 1.0):
				continue
			var crowded := false
			for other: Vector3 in taken:
				if Vector2(other.x, other.y).distance_to(p) < other.z + r + 1.4:
					crowded = true
					break
			if crowded:
				continue
			if want_bar:
				# Cantinas need a level pad at both doorways so steps meet the ground cleanly.
				var hi0 := ground(p.x, p.y)
				var lo0 := hi0
				for dx: float in [-3.5, 0.0, 3.5]:
					for dz: float in [-4.8, -4.0, 0.0, 4.0, 4.8]:
						var g0 := ground(p.x + dx, p.y + dz)
						hi0 = maxf(hi0, g0)
						lo0 = minf(lo0, g0)
				if hi0 - lo0 > 0.6:
					continue
			taken.append(Vector3(p.x, p.y, r))
			made += 1
			index += 1
			if want_bar:
				var top := ground(p.x, p.y)
				for dx in [-3.5, 0.0, 3.5]:
					for dz in [-4.0, 0.0, 4.0]:
						top = maxf(top, ground(p.x + dx, p.y + dz))
				PortBars.build(site, Vector3(p.x, top + 0.03, p.y), bars, crowd)
				bar_centres.append(Vector3(p.x, top + 0.03, p.y))
				built.append({"pos": Vector3(p.x, top, p.y), "top": top + 3.9, "r": 6.0, "kind": "bar"})
				bars += 1
				continue
			built.append(_adobe_building(site, p, rng, index, r))
		if made > 0:
			# A moisture tower per cluster, on a clear lot near the first building.
			for tries in 18:
				var q := centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(7.0, 15.0)
				if _town_clear(site, q, 1.3):
					_moisture_tower(site, q, rng, index)
					break
			# Warm cluster light: keeps the settlement readable as a group at night.
			var glow := OmniLight3D.new()
			glow.light_color = Color(1.0, 0.54, 0.25)
			glow.light_energy = 6.5
			glow.omni_range = 42.0
			glow.omni_attenuation = 0.75
			glow.shadow_enabled = false
			glow.position = Vector3(centre.x, ground(centre.x, centre.y) + 5.0, centre.y)
			site.root.add_child(glow)
	_connect_town(site, built, rng)
	_town_square(site, centres, built, rng)
	if not bar_centres.is_empty():
		var b0: Vector3 = bar_centres[0]
		site.root.set_meta("dustbowl_cantina_out", [b0 + Vector3(3.4, 2.3, 10.8), b0 + Vector3(-0.8, 2.1, 3.4)])
		site.root.set_meta("dustbowl_cantina_in", [b0 + Vector3(0.5, 1.66, -3.1), b0 + Vector3(-0.7, 1.1, 1.8)])
		site.root.set_meta("dustbowl_cantina_night", [b0 + Vector3(3.4, 2.3, 10.8), b0 + Vector3(-0.8, 2.1, 3.4)])

# One adobe or weathered-concrete building family: flat roofs with parapets, shaded doorways,
# shopfronts, wings, courtyard walls, round towers, rooftop tanks and grounded clutter.
# Each cluster is painted in its own run of colours, so a settlement reads as a place rather than
# a scatter of the same beige box: lime-washed white, ochre adobe, oxide red, teal shiplap, grey
# board-formed concrete. A few buildings keep the bare mud of the ground they stand on.
const CLUSTER_PAINT := [
	[Color(0.90, 0.86, 0.76), Color(0.84, 0.74, 0.56), Color(0.72, 0.60, 0.44)],   # lime wash and mud
	[Color(0.86, 0.66, 0.34), Color(0.78, 0.52, 0.26), Color(0.90, 0.78, 0.52)],   # ochre adobe
	[Color(0.70, 0.36, 0.24), Color(0.62, 0.30, 0.22), Color(0.82, 0.56, 0.38)],   # oxide red
	[Color(0.42, 0.58, 0.56), Color(0.56, 0.68, 0.62), Color(0.34, 0.46, 0.46)],   # teal shiplap
	[Color(0.72, 0.71, 0.68), Color(0.62, 0.60, 0.56), Color(0.80, 0.78, 0.72)],   # board concrete
]
static func _adobe_building(site: Site, p: Vector2, rng: RandomNumberGenerator, index: int, clearance: float) -> Dictionary:
	var palette: Array = CLUSTER_PAINT[(index / 7) % CLUSTER_PAINT.size()]
	var family := index % 4
	var w := 6.0 + rng.randf_range(-0.4, 0.6)
	var d := 4.4 + rng.randf_range(-0.3, 0.5)
	var h := 3.1
	if family == 2:
		h = 4.5
	elif family == 3:
		h = 3.5
	var tint: Color = palette[index % palette.size()] if family != 3 else Color(0.67, 0.64, 0.59)
	var yaw: float = float(index % 4) * PI * 0.5 + rng.randf_range(-0.12, 0.12)
	var basis := Basis(Vector3.UP, yaw)
	var floor_y := ground(p.x, p.y)
	for corner: Vector2 in [Vector2(-w * 0.5, -d * 0.5), Vector2(w * 0.5, -d * 0.5), Vector2(-w * 0.5, d * 0.5), Vector2(w * 0.5, d * 0.5)]:
		var q: Vector2 = p + Vector2(cos(yaw) * corner.x + sin(yaw) * corner.y, -sin(yaw) * corner.x + cos(yaw) * corner.y)
		floor_y = maxf(floor_y, ground(q.x, q.y))
	var o := Vector3(p.x, floor_y, p.y)
	var dark := Color(0.12, 0.09, 0.07)
	var wood := Color(0.34, 0.22, 0.13)
	var cloths := [Color(0.72, 0.60, 0.44), Color(0.62, 0.32, 0.24), Color(0.40, 0.46, 0.44), Color(0.78, 0.70, 0.55)]
	var canvas: Color = cloths[index % 4]
	var part := func(local: Vector3, size: Vector3, color: Color, solid := false, mat := "concrete", turn := 0.0) -> void:
		var at: Vector3 = o + basis * local
		var b := basis * Basis(Vector3.UP, turn)
		site.geo.box(mat, at, size, color, b)
		if solid:
			site.solid(at, size, b)
	# Foundation apron, main walls, base shadow and roof slab with parapets.
	part.call(Vector3(0, -0.55, 0), Vector3(w + 0.6, 1.5, d + 0.6), tint.darkened(0.24))
	part.call(Vector3(0, h * 0.5, 0), Vector3(w, h, d), tint, true)
	part.call(Vector3(0, 0.2, 0), Vector3(w + 0.1, 0.4, d + 0.1), tint.darkened(0.15))
	part.call(Vector3(0, h + 0.06, 0), Vector3(w + 0.32, 0.12, d + 0.32), tint.lightened(0.05))
	part.call(Vector3(0, h + 0.34, d * 0.5 + 0.04), Vector3(w + 0.32, 0.46, 0.24), tint.darkened(0.07))
	part.call(Vector3(0, h + 0.34, -d * 0.5 - 0.04), Vector3(w + 0.32, 0.46, 0.24), tint.darkened(0.07))
	for sx: float in [-1.0, 1.0]:
		part.call(Vector3(sx * (w * 0.5 + 0.04), h + 0.34, 0), Vector3(0.24, 0.46, d - 0.2), tint.darkened(0.07))
	# Doorway, frame, step and warm lamp.
	var door_x: float = rng.randf_range(-(w * 0.5 - 1.4), w * 0.5 - 1.4)
	var zf: float = d * 0.5 + 0.05
	part.call(Vector3(door_x, 1.1, zf), Vector3(1.2, 2.2, 0.14), dark)
	for sx: float in [-1.0, 1.0]:
		part.call(Vector3(door_x + sx * 0.7, 1.15, zf + 0.05), Vector3(0.16, 2.3, 0.22), wood)
	part.call(Vector3(door_x, 2.34, zf + 0.06), Vector3(1.72, 0.2, 0.26), wood)
	part.call(Vector3(door_x, 0.09, zf + 0.42), Vector3(1.8, 0.18, 0.8), tint.darkened(0.12))
	part.call(Vector3(door_x, 2.58, zf + 0.16), Vector3(0.36, 0.2, 0.26), Color(1.0, 0.76, 0.5), false, "lamp")
	# Small recessed windows with shutters; some are lit from inside.
	for wx: float in [-w * 0.3, w * 0.3]:
		if absf(wx - door_x) < 1.2:
			continue
		part.call(Vector3(wx, 1.95, zf), Vector3(0.86, 0.86, 0.1), dark)
		for sx: float in [-1.0, 1.0]:
			part.call(Vector3(wx + sx * 0.52, 1.95, zf + 0.04), Vector3(0.22, 0.96, 0.14), wood)
		if rng.randf() < 0.5:
			part.call(Vector3(wx, 1.95, zf + 0.07), Vector3(0.55, 0.6, 0.06), Color(1.0, 0.72, 0.44), false, "lamp")
	for sx: float in [-1.0, 1.0]:
		for wz: float in [-d * 0.22, d * 0.22]:
			if rng.randf() < 0.7:
				part.call(Vector3(sx * (w * 0.5 + 0.05), 2.0, wz), Vector3(0.1, 0.74, 0.74), dark)
				if rng.randf() < 0.4:
					part.call(Vector3(sx * (w * 0.5 + 0.08), 2.0, wz), Vector3(0.06, 0.5, 0.5), Color(1.0, 0.72, 0.44), false, "lamp")
	# Shaded porch over the doorway.
	part.call(Vector3(door_x, 2.72, zf + 0.55), Vector3(2.9, 0.08, 1.3), canvas)
	for sx: float in [-1.0, 1.0]:
		part.call(Vector3(door_x + sx * 1.28, 1.35, zf + 1.05), Vector3(0.09, 2.7, 0.09), wood)
	part.call(Vector3(door_x, 2.66, zf + 1.16), Vector3(2.96, 0.1, 0.12), wood)
	# Family details.
	if family == 0:
		# Roof room, water tank and a washing line.
		part.call(Vector3(-w * 0.2, h + 0.9, -d * 0.16), Vector3(2.3, 1.65, 2.0), tint.darkened(0.1))
		part.call(Vector3(-w * 0.2, h + 1.79, -d * 0.16), Vector3(2.5, 0.14, 2.2), tint.lightened(0.04))
		part.call(Vector3(-w * 0.2, h + 0.95, -d * 0.16 + 1.02), Vector3(0.95, 1.85, 0.1), dark)
		var tank: Vector3 = o + basis * Vector3(w * 0.26, h + 0.1, d * 0.06)
		site.geo.prism("metal", tank, 0.72, 0.72, 1.55, 10, Color(0.52, 0.48, 0.42))
		site.geo.prism("metal", tank + Vector3(0, 1.55, 0), 0.12, 0.76, 0.4, 10, Color(0.36, 0.30, 0.24))
		for px: float in [-w * 0.34, w * 0.38]:
			part.call(Vector3(px, h + 1.05, -d * 0.36), Vector3(0.07, 2.1, 0.07), wood)
		part.call(Vector3(w * 0.02, h + 1.95, -d * 0.36), Vector3(w * 0.7, 0.035, 0.035), wood)
		for k in 3:
			var lx: float = -w * 0.12 + k * 0.75
			part.call(Vector3(lx, h + 1.55, -d * 0.36), Vector3(0.46, 0.72, 0.03), cloths[(index + k) % 4])
	elif family == 1:
		# Side wing and a walled forecourt with an open gate post.
		part.call(Vector3(w * 0.5 + 1.0, h * 0.42, -d * 0.08), Vector3(2.2, h * 0.84, d * 0.72), tint.lightened(0.06), true)
		part.call(Vector3(w * 0.5 + 1.0, h * 0.84 + 0.08, -d * 0.08), Vector3(2.4, 0.16, d * 0.76), tint.darkened(0.08))
		part.call(Vector3(-w * 0.5 + 1.15, 0.58, d * 0.5 + 0.95), Vector3(2.3, 1.16, 0.36), tint.darkened(0.13), true)
		part.call(Vector3(-w * 0.5 - 0.06, 0.58, d * 0.5 + 0.48), Vector3(0.36, 1.16, 1.0), tint.darkened(0.13), true)
		part.call(Vector3(-w * 0.5 + 2.34, 0.98, d * 0.5 + 0.95), Vector3(0.44, 1.96, 0.44), tint.darkened(0.08), true)
		part.call(Vector3(-w * 0.5 + 2.34, 2.02, d * 0.5 + 0.95), Vector3(0.24, 0.2, 0.24), Color(1.0, 0.74, 0.46), false, "lamp")
		# A bench and a water jar in the forecourt.
		part.call(Vector3(-w * 0.18, 0.45, d * 0.5 + 0.62), Vector3(1.5, 0.1, 0.42), wood)
		for sx: float in [-0.55, 0.55]:
			part.call(Vector3(-w * 0.18 + sx, 0.22, d * 0.5 + 0.62), Vector3(0.12, 0.44, 0.36), wood)
		var jar: Vector3 = o + basis * Vector3(w * 0.32, 0.0, d * 0.5 + 0.55)
		site.geo.prism("concrete", jar, 0.34, 0.24, 0.72, 9, Color(0.56, 0.32, 0.20))
	elif family == 2:
		# Two-storey shop house: open shopfront, counter, striped awning, sign and roof canopy.
		var sf: float = d * 0.5 + 0.04
		part.call(Vector3(-0.5, 1.08, sf), Vector3(2.6, 2.12, 0.14), dark)
		part.call(Vector3(-0.5, 0.55, sf + 0.42), Vector3(2.7, 1.05, 0.62), wood, true)
		for k in 3:
			part.call(Vector3(-1.35 + k * 0.85, 1.26, sf + 0.42), Vector3(0.62, 0.34, 0.46), [Color(0.76, 0.42, 0.26), Color(0.50, 0.62, 0.36), Color(0.84, 0.68, 0.34)][(index + k) % 3])
		part.call(Vector3(-0.5, 2.78, sf + 0.66), Vector3(3.1, 0.08, 1.4), canvas)
		for k in 3:
			part.call(Vector3(-1.6 + k * 1.1, 2.8, sf + 0.66), Vector3(0.5, 0.09, 1.42), cloths[(index + k + 1) % 4])
		for sx: float in [-2.05, 1.05]:
			part.call(Vector3(sx, 1.35, sf + 1.24), Vector3(0.09, 2.7, 0.09), wood)
		part.call(Vector3(-0.5, 3.32, sf + 0.05), Vector3(3.0, 0.3, 0.14), dark)
		part.call(Vector3(-0.5, 3.32, sf + 0.13), Vector3(2.8, 0.2, 0.06), Color.WHITE, false, "neon_cyan" if index % 2 == 0 else "neon_magenta")
		part.call(Vector3(w * 0.3, 3.85, sf), Vector3(0.7, 0.62, 0.07), Color(1.0, 0.74, 0.46), false, "lamp")
		for px: float in [-w * 0.38, w * 0.38]:
			for pz: float in [-d * 0.34, d * 0.2]:
				part.call(Vector3(px, h + 1.0, pz), Vector3(0.09, 2.0, 0.09), wood)
		part.call(Vector3(0, h + 2.05, -d * 0.07), Vector3(w * 0.72, 0.08, d * 0.6), cloths[(index + 1) % 4])
		for k in 4:
			part.call(Vector3(-w * 0.28 + k * w * 0.18, h + 1.9, -d * 0.07), Vector3(0.07, 0.22, d * 0.62), wood)
	else:
		# Concrete block with a round adobe tower, dome, communications mast and dish.
		var tower: Vector3 = o + basis * Vector3(w * 0.42, 0, d * 0.12)
		site.geo.prism("concrete", tower, 1.55, 1.42, h + 1.05, 12, tint)
		site.solid_cyl(tower, 1.55, h + 1.05)
		site.geo.blob("concrete", tower + Vector3(0, h + 1.02, 0), Vector3(1.56, 0.9, 1.56), tint.lightened(0.07), 900 + index, 0.0, 12, 6, 0.02)
		part.call(Vector3(w * 0.42, h + 0.5, d * 0.12 - 1.5), Vector3(0.9, 1.5, 0.12), dark)
		site.geo.tube("metal", tower + Vector3(0, h + 1.75, 0), tower + Vector3(0, h + 6.4, 0), 0.11, Color(0.24, 0.23, 0.22), 6)
		part.call(Vector3(w * 0.42, h + 5.2, d * 0.12), Vector3(2.3, 0.12, 0.12), Color(0.24, 0.23, 0.22), false, "metal")
		part.call(Vector3(w * 0.42, h + 5.8, d * 0.12), Vector3(1.4, 0.1, 0.1), Color(0.24, 0.23, 0.22), false, "metal")
		part.call(Vector3(w * 0.42, h + 6.55, d * 0.12), Vector3(0.24, 0.24, 0.24), Color(1.0, 0.5, 0.3), false, "lamp")
		var dish: Vector3 = o + basis * Vector3(w * 0.42 + 1.55, h * 0.55, d * 0.12)
		site.geo.prism("metal", dish, 0.9, 0.12, 0.3, 10, Color(0.68, 0.70, 0.68), Basis(Vector3.RIGHT, PI * 0.42))
	# Grounded clutter by the walls: crates, barrels, pots and a leaning board.
	for k in 3:
		var cx: float = rng.randf_range(-w * 0.42, w * 0.42)
		var side_z: float = (d * 0.5 + rng.randf_range(0.35, 0.85)) * (1.0 if k != 1 else -1.0)
		if k == 0:
			part.call(Vector3(cx, 0.34, side_z), Vector3(0.66, 0.68, 0.66), wood, false, "concrete", rng.randf_range(-0.4, 0.4))
			part.call(Vector3(cx + 0.08, 0.72, side_z), Vector3(0.5, 0.08, 0.5), wood)
		elif k == 1:
			part.call(Vector3(cx, 0.46, side_z), Vector3(0.56, 0.92, 0.56), Color(0.46, 0.24, 0.13), false, "metal", rng.randf_range(-0.3, 0.3))
		else:
			part.call(Vector3(cx, 0.28, side_z), Vector3(0.5, 0.56, 0.5), Color(0.60, 0.38, 0.24))
			part.call(Vector3(cx, 0.6, side_z), Vector3(0.34, 0.1, 0.34), Color(0.12, 0.09, 0.07))
	return {"pos": Vector3(p.x, floor_y, p.y), "top": floor_y + h + 0.5, "r": clearance, "kind": "house"}

# Links nearby buildings into streets: cloth-covered passages across the gap or low courtyard
# walls with open gate posts. Every link is checked clear of the vehicle lanes and nav edges.
static func _connect_town(site: Site, built: Array, rng: RandomNumberGenerator) -> void:
	var links := {}
	for i in built.size():
		var a: Dictionary = built[i]
		for j in range(i + 1, built.size()):
			var b: Dictionary = built[j]
			var pa := Vector2(a.pos.x, a.pos.z)
			var pb := Vector2(b.pos.x, b.pos.z)
			var dist := pa.distance_to(pb)
			if dist < 7.5 or dist > 15.0:
				continue
			var gap: float = dist - float(a.r) - float(b.r)
			if gap < 0.5 or gap > 6.5:
				continue
			if int(links.get(i, 0)) >= 2 or int(links.get(j, 0)) >= 2:
				continue
			var dir := (pb - pa) / dist
			var ok := true
			for t: float in [0.42, 0.5, 0.58]:
				var q: Vector2 = pa + (pb - pa) * t
				if not _town_clear(site, q, 1.15):
					ok = false
					break
			if not ok:
				continue
			var ya: float = a.pos.y
			var yb: float = b.pos.y
			var mid := (pa + pb) * 0.5
			var gy := maxf(ground(mid.x, mid.y), maxf(ya, yb))
			if absf(ya - yb) > 1.8:
				continue
			links[i] = int(links.get(i, 0)) + 1
			links[j] = int(links.get(j, 0)) + 1
			var yaw := atan2(dir.x, dir.y)
			if rng.randf() < 0.55:
				# Cloth-covered passage spanning between the two buildings.
				var a_edge := pa + dir * (float(a.r) * 0.58)
				var b_edge := pb - dir * (float(b.r) * 0.58)
				var c := (a_edge + b_edge) * 0.5
				var span := a_edge.distance_to(b_edge)
				if span < 1.2:
					continue
				var cloth: Color = [Color(0.72, 0.60, 0.44), Color(0.62, 0.32, 0.24), Color(0.40, 0.46, 0.44), Color(0.78, 0.70, 0.55)][i % 4]
				var y := gy + 3.2
				site.geo.box("concrete", Vector3(c.x, y, c.y), Vector3(3.2, 0.09, span), cloth, Basis(Vector3.UP, yaw))
				site.geo.box("concrete", Vector3(c.x, y + 0.06, c.y), Vector3(0.2, 0.13, span), Color(0.32, 0.21, 0.12), Basis(Vector3.UP, yaw))
				site.geo.box("concrete", Vector3(c.x, y + 0.03, c.y), Vector3(3.2, 0.08, 0.1), Color(0.32, 0.21, 0.12), Basis(Vector3.UP, yaw))
				_cable(site, Vector3(a_edge.x, y + 0.65, a_edge.y), Vector3(b_edge.x, y + 0.65, b_edge.y), 0.35)
				for t: float in [0.34, 0.66]:
					var h: Vector2 = c + dir * (span * (t - 0.5))
					site.geo.box("lamp", Vector3(h.x, y - 0.32, h.y), Vector3(0.2, 0.2, 0.28), Color.WHITE)
			else:
				# Low courtyard wall with an open gate between the two buildings.
				var a_edge := pa + dir * (float(a.r) * 0.6 + 0.2)
				var b_edge := pb - dir * (float(b.r) * 0.6 + 0.2)
				var span := a_edge.distance_to(b_edge)
				if span < 2.8:
					continue
				var gate_gap := 2.0
				var half := (span - gate_gap) * 0.5
				var tint: Color = Color(0.74, 0.64, 0.50) if (i + j) % 2 == 0 else Color(0.66, 0.60, 0.52)
				for side: float in [-1.0, 1.0]:
					var seg_c: Vector2 = (a_edge + dir * (half * 0.5)) if side < 0.0 else (b_edge - dir * (half * 0.5))
					var wy := ground(seg_c.x, seg_c.y)
					site.box("concrete", Vector3(seg_c.x, wy + 0.62, seg_c.y), Vector3(0.36, 1.24, half), tint, true, yaw)
					site.geo.box("concrete", Vector3(seg_c.x, wy + 1.3, seg_c.y), Vector3(0.5, 0.12, half + 0.18), tint.darkened(0.18), Basis(Vector3.UP, yaw))
				var gate_c := (a_edge + b_edge) * 0.5
				for gside: float in [-1.0, 1.0]:
					var pg: Vector2 = gate_c + dir * (gate_gap * 0.5 * gside)
					var pgy := ground(pg.x, pg.y)
					site.box("concrete", Vector3(pg.x, pgy + 0.95, pg.y), Vector3(0.46, 1.9, 0.46), tint.darkened(0.08), true, yaw)
					site.geo.box("lamp", Vector3(pg.x, pgy + 2.02, pg.y), Vector3(0.22, 0.18, 0.22), Color(1.0, 0.76, 0.48))

# Vendor awnings on clear lots near the clusters, away from the lanes and buildings.
static func _town_square(site: Site, centres: Array, built: Array, rng: RandomNumberGenerator) -> void:
	var count := 0
	for ci in centres.size():
		var centre: Vector2 = centres[ci]
		var anywhere := 0
		for tries in 10:
			if anywhere >= 2:
				break
			var q := centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(9.0, 19.0)
			if not _town_clear(site, q, 2.7):
				continue
			var near := false
			for other: Dictionary in built:
				if Vector2(other.pos.x, other.pos.z).distance_to(q) < float(other.r) + 2.9:
					near = true
					break
			if near:
				continue
			_vendor_stall(site, q, float(ci % 4) * PI * 0.5 + rng.randf_range(-0.3, 0.3), rng, count)
			count += 1
			anywhere += 1

static func _vendor_stall(site: Site, q: Vector2, yaw: float, rng: RandomNumberGenerator, index: int) -> void:
	var mark := Props.begin(site)
	var gy := ground(q.x, q.y)
	var basis := Basis(Vector3.UP, yaw)
	var o := Vector3(q.x, gy, q.y)
	var wood := Color(0.38, 0.25, 0.15)
	var cloths := [Color(0.70, 0.34, 0.26), Color(0.42, 0.50, 0.44), Color(0.78, 0.66, 0.44), Color(0.52, 0.34, 0.48)]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			site.box("metal", o + basis * Vector3(sx * 1.5, 1.3, sz * 1.0), Vector3(0.1, 2.6, 0.1), wood, true, yaw)
	site.box("concrete", o + basis * Vector3(0, 0.52, 0.45), Vector3(3.0, 1.04, 0.9), Color(0.46, 0.32, 0.20), true, yaw)
	site.box("concrete", o + basis * Vector3(0, 1.1, 0.45), Vector3(3.14, 0.12, 1.02), Color(0.62, 0.46, 0.30), true, yaw)
	site.geo.box("concrete", o + basis * Vector3(0, 2.66, 0), Vector3(3.9, 0.08, 3.0), cloths[index % 4], basis)
	site.geo.box("concrete", o + basis * Vector3(0, 2.75, 0), Vector3(0.1, 0.14, 3.0), wood, basis)
	for k in 3:
		var sx: float = -1.4 + k * 1.4
		site.geo.box("concrete", o + basis * Vector3(sx, 2.64, 0), Vector3(0.12, 0.1, 3.0), cloths[(index + k + 1) % 4], basis)
		for m in 3:
			var prod: Color = [Color(0.76, 0.42, 0.24), Color(0.50, 0.62, 0.34), Color(0.84, 0.68, 0.34)][(index + k + m) % 3]
			site.geo.box("concrete", o + basis * Vector3(-0.95 + m * 0.95, 1.24, 0.45), Vector3(0.7, 0.22, 0.62), prod, basis)
	site.geo.box("lamp", o + basis * Vector3(0, 2.36, 0.45), Vector3(0.3, 0.16, 0.3), Color.WHITE, basis)
	for k in 2:
		site.geo.box("concrete", o + basis * Vector3(rng.randf_range(-1.2, 1.2), 0.28, 1.35), Vector3(0.55, 0.55, 0.55), wood, basis)
	Props.end(mark, "stall")

static func _moisture_tower(site: Site, q: Vector2, rng: RandomNumberGenerator, index: int) -> void:
	var foot := Vector3(q.x, ground(q.x, q.y) - 0.3, q.y)
	var tall := rng.randf_range(7.5, 11.5)
	site.geo.prism("metal", foot, 0.42, 0.22, tall, 8, Color(0.55, 0.50, 0.43))
	for f in 4:
		site.geo.box("metal", foot + Vector3(0, tall * (0.45 + f * 0.12), 0), Vector3(2.1 - f * 0.3, 0.14, 0.55), Color(0.40, 0.36, 0.31), Basis(Vector3.UP, f * 0.8))
	site.geo.prism("metal", foot + Vector3(0, tall * 0.82, 0), 0.62, 0.40, 0.5, 8, Color(0.36, 0.32, 0.27))
	site.geo.box(["neon_cyan", "neon_magenta"][index % 2], foot + Vector3(0, tall + 0.35, 0), Vector3(0.28, 0.9, 0.28), Color.WHITE)
	site.solid_cyl(foot, 0.45, tall)
	for k in 3:
		site.geo.tube("metal", foot + Vector3(0, 0.1, 0) + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 1.3, foot + Vector3(0, 1.4, 0), 0.04, Color(0.2, 0.18, 0.16), 4)

# ------------------------------------------------------------------ west middle: the pump house

static func _pump_house(site: Site) -> void:
	var c := Vector3(PUMP.x, 0.0, PUMP.y)
	c.y = ground(c.x, c.z)
	var y0 := c.y - 1.0
	var y1 := c.y + 4.5
	# 18 x 12, broken down at the north-east corner. Doors south and west, a gap east.
	var walls := [
		[Vector3(-9, 0, -6), Vector3(3, 0, -5.2), y1], [Vector3(3, 0, -6), Vector3(9, 0, -5.2), c.y + 1.6],
		[Vector3(-9, 0, 5.2), Vector3(-2, 0, 6), y1], [Vector3(2, 0, 5.2), Vector3(9, 0, 6), y1],
		[Vector3(-9, 0, -5.2), Vector3(-8.2, 0, -1.6), y1], [Vector3(-9, 0, 1.6), Vector3(-8.2, 0, 5.2), y1],
		[Vector3(8.2, 0, -5.2), Vector3(9, 0, -2.0), c.y + 2.4], [Vector3(8.2, 0, 1.5), Vector3(9, 0, 5.2), y1],
	]
	for w in walls:
		var a: Vector3 = c + w[0]
		var b: Vector3 = c + w[1]
		site.brush("concrete", Vector3(a.x, y0, a.z), Vector3(b.x, w[2], b.z), WORN.lerp(CANVAS, 0.3))
	# Lintels over the doors, and the stumps of a roof.
	site.brush("concrete", c + Vector3(-2.0, 3.0, 5.2), c + Vector3(2.0, 4.5, 6.0), WORN)
	site.brush("concrete", c + Vector3(-9.0, 3.0, -1.6), c + Vector3(-8.2, 4.5, 1.6), WORN)
	for i in 4:
		site.geo.box("metal", c + Vector3(-6.5 + i * 4.0, 4.7, 0.0), Vector3(0.3, 0.4, 12.4), RUST)
	site.geo.box("metal", c + Vector3(-5.0, 4.6, -2.0), Vector3(8.0, 0.1, 5.0), RUST.lerp(STEEL, 0.5), Basis(Vector3.BACK, 0.05))
	# The pump: a squat drum, a flywheel and pipes, cover in the middle of the room.
	site.geo.prism("metal", c + Vector3(1.0, 0.0, -1.0), 1.6, 1.6, 2.4, 10, STEEL.lerp(RUST, 0.4))
	site.solid_cyl(c + Vector3(1.0, 0.0, -1.0), 1.6, 2.4)
	site.geo.prism("metal", c + Vector3(3.2, 1.6, -1.0), 1.3, 1.3, 0.3, 12, RUST, Basis(Vector3.RIGHT, PI * 0.5))
	site.geo.tube("metal", c + Vector3(1.0, 1.2, -1.0), c + Vector3(-7.0, 1.2, -1.0), 0.3, RUST)
	site.box("concrete", c + Vector3(-5.0, 0.5, 3.5), Vector3(3.0, 1.0, 1.4), STAIN)
	site.light(c + Vector3(0, 3.6, 0), Color(1.0, 0.7, 0.45), 11.0)
	site.spawns.append(c + Vector3(-5.0, 0.65, -2.6))
	site.pickups.append({"pos": c + Vector3(5.0, 0.8, 2.5), "kind": "shotgun", "fixed": true})
	site.spots.append(c + Vector3(-5.0, 0.7, 0.8))
	# The water tower: four legs, a tank, a catwalk; hook its frame to get up on the tank.
	var t := Vector3(PUMP.x - 18.0, 0.0, PUMP.y - 16.0)
	t.y = ground(t.x, t.z)
	for lx: float in [-3.5, 3.5]:
		for lz: float in [-3.5, 3.5]:
			site.box("metal", t + Vector3(lx, 7.0, lz), Vector3(0.5, 14.0, 0.5), STEEL)
	for y: float in [4.0, 9.0]:
		for side: float in [-3.5, 3.5]:
			site.geo.tube("metal", t + Vector3(-3.5, y, side), t + Vector3(3.5, y + 4.0, side), 0.08, STEEL, 4)
			site.geo.tube("metal", t + Vector3(side, y, -3.5), t + Vector3(side, y + 4.0, 3.5), 0.08, STEEL, 4)
	site.geo.prism("metal", t + Vector3(0, 13.4, 0), 4.6, 4.6, 0.3, 14, STEEL)
	site.geo.prism("metal", t + Vector3(0, 13.7, 0), 4.0, 4.0, 5.6, 14, OCHRE.lerp(CONCRETE, 0.5), Basis(), 0.0, RUST)
	site.geo.prism("metal", t + Vector3(0, 19.3, 0), 4.1, 0.3, 1.6, 14, RUST)
	site.solid_cyl(t + Vector3(0, 13.4, 0), 4.6, 5.9)
	site.grapple(t + Vector3(0, 12.6, 0), Vector3(7.6, 0.6, 7.6), STEEL)
	site.geo.box("concrete", t + Vector3(0, 16.0, -4.05), Vector3(4.0, 1.2, 0.05), TEAM[0].lerp(CONCRETE, 0.5))
	site.spots.append(t + Vector3(0, 19.7, 0))

# A many-bladed wind wheel on a lattice tower beside the pump house. It turns.
static func _wind_wheel(site: Site, life: Node3D) -> void:
	var p := Vector3(PUMP.x - 20.0, 0.0, PUMP.y + 14.0)
	p.y = ground(p.x, p.z)
	var geo := site.geo
	for lx: float in [-1.6, 1.6]:
		for lz: float in [-1.6, 1.6]:
			geo.tube("metal", p + Vector3(lx, 0, lz), p + Vector3(lx * 0.25, 11.0, lz * 0.25), 0.09, STEEL, 4)
	for y in [2.5, 5.5, 8.5]:
		var s: float = 1.6 * (1.0 - y / 11.0 * 0.75)
		geo.tube("metal", p + Vector3(-s, y, -s), p + Vector3(s, y, s), 0.05, STEEL, 4)
		geo.tube("metal", p + Vector3(s, y, -s), p + Vector3(-s, y, s), 0.05, STEEL, 4)
	geo.box("metal", p + Vector3(0, 11.2, 0.0), Vector3(0.6, 0.6, 1.4), RUST)
	geo.box("metal", p + Vector3(0, 11.4, 2.6), Vector3(0.06, 1.6, 2.4), OCHRE.darkened(0.2))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.42, 1.9, 0.04)
	for i in 16:
		var spin := Basis(Vector3.BACK, TAU * i / 16.0)
		tool.append_from(blade, 0, Transform3D(spin * Basis(Vector3.UP, 0.4), spin * Vector3(0, 1.55, 0)))
	var ring := TorusMesh.new()
	ring.inner_radius = 2.45
	ring.outer_radius = 2.6
	tool.append_from(ring, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	var rotor := MeshInstance3D.new()
	rotor.name = "WindWheel"
	rotor.mesh = tool.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.42, 0.34)
	mat.roughness = 0.7
	mat.metallic = 0.3
	rotor.material_override = mat
	rotor.position = p + Vector3(0, 11.2, -0.8)
	life.add_child(rotor)
	life.fans.append(rotor)

# ------------------------------------------------------------------ east middle: the drilling rig

static func _rig(site: Site) -> void:
	var c := Vector3(RIG.x, 0.0, RIG.y)
	c.y = ground(c.x, c.z)
	var deck := c.y + 6.5
	# The drill floor on a box substructure, 14 x 14, with a stair up its west side.
	site.brush("metal", c + Vector3(-7.0, 0.0, -7.0) + Vector3(0, deck - c.y - 0.6, 0), c + Vector3(7.0, deck - c.y, 7.0), STEEL)
	for lx: float in [-6.3, 6.3]:
		for lz: float in [-6.3, 6.3]:
			site.box("metal", c + Vector3(lx, (deck - c.y) * 0.5 - 0.6, lz), Vector3(1.2, deck - c.y + 0.6, 1.2), OCHRE.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		site.geo.tube("metal", c + Vector3(-6.3, 0.2, side * 6.3), c + Vector3(6.3, deck - c.y - 0.8, side * 6.3), 0.12, STEEL, 4)
		site.geo.tube("metal", c + Vector3(side * 6.3, 0.2, -6.3), c + Vector3(side * 6.3, deck - c.y - 0.8, 6.3), 0.12, STEEL, 4)
	# Rails on the north, east and south edges; the west is open for the stair.
	site.brush("metal", c + Vector3(-7.0, deck - c.y, -7.0), c + Vector3(7.0, deck - c.y + 1.1, -6.8), RUST)
	site.brush("metal", c + Vector3(6.8, deck - c.y, -7.0), c + Vector3(7.0, deck - c.y + 1.1, 7.0), RUST)
	site.brush("metal", c + Vector3(-7.0, deck - c.y, 6.8), c + Vector3(7.0, deck - c.y + 1.1, 7.0), RUST)
	var stair_bottom := Vector3(c.x - 23.0, ground(c.x - 23.0, c.z) + 0.02, c.z)
	site.brush("metal", Vector3(stair_bottom.x - 2.5, stair_bottom.y - 1.0, c.z - 1.6), Vector3(stair_bottom.x + 0.2, stair_bottom.y, c.z + 1.6), STEEL)
	site.flight("metal", stair_bottom, Vector3(c.x - 7.0, deck, c.z), 3.0, STEEL.lightened(0.1))
	# The derrick: four legs tapering up 30 m, bracing, a crown block; one leg bent and the top askew.
	var b0 := 5.0
	var b1 := 1.2
	var hgt := 30.0
	var legs: Array = []
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var from := Vector3(c.x + corner.x * b0, deck, c.z + corner.y * b0)
		var to := Vector3(c.x + corner.x * b1 + 1.2, deck + hgt, c.z + corner.y * b1 + 0.6)
		legs.append([from, to])
		site.geo.tube("metal", from, to, 0.28, OCHRE.darkened(0.15), 6)
		site.solid(from + Vector3(0, 1.5, 0), Vector3(0.7, 3.0, 0.7))
	for level in 9:
		var t := (level + 1) / 10.0
		for k in 4:
			var a: Vector3 = legs[k][0].lerp(legs[k][1], t)
			var b: Vector3 = legs[(k + 1) % 4][0].lerp(legs[(k + 1) % 4][1], t)
			if level == 5 and k == 1:
				site.geo.tube("metal", a, a.lerp(b, 0.4) + Vector3(0, -1.6, 0), 0.09, RUST, 4)
				continue
			site.geo.tube("metal", a, b, 0.09, STEEL, 4)
			if level < 8:
				var c2: Vector3 = legs[(k + 1) % 4][0].lerp(legs[(k + 1) % 4][1], t + 0.1)
				site.geo.tube("metal", a, c2, 0.06, STEEL, 4)
	var crown: Vector3 = (legs[0][1] + legs[2][1]) * 0.5
	site.geo.box("metal", crown + Vector3(0, 0.8, 0), Vector3(3.6, 1.6, 3.6), RUST, Basis(Vector3.BACK, 0.12))
	site.geo.box("blink", crown + Vector3(0, 1.9, 0), Vector3(0.5, 0.4, 0.5), Color.WHITE)
	site.geo.tube("metal", crown, crown + Vector3(0.3, -20.0, -0.2), 0.04, STEEL, 4)
	site.geo.box("metal", crown + Vector3(0.3, -18.0, -0.2), Vector3(1.4, 2.0, 1.0), STEEL)
	for y: float in [12.0, 20.0]:
		var t := y / hgt
		var a: Vector3 = legs[0][0].lerp(legs[0][1], t)
		var b: Vector3 = legs[2][0].lerp(legs[2][1], t)
		site.grapple((a + b) * 0.5, Vector3((b - a).length() * 0.8, 0.6, 0.6), RUST, Basis(Vector3.UP, -PI * 0.25))
	# The fallen half of a second derrick lying in the dust: a lattice to hide behind.
	var f := Vector3(c.x + 4.0, 0.0, c.z + 22.0)
	f.y = ground(f.x, f.z)
	site.solid(f + Vector3(0, 1.4, 0), Vector3(20.0, 2.8, 3.0), Basis(Vector3.UP, 0.2))
	var along := Basis(Vector3.UP, 0.2) * Vector3(1, 0, 0)
	var across := Basis(Vector3.UP, 0.2) * Vector3(0, 0, 1)
	for edge in [Vector2(-1.4, 0.1), Vector2(1.4, 0.1), Vector2(-1.4, 2.7), Vector2(1.4, 2.7)]:
		site.geo.tube("metal", f + across * edge.x + Vector3(0, edge.y, 0) - along * 10.0, f + across * edge.x + Vector3(0, edge.y, 0) + along * 10.0, 0.2, OCHRE.darkened(0.3))
	for i in 10:
		var at := f - along * 9.0 + along * (i * 2.0)
		site.geo.tube("metal", at + across * -1.4 + Vector3(0, 0.1, 0), at + across * 1.4 + Vector3(0, 2.7, 0), 0.06, STEEL, 4)
		site.geo.tube("metal", at + across * -1.4 + Vector3(0, 2.7, 0), at + across * -1.4 + Vector3(0, 0.1, 0), 0.06, STEEL, 4)
	# The mud-pump shed: an interior, doors west and south.
	var s := Vector3(c.x + 22.0, 0.0, c.z - 16.0)
	s.y = ground(s.x, s.z)
	var sy0 := s.y - 1.0
	var sy1 := s.y + 4.2
	var walls := [[Vector3(-8, 0, -5), Vector3(8, 0, -4.4)], [Vector3(-8, 0, 4.4), Vector3(-2, 0, 5)], [Vector3(2, 0, 4.4), Vector3(8, 0, 5)],
		[Vector3(-8, 0, -4.4), Vector3(-7.4, 0, -1.6)], [Vector3(-8, 0, 1.6), Vector3(-7.4, 0, 4.4)], [Vector3(7.4, 0, -4.4), Vector3(8, 0, 4.4)]]
	for w in walls:
		var a: Vector3 = s + w[0]
		var b: Vector3 = s + w[1]
		site.brush("metal", Vector3(a.x, sy0, a.z), Vector3(b.x, sy1, b.z), RUST.lerp(STEEL, 0.4))
	site.brush("metal", s + Vector3(-8.3, 4.2, -5.3), s + Vector3(8.3, 4.6, 5.3), STEEL)
	site.brush("metal", s + Vector3(-2.0, 3.0, 4.4), s + Vector3(2.0, 4.2, 5.0), RUST)
	site.brush("metal", s + Vector3(-8.0, 3.0, -1.6), s + Vector3(-7.4, 4.2, 1.6), RUST)
	for m in [Vector3(3.0, 0, -1.5), Vector3(-2.0, 0, -2.0)]:
		site.box("metal", s + m + Vector3(0, 0.8, 0), Vector3(2.6, 1.6, 1.8), OCHRE.darkened(0.3))
	site.geo.box("lamp", s + Vector3(0, 4.1, 0), Vector3(3.0, 0.1, 0.3), Color.WHITE)
	site.light(s + Vector3(0, 3.4, 0), Color(1.0, 0.7, 0.45), 11.0)
	site.spawns.append(s + Vector3(-4.0, 0.65, 2.0))
	site.pickups.append({"pos": s + Vector3(5.0, 0.8, 2.6), "kind": "rail", "fixed": true})
	site.spots.append(s + Vector3(-4.0, 0.7, -2.4))
	# Mud tanks and a pipe rack.
	for i in 3:
		var p := Vector3(c.x + 17.0, 0.0, c.z + 2.0 + i * 6.0)
		p.y = ground(p.x, p.z) - 0.2
		site.geo.prism("metal", p, 2.4, 2.4, 3.6, 12, STEEL.lerp(OCHRE, 0.3 * i), Basis(), 0.0, RUST)
		site.solid_cyl(p, 2.4, 3.6)
	var rack := Vector3(c.x - 4.0, 0.0, c.z + 13.0)
	rack.y = ground(rack.x, rack.z)
	for i in 9:
		site.geo.tube("metal", rack + Vector3(-7.0, 0.4 + (i / 3) * 0.5, -1.0 + (i % 3) * 0.6), rack + Vector3(7.0, 0.4 + (i / 3) * 0.5, -1.0 + (i % 3) * 0.6), 0.22, RUST, 6)
	site.solid(rack + Vector3(0, 0.9, -0.4), Vector3(14.0, 1.8, 2.2))
	site.pickups.append({"pos": Vector3(c.x + 3.0, deck + 0.8, c.z - 3.0), "kind": "sniper", "fixed": true})
	site.spots.append(Vector3(c.x + 2.0, deck + 0.7, c.z + 3.0))

# ------------------------------------------------------------------ the badlands

static func _badlands(site: Site) -> void:
	# Hoodoos: stacked drums of soft rock under a hard cap. Clusters off the track.
	var clusters := [[Vector2(-112, 118), 5], [Vector2(-38, 162), 3], [Vector2(-176, 206), 4], [Vector2(-212, 104), 3], [Vector2(-104, 186), 3]]
	var n := 0
	for side: float in [-1.0, 1.0]:
		for cl in clusters:
			var centre: Vector2 = cl[0] * Vector2(side, 1.0)
			for i in cl[1]:
				var a: float = TAU * i / cl[1] + n
				var p: Vector2 = centre + Vector2(cos(a), sin(a)) * (5.0 + (i % 2) * 4.0)
				var y := ground(p.x, p.y)
				var tall := 7.0 + float((n * 7) % 9)
				var r := 1.4 + float(n % 3) * 0.5
				var at := Vector3(p.x, y - 0.5, p.y)
				var segs := 3
				for s in segs:
					var r0 := r * (1.15 - s * 0.18)
					var r1 := r * (0.95 - s * 0.18)
					site.geo.prism("rock", at + Vector3(0, s * tall / segs, 0), r0, r1, tall / segs + 0.05, 7, ROCK.darkened(0.04 * s), Basis(), n * 0.7 + s)
				site.geo.blob("rock", at + Vector3(0, tall + 0.4, 0), Vector3(r * 1.5, 0.7, r * 1.3), Color(0.42, 0.28, 0.2), 600 + n)
				site.solid_cyl(at, r * 1.1, tall)
				n += 1
	# Boulder fields: rocks too close together for a car, ideal for people fighting one.
	for field in [Vector2(-62, -18), Vector2(72, -24), Vector2(-130, 70), Vector2(116, -84)]:
		for i in 11:
			var a: float = i * 2.4 + field.x * 0.01
			var p: Vector2 = field + Vector2(cos(a), sin(a)) * (3.0 + float((i * 5) % 8) * 1.4)
			var y := ground(p.x, p.y)
			var r := Vector3(1.2 + (i % 3) * 0.5, 0.9 + (i % 2) * 0.6, 1.1 + ((i + 1) % 3) * 0.4)
			site.geo.blob("rock", Vector3(p.x, y + r.y * 0.35, p.y), r, ROCK.darkened(0.05 * (i % 3)), 700 + i + int(field.x))
			site.solid(Vector3(p.x, y + r.y * 0.35, p.y), r * 1.3)
	# The ford: flat stones and a fallen marker post.
	var ford := Vector3(river_x(188.0), 0.0, 188.0)
	ford.y = ground(ford.x, ford.z)
	site.pickups.append({"pos": ford + Vector3(0, 0.8, 8.0), "kind": "health"})
	site.spots.append(ford + Vector3(10.0, 0.7, -4.0))
	for side: float in [-1.0, 1.0]:
		site.spawns.append(on_ground(side * 120.0, 142.0, 0.65))
		site.spots.append(on_ground(side * 70.0, 104.0, 0.7))
		site.pickups.append({"pos": on_ground(side * 120.0, 132.0, 0.8), "kind": "health"})

# ------------------------------------------------------------------ open ground

static func _plain(site: Site) -> void:
	# Rim walks: a ridge of rock along the riverbank between the dam and the north descents, a path
	# behind it that a car cannot get into, and gaps to shoot down into the riverbed through.
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var z := -14.0 - i * 5.0
			var rim := river_x(z) + side * (_bed_half(z, side) + 6.0)
			var x := rim + side * 7.0
			var p := Vector3(x, ground(x, z), z)
			var size := Vector3(2.2, 2.4 + (i % 2) * 0.6, 4.6)
			site.geo.blob("rock", p + Vector3(0, 1.0, 0), size * Vector3(0.7, 0.75, 0.62), ROCK, 800 + i + int(side * 20.0))
			site.solid(p + Vector3(0, 0.9, 0), size)
	# Scattered cover across the plains: slabs, a ruined wall, a dead car.
	var cover := [Vector2(-140, -40), Vector2(-136, 24), Vector2(-46, 96), Vector2(-40, -100), Vector2(-196, 72), Vector2(-90, -100)]
	for i in cover.size():
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = cover[i] * Vector2(side, 1.0 if side < 0.0 else -1.0)
			var y := ground(p.x, p.y)
			var yaw := i * 0.9 + side
			site.box("concrete", Vector3(p.x, y + 0.9, p.y), Vector3(6.0, 2.2, 1.0), WORN.lerp(CANVAS, 0.4), true, yaw)
			site.box("concrete", Vector3(p.x + cos(yaw) * 4.0, y + 0.6, p.y - sin(yaw) * 4.0), Vector3(2.4, 1.4, 1.0), STAIN, true, yaw + 0.4)

# Poles of a dead power line along the west and east plains. Where a pole would stand in a lane it
# has been knocked flat, and its wire hangs to the ground. Runs after the lanes are known.
static func _power_line(site: Site) -> void:
	for side: float in [-1.0, 1.0]:
		var last := Vector3.INF
		for i in 7:
			var p := Vector3(side * (130.0 - i * 2.0), 0.0, -120.0 + i * 38.0)
			p.y = ground(p.x, p.z)
			var clear := true
			for e in site.vedges:
				var a: Vector3 = site.vnodes[e[0]]
				var b: Vector3 = site.vnodes[e[1]]
				var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
				if q.distance_to(Vector2(p.x, p.z)) < 7.0:
					clear = false
			for e in site.edges:
				var a: Vector3 = site.nav[e[0]]
				var b: Vector3 = site.nav[e[1]]
				var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
				if q.distance_to(Vector2(p.x, p.z)) < 1.5:
					clear = false
			if not clear:
				# The stump, and the wire from the last pole lying in the dust.
				site.geo.tube("concrete", p, p + Vector3(0, 0.9, 0), 0.2, WOOD.darkened(0.3))
				if last != Vector3.INF:
					var mid := last.lerp(p, 0.45)
					mid.y = ground(mid.x, mid.z) + 0.05
					_cable(site, last + Vector3(1.0, 8.4, 0), mid, 0.6)
				last = Vector3.INF
				continue
			site.geo.tube("concrete", p, p + Vector3(0, 9.0, 0), 0.18, WOOD)
			site.geo.box("concrete", p + Vector3(0, 8.4, 0), Vector3(2.4, 0.18, 0.18), WOOD)
			site.solid(p + Vector3(0, 4.5, 0), Vector3(0.4, 9.0, 0.4))
			if last != Vector3.INF:
				_cable(site, last + Vector3(1.0, 8.4, 0), p + Vector3(1.0, 8.4, 0), 1.2)
			last = p

static func _cable(site: Site, from: Vector3, to: Vector3, sag: float) -> void:
	var prev := from
	for i in range(1, 7):
		var t := i / 6.0
		var next := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		site.geo.tube("metal", prev, next, 0.03, Color(0.1, 0.09, 0.08), 4)
		prev = next

# Far mesas past the cliffs, so the edge of the world is more canyon country.
static func _horizon(site: Site) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 34:
		var a := TAU * i / 34.0 + rng.randf() * 0.1
		var reach := rng.randf_range(330.0, 520.0)
		var p := Vector3(cos(a) * reach, 0.0, sin(a) * reach)
		var w := rng.randf_range(40.0, 110.0)
		var h := rng.randf_range(24.0, 70.0)
		site.geo.box("rock", p + Vector3(0, h * 0.5 - 10.0, 0), Vector3(w, h, w * rng.randf_range(0.5, 1.0)), ROCK, Basis(Vector3.UP, a))
		if i % 3 == 0:
			site.geo.prism("rock", p + Vector3(w * 0.6, -10.0, 0), w * 0.18, w * 0.12, h * 1.3, 7, ROCK, Basis(Vector3.UP, a))

# ------------------------------------------------------------------ the navigation graphs

static func _g(site: Site, id: String, x: float, z: float) -> void:
	site.node(id, on_ground(x, z))

static func _vg(site: Site, id: String, x: float, z: float) -> void:
	site.vnode(id, on_ground(x, z, 0.0))

static func _graph(site: Site) -> void:
	for k in 2:
		_base_spawns_extra(site, k)
		_base_graph(site, k)
	var arch: Vector2 = site.get_meta("arch")
	# ---------------- vehicles: both bases, the plains, the dam, the riverbed, the mesa, the badlands
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var t := "w" if k == 0 else "e"
		# Plain cross links (the east side is the west turned over, z included).
		var zf := 1.0 if k == 0 else -1.0
		_vg(site, t + "_mid", sx * 102.0, -10.0 * zf)
		_vg(site, t + "_low", sx * 100.0, 30.0 * zf)
		_vg(site, t + "_damapp", sx * (84.0 if k == 1 else 80.0), 0.0)
		_vg(site, t + "_ramp0", sx * MESA_RAMP_X, -80.0)
		site.vnode(t + "_ramp1", Vector3(sx * MESA_RAMP_X, MESA_Y, -152.0))
		_vg(site, t + "_m1", sx * 125.0, -178.0)
		_vg(site, t + "_m2", sx * 62.0, -186.0)
		_vg(site, t + "_b1", sx * 150.0, 108.0)
		_vg(site, t + "_b2", sx * 112.0, 150.0)
		_vg(site, t + "_b3", sx * 60.0, 176.0)
		_vg(site, t + "_b4", sx * 38.0, 186.0)
		site.vchain([t + "_vf", t + "_damapp"])
		site.vchain([t + "_vf", t + "_mid", t + "_damapp"])
		site.vchain([t + "_vf", t + "_low", t + "_damapp"])
		site.vchain([t + "_vn_out", t + "_ramp0", t + "_ramp1", t + "_m1", t + "_m2"])
		site.vlink(t + "_ramp0", t + "_mid")
		site.vchain([t + "_vs_out", t + "_b1", t + "_b2", t + "_b3", t + "_b4", "rv_ford"])
	site.vnode("w_dam", Vector3(-30.0, CREST_Y + 0.05, 0.0))
	site.vnode("dam_wl", Vector3(-12.0, CREST_Y + 0.05, 0.0))
	site.vnode("e_dam", Vector3(40.0, CREST_Y + 0.05, 0.0))
	site.vnode("dam_el", Vector3(22.0, CREST_Y + 0.05, 0.0))
	site.vchain(["w_damapp", "w_dam", "dam_wl"])
	site.vchain(["e_damapp", "e_dam", "dam_el"])
	site.vnode("arch_w", Vector3(arch.x + 2.0, MESA_Y + 0.05, ARCH_Z))
	site.vnode("arch_e", Vector3(arch.y - 2.0, MESA_Y + 0.05, ARCH_Z))
	site.vchain(["w_m2", "arch_w", "arch_e", "e_m2"])
	# The riverbed, north to south.
	for id in ["rv_pool:-5:-194", "rv_arch:-6:-172", "rv_n1:-7:-150", "rv_n2:12:-96", "rv_n3:-12:-42",
			"rv_damn:5:-15", "rv_dams:5:15", "rv_spill:14:27", "rv_q6:18:44", "rv_b0:8:70", "rv_bw1:-20:84",
			"rv_bw2:-22:108", "rv_be1:26:82", "rv_be2:25:108", "rv_b3:-8:126", "rv_q8:-13:146", "rv_ford:0:188"]:
		var part: PackedStringArray = id.split(":")
		_vg(site, part[0], float(part[1]), float(part[2]))
	site.vchain(["rv_pool", "rv_arch", "rv_n1", "rv_n2", "rv_n3", "rv_damn", "rv_dams", "rv_spill", "rv_q6", "rv_b0"])
	site.vchain(["rv_b0", "rv_bw1", "rv_bw2", "rv_b3"])
	site.vchain(["rv_b0", "rv_be1", "rv_be2", "rv_b3"])
	site.vchain(["rv_b3", "rv_q8", "rv_ford"])
	# The four cuts down into it.
	_vg(site, "nw_top", -58.0, -72.0)
	_vg(site, "nw_bot", -14.0, -57.0)
	_vg(site, "ne_top", 58.0, -66.0)
	_vg(site, "ne_bot", 10.0, -84.0)
	_vg(site, "se_top", 56.0, 32.0)
	_vg(site, "se_bot", 16.0, 24.0)
	_vg(site, "sw_top", -58.0, 52.0)
	_vg(site, "sw_bot", -2.0, 68.0)
	_vg(site, "w_pe", -80.0, -32.0)
	site.vchain(["w_mid", "w_pe", "nw_top", "nw_bot", "rv_n3"])
	site.vlink("nw_bot", "rv_n2")
	site.vchain(["e_low", "ne_top", "ne_bot", "rv_n2"])
	site.vlink("ne_bot", "rv_n3")
	site.vchain(["e_mid", "se_top", "se_bot", "rv_spill"])
	site.vlink("se_bot", "rv_dams")
	site.vchain(["w_low", "sw_top", "sw_bot", "rv_b0"])
	site.vlink("sw_bot", "rv_q6")
	site.jumps.clear()
	site.jumps.append(["dam_wl", "dam_el"])
	site.jumps.append(["dam_el", "dam_wl"])
	# A bike each side in the middle of the map.
	site.vspawns.append({"kind": "bike", "pos": on_ground(-100.0, -4.0, 0.0), "yaw": -PI * 0.5})
	site.vspawns.append({"kind": "bike", "pos": on_ground(100.0, 4.0, 0.0), "yaw": PI * 0.5})

	# ---------------- people: everything the cars reach, and what they cannot
	for id in site.vnodes:
		var v: Vector3 = site.vnodes[id]
		site.node(id, v + Vector3(0, 0.2, 0))
	for e in site.vedges:
		site.link(e[0], e[1])
	for k in 2:
		var t := "w" if k == 0 else "e"
		for pair in [["_vf", "_fgo"], ["_vn_out", "_ngo"], ["_vs_out", "_sgo"]]:
			site.link(t + pair[0], t + pair[1])
	# The pump house.
	_g(site, "pump_so", PUMP.x, PUMP.y + 9.0)
	_g(site, "pump_si", PUMP.x, PUMP.y + 3.0)
	_g(site, "pump_wi", PUMP.x - 5.0, PUMP.y)
	_g(site, "pump_wo", PUMP.x - 13.0, PUMP.y)
	_g(site, "pump_ei", PUMP.x + 5.0, PUMP.y - 0.5)
	_g(site, "pump_eo", PUMP.x + 14.0, PUMP.y - 0.5)
	site.chain(["w_mid", "pump_so", "pump_si", "pump_wi", "pump_wo", "w_ramp0"])
	site.chain(["pump_si", "pump_ei", "pump_eo", "w_pe"])
	# The rig: stair to the drill floor, the shed.
	_g(site, "rig_sb", RIG.x - 27.0, RIG.y)
	site.node("rig_top", Vector3(RIG.x - 4.0, ground(RIG.x, RIG.y) + 6.7, RIG.y))
	site.node("rig_deck", Vector3(RIG.x + 2.5, ground(RIG.x, RIG.y) + 6.7, RIG.y - 3.0))
	site.chain(["rig_sb", "rig_top", "rig_deck"])
	_g(site, "rig_sw", RIG.x - 27.0, RIG.y - 14.0)
	site.chain(["e_mid", "rig_sw", "rig_sb"])
	site.link("rig_sw", "se_top")
	var shed := Vector2(RIG.x + 22.0, RIG.y - 16.0)
	_g(site, "shed_wo", shed.x - 12.0, shed.y)
	_g(site, "shed_wi", shed.x - 5.0, shed.y)
	_g(site, "shed_si", shed.x, shed.y + 2.0)
	_g(site, "shed_so", shed.x, shed.y + 9.0)
	site.chain(["e_mid", "shed_wo", "shed_wi", "shed_si", "shed_so"])
	# The dam crest on foot, and the stairs down to the bed.
	var wd := (DAM_STAIR_W - Vector2(-9.0, 7.0)).normalized() * 2.5
	var ed := (DAM_STAIR_E - Vector2(19.0, -7.0)).normalized() * 2.5
	site.node("dam_ws_top", Vector3(-9.0 - wd.x, CREST_Y + 0.25, 7.0 - wd.y))
	site.node("dam_en_top", Vector3(19.0 - ed.x, CREST_Y + 0.25, -7.0 - ed.y))
	var ws := DAM_STAIR_W + (DAM_STAIR_W - Vector2(-9.0, 7.0)).normalized() * 2.0
	var en := DAM_STAIR_E + (DAM_STAIR_E - Vector2(19.0, -7.0)).normalized() * 2.0
	_g(site, "dam_ws_bot", ws.x, ws.y)
	_g(site, "dam_en_bot", en.x, en.y)
	site.chain(["w_dam", "dam_ws_top", "dam_wl"])
	site.chain(["dam_ws_top", "dam_ws_bot", "rv_spill"])
	site.chain(["e_dam", "dam_en_top", "dam_el"])
	site.chain(["dam_en_top", "dam_en_bot", "rv_damn"])
	# The rim walks.
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var t := "w" if k == 0 else "e"
		var ids: Array = []
		for z: float in [-16.0, -26.0, -36.0, -45.0]:
			var x := river_x(z) + side * (_bed_half(z, side) + 8.5)
			var id := "%s_rim%d" % [t, int(-z)]
			_g(site, id, x, z)
			ids.append(id)
		site.chain(ids)
		var out := river_x(-47.0) + side * (_bed_half(-47.0, side) + 20.0)
		_g(site, t + "_rimx", out, -47.0)
		site.link(ids[3], t + "_rimx")
		site.link(t + "_rimx", "nw_top" if k == 0 else "ne_top")
		if k == 0:
			site.link(t + "_rimx", "w_mid")
	# The cave stairs up through the mesa.
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var t := "w" if k == 0 else "e"
		var x := sx * TUNNEL_X
		var edge := mesa_edge(x)
		_g(site, t + "_tun_out", x, edge + 12.0)
		site.node(t + "_tun_bot", Vector3(x, 0.3, edge + 6.0))
		site.node(t + "_tun_top", Vector3(x, MESA_Y + 0.25, -172.6))
		_g(site, t + "_tun_exit", x, -180.0)
		site.chain([t + "_tun_out", t + "_tun_bot", t + "_tun_top", t + "_tun_exit"])
		site.link(t + "_tun_out", t + "_ramp0")
		site.link(t + "_tun_out", "w_pe" if k == 0 else t + "_low")
		site.link(t + "_tun_exit", t + "_m2")
		site.link(t + "_tun_exit", t + "_m1")
		# The lookout at the road's end.
		var c := Vector2(sx * LOOKOUT.x, LOOKOUT.y)
		if k == 0:
			_g(site, t + "_look_o", c.x - sx * 11.0, c.y)
			_g(site, t + "_look_i", c.x - sx * 2.0, c.y)
			site.chain([t + "_ramp1", t + "_look_o", t + "_look_i"])
		else:
			_g(site, t + "_look_o", c.x - 13.0, c.y + 16.0)
			_g(site, t + "_look_s", c.x + 4.0, c.y + 12.0)
			_g(site, t + "_look_i", c.x + 2.5, c.y + 1.0)
			site.chain([t + "_ramp1", t + "_look_o", t + "_look_s", t + "_look_i"])
		site.link(t + "_look_o", t + "_m1")
		# The bike slot through the badlands.
		var slot_x := sx * 70.0
		var slot_z := 126.0 + (0.0 if k == 0 else 3.0)
		_g(site, t + "_slot_n", slot_x, slot_z - 22.0)
		_g(site, t + "_slot_s", slot_x, slot_z + 22.0)
		site.chain([t + "_slot_n", t + "_slot_s", t + "_b3"])
		if k == 0:
			site.link("w_low", "w_slot_n")
		site.link(t + "_slot_n", "sw_top" if k == 0 else "se_top")
	_merge_close(site)

# Two nodes a step apart make a bot dither between them: fold any pair closer than 4 m on the same
# level into one, keeping the first.
static func _merge_close(site: Site) -> void:
	var alias := {}
	var ids: Array = site.nav.keys()
	for i in ids.size():
		var a: String = ids[i]
		if alias.has(a):
			continue
		for j in range(i + 1, ids.size()):
			var b: String = ids[j]
			if alias.has(b):
				continue
			var pa: Vector3 = site.nav[a]
			var pb: Vector3 = site.nav[b]
			if Vector2(pa.x, pa.z).distance_to(Vector2(pb.x, pb.z)) < 4.0 and absf(pa.y - pb.y) < 1.0:
				alias[b] = a
	var seen := {}
	var kept: Array = []
	for e in site.edges:
		var a: String = alias.get(e[0], e[0])
		var b: String = alias.get(e[1], e[1])
		var key := a + ">" + b if a < b else b + ">" + a
		if a == b or seen.has(key):
			continue
		seen[key] = true
		kept.append([a, b])
	site.edges = kept
	for id in alias:
		site.nav.erase(id)

# The base on foot: yard, garage, hall, stairs, roof, tower, armoury, gates.
static func _base_graph(site: Site, k: int) -> void:
	var t := "w_" if k == 0 else "e_"
	var flat := {"gar": [-34, -13], "garf": [-20, -12], "yw": [-14, 10], "yc": [8, 0], "yn": [8, -14], "ys": [8, 14],
		"ng1": [26, -20], "ngi": [26, -38], "ngo": [26, -54], "sg1": [26, 20], "sgi": [26, 38], "sgo": [26, 54],
		"fgi": [36, 0], "fgo": [54, 0], "yne": [36, -26], "yse": [37, 36],
		"h1o": [-27, -19], "h1i": [-27, -26], "h2o": [-6, -18], "h2i": [-6, -26], "h3o": [10, -28], "h3i": [2, -28],
		"hiw": [-32, -32], "hic": [-18, -32], "hie": [0, -32], "stb": [-31, -39.5],
		"a1o": [-12, 20], "a1i": [-12, 28], "a2o": [2, 20], "a2i": [2, 28], "ai": [-5, 34]}
	for id in flat:
		var p: Array = flat[id]
		site.node(t + id, _w(k, p[0], p[1], 0.2))
	site.node(t + "stt", _w(k, -4.0, -39.5, 7.4))
	site.node(t + "rs", _w(k, 0.0, -26.0, 7.4))
	site.node(t + "rsw", _w(k, -28.0, -26.0, 7.4))
	site.node(t + "rtf", _w(k, -23.0, -35.5, 7.4))
	site.node(t + "roost", _w(k, 11.0, -37.0, 15.2))
	for e in [["gar", "garf"], ["garf", "yw"], ["garf", "yn"], ["yw", "yc"], ["yw", "ys"], ["yc", "yn"], ["yc", "ys"],
			["yc", "fgi"], ["fgi", "fgo"], ["yn", "ng1"], ["ng1", "ngi"], ["ngi", "ngo"], ["ys", "sg1"], ["sg1", "sgi"],
			["sgi", "sgo"], ["ng1", "yne"], ["sg1", "yse"], ["h1o", "garf"], ["h1o", "h1i"], ["h2o", "yn"], ["h2o", "h2i"],
			["h3o", "yn"], ["h3o", "ng1"], ["h3o", "h3i"], ["h1i", "hiw"], ["h2i", "hic"], ["h2i", "hie"], ["h3i", "hie"],
			["hiw", "hic"], ["hic", "hie"], ["hiw", "stb"], ["stb", "stt"], ["stt", "rs"], ["rs", "rsw"], ["rsw", "rtf"],
			["rtf", "roost"], ["a1o", "yw"], ["a1o", "a1i"], ["a2o", "ys"], ["a2o", "a2i"], ["a1i", "ai"], ["a2i", "ai"],
			["h1o", "h2o"]]:
		site.link(t + e[0], t + e[1])
	# The vehicle lane through the base.
	for id in [["vg", -28.0, 0.0], ["vy", 10.0, 0.0], ["vf", 52.0, 0.0], ["vn_in", 26.0, -18.0], ["vn_out", 26.0, -56.0], ["vs_in", 26.0, 18.0], ["vs_out", 26.0, 56.0]]:
		site.vnode(t + id[0], _w(k, id[1], id[2], 0.0))
	site.vchain([t + "vg", t + "vy", t + "vf"])
	site.vchain([t + "vy", t + "vn_in", t + "vn_out"])
	site.vchain([t + "vy", t + "vs_in", t + "vs_out"])

# Close the 2 m cut shoulders even in bare map builds. Two walkable stair flights leave
# the buried passage open between the rear of the Sand Rat and the service bay.
static func _port_deck(site: Site) -> void:
	site.brush("concrete", Vector3(60, -4.65, -120), Vector3(86, -3.8, -108), STAIN)
	for x: float in [60, 86]:
		site.box("concrete", Vector3(x, -2, -114), Vector3(0.4, 4, 12), WORN)
	for z: float in [-120, -108]:
		site.box("concrete", Vector3(73, -2, z), Vector3(26, 4, 0.4), WORN)
	for limits in [[58, 60.8], [63.2, 82.8], [85.2, 88]]:
		site.brush("concrete", Vector3(limits[0], -0.35, -122), Vector3(limits[1], 0, -106), WORN)
	for x: float in [62, 84]:
		site.brush("concrete", Vector3(x - 1.2, -0.35, -122), Vector3(x + 1.2, 0, -115.5), WORN)
		site.brush("concrete", Vector3(x - 1.2, -0.35, -109), Vector3(x + 1.2, 0, -106), WORN)
		site.flight("metal", Vector3(x, -3.8, -118), Vector3(x, 0, -109), 2.4, STEEL, false)


