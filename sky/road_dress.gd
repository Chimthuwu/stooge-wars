extends RefCounted
# What stands along the raised highways (sky/highways.gd): lamps down the middle with a hedge between
# them, a rail along the walls, trees in pods hung off the side, signs over the lanes, and ribs, a
# keel and lanterns underneath, because half the time a road up here is seen from below.
# All of it is instanced by cell with dream/dress.gd's pieces. None of it is solid.

const HALF := 7.5
const TOP := 0.7           # the tarmac, over the middle of the deck

static var _grass: ArrayMesh

var d              # dream/dress.gd, for its pieces and its batches
var loop: Dictionary
var roads
var theme: Dictionary

static func grass() -> ArrayMesh:
	if _grass == null:
		var maker = load("res://dream/dress.gd").new()
		maker.rng.seed = 5
		_grass = maker._tuft()
		_grass.surface_set_material(0, maker._leafy("grass_clump"))
		maker.free()
	return _grass

func _frame(s: float) -> Transform3D:
	# x along the road, y up, z across it.
	var here: Dictionary = roads.sample(loop, fposmod(s, float(loop.total)))
	var side := Vector3(here.side.x, 0, here.side.y).normalized()
	return Transform3D(Basis(side.cross(Vector3.UP) * -1.0, Vector3.UP, side), Vector3(here.at.x, float(loop.y), here.at.y))

func build(world, on: Dictionary, index: int, look: Dictionary, gap: float, has_bay: bool) -> void:
	loop = on
	theme = look
	roads = load("res://sky/highways.gd")
	d = load("res://dream/dress.gd").new()
	d.world = world
	d.rng.seed = 7100 + index
	d._meshes()
	var total: float = loop.total
	var lamps := roundi(total / gap)
	var iron: Color = (theme.base as Color).darkened(0.45)
	var trim: Color = theme.trim
	var light: Color = theme.light
	for i in lamps:
		_lamp(_frame((i + 0.5) * gap), iron, trim, light)
		var side := 1.0 if i % 2 else -1.0
		if i % 3 != 2: _pod(_frame((i + 1.0) * gap), side, i, iron, trim, light)
	# The hedge along the middle.
	var many := int(total / 2.0)
	for i in many:
		var s := total * i / many
		if absf(fposmod(s / gap, 1.0) - 0.5) * gap < 1.0: continue
		var f := _frame(s)
		var size: float = 1.25 + 0.4 * sin(i * 1.7) + 0.2 * sin(i * 0.31)
		var leaf: Color = theme.leaf[(i / 13) % theme.leaf.size()]
		d._put("leaf", f * Transform3D(Basis(Vector3.UP, i * 1.3) * Basis.from_scale(Vector3(2.5, size, 1.25)), Vector3(0, TOP + 1.05 + size * 0.22, 0)), leaf * d.rng.randf_range(0.8, 1.1), false, i % 2 == 0)
	# A rail over each wall, with a small light on every other post.
	var posts := int(total / 4.5)
	for side in [-1.0, 1.0]:
		var last := Vector3.INF
		for i in posts + 1:
			var f := _frame(total * i / posts)
			var foot := f * Vector3(0, TOP + 1.1, side * (HALF - 0.25))
			var head := foot + Vector3(0, 0.42, 0)
			if has_bay and side > 0.0 and _in_bay(total * i / posts):
				last = Vector3.INF
				continue
			if i < posts: d.rod(foot, head, 0.09, iron)        # the last is the first again
			if i % 2 == 0 and i < posts: d.put("ball", head + Vector3(0, 0.1, 0), Vector3.ONE * 0.24, light, 0.0, true)
			if last != Vector3.INF: d.rod(last, head, 0.1, trim * 0.9, false, true)
			last = head
	# Underneath: ribs like a boat's, and a keel.
	var ribs := int(total / 9.0)
	var keel := Vector3.INF
	for i in ribs + 1:
		var f := _frame(total * i / ribs)
		var low := f * Vector3(0, -3.1, 0)
		for side in ([-1.0, 1.0] if i < ribs else []):
			var edge := f * Vector3(0, -0.75, side * HALF)
			var knee := f * Vector3(0, -2.2, side * 3.6)
			d.rod(edge, knee, 0.42, theme.base * 0.8, false, true)
			d.rod(knee, low, 0.42, theme.base * 0.7, false, true)
		if keel != Vector3.INF: d.rod(keel, low, 0.6, trim * 0.7, false, true)
		keel = low
		if i % 3 == 1:
			var drop: float = 2.0 + 2.6 * absf(sin(i * 1.9))
			d.rod(low, low - Vector3(0, drop, 0), 0.05, iron, false, true)
			d.put("ball", low - Vector3(0, drop + 0.6, 0), Vector3(1.0, 1.4, 1.0), light, 0.0, true, true)
			d.put("tube", low - Vector3(0, drop - 0.05, 0), Vector3(0.6, 0.2, 0.6), iron, 0.0, false, true)
	var holder := Node3D.new()
	holder.name = "RoadDress%d" % index
	holder.set_meta("whole", true)
	world.add_child(holder)
	var signs: Array = theme.signs
	for i in signs.size(): _gantry(holder, _frame(gap * roundf(total * (i + 0.35) / signs.size() / gap)), String(signs[i]), String(signs[(i + 1) % signs.size()]), iron, trim, light)
	d._close(holder)
	d.free()

