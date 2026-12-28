extends Node3D
## Blood. Purely local and cosmetic: it watches health and deaths, so it works the same for you, the
## bots, other players and civilians, and nothing about it goes over the network.
## Everything is capped: three multimeshes, oldest stain replaced first.

const Riding := preload("res://arena_riding.gd")

var persistent := true
const MAX_STAINS := 9600
const MAX_DROPS := 900
const MAX_PUFFS := 72         # bursts at a wound, gone in a moment
const MAX_CHUNKS := 540
const MAX_CORPSES := 6
const CORPSE_TIME := 12.0
const KEEP := 30                # bodies that stay for the match; past it the oldest goes, out of sight
const Fighter := preload("res://fighter.gd")
const Corpse := preload("res://corpse.gd")
const Figure := preload("res://sky/figure_mesh.gd")
const GRAVITY := 18.0

var game = null
var stain_count := 0            # stains laid since the last clear (tests read this)

var _stains: MultiMeshInstance3D
var _drops: MultiMeshInstance3D
var _puffs: MultiMeshInstance3D
var _fading: Array = []
var _next_puff := 0
var _chunks: MultiMeshInstance3D
var _next_stain := 0
var _flying: Array = []         # droplets and chunks in the air
var _free_drops: Array[int] = []
var _free_chunks: Array[int] = []
var _resting: Array[int] = []   # chunk slots lying about, oldest first
var _seen := {}                 # key -> {hp, deaths, pos}
var _bloody := {}               # vehicle -> {left, last}
var _rng := RandomNumberGenerator.new()
var corpses: Array = []         # headless bodies left where a fighter fell
var _necks: Array = []          # {body, left} still pumping

func _ready() -> void:
	name = "Gore"
	_rng.randomize()
	var splat := StandardMaterial3D.new()
	splat.albedo_texture = _splat_texture()
	splat.albedo_color = Color(0.36, 0.0, 0.01)
	splat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splat.vertex_color_use_as_albedo = true
	splat.roughness = 0.2
	splat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.material = splat
	_stains = _batch("Stains", quad, MAX_STAINS)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.33, 0.0, 0.008)
	wet.roughness = 0.2
	wet.emission_enabled = true
	wet.emission = Color(0.05, 0.0, 0.0)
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
	meat.albedo_color = Color.WHITE
	meat.vertex_color_use_as_albedo = true      # each lump its own shade of red
	var lump := _flesh_mesh()
	lump.surface_set_material(0, meat)
	_chunks = _batch("Chunks", lump, MAX_CHUNKS)
	var mist := StandardMaterial3D.new()
	mist.albedo_texture = _splat_texture()
	mist.albedo_color = Color(0.42, 0.0, 0.01, 0.92)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.vertex_color_use_as_albedo = true
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.billboard_keep_scale = true
	mist.roughness = 0.6
	var puff := QuadMesh.new()
	puff.material = mist
	_puffs = _batch("Puffs", puff, MAX_PUFFS)
	clear()

func _batch(label: String, mesh: Mesh, amount: int) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = amount
	multi.visible_instance_count = 0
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

# A lumpy irregular blob — torn flesh, not a cube. One shared mesh for the MultiMesh,
# but the noise-displaced vertices make every angle read as organic.
func _flesh_mesh() -> ArrayMesh:
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 38
	var rings := 8
	var radial := 10
	var verts: Array[Vector3] = []
	for i in range(rings + 1):
		var phi := PI * float(i) / float(rings)
		for j in range(radial):
			var theta := TAU * float(j) / float(radial)
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			# Displace each vertex by layered noise for an irregular lump.
			var n := 1.0
			n += 0.30 * sin(dir.x * 4.1 + 1.7) * cos(dir.y * 3.7 + 0.3) * sin(dir.z * 4.3 + 2.1)
			n += 0.18 * sin(dir.x * 7.3 + 0.9) * cos(dir.z * 6.9 + 1.4)
			n += 0.10 * cos(dir.y * 11.0 + 2.6) * sin(dir.x * 9.5 + 0.5)
			n = maxf(n, 0.25)
			verts.append(dir * n * 0.5)
	for i in range(rings):
		for j in range(radial):
			var j2 := (j + 1) % radial
			var a := verts[i * radial + j]
			var b := verts[i * radial + j2]
			var c := verts[(i + 1) * radial + j]
			var d := verts[(i + 1) * radial + j2]
			if i != 0:
				surf.add_vertex(a)
				surf.add_vertex(c)
				surf.add_vertex(b)
			if i != rings - 1:
				surf.add_vertex(b)
				surf.add_vertex(c)
				surf.add_vertex(d)
	surf.generate_normals()
	var mesh := surf.commit()
	return mesh

