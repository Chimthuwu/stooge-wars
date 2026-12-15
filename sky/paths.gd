extends "res://sky/layer.gd"
const Far = preload("res://sky/far.gd")
# Platform pathways through the open sky, between SURFACE_FROM and TOP: trails, spirals,
# chains, broken bridges, rings, grapple lines and forks. Space is cut into cells; most
# cells grow one route, seeded from the cell, and every route ends on something with a
# totem. Each route belongs to a biome. In jungle, rave and glitch regions it is theirs;
# elsewhere it is one of four with its own rule underfoot: FROST slides, RUINS give way,
# PSYCHOSIS drags you sideways, FLESH bounces you.
# A platform is a bare collision body; everything seen is batched per chunk.
# fill_chunk()'s decks get their biome's dressing like the rest.

const Biomes = preload("res://sky/biomes.gd")
const Trip = preload("res://sky/trip.gd")

const CELL := Vector3(88, 40, 88)
const CHANCE := 0.82
const LOWEST := 18.0
const GAVE_AFTER := 0.9      # seconds a ruin holds you
const BACK_AFTER := 3.5

enum { VINE, RAVE, GLITCH, FROST, RUINS, PSYCHE, FLESH }
enum { LIT, GLOW, TRIP }
enum { BOX, DRUM, CONE }

# round top, body colour, edge colours, haze.
# Muted: each path keeps one signature, dimly (sky/journey.gd, ART_DIRECTION.md).
const THEMES := [
	{"round": true, "body": Color(0.13, 0.14, 0.08), "edges": [Color(0.36, 0.48, 0.12), Color(0.34, 0.24, 0.12)], "fog": Color(0.065, 0.08, 0.04)},
	{"round": false, "body": Color(0.11, 0.09, 0.12), "edges": [Color(0.55, 0.12, 0.4), Color(0.28, 0.12, 0.28), Color(0.3, 0.26, 0.24)], "fog": Color(0.08, 0.035, 0.08)},
	{"round": false, "body": Color(0.15, 0.16, 0.16), "edges": [Color(0.55, 0.68, 0.64), Color(0.3, 0.34, 0.33)], "fog": Color(0.06, 0.075, 0.072)},
	{"round": true, "body": Color(0.5, 0.53, 0.52), "edges": [Color(0.6, 0.68, 0.66), Color(0.4, 0.4, 0.44)], "fog": Color(0.17, 0.18, 0.18)},
	{"round": false, "body": Color(0.17, 0.15, 0.14), "edges": [Color(0.52, 0.3, 0.12), Color(0.38, 0.35, 0.3)], "fog": Color(0.075, 0.062, 0.052)},
	{"round": true, "body": Color(0.14, 0.07, 0.15), "edges": [Color(0.46, 0.55, 0.14), Color(0.55, 0.1, 0.42)], "fog": Color(0.07, 0.025, 0.08)},
	{"round": true, "body": Color(0.22, 0.05, 0.06), "edges": [Color(0.45, 0.05, 0.07), Color(0.42, 0.3, 0.24)], "fog": Color(0.07, 0.008, 0.012)},
]
const BONE := Color(0.78, 0.74, 0.62)

static var meshes: Array = []
static var materials: Array = []

var routes: Dictionary = {}    # cell -> {chunk key -> [piece]}
var ends: Array = []           # top middle of each prize, in the order made
var theme := -1                # the path biome last stood on
var lingering := 0.0
var slide := Vector3.ZERO
var sliding := false
var falling := 0.0
var clock := 0.0
var broken: Array = []         # {body, time, gone}
# Stand-ins for the platforms beyond the built chunks, so routes show from far off.
const FAR_ACROSS := 800.0
const FAR_UPRIGHT := 300.0   # how far above you, and how far below down to FAR_DOWN
const FAR_DOWN := 900.0      # a fall or a look down needs the platforms a long way under you
const FAR_ACROSS_DOWN := 520.0  # ...but only the nearer ones sideways, to keep the count down
var far_cell := Vector3i(2147483647, 0, 0)
var far_waiting: Array = []
var far_found: Array = [[], []]   # blocks, discs
var far_nodes: Array = []

