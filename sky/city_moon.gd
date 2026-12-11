extends "res://sky/base.gd"
# One compact city under one moon. The city is designed, not streamed: a 7 x 7 block core
# with a street grid, enterable buildings, three landmarks, a central ascent tower, an
# elevated ring road, a road tunnel and a two-station railway. The moon hangs directly over
# the central tower and the climb is a tight vertical spiral, not a ring around it.
#
# There are no hostile creatures in this world. The old creature code is still in the
# repository; this world simply does not instantiate it.

const CityVehicles = preload("res://sky/city_vehicles.gd")
const CityTrain = preload("res://sky/city_train.gd")
const CityCrowd = preload("res://sky/city_crowd.gd")

const BLOCK := 44.0
const STREET := 12.0
const HOME_Y := 600.0
const TOWER_TOP := 780.0
const MOON_Y := 1480.0
const CITY_HALF := 190.0
const WELL := Vector2(56.0, 0.0)   # the descent shaft, east of the tower
const RING_Y := 640.0
const RING_R := 230.0
const RAIL_Y := 720.0
const RAIL_Z := 30.0
const TUNNEL_Z := -28.0     # the underpass runs below this east-west street
const TUNNEL_HALF := 5.0
const TUNNEL_DEPTH := 8.0
const TUNNEL_IN := 100.0    # covered between -TUNNEL_IN and TUNNEL_IN
const TUNNEL_OUT := 132.0   # open ramps out to here, short of the x = 140 street

var asphalt: StandardMaterial3D
var walk: StandardMaterial3D
var wall_a: StandardMaterial3D
var wall_b: StandardMaterial3D
var wall_c: StandardMaterial3D
var glass: StandardMaterial3D
var neon_a: StandardMaterial3D
var neon_b: StandardMaterial3D
var neon_c: StandardMaterial3D
var metal: StandardMaterial3D
var wood: StandardMaterial3D
var ink: StandardMaterial3D
var hazard: StandardMaterial3D
var leaf: StandardMaterial3D
var bark: StandardMaterial3D

var lifts: Array = []
var traffic: Array = []
var city_pickups: Array = []
var vehicles
var train
var crowd

func hostile() -> bool:
	return false

func uses_space() -> bool:
	return false

func uses_paths() -> bool:
	return false

func direct_climb() -> bool:
	return true

func climb_start() -> Vector3:
	return Vector3(0, TOWER_TOP + 2.0, 0)

func look_point() -> Vector3:
	return moon

func region_name() -> String:
	if on_moon:
		return "THE MOON"
	if is_instance_valid(game.player) and game.player.global_position.y > 480.0:
		return "THE CITY"
	return super.region_name()

# The old worlds start drained and earn colour as you climb. The city is the destination,
# so it gets its own vivid night air from the first step; the moon and the depths keep the
# base palettes that already suit them.
func _blend_air(delta: float) -> void:
	var layer = layer_at(game.camera.global_position)
	if on_moon or (layer != null and layer == depths):
		super._blend_air(delta)
		return
	var air: Environment = game.world_environment.environment
	air.ambient_light_color = Color(0.42, 0.3, 0.55)
	air.ambient_light_energy = 1.7
	air.fog_light_color = Color(0.16, 0.08, 0.24)
	air.fog_density = 0.0008
	air.fog_sky_affect = 0.2
	game.camera.far = 2200.0
	game.arena_key_light.light_color = Color(0.8, 0.72, 1.0)
	game.arena_key_light.light_energy = 1.5
	var sky: ShaderMaterial = Air.sky_material(look_index)
	sky.set_shader_parameter("wild", 1.0)
	sky.set_shader_parameter("open_sky", 1.0)
	sky.set_shader_parameter("space", 0.0)
	sky.set_shader_parameter("zenith", Vector3(0.02, 0.01, 0.06))
	sky.set_shader_parameter("band", Vector3(0.35, 0.08, 0.45))
	sky.set_shader_parameter("cloud", Vector3(0.12, 0.05, 0.2))
	sky.set_shader_parameter("haze", Vector3(0.4, 0.12, 0.35))
	sky.set_shader_parameter("ribbon", Vector3(0.1, 0.8, 0.9))
	sky.set_shader_parameter("trip_a", Vector3(0.9, 0.1, 0.6))
	sky.set_shader_parameter("trip_b", Vector3(0.1, 0.9, 0.8))
	sky.set_shader_parameter("moon_dir", (moon - Vector3(0, 60, 0) - game.camera.global_position).normalized())

func setup(owner_game) -> Dictionary:
	var info: Dictionary = super.setup(owner_game)
	info.pickups.append_array(city_pickups)
	# The well in the ground is the way down to platform 0. Hand the player to the first
	# platform directly; the depths' own fall loop then takes over.
	var gate := Area3D.new()
	gate.collision_layer = 0
	gate.collision_mask = 1
	gate.position = Vector3(WELL.x, HOME_Y + 1.0, WELL.y)
	var gate_shape := BoxShape3D.new()
	gate_shape.size = Vector3(6.0, 4.0, 6.0)
	var gate_col := CollisionShape3D.new()
	gate_col.shape = gate_shape
	gate.add_child(gate_col)
	add_child(gate)
	gate.body_entered.connect(func(body):
		if body == game.player and not depths.zeros.is_empty():
			body.global_position = depths.zeros[0] + Vector3(0, 1.5, 0)
			body.velocity = Vector3.ZERO
			game._narrate("THE DESCENT", 1.6, 2)
	)
	return info

