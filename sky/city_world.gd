extends "res://sky/tower_city.gd"
# City to Moon: the Tower City generator, bounded and recomposed into one focused world.
#
# Everything structural is Tower City's own: the seeded tower grid, the multi-floor halls with
# their lifts, stairs and balconies, rooftops, skybridges, stepping stones, the spires, the
# giants, the railway with its tunnels through the towers, the curved highways and the five
# climbable landmarks. What this world changes:
#   - the grid is bounded: a dense core seven blocks across, a lower transition ring round
#     it, and nothing generated beyond except the landmarks, spires and distant giants;
#   - the highway loops are drawn in to ring the city, with a lay-by holding a car and a truck;
#   - the landmarks stand just outside the city edge, as anchors seen from the start;
#   - the railway runs a real passenger train (sky/city_train.gd) instead of the shuttle;
#   - floating paths come back at a fraction of the old density;
#   - the moon is climbed straight up (sky/climb.gd _plan_direct);
#   - no creatures, bosses or trap platforms;
#   - one loot policy for everything streamed in (see add_loot).

const CityVehicles = preload("res://sky/city_vehicles.gd")
const CityTrain = preload("res://sky/city_train.gd")

const CORE := 3              # blocks from the home block, each way: the dense district
const EDGE := 6              # the transition ring ends here
const RAIL_ROWS := [-9, -8, -7]   # block rows the railway runs through: kept built out to it
const RAIL_SPAN := 5         # and this many blocks each way along it
const HIGHWAY_SCALE := 0.6
const BAY := [0, 82]         # the car bay: loop 0, beside station 82, on the inner side
const DESCENT_BLOCK := Vector2i(-1, 0)
# The Tree Park: a 2x2-block gap in the transition ring holding a lesser Great Tree. A spiral
# of steps winds up its trunk, boughs carry leaf platforms, and from each neighbouring roof
# in reach a bridge runs straight in to a landing ring round the trunk at that roof's height
# (left open where the spiral passes through), so the park is part of the rooftop routes.
const PARK := Vector2i(3, -1)           # its north-west block; it covers PARK .. PARK + (1, 1)
const PARK_TRUNK := 9.0                 # trunk radius
const PARK_FOOT := 380.0                # where the trunk rises from (far below the roofs)
const PARK_STEPS_FROM := 430.0          # the spiral starts here...
const PARK_CROWN := 700.0               # ...and comes out on the crown
const PARK_STEP_RISE := 1.6             # metres up per step: an easy hop
const PARK_STEP_TURN := 0.38            # radians round per step (about 4.5 m at the step's middle)
const PARK_BOUGH_EVERY := 14.0
const PARK_REACH := 38.0              # nothing of the tree goes further from the trunk than this
const PARK_LANDING_OUT := 13.5      # landing rings reach this far from the centre (over the treads)
const PARK_LANDING_BELOW := 4.6     # open where a tread top is up to this far below a landing (you jump from it)
const PARK_LANDING_ABOVE := 2.6     # or this far above it (you walk under it)
const SITES := {
	"giza": {"at": Vector2(560.0, -140.0), "foot": 135.0},
	"eiffel": {"at": Vector2(-420.0, 300.0), "foot": 80.0},
	"bigben": {"at": Vector2(150.0, 420.0), "foot": 24.0},
	"needle": {"at": Vector2(-380.0, -300.0), "foot": 42.0},
	"colosseum": {"at": Vector2(420.0, 380.0), "foot": 100.0},
}

var vehicles
var train
var curated := false          # loot placed on purpose (landmarks, spires): not thinned
var bay_lift: AnimatableBody3D
var bay_clock := 0.0
var bay_top := 0.0
var bay_base := 0.0
var bay_spot := Vector3.ZERO
var bay_heading := 0.0
var bay_length := 0.0
var starter: Array = []

# ---------------------------------------------------------------- what this world uses

func hostile() -> bool:
	return false

func uses_space() -> bool:
	return false

func uses_paths() -> bool:
	return true

func path_chance() -> float:
	return 0.16

func direct_climb() -> bool:
	return true

func keeps_shuttle() -> bool:
	return false

func hall_share(x: int, z: int) -> int:
	return 60 if _ring(x, z) <= CORE else 25

