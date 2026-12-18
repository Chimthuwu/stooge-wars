extends RefCounted
# Journey's exterior in the Undercrypt's own stone. The throne deck and the stone of sky/hell_stone.gd are the standard: the
# same masonry shader, the same three stones (coursed STONE, dressed CUT, FLAG paving) and the same rule
# that everything you can stand on is a plain box of collision with the drawn stone laid exactly over it.
#
# A builder owns chunks. A chunk is one Sculpt (one mesh, one draw) and one StaticBody3D holding every box
# of collision drawn into it, so a bridge or a cloister costs a draw call and a body, not a hundred.
# Chunks are kept small enough in extent that the renderer never lights one with more lamps than it can.
#
# Coordinates are world space. Nothing here is random: every tone and every gap comes from a hash of the
# position, so the same call builds the same stone for everyone.

const Sculpt = preload("res://sky/sculpt.gd")
const Stone = preload("res://sky/hell_stone.gd")
const Eyes = preload("res://sky/eyes.gd")

const STONE := Color(0.27, 0.245, 0.22, 1.0)     # alpha 1: laid in courses
const CUT := Color(0.32, 0.29, 0.25, 0.6)        # alpha 0.6: one piece, dressed
const FLAG := Color(0.25, 0.23, 0.21, 0.8)       # alpha 0.8: paving
const DARK := Color(0.02, 0.018, 0.02, 0.3)
const IRON := Color(0.075, 0.07, 0.07, 0.3)
const SILK := Color(0.42, 0.44, 0.5, 0.6)
const BONE := Color(0.36, 0.32, 0.25, 0.3)
const ROBE := Color(0.035, 0.03, 0.06, 1.0)

var level
var world
var root: Node3D
var chunks: Dictionary = {}        # key -> {sc, body}
var finished := false

func _init(owner_level, parent: Node3D, label: String) -> void:
	level = owner_level
	world = owner_level.world
	root = Node3D.new()
	root.name = label
	root.set_meta("whole", true)       # its chunks are its batches; the level's merge leaves them alone
	parent.add_child(root)

func chunk(key: String) -> Dictionary:
	if not chunks.has(key):
		var body := StaticBody3D.new()
		body.name = key + " collision"
		root.add_child(body)
		chunks[key] = {"sc": Sculpt.new(float(hash(key) % 997) + 3.0), "body": body}
	return chunks[key]

func sc(key: String):
	return chunk(key).sc

static func rand(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

static func shade(colour: Color, by: float) -> Color:
	return Color(colour.r * by, colour.g * by, colour.b * by, colour.a)

func quad(s, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color, inside: Vector3) -> void:
	s._tri(a, b, c, colour, colour, colour, inside)
	s._tri(a, c, d, colour, colour, colour, inside)

# ---------------------------------------------------------------- collision

# One box of collision in a chunk's body, oriented by `basis`.
func solid(key: String, middle: Vector3, size: Vector3, basis := Basis.IDENTITY) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(basis, middle)
	chunk(key).body.add_child(shape)
	return shape

# ---------------------------------------------------------------- drawn boxes

# A box drawn in stone: the top is paving cut into flags, the sides coursed, the underside dark.
# `basis` orients it (a ramp is pitched). Draws only; pair it with solid() where it is walked on.
func stone_box(key: String, middle: Vector3, size: Vector3, basis := Basis.IDENTITY, top := FLAG, sides := STONE, cell := 1.6) -> void:
	var s = sc(key)
	var h := size * 0.5
	var corner := func(x: float, y: float, z: float) -> Vector3: return middle + basis * Vector3(x * h.x, y * h.y, z * h.z)
	# The top, in flags so it carries the same wear the crypt floor does.
	var nx := maxi(1, int(ceil(size.x / cell)))
	var nz := maxi(1, int(ceil(size.z / cell)))
	for i in nx:
		for j in nz:
			var u0 := -1.0 + 2.0 * i / nx
			var u1 := -1.0 + 2.0 * (i + 1) / nx
			var v0 := -1.0 + 2.0 * j / nz
			var v1 := -1.0 + 2.0 * (j + 1) / nz
			var a: Vector3 = corner.call(u0, 1.0, v0)
			var tone := 0.7 + 0.28 * rand(a.x * 0.7 + float(i), a.z * 0.7 + float(j))
			quad(s, a, corner.call(u1, 1.0, v0), corner.call(u1, 1.0, v1), corner.call(u0, 1.0, v1), shade(top, tone), middle)
	# Four sides and the underside.
	var faces := [[Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0)]]
	for f in faces:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var tone := 0.78 + 0.25 * rand(middle.x + n.x * 3.0, middle.z + n.z * 5.0)
		var p0: Vector3 = corner.call(n.x - t.x, 1.0, n.z - t.z)
		var p1: Vector3 = corner.call(n.x + t.x, 1.0, n.z + t.z)
		var p2: Vector3 = corner.call(n.x + t.x, -1.0, n.z + t.z)
		var p3: Vector3 = corner.call(n.x - t.x, -1.0, n.z - t.z)
		quad(s, p0, p1, p2, p3, shade(sides, tone), middle)
	quad(s, corner.call(-1, -1, -1), corner.call(1, -1, -1), corner.call(1, -1, 1), corner.call(-1, -1, 1), shade(sides, 0.45), middle)

