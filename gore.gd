extends Node3D
## Blood. Purely local and cosmetic: it watches health and deaths, so it works the same for you, the
## bots, other players and civilians, and nothing about it goes over the network.
## Everything is capped: three multimeshes, oldest stain replaced first.

const Riding := preload("res://arena_riding.gd")

const MAX_STAINS := 2400
const MAX_DROPS := 420
const MAX_CHUNKS := 90
const GRAVITY := 18.0

var game = null
var stain_count := 0            # stains laid since the last clear (tests read this)

var _stains: MultiMeshInstance3D
var _drops: MultiMeshInstance3D
var _chunks: MultiMeshInstance3D
var _next_stain := 0
var _flying: Array = []         # droplets and chunks in the air
var _free_drops: Array[int] = []
var _free_chunks: Array[int] = []
var _resting: Array[int] = []   # chunk slots lying about, oldest first
var _seen := {}                 # key -> {hp, deaths, pos}
var _bloody := {}               # vehicle -> {left, last}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	name = "Gore"
	_rng.randomize()
	var splat := StandardMaterial3D.new()
	splat.albedo_texture = _splat_texture()
	splat.albedo_color = Color(0.55, 0.0, 0.015)
	splat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splat.vertex_color_use_as_albedo = true
	splat.roughness = 0.2
	splat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.material = splat
	_stains = _batch("Stains", quad, MAX_STAINS)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.45, 0.0, 0.01)
	wet.roughness = 0.25
	wet.emission_enabled = true
	wet.emission = Color(0.12, 0.0, 0.0)
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 5
	drop.rings = 3
	drop.material = wet
	_drops = _batch("Drops", drop, MAX_DROPS)
	var meat := StandardMaterial3D.new()
	meat.albedo_color = Color(0.36, 0.035, 0.04)
	meat.roughness = 0.4
	var lump := BoxMesh.new()
	lump.material = meat
	_chunks = _batch("Chunks", lump, MAX_CHUNKS)
	clear()

func _batch(label: String, mesh: Mesh, amount: int) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = amount
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	add_child(node)
	return node

# A ragged blot with spatter round it.
func _splat_texture() -> ImageTexture:
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var pick := RandomNumberGenerator.new()
	pick.seed = 7
	var blots: Array = [[Vector2(64, 64), 30.0]]
	for i in 26:
		var angle := pick.randf() * TAU
		blots.append([Vector2(64, 64) + Vector2.from_angle(angle) * pick.randf_range(18.0, 34.0), pick.randf_range(5.0, 13.0)])
	for i in 34:
		var angle := pick.randf() * TAU
		blots.append([Vector2(64, 64) + Vector2.from_angle(angle) * pick.randf_range(40.0, 60.0), pick.randf_range(1.2, 4.0)])
	for y in size:
		for x in size:
			var a := 0.0
			for blot in blots:
				a = maxf(a, clampf(float(blot[1]) - Vector2(x, y).distance_to(blot[0]), 0.0, 1.0))
			image.set_pixel(x, y, Color(1, 1, 1, a * 0.95))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func clear() -> void:
	var gone := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for node in [_stains, _drops, _chunks]:
		for i in node.multimesh.instance_count:
			node.multimesh.set_instance_transform(i, gone)
	_flying.clear()
	_free_drops.assign(range(MAX_DROPS))
	_free_chunks.assign(range(MAX_CHUNKS))
	_resting.clear()
	_seen.clear()
	_bloody.clear()
	_next_stain = 0
	stain_count = 0

func _amount(full: int) -> int:
	var share: float = game.settings.effects_scale() if game != null and game.settings != null else 1.0
	return maxi(1, roundi(full * share))

# ---------------------------------------------------------------- what spills

func hit(at: Vector3, direction: Vector3, harm: float) -> void:
	var heavy := clampf(harm / 30.0, 0.4, 2.5)
	_spray(at, direction, _amount(int(26 * heavy)), 3.0, 10.0)
	_floor_splat(at + direction * 0.6, _rng.randf_range(0.5, 1.1) * heavy)

