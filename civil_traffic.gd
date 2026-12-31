extends Node3D
# Ambient civilian traffic: ordinary cars driving a map's own lanes. They are scenery that behaves:
# solid, never enterable, not in the vehicle manager, not fighters, no score. The playable vehicles
# (arena_vehicles.gd) and the older two-driver traffic_director.gd are separate; a map that has this
# leaves the director without drivers.
#
# A map turns it on from its arena_info:
#   "civil_traffic": {
#     "routes":    [CivilTraffic.lane([corner, corner, ...], corner radius), ...]   closed loops
#     "crossings": [[centre, radius], ...]      where routes meet: one stream at a time
#     "cars": 18, "speed": 9.0, "night": 0.6    how many, how fast (m/s), the share out after dark
#   }
# Off in races, Zombie Apocalypse and Invasion. In a room the host drives and sends where each car is
# along its lane; everyone else follows that.

const ART := "res://art/traffic/%s"
const SCALE := 0.74
# model, liveries, half width, half length, height, how often. The nose of a model is +Z.
const KINDS := [
	["sedan", ["car5.png", "car5_green.png", "car5_grey.png"], 5],
	["hatchback", ["car.png", "car_blue.png", "car_gray.png", "car_red.png"], 4],
	["taxi", ["car5_taxi.png"], 3],
	["minivan", ["car7.png", "car7_brown.png", "car7_green.png", "car7_grey.png"], 3],
	["van", ["car8.png", "car8_grey.png", "car8_mail.png"], 3],
	["compact", ["car3.png", "car3_red.png", "car3_yellow.png"], 3],
	["utility", ["car4.png", "car4_grey.png", "car4_lightorange.png"], 2],
	["coupe", ["car2.png", "car2_black.png", "car2_red.png"], 2]]
const STEP := 1.0           # metres between a lane's points
const ACCEL := 2.6
const BRAKE := 7.0
const GAP := 2.6            # left between bumpers
const SWING := -2.9         # how far out a car pulls to pass something parked in its lane
const FAR := 120.0          # nobody this near sees a car come or go
const VOICES := 4
const CLOSE := 90.0         # a car further than this from everybody is driven every fourth step

# A car. It is solid; shooting it only frightens the driver.
class Car extends AnimatableBody3D:
	var alive := false       # not a target: crosshairs and bots ignore it
	var traffic
	var number := 0
	var route := 0
	var s := 0.0             # metres along its lane
	var v := 0.0
	var side := 0.0          # how far it has pulled out, metres
	var pull := 0.0          # and how far it means to
	var pace := 1.0
	var half := 2.3
	var stuck := 0.0
	var flee := 0.0
	var honked := 0.0
	var out := true
	var braking := false
	var block: Array = [INF, false]   # what _clear last said, looked at in turns
	var owed := 0.0          # time it has not been driven for yet, while it is far from everybody
	var far := false
	var told := -1.0         # the host's word on `s`
	var lamps: Array = []    # head, tail, beam
	func civilian_hurt(_amount: int, _origin: Vector3, _head := false) -> void:
		flee = 6.0
		if honked <= 0.0:
			traffic.honk(self)

static var _shapes := {}
static var _skins := {}

var game
var config := {}
var lanes: Array = []        # {points, length, limit, zones}
var cars: Array = []
var held: Array = []         # by crossing: the cars inside it
var clash: Array = []        # by crossing: {[route, route]: true} where two lanes would touch
var running := true
var dark := 0.0
var weather          # the map's DistrictWeather, once it is there
var wait := 0.0
var clock := 0.0
var voices: Array = []
var horn: AudioStreamPlayer3D
var head_lit: StandardMaterial3D
var tail_dim: StandardMaterial3D
var tail_lit: StandardMaterial3D
var beam: StandardMaterial3D

# ---------------------------------------------------------------- lanes
# A closed loop through `corners`, each rounded to `radius`, as points a metre apart.
static func lane(corners: Array, radius: float) -> PackedVector3Array:
	var raw := PackedVector3Array()
	var count := corners.size()
	for i in count:
		var at: Vector3 = corners[i]
		var from := (corners[posmod(i - 1, count)] - at) as Vector3
		var to := (corners[(i + 1) % count] - at) as Vector3
		var r := minf(radius, minf(from.length(), to.length()) * 0.49)
		var a := at + from.normalized() * r
		var b := at + to.normalized() * r
		for k in 9:
			var t := k / 8.0
			raw.append(a.lerp(at, t).lerp(at.lerp(b, t), t))
	var points := PackedVector3Array()
	var left := 0.0
	for i in raw.size():
		var a := raw[i]
		var b := raw[(i + 1) % raw.size()]
		var long := a.distance_to(b)
		while left < long:
			points.append(a.lerp(b, left / long))
			left += STEP
		left -= long
	return points