# A walkable deck: collision and stone together, registered as a platform for tests and maps.
func deck(key: String, top: Vector3, size: Vector2, thick := 2.0, label := "", turn := 0.0) -> void:
	var basis := Basis(Vector3.UP, turn)
	var middle := top - Vector3(0, thick * 0.5, 0)
	var box := Vector3(size.x, thick, size.y)
	solid(key, middle, box, basis)
	stone_box(key, middle, box, basis)
	# A dressed kerb round the edge, flush with the walking surface, so the lip reads from a distance.
	_kerb(key, top, size, basis)
	if label != "":
		level.platforms.append({"name": label, "top": top, "size": size})

func _kerb(key: String, top: Vector3, size: Vector2, basis: Basis) -> void:
	var s = sc(key)
	var h := Vector3(size.x * 0.5, 0, size.y * 0.5)
	for k in 4:
		var along := Vector3(1, 0, 0) if k < 2 else Vector3(0, 0, 1)
		var out := Vector3(0, 0, 1 if k == 0 else -1) if k < 2 else Vector3(1 if k == 2 else -1, 0, 0)
		var reach: float = h.x if k < 2 else h.z
		var off: float = h.z if k < 2 else h.x
		var a: Vector3 = top + basis * (out * off - along * reach + Vector3(0, -0.02, 0))
		var b: Vector3 = top + basis * (out * off + along * reach + Vector3(0, -0.02, 0))
		var o: Vector3 = basis * out
		var lo := Vector3(0, -0.42, 0)
		quad(s, a + o * 0.04, b + o * 0.04, b + o * 0.04 + lo, a + o * 0.04 + lo, shade(CUT, 0.95), a - o)

# A slope you can walk: `a` and `b` are the middles of its low and high ends, on the walking surface.
# The low end runs on under the floor it starts from (an apron), so its foot is never a lip.
func ramp(key: String, a: Vector3, b: Vector3, width: float, thick := 1.2, label := "") -> void:
	if a.y > b.y:
		var swap := a
		a = b
		b = swap
	var run := b - a
	var flat := Vector3(run.x, 0, run.z)
	var forward := run.normalized()
	# A right-handed frame (a mirrored one would be a box turned inside out to the physics).
	var side := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(side).normalized()
	var basis := Basis(side, up, forward)
	var apron := 0.8
	var length := run.length() + apron
	var middle := (a - forward * apron + b) * 0.5 - up * thick * 0.5
	var box := Vector3(width, thick, length)
	solid(key, middle, box, basis)
	stone_box(key, middle, box, basis)
	if label != "":
		level.platforms.append({"name": label, "top": (a + b) * 0.5, "size": Vector2(width, flat.length())})

# A deck laid from one point to another (both on its walking surface), flat or sloping.
func walk(key: String, a: Vector3, b: Vector3, width: float, thick := 1.6, label := "") -> void:
	if absf(a.y - b.y) > 0.05:
		ramp(key, a, b, width, thick, label)
		return
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var turn := atan2(flat.x, flat.z)
	deck(key, (a + b) * 0.5, Vector2(width, flat.length()), thick, label, turn)