func region_name() -> String:
	if on_moon:
		return "THE MOON"
	if is_instance_valid(game.player) and game.player.global_position.y > 300.0:
		return "THE CITY"
	return super.region_name()

func _ring(x: int, z: int) -> int:
	return maxi(absi(x), absi(z))

func _rail_block(x: int, z: int) -> bool:
	return z in RAIL_ROWS and absi(x) <= RAIL_SPAN

func _station_block(x: int, z: int) -> bool:
	var sx := [floori(-TRACK_REACH / BLOCK), floori(TRACK_REACH / BLOCK)]
	return x in sx and (z == -8 or z == -7)

# ---------------------------------------------------------------- the bounded grid

func build_home() -> void:
	Highways.configure(HIGHWAY_SCALE, [])
	Landmarks.place(SITES)
	super.build_home()

func _make_tower(x: int, z: int) -> Dictionary:
	var empty := {"top": 0.0, "width": 0.0, "rim": 0}
	if Vector2i(x, z) == DESCENT_BLOCK or _station_block(x, z) or _park_block(x, z):
		return empty
	var ring := _ring(x, z)
	var here := super._make_tower(x, z)
	if here.has("giant") or here.has("landmark"):
		return here
	if ring > EDGE and not _rail_block(x, z):
		return empty
	if ring > CORE and here.top > 0.0:
		# The transition: fewer towers, and lower, so the core stands out against it.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SEED, "edge", x, z])
		if rng.randf() < 0.3 and not _rail_block(x, z):
			return empty
		if not here.has("hall"):
			here.top = roundf(here.top - 30.0 - 12.0 * (ring - CORE))
			here.setback = minf(float(here.get("setback", here.top)), floorf(here.top / CHUNK.y) * CHUNK.y)
	return here

func _park_block(x: int, z: int) -> bool:
	return x >= PARK.x and x <= PARK.x + 1 and z >= PARK.y and z <= PARK.y + 1

func park_centre() -> Vector3:
	return Vector3((PARK.x + 1) * BLOCK, 0.0, (PARK.y + 1) * BLOCK)

# Path platforms and the like keep out of the tree.
func blocked(at: Vector3, half: float) -> bool:
	var c := park_centre()
	if Vector2(at.x - c.x, at.z - c.z).length() < PARK_REACH + half + 4.0 and at.y > PARK_FOOT - 10.0 and at.y < PARK_CROWN + 40.0:
		return true
	return super.blocked(at, half)

# Everything of the tree that you can stand on, as [kind, centre, size, turn] specs (boxes),
# so the probe can check the route the same way it is built.
func park_route() -> Array:
	var c := park_centre()
	var specs: Array = []
	# The spiral: a tread every PARK_STEP_RISE, stepping round the trunk.
	var steps := int((PARK_CROWN - PARK_STEPS_FROM) / PARK_STEP_RISE)
	for i in steps + 1:
		var a := i * PARK_STEP_TURN
		var out := Vector3(sin(a), 0, cos(a))
		specs.append(["step", c + out * (PARK_TRUNK + 2.0) + Vector3(0, PARK_STEPS_FROM + i * PARK_STEP_RISE, 0), Vector3(4.6, 0.6, 4.0), a])
	# Bridges to the neighbouring roofs, each arriving on a landing ring round the trunk.
	var bridges := park_bridges()
	var landing_tops: Array = bridges.map(func(b): return b[1].y + 0.7)
	# Boughs out from the trunk, the golden angle apart, each with a leaf at its end; none near
	# a landing's height, where it would cross a bridge or close over the ring.
	var k := 0
	var h := PARK_STEPS_FROM + 8.0
	while h < PARK_CROWN - 6.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SEED, "park bough", k])
		var a := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		# Turned on round the trunk until it crosses the spiral's band clear of every tread, so
		# no bough hangs over a tread (a head-bump on the climb) or cuts through one.
		var turns := 0
		while not _bough_clear(h, a) and turns < 24:
			a += 0.26
			turns += 1
		var out := Vector3(sin(a), 0, cos(a))
		var length := rng.randf_range(12.0, PARK_REACH - PARK_TRUNK - 8.0)
		if landing_tops.any(func(top): return absf(top - h) < 4.0):
			h += PARK_BOUGH_EVERY
			k += 1
			continue
		specs.append(["bough", c + out * (PARK_TRUNK + length * 0.5) + Vector3(0, h, 0), Vector3(rng.randf_range(2.4, 3.6), 1.4, length), a])
		specs.append(["leaf", c + out * (PARK_TRUNK + length + 3.0) + Vector3(0, h + 0.4, 0), Vector3(rng.randf_range(4.5, 6.5), 0.8, 0.0), a])
		h += PARK_BOUGH_EVERY
		k += 1
	specs.append_array(bridges)
	specs.append_array(park_landings(bridges))
	# The crown: a landing on top of the trunk, one hop above the last tread (no wider than the
	# trunk, so nothing hangs over the spiral), and leaves round it to jump out to.
	specs.append(["leaf", c + Vector3(0, PARK_CROWN, 0), Vector3(PARK_TRUNK + 0.5, 0.8, 0.0), 0.0])
	for i in 6:
		var a := i * TAU / 6.0 + 0.4
		specs.append(["leaf", c + Vector3(sin(a), 0, cos(a)) * 22.0 + Vector3(0, PARK_CROWN - 4.0 + (i % 3) * 3.0, 0), Vector3(7.0, 0.9, 0.0), a])
	return specs

