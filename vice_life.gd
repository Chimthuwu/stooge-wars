extends RefCounted
# What makes VICE DISTRICT a district: the station and its train, two highways with traffic, clubs
# with dancers, shops, blocks, street clutter, a skyline, and people who are only there to be there.
# The train has moving collision. Pedestrians use the shared civilian hit layer.
# Solid things are only placed where no road, footpath, spawn or pickup runs. Everything is seeded.

const Props := preload("res://destruction/props.gd")
const Architecture := preload("res://vice_architecture.gd")
const Builder := preload("res://arena_builder.gd")
const Fighter := preload("res://fighter.gd")
const Sewer := preload("res://vice_sewer.gd")
const Metro := preload("res://vice_subway.gd")
const Civilians := preload("res://civilians.gd")
const Venues := preload("res://vice_venues.gd")
const BuildClock := preload("res://build_clock.gd")

const PINK := Color(1.0, 0.12, 0.62)
const CYAN := Color(0.1, 0.85, 1.0)
const AMBER := Color(1.0, 0.62, 0.15)
const VIOLET := Color(0.62, 0.25, 1.0)
const LIME := Color(0.5, 1.0, 0.25)
const RED := Color(1.0, 0.16, 0.2)
const NEONS: Array[Color] = [PINK, CYAN, AMBER, VIOLET, LIME, RED]

const SHOPS := ["NOODLE 24H", "PAWN + LOAN", "NIGHT CLINIC", "404 RECORDS", "VHS REPAIR", "LAST TRAIN",
	"NEKO-NET SURPLUS", "ZERO SLEEP", "BAIL BONDS", "RAMEN", "NEURO DINER", "GUN LAUNDRY", "KARAOKE", "LIQUOR",
	"ARCADE", "TATTOO", "PHARMA", "DUMPLINGS"]
const CLUBS := ["THE VELVET EYE", "NEON KITTEN", "ELECTRIC EDEN", "CLUB VICE"]
const ADS := ["DRINK VOID COLA", "SLEEP LESS. EARN MORE.", "YOU ARE BEING WATCHED", "NEW EYES, LOW RATES",
	"SOMA: HAPPINESS IS A SUBSCRIPTION", "ORBIT: YOUR DEBT. OUR FUTURE."]

# ---------------------------------------------------------------- where things may stand

class Plan:
	var blocked: Array[Rect2] = []
	var roads: Array = []
	var paths: Array = []
	var points: Array[Vector2] = []

	func clear_for(r: Rect2) -> bool:
		if absf(r.position.x) > 242.0 or absf(r.end.x) > 242.0 or r.position.y < -203.0 or r.end.y > 203.0:
			return false
		for b in blocked:
			if b.intersects(r):
				return false
		for p in points:
			if r.grow(3.5).has_point(p):
				return false
		for seg in roads:
			if _crosses(r.grow(10.0), seg[0], seg[1]):
				return false
		for seg in paths:
			if _crosses(r.grow(2.2), seg[0], seg[1]):
				return false
		return true

	static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
		if r.has_point(a) or r.has_point(b):
			return true
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
				return true
		return false

static func _plan(s, street_rows := false) -> Plan:
	var plan := Plan.new()
	var stack: Array = [[s.root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		for child in item[0].get_children():
			var xf: Transform3D = item[1]
			if child is Node3D:
				xf = xf * child.transform
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				var box := xf * AABB(-size * 0.5, size)
				if box.end.y > 0.3 and box.position.y < 6.0:
					plan.blocked.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.0))
			stack.append([child, xf])
	# The casino and the nightclub, with their outside stairs: nothing gets built inside them.
	plan.blocked.append(Rect2(-121, -82, 113, 68))
	plan.blocked.append(Rect2(18, 17, 104, 62))
	if street_rows:
		# Follow both elbows and the stair branch, including their landings.
		plan.blocked.append_array([Rect2(-8,-52,14,89), Rect2(2,12,34,26), Rect2(5,19,11,30)])
	else:
		plan.blocked.append(Rect2(-8, -52, 44, 89))   # the skywalk
	for hole: Rect2 in Sewer.HOLES + Metro.ENTRANCES:
		plan.blocked.append(hole.grow(3.0))
	# The bypass cutting and the two motor pools.
	if street_rows:
		# Only the unbroken deck over the tunnel can support a frontage.
		# Both ramp mouths, both stair cuts and their approaches stay open.
		for opening: Rect2 in Sewer.OPEN_DECK:
			plan.blocked.append(opening.grow(4))
		plan.blocked.append(Rect2(-34,74,68,26))
	else:
		plan.blocked.append(Rect2(-154,74,308,26))
	plan.blocked.append(Rect2(-174, 96, 46, 38))
	plan.blocked.append(Rect2(128, -134, 46, 38))
	for e in s.vedges:
		var a: Vector3 = s.vnodes[e[0]]
		var b: Vector3 = s.vnodes[e[1]]
		if a.y > -2.0 and b.y > -2.0:
			plan.roads.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
	for e in s.edges:
		var a: Vector3 = s.nav[e[0]]
		var b: Vector3 = s.nav[e[1]]
		if minf(a.y, b.y) < 3.0 and maxf(a.y, b.y) > -2.0:
			plan.paths.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
	for p in s.spawns + s.spots:
		plan.points.append(Vector2(p.x, p.z))
	for v in s.vspawns:
		plan.points.append(Vector2(v.pos.x, v.pos.z))
	return plan

# ---------------------------------------------------------------- small makers

static func _glow(s, color: Color, energy: float = 1.8) -> StandardMaterial3D:
	return s.m(color, 0.0, 0.4, energy)

