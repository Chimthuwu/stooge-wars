extends "res://sky/base.gd"
# A drowned city seen from above: black towers on a street grid, rooftops at every height,
# skybridges, ledges and hanging signs. Travel is roof to roof and wall to wall.

const BLOCK := 44.0          # one tower to a city block, matching the chunk grid
const LEDGE_EVERY := 14.0

var concrete: StandardMaterial3D
const TRACK_Y := 492.0
const TRACK_Z := -330.0
const TRACK_REACH := 210.0
var rail_car: AnimatableBody3D
var concrete_types: Array[StandardMaterial3D] = []
var window_light: StandardMaterial3D

func build_home() -> void:
	concrete = matte(Color(0.22, 0.205, 0.19))
	for shade in [Color(0.26,0.23,0.19), Color(0.19,0.20,0.205), Color(0.25,0.19,0.16)]:
		concrete_types.append(matte(shade))
	window_light = glow(Color(0.55, 0.36, 0.14))
	home = Vector3(22, HOME_HEIGHT, 22)
	look_index = 0
	moon = Vector3(640, 1480, -640)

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
	var style := posmod(hash(Vector2i(x >> 2, z >> 2)) + x + z, 3)
	return {"style": style, "setback": floorf((top - rng.randf_range(48.0, 110.0)) / CHUNK.y) * CHUNK.y, "top": roundf(top), "width": [10.0, 13.0, 16.0][rng.randi_range(0, 2)], "rim": rng.randi_range(0, 3)}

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
			if middle.z == TRACK_Z and absf(middle.x) < TRACK_REACH + BLOCK and upper > TRACK_Y and floor_y < TRACK_Y + 8:
				var wall := (width - 6.0) * 0.5
				if wall > 0:
					for side in [-1,1]:
						block(root, middle + Vector3(0,(floor_y+upper)*0.5,side*(3.0+wall*0.5)), Vector3(width,upper-floor_y,wall),skin)
				if floor_y < TRACK_Y:
					block(root,middle+Vector3.UP*((floor_y+TRACK_Y)*0.5),Vector3(width,TRACK_Y-floor_y,6),skin)
				if upper > TRACK_Y+8:
					block(root,middle+Vector3.UP*((upper+TRACK_Y+8)*0.5),Vector3(width,upper-TRACK_Y-8,6),skin)
			else:
				block(root, middle + Vector3(0, (floor_y + upper) * 0.5, 0), Vector3(width, upper - floor_y, width), skin)
			# Lit floors, a thin band on each face.
			for i in 1:
				if rng.randf() < 0.5 + 0.14 * int(here.get("style", 0)):
					var side := rng.randi_range(0, 3)
					var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
					decoration(root, middle + out * (width * 0.5 + 0.03) + Vector3(0, rng.randf_range(floor_y + 1.0, upper - 1.0), 0),
						box_mesh(Vector3(width * (0.35 + 0.19 * int(here.get("style", 0))), 0.22 + 0.15 * int(here.get("style", 0)), 0.05)), window_light, side * PI * 0.5)
			# A ledge to land on, round one face.
			if posmod(key.y, int(LEDGE_EVERY / CHUNK.y)) == 0 and rng.randf() < 0.55:
				var side := rng.randi_range(0, 3)
				var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
				var at := middle + out * (width * 0.5 + 2.0) + Vector3(0, floor_y + rng.randf_range(3.0, 9.0), 0)
				var ledge := block(root, at, Vector3(width * 0.8, 0.6, 4.0), dark, here.rim, side * PI * 0.5)
				if rng.randf() < 0.24:
					pad(ledge, Vector3(0, 0.3, 0), here.rim)
		# The roof, if it falls in this chunk.
		if here.top > floor_y and here.top <= ceiling:
			var roof := block(root, middle + Vector3(0, here.top - 0.5, 0), Vector3(width + 2.0, 1.0, width + 2.0), dark, here.rim)
			number(roof, 0.5, NEON[here.rim], Vector3(0, 0, width * 0.2))
			if not (key.x == 0 and key.z == 0):
				var roll := rng.randf()
				if roll < 0.25:
					pad(roof, Vector3(width * 0.25, 0.5, -width * 0.25), here.rim)
				elif roll < 0.55:
					# Plant rooms and water tanks to duck behind.
					block(root, middle + Vector3(-width * 0.2, here.top + 1.2, -width * 0.2), Vector3(3.5, 2.4, 3.5), concrete, (here.rim + 1) % 4)
				elif roll < 0.65:
					block(root, middle + Vector3(width * 0.25, here.top + 6.0, width * 0.25), Vector3(0.7, 12.0, 0.7), concrete)
	_bridge(root, key, floor_y, ceiling)
	# A sign hung out over an empty block: something to swing from.
	if here.top == 0.0 and not here.has("giant") and rng.randf() < 0.16:
		var rim := rng.randi_range(0, 3)
		var at := middle + Vector3(rng.randf_range(-10, 10), floor_y + rng.randf_range(2, 12), rng.randf_range(-10, 10))
		block(root, at, Vector3(12.0, 4.0, 0.5), concrete, rim, rng.randi_range(0, 1) * PI * 0.5)