func _far_view(at: Vector3) -> void:
	if far_nodes.is_empty():
		far_nodes = [Far.batch(self, Far.box(), world.far_material), Far.batch(self, Far.drum(6), world.far_material)]
	for node in far_nodes:
		node.visible = at.y > -60.0
	var here := Vector3i((at / CELL).floor())
	# Move on only once the last look is finished, or a long fall would never finish one.
	if here != far_cell and far_waiting.is_empty():
		far_cell = here
		far_found = [[], []]
		var across := int(ceil(FAR_ACROSS / CELL.x))
		var upright := int(ceil(FAR_UPRIGHT / CELL.y))
		var below := int(ceil(FAR_DOWN / CELL.y))
		for x in range(-across, across + 1):
			for y in range(-below, upright + 1):
				# Further down than the ordinary height, the view narrows.
				var reach := FAR_ACROSS if -y <= upright else FAR_ACROSS_DOWN
				for z in range(-across, across + 1):
					if Vector2(x * CELL.x, z * CELL.z).length() <= reach:
						far_waiting.append(here + Vector3i(x, y, z))
	if far_waiting.is_empty():
		return
	# At most 60 cells, and about 1.5 ms of work, per frame.
	var budget := 60
	var deadline := Time.get_ticks_usec() + 1500
	while budget > 0 and not far_waiting.is_empty() and Time.get_ticks_usec() < deadline:
		budget -= 1
		for pieces in _route(far_waiting.pop_back()).values():
			for piece in pieces:
				if world.bare(piece.at):
					continue
				var look: Dictionary = THEMES[piece.theme]
				var long: float = piece.get("long", 0.0)
				var size := Vector3(piece.half * 2.0, 0.8, (long if long > 0.0 else piece.half) * 2.0)
				var fate := Biomes.at(piece.at - Vector3.UP * 0.4, world.home)
				far_found[1 if look.round and long == 0.0 else 0].append(
					Far.deck(piece.at + Vector3(0, -0.4, 0), size * 0.96, look.body, piece.turn, fate))
	if far_waiting.is_empty():
		for i in 2:
			_fill_far(far_nodes[i], far_found[i])

# Same as Far.fill, but one packed buffer instead of three setter calls per instance.
func _fill_far(node: MultiMeshInstance3D, items: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = node.get_meta("mesh")
	many.instance_count = items.size()
	var buffer := PackedFloat32Array()
	buffer.resize(items.size() * 20)
	var k := 0
	for item in items:
		var t: Transform3D = item[0]
		var b := t.basis
		var o := t.origin
		var c: Color = item[1]
		var d: Color = item[2]
		buffer[k] = b.x.x; buffer[k + 1] = b.y.x; buffer[k + 2] = b.z.x; buffer[k + 3] = o.x
		buffer[k + 4] = b.x.y; buffer[k + 5] = b.y.y; buffer[k + 6] = b.z.y; buffer[k + 7] = o.y
		buffer[k + 8] = b.x.z; buffer[k + 9] = b.y.z; buffer[k + 10] = b.z.z; buffer[k + 11] = o.z
		buffer[k + 12] = c.r; buffer[k + 13] = c.g; buffer[k + 14] = c.b; buffer[k + 15] = c.a
		buffer[k + 16] = d.r; buffer[k + 17] = d.g; buffer[k + 18] = d.b; buffer[k + 19] = d.a
		k += 20
	many.buffer = buffer
	node.multimesh = many

# ---------------------------------------------------------------- planning

func _route(cell: Vector3i) -> Dictionary:
	if routes.has(cell):
		return routes[cell]
	var by_chunk: Dictionary = {}
	routes[cell] = by_chunk
	var low := cell.y * CELL.y
	if low + CELL.y < LOWEST or low > world.TOP - 12.0:
		return by_chunk
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.SEED, "route", world.look_index, cell.x, cell.y, cell.z])
	# The tree has its own boughs to walk, so fewer routes there.
	var chance: float = world.path_chance()
	if rng.randf() > (chance if world.look_index == 0 else chance - 0.18):
		return by_chunk
	var middle := (Vector3(cell) + Vector3.ONE * 0.5) * CELL
	var start := middle + Vector3(rng.randf_range(-28, 28), rng.randf_range(-14, 4), rng.randf_range(-28, 28))
	start.y = clampf(start.y, LOWEST, world.TOP - 20.0)
	var region := Biomes.at(start, world.home)
	var kind: int = Biomes.theme_of(region) if region != Biomes.PLAIN else rng.randi_range(FROST, FLESH)
	var pieces := _plan(rng, start, middle)
	if pieces.size() < 4:
		return by_chunk
	# The far end is worth the trip.
	var prize: Dictionary = pieces[-1]
	prize.half = 4.5
	prize.erase("long")
	prize.prize = true
	prize.pad = rng.randf() < 0.35 and world.climb.lowest_over(prize.at) > prize.at.y + 45.0
	ends.append(prize.at)
	pieces[0].first = true
	pieces[pieces.size() / 2].mid = true
	for piece in pieces:
		piece.theme = kind
		piece.seed = rng.randi()
		var key := Vector3i(((piece.at + Vector3(0, -0.5, 0)) / world.CHUNK).floor())
		if not by_chunk.has(key):
			by_chunk[key] = []
		by_chunk[key].append(piece)
	return by_chunk