# ---------------------------------------------------------------- materials

func _materials() -> void:
	asphalt = matte(Color(0.075, 0.075, 0.085))
	walk = matte(Color(0.24, 0.23, 0.22))
	wall_a = matte(Color(0.19, 0.17, 0.18))
	wall_b = matte(Color(0.16, 0.19, 0.21))
	wall_c = matte(Color(0.23, 0.18, 0.14))
	glass = glow(Color(0.16, 0.42, 0.55))
	neon_a = glow(Color(0.1, 0.95, 0.95))
	neon_b = glow(Color(1.0, 0.18, 0.55))
	neon_c = glow(Color(1.0, 0.62, 0.12))
	metal = matte(Color(0.3, 0.31, 0.33))
	wood = matte(Color(0.32, 0.22, 0.13))
	ink = matte(Color(0.045, 0.04, 0.05))
	hazard = glow(Color(0.95, 0.55, 0.06))
	leaf = matte(Color(0.12, 0.3, 0.14))
	bark = matte(Color(0.2, 0.13, 0.08))

# ---------------------------------------------------------------- the ground

func build_home() -> void:
	home = Vector3(0, HOME_Y, 0)
	moon = Vector3(0, MOON_Y, 0)
	look_index = 0
	_materials()
	_ground()
	_streets()
	_blocks()
	_highway()
	_tunnel()
	_plazas()
	_sign(Vector3(118.0, MOON_Y - 18.0, 0.0), "THE MOON", neon_b, 96)
	vehicles = CityVehicles.new()
	add_child(vehicles)
	vehicles.setup(self)
	train = CityTrain.new()
	add_child(train)
	train.setup(self)
	crowd = CityCrowd.new()
	add_child(crowd)
	crowd.setup(self)

func _ground() -> void:
	# The ground is cut in two places: the descent shaft at WELL, and the open ramps of the
	# road tunnel under the z = TUNNEL_Z street. Everything else is one deck at HOME_Y.
	var h := CITY_HALF
	var t0 := TUNNEL_Z - TUNNEL_HALF
	var t1 := TUNNEL_Z + TUNNEL_HALF
	var w0 := WELL.x - 6.0
	var w1 := WELL.x + 6.0
	_slab(-h, h, -h, t0)
	_slab(-h, h, t1, WELL.y - 6.0)
	_slab(-h, h, WELL.y + 6.0, h)
	_slab(-h, w0, WELL.y - 6.0, WELL.y + 6.0)
	_slab(w1, h, WELL.y - 6.0, WELL.y + 6.0)
	# Over the tunnel: the street is its roof. The ramps between TUNNEL_IN and TUNNEL_OUT
	# stay open to the sky.
	_slab(-h, -TUNNEL_OUT, t0, t1)
	_slab(-TUNNEL_IN, TUNNEL_IN, t0, t1)
	_slab(TUNNEL_OUT, h, t0, t1)
	# A rim round the shaft, so the hole reads as a place, not a hole in the world.
	var wx := WELL.x
	var wz := WELL.y
	for side in [-1.0, 1.0]:
		_box(Vector3(wx + side * 6.6, HOME_Y + 0.35, wz), Vector3(0.6, 0.7, 13.2), hazard)
		_box(Vector3(wx, HOME_Y + 0.35, wz + side * 6.6), Vector3(13.2, 0.7, 0.6), hazard)
	_sign(Vector3(wx, HOME_Y + 2.6, wz + 8.0), "THE DEPTHS  •  PLATFORM 0", neon_c, 72)

func _slab(x0: float, x1: float, z0: float, z1: float) -> void:
	if x1 - x0 < 0.01 or z1 - z0 < 0.01:
		return
	_box(Vector3((x0 + x1) * 0.5, HOME_Y - 1.0, (z0 + z1) * 0.5), Vector3(x1 - x0, 2.0, z1 - z0), asphalt)

# The road surface under a point: the tunnel deck, its ramps, or the street.
func road_y(x: float, z: float) -> float:
	if absf(z - TUNNEL_Z) > TUNNEL_HALF:
		return HOME_Y
	var ax := absf(x)
	if ax <= TUNNEL_IN:
		return HOME_Y - TUNNEL_DEPTH
	if ax < TUNNEL_OUT:
		return HOME_Y - TUNNEL_DEPTH * (TUNNEL_OUT - ax) / (TUNNEL_OUT - TUNNEL_IN)
	return HOME_Y