# Per-chunk colour: brighter fresh blood through dark clotted maroon.
func _flesh_color() -> Color:
	var t := _rng.randf()
	var bright := _rng.randf_range(0.7, 1.3)
	var c := Color(0.42, 0.02, 0.03).lerp(Color(0.18, 0.008, 0.015), t)
	return Color(c.r * bright, c.g * bright, c.b * bright, 1.0)

# Allocate from slot zero up. A zero-scale transform still costs vertex
# work, so keep the untouched tail of each pool out of the draw entirely.
static func _show_slot(multi: MultiMesh, slot: int) -> void:
	if multi.visible_instance_count <= slot:
		multi.visible_instance_count = slot + 1

func clear() -> void:
	_fading.clear()
	_next_puff = 0
	for node in [_stains, _drops, _chunks, _puffs]:
		node.multimesh.visible_instance_count = 0
	_flying.clear()
	_free_drops.assign(range(MAX_DROPS - 1, -1, -1))
	_free_chunks.assign(range(MAX_CHUNKS - 1, -1, -1))
	_resting.clear()
	for c in corpses:
		if is_instance_valid(c.body): c.body.queue_free()
	corpses.clear()
	_necks.clear()
	_seen.clear()
	_bloody.clear()
	_next_stain = 0
	stain_count = 0

func _outbreak() -> bool:
	if game == null:
		return false
	if game.zombie != null and game.zombie.active:
		return true
	return game.invasion != null and game.invasion.active and game.invasion.hogs()

func _amount(full: int) -> int:
	var share: float = game.settings.effects_scale() if game != null and game.settings != null else 1.0
	if _outbreak():
		share *= [0.25, 1.0, 1.6][clampi(game.settings.zombie_gore, 0, 2)]
	return maxi(1, roundi(full * share))

# ---------------------------------------------------------------- what spills

func hit(at: Vector3, direction: Vector3, harm: float) -> void:
	if _outbreak():
		maul(at, direction, harm)
		return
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

# A blow into one of a horde: a burst at the wound, spurts out of the far side and back at whoever did
# it, blood on the ground behind, and lumps of it when the blow is a heavy one.
func maul(at: Vector3, away: Vector3, harm: float) -> void:
	var heavy := clampf(harm / 25.0, 0.6, 2.5)
	var flat := away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	puff(at - flat * 0.2, 0.55 + 0.3 * heavy)
	_spray(at, flat * 1.3 + Vector3.UP * 0.3, _amount(int(30 * heavy)), 3.0, 11.0)
	_spray(at, -flat + Vector3.UP * 0.5, _amount(int(10 * heavy)), 1.5, 5.0)
	_floor_splat(at + flat * 0.7, _rng.randf_range(0.8, 1.4) * heavy)
	_floor_splat(at + flat * _rng.randf_range(1.2, 2.4), _rng.randf_range(0.4, 1.0))
	if harm >= 14.0 or _rng.randf() < 0.2:
		_gibs(at, flat * 2.5, _amount(int(1 + heavy)))
	_splat_ray(at, at + flat * 3.5, _rng.randf_range(0.6, 1.2))