static func _text(s, text: String, at: Vector3, yaw: float, color: Color, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 18
	label.modulate = color.lerp(Color.WHITE, 0.3)
	label.outline_modulate = Color(color.r * 0.35, color.g * 0.35, color.b * 0.35, 1.0)
	label.double_sided = false
	label.position = at
	label.rotation.y = yaw
	s.root.add_child(label)
	return label

# A frame where +z is the front of the thing and x runs along it.
static func _at(centre: Vector2, facing: Vector2, x: float, z: float) -> Vector2:
	var side := Vector2(facing.y, -facing.x)
	return centre + side * x + facing * z

static func _part(s, centre: Vector2, facing: Vector2, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, solid := true) -> void:
	var a := _at(centre, facing, x0, z0)
	var b := _at(centre, facing, x1, z1)
	if solid:
		s.box(a.x, b.x, a.y, b.y, y0, y1, mat)
	else:
		s.trim(a.x, b.x, a.y, b.y, y0, y1, mat)

static func _foot(centre: Vector2, facing: Vector2, width: float, depth: float) -> Rect2:
	var size := Vector2(width, depth) if absf(facing.y) > 0.5 else Vector2(depth, width)
	return Rect2(centre - size * 0.5, size)

static func _yaw(facing: Vector2) -> float:
	return atan2(facing.x, facing.y)

# Towards the nearest road, along one axis.
static func _to_road(plan: Plan, at: Vector2) -> Vector2:
	var best := Vector2(0, 1)
	var best_d := INF
	for seg in plan.roads:
		var near := Geometry2D.get_closest_point_to_segment(at, seg[0], seg[1])
		var d := near.distance_to(at)
		if d < best_d:
			best_d = d
			var to := near - at
			best = Vector2(signf(to.x), 0) if absf(to.x) > absf(to.y) else Vector2(0, signf(to.y))
	return best

# ---------------------------------------------------------------- people

static func _look(rng: RandomNumberGenerator, female: bool, dancer: bool) -> Array:
	var look := Fighter.default_look()
	# Men wear the long coat, or the light scout rig: the other bodies are battle armour.
	look[0] = rng.randi_range(5, 9) if female else [3, 3, 3, 2][rng.randi_range(0, 3)]
	look[1] = 13 if female else [0, 1, 2, 7][rng.randi_range(0, 3)]
	look[2] = 1
	look[3] = rng.randi_range(0, 15)
	look[4] = rng.randi_range(0, 15)
	look[5] = rng.randi_range(0, 5)
	look[6] = 2
	look[32] = 0
	if female:
		look[8] = rng.randi_range(1, 7)
		look[9] = rng.randi_range(0, 15)
		look[14] = 6 if dancer else rng.randi_range(0, 2)
		# Clubwear and street clothes only.
		look[16] = [4, 7, 13, 3][rng.randi_range(0, 3)]
		look[17] = [3, 6, 12, 9][rng.randi_range(0, 3)]
		look[18] = [1, 2, 3, 4][rng.randi_range(0, 3)]
		look[22] = rng.randi_range(0, 11)
	return look

# ---------------------------------------------------------------- the moving parts

class Life extends Node3D:
	var crowd: Node3D
	var cars: Array = []
	var train: Node3D
	var leaves: Array[MeshInstance3D] = []
	var door_fraction := -1.0
	var departures: Label3D
	var departure_message := ""
	var shops: Array = []
	var drones: Array = []
	var beams: Array = []
	var pulses: Array = []
	var t := 0.0
	var prior_culling := false

	func _enter_tree() -> void:
		prior_culling = get_viewport().use_occlusion_culling
		get_viewport().use_occlusion_culling = true

	func _exit_tree() -> void:
		get_viewport().use_occlusion_culling = prior_culling

	func _physics_process(delta: float) -> void:
		t += delta
		for c in cars:
			var car: Node3D = c.node
			car.position.x = fposmod(c.start + c.speed * t + 270.0, 540.0) - 270.0
		if train:
			# A 40 second round: in, wait at the platform, out.
			var u := fposmod(t, 40.0)
			var x := 0.0
			if u < 10.0:
				x = -520.0 * pow(1.0 - u / 10.0, 2.0)
			elif u > 20.0:
				x = 520.0 * pow((u - 20.0) / 10.0, 2.0)
			var opening := smoothstep(10.3, 11.2, u) * (1.0 - smoothstep(18.5, 19.5, u))
			if opening != door_fraction:
				door_fraction = opening
				for leaf in leaves:
					leaf.position.x = leaf.get_meta("closed") + leaf.get_meta("slide") * opening
			var text := "02  /  EAST LOOP    "
			if u >= 10.0 and u <= 20.0:
				text += "DEPARTS IN %02d" % ceili(20.0 - u)
			else:
				text += "ARRIVES IN %02d" % ceili(fposmod(10.0 - u, 40.0))
			if is_instance_valid(departures) and text != departure_message:
				departure_message = text
				departures.text = text
			# Out of sight means out of the way too.
			train.position = Vector3(x, 0.0 if u < 30.0 else -200.0, 0)

	func _process(delta: float) -> void:
		var camera := get_viewport().get_camera_3d()
		var eye := camera.global_position if camera else Vector3.ZERO
		for d in drones:
			var a: float = t * d.speed + d.phase
			d.node.position = d.centre + Vector3(cos(a) * d.radius, sin(a * 3.0) * 1.5, sin(a) * d.radius)
			d.node.rotation.y = -a
		for b in beams:
			b.node.rotation = Vector3(sin(t * 0.23 + b.phase) * 0.5, 0, cos(t * 0.17 + b.phase) * 0.5)
		for p in pulses:
			# Nightlife light breathes with the beat the marquees imply.
			p.node.light_energy = p.base * (0.55 + 0.45 * sin(t * p.speed + p.phase))
# ---------------------------------------------------------------- the pieces

static func _club(s, life: Life, rng: RandomNumberGenerator, centre: Vector2, facing: Vector2, name: String, color: Color) -> void:
	var wall: StandardMaterial3D = s.m(Color(0.09, 0.05, 0.11), 0.2, 0.7)
	var neon := _glow(s, color, 2.2)
	_part(s, centre, facing, -10, 10, -7, -6.4, 0, 7, wall)
	for side in [-1.0, 1.0]:
		_part(s, centre, facing, side * 10.0, side * 9.4, -6.4, 7, 0, 7, wall)
		_part(s, centre, facing, side * 9.4, side * 9.2, 6.8, 7.1, 0.2, 6, neon, false)
	_part(s, centre, facing, -10, 10, -7, 7, 7, 7.4, wall)
	_part(s, centre, facing, -8, 8, -6.4, -1.0, 0, 0.7, s.m(Color(0.2, 0.06, 0.18), 0.3, 0.4))
	_part(s, centre, facing, -8, 8, -1.05, -0.95, 0.55, 0.68, neon, false)
	_part(s, centre, facing, -9.2, 9.2, -6.38, -6.3, 4.4, 4.55, neon, false)
	_marquee_club(s, centre, facing, name, color)
	var floors: Array = s.root.get_meta("vice_dance_floors",[])
	floors.append([centre,facing])
	s.root.set_meta("vice_dance_floors",floors)
	var stage_lamp := OmniLight3D.new()
	stage_lamp.position = Vector3(centre.x, 4.6, centre.y)
	stage_lamp.light_color = color.lightened(0.15)
	stage_lamp.light_energy = 0.69
	stage_lamp.omni_range = 10.8
	stage_lamp.shadow_enabled = false
	s.root.add_child(stage_lamp)
	# A bar down one side, tables and stools, and colour washing the stage.
	var bar: StandardMaterial3D = s.m(Color(0.14, 0.07, 0.1), 0.5, 0.3)
	_part(s, centre, facing, -9.4, -8.0, -0.2, 5.0, 0, 1.15, bar)
	_part(s, centre, facing, -8.02, -7.96, -0.2, 5.0, 0.95, 1.05, neon, false)
	for i in 8:
		var by := 0.2 + i * 0.6
		_part(s, centre, facing, -9.38, -9.2, by, by + 0.16, 1.6, 2.1, _glow(s, NEONS[i % NEONS.size()], 1.2), false)
	for z in [0.8, 2.0, 3.2, 4.4]:
		_part(s, centre, facing, -7.2, -6.6, z - 0.3, z + 0.3, 0.0, 0.55, bar, false)
		var seat := _at(centre, facing, -6.9, z)
		life.crowd.sit(_look(rng, rng.randf() < 0.5, false), Vector3(seat.x, 0.55, seat.y), _yaw(facing) + PI * 0.5, true, 0.55, 0.3)
	for table in [Vector2(6.5, 1.0), Vector2(6.5, 4.8), Vector2(2.6, 5.0)]:
		_part(s, centre, facing, table.x - 0.7, table.x + 0.7, table.y - 0.7, table.y + 0.7, 0.9, 1.0, bar, false)
		_part(s, centre, facing, table.x - 0.1, table.x + 0.1, table.y - 0.1, table.y + 0.1, 0, 0.9, bar, false)
		_part(s, centre, facing, table.x - 0.12, table.x + 0.12, table.y - 0.12, table.y + 0.12, 1.0, 1.25, _glow(s, AMBER, 1.5), false)
	for x in [-5.0, 0.0, 5.0]:
		_part(s, centre, facing, x - 0.9, x + 0.9, -4.5, -2.7, 0.7, 0.72, _glow(s, NEONS[int(x + 5.0) / 5], 0.9), false)
		_part(s, centre, facing, x - 0.25, x + 0.25, -3.85, -3.35, 6.6, 7.0, neon, false)
	for x in [-5.0, 0.0, 5.0]:
		var p := _at(centre, facing, x, -3.6)
		life.crowd.add("dance", _look(rng, true, true), Vector3(p.x, 0.7, p.y), _yaw(facing) + PI)
	# A doorman and two regulars.
	for spot in [Vector2(-8.0, 5.5), Vector2(-3.0, 2.0), Vector2(3.5, 2.6)]:
		var p := _at(centre, facing, spot.x, spot.y)
		var yaw := _yaw(facing) + (PI if spot.x < -6.0 else 0.0)
		life.crowd.add("idle", _look(rng, rng.randf() < 0.3, false), Vector3(p.x, 0, p.y), yaw)

static func _shop(s, rng: RandomNumberGenerator, centre: Vector2, facing: Vector2) -> void:
	var color: Color = NEONS[rng.randi() % NEONS.size()]
	var height := rng.randf_range(10.0, 24.0)
	var wall: StandardMaterial3D = s.m([Color(0.12, 0.11, 0.15), Color(0.16, 0.12, 0.14), Color(0.09, 0.12, 0.16)][rng.randi() % 3], 0.2, 0.7)
	if s.root.has_meta("key"):
		var size=_foot(centre,facing,14,10).size
		s.root.setup(s.root.get_meta("key"),Vector3(centre.x,height*.5,centre.y),Vector3(size.x,height,size.y),true)
		_part(s,centre,facing,-7,7,-5,5,0,height,wall,false)
	else:
		_part(s, centre, facing, -7, 7, -5, 5, 0, height, wall)
	# Lit window, door, awning and sign.
	# The glass shows a lit back wall, dimmer toward the floor, with the stock in front of it.
	var tone := color.lerp(Color(0.62, 0.5, 0.42), 0.55)
	for band in 4:
		_part(s, centre, facing, -5.8, 1.8, 5.0, 5.04 + band * 0.005, 0.8 + band * 0.6, 1.4 + band * 0.6, _glow(s, tone.darkened(0.72 - band * 0.13), 0.32), false)
	_part(s, centre, facing, -5.6, 1.6, 5.04, 5.12, 2.86, 2.93, _glow(s, color.lightened(0.4), 1.2), false)
	for item in 9:
		var gx := -5.55 + item * 0.8 + 0.1 * (item % 3)
		var tall := 0.34 + 0.1 * float((item * 5) % 4)
		_part(s, centre, facing, gx, gx + 0.3 + 0.08 * (item % 2), 5.1, 5.34, 2.02, 2.02 + tall, s.m([Color("b86a4a"), Color("6d8f94"), Color("c3a45c"), Color("8a6f9c")][item % 4], 0.1, 0.6), false)
	for x in [-3.6, -0.8]:
		_part(s, centre, facing, x, x + 0.14, 5.08, 5.14, 0.8, 3.2, wall, false)
	_part(s, centre, facing, 2.8, 5.4, 5.0, 5.1, 0.0, 3.0, s.m(Color(0.02, 0.02, 0.03)), false)
	_part(s, centre, facing, -6.4, 6.4, 5.0, 6.6, 3.4, 3.65, s.m(color.darkened(0.6), 0.1, 0.6), false)
	_part(s, centre, facing, -6.4, 6.4, 6.55, 6.65, 3.4, 3.52, _glow(s, color), false)
	_part(s, centre, facing, -6.0, 6.0, 5.0, 5.2, 4.0, 5.6, s.m(Color(0.03, 0.02, 0.05)), false)
	# Shopfronts have a framed display and a sheltered threshold.
	var frame: StandardMaterial3D = s.m(Color("39342f"), 0.48, 0.61)
	var display: StandardMaterial3D = s.m(Color("292a2c"), 0.22, 0.7)
	for post in [-6.15, 2.15, 5.75]:
		_part(s, centre, facing, post, post + 0.18, 5.1, 5.28, 0.0, 3.45, frame, false)
	_part(s, centre, facing, -5.9, 1.9, 5.1, 5.26, 0.62, 0.82, frame, false)
	_part(s, centre, facing, -5.9, 1.9, 5.12, 5.37, 2.95, 3.12, frame, false)
	for shelf in 2:
		_part(s, centre, facing, -5.8, 1.8, 5.16, 5.43, 1.12 + shelf * 0.83, 1.18 + shelf * 0.83, frame, false)
		for item in 5:
			var ix := -5.3 + item * 1.38 + shelf * 0.2
			_part(s, centre, facing, ix, ix + 0.67, 5.20, 5.38, 1.18 + shelf * 0.83, 1.62 + shelf * 0.83, display if item % 2 == 0 else frame, false)
	_part(s, centre, facing, 2.85, 5.35, 5.11, 5.24, 2.6, 2.77, frame, false)
	_part(s, centre, facing, 5.0, 5.1, 5.13, 5.30, 1.0, 1.45, _glow(s, color, 0.38), false)
	var front := _at(centre, facing, 0, 5.3)
	_text(s, SHOPS[rng.randi() % SHOPS.size()], Vector3(front.x, 4.8, front.y), _yaw(facing), color, 1.1)
	# A blade sign down one corner, and roof plant.
	if height > 13.0:
		var other: Color = NEONS[rng.randi() % NEONS.size()]
		_part(s, centre, facing, 6.2, 6.4, 5.0, 6.4, 6.0, height - 1.0, s.m(Color(0.03, 0.02, 0.05)), false)
		var letters: String = ["HOTEL", "BAR", "OPEN", "GIRLS", "24H", "SYNTH"][rng.randi() % 6]
		var blade := _at(centre, facing, 6.45, 5.7)
		_text(s, "\n".join(letters.split("")), Vector3(blade.x, (height + 5.0) * 0.5, blade.y), _yaw(facing) + PI * 0.5, other, 1.0)
	_part(s, centre, facing, -4, -1, -2, 1, height, height + 1.6, s.m(Color(0.18, 0.18, 0.2), 0.7, 0.35), false)
	# Roofs above street shops collect utility plant, laundry and repair equipment.
	var plant: StandardMaterial3D = s.m(Color("34343a"), 0.58, 0.66)
	var rust: StandardMaterial3D = s.m(Color("79543a"), 0.62, 0.53)
	for unit in 3:
		var ux := -4.7 + unit * 4.7
		_part(s, centre, facing, ux - 1.45, ux + 1.45, -3.8, -1.6, height + 0.04, height + 0.22, plant, false)
		_part(s, centre, facing, ux - 1.28, ux + 1.28, -3.62, -1.78, height + 0.22, height + 1.24 + (unit % 2) * 0.24, plant, false)
		for fin in 5:
			var fx := ux - 0.94 + fin * 0.47
			_part(s, centre, facing, fx, fx + 0.10, -3.52, -1.88, height + 0.31, height + 1.11, rust if unit == 2 else wall, false)
		_part(s, centre, facing, ux - 1.08, ux + 1.08, -3.72, -3.64, height + 0.67, height + 0.8, _glow(s, color, 0.32), false)
	# A rooftop drum and wrapped service line connect the clustered machines.
	for side in [-1.0, 1.0]:
		var tx: float = side * 5.35
		_part(s, centre, facing, tx - 0.86, tx + 0.86, 0.85, 2.55, height + 0.05, height + 0.30, rust, false)
		_part(s, centre, facing, tx - 0.76, tx + 0.76, 0.95, 2.45, height + 0.30, height + 1.55, plant, false)
		_part(s, centre, facing, tx - 0.79, tx + 0.79, 0.92, 2.48, height + 1.45, height + 1.58, rust, false)
		_part(s, centre, facing, tx - 0.04, tx + 0.04, -2.7, 1.0, height + 1.2, height + 1.31, rust, false)
	if height < 16.0:
		for line in [-1.0, 1.0]:
			_part(s, centre, facing, -4.4, 4.4, line * 0.15, line * 0.15 + 0.08, height + 2.2, height + 2.27, rust, false)
			for shirt in 4:
				var sx: float = -3.8 + shirt * 2.4
				_part(s, centre, facing, sx, sx + 1.2, line * 0.15 - 0.08, line * 0.15 + 0.16,
					height + 0.65, height + 2.18 + float((shirt + int(absf(line))) % 2) * 0.23,
					s.m([Color("b55e77"), Color("8592ae"), Color("c6ae7b"), Color("608979")][shirt], 0.02, 0.94), false)
	var seed_value := absi(hash(Vector2i(centre * 10.0)))
	Architecture.directory(s, Vector3(front.x, 0, front.y), _yaw(facing), height, seed_value)
	if seed_value % 9 != 0 and centre.y < 142.0:
		var family := Architecture.Family.APARTMENTS
		if centre.x > 75.0 and absf(centre.y) < 65.0:
			family = Architecture.Family.ELECTRONICS
		elif centre.x > 20.0 and centre.y < -65.0:
			family = Architecture.Family.HOTEL
		elif centre.x > 0.0 and centre.y > 8.0:
			family = Architecture.Family.CLUB
		Architecture.mass(s, _foot(centre, facing, 12.1, 8.7), height, height + 17.0 + seed_value % 44, family, seed_value, true)
	else:
		_part(s, centre, facing, 3.0, 3.2, -1.0, -0.8, height, height + 6.0, s.m(Color(0.3, 0.3, 0.34), 0.7, 0.3), false)

static func _clutter(s, rng: RandomNumberGenerator, at: Vector2) -> void:
	var color: Color = NEONS[rng.randi() % NEONS.size()]
	match rng.randi() % 4:
		0:  # covered takeaway carts
			var mark := Props.begin(s)
			var cart := Architecture.Site.Facade.new(s.root,Vector3(at.x,0,at.y))
			var wood: StandardMaterial3D = s.m(Color("482821"),0.08,0.85)
			var tin: StandardMaterial3D = s.m(Color("27222c"),0.25,0.74)
			var lamp := _glow(s,Color("ffa04a"),0.85)
			s.box(at.x-2,at.x+2,at.y-1,at.y+1,0,1.02,wood)
			cart.panel(0,1.06,0,4.25,0.14,2.27,tin)
			cart.panel(0,2.83,0,4.67,0.22,2.8,tin)
			for side: float in [-1,1]:
				for end: float in [-1,1]:
					cart.panel(end*1.91,1.88,side*0.92,0.1,1.8,0.1,wood)
				var front := Architecture.Site.Facade.new(s.root,Vector3(at.x,0,at.y+side*1.31),PI if side<0 else 0)
				front.panel(0,2.59,0,4.55,0.58,0.16,wood)
				front.sign_text("MIDNIGHT    /    SOBA",Vector3(0,2.6,0.093),0.31,Color("ffd091"))
				for k in 5:
					front.panel(-1.4+k*0.7,1.26,-0.74,0.52,0.25,0.39,wood if k%2 else tin)
				front.panel(0,2.25,-0.38,3.74,0.08,0.14,lamp)
			for k in 4:
				Builder.add_detail_cylinder(s.root,"Soup",Vector3(at.x-1.44+k*0.96,1.44,at.y),0.38,0.33,0.58,tin)
			Props.end(mark, "stall")
		1:  # a pair of vending machines
			for x in [-1.3, 0.1]:
				var mark := Props.begin(s)
				s.box(at.x + x, at.x + x + 1.2, at.y - 0.5, at.y + 0.5, 0, 2.2, s.m(Color(0.14, 0.15, 0.2), 0.6, 0.35))
				s.trim(at.x + x + 0.1, at.x + x + 0.8, at.y + 0.5, at.y + 0.55, 0.9, 2.0, _glow(s, color, 0.8))
				Props.end(mark, "vending")
		2:  # stacked crates
			var mark := Props.begin(s)
			s.box(at.x - 1.5, at.x + 0.3, at.y - 0.9, at.y + 0.9, 0, 1.3, s.m(Color(0.22, 0.2, 0.18), 0.4, 0.5))
			Props.end(mark, "crate")
			mark = Props.begin(s)
			s.box(at.x + 0.4, at.x + 1.6, at.y - 0.6, at.y + 0.6, 0, 0.9, s.m(Color(0.16, 0.2, 0.22), 0.4, 0.5))
			Props.end(mark, "crate")
		_:  # refuse, bottles and a service bin
			var bin: StandardMaterial3D = s.m(Color("34343a"), 0.38, 0.72)
			var crate: StandardMaterial3D = s.m(Color("654735"), 0.12, 0.9)
			var glass: StandardMaterial3D = s.m(Color("5d8d78"), 0.18, 0.26)
			var mark := Props.begin(s)
			s.box(at.x - 1.8, at.x + 0.2, at.y - 0.85, at.y + 0.75, 0, 1.35, bin)
			s.trim(at.x - 1.95, at.x + 0.35, at.y - 0.95, at.y + 0.85, 1.34, 1.46, s.m(Color("55545a"), 0.4, 0.54))
			Props.end(mark, "skip")
			for i in 3:
				var bx: float = at.x + 0.6 + i * 0.52
				mark = Props.begin(s)
				s.box(bx, bx + 0.37, at.y - 0.52 + (i % 2) * 0.47, at.y - 0.18 + (i % 2) * 0.47, 0, 0.68 + (i % 2) * 0.12, crate if i == 2 else glass)
				Props.end(mark, "crate" if i == 2 else "bin")

# Freestanding towers and their street-facing campaigns.
static func _tower(s, rng: RandomNumberGenerator, at: Vector2) -> void:
	# Retain the original placement stream used by venue selection.
	var key := rng.randi()
	var height := 0.0
	for tier in 3:
		height += rng.randf_range(20,34)
	var family: int = [Architecture.Family.CLUB, Architecture.Family.CORPORATE, Architecture.Family.LUXURY, Architecture.Family.HOTEL][key%4]
	Architecture.block(s,Rect2(at-Vector2(9,9),Vector2(18,18)),height*(1.05+0.24*(key%4)),family,key)
	for yaw: float in [0.0, PI]:
		var ad: String = ADS[rng.randi()%ADS.size()]
		var y := rng.randf_range(12,18)
		Architecture.screen(s,Vector3(at.x,y,at.y+cos(yaw)*10.1),yaw,Vector2(16,15),key%4,ad,"V I C E   /   F M",17)

# The open end of the sewers, along the south side: a canal at -8 m with a ramp at each end.
# Its floor, walls and the street over the middle of it are vice_sewer.gd's.
static func _canal(s) -> void:
	var brick: StandardMaterial3D = s.m(Color(0.13, 0.14, 0.12), 0.1, 0.9)
	var pipe: StandardMaterial3D = s.m(Color(0.28, 0.24, 0.2), 0.7, 0.35)
	var slime := _glow(s, Color(0.35, 1.0, 0.25), 1.6)
	s.ramp_x("CanalRampW", Vector3(-198, -8, 169), Vector3(-230, 0, 169), 13.8, brick)
	s.ramp_x("CanalRampE", Vector3(-72, -8, 169), Vector3(-40, 0, 169), 13.8, brick)
	for x in [-160.0, -96.0]:
		s.trim(x - 0.2, x + 0.2, 162, 176, -1.2, -0.9, slime)
	# Water, ankle deep and only drawn.
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.055, 0.14, 0.12, 0.72)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.emission_enabled = true
	water.emission = Color(0.027, 0.058, 0.049)
	water.roughness = 0.05
	water.metallic = 0.4
	s.trim(-198, -72, 163.5, 174.5, -7.75, -7.65, water)
	for z in [162.15, 175.85]:
		for y in [-5.4, -3.4]:
			s.trim(-198, -81, z - 0.12, z + 0.12, y, y + 0.4, pipe)
		for x in range(-190, -84, 16):
			s.trim(x - 0.3, x + 0.3, z - 0.2, z + 0.2, -7.9, -1.0, pipe)
	var steel: StandardMaterial3D = s.m(Color("373e42"), 0.42, 0.62)
	var oxide: StandardMaterial3D = s.m(Color("5b4236"), 0.29, 0.79)
	var faints := _glow(s, Color("d89d54"), 0.62)
	for x in [-159.0, -97.0]:
		s.trim(x - 0.88, x + 0.88, 162.25, 175.74, -1.83, -1.18, steel)
		s.trim(x - 0.72, x + 0.72, 164.9, 173.1, -1.89, -1.78, faints)
		for z in [162.31, 175.61]:
			s.trim(x - 1.9, x + 1.9, z - 0.18, z + 0.18, -7.87, -1.24, oxide)
		for y in [-6.4, -4.7, -3.0]:
			s.trim(x - 1.94, x + 1.94, 162.49, 162.56, y, y + 0.16, steel)
		Builder.add_arena_fill(s.root, Vector3(x, -4.1, 168.5), Color("dab58a"), 16.0)
	for x in [-185, -172, -150, -112, -90, -79]:
		for z in [163.05, 174.95]:
			for n in 3:
				s.trim(x - 0.18 - n * 0.12, x + 0.45 + n * 0.24, z - 0.09, z + 0.09, -7.66, -7.32 + n * 0.15, oxide)
	s.root.set_meta("vice_outfall", [Vector3(-184.5, -7.74, 167.1), Vector3(-154, -3.9, 169.0)])
	# Railings on the open stretches.
	for z in [161.8, 176.2]:
		for span in [[-206.0, -160.0], [-96.0, -64.0]]:
			s.trim(span[0], span[1], z - 0.08, z + 0.08, 1.0, 1.12, pipe)
			var x: float = span[0]
			while x <= span[1]:
				s.trim(x - 0.07, x + 0.07, z - 0.07, z + 0.07, 0, 1.0, pipe)
				x += 4.0
	_text(s, "SEWER OUTFALL 7  ·  DO NOT DRINK", Vector3(-160.3, -0.45, 169), -PI * 0.5, LIME, 0.55)
	for p in [["cn_w_t", -233.0, 0.2], ["cn_w_b", -195.0, -7.8], ["cn_mid", -128.0, -7.8], ["cn_e_b", -75.0, -7.8], ["cn_e_t", -37.0, 0.2]]:
		s.node(p[0], Vector3(p[1], p[2], 169))
	s.chain(["cn_w_t", "cn_w_b", "cn_mid", "cn_e_b", "cn_e_t", "garage_s"])