func _streets() -> void:
	# Sidewalks round every block, and lane lines down the middle of every street.
	var centres := [-168.0, -112.0, -56.0, 0.0, 56.0, 112.0, 168.0]
	for x in centres:
		for z in centres:
			if x == 0.0 and z == 0.0:
				continue
			_sidewalk(x, z)
	for x in [-140.0, -84.0, -28.0, 28.0, 84.0, 140.0]:
		_paint(Vector3(x, HOME_Y + 0.03, 0), Vector3(0.35, 0.06, CITY_HALF * 2.0 - 8.0), walk)
	for z in [-140.0, -84.0, 28.0, 84.0, 140.0]:
		_paint(Vector3(0, HOME_Y + 0.03, z), Vector3(CITY_HALF * 2.0 - 8.0, 0.06, 0.35), walk)
	# The tunnel street's line stops at the open ramps.
	for span in [[-CITY_HALF + 4.0, -TUNNEL_OUT], [-TUNNEL_IN, TUNNEL_IN], [TUNNEL_OUT, CITY_HALF - 4.0]]:
		_paint(Vector3((span[0] + span[1]) * 0.5, HOME_Y + 0.03, TUNNEL_Z), Vector3(span[1] - span[0], 0.06, 0.35), walk)

func _sidewalk(x: float, z: float) -> void:
	var half := BLOCK * 0.5 - 2.0
	_paint(Vector3(x, HOME_Y + 0.01, z - half), Vector3(BLOCK - 4.0, 0.02, 3.0), walk)
	_paint(Vector3(x, HOME_Y + 0.01, z + half), Vector3(BLOCK - 4.0, 0.02, 3.0), walk)
	_paint(Vector3(x - half, HOME_Y + 0.01, z), Vector3(3.0, 0.02, BLOCK - 4.0), walk)
	_paint(Vector3(x + half, HOME_Y + 0.01, z), Vector3(3.0, 0.02, BLOCK - 4.0), walk)

# Road paint and kerbs are drawn, not solid: the deck under them is the floor, so cars and
# players never catch on a few centimetres of line.
func _paint(at: Vector3, size: Vector3, mat: Material) -> void:
	decoration(self, at, box_mesh(size), mat)

# ---------------------------------------------------------------- the blocks

func _blocks() -> void:
	# Eight enterable buildings round the core. The rest of the grid is plazas, parks and
	# the three landmarks, so the city is dense without being a wall of identical boxes.
	_building(-112.0, -112.0, "apartment", 52.0)
	_building(-112.0, 0.0, "shop", 36.0)
	_building(-112.0, 112.0, "office", 64.0)
	_building(0.0, -112.0, "club", 40.0)
	_building(0.0, 112.0, "terminal", 44.0)
	_building(112.0, -112.0, "industrial", 48.0)
	_building(112.0, 0.0, "apartment", 60.0)
	_building(112.0, 112.0, "shop", 36.0)
	_needle(-56.0, -112.0)
	_pyramid(112.0, -56.0)
	_clock(-112.0, 56.0)
	# Low-detail neighbours fill the remaining blocks so the core reads as a city, not a
	# scatter of set pieces. They are façades: no interiors, no collision beyond the shell.
	_filler(-56.0, -56.0, 24.0, wall_b)
	_filler(56.0, 0.0, 30.0, wall_c)
	_filler(0.0, -56.0, 20.0, wall_a)
	_filler(-56.0, 112.0, 28.0, wall_b)
	_filler(56.0, 112.0, 32.0, wall_a)
	_filler(-112.0, -56.0, 22.0, wall_c)
	_filler(112.0, 56.0, 26.0, wall_b)

func _filler(cx: float, cz: float, height: float, tint: StandardMaterial3D) -> void:
	var top := HOME_Y + height
	_box(Vector3(cx, HOME_Y + height * 0.5, cz), Vector3(28.0, height, 28.0), tint)
	for i in int(height / 4.0):
		var y := HOME_Y + i * 4.0 + 2.0
		for side in [-1.0, 1.0]:
			_box(Vector3(cx + side * 14.1, y, cz), Vector3(0.1, 1.2, 24.0), glass if i % 2 == 0 else neon_a, false)
			_box(Vector3(cx, y, cz + side * 14.1), Vector3(24.0, 1.2, 0.1), glass if i % 2 == 0 else neon_b, false)
	_sign(Vector3(cx, top + 2.0, cz + 14.6), ["HOTEL", "ARCADE", "NOODLES", "CLINIC", "DEPOT", "CINEMA", "MARKET"][absi(int(cx + cz)) % 7], neon_c, 64)

