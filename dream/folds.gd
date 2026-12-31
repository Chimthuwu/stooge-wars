extends Node3D
# Where the open world folds: four places out past the cities that are put together by portals which are
# simply part of them, and by what a biome does. All of it is out in the open sky; you can always step off,
# and each can be walked back out of the way you came in.
#   THE BOX     an empty iron crate beside the way up. Each of its four sides has another world in it, bigger
#               than the box: a garden that is always snow, jungle, neon or slaughter, whatever the rest of the
#               world is. Going in brings its weather with you. The way on is at the top of its stones.
#   THE STAIR   four flights round a square, each going up, and they meet. Every time round the world has turned
#               into another. Climbing gets you nowhere; what is behind you has changed, though.
#   THE DESK    through a door the size of a keyhole, on to somebody's bedside table, where you are as tall
#               as a pill. The clock tells the right time.
#   THE SKIPS   pools hung in a line across the sky. Fall in one and the next ring throws you at the next
#               pool, a biome further on each time, among the cars that have been doing it for ever.
# Places are fixed (PLACES), measured clear of routes, railway, rails and fall shafts: tools/dream_folds_check.gd.

const Gates := preload("res://dream/gates.gd")
const Autos := preload("res://sky/autos.gd")
const Lotus := preload("res://dream/lotus.gd")

# How far round (degrees), how far out, how high.
const PLACES := {
	"gardens": [Vector3(20, 330, 170), Vector3(90, 330, 170), Vector3(230, 330, 170), Vector3(290, 330, 170)],
	"stair": Vector3(130, 330, 262),
	"desk": Vector3(60, 335, 350),
	"skips": [Vector3(80, 395, 438), Vector3(94, 415, 446), Vector3(107, 390, 460), Vector3(121, 412, 470), Vector3(135, 392, 488)],
}
const GARDEN := [5, 1, 2, 8]                     # the box's sides: snow, jungle, rave, horror
const GROUND := {5: ["coast_sand_01", "dfe8f2"], 1: ["forest_leaves_02", "7c8a4c"], 2: ["metal_plate", "4a3f66"], 8: ["burned_ground_01", "7a4038"]}
const LAPS := [0, 6, 4, 7, 8, 3, 5, 2]           # what the world is on each time round the stair
const SAYS := ["UP", "UP AGAIN", "YOU HAVE BEEN HERE", "STILL UP", "TURN ROUND", "TURN ROUND", "IT IS BEHIND YOU", "ONE MORE THEN"]
const SKIP := [6, 2, 4, 5, 0]                    # what each pool turns the world into
const LONG := 15.0                               # the stair: middle of one landing to the next
const RISE := 3.0
const WIDE := 4.4

var world
var game
var gates
var parts
var steady: Node3D                 # what keeps its own look whatever the world turns into
var porches: Array = []            # {at, out, name}
var gardens: Array = []            # {at, kind, gate, top}
var stair := {}                    # {frame, up, down, laps, sign, out}
var desk := {}
var pools: Array = []              # {at, gate, mouth, aim, cars}
var flying := -1
var flown := 0.0

static func spot(p: Vector3) -> Vector3: return Vector3(sin(deg_to_rad(p.x)) * p.y, p.z, cos(deg_to_rad(p.x)) * p.y)

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	gates = world.gates
	parts = world.parts
	steady = Node3D.new()
	steady.set_meta("whole", true)
	_box()
	_stair()
	_desk()
	_skips()
	world.ruins.places = world.ruins.places.filter(func(r): return r.kind != "porch")      # they were in it to be kept clear of
	world.wear(self)
	add_child(steady)
	world.thin(self)

# ---------------------------------------------------------------- small helps

func _node(frame: Transform3D, parent: Node3D = self) -> Node3D:
	var node := Node3D.new()
	node.set_meta("whole", true)
	node.transform = frame
	parent.add_child(node)
	return node

func _drum(node: Node3D, at: Vector3, r: float, thick: float, skin: Material, hard := true) -> void: world.weave._drum(node, at, r, thick, skin, hard)

func _tube(node: Node3D, a: Vector3, b: Vector3, r: float, skin: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 14
	mesh.rings = 1
	var made: MeshInstance3D = parts._mesh(node, (a + b) * 0.5, mesh, skin)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	made.basis = Basis(x, y, x.cross(y))
	return made

func _torus(node: Node3D, at: Vector3, r: float, thick: float, skin: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = r - thick
	mesh.outer_radius = r + thick
	mesh.rings = 56
	mesh.ring_segments = 12
	var made: MeshInstance3D = parts._mesh(node, at, mesh, skin)
	made.rotation = turn
	return made

# As solid as it looks.
func _hard(of: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	faces.set_faces(of.mesh.get_faces())
	shape.shape = faces
	body.add_child(shape)
	of.add_child(body)

func _lathe(profile: Array, sides := 48) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size() - 1:
		tool.set_smooth_group(j if profile[j + 1].distance_to(profile[j]) > 1.5 else 0)
		for k in sides:
			var p: Array = []
			for q in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j + 1]]:
				var a: float = TAU * q[0] / sides
				p.append(Vector3(sin(a) * profile[q[1]].x, profile[q[1]].y, cos(a) * profile[q[1]].x))
			for q in [0, 2, 1, 0, 3, 2]: tool.add_vertex(p[q])
	tool.generate_normals()
	return tool.commit()

func _lamp(node: Node3D, at: Vector3, tint: Color, reach := 24.0, power := 2.4) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.omni_range = reach
	lamp.omni_attenuation = 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	lamp.distance_fade_length = 30.0
	lamp.position = at
	node.add_child(lamp)

func _signature(kind: int) -> Color: return world.Journey.SIGNATURE[kind] if kind > 0 else Color(1.0, 0.86, 0.6)

# An end with nothing to see on it.
func _end(frame: Transform3D, half: Vector2) -> Gates.Gate:
	var end := Gates.Gate.new()
	end.frame = frame
	end.half = half
	return end

# A floor of your own beside a resting step near this height, two stones off it.
func _porch(height: float, name_: String) -> Dictionary:
	var found: Dictionary = world.ruins._free(height, 9.0)
	if found.is_empty(): return {}
	world.ruins.places.append({"kind": "porch", "at": found.at, "half": 9.0, "step": found.step, "spots": [], "woken": 0.0})
	var out: Vector3 = found.out
	var frame := Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), found.at)     # +z towards the step you came from
	var node := _node(frame)
	var stone: Material = parts._stone(Color(0.62, 0.58, 0.52), "old_stone_wall", 0.22, 0.25)
	var paved: Material = parts._stone(Color(0.66, 0.62, 0.56), "herringbone_pavement", 0.25, 0.35)
	_drum(node, Vector3.ZERO, 7.0, 0.9, paved)
	_drum(node, Vector3(0, -0.9, 0), 6.2, 0.8, stone, false)
	_torus(node, Vector3(0, 0.0, 0), 6.9, 0.16, parts._iron()).scale.y = 0.6
	world._root(node, {"id": 760 + porches.size(), "piece": "ruin", "band": "low", "half": 4.6, "at": found.at})
	var from: Vector3 = found.step.at + out * float(found.step.half)
	var to: Vector3 = found.at - out * 7.0
	for t in [0.28, 0.72]: parts._block(self, from.lerp(to, t) - Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 3.0), stone, Vector3(0, atan2(out.x, out.z) + (t - 0.5) * 0.5, 0))
	var made := {"at": found.at, "out": out, "frame": frame, "node": node, "step": found.step, "name": name_}
	porches.append(made)
	return made