# Whether a platform may stand here.
func _free(at: Vector3, half: float, middle: Vector3, laid: Array) -> bool:
	if at.y < LOWEST or at.y > world.TOP - 8.0:
		return false
	if absf(at.x - middle.x) > 80.0 or absf(at.z - middle.z) > 80.0 or absf(at.y - middle.y) > 34.0:
		return false
	if at.distance_to(world.home) < 45.0 or world.climb.near(at, 28.0, 30.0) or world.blocked(at, half):
		return false
	for other in laid:
		if absf(other.at.y - at.y) < 4.0 and Vector2(other.at.x - at.x, other.at.z - at.z).length() < other.half + half + 1.0:
			return false
	return true

func _plan(rng: RandomNumberGenerator, start: Vector3, middle: Vector3) -> Array:
	var shape: String = ["trail", "spiral", "chain", "bridge", "ring", "grapple", "fork"][rng.randi_range(0, 6)]
	var laid: Array = []
	if not _free(start, 3.5, middle, laid):
		return laid
	laid.append({"at": start, "half": 3.5, "turn": 0.0})
	var heading := rng.randf() * TAU
	if shape == "spiral" or shape == "ring":
		var radius := rng.randf_range(12.0, 17.0)
		var hub := start - Vector3(cos(heading), 0, sin(heading)) * radius
		var rise := rng.randf_range(1.0, 1.6) if shape == "spiral" else 0.0
		var angle := heading
		var count := rng.randi_range(14, 20) if shape == "spiral" else int(TAU * radius / 8.0) - 1
		for i in count:
			var half := rng.randf_range(1.5, 2.2)
			angle += 7.8 / radius
			var at := Vector3(hub.x + cos(angle) * radius, laid[-1].at.y + rise, hub.z + sin(angle) * radius)
			if not _free(at, half, middle, laid):
				break
			laid.append({"at": at, "half": half, "turn": -angle})
		return laid
	var count := rng.randi_range(9, 16)
	if shape == "grapple":
		count = rng.randi_range(4, 5)
	var slope := rng.randf_range(-1.0, 1.4)
	if shape == "bridge":
		slope = rng.randf_range(-0.2, 0.2)
	_walk(rng, laid, middle, shape, heading, count, slope, [])
	if shape == "fork" and laid.size() > 6:
		# A branch off the middle; the main way still ends on the prize.
		var side: Array = [laid[laid.size() / 2]]
		_walk(rng, side, middle, "chain", heading + PI * 0.5, 7, -slope, laid)
		if side.size() > 3:
			side[-1].half = 3.5
			side[-1].prize = true
			return laid.slice(0, 1) + side.slice(1) + laid.slice(1)
	return laid

func _walk(rng: RandomNumberGenerator, laid: Array, middle: Vector3, shape: String, heading: float, count: int, slope: float, others: Array) -> void:
	for i in count:
		var half := rng.randf_range(1.8, 2.8)
		var gap := rng.randf_range(3.5, 5.5)
		var rise := slope + rng.randf_range(-0.6, 0.6)
		var stretch := 0.0
		match shape:
			"chain":
				half = rng.randf_range(0.9, 1.3)
				gap = rng.randf_range(3.0, 4.5)
			"bridge":
				half = 1.1
				stretch = 3.0
				gap = rng.randf_range(2.5, 5.0)
			"grapple":
				half = 3.0
				gap = rng.randf_range(20.0, 26.0)
				rise = rng.randf_range(-2.0, 5.0)
		rise = clampf(rise, -4.0, 5.0 if shape == "grapple" else 1.8)
		var last: Dictionary = laid[-1]
		var placed := false
		for attempt in 5:
			var turned: float = heading + ceili(attempt / 2.0) * (0.7 if attempt % 2 else -0.7)
			var along := Vector3(cos(turned), 0, sin(turned))
			var reach: float = last.get("long", last.half) + gap + (stretch if stretch > 0.0 else half)
			var at: Vector3 = last.at + along * reach + Vector3(0, rise, 0)
			if not _free(at, half, middle, laid + others):
				continue
			var piece := {"at": at, "half": half, "turn": atan2(along.x, along.z)}
			if stretch > 0.0:
				piece.long = stretch
			if shape == "grapple":
				piece.anchor = last.at.lerp(at, 0.55) + Vector3(0, 13.0, 0)
			laid.append(piece)
			heading = turned + rng.randf_range(-0.45, 0.45) * (0.25 if shape == "bridge" else 1.0)
			placed = true
			break
		if not placed:
			return