# Police drones over the streets and searchlights off the edge of the district.
static func _watch(s, life: Life, rng: RandomNumberGenerator) -> void:
	var shell: StandardMaterial3D = s.m(Color(0.06, 0.06, 0.08), 0.7, 0.3)
	for i in 9:
		var drone := preload("district_damage.gd").Breakable.new()
		drone.setup("vice_drone_%d"%i,Vector3.ZERO,Vector3(2.15,.85,2.4),false)
		life.add_child(drone)
		Builder.add_detail(drone, "Hull", Vector3.ZERO, Vector3(1.6, 0.5, 2.4), shell)
		Builder.add_detail(drone, "Red", Vector3(-0.9, 0, 0), Vector3(0.3, 0.3, 0.6), _glow(s, RED, 4.0))
		Builder.add_detail(drone, "Blue", Vector3(0.9, 0, 0), Vector3(0.3, 0.3, 0.6), _glow(s, Color(0.2, 0.4, 1.0), 4.0))
		Builder.add_detail(drone, "Eye", Vector3(0, -0.3, -1.0), Vector3(0.5, 0.2, 0.3), _glow(s, Color.WHITE, 3.0))
		life.drones.append({"node": drone, "centre": Vector3(rng.randf_range(-170, 170), rng.randf_range(24, 40), rng.randf_range(-130, 130)),
			"radius": rng.randf_range(20, 50), "speed": rng.randf_range(0.15, 0.35) * (1.0 if i % 2 == 0 else -1.0), "phase": rng.randf() * TAU})
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.albedo_color = Color(0.5, 0.4, 0.8, 0.07)
	for at in [Vector3(-260, 0, -215), Vector3(260, 0, -215), Vector3(-260, 0, 215), Vector3(260, 0, 215)]:
		var pivot := Node3D.new()
		pivot.position = at
		life.add_child(pivot)
		Builder.add_detail_cylinder(pivot, "Beam", Vector3(0, 110, 0), 9.0, 0.8, 220.0, light)
		life.beams.append({"node": pivot, "phase": rng.randf() * TAU})
	# Breathing pools of nightlife colour over the club fronts, the casino
	# atrium and the market lane.
	var washes := [
		[Vector3(70, 5.5, 17), VIOLET, 3.4, 2.4],
		[Vector3(56, 4.0, 17), PINK, 2.6, 1.9],
		[Vector3(-65, 5.0, -13), Color(1.0, 0.78, 0.4), 3.0, 1.5],
		[Vector3(-65, 7.0, -40), Color(0.5, 0.9, 1.0), 2.4, 0.9],
	]
	for meta_at in s.root.get_meta("vice_market_wash", []):
		washes.append([meta_at, Color(1.0, 0.55, 0.3), 2.8, 1.2])
	if s.root.has_meta("vice_cabaret_count"):
		for i in 6:
			washes.append([Vector3(23+8*(i%2),2.8,-26-8*floori(i*0.5)),
				Color("ff2452") if i%2 else Color("ff518e"), 1.54, TAU*2, 7.0])
	for w in washes:
		var wash := OmniLight3D.new()
		wash.position = w[0]
		wash.light_color = w[1]
		wash.omni_range = w[4] if w.size()>4 else 26.0
		wash.light_energy = w[2]
		wash.shadow_enabled = false
		life.add_child(wash)
		life.pulses.append({"node": wash, "base": w[2], "speed": w[3], "phase": rng.randf() * TAU})

static func _solid(body: Node3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)

static func _station(s, life: Life, rng: RandomNumberGenerator) -> void:
	var deck: StandardMaterial3D = s.m(Color(0.16, 0.16, 0.2), 0.3, 0.6)
	var steel: StandardMaterial3D = s.m(Color(0.35, 0.36, 0.42), 0.6, 0.3)
	s.box(-60, 60, -188, -176, 7.6, 8.0, deck)
	s.flight("StationStairW", Vector3(-90, 0, -179), Vector3(-60, 8, -179), 4.0, steel)
	s.flight("StationStairE", Vector3(90, 0, -179), Vector3(60, 8, -179), 4.0, steel)
	for x in range(-56, 57, 16):
		s.box(x - 0.4, x + 0.4, -186.4, -185.6, 0, 7.6, steel)
		s.box(x - 0.2, x + 0.2, -187.2, -186.8, 8.0, 12.4, steel)
	s.box(-58, 58, -188, -181, 12.4, 12.7, deck)
	s.trim(-58, 58, -181.05, -180.95, 12.4, 12.52, _glow(s, CYAN))
	s.trim(-60, 60, -188.0, -187.8, 8.0, 8.05, _glow(s, AMBER))
	# Strip lights under the platform, and yellow along its edge.
	for x in range(-48, 49, 24):
		s.trim(x - 0.8, x + 0.8, -181.0, -180.4, 7.4, 7.55, _glow(s, AMBER if x % 48 == 0 else CYAN, 2.6))
	s.trim(-60, 60, -176.3, -176.0, 8.0, 8.03, _glow(s, Color(1.0, 0.8, 0.1), 0.9))
	_text(s, "PLATFORM 2  ·  MIND THE GAP", Vector3(0, 7.8, -175.9), 0.0, AMBER, 1.1)
	_text(s, "VICE CENTRAL", Vector3(0, 14.0, -180.9), 0.0, CYAN, 2.4)
	life.departures = _text(s, "", Vector3(0, 11.6, -180.9), 0.0, AMBER, 0.8)
	_station_details(s, steel, deck)
	# A folded sawtooth concourse cantilevers out over the open platform.
	var enamel: StandardMaterial3D = s.m(Color("164650"),0.23,0.55)
	var milk := _glow(s,Color("c8f8ea"),0.76)
	for i in 15:
		var col := -56.0+i*8
		var arch := Architecture.Site.Facade.new(s.root,Vector3(col,8,-182),PI/2)
		for k in 8:
			var angle := (k-3.5)*0.29
			var u := sin(angle)*8.4+2.8
			var v := cos(angle)*5.3+3.5
			var tilt := -atan(0.63*tan(angle))
			arch.panel(u,v,0,2.55,0.38,0.38,steel,tilt)
			arch.panel(u,v-0.24,0,2.46,0.07,0.13,milk if i%3==1 else enamel,tilt)
			if i<14:
				arch.panel(u,v+0.14,4,2.52,0.14,8,enamel if k in [2,5] else deck,tilt)
		arch.panel(-4.6,5.05,0,0.37,2.6,0.42,steel)
		arch.panel(10.2,3.0,0,0.32,6,0.32,steel)
		if i%3==0:
			var signboard := Architecture.Site.Facade.new(s.root,Vector3(col,11.4,-182),-PI/2)
			signboard.panel(0,0,0,5,1.1,0.23,deck)
			signboard.sign_text("02   /   EAST LOOP",Vector3(0,0,0.14),0.41,Color("ffb866"))
		for sign_side: float in [-1,1]:
			var truss := Architecture.Site.Facade.new(s.root,Vector3(col,0,-176.2))
			truss.panel(sign_side*1.9,6.05,0,4.9,0.38,0.42,steel,sign_side*0.64)
		s.trim(col-0.17,col+0.17,-186,-176,4.58,4.82,enamel)
	for x in [-44,-24,24,44]:
		Architecture.screen(s,Vector3(x,13.7,-176.3),0,Vector2(14,5),posmod(x/4,4),"EAST LOOP" if x<0 else "LAST TRAIN","VICE CENTRAL   /   02",12)
	for z in [-187,-183,-178]:
		s.trim(-57,57,z,z+0.16,12.18,12.34,milk)
	Builder.add_arena_fill(s.root, Vector3(-30, 11, -182), CYAN, 24.0)
	Builder.add_arena_fill(s.root, Vector3(30, 11, -182), PINK, 24.0)
	for x in [-44.0, -29.0, -8.0, 3.0, 21.0, 39.0]:
		var female := rng.randf() < 0.5
		life.crowd.add("idle", _look(rng, female, false), Vector3(x, 8.0, rng.randf_range(-184.0, -179.0)), rng.randf_range(-0.6, 0.6))
	# The track, on its own legs the length of the district.
	s.box(-250, 250, -196, -189, 6.9, 7.5, deck)
	for x in range(-225, 226, 30):
		s.box(x - 0.8, x + 0.8, -193.3, -191.7, 0, 6.9, deck)
	for z in [-194.4, -190.8]:
		s.trim(-250, 250, z, z + 0.2, 7.5, 7.7, steel)
	# Sleepers and longitudinal service trays make the elevated track read as railway infrastructure.
	for x in range(-248, 249, 2):
		s.trim(x, x + 0.28, -195.5, -189.7, 7.48, 7.58, steel)
	for z in [-195.65, -189.65]:
		s.trim(-250, 250, z, z + 0.14, 7.12, 7.33, steel)
	for x in range(-225, 226, 30):
		s.trim(x - 1.5, x + 1.5, -196, -189, 6.65, 7.10, steel)

static func _station_details(s, steel: StandardMaterial3D, deck: StandardMaterial3D) -> void:
	var ivory := _glow(s, Color("e2e3cd"), 0.78)
	var rust: StandardMaterial3D = s.m(Color("4c3630"), 0.32, 0.65)
	for x in range(-54, 55, 12):
		s.trim(x - 0.23, x + 0.23, -187.7, -176.1, 12.14, 12.44, steel)
		s.trim(x - 0.15, x + 0.15, -176.5, -176.25, 8.0, 12.2, steel)
		s.trim(x - 2.25, x + 2.25, -183.2, -182.9, 12.05, 12.15, ivory)
		s.trim(x - 0.24, x + 0.24, -188, -176, 7.21, 7.65, rust)
		for z in [-187.5, -176.9]:
			s.trim(x - 1.4, x + 1.4, z, z + 0.25, 8.02, 8.055, _glow(s, Color("d4a343"), 0.46))
		if x % 24 == 6:
			s.box(x - 1.45, x + 1.45, -187.22, -186.56, 8.0, 8.54, deck)
			s.trim(x - 1.45, x + 1.45, -187.28, -187.15, 8.48, 9.3, steel)
	for x in [-22, 22]:
		var mark := Props.begin(s)
		var kiosk := Architecture.Site.Facade.new(s.root, Vector3(x, 0, -184))
		s.box(x - 4, x + 4, -185, -184, 0, 3.3, steel)
		kiosk.panel(0, 3.47, 0.5, 8.4, 0.36, 2.35, rust)
		kiosk.panel(0, 3.24, 1.61, 8.38, 0.14, 0.12, ivory)
		kiosk.sign_text("LAST TRAIN   /   TAKEAWAY" if x < 0 else "FARES   /   EAST LOOP", Vector3(0, 2.69, 0.08), 0.42, Color("ffcb74"))
		for window in 4:
			var u := window * 1.9 - 2.85
			kiosk.panel(u, 1.19, 0.2, 1.76, 2.28, 0.4, deck)
			kiosk.panel(u, 1.63, 0.44, 1.39, 0.87, 0.08, ivory)
			kiosk.panel(u, 1.07, 0.52, 1.63, 0.14, 0.46, steel)
			for slot in 4:
				kiosk.panel(u - 0.5 + slot * 0.32, 1.54, 0.52, 0.24, 0.52, 0.09, rust if slot % 2 else steel)
		Props.end(mark, "stall")
	for x in [-38.0, 38.0]:
		var f := Architecture.Site.Facade.new(s.root, Vector3(x, 0, -184))
		f.panel(0, 1.25, 0, 6.4, 2.5, 0.72, deck)
		f.panel(0, 1.75, 0.39, 5.9, 0.7, 0.08, steel)
		f.sign_text("COIN LOCKERS   /   TAXI RANK", Vector3(0, 2.64, 0.39), 0.41, Color("f8d9a6"))
		for col in 8:
			f.panel(-2.79 + col * 0.8, 0.84, 0.39, 0.70, 0.96, 0.10, rust)
			f.panel(-2.63 + col * 0.8, 0.94, 0.48, 0.06, 0.18, 0.12, steel)
	for x in [-47.0, 47.0]:
		Architecture.screen(s, Vector3(x, 13.92, -180.82), 0.0, Vector2(10.0, 2.4), 2,
			"VICE CENTRAL", "EAST LOOP  /  PLATFORM 02")