func death(at: Vector3, direction: Vector3) -> void:
	var centre := at + Vector3.UP * 0.9
	_spray(centre, direction, _amount(170), 3.0, 14.0)
	_gibs(centre, direction * 3.0, _amount(18))
	_floor_splat(centre, 4.6)
	for i in _amount(55):
		var out := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.8, 4.5)
		_floor_splat(centre + Vector3(out.x, 0, out.y), _rng.randf_range(0.7, 2.2))
	# Up the nearest walls.
	for i in _amount(14):
		var ray := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 0.7), _rng.randf_range(-1, 1)).normalized()
		_splat_ray(centre, centre + ray * 5.0, _rng.randf_range(0.7, 2.0))

# Under the wheels: a long red smear the way the vehicle was going.
func runover(at: Vector3, velocity: Vector3) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var speed := flat.length()
	var way := flat / speed if speed > 0.1 else Vector3.FORWARD
	var side := way.cross(Vector3.UP)
	var reach := clampf(speed * 0.45, 4.0, 18.0)
	_spray(at + Vector3.UP * 0.7, way, _amount(220), speed * 0.25, speed * 0.75)
	_gibs(at + Vector3.UP * 0.7, way * speed * 0.4, _amount(16))
	for i in _amount(120):
		var far := _rng.randf() * reach
		var wide := side * _rng.randf_range(-1.0, 1.0) * (0.5 + far * 0.18)
		_floor_splat(at + way * far + wide + Vector3.UP * 1.2, _rng.randf_range(0.9, 3.0) * (1.0 - far / reach * 0.45))

func _spray(at: Vector3, direction: Vector3, amount: int, slow: float, fast: float) -> void:
	var axis := direction.normalized() if direction.length_squared() > 0.01 else Vector3.UP
	for i in amount:
		var slot: int
		if _free_drops.is_empty():
			break
		slot = _free_drops.pop_back()
		var spread := Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.2, 1.0), _rng.randf_range(-0.8, 0.8))
		_flying.append({"slot": slot, "chunk": false, "pos": at, "age": 0.0, "size": _rng.randf_range(0.05, 0.14),
			"vel": (axis + spread).normalized() * _rng.randf_range(slow, fast)})

func _gibs(at: Vector3, push: Vector3, amount: int) -> void:
	for i in amount:
		if _free_chunks.is_empty():
			if _resting.is_empty():
				break
			_free_chunks.append(_resting.pop_front())
		var slot: int = _free_chunks.pop_back()
		_flying.append({"slot": slot, "chunk": true, "pos": at, "age": 0.0,
			"size": _rng.randf_range(0.11, 0.3), "spin": Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 9.0,
			"vel": push + Vector3(_rng.randf_range(-5, 5), _rng.randf_range(3, 9), _rng.randf_range(-5, 5))})

func _floor_splat(from: Vector3, size: float) -> void:
	_splat_ray(from + Vector3.UP * 0.3, from + Vector3.DOWN * 6.0, size)

func _splat_ray(from: Vector3, to: Vector3, size: float) -> void:
	var found := _solid(from, to)
	if not found.is_empty():
		stain(found.position, found.normal, size)

# The first thing that will still be there later: not a fighter, a vehicle or a moving train.
func _solid(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | (1 << 8))
	for i in 3:
		var found := space.intersect_ray(query)
		if found.is_empty() or (found.collider is StaticBody3D and not found.collider is AnimatableBody3D):
			return found
		query.exclude = query.exclude + [found.rid]
	return {}

func stain(at: Vector3, normal: Vector3, size: float) -> void:
	var n := normal.normalized()
	var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var x := ref.cross(n).normalized().rotated(n, _rng.randf() * TAU)
	var y := n.cross(x)
	var basis := Basis(x * size * _rng.randf_range(0.8, 1.3), y * size, n)
	var multi := _stains.multimesh
	# A hair apart in height, so overlapping stains do not fight.
	multi.set_instance_transform(_next_stain, Transform3D(basis, at + n * _rng.randf_range(0.012, 0.03)))
	var shade := _rng.randf_range(0.6, 1.15)
	multi.set_instance_color(_next_stain, Color(shade, shade, shade, 1.0))
	_next_stain = (_next_stain + 1) % MAX_STAINS
	stain_count += 1

# ---------------------------------------------------------------- watching