# High over the roofs of a city, flying in.
func _over(city: Dictionary, k: float) -> Array:
	var a := k * TAU / int(city.fold)
	var from: Vector3 = parts._in_city(city, a, 128.0, 30.0)
	return [Gates.facing(from, parts._in_city(city, a, 0.0, 6.0) - from), (parts._in_city(city, a, 0.0, 30.0) - from).normalized() * 24.0 + Vector3.UP * 9.0]

# ---------------------------------------------------------------- the box

func _box() -> void:
	var porch := _porch(150.0, "box")
	if porch.is_empty(): return
	var node: Node3D = porch.node
	var iron: Material = parts._rust()
	var plate: Material = parts._stone(Color(0.5, 0.46, 0.42), "metal_grate_rusty", 0.5, 0.4)
	var w := 2.35
	var tall := 4.5
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]: parts._block(node, Vector3(x * w, tall * 0.5, z * w), Vector3(0.42, tall, 0.42), iron)
		parts._block(node, Vector3(x * w, tall - 0.2, 0), Vector3(0.42, 0.4, w * 2.0), iron)
		parts._block(node, Vector3(0, tall - 0.2, x * w), Vector3(w * 2.0, 0.4, 0.42), iron)
		for z in [-1.0, 1.0]:       # corner plates, bolted
			parts._mesh(node, Vector3(x * (w + 0.02), tall - 0.45, z * (w + 0.02)), world.box_mesh(Vector3(0.62, 0.9, 0.62)), parts._iron())
			parts._mesh(node, Vector3(x * (w + 0.02), 0.32, z * (w + 0.02)), world.box_mesh(Vector3(0.62, 0.64, 0.62)), parts._iron())
	parts._block(node, Vector3(0, tall + 0.05, 0), Vector3(w * 2.0 + 0.5, 0.18, w * 2.0 + 0.5), plate)
	parts._words(node, "THIS SIDE UP", Vector3(0, tall - 0.21, w + 0.23), 0.3, Color(0.9, 0.86, 0.74))
	var cities: Array = world.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	for k in 4:
		var kind: int = GARDEN[k]
		var way := Basis(Vector3.UP, PI * 0.5 * k)
		var face: Gates.Gate = gates.gate(porch.frame * Gates.facing(way * Vector3(0, 2.08, w), way * Vector3.BACK), Vector2(2.05, 1.95), Gates.RECT)
		var made := _garden(spot(PLACES.gardens[k]), kind, k)
		Gates.join(face, made.gate)
		face.through = func(_g): world.enter(kind)
		made.gate.through = func(_g): world.enter(0)
		var fly := _over(cities[1], 0.5 + k)
		made.top.to = _end(fly[0], made.top.half)
		made.top.through = func(_g): game.player.velocity = fly[1]
		gardens.append(made)

# The stones up out of a garden: where, and never the same way round twice.
const WAY := [Vector2(6.5, 6), Vector2(-0.5, 8.5), Vector2(-7, 5.5), Vector2(-9, -1.5), Vector2(-3, -5), Vector2(3.5, -8), Vector2(8.5, -3), Vector2(2.5, 1.5), Vector2(-3.5, 2.5)]
const HOW := {5: ["crumble", "", "crumble", "", "crumble", "crumble", "", "crumble", ""], 1: ["", "mover", "", "", "mover", "", "mover", "", ""],
	2: ["", "phase", "", "phase", "phase", "", "phase", "phase", ""], 8: ["", "spin", "crumble", "", "spin", "", "crumble", "spin", ""]}

func _garden(at: Vector3, kind: int, index: int) -> Dictionary:
	# It faces the middle of the world.
	var frame := Transform3D(Basis(Vector3.UP, atan2(at.x, at.z)), at)
	var node := _node(frame, steady)
	var own: Material = world.coat_of(kind)
	var soil: Material = parts._stone(Color(GROUND[kind][1]), GROUND[kind][0], 0.16, 0.2)
	_drum(node, Vector3.ZERO, 16.0, 1.6, soil)
	var tint := _signature(kind)
	for i in 34:
		# A broken edge, not a coin's.
		var a := TAU * i / 34.0
		var s := 1.3 + 1.5 * absf(sin(i * 12.9 + index))
		var rock: MeshInstance3D = parts._mesh(node, Vector3(sin(a) * 15.9, -0.55, cos(a) * 15.9), world.box_mesh(Vector3(2.6, s, 2.2)), parts._stone(Color(0.5, 0.48, 0.46), "rock_face", 0.2, 0.2))
		rock.rotation = Vector3(sin(i * 3.1) * 0.3, a + sin(i * 7.7) * 0.5, cos(i * 5.3) * 0.25)
	world._root(node, {"id": 780 + index, "piece": "ruin", "band": "wild", "half": 11.2, "at": at})
	for i in 3: _plant(node, kind, "giant", i % 2, Vector3(sin(i * 2.2 + 2.0) * 13.4, 0, cos(i * 2.2 + 2.0) * 13.4), i * 1.9, 0.62 + 0.1 * i)
	for i in 11:
		var a := 0.6 + (TAU - 1.2) * i / 10.0
		_plant(node, kind, "verge", i % 2, Vector3(sin(a) * (13.6 + sin(i * 4.0)), 0, cos(a) * (13.6 + sin(i * 4.0))), a + PI, 0.9 + 0.3 * sin(i * 2.7))
	for i in 12:
		var a := i * 2.4
		var r := 3.0 + 9.0 * sqrt(float(i) / 12.0)
		_plant(node, kind, "ground", i % 2, Vector3(sin(a) * r, 0.01, cos(a) * r), a * 3.0, 1.1)
	for i in 5: _plant(node, kind, "under", i % 2, Vector3(sin(i * 1.26) * 13.0, -1.6, cos(i * 1.26) * 13.0), i * 1.0, 1.5)
	_lamp(node, Vector3(0, 9, 0), tint.lerp(Color.WHITE, 0.45), 30.0, 2.2)
	# The way back is the arch you came by.
	var door: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, 2.1, 12.6), Vector3.FORWARD), Vector2(2.05, 1.95), Gates.RECT)
	var side := 1.0 if index % 2 else -1.0
	for i in WAY.size():
		var p := Vector3(WAY[i].x * side, 2.0 + i * 2.15, WAY[i].y)
		var how: String = HOW[kind][i]
		var half := 1.75 if how == "" else 2.1
		if how == "":
			var body: StaticBody3D = parts._block(node, p - Vector3(0, 0.5, 0), Vector3(half * 2.0, 1.0, half * 2.0), soil, Vector3(0, i * 0.7, 0))
			for part in [[-0.95, 0.78], [-1.6, 0.45]]: parts._mesh(body, Vector3(0, part[0] + 0.2, 0), world.box_mesh(Vector3(half * 2.0 * part[1], 0.7, half * 2.0 * part[1])), soil)
			_plant(node, kind, "deck", i % 2, p + Vector3(half * 0.7 * side, 0, half * 0.6), i * 1.3, 0.6)
		else:
			var dir := Vector3(sin(i * 1.7), 0, cos(i * 1.7))
			world._moving({"at": frame * p, "half": half, "kind": how, "dir": frame.basis * dir, "phase": fposmod(i * 0.37, 1.0)}, i * 0.7, true, {"deck": Color(GROUND[kind][1]).darkened(0.35), "rim": tint})
			for mesh: MeshInstance3D in world.movers[-1].look.find_children("*", "MeshInstance3D", true, false):
				if mesh.position == Vector3.ZERO: mesh.material_override = soil
	# The top: a slab with a round hole in the air on it.
	var high := 2.0 + WAY.size() * 2.15
	var last := Vector3(2.0 * side, high, -2.5)
	_drum(node, last, 3.4, 0.8, soil)
	_torus(node, last + Vector3(0, -0.05, 0), 3.35, 0.14, parts._iron())
	_lamp(node, last + Vector3(0, 3, 1), tint, 14.0, 2.0)
	var toward := Vector3(WAY[-1].x * side, 0, WAY[-1].y) - Vector3(last.x, 0, last.z)
	toward = toward.normalized()
	var top: Gates.Gate = gates.gate(frame * Gates.facing(last - toward * 1.9 + Vector3(0, 2.3, 0), toward), Vector2(2.1, 2.1), [Gates.HEX, Gates.FLOWER, Gates.STAR, Gates.EYE][index])
	# Its own weather lies over everything here for good.
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override is BaseMaterial3D and mesh.material_override.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED: mesh.material_overlay = own
	return {"at": at, "frame": frame, "kind": kind, "gate": door, "top": top, "high": high, "side": side}