func _building(cx: float, cz: float, kind: String, height: float) -> void:
	var floors := clampi(int(height / 4.0), 3, 9)
	var top := HOME_Y + floors * 4.0
	var x0 := cx - 15.0
	var x1 := cx + 15.0
	var z0 := cz - 15.0
	var z1 := cz + 15.0
	var shell: StandardMaterial3D = wall_a
	if kind == "shop" or kind == "club":
		shell = wall_c
	elif kind == "office" or kind == "terminal":
		shell = wall_b
	# Which face looks at the middle of the city: that is where the door goes.
	var door_x := cx < 0.0
	var door_z := cz < 0.0
	var door_on_x := absf(cx) >= absf(cz)
	# Walls. The door face has a 4 m opening for the first 3 m only.
	_wall_z(z0, x0, x1, HOME_Y, top, shell, cx if (door_on_x == false and door_z) else INF)
	_wall_z(z1, x0, x1, HOME_Y, top, shell, cx if (door_on_x == false and not door_z) else INF)
	_wall_x(x0, z0, z1, HOME_Y, top, shell, cz if (door_on_x and door_x) else INF)
	_wall_x(x1, z0, z1, HOME_Y, top, shell, cz if (door_on_x and not door_x) else INF)
	# Floors, stair ramps and rooms.
	var hx0 := x0 + 2.0
	var hx1 := x0 + 10.0
	var hz0 := z0 + 2.0
	var hz1 := z0 + 10.0
	for i in floors:
		var y := HOME_Y + i * 4.0
		_floor(y, x0, x1, z0, z1, hx0, hx1, hz0, hz1, wood if kind == "apartment" else walk)
		if i < floors - 1:
			_ramp(Vector3(hx0 + 2.0, y, hz0 + 2.0), Vector3(hx0 + 2.0, y + 4.0, hz0 + 8.0), 3.0, metal)
		_partition(cx, cz, y, x0, x1, z0, z1, shell)
		_furniture(kind, cx, cz, y, i, x0, x1, z0, z1)
		_ceiling_lights(kind, cx, cz, y)
		_windows(cx, cz, y, x0, x1, z0, z1, door_on_x, door_x, door_z)
	# Roof, parapet and a way out onto it.
	_box(Vector3(cx, top + 0.2, cz), Vector3(31.0, 0.4, 31.0), ink)
	for side in [-1.0, 1.0]:
		_box(Vector3(cx + side * 15.0, top + 0.9, cz), Vector3(0.5, 1.4, 31.0), shell)
		_box(Vector3(cx, top + 0.9, cz + side * 15.0), Vector3(31.0, 1.4, 0.5), shell)
	_box(Vector3(cx + 8.0, top + 1.8, cz - 8.0), Vector3(5.0, 3.6, 5.0), shell)
	_box(Vector3(cx + 8.0, top + 3.7, cz - 8.0), Vector3(6.0, 0.3, 6.0), ink)
	_sign(Vector3(cx, top + 4.0, cz + 15.4), kind.to_upper(), neon_a, 64)
	# A light inside the ground floor and one on the roof.
	_lamp(Vector3(cx, HOME_Y + 3.0, cz), neon_c, 1.0, 14.0)
	_lamp(Vector3(cx + 8.0, top + 2.4, cz - 8.0), neon_a, 0.8, 10.0)
	# A gun on the roof, and something to find inside.
	city_pickups.append({"pos": Vector3(cx + 8.0, top + 1.2, cz - 8.0), "kind": ["sniper", "launcher", "shotgun", "laser"][absi(int(cx + cz)) % 4]})
	city_pickups.append({"pos": Vector3(cx - 6.0, HOME_Y + 1.2, cz + 6.0), "kind": ["health", "ammo", "flak", "shotgun"][absi(int(cx - cz)) % 4]})

func _wall_z(z: float, x0: float, x1: float, y0: float, y1: float, mat: Material, gap_x: float = INF) -> void:
	if gap_x == INF:
		_box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), Vector3(x1 - x0, y1 - y0, 0.5), mat)
		return
	# Door level: two jambs and a lintel.
	var a1 := gap_x - 2.0
	var b0 := gap_x + 2.0
	if a1 > x0:
		_box(Vector3((x0 + a1) * 0.5, (y0 + y0 + 3.0) * 0.5, z), Vector3(a1 - x0, 3.0, 0.5), mat)
	if x1 > b0:
		_box(Vector3((b0 + x1) * 0.5, (y0 + y0 + 3.0) * 0.5, z), Vector3(x1 - b0, 3.0, 0.5), mat)
	_box(Vector3(gap_x, (y0 + 3.0 + y1) * 0.5, z), Vector3(4.0, y1 - y0 - 3.0, 0.5), mat)

func _wall_x(x: float, z0: float, z1: float, y0: float, y1: float, mat: Material, gap_z: float = INF) -> void:
	if gap_z == INF:
		_box(Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(0.5, y1 - y0, z1 - z0), mat)
		return
	var a1 := gap_z - 2.0
	var b0 := gap_z + 2.0
	if a1 > z0:
		_box(Vector3(x, (y0 + y0 + 3.0) * 0.5, (z0 + a1) * 0.5), Vector3(0.5, 3.0, a1 - z0), mat)
	if z1 > b0:
		_box(Vector3(x, (y0 + y0 + 3.0) * 0.5, (b0 + z1) * 0.5), Vector3(0.5, 3.0, z1 - b0), mat)
	_box(Vector3(x, (y0 + 3.0 + y1) * 0.5, gap_z), Vector3(0.5, y1 - y0 - 3.0, 4.0), mat)

