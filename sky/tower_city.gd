extends "res://sky/base.gd"
# A drowned city seen from above: black towers on a street grid, rooftops at every height,
# skybridges, ledges and hanging signs. Travel is roof to roof and wall to wall.

const Highways = preload("res://sky/highways.gd")
const Landmarks = preload("res://sky/landmarks.gd")
const BLOCK := 44.0          # one tower to a city block, matching the chunk grid
var highways
var landmarks
const LEDGE_EVERY := 14.0
const HALL_SHARE := 32         # percent of towers that are halls
const HALL_REACH := 28.0       # how far a hall and its balconies reach from its middle, for the roads
const HALL_MIN_TOP := 320.0    # a hall shorter than this would hold no stack, so it is a plain tower

var concrete: StandardMaterial3D
const TRACK_Y := 492.0
const TRACK_Z := -330.0
const TRACK_REACH := 210.0
var rail_car: AnimatableBody3D
var concrete_types: Array[StandardMaterial3D] = []
var window_light: StandardMaterial3D

func build_home() -> void:
	# Three pours, well apart in tone: a warm pale one, a cold dark one and a rusted one. A skyline of
	# one grey reads as cardboard; these, under the grain, read as separate buildings.
	concrete = matte(Color(0.21, 0.195, 0.178))
	for shade in [Color(0.275,0.242,0.196), Color(0.145,0.162,0.182), Color(0.247,0.181,0.142)]:
		concrete_types.append(matte(shade))
	window_light = glow(Color(0.55, 0.36, 0.14))
	home = Vector3(22, HOME_HEIGHT, 22)
	look_index = 0
	moon = Vector3(home.x, 1480, home.z)   # hung right over the start: every way up leads here

# The arcologies: giants on the horizon. block x, block z, height, width.
const GIANTS := [[-17, -21, 1250.0, 90.0], [24, 9, 1050.0, 70.0], [-25, 8, 1420.0, 100.0],
	[5, 26, 950.0, 60.0], [11, -29, 1150.0, 80.0]]
const FAR := 34              # blocks of silhouette each way
const FAR_ROWS := 3          # rows of it worked out each frame while moving

var known: Dictionary = {}   # tower() results
var far_walls: MultiMeshInstance3D
var far_centre := Vector2i.ZERO
var next_centre := Vector2i.ZERO
var next_row := FAR + 1
var next_items: Array = []

# Which tower stands on a block: its top height, width and colour. Height 0 means a gap.
func tower(x: int, z: int) -> Dictionary:
	var key := Vector2i(x, z)
	if not known.has(key):
		known[key] = _make_tower(x, z)
	return known[key]

func _make_tower(x: int, z: int) -> Dictionary:
	for giant in GIANTS:
		if absi(x - giant[0]) <= 1 and absi(z - giant[1]) <= 1:
			return {"top": 0.0, "width": 0.0, "rim": 0, "giant": true}
	if x == 0 and z == 0:
		return {"top": HOME_HEIGHT, "width": 20.0, "rim": 0}
	for spire in SPIRES:
		if x == spire[0] and z == spire[1]:
			return {"top": 0.0, "width": 0.0, "rim": 0, "giant": true}
	# A block given over to one of the landmarks.
	if Landmarks.clears(x, z, BLOCK):
		return {"top": 0.0, "width": 0.0, "rim": 0, "landmark": true}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "tower", x, z])
	if rng.randf() < 0.28:
		return {"top": 0.0, "width": 0.0, "rim": 0}
	# Districts: slow waves of height across the city, with the odd needle.
	var district := sin(x * 0.55) * 34.0 + cos(z * 0.4) * 30.0
	var top := HOME_HEIGHT + district + rng.randf_range(-48.0, 36.0)
	if rng.randf() < 0.07:
		top += rng.randf_range(60.0, 130.0)
	# Nothing stands in the way of the climb.
	top = minf(top, climb.lowest_over(Vector3((x + 0.5) * BLOCK, 0, (z + 0.5) * BLOCK)) - 10.0)
	var middle := Vector2((x + 0.5) * BLOCK, (z + 0.5) * BLOCK)
	var style := posmod(hash(Vector2i(x >> 2, z >> 2)) + x + z, 3)
	var drop := rng.randf_range(48.0, 110.0)
	var pick := rng.randi_range(0, 2)
	var rim := rng.randi_range(0, 3)
	# One tower in five is a hall: wide and hollow in stacks, with a lit way in. A hall never
	# stands where a road passes within reach of its balconies: the road's pylons would stand
	# inside it, and a tower cut short under the deck could not hold its stacks. Such a block
	# gets a plain tower instead, as does one the climb leaves too short for a stack.
	var clear_of_roads := Highways.cap_at(middle, HALL_REACH) == INF
	var on_rails := absf(middle.y - TRACK_Z) < 0.01 and absf(middle.x) < TRACK_REACH + BLOCK
	if posmod(hash([SEED, "hall", x, z]), 100) < hall_share(x, z) and clear_of_roads and top >= HALL_MIN_TOP and not on_rails:
		return {"style": style, "top": roundf(top), "width": [30.0, 33.0, 36.0][pick], "rim": rim, "hall": true}
	# Where a highway passes, the tower stops short under the deck and the road runs over it.
	top = minf(top, Highways.cap_at(middle, 16.0))
	return {"style": style, "setback": floorf((top - drop) / CHUNK.y) * CHUNK.y, "top": roundf(top), "width": [10.0, 13.0, 16.0][pick], "rim": rim}

# What share of towers (percent) are halls with interiors; a world can raise it by district.
func hall_share(_x: int, _z: int) -> int:
	return HALL_SHARE

# The old shuttle: one three-carriage body swinging along the line. A world with a real
# train service turns it off and runs its own on the same track.
func keeps_shuttle() -> bool:
	return true

func _width_at(here: Dictionary, height: float) -> float:
	if height >= float(here.get("setback", INF)):
		return here.width * [0.6, 0.78, 1.0][here.style]
	return here.width