# A wall or a pier: solid stone in courses.
func wall(key: String, middle: Vector3, size: Vector3, turn := 0.0, colour := STONE) -> void:
	var basis := Basis(Vector3.UP, turn)
	solid(key, middle, size, basis)
	stone_box(key, middle, size, basis, shade(CUT, 0.9), colour, 2.4)
	# Square arcade piers carry the arch on stepped capitals above head height.
	if size.y >= 5.0 and size.x <= 1.6 and is_equal_approx(size.x, size.z):
		var top := middle + Vector3.UP * (size.y * 0.5)
		ornament(key, top - Vector3.UP * 0.55, Vector3(size.x + 0.20, 0.16, size.z + 0.20), turn, IRON)
		ornament(key, top - Vector3.UP * 0.25, Vector3(size.x + 0.46, 0.46, size.z + 0.46), turn)

# Drawn only (no collision): for things above head height or below every walk.
func ornament(key: String, middle: Vector3, size: Vector3, turn := 0.0, colour := CUT) -> void:
	stone_box(key, middle, size, Basis(Vector3.UP, turn), shade(colour, 0.95), colour, 2.4)

# ---------------------------------------------------------------- built forms

# A parapet along a deck's edge from `a` to `b` (both on the walking surface at the edge), knee high, with
# breaks where it has fallen. Solid where it stands.
func parapet(key: String, a: Vector3, b: Vector3, salt: float, tall := 1.05, gaps := 0.22) -> void:
	var run := b - a
	var count := maxi(1, int(run.length() / 2.6))
	for i in count:
		if rand(salt + i, salt * 0.3) < gaps:
			continue
		var p := a.lerp(b, (i + 0.5) / count)
		var flat := Vector3(run.x, 0, run.z)
		var turn := atan2(flat.x, flat.z)
		var high := tall * (0.75 + 0.35 * rand(salt * 2.0 + i, 1.0))
		var size := Vector3(0.55, high, run.length() / count - 0.12)
		var basis := Basis(Vector3.UP, turn)
		solid(key, p + Vector3.UP * (high * 0.5), size, basis)
		# Course and cap fit the old outline. A drip groove below the coping
		# gives the broken edge a readable profile in the rain.
		var cap := minf(0.17, high * 0.25)
		var shaft := high - cap
		stone_box(key, p + Vector3.UP * (shaft * 0.5), Vector3(0.48, shaft, size.z), basis, IRON, STONE)
		stone_box(key, p + Vector3.UP * (high - cap * 0.5), Vector3(size.x, cap, size.z), basis, CUT, CUT)

# A round arch of separate stones between two springing points (drawn only). `out` is the way through.
func arch(key: String, left: Vector3, right: Vector3, rise: float, deep: float, thick: float, salt: float) -> void:
	var s = sc(key)
	var span := right - left
	var half := span.length() * 0.5
	var mid := (left + right) * 0.5
	var along := span.normalized()
	var through := along.cross(Vector3.UP).normalized() * deep * 0.5
	var stones := maxi(7, int(half * 1.6))
	for i in stones:
		var t0 := -cos(PI * i / stones)
		var t1 := -cos(PI * (i + 1) / stones)
		var p0 := mid + along * half * t0 + Vector3.UP * rise * sqrt(maxf(0.0, 1.0 - t0 * t0))
		var p1 := mid + along * half * t1 + Vector3.UP * rise * sqrt(maxf(0.0, 1.0 - t1 * t1))
		var c := (p0 + p1) * 0.5
		var n := (c - mid).normalized()
		var tone := shade(CUT, 0.8 + 0.35 * rand(i + salt, salt))
		# Radial joints meet on the same ray. Close the underside as well:
		# the player sees the soffit looking up from the foot of each arch.
		var q0 := p0 + (p0 - mid).normalized() * (thick + 0.05)
		var q1 := p1 + (p1 - mid).normalized() * (thick + 0.05)
		var inside := c + n * (thick * 0.5)
		quad(s, p0 - through, p1 - through, p1 + through, p0 + through, shade(tone, 0.68), inside)
		quad(s, q0 - through, q0 + through, q1 + through, q1 - through, tone, inside)
		for sign_z in [-1.0, 1.0]:
			var out: Vector3 = through * sign_z
			if deep < 1.0: # distant bridge undercrofts
				quad(s, p0 + out, q0 + out, q1 + out, p1 + out, tone, inside)
				continue
			var lip := out.normalized() * (0.19 if i * 2 == stones - 1 else 0.065)
			var a := p0.lerp(q0, 0.15) + out + lip
			var d := p1.lerp(q1, 0.15) + out + lip
			quad(s, p0 + out, a, d, p1 + out, shade(tone, 1.25), inside)
			quad(s, a, q0 + out, q1 + out, d, tone, inside)
			if i == 0 or i * 2 == stones - 1:
				s._tri(p0 + out, a, q0 + out, IRON, IRON, IRON, inside)
			if i == stones - 1 or i * 2 == stones - 1:
				s._tri(p1 + out, d, q1 + out, IRON, IRON, IRON, inside)
		if i == 0:
			quad(s, p0 - through, p0 + through, q0 + through, q0 - through, shade(tone, 0.6), inside)
		if i == stones - 1:
			quad(s, p1 - through, p1 + through, q1 + through, q1 - through, shade(tone, 0.6), inside)