const GRID := 32.0

func setup(to_game, settings: Dictionary) -> void:
	game = to_game
	config = settings
	var crossings: Array = config.get("crossings", [])
	var cruise: float = config.get("speed", 9.0)
	# Crossings by the square of ground they reach, so a whole city of lanes asks only about its own.
	var grid := {}
	for z in crossings.size():
		var at: Vector3 = crossings[z][0]
		var reach: float = crossings[z][1]
		for x in range(floori((at.x - reach) / GRID), floori((at.x + reach) / GRID) + 1):
			for y in range(floori((at.z - reach) / GRID), floori((at.z + reach) / GRID) + 1):
				var cell := Vector2i(x, y)
				if not grid.has(cell): grid[cell] = []
				grid[cell].append(z)
	var near: Array = []      # per crossing: lane -> its points inside
	for z in crossings.size(): near.append({})
	for points: PackedVector3Array in config.routes:
		var n := points.size()
		var limit := PackedFloat32Array()
		limit.resize(n)
		for i in n:
			var a := (points[(i + 4) % n] - points[i]).normalized()
			var b := (points[(i + 8) % n] - points[(i + 4) % n]).normalized()
			limit[i] = lerpf(cruise * 1.25, 4.2, clampf(a.angle_to(b) / 0.5, 0.0, 1.0))
		# Slow before the bend, not in it.
		for turn in 2:
			for i in range(n - 1, -1, -1):
				limit[i] = minf(limit[i], sqrt(limit[(i + 1) % n] ** 2 + 2.0 * BRAKE * 0.45 * STEP))
		var zones: Array = []
		var hit := {}
		for i in n:
			var p := points[i]
			for z: int in grid.get(Vector2i(floori(p.x / GRID), floori(p.z / GRID)), []):
				if p.distance_to(crossings[z][0]) < crossings[z][1]:
					if not hit.has(z): hit[z] = {}
					hit[z][i] = true
		var order: Array = hit.keys()
		order.sort()
		for z: int in order:
			var inside: Dictionary = hit[z]
			near[z][lanes.size()] = inside.keys().map(func(i): return points[i])
			for i: int in inside:
				if not inside.has(posmod(i - 1, n)):
					var j := 0
					while inside.has((i + j) % n) and j < n:
						j += 1
					zones.append([float(i), float(j), z])
		lanes.append({"points": points, "length": float(n), "limit": limit, "zones": zones})
	for z in crossings.size():
		held.append([])
		clash.append({})
		for a: int in near[z]:
			for b: int in near[z]:
				if b > a and _touch(near[z][a], near[z][b]):
					clash[z][Vector2i(a, b)] = true
	_materials()
	_fill()
	horn = AudioStreamPlayer3D.new()
	horn.stream = load(ART % "horn.ogg")
	horn.bus = "SFX"
	horn.unit_size = 7.0
	horn.max_distance = 90.0
	add_child(horn)
	for k in VOICES:
		var voice := AudioStreamPlayer3D.new()
		var loop: AudioStreamOggVorbis = load(ART % "engine.ogg").duplicate()
		loop.loop = true
		voice.stream = loop
		voice.bus = "SFX"
		voice.unit_size = 4.0
		voice.max_distance = 45.0
		voice.volume_db = -9.0
		add_child(voice)
		voices.append(voice)

func _touch(a: Array, b: Array) -> bool:
	for p: Vector3 in a:
		for q: Vector3 in b:
			if p.distance_squared_to(q) < 7.0:
				return true
	return false