# Something a biome grows (dream/bloom.gd), grown already and never gone.
func _plant(node: Node3D, kind: int, sort: String, which: int, at: Vector3, turn: float, size: float) -> void:
	var mesh: ArrayMesh = world.bloom._mesh(kind, sort, which)
	if mesh == null: return
	var look: ShaderMaterial = world._shared(["bloom for good", kind], func():
		var made: ShaderMaterial = world.bloom._look(kind).duplicate()
		for pair in [["origin", Vector3.ZERO], ["kind", kind], ["was", kind], ["reach", 1000000.0]]: made.set_shader_parameter(pair[0], pair[1])
		return made)
	var made: MeshInstance3D = parts._mesh(node, at, mesh, look)
	made.basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size)

# ---------------------------------------------------------------- the stair

func _corner(k: int) -> Vector3: return [Vector3(0, 0, 0), Vector3(LONG, 0, 0), Vector3(LONG, 0, LONG), Vector3(0, 0, LONG)][k % 4]

func _stair() -> void:
	var at := spot(PLACES.stair)
	var frame := Transform3D(Basis(Vector3.UP, atan2(at.x, at.z) + PI * 0.25), at)
	var node := _node(frame)
	var treads := {true: [], false: []}
	var pale: Material = parts._stone(Color(0.70, 0.66, 0.60), "marble_tiles", 0.3, 0.5)
	var wall: Material = parts._stone(Color(0.62, 0.57, 0.5), "old_stone_wall", 0.2, 0.2)
	var brass: Material = parts._iron()
	var lap := RISE * 4.0
	for k in 4:
		var from := _corner(k) + Vector3(0, RISE * k, 0)
		var to := _corner(k + 1) + Vector3(0, RISE * (k + 1), 0)
		var way := (_corner(k + 1) - _corner(k)).normalized()
		var side := way.cross(Vector3.UP)          # away from the middle
		parts._block(node, from - Vector3(0, 0.45, 0), Vector3(WIDE, 0.9, WIDE), pale)
		parts._mesh(node, from - Vector3(0, 1.2, 0), world.box_mesh(Vector3(WIDE * 0.8, 0.7, WIDE * 0.8)), wall)
		parts._mesh(node, from - Vector3(0, 1.8, 0), world.box_mesh(Vector3(WIDE * 0.5, 0.7, WIDE * 0.5)), wall)
		# Steps to look at, a slope to walk on.
		var a := from + way * WIDE * 0.5
		var b := to - way * WIDE * 0.5
		var run := (LONG - WIDE)
		var many := 15
		for i in many:
			var p := a + way * run * (i + 0.5) / many + Vector3(0, RISE * (i + 1.0) / many - 0.5, 0)
			treads[absf(way.x) > 0.5].append(Transform3D(Basis(), p))
		var slope := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var along := b - a
		box.size = Vector3(WIDE - 0.3, 0.6, along.length() + 0.1)
		shape.shape = box
		slope.add_child(shape)
		var z := along.normalized()
		slope.basis = Basis(Vector3.UP.cross(z).normalized(), z.cross(Vector3.UP.cross(z).normalized()), z)
		slope.position = (a + b) * 0.5 - slope.basis.y * 0.24
		node.add_child(slope)
		# A rail on the side you would fall off, none on the side you might want to.
		for i in 6:
			var post: Vector3 = a.lerp(b, i / 5.0) + side * (WIDE * 0.5 - 0.35)
			parts._mesh(node, post + Vector3(0, 0.5, 0), world.box_mesh(Vector3(0.12, 1.0, 0.12)), brass)
		_tube(node, a + side * (WIDE * 0.5 - 0.35) + Vector3(0, 1.02, 0), b + side * (WIDE * 0.5 - 0.35) + Vector3(0, 1.02, 0), 0.07, brass)
		# The outer corner goes the whole way down and up.
		var far := (_corner(k) - Vector3(LONG, 0, LONG) * 0.5).normalized() * 4.4
		var post_at := _corner(k) + Vector3(far.x, 0, far.z)
		var shaft: StaticBody3D = parts._block(node, post_at + Vector3(0, 6.5, 0), Vector3(1.3, 58.0, 1.3), wall)
		shaft.position.y = 16.0
		for y in [-29.0, -14.5, 0.0, 14.5, 29.0]: parts._mesh(shaft, Vector3(0, y, 0), world.box_mesh(Vector3(1.8, 0.5, 1.8)), brass)
	for x: bool in treads:
		var lots := MultiMesh.new()
		lots.transform_format = MultiMesh.TRANSFORM_3D
		lots.mesh = world.box_mesh(Vector3((LONG - WIDE) / 15.0 + 0.03, 1.0, WIDE - 0.3) if x else Vector3(WIDE - 0.3, 1.0, (LONG - WIDE) / 15.0 + 0.03))
		lots.instance_count = treads[x].size()
		for i in treads[x].size(): lots.set_instance_transform(i, treads[x][i])
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = lots
		shown.material_override = pale
		shown.visibility_range_end = 420.0
		node.add_child(shown)
		world.skin.nodes.append(shown)
	# The same stair again, hung from itself above and below: somebody else's up.
	var middle := Vector3(LONG, 0, LONG) * 0.5
	var again := node.get_children()
	for copy in [Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -7.0, LONG)), Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 39.0, LONG))]:
		var other := _node(copy, node)
		for part in again:
			if part is StaticBody3D and absf(part.position.y - 16.0) < 0.1 and Vector2(part.position.x - middle.x, part.position.z - middle.z).length() > 13.0: continue
			var twin: Node = part.duplicate()
			other.add_child(twin)
			if twin is MultiMeshInstance3D: world.skin.nodes.append(twin)
	# Where the last flight comes in is where the first goes out: twelve metres up is no metres up.
	var up: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, lap + 2.6, WIDE * 0.5), Vector3.BACK), Vector2(1.95, 2.6), Gates.RECT, Color.WHITE, Color.WHITE, 0.0)
	var down: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, 2.6, WIDE * 0.5), Vector3.FORWARD), Vector2(1.95, 2.6), Gates.RECT, Color.WHITE, Color.WHITE, 0.0)
	Gates.join(up, down)
	for y in [0.0, lap]:
		for x in [-1.0, 1.0]: parts._block(node, Vector3(x * 2.32, y + 2.7, WIDE * 0.5), Vector3(0.74, 5.4, 0.7), wall)
		parts._block(node, Vector3(0, y + 5.75, WIDE * 0.5), Vector3(5.9, 1.1, 0.9), wall)
	var says: Label3D = parts._words(node, SAYS[0], Vector3(0, lap + 5.72, WIDE * 0.5 + 0.47), 0.55, Color(0.98, 0.88, 0.62))
	# In the well, whatever the world is just now, growing.
	_drum(node, Vector3(LONG * 0.5, -3.0, LONG * 0.5), 5.0, 1.0, wall)
	_torus(node, Vector3(LONG * 0.5, -3.0, LONG * 0.5), 4.9, 0.2, brass)
	world.bloom._site("giant", frame * Vector3(LONG * 0.5, -3.0, LONG * 0.5), 0.7, 0.8)
	for k in 4:
		var c := _corner(k)
		var in_ := (Vector3(LONG, 0, LONG) * 0.5 - c).normalized()
		world.bloom._site("deck", frame * (c + Vector3(0, RISE * k, 0) - in_ * 2.3), k * 1.5, 0.8)
		world.bloom._site("under", frame * (c + Vector3(0, RISE * k - 2.1, 0)), k * 2.0, 1.3)
	_lamp(node, Vector3(LONG * 0.5, 6, LONG * 0.5), Color(1.0, 0.86, 0.66), 26.0, 2.6)
	stair = {"frame": frame, "up": up, "down": down, "laps": 0, "sign": says, "gone": 0}
	up.through = func(_g): _lap(1)
	down.through = func(_g): _lap(-1)
	# On to the second landing by an arch, and off by the same one.
	var door: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(LONG + WIDE * 0.5 - 0.1, RISE + 2.25, 0), Vector3.LEFT), Vector2(1.5, 2.2), Gates.ARCH)
	var porch := _porch(250.0, "stair")
	if porch.is_empty(): return
	var way_in: Gates.Gate = gates.gate(porch.frame * Gates.facing(Vector3(0, 2.25, -4.4), Vector3.BACK), Vector2(1.5, 2.2), Gates.ARCH)
	Gates.join(door, way_in)
	way_in.through = func(_g): _begin()
	parts._words(porch.node, "ONE FLOOR UP", Vector3(0, 5.1, -4.4), 0.45, Color(0.98, 0.88, 0.62))