# The end of one of them: torn open, a pool under it.
func butcher(at: Vector3, away: Vector3) -> void:
	var flat := away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	for i in 3:
		puff(at + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.4), _rng.randf_range(-0.3, 0.3)), _rng.randf_range(1.0, 1.6))
	_spray(at, flat + Vector3.UP * 0.9, _amount(90), 3.0, 12.0)
	_gibs(at, flat * 2.5, _amount(8))
	_floor_splat(at, _rng.randf_range(2.6, 3.6))
	for i in _amount(9):
		var out := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.4, 2.4)
		_floor_splat(at + Vector3(out.x, 0, out.y), _rng.randf_range(0.6, 1.6))
	for i in _amount(3):
		var ray := (flat * 1.5 + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.1, 0.6), _rng.randf_range(-0.7, 0.7))).normalized()
		_splat_ray(at, at + ray * 5.0, _rng.randf_range(0.8, 1.8))

func puff(at: Vector3, size: float) -> void:
	if _puffs == null:
		return
	var slot := _next_puff
	_next_puff = (_next_puff + 1) % MAX_PUFFS
	_fading = _fading.filter(func(p): return p.slot != slot)
	_fading.append({"slot": slot, "at": at, "size": size, "age": 0.0})
	_puffs.multimesh.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ONE * size * 0.5), at))
	_puffs.multimesh.set_instance_color(slot, Color.WHITE)
	_show_slot(_puffs.multimesh, slot)

func _fade(delta: float) -> void:
	if _fading.is_empty(): return
	for i in range(_fading.size() - 1, -1, -1):
		var p: Dictionary = _fading[i]
		p.age += delta
		var t: float = p.age / 0.28
		if t >= 1.0:
			_puffs.multimesh.set_instance_transform(p.slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			_fading.remove_at(i)
			continue
		_puffs.multimesh.set_instance_transform(p.slot, Transform3D(Basis.from_scale(Vector3.ONE * float(p.size) * (0.5 + 0.8 * sqrt(t))), p.at))
		_puffs.multimesh.set_instance_color(p.slot, Color(1, 1, 1, 1.0 - t * t))
	if _fading.is_empty():
		_puffs.multimesh.visible_instance_count = 0
		_next_puff = 0

# One of a horde going down: enough to read, not a whole body's worth (there are sixty of them).
func fell(at: Vector3, away: Vector3) -> void:
	puff(at, 1.4)
	_spray(at, away + Vector3.UP * 0.4, _amount(80), 2.0, 9.0)
	_gibs(at, away * 2.0, _amount(5))
	_floor_splat(at, _rng.randf_range(1.6, 2.8))
	for i in _amount(5):
		var out := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 1.8)
		_floor_splat(at + Vector3(out.x, 0, out.y), _rng.randf_range(0.5, 1.3))
	_splat_ray(at, at + (away + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.1, 0.4), _rng.randf_range(-0.3, 0.3))).normalized() * 4.0, _rng.randf_range(0.8, 1.7))

# A limb coming off, and a head going to pieces.
func sever(at: Vector3, away: Vector3) -> void:
	_spray(at, away, _amount(48), 2.5, 9.0)
	_gibs(at, away * 2.0, _amount(4))
	_floor_splat(at, 1.5)

func burst(at: Vector3, away: Vector3) -> void:
	_spray(at, Vector3.UP + away * 0.7, _amount(80), 3.0, 11.0)
	_gibs(at, away * 3.0, _amount(9))
	_floor_splat(at + away * 0.8, 1.8)
	for i in _amount(4):
		var ray := (away * 1.4 + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.2, 0.6), _rng.randf_range(-0.7, 0.7))).normalized()
		_splat_ray(at, at + ray * 5.0, _rng.randf_range(0.6, 1.5))

func drip(at: Vector3, size: float) -> void:
	_floor_splat(at, size * _rng.randf_range(0.7, 1.3))