static func _train(s, life: Life) -> void:
	var train := AnimatableBody3D.new()
	train.sync_to_physics = false
	life.add_child(train)
	life.train = train
	var shell: StandardMaterial3D = s.m(Color("777e8b"), 0.36, 0.39, 0.41)
	var dark: StandardMaterial3D = s.m(Color("454c60"), 0.35, 0.58, 0.25)
	var window := _glow(s, Color("efd098"), 0.64)
	var white := _glow(s, Color("fff0d1"), 1.7)
	var safety := _glow(s, Color("466373"), 0.5)
	var enamel := Builder.create_material(Color("153048"),0.29,0.48,Color("14395a"),0.45)
	var copper := Builder.create_material(Color("f67732"),0.25,0.47,Color("e64e20"),0.4)
	var rubber := Builder.create_material(Color("121423"),0.15,0.83)
	var mint := Builder.create_material(Color("30c8b6"),0.21,0.45,Color("31a794"),0.37)
	for i in 5:
		var x := -52.0 + i * 26.0
		var z := -192.5
		for side: float in [-1,1]:
			var skin := Architecture.Site.Facade.new(train,Vector3(x,8.0,z+side*1.81),0 if side>0 else PI)
			skin.panel(0,1.11,0,20.46,1.25,0.046,enamel)
			skin.panel(0,1.56,0.04,20.46,0.21,0.05,copper)
			skin.panel(0,1.39,0.04,20.46,0.05,0.05,white)
			skin.panel(0,3.39,0.02,23.8,0.24,0.06,enamel)
			for j in 7:
				var dx := -9.0+j*3
				for edge: float in [-1,1]:
					skin.panel(dx+edge*1.31,2.41,0.02,0.14,1.39,0.054,rubber)
					skin.panel(dx,2.41+edge*0.63,0.02,2.69,0.11,0.054,rubber)
					skin.panel(dx+edge*1.23,2.41+edge*0.54,0.027,0.19,0.13,0.055,rubber,-0.71)
				skin.panel(dx,2.68,0.02,2.55,0.042,0.04,rubber)
				skin.panel(dx,1.97,-0.64,2.33,0.27,0.21,mint if j%3 else copper)
				skin.panel(dx,0.87,0.03,2.83,0.43,0.04,dark)
				for k in 3:
					skin.panel(dx,0.77+0.095*k,0.06,2.63,0.038,0.052,enamel)
				if j in [1,5]:
					skin.panel(dx,3.32,0.09,2.85,0.4,0.08,rubber)
					skin.sign_text("02  EAST LOOP",Vector3(dx,3.32,0.14),0.23,Color("ffb433"))
			for edge: float in [-1,1]:
				skin.panel(edge*10.23,1.93,0.04,0.13,2.87,0.07,copper)
				skin.panel(edge*11.68,1.93,0.04,0.22,2.87,0.07,copper)
				skin.panel(edge*10.94,3.43,0.05,1.37,0.21,0.06,mint)
				skin.panel(edge*10.94,0.41,0.04,1.44,0.14,0.06,white)
			if i<4:
				for j in 9:
					Builder.add_detail(train,"Bellows",Vector3(x+12.16+0.207*j,9.82,z+side*1.17),Vector3(0.095,2.81,0.31),rubber)
		_solid(train, Vector3(x, 10.0, z), Vector3(24.0, 3.8, 3.4))
		# Open window bays reveal the lit saloon. The through express crosses
		# the map limits, so its existing collision excludes riders.
		for y in [8.32,11.59]:
			Builder.add_detail(train,"Deck",Vector3(x,y,z),Vector3(24,0.42,3.35),shell)
		for end: float in [-1,1]:
			Builder.add_detail(train,"Bulkhead",Vector3(x+end*11.9,10,z),Vector3(0.2,3.5,3.29),dark)
			Builder.add_detail(train,"Valance",Vector3(x,11.7,z+end*1.48),Vector3(24,0.34,0.56),shell,Vector3(end*0.61,0,0))
			Builder.add_detail(train,"FloorPanel",Vector3(x,9.14,z+end*1.62),Vector3(20.55,1.32,0.21),safety)
			Builder.add_detail(train,"Lintel",Vector3(x,11.23,z+end*1.62),Vector3(24,0.4,0.21),shell)
			Builder.add_detail(train,"Tube",Vector3(x,11.31,z+end*0.75),Vector3(22,0.09,0.17),white)
			Builder.add_detail(train,"Bench",Vector3(x,9,z+end*1.19),Vector3(19.8,0.32,0.62),dark)
			for n in range(-9,10,3):
				Builder.add_detail(train,"Stanchion",Vector3(x+n,10,z+end*0.76),Vector3(0.067,2.92,0.067),shell)
				Builder.add_detail(train,"Strap",Vector3(x+n+0.6,11,z+end*0.76),Vector3(0.06,0.63,0.06),white)
				Builder.add_detail(train,"Grip",Vector3(x+n+0.6,10.68,z+end*0.76),Vector3(0.29,0.06,0.06),white)
		Builder.add_detail(train, "Skirt", Vector3(x, 8.04, z), Vector3(21.0, 0.62, 3.0), dark)
		Builder.add_detail(train, "RoofPlant", Vector3(x, 12.12, z), Vector3(9.6, 0.54, 2.05), dark)
		if i < 4:
			Builder.add_detail(train, "Gangway", Vector3(x + 13.0, 9.8, z), Vector3(2.0, 2.7, 2.16), dark)
		var badge := Architecture.Site.Facade.new(train,Vector3(x,9.08,z+1.94))
		badge.panel(0,0,0,6.1,0.58,0.07,dark)
		badge.sign_text("EAST LOOP   /   CAR 0%d" % (i+1),Vector3(0,0,0.045),0.36,Color("f5c388"))
		for axle in [-7.8, 7.8]:
			Builder.add_detail(train, "Bogie", Vector3(x + axle, 7.71, z), Vector3(3.2, 0.54, 3.13), dark)
			for wheel in [-1.0, 1.0]:
				for side in [-1.0, 1.0]:
					Builder.add_detail_cylinder(train, "Wheel", Vector3(x + axle + wheel, 7.62, z + side * 1.45), 0.44, 0.44, 0.20, dark, Vector3(PI * 0.5, 0, 0))
		for equipment in [-3.8, 1.2, 5.8]:
			Builder.add_detail(train, "UnderfloorCabinet", Vector3(x + equipment, 8.03, z), Vector3(2.7, 0.65, 2.35), dark)
		for vent in range(-4, 5):
			Builder.add_detail(train, "RoofLouver", Vector3(x + vent * 0.9, 12.42, z), Vector3(0.12, 0.10, 1.82), shell)
		for side in [-1, 1]:
			var face: float = z + side * 1.73
			Builder.add_detail(train, "Stripe", Vector3(x, 8.89, face), Vector3(24.0, 0.21, 0.10), _glow(s, CYAN, 0.61))
			for bay in range(-9, 10, 3):
				for edge: float in [-1,1]:
					Builder.add_detail(train,"Pillar",Vector3(x+bay+edge*1.37,10.4,face),Vector3(0.26,1.41,0.16),shell)
					Builder.add_detail(train,"Seal",Vector3(x+bay,10.4+edge*0.61,face),Vector3(2.61,0.09,0.18),dark)
				Builder.add_detail(train,"Mullion",Vector3(x+bay,10.42,face),Vector3(0.051,1.21,0.076),dark)
			for door in [-10.85, 10.85]:
				if side > 0:
					Builder.add_detail(train, "Vestibule", Vector3(x + door, 9.89, face), Vector3(1.35, 2.64, 0.11), safety)
					for y in [9.4, 10.2]:
						Builder.add_detail(train, "SafetyRail", Vector3(x + door, y, face + 0.08), Vector3(1.32, 0.08, 0.04), white)
					continue
				Builder.add_detail(train, "Door", Vector3(x + door, 9.89, face), Vector3(1.12, 2.44, 0.11), dark)
				Builder.add_detail(train, "DoorWindow", Vector3(x + door, 10.62, face + side * 0.08), Vector3(0.54, 0.71, 0.06), window)
		if i == 0 or i == 4:
			var cab := x + (-12.16 if i == 0 else 12.16)
			Builder.add_detail(train, "CabEnd", Vector3(cab, 10.0, z), Vector3(0.34, 3.53, 3.08), shell)
			Builder.add_detail(train, "CabGlass", Vector3(cab + (-0.2 if i == 0 else 0.2), 10.86, z), Vector3(0.05, 0.92, 2.73), dark)
			for side in [-1.0, 1.0]:
				Builder.add_detail(train, "MarkerLight", Vector3(cab + (-0.21 if i == 0 else 0.21), 9.12, z + side), Vector3(0.08, 0.32, 0.5), _glow(s, RED, 1.0) if i == 0 else white)

	Architecture.Site.join_static(train, 180.0)
	for car in range(-2,3):
		Architecture.throw_up(train,Vector3(car*26+5.85,9.04,-190.54),0,4.29,car+5)
		Architecture.throw_up(train,Vector3(car*26-5.1,9.07,-190.54),0,3.62,car+9)
		Architecture.throw_up(train,Vector3(car*26,9.16,-193.96),0,3.1,car+3)
	# This express crosses the map boundary. Keep its shell solid behind the glazed doors.
	for car in range(-2, 3):
		for door in [-10.85, 10.85]:
			for side in [-1, 1]:
				var x: float = car * 26 + door + side * 0.33
				var leaf := Builder.add_detail(train, "SlidingDoor", Vector3(x, 9.89, -190.62), Vector3(0.64, 2.58, 0.09), copper)
				Builder.add_detail(leaf, "Pane", Vector3(0, 0.62, 0.06), Vector3(0.49, 0.93, 0.04), rubber)
				Builder.add_detail(leaf, "Reflector", Vector3(0, 0.63, 0.094), Vector3(0.4, 0.8, 0.025), safety)
				Builder.add_detail(leaf, "Kickplate", Vector3(0, -1.06, 0.06), Vector3(0.59, 0.32, 0.02), enamel)
				Builder.add_detail(leaf, "Caution", Vector3(0, -0.07, 0.06), Vector3(0.61, 0.074, 0.032), window)
				leaf.set_meta("closed", x)
				leaf.set_meta("slide", side * 0.64)
				life.leaves.append(leaf)

static func _highway(s, life: Life, rng: RandomNumberGenerator, z: float, y: float, pillars: bool) -> void:
	var deck: StandardMaterial3D = s.m(Color(0.11, 0.11, 0.14), 0.3, 0.7)
	s.box(-270, 270, z - 6, z + 6, y - 1.0, y, deck)
	for side in [-6.0, 5.6]:
		s.box(-270, 270, z + side, z + side + 0.4, y, y + 1.0, deck)
		s.trim(-270, 270, z + side + (-0.04 if side < 0 else 0.4), z + side + (0.0 if side < 0 else 0.44), y - 0.5, y - 0.3, _glow(s, AMBER if z > 0 else CYAN, 1.4))
	if pillars:
		for x in range(-225, 226, 50):
			s.box(x - 1.2, x + 1.2, z - 1.2, z + 1.2, 0, y - 1.0, deck)
	var paints: Array[Color] = [Color(0.6, 0.06, 0.1), Color(0.08, 0.3, 0.6), Color(0.65, 0.65, 0.7), Color(0.75, 0.55, 0.05), Color(0.12, 0.12, 0.16)]
	for i in 18:
		var dir := 1.0 if i % 2 == 0 else -1.0
		var car := AnimatableBody3D.new()
		car.sync_to_physics = false
		car.position = Vector3(0, y, z + 2.8 * dir)
		life.add_child(car)
		var long := rng.randf() < 0.2
		var length := 9.0 if long else 4.4
		var paint: StandardMaterial3D = s.m(paints[rng.randi() % paints.size()], 0.7, 0.25)
		Builder.add_detail(car, "Body", Vector3(0, 0.85, 0), Vector3(length, 0.8, 2.2), paint)
		Builder.add_detail(car, "Cab", Vector3(-0.3 * dir, 1.65 if long else 1.5, 0), Vector3(length * (0.85 if long else 0.5), 1.6 if long else 0.6, 2.0), paint)
		Builder.add_detail(car, "Head", Vector3(length * 0.5 * dir, 0.9, 0), Vector3(0.1, 0.25, 1.8), _glow(s, Color(0.9, 0.95, 1.0), 3.0))
		Builder.add_detail(car, "Tail", Vector3(-length * 0.5 * dir, 0.9, 0), Vector3(0.1, 0.25, 1.8), _glow(s, RED, 3.0))
		_solid(car, Vector3(0, 0.85, 0), Vector3(length, 0.8, 2.2))
		_solid(car, Vector3(-0.3 * dir, 1.65 if long else 1.5, 0), Vector3(length * (0.85 if long else 0.5), 1.6 if long else 0.6, 2.0))
		# Evenly spaced per lane, so none drives through another.
		life.cars.append({"node": car, "start": (i / 2) * 60.0 + (20.0 if dir < 0 else 0.0), "speed": dir * (22.0 if dir > 0 else 27.0)})

static func _skyline(s, rng: RandomNumberGenerator) -> void:
	var glass: StandardMaterial3D = s.m(Color(0.06, 0.07, 0.11), 0.3, 0.6)
	var stone: StandardMaterial3D = s.m(Color(0.11, 0.09, 0.14), 0.2, 0.8)
	# The street grid continues outside the retaining wall.
	s.trim(-650,650,-620,620,-23,-19,stone)
	var outer_log: Array = []
	for side: float in [-1,1]:
		for n in range(-9,10):
			var t := n*26.0
			for axis in 2:
				var at := Vector2(t,side*225) if axis == 0 else Vector2(side*266,t)
				var h := 23.0 + posmod(n*73+axis*27+int(side)*31,64)
				var front := Vector3(at.x,0,at.y)
				var size := Vector3(23,h+19,22)
				var m := Builder.add_detail(s.root,"OuterBorough",front+Vector3.UP*(h-19)*0.5,size,glass)
				Architecture.glazing(s,m,posmod(n+axis,8))
				s.trim(at.x-10,at.x+7,at.y-9,at.y+8,h,h+5,stone)
				outer_log.append({"at": at, "top": h, "w": (size.x if absf(at.x) > absf(at.y) else size.z) * 0.5})
				if n%3==0:
					var yaw := (PI if side>0 else 0.0) if axis==0 else -side*PI/2
					Architecture.screen(s,front+Vector3(sin(yaw)*12,h*0.64,cos(yaw)*12),yaw,Vector2(19,13),posmod(n,4),["SOMA","ORBIT","HIVE","LOVE"][posmod(n,4)],"CITYWIDE")
	s.root.set_meta("vice_outer_towers", outer_log)
	var ring_log: Array = []
	var count := 0
	for ring in [[292.0, 252.0, 26], [380.0, 340.0, 30]]:
		for i in ring[2]:
			var a: float = TAU * (i + rng.randf() * 0.4) / float(ring[2])
			var c := Vector2(cos(a), sin(a))
			# A rounded rectangle round the district.
			var p := Vector2(signf(c.x) * pow(absf(c.x), 0.5) * ring[0], signf(c.y) * pow(absf(c.y), 0.5) * ring[1])
			var w := rng.randf_range(11.0, 22.0)
			var h := rng.randf_range(45.0, 150.0) * (1.0 if ring[0] < 300.0 else 1.35)
			ring_log.append({"p": p, "w": w, "h": h})
			s.trim(p.x - w, p.x + w, p.y - w, p.y + w, -19, h, glass if count % 2 == 0 else stone)
			s.trim(p.x - w * 0.6, p.x + w * 0.6, p.y - w * 0.6, p.y + w * 0.6, h, h + rng.randf_range(6.0, 22.0), stone)
			var color: Color = NEONS[rng.randi() % NEONS.size()]
			var facing := Vector2(-signf(p.x), 0) if absf(p.x) / ring[0] > absf(p.y) / ring[1] else Vector2(0, -signf(p.y))
			if count % 3 == 0:
				_part(s, p, facing, -w * 0.8, w * 0.8, w + 0.1, w + 0.3, h - 3.0, h - 2.0, _glow(s, color), false)
			if count % 7 == 3 and ring[0] < 300.0:
				var front := _at(p, facing, 0, w + 0.6)
				_text(s, ADS[rng.randi() % ADS.size()], Vector3(front.x, h * 0.55, front.y), _yaw(facing), color, 3.2)
			count += 1
	s.root.set_meta("vice_ring_towers", ring_log)

# Service alleys cut into the block grid: fire escapes, steam, tags, laundry
# and a climbable catwalk. Walls claim their footprints in the plan.
static func _alleys(s, life: Life, rng: RandomNumberGenerator, plan: Plan) -> void:
	var wishes := [Vector2(-156, 22), Vector2(98, 74), Vector2(-50, -98), Vector2(168, -86), Vector2(-96, 130)]
	var made := 0
	for wish in wishes:
		if made >= 3:
			break
		for attempt in 4:
			var facing: Vector2 = [_to_road(plan, wish), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][attempt]
			var centre: Vector2 = wish + (facing * attempt * 9.0 if attempt > 0 else Vector2.ZERO)
			var long := Rect2(centre - Vector2(3.4, 13.0), Vector2(6.8, 26.0)) if absf(facing.y) > 0.5 else Rect2(centre - Vector2(13.0, 3.4), Vector2(26.0, 6.8))
			if not plan.clear_for(long.grow(2.0)):
				continue
			_alley(s, life, rng, centre, facing, made)
			plan.blocked.append(Rect2(centre.x - 4.6, centre.y - 13.4, 9.2, 26.8) if absf(facing.y) > 0.5 else Rect2(centre.x - 13.4, centre.y - 4.6, 26.8, 9.2))
			made += 1
			break