func _begin() -> void:
	stair.laps = 0
	stair.gone = 0
	stair.sign.text = SAYS[0]
	stair.down.to = stair.up
	stair.up.to = stair.down

# Round once. After two, going back the way you came is not the way you came.
func _lap(way: int) -> void:
	if (way < 0 and stair.down.to != stair.up) or (way > 0 and stair.up.to != stair.down):
		_begin()
		return
	stair.laps += way
	stair.gone += 1
	var n: int = posmod(stair.laps, LAPS.size())
	stair.sign.text = SAYS[n]
	world.enter(LAPS[n])
	if stair.gone >= 2 and parts.outs.size() > 1:
		var on := _end(parts.outs[1], stair.down.half)
		if way > 0: stair.down.to = on
		if stair.gone >= LAPS.size(): stair.up.to = on       # and patience is a way too

# ---------------------------------------------------------------- the desk

func _desk() -> void:
	var at := spot(PLACES.desk)
	var frame := Transform3D(Basis(Vector3.UP, atan2(at.x, at.z) + 0.35), at)
	var node := _node(frame)
	var wood: Material = parts._stone(Color(0.52, 0.36, 0.24), "weathered_planks", 0.045, 0.45)
	var dark: Material = parts._stone(Color(0.40, 0.27, 0.18), "weathered_planks", 0.06, 0.4)
	var brass: Material = parts._stone(Color(1.0, 0.76, 0.38), "concrete_floor_worn_001", 0.08, 0.75, 0.15)
	parts._block(node, Vector3(0, -1.2, 0), Vector3(76, 2.4, 46), wood)
	parts._mesh(node, Vector3(0, -2.7, 0), world.box_mesh(Vector3(73, 0.8, 43)), dark)
	parts._block(node, Vector3(0, -9.0, 0), Vector3(69, 12, 39), dark)
	parts._mesh(node, Vector3(0, -9.0, 19.7), world.box_mesh(Vector3(60, 9.4, 0.8)), wood)
	_ball(node, Vector3(0, -9.0, 21.8), 1.7, brass)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var leg := CylinderMesh.new()
			leg.top_radius = 2.6
			leg.bottom_radius = 1.4
			leg.height = 44.0
			leg.radial_segments = 20
			parts._mesh(node, Vector3(x * 31.5, -36, z * 16.5), leg, dark)
			_ball(node, Vector3(x * 31.5, -58, z * 16.5), 2.1, brass)
	# The photograph you come out of.
	var half := Vector2(3.0, 3.9)
	var photo := Transform3D(Basis(Vector3.UP, 0.95), Vector3(-30, 0, 12))
	var stand := _node(photo, node)
	for s in [-1.0, 1.0]:
		parts._block(stand, Vector3(s * 3.6, 4.5, 0), Vector3(1.1, 9.0, 0.7), brass)
		parts._block(stand, Vector3(0, 4.5 + s * 4.2, 0), Vector3(6.2, 0.55, 0.7), brass)
	_tube(stand, Vector3(0, 7.5, -0.4), Vector3(0, 0, -4.4), 0.3, dark)
	var door: Gates.Gate = gates.gate(frame * photo * Gates.facing(Vector3(0, 0.45 + half.y, 0.1), Vector3.BACK), half, Gates.RECT)
	# Books, none of them square on the one below.
	var y := 0.0
	var book := [[Vector3(24, 2.5, 17), Color(0.62, 0.17, 0.14), 0.0, Vector2(0, 0), "HOW TO WAKE UP"], [Vector3(20, 2.4, 14.5), Color(0.16, 0.36, 0.52), 0.13, Vector2(-1.4, -0.6), "FALLING, VOL. II"],
		[Vector3(17, 2.5, 13), Color(0.70, 0.50, 0.18), -0.16, Vector2(-0.6, -0.8), "THE MOON & YOU"], [Vector3(13.5, 2.3, 10.5), Color(0.20, 0.42, 0.26), 0.24, Vector2(0.2, -0.6), "TEETH: A HISTORY"]]
	for b in book:
		var size: Vector3 = b[0]
		var one := _node(Transform3D(Basis(Vector3.UP, b[2]), Vector3(-10 + b[3].x, y, -9 + b[3].y)), node)
		var cover: Material = parts._stone(b[1], "painted_plaster_wall", 0.10, 0.35)
		parts._block(one, Vector3(0, size.y * 0.5, 0), size, null)
		for s in [0.14, size.y - 0.14]: parts._mesh(one, Vector3(0, s, 0), world.box_mesh(Vector3(size.x, 0.28, size.z)), cover)
		parts._mesh(one, Vector3(0, size.y * 0.5, size.z * 0.5 - 0.15), world.box_mesh(Vector3(size.x, size.y, 0.3)), cover)
		parts._mesh(one, Vector3(0, size.y * 0.5, -0.3), world.box_mesh(Vector3(size.x - 0.9, size.y - 0.5, size.z - 0.9)), _paper())
		for q in 5: parts._mesh(one, Vector3(0, 0.45 + q * (size.y - 0.9) / 4.0, -0.3), world.box_mesh(Vector3(size.x - 0.86, 0.03, size.z - 0.86)), parts._plain(Color(0.52, 0.46, 0.36), 0.05))
		parts._words(one, b[4], Vector3(0, size.y * 0.5, size.z * 0.5 + 0.02), 1.15, Color(0.86, 0.72, 0.42))
		y += size.y
	# A pencil from the top one to the rim of the mug.
	var mug := Vector3(16, 0, -9)
	var rim := 9.2
	_pencil(node, Vector3(-9, y + 0.62, -9.5), Vector3(mug.x - 4.2, rim + 0.55, mug.z))
	_mug(node, mug, rim)
	# Pills, the bottle they came out of, the clock.
	var bottle := Vector3(26.5, 0, -13.5)
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(0.78, 0.36, 0.06, 0.62)
	amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber.roughness = 0.12
	_drum(node, bottle + Vector3(0, 9.4, 0), 2.9, 9.4, amber)
	_drum(node, bottle + Vector3(0, 11.8, 0), 3.3, 2.4, parts._plain(Color(0.86, 0.86, 0.83), 0.4))
	for i in 24:
		var a := i * 1.32
		parts._mesh(node, bottle + Vector3(sin(a) * 1.85, 11.7, cos(a) * 1.85) * Vector3(1.76, 1, 1.76) - Vector3(0, 1.1, 0), world.box_mesh(Vector3(0.12, 2.0, 0.12)), parts._plain(Color(0.7, 0.7, 0.68), 0.4))
	parts._mesh(node, bottle + Vector3(0, 5.2, 0), _lathe([Vector2(2.95, -2.4), Vector2(2.95, 2.4)]), _paper())
	parts._words(node, "ONE IS\nPLENTY", bottle + Vector3(-0.9, 5.2, 2.86), 1.1, Color(0.12, 0.12, 0.14), -0.3)
	for i in 9:
		var a := i * 2.4
		var p := Vector3(21 + sin(a) * (2.0 + i * 0.5), 0.55, -1 + cos(a) * (1.4 + i * 0.35))
		var pill := CapsuleMesh.new()
		pill.radius = 0.55
		pill.height = 2.1
		var one: MeshInstance3D = parts._mesh(node, p, pill, parts._plain([Color(0.86, 0.84, 0.80), Color(0.62, 0.10, 0.09), Color(0.88, 0.70, 0.18)][i % 3], 0.65))
		one.rotation = Vector3(PI * 0.5, i * 1.7, 0)
		_hard(one)
	_clock(node, frame, Vector3(29.5, 0, 3.5), brass)
	_bits(node, brass)
	_bedside(node, brass)
	var porch := _porch(335.0, "desk")
	desk = {"frame": frame, "door": door, "books": y, "mug": mug, "rim": rim, "bottle": bottle}
	if porch.is_empty(): return
	# The keyhole, in a door with nothing behind it.
	var hole: Gates.Gate = gates.gate(porch.frame * Gates.facing(Vector3(0, 1.62, -4.2), Vector3.BACK), Vector2(1.15, 1.5), Gates.KEY)
	hole.to = _end(door.frame, half)
	door.to = hole
	desk["hole"] = hole
	var panel: Material = parts._stone(Color(0.44, 0.30, 0.20), "weathered_planks", 0.3, 0.4)
	for s in [-1.0, 1.0]:
		parts._block(porch.node, Vector3(s * 2.05, 3.0, -4.3), Vector3(1.5, 6.0, 0.3), panel)
		parts._mesh(porch.node, Vector3(s * 2.95, 3.1, -4.3), world.box_mesh(Vector3(0.4, 6.4, 0.6)), parts._iron())
	parts._block(porch.node, Vector3(0, 4.75, -4.3), Vector3(2.6, 2.5, 0.3), panel)
	parts._mesh(porch.node, Vector3(0, 6.3, -4.3), world.box_mesh(Vector3(6.3, 0.5, 0.7)), parts._iron())
	_torus(porch.node, Vector3(0, 5.2, -4.02), 0.7, 0.09, parts._iron(), Vector3(PI * 0.5, 0, 0))