func fill_chunk(root: Node3D, corner: Vector3, key: Vector3i, rng: RandomNumberGenerator) -> void:
	var here := tower(key.x, key.z)
	var middle := Vector3(corner.x + BLOCK * 0.5, 0, corner.z + BLOCK * 0.5)
	var floor_y := corner.y
	var ceiling := corner.y + CHUNK.y
	var width := _width_at(here, floor_y)
	var skin: Material = concrete_types[here.style] if here.has("style") else concrete
	if here.top > floor_y:
		var upper := minf(ceiling, here.top - 1.0)
		if upper > floor_y:
			var roomed := false
			if middle.z == TRACK_Z and absf(middle.x) < TRACK_REACH + BLOCK and upper > TRACK_Y and floor_y < TRACK_Y + 8:
				var wall := (width - 6.0) * 0.5
				if wall > 0:
					for side in [-1,1]:
						block(root, middle + Vector3(0,(floor_y+upper)*0.5,side*(3.0+wall*0.5)), Vector3(width,upper-floor_y,wall),skin)
				if floor_y < TRACK_Y:
					block(root,middle+Vector3.UP*((floor_y+TRACK_Y)*0.5),Vector3(width,TRACK_Y-floor_y,6),skin)
				if upper > TRACK_Y+8:
					block(root,middle+Vector3.UP*((upper+TRACK_Y+8)*0.5),Vector3(width,upper-TRACK_Y-8,6),skin)
			elif _room_slot(here, key, floor_y, upper, ceiling, width) >= 0:
				_room(root, middle, width, floor_y, key, _room_slot(here, key, floor_y, upper, ceiling, width), here)
				roomed = true
			else:
				block(root, middle + Vector3(0, (floor_y + upper) * 0.5, 0), Vector3(width, upper - floor_y, width), skin)
			# Lit floors, a thin band on each face.
			for i in 1:
				if not roomed and rng.randf() < 0.5 + 0.14 * int(here.get("style", 0)):
					var side := rng.randi_range(0, 3)
					var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
					decoration(root, middle + out * (width * 0.5 + 0.03) + Vector3(0, rng.randf_range(floor_y + 1.0, upper - 1.0), 0),
						box_mesh(Vector3(width * (0.35 + 0.19 * int(here.get("style", 0))), 0.22 + 0.15 * int(here.get("style", 0)), 0.05)), window_light, side * PI * 0.5)
			# A ledge to land on, round one face.
			if not roomed and posmod(key.y, int(LEDGE_EVERY / CHUNK.y)) == 0 and rng.randf() < 0.55:
				var side := rng.randi_range(0, 3)
				var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
				var at := middle + out * (width * 0.5 + (1.5 if here.has("hall") else 2.0)) + Vector3(0, floor_y + rng.randf_range(3.0, 9.0), 0)
				var ledge := block(root, at, Vector3(width * 0.8, 0.6, 3.0 if here.has("hall") else 4.0), dark, here.rim, side * PI * 0.5)
				if rng.randf() < 0.24:
					pad(ledge, Vector3(0, 0.3, 0), here.rim)
		# The roof, if it falls in this chunk.
		if here.top > floor_y and here.top <= ceiling:
			var roof := block(root, middle + Vector3(0, here.top - 0.5, 0), Vector3(width + 2.0, 1.0, width + 2.0), dark, here.rim)
			number(roof, 0.5, NEON[here.rim], Vector3(0, 0, width * 0.2))
			if not (key.x == 0 and key.z == 0):
				# A gun on many rooftops, so the city always has something worth reaching.
				var finds := RandomNumberGenerator.new()
				finds.seed = hash([SEED, "roofloot", key.x, key.z])
				if finds.randf() < 0.45:
					add_loot(middle + Vector3(-width * 0.32, here.top + 0.7, width * 0.32), ["launcher", "shotgun", "sniper", "flak", "laser"][finds.randi_range(0, 4)])
				var roll := rng.randf()
				if roll < 0.25:
					pad(roof, Vector3(width * 0.25, 0.5, -width * 0.25), here.rim)
				elif roll < 0.55:
					# Plant rooms and water tanks to duck behind.
					block(root, middle + Vector3(-width * 0.2, here.top + 1.2, -width * 0.2), Vector3(3.5, 2.4, 3.5), concrete, (here.rim + 1) % 4)
				elif roll < 0.65:
					block(root, middle + Vector3(width * 0.25, here.top + 6.0, width * 0.25), Vector3(0.7, 12.0, 0.7), concrete)
	if forest_on:
		_forest_tower(root, key, here, middle, floor_y, ceiling)
	_bridge(root, key, floor_y, ceiling)
	# A sign hung out over an empty block: something to swing from.
	if here.top == 0.0 and not here.has("giant") and not here.has("landmark") and rng.randf() < 0.16:
		var rim := rng.randi_range(0, 3)
		var at := middle + Vector3(rng.randf_range(-10, 10), floor_y + rng.randf_range(2, 12), rng.randf_range(-10, 10))
		var turned := rng.randi_range(0, 1) * PI * 0.5
		if not Highways.hits(at, Vector3(6.0, 2.0, 6.0)) and not on_track(at, Vector3(6.0, 2.0, 6.0)):
			block(root, at, Vector3(12.0, 4.0, 0.5), concrete, rim, turned)

# ---------------------------------------------------------------- towers as trees

# The jungle city. Every tower chunk also carries the parts of a giant tree around it: a round
# bark trunk that swallows the tower's square (fat at the foot, tapering and wobbling up it),
# bark ribs, hanging vines, boughs with leaf clusters off its sides, collars of leaves up tall
# towers, buttress roots under the lowest chunk and, over the roof, a canopy of layered leaf
# masses. They are decoration only (no collision), made from three shared unit shapes
# (cylinder, box, ball) in the shared tree materials, which scale the parts up from nothing
# when the world turns to jungle, so each chunk merges them into a few batches and none are
# drawn in any other biome. All of it is seeded from the tower and chunk, so the same forest
# stands whatever order the chunks stream in.
var forest_on := true            # off only in tests that compare a chunk with and without its tree
const TRUNK_FAT := 1.45          # trunk radius over the tower's half width: wide enough to swallow its corners
const TRUNK_MAX := 20.5          # and never so wide that the trunks of neighbouring blocks (44 m) merge

func _forest_unit(kind: String) -> Mesh:
	return _shared(["forest", kind], func():
		match kind:
			"cylinder":
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.5
				cyl.bottom_radius = 0.5
				cyl.height = 1.0
				cyl.radial_segments = 9
				cyl.rings = 1
				return cyl
			"ball":
				var ball := SphereMesh.new()
				ball.radius = 0.5
				ball.height = 1.0
				ball.radial_segments = 9
				ball.rings = 5
				return ball
		return box_mesh(Vector3.ONE))

# One shaped part, from a unit shape: `size` is its full size in metres.
func _forest_part(root: Node3D, kind: String, at: Vector3, size: Vector3, material: Material, basis: Basis = Basis.IDENTITY) -> void:
	var part := decoration(root, at, _forest_unit(kind), material)
	part.basis = basis * Basis.from_scale(size)

func _trunk_radius(here: Dictionary, height: float, phase: float) -> float:
	var wide := _width_at(here, height) * 0.5 * TRUNK_FAT
	# Buttressed at the foot, and a slow swell up the trunk so no two heights match.
	var flare := 1.0 + 0.3 * exp(-(height - SURFACE_FROM) / 45.0)
	return clampf(wide * flare * (1.0 + 0.05 * sin(height * 0.13 + phase)), 4.0, TRUNK_MAX)

# Whether this chunk of the tower is left open for the way in (a hall's rooms) or the railway.
func _forest_open(here: Dictionary, key: Vector3i, middle: Vector3, floor_y: float, upper: float, ceiling: float, width: float) -> bool:
	if _room_slot(here, key, floor_y, upper, ceiling, width) >= 0:
		return true
	return middle.z == TRACK_Z and absf(middle.x) < TRACK_REACH + BLOCK and upper > TRACK_Y and floor_y < TRACK_Y + 8

func _forest_tower(root: Node3D, key: Vector3i, here: Dictionary, middle: Vector3, floor_y: float, ceiling: float) -> void:
	if here.has("giant") or here.has("landmark") or here.top <= floor_y:
		return
	var upper := minf(ceiling, here.top - 1.0)
	if upper <= floor_y:
		return
	var width := _width_at(here, floor_y)
	var bark := Batch.tree_material(2)
	var leaf := Batch.tree_material(0)
	var dry := Batch.tree_material(1)
	var grove := RandomNumberGenerator.new()   # its own, so the rest of the chunk is unchanged
	grove.seed = hash([SEED, "forest", key.x, key.y, key.z])
	var phase := float(posmod(hash([SEED, "phase", key.x, key.z]), 628)) * 0.01
	var span := upper - floor_y
	var radius := _trunk_radius(here, (floor_y + upper) * 0.5, phase)
	var opened := _forest_open(here, key, middle, floor_y, upper, ceiling, width)
	var roof_chunk: bool = here.top <= ceiling
	if not opened:
		# The trunk: a round bark column over the tower, up to just under the roof.
		var top_y: float = here.top - 0.7 if roof_chunk else upper
		_forest_part(root, "cylinder", middle + Vector3(0, (floor_y + top_y) * 0.5, 0), Vector3(radius * 2.0, top_y - floor_y, radius * 2.0), bark)
		# Ribs of bark standing proud of it.
		for k in 6:
			var angle := (k + grove.randf() * 0.7) * TAU / 6.0
			var out := Vector3(cos(angle), 0, sin(angle))
			_forest_part(root, "box", middle + out * radius + Vector3(0, (floor_y + top_y) * 0.5, 0), Vector3(grove.randf_range(1.0, 1.8), top_y - floor_y, grove.randf_range(1.6, 2.6)), bark, Basis(Vector3.UP, -angle))
		# Vines hanging down it.
		for k in 4:
			var angle := grove.randf() * TAU
			var long := span * grove.randf_range(0.5, 0.95)
			_forest_part(root, "box", middle + Vector3(cos(angle), 0, sin(angle)) * (radius + 0.5) + Vector3(0, upper - long * 0.5, 0), Vector3(0.32, long, 0.32), dry)
	# Boughs off its sides, each ending in a leaf cluster. Not over a road or the railway.
	if not opened and grove.randf() < 0.7:
		for k in grove.randi_range(1, 2):
			var angle := grove.randf() * TAU
			var out := Vector3(cos(angle), 0, sin(angle))
			var long := grove.randf_range(6.0, 10.0)
			var pitch := grove.randf_range(0.25, 0.5)
			var thick := grove.randf_range(1.1, 1.8)
			var base := middle + out * (radius - 1.0) + Vector3(0, floor_y + span * grove.randf_range(0.3, 0.8), 0)
			var tip := base + out * long * cos(pitch) + Vector3(0, long * sin(pitch), 0)
			if Highways.hits(tip, Vector3(5.0, 5.0, 5.0)) or on_track(tip, Vector3(5.0, 5.0, 5.0)):
				continue
			_forest_part(root, "box", (base + tip) * 0.5, Vector3(long, thick, thick), bark, Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, pitch))
			var size := grove.randf_range(4.5, 7.0)
			_forest_part(root, "ball", tip + Vector3(0, size * 0.15, 0), Vector3(size, size * 0.72, size), leaf if k == 0 else dry)
	# A collar of leaves partway up the tall ones.
	if not opened and posmod(key.y, 4) == 2:
		for k in 5:
			var angle := (k + grove.randf() * 0.5) * TAU / 5.0
			var size := grove.randf_range(5.0, 8.0)
			_forest_part(root, "ball", middle + Vector3(cos(angle), 0, sin(angle)) * (radius + 1.5) + Vector3(0, floor_y + span * grove.randf_range(0.3, 0.7), 0), Vector3(size, size * 0.6, size), leaf if k % 3 else dry)
	# Buttress roots under the lowest chunk: they flare out and down.
	if floor_y <= SURFACE_FROM + 0.01:
		_forest_roots(root, middle, radius, floor_y, grove, bark)
	# The canopy: layered masses over the roof, on the roof's own side of the trunk.
	if roof_chunk and not (key.x == 0 and key.z == 0):
		_forest_canopy(root, middle, here, radius, grove, leaf, dry)

