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
const CityLife = preload("res://sky/city_life.gd")
const CityTrain = preload("res://sky/city_train.gd")

const CORE := 3              # blocks from the home block, each way: the dense district
const EDGE := 6              # the transition ring ends here
const RAIL_ROWS := [-9, -8, -7]   # block rows the railway runs through: kept built out to it
const RAIL_SPAN := 5         # and this many blocks each way along it
const HIGHWAY_SCALE := 0.6
const BAY := [0, 82]         # the car bay: loop 0, beside station 82, on the inner side
const DESCENT_BLOCK := Vector2i(-1, 0)
const SITES := {
	"giza": {"at": Vector2(560.0, -140.0), "foot": 135.0},
	"eiffel": {"at": Vector2(-420.0, 300.0), "foot": 80.0},
	"bigben": {"at": Vector2(150.0, 420.0), "foot": 24.0},
	"needle": {"at": Vector2(-380.0, -300.0), "foot": 42.0},
	"colosseum": {"at": Vector2(420.0, 380.0), "foot": 100.0},
}

var vehicles
var train
var life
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
	if Vector2i(x, z) == DESCENT_BLOCK or _station_block(x, z):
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

# The Railgun and a health pack, on the two tallest roofs of the four blocks east of the core
# where the old Tree Park stood: a rooftop run to reach, with a view of the whole city.
func _roof_rewards() -> void:
	var roofs: Array = []
	for x in range(3, 5):
		for z in range(-1, 1):
			var here := tower(x, z)
			if here.top > 0.0 and not here.has("giant") and not here.has("landmark"):
				roofs.append([float(here.top), Vector3((x + 0.5) * BLOCK, here.top + 1.6, (z + 0.5) * BLOCK)])
	roofs.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(2, roofs.size()):
		starter.append({"pos": roofs[i][1], "kind": "rail" if i == 0 else "health", "fixed": true})

# Past the city edge there is nothing to stand on but the landmarks, spires and paths, so the
# skyline beyond is drawn: a wide band of low-detail silhouettes from just past the city edge
# out to the haze, so the view carries a couple of kilometres.
func build_far() -> void:
	super.build_far()
	# In the far layer's own material, so the skyline turns to forest with the rest of the city.
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "skyline"])
	for i in 360:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(330.0, 2400.0)
		var tall := rng.randf_range(200.0, 760.0)
		var wide := rng.randf_range(24.0, 70.0)
		var at := Vector3(home.x + cos(angle) * out, tall * 0.5, home.z + sin(angle) * out)
		# Break the flat roof line with offset mechanical penthouses on the inner
		# silhouettes. Same MultiMesh and cut as the walls, no streamed nodes.
		var cool := smoothstep(330.0, 1400.0, out)
		var skin := Color(0.23, 0.19, 0.17).lerp(Color(0.13, 0.16, 0.23), cool)
		items.append(Far.item(at, Vector3(wide, tall, wide), skin, 0.0, Color.TRANSPARENT, true))
		if out < 1150.0 and i % 3 != 0:
			var crown := wide * (0.34 if i % 3 == 1 else 0.84)
			var offset := Vector3(wide * 0.12, (tall + crown) * 0.5 - 0.5, 0.0)
			items.append(Far.item(at + offset, Vector3(wide * 0.64, crown, wide * 0.67), skin.darkened(0.24)))
	skyline_walls = Far.batch(self, Far.box(), far_material)
	Far.fill(skyline_walls, items)

var skyline_walls: MultiMeshInstance3D

func far_look(trees: bool) -> void:
	var changed := trees != far_trees
	super.far_look(trees)
	if changed and skyline_walls and skyline_walls.multimesh:
		skyline_walls.multimesh.mesh = Far.tower_box() if trees else Far.box()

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
	# Life in the forest (sky/city_life.gd): birds, their nests on the roofs and a troop of monkeys.
	# It draws nothing and moves nothing unless the city is in its Jungle look.
	life = CityLife.new()
	life.world = self
	add_child(life)
	_roof_rewards()
	_special_platforms()
	districts.build(self)
	# The starter set, on the home roof in plain sight.
	for spec in [[Vector3(-6, 1.2, -6), "health"], [Vector3(6, 1.2, -6), "ammo"], [Vector3(-6, 1.2, 6), "launcher"], [Vector3(6, 1.2, 6), "shotgun"]]:
		starter.append({"pos": home + spec[0], "kind": spec[1]})

# ---------------------------------------------------------------- the special platforms