func _ball(node: Node3D, at: Vector3, r: float, skin: Material) -> MeshInstance3D: return parts._ball(node, at, r, skin)
func _paper() -> StandardMaterial3D: return parts._plain(Color(0.80, 0.74, 0.60), 0.05)

func _pencil(node: Node3D, a: Vector3, b: Vector3) -> void:
	var way := (b - a).normalized()
	var paint: Material = parts._stone(Color(0.86, 0.60, 0.12), "painted_plaster_wall", 0.2, 0.55)
	var hex := CylinderMesh.new()
	hex.top_radius = 0.72
	hex.bottom_radius = 0.72
	hex.height = a.distance_to(b)
	hex.radial_segments = 6
	hex.rings = 1
	var made: MeshInstance3D = parts._mesh(node, (a + b) * 0.5, hex, paint)
	var x := way.cross(Vector3.UP).normalized()
	made.basis = Basis(x, way, x.cross(way)) * Basis(Vector3.UP, PI / 6.0)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.25, 1.24, hex.height + 1.0)
	shape.shape = box
	body.add_child(shape)
	body.basis = Basis(x, x.cross(way) * -1.0 if x.cross(way).y < 0.0 else x.cross(way), way).orthonormalized()
	body.position = (a + b) * 0.5
	node.add_child(body)
	for part in [[0.72, 0.24, 2.2, Color(0.74, 0.56, 0.38), 1.1], [0.24, 0.02, 0.8, Color(0.10, 0.10, 0.11), 2.6]]:
		var tip := CylinderMesh.new()
		tip.bottom_radius = part[0]
		tip.top_radius = part[1]
		tip.height = part[2]
		parts._mesh(node, b + way * part[4], tip, parts._plain(part[3], 0.2)).basis = Basis(x, way, x.cross(way))
	_tube(node, a - way * 1.1, a, 0.76, parts._iron())
	_tube(node, a - way * 2.4, a - way * 1.1, 0.70, parts._plain(Color(0.72, 0.36, 0.34), 0.1))

