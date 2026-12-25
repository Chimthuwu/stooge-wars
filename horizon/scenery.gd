extends RefCounted
# The world beyond an arena, built from a profile's list of layers (horizon/profiles.gd). Every layer is
# seeded from the map and its own index, so every machine builds the same horizon, and none of it has
# collision, navigation or processing: it is only ever looked at.
#
# Distances are measured from the arena's centre. `out` in a layer is metres beyond the built edge of the
# arena (ctx.radius), so a layer never stands inside the map whatever its size.

const Bag := preload("res://horizon/bag.gd")

# ctx: centre (Vector3), radius (float, the built edge), ground (float, the ground's height), seed (int).

static func _rng(ctx: Dictionary, spec: Dictionary, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ctx.seed, salt, spec.get("seed", 0)])
	return rng

static func _noise(ctx: Dictionary, spec: Dictionary, salt: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = hash([ctx.seed, salt, spec.get("seed", 0)]) & 0x7fffffff
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	return n

# Is this bearing (radians, 0 = -Z, turning toward +X) inside the layer's arcs? Arcs are in degrees.
static func _in_arc(spec: Dictionary, bearing: float) -> float:
	if not spec.has("arcs"):
		return 1.0
	var deg := fposmod(rad_to_deg(bearing), 360.0)
	var best := 0.0
	for arc in spec.arcs:
		var a: float = arc[0]
		var span: float = 360.0 if absf(arc[1] - arc[0]) >= 360.0 else fposmod(float(arc[1]) - a, 360.0)
		var soft: float = arc[2] if arc.size() > 2 else 12.0
		var d := fposmod(deg - a, 360.0)
		if d <= span:
			best = maxf(best, clampf(minf(d, span - d) / maxf(soft, 0.01), 0.0, 1.0))
	return best

# How far the arena's built edge is on this bearing: a rounded rectangle round its footprint.
static func _edge(ctx: Dictionary, bearing: float) -> float:
	var hx: float = ctx.half.x
	var hz: float = ctx.half.y
	var x := absf(sin(bearing)) / hx
	var z := absf(cos(bearing)) / hz
	return pow(pow(x, 4.0) + pow(z, 4.0), -0.25)

static func _polar(ctx: Dictionary, bearing: float, dist: float, y := 0.0) -> Vector3:
	return ctx.centre + Vector3(sin(bearing) * dist, 0.0, -cos(bearing) * dist) + Vector3.UP * (ctx.ground + y - ctx.centre.y)

static func _col(spec: Dictionary, key: String, fallback: Color) -> Color:
	var c = spec.get(key, fallback)
	return c if c is Color else Color(c)

# ---------------------------------------------------------------- ridges and hills

# A ring of mountains: a slope that rises from a near foot to a far crest, its crest drawn by noise sampled
# round the circle so it closes without a seam. `peaks` sharpens it, `snow` caps it, `arcs` keeps it to
# some bearings and lets it sink into the plain at their ends.
static func ridge(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var out: float = spec.get("out", 600.0)
	var depth: float = spec.get("depth", (ctx.radius + out) * 0.25)
	var lo: float = spec.get("height", [80.0, 260.0])[0]
	var hi: float = spec.get("height", [80.0, 260.0])[1]
	var segments: int = spec.get("segments", 320)
	var peaks: float = spec.get("peaks", 1.6)
	var base: float = spec.get("base", -6.0)
	var foot := _col(spec, "foot", Color(0.2, 0.24, 0.18))
	var top := _col(spec, "top", Color(0.42, 0.4, 0.38))
	var snow: float = spec.get("snow", 2.0)
	var snow_c := _col(spec, "snow_colour", Color(0.9, 0.92, 0.96))
	var wave: float = spec.get("wave", 0.12)
	var n := _noise(ctx, spec, salt, spec.get("frequency", 1.6))
	var m := _noise(ctx, spec, salt + 7, 0.6)
	# Ridged noise for sharp crests and the spurs and gullies down a range's face.
	var sharp := _noise(ctx, spec, salt + 13, spec.get("frequency", 1.6) * 2.3)
	sharp.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	sharp.fractal_octaves = 4
	var rows := 7
	var grid := []
	for s in segments + 1:
		var bearing := TAU * s / segments
		var cx := sin(bearing)
		var cz := cos(bearing)
		var arc := _in_arc(spec, bearing)
		var crest := (n.get_noise_2d(cx * 3.0, cz * 3.0) * 0.5 + 0.5)
		crest = pow(clampf(crest, 0.0, 1.0), peaks)
		# Sharpen it: ridged detail rides on the big shape, more where the range is high.
		var edge_detail := sharp.get_noise_2d(cx * 5.0, cz * 5.0) * 0.5 + 0.5
		crest = clampf(crest * (0.82 + 0.34 * edge_detail) + 0.05 * edge_detail * crest, 0.0, 1.15)
		var h := lerpf(lo, hi, crest) * arc
		var reach := (_edge(ctx, bearing) + out) * (1.0 + wave * m.get_noise_2d(cx * 2.0, cz * 2.0))
		var column := []
		for k in rows + 2:
			var t := float(k) / rows
			var radius: float
			var y: float
			if k <= rows:
				radius = reach - depth * (1.0 - t)
				# Spurs stand out of the face and gullies cut back into it.
				var spur := sharp.get_noise_2d(cx * 14.0, cz * 14.0 + t * 1.3)
				radius -= depth * 0.18 * spur * sin(t * PI)
				y = base + h * pow(t, 0.85) * (1.0 + 0.1 * n.get_noise_2d(cx * 6.0 + t * 2.0, cz * 6.0) + 0.08 * spur * (1.0 - t))
			else:
				radius = reach + depth * 0.6
				y = base - 40.0
			column.append(_polar(ctx, bearing, radius, y))
		grid.append(column)
	# Colour per point (rock up high, a darker foot, patches by noise), then one smooth sheet: per-quad
	# shading drew the range as vertical stripes.
	var colours := []
	for s in segments + 1:
		var line := []
		for k in rows + 2:
			var a: Vector3 = grid[s][k]
			var height: float = (a.y - ctx.ground - base) / maxf(hi, 1.0)
			var shade := foot.lerp(top, clampf(height * 1.2, 0.0, 1.0))
			shade = shade.lerp(shade.darkened(0.3), 0.5 + 0.5 * n.get_noise_2d(a.x * 0.004, a.z * 0.004))
			if height > snow:
				shade = shade.lerp(snow_c, clampf((height - snow) * 4.0, 0.0, 1.0))
			line.append(shade)
		colours.append(line)
	# The sheet wants rows of columns: here a row is one bearing, so hand it over transposed.
	var rows_of := []
	var cols_of := []
	for k in rows + 2:
		var line := []
		var tint := []
		for s in segments:
			line.append(grid[s][k])
			tint.append(colours[s][k])
		rows_of.append(line)
		cols_of.append(tint)
	bag.sheet(rows_of, cols_of, true)

# ---------------------------------------------------------------- the ground beyond

# A plain that runs from the arena's edge to the horizon, so nothing floats over a void. Its colour varies
# in patches (fields, sand, lots) and its far edge sinks a little, as the earth curves away.
static func plain(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var out: float = spec.get("out", 0.0)
	var r1: float = spec.get("reach", 6000.0)
	var y0: float = spec.get("y", -1.5)
	var colours: Array = spec.get("colours", [Color(0.3, 0.3, 0.28), Color(0.25, 0.27, 0.22)])
	var segments: int = spec.get("segments", 96)
	var rings: int = spec.get("rings", 22)
	var n := _noise(ctx, spec, salt, 0.004)
	n.fractal_octaves = 3
	var lift: float = spec.get("lift", 0.0)
	var pts := []
	for j in rings + 1:
		var t := float(j) / rings
		var row := []
		for s in segments + 1:
			var bearing := TAU * s / segments
			var p := _polar(ctx, bearing, lerpf(_edge(ctx, bearing) + out, r1, pow(t, 2.2)), y0)
			p.y += lift * clampf(n.get_noise_2d(p.x, p.z), 0.0, 1.0) * t - pow(t, 3.0) * 30.0
			row.append(p)
		pts.append(row)
	for j in rings:
		for s in segments:
			if _in_arc(spec, TAU * (s + 0.5) / segments) < 0.5:
				continue
			var a: Vector3 = pts[j][s]
			var pick := n.get_noise_2d(a.x * 3.0, a.z * 3.0) * 0.5 + 0.5
			var c: Color = colours[clampi(int(pick * colours.size()), 0, colours.size() - 1)]
			bag.quad(pts[j][s], pts[j][s + 1], pts[j + 1][s + 1], pts[j + 1][s], c, Bag.GROUND)

# ---------------------------------------------------------------- mesas, buttes and badlands

static func mesas(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var count: int = spec.get("count", 24)
	var near: float = spec.get("out", [300.0, 2200.0])[0]
	var far: float = spec.get("out", [300.0, 2200.0])[1]
	var strata: Array = spec.get("strata", [Color("9a5a3a"), Color("c08055"), Color("a86848"), Color("d49a6a")])
	var talus := _col(spec, "talus", Color("b88a60"))
	for i in count:
		var bearing := rng.randf() * TAU
		if rng.randf() > _in_arc(spec, bearing):
			continue
		var dist := _edge(ctx, bearing) + lerpf(near, far, pow(rng.randf(), 0.8))
		var middle := _polar(ctx, bearing, dist, -4.0)
		var size: float = rng.randf_range(spec.get("size", [60.0, 320.0])[0], spec.get("size", [60.0, 320.0])[1]) * (0.6 + dist / (ctx.radius + far))
		var butte: bool = rng.randf() < float(spec.get("buttes", 0.3))
		if butte:
			size *= 0.3
		var height: float = rng.randf_range(spec.get("height", [40.0, 160.0])[0], spec.get("height", [40.0, 160.0])[1]) * (1.6 if butte else 1.0)
		var sides := rng.randi_range(9, 14)
		var shape := []
		for s in sides:
			shape.append(size * (0.7 + 0.45 * rng.randf()))
		var bands := rng.randi_range(3, 5)
		var lean := rng.randf_range(0.82, 0.95)
		var ring := func(k: float) -> Array:
			var out := []
			var shrink := lerpf(1.0, lean, k)
			for s in sides:
				var a := TAU * s / sides
				out.append(middle + Vector3(sin(a) * shape[s] * shrink, height * k, cos(a) * shape[s] * shrink))
			return out
		var levels := [-0.1]
		for b in bands:
			levels.append((b + 1.0) / bands)
		var shift := rng.randi()
		for b in levels.size() - 1:
			var lower: Array = ring.call(levels[b])
			var upper: Array = ring.call(levels[b + 1])
			var c: Color = strata[(b + shift) % strata.size()]
			for s in sides:
				bag.quad(lower[s], lower[(s + 1) % sides], upper[(s + 1) % sides], upper[s], c, Bag.GROUND)
		var cap: Array = ring.call(1.0)
		var cap_c: Color = strata[(levels.size() + shift) % strata.size()].lightened(0.12)
		for s in sides:
			bag.tri(middle + Vector3.UP * height, cap[s], cap[(s + 1) % sides], cap_c)
		# A skirt of fallen rock round the foot.
		var foot: Array = ring.call(0.0)
		for s in sides:
			var a: Vector3 = foot[s]
			var b: Vector3 = foot[(s + 1) % sides]
			var a2 := middle + (a - middle) * 1.45 - Vector3.UP * 6.0
			var b2 := middle + (b - middle) * 1.45 - Vector3.UP * 6.0
			bag.quad(a2, b2, b + Vector3.UP * height * 0.18, a + Vector3.UP * height * 0.18, talus, Bag.GROUND)

# ---------------------------------------------------------------- cities

# A far city: towers on a street grid, denser and taller round a few downtown clusters, with setbacks,
# masts and beacons, rooftop plant, advertising panels and windows that come on after dark.
static func city(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> Array:
	var rng := _rng(ctx, spec, salt)
	var near: float = spec.get("out", [120.0, 1600.0])[0]
	var far: float = spec.get("out", [120.0, 1600.0])[1]
	var count: int = spec.get("count", 260)
	var lo: float = spec.get("height", [14.0, 140.0])[0]
	var hi: float = spec.get("height", [14.0, 140.0])[1]
	var palette: Array = spec.get("palette", [Color("4a4e58"), Color("5a5650"), Color("3c4250"), Color("6a6660")])
	var ads: float = spec.get("ads", 0.0)
	var spires: float = spec.get("spires", 0.12)
	var grid_yaw: float = spec.get("grid", rng.randf() * PI)
	var clusters := []
	for c in spec.get("downtowns", 2):
		var bearing := rng.randf() * TAU
		for tries in 8:
			if rng.randf() < _in_arc(spec, bearing):
				break
			bearing = rng.randf() * TAU
		clusters.append([bearing, _edge(ctx, bearing) + lerpf(near, far, rng.randf_range(0.3, 0.75)), rng.randf_range(250.0, 520.0)])
	var taken := {}
	var tops := []
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 6:
		attempts += 1
		var bearing := rng.randf() * TAU
		if rng.randf() > _in_arc(spec, bearing):
			continue
		var dist := _edge(ctx, bearing) + lerpf(near, far, pow(rng.randf(), spec.get("spread", 0.85)))
		var at := _polar(ctx, bearing, dist, spec.get("y", -2.0))
		var boost := 0.0
		for c in clusters:
			var cp := _polar(ctx, c[0], c[1])
			boost = maxf(boost, exp(-pow(Vector2(at.x - cp.x, at.z - cp.z).length() / c[2], 2.0)))
		var w := rng.randf_range(16.0, 42.0) * (1.0 + boost * 0.4)
		var d := rng.randf_range(16.0, 42.0) * (1.0 + boost * 0.4)
		var cell := Vector2i(floori(at.x / 52.0), floori(at.z / 52.0))
		if taken.has(cell):
			continue
		taken[cell] = true
		var h := lerpf(lo, hi * (0.4 + 0.6 * boost), pow(rng.randf(), 2.4 - boost * 1.4))
		h *= lerpf(1.0, spec.get("far_shrink", 0.7), (dist - _edge(ctx, bearing) - near) / maxf(far - near, 1.0))
		var yaw := grid_yaw + (PI * 0.5 if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.05, 0.05)
		var col: Color = palette[rng.randi() % palette.size()]
		col = col.lerp(col.lightened(0.2), rng.randf()).lerp(col.darkened(0.25), rng.randf() * 0.6)
		var u0 := rng.randf() * 400.0
		var foot := at
		var top := at
		var tw := w
		var td := d
		var crown_c := col.darkened(0.35)
		bag.style = rng.randf()
		# Tall towers lean to curtain wall, low blocks to punched windows (far.gdshader's styles).
		if h > 110.0 and rng.randf() < 0.5:
			bag.style = rng.randf_range(0.62, 0.8)
		elif h < 30.0 and rng.randf() < 0.6:
			bag.style = rng.randf_range(0.32, 0.6)
		var form := rng.randf()
		if h >= 90.0 and form < 0.14:
			# Twin towers on a shared podium.
			var pod := minf(h * 0.16, 22.0)
			var side := Basis(Vector3.UP, yaw).x * (w * 0.44)
			var h2 := h * rng.randf_range(0.74, 0.94)
			bag.box(at, w * 1.5, d, pod, yaw, col.lightened(0.08), Bag.WALL, u0)
			bag.box(at + side + Vector3.UP * pod, w * 0.56, d * 0.72, h2 - pod, yaw, col, Bag.WALL, u0 + 91.0)
			_roof_kit(bag, rng, at + side + Vector3.UP * h2, w * 0.56, d * 0.72, yaw, col, h2)
			foot = at - side
			tw = w * 0.56
			td = d * 0.72
			bag.box(foot + Vector3.UP * pod, tw, td, h - pod, yaw, col, Bag.WALL, u0 + 37.0)
			top = foot + Vector3.UP * h
		elif h >= 70.0 and form < 0.27:
			# A round tower, its top set back.
			var r := minf(w, d) * 0.5
			bag.lathe(at, [[r, 0.0], [r, h * 0.72], [r * 0.84, h * 0.72], [r * 0.84, h]], 12, col, Bag.WALL)
			bag.lathe(at + Vector3.UP * h, [[r * 0.84, 0.0], [0.01, 0.4]], 12, col.darkened(0.25), Bag.GROUND)
			tw = r * 1.1
			td = r * 1.1
			top = at + Vector3.UP * h
		elif h >= 38.0 and form < 0.45:
			# A podium, and a slab standing back on it.
			var pod := rng.randf_range(8.0, 16.0)
			bag.box(at, w * 1.35, d * 1.35, pod, yaw, col.lightened(0.12), Bag.WALL, u0)
			tw = w * rng.randf_range(0.55, 0.78)
			td = d * rng.randf_range(0.5, 0.8)
			bag.box(at + Vector3.UP * pod, tw, td, h - pod, yaw, col, Bag.WALL, u0 + 53.0)
			top = at + Vector3.UP * h
		else:
			# Setbacks: up to four tiers, more the taller it is.
			var y := 0.0
			var tiers := 1 if h < 45.0 else rng.randi_range(1, 2 if h < 90.0 else 4)
			var share: float = [1.0, 0.64, 0.52, 0.46][tiers - 1]
			for t in tiers:
				var th: float = h * share if t == 0 else (h - y) / (tiers - t)
				bag.box(at + Vector3.UP * y, tw, td, th, yaw, col, Bag.WALL, u0 + t * 13.0)
				y += th
				if t < tiers - 1:
					tw *= rng.randf_range(0.64, 0.84)
					td *= rng.randf_range(0.64, 0.84)
			top = at + Vector3.UP * y
		# The crown: a pointed top, a mast, or the plant and clutter of an ordinary roof.
		var roll := rng.randf()
		if h > 110.0 and roll < 0.16:
			var ph := minf(tw, td) * rng.randf_range(0.5, 1.2)
			bag.pyramid(top, tw, td, ph, yaw, col.darkened(0.12))
			var mast := rng.randf_range(8.0, 26.0)
			bag.bar(top + Vector3.UP * ph * 0.8, top + Vector3.UP * (ph + mast), 0.9, crown_c)
			bag.lamp(top + Vector3.UP * (ph + mast), Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		elif h > 70.0 and roll < 0.16 + spires:
			var mast := rng.randf_range(12.0, 40.0)
			bag.box(top, tw * 0.4, td * 0.4, 4.0, yaw, crown_c, Bag.GROUND)
			bag.bar(top, top + Vector3.UP * mast, 1.4, crown_c)
			bag.lamp(top + Vector3.UP * mast, Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
			if h > 120.0:
				bag.lamp(top + Vector3.UP * mast * 0.5, Color(1.0, 1.0, 1.0), Bag.STROBE, rng.randf())
		else:
			_roof_kit(bag, rng, top, tw, td, yaw, col, h)
		if h > 55.0:
			bag.lamp(top + Vector3.UP * 1.0, Color(1.0, 0.12, 0.08), Bag.BEACON, rng.randf())
		if h > 150.0:
			# Obstruction lights on the corners of the tallest.
			var b := Basis(Vector3.UP, yaw)
			for k in 4:
				var corner := top + b.x * tw * (0.48 if k % 2 == 0 else -0.48) + b.z * td * (0.48 if k < 2 else -0.48)
				bag.lamp(corner, Color(1.0, 0.16, 0.1), Bag.BEACON, rng.randf())
		at = foot
		if rng.randf() < ads and h > 30.0:
			var face := Basis(Vector3.UP, yaw)
			var out := face.z * (d * 0.5 + 0.6)
			var pw := minf(w * 0.8, 26.0)
			var ph := minf(h * 0.3, 18.0)
			var py := rng.randf_range(0.35, 0.75) * h
			var c := at + out + Vector3.UP * py
			var sx := face.x * pw * 0.5
			bag.quad(c - sx, c + sx, c + sx + Vector3.UP * ph, c - sx + Vector3.UP * ph, Color(rng.randf(), rng.randf(), rng.randf()), Bag.AD, Vector2(rng.randf() * 100.0, 0.0), Vector2(rng.randf() * 100.0 + pw, ph))
		tops.append(top)
		placed += 1
	return tops

# What stands on an ordinary roof: a plant room, units, a water tank on legs, a cluster of aerials.
static func _roof_kit(bag, rng: RandomNumberGenerator, top: Vector3, w: float, d: float, yaw: float, col: Color, h: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var dark := col.darkened(0.35)
	if rng.randf() < 0.6:
		var off := b.x * rng.randf_range(-0.2, 0.2) * w + b.z * rng.randf_range(-0.2, 0.2) * d
		bag.box(top + off, w * rng.randf_range(0.25, 0.45), d * rng.randf_range(0.2, 0.4), rng.randf_range(2.5, 5.5), yaw, dark, Bag.GROUND)
	for k in rng.randi_range(0, 3):
		var off := b.x * rng.randf_range(-0.38, 0.38) * w + b.z * rng.randf_range(-0.38, 0.38) * d
		bag.box(top + off, rng.randf_range(1.6, 3.4), rng.randf_range(1.6, 3.4), rng.randf_range(1.0, 2.2), yaw, dark.lightened(0.12), Bag.GROUND)
	if h < 70.0 and rng.randf() < 0.22:
		# A timber water tank on legs, the old city's mark.
		var at := top + b.x * rng.randf_range(-0.3, 0.3) * w + b.z * rng.randf_range(-0.3, 0.3) * d
		var legs := rng.randf_range(3.0, 5.0)
		for k in 4:
			var leg := at + b.x * (1.6 if k % 2 == 0 else -1.6) + b.z * (1.6 if k < 2 else -1.6)
			bag.bar(leg, leg + Vector3.UP * legs, 0.35, dark)
		var tank := Color("5a4636").lerp(col, 0.3)
		bag.lathe(at + Vector3.UP * legs, [[2.4, 0.0], [2.4, 4.2], [0.2, 6.0]], 8, tank, Bag.GROUND)
	if rng.randf() < 0.3:
		for k in rng.randi_range(1, 4):
			var at := top + b.x * rng.randf_range(-0.4, 0.4) * w + b.z * rng.randf_range(-0.4, 0.4) * d
			bag.bar(at, at + Vector3.UP * rng.randf_range(3.0, 13.0), 0.3, dark)

# ---------------------------------------------------------------- industry

# Chimneys with banded tops and beacons; returns where their smoke comes out.
static func stacks(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> Array:
	var rng := _rng(ctx, spec, salt)
	var mouths := []
	var near: float = spec.get("out", [200.0, 1400.0])[0]
	var far: float = spec.get("out", [200.0, 1400.0])[1]
	var body := _col(spec, "colour", Color("7a7470"))
	var band := _col(spec, "band", Color("b03028"))
	for i in spec.get("count", 6):
		var bearing := rng.randf() * TAU
		if rng.randf() > _in_arc(spec, bearing):
			continue
		var at := _polar(ctx, bearing, _edge(ctx, bearing) + rng.randf_range(near, far), -2.0)
		var h := rng.randf_range(spec.get("height", [60.0, 170.0])[0], spec.get("height", [60.0, 170.0])[1])
		var r := h * rng.randf_range(0.035, 0.05)
		bag.lathe(at, [[r * 1.4, 0.0], [r, h * 0.9], [r * 0.92, h]], 10, body, Bag.GROUND, [[h * 0.82, h * 0.88, band], [h * 0.94, h * 1.01, band]])
		bag.lamp(at + Vector3.UP * (h + 1.0), Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		bag.lamp(at + Vector3.UP * h * 0.5 + Vector3(r * 1.1, 0, 0), Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		mouths.append(at + Vector3.UP * h)
		# A plant round its foot.
		for k in rng.randi_range(2, 5):
			var off := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
			bag.box(at + off, rng.randf_range(20, 60), rng.randf_range(16, 40), rng.randf_range(8, 22), rng.randf() * PI, body.darkened(rng.randf_range(0.1, 0.4)), Bag.WALL, rng.randf() * 100.0)
	return mouths

# Cooling towers: the waisted shell, a steam cloud each.
static func cooling(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> Array:
	var rng := _rng(ctx, spec, salt)
	var mouths := []
	var col := _col(spec, "colour", Color("8a8680"))
	var bearing0 := rng.randf() * TAU
	for i in spec.get("count", 2):
		var bearing := bearing0 + rng.randf_range(-0.25, 0.25)
		if spec.has("arcs"):
			for tries in 10:
				if _in_arc(spec, bearing) > 0.5:
					break
				bearing = rng.randf() * TAU
		var at := _polar(ctx, bearing, _edge(ctx, bearing) + rng.randf_range(spec.get("out", [700.0, 1800.0])[0], spec.get("out", [700.0, 1800.0])[1]), -2.0)
		var h := rng.randf_range(90.0, 150.0)
		var r := h * 0.42
		var rings := []
		for k in 9:
			var t := k / 8.0
			rings.append([r * (0.62 + 0.38 * pow(abs(t - 0.72) / 0.72, 1.6)), h * t])
		bag.lathe(at, rings, 18, col, Bag.GROUND, [[h * 0.0, h * 0.06, col.darkened(0.3)]])
		bag.lamp(at + Vector3(r * 0.7, h + 1.0, 0), Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		mouths.append(at + Vector3.UP * h)
	return mouths

# Tower cranes over building sites: mast, jib, counterweight, a lamp at the tip.
static func cranes(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var col := _col(spec, "colour", Color("d8a020"))
	for i in spec.get("count", 5):
		var bearing := rng.randf() * TAU
		if rng.randf() > _in_arc(spec, bearing):
			continue
		var at := _polar(ctx, bearing, _edge(ctx, bearing) + rng.randf_range(spec.get("out", [150.0, 900.0])[0], spec.get("out", [150.0, 900.0])[1]), -2.0)
		var h := rng.randf_range(50.0, 110.0)
		var yaw := rng.randf() * TAU
		var jib := Vector3(sin(yaw), 0, cos(yaw))
		var top := at + Vector3.UP * h
		bag.bar(at, top, 2.2, col)
		bag.bar(top + Vector3.UP * 2.0 - jib * 14.0, top + Vector3.UP * 2.0 + jib * rng.randf_range(40.0, 60.0), 1.6, col)
		bag.bar(top + Vector3.UP * 2.0, top + Vector3.UP * 9.0, 1.0, col)
		bag.box(top - jib * 12.0 + Vector3.UP * 0.5, 5.0, 5.0, 3.0, yaw, Color("505050"), Bag.GROUND)
		bag.lamp(top + Vector3.UP * 9.5, Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		bag.lamp(top + Vector3.UP * 2.0 + jib * 50.0, Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())
		if spec.get("unfinished", true):
			bag.box(at + jib * 22.0, 30.0, 26.0, h * rng.randf_range(0.4, 0.75), yaw, Color("6a6660"), Bag.GROUND)

# Port gantry cranes: two legs, a boom out over the water.
static func gantries(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var col := _col(spec, "colour", Color("c03a28"))
	var bearing: float = deg_to_rad(spec.get("bearing", 0.0))
	var dist: float = _edge(ctx, bearing) + float(spec.get("out", 600.0))
	var count: int = spec.get("count", 5)
	for i in count:
		var b := bearing + (i - count * 0.5) * float(spec.get("step", 70.0)) / dist
		var at := _polar(ctx, b, dist + rng.randf_range(-10, 10), spec.get("y", -1.0))
		var out: Vector3 = (at - ctx.centre) * Vector3(1, 0, 1)
		out = out.normalized()
		var side: Vector3 = out.cross(Vector3.UP).normalized()
		var h := rng.randf_range(38.0, 52.0)
		for leg in [-1.0, 1.0]:
			bag.bar(at + side * 9.0 * leg - out * 8.0, at + side * 9.0 * leg - out * 8.0 + Vector3.UP * h, 1.6, col)
			bag.bar(at + side * 9.0 * leg + out * 8.0, at + side * 9.0 * leg + out * 8.0 + Vector3.UP * h, 1.6, col)
		bag.bar(at - out * 30.0 + Vector3.UP * h, at + out * 55.0 + Vector3.UP * h, 2.4, col)
		bag.lamp(at + out * 55.0 + Vector3.UP * (h + 1.5), Color(1.0, 0.1, 0.06), Bag.BEACON, rng.randf())

# Transmission pylons marching in a line across the land, each with its beacon.
static func pylons(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var col := _col(spec, "colour", Color("8a8e94"))
	for line in spec.get("lines", [[30.0, 200.0, 2400.0]]):
		var bearing: float = deg_to_rad(line[0])
		var turn: float = bearing + deg_to_rad(line[3] if line.size() > 3 else 25.0)
		var a: Vector3 = _polar(ctx, bearing, _edge(ctx, bearing) + float(line[1]))
		var b: Vector3 = _polar(ctx, turn, _edge(ctx, turn) + float(line[2]))
		var steps := int(a.distance_to(b) / 180.0)
		for k in steps + 1:
			var p := a.lerp(b, float(k) / maxi(steps, 1))
			p.y = ctx.ground - 2.0
			var h := 42.0
			var across := (b - a).normalized().cross(Vector3.UP)
			for leg in [Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(4, 0, 4), Vector3(-4, 0, 4)]:
				bag.bar(p + leg, p + Vector3.UP * h, 0.7, col)
			bag.bar(p + Vector3.UP * (h * 0.8) - across * 12.0, p + Vector3.UP * (h * 0.8) + across * 12.0, 0.6, col)
			bag.bar(p + Vector3.UP * (h * 0.62) - across * 9.0, p + Vector3.UP * (h * 0.62) + across * 9.0, 0.6, col)
			bag.lamp(p + Vector3.UP * (h + 0.8), Color(1.0, 0.12, 0.06), Bag.BEACON, rng.randf())

# Warehouses and tanks: the low industrial spread round a plant.
static func sheds(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var palette: Array = spec.get("palette", [Color("6a6660"), Color("5a6068"), Color("7a6a58")])
	for i in spec.get("count", 60):
		var bearing := rng.randf() * TAU
		if rng.randf() > _in_arc(spec, bearing):
			continue
		var at := _polar(ctx, bearing, _edge(ctx, bearing) + rng.randf_range(spec.get("out", [80.0, 900.0])[0], spec.get("out", [80.0, 900.0])[1]), -2.0)
		var c: Color = palette[rng.randi() % palette.size()]
		if rng.randf() < spec.get("tanks", 0.25):
			var r := rng.randf_range(8.0, 18.0)
			bag.lathe(at, [[r, 0.0], [r, r * 1.1], [r * 0.6, r * 1.3]], 12, c.lightened(0.15))
		else:
			bag.box(at, rng.randf_range(30, 90), rng.randf_range(20, 50), rng.randf_range(7, 16), rng.randf() * PI, c, Bag.WALL if rng.randf() < 0.3 else Bag.GROUND, rng.randf() * 100.0, c.lightened(0.1))
			if rng.randf() < 0.5:
				bag.lamp(at + Vector3.UP * 14.0, Color(1.0, 0.75, 0.4), Bag.LAMP, rng.randf())

# ---------------------------------------------------------------- the sea and what stands in it

static func islands(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> Array:
	var rng := _rng(ctx, spec, salt)
	var n := _noise(ctx, spec, salt, 0.004)
	var ridged := FastNoiseLite.new()
	ridged.seed = int(ctx.seed) + salt * 31
	ridged.frequency = 0.006
	ridged.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridged.fractal_octaves = 4
	var sea: float = spec.get("sea", 0.0)
	var green := _col(spec, "green", Color("2c5a2a"))
	var green2 := _col(spec, "green_dark", green.darkened(0.35))
	var rock := _col(spec, "rock", Color("6a6458"))
	var sand := _col(spec, "sand", Color("c8b88a"))
	var vents := []
	var placed := []
	for i in spec.get("count", 5):
		var bearing := rng.randf() * TAU
		for tries in 16:
			if rng.randf() < _in_arc(spec, bearing):
				break
			bearing = rng.randf() * TAU
		var dist := _edge(ctx, bearing) + rng.randf_range(spec.get("out", [800.0, 3000.0])[0], spec.get("out", [800.0, 3000.0])[1])
		var middle := _polar(ctx, bearing, dist)
		middle.y = sea
		var radius := rng.randf_range(spec.get("size", [120.0, 600.0])[0], spec.get("size", [120.0, 600.0])[1])
		var volcano: bool = i == 0 and spec.get("volcano", false)
		var height := radius * (0.85 if volcano else rng.randf_range(0.22, 0.6))
		# A second summit off the middle, so few islands are a single cone.
		var peak2 := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * radius
		var stretch := 0.0 if volcano else rng.randf_range(0.1, 0.38)
		var lean := rng.randf() * PI
		var sides := 72
		var rings := 14
		var pts := []
		var tints := []
		for j in rings + 1:
			var t := float(j) / rings              # 0 at the shore, 1 at the middle
			var row := []
			var tint := []
			for s in sides:
				var a := TAU * s / sides
				# Headlands and bays: the broad wobble, a finer one, and the island drawn out along one axis.
				var wob := 1.0 + 0.4 * n.get_noise_2d(cos(a) * 160.0 + i * 977.0, sin(a) * 160.0)
				wob += 0.16 * n.get_noise_2d(cos(a) * 700.0 + i * 311.0, sin(a) * 700.0) * (1.0 - t * 0.6)
				wob *= 1.0 + stretch * cos(2.0 * (a - lean))
				var r := radius * (1.0 - t) * wob
				var x := sin(a) * r
				var z := cos(a) * r
				var p := Vector2(x, z)
				var lift := smoothstep(0.0, 1.0, t)
				var second := exp(-(p - peak2).length_squared() / (radius * radius * 0.12)) * 0.55
				var rough := 0.65 + 0.7 * (ridged.get_noise_2d(middle.x + x, middle.z + z) * 0.5 + 0.5)
				var y := height * (lift * 0.85 + second) * rough
				if volcano:
					y = height * pow(t, 0.9) * (0.9 + 0.25 * (ridged.get_noise_2d(middle.x + x, middle.z + z) * 0.5 + 0.5))
					if t > 0.86:
						y = height * 0.82 - (t - 0.86) * height * 1.3     # the crater
				if j == 0:
					y = sea - 14.0
				elif j == 1:
					y = minf(y, 3.0 + rng.randf() * 3.0)              # a beach all round
				var here := middle + Vector3(x, y, z)
				row.append(here)
				var up := (y - sea) / maxf(height, 1.0)
				var c := green.lerp(green2, clampf(0.5 + 0.8 * n.get_noise_2d(here.x * 0.03, here.z * 0.03), 0.0, 1.0))
				if j <= 1:
					c = sand
				elif up > 0.72 or (volcano and up > 0.45):
					c = c.lerp(rock, clampf((up - (0.45 if volcano else 0.72)) * 4.0, 0.0, 1.0))
				tint.append(c)
			pts.append(row)
			tints.append(tint)
		bag.sheet(pts, tints, true)
		placed.append(middle)
		if volcano:
			vents.append(middle + Vector3.UP * height * 0.78)
			bag.lamp(middle + Vector3.UP * height * 0.8, Color(1.0, 0.35, 0.08), Bag.LAMP, 0.0)
		# A lighthouse on the point of some.
		if rng.randf() < spec.get("lighthouses", 0.0):
			var at: Vector3 = pts[2][rng.randi() % sides]
			bag.lathe(at, [[3.0, 0.0], [2.2, 24.0], [2.6, 26.0]], 8, Color("e8e4dc"), Bag.GROUND, [[8.0, 14.0, Color("b02820")]])
			bag.lamp(at + Vector3.UP * 27.0, Color(1.0, 0.95, 0.8), Bag.STROBE, rng.randf())
	return vents

# ---------------------------------------------------------------- the strange

# Leaning spires, broken arches and stones hung in the air, for the places that are not of this world.
static func spires(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var col := _col(spec, "colour", Color("2a2630"))
	var lit := _col(spec, "lit", Color("8a60c0"))
	for i in spec.get("count", 30):
		var bearing := rng.randf() * TAU
		var dist := _edge(ctx, bearing) + rng.randf_range(spec.get("out", [300.0, 2600.0])[0], spec.get("out", [300.0, 2600.0])[1])
		var at := _polar(ctx, bearing, dist, spec.get("y", -10.0))
		var kind := rng.randf()
		if kind < 0.55:
			var h: float = rng.randf_range(80.0, 420.0) * (0.5 + dist / (ctx.radius + 2600.0))
			var r: float = h * rng.randf_range(0.05, 0.1)
			var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			var foot := at
			_horn(bag, foot, h * 1.2, r, lean * h * 1.1, i, col.lerp(col.lightened(0.15), rng.randf()))
			if rng.randf() < 0.6:
				bag.lamp(foot + Vector3.UP * h * rng.randf_range(0.5, 0.9), lit, Bag.LAMP, rng.randf())
		elif kind < 0.8:
			# A broken arch: two piers and a lintel that stops short.
			var w := rng.randf_range(40.0, 140.0)
			var h := w * rng.randf_range(0.8, 1.6)
			var side := Vector3(cos(bearing), 0, sin(bearing))
			bag.box(at - side * w * 0.5, w * 0.12, w * 0.12, h, bearing, col, Bag.GROUND)
			bag.box(at + side * w * 0.5, w * 0.12, w * 0.12, h * rng.randf_range(0.5, 0.95), bearing, col, Bag.GROUND)
			bag.bar(at - side * w * 0.5 + Vector3.UP * h, at + side * w * rng.randf_range(-0.1, 0.3) + Vector3.UP * (h + w * 0.2), w * 0.08, col)
		else:
			# A stone hanging in the air, its point down.
			var r := rng.randf_range(20.0, 90.0)
			var lift := rng.randf_range(80.0, 300.0)
			_hanging(bag, at + Vector3.UP * lift, r, i, col.lightened(0.16), lit)

# A spire that comes to a point and leans further the higher it goes, ridged like a horn.
static func _horn(bag, foot: Vector3, h: float, r: float, lean: Vector3, n: int, col: Color) -> void:
	var grid := []
	var tints := []
	for j in 13:
		var t := j / 12.0
		var mid := foot + Vector3.UP * h * t + lean * t * t
		var row := []
		var shades := []
		for s in 10:
			var a := TAU * s / 10.0
			var wide := r * pow(1.0 - t, 0.8) * (1.0 + 0.16 * sin(t * 26.0 + n) * (1.0 - t) + 0.22 * sin(a * 3.0 + n + t * 4.0)) + 0.05
			row.append(mid + Vector3(sin(a), 0, cos(a)) * wide)
			shades.append(col.lightened(0.10 * t + 0.05 * sin(a * 3.0 + n)))
		grid.append(row)
		tints.append(shades)
	bag.sheet(grid, tints, true)

# A piece of ground torn out and left in the air: a flat top with something ruined on it, a ragged rim,
# and rock running down to broken points.
static func _hanging(bag, at: Vector3, r: float, n: int, col: Color, lit: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + n
	var sides := 13
	var rim := []
	for s in sides:
		rim.append(rng.randf_range(0.78, 1.2))
	var rows := [[0.0, 0.12], [0.62, 0.11], [0.96, 0.03], [1.0, -0.08], [0.80, -0.30], [0.62, -0.42], [0.50, -0.72], [0.26, -0.95], [0.16, -1.25], [0.0, -1.6]]
	var pts := []
	for row: Array in rows:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var wide: float = r * row[0] * rim[s] * rng.randf_range(0.86, 1.12)
			line.append(at + Vector3(sin(a) * wide, r * (row[1] + (rng.randf_range(-0.09, 0.09) if row[1] < -0.1 else 0.0)), cos(a) * wide))
		pts.append(line)
	for j in rows.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			var shade := col.lightened(rng.randf_range(0.0, 0.10)) if j < 3 else col.darkened(rng.randf_range(0.05, 0.4) * (0.5 + j / 12.0))
			bag.tri(pts[j][s], pts[j + 1][s], pts[j + 1][t], shade)
			bag.tri(pts[j][s], pts[j + 1][t], pts[j][t], shade)
	# Loose pieces that have not finished falling.
	for i in 5:
		var a := rng.randf() * TAU
		var size := r * rng.randf_range(0.05, 0.13)
		bag.pyramid(at + Vector3(sin(a) * r * 0.7, -r * rng.randf_range(0.7, 1.7), cos(a) * r * 0.7), size, size, -size * 1.6, a, col.darkened(0.2))
	# A row of columns, some short, and a light nobody lit.
	var yaw := rng.randf() * TAU
	var along := Vector3(cos(yaw), 0, -sin(yaw))
	for i in 5:
		var tall := r * (0.62 if i in [0, 1] else rng.randf_range(0.12, 0.5))
		bag.box(at + along * r * (i - 2) * 0.24 + Vector3.UP * r * 0.08, r * 0.07, r * 0.07, tall, yaw, col.lightened(0.12), Bag.GROUND)
	bag.box(at + along * r * -0.36 + Vector3.UP * r * 0.70, r * 0.36, r * 0.09, r * 0.07, yaw, col.lightened(0.12), Bag.GROUND)
	bag.lamp(at + along * r * 0.12 + Vector3.UP * r * 0.2, lit, Bag.LAMP, rng.randf())

# ---------------------------------------------------------------- space

static func stations(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> void:
	var rng := _rng(ctx, spec, salt)
	var col := _col(spec, "colour", Color("8a8e98"))
	var panel := _col(spec, "panel", Color("1c2a5a"))
	for i in spec.get("count", 4):
		var bearing := rng.randf() * TAU
		var dist := _edge(ctx, bearing) + rng.randf_range(spec.get("out", [600.0, 2600.0])[0], spec.get("out", [600.0, 2600.0])[1])
		var at := _polar(ctx, bearing, dist, rng.randf_range(spec.get("y", [80.0, 600.0])[0], spec.get("y", [80.0, 600.0])[1]))
		var size := rng.randf_range(40.0, 160.0)
		var tilt := rng.randf_range(-0.6, 0.6)
		var axis := Vector3(cos(bearing), tilt, sin(bearing)).normalized()
		var across := axis.cross(Vector3.UP).normalized()
		# A spine, a ring, two wings of panels, lights along it.
		bag.bar(at - axis * size, at + axis * size, size * 0.06, col)
		var ring_n := 16
		var ring_r := size * 0.6
		var up := across.cross(axis).normalized()
		for k in ring_n:
			var a0 := TAU * k / ring_n
			var a1 := TAU * (k + 1) / ring_n
			bag.bar(at + (across * cos(a0) + up * sin(a0)) * ring_r, at + (across * cos(a1) + up * sin(a1)) * ring_r, size * 0.05, col)
		for side in [-1.0, 1.0]:
			var root: Vector3 = at + axis * size * 0.55 + across * size * 0.15 * side
			var tip: Vector3 = root + across * size * 0.9 * side
			bag.quad(root - axis * size * 0.15, tip - axis * size * 0.15, tip + axis * size * 0.15, root + axis * size * 0.15, panel, Bag.GROUND)
		for k in 5:
			bag.lamp(at + axis * size * (k / 2.0 - 1.0), Color(1.0, 0.9, 0.7) if k % 2 else Color(1.0, 0.15, 0.1), Bag.BEACON if k % 2 == 0 else Bag.LAMP, rng.randf())

# ---------------------------------------------------------------- roads and rails

# An elevated road on pillars, following a ring arc or a line. Returns its centre line, for the traffic
# ribbon and for trains.
static func viaduct(bag, ctx: Dictionary, spec: Dictionary, salt: int) -> PackedVector3Array:
	var rng := _rng(ctx, spec, salt)
	var line := PackedVector3Array()
	var h: float = spec.get("height", 14.0)
	var w: float = spec.get("width", 22.0)
	var col := _col(spec, "colour", Color("5a5856"))
	if spec.has("ring"):
		var r: float = float(spec.ring[0])
		var a0: float = deg_to_rad(spec.ring[1])
		var a1: float = deg_to_rad(spec.ring[2])
		var steps := int(absf(a1 - a0) * r / 40.0) + 2
		for k in steps:
			var t := float(k) / (steps - 1)
			var b := lerpf(a0, a1, t)
			var rr := (_edge(ctx, b) + r) * (1.0 + 0.03 * sin(t * 7.0 + rng.randf()))
			line.append(_polar(ctx, b, rr, h + spec.get("rise", 0.0) * sin(t * PI)))
	else:
		for p in spec.get("points", []):
			line.append(_polar(ctx, deg_to_rad(p[0]), _edge(ctx, deg_to_rad(p[0])) + float(p[1]), h))
	for k in line.size() - 1:
		var a: Vector3 = line[k]
		var b: Vector3 = line[k + 1]
		var side := (b - a).normalized().cross(Vector3.UP).normalized() * w * 0.5
		bag.quad(a - side, b - side, b + side, a + side, col, Bag.GROUND)
		bag.quad(a - side - Vector3.UP * 2.0, b - side - Vector3.UP * 2.0, b - side, a - side, col.darkened(0.3), Bag.GROUND)
		bag.quad(a + side, b + side, b + side - Vector3.UP * 2.0, a + side - Vector3.UP * 2.0, col.darkened(0.3), Bag.GROUND)
		if k % 2 == 0:
			bag.box(Vector3(a.x, ctx.ground - 4.0, a.z), 4.0, 4.0, a.y - ctx.ground + 2.0, 0.0, col.darkened(0.2), Bag.GROUND)
		if k % 3 == 0 and spec.get("lamps", true):
			bag.lamp(a + side + Vector3.UP * 8.0, Color(1.0, 0.7, 0.35), Bag.LAMP, 0.0)
			bag.lamp(a - side + Vector3.UP * 8.0, Color(1.0, 0.7, 0.35), Bag.LAMP, 0.0)
	return line

# The moving lights on a road: a ribbon just over its deck, drawn by horizon/traffic.gdshader.
static func ribbon(bag, line: PackedVector3Array, width: float, lift := 0.6) -> void:
	var u := 0.0
	for k in line.size() - 1:
		var a: Vector3 = line[k] + Vector3.UP * lift
		var b: Vector3 = line[k + 1] + Vector3.UP * lift
		var side := (b - a).normalized().cross(Vector3.UP).normalized() * width * 0.5
		var len := a.distance_to(b)
		bag.quad(a - side, b - side, b + side, a + side, Color.WHITE, 0.0, Vector2(u, 0.0), Vector2(u + len, 1.0), Vector3.UP)
		u += len
