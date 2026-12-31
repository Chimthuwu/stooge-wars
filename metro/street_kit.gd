extends "res://vault/city_kit.gd"
# The city kit, keeping a note of every wall it raises and every solid thing it sets down, so that
# metro/life.gd can hang things on the walls that are bare and set things down where there is room.
var walls: Array = []      # [foot in the middle, outward, length, height, style]
var near := {}             # 8 m squares -> boxes of what stands there
var fronts: Array = []     # the same, for the sides that face a street
var shops: Array = []      # [its frame, on the pavement in the middle of the shopfront, facing out; how wide]
var indoors := false
var doors := PackedVector3Array()      # where people step in off the street

func setup(site, models, people) -> void:
	super(site, models, people)
	var water := ShaderMaterial.new()
	water.shader = load("res://vault/city_water.gdshader")
	mats.water = water

# What is asked for as a box of leaves grows as leaves: a hedge or a shrub up out of its foot, a flower
# or a trailing plant as a small clump.
func box(mat: String, centre: Vector3, size: Vector3, col: Color, solid := true, turn := Vector3.ZERO) -> void:
	if mat != "leaf":
		super(mat, centre, size, col, solid, turn)
		return
	var long := maxf(size.x, maxf(size.y, size.z))
	var at_ := frame * centre
	var sheet := _sheet("leaves", at_)
	if long < 0.4: Leaves.clump(sheet, at_, long * 0.85, col, at_ + Vector3.DOWN * long * 0.3, long * 1.3, 6)
	elif size.y < 0.4 or minf(size.x, size.z) < 0.3:
		var along: Vector3 = [frame.basis.x * size.x, frame.basis.y * size.y, frame.basis.z * size.z][[size.x, size.y, size.z].find(long)]
		var n := maxi(1, roundi(long / 0.45))
		for i in n: Leaves.clump(sheet, at_ + along * ((i + 0.5) / n - 0.5), 0.34, col, at_, long * 0.7, 9)
	else: Leaves.clump(sheet, at_ + Vector3.DOWN * size.y * 0.5, size.y * 1.05, col, at_, long, 20, true)
	if solid: _solid_box(centre, size, turn)

func front(a: Vector3, b: Vector3, high: float, style: int, col: Color, tone_ := -1.0, floors := 0) -> void:
	super(a, b, high, style, col, tone_, floors)
	var own := (b - a).normalized().cross(Vector3.UP)
	if indoors or (frame * a).y > 7.0: return
	var from := frame * a
	var to := frame * b
	(fronts if own.z > 0.9 else walls).append([(from + to) * 0.5, (to - from).normalized().cross(Vector3.UP), from.distance_to(to), high, style])

func shop(x0: float, x1: float, z: float, name: String, col: Color, y := 0.0, clutter := true) -> void:
	super(x0, x1, z, name, col, y, clutter)
	if not indoors: shops.append([frame * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, y, z)), x1 - x0])

func hall(x0: float, x1: float, z0: float, z1: float, h: float, gaps: Array, outer: int, col: Color, inner: int, inside: Color, roof := Color(0.32, 0.31, 0.33)) -> void:
	indoors = true
	super(x0, x1, z0, z1, h, gaps, outer, col, inner, inside, roof)
	indoors = false

func _collide(shape: Shape3D, xf: Transform3D) -> void:
	super(shape, xf)
	var box := AABB()
	if shape is BoxShape3D: box = xf * AABB(shape.size * -0.5, shape.size)
	elif shape is CylinderShape3D: box = xf * AABB(Vector3(-shape.radius, -shape.height * 0.5, -shape.radius), Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0))
	elif shape is ConvexPolygonShape3D:
		box = AABB(xf * shape.points[0], Vector3.ZERO)
		for p: Vector3 in shape.points: box = box.expand(xf * p)
	else: return
	note(box)

func note(box: AABB) -> void:
	if box.end.y < 0.3 or box.position.y > 2.4: return
	for i in range(floori(box.position.x / 8.0), floori(box.end.x / 8.0) + 1):
		for j in range(floori(box.position.z / 8.0), floori(box.end.z / 8.0) + 1):
			var key := Vector2i(i, j)
			if not near.has(key): near[key] = []
			near[key].append(box)

# Whether nothing solid stands within r of a place on the ground.
func clear(p: Vector3, r: float) -> bool:
	for i in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
		for j in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
			for box: AABB in near.get(Vector2i(i, j), []):
				var dx := maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0)
				var dz := maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0)
				if dx * dx + dz * dz < r * r: return false
	return true

# Kept free without anything standing there: a way walked, a place someone starts.
func keep(p: Vector3, r: float) -> void: note(AABB(p + Vector3(-r, 0, -r), Vector3(r * 2.0, 1.0, r * 2.0)))