func _mug(node: Node3D, at: Vector3, high: float) -> void:
	var glaze: Material = parts._stone(Color(0.80, 0.78, 0.72), "painted_plaster_wall", 0.08, 0.85)
	var cup: MeshInstance3D = parts._mesh(node, at, _lathe([Vector2(0.0, 0.02), Vector2(4.4, 0.02), Vector2(4.9, 0.5), Vector2(5.2, high - 0.3), Vector2(5.05, high), Vector2(4.35, high), Vector2(4.2, high - 0.3), Vector2(4.1, 1.0), Vector2(0.0, 0.8)]), glaze)
	_hard(cup)
	var handle := _torus(node, at + Vector3(0, high * 0.52, 5.6), 2.5, 0.52, glaze, Vector3(0, 0, PI * 0.5))
	handle.scale = Vector3(1, 1, 0.8)
	_hard(handle)
	var coffee: Material = parts._plain(Color(0.055, 0.028, 0.016), 0.92)
	_drum(node, at + Vector3(0, high - 1.3, 0), 4.2, 0.4, coffee)
	parts._words(node, "WORLD'S OKAYEST DREAMER", at + Vector3(-1.2, high * 0.5, 5.25), 0.62, Color(0.16, 0.20, 0.30), -0.25)
	# Still hot.
	var steam: ShaderMaterial = parts._code("fold steam", "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;\nfloat h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }\nfloat n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }\nvoid vertex() { VERTEX.x += sin(VERTEX.y * 0.6 + TIME) * 0.5 * UV.x; }\nvoid fragment() { vec2 p = vec2(UV.x * 3.0, UV.y * 4.0 + TIME * 0.5); float s = n(p + n(p * 2.0) * 1.5) * n(p * 0.7 + 4.0); ALBEDO = vec3(0.86, 0.88, 0.92); ALPHA = smoothstep(0.22, 0.7, s) * 0.42 * smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x) * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.85, UV.y); }\n")
	for k in 3:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(7, 13)
		sheet.subdivide_depth = 8
		parts._mesh(node, at + Vector3(0, high + 4.6, 0), sheet, steam).rotation.y = k * PI / 3.0

func _clock(node: Node3D, frame: Transform3D, at: Vector3, brass: Material) -> void:
	var face := Transform3D(Basis(Vector3.UP, -0.75), at)
	var one := _node(face, node)
	var r := 6.4
	var mid := 7.6
	var body := CylinderMesh.new()
	body.top_radius = r
	body.bottom_radius = r
	body.height = 5.0
	body.radial_segments = 56
	var shell: MeshInstance3D = parts._mesh(one, Vector3(0, mid, 0), body, parts._stone(Color(0.42, 0.62, 0.56), "painted_plaster_wall", 0.08, 0.7))
	shell.rotation.x = PI * 0.5
	_hard(shell)
	_torus(one, Vector3(0, mid, 2.5), r, 0.35, brass, Vector3(PI * 0.5, 0, 0))
	var dial := CylinderMesh.new()
	dial.top_radius = r - 0.4
	dial.bottom_radius = r - 0.4
	dial.height = 0.06
	parts._mesh(one, Vector3(0, mid, 2.52), dial, parts._plain(Color(0.86, 0.82, 0.70), 0.3)).rotation.x = PI * 0.5
	for n in 12:
		var a := TAU * (n + 1) / 12.0
		parts._words(one, str(n + 1), Vector3(sin(a) * 4.7, mid + cos(a) * 4.7, 2.58), 1.3, Color(0.10, 0.09, 0.08))
	var hands: Array = []
	for h in [[3.0, 0.34], [4.6, 0.22], [5.0, 0.07]]:
		var hand := _node(Transform3D(Basis(), Vector3(0, mid, 2.66 + hands.size() * 0.05)), one)
		parts._mesh(hand, Vector3(0, h[0] * 0.42, 0), world.box_mesh(Vector3(h[1], h[0], 0.05)), parts._plain(Color(0.09, 0.08, 0.08) if hands.size() < 2 else Color(0.62, 0.08, 0.05), 0.4))
		hands.append(hand)
	for s in [-1.0, 1.0]:
		_tube(one, Vector3(s * 3.4, 2.4, 0), Vector3(s * 5.0, 0, 0), 0.45, brass)
		_tube(one, Vector3(s * 3.6, mid + 5.0, 0), Vector3(s * 4.6, mid + 7.2, 0), 0.3, brass)
		var bell: MeshInstance3D = parts._mesh(one, Vector3(s * 4.8, mid + 7.4, 0), _lathe([Vector2(2.4, 0), Vector2(2.3, 0.8), Vector2(1.8, 1.6), Vector2(1.0, 2.1), Vector2(0.0, 2.25)], 32), brass)
		bell.rotation.z = -s * 0.42
		_hard(bell)
	# Level on top, between the bells, and the way on standing there.
	parts._block(one, Vector3(0, mid + r + 0.1, 0), Vector3(5.2, 0.5, 5.0), brass)
	var top := mid + r + 0.35
	var on: Gates.Gate = gates.gate(frame * face * Gates.facing(Vector3(0, top + 2.35, -1.5), Vector3.BACK), Vector2(2.2, 2.2), Gates.ROUND)
	if parts.outs.size() > 2: on.to = _end(parts.outs[2], Vector2(2.2, 2.2))
	desk_clock = {"hands": hands, "top": frame * face * Vector3(0, top, 1.0), "gate": on}
var desk_clock := {}

# What else somebody left there.
func _bits(node: Node3D, brass: Material) -> void:
	var wire: Material = parts._plain(Color(0.09, 0.08, 0.08), 0.7)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.85, 0.88, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var specs := _node(Transform3D(Basis(Vector3.UP, -0.5), Vector3(8, 0, 12)), node)
	for s in [-1.0, 1.0]:
		_hard(_torus(specs, Vector3(s * 4.0, 3.2, 0), 3.1, 0.24, wire, Vector3(PI * 0.5 - 0.12, 0, 0)))
		_drum(specs, Vector3(s * 4.0, 3.2, 0), 0.01, 0.01, glass, false)
		var lens := CylinderMesh.new()
		lens.top_radius = 2.95
		lens.bottom_radius = 2.95
		lens.height = 0.08
		parts._mesh(specs, Vector3(s * 4.0, 3.2, 0), lens, glass).rotation.x = PI * 0.5 - 0.12
		_tube(specs, Vector3(s * 7.1, 3.9, 0), Vector3(s * 6.8, 0.6, -13), 0.2, wire)
	_tube(specs, Vector3(-1.0, 3.7, 0), Vector3(1.0, 3.7, 0), 0.2, wire)
	# A note, a telephone, a ring, two coins.
	var note: MeshInstance3D = parts._mesh(node, Vector3(-14, 0.05, 11), world.box_mesh(Vector3(11, 0.08, 11)), parts._plain(Color(0.84, 0.74, 0.34), 0.05))
	note.rotation.y = 0.3
	var ink: Label3D = parts._words(node, "BACK IN\nFIVE MINUTES", Vector3(-14, 0.12, 11), 1.5, Color(0.10, 0.12, 0.34))
	ink.rotation = Vector3(-PI * 0.5, 0.3, 0)
	var phone := _node(Transform3D(Basis(Vector3.UP, -0.22), Vector3(-1, 0, 14.5)), node)
	parts._block(phone, Vector3(0, 0.4, 0), Vector3(6.6, 0.8, 13.0), parts._plain(Color(0.03, 0.03, 0.035), 0.85))
	parts._mesh(phone, Vector3(0, 0.82, 0), world.box_mesh(Vector3(6.1, 0.03, 12.2)), parts._glow(Color(0.05, 0.09, 0.15)))
	var call: Label3D = parts._words(phone, "MUM\n14 MISSED CALLS", Vector3(0, 0.86, -1.5), 0.62, Color(0.85, 0.92, 1.0))
	call.rotation = Vector3(-PI * 0.5, 0, 0)
	_lamp(phone, Vector3(0, 3, 0), Color(0.45, 0.65, 1.0), 12.0, 1.6)
	_hard(_torus(node, Vector3(-24, 0.3, -2), 1.7, 0.28, brass))
	for i in 3: _drum(node, Vector3(-27 + i * 1.6, 0.34 * (i + 1), -13 + i * 0.7), 2.3, 0.34, parts._stone([Color(0.62, 0.42, 0.26), Color(0.6, 0.6, 0.58), Color(0.62, 0.42, 0.26)][i], "metal_plate", 0.4, 0.6, 0.3))