# The platforms that turn the whole city. Placed on purpose, never rolled: a fixed list of blocks,
# in a fixed order, each put on a rooftop high enough to be seen from the next roof, so every client
# gets the same city and every player can go and find them. Sky/CityWorld keeps them out of the
# random roll (sky/biomes.gd::at) which is what makes them worth discovering.
const SPECIAL_SITES := [[Biomes.PSYCH, Vector2i(-3, 3)], [Biomes.PSYCH, Vector2i(4, -2)],
	[Biomes.HORROR, Vector2i(2, 5)], [Biomes.HORROR, Vector2i(-5, -4)],
	[Biomes.JUNGLE, Vector2i(5, 1)], [Biomes.JUNGLE, Vector2i(-2, -5)]]
const SPECIAL_TOP := Vector2(150.0, 520.0)   # low enough to reach from the roofs, high enough to see

var districts := preload("res://sky/city_districts.gd").new()
var special_platforms: Array = []            # [biome, the spot you land on] for tests and the map

func _special_platforms() -> void:
	for site in SPECIAL_SITES:
		var at: Vector2i = site[1]
		var here := tower(at.x, at.y)
		if not _fit_for_a_special(here):
			# A hall's roof is a room and a landmark's is its own; step to a plain neighbour.
			var found := false
			for step in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
				var near: Vector2i = at + step
				var try_here := tower(near.x, near.y)
				if _fit_for_a_special(try_here):
					at = near
					here = try_here
					found = true
					break
			if not found:
				continue
		_special_platform(site[0], at, here)

func _fit_for_a_special(here: Dictionary) -> bool:
	return here.top >= SPECIAL_TOP.x and here.top <= SPECIAL_TOP.y and not here.has("hall") and not here.has("giant") and not here.has("landmark")

func _special_platform(kind: int, at: Vector2i, here: Dictionary) -> void:
	var middle := Vector3((at.x + 0.5) * BLOCK, here.top, (at.y + 0.5) * BLOCK)
	var sig: Color = Journey.SIGNATURE[kind]
	var lit := glow(sig)
	# The deck: the thing the world reads when you stand on it (sky/base.gd::_physics_process).
	var deck := block(self, middle + Vector3(0, 0.6, 0), Vector3(20.0, 1.2, 20.0), dark, -1, 0.0, true)
	deck.set_meta("fate", kind)
	# A step up onto it, a rim of its colour, a ring in the middle and a beam you can see from the
	# next roof over.
	block(self, middle + Vector3(0, 0.2, 11.0), Vector3(9.0, 0.4, 3.0), concrete, 1, 0.0, true)
	for side in [-1.0, 1.0]:
		block(self, middle + Vector3(side * 10.0, 0.9, 0), Vector3(0.5, 0.6, 20.0), concrete, 1, 0.0, true)
		block(self, middle + Vector3(0, 0.9, side * 10.0), Vector3(20.0, 0.6, 0.5), concrete, 1, 0.0, true)
		decoration(self, middle + Vector3(side * 8.0, 1.25, 0), box_mesh(Vector3(0.4, 0.1, 18.0)), lit)
		decoration(self, middle + Vector3(0, 1.25, side * 8.0), box_mesh(Vector3(18.0, 0.1, 0.4)), lit)
	var ring := TorusMesh.new()
	ring.inner_radius = 4.6
	ring.outer_radius = 5.2
	decoration(self, middle + Vector3(0, 1.3, 0), ring, lit)
	decoration(self, middle + Vector3(0, 62.0, 0), box_mesh(Vector3(1.2, 124.0, 1.2)), lit)
	_label(middle + Vector3(0, 7.0, 0), Biomes.DATA[kind].get("name", ""), sig)
	special_platforms.append([kind, middle + Vector3(0, 1.3, 0)])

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
func add_loot(at: Vector3, kind: String, fixed: bool = false) -> void:
	if curated or fixed:
		super.add_loot(at, kind, fixed)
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
	if not hostile():
		districts.build_interchange(false)
		info.jump_pads.append_array(districts.launches)
	return info

# ---------------------------------------------------------------- moving parts

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	districts.tick(delta)
	if bay_lift:
		bay_clock += delta
		var f := 0.5 - 0.5 * cos(bay_clock * TAU / 14.0)
		bay_lift.position.y = lerpf(bay_base - 0.3, bay_top - 0.3, f)

func nearest_vehicle(at: Vector3):
	return vehicles.nearest(at) if vehicles else null

func _keep_roof_clear(middle: Vector3) -> bool:
	for site in districts.sites:
		if Vector2(site.base.x-middle.x,site.base.z-middle.z).length_squared() < 4:
			return true
	return false