func _forest_roots(root: Node3D, middle: Vector3, radius: float, floor_y: float, grove: RandomNumberGenerator, bark: Material) -> void:
	for k in 8:
		var angle := (k + grove.randf() * 0.6) * TAU / 8.0
		var out := Vector3(cos(angle), 0, sin(angle))
		var long := grove.randf_range(8.0, 13.0)
		var drop := grove.randf_range(0.5, 0.8)
		var base := middle + out * (radius - 2.0) + Vector3(0, floor_y + 1.0, 0)
		var tip := base + out * long * cos(drop) - Vector3(0, long * sin(drop), 0)
		_forest_part(root, "box", (base + tip) * 0.5, Vector3(long, grove.randf_range(2.0, 3.2), grove.randf_range(2.4, 4.0)), bark, Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, -drop))

func _forest_canopy(root: Node3D, middle: Vector3, here: Dictionary, radius: float, grove: RandomNumberGenerator, leaf: Material, dry: Material) -> void:
	var top: float = here.top
	var spread := clampf(radius * 1.9, 11.0, 21.5)
	for tier in 3:
		var tier_radius := spread * (1.0 - 0.27 * tier)
		var y := top + 6.0 + tier * 5.5
		_forest_part(root, "ball", middle + Vector3(0, y, 0), Vector3(tier_radius * 2.0, 4.2 + tier, tier_radius * 2.0), leaf)
		for k in 6:
			var angle := (k + grove.randf() * 0.8) * TAU / 6.0 + tier * 0.5
			var size := tier_radius * grove.randf_range(0.5, 0.8)
			_forest_part(root, "ball", middle + Vector3(cos(angle), 0, sin(angle)) * tier_radius * 0.72 + Vector3(0, y + grove.randf_range(-0.8, 0.9), 0), Vector3(size, size * 0.55, size), dry if (k + tier) % 3 == 0 else leaf)

# ---------------------------------------------------------------- buildings you can enter

# Halls are wide towers (30 to 36 m) that are hollow for stacks of three chunks, every so
# often up their height. Each chunk holds two floors of 7 m, linked by sloped stairs 4 m
# wide with a landing at each end, and the stack is capped with a double-height atrium, a
# gallery and a gun. On every floor: a stair hall down each side, and between them a front
# room and a back room, joined by doorways (the layout of the dividing wall varies, and the
# lift stands in an alcove in the back room). The ground floor of a stack is a lobby with a
# reception desk. A lift runs up the back room, timed so each hands you on to the next.
#
# The way up zigzags: up the west stair, through the back room, up the east stair, through
# the front room, up the west stair again. The way in is a lit portal on one face, under an
# awning and a balcony, with light running up that whole face.
const ROOM_EVERY := 5          # chunks from the start of one stack to the next, up a tower
const ROOM_STACK := 4          # chunks in a stack
const ROOM_FROM := 150.0       # no stack starts below this: nobody plays down there
const STOREY := 7.0            # one floor, floor to floor
const LIFT_PERIOD := 16.0      # seconds for a lift to go up, wait, come down, wait

var _fm := Vector3.ZERO        # the frame the room is built in: its middle,
var _fo := Vector3.FORWARD     # which way is out through the front wall,
var _fa := Vector3.RIGHT       # which way is along it,
var _ft := 0.0                 # the turn that lines a block up with them,
var _fskin: Material           # and the walls' material
var lifts: Array = []

# Which chunk of a stack this is (0 is the entrance), or -1 for a solid chunk.
func _room_slot(here: Dictionary, key: Vector3i, floor_y: float, upper: float, ceiling: float, _width: float) -> int:
	if not here.has("hall") or (key.x == 0 and key.z == 0):
		return -1
	var slot := _stack_slot(key.x, key.z, key.y)
	if slot < 0:
		return -1
	# The whole stack has to be inside the tower, with a solid chunk over it. A road or the
	# climb that cut the tower short leaves the stacks that no longer fit out altogether.
	var stack_floor := floor_y - slot * CHUNK.y
	var stack_top := stack_floor + ROOM_STACK * CHUNK.y
	if stack_floor < ROOM_FROM or upper < ceiling - 0.01 or here.top < stack_top + CHUNK.y:
		return -1
	return slot

# Where a chunk row falls in its tower's stacks: 0 to 2, or -1 between them.
func _stack_slot(x: int, z: int, row: int) -> int:
	var tag := hash([SEED, "rooms", x, z])
	var slot := posmod(row + posmod(tag, ROOM_EVERY), ROOM_EVERY)
	return slot if slot < ROOM_STACK else -1

# The face a stack's way in is on (0 to 3), the same all up the stack. `start` is its first chunk row.
func _stack_side(x: int, z: int, start: int) -> int:
	var seg := RandomNumberGenerator.new()
	seg.seed = hash([SEED, "roomseg", x, z, start])
	return seg.randi_range(0, 3)

# Which way a hall's way in faces at this height, as a block step, or ZERO where there is
# no stack. Bridges and stones keep off that face, so nothing blocks the balcony.
func entrance_step(x: int, z: int, height: float) -> Vector2i:
	var here := tower(x, z)
	if not here.has("hall"):
		return Vector2i.ZERO
	var row := floori(height / CHUNK.y)
	var slot := _stack_slot(x, z, row)
	if slot < 0:
		return Vector2i.ZERO
	var stack_floor := float(row - slot) * CHUNK.y
	if stack_floor < ROOM_FROM or here.top < stack_floor + (ROOM_STACK + 1) * CHUNK.y or (x == 0 and z == 0):
		return Vector2i.ZERO
	if absf((z + 0.5) * BLOCK - TRACK_Z) < 0.01 and absf((x + 0.5) * BLOCK) < TRACK_REACH + BLOCK:
		return Vector2i.ZERO
	var turn := _stack_side(x, z, row - slot) * PI * 0.5
	return Vector2i(roundi(-sin(turn)), roundi(-cos(turn)))

# A point in the room's frame: a out through the front wall, b along it, y in the world.
func _p(a: float, b: float, y: float) -> Vector3:
	return _fm + _fo * a + _fa * b + Vector3(0, y, 0)

# A solid box spanning a0..a1, b0..b1 and y0..y1 in the room's frame.
func _bx(root: Node3D, a0: float, a1: float, b0: float, b1: float, y0: float, y1: float, material: Material = null) -> StaticBody3D:
	if a1 - a0 < 0.02 or b1 - b0 < 0.02 or y1 - y0 < 0.02:
		return null
	return block(root, _p((a0 + a1) * 0.5, (b0 + b1) * 0.5, (y0 + y1) * 0.5), Vector3(b1 - b0, y1 - y0, a1 - a0),
		material if material else _fskin, -1, _ft, true)

