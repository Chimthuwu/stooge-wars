extends RefCounted
# Two more ways up to landing 17, where the hook and the portal gun lie, besides the landings' own pads.
# Both open with the ascent (the Mother of Eyes must fall first) and both end on landing 17, so neither can
# go round the guardian or round the hook.
#
#   THE BROKEN SPIRES (east of the climb): from landing 3's east edge a bridge goes out to a line of
#   spires. Each spire's top is an arrival deck, a run of four small stones (the third slides) and a pad
#   stone; the pad throws you 288 m up beside the next spire, and you steer in the air onto its deck. Eight
#   spires, seven throws, then the long bridge west to landing 17, with a gathering of the hooded on it.
#   Smaller footing than the landings and nothing round the stones: the demanding way.
#
#   THE HIDDEN PASSAGE (north of the climb): from landing 2's north edge a bridge leads into a tower that
#   cannot be seen from the landings' side. Seven rooms one above the other, joined by lifts that run in
#   two shafts either side of them, so a lift never meets another. Walk, ride, walk: slow, enclosed, with
#   the cult's rooms on the way. The last room opens onto a bridge south to landing 17.
#
# Every top along both is a rest (a fall puts you back on the last one you stood on), and the last spire
# and the last room raise every landing up to 17 so that the end of the bridge is there to walk onto.
# The lifts are AnimatableBody3D moved in the physics tick, so they carry whoever stands on them; none
# moves while it would sweep through someone who is not on it.

const Build = preload("res://sky/hell_build.gd")

const SPIRE_RISE := 292.0
const SPIRES := 8
const ROOMS := 7
const ROOM_RISE := 365.0
const LIFT_SPEED := 24.0
const LIFT_WAIT := 0.6      # seconds stood on a lift before it moves
const LIFT_IDLE := 3.0      # seconds left empty at the far end before it goes back

var level
var world
var b                       # Build
var root: Node3D
var lifts: Array = []       # {body, lo, hi, x, z, value (0 low, 1 high), goal, wait, idle}
var sliders: Array = []     # {body, origin, axis, reach, period}
var clock := 0.0
var spires: Array = []      # arrival deck tops
var hops: Array = []        # per spire: [stone tops..., pad top]
var rooms: Array = []       # room floor tops
var paths := {}             # route name -> waypoints for tests: Array of {at, kind}
var opened := false

func build(owner_level) -> void:
	level = owner_level
	world = level.world
	b = Build.new(level, level.root, "Routes")
	root = b.root
	root.visible = false
	var count: int = level.pads.size()
	_spires()
	_own_pads = level.pads.slice(count)
	level.pads.resize(count)
	_passage()
	b.finish()
	close()

# ---------------------------------------------------------------- the broken spires