func _floor(y: float, x0: float, x1: float, z0: float, z1: float, hx0: float, hx1: float, hz0: float, hz1: float, mat: Material) -> void:
	_box(Vector3((x0 + hx0) * 0.5, y - 0.2, (z0 + z1) * 0.5), Vector3(hx0 - x0, 0.4, z1 - z0), mat)
	_box(Vector3((hx0 + x1) * 0.5, y - 0.2, (z0 + hz0) * 0.5), Vector3(x1 - hx0, 0.4, hz0 - z0), mat)
	_box(Vector3((hx0 + x1) * 0.5, y - 0.2, (hz1 + z1) * 0.5), Vector3(x1 - hx0, 0.4, z1 - hz1), mat)

func _partition(cx: float, cz: float, y: float, x0: float, x1: float, z0: float, z1: float, mat: Material) -> void:
	_box(Vector3((x0 + x1) * 0.5, y + 1.6, cz), Vector3(x1 - x0 - 4.0, 3.2, 0.35), mat)
	_box(Vector3(cx + 5.0, y + 1.6, (z0 + cz) * 0.5), Vector3(0.35, 3.2, cz - z0 - 2.0), mat)

func _furniture(kind: String, cx: float, cz: float, y: float, i: int, x0: float, x1: float, z0: float, z1: float) -> void:
	var at := Vector3(cx - 6.0, y + 0.7, cz + 4.0)
	match kind:
		"apartment":
			_box(at, Vector3(3.0, 0.5, 2.0), wood)
			_box(at + Vector3(0, 0.5, 0), Vector3(2.6, 0.3, 1.6), neon_b)
			_box(Vector3(cx + 6.0, y + 0.6, cz - 5.0), Vector3(2.0, 1.2, 2.0), wood)
			_box(Vector3(cx - 10.0, y + 1.4, cz - 10.0), Vector3(2.0, 2.8, 2.0), metal)
		"shop":
			_box(Vector3(cx, y + 0.6, cz + 6.0), Vector3(10.0, 1.2, 1.2), wood)
			for k in 3:
				_box(Vector3(cx - 8.0 + k * 4.0, y + 1.0, cz - 6.0), Vector3(2.4, 2.0, 1.0), metal)
			_box(Vector3(cx + 10.0, y + 0.8, cz - 10.0), Vector3(1.2, 1.6, 1.2), neon_c)
		"club":
			_box(Vector3(cx, y + 0.15, cz), Vector3(12.0, 0.3, 12.0), neon_b)
			_box(Vector3(cx - 9.0, y + 0.7, cz + 8.0), Vector3(6.0, 1.4, 1.2), ink)
			_box(Vector3(cx + 9.0, y + 1.0, cz - 8.0), Vector3(1.4, 2.0, 1.4), neon_a)
			_box(Vector3(cx, y + 3.0, cz - 10.0), Vector3(8.0, 0.4, 1.0), neon_b)
		"office":
			for k in 3:
				_box(Vector3(cx - 8.0 + k * 8.0, y + 0.75, cz + 2.0), Vector3(3.0, 0.5, 2.0), wood)
				_box(Vector3(cx - 8.0 + k * 8.0, y + 1.2, cz + 2.0), Vector3(1.2, 0.8, 0.8), ink)
			_box(Vector3(cx + 9.0, y + 1.6, cz - 9.0), Vector3(0.3, 3.2, 8.0), glass)
		"terminal":
			for k in 3:
				_box(Vector3(cx - 8.0 + k * 8.0, y + 0.5, cz + 6.0), Vector3(5.0, 0.5, 1.4), metal)
			_box(Vector3(cx, y + 2.4, cz - 12.0), Vector3(12.0, 1.6, 0.4), neon_a)
			_box(Vector3(cx + 8.0, y + 0.8, cz - 8.0), Vector3(2.0, 1.6, 2.0), wood)
		"industrial":
			_box(Vector3(cx - 6.0, y + 1.4, cz - 4.0), Vector3(5.0, 2.8, 4.0), metal)
			_box(Vector3(cx + 6.0, y + 1.0, cz + 4.0), Vector3(4.0, 2.0, 3.0), hazard)
			_box(Vector3(cx, y + 3.2, cz), Vector3(14.0, 0.4, 2.0), metal)
			_box(Vector3(cx - 10.0, y + 2.0, cz + 10.0), Vector3(1.0, 4.0, 1.0), metal)

# Lit panels under each floor's ceiling: one per room, in the building's own colour, so
# an interior reads as a lived-in place from inside and through the windows at night.
func _ceiling_lights(kind: String, cx: float, cz: float, y: float) -> void:
	var tone: StandardMaterial3D = neon_a
	match kind:
		"apartment", "shop":
			tone = neon_c
		"club":
			tone = neon_b
		"industrial":
			tone = hazard
	for spot in [Vector2(-7.0, 7.0), Vector2(7.0, 7.0), Vector2(7.0, -7.0)]:
		decoration(self, Vector3(cx + spot.x, y + 3.55, cz + spot.y), box_mesh(Vector3(4.0, 0.08, 1.2)), tone)