# A floor over the whole footprint, minus holes: each [a0, a1, b0, b1], inside the walls.
func _slab(root: Node3D, reach: float, y_top: float, thick: float, holes: Array) -> void:
	var cuts: Array = [-reach, reach]
	for h in holes:
		cuts.append(clampf(h[0], -reach, reach))
		cuts.append(clampf(h[1], -reach, reach))
	cuts.sort()
	for i in cuts.size() - 1:
		var a0: float = cuts[i]
		var a1: float = cuts[i + 1]
		if a1 - a0 < 0.02:
			continue
		var mid := (a0 + a1) * 0.5
		var live: Array = []
		var across: Array = [-reach, reach]
		for h in holes:
			if h[0] <= mid and mid <= h[1]:
				live.append(h)
				across.append(clampf(h[2], -reach, reach))
				across.append(clampf(h[3], -reach, reach))
		across.sort()
		for j in across.size() - 1:
			var b0: float = across[j]
			var b1: float = across[j + 1]
			var inside := false
			for h in live:
				if h[2] <= (b0 + b1) * 0.5 and (b0 + b1) * 0.5 <= h[3]:
					inside = true
			if not inside:
				_bx(root, a0, a1, b0, b1, y_top - thick, y_top)

# One outside wall across the whole footprint, with any number of openings: each has the
# middle of it along the wall (u), its height off the floor (bottom), its width and height.
# Openings that end at the same height share one lintel piece, which keeps the piece count down.
func _face(root: Node3D, a0: float, a1: float, reach: float, ylo: float, yhi: float, openings: Array) -> void:
	if openings.is_empty():
		_bx(root, a0, a1, -reach, reach, ylo, yhi)
		return
	var list := openings.duplicate()
	list.sort_custom(func(p, q): return float(p.u) < float(q.u))
	var level := true
	var top0: float = float(list[0].bottom) + float(list[0].high)
	for w in list:
		if absf(float(w.bottom) + float(w.high) - top0) > 0.01:
			level = false
	if level:
		_bx(root, a0, a1, -reach, reach, ylo + top0, yhi)
	var edge := -reach
	for w in list:
		var left: float = float(w.u) - float(w.wide) * 0.5
		var right: float = float(w.u) + float(w.wide) * 0.5
		var low: float = ylo + float(w.bottom)
		var high: float = low + float(w.high)
		_bx(root, a0, a1, edge, left, ylo, ylo + top0 if level else yhi)
		_bx(root, a0, a1, left, right, ylo, low)
		if not level:
			_bx(root, a0, a1, left, right, high, yhi)
		edge = right
	_bx(root, a0, a1, edge, reach, ylo, ylo + top0 if level else yhi)

# A wall running along a at b, with a doorway at a = door.
func _wall_a(root: Node3D, half: float, b: float, ylo: float, yhi: float, door: float) -> void:
	var wide := 2.6
	_bx(root, -half, door - wide * 0.5, b - 0.2, b + 0.2, ylo, yhi)
	_bx(root, door + wide * 0.5, half, b - 0.2, b + 0.2, ylo, yhi)
	_bx(root, door - wide * 0.5, door + wide * 0.5, b - 0.2, b + 0.2, ylo + 3.2, yhi)

# A wall running along b at a, with a doorway at each of the b positions given.
func _wall_b(root: Node3D, reach: float, a: float, ylo: float, yhi: float, doors: Array, wide: float) -> void:
	var edge := -reach
	for d in doors:
		_bx(root, a - 0.2, a + 0.2, edge, float(d) - wide * 0.5, ylo, yhi)
		_bx(root, a - 0.2, a + 0.2, float(d) - wide * 0.5, float(d) + wide * 0.5, ylo + 3.2, yhi)
		edge = float(d) + wide * 0.5
	_bx(root, a - 0.2, a + 0.2, edge, reach, ylo, yhi)

# A stair: a slope from (a0, ya) to (a1, yb) between b0 and b1, with a lit line on each tread.
func _ramp(root: Node3D, a0: float, a1: float, b0: float, b1: float, ya: float, yb: float, tint: Color) -> void:
	var up := _p(a1, 0.0, yb) - _p(a0, 0.0, ya)
	var length := up.length()
	var dir := up / length
	var x := _fa
	var y := dir.cross(x)
	if y.y < 0.0:
		x = -x
		y = dir.cross(x)
	y = y.normalized()
	var body := block(root, _p((a0 + a1) * 0.5, (b0 + b1) * 0.5, (ya + yb) * 0.5) - y * 0.3, Vector3(b1 - b0, 0.6, length), _fskin, -1, 0.0, true)
	body.basis = Basis(x, y, dir)
	var strip := box_mesh(Vector3(b1 - b0 - 0.3, 0.04, 0.1))
	var z := -length * 0.5 + 0.7
	while z < length * 0.5 - 0.3:
		decoration(body, Vector3(0, 0.31, z), strip, glow(tint))
		z += 1.0