func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	_watch_fighters()
	_watch_civilians()
	_drag_tyres(delta)
	_fly(delta)

func _watch_fighters() -> void:
	var mp = game.mp
	for id in mp.fighters():
		var body = mp.body_of(id)
		if body == null or not is_instance_valid(body) or not body.is_inside_tree():
			continue
		var hp: int = game.health if id == mp.me() else int(body.get_meta("health", 100))
		_note(id, hp, int(mp.deaths.get(id, 0)), body.global_position)

func _watch_civilians() -> void:
	for crowd in get_tree().get_nodes_in_group("civilians"):
		for person in crowd.people:
			if person.visible:
				_note(person.get_instance_id(), maxi(person.health, 0) if person.alive else 0,
					0 if person.alive else 1, person.global_position)

func _note(key: int, hp: int, deaths: int, pos: Vector3) -> void:
	var was: Dictionary = _seen.get(key, {})
	_seen[key] = {"hp": hp, "deaths": deaths, "pos": pos}
	if was.is_empty():
		return
	var away := Vector3(_rng.randf_range(-1, 1), 0.3, _rng.randf_range(-1, 1)).normalized()
	if deaths > int(was.deaths):
		# Where they were a tick ago: a respawn has already moved them.
		var car = _vehicle_near(was.pos)
		if car != null:
			runover(was.pos, car.velocity)
			_bloody[car] = {"left": 3.0, "last": car.global_position}
		else:
			death(was.pos, away)
	elif hp < int(was.hp):
		hit(pos + Vector3.UP * 1.1, away, float(int(was.hp) - hp))

func _vehicle_near(pos: Vector3):
	if game.riding == null or not game.riding.active():
		return null
	for vehicle in game.riding.manager.all():
		if vehicle.alive and vehicle.velocity.length() > Riding.RUNOVER_SPEED and vehicle.global_position.distance_to(pos + Vector3.UP * 0.6) < 4.5:
			return vehicle
	return null

# Bloody wheels keep painting for a few seconds.
func _drag_tyres(delta: float) -> void:
	for car in _bloody.keys():
		var mark: Dictionary = _bloody[car]
		mark.left -= delta
		if mark.left <= 0.0 or not is_instance_valid(car):
			_bloody.erase(car)
			continue
		if car.global_position.distance_to(mark.last) < 0.9:
			continue
		mark.last = car.global_position
		var half: Vector3 = car.spec["half"]
		for side in [-1.0, 1.0]:
			_floor_splat(car.global_position + car.global_transform.basis.x * half.x * side * 0.8, 0.4 + mark.left * 0.25)

func _fly(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var d: Dictionary = _flying[i]
		var node := _chunks if d.chunk else _drops
		var from: Vector3 = d.pos
		d.vel += Vector3.DOWN * GRAVITY * delta
		var to: Vector3 = from + d.vel * delta
		var found := _solid(from, to)
		d.age += delta
		if not found.is_empty():
			stain(found.position, found.normal, _rng.randf_range(0.25, 0.8) if d.chunk else float(d.size) * _rng.randf_range(3.0, 8.0))
			if d.chunk and found.normal.y > 0.5:
				node.multimesh.set_instance_transform(d.slot, Transform3D(Basis.from_euler(d.spin).scaled(Vector3.ONE * d.size), found.position + found.normal * d.size * 0.4))
				_resting.append(d.slot)
			else:
				_drop(node, d)
			_flying.remove_at(i)
		elif d.age > 3.0:
			_drop(node, d)
			_flying.remove_at(i)
		else:
			d.pos = to
			var basis: Basis
			if d.chunk:
				basis = Basis.from_euler(d.spin * d.age).scaled(Vector3.ONE * d.size)
			else:
				basis = Basis.from_scale(Vector3(d.size, d.size * 2.2, d.size))
			node.multimesh.set_instance_transform(d.slot, Transform3D(basis, to))
			node.multimesh.set_instance_color(d.slot, Color.WHITE)

func _drop(node: MultiMeshInstance3D, d: Dictionary) -> void:
	node.multimesh.set_instance_transform(d.slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if d.chunk:
		_free_chunks.append(d.slot)
	else:
		_free_drops.append(d.slot)
