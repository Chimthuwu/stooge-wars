extends RefCounted
# THE LAYOUT OF THE WORLD, AND HOW IT CHANGES. Some places in Journey are built to rearrange: a span on a
# pivot that can meet one of two landings, a line of hung stones that can be let down or hauled up. A
# sector is a set of these with a short list of authored arrangements (layouts). The topology of the
# whole level is a graph (level.graph: places, and the edges between them, some of which exist only in
# one arrangement of one sector). The percussion monkey's fifth clap asks for a sector to change; this
# module chooses the next layout that keeps the goals reachable from where the player is, waits until
# the player is clear of everything that would move, and then moves it: real bodies (AnimatableBody3D,
# carried by the physics), never collision switched off and never a stone slid into someone.
#
# Rules it keeps, every time:
#   - a layout is only chosen if, with it, every goal is reachable from the place the player is in and
#     from every place (so nobody can be stranded by it later), and it differs from the current one;
#   - nothing moves while the player stands on it or inside the volume it sweeps (plus a margin): the
#     change is queued and made the moment they are clear;
#   - a moving piece carries its collision with it (the same body), so what is drawn is what is solid;
#   - the state belongs to the level, so a new Journey (or any other map) starts from layout 0.
#
# The creatures read the world through their own collision tests (sky/hell_ai.gd), so a moved span is
# under their feet or not on the next physics frame: there is no separate navigation mesh to update.

const Build = preload("res://sky/hell_build.gd")

const MARGIN := 2.5          # metres of clearance round a moving piece before it may move
const PIVOT_SPEED := 0.55    # radians a second
const LIFT_SPEED := 2.6      # metres a second

var level
var world
var root: Node3D
var sectors: Dictionary = {}       # id -> sector
var order: Array = []              # sector ids in the order they were made
var moving := false
var changes := 0                   # transformations completed this run
var history: Array = []                # [{sector, from, to}] for tests and the director

signal settled(sector_id: String, layout: int)

func _init(owner_level, parent: Node3D) -> void:
	level = owner_level
	world = owner_level.world
	root = Node3D.new()
	root.name = "Reality"
	root.set_meta("whole", true)
	parent.add_child(root)

func sector(id: String, title: String, centre: Vector3, radius: float) -> Dictionary:
	var s := {"id": id, "title": title, "center": centre, "radius": radius, "elements": [], "layouts": [[]],
		"layout": 0, "queued": -1, "stages": [], "seen": 0}
	sectors[id] = s
	order.append(id)
	return s

func layouts(s: Dictionary, list: Array) -> void:
	s.layouts = list
	s.layout = 0
	_apply_now(s, 0)

# ---------------------------------------------------------------- pieces