# A lift platform that rides one chunk's height (or `travel` of it), timed by `phase`.
func _lift(key: Vector3i, at: Vector3, travel: float, phase: float, tint: Color) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.set_meta("slick", true)
	var size := Vector3(3.0, 0.4, 3.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	decoration(body, Vector3.ZERO, box_mesh(size), dark)
	decoration(body, Vector3.ZERO, _edge_mesh(size), glow(tint))
	body.rotation.y = _ft
	add_child(body)
	body.position = at
	lifts.append({"body": body, "key": key, "at": at, "travel": travel, "phase": phase})

# 0 at the bottom, 1 at the top, waiting at each end. Offset by half a period, one lift is
# waiting at the bottom while the one below it waits at the top.
func _lift_height(u: float) -> float:
	if u < 0.1 or u >= 0.9:
		return 0.0
	if u < 0.4:
		return smoothstep(0.1, 0.4, u)
	if u < 0.6:
		return 1.0
	return 1.0 - smoothstep(0.6, 0.9, u)

func _move_lifts() -> void:
	if lifts.is_empty():
		return
	# Wall-clock time, so everyone in a room sees the lifts in the same place.
	var time := fmod(Time.get_unix_time_from_system(), 10000.0)
	var i := lifts.size() - 1
	while i >= 0:
		var lift: Dictionary = lifts[i]
		if not is_instance_valid(lift.body) or not chunks.has(lift.key):
			if is_instance_valid(lift.body):
				lift.body.queue_free()
			lifts.remove_at(i)
		else:
			var u := fposmod(time / LIFT_PERIOD + float(lift.phase), 1.0)
			lift.body.position = lift.at + Vector3(0, float(lift.travel) * _lift_height(u), 0)
		i -= 1

# Something to look at on a floor: a desk and screen, a couch, a server rack, or crates.
func _furnish(root: Node3D, theme: int, a: float, b: float, y: float, tint: Color) -> void:
	match theme:
		0:
			_bx(root, a - 0.5, a + 0.5, b - 1.1, b + 1.1, y, y + 0.8)
		1:
			_bx(root, a - 0.55, a + 0.55, b - 1.2, b + 1.2, y, y + 0.55)
			_bx(root, a + 0.35, a + 0.6, b - 1.2, b + 1.2, y + 0.55, y + 1.2)
		2:
			_bx(root, a - 0.5, a + 0.5, b - 0.6, b + 0.6, y, y + 2.4)
		3:
			_bx(root, a - 0.8, a + 0.8, b - 0.8, b + 0.8, y, y + 1.4)
			_bx(root, a - 0.5, a + 0.5, b - 0.5, b + 0.5, y + 1.4, y + 2.4)
		4:
			# A server room: three racks in a row.
			for k in [-0.95, 0.0, 0.95]:
				_bx(root, a - 0.45, a + 0.45, b + k - 0.4, b + k + 0.4, y, y + 2.2)
		5:
			# A bar: a long counter with stools and a shelf behind it.
			_bx(root, a - 0.3, a + 0.3, b - 1.2, b + 1.2, y, y + 1.05)
			for k in [-0.8, 0.0, 0.8]:
				_bx(root, a - 1.0, a - 0.6, b + k - 0.2, b + k + 0.2, y, y + 0.55)
			_bx(root, a + 0.6, a + 0.9, b - 1.1, b + 1.1, y + 1.5, y + 1.65)
		6:
			# Bunks: two beds one above the other, a post at each end.
			_bx(root, a - 0.5, a + 0.5, b - 1.1, b + 1.1, y + 0.35, y + 0.6)
			_bx(root, a - 0.5, a + 0.5, b - 1.1, b + 1.1, y + 1.45, y + 1.7)
			for k in [-1.1, 1.1]:
				_bx(root, a - 0.5, a - 0.4, b + k - 0.05, b + k + 0.05, y, y + 1.7)
		_:
			# Planters.
			for k in [-0.7, 0.7]:
				_bx(root, a - 0.5, a + 0.5, b + k - 0.45, b + k + 0.45, y, y + 0.6)

func _room(root: Node3D, middle: Vector3, width: float, floor_y: float, key: Vector3i, slot: int, here: Dictionary) -> void:
	var side := _stack_side(key.x, key.z, key.y - slot)    # the face with the way in, the same all up the stack
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "room", key.x, key.y, key.z])
	_ft = side * PI * 0.5
	_fm = middle
	_fo = Vector3(-sin(_ft), 0.0, -cos(_ft))
	_fa = Vector3(cos(_ft), 0.0, -sin(_ft))
	_fskin = concrete_types[here.style]
	var reach := width * 0.5               # to the outside of the walls
	var half := reach - 1.0                # to the inside
	var y0 := floor_y + 1.2                # the top of the floor
	var ceiling := floor_y + CHUNK.y
	var last := slot == ROOM_STACK - 1
	var tint: Color = NEON[here.rim]
	var lit := glow(tint)
	var bright := glow(tint.lightened(0.5))
	var wall_b := half - 4.2               # the walls of the stair halls, at b = +/- wall_b: halls 4 m wide
	var inner_b := wall_b - 0.2            # to the inside of them
	var span := half * 2.0 - 6.0           # how far each stair runs, between its landings
	var near := half - 3.0                 # where a stair leaves the near landing
	var far := -half + 3.0                 # and where it reaches the far one
	# Lifts alternate sides up the stack, so one never rides up into the next one's platform.
	var lift_b := -1.7 if slot % 2 == 0 else 1.7
	var lift_hole := [-half + 0.3, -half + 3.5, lift_b - 1.6, lift_b + 1.6]
	var arrive_hole := [-half + 0.3, -half + 3.5, -lift_b - 1.6, -lift_b + 1.6]
	var mid_top := y0 + STOREY             # the top of the middle floor

	# Floors. The first chunk of a stack has a solid floor; the others are open where the
	# stair from below arrives (east side) and where the lift goes through.
	var floor_holes: Array = []
	if slot > 0:
		floor_holes = [[far + 0.33 * span, near, half - 4.0, half], arrive_hole]
	_slab(root, reach, y0, 2.2, floor_holes)
	if not last:
		_slab(root, reach, mid_top, 1.0, [[far, near - 0.5 * span, -half, -half + 4.0], lift_hole])
	else:
		# The atrium: a gallery along the back wall, with the lift's way through it, and a
		# catwalk out from the lift over the open floor below.
		_slab(root, reach, mid_top, 1.0, [[far, reach, -reach, reach], lift_hole])
		_bx(root, -half + 5.0, half * 0.35, -1.6, 1.6, mid_top - 0.5, mid_top)
		# and a landing in front of the lift hole, so the two halves of the gallery join
		_bx(root, far, -half + 3.5, -inner_b, lift_b - 1.6, mid_top - 1.0, mid_top)
		_bx(root, far, -half + 3.5, lift_b + 1.6, inner_b, mid_top - 1.0, mid_top)
		_bx(root, -half + 3.5, -half + 5.0, -inner_b, inner_b, mid_top - 1.0, mid_top)

	# The outside. Windows on the front and back of every floor, solid on the sides. The
	# way in is a wide doorway level with the balcony.
	var win_w := minf(4.4, inner_b - 3.2 - 1.6)
	var win_u := (3.2 + inner_b) * 0.5
	var low_front := [{"u": -win_u, "bottom": 1.0, "wide": win_w, "high": 3.4}, {"u": win_u, "bottom": 1.0, "wide": win_w, "high": 3.4},
		{"u": 0.0, "bottom": 0.0, "wide": 6.4, "high": 4.4}]
	var high_front := [{"u": -win_u, "bottom": 1.0, "wide": win_w, "high": 3.0}, {"u": win_u, "bottom": 1.0, "wide": win_w, "high": 3.0}]
	var win_back := [{"u": 0.0, "bottom": 1.0, "wide": inner_b * 1.3, "high": 3.0}]
	var floors: Array = [[y0, y0 + STOREY - 1.0], [mid_top, ceiling]]
	for i in 2:
		var f: Array = floors[i]
		_face(root, half, reach, reach, f[0], f[1], (low_front if slot == 0 else high_front) if i == 0 else high_front)
		_face(root, -reach, -half, reach, f[0], f[1], win_back)
		# A balcony outside the way in, level with each floor.
		block(root, _p(reach + 1.6, 0.0, f[0] - 0.3), Vector3(12.0, 0.6, 3.2), dark, here.rim, _ft, true)
	if last:
		_face(root, half, reach, reach, y0 + STOREY - 1.0, mid_top, [])
		_face(root, -reach, -half, reach, y0 + STOREY - 1.0, mid_top, [])
	_bx(root, -half, half, half, reach, y0, ceiling)
	_bx(root, -half, half, -reach, -half, y0, ceiling)
	_dress_outside(root, reach, y0, mid_top, ceiling, slot, lit, bright)

	# Inside: a hall down each side, a front room and a back room between. The doors into
	# the halls are by the near landings on the first floor and the far landings on the next.
	var door_near := half - 1.5
	var door_far := -half + 1.5
	for i in 2:
		if last and i == 1:
			break
		var f: Array = floors[i]
		var top: float = f[1] if i == 0 else ceiling - 1.0
		var door := door_near if i == 0 else door_far
		for b in [-wall_b, wall_b]:
			_wall_a(root, half, b, f[0], top, door)
		# The lift stands in an alcove at the back, open to the front.
		for b in [-3.6, 3.6]:
			_bx(root, -half, -half + 5.5, b - 0.2, b + 0.2, f[0], top)
		# The dividing wall changes from floor to floor, and the entrance floor is a lobby.
		var lobby := slot == 0 and i == 0
		var plan := 2 if lobby else rng.randi_range(0, 2)
		match plan:
			0:
				_wall_b(root, inner_b, 0.0, f[0], top, [0.0], 3.2)
			1:
				_wall_b(root, inner_b, 0.0, f[0], top, [-inner_b * 0.5, inner_b * 0.5], 2.6)
			_:
				for b in [-inner_b * 0.5, inner_b * 0.5]:
					_bx(root, -0.6, 0.6, b - 0.6, b + 0.6, f[0], top)
		# Lights under the ceiling of the floor.
		for b in [-inner_b * 0.5, inner_b * 0.5]:
			decoration(root, _p(-half * 0.5, b, top - 0.1), box_mesh(Vector3(0.3, 0.1, half * 0.8)), window_light, _ft)
			decoration(root, _p(half * 0.5, b, top - 0.1), box_mesh(Vector3(0.3, 0.1, half * 0.8)), window_light, _ft)
		# A lit bar over each doorway.
		for b in [-wall_b, wall_b]:
			decoration(root, _p(door, b, f[0] + 3.1), box_mesh(Vector3(0.5, 0.1, 2.0)), lit, _ft)
		# Furniture, a different kind in each room.
		var gap := inner_b * 0.78
		if lobby:
			_lobby(root, half, inner_b, f[0], lit)
		for pair in [[half * 0.55, 0], [-half * 0.35, 1]]:
			if lobby and pair[1] == 0:
				continue
			var theme := rng.randi_range(0, 7)
			if pair[1] == 1 and theme == 0 and rng.randf() < 0.5:
				theme = 2
			for b in [-gap, gap]:
				_furnish(root, theme, pair[0], b, f[0], tint)
	if last:
		for b in [-inner_b * 0.5, inner_b * 0.5]:
			decoration(root, _p(0.0, b, ceiling - 0.1), box_mesh(Vector3(0.3, 0.1, half * 1.6)), window_light, _ft)

	# Stairs. West: up from the near landing to the far one. East: back the other way.
	_ramp(root, near, far, -half + 0.1, -half + 3.9, y0, mid_top, tint)
	if not last:
		_ramp(root, far, near, half - 3.9, half - 0.1, mid_top, mid_top + STOREY, tint)

	# The lift: this chunk's floor to the next one (or the gallery, in the atrium).
	var phase := 0.5 * float(slot)
	_lift(key, _p(-half + 1.9, lift_b, y0 - 0.15), STOREY if last else STOREY * 2.0, phase, tint)

	# Things worth the climb.
	var guns := ["launcher", "shotgun", "sniper", "flak", "laser"]
	if last:
		add_loot(_p(half * 0.35 - 1.0, 0.0, mid_top + 0.8), guns[rng.randi_range(0, 4)])
		add_loot(_p(-half + 1.6, half * 0.45, mid_top + 0.8), "ammo")
		add_loot(_p(-half + 1.6, -half * 0.45, mid_top + 0.8), "ammo")
	else:
		add_loot(_p(-1.5, 0.0, mid_top + 0.8), guns[rng.randi_range(0, 4)] if rng.randf() < 0.5 else "ammo")
	if rng.randf() < 0.6:
		add_loot(_p(half - 1.5, half - 2.0, y0 + 0.8), "health")