func _in_bay(s: float) -> bool:
	for b in roads.bays:
		if roads.loops[b[0]] == loop:
			var from: float = loop.cum[b[1]]
			var to: float = loop.cum[(int(b[1]) + 1) % roads.STATIONS]
			if s > from - 3.0 and s < to + 3.0: return true
	return false

# Two arms like a tuning fork's, a globe between them and a long light over each carriageway.
func _lamp(f: Transform3D, iron: Color, trim: Color, light: Color) -> void:
	var foot := f * Vector3(0, TOP + 1.0, 0)
	d.put("tube", foot + Vector3(0, 0.25, 0), Vector3(0.62, 0.5, 0.62), trim * 0.8, 0.0, false, true)
	d.rod(foot, f * Vector3(0, 8.2, 0), 0.2, iron, false, true)
	d.put("ball", f * Vector3(0, 8.55, 0), Vector3.ONE * 0.62, light, 0.0, true, true)
	d.put("ball", f * Vector3(0, 6.6, 0), Vector3.ONE * 0.4, trim, 0.0, false, true)
	for side in [-1.0, 1.0]:
		var last := f * Vector3(0, 6.6, 0)
		for k in 5:
			var a := (k + 1) / 5.0
			var to := f * Vector3(0, 6.6 + sin(a * PI * 0.62) * 1.5, side * a * 3.5)
			d.rod(last, to, 0.13, iron, false, true)
			last = to
		var turn := f.basis.get_euler().y
		d.put("box", last - Vector3(0, 0.08, 0), Vector3(1.5, 0.16, 0.62), iron, turn, false, true)
		d.put("box", last - Vector3(0, 0.19, 0), Vector3(1.32, 0.08, 0.5), light, turn, true, true)