# ---------------------------------------------------------------- heads

# Shrinks the head away (face, hair and all) on a rigid or one-piece body. Undone by restore_head.
static func take_head(parts: Dictionary) -> void:
	parts.head.scale = Vector3.ONE * 0.001
	if parts.get("anatomy") != null:
		Figure.sync(parts)

static func restore_head(parts: Dictionary) -> void:
	parts.head.scale = Vector3.ONE
	if parts.get("anatomy") != null:
		Figure.sync(parts)

# The head itself going off: `body` is whatever stands on the floor and owns the neck.
func burst_head(body: Node3D, away: Vector3) -> void:
	var at := body.global_position + Vector3.UP * 1.6
	_spray(at, Vector3.UP + away * 0.4, _amount(110), 3.0, 12.0)
	_gibs(at, away * 3.0, _amount(14))
	_floor_splat(at + away * 0.9, 1.8)
	for i in _amount(10):
		var ray := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.1, 0.6), _rng.randf_range(-1, 1)).normalized()
		_splat_ray(at, at + (ray + away).normalized() * 4.0, _rng.randf_range(0.5, 1.4))
	_necks.append({"body": body, "left": 1.8})

# Fighters respawn at once, so the headless body that topples is a stand-in left where they fell.
func fallen(at: Vector3, look: Array, paint: Material, away: Vector3, head: bool) -> void:
	var body := Node3D.new()
	body.name = "HeadlessBody" if head else "FallenFighter"
	add_child(body)
	body.global_position = at
	body.rotation.y = atan2(away.x, away.z)   # its back is +z, so it goes over away from the shot
	var rig := Node3D.new()
	body.add_child(rig)
	var parts := Fighter.build(rig, look, paint, game.settings.adult_detail)
	parts.gun.visible = false
	if head: take_head(parts)
	corpses.append({"body": body, "age": 0.0, "floor": at.y})
	while not persistent and corpses.size() > MAX_CORPSES:
		corpses.pop_front().body.queue_free()
	if head: burst_head(body, away)

func _bleed_and_fall(delta: float) -> void:
	if persistent and corpses.size() > KEEP:
		# The zombies' dead ("lying") are counted by their own director.
		var own := corpses.filter(func(c): return not c.get("lying", false))
		var spare := oldest_unseen(own.map(func(c): return c.body), get_viewport().get_camera_3d())
		if spare >= 0:
			if is_instance_valid(own[spare].body): own[spare].body.queue_free()
			corpses.erase(own[spare])
	for i in range(corpses.size() - 1, -1, -1):
		var c: Dictionary = corpses[i]
		if persistent and c.get("rest", false):
			continue
		if not is_instance_valid(c.body):
			corpses.remove_at(i)
			continue
		if not c.has("fall"):
			c.fall = Corpse.new(c.body, 0.25)
			c.fall.lying = c.get("lying", false)
		c.age += delta
		if not c.fall.settled:
			c.fall.step(delta)
			if c.fall.settled:
				c.rest = true
				if not c.fall.lost and not c.fall.lying:
					_floor_splat(c.body.global_position + c.body.global_basis.y * 1.6 + Vector3.UP, 2.6)
		if c.fall.lost or (not persistent and c.age > CORPSE_TIME):
			c.body.queue_free()
			corpses.remove_at(i)
	for i in range(_necks.size() - 1, -1, -1):
		var neck: Dictionary = _necks[i]
		neck.left -= delta
		if neck.left <= 0.0 or not is_instance_valid(neck.body) or not neck.body.is_inside_tree():
			_necks.remove_at(i)
			continue
		var up: Vector3 = neck.body.global_basis.y.normalized()
		_spray(neck.body.global_position + up * 1.45, up, _amount(3), 2.0, 6.0 * neck.left / 1.8)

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
		_flying.append({"slot": slot, "chunk": false, "pos": at, "age": 0.0, "size": _rng.randf_range(0.022, 0.065),
			"vel": (axis + spread).normalized() * _rng.randf_range(slow, fast)})

