extends RefCounted
# How a body comes to rest. Whoever dies on their feet, in the air, on a stair or in a chair falls to
# whatever solid, still thing is below, tips over on the way and ends up lying along it. Used for
# civilians and for the bodies fighters and zombies leave behind; cosmetic, so each machine works it
# out for itself.

const GRAVITY := 18.0
const LENGTH := 1.55           # metres from the feet to the back of the head
const THICK := 0.17            # the middle of a lying body above what it lies on
const TIP := 0.55              # seconds to go over
const DROP := 0.45             # a head may hang this far lower than the feet, and no more
const DEEP := 90.0
const SOLID := 1 | (1 << 8)

var body: Node3D
var wait := 0.0                # seconds upright before the knees go
var lying := false             # already on its side: it drops, but is not tipped again
var settled := false
var lost := false              # nothing below it: it fell out of the map
var age := 0.0

var _speed := 0.0
var _floor := -INF             # where the origin comes to rest
var _from := Basis.IDENTITY
var _to := Basis.IDENTITY
var _planned := false

func _init(who: Node3D, delay := 0.0) -> void:
	body = who
	wait = delay

# The first thing below (or along) that will still be there later: not a fighter, a vehicle or a lift.
static func still(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID)
	for i in 6:
		var found := space.intersect_ray(query)
		if found.is_empty() or (found.collider is StaticBody3D and not found.collider is AnimatableBody3D):
			return found
		query.exclude = query.exclude + [found.rid]
	return {}

static func ground(space: PhysicsDirectSpaceState3D, at: Vector3, up := 0.6, down := DEEP) -> Dictionary:
	return still(space, at + Vector3.UP * up, at + Vector3.DOWN * down)

func _plan(space: PhysicsDirectSpaceState3D) -> void:
	_planned = true
	_from = body.global_basis.orthonormalized()
	_to = _from
	var at := body.global_position
	var under := ground(space, at)
	if under.is_empty():
		return
	var feet: Vector3 = under.position
	_floor = feet.y
	if lying:
		return
	# Which way to go over: forward if there is room, else the nearest way round that has it.
	var ahead := -_from.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	var best := INF
	var along := ahead
	var lift := 0.0
	for k in 8:
		var turn := (float(k + 1) / 2.0 if k % 2 else -float(k) / 2.0) * PI / 4.0
		var way := ahead.rotated(Vector3.UP, turn)
		var cost := absf(turn) * 0.1
		var tip := feet + way * LENGTH
		var knee := Vector3.UP * 0.4
		# A slope is not a wall: look along the ground, not along the horizon.
		var landing := ground(space, tip, 1.0, 1.0 + DROP)
		var reach: Vector3 = landing.position if not landing.is_empty() else tip
		if not still(space, feet + knee, reach + knee).is_empty():
			cost += 10.0
		if landing.is_empty():
			cost += 4.0
		else:
			cost += absf(reach.y - feet.y) * 0.3
		var middle := ground(space, (feet + reach) * 0.5, 0.9, 1.4)
		var hump := 0.0
		if not middle.is_empty():
			hump = maxf(0.0, middle.position.y - (feet.y + reach.y) * 0.5)
			cost += hump * 3.0
		if cost < best:
			best = cost
			along = (reach - feet).normalized()
			lift = hump
	# Lie along the ground both ways, face down.
	var across := along.cross(Vector3.UP).normalized()
	var mid := feet + along * LENGTH * 0.5
	var left := ground(space, mid - across * 0.3, 0.5, 0.9)
	var right := ground(space, mid + across * 0.3, 0.5, 0.9)
	var side := across
	if not left.is_empty() and not right.is_empty() and absf(left.position.y - right.position.y) < 0.5:
		side = (right.position - left.position).normalized()
	var normal := side.cross(along).normalized()
	_to = Basis(along.cross(normal).normalized(), along, normal)
	_floor = feet.y + lift + THICK * normal.y

func step(delta: float) -> void:
	if settled or not is_instance_valid(body) or not body.is_inside_tree():
		return
	if not _planned:
		_plan(body.get_world_3d().direct_space_state)
	age += delta
	var scale := body.scale
	var fall := clampf((age - wait) / TIP, 0.0, 1.0)
	var at := body.global_position
	_speed += GRAVITY * delta
	# While it tips on the spot the feet stay down and the body comes to its own thickness.
	var rest := _floor - THICK * (1.0 - fall) if not lying else _floor
	if at.y - _speed * delta <= rest:
		at.y = move_toward(at.y, rest, maxf(_speed, 2.0) * delta) if at.y > rest else rest
		_speed = 0.0
	else:
		at.y -= _speed * delta
	body.global_transform = Transform3D(_from.slerp(_to, fall * fall).scaled_local(scale), at)
	if fall >= 1.0 and absf(at.y - _floor) < 0.005:
		settled = true
	elif age > 6.0:
		settled = true
		lost = at.y > _floor + 0.05