static func _alley(s, life: Life, rng: RandomNumberGenerator, centre: Vector2, facing: Vector2, index: int) -> void:
	var brick: StandardMaterial3D = s.m([Color("3d3129"), Color("332c36"), Color("2f3230")][index % 3], 0.16, 0.82)
	var steel: StandardMaterial3D = s.m(Color("2c2f36"), 0.5, 0.5)
	var rust: StandardMaterial3D = s.m(Color("6d4a33"), 0.55, 0.58)
	var ink: StandardMaterial3D = s.m(Color("191821"), 0.2, 0.72)
	var warm := _glow(s, Color("ffb26a"), 0.9)
	var teal := _glow(s, Color("7de8d4"), 1.1)
	var along := Vector2(-facing.y, facing.x)
	var height := 12.0 + float(index) * 1.5
	# Two facing party walls with cap stones; the entry opens to the road.
	for side: float in [-1.0, 1.0]:
		var a := _at(centre, facing, side * 4.1, -13.0)
		var b := _at(centre, facing, side * 3.6, 13.0)
		s.box(minf(a.x, b.x), maxf(a.x, b.x), minf(a.y, b.y), maxf(a.y, b.y), 0, height, brick)
		var cap_a := _at(centre, facing, side * 4.1, -13.0)
		var cap_b := _at(centre, facing, side * 3.4, 13.0)
		s.trim(minf(cap_a.x, cap_b.x), maxf(cap_a.x, cap_b.x), minf(cap_a.y, cap_b.y), maxf(cap_a.y, cap_b.y), height, height + 0.5, ink)
	# One wall carries a zig-zag fire escape; the other pipes and AC units.
	var escapes: Array = [2.6, 5.2, 7.8, 10.4]
	for level in escapes.size():
		var y: float = escapes[level]
		var z0: float = -10.0 + (level % 2) * 7.0
		for t in range(0, 13):
			var zz: float = z0 + t * 0.62
			var pad_a := _at(centre, facing, 3.0, zz)
			var pad_b := _at(centre, facing, 3.8, zz + 0.62)
			s.trim(minf(pad_a.x, pad_b.x), maxf(pad_a.x, pad_b.x), minf(pad_a.y, pad_b.y), maxf(pad_a.y, pad_b.y), y, y + 0.09, steel)
		for rail_z in [z0, z0 + 7.44]:
			var r_a := _at(centre, facing, 2.95, rail_z)
			var r_b := _at(centre, facing, 3.85, rail_z)
			s.trim(minf(r_a.x, r_b.x), maxf(r_a.x, r_b.x), minf(r_a.y, r_b.y), maxf(r_a.y, r_b.y), y + 0.85, y + 0.95, steel)
		var latch_a := _at(centre, facing, 3.75, z0 + 3.7)
		s.trim(latch_a.x - 0.07, latch_a.x + 0.07, latch_a.y - 0.07, latch_a.y + 0.07, y + 0.09, y + 0.9, steel)
		# Ladder segment between landings.
		var lad_a := _at(centre, facing, 3.4, z0 + (7.44 if level % 2 == 0 else 0.0))
		for rung in 6:
			var ly: float = y + 0.2 + rung * 0.4
			var ln_a := _at(centre, facing, 3.0, lad_a.y)
			var ln_b := _at(centre, facing, 3.8, lad_a.y)
			s.trim(minf(ln_a.x, ln_b.x), maxf(ln_a.x, ln_b.x), minf(ln_a.y, ln_b.y), maxf(ln_a.y, ln_b.y), ly, ly + 0.07, rust)
	# The other wall: a service door, AC units, pipes and a shutter at the far end.
	for ac in 3:
		var az: float = -9.0 + ac * 8.0
		var box_a := _at(centre, facing, -4.1, az)
		var box_b := _at(centre, facing, -3.3, az + 1.6)
		s.trim(minf(box_a.x, box_b.x), maxf(box_a.x, box_b.x), minf(box_a.y, box_b.y), maxf(box_a.y, box_b.y), 4.4, 5.7, steel)
		s.trim(minf(box_a.x, box_b.x) + 0.06, maxf(box_a.x, box_b.x) - 0.06, minf(box_a.y, box_b.y) + 0.06, maxf(box_a.y, box_b.y) - 0.06, 4.46, 5.5, rust)
	var door_a := _at(centre, facing, -3.95, 10.5)
	var door_b := _at(centre, facing, -3.55, 12.2)
	s.trim(minf(door_a.x, door_b.x), maxf(door_a.x, door_b.x), minf(door_a.y, door_b.y), maxf(door_a.y, door_b.y), 0, 2.6, ink)
	s.trim(minf(door_a.x, door_b.x) + 0.08, maxf(door_a.x, door_b.x) - 0.08, minf(door_a.y, door_b.y) + 0.08, maxf(door_a.y, door_b.y) - 0.08, 0.05, 2.5, rust)
	var far_a := _at(centre, facing, -3.6, -13.0)
	var far_b := _at(centre, facing, 3.6, -12.6)
	s.trim(minf(far_a.x, far_b.x), maxf(far_a.x, far_b.x), minf(far_a.y, far_b.y), maxf(far_a.y, far_b.y), 0, height, ink)
	for pipe_z in [-8.0, 1.0]:
		var p_a := _at(centre, facing, -3.45, pipe_z)
		var p_b := _at(centre, facing, -3.35, pipe_z + 14.0)
		s.trim(minf(p_a.x, p_b.x), maxf(p_a.x, p_b.x), minf(p_a.y, p_b.y), maxf(p_a.y, p_b.y), 0.4, 0.62, rust)
	# Cables with lanterns across the alley, and laundry between them.
	for line in 3:
		var cz: float = -8.0 + line * 8.0
		for sag in range(0, 9):
			var u := -4.0 + sag * 1.0
			var y := 6.6 + 0.55 * (1.0 - pow(absf(u) / 4.0, 2.0)) - line * 0.4
			var c_a := _at(centre, facing, u, cz)
			var c_b := _at(centre, facing, u + 1.0, cz)
			s.trim(minf(c_a.x, c_b.x), maxf(c_a.x, c_b.x), minf(c_a.y, c_b.y), maxf(c_a.y, c_b.y), y, y + 0.055, ink)
		var hook := _at(centre, facing, 0.0, cz)
		s.trim(hook.x - 0.12, hook.x + 0.12, hook.y - 0.12, hook.y + 0.12, 6.9 - line * 0.4, 7.35 - line * 0.4, warm if line % 2 == 0 else teal)
		if line == 1:
			for shirt in 4:
				var sx := -3.0 + shirt * 1.7
				var s_a := _at(centre, facing, sx, cz + 0.06)
				var s_b := _at(centre, facing, sx + 1.1, cz + 0.12)
				s.trim(minf(s_a.x, s_b.x), maxf(s_a.x, s_b.x), minf(s_a.y, s_b.y), maxf(s_a.y, s_b.y),
					5.0, 6.55, s.m([Color("b55e77"), Color("8592ae"), Color("c6ae7b"), Color("608979")][shirt], 0.02, 0.94))
	# Dumpsters and sacks by the entry, puddles on the floor.
	for k in 2:
		var dx := 1.6 - k * 3.2
		var d_a := _at(centre, facing, dx, 9.5)
		var d_b := _at(centre, facing, dx + 2.0, 11.6)
		s.box(minf(d_a.x, d_b.x), maxf(d_a.x, d_b.x), minf(d_a.y, d_b.y), maxf(d_a.y, d_b.y), 0, 1.35, steel)
		var lid_a := _at(centre, facing, dx - 0.1, 9.4)
		var lid_b := _at(centre, facing, dx + 2.1, 11.7)
		s.trim(minf(lid_a.x, lid_b.x), maxf(lid_a.x, lid_b.x), minf(lid_a.y, lid_b.y), maxf(lid_a.y, lid_b.y), 1.35, 1.5, rust)
	for puddle in 3:
		var pz: float = -11.0 + puddle * 8.5
		var px: float = -2.2 + puddle * 1.7
		var q_a := _at(centre, facing, px, pz)
		var q_b := _at(centre, facing, px + 1.4, pz + 2.4)
		s.trim(minf(q_a.x, q_b.x), maxf(q_a.x, q_b.x), minf(q_a.y, q_b.y), maxf(q_a.y, q_b.y), 0.012, 0.018,
			s.m(Color("0e1420"), 0.04, 0.24))
	# Tags on both walls, and a lamp over the entry.
	var tag_a := _at(centre, facing, 3.42, -4.0)
	var tag_b := _at(centre, facing, -3.42, 3.0)
	var entry := _at(centre, facing, 0.0, 12.4)
	var yaw_a := atan2(-facing.x, -facing.y)
	var yaw_b := atan2(facing.x, facing.y)
	Architecture.tag(s, Vector3(tag_a.x, 2.9, tag_a.y), yaw_a, Vector2(4.6, 2.3),
		[Color("ff5f8e"), Color("5ff0ff"), Color("c99bff")][index % 3], 401 + index * 17, 1.0 if index % 2 == 0 else -1.0)
	Architecture.tag(s, Vector3(tag_b.x, 3.4, tag_b.y), yaw_b, Vector2(3.4, 1.9),
		[Color("ffe25f"), Color("9dff5f"), Color("ff8a5f")][index % 3], 613 + index * 29, -1.0)
	s.trim(entry.x - 0.5, entry.x + 0.5, entry.y - 0.5, entry.y + 0.5, height - 1.6, height - 1.3, warm)
	# A climbable catwalk in the first alley: stair up, deck across, rail round.
	if index == 0:
		var stair_from := _at(centre, facing, -1.0, -11.5)
		var stair_to := _at(centre, facing, -1.0, 1.5)
		s.flight("AlleyCatStair", Vector3(stair_from.x, 0, stair_from.y), Vector3(stair_to.x, 5.4, stair_to.y), 2.2, steel)
		for side: float in [-1.0, 1.0]:
			var rail_a := _at(centre, facing, side * 1.05, -0.6)
			var rail_b := _at(centre, facing, side * 1.05, 3.4)
			s.trim(minf(rail_a.x, rail_b.x), maxf(rail_a.x, rail_b.x), minf(rail_a.y, rail_b.y), maxf(rail_a.y, rail_b.y), 6.4, 6.5, steel)
		var deck_a := _at(centre, facing, -1.9, -0.4)
		var deck_b := _at(centre, facing, 1.9, 3.2)
		s.trim(minf(deck_a.x, deck_b.x), maxf(deck_a.x, deck_b.x), minf(deck_a.y, deck_b.y), maxf(deck_a.y, deck_b.y), 5.28, 5.42, steel)
	# Bots get the alley too: link its mouth to the nearest street node.
	s.node("alley_%d" % index, Vector3(centre.x, 0.2, centre.y))
	var best := ""
	var best_d := INF
	for id in s.nav:
		if String(id).begins_with("sw_") or String(id).begins_with("alley_"):
			continue
		var n: Vector3 = s.nav[id]
		if absf(n.y - 0.2) > 1.2:
			continue
		var d := Vector2(n.x, n.z).distance_to(centre)
		if d < best_d:
			best_d = d
			best = id
	if best != "":
		s.chain(["alley_%d" % index, best])
	# One regular leaning in the entry, one cat on the dumpster.
	var lean := _at(centre, facing, -2.2, 10.8)
	life.crowd.add("smoke", _look(rng, index % 2 == 1, false), Vector3(lean.x, 0, lean.y), _yaw(facing) + PI)

static func _street(s, rng: RandomNumberGenerator, plan: Plan) -> void:
	var post: StandardMaterial3D = s.m(Color(0.2, 0.2, 0.24), 0.6, 0.4)
	# Lamps down both sides of the boulevard and the strip: no collision, so nothing snags.
	for x in range(-150, 151, 30):
		for z in [-155.0, -135.0, -10.0, 10.0, 135.0, 156.0]:
			if z > 70.0 and z < 100.0:
				continue
			if plan.blocked.any(func(r: Rect2): return r.grow(6.0).has_point(Vector2(x, z))):
				continue
			var color: Color = PINK if absf(z) < 20.0 else (CYAN if z < 0 else AMBER)
			var mark := Props.begin(s)
			s.box(x - 0.15, x + 0.15, z - 0.15, z + 0.15, 0, 6.0, post)
			s.trim(x - 0.7, x + 0.7, z - 0.25, z + 0.25, 6.0, 6.25, _glow(s, color, 2.4))
			Props.end(mark, "lamp")
	# Linked arcades track the strip, with clear gaps for the cross streets.
	var curb: StandardMaterial3D = s.m(Color("443b46"),0.1,0.75)
	var redwood: StandardMaterial3D = s.m(Color("6d271e"),0.17,0.71)
	var linen := _glow(s,Color("ffb26a"),0.92)
	var cinnabar := _glow(s,Color("ff4624"),0.88)
	for sign_z: float in [-1,1]:
		for stretch in [[-148,-122],[-114,-24],[24,114],[122,148]]:
			var lo: float = stretch[0]
			var hi: float = stretch[1]
			var z := sign_z*9.23
			s.trim(lo,hi,z-0.22,z+0.22,0.017,0.057,curb)
			for x in range(int(lo)+1,int(hi)-1,4):
				s.trim(x-0.59,x+0.59,z-0.17,z+0.17,0.058,0.066,post)
				for rib in 8:
					s.trim(x-0.47+0.13*rib,x-0.43+0.13*rib,z-0.18,z+0.18,0.067,0.076,curb)
		for gate in [-140,-12,122,160]:
			var base := Vector3(gate,0,13*sign_z)
			var facing := Architecture.Site.Facade.new(s.root,base,PI/2)
			var scarlet: bool = gate<0
			var trim := cinnabar if scarlet else _glow(s,CYAN,0.75)
			for side: float in [-1,1]:
				facing.panel(side*0.57,7.2,0,0.41,14.4,1.02,redwood if scarlet else post)
				facing.panel(side*0.57,7.2,0.54,0.11,13.7,0.08,trim)
				facing.panel(side*0.57,7.2,-0.54,0.11,13.7,0.08,trim)
			for y in [2.1,9.31,13.3,14.5]:
				facing.panel(0,y,0,2.15,0.26,1.71,post)
			for dx: float in [-1,1]:
				var blade := Architecture.Site.Facade.new(s.root,base+Vector3(dx*0.64,0,0),dx*PI/2)
				blade.panel(0,6,0,1.65,6.55,0.24,redwood if scarlet else curb)
				blade.sign_text("\n".join(("ORBIT" if scarlet else "NEKO").split("")),Vector3(0,6,0.145),0.91,Color("ffdd99") if scarlet else CYAN)
	# Lantern chains tied to the existing sign towers above vehicle clearance.
	for gate in [-140,-12]:
		var f := Architecture.Site.Facade.new(s.root,Vector3(gate,0,0),PI/2)
		for k in range(-10,11):
			var x := k*1.18
			var y := 8.79+0.007*x*x
			f.panel(x,y,0,1.22,0.067,0.07,post,atan(0.014*x))
			f.panel(x,y+0.18,0,1.22,0.035,0.06,post,atan(0.014*x))
			var hook := Vector3(gate,y-0.54,-x)
			Builder.add_detail_cylinder(s.root,"Festival",hook,0.34,0.34,0.73,linen if k%3==0 else cinnabar)
			for dy in [-0.39,0.39]:
				Builder.add_detail_cylinder(s.root,"Cap",hook+Vector3.UP*dy,0.29,0.29,0.09,post)
			f.panel(x,y-0.07,0,0.04,0.22,0.04,post)
	# Painted crossings on the strip.
	for x in [-118.0, -18.0, 18.0, 118.0]:
		for k in 7:
			s.trim(x - 3.0, x + 3.0, -7.0 + k * 2.2, -5.9 + k * 2.2, 0, 0.025, s.m(Color(0.5, 0.45, 0.55), 0.1, 0.6))
	# Hoardings over the strip.
	for i in 4:
		var x: float = [-140.0, -12.0, 122.0, 160.0][i]
		var color: Color = NEONS[i]
		for z in [-13.0, 13.0]:
			s.box(x - 0.3, x + 0.3, z - 0.3, z + 0.3, 0, 10.0, post)
		s.box(x - 0.3, x + 0.3, -13.0, 13.0, 10.0, 13.6, s.m(Color(0.03, 0.02, 0.05)))
		s.trim(x - 0.34, x + 0.34, -13.0, 13.0, 9.8, 10.0, _glow(s, color))
		for side in [-1.0, 1.0]:
			if i == 0 or i == 2:
				Architecture.screen(s, Vector3(x + side * 0.62, 13.05, 0), side * PI * 0.5,
					Vector2(25, 5.9), 0 if i == 0 else 2,
					"ORBIT INDUSTRIES" if i == 0 else "NEKO-NET", "THE CITY RUNS ON CREDIT" if i == 0 else "MEMORY UPGRADES AVAILABLE", 20.0)
			else:
				_text(s, ADS[(i + (0 if side < 0 else 3)) % ADS.size()], Vector3(x + side * 0.4, 11.8, 0), side * PI * 0.5, color, 1.1)

# Walkers go up and down a clear stretch of pavement.
static func _walkers(s, life: Life, rng: RandomNumberGenerator, plan: Plan) -> void:
	var made := 0
	for attempt in 1000:
		if made >= 42:
			break
		var a := Vector2(rng.randf_range(-215.0, 215.0), rng.randf_range(-165.0, 165.0))
		var dir := Vector2(1, 0) if rng.randf() < 0.5 else Vector2(0, 1)
		var b := a + dir * rng.randf_range(16.0, 36.0)
		var strip := Rect2(a, b - a).grow(0.6)
		var clear := absf(b.x) < 230.0 and b.y < 165.0
		for r in plan.blocked:
			clear = clear and not r.intersects(strip)
		if not clear:
			continue
		var female := rng.randf() < 0.5
		var start := Vector3(a.x, 0, a.y)
		life.crowd.add("walk", _look(rng, female, false), start, 0.0, {"b": Vector3(b.x, 0, b.y), "offset": rng.randf() * 2.0, "speed": rng.randf_range(1.0, 1.9)})
		made += 1

# ---------------------------------------------------------------- assembly