func park_bridges() -> Array:
	var c := park_centre()
	var found: Array = []
	for n in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2)]:
		var bx: int = PARK.x + n.x
		var bz: int = PARK.y + n.y
		var t: Dictionary = tower(bx, bz)
		if t.top < PARK_STEPS_FROM + 10.0 or t.top > PARK_CROWN - 4.0 or t.has("giant") or t.has("landmark"):
			continue
		var middle := Vector3((bx + 0.5) * BLOCK, 0, (bz + 0.5) * BLOCK)
		var width: float = _width_at(t, t.top - 1.0)
		# Straight at the trunk, from just inside the roof edge to the outside of the landing
		# ring at the roof's height, so the bridge is level and meets the tree.
		var u := Vector3(middle.x - c.x, 0, middle.z - c.z).normalized()
		var to_edge := width * 0.5 / maxf(absf(u.x), absf(u.z))
		var finish := Vector3(middle.x, 0, middle.z) - u * (to_edge - 1.5)
		var start := c + u * PARK_LANDING_OUT
		var length := Vector3(finish.x - start.x, 0, finish.z - start.z).length()
		var y: float = t.top - 0.7
		if Highways.hits(start.lerp(finish, 0.5) + Vector3(0, y, 0), Vector3(2.0, 1.0, length * 0.5)):
			continue
		# The landing is open where the spiral passes through its height; a bridge arriving
		# there would end over a gap, so it is left out.
		var arrive := atan2(u.x, u.z)
		if _landing_cut(t.top, arrive, 0.2):
			continue
		found.append(["bridge", start.lerp(finish, 0.5) + Vector3(0, y, 0), Vector3(3.0, 1.4, length), arrive])
	return found

# Whether a bough at height `h` and angle `a` passes the spiral's band clear of the treads:
# room to jump from the tread below it, and to stand under it on the tread above.
func _bough_clear(h: float, a: float) -> bool:
	var steps := int((PARK_CROWN - PARK_STEPS_FROM) / PARK_STEP_RISE)
	for i in steps + 1:
		var tread_top := PARK_STEPS_FROM + i * PARK_STEP_RISE + 0.3
		if tread_top > h - 0.7 - PARK_LANDING_BELOW and tread_top < h + 0.7 + PARK_LANDING_ABOVE and absf(angle_difference(a, i * PARK_STEP_TURN)) < 0.22 + 0.25:
			return false
	return true

# Whether a landing ring with its top at `top` is left open at angle `a` (within `pad` radians):
# where a tread of the spiral is close to the ring's height, so the spiral runs through the
# ring with headroom both ways (more below it, where you jump from the treads).
func _landing_cut(top: float, a: float, pad: float) -> bool:
	var steps := int((PARK_CROWN - PARK_STEPS_FROM) / PARK_STEP_RISE)
	for i in steps + 1:
		var tread_top := PARK_STEPS_FROM + i * PARK_STEP_RISE + 0.3
		if tread_top > top - PARK_LANDING_BELOW and tread_top < top + PARK_LANDING_ABOVE and absf(angle_difference(a, i * PARK_STEP_TURN)) < 0.22 + pad:
			return true
	return false