func _spires() -> void:
	var start: Dictionary = level.stages[2]          # landing 3
	var goal: Dictionary = level.stages[16]          # landing 17
	var from := Vector3(start.top.x + start.size.x * 0.5, start.top.y, start.top.z)
	var z_step: float = (from.z - goal.top.z) / float(SPIRES - 1)
	var path: Array = []
	path.append({"at": from + Vector3(-3, 0, 0), "kind": "walk"})
	for k in SPIRES:
		var top := Vector3(372.0 if k % 2 == 0 else 394.0, from.y + SPIRE_RISE * k, from.z - z_step * k)
		spires.append(top)
		var key := "spire %d" % k
		b.deck(key, top, Vector2(14, 14), 2.4, "Broken Spire %d" % (k + 1))
		b.pier(key, top - Vector3(0, 2.4, 0), 70.0, 4.2)
		level.rests.append({"top": top, "half": 7.0, "raises": level.HOOK_STAGE if k == SPIRES - 1 else 0})
		if k == 0:
			b.walk("spire bridge", from + Vector3(-0.2, 0, 0), top - Vector3(7.0, 0, 0), 3.4, 1.4, "Spire Bridge")
			_rail("spire bridge", from, top - Vector3(7.0, 0, 0))
			path.append({"at": top, "kind": "walk"})
		else:
			path.append({"at": top, "kind": "land"})
		if k % 3 == 1:
			b.hooded(key, top + Vector3(4.5, 0, 4.5), Vector3(-1, 0, -1), 2.6)
		if k == SPIRES - 1:
			break
		# The run: four stones south, each a little higher, the third one sliding; then the pad stone.
		var run: Array = []
		var at := top
		var dir := Vector3(0, 0, -1)
		var edge := 7.0
		for s in 4:
			var size := 3.4 if s != 1 else 2.8
			var middle := at + dir * (edge + 2.4 + size * 0.5) + Vector3(0, 0.8, 0)
			# Offset the runs in pairs. Return to the centreline before the throw.
			middle.x = top.x + sin((s + 1) * PI / 4) * [0, 2, -2, 3, 0, -3, 1][k]
			if s == 2:
				_slider(key + " slider", middle, Vector2(size, size), Vector3(1, 0, 0), 2.6, 5.5 + k * 0.4)
			else:
				b.deck(key, middle, Vector2(size, size), 1.4)
				b.pier(key, middle - Vector3(0, 1.4, 0), 12.0 + 5.0 * s, 0.9)
			run.append(middle)
			path.append({"at": middle, "kind": "hop"})
			at = middle
			edge = size * 0.5
		var pad_top: Vector3 = at + dir * (edge + 2.4 + 3.0) + Vector3(0, 0.8, 0)
		b.deck(key, pad_top, Vector2(6, 6), 2.0)
		b.pier(key, pad_top - Vector3(0, 2.0, 0), 40.0, 2.0)
		level._pad(root, pad_top, SPIRE_RISE - (pad_top.y - top.y))
		run.append(pad_top)
		hops.append(run)
		path.append({"at": pad_top, "kind": "pad"})

		# A catch ledge 40 m under the stones, with a pad back up to the arrival deck's height.
		var ledge: Vector3 = (top + pad_top) * 0.5 + Vector3(5.0, -40.0, 0)
		b.deck(key + " ledge", ledge, Vector2(17, 25), 1.6)
		b.pier(key + " ledge", ledge - Vector3(0, 1.6, 0), 18.0, 2.4)
		level._pad(root, ledge + Vector3(5, 0, 3.0), top.y - ledge.y)
		level.rests.append({"top": ledge, "half": 5.0, "raises": 0})
	# The long bridge west to landing 17, walked by the hooded.
	var last: Vector3 = spires[-1]
	var land := Vector3(goal.top.x + goal.size.x * 0.5, goal.top.y, goal.top.z)
	b.walk("spire bridge west", last - Vector3(7.0, 0, 0), land + Vector3(0.2, 0, 0), 4.0, 1.6, "Long Bridge")
	_rail("spire bridge west", last - Vector3(7.0, 0, 0), land)
	var mid := (last + land) * 0.5
	for k in 4:
		b.pier("spire bridge west", mid + Vector3((k - 1.5) * 52.0, -1.6, 0), 30.0, 1.6)
	b.hooded("spire bridge west", land + Vector3(14.0, 0, 1.4), Vector3(1, 0, 0), 2.4, true)
	level._encounter("spire bridge", mid, 34.0, [["cultist", Vector3(-18, 1.2, 0)], ["cultist", Vector3(-22, 1.2, 1.2)], ["cultist", Vector3(-22, 1.2, -1.2)]])
	path.append({"at": mid, "kind": "walk"})
	path.append({"at": land + Vector3(-6.0, 0, 0), "kind": "walk"})
	paths["spires"] = path

func _rail(key: String, a: Vector3, c: Vector3) -> void:
	var along := Vector3(c.x - a.x, 0, c.z - a.z).normalized()
	var side := along.cross(Vector3.UP).normalized()
	for s in [-1.0, 1.0]:
		b.parapet(key, a + side * s * 1.9 + along * 2.0, c + side * s * 1.9 - along * 2.0, a.x + s, 0.7, 0.4)