# ---------------------------------------------------------------- building

static func _prepare() -> void:
	if not meshes.is_empty():
		return
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var drum := CylinderMesh.new()
	drum.top_radius = 0.5
	drum.bottom_radius = 0.34
	drum.height = 1.0
	drum.radial_segments = 9
	drum.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	meshes = [box, drum, cone]
	for unlit in [false, true]:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 1.0
		if unlit:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials.append(material)
	materials.append(Trip.material(Color(0.5, 0.65, 0.16), Color(0.42, 0.1, 0.45), 0.05))

static func _batch(parent: Node3D, shape: int, finish: int, list: Array) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = meshes[shape]
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		many.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = materials[finish]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return many

# Adds one instance to the chunk's batches and says where it went.
func _put(batches: Dictionary, shape: int, finish: int, at: Vector3, size: Vector3, colour: Color, turn: float = 0.0, tilt: float = 0.0) -> Array:
	var key := shape * 3 + finish
	if not batches.has(key):
		batches[key] = []
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size)
	colour.a = 1.0
	batches[key].append([Transform3D(basis, at), colour])
	return [key, batches[key].size() - 1]

func fill_chunk(root: Node3D, corner: Vector3, key: Vector3i, _rng: RandomNumberGenerator) -> void:
	_prepare()
	var base := Vector3i(((corner + world.CHUNK * 0.5) / CELL).floor())
	var batches: Dictionary = {}
	var standing: Array = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for piece in _route(base + Vector3i(x, y, z)).get(key, []):
					if world.bare(piece.at):
						continue
					standing.append(_platform(root, batches, piece))
					# Every way has something at its start, its middle and its end.
					var pick := posmod(int(piece.seed), 4)
					if piece.get("prize", false):
						world.add_loot(piece.at + Vector3(0, 0.7, 0), ["shotgun", "launcher", "sniper", "laser", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma"][posmod(int(piece.seed), 13)], true)
					elif piece.get("first", false):
						world.add_loot(piece.at + Vector3(0, 0.7, 0), ["health", "fury", "ammo", "leap"][pick])
					elif piece.get("mid", false):
						world.add_loot(piece.at + Vector3(0, 0.7, 0), ["health", "health", "flak", "shotgun"][pick])
	var made: Dictionary = {}
	for k in batches:
		made[k] = _batch(root, k / 3, k % 3, batches[k])
	# So a ruin can take its own looks down with it.
	for entry in standing:
		var shown: Array = []
		for ref in entry[1]:
			shown.append([made[ref[0]], ref[1], batches[ref[0]][ref[1]][0]])
		entry[0].set_meta("shown", shown)

# One platform: its body and the instances that are its looks.
func _platform(root: Node3D, batches: Dictionary, piece: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = piece.seed
	var look: Dictionary = THEMES[piece.theme]
	var half: float = piece.half
	var long: float = piece.get("long", 0.0)
	var round_top: bool = look.round and long == 0.0
	var turn: float = piece.turn
	var top: Vector3 = piece.at
	var size := Vector3(half * 2.0, 0.8, (long if long > 0.0 else half) * 2.0)
	var edge: Color = world.Journey.SIGNATURE[Biomes.at(top - Vector3.UP * 0.4, world.home)] * 0.6

	var body := StaticBody3D.new()
	body.position = top + Vector3(0, -0.4, 0)
	body.rotation.y = turn
	body.set_meta("path", piece.theme)
	# Where a route starts and ends always holds.
	if piece.get("prize", false) or piece.get("first", false) or piece.get("mid", false):
		body.set_meta("firm", true)
	var collision := CollisionShape3D.new()
	if round_top:
		collision.shape = world._shared(["path_drum", half], func():
			var made := CylinderShape3D.new()
			made.radius = half
			made.height = 0.8
			return made)
	else:
		collision.shape = world._shared(["box_shape", size], func():
			var made := BoxShape3D.new()
			made.size = size
			return made)
	body.add_child(collision)
	root.add_child(body)

	var shown: Array = []
	var shape := DRUM if round_top else BOX
	shown.append(_put(batches, shape, LIT, body.position, size, look.body, turn))
	# A band of light round the lip, just under the top.
	shown.append(_put(batches, shape, GLOW, top + Vector3(0, -0.17, 0),
		Vector3(size.x + 0.18, 0.12, size.z + 0.18), edge * 0.85, turn))

	# The painted stripes belong to the platform, including when a ruin collapses.
	var fate := Biomes.at(body.position, world.home)
	body.set_meta("fate", fate)
	for i in fate:
		var x := (i - (fate - 1) * 0.5) * half * 0.28
		var mark := top + Vector3(x, 0.18, 0).rotated(Vector3.UP, turn)
		shown.append(_put(batches, BOX, GLOW, mark, Vector3(half * 0.12,0.04,half * 1.15),world.Journey.SIGNATURE[fate],turn))
	if piece.theme == RUINS:
		shown.append(_put(batches, BOX, GLOW, top + Vector3.UP * 0.025, Vector3(0.1,0.04,half*1.7),edge,turn+0.75))
	if piece.has("anchor"):
		_anchor(root, batches, piece.anchor, look.edges[0])
	if piece.get("prize", false):
		# A totem seen from a long way off.
		var foot := top + Vector3(half * 0.65, 0, 0).rotated(Vector3.UP, turn)
		_put(batches, BOX, LIT, foot + Vector3(0, 5, 0), Vector3(0.7, 10, 0.7), look.body)
		for i in 4:
			_put(batches, BOX, GLOW, foot + Vector3(0, 4.0 + i * 2.2, 0), Vector3(2.8 - i * 0.5, 0.3, 2.8 - i * 0.5), look.edges[i % look.edges.size()], i * 0.5)
		_put(batches, CONE, GLOW, foot + Vector3(0, 14, 0), Vector3(1.6, 3.0, 1.6), look.edges[0])
		if piece.get("pad", false):
			world.pad(body, Vector3(0, 0.4, 0), 1)
	if piece.get("prize", false) or piece.get("first", false):
		world.number(body, 0.4, edge)
	# Region dressing and monkeys only where the path is in its own region.
	var region := Biomes.at(body.position, world.home)
	if long == 0.0 and half >= 2.5 and region != Biomes.PLAIN and Biomes.theme_of(region) == piece.theme:
		body.set_meta("deck", Vector3(0.4, half * 0.7, half * 0.7))
	return [body, shown]

# A knot hung over a long gap, for the grapple.
func _anchor(root: Node3D, batches: Dictionary, at: Vector3, colour: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collision := CollisionShape3D.new()
	collision.shape = world._shared(["path_knot"], func():
		var made := SphereShape3D.new()
		made.radius = 1.6
		return made)
	body.add_child(collision)
	root.add_child(body)
	_put(batches, BOX, GLOW, at, Vector3.ONE * 1.8, colour, 0.78, 0.6)
	_put(batches, BOX, GLOW, at, Vector3.ONE * 1.8, colour * 0.7)
	_put(batches, BOX, LIT, at + Vector3(0, 5, 0), Vector3(0.2, 8, 0.2), colour * 0.4)

# Rewards at the ends of routes spread through the open sky.
func pickups() -> Array:
	var home_cell := Vector3i((world.home / CELL).floor())
	ends.clear()
	routes.clear()
	# Sample every other cell out to roughly 440 m, rather than stacking every
	# route reward inside the small starting neighbourhood.
	for x in range(-5, 6, 2):
		for y in range(-1, 2):
			for z in range(-5, 6, 2):
				_route(home_cell + Vector3i(x, y, z))
	var found: Array = []
	var kinds := ["health", "ammo", "shotgun", "health", "launcher", "ammo", "sniper", "flak", "laser"]
	var candidates: Array[Vector3] = []
	for at in ends:
		candidates.append(at)
	var chosen: Array[Vector3] = []
	while not candidates.is_empty() and chosen.size() < 14:
		var best := 0
		var best_distance := -1.0
		for i in candidates.size():
			var candidate_at: Vector3 = candidates[i]
			var nearest: float = candidate_at.distance_to(world.home) if chosen.is_empty() else INF
			for other in chosen:
				nearest = minf(nearest, candidate_at.distance_to(other))
			if nearest > best_distance:
				best = i
				best_distance = nearest
		var chosen_at: Vector3 = candidates[best]
		candidates.remove_at(best)
		chosen.append(chosen_at)
		found.append({"pos": chosen_at + Vector3(0, 0.7, 0), "kind": kinds[found.size() % kinds.size()]})
	return found

# ---------------------------------------------------------------- underfoot

func reset() -> void:
	theme = -1
	lingering = 0.0
	sliding = false
	falling = 0.0
	for entry in broken:
		_restore(entry)
	broken.clear()

# The path platform you are standing on, or null.
func _under(player: CharacterBody3D) -> Object:
	var from := player.global_position + Vector3.UP * 0.4
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.2)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() or not hit.collider.has_meta("path") else hit.collider

# Runs after the game has moved the player, so what it changes holds for the next step.
func _physics_process(delta: float) -> void:
	if not world or not is_instance_valid(game.player) or game.game_state != "playing":
		return
	var player: CharacterBody3D = game.player
	clock += delta
	_mend(delta)
	if not player.is_on_floor():
		sliding = false
		falling = minf(player.velocity.y, 0.0)
		return
	var body := _under(player)
	var here: int = -1 if body == null else body.get_meta("path")
	if here >= 0:
		theme = here
		lingering = 2.5
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	var slick: bool = here == FROST or ((body == null or not body.has_meta("snow_grip")) and world.biome in [world.Biomes.RAIN, world.Biomes.SNOW] and world.layer_at(player.position) == null and not world.on_moon)
	if slick:
		# Most of last step's speed survives the friction.
		if sliding:
			flat = slide.lerp(flat, minf(1.0, delta * 1.8))
			player.velocity.x = flat.x
			player.velocity.z = flat.z
		slide = flat
	sliding = slick
	if here == PSYCHE:
		player.move_and_collide(Vector3(cos(clock * 1.1), 0, sin(clock * 1.1)) * 2.8 * delta)
	if here == FLESH and falling < -5.0:
		player.velocity.y = clampf(-falling * 0.85, 9.0, 15.0)
	if here == RUINS and not body.has_meta("firm") and not broken.any(func(e): return is_same(e.body, body)):
		broken.append({"body": body, "time": 0.0, "gone": false})
	falling = 0.0

func _mend(delta: float) -> void:
	for i in range(broken.size() - 1, -1, -1):
		var entry: Dictionary = broken[i]
		if not is_instance_valid(entry.body):
			broken.remove_at(i)
			continue
		entry.time += delta
		if not entry.gone:
			var shake: Vector3 = Vector3(sin(entry.time * 53.0), 0, cos(entry.time * 47.0)) * 0.09 * entry.time
			_show(entry.body, shake, true)
			if entry.time >= GAVE_AFTER:
				entry.gone = true
				entry.body.get_child(0).disabled = true
				_show(entry.body, Vector3.ZERO, false)
		elif entry.time >= BACK_AFTER:
			_restore(entry)
			broken.remove_at(i)

func _show(body: Object, offset: Vector3, there: bool) -> void:
	if body.has_meta("whole"):
		body.visible = there
		for child in body.get_children():
			if child is MeshInstance3D:
				if not child.has_meta("rest"):
					child.set_meta("rest",child.position)
				child.position = child.get_meta("rest")+offset
	for ref in body.get_meta("shown", []):
		var place: Transform3D = ref[2]
		if not there:
			place.basis = Basis.from_scale(Vector3.ONE * 0.001)
		place.origin += offset
		ref[0].set_instance_transform(ref[1], place)

func _restore(entry: Dictionary) -> void:
	if is_instance_valid(entry.body):
		entry.body.get_child(0).disabled = false
		_show(entry.body, Vector3.ZERO, true)

# The haze of the path biome you are on closes in a little, without a word said.
func update(delta: float, _player_at: Vector3) -> void:
	_far_view(_player_at)
	if lingering <= 0.0 or world.on_moon:
		return
	lingering -= delta
	var air: Environment = game.world_environment.environment
	air.fog_light_color = air.fog_light_color.lerp(THEMES[theme].fog, minf(1.0, delta * 2.4))

static func warm(sample: Node3D, near: Vector3) -> void:
	_prepare()
	var item := [[Transform3D(Basis.from_scale(Vector3.ONE * 0.25), near), Color(0.5, 0.2, 0.6)]]
	for finish in 3:
		for shape in 3:
			_batch(sample, shape, finish, item)