# The landing rings: one at the height of each bridge, round the trunk over the spiral's band.
func park_landings(bridges: Array) -> Array:
	var c := park_centre()
	var found: Array = []
	var pieces := 28
	var mid := (PARK_TRUNK + PARK_LANDING_OUT) * 0.5
	var along := TAU * PARK_LANDING_OUT / pieces + 0.3
	for bridge in bridges:
		var top: float = bridge[1].y + 0.7
		for k in pieces:
			var a := k * TAU / pieces
			if _landing_cut(top, a, PI / pieces):
				continue
			found.append(["landing", c + Vector3(sin(a), 0, cos(a)) * mid + Vector3(0, top - 0.3, 0), Vector3(along, 0.6, PARK_LANDING_OUT - PARK_TRUNK), a])
	return found

func _build_park() -> void:
	var c := park_centre()
	var bark := matte(Color(0.34, 0.2, 0.12))
	var leaf_mat := matte(Color(0.12, 0.32, 0.15))
	var sap := glow(Color(1.0, 0.62, 0.16) * 0.8)
	var root := Node3D.new()
	root.name = "TreePark"
	add_child(root)
	var height := PARK_CROWN - PARK_FOOT
	disc(root, c + Vector3(0, PARK_FOOT + height * 0.5, 0), PARK_TRUNK, height, bark)
	for i in 5:
		var a := i * TAU / 5.0
		block(root, c + Vector3(sin(a), 0, cos(a)) * (PARK_TRUNK - 0.05) + Vector3(0, PARK_FOOT + height * 0.5, 0), Vector3(0.6, height, 0.6), sap, -1, a)
		# Roots flaring out at the foot.
		block(root, c + Vector3(sin(a), 0, cos(a)) * (PARK_TRUNK + 6.0) + Vector3(0, PARK_FOOT + 6.0, 0), Vector3(3.0, 14.0, 12.0), bark, -1, a)
	var route := park_route()
	for spec in route:
		match spec[0]:
			"step":
				block(root, spec[1], spec[2], bark, -1, spec[3])
			"bough", "bridge", "landing":
				block(root, spec[1], spec[2], bark, -1, spec[3])
			"leaf":
				var crown: bool = spec[1].y >= PARK_CROWN - 0.1 and Vector2(spec[1].x - c.x, spec[1].z - c.z).length() < 1.0
				var leaf_body := disc(root, spec[1], spec[2].x, spec[2].y, leaf_mat, 0 if crown else -1)
				if crown:
					number(leaf_body, spec[2].y * 0.5, NEON[1])
	# Lamps hung under every few steps, so the spiral reads from across the city at night.
	for i in range(0, route.size(), 9):
		if route[i][0] == "step":
			block(root, route[i][1] + Vector3(0, -1.2, 0), Vector3(0.8, 0.8, 0.8), sap)
	var label := Label3D.new()
	label.text = "THE TREE PARK"
	label.modulate = Color(0.75, 1.0, 0.55)
	label.font_size = 96
	label.pixel_size = 0.03
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = c + Vector3(0, PARK_CROWN + 14.0, 0)
	add_child(label)
	# Something worth the climb: health on the way up, a gun at the crown.
	var steps: Array = route.filter(func(spec): return spec[0] == "step")
	starter.append({"pos": c + Vector3(0, PARK_CROWN + 1.6, 0), "kind": "rail"})
	starter.append({"pos": steps[steps.size() / 2][1] + Vector3(0, 1.0, 0), "kind": "health"})

# Past the city edge there is nothing to stand on but the landmarks, spires and paths, so the
# skyline beyond is drawn: a wide band of low-detail silhouettes from just past the city edge
# out to the haze, so the view carries a couple of kilometres.
func build_far() -> void:
	super.build_far()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = box_mesh(Vector3.ONE)
	many.instance_count = 360
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "skyline"])
	for i in many.instance_count:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(330.0, 2400.0)
		var tall := rng.randf_range(200.0, 760.0)
		var wide := rng.randf_range(24.0, 70.0)
		var at := Vector3(home.x + cos(angle) * out, tall * 0.5, home.z + sin(angle) * out)
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = matte(Color(0.13, 0.105, 0.14))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# ---------------------------------------------------------------- set pieces