func _slider(label: String, middle: Vector3, size: Vector2, axis: Vector3, reach: float, period: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = label
	body.sync_to_physics = true
	body.collision_layer = 3
	body.position = middle
	root.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.4, size.y)
	shape.shape = box
	shape.position = Vector3(0, -0.7, 0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	mesh.position = shape.position
	mesh.material_override = level.rock_material
	body.add_child(mesh)
	var edge := MeshInstance3D.new()
	edge.mesh = world._edge_mesh(box.size)
	edge.position = shape.position
	edge.material_override = world.glow(Color(0.32, 0.57, 0.51))
	body.add_child(edge)
	sliders.append({"body": body, "origin": middle, "axis": axis, "reach": reach, "period": period})

# ---------------------------------------------------------------- the hidden passage

const TOWER := Vector2(106.0, 330.0)
const ROOM := 16.0
const SHAFT := 6.0

func _passage() -> void:
	var start: Dictionary = level.stages[1]          # landing 2
	var goal: Dictionary = level.stages[16]          # landing 17
	var base_y: float = start.top.y
	var path: Array = []
	var gap := ROOM * 0.5 + 0.2 + SHAFT * 0.5        # room middle to a shaft's middle
	for k in ROOMS:
		var top := Vector3(TOWER.x, base_y + ROOM_RISE * k, TOWER.y)
		rooms.append(top)
		var key := "room %d" % k
		_room(key, top, k)
		level.rests.append({"top": top, "half": ROOM * 0.5, "raises": level.HOOK_STAGE if k == ROOMS - 1 else 0})
		if k < ROOMS - 1:
			var side := -1.0 if k % 2 == 0 else 1.0
			var shaft := Vector3(TOWER.x + side * gap, top.y, TOWER.y)
			_lift("lift %d" % k, shaft, top.y + ROOM_RISE)
	# In from landing 2's north edge, out to landing 17's north edge.
	var from := Vector3(start.top.x - 13, base_y, start.top.z + start.size.y * 0.5)
	var door: Vector3 = rooms[0] - Vector3(0, 0, ROOM * 0.5)
	b.walk("passage in", from - Vector3(0, 0, 0.2), door + Vector3(0, 0, 0.1), 3.0, 1.4, "Hidden Passage")
	_rail("passage in", from, door)
	path.append({"at": from + Vector3(0, 0, 3.0), "kind": "walk"})
	path.append({"at": door + Vector3(0, 0, 3.0), "kind": "walk"})
	for k in ROOMS - 1:
		var side := -1.0 if k % 2 == 0 else 1.0
		var top: Vector3 = rooms[k]
		path.append({"at": top + Vector3(side * 3.0, 0, 0), "kind": "walk"})
		path.append({"at": Vector3(TOWER.x + side * gap, top.y, TOWER.y), "kind": "lift", "lift": k})
		path.append({"at": rooms[k + 1] + Vector3(side * 3.0, 0, 0), "kind": "walk"})
	var out: Vector3 = rooms[-1] - Vector3(0, 0, ROOM * 0.5)
	var land := Vector3(goal.top.x, goal.top.y, goal.top.z + goal.size.y * 0.5)
	b.walk("passage out", out + Vector3(0, 0, 0.1), Vector3(out.x, land.y, land.z - 0.2) + Vector3(0, 0, 0), 3.2, 1.6, "Passage Bridge")
	if absf(land.x - out.x) > 0.5:
		b.walk("passage out", Vector3(out.x, land.y, land.z + 1.6), Vector3(land.x, land.y, land.z + 1.6), 3.2, 1.6)
	_rail("passage out", out, Vector3(out.x, land.y, land.z))
	path.append({"at": out + Vector3(0, 0, -2.0), "kind": "walk"})
	path.append({"at": Vector3(out.x, land.y, land.z + 2.0), "kind": "walk"})
	path.append({"at": Vector3(land.x, land.y, land.z - 4.0), "kind": "walk"})
	level._encounter("passage cult", rooms[3], 12.0, [["cultist", Vector3(-4, 1.2, 5)], ["cultist", Vector3(4, 1.2, 5)]])
	paths["passage"] = path

# A room of the tower: floor, two end walls (the first and last have a doorway to the south), a ceiling,
# a lamp and a figure. The sides that face the shafts are open.
func _room(key: String, top: Vector3, k: int) -> void:
	var h := ROOM * 0.5
	b.deck(key, top, Vector2(ROOM, ROOM), 1.6)
	var tall := 7.0
	var door := k == 0 or k == ROOMS - 1
	# North wall, with a slit window onto the void.
	b.wall(key, top + Vector3(-5.0, tall * 0.5, h - 0.5), Vector3(6.0, tall, 1.0))
	b.wall(key, top + Vector3(5.0, tall * 0.5, h - 0.5), Vector3(6.0, tall, 1.0))
	b.wall(key, top + Vector3(0, 0.8, h - 0.5), Vector3(4.0, 1.6, 1.0))
	b.wall(key, top + Vector3(0, tall - 1.2, h - 0.5), Vector3(4.0, 2.4, 1.0))
	# South wall: whole, or with a doorway.
	if door:
		b.wall(key, top + Vector3(-5.25, tall * 0.5, -h + 0.5), Vector3(5.5, tall, 1.0))
		b.wall(key, top + Vector3(5.25, tall * 0.5, -h + 0.5), Vector3(5.5, tall, 1.0))
		b.wall(key, top + Vector3(0, tall - 1.0, -h + 0.5), Vector3(5.0, 2.0, 1.0))
	else:
		b.wall(key, top + Vector3(0, tall * 0.5, -h + 0.5), Vector3(ROOM, tall, 1.0))
	# Ceiling over the room only: the shafts beside it stay open.
	b.wall(key, top + Vector3(0, tall + 0.4, 0), Vector3(ROOM, 0.8, ROOM))
	# A column of stone below and above, so from outside it is one tower.
	b.pier(key, top - Vector3(0, 1.6, 0), ROOM_RISE - tall - 3.0, 5.0)
	# The figure at the back, watching the shaft you came up.
	var side := -1.0 if k % 2 == 0 else 1.0
	b.hooded(key, top + Vector3(-side * 5.0, 0, h - 2.6), Vector3(side, 0, -0.4), 2.3)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.55, 0.7, 0.95)
	lamp.light_energy = 1.6
	lamp.omni_range = 13.0
	lamp.position = top + Vector3(0, tall - 1.2, 0)
	root.add_child(lamp)

