extends RefCounted
# What the city adds to a district that came to it finished: its flat bare roofs get plant, gardens and
# glass, its kerbs trees, lamps and parked cars, its empty lots something to walk round. Nothing is placed
# by hand: rays find the roofs and the room, and the district's own ways on foot and its loot are kept free.
#   tools/metro_bake.gd -- gild_lowline
const Plan := preload("res://metro/plan.gd")
const Life := preload("res://metro/life.gd")
const Kit := preload("res://metro/street_kit.gd")
const STEP := 2.0
const DARK := Color(0.10, 0.10, 0.11)
const PALE := Color(0.55, 0.55, 0.54)
const LEAF := Color(0.16, 0.34, 0.16)
const LOTS := ["ring", "tables", "ring", "kiosk", "ring", "cafe", "sculpture", "ring", "truck", "tubs", "ring", "picnic", "stall", "ring", "flowers", "chess", "ring", "machines", "ring", "busker"]

var k: Kit
var space: PhysicsDirectSpaceState3D
var of := ""
var at := Vector3.ZERO
var crop: Array
var map: Image              # metres to the middle of the nearest road, by the metre from (-250, -210)
var rng := RandomNumberGenerator.new()
var ways: Array = []        # [from, to] on foot
var spots: Array = []       # what must stay free
var taken: Array = []
var ball := SphereShape3D.new()
var probe := PhysicsShapeQueryParameters3D.new()
var count := {}

func setup(kit, world, id: String, facts: Dictionary) -> void:
	k = kit
	space = world
	of = id
	at = facts.at
	crop = Plan.DISTRICTS[id].crop
	rng.seed = hash(id)
	probe.shape = ball
	probe.collision_mask = 1
	var nodes: Dictionary = facts.get("nav_nodes", {})
	for e: Array in facts.get("nav_edges", []):
		if nodes.has(e[0]) and nodes.has(e[1]): ways.append([nodes[e[0]] + at, nodes[e[1]] + at])
	for p in facts.get("spawn_points", []) + facts.get("weapon_spots", []): spots.append(p + at)
	for p: Dictionary in facts.get("pickups", []) + facts.get("vehicle_spawns", []): spots.append(p.pos + at)
	for s: Dictionary in facts.get("stairs", []): spots.append_array([s.entry + at, s.landing + at])
	for key: String in facts.mats:
		var skin = load("res://metro/mat/%s.res" % key)
		if skin is ShaderMaterial and skin.get_shader_parameter("road_map") and skin.get_shader_parameter("has_roads"):
			map = skin.get_shader_parameter("road_map").get_image()
			break

func _did(what: String) -> void: count[what] = int(count.get(what, 0)) + 1

# Metres from the middle of the road, and whether it runs east.
func road(x: float, z: float) -> Vector2:
	var i := int(x - at.x + 250.0)
	var j := int(z - at.z + 210.0)
	if map == null or i < 0 or j < 0 or i >= map.get_width() or j >= map.get_height(): return Vector2(100, 0)
	var c := map.get_pixel(i, j)
	return Vector2(c.r, c.g)

func top(x: float, z: float) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 320, z), Vector3(x, -3, z), 1))

func spare(p: Vector3, r: float) -> bool:
	for t: Array in taken:
		if absf(t[0].y - p.y) < 3.0 and Vector2(p.x - t[0].x, p.z - t[0].z).length() < r + t[1]: return false
	for s: Vector3 in spots:
		if absf(s.y - p.y) < 2.5 and Vector2(p.x - s.x, p.z - s.z).length() < r + 1.8: return false
	for w: Array in ways:
		if minf(w[0].y, w[1].y) > p.y + 2.5 or maxf(w[0].y, w[1].y) < p.y - 1.5: continue
		var near := Geometry3D.get_closest_point_to_segment(p, w[0], w[1])
		if Vector2(p.x - near.x, p.z - near.z).length() < r + 1.3: return false
	return true

# Level, under the open sky, nothing standing in it.
func roomy(p: Vector3, r: float) -> bool:
	if not spare(p, r): return false
	for i in 9:
		var a := TAU * i / 8.0
		var far := r if i < 8 else 0.0
		var hit := top(p.x + cos(a) * far, p.z + sin(a) * far)
		if hit.is_empty() or hit.normal.y < 0.95 or absf(hit.position.y - p.y) > 0.25: return false
	ball.radius = r
	probe.transform.origin = p + Vector3.UP * (r + 0.4)
	return space.intersect_shape(probe, 1).is_empty()