# A bowl on a bracket outside the wall, with a tree in it that has got out of hand.
func _pod(f: Transform3D, side: float, i: int, iron: Color, trim: Color, light: Color) -> void:
	var at := f * Vector3(0, -0.2, side * (HALF + 2.2))
	d.rod(f * Vector3(0, -0.6, side * HALF), at - Vector3(0, 0.4, 0), 0.3, iron, false, true)
	d.rod(f * Vector3(0, -2.0, side * 4.2), at - Vector3(0, 1.0, 0), 0.24, iron, false, true)
	d.put("ball", at, Vector3(3.5, 2.7, 3.5), theme.second * 0.9, 0.0, false, true)
	d.put("tube", at + Vector3(0, 0.72, 0), Vector3(3.5, 0.4, 3.5), trim, 0.0, false, true)
	d.put("tube", at + Vector3(0, 0.96, 0), Vector3(3.0, 0.1, 3.0), Color(0.2, 0.14, 0.1), 0.0, false, true)
	var leaf: Color = theme.leaf[i % theme.leaf.size()]
	var tall: float = 3.4 + 1.6 * absf(sin(i * 2.3))
	var bend := f.basis * Vector3(0.5 * sin(i * 1.1), 0, side * 0.6)
	var fork := at + Vector3(0, tall * 0.55, 0) + bend * 0.5
	var crown := at + Vector3(0, tall, 0) + bend
	d.rod(at + Vector3(0, 0.8, 0), fork, 0.34, Color(0.27, 0.18, 0.14), false, true)
	d.rod(fork, crown, 0.24, Color(0.27, 0.18, 0.14), false, true)
	for k in 5:
		var a := TAU * k / 5.0 + i
		var out := Vector3(cos(a), 0, sin(a))
		var big: float = 2.5 - 0.25 * (k % 3)
		if k < 3: d.rod(fork, crown + out * 1.1, 0.13, Color(0.27, 0.18, 0.14), false, true)
		d.put("leaf", crown + out * 1.15 + Vector3(0, 0.25 * (k % 3), 0), Vector3(big, big * 0.78, big), leaf * (0.82 + 0.07 * k), a, false, true)
	d.put("leaf", crown + Vector3(0, 0.95, 0), Vector3(2.6, 2.0, 2.6), leaf * 1.12, i, false, true)
	# What trails over the lip, and a lantern on it.
	for k in 9:
		var a := TAU * k / 9.0 + i * 0.7
		var lip := at + Vector3(cos(a) * 1.7, 0.75, sin(a) * 1.7)
		var low: float = 1.2 + 1.7 * absf(sin(k * 2.1 + i))
		d.rod(lip, lip - Vector3(0, low, 0), 0.05, leaf * 0.55)
		for j in 3: d.put("leaf", lip - Vector3(0, low * (j + 1) / 3.0, 0), Vector3.ONE * 0.36, leaf * 0.8, k + j)
	d.lantern(at - Vector3(0, 2.1, 0), 0.8, light, true)

func _gantry(holder: Node3D, f: Transform3D, one: String, two: String, iron: Color, trim: Color, light: Color) -> void:
	var turn := f.basis.get_euler().y
	for side in [-1.0, 1.0]:
		var foot := f * Vector3(0, -0.5, side * (HALF + 0.35))
		d.rod(foot, f * Vector3(0, 8.6, side * (HALF + 0.35)), 0.34, iron, false, true)
		d.put("ball", f * Vector3(0, 8.9, side * (HALF + 0.35)), Vector3.ONE * 0.8, light, 0.0, true, true)
	for y in [7.2, 8.4]: d.rod(f * Vector3(0, y, -HALF - 0.35), f * Vector3(0, y, HALF + 0.35), 0.2, iron, false, true)
	for i in 9:
		var z := -HALF + i * HALF * 0.25
		if i < 8: d.rod(f * Vector3(0, 7.2 if i % 2 else 8.4, z), f * Vector3(0, 8.4 if i % 2 else 7.2, z + HALF * 0.25), 0.1, iron, false, true)
	# Each board hangs over the side of the road that can read it.
	for side in [-1.0, 1.0]:
		var spot := f * Vector3(side * -0.35, 7.8, side * 4.0)
		d.put("box", spot, Vector3(0.14, 2.3, 6.0), trim, turn, false, true)
		d.put("box", spot - f.basis.x * side * 0.05, Vector3(0.14, 2.1, 5.8), theme.sign if theme.has("sign") else Color(0.02, 0.10, 0.09), turn, false, true)
		var words := Label3D.new()
		words.text = one if side > 0.0 else two
		words.font_size = 72
		words.outline_size = 0
		words.pixel_size = 0.0098
		words.modulate = Color(1.0, 0.97, 0.88)
		words.line_spacing = -10
		words.double_sided = false
		words.width = 560
		words.autowrap_mode = TextServer.AUTOWRAP_OFF
		words.position = spot - f.basis.x * side * 0.14
		# Read by whoever is driving at it.
		words.basis = Basis(Vector3.UP.cross(-f.basis.x * side), Vector3.UP, -f.basis.x * side)
		words.visibility_range_end = 260.0
		holder.add_child(words)