func _lift(label: String, bottom: Vector3, high: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = label
	body.sync_to_physics = true
	body.collision_layer = 3
	body.position = bottom
	root.add_child(body)
	var size := Vector3(SHAFT - 0.4, 1.2, SHAFT - 0.4)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, -0.6, 0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.position = shape.position
	mesh.material_override = level.rock_material
	body.add_child(mesh)
	var edge := MeshInstance3D.new()
	edge.mesh = world._edge_mesh(size)
	edge.position = shape.position
	edge.material_override = world.glow(Color(0.45, 0.55, 0.95))
	body.add_child(edge)
	lifts.append({"body": body, "lo": bottom.y, "hi": high, "x": bottom.x, "z": bottom.z, "value": 0.0, "goal": 0.0, "wait": 0.0, "idle": 0.0})

# ---------------------------------------------------------------- opening and running

func open() -> void:
	if opened:
		return
	opened = true
	root.visible = true
	level.depths._set_collisions_enabled(root, true)
	world.game.jump_pads.append_array(_pads())

func close() -> void:
	opened = false
	root.visible = false
	level.depths._set_collisions_enabled(root, false)

var _own_pads: Array = []
func _pads() -> Array:
	return _own_pads

func on_lift(i: int, p: Vector3) -> bool:
	var l: Dictionary = lifts[i]
	var top: float = l.body.position.y
	return absf(p.x - l.x) < SHAFT * 0.5 and absf(p.z - l.z) < SHAFT * 0.5 and p.y > top - 0.5 and p.y < top + 2.2

func physics_tick(delta: float) -> void:
	if not opened:
		return
	clock += delta
	for s in sliders:
		var t := sin(clock * TAU / s.period)
		s.body.position = s.origin + s.axis * s.reach * t
	var player = world.game.player
	var p: Vector3 = player.global_position if is_instance_valid(player) else Vector3(INF, INF, INF)
	var grounded: bool = is_instance_valid(player) and player.is_on_floor()
	for i in lifts.size():
		var l: Dictionary = lifts[i]
		var riding := grounded and on_lift(i, p)
		if riding:
			l.idle = 0.0
			l.wait += delta
			if l.wait > LIFT_WAIT and is_equal_approx(l.value, l.goal):
				l.goal = 1.0 - l.goal
				l.wait = -INF                       # one trip per boarding
		else:
			l.wait = 0.0
			if is_equal_approx(l.value, l.goal) and l.value > 0.5:
				l.idle += delta
				# Back down when left at the top, unless someone is standing in the shaft below it.
				if l.idle > LIFT_IDLE and not _in_shaft(l, p):
					l.goal = 0.0
		if not is_equal_approx(l.value, l.goal):
			var span: float = l.hi - l.lo
			l.value = move_toward(l.value, l.goal, LIFT_SPEED * delta / span)
			var eased: float = l.value * l.value * (3.0 - 2.0 * l.value)
			l.body.position.y = lerpf(l.lo, l.hi, eased)
			if is_equal_approx(l.value, l.goal):
				l.wait = 0.0 if not riding else -INF

func _in_shaft(l: Dictionary, p: Vector3) -> bool:
	return absf(p.x - l.x) < SHAFT * 0.5 + 0.6 and absf(p.z - l.z) < SHAFT * 0.5 + 0.6 and p.y > l.lo - 2.0 and p.y < l.body.position.y

# A new Journey run starts with every lift down and every slider at its middle.
func reset() -> void:
	clock = 0.0
	for l in lifts:
		l.value = 0.0
		l.goal = 0.0
		l.wait = 0.0
		l.idle = 0.0
		l.body.position.y = l.lo
	for s in sliders:
		s.body.position = s.origin