func _here(p: Vector3, yaw := 0.0) -> void: k.frame = Transform3D(Basis(Vector3.UP, yaw), p)

func build() -> void:
	roofs()
	kerbs()
	lots()
	k.at(0, 0, 0)

# ------------------------------------------------------------------ along the kerb

func kerbs() -> void:
	if map == null: return
	var z: float = at.z + crop[2] + 3.0
	while z < at.z + crop[3] - 3.0:
		var x: float = at.x + crop[0] + 3.0
		while x < at.x + crop[1] - 3.0:
			_kerb(x, z)
			x += 1.0
		z += 1.0

func _kerb(x: float, z: float) -> void:
	var d := road(x, z)
	var off := absf(d.x)
	var east := d.y > 0.5
	var u := posmod(int(floor(x if east else z)), 24)
	# Which way the road lies, so that lamps lean over it.
	var to := signf(absf(road(x, z - 1.0).x) - absf(road(x, z + 1.0).x)) if east else signf(absf(road(x - 1.0, z).x) - absf(road(x + 1.0, z).x))
	if to == 0.0: return
	var yaw := (0.0 if to > 0 else PI) if east else (PI / 2 if to > 0 else -PI / 2)
	var p := Vector3(x, 0.0, z)
	if off >= 9.0 and off < 10.0:
		if u in [0, 8, 16]:
			if not roomy(p, 0.9): return
			taken.append([p, 1.4])
			_here(p, yaw)
			if u == 0:
				k.lamp(Vector3.ZERO, 1.8, 0.0, rng.randf() < 0.5, 6.6)
				_did("lamp")
			else:
				k.box("concrete", Vector3(0, 0.03, 0), Vector3(1.7, 0.08, 1.7), Color(0.40, 0.38, 0.36), false)
				k.box("paint", Vector3(0, 0.05, 0), Vector3(1.4, 0.08, 1.4), Color(0.14, 0.10, 0.07), false)
				k.tree(Vector3.ZERO, rng.randf_range(1.05, 1.5), LEAF.lerp(Color(0.42, 0.34, 0.12), rng.randf() * 0.4))
				_did("tree")
		elif u in [4, 12, 20] and rng.randf() < 0.55:
			if not roomy(p, 1.0): return
			taken.append([p, 1.5])
			_here(p, yaw)
			Life._make(k, Life.KERB[rng.randi() % 9])
			_did("kerb")
	elif off >= 5.9 and off < 6.9 and u in [2, 8, 14, 20] and rng.randf() < 0.5:
		# Only where the road runs straight on for a good way each side.
		var along := Vector3(1, 0, 0) if east else Vector3(0, 0, 1)
		for q in [-16.0, 16.0]:
			var e := road(x + along.x * q, z + along.z * q)
			if absf(absf(e.x) - off) > 1.1 or (e.y > 0.5) != east: return
		for q in [-2.0, 2.0]: if not roomy(p + along * q, 0.95): return
		taken.append([p, 3.0])
		_here(p, PI / 2 if east else 0.0)
		k.car(Vector3(0, 0.02, 0), 0.0 if to > 0 else PI)
		_did("car")

# ------------------------------------------------------------------ the empty lots

func lots() -> void:
	var n := 0
	var z: float = at.z + crop[2] + 7.0
	while z < at.z + crop[3] - 7.0:
		var x: float = at.x + crop[0] + 7.0
		while x < at.x + crop[1] - 7.0:
			var p := Vector3(x + rng.randf_range(-2.5, 2.5), 0.0, z + rng.randf_range(-2.5, 2.5))
			x += 10.0
			if absf(road(p.x, p.z).x) < 12.5: continue
			if rng.randf() < 0.75 and roomy(p, 3.0):
				var kind: String = LOTS[n % LOTS.size()]
				n += 1
				taken.append([p, 3.4])
				_here(p + Vector3.UP * 0.02, snappedf(rng.randf() * TAU, PI / 2))
				Life._make(k, kind)
				_did(kind)
			elif roomy(p, 1.2):
				taken.append([p, 2.4])
				_here(p + Vector3.UP * 0.02, snappedf(rng.randf() * TAU, PI / 2))
				match rng.randi() % 4:
					0: k.tree(Vector3.ZERO, rng.randf_range(0.9, 1.3), LEAF)
					1: k.crates(Vector3.ZERO, 3 + rng.randi() % 4)
					2: Life.tubs(k)
					3: k.planter(-1.1, 1.1, -0.5, 0.5)
				_did("small")
		z += 10.0