# A column hanging down into the dark from under a deck: solid (you can land on nothing but the deck above
# it, but nobody flies through it either), drawn as an eight-sided drum in courses that frays at its foot.
func pier(key: String, top: Vector3, depth: float, wide: float) -> void:
	solid(key, top - Vector3(0, depth * 0.5, 0), Vector3(wide * 1.4, depth, wide * 1.4))
	var s = sc(key)
	var path: Array = []
	var rings := maxi(3, int(depth / 6.0))
	for i in rings + 1:
		var u := float(i) / rings
		var r := wide * (0.98 + 0.08 * sin(u * 9.0 + top.x)) * (1.0 - 0.35 * u * u)
		path.append([top - Vector3(0, depth * u, 0), r, r, shade(STONE, 0.75 + 0.25 * rand(i, top.z))])
	path.append([top - Vector3(0, depth + wide * 1.2, 0), 0.0, 0.0])
	s.tube(path, STONE, 8, 0.03)

# The cult wears the carving's profile. Author in metres facing -Z, then bake straight
# into the statue batch or the existing body and head parts, retaining the eye socket.
static func vestments(body, head, frame: Transform3D, cloth: Color, trim: Color) -> void:
	var shadow := Color(0.006, 0.004, 0.012, cloth.a)
	var ridge := shade(cloth, 1.45)
	# A pointed opening with a turned lip. The first two rings line the hollow,
	# so they face the viewer even on the single-sided stone material.
	var sections := [
		[0.0, 0.0, -0.10, shadow], [0.19, 0.19, -0.24, shadow],
		[0.215, 0.21, -0.29, trim], [0.25, 0.24, -0.26, ridge],
		[0.30, 0.29, 0.025, cloth], [0.20, 0.21, 0.225, cloth],
		[0.0, 0.0, 0.33, shade(cloth, 0.65)]]
	var previous := PackedVector3Array()
	for j in sections.size():
		var row: Array = sections[j]
		var ring := PackedVector3Array()
		for i in 16:
			var a := TAU * i / 16.0
			var crown := maxf(0.0, cos(a))
			var x: float = sin(a) * row[0] * (1.0 - 0.28 * crown)
			var y: float = 2.10 + row[1] * (cos(a) + 0.28 * pow(crown, 8.0))
			ring.append(frame * Vector3(x, y, row[2] - crown * 0.065))
		if j > 0:
			var inside := frame * Vector3(0, 2.1, 0.0 if j >= 3 else 0.65)
			var c: Color = row[3]
			for i in 16:
				var n := (i + 1) % 16
				head._tri(previous[i], previous[n], ring[n], c, c, c, inside)
				head._tri(previous[i], ring[n], ring[i], c, c, c, inside)
		previous = ring

	# Scalloped capelet. Each pleat runs down to a double edge, longer in front.
	previous.clear()
	for row in [[0.18, 0.17, 1.99, cloth], [0.49, 0.31, 1.73, ridge],
			[0.53, 0.35, 1.56, cloth], [0.54, 0.36, 1.52, trim], [0.43, 0.27, 1.50, shadow]]:
		var ring := PackedVector3Array()
		for i in 24:
			var a := TAU * i / 24.0
			var fold := 1.0 if i % 2 == 0 else 0.9
			var drop := 0.18 * pow(maxf(cos(a), 0.0), 4.0) if row[2] < 1.9 else 0.0
			ring.append(frame * Vector3(sin(a) * row[0] * fold, row[2] - drop, -cos(a) * row[1] * fold))
		if not previous.is_empty():
			var inside := frame * Vector3(0, 1.62, 0)
			for i in 24:
				var n := (i + 1) % 24
				var c := shade(row[3], 1.0 if i % 2 == 0 else 0.7)
				body._tri(previous[i], previous[n], ring[n], c, c, c, inside)
				body._tri(previous[i], ring[n], ring[i], c, c, c, inside)
		previous = ring
	var k := frame.basis.x.length()
	body.blob(frame * Vector3(0, 1.54, -0.33), Vector3(0.068, 0.09, 0.068) * k, trim, 0.0, 3, 6)