func _materials() -> void:
	var made := func(colour: Color, energy: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = energy
		return m
	head_lit = made.call(Color("fff0cf"), 0.2)
	tail_dim = made.call(Color("7a1414"), 0.25)
	tail_lit = made.call(Color("ff2a1c"), 2.4)
	# A cone of light that has faded out before every edge of its quad.
	var picture := Image.create(48, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		var out := 1.0 - (y + 0.5) / 96.0      # 0 at the bumper, 1 at the far end
		var wide := lerpf(0.55, 0.98, out)
		for x in 48:
			var across := absf((x + 0.5) / 24.0 - 1.0) / wide
			var a := (1.0 - smoothstep(0.15, 1.0, across)) * (1.0 - smoothstep(0.15, 1.0, out)) * smoothstep(0.0, 0.06, out)
			picture.set_pixel(x, y, Color(1, 1, 1, a))
	var fade := ImageTexture.create_from_image(picture)
	beam = StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.disable_fog = true
	beam.albedo_texture = fade
	beam.albedo_color = Color(1.0, 0.9, 0.7, 0.0)

# Which car is which comes from its number, so every machine in a room has the same street.
func _fill() -> void:
	var bag: Array = []
	for k in KINDS.size():
		for n in KINDS[k][2]:
			bag.append(k)
	var total := 0.0
	for l: Dictionary in lanes:
		total += l.length
	var count: int = config.get("cars", 12)
	for i in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + i * 37
		var car := Car.new()
		car.traffic = self
		car.number = i
		car.name = "CivilCar%d" % i
		car.pace = rng.randf_range(0.86, 1.12)
		# Spread by metres of lane, so a long loop carries more of them.
		var at := (i + 0.5) / count * total
		while at > lanes[car.route].length:
			at -= lanes[car.route].length
			car.route += 1
		car.s = at
		_body(car, KINDS[bag[(i * 7 + 3) % bag.size()]], rng)
		add_child(car)
		cars.append(car)
		_place(car, 0.0)

func _body(car: Car, kind: Array, rng: RandomNumberGenerator) -> void:
	var name: String = kind[0]
	var mesh: Mesh = load(ART % (name + ".obj"))
	var picture: String = kind[1][rng.randi() % kind[1].size()]
	if not _skins.has(picture):
		var skin := StandardMaterial3D.new()
		skin.albedo_texture = load(ART % picture)
		skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		skin.roughness = 0.55
		skin.metallic_specular = 0.4
		skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		_skins[picture] = skin
	var bounds := mesh.get_aabb()
	var size := bounds.size * SCALE
	car.half = size.z * 0.5
	car.collision_layer = 1
	car.collision_mask = 0
	car.sync_to_physics = false
	var shape := CollisionShape3D.new()
	if not _shapes.has(name):
		var box := BoxShape3D.new()
		box.size = Vector3(size.x - 0.1, size.y * 0.86, size.z)
		_shapes[name] = box
	shape.shape = _shapes[name]
	shape.position.y = size.y * 0.5
	car.add_child(shape)
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	shell.material_override = _skins[picture]
	shell.rotation.y = PI
	shell.scale = Vector3.ONE * SCALE
	shell.position = Vector3(bounds.get_center().x * SCALE, 0, bounds.get_center().z * SCALE)
	car.add_child(shell)
	for spec: Array in [[-car.half - 0.015, head_lit, 0.3, 0.17], [car.half + 0.015, tail_dim, 0.32, 0.13]]:
		for d in [-1.0, 1.0]:
			var lamp := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(spec[2], spec[3], 0.05)
			lamp.mesh = box
			lamp.material_override = spec[1]
			lamp.position = Vector3(d * (size.x * 0.5 - 0.36), 0.62, spec[0])
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			car.add_child(lamp)
			if spec[0] > 0.0:
				car.lamps.append(lamp)
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.0, 11.0)
	pool.mesh = plane
	pool.material_override = beam
	pool.position = Vector3(0, 0.09, -car.half - 5.4)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.visible = false
	car.add_child(pool)
	car.lamps.append(pool)

# ---------------------------------------------------------------- where things are
func spot(route: int, s: float) -> Vector3:
	var points: PackedVector3Array = lanes[route].points
	var n := points.size()
	var i := floori(s)
	return points[posmod(i, n)].lerp(points[posmod(i + 1, n)], s - i)

# Both axles stand on the lane, so a car cuts its corners as a car does.
func _place(car: Car, delta: float) -> void:
	var nose := spot(car.route, car.s + car.half * 0.6)
	var tail := spot(car.route, car.s - car.half * 0.6)
	var way := (nose - tail).normalized()
	var right := way.cross(Vector3.UP)
	var before := car.side
	car.side = move_toward(car.side, car.pull, delta * clampf(car.v * 0.35, 0.0, 1.6))
	var lean := atan2(car.side - before, maxf(car.v * delta, 0.02)) if delta > 0.0 else 0.0
	car.global_transform = Transform3D(Basis.looking_at(way) * Basis(Vector3.UP, -clampf(lean, -0.3, 0.3)), (nose + tail) * 0.5 + right * car.side)

func wanted() -> bool:
	return not (game.race.active or game.invasion.active or (game.zombie.active and game.arena_choice != MapCatalog.Z_HOG))

func reset() -> void:
	for car: Car in cars:
		car.flee = 0.0
		car.stuck = 0.0

func panic(at: Vector3) -> void:
	for car: Car in cars:
		if car.out and car.global_position.distance_to(at) < 22.0:
			car.flee = maxf(car.flee, 4.0)

# ---------------------------------------------------------------- driving
func _physics_process(delta: float) -> void:
	var on := wanted()
	if on != running:
		running = on
		for car: Car in cars:
			_show(car, on and car.out)
	if not running or game.game_state != "playing":
		return
	clock += delta
	if game.mp.authority() or not game.mp.connected():
		_drive_all(delta)
		wait -= delta
		if wait <= 0.0 and game.mp.connected():
			wait = 0.4
			game.mp.send({"t": "ia", "mid": game.mp.match_id, "zt": [], "tc": cars.map(func(car): return [int(car.s * 10.0), int(car.v * 10.0) * (1 if car.out else -1) - (0 if car.out else 1), int(car.pull * 10.0), car.route])})
	else:
		_follow(delta)

# Whether a car is driven this step. The ones nobody is near take turns, four steps at a time.
func _due(car: Car, step: float) -> bool:
	car.owed += step
	var turn := (car.number + Engine.get_physics_frames()) % 4 == 0
	if turn: car.far = _nearest_fighter(car.global_position) > CLOSE
	return turn or not car.far

func _drive_all(step: float) -> void:
	var things := _obstacles()
	for car: Car in cars:
		if not car.out or not _due(car, step):
			continue
		var delta := car.owed
		car.owed = 0.0
		var road: Dictionary = lanes[car.route]
		var i := posmod(int(car.s), road.points.size())
		var hurry := 1.5 if car.flee > 0.0 else 1.0
		var top: float = minf(config.get("speed", 9.0) * car.pace * hurry, road.limit[i] * (1.15 if car.flee > 0.0 else 1.0))
		car.flee -= delta
		car.honked -= delta
		var look := 7.0 + car.v * car.v / (2.0 * BRAKE * 0.5)
		if (car.number + Engine.get_physics_frames()) % 4 == 0:
			car.block = _clear(car, look, car.side, things)
			if car.block[0] >= look:
				car.block[0] = INF
		else:
			car.block[0] -= car.v * delta
		var block := car.block
		var room: float = block[0]
		var red := _red(car, look)
		var stop := minf(room - GAP, red)
		top = minf(top, sqrt(maxf(0.0, 2.0 * BRAKE * 0.5 * stop)))
		car.braking = top < car.v - 0.25 or (car.v < 0.3 and top < 0.5)
		car.v = move_toward(car.v, top, (ACCEL if top > car.v else BRAKE) * delta)
		# Something in the way that is not another car waiting its turn: sound the horn, pull out
		# round it, and go back when the lane is clear.
		if car.v < 0.4 and room - GAP < 1.0:
			car.stuck += delta
			if car.stuck > 2.5 and car.honked <= 0.0 and not block[1]:
				honk(car)
			if car.stuck > 4.0 and not block[1] and car.pull == 0.0 and _clear(car, 16.0, SWING, things)[0] >= 16.0:
				car.pull = SWING
				car.v = 1.2
			if car.stuck > 14.0:
				_elsewhere(car)
		else:
			car.stuck = maxf(0.0, car.stuck - delta * 2.0)
			if car.pull != 0.0 and absf(car.side - car.pull) < 0.2 and _clear(car, 13.0, 0.0, things)[0] >= 13.0:
				car.pull = 0.0
		if car.pull != 0.0 and car.side != car.pull:
			car.v = maxf(car.v, 1.2) if _clear(car, 5.0, car.pull, things)[0] >= 5.0 else car.v
		car.s = fposmod(car.s + car.v * delta, road.length)
		_place(car, delta)
	if config.has("round"): _gather()
	_population()

# Everything a driver would stop for: [where, how wide, is it traffic, the car itself, middle to end].
func _obstacles() -> Array:
	var things: Array = []
	for car: Car in cars:
		if car.out:
			things.append([car.global_position, 0.95, true, car, car.global_basis.z * 0.62 * car.half])
	if game.riding.manager:
		for vehicle in game.riding.manager.vehicles:
			if vehicle.alive and absf(vehicle.global_position.y) < 3.0:
				things.append([vehicle.global_position, 1.1, false, null, vehicle.global_basis.z * 1.4])
	for id in game.mp.fighters():
		var body = game.mp.body_of(id)
		if body and body.visible:
			things.append([body.global_position, 0.5, false, null, Vector3.ZERO])
	return things

# How far ahead of its bumper the lane is clear, up to `look`, with the car `side` metres out of it;
# and whether what is there is another car that is only waiting.
func _clear(car: Car, look: float, side: float, things: Array) -> Array:
	var best := look
	var queue := false
	var near: Array = []
	var here := car.global_position
	var reach := pow(look + car.half + 5.0, 2)
	for thing: Array in things:
		if (thing[0] as Vector3).distance_squared_to(here) < reach and thing[3] != car:
			near.append(thing)
			if thing[4] != Vector3.ZERO:
				near.append([thing[0] + thing[4], thing[1], thing[2], thing[3]])
				near.append([thing[0] - thing[4], thing[1], thing[2], thing[3]])
	if near.is_empty():
		return [best, false]
	var d := 0.0
	while d < best:
		var at := spot(car.route, car.s + car.half + d)
		if side != 0.0:
			at += (spot(car.route, car.s + car.half + d + 1.0) - at).normalized().cross(Vector3.UP) * side
		for thing: Array in near:
			var off: Vector3 = thing[0] - at
			if absf(off.y) < 2.4 and Vector2(off.x, off.z).length() < thing[1] + 1.05:
				best = d
				queue = thing[2] and (thing[3] as Car).stuck < 9.0
				break
		d += 0.9
	return [best, queue]

# Crossings: the distance to the line if somebody whose way crosses this one is already in there.
func _red(car: Car, look: float) -> float:
	var road: Dictionary = lanes[car.route]
	var nearest := INF
	for zone: Array in road.zones:
		var z: int = zone[2]
		var into := fposmod(car.s + car.half - zone[0], road.length)
		if into < zone[1] + car.half * 2.0:
			if not held[z].has(car):
				held[z].append(car)
			continue
		held[z].erase(car)
		var to: float = road.length - into
		if to < look + 2.0:
			for other: Car in held[z]:
				if other.route != car.route and other.out and clash[z].has(Vector2i(mini(car.route, other.route), maxi(car.route, other.route))):
					nearest = minf(nearest, to - 0.8)
			if nearest == INF and to < 1.5 + car.v * 0.5:
				held[z].append(car)      # through: the next one waits
	return nearest

func honk(car: Car) -> void:
	car.honked = 7.0
	if horn and not horn.playing:
		horn.global_position = car.global_position
		horn.pitch_scale = 0.9 + 0.03 * (car.number % 8)
		horn.play()

# Out of sight, out of the jam: a blocked car starts again on an empty stretch.
func _elsewhere(car: Car) -> void:
	if _nearest_fighter(car.global_position) < FAR * 0.5:
		return
	for k in 12:
		var s := fposmod(car.s + 40.0 * (k + 1), lanes[car.route].length)
		var at := spot(car.route, s)
		if _nearest_fighter(at) > FAR * 0.6 and not cars.any(func(c): return c != car and c.out and c.global_position.distance_to(at) < 14.0):
			for list: Array in held:
				list.erase(car)
			car.s = s
			car.side = 0.0
			car.pull = 0.0
			car.stuck = 0.0
			return

# A whole city's lanes and only so many cars: one that has been left behind turns up again on a lane
# near somebody, out of sight but on its way.
func _gather() -> void:
	var reach: float = config.round
	var car: Car = cars[Engine.get_physics_frames() % cars.size()]
	if not car.out or _nearest_fighter(car.global_position) < reach * 1.25: return
	var ids: Array = game.mp.fighters()
	if ids.is_empty(): return
	var body = game.mp.body_of(ids[randi() % ids.size()])
	if body == null: return
	for k in 14:
		var route := randi() % lanes.size()
		var s: float = randf() * lanes[route].length
		var off: float = spot(route, s).distance_to(body.global_position)
		if off > reach or off < reach * 0.55 or _nearest_fighter(spot(route, s)) < reach * 0.55: continue
		var at := spot(route, s)
		if cars.any(func(c): return c != car and c.out and c.global_position.distance_to(at) < 16.0): continue
		for list: Array in held: list.erase(car)
		car.route = route
		car.s = s
		car.side = 0.0
		car.pull = 0.0
		car.stuck = 0.0
		return

func _nearest_fighter(at: Vector3) -> float:
	var best := INF
	for id in game.mp.fighters():
		var body = game.mp.body_of(id)
		if body:
			best = minf(best, body.global_position.distance_to(at))
	return best

# Fewer out after dark and in the wet. Cars come and go only where nobody is near.
func _population() -> void:
	var share := lerpf(1.0, config.get("night", 0.65), dark)
	var number := int(clock * 2.0) % cars.size()
	var car: Car = cars[number]
	var out := (number * 5 % cars.size()) < ceili(cars.size() * share)
	if out != car.out and _nearest_fighter(car.global_position) > FAR:
		if out and cars.any(func(c): return c != car and c.out and c.global_position.distance_to(car.global_position) < 12.0):
			return
		for list: Array in held:
			list.erase(car)
		_show(car, out)
		car.out = out

func _show(car: Car, on: bool) -> void:
	car.visible = on
	car.collision_layer = 1 if on else 0

# ---------------------------------------------------------------- the rest of the room
func receive(m: Dictionary, from: int) -> void:
	if from != game.mp.host_id or int(m.get("mid", -1)) != game.mp.match_id or not m.tc is Array or m.tc.size() != cars.size():
		return
	for i in cars.size():
		var word = m.tc[i]
		if not word is Array or word.size() < 3:
			continue
		var car: Car = cars[i]
		var out := int(word[1]) >= 0
		if out != car.out:
			car.out = out
			_show(car, out and running)
		car.braking = float(word[1]) * 0.1 < car.v - 0.3 or int(word[1]) == 0
		car.v = clampf(float(word[1]) * 0.1, 0.0, 30.0)
		car.pull = clampf(float(word[2]) * 0.1, -4.0, 4.0)
		if word.size() > 3 and int(word[3]) != car.route:
			car.route = clampi(int(word[3]), 0, lanes.size() - 1)
			car.s = fposmod(float(word[0]) * 0.1, lanes[car.route].length)
		car.told = fposmod(float(word[0]) * 0.1, lanes[car.route].length)
		if absf(car.told - car.s) > 16.0: car.far = false      # put right at once, near or not

func _follow(step: float) -> void:
	for car: Car in cars:
		if not car.out or not _due(car, step):
			continue
		var delta := car.owed
		car.owed = 0.0
		var length: float = lanes[car.route].length
		if car.told >= 0.0:
			car.told = fposmod(car.told + car.v * delta, length)
			var off := wrapf(car.told - car.s, -length * 0.5, length * 0.5)
			car.s += off if absf(off) > 16.0 else off * minf(1.0, delta * 2.5)
		car.s = fposmod(car.s + car.v * delta, length)
		_place(car, delta)

# ---------------------------------------------------------------- lights and engines
func _process(_delta: float) -> void:
	if not running or cars.is_empty():
		return
	if weather == null and Engine.get_process_frames() % 60 == 0:
		weather = game.arena_root.find_child("DistrictWeather", true, false)
	dark = float(weather.look.get("dark", 0.0)) if weather else float(config.get("dark", 0.0))
	head_lit.emission_energy_multiplier = 0.2 + 3.0 * dark
	tail_dim.emission_energy_multiplier = 0.2 + 1.3 * dark
	beam.albedo_color.a = 0.5 * smoothstep(0.25, 0.8, dark)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var near: Array = []
	for car: Car in cars:
		var skin := tail_lit if car.braking else tail_dim
		if car.lamps[0].material_override != skin:
			car.lamps[0].material_override = skin
			car.lamps[1].material_override = skin
		car.lamps[2].visible = dark > 0.25
		if car.out:
			near.append([car.global_position.distance_squared_to(camera.global_position), car])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for k in VOICES:
		var voice: AudioStreamPlayer3D = voices[k]
		if k >= near.size() or near[k][0] > 2500.0 or game.game_state != "playing":
			voice.stop()
			continue
		var car: Car = near[k][1]
		voice.global_position = car.global_position + Vector3.UP * 0.6
		voice.pitch_scale = 0.75 + car.v * 0.055
		if not voice.playing and DisplayServer.get_name() != "headless":
			voice.play(k * 0.37)