func _windows(cx: float, cz: float, y: float, x0: float, x1: float, z0: float, z1: float, door_on_x: bool, door_x: bool, door_z: bool) -> void:
	var lit: StandardMaterial3D = glass if int(cx + cz + y) % 3 != 0 else neon_c
	for side in [-1.0, 1.0]:
		for k in 2:
			var along := -6.0 + k * 12.0
			if not (door_on_x and side == (-1.0 if door_x else 1.0)):
				_box(Vector3(cx + side * 15.1, y + 2.4, cz + along), Vector3(0.12, 1.4, 3.0), lit)
			if not (not door_on_x and side == (-1.0 if door_z else 1.0)):
				_box(Vector3(cx + along, y + 2.4, cz + side * 15.1), Vector3(3.0, 1.4, 0.12), lit)

# ---------------------------------------------------------------- landmarks

func _tower() -> void:
	var half := 12.0
	var top := TOWER_TOP
	# A hollow shaft with a door on the south face and a lift in the middle.
	_wall_z(-half, -half, half, HOME_Y, top, wall_b, 0.0)
	_wall_z(half, -half, half, HOME_Y, top, wall_b, 0.0)
	_wall_x(-half, -half, half, HOME_Y, top, wall_b)
	_wall_x(half, -half, half, HOME_Y, top, wall_b)
	# Roof round the lift opening.
	_box(Vector3(0, top + 0.2, -9.0), Vector3(24.0, 0.4, 6.0), ink)
	_box(Vector3(0, top + 0.2, 9.0), Vector3(24.0, 0.4, 6.0), ink)
	_box(Vector3(-9.0, top + 0.2, 0), Vector3(6.0, 0.4, 12.0), ink)
	_box(Vector3(9.0, top + 0.2, 0), Vector3(6.0, 0.4, 12.0), ink)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 12.0, top + 1.0, 0), Vector3(0.5, 1.6, 24.0), neon_a)
		_box(Vector3(0, top + 1.0, side * 12.0), Vector3(24.0, 1.6, 0.5), neon_a)
	# Window bands every 12 m.
	for y in range(int(HOME_Y) + 12, int(top) - 6, 12):
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 12.1, float(y), 0), Vector3(0.1, 1.2, 18.0), glass)
			_box(Vector3(0, float(y), side * 12.1), Vector3(18.0, 1.2, 0.1), glass)
	_lift(Vector3(0, HOME_Y - 0.4, 0), top, Vector3(6.0, 0.8, 6.0), metal)
	_sign(Vector3(0, HOME_Y + 4.0, 12.6), "ASCENT LIFT", neon_a, 96)
	_sign(Vector3(0, top + 4.0, 12.6), "THE MOON", neon_b, 96)
	city_pickups.append({"pos": Vector3(0, top + 1.2, 8.0), "kind": "health"})

func _needle(cx: float, cz: float) -> void:
	_box(Vector3(cx, HOME_Y + 60.0, cz), Vector3(6.0, 120.0, 6.0), metal)
	_box(Vector3(cx, HOME_Y + 120.2, cz), Vector3(24.0, 0.6, 24.0), ink)
	for side in [-1.0, 1.0]:
		_box(Vector3(cx + side * 12.0, HOME_Y + 121.0, cz), Vector3(0.4, 1.6, 24.0), neon_a)
		_box(Vector3(cx, HOME_Y + 121.0, cz + side * 12.0), Vector3(24.0, 1.6, 0.4), neon_a)
	_box(Vector3(cx, HOME_Y + 132.0, cz), Vector3(1.6, 24.0, 1.6), metal)
	_lift(Vector3(cx, HOME_Y - 0.4, cz), HOME_Y + 120.0, Vector3(4.0, 0.8, 4.0), metal)
	_sign(Vector3(cx, HOME_Y + 124.0, cz + 12.6), "NEEDLE", neon_a, 80)
	city_pickups.append({"pos": Vector3(cx, HOME_Y + 121.2, cz), "kind": "sniper"})

func _pyramid(cx: float, cz: float) -> void:
	for i in 10:
		var w := 40.0 - i * 4.0
		_box(Vector3(cx, HOME_Y + i * 4.0 + 2.0, cz), Vector3(w, 4.0, w), wall_c)
	_box(Vector3(cx, HOME_Y + 42.0, cz), Vector3(4.0, 4.0, 4.0), neon_c)
	_sign(Vector3(cx, HOME_Y + 8.0, cz + 21.0), "PYRAMID", neon_c, 80)
	city_pickups.append({"pos": Vector3(cx, HOME_Y + 41.2, cz), "kind": "launcher"})