# Solid and still things, before the surfaces are dressed.
static func build(s) -> Life:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x71CE
	var life := Life.new()
	life.name = "ViceLife"
	life.crowd = Civilians.new()
	life.crowd.name = "Civilians"
	life.add_child(life.crowd)
	BuildClock.begin("life: station")
	_station(s, life, rng)
	BuildClock.end()
	BuildClock.begin("life: canal")
	_canal(s)
	BuildClock.end()
	BuildClock.begin("life: plan")
	var plan := _plan(s)
	BuildClock.end()
	plan.blocked.append(Rect2(-242, 156, 208, 26))

	# Clubs first, as they need the biggest lots.
	BuildClock.begin("life: clubs")
	var clubs := 0
	for spot in [Vector2(-135, 30), Vector2(140, -30), Vector2(-30, 122), Vector2(60, -168), Vector2(-90, 45), Vector2(30, -60), Vector2(150, 40), Vector2(-120, -175)]:
		if clubs >= CLUBS.size():
			break
		for offset in [Vector2.ZERO, Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14), Vector2(24, 18), Vector2(-24, -18)]:
			var at: Vector2 = spot + offset
			var facing := _to_road(plan, at)
			var lot := _foot(at, facing, 21.0, 16.0)
			if plan.clear_for(lot):
				_club(s, life, rng, at, facing, CLUBS[clubs], [PINK, VIOLET, CYAN, RED][clubs])
				plan.blocked.append(lot.grow(3.0))
				clubs += 1
				break
	BuildClock.end()

	BuildClock.begin("life: towers")
	var towers := 0
	for attempt in 1500:
		if towers >= 14:
			break
		var at := Vector2(rng.randf_range(-225, 225), rng.randf_range(-190, 195))
		var lot := Rect2(at - Vector2(10, 10), Vector2(20, 20))
		if plan.clear_for(lot):
			_tower(s, rng, at)
			plan.blocked.append(lot.grow(8.0))
			towers += 1
	BuildClock.end()

	BuildClock.begin("life: venues")
	Venues.build(s, life.crowd, plan, rng)
	BuildClock.end()

	# Then shops over every lot that is left, and clutter in the gaps.
	plan.blocked.append(Rect2(-45, -188, 85, 32))  # station forecourt
	BuildClock.begin("life: shops")
	var z := -168.0
	while z <= 170.0:
		var x := -228.0
		while x <= 228.0:
			var at := Vector2(x + rng.randf_range(-3, 3), z + rng.randf_range(-3, 3))
			var facing := _to_road(plan, at)
			var lot := _foot(at, facing, 15.0, 11.0)
			if rng.randf() < 0.85 and plan.clear_for(lot):
				if life.shops.size()<3:
					# Keep the first three existing corner shops out of static batching.
					var parent=s.root
					var shop=preload("district_damage.gd").Breakable.new()
					parent.add_child(shop)
					life.shops.append(shop)
					s.root=shop
					shop.set_meta("key","kiosk_%d"%(life.shops.size()-1))
					_shop(s,rng,at,facing)
					s.root=parent
				else:
					_shop(s, rng, at, facing)
				plan.blocked.append(lot.grow(4.0))
			x += 26.0
		z += 24.0
	# Ground-floor leases precede disposable props. Re-scan the actual built
	# walls and venue routes so the gaps between tower setbacks can be used.
	_shop_rows(s, plan)
	BuildClock.end()
	BuildClock.begin("life: clutter")
	var placed := 0
	for attempt in 1800:
		if placed >= 150:
			break
		var at := Vector2(rng.randf_range(-230, 230), rng.randf_range(-170, 190))
		var lot := Rect2(at - Vector2(2.5, 1.6), Vector2(5, 3.2))
		if plan.clear_for(lot):
			_clutter(s, rng, at)
			plan.blocked.append(lot.grow(5.0))
			placed += 1

	# Service alleys claim their lots before infill fills the gaps.
	_alleys(s, life, rng, plan)
	BuildClock.end()

	# Compact mixed-use blocks occupy the remaining reserved lots. Their separate
	# seed leaves the existing shops, venues and civilian routines deterministic.
	# Venue links are created after _plan(), so reserve their new walking edges.
	BuildClock.begin("life: infill blocks")
	for edge in s.edges:
		var start: Vector3 = s.nav[edge[0]]
		var end: Vector3 = s.nav[edge[1]]
		if minf(start.y, end.y) < 3.0 and maxf(start.y, end.y) > -2.0:
			plan.paths.append([Vector2(start.x, start.z), Vector2(end.x, end.z)])
	var infill_rng := RandomNumberGenerator.new()
	infill_rng.seed = 0x1A17E2
	var infill := 0
	for attempt in 2400:
		if infill >= 26:
			break
		var at := Vector2(infill_rng.randf_range(-218, 218), infill_rng.randf_range(-170, 165))
		var width := infill_rng.randf_range(10.0, 15.0)
		var depth := infill_rng.randf_range(9.0, 14.0)
		var lot := Rect2(at - Vector2(width, depth) * 0.5, Vector2(width, depth))
		if not plan.clear_for(lot.grow(1.0)):
			continue
		var families := [Architecture.Family.APARTMENTS, Architecture.Family.ENTERTAINMENT, Architecture.Family.HOTEL, Architecture.Family.ELECTRONICS, Architecture.Family.UTILITY]
		var family: int = families[infill % families.size()]
		var height := infill_rng.randf_range(28.0, 59.0) if family != Architecture.Family.UTILITY else infill_rng.randf_range(18.0, 36.0)
		Architecture.block(s, lot, height, family, 0x2D11 + infill * 173)
		plan.blocked.append(lot.grow(2.0))
		infill += 1
	BuildClock.end()

	BuildClock.begin("life: street and skyline")
	_street(s, rng, plan)
	_highway(s, life, rng, 186.0, 17.0, true)
	_highway(s, life, rng, -232.0, 26.0, true)
	_skyline(s, rng)
	BuildClock.end()
	BuildClock.begin("life: walkers and street detail")
	_walkers(s, life, rng, plan)
	Venues.commuters(life.crowd, rng)
	Architecture.street_details(s)
	BuildClock.end()
	BuildClock.begin("life: night crowd")
	# Night districts have people outside their doors and market thresholds.
	var street_groups := [
		[Vector3(48, 0, 17), Vector3(54, 0, 18), Vector3(58, 0, 16)],
		[Vector3(125, 0, -19), Vector3(125, 0, -23), Vector3(126, 0, -27)],
		[Vector3(-96, 0, 99), Vector3(-92, 0, 99), Vector3(-88, 0, 99)],
		[Vector3(93, 0, -76), Vector3(97, 0, -76), Vector3(101, 0, -76)],
		[Vector3(-14, 0, 12), Vector3(-9, 0, 12), Vector3(-4, 0, 12), Vector3(4, 0, 12)],
		[Vector3(16, 0, -12), Vector3(11, 0, -12), Vector3(6, 0, -12), Vector3(1, 0, -12)],
		[Vector3(-29, 0, 15), Vector3(-25, 0, 15), Vector3(28, 0, -15), Vector3(24, 0, -15)],
		[Vector3(-197.5, 0, -27), Vector3(-197, 0, -33), Vector3(-197.5, 0, 27.5), Vector3(-197, 0, 24)],
		[Vector3(-94.5, 0, 10.8), Vector3(-97.5, 0, 10.4), Vector3(-96, 0, 7.2)],
	]
	for group_index in street_groups.size():
		for person_index in street_groups[group_index].size():
			var at: Vector3 = street_groups[group_index][person_index]
			var role: String = ["phone", "idle", "smoke"][(person_index + group_index) % 3]
			life.crowd.add(role, _look(rng, (person_index + group_index) % 2 == 0, false),
				at, float(group_index) * 0.72 + person_index * 0.85)
	var nightlife_rng := RandomNumberGenerator.new()
	nightlife_rng.seed = 0xB491
	var regulars := [
		[Vector3(53, 0, 19.5), -0.8, "smoke"], [Vector3(55, 0, 19.2), 0.95, "phone"],
		[Vector3(69, 0, 20.2), PI, "idle"], [Vector3(72, 0, 18.7), PI, "phone"],
		[Vector3(128.3, 0, -21.9), -PI * 0.5, "work"],
	]
	regulars.append_array(s.root.get_meta("vice_market_regulars", []))
	for person in regulars:
		life.crowd.add(person[2], _look(nightlife_rng, nightlife_rng.randf() > 0.4, false), person[0], person[1])
	for person in s.root.get_meta("vice_hosts", []):
		var host: bool = person[2] == "talk"
		var guest = life.crowd.add(person[2], _look(nightlife_rng, host, host), person[0], person[1])
		guest.set_meta("occupation", "adult escort" if host else "customer")
	for i in 4:
		life.crowd.add(["promoter", "idle", "phone", "idle"][i], _look(nightlife_rng, i % 2 == 0, false),
			Vector3(75.2 + i * 1.3, 0, 20.4 - i * 0.27), -1.7 if i == 0 else 1.36)
	for person in s.root.get_meta("vice_row_customers", []):
		life.crowd.add(person[2], _look(nightlife_rng, nightlife_rng.randf()>0.46, false),person[0],person[1])
	_night_crowd(s, life, nightlife_rng)
	for guest in s.root.get_meta("vice_midnight_guests",[]):
		life.crowd.add(guest[2], _look(nightlife_rng, nightlife_rng.randf()>0.5, false),guest[0],guest[1])
	BuildClock.end()
	return life

# The moving things that must not be re-surfaced, and the node that drives everything.
static func start(s, life: Life) -> void:
	_train(s, life)
	var metro := Metro.transit(s, life.crowd)
	life.crowd.transit = metro
	s.root.add_child(metro)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xD20E
	_watch(s, life, rng)
	# Shadows from people, cars and drones cost far more than they show at night.
	for mesh: MeshInstance3D in life.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(life)

# The four music houses have a deep threshold, a clear central doorway and
# a high street wall. No post lands on the bar stools or the stage.
static func _marquee_club(s, c: Vector2, f: Vector2, title: String, hue: Color) -> void:
	var key := CLUBS.find(title)
	var frame := Architecture.Site.Facade.new(s.root,Vector3(c.x,0,c.y),_yaw(f))
	var black: StandardMaterial3D = s.m(Color("17131e"),0.22,0.76)
	var wine: StandardMaterial3D = s.m(Color("511a32") if key%2==0 else Color("312044"),0.13,0.78)
	var brass: StandardMaterial3D = s.m(Color("503020"),0.34,0.5)
	var light := _glow(s,hue,0.82)
	var bulb := _glow(s,Color("ffc079"),0.73)
	var window := _glow(s,Color("ed8642"),0.36)
	var h: float = [25,34,20,29][key]
	var side_pitch := 1.0 if key%2 else -1.0
	Architecture.mass(s,_foot(c,f,19.8,13.8),7.4,h,Architecture.Family.CLUB if key%2 else Architecture.Family.HOTEL,947+key,true)
	for side: float in [-1,1]:
		_part(s,c,f,side*3.2,side*9.4,6.15,7.0,0,6.0,black)
		var alley := Architecture.Site.Facade.new(s.root,frame.frame*Vector3(side*10.03,0,0),_yaw(f)+side*PI/2)
		_graffiti(s,alley,key*2+int(side>0),hue)
		var dx := side*6.33
		frame.panel(dx,2.72,7.04,5.73,4.91,0.14,wine)
		for k in 15:
			var x := dx+(k-7)*0.36
			var rise := 2.6+1.95*absf(cos(k*0.29))
			frame.panel(x,2.61,7.27,0.17,rise,0.47,brass if k%4==0 else black)
			frame.panel(x,2.61,7.52,0.055,rise-0.25,0.04,light if k%2 else bulb)
		frame.panel(dx,2.36,7.6,3.38,2.67,0.24,black)
		frame.panel(dx,2.36,7.75,3.08,2.35,0.09,wine)
		frame.sign_text("23:00" if side<0 else "B1 / 2F",Vector3(dx,2.78,7.83),0.52,Color("ffe8ba"))
		frame.sign_text("DOORS" if side<0 else "VIP LOUNGE",Vector3(dx,1.98,7.83),0.34,hue.lightened(0.4))
		# Velvet stage wings, fluted jambs and ceiling coves.
		for n in 8:
			frame.panel(side*(8.81-n*0.39),3.62,-6.12,0.43,6.65,0.38+0.34*(n%2),wine)
		for n in 4:
			frame.panel(side*(3.27+n*0.22),2.6,7.23-n*0.25,0.16,5.2,0.34,brass if n%2 else light)
			if side > 0:
				frame.panel(0,6.57,5-n*2.6,18.8,0.47,0.37,black)
				frame.panel(0,6.3,5-n*2.6,17.8,0.065,0.2,light)
		for n in 6:
			frame.panel(side*(2.9+0.58*n),5.36,8.2,0.36,0.26,2.95,black)
		frame.panel(dx,6.2,7.28,6.9,1.26,0.47,black)
		frame.sign_text(["BLUE HOUR","CATWALK","EDEN SOUND","NIGHT RADIO"][key] if side<0 else "LIVE   /   18+",Vector3(dx,6.2,7.57),0.54,hue.lightened(0.5))
		for n in range(3):
			frame.panel(side*8.76,10.7+3.5*n,7.33,1.9,3.27,0.67,black)
			frame.sign_text(["03","04","05"][n],Vector3(side*8.76,10.7+n*3.5,7.73),0.96,Color("ffc78b"))
	Architecture.screen(s,frame.frame*Vector3(0,3.7,-5.93),_yaw(f),Vector2(11.3,5.05),1,"","")
	# Faceted projecting marquee with a fan of lamps under the lip.
	for tier in 3:
		frame.panel(0,5.1+tier*0.24,8.31,11.0+tier*0.73,0.24,3.7-tier*0.43,black)
		frame.panel(0,5.13+tier*0.24,10.19-tier*0.215,11.0+tier*0.73,0.085,0.095,light if tier!=1 else bulb)
	for i in range(-8,9):
		for row in 3:
			frame.panel(i*0.61,4.92,7.7+row*1.01,0.105,0.09,0.13,bulb)
	frame.panel(0,7.96,7.52,20.4,2.23,1.45,black)
	frame.sign_text(title,Vector3(0,7.95,8.3),1.72,hue.lightened(0.34))
	for i in range(-15,16):
		frame.panel(i*0.64,6.98,8.29,0.11,0.11,0.12,bulb)
	# Stacked upper lounges behind a sawtooth wall of angled fins.
	for tier in 2:
		var y := 10.8+3.45*tier
		frame.panel(0,y,7.28,15.3,3.26,1.36,black)
		for i in range(-7,8):
			frame.panel(i,y,8.01,0.87,2.65,0.09,window if (i+tier+key)%5 in [0,1] else wine)
			frame.panel(i,y,8.28,0.14,3.18,0.45,brass,0.17*side_pitch)
		frame.panel(0,y-1.49,8.47,15.62,0.23,1.16,black)
		frame.panel(0,y-1.59,9.08,15.4,0.055,0.08,light)
	Architecture.screen(s,frame.frame*Vector3(0,19.75,7.92),_yaw(f),Vector2(14.2,7.1),[3,1,2,1][key],["NOIR","KITTEN FM","EDEN","VICE AUDIO"][key],"RESIDENTS   /   FRI - SUN",15)