# The lamp over all of it, and a moth.
func _bedside(node: Node3D, brass: Material) -> void:
	var at := Vector3(-31, 0, -15)
	_drum(node, at + Vector3(0, 1.4, 0), 5.4, 1.4, brass)
	_tube(node, at + Vector3(0, 1.2, 0), at + Vector3(0, 27, 0), 0.6, brass)
	for y in [4.0, 12.0, 20.0]: _ball(node, at + Vector3(0, y, 0), 1.3, brass)
	var linen: StandardMaterial3D = parts._once(["fold shade"], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.92, 0.76, 0.52)
		made.albedo_texture = load("res://art/surface/dirty_carpet_a.jpg")
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.12
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.emission_enabled = true
		made.emission = Color(1.0, 0.62, 0.28)
		made.emission_energy_multiplier = 0.42
		return made)
	parts._mesh(node, at, _lathe([Vector2(11.5, 24), Vector2(6.0, 38)]), linen)
	for y in [[24.0, 11.5], [38.0, 6.0]]: _torus(node, at + Vector3(0, y[0], 0), y[1], 0.22, brass)
	_ball(node, at + Vector3(0, 29, 0), 2.0, parts._glow(Color(1.0, 0.86, 0.58)))
	_lamp(node, at + Vector3(4, 21, 4), Color(1.0, 0.76, 0.46), 70.0, 4.2)

# ---------------------------------------------------------------- the skips

const DISC := 8.0
const RING := 2.6

func _skips() -> void:
	var stone: Material = parts._stone(Color(0.58, 0.56, 0.54), "old_stone_wall", 0.2, 0.25)
	var paved: Material = parts._stone(Color(0.62, 0.60, 0.58), "rectangular_paving", 0.25, 0.4)
	var brass: Material = parts._iron()
	var many: int = PLACES.skips.size()
	for i in many:
		var at := spot(PLACES.skips[i])
		var next := spot(PLACES.skips[mini(i + 1, many - 1)])
		var before := spot(PLACES.skips[maxi(i - 1, 0)])
		var way := (next - at) if i < many - 1 else (at - before)
		way = Vector3(way.x, 0, way.z).normalized()
		var frame := Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), at)       # +z on towards the next
		var node := _node(frame)
		_drum(node, Vector3.ZERO, DISC, 1.0, paved)
		_drum(node, Vector3(0, -1.0, 0), DISC * 0.8, 0.8, stone, false)
		world._root(node, {"id": 800 + i, "piece": "ruin", "band": "neon", "half": 5.4, "at": at})
		_torus(node, Vector3.ZERO, DISC - 0.1, 0.18, brass)
		var one := {"at": at, "frame": frame, "gate": null, "mouth": null, "cars": [], "aim": next}
		pools.append(one)
		if i == many - 1:
			# The last one is only ground, and a door.
			var arch: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, 2.75, 6.2), Vector3.FORWARD), Vector2(2.0, 2.6), Gates.EYE)
			if parts.outs.size() > 3: arch.to = _end(parts.outs[3], Vector2(2.0, 2.6))
			one["arch"] = arch
			_lamp(node, Vector3(0, 5, 0), Color(1.0, 0.8, 0.55), 20.0)
			break
		var tint := _signature(SKIP[i])
		_torus(node, Vector3(0, 0.05, 0), RING + 0.35, 0.3, brass).scale.y = 0.5
		var pool: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, 0.09, 0), Vector3.UP, Vector3.BACK), Vector2(RING, RING), Gates.ROUND)
		pool.wet = true
		# The well under it: what goes in at the top is not seen to come out of the bottom.
		_drum(node, Vector3(0, -1.7, 0), RING + 1.9, 4.4, stone, false)
		# The ring it comes out of, tipped back on two arms.
		var tip := Vector3(0, 1.15, 1.0).normalized()
		var high := Vector3(0, 8.4, 8.6)
		var mouth: Gates.Gate = gates.gate(frame * Gates.facing(high, tip), Vector2(RING, RING), Gates.ROUND)
		Gates.join(pool, mouth)
		var hoop := _torus(node, high, RING + 0.4, 0.3, brass)
		hoop.basis = Gates.facing(Vector3.ZERO, tip).basis * Basis(Vector3.RIGHT, PI * 0.5)
		for s in [-1.0, 1.0]:
			_tube(node, Vector3(s * 5.0, -0.4, 5.0), Vector3(s * (RING + 0.55), high.y, high.z), 0.24, brass)
			_tube(node, Vector3(s * 3.2, -0.4, 7.0), Vector3(s * (RING + 0.4), high.y - 1.0, high.z - 0.4), 0.16, brass)
		_lamp(node, Vector3(0, 4, 2), tint, 18.0)
		one.gate = pool
		one.mouth = mouth
		pool.through = func(_g): _throw(i)
		# Hoops along the way, in the colour of what is coming, and the cars that know it by heart.
		var arc := arc_of(i, 15.0)
		for t in [0.25, 0.5, 0.75]:
			var p: Vector3 = arc.at + arc.speed * (arc.time * t) + Vector3(0, -7.5, 0) * pow(arc.time * t, 2.0)
			var v: Vector3 = arc.speed + Vector3(0, -15.0, 0) * arc.time * t
			var ring := _torus(self, p, 6.5, 0.16, parts._glow(tint))
			ring.basis = Gates.facing(Vector3.ZERO, v).basis * Basis(Vector3.RIGHT, PI * 0.5)
		for c in 2:
			var car: MeshInstance3D = Autos.single((i * 3 + c * 5) % 8, Autos.PAINTS[(i * 4 + c * 7) % Autos.PAINTS.size()])
			car.visible = false
			steady.add_child(car)
			one.cars.append(car)
	var porch := _porch(425.0, "skips")
	if porch.is_empty(): return
	var way_in: Gates.Gate = gates.gate(porch.frame * Gates.facing(Vector3(0, 2.2, -4.4), Vector3.BACK), Vector2(2.6, 2.1), Gates.TRIANGLE)
	var arrive: Gates.Gate = gates.gate(pools[0].frame * Gates.facing(Vector3(0, 2.2, -6.6), Vector3.BACK), Vector2(2.6, 2.1), Gates.TRIANGLE)
	Gates.join(way_in, arrive)
	parts._words(porch.node, "MIND THE CARS", Vector3(0, 4.9, -4.4), 0.45, Color(0.98, 0.88, 0.62))