func build_landmark() -> void:
	curated = true
	super.build_landmark()
	curated = false
	_descent_pad()
	_car_bay()
	vehicles = CityVehicles.new()
	add_child(vehicles)
	vehicles.setup(self)
	train = CityTrain.new()
	add_child(train)
	train.setup(self, {"y": TRACK_Y + 0.8, "z": TRACK_Z, "stations": [-TRACK_REACH, TRACK_REACH], "lift_top": HOME_HEIGHT})
	_build_park()
	# The starter set, on the home roof in plain sight.
	for spec in [[Vector3(-6, 1.2, -6), "health"], [Vector3(6, 1.2, -6), "ammo"], [Vector3(-6, 1.2, 6), "launcher"], [Vector3(6, 1.2, 6), "shotgun"]]:
		starter.append({"pos": home + spec[0], "kind": spec[1]})

# The way down: a lit pad on the block west of home, a bridge to it from the home roof, and a
# gate in the middle that hands you to platform 0. The Depths do the rest.
func _descent_pad() -> void:
	var middle := Vector3((DESCENT_BLOCK.x + 0.5) * BLOCK, HOME_HEIGHT, (DESCENT_BLOCK.y + 0.5) * BLOCK)
	var hazard := glow(Color(0.95, 0.55, 0.06))
	block(self, middle + Vector3(0, -0.5, 0), Vector3(14, 1, 14), dark, -1, 0.0, true)
	for side in [-1.0, 1.0]:
		block(self, middle + Vector3(side * 7.0, 0.4, 0), Vector3(0.6, 0.8, 14.6), hazard, -1, 0.0, true)
		block(self, middle + Vector3(0, 0.4, side * 7.0), Vector3(14.6, 0.8, 0.6), hazard, -1, 0.0, true)
	# The bridge from the west edge of the home roof.
	var from := home.x - 11.0
	var to := middle.x + 7.0
	block(self, Vector3((from + to) * 0.5, HOME_HEIGHT - 0.5, home.z), Vector3(from - to, 1.0, 3.0), dark, 2, 0.0, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.2
	ring.outer_radius = 2.8
	decoration(self, middle + Vector3(0, 0.15, 0), ring, hazard)
	_label(middle + Vector3(0, 4.5, 0), "THE DEPTHS  •  PLATFORM 0", Color(1.0, 0.62, 0.12))
	var gate := Area3D.new()
	gate.collision_layer = 0
	gate.collision_mask = 1
	gate.position = middle + Vector3(0, 1.2, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 2.4, 4.0)
	shape.shape = box
	gate.add_child(shape)
	add_child(gate)
	gate.body_entered.connect(func(body):
		if body == game.player and depths and not depths.zeros.is_empty():
			body.global_position = depths.zeros[0] + Vector3(0, 1.5, 0)
			body.velocity = Vector3.ZERO
			game._narrate("THE DESCENT", 1.6, 2)
	)

# The car bay on the first loop: the car and truck stand in the inner lane itself (the
# timetabled traffic leaves the road round any drivable car), beside a platform outside the
# barrier with a lift up to a landing at rooftop height. On foot you hop the barrier, 1.1 m.
# The road's own walls stay whole: no gap for a car to catch on.
func _car_bay() -> void:
	var loop: Dictionary = Highways.loops[BAY[0]]
	var k: int = BAY[1]
	var a: Vector2 = loop.pts[k]
	var b: Vector2 = loop.pts[(k + 1) % Highways.STATIONS]
	var mid := (a + b) * 0.5
	var along := (b - a).normalized()
	var inward: Vector2 = loop.norms[k]
	var deck_y := float(loop.y) + Highways.THICK * 0.5
	var turn := atan2(-along.y, along.x)
	bay_heading = turn
	var side := Vector3(inward.x, 0, inward.y)
	var run := Vector3(along.x, 0, along.y)
	var road := Vector3(mid.x, deck_y, mid.y)
	bay_spot = road
	bay_length = a.distance_to(b)
	var spot := road + side * (Highways.WIDTH * 0.5 + 5.0)
	block(self, spot - Vector3(0, 0.5, 0), Vector3(16.0, 1.0, 9.0), dark, -1, turn, true)
	for edge in [-1.0, 1.0]:
		block(self, spot + run * edge * 8.0 + Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 9.0), concrete, 1, turn, true)
	block(self, spot + side * 4.5 + Vector3(0, 0.55, 0), Vector3(16.0, 1.1, 0.5), concrete, 1, turn, true)
	# The lift, by the inner wall behind the parked cars, and its landing at rooftop height.
	bay_base = deck_y
	bay_top = HOME_HEIGHT
	var shaft := spot + run * 4.0 + side * 1.5
	var landing := shaft + side * 7.0
	block(self, Vector3(landing.x, bay_top - 0.5, landing.z), Vector3(10.0, 1.0, 10.0), dark, 3, turn, true)
	bay_lift = AnimatableBody3D.new()
	bay_lift.collision_layer = 3
	bay_lift.collision_mask = 0
	bay_lift.position = Vector3(shaft.x, bay_base, shaft.z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 0.6, 4.0)
	col.shape = box
	bay_lift.add_child(col)
	var plate := MeshInstance3D.new()
	plate.mesh = box_mesh(box.size)
	plate.material_override = glow(Color(0.2, 0.9, 1.0) * 0.6)
	bay_lift.add_child(plate)
	add_child(bay_lift)
	_label(Vector3(landing.x, bay_top + 4.0, landing.z), "CAR BAY  •  LIFT DOWN", Color(1.0, 0.85, 0.25))
	_label(spot - run * 3.0 + Vector3(0, 4.0, 0), "CAR BAY  •  HOP THE BARRIER", Color(1.0, 0.85, 0.25))
	# A beam of light over it, so the bay can be found from the rooftops.
	decoration(self, Vector3(landing.x, bay_top + 60.0, landing.z), box_mesh(Vector3(1.2, 120.0, 1.2)), glow(Color(1.0, 0.85, 0.25)))