# The skybridge from a block to the next one east or south, if there is one.
func bridge(x: int, z: int, step: Vector2i) -> Dictionary:
	var here := tower(x, z)
	var there := tower(x + step.x, z + step.y)
	if here.top == 0.0 or there.top == 0.0:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "bridge", x, z, step.x])
	if rng.randf() > 0.45:
		return {}
	var height := minf(here.top, there.top) - rng.randf_range(6.0, 40.0)
	var near_width := _width_at(here,height)
	var length: float = BLOCK - (near_width + _width_at(there,height)) * 0.5
	var along := Vector3(step.x, 0, step.y)
	var at: Vector3 = Vector3((x + 0.5) * BLOCK, height, (z + 0.5) * BLOCK) + along * (near_width * 0.5 + length * 0.5)
	return {"at": at, "size": Vector3(length, 0.6, 3.0) if step.x else Vector3(3.0, 0.6, length), "rim": rng.randi_range(0, 3)}

# A skybridge to the next tower east or south, where both are tall enough.
func _bridge(root: Node3D, key: Vector3i, floor_y: float, ceiling: float) -> void:
	for step in [Vector2i(1, 0), Vector2i(0, 1)]:
		var span := bridge(key.x, key.z, step)
		if not span.is_empty() and span.at.y >= floor_y and span.at.y < ceiling:
			block(root, span.at, span.size, dark, span.rim)

# Whether a tower stands where a path platform would go.
func blocked(at: Vector3, half: float) -> bool:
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
				reach = _width_at(here,at.y - 3.0) * 0.5 + 1.5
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

# As you travel, the next field of silhouettes is worked out a little at a time.
func update_far() -> void:
	if next_row > FAR:
		var moved := (Vector2i(centre.x, centre.z) - far_centre).abs()
		if moved.x < 5 and moved.y < 5:
			return
		next_centre = Vector2i(centre.x, centre.z)
		next_row = -FAR
		next_items = []
	for i in FAR_ROWS:
		if next_row <= FAR:
			_far_row(next_centre, next_row, next_items)
			next_row += 1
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
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var span := bridge(x, z, step)
			if not span.is_empty():
				items.append(Far.deck(span.at, span.size * 0.97, Color(0.11, 0.095, 0.085), 0.0, Biomes.at(span.at, home)))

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

func _build_spires() -> void:
	for i in SPIRES.size():
		var spire: Array = SPIRES[i]
		var middle := Vector3((spire[0] + 0.5) * BLOCK, 0, (spire[1] + 0.5) * BLOCK)
		var top: float = spire[2]
		var wide: float = spire[3]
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
	rail_car = AnimatableBody3D.new()
	rail_car.collision_layer = 3
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10,2.4,3.4)
	collision.shape = box
	rail_car.add_child(collision)
	decoration(rail_car,Vector3.ZERO,box_mesh(box.size),concrete_types[1])
	for side in [-1,1]:
		for i in 4:
			decoration(rail_car,Vector3(i*2.1-3.15,0.35,side*1.72),box_mesh(Vector3(1.5,0.65,0.04)),window_light)
	rail_car.position = station + Vector3.UP * 2
	add_child(rail_car)

func _physics_process(_delta: float) -> void:
	if rail_car:
		rail_car.position.x = TRACK_REACH * sin(fmod(Time.get_unix_time_from_system(), 120.0) * TAU / 120.0)

func build_landmark() -> void:
	_build_railway()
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