# The reception on the entrance floor: a long desk with a lit sign over it, a sign across
# the front wall, and a strip of light on the floor leading in from the door.
func _lobby(root: Node3D, half: float, inner_b: float, y: float, lit: Material) -> void:
	_bx(root, half - 6.4, half - 5.0, -inner_b + 1.2, -4.2, y, y + 1.1)
	_bx(root, half - 5.0, half - 4.0, -inner_b + 1.2, -inner_b + 2.4, y, y + 1.1)
	for k in 5:
		decoration(root, _p(half - 1.0 - k * 1.8, 0.0, y + 0.08), box_mesh(Vector3(0.5, 0.04, 1.0)), lit, _ft)

# What shows the way in from outside: stripes of light up the face with the door, and a lit
# frame round the doorway itself. Only decoration: nothing here is solid. The bands, awning,
# corner blades and crown were taken out as clutter.
func _dress_outside(root: Node3D, reach: float, y0: float, mid_top: float, ceiling: float, slot: int, lit: Material, bright: Material) -> void:
	var floor_y := y0 - 1.2
	# Stripes of light up the face with the way in, the full height of the chunk.
	for s in [-1.0, 1.0]:
		decoration(root, _p(reach + 0.25, s * (reach - 1.7), floor_y + CHUNK.y * 0.5), box_mesh(Vector3(0.5, CHUNK.y - 0.2, 0.4)), bright, _ft)
		decoration(root, _p(reach + 0.25, s * (reach - 2.7), floor_y + CHUNK.y * 0.5), box_mesh(Vector3(0.5, CHUNK.y - 0.2, 0.16)), lit, _ft)
	if slot == 0:
		# The portal: a lit frame round the doorway.
		for s in [-1.0, 1.0]:
			decoration(root, _p(reach + 0.3, s * 3.55, y0 + 2.7), box_mesh(Vector3(0.6, 5.4, 0.6)), bright, _ft)
		decoration(root, _p(reach + 0.3, 0.0, y0 + 5.0), box_mesh(Vector3(7.8, 0.7, 0.6)), bright, _ft)

# The skybridge from a block to the next one east or south, if there is one.
func bridge(x: int, z: int, step: Vector2i, level: int = 0) -> Dictionary:
	var here := tower(x, z)
	var there := tower(x + step.x, z + step.y)
	if here.top == 0.0 or there.top == 0.0:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "bridge", x, z, step.x, level])
	var roll := rng.randf()
	# Crossings at three levels, so the air between towers is a lattice rather than a gap.
	var height := minf(here.top, there.top) - rng.randf_range(6.0, 40.0) - 46.0 * level
	var near_width := _width_at(here,height)
	var length: float = BLOCK - (near_width + _width_at(there,height)) * 0.5
	# Where two halls face across a narrow street there is no room for stepping stones: bridge it.
	if roll > [0.5, 0.4, 0.3][level] and length >= SHORT_GAP:
		return {}
	if _faces_entrance(x, z, step, height) or _faces_entrance(x + step.x, z + step.y, -step, height):
		return {}
	var along := Vector3(step.x, 0, step.y)
	var at: Vector3 = Vector3((x + 0.5) * BLOCK, height, (z + 0.5) * BLOCK) + along * (near_width * 0.5 + length * 0.5)
	var size := Vector3(length, 0.6, 3.0) if step.x else Vector3(3.0, 0.6, length)
	var rim := rng.randi_range(0, 3)
	# A crossing never runs through a highway or its traffic, or along the railway.
	if Highways.hits(at, size * 0.5) or on_track(at, size * 0.5):
		return {}
	return {"at": at, "size": size, "rim": rim}

const SHORT_GAP := 14.0        # streets narrower than this get a bridge, not stepping stones

# Whether the way in of a hall's stack at this height looks out along `step`: a bridge or
# a stone there would stand on the balcony.
func _faces_entrance(x: int, z: int, step: Vector2i, height: float) -> bool:
	# A hall's whole stack is at risk, and so is a little over and under it.
	for lift in [-3.0, 0.0, 3.0]:
		if entrance_step(x, z, height + lift) == step:
			return true
	return false

# A skybridge to the next tower east or south, where both are tall enough.
func _bridge(root: Node3D, key: Vector3i, floor_y: float, ceiling: float) -> void:
	for level in 3:
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var span := bridge(key.x, key.z, step, level)
			if not span.is_empty():
				if span.at.y >= floor_y and span.at.y < ceiling:
					block(root, span.at, span.size, dark, span.rim)
				continue
			# No bridge here: two stepping platforms across the gap instead.
			for stone in stones(key.x, key.z, step, level):
				if stone.at.y >= floor_y and stone.at.y < ceiling:
					block(root, stone.at, Vector3(6.0, 0.8, 6.0), dark, stone.rim)

# Two platforms spaced across the gap between two towers, close enough to hop between.
func stones(x: int, z: int, step: Vector2i, level: int) -> Array:
	var here := tower(x, z)
	var there := tower(x + step.x, z + step.y)
	if here.top == 0.0 or there.top == 0.0:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "stones", x, z, step.x, level])
	if rng.randf() > 0.55:
		return []
	var height := minf(here.top, there.top) - rng.randf_range(6.0, 40.0) - 46.0 * level
	var near_width := _width_at(here, height)
	var length: float = BLOCK - (near_width + _width_at(there, height)) * 0.5
	if length < SHORT_GAP or _faces_entrance(x, z, step, height) or _faces_entrance(x + step.x, z + step.y, -step, height):
		return []
	var along := Vector3(step.x, 0, step.y)
	var start := Vector3((x + 0.5) * BLOCK, height, (z + 0.5) * BLOCK) + along * (near_width * 0.5)
	var found: Array = []
	for k in 2:
		found.append({"at": start + along * (length * (k + 1) / 3.0) + Vector3(0, rng.randf_range(-1.5, 1.5), 0), "rim": rng.randi_range(0, 3)})
	return found.filter(func(s): return not Highways.hits(s.at, Vector3(3.0, 0.4, 3.0)) and not on_track(s.at, Vector3(3.0, 0.4, 3.0)))

# Whether a box (middle, half sizes) is in the train's way: the space over the rail, from the
# track to the top of the slot cut through the towers, the whole length of the line.
func on_track(at: Vector3, half: Vector3) -> bool:
	return absf(at.z - TRACK_Z) < half.z + 3.5 and absf(at.x) < TRACK_REACH + 30.0 + half.x \
		and at.y + half.y > TRACK_Y - 0.5 and at.y - half.y < TRACK_Y + 8.0