func _gibs(at: Vector3, push: Vector3, amount: int) -> void:
	for i in amount:
		if _free_chunks.is_empty():
			if persistent and not _outbreak() or _resting.is_empty():
				break
			_free_chunks.append(_resting.pop_front())
		var slot: int = _free_chunks.pop_back()
		var flesh := _flesh_color()
		_chunks.multimesh.set_instance_color(slot, flesh)
		_flying.append({"slot": slot, "chunk": true, "pos": at, "age": 0.0, "color": flesh,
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
	if persistent and _next_stain >= MAX_STAINS:
		if not _outbreak(): return
		_next_stain = 0    # a horde bleeds more than a match: the oldest is painted over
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
	_show_slot(multi, _next_stain)
	_next_stain = _next_stain + 1 if persistent else (_next_stain + 1) % MAX_STAINS
	stain_count += 1

# ---------------------------------------------------------------- watching

func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	_watch_fighters()
	_watch_civilians()
	_drag_tyres(delta)
	_bleed_and_fall(delta)
	_fly(delta)
	_fade(delta)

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
	elif hp < int(was.hp) and not (int(was.hp) - hp <= game.burning.BITE and game.burning.alight(key)):
		if key == game.mp.me() and Time.get_ticks_msec() <= game.toxic_until:
			return     # poison, not a wound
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
	if _flying.is_empty(): return
	var drops_used := 0
	var chunks_used := _chunks.multimesh.visible_instance_count
	for i in range(_flying.size() - 1, -1, -1):
		var d: Dictionary = _flying[i]
		var node := _chunks if d.chunk else _drops
		var from: Vector3 = d.pos
		d.vel += Vector3.DOWN * GRAVITY * delta
		var to: Vector3 = from + d.vel * delta
		var found := _solid(from, to)
		d.age += delta
		if not found.is_empty():
			stain(found.position, found.normal, _rng.randf_range(0.25, 0.8) if d.chunk else float(d.size) * _rng.randf_range(6.0, 15.0))
			if d.chunk and found.normal.y > 0.5:
				node.multimesh.set_instance_transform(d.slot, Transform3D(Basis.from_euler(d.spin).scaled(Vector3.ONE * d.size), found.position + found.normal * d.size * 0.4))
				_resting.append(d.slot)
				chunks_used = maxi(chunks_used, d.slot + 1)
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
				# Drawn out along the way it is going: a spurt, not a bead.
				var speed: float = d.vel.length()
				var along: Vector3 = d.vel / speed if speed > 0.01 else Vector3.DOWN
				var aside := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.FORWARD).normalized()
				basis = Basis(aside * float(d.size), along * float(d.size) * (1.4 + speed * 0.22), aside.cross(along) * float(d.size))
			node.multimesh.set_instance_transform(d.slot, Transform3D(basis, to))
			if d.chunk:
				chunks_used = maxi(chunks_used, d.slot + 1)
			else:
				drops_used = maxi(drops_used, d.slot + 1)
	_drops.multimesh.visible_instance_count = drops_used
	_chunks.multimesh.visible_instance_count = chunks_used

func _drop(node: MultiMeshInstance3D, d: Dictionary) -> void:
	node.multimesh.set_instance_transform(d.slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if d.chunk:
		_free_chunks.append(d.slot)
	else:
		_free_drops.append(d.slot)

# With more than KEEP bodies: the oldest that nobody is looking at, or simply the oldest once there
# are far too many. -1 if it can wait.
static func oldest_unseen(bodies: Array, camera: Camera3D) -> int:
	for i in bodies.size() - KEEP:
		var body = bodies[i]
		if not is_instance_valid(body) or camera == null or bodies.size() > KEEP + 15 \
				or not camera.is_position_in_frustum(body.global_position) or camera.global_position.distance_to(body.global_position) > 70.0:
			return i
	return -1