# How to be thrown from one ring so as to come down in the next pool.
func arc_of(i: int, g: float) -> Dictionary:
	var from: Vector3 = pools[i].mouth.frame.origin
	var to: Vector3 = pools[i].aim
	var top := maxf(from.y, to.y) + 15.0
	var up := sqrt(2.0 * g * (top - from.y))
	var time := up / g + sqrt(2.0 * (top - to.y) / g)
	return {"at": from, "speed": Vector3((to.x - from.x) / time, up, (to.z - from.z) / time), "time": time}

func _throw(i: int) -> void:
	var player: CharacterBody3D = game.player
	var arc := arc_of(i, world.play._pull(player))
	player.velocity = arc.speed
	game.left_speed = Vector2(arc.speed.x, arc.speed.z).length()
	player.rotation.y = atan2(-arc.speed.x, -arc.speed.z)
	flying = i
	flown = 0.0
	world.enter(SKIP[i])

# ---------------------------------------------------------------- every tick

func update(delta: float, player: CharacterBody3D) -> void:
	if flying >= 0:
		flown += delta
		var to: Vector3 = pools[flying].aim
		var here := player.global_position
		if (player.is_on_floor() and flown > 0.3) or here.y < to.y - 12.0 or flown > 9.0: flying = -1
		elif Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() < 0.2:
			# Leave the keys alone and it takes you all the way.
			var g: float = world.play._pull(player)
			var left := (player.velocity.y + sqrt(maxf(0.0, player.velocity.y * player.velocity.y + 2.0 * g * maxf(0.0, here.y - to.y)))) / g
			var blend := 1.0 - exp(-10.0 * delta)
			player.velocity.x = lerpf(player.velocity.x, (to.x - here.x) / maxf(left, 0.08), blend)
			player.velocity.z = lerpf(player.velocity.z, (to.z - here.z) / maxf(left, 0.08), blend)

func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game.player): return
	var here: Vector3 = game.player.global_position
	var now := fmod(Time.get_unix_time_from_system(), 100000.0)
	if not desk_clock.is_empty() and here.distance_squared_to(desk_clock.top) < 40000.0:
		var t: Dictionary = Time.get_time_dict_from_system()
		var s: float = t.hour * 3600.0 + t.minute * 60.0 + t.second
		for pair in [[0, s / 43200.0], [1, s / 3600.0], [2, s / 60.0]]: desk_clock.hands[pair[0]].rotation.z = -TAU * fposmod(pair[1], 1.0)
	for i in pools.size() - 1:
		var near: bool = here.distance_squared_to(pools[i].at) < 90000.0
		var arc := arc_of(i, 15.0) if near else {}
		for c in pools[i].cars.size():
			var car: MeshInstance3D = pools[i].cars[c]
			car.visible = near
			if not near: continue
			var at_: Dictionary = car_at(i, c, arc, now)
			car.visible = at_.there
			if at_.there: car.transform = at_.frame

const BOUNCE := 3.2             # seconds from the last ground to out of sight
# Where a car of the skips is: out of the ring, over, and into the next pool. The last ground has no pool, so
# there it comes down on its wheels to one side of you, bounces once and is gone over the edge.
func car_at(i: int, c: int, arc: Dictionary, now: float) -> Dictionary:
	var last: bool = i == pools.size() - 2
	var round_: float = arc.time + (BOUNCE + 0.8 if last else 0.5)
	var u: float = fposmod(now / round_ + c * 0.5 + i * 0.31, 1.0) * round_ - 0.05
	var v: Vector3 = arc.speed + Vector3(0, -15.0 * u, 0)
	var side := Vector3(arc.speed.z, 0, -arc.speed.x).normalized() * (1.0 if c else -1.0)
	var onward := Vector3(arc.speed.x, 0, arc.speed.z).normalized()
	var out := {"there": u > 0.0 and u < arc.time + (BOUNCE if last else 2.6 / (arc.speed + Vector3(0, -15.0 * arc.time, 0)).length()), "frame": Transform3D(), "down": u > arc.time}
	if not out.there: return out
	var roll: float = now * (0.9 + i * 0.2) + c * 2.0
	var small := lerpf(0.1, 1.0, smoothstep(0.0, 0.16, u))
	if last:
		var land: Vector3 = pools[-1].at + side * 5.0
		if u > arc.time:
			var s: float = u - arc.time
			var go := onward * 13.0 + side * 2.0 + Vector3(0, 7.0 - 15.0 * s, 0)
			var tilt: float = maxf(0.0, s - 0.5)
			out.frame = Transform3D(Basis.looking_at(onward) * Basis(Vector3.RIGHT, minf(s, 0.25) * 0.8 - tilt * 0.9) * Basis(Vector3.FORWARD, tilt * 1.4) * Basis(Vector3.UP, PI * 0.5),
				land + (onward * 13.0 + side * 2.0) * s + Vector3(0, 7.0 * s - 7.5 * s * s + 0.05, 0))
			if go.y < -30.0: out.there = false
			return out
		# It stops rolling in time, and levels out.
		var left: float = arc.time - u
		var calm := smoothstep(1.1, 0.12, left)
		if left < 1.1: roll = (fposmod(roll + PI, TAU) - PI) * smoothstep(0.1, 1.1, left)
		var facing: Basis = Basis.looking_at(v).slerp(Basis.looking_at(onward), calm)
		out.frame = Transform3D((facing * Basis(Vector3.FORWARD, roll) * Basis(Vector3.UP, PI * 0.5)).scaled_local(Vector3.ONE * small),
			arc.at + arc.speed * u + Vector3(0, -7.5 * u * u, 0) + (land + Vector3(0, 0.05, 0) - pools[-1].at) * smoothstep(0.0, 0.8, u / arc.time))
		return out
	# Beside where you fly, not through you.
	var off: Vector3 = side * 3.4 * sin(PI * clampf(u / arc.time, 0.0, 1.0))
	# It tips over at the end and goes in nose first, straight down the well.
	var dive: Basis = Basis.looking_at(v).slerp(Basis.looking_at(Vector3.DOWN, onward), smoothstep(0.75, 0.14, arc.time - u))
	var along: float = minf(u * arc.time / (arc.time - 0.12), arc.time)
	out.frame = Transform3D((dive * Basis(Vector3.FORWARD, roll) * Basis(Vector3.UP, PI * 0.5)).scaled_local(Vector3.ONE * small), arc.at + Vector3(arc.speed.x * along, arc.speed.y * u - 7.5 * u * u, arc.speed.z * along) + off)
	return out