# A hooded figure in stone, standing on `foot`, facing `facing` (horizontal), `tall` metres high, with a
# real watching eye where the face would be. Solid at the base only (a plinth to walk round).
func hooded(key: String, foot: Vector3, facing: Vector3, tall: float, plinth := true) -> MeshInstance3D:
	var s = sc(key)
	var f := Vector3(facing.x, 0, facing.z).normalized()
	if f == Vector3.ZERO:
		f = Vector3.FORWARD
	var r := f.cross(Vector3.UP).normalized()
	var k := tall / 2.3
	var at := func(x: float, y: float, z: float) -> Vector3: return foot + (r * x + Vector3.UP * y + f * z) * k
	var robe := shade(CUT, 0.62)
	if plinth:
		var base := foot + Vector3(0, 0.3 * k, 0)
		solid(key, base - Vector3(0, 0.0, 0), Vector3(1.4 * k, 0.6 * k, 1.4 * k))
		s.plate(base, Vector3(1.4, 0.6, 1.4) * k, shade(CUT, 0.75), 0.02)
		foot = foot + Vector3(0, 0.6 * k, 0)
		at = func(x: float, y: float, z: float) -> Vector3: return foot + (r * x + Vector3.UP * y + f * z) * k
	s.tube([[at.call(0, 0, 0), 0.6 * k, 0.5 * k], [at.call(0, 0.6, 0), 0.38 * k, 0.32 * k], [at.call(0, 1.35, 0), 0.32 * k, 0.24 * k], [at.call(0, 1.75, 0), 0.36 * k, 0.26 * k], [at.call(0, 1.95, 0), 0.12 * k, 0.12 * k]], robe, 12, 0.04)
	vestments(s, s, Transform3D(Basis(r, Vector3.UP, -f).scaled(Vector3.ONE * k), foot), robe, BONE)
	for side in [-1.0, 1.0]:
		s.tube([[at.call(side * 0.32, 1.68, 0), 0.12 * k, 0.12 * k], [at.call(side * 0.44, 1.15, 0.1), 0.1 * k, 0.1 * k], [at.call(side * 0.1, 1.0, 0.36), 0.05 * k, 0.05 * k]], robe, 6, 0.05)
	var eye := Eyes.mounted(0.34 * k, Color(0.7, 1.0, 0.9))
	root.add_child(eye)
	eye.position = at.call(0, 2.1, 0.24)
	eye.rotation.y = atan2(f.x, f.z)
	level.eyes.append({"node": eye, "open": 1.0, "mounted": true})
	return eye

# ---------------------------------------------------------------- finishing

func finish() -> void:
	if finished:
		return
	finished = true
	for key in chunks:
		var c: Dictionary = chunks[key]
		if c.sc.points.size() > 0:
			var mesh := MeshInstance3D.new()
			mesh.name = key
			mesh.mesh = c.sc.to_mesh()
			mesh.material_override = Stone.masonry()
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mesh)
		if c.body.get_child_count() == 0:
			c.body.queue_free()