# ------------------------------------------------------------------ the roofs

func roofs() -> void:
	var nx := int((crop[1] - crop[0]) / STEP)
	var nz := int((crop[3] - crop[2]) / STEP)
	var y := PackedFloat32Array()
	y.resize(nx * nz)
	for j in nz:
		for i in nx:
			var hit := top(at.x + crop[0] + (i + 0.5) * STEP, at.z + crop[2] + (j + 0.5) * STEP)
			y[j * nx + i] = hit.position.y if not hit.is_empty() and hit.normal.y > 0.97 and hit.position.y > 5.0 else -1.0
	for j in nz:
		for i in nx:
			var high := y[j * nx + i]
			if high < 0.0: continue
			# The widest level rectangle that starts here.
			var wide := nx - i
			var best := Vector2i.ZERO
			for dj in nz - j:
				var w := 0
				while w < wide and absf(y[(j + dj) * nx + i + w] - high) < 0.12: w += 1
				wide = w
				if wide < 3: break
				if wide * (dj + 1) > best.x * best.y: best = Vector2i(wide, dj + 1)
			if best.x < 3 or best.y < 3: continue
			for dj in best.y:
				for di in best.x: y[(j + dj) * nx + i + di] = -1.0
			var x0: float = at.x + crop[0] + i * STEP + 0.5
			var z0: float = at.z + crop[2] + j * STEP + 0.5
			_roof(Rect2(x0, z0, best.x * STEP - 1.0, best.y * STEP - 1.0), high)

func _roof(r: Rect2, y: float) -> void:
	_did("roof")
	# A felt of its own, in bays, a shade off its neighbours.
	var felt: Color = [Color(0.30, 0.30, 0.31), Color(0.36, 0.33, 0.30), Color(0.26, 0.29, 0.30), Color(0.40, 0.39, 0.37)][rng.randi() % 4]
	k.at(0, 0, 0)
	k.box("concrete", Vector3(r.get_center().x, y + 0.02, r.get_center().y), Vector3(r.size.x, 0.04, r.size.y), felt, false)
	var u := r.position.x + 4.0
	while u < r.end.x - 1.0:
		k.box("paint", Vector3(u, y + 0.045, r.get_center().y), Vector3(0.10, 0.012, r.size.y), felt * 0.7, false)
		u += 4.0
	if minf(r.size.x, r.size.y) < 6.5:
		_fit(r, y, 2.4, ["vents", "unit", "planter"], 4.5)
		return
	if r.get_area() < 420.0:
		_fit(r, y, 2.6, ["house", "unit", "tank", "panels", "vents", "unit", "garden", "dish"], 6.0)
		return
	# One place to land on a roof in three, never two together.
	if rng.randf() < 0.34: _fit(r, y, 4.7, ["pad"], INF)
	_fit(r, y, 4.6, ["light", "bar", "plant", "light", "light", "plant"], 10.0)
	_fit(r, y, 2.6, ["garden", "unit", "panels", "vents", "house", "panels", "garden", "tank", "unit", "dish"], 5.6)

func _fit(r: Rect2, y: float, room: float, kinds: Array, every: float) -> void:
	var nx := maxi(1, int(r.size.x / every))
	var nz := maxi(1, int(r.size.y / every))
	var n := rng.randi() % kinds.size() if every < 10.0 else 0
	for j in nz:
		for i in nx:
			var p := Vector3(r.position.x + (i + 0.5) * r.size.x / nx, y, r.position.y + (j + 0.5) * r.size.y / nz)
			if not roomy(p, minf(room, minf(r.size.x, r.size.y) * 0.5 - 0.6)): continue
			taken.append([p, room])
			_here(p, [0.0, PI / 2, PI, -PI / 2][rng.randi() % 4])
			_thing(kinds[n % kinds.size()])
			n += 1