static func _shop_rows(s, plan: Plan) -> void:
	var room := _plan(s,true)
	room.blocked.append(Rect2(-45,-188,85,32))
	room.blocked.append(Rect2(37,-21,9,10)) # clear the turn off the main strip
	room.blocked.append(Rect2(132,37,9,10)) # Phosphor to the club loading steps
	# These pedestrian approaches are also used outside the navigation
	# graph. Keep the direct lines clear of shops, stalls and service props.
	var market: Array = s.root.get_meta("vice_market_walk", [])
	for layout: Plan in [room,plan]:
		layout.blocked.append(Rect2(114,-25,39,10))
		if market.size()==3:
			var from: Vector3 = s.nav.mh_w
			for point: Vector3 in market:
				layout.paths.append([Vector2(from.x,from.z),Vector2(point.x,point.z)])
				from = point
	for item in s.pickups:
		var at: Vector3 = item.pos
		if at.y >= 0:
			room.points.append(Vector2(at.x,at.z))
	# Keep the street doors unobstructed and leave the full commuter apron.
	for pt in [Vector2(30,-53.5),Vector2(-90,34),Vector2(-149,19),Vector2(60,-157)]:
		room.blocked.append(Rect2(pt-Vector2(5,5),Vector2(10,10)))
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 0x4730
	var count := 0
	# Fronts follow the walking streets rather than facing the nearest wall.
	# Each line describes the centre of the row, outward normal and length.
	var rows := [
		[128,41,1,0,36],
		[152,64,0,-1,30], [-91,84,0,-1,32], [-52,85,0,-1,29], [58,88,0,-1,35], [92,14,0,-1,24], [-100,67,0,-1,34],
		[-45,66,0,1,29], [-139,55,-1,0,24], [-29,25,0,-1,24],
		[76,-39,-1,0,36], [-57,-110,0,1,32], [63,129,0,1,30],
		[-93,122,0,1,24], [105,-122,0,-1,28], [-211,93,1,0,27]]
	# The lane runs straight from the strip to Club Vice. A paired reservation
	# keeps the arch spanning two occupied fronts and the centre walkable.
	var lane_w := Vector2(18,-34.5)
	var lane_e := Vector2(36,-34.5)
	var west := _foot(lane_w,Vector2.RIGHT,24,7)
	var east := _foot(lane_e,Vector2.LEFT,24,7)
	if room.clear_for(west.grow(0.55)) and room.clear_for(east.grow(0.55)):
		for side in 2:
			var lot := west if side==0 else east
			var c := lane_w if side==0 else lane_e
			var face := Vector2.RIGHT if side==0 else Vector2.LEFT
			_bar_strip(s,c,face,side)
			room.blocked.append(lot.grow(3.0))
			plan.blocked.append(lot.grow(3.0))
		_lane_lights(s)
		room.blocked.append(Rect2(21,-51,12,40))
		plan.blocked.append(Rect2(21,-51,12,40))
		s.root.set_meta("vice_cabaret_count",8)
	else:
		push_warning("Vice District: missing cabaret row")
	for entry in rows:
		var c := Vector2(entry[0],entry[1])
		var normal := Vector2(entry[2],entry[3])
		var placed := false
		for length in [entry[4],18,13]:
			if placed:
				break
			for shift in [Vector2.ZERO,Vector2(0,2),Vector2(0,-2),Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4)]:
				var at := _at(c,normal,shift.x,shift.y)
				if _lease(s,plan,room,at,normal,length,count):
					count += 1
					placed = true
					break
	for attempt in 1100:
		if count>=36:
			break
		var at := Vector2(seed_rng.randf_range(-224,224),seed_rng.randf_range(-132,132))
		var normal := _to_road(room,at)
		if _lease(s,plan,room,at,normal,18 if attempt<450 else 12,count):
			count += 1
	s.root.set_meta("vice_shopping_rows",count)
	_night_markets(s, room, plan)

# Narrow double-fronted drinking houses fit the residual strips beside
# stair approaches and along the long market return. Reserve the solid core
# against the same route graph as the shops. The awnings shelter pedestrians.
static func _night_markets(s, room: Plan, plan: Plan) -> void:
	var sites: Array = []
	var guests: Array = []
	var choices := [
		[126,29,1,0], [126,51,1,0], [131,34,1,0], [126,64,1,0],
		[143,66,0,-1], [155,65,0,-1], [113,12,0,-1],
		[-67,66,0,-1], [-84,68,0,-1], [-101,65,0,-1], [-50,67,0,-1],
		[-111,40,1,0], [-69,38,0,1], [-87,84,0,-1], [-39,84,0,-1],
		[-105,94,0,1], [-80,95,0,1], [-61,94,0,1], [-45,95,0,1],
		[56,93,0,-1], [78,94,0,-1], [99,94,0,-1], [132,-154,0,1],
		[50,-159,0,1], [87,-159,0,1], [-76,-158,0,1], [-110,-158,0,1]]
	for spec in choices:
		var normal := Vector2(spec[2],spec[3])
		var centre := Vector2(spec[0],spec[1])
		var found := false
		for length in [14.0,9.0,5.2]:
			if found:
				break
			for shift in [0,2,-2,4,-4,6,-6,8,-8]:
				if found:
					break
				for lateral in [0,3,-3,6,-6]:
					var pos := _at(centre,normal,lateral,shift)
					var core := _foot(pos,normal,length,3.6)
					if not room.clear_for(core.grow(0.3)):
						continue
					if core.grow(1.5).has_point(Vector2(137,42)) or core.grow(1.5).has_point(Vector2(-56,61)):
						continue
					var key := sites.size()
					sites.append(pos)
					room.blocked.append(core.grow(3.6))
					plan.blocked.append(core.grow(3.6))
					_drinking_house(s,pos,normal,length,key,guests)
					found = true
					break
	if sites.has(Vector2(-81,68)):
		_after_hours(s,guests)
	s.root.set_meta("vice_midnight_bars",sites)
	s.root.set_meta("vice_midnight_guests",guests)

# A pedestrian cut between the rear stage wall and the north-facing bars.
# Suspended fabric spans the route with no posts in the walking aisle.
static func _after_hours(s, guests: Array) -> void:
	var frame := Architecture.Site.Facade.new(s.root, Vector3(-81,0,52))
	var metal: StandardMaterial3D = s.m(Color("231d28"),0.46,0.6)
	var wine: StandardMaterial3D = s.m(Color("862138"),0.06,0.76)
	var pavement: StandardMaterial3D = s.m(Color("30252c"),0.31,0.37)
	var amber := _glow(s,Color("ffb24e"),0.72)
	var crimson := _glow(s,Color("ff2542"),0.89)
	for row in 16:
		frame.panel(-1,0.009,0.5+row,9.3,0.016,0.97,pavement)
	for side: float in [-1,1]:
		frame.panel(-1+side*4.45,0.022,8,0.1,0.021,15.86,wine)
		var x := -0.68+side*2.35
		frame.panel(x,4.36,7.12,0.13,0.21,14.46,metal)
		frame.panel(x,4.65,7.12,2.59,0.082,14.4,wine if side<0 else metal,side*-0.19)
		for z in [0.14,14.04]:
			frame.panel(x,3.57,z,0.25,2.22,0.32,metal)
		for n in 8:
			var at := Vector3(-81+x,3.72,53+n*1.72)
			Builder.add_detail_cylinder(s.root,"Silk",at,0.29,0.32,0.76,amber if n%3==0 else crimson)
			Builder.add_detail_cylinder(s.root,"Cord",at+Vector3.UP*0.45,0.043,0.043,0.28,metal)
			Builder.add_detail_cylinder(s.root,"Foot",at-Vector3.UP*0.4,0.18,0.18,0.072,metal)
	for z in [0.6,3.9,7.2,10.5,13.8]:
		frame.panel(-0.68,4.48,z,7.69,0.1,0.12,metal)
		frame.panel(-0.68,4.92,z,2.34,0.09,1.57,wine)
	var blade := Architecture.Site.Facade.new(s.root,Vector3(-78.22,4.56,59),PI/2)
	blade.panel(0,0,0,9,1.22,0.23,metal)
	blade.sign_text("NIGHT   /   MARKET", Vector3(0,0,0.15),0.77,Color("ff9962"))
	blade.panel(0,-0.57,0.14,9,0.08,0.075,crimson)
	for n in 3:
		var seed_x := -85.3+4.1*n
		for k in 3:
			var p := Vector3(seed_x+cos(k*TAU/3),0.02,61+sin(k*TAU/3))
			guests.append([p,PI/2-k*TAU/3,"dance" if n!=1 else "talk"])
	for x in [-77.0,-74.6,-72.2,-69.8,-67.4,-65.0]:
		guests.append([Vector3(x,0,58.5+1.2*sin(x)),1.3+sin(x),"phone" if x<-75 else "dance"])

static func _drinking_house(s, at: Vector2, facing: Vector2, width: float, key: int, guests: Array) -> void:
	var half := width*0.5
	var cedar: StandardMaterial3D = s.m(Color("46252a"),0.13,0.77)
	var ink: StandardMaterial3D = s.m(Color("161520"),0.26,0.74)
	var warm := _glow(s,Color("ffab56"),0.69)
	var red := _glow(s,Color("ed334b") if key%3 else Color("df66ac"),0.73)
	var paper := _glow(s,Color("ffd8a1"),0.56)
	var names := ["VINYL","SOUR","RED HEN","YAKI","LATE FEE","TORO","KICK","HALF MOON","GINZA 9","UFO","KATSU","BEER"]
	_part(s,at,facing,-half,half,-0.44,0.44,0,4.57,cedar)
	_part(s,at,facing,-half,half,-1.8,1.8,0,1.03,ink)
	_part(s,at,facing,-half,half,-1.8,1.8,3.02,4.56,ink)
	var bays := maxi(1,roundi(width/4.6))
	var pitch := width/bays
	var height := 4.56+3.02*(key%3)
	if height>4.6:
		_part(s,at,facing,-half,half,-1.8,1.8,4.56,height,cedar)
	for face in [facing,-facing]:
		var yaw := _yaw(face)
		var f := Architecture.Site.Facade.new(s.root,Vector3(at.x,0,at.y),yaw)
		f.panel(0,0.021,3.07,width+0.25,0.04,2.54,cedar)
		f.panel(0,0.047,4.34,width+0.24,0.05,0.1,ink)
		f.panel(0,1.07,1.38,width,0.12,1.04,cedar)
		f.panel(0,3.13,2.45,width+0.15,0.13,2.73,ink)
		f.panel(0,3.01,3.71,width,0.084,0.11,red)
		f.panel(0,4.48,2.04,width,0.07,0.08,warm)
		for j in bays:
			var x := -half+pitch*(j+0.5)
			var id := (key*5+j+int(face!=facing)*3)%names.size()
			f.panel(x,1.98,0.48,pitch-0.23,1.87,0.073,ink)
			for k in 2:
				f.panel(x,1.27+0.69*k,0.78,pitch-0.31,0.078,0.56,cedar)
				for bottle in 8:
					var px := x+(bottle-3.5)*pitch*0.087
					var mat := warm if (bottle+j)%3 else red
					f.panel(px,1.51+0.69*k,0.77,0.16,0.39,0.14,mat)
					f.panel(px,1.74+0.69*k,0.77,0.073,0.12,0.078,mat)
			f.panel(x,3.83,1.86,pitch-0.13,1,0.24,cedar)
			f.sign_text(names[id],Vector3(x,3.85,2.02),0.57,Color("ffd5a1"))
			for edge: float in [-1,1]:
				var px := x+edge*(pitch/2-0.24)
				f.panel(px,2,1.57,0.14,2.03,0.22,cedar)
				var lamp: Vector3 = f.frame*Vector3(px,2.55,3.2)
				Builder.add_detail_cylinder(s.root,"Lantern",lamp,0.19,0.19,0.76,red if id%2 else paper)
				Builder.add_detail_cylinder(s.root,"Chain",lamp+Vector3.UP*0.44,0.026,0.026,0.25,ink)
				Builder.add_detail_cylinder(s.root,"Rim",lamp-Vector3.UP*0.38,0.16,0.16,0.058,ink)
			for floor_index in key%3:
				var y := 6.02+3.02*floor_index
				f.panel(x,y,1.86,pitch-0.38,2.15,0.15,ink)
				for pane in 5:
					f.panel(x+(pane-2)*(pitch-0.65)/5,y,1.97,(pitch-0.86)/5,1.82,0.12,paper if (id+floor_index)%2 else cedar)
				f.panel(x,y-1,2.2,pitch,0.15,1.13,ink)
				f.panel(x,y-0.15,2.73,pitch,0.076,0.085,ink)
				for rail in 8:
					f.panel(x+(rail-3.5)*pitch/8,y-0.59,2.72,0.05,0.84,0.07,ink)
			if face==facing and j==0:
				for n in 2:
					guests.append([f.frame*Vector3(x+1.33*n-0.6,0.04,2.54+n*0.31),yaw+0.55-1.19*n,"talk" if n else "smoke"])
		f.panel(0,height+0.11,1.09,width+0.45,0.22,2.38,ink)
		var pitch_roof := f.frame*Transform3D(Basis(Vector3.RIGHT,0.34),Vector3(0,height+0.59,1.07))
		Builder.add_detail(s.root,"Tin",pitch_roof.origin,Vector3(width+0.62,0.14,2.45),cedar,pitch_roof.basis.get_euler())
		for n in range(1,int(width*2)):
			var rib := pitch_roof*Vector3(-half+n*0.5,0.086,0)
			Builder.add_detail(s.root,"RoofFold",rib,Vector3(0.044,0.068,2.47),ink,pitch_roof.basis.get_euler())
		var end := Architecture.Site.Facade.new(s.root,f.frame*Vector3(half,0,0),yaw+PI/2)
		end.panel(0,2.07,0,3.58,2.1,0.12,cedar)
		end.panel(0,3.81,0.06,3.59,0.92,0.18,ink)
		end.sign_text("BAR   /   24H",Vector3(0,3.81,0.17),0.4,Color("ff9664"))
		Architecture.throw_up(s.root,end.frame*Vector3(0,1.83,0.12),yaw+PI/2,3.42,key)


