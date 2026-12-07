extends "res://sky/base.gd"
# A drowned city seen from above: black towers on a street grid, rooftops at every height,
# skybridges, ledges and hanging signs. Travel is roof to roof and wall to wall.

const BLOCK := 44.0          # one tower to a city block, matching the chunk grid
const LEDGE_EVERY := 14.0

var concrete: StandardMaterial3D
var window_light: StandardMaterial3D

func build_home() -> void:
	concrete = matte(Color(0.2, 0.18, 0.25))
	window_light = glow(Color(0.55, 0.36, 0.14))
	home = Vector3(22, HOME_HEIGHT, 22)

# Which tower stands on a block: its top height, width and colour. Height 0 means a gap.
func tower(x: int, z: int) -> Dictionary:
	if x == 0 and z == 0:
		return {"top": HOME_HEIGHT, "width": 20.0, "rim": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "tower", x, z])
	if rng.randf() < 0.28:
		return {"top": 0.0, "width": 0.0, "rim": 0}
	# Districts: slow waves of height across the city, with the odd needle.
	var district := sin(x * 0.55) * 34.0 + cos(z * 0.4) * 30.0
	var top := HOME_HEIGHT + district + rng.randf_range(-48.0, 36.0)
	if rng.randf() < 0.07:
		top += rng.randf_range(60.0, 130.0)
	return {"top": roundf(top), "width": [10.0, 13.0, 16.0][rng.randi_range(0, 2)], "rim": rng.randi_range(0, 3)}

func fill_chunk(root: Node3D, corner: Vector3, key: Vector3i, rng: RandomNumberGenerator) -> void:
	var here := tower(key.x, key.z)
	var middle := Vector3(corner.x + BLOCK * 0.5, 0, corner.z + BLOCK * 0.5)
	var floor_y := corner.y
	var ceiling := corner.y + CHUNK.y
	var width: float = here.width
	if here.top > floor_y:
		var upper := minf(ceiling, here.top - 1.0)
		if upper > floor_y:
			block(root, middle + Vector3(0, (floor_y + upper) * 0.5, 0), Vector3(width, upper - floor_y, width), concrete)
			# Lit floors, a thin band on each face.
			for i in 1:
				if rng.randf() < 0.7:
					var side := rng.randi_range(0, 3)
					var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
					decoration(root, middle + out * (width * 0.5 + 0.03) + Vector3(0, rng.randf_range(floor_y + 1.0, upper - 1.0), 0),
						box_mesh(Vector3(width * 0.7, 0.35, 0.05)), window_light, side * PI * 0.5)
			# A ledge to land on, round one face.
			if posmod(key.y, int(LEDGE_EVERY / CHUNK.y)) == 0 and rng.randf() < 0.55:
				var side := rng.randi_range(0, 3)
				var out := Vector3.FORWARD.rotated(Vector3.UP, side * PI * 0.5)
				var at := middle + out * (width * 0.5 + 2.0) + Vector3(0, floor_y + rng.randf_range(3.0, 9.0), 0)
				var ledge := block(root, at, Vector3(width * 0.8, 0.6, 4.0), dark, here.rim, side * PI * 0.5)
				if rng.randf() < 0.18:
					pad(ledge, Vector3(0, 0.3, 0), here.rim)
		# The roof, if it falls in this chunk.
		if here.top > floor_y and here.top <= ceiling:
			var roof := block(root, middle + Vector3(0, here.top - 0.5, 0), Vector3(width + 2.0, 1.0, width + 2.0), dark, here.rim)
			number(roof, 0.5, NEON[here.rim], Vector3(0, 0, width * 0.2))
			if not (key.x == 0 and key.z == 0):
				var roll := rng.randf()
				if roll < 0.2:
					pad(roof, Vector3(width * 0.25, 0.5, -width * 0.25), here.rim)
				elif roll < 0.55:
					# Plant rooms and water tanks to duck behind.
					block(root, middle + Vector3(-width * 0.2, here.top + 1.2, -width * 0.2), Vector3(3.5, 2.4, 3.5), concrete, (here.rim + 1) % 4)
				elif roll < 0.65:
					block(root, middle + Vector3(width * 0.25, here.top + 6.0, width * 0.25), Vector3(0.7, 12.0, 0.7), concrete)
	_bridge(root, key, here, middle, floor_y, ceiling)
	# A sign hung out over an empty block: something to swing from.
	if here.top == 0.0 and rng.randf() < 0.16:
		var rim := rng.randi_range(0, 3)
		var at := middle + Vector3(rng.randf_range(-10, 10), floor_y + rng.randf_range(2, 12), rng.randf_range(-10, 10))
		block(root, at, Vector3(12.0, 4.0, 0.5), concrete, rim, rng.randi_range(0, 1) * PI * 0.5)

# A skybridge to the next tower east or south, where both are tall enough.
func _bridge(root: Node3D, key: Vector3i, here: Dictionary, middle: Vector3, floor_y: float, ceiling: float) -> void:
	for step in [Vector2i(1, 0), Vector2i(0, 1)]:
		var there := tower(key.x + step.x, key.z + step.y)
		if here.top == 0.0 or there.top == 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SEED, "bridge", key.x, key.z, step.x])
		if rng.randf() > 0.3:
			continue
		var height := minf(here.top, there.top) - rng.randf_range(6.0, 40.0)
		if height < floor_y or height >= ceiling:
			continue
		var length: float = BLOCK - (here.width + there.width) * 0.5
		var along := Vector3(step.x, 0, step.y)
		var at: Vector3 = middle + along * (here.width * 0.5 + length * 0.5) + Vector3(0, height, 0)
		block(root, at, Vector3(length, 0.6, 3.0) if step.x else Vector3(3.0, 0.6, length), dark, rng.randi_range(0, 3))

# The Needle: taller than anything, ringed in light, standing in its own square.
func build_landmark() -> void:
	var root := Node3D.new()
	root.position = Vector3(110, 0, -110)
	add_child(root)
	block(root, Vector3(0, (TOP + 60.0) * 0.5, 0), Vector3(6, TOP + 60.0, 6), concrete)
	var ring := TorusMesh.new()
	ring.inner_radius = 9.0
	ring.outer_radius = 10.0
	for i in 22:
		decoration(root, Vector3(0, 60.0 + i * 38.0, 0), ring, rims[i % rims.size()])

# The needle's block stays clear.
func build_chunk(key: Vector3i) -> void:
	if key.x == 2 and key.z == -3:
		chunks[key] = Node3D.new()
		add_child(chunks[key])
		return
	super.build_chunk(key)