func _clock(cx: float, cz: float) -> void:
	_box(Vector3(cx, HOME_Y + 40.0, cz), Vector3(12.0, 80.0, 12.0), wall_a)
	_box(Vector3(cx, HOME_Y + 80.2, cz), Vector3(16.0, 0.6, 16.0), ink)
	for side in 4:
		var turn := side * PI * 0.5
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var face := CylinderMesh.new()
		face.top_radius = 4.0
		face.bottom_radius = 4.0
		face.height = 0.4
		var node := decoration(self, Vector3(cx, HOME_Y + 70.0, cz) + out * 6.2, face, neon_c)
		node.rotation = Vector3(PI * 0.5 if side % 2 == 0 else 0.0, 0.0, PI * 0.5 if side % 2 == 1 else 0.0)
	_lift(Vector3(cx, HOME_Y - 0.4, cz), HOME_Y + 80.0, Vector3(4.0, 0.8, 4.0), metal)
	_sign(Vector3(cx, HOME_Y + 84.0, cz + 8.6), "CLOCK", neon_c, 80)
	city_pickups.append({"pos": Vector3(cx, HOME_Y + 81.2, cz), "kind": "laser"})

# ---------------------------------------------------------------- roads

func _highway() -> void:
	var segments := 16
	for i in segments:
		var a := TAU * i / segments
		var b := TAU * (i + 1) / segments
		var pa := Vector3(cos(a) * RING_R, RING_Y, sin(a) * RING_R)
		var pb := Vector3(cos(b) * RING_R, RING_Y, sin(b) * RING_R)
		var mid := (pa + pb) * 0.5
		var length := pa.distance_to(pb) + 1.0
		var turn := atan2(pb.x - pa.x, pb.z - pa.z)
		_box(mid, Vector3(12.0, 1.0, length), asphalt, turn)
		_box(mid + Vector3(0, 0.8, 0), Vector3(0.4, 1.2, length), metal, turn)
		# A car on this stretch, going round.
		var car := Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = box_mesh(Vector3(4.2, 1.4, 2.0))
		body.material_override = neon_a if i % 2 == 0 else neon_b
		car.add_child(body)
		car.position = mid + Vector3(0, 1.4, 0)
		car.rotation.y = turn
		add_child(car)
		traffic.append({"node": car, "angle": a, "speed": 0.12 + 0.02 * (i % 3)})
	# Four ramps down to the city edge, and four piers.
	for i in 4:
		var angle: float = TAU * i / 4.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var ring_at := out * RING_R + Vector3(0, RING_Y, 0)
		var ground_at := out * 150.0 + Vector3(0, HOME_Y, 0)
		_ramp(ring_at, ground_at, 10.0, asphalt)
		_box(Vector3(out.x * RING_R, (RING_Y + HOME_Y) * 0.5, out.z * RING_R), Vector3(3.0, RING_Y - HOME_Y, 3.0), metal)

func _tunnel() -> void:
	# An east-west underpass below the z = TUNNEL_Z street: it takes traffic under the
	# central plaza and the ascent tower's forecourt, from one ring-road district to the
	# other. Ramps are open cuts with barriers; the covered part is lit.
	var z := TUNNEL_Z
	var low := HOME_Y - TUNNEL_DEPTH
	var wide := TUNNEL_HALF * 2.0
	_box(Vector3(0, low - 0.3, z), Vector3(TUNNEL_IN * 2.0, 0.6, wide), asphalt)
	for side in [-1.0, 1.0]:
		_ramp(Vector3(side * TUNNEL_OUT, HOME_Y, z), Vector3(side * TUNNEL_IN, low, z), wide, asphalt)
		# Side walls the whole length of the cut, from the deck to street level.
		_box(Vector3(0, low + TUNNEL_DEPTH * 0.5, z + side * (TUNNEL_HALF + 0.3)), Vector3(TUNNEL_OUT * 2.0, TUNNEL_DEPTH, 0.6), wall_b)
		# Barriers round the open ramps, so nobody walks off the street into the cut.
		for end in [-1.0, 1.0]:
			var mid: float = end * (TUNNEL_IN + TUNNEL_OUT) * 0.5
			_box(Vector3(mid, HOME_Y + 0.5, z + side * (TUNNEL_HALF + 0.3)), Vector3(TUNNEL_OUT - TUNNEL_IN, 1.0, 0.4), hazard)
		# Portal frames, so each mouth reads as a way through.
		_box(Vector3(side * TUNNEL_IN, HOME_Y - 0.6, z), Vector3(1.2, 1.2, wide + 1.2), neon_c)
		_sign(Vector3(side * (TUNNEL_IN + 6.0), HOME_Y + 2.5, z), "UNDERPASS  •  %s SIDE" % ("EAST" if side > 0.0 else "WEST"), neon_c, 64)
	# Centre line and a strip of light down the ceiling.
	_box(Vector3(0, low + 0.02, z), Vector3(TUNNEL_IN * 2.0, 0.04, 0.3), hazard)
	_box(Vector3(0, HOME_Y - 2.15, z), Vector3(TUNNEL_IN * 2.0, 0.1, 0.6), neon_a)
	for x in range(-80, 81, 40):
		var light := OmniLight3D.new()
		light.position = Vector3(float(x), low + 4.5, z)
		light.light_color = Color(0.4, 0.95, 1.0)
		light.light_energy = 1.2
		light.omni_range = 22.0
		add_child(light)

# ---------------------------------------------------------------- plazas and dressing