static func _lease(s, plan: Plan, room: Plan, centre: Vector2, facing: Vector2, width: float, key: int) -> bool:
	var lot := _foot(centre,facing,width,7.0)
	if not room.clear_for(lot.grow(0.55)):
		return false
	var apron := _foot(centre+facing*1.3,facing,width+3,11)
	room.blocked.append(apron.grow(1.65))
	plan.blocked.append(apron)
	var dark: StandardMaterial3D = s.m(Color("191923"),0.18,0.77)
	var timber: StandardMaterial3D = s.m(Color("5b3525"),0.13,0.72)
	var tile: StandardMaterial3D = s.m(Color("201e25"),0.11,0.68)
	var zinc: StandardMaterial3D = s.m(Color("242128"),0.32,0.58)
	var tungsten := _glow(s,Color("ffc376"),0.71)
	var origin := Vector3(centre.x,0,centre.y)
	var yaw := _yaw(facing)
	var frame := Architecture.Site.Facade.new(s.root,origin,yaw)
	if key < 15:
		var customers: Array = s.root.get_meta("vice_row_customers", [])
		for n in 2:
			var spot := _at(centre,facing,-width*0.24+n*1.41,4.48+n*0.36)
			customers.append([Vector3(spot.x,0,spot.y),yaw+0.18 if n==0 else yaw+1.18,"idle" if n==0 else "phone"])
		s.root.set_meta("vice_row_customers",customers)
	var bays := maxi(2,roundi(width/5.7))
	var pitch := width/bays
	var names := ["KUSHI 08","MOTH BAR","RAMEN","KOBALT","TAPE CLUB","NIGHT OWL","YUZU","HOT WIRE","LOAN 99","BEER HALL","SHIO","TAXI FM"]
	# Recessed display bays with a continuous upper walkway. Roof, return
	# walls and the shop cores are solid. Shelves stay behind the counter.
	_part(s,centre,facing,-width/2,width/2,-3.5,1.96,0,4.1,dark)
	_part(s,centre,facing,-width/2,width/2,1.96,3.5,0,1.02,timber)
	_part(s,centre,facing,-width/2,width/2,-3.5,3.5,3.77,4.1,zinc)
	frame.panel(0,0.017,4.78,width+0.8,0.031,2.56,tile)
	frame.panel(0,0.045,6.05,width+0.75,0.066,0.14,zinc)
	frame.panel(0,1.04,2.86,width,0.12,1.95,dark)
	for n in bays:
		var x := -width/2+(n+0.5)*pitch
		var use := (key*5+n)%names.size()
		var hue: Color = [Color("db3926"),Color("355573"),Color("d58839"),Color("196564")][use%4]
		var cloth: StandardMaterial3D = s.m(hue,0,0.84)
		var glow := _glow(s,hue.lightened(0.27),0.8)
		var h := 7.3+3.16*((key+n*7)%4)
		_part(s,centre,facing,x-pitch/2,x+pitch/2,-3.49,3.45,4.1,h,tile if use%2 else timber)
		frame.panel(x,2.34,2.02,pitch-0.22,2.48,0.1,dark)
		for k in 3:
			frame.panel(x,1.51+k*0.59,2.24,pitch-0.28,0.09,0.5,zinc)
			for item in 7:
				var px := x+(item-3)*pitch/8
				frame.panel(px,1.74+k*0.59,2.25,0.31,0.37,0.23,[timber,cloth,tile,tungsten][(item+k+use)%4])
		for sign_x: float in [-1,1]:
			frame.panel(x+sign_x*(pitch/2-0.1),2.28,3.26,0.2,3.04,0.31,timber)
			var lamp: Vector3 = frame.frame*Vector3(x+sign_x*(pitch/2-0.56),2.74,3.85)
			Builder.add_detail_cylinder(s.root,"Paper",lamp,0.18,0.23,0.62,tungsten if n%2 else glow)
			Builder.add_detail_cylinder(s.root,"Tie",lamp+Vector3.UP*0.47,0.032,0.032,0.39,dark)
		frame.panel(x,3.51,3.92,pitch,0.21,2.7,cloth)
		frame.panel(x,3.21,5.2,pitch-0.07,0.5,0.14,cloth)
		frame.panel(x,3.12,4.86,pitch-0.36,0.065,0.09,tungsten)
		frame.panel(x,4.14,4.42,pitch-0.04,1.04,0.32,dark)
		frame.panel(x,4.63,4.48,pitch-0.06,0.086,0.34,glow)
		frame.sign_text(names[use],Vector3(x,4.15,4.61),0.55,Color("ffdfad"))
		for y in range(6,int(h),3):
			frame.panel(x,y,3.52,pitch-0.53,1.94,0.21,dark)
			for j in 4:
				frame.panel(x+(j-1.5)*(pitch-0.7)/4,y,3.65,(pitch-0.94)/4,1.63,0.065,tungsten if (key+n+y)%5==0 else tile)
			frame.panel(x,y-0.97,3.95,pitch,0.18,1.13,zinc)
			frame.panel(x,y-0.18,4.46,pitch,0.078,0.09,dark)
			for j in 7:
				frame.panel(x+(j-3)*pitch/7,y-0.59,4.46,0.045,0.83,0.055,dark)
		frame.panel(x,h,0,pitch+0.04,0.24,7.45,zinc)
		if use%3==0:
			var tank: Vector3 = frame.frame*Vector3(x,h+1.24,-1.2)
			Builder.add_detail_cylinder(s.root,"Cistern",tank,1.21,1.21,2.45,timber)
			for band in [-0.98,0.1,1.03]:
				Builder.add_detail_cylinder(s.root,"Band",tank+Vector3.UP*band,1.25,1.25,0.11,dark)
			Builder.add_detail_cylinder(s.root,"Cap",tank+Vector3.UP*1.54,0.14,1.35,0.66,zinc)
		elif use%3==1:
			for side: float in [-1,1]:
				frame.panel(x+side*pitch*0.25,h+0.55,0,pitch*0.54,0.21,7.38,dark,-side*atan(2.0/pitch))
			frame.panel(x,h+1.07,0,0.19,0.22,7.42,cloth)
		else:
			frame.panel(x,h+0.54,-1.15,2.8,1.12,2.04,dark)
			for k in 5:
				frame.panel(x,h+0.22+k*0.17,-0.08,2.61,0.075,0.1,zinc)
		if n==0 or n==bays-1:
			var blade := Architecture.Site.Facade.new(s.root,frame.frame*Vector3(x,6.6,5.4),yaw+PI/2)
			blade.panel(0,0,0,1.38,3.78,0.28,cloth)
			for offset in [-1.56,0.3]:
				blade.panel(0.94,offset,0,2.08,0.15,0.17,dark)
			for side: float in [-1,1]:
				var face := Architecture.Site.Facade.new(s.root,blade.frame.origin,yaw+side*PI/2)
				face.sign_text("B\nA\nR" if use%2 else "2\n4\nH",Vector3(0,0,0.155),0.73,Color("ffe3af"))
		# Shuttered receiving bay on the service lane.
		frame.panel(x,1.63,-3.53,pitch-0.6,3.22,0.13,zinc)
		for k in 10:
			frame.panel(x,0.28+k*0.3,-3.62,pitch-0.75,0.045,0.08,dark)
		frame.panel(x,3.38,-3.91,pitch-0.44,0.16,1.06,tile)
		frame.panel(x,3.29,-4.23,1.72,0.05,0.07,tungsten)
		frame.panel(x+pitch*0.42,h/2,-3.67,0.14,h,0.17,zinc)
		for end: float in [-1,1]:
			if (end<0 and n==0) or (end>0 and n==bays-1):
				var turn := Architecture.Site.Facade.new(s.root,frame.frame*Vector3(end*width/2,0,0),yaw+end*PI/2)
				for k in 7:
					turn.panel(-3+k,h/2,0.13,0.22,h,0.34,dark)
				turn.panel(0,4,0.34,6.42,2.91,0.32,cloth)
				turn.sign_text(names[use],Vector3(0,4.26,0.53),0.73,Color("ffeab5"))
				turn.sign_text("OPEN   /   18 - 05",Vector3(0,3.44,0.53),0.31,Color("ffeab5"))
	return true

# Cabaret fronts share a party wall and an upper gallery. Each has a
# recessed stage and a street-level apron. The central lane is never gated.
static func _bar_strip(s, c: Vector2, facing: Vector2, bank: int) -> void:
	var yaw := _yaw(facing)
	var front := Architecture.Site.Facade.new(s.root,Vector3(c.x,0,c.y),yaw)
	var ink: StandardMaterial3D = s.m(Color("110c15"),0.22,0.64)
	var tile: StandardMaterial3D = s.m(Color("2d202d"),0.16,0.77)
	var brass: StandardMaterial3D = s.m(Color("804231"),0.33,0.47)
	var glow := _glow(s,Color("ffa65e"),0.94)
	var names := ["HONEY TRAP","BANG BANG","RED FOX","ROOM 09","PINK TIGER","GOGO 66","BAD LUCK","KISS KISS"]
	var palette := [Color("ff2047"),Color("f22d91"),Color("ff5530"),Color("b868ed")]
	_part(s,c,facing,-12,12,-3.5,-2.85,0,5.4,ink)
	_part(s,c,facing,-12,12,-3.5,3.5,5,5.4,tile)
	for j in 5:
		var x := -12.0+j*6
		_part(s,c,facing,x-0.095,x+0.095,-2.85,3.32,0,5,ink)
		front.panel(x,2.54,3.4,0.28,5.04,0.27,brass)
		front.panel(x,2.61,3.57,0.056,4.66,0.09,glow)
	for j in 4:
		var idx := j+4*bank
		var x := j*6.0-9.0
		var hue: Color = palette[(j+bank)%4]
		var tube := _glow(s,hue,0.87)
		var velvet: StandardMaterial3D = s.m(hue.darkened(0.72),0.03,0.84)
		var h := 10.6+3.1*posmod(j*3+bank,4)
		_part(s,c,facing,x-3,x+3,-3.5,3.45,5.4,h,velvet)
		_part(s,c,facing,x-2.8,x+2.8,-2.86,0.66,0,0.4,ink)
		front.panel(x,0.31,0.7,5.61,0.075,0.057,tube)
		front.panel(x,0.05,1.97,5.55,0.04,2.46,tile)
		front.panel(x,2.44,-2.75,5.62,4.75,0.11,velvet)
		# Ribbed velvet curtains frame a small stage. Alternating bars have
		# sunbursts and backlit concentric rings.
		for side: float in [-1,1]:
			for k in 5:
				front.panel(x+side*(2.77-0.19*k),2.43,-2.47,0.21,4.48,0.37+0.19*(k%2),velvet if k%2 else ink)
			var rod: Vector3 = front.frame*Vector3(x+side*1.87,2.58,-0.65)
			Builder.add_detail_cylinder(s.root,"Chrome",rod,0.047,0.047,4.4,brass)
			front.panel(x+side*2.68,2.5,3.38,0.075,4.91,0.14,tube)
			front.panel(x+side*2.67,1.05,2.08,0.44,2.1,1.37,ink)
			for k in 3:
				front.panel(x+side*2.67,0.65+k*0.27,2.8,0.41,0.055,0.058,brass)
		for k in 16:
			var a := k*TAU/16
			var radius := 1.48 if j%2 else 1.25+0.21*(k%2)
			front.panel(x+radius*cos(a),2.56+radius*sin(a),-2.28,0.68,0.081,0.11,tube,a+PI/2 if j%2 else a)
		front.sign_text("18+" if idx%2 else "GO GO",Vector3(x,2.81,-2.12),0.54,Color("ffcd8d"))
		front.panel(x,4.15,3.94,5.95,0.24,2.5,ink)
		front.panel(x,4.85,5.09,5.95,1.42,0.24,ink)
		front.sign_text(names[idx],Vector3(x,4.9,5.25),0.73,hue.lightened(0.65))
		for y in [4.19,5.57]:
			front.panel(x,y,5.25,5.98,0.072,0.08,tube)
		for n in range(12):
			front.panel(x-2.64+n*0.48,4.01,5.08,0.108,0.09,0.115,glow)
		for y in range(7,int(h),3):
			front.panel(x,y,3.53,5.32,2.42,0.18,ink)
			for k in 6:
				front.panel(x-2.1+k*0.84,y,3.65,0.75,2.09,0.09,velvet if k%3 else tube)
			front.panel(x,y-1.12,4.1,5.99,0.21,1.76,ink)
			front.panel(x,y-0.23,4.88,5.96,0.09,0.12,brass)
			for k in 10:
				front.panel(x-2.7+k*0.6,y-0.66,4.88,0.04,0.92,0.08,brass)
		front.panel(x,h,0,6,0.22,7.61,ink)
		var blade_pos: Vector3 = front.frame*Vector3(x+2.39,7.93,5.15)
		for end: float in [-1,1]:
			var blade := Architecture.Site.Facade.new(s.root,blade_pos,yaw+end*PI/2)
			if end>0:
				blade.panel(0,0,0,1.78,4.46,0.25,ink)
				blade.panel(-0.84,0,0,0.091,4.46,0.29,tube)
				for y in [-1.9,1.9]:
					blade.panel(1.13,y,0,1.65,0.15,0.18,brass)
			blade.sign_text("G\nO\nG\nO" if idx%2 else "B\nA\nR",Vector3(0,0,0.16),0.77,hue.lightened(0.48))
		var rear := Architecture.Site.Facade.new(s.root,front.frame*Vector3(x,0,-3.56),yaw+PI)
		for slat in 15:
			rear.panel(0,0.13+slat*0.18,0.03,5.61,0.145,0.13,tile)
		_graffiti(s,rear,idx,hue)
		for z in [0.0,2.0]:
			front.panel(x,4.84,z,4.65,0.12,0.19,tube)
	for edge: float in [-1,1]:
		var end := Architecture.Site.Facade.new(s.root,front.frame*Vector3(edge*12.14,0,0),yaw+edge*PI/2)
		_graffiti(s,end,bank+2,Color("fb264a"))
		end.panel(0,3.8,0.04,6.92,0.93,0.21,ink)
		end.sign_text("GO GO   /   OPEN LATE",Vector3(0,3.8,0.19),0.44,Color("ffac6c"))

static func _graffiti(s, face, idx: int, hue: Color) -> void:
	var at: Vector3 = face.frame.origin
	var yaw := atan2(face.frame.basis.z.x,face.frame.basis.z.z)
	Architecture.tag(s,at+face.frame.basis.z*0.18+Vector3.UP*1.46,yaw,Vector2(5.6,2.87),hue,452+idx)
	Architecture.tag(s,at+face.frame.basis.z*0.21+Vector3.UP*1.37,yaw,Vector2(4.8,2.35),Color("66bfc0"),891+idx,-1)
	var ink: StandardMaterial3D = s.m(Color("100b11"))
	var paint := _glow(s,Color("ffdf96"),0.55)
	var text: String = ["EAT THE RICH","NO RENT","SINNER","VICE CITY LIMITS","LUST","NO GODS","BITE BACK","KISS OF DEBT"][idx%8]
	var label := _text(s,text,face.frame*Vector3(0,1.43,0.25),yaw,Color("ffd478"),0.54)
	label.basis = face.frame.basis*Basis(Vector3.BACK,0.13)
	face.panel(0,2.97,0.17,5.84,0.32,0.54,ink)
	face.panel(0,2.78,0.31,2.81,0.042,0.12,paint)
	for k in 6:
		face.panel(-2.34+0.18*k,2.02+0.08*(k%3),0.22,0.31,0.44,0.024,paint if k%3==0 else ink,0.29*(k%3-1))

static func _lane_lights(s) -> void:
	var gate := Architecture.Site.Facade.new(s.root,Vector3(27,0,-22.12))
	var ink: StandardMaterial3D = s.m(Color("200d1a"),0.23,0.7)
	var red := _glow(s,Color("ff153b"),0.89)
	var warm := _glow(s,Color("ffb963"),1.18)
	gate.panel(0,6.45,0,14.95,2.1,0.52,ink)
	gate.sign_text("R U B Y    R O W",Vector3(0,6.56,0.3),1.21,Color("ff4968"))
	for edge: float in [-1,1]:
		gate.panel(0,6.45+edge,0.3,15.19,0.11,0.13,red)
		gate.panel(edge*6.02,3.12,0,0.26,6.24,0.36,ink)
		gate.panel(edge*6.02,3.12,0.22,0.081,6.24,0.09,red)
		for k in 10:
			gate.panel(edge*(4.94+k*0.23),6.49,0.32,0.12,0.12,0.11,warm)
	for row in 5:
		var z := -24.4-5.1*row
		for n in range(-7,8):
			var x := 0.72*n
			var y := 5.32+0.035*x*x
			gate.panel(x,y,z+22.12,0.79,0.049,0.058,ink,atan(0.07*x))
			if n%2==0:
				var at := Vector3(27+x,y-0.33,z)
				Builder.add_detail_cylinder(s.root,"Ruby",at,0.19,0.24,0.58,red if (row+n)%3 else warm)
				for dy in [-0.29,0.29]:
					Builder.add_detail_cylinder(s.root,"Ring",at+Vector3.UP*dy,0.158,0.158,0.061,ink)
		for sign_x: float in [-1,1]:
			gate.panel(4.82*sign_x,0.015,z+22.12,1.24,0.024,5.09,ink)
			gate.panel(4.37*sign_x,0.04,z+22.12,0.064,0.014,5.06,red)

static func _night_crowd(s, life: Life, rng: RandomNumberGenerator) -> void:
	var crowd := func(at: Vector2,y: float,yaw: float,role: String,stage := false) -> void:
		var female := stage or rng.randf()<0.54
		var guest = life.crowd.add(role,_look(rng,female,stage),Vector3(at.x,y,at.y),yaw)
		guest.set_meta("nightlife",true)
	for entry in s.root.get_meta("vice_dance_floors",[]):
		var c: Vector2 = entry[0]
		var f: Vector2 = entry[1]
		for side: float in [-1,1]:
			for offset in [Vector2(1.54,0.31), Vector2(2.81,0.65), Vector2(4.37,0.25),
					Vector2(1.61,2.18), Vector2(4.86,3.17), Vector2(3.53,1.91), Vector2(2.85,3.12)]:
				var spot := _at(c,f,side*offset.x,offset.y)
				crowd.call(spot,0,_yaw(f)+rng.randf_range(-0.84,0.84),"dance")
			crowd.call(_at(c,f,side*3.94,8.33),0,_yaw(f)+side*1.09,"promoter")
			crowd.call(_at(c,f,side*5.44,8.97),0,_yaw(f)-side*1.17,"talk")
	if s.root.get_meta("vice_cabaret_count",0)>0:
		for side: float in [-1,1]:
			for k in 4:
				var z := -43.5+k*6
				var yaw := -side*PI/2
				crowd.call(Vector2(27+side*9.41,z),0.4,yaw+PI,"dance",true)
				crowd.call(Vector2(27+side*7.4,z-0.83),0.09,yaw,"dance")
				crowd.call(Vector2(27+side*6.51,z+0.98),0.09,yaw+0.43,"dance")
				crowd.call(Vector2(27+side*4.42,z-1.36),0.05,yaw-0.6,"dance" if k%2 else "talk")
				crowd.call(Vector2(27+side*3.38,z+1.78),0,yaw-0.84,"dance")
				crowd.call(Vector2(27+side*3.46,z+0.28),0,yaw+0.62,"smoke" if k%2 else "promoter")
	# The dance pit surrounds Afterlife's cover islands with clear crossing aisles.
	for centre in [Vector2(65,44), Vector2(65,52), Vector2(74,44), Vector2(74,52), Vector2(83,45), Vector2(83,51)]:
		var phase := rng.randf() * TAU
		for k in 5:
			var direction := Vector2.from_angle(phase + k * TAU / 5)
			var spot: Vector2 = centre + direction * rng.randf_range(1.12, 1.65)
			crowd.call(spot,0,_yaw(direction) + rng.randf_range(-0.58,0.58),"dance")