func _thing(kind: String) -> void:
	_did("roof " + kind)
	match kind:
		"unit":
			k.box("paint", Vector3(0, 0.95, 0), Vector3(3.2, 1.5, 1.9), PALE)
			for q in [-0.8, 0.8]:
				k.drum("paint", Vector3(q, 1.7, 0), 0.66, 0.66, 0.16, DARK, false, 14)
				k.box("metal", Vector3(q, 0.95, 0.96), Vector3(1.3, 1.1, 0.03), DARK, false)
			for q in [-1.3, 1.3]: k.box("metal", Vector3(q, 0.1, 0), Vector3(0.14, 0.2, 2.0), DARK, false)
			k.tube("metal", Vector3(1.6, 0.6, 0), Vector3(2.3, 0.6, 0), 0.2, PALE * 0.8, false, 7)
			k.tube("metal", Vector3(2.3, 0.6, 0), Vector3(2.3, 0.0, 0), 0.2, PALE * 0.8, false, 7)
		"vents":
			for i in 3:
				var h := 0.8 + 0.35 * i
				k.drum("metal", Vector3(-1.1 + i * 1.1, 0, 0), 0.2, 0.2, h, Color(0.45, 0.46, 0.47), true, 9)
				k.drum("metal", Vector3(-1.1 + i * 1.1, h, 0), 0.34, 0.2, 0.26, Color(0.36, 0.37, 0.38), false, 9)
		"house":
			k.box("concrete", Vector3(0, 1.4, 0), Vector3(3.4, 2.8, 2.9), PALE * 0.72)
			k.box("concrete", Vector3(0, 2.88, 0), Vector3(3.8, 0.16, 3.3), PALE * 0.55, false)
			k.box("paint", Vector3(-0.5, 1.05, 1.47), Vector3(1.0, 2.1, 0.06), Color(0.20, 0.27, 0.30), false)
			k.lit(Vector3(-0.5, 2.4, 1.52), Vector3(0.4, 0.14, 0.1), Color(1.0, 0.78, 0.46), 0.8)
			k.box("metal", Vector3(1.1, 1.5, 1.47), Vector3(0.8, 0.8, 0.05), DARK, false)
		"tank": k.water_tank(Vector3.ZERO, 1.5)
		"dish":
			k.tube("metal", Vector3.ZERO, Vector3(0, 7.0, 0), 0.07, DARK, true, 6)
			for i in 4: k.box("metal", Vector3(0, 4.4 + i * 0.7, 0), Vector3(1.8 - i * 0.3, 0.04, 0.04), DARK, false)
			for q in [-1.2, 1.2]: k.drum("paint", Vector3(q, 0.9, 0.4), 0.1, 0.7, 0.32, Color(0.78, 0.78, 0.76), true, 14)
			k.lit(Vector3(0, 7.1, 0), Vector3(0.16, 0.2, 0.16), Color(1.0, 0.12, 0.08), 1.0)
		"panels":
			for j in 2:
				for i in 3:
					var c := Vector3(-1.35 + i * 1.35, 0.55, -0.9 + j * 1.8)
					k.box("glass", c, Vector3(1.25, 0.06, 1.35), Color(0.05, 0.08, 0.17), false, Vector3(0.42, 0, 0))
					k.box("metal", c - Vector3(0, 0.05, 0), Vector3(1.30, 0.04, 1.40), Color(0.5, 0.5, 0.52), false, Vector3(0.42, 0, 0))
				k.box("metal", Vector3(0, 0.25, -0.9 + j * 1.8), Vector3(3.8, 0.5, 0.08), DARK)
		"planter": k.planter(-1.3, 1.3, -0.5, 0.5)
		"garden":
			k.box("paint", Vector3(0, 0.07, 0), Vector3(4.6, 0.06, 4.0), Kit.WOOD, false)
			k.planter(-2.2, 2.2, -1.9, -1.2, 0.06)
			k.planter(-2.2, -1.5, -1.0, 1.8, 0.06)
			k.tree(Vector3(1.4, 0.1, -0.9), 0.8, LEAF)
			k.seat(Vector3(0.3, 0.1, 0.6), PI, 1)
		"light":      # a lantern in the roof, lit from the room below
			k.box("concrete", Vector3(0, 0.25, 0), Vector3(6.4, 0.5, 4.4), PALE * 0.6)
			for side in [-1.0, 1.0]:
				k.box("glass", Vector3(0, 0.98, side * 1.05), Vector3(6.1, 0.07, 2.3), Color(0.30, 0.42, 0.50), true, Vector3(side * 0.42, 0, 0))
				for i in 6: k.box("metal", Vector3(-2.75 + i * 1.1, 1.02, side * 1.05), Vector3(0.08, 0.08, 2.35), DARK, false, Vector3(side * 0.42, 0, 0))
			k.lit(Vector3(0, 0.56, 0), Vector3(5.6, 0.04, 3.6), Color(1.0, 0.74, 0.44), 0.5)
			k.box("metal", Vector3(0, 1.5, 0), Vector3(6.3, 0.12, 0.2), DARK, false)
		"bar":
			k.box("paint", Vector3(0, 0.07, 0), Vector3(8.4, 0.06, 6.4), Kit.WOOD * 0.9, false)
			k.box("paint", Vector3(0, 0.62, -2.4), Vector3(4.6, 1.1, 0.7), Color(0.16, 0.13, 0.12))
			k.box("paint", Vector3(0, 1.2, -2.35), Vector3(4.9, 0.08, 0.95), Color(0.46, 0.32, 0.20), false)
			for i in 6: k.drum("paint", Vector3(-2.0 + i * 0.8, 1.24, -2.4), 0.05, 0.03, 0.32, [Color(0.1, 0.3, 0.14), Color(0.5, 0.3, 0.08), Color(0.55, 0.6, 0.62)][i % 3], false, 7)
			for c in [Vector3(-2.6, 0.1, 1.2), Vector3(0.2, 0.1, 1.8), Vector3(2.8, 0.1, 1.0)]:
				k.drum("metal", c, 0.05, 0.05, 0.72, DARK, true, 6)
				k.drum("paint", c + Vector3.UP * 0.72, 0.5, 0.5, 0.05, Color(0.62, 0.60, 0.56), false, 14)
				k.person("idle", c + Vector3(0.85, 0, 0.1), -PI / 2)
			for x in [-4.0, 4.0]:
				for z in [-3.0, 3.0]: k.tube("metal", Vector3(x, 0, z), Vector3(x, 3.0, z), 0.05, DARK, true, 6)
			for z in [-3.0, 3.0]:
				for i in 12: k.lit(Vector3(-3.7 + i * 0.67, 2.9 - 0.32 * sin(PI * (i + 0.5) / 12.0), z), Vector3(0.09, 0.12, 0.09), Color(1.0, 0.76, 0.42), 1.1)
		"pad":
			k.drum("concrete", Vector3.ZERO, 4.5, 4.5, 0.14, Color(0.25, 0.26, 0.27), false, 32)
			for i in 32:
				var a := TAU * i / 32.0
				k.box("paint", Vector3(cos(a) * 3.8, 0.15, sin(a) * 3.8), Vector3(0.18, 0.02, 0.77), Color(0.80, 0.79, 0.74), false, Vector3(0, -a, 0))
				if i % 4 == 0: k.lit(Vector3(cos(a) * 4.35, 0.2, sin(a) * 4.35), Vector3(0.18, 0.12, 0.18), Color(0.3, 1.0, 0.5), 0.9)
			for q in [-0.9, 0.9]: k.box("paint", Vector3(q, 0.15, 0), Vector3(0.4, 0.02, 2.8), Color(0.80, 0.79, 0.74), false)
			k.box("paint", Vector3(0, 0.15, 0), Vector3(1.8, 0.02, 0.4), Color(0.80, 0.79, 0.74), false)
		"plant":
			for q in [-2.4, 0.0, 2.4]:
				k.box("paint", Vector3(q, 1.3, 0), Vector3(2.1, 2.4, 3.2), PALE * 0.9)
				k.drum("paint", Vector3(q, 2.5, 0), 0.85, 0.85, 0.35, DARK, false, 16)
				for i in 5: k.box("metal", Vector3(q, 0.5 + i * 0.4, 1.62), Vector3(1.8, 0.24, 0.05), DARK, false, Vector3(0.4, 0, 0))
			for z in [-2.3, 2.3]: k.tube("metal", Vector3(-3.8, 0.45, z), Vector3(3.8, 0.45, z), 0.24, Color(0.48, 0.49, 0.50), false, 8)