# Whether a tower stands where a path platform would go.
func blocked(at: Vector3, half: float) -> bool:
	if Landmarks.blocks(at, half) or Highways.hits(at, Vector3(half, half, half)):
		return true
	if absf(at.z - TRACK_Z) < half + 5 and absf(at.x) < TRACK_REACH + half + 6 and absf(at.y - TRACK_Y - 4) < 5:
		return true
	var x := floori(at.x / BLOCK)
	var z := floori(at.z / BLOCK)
	if x == -4 and z == -3:
		return true
	for i in range(x - 1, x + 2):
		for k in range(z - 1, z + 2):
			var here := tower(i, k)
			var reach := 0.0
			if here.has("giant"):
				reach = 24.0
			elif here.top > at.y - 3.0:
				reach = _width_at(here,at.y - 3.0) * 0.5 + (5.0 if here.has("hall") else 1.5)
			else:
				continue
			if maxf(absf(at.x - (i + 0.5) * BLOCK), absf(at.z - (k + 0.5) * BLOCK)) < reach + half:
				return true
	return false

# ---------------------------------------------------------------- the distance

func build_far() -> void:
	far_walls = Far.batch(self, Far.box(), far_material)
	var items: Array = []
	for row in range(-FAR, FAR + 1):
		_far_row(far_centre, row, items)
	Far.fill(far_walls, items)
	_build_giants()

var far_trees := false

func far_look(trees: bool) -> void:
	if trees == far_trees or far_walls == null:
		return
	far_trees = trees
	var mesh := Far.tower_box() if trees else Far.box()
	far_walls.set_meta("mesh", mesh)
	if far_walls.multimesh:
		far_walls.multimesh.mesh = mesh

# As you travel, the next field of silhouettes is worked out a little at a time.
func update_far() -> void:
	if next_row > FAR:
		var moved := (Vector2i(centre.x, centre.z) - far_centre).abs()
		if moved.x < 5 and moved.y < 5:
			return
		next_centre = Vector2i(centre.x, centre.z)
		next_row = -FAR
		next_items = []
	# Work rows until about 1.5 ms is spent (at least one), instead of a fixed count.
	var began := Time.get_ticks_usec()
	while next_row <= FAR:
		_far_row(next_centre, next_row, next_items)
		next_row += 1
		if Time.get_ticks_usec() - began > 1500:
			break
	if next_row > FAR:
		far_centre = next_centre
		Far.fill(far_walls, next_items)

func _far_row(middle: Vector2i, row: int, items: Array) -> void:
	var z := middle.y + row
	for x in range(middle.x - FAR, middle.x + FAR + 1):
		if Vector2(x - middle.x, row).length() > FAR:
			continue
		var here := tower(x, z)
		if here.top == 0.0:
			continue
		var at := Vector3((x + 0.5) * BLOCK, 0, (z + 0.5) * BLOCK)

		# A touch narrower and lower than the real one, which hides it where both are drawn.
		var split := minf(here.top, here.get("setback", here.top))
		var roof_width := _width_at(here, here.top)
		var skin: Color = concrete_types[here.style].albedo_color if here.has("style") else concrete.albedo_color
		items.append(Far.item(at + Vector3.UP * (split * 0.5),Vector3(here.width,split,here.width),skin,0.0,Color.TRANSPARENT,true))
		if split < here.top:
			items.append(Far.item(at + Vector3.UP * ((split+here.top)*0.5),Vector3(roof_width,here.top-split,roof_width),skin,0.0,Color.TRANSPARENT,true))
		var roof: Vector3 = at + Vector3.UP * (here.top - 0.5)
		var fate := Biomes.at(roof, home)
		items.append(Far.deck(roof, Vector3(roof_width + 1.9, 0.94, roof_width + 1.9), Color(0.11, 0.095, 0.085), 0.0, fate))
		if here.has("hall"):
			_far_stripes(x, z, here, at, items)
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			for level in 3:
				var span := bridge(x, z, step, level)
				if not span.is_empty():
					items.append(Far.deck(span.at, span.size * 0.97, Color(0.11, 0.095, 0.085), 0.0, Biomes.at(span.at, home)))

# A lit stripe at each corner of a hall's entrance face for each stack up it, so a hall shows
# from far off. These are lamps in the far layer: the real stripes take over close to.
func _far_stripes(x: int, z: int, here: Dictionary, at: Vector3, items: Array) -> void:
	var offset := posmod(hash([SEED, "rooms", x, z]), ROOM_EVERY)
	var row := int(ceil(ROOM_FROM / CHUNK.y))
	row += posmod(-offset - row, ROOM_EVERY)       # the first row of a stack at or above the lowest
	while float(row + ROOM_STACK + 1) * CHUNK.y <= here.top:
		var step := entrance_step(x, z, float(row) * CHUNK.y + 1.0)
		if step != Vector2i.ZERO:
			var out := Vector3(step.x, 0, step.y)
			var reach: float = here.width * 0.5
			var lamp := Far.item(at + out * (reach + 0.4) + Vector3.UP * ((float(row) + 1.5) * CHUNK.y),
				Vector3(1.8, ROOM_STACK * CHUNK.y, 1.8), NEON[here.rim].lightened(0.4), 0.0, NEON[here.rim].lightened(0.4))
			lamp[2].a = 2.0
			items.append(lamp)
		row += ROOM_EVERY

# Stepped towers many times the size of the rest, each with a halo.
func _build_giants() -> void:
	var skin := matte(Color(0.11, 0.1, 0.095))
	for i in GIANTS.size():
		var giant: Array = GIANTS[i]
		var middle := Vector3((giant[0] + 0.5) * BLOCK, 0, (giant[1] + 0.5) * BLOCK)
		var height: float = giant[2]
		var width: float = giant[3]
		var from := 0.0
		for tier in 4:
			var to: float = height * [0.45, 0.68, 0.86, 1.0][tier]
			var wide: float = width * [1.0, 0.7, 0.46, 0.22][tier]
			block(self, middle + Vector3(0, (from + to) * 0.5, 0), Vector3(wide, to - from, wide), skin).set_meta("slick", true)
			decoration(self, middle + Vector3(0, to - 2.0, 0), box_mesh(Vector3(wide + 1.5, 3.0, wide + 1.5)), rims[(i + tier) % 4])
			from = to
		# Strips of light up the faces, so they read through the haze.
		for side in 4:
			var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
			decoration(self, middle + out * (width * 0.5 + 0.4) + Vector3(0, height * 0.225, 0), box_mesh(Vector3(3.0, height * 0.45, 0.6)), rims[(i + 1) % 4], side * PI * 0.5)
		var halo := TorusMesh.new()
		halo.inner_radius = width * 0.9
		halo.outer_radius = width * 0.9 + 7.0
		halo.rings = 40
		halo.ring_segments = 4
		decoration(self, middle + Vector3(0, height * 0.93, 0), halo, rims[(i + 2) % 4]).rotation.z = 0.18

# ---------------------------------------------------------------- the way to the moon

# From the edge of your own roof.
func climb_start() -> Vector3:
	return home + Vector3(15, 1.5, -15)

# The towers that keep going: x block, z block, height, width, shape.
const SPIRES := [[-3, 2, 720.0, 14.0, 0], [-5, -1, 810.0, 18.0, 1], [-2, 5, 760.0, 9.0, 2], [2, 4, 690.0, 22.0, 3],
	[-7, 4, 880.0, 20.0, 1], [5, 2, 740.0, 12.0, 2], [-5, -6, 850.0, 16.0, 0], [-8, -2, 700.0, 26.0, 3],
	[1, 8, 830.0, 15.0, 0], [7, 6, 780.0, 10.0, 1]]

func spire_clear(middle: Vector3, wide: float) -> bool:
	for loop in Highways.loops:
		if Highways.hits(middle + Vector3(0, float(loop.y), 0), Vector3(wide * 0.5 + Highways.CLEAR, 4.0, wide * 0.5 + Highways.CLEAR)):
			return false
	return true