func _body(label: String, origin: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = label
	body.sync_to_physics = true
	# Placed before it is in the tree: a synced body reads its transform back from the physics, and a
	# position set afterwards was overwritten by the server's (the origin).
	body.position = origin
	root.add_child(body)
	return body

func _shape(body: Node3D, middle: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = middle
	body.add_child(shape)

# A span on a pivot at one end. `headings` are the yaw angles (atan2(x, z)) of each state.
func pivot(s: Dictionary, label: String, at: Vector3, length: float, width: float, headings: Array) -> Dictionary:
	var body := _body(label, at)
	var thick := 1.6
	_shape(body, Vector3(0, -thick * 0.5, length * 0.5 - 0.5), Vector3(width, thick, length + 1.0))
	# Stone, drawn in the body's own frame so it turns with it.
	var b := Build.new(level, body, label + " stone")
	b.stone_box("span", Vector3(0, -thick * 0.5, length * 0.5 - 0.5), Vector3(width, thick, length + 1.0))
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.3)
		for i in 4:
			var z := 3.0 + i * (length - 6.0) / 3.0
			_shape(body, Vector3(x, 0.55, z), Vector3(0.5, 1.1, 1.6))
			b.stone_box("span", Vector3(x, 0.55, z), Vector3(0.5, 1.1, 1.6), Basis.IDENTITY, Build.shade(Build.CUT, 0.9), Build.CUT, 2.0)
		# The underside: a keel of iron ribs, so you see it is built to turn.
		var sc = b.sc("span")
		for i in 7:
			var z := 1.0 + i * (length - 2.0) / 6.0
			sc.tube([[Vector3(x, -thick, z), 0.12, 0.12], [Vector3(0, -thick - 2.2, z), 0.16, 0.16], [Vector3(-x, -thick, z), 0.12, 0.12]], Build.IRON, 5)
	b.sc("span").tube([[Vector3(0, -thick - 2.2, 0), 0.25, 0.25], [Vector3(0, -thick - 2.2, length), 0.18, 0.18]], Build.IRON, 6)
	b.finish()
	# The drum it turns on, fixed (not part of the body).
	var hub := Build.new(level, root, label + " drum")
	var dsc = hub.sc("drum")
	dsc.tube([[at + Vector3(0, -9.0, 0), 1.5, 1.5], [at + Vector3(0, -1.7, 0), 1.9, 1.9], [at + Vector3(0, -1.0, 0), 1.3, 1.3]], Build.STONE, 10)
	hub.finish()
	var e := {"kind": "pivot", "name": label, "body": body, "at": at, "length": length, "width": width, "states": headings,
		"state": 0, "from": float(headings[0]), "to": float(headings[0]), "t": 1.0, "angle": float(headings[0])}
	_pose(e, e.angle)
	s.elements.append(e)
	return e

# A stone that hangs on a cable and can be raised or lowered. `heights` are the y of its top, per state.
func lift(s: Dictionary, label: String, at: Vector3, size: Vector2, heights: Array) -> Dictionary:
	var top := Vector3(at.x, at.y + float(heights[0]), at.z)
	var body := _body(label, top)
	var thick := 1.4
	_shape(body, Vector3(0, -thick * 0.5, 0), Vector3(size.x, thick, size.y))
	var b := Build.new(level, body, label + " stone")
	b.stone_box("stone", Vector3(0, -thick * 0.5, 0), Vector3(size.x, thick, size.y))
	var sc = b.sc("stone")
	# Four cables up into the dark, and a knot of silk under it.
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var corner := Vector3(cx * (size.x * 0.5 - 0.3), 0.0, cz * (size.y * 0.5 - 0.3))
			sc.tube([[corner, 0.04, 0.04], [Vector3(cx * 0.3, 60.0, cz * 0.3), 0.03, 0.03]], Build.SILK, 3)
	sc.blob(Vector3(0, -thick - 0.8, 0), Vector3(0.9, 1.1, 0.9), Build.SILK, 0.25, 4, 8)
	b.finish()
	var e := {"kind": "lift", "name": label, "body": body, "at": at, "size": size, "states": heights,
		"state": 0, "from": float(heights[0]), "to": float(heights[0]), "t": 1.0, "y": float(heights[0])}
	s.elements.append(e)
	return e

# ---------------------------------------------------------------- state

func state_of(sector_id: String, element: int) -> int:
	if not sectors.has(sector_id):
		return -1
	var s: Dictionary = sectors[sector_id]
	return int(s.layouts[s.layout][element]) if element < s.layouts[s.layout].size() else 0

func layout_of(sector_id: String) -> int:
	return sectors[sector_id].layout if sectors.has(sector_id) else -1

func busy() -> bool:
	return moving or sectors.values().any(func(s): return s.queued >= 0)

# Sets every element of a sector to a layout at once (building, and starting a new run).
func _apply_now(s: Dictionary, index: int) -> void:
	s.layout = index
	var want: Array = s.layouts[index]
	for i in s.elements.size():
		var e: Dictionary = s.elements[i]
		var n: int = int(want[i]) if i < want.size() else 0
		e.state = n
		e.t = 1.0
		e.from = float(e.states[n])
		e.to = e.from
		_pose(e, e.from)

func _pose(e: Dictionary, value: float) -> void:
	var body: AnimatableBody3D = e.body
	if e.kind == "pivot":
		e.angle = value
		body.transform = Transform3D(Basis(Vector3.UP, value), e.at)
	else:
		e.y = value
		body.transform = Transform3D(Basis.IDENTITY, Vector3(e.at.x, e.at.y + value, e.at.z))

func reset() -> void:
	for id in sectors:
		var s: Dictionary = sectors[id]
		s.queued = -1
		_apply_now(s, 0)
	moving = false
	changes = 0
	history.clear()

# ---------------------------------------------------------------- topology

# Is there a way from place `from` to every goal, with these layouts (sector id -> layout index)?
func reaches(from: String, goals: Array, with: Dictionary) -> bool:
	var g: Dictionary = level.graph
	if not g.nodes.has(from):
		return true
	var seen := {from: true}
	var todo := [from]
	while not todo.is_empty():
		var here: String = todo.pop_back()
		for e in g.edges:
			if not _edge_open(e, with):
				continue
			var there := ""
			if e.a == here:
				there = e.b
			elif e.b == here and not e.oneway:
				there = e.a
			if there != "" and not seen.has(there):
				seen[there] = true
				todo.append(there)
	return goals.all(func(goal): return seen.has(goal))

func _edge_open(e: Dictionary, with: Dictionary) -> bool:
	if e.needs.is_empty():
		return true
	var id: String = e.needs.sector
	if not sectors.has(id):
		return false
	var s: Dictionary = sectors[id]
	var index: int = with.get(id, s.layout)
	var want: Array = s.layouts[index]
	return int(want[e.needs.element]) == int(e.needs.state)

# The edges open now, as [a, b] pairs (for tests and maps).
func open_edges() -> Array:
	var out: Array = []
	for e in level.graph.edges:
		if _edge_open(e, {}):
			out.append([e.a, e.b])
	return out

# Every place reaches every goal under this layout of this sector (the others as they stand).
func valid(sector_id: String, index: int) -> bool:
	var with := {sector_id: index}
	for name in level.graph.nodes:
		if not reaches(name, level.graph.goals, with):
			return false
	return true

# The place the player is standing in (the nearest whose box holds them), or "".
func place_of(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for name in level.graph.nodes:
		var n: Dictionary = level.graph.nodes[name]
		var d: Vector3 = (p - n.at).abs()
		if d.x <= n.half.x and d.y <= n.half.y + 3.0 and d.z <= n.half.z:
			var far: float = (p - n.at).length()
			if far < best_d:
				best_d = far
				best = name
	return best

# The layout a change would choose: the next valid one after the current, varied by how often it has
# changed (so repeated failures do not swing back and forth between two).
func next_layout(sector_id: String) -> int:
	var s: Dictionary = sectors[sector_id]
	var count: int = s.layouts.size()
	for k in range(1, count):
		var n: int = (s.layout + k + s.seen) % count
		if n == s.layout:
			continue
		if valid(sector_id, n):
			return n
	return -1

# ---------------------------------------------------------------- safety

# Would moving this element now touch the player? True when they stand on it or are within the volume it
# sweeps between its current and target states, with a margin.
func _endangers(e: Dictionary, to_value: float, p: Vector3) -> bool:
	if e.kind == "pivot":
		var rel: Vector3 = p - e.at
		var flat := Vector2(rel.x, rel.z)
		if rel.y < -6.0 or rel.y > 6.0:
			return false
		if flat.length() > e.length + MARGIN + 1.0:
			return false
		# Within reach of the span: is the player's heading from the pivot inside the arc it turns through?
		var a := atan2(rel.x, rel.z)
		var from: float = e.angle
		var sweep := angle_difference(from, to_value)
		var off := angle_difference(from, a)
		var spread: float = atan2(e.width * 0.5 + MARGIN, maxf(flat.length(), 1.0))
		if sweep >= 0.0:
			return off >= -spread and off <= sweep + spread
		return off <= spread and off >= sweep - spread
	var size: Vector2 = e.size
	var lo: float = e.at.y + minf(e.y, to_value) - 2.5
	var hi: float = e.at.y + maxf(e.y, to_value) + 3.0
	return absf(p.x - e.at.x) <= size.x * 0.5 + MARGIN and absf(p.z - e.at.z) <= size.y * 0.5 + MARGIN and p.y >= lo and p.y <= hi

func safe_now(s: Dictionary, index: int) -> bool:
	var player = world.game.player
	if not is_instance_valid(player):
		return true
	var p: Vector3 = player.global_position
	var want: Array = s.layouts[index]
	for i in s.elements.size():
		var e: Dictionary = s.elements[i]
		var n: int = int(want[i])
		if n == e.state:
			continue
		if _endangers(e, float(e.states[n]), p):
			return false
	return true

# ---------------------------------------------------------------- change

# The fifth clap's call: change this sector. Returns the layout it will become (-1 if no valid change).
# The change happens now if it is safe, or the moment it becomes safe.
func request_transform(sector_id: String) -> int:
	if not sectors.has(sector_id):
		return -1
	var s: Dictionary = sectors[sector_id]
	var n := next_layout(sector_id)
	if n < 0:
		return -1
	s.seen += 1
	s.queued = n
	return n

func physics_tick(delta: float) -> void:
	for id in order:
		var s: Dictionary = sectors[id]
		if s.queued >= 0 and not _moving_in(s) and safe_now(s, s.queued):
			_begin(s, s.queued)
			s.queued = -1
	moving = false
	for id in order:
		var s: Dictionary = sectors[id]
		var going := false
		for e in s.elements:
			if e.t >= 1.0:
				continue
			going = true
			var span: float = absf(angle_difference(e.from, e.to)) / PIVOT_SPEED if e.kind == "pivot" else absf(e.to - e.from) / LIFT_SPEED
			e.t = minf(1.0, e.t + delta / maxf(span, 0.2))
			var k := smoothstep(0.0, 1.0, e.t)
			if e.kind == "pivot":
				_pose(e, e.from + angle_difference(e.from, e.to) * k)
			else:
				_pose(e, lerpf(e.from, e.to, k))
			if e.t >= 1.0:
				_pose(e, e.to)
		if going:
			moving = true
			if s.elements.all(func(e): return e.t >= 1.0):
				changes += 1
				settled.emit(s.id, s.layout)

func _moving_in(s: Dictionary) -> bool:
	return s.elements.any(func(e): return e.t < 1.0)

func _begin(s: Dictionary, index: int) -> void:
	history.append({"sector": s.id, "from": s.layout, "to": index})
	s.layout = index
	var want: Array = s.layouts[index]
	for i in s.elements.size():
		var e: Dictionary = s.elements[i]
		var n: int = int(want[i])
		if n == e.state:
			continue
		e.state = n
		e.from = e.angle if e.kind == "pivot" else e.y
		e.to = float(e.states[n])
		e.t = 0.0
		var where: Vector3 = e.body.global_position
		if world.weather:
			world.weather.sound_at("collapse", where, -4.0)

# The sector nearest the player within its radius, or {}.
func sector_near(p: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for id in order:
		var s: Dictionary = sectors[id]
		var d: float = p.distance_to(s.center)
		if d < s.radius and d < best_d:
			best = s
			best_d = d
	return best