func _label(at: Vector3, text: String, colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = colour
	label.font_size = 72
	label.pixel_size = 0.012
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

# Which way from the bay the road is, across the ground.
func bay_to_road() -> Vector3:
	var inward: Vector2 = Highways.loops[BAY[0]].norms[BAY[1]]
	return -Vector3(inward.x, 0, inward.y)

# Where the bay's car and truck stand: in the inner lane, nose to tail, facing the traffic's
# way. [position, heading]
func bay_parking() -> Array:
	var run := Vector3(cos(bay_heading), 0, -sin(bay_heading))
	var lane := -bay_to_road() * Highways.LANES[3]
	return [[bay_spot + lane + run * 6.0 + Vector3(0, 0.3, 0), bay_heading], [bay_spot + lane - run * 8.0 + Vector3(0, 0.3, 0), bay_heading]]

# ---------------------------------------------------------------- loot policy

# One policy for every pickup streamed in (rooftops, halls, paths, platforms). Landmarks and
# spires place theirs on purpose and are left alone. Everything else is thinned by where it
# is, never by the order chunks happen to load, so every visit finds the same things:
#   guns: only some 88 x 56 x 88 m cells hold one at all, and then not every candidate spot;
#   health and ammo: about half the spots;
#   power-ups (mayhem, fury, leap): about a quarter.
func add_loot(at: Vector3, kind: String) -> void:
	if curated:
		super.add_loot(at, kind)
		return
	var roll := posmod(hash(Vector3i(at.round())), 100)
	if game and game.WEAPON_KINDS.has(kind):
		var cell := Vector3i(floori(at.x / 88.0), floori(at.y / 56.0), floori(at.z / 88.0))
		if posmod(hash([SEED, "gun", cell]), 100) >= 40 or roll >= 45:
			return
	elif kind == "health" or kind == "ammo":
		if roll >= 50:
			return
	elif roll >= 25:
		return
	super.add_loot(at, kind)

func setup(owner_game) -> Dictionary:
	var info: Dictionary = super.setup(owner_game)
	info.pickups.append_array(starter)
	return info

# ---------------------------------------------------------------- moving parts

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if bay_lift:
		bay_clock += delta
		var f := 0.5 - 0.5 * cos(bay_clock * TAU / 14.0)
		bay_lift.position.y = lerpf(bay_base - 0.3, bay_top - 0.3, f)

func nearest_vehicle(at: Vector3):
	return vehicles.nearest(at) if vehicles else null