func _build_spires() -> void:
	for i in SPIRES.size():
		var spire: Array = SPIRES[i]
		var middle := Vector3((spire[0] + 0.5) * BLOCK, 0, (spire[1] + 0.5) * BLOCK)
		var top: float = spire[2]
		var wide: float = spire[3]
		# A highway may have been laid through its block (a world can scale the loops): the
		# road wins, and the spire is not built.
		if not spire_clear(middle, wide):
			continue
		match int(spire[4]):
			0:  # stepped
				for tier in 3:
					var from: float = top * [0.0, 0.82, 0.92][tier]
					var to: float = top * [0.82, 0.92, 1.0][tier]
					var size: float = wide * [1.0, 0.72, 0.5][tier]
					block(self, middle + Vector3(0, (from + to) * 0.5, 0), Vector3(size, to - from, size), concrete, i % 4)
			1:  # twisted upper floors
				block(self, middle + Vector3(0, (top - 120.0) * 0.5, 0), Vector3(wide, top - 120.0, wide), concrete)
				for tier in 10:
					block(self, middle + Vector3(0, top - 114.0 + tier * 12.0, 0), Vector3(wide * 0.8, 12.0, wide * 0.8), concrete, (i + tier) % 4, tier * 0.16)
			2:  # round, ringed
				disc(self, middle + Vector3(0, top * 0.5, 0), wide * 0.5, top, concrete)
				for ring in 5:
					disc(self, middle + Vector3(0, top - 20.0 - ring * 34.0, 0), wide * 0.5 + 2.5, 0.8, dark, i % 4)
			3:  # twin slabs and a bridge
				for side in [-1.0, 1.0]:
					block(self, middle + Vector3(side * wide * 0.38, (top + side * 12.0) * 0.5, 0), Vector3(wide * 0.3, top + side * 12.0, wide * 0.7), concrete, i % 4)
				block(self, middle + Vector3(0, top - 40.0, 0), Vector3(wide * 0.5, 0.8, 4.0), dark, (i + 1) % 4)
		_playground(middle, top + (12.0 if spire[4] == 3 else 0.0), i)

# Above a spire: a plate up to a loose spiral of ledges, and a second plate to a crow's nest.
func _playground(middle: Vector3, top: float, i: int) -> void:
	var roof := block(self, middle + Vector3(0, top + 0.5, 0), Vector3(8, 1.0, 8), dark, i % 4)
	pad(roof, Vector3(2.0, 0.5, 2.0), i % 4)
	# The top of every spire is worth the climb.
	add_loot(middle + Vector3(-2.2, top + 1.7, -2.2), ["launcher", "shotgun", "sniper", "flak", "laser"][i % 5])
	for j in 6:
		var angle := j * 1.15 + i
		var at := middle + Vector3(cos(angle), 0, sin(angle)) * 11.0 + Vector3(0, top + 13.0 + j * 2.4, 0)
		if j % 2:
			disc(self, at, 2.0, 0.6, dark, (i + j) % 4)
		else:
			block(self, at, Vector3(3.5, 0.6, 3.5), dark, (i + j) % 4, -angle)
		if j == 5:
			pad(disc(self, at + Vector3(0, 0.05, 0), 3.2, 0.5, dark, 3), Vector3(0, 0.25, 0), 3)
			disc(self, at + Vector3(9, 12, 4), 5.0, 1.0, dark, 1)

# A dead broadcast mast that still shouts.
func build_moon_landmark() -> void:
	var foot := Moon.on(moon, 12, -14)
	block(self, foot + Vector3(0, 36, 0), Vector3(5, 78, 5), concrete)
	var ring := TorusMesh.new()
	ring.inner_radius = 9.0
	ring.outer_radius = 10.0
	for i in 4:
		var halo := decoration(self, foot + Vector3(0, 30 + i * 13, 0), ring, rims[3 if i % 2 else 1])
		halo.scale = Vector3.ONE * (1.4 - i * 0.28)
		halo.rotation.x = 0.12 * (i - 1.5)
	block(self, foot + Vector3(0, 58, 0), Vector3(34, 11, 1.2), concrete, 0, PI * 0.25)

# The Needle: taller than anything, ringed in light, standing in its own square.
func _build_railway() -> void:
	var station := Vector3(0, TRACK_Y, TRACK_Z)
	block(self,station,Vector3(TRACK_REACH * 2 + 18,1,1.2),concrete)
	# So the line can be found from far off: a lit strip along the rail, and a tall shaft of
	# light over each station (the one at either end is always there, whatever is built near).
	var beacon := glow(Color(1.0, 0.75, 0.25))
	decoration(self, station + Vector3(0, 0.62, 0), box_mesh(Vector3(TRACK_REACH * 2 + 14, 0.1, 0.5)), beacon)
	for end in [-1, 1]:
		decoration(self, station + Vector3(end * TRACK_REACH, 230, 0), box_mesh(Vector3(1.4, 460, 1.4)), beacon)
		decoration(self, station + Vector3(end * TRACK_REACH, 8, 0), box_mesh(Vector3(5, 0.5, 5)), beacon)
	for side in [-1,1]:
		var end: Vector3 = station + Vector3.RIGHT * TRACK_REACH * side
		block(self,end+Vector3(0,0,6),Vector3(18,1,8),dark)
	# Two arched steel ribs with vertical hangers over the central span.
	for side in [-1,1]:
		var previous := station + Vector3(-38,2,side*4.2)
		for i in range(1,13):
			var next := station + Vector3(-38 + i * 76.0/12,2+sin(i*PI/12)*19,side*4.2)
			var span := next - previous
			block(self,(next+previous)*0.5,Vector3(span.length()+0.2,1.0,1.0),concrete).rotation.z = atan2(span.y,span.x)
			block(self,Vector3(next.x,(next.y+TRACK_Y)*0.5,next.z),Vector3(0.35,next.y-TRACK_Y,0.35),concrete)
			previous = next
	# Fan of concrete sail vaults on the eastern station concourse.
	var plaza := station + Vector3(TRACK_REACH,0,24)
	block(self,plaza,Vector3(30,1,30),dark)
	for i in 5:
		var shell := SphereMesh.new()
		shell.is_hemisphere = true
		shell.radius = 6.0
		shell.height = 11.0
		var sail := _body(self,plaza+Vector3((i-2)*4,0,absf(i-2)*2),0,shell.create_convex_shape(),shell,concrete_types[0])
		sail.rotation.z = (i-2)*0.27
	if not keeps_shuttle():
		return
	rail_car = AnimatableBody3D.new()
	rail_car.collision_layer = 3
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(34,2.4,3.4)  # three carriages, a metre apart
	collision.shape = box
	rail_car.add_child(collision)
	var stripe := glow(NEON[1])
	for c in 3:
		var shift := (c - 1) * 11.0
		decoration(rail_car,Vector3(shift,0,0),box_mesh(Vector3(10,2.4,3.4)),concrete_types[1])
		decoration(rail_car,Vector3(shift,-0.55,0),box_mesh(Vector3(10.1,0.2,3.5)),stripe)
		for side in [-1,1]:
			for i in 4:
				decoration(rail_car,Vector3(shift+i*2.1-3.15,0.35,side*1.72),box_mesh(Vector3(1.5,0.65,0.04)),window_light)
	for end in [-1,1]:
		for lamp in [-1,1]:
			decoration(rail_car,Vector3(end*17.06,-0.2,lamp*1.0),box_mesh(Vector3(0.12,0.45,0.7)),window_light)
	rail_car.position = station + Vector3.UP * 2
	add_child(rail_car)

func _physics_process(delta: float) -> void:
	if rail_car:
		rail_car.position.x = TRACK_REACH * sin(fmod(Time.get_unix_time_from_system(), 120.0) * TAU / 120.0)
	if highways:
		highways.update(delta, game)
	_move_lifts()

func build_landmark() -> void:
	_build_railway()
	highways = Highways.new()
	highways.build(self)
	landmarks = Landmarks.new()
	landmarks.build(self)
	var root := Node3D.new()
	root.position = Vector3(-154, 0, -110)
	add_child(root)
	_build_spires()
	block(root, Vector3(0, (TOP + 60.0) * 0.5, 0), Vector3(6, TOP + 60.0, 6), concrete)
	var ring := TorusMesh.new()
	ring.inner_radius = 9.0
	ring.outer_radius = 10.0
	for i in 22:
		decoration(root, Vector3(0, 60.0 + i * 38.0, 0), ring, rims[i % rims.size()])

# The needle's block stays clear.
func build_chunk(key: Vector3i) -> void:
	if key.x == -4 and key.z == -3 and key.y > 0:
		chunks[key] = Node3D.new()
		add_child(chunks[key])
		return
	super.build_chunk(key)