func _plazas() -> void:
	# The central plaza round the tower.
	for i in 8:
		var angle: float = TAU * i / 8.0
		var at := Vector3(cos(angle) * 17.0, HOME_Y, sin(angle) * 17.0)
		_tree(at, 1.0)
		_lamp(at + Vector3(0, 0, 0), neon_a, 0.8, 12.0)
	# Parks on the other open blocks.
	for spot in [Vector2(0, 56), Vector2(-56, 0), Vector2(56, 56), Vector2(-56, 56), Vector2(56, -56)]:
		for k in 4:
			var angle: float = TAU * k / 4.0 + spot.x * 0.01
			_tree(Vector3(spot.x + cos(angle) * 10.0, HOME_Y, spot.y + sin(angle) * 10.0), 0.8 + 0.1 * k)
		_box(Vector3(spot.x, HOME_Y + 0.5, spot.y), Vector3(6.0, 0.6, 1.6), wood)
	# A few benches and planters along the main street.
	for z in [-84.0, -28.0, 28.0, 84.0]:
		_box(Vector3(-20.0, HOME_Y + 0.5, z), Vector3(1.6, 0.6, 5.0), wood)
		_box(Vector3(20.0, HOME_Y + 0.5, z), Vector3(1.6, 0.6, 5.0), wood)
	# The starting plaza pickups, in plain sight.
	city_pickups.append({"pos": Vector3(8, HOME_Y + 1.2, 8), "kind": "health"})
	city_pickups.append({"pos": Vector3(-8, HOME_Y + 1.2, 8), "kind": "ammo"})
	city_pickups.append({"pos": Vector3(12, HOME_Y + 1.2, -6), "kind": "shotgun"})
	city_pickups.append({"pos": Vector3(-12, HOME_Y + 1.2, -6), "kind": "flak"})

func _tree(at: Vector3, scale_by: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.35 * scale_by
	trunk.bottom_radius = 0.5 * scale_by
	trunk.height = 5.0 * scale_by
	decoration(self, at + Vector3(0, 2.5 * scale_by, 0), trunk, bark)
	var crown := SphereMesh.new()
	crown.radius = 3.2 * scale_by
	crown.height = 5.0 * scale_by
	decoration(self, at + Vector3(0, 6.2 * scale_by, 0), crown, leaf)

func _lamp(at: Vector3, color: StandardMaterial3D, energy: float, reach: float) -> void:
	_box(at + Vector3(0, 2.0, 0), Vector3(0.25, 4.0, 0.25), metal)
	_box(at + Vector3(0, 4.1, 0), Vector3(0.8, 0.3, 0.8), color)
	var light := OmniLight3D.new()
	light.position = at + Vector3(0, 4.2, 0)
	light.light_color = color.albedo_color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	add_child(light)

func _sign(at: Vector3, text: String, color: StandardMaterial3D, size: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color.albedo_color
	label.font_size = size
	label.pixel_size = 0.012
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	add_child(label)

# ---------------------------------------------------------------- pieces

func _box(at: Vector3, size: Vector3, mat: Material, turn: float = 0.0) -> StaticBody3D:
	return block(self, at, size, mat, -1, turn, true)

func _ramp(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var d := b - a
	var flat := Vector2(d.x, d.z).length()
	var body := StaticBody3D.new()
	body.position = (a + b) * 0.5 - Vector3(0, 0.2, 0)
	body.basis = Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, -atan2(d.y, flat))
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.4, d.length())
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box_mesh(Vector3(width, 0.4, d.length()))
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	add_child(body)

func _lift(at: Vector3, top: float, size: Vector3, mat: Material) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box_mesh(size)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	add_child(body)
	lifts.append({"body": body, "base": at.y, "top": top, "t": 0.0})

func add_lift(at: Vector3, top: float, size: Vector3, mat: Material) -> void:
	_lift(at, top, size, mat)

# ---------------------------------------------------------------- the moon's tower

func build_landmark() -> void:
	_tower()

func build_far() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = box_mesh(Vector3.ONE)
	many.instance_count = 90
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	for i in 90:
		var angle: float = rng.randf() * TAU
		var out := rng.randf_range(360.0, 900.0)
		var tall := rng.randf_range(80.0, 360.0)
		var wide := rng.randf_range(18.0, 50.0)
		var at := Vector3(cos(angle) * out, HOME_Y + tall * 0.5 - 40.0, sin(angle) * out)
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var mat := matte(Color(0.035, 0.03, 0.045))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func update_far() -> void:
	pass

# ---------------------------------------------------------------- moving pieces

func _process(delta: float) -> void:
	super._process(delta)
	for lift in lifts:
		lift.t += delta
		var f := 0.5 - 0.5 * cos(lift.t * 0.28)
		lift.body.position.y = lerpf(lift.base, lift.top, f)
	for car in traffic:
		car.angle += car.speed * delta
		var at := Vector3(cos(car.angle) * RING_R, RING_Y + 1.4, sin(car.angle) * RING_R)
		car.node.position = at
		car.node.rotation.y = -car.angle + PI * 0.5

func nearest_vehicle(at: Vector3):
	return vehicles.nearest(at) if vehicles else null
