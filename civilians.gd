extends Node3D
# The people who live in a map. They are not fighters: no bot slot, no score, no team. They can be
# hurt and killed, they run from gunfire and they are gone when the map is. A walker's place is a
# function of the match clock, so every machine in a room sees the same street without being told;
# only a death is sent. Fleeing is local to each machine.

const Fighter := preload("res://fighter.gd")
const Builder := preload("res://arena_builder.gd")
const Vehicles := preload("res://arena_vehicles.gd")
const Figure := preload("res://sky/figure_mesh.gd")
const Gore := preload("res://gore.gd")
const Corpse := preload("res://corpse.gd")

const LAYER := 1 << 11          # shots find it; players, bots and vehicles walk through
const SHOW := 60.0              # metres: drawn, and solid to shots
const ANIMATE := 40.0
const HEALTH := 40
const CORPSES := 6
const BODY_TIME := 12.0         # seconds a body stays
const STEP := 0.45              # the most a person on foot steps up or down at once
const HIP := 0.72               # a standing body's hips above its soles
const SEAT_EDGE := 0.25         # from the middle of an ordinary chair to its front edge

var persistent := true
var converted := {}
const STANDING := ["idle", "work", "talk", "phone", "smoke", "dance", "promoter"]
var _body: PhysicsShapeQueryParameters3D
var people: Array = []
var fallen: Array = []
var transit = null              # transit.gd, for commuters
var _shot_heard := 0.0
var _own_clock := 0.0
var stray_limit := 14.0         # metres a fleeing person runs from home; the Zombie Apocalypse raises it
var run_speed := 4.5

# A new match on the same map: everyone is back where they belong.
func reset() -> void:
	converted.clear()
	fallen.clear()
	for p: Person in people:
		p.alive = true
		p.health = HEALTH
		p.basis = Basis(Vector3.UP, p.facing)
		p.corpse = null
		p.strayed = Vector3.ZERO
		p.flee = 0.0
		p.seated = 1.0
		p.visible = true
		p.collision_layer = LAYER
		if p.headless:
			p.headless = false
			if not p.parts.is_empty():
				Gore.restore_head(p.parts)

func dead_numbers() -> Array:
	var out: Array = []
	for p: Person in people:
		if not p.alive and not converted.has(p.number):
			out.append(p.number)
	return out

func _ready() -> void:
	add_to_group("civilians")

class Person extends AnimatableBody3D:
	var hurry := 1.6            # how fast they go back to where they belong
	var doze := 0      # not looked at before this tick: far off and at peace
	var crowd
	var number := 0
	var role := "idle"          # idle, work, dance, walk, commute
	var parts := {}
	var state := {"hold_expression": true}
	var home := Vector3.ZERO
	var facing := 0.0
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var offset := 0.0
	var speed := 1.4
	var alive := true
	var health := HEALTH
	var hours := Vector2.ZERO   # out from this hour to that one; both the same is always
	var fair := false           # goes in when it rains
	var present := true
	var flee := 0.0
	var away := Vector3.ZERO
	var strayed := Vector3.ZERO
	var down := 0.0
	var seat_height := 0.0
	var stool := 0.55           # how far the floor is below the seat
	var rise := 0.0             # from the seated origin up (or down) to the floor
	var pitch := 0.0            # how far the thighs slope down to the floor
	var ground := PackedFloat32Array()   # a walker's floor, metre by metre along the way
	var stood := false          # the spot has been looked at, see _find_feet
	var corpse = null
	var drinking := false
	var seated := 1.0
	var cup: MeshInstance3D
	var pocket_prop: MeshInstance3D
	var breath: MeshInstance3D

	var headless := false

	func civilian_hurt(amount: int, origin: Vector3, head := false) -> void:
		crowd.hurt(self, amount, origin, head)

# Where the match is up to. The host's clock in a room; counted here if there is no match.
func clock() -> float:
	var game = _game()
	if game != null and game.mp != null and game.mp.match_clock > 0.0:
		return game.mp.match_clock
	return _own_clock

func _game():
	var up := get_parent()
	while up != null:
		if "mp" in up and "player" in up:
			return up
		up = up.get_parent()
	return null

func add(role: String, look: Array, at: Vector3, yaw: float, extra: Dictionary = {}) -> Person:
	var p := Person.new()
	p.crowd = self
	p.number = people.size()
	p.name = "Civilian%d" % p.number
	p.role = role
	p.home = at
	p.facing = yaw
	p.a = at
	p.set_meta("look", look)      # what tools/metro_bake.gd needs to put them in the big city
	p.position = at
	p.rotation.y = yaw
	p.sync_to_physics = false
	p.collision_layer = LAYER
	p.collision_mask = 0
	for key in extra:
		p.set(key, extra[key])
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	p.add_child(shape)
	var rig := Node3D.new()
	p.add_child(rig)
	var glow := Fighter.glow_of(look)
	p.parts = Fighter.build(rig, look, Builder.create_material(glow, 0.3, 0.5, glow, 0.75))
	p.parts.gun.visible = false
	if role in ["phone", "smoke"]:
		_pocket_prop(p)
	for mesh: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	people.append(p)
	return p

func _pocket_prop(p: Person) -> void:
	var smoking := p.role == "smoke"
	var prop := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.014, 0.014, 0.083) if smoking else Vector3(0.071, 0.14, 0.012)
	prop.mesh = box
	prop.position = Vector3(0, -0.31, -0.057)
	var tint := Color("ceae79") if smoking else Color("6394ac")
	prop.material_override = Builder.create_material(tint, 0.12, 0.6, tint, 0.22)
	p.parts.r_elbow.add_child(prop)
	p.pocket_prop = prop
	if smoking:
		var breath := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radial_segments = 6
		sphere.rings = 4
		breath.mesh = sphere
		var haze := StandardMaterial3D.new()
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		haze.albedo_color = Color(0.53, 0.49, 0.55, 0.19)
		breath.material_override = haze
		breath.visible = false
		p.add_child(breath)
		p.breath = breath

# seat_top is the middle of the real top of the seat, in the crowd's local coordinates, `stool` how far
# the floor is below it and `edge` how far the seat reaches in front of that middle. They sit near the
# front with their weight on the seat, and their thighs slope until the feet find the floor.
func sit(look: Array, seat_top: Vector3, yaw: float, drinking := false, stool := 0.55, edge := SEAT_EDGE) -> Person:
	var shape := Fighter.proportions(look)
	var flesh: float = 0.1 * maxf(shape.thick, shape.thigh)
	var tall: float = shape.height
	var ahead := 0.13
	var pitch := 0.0
	var lift := flesh
	for i in 4:
		# Raised a little as the thighs slope, so they clear the front edge.
		lift = flesh + ahead * tan(pitch) * 0.6
		pitch = asin(clampf((stool + lift - 0.4 * tall) / 0.32, 0.0, 0.5))
	var forward := Vector3(-sin(yaw), 0, -cos(yaw)) * (edge - ahead)
	var p := add("sit", look, seat_top + forward + Vector3.UP * (lift - HIP), yaw)
	p.set_meta("sit", [look, seat_top, yaw, drinking, stool, edge])
	p.seat_height = seat_top.y
	p.stool = stool
	p.rise = HIP - stool - lift
	p.pitch = pitch
	p.drinking = drinking
	if drinking:
		var cup := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.045
		mesh.bottom_radius = 0.035
		mesh.height = 0.13
		cup.mesh = mesh
		cup.position = Vector3(0, -0.31, -0.02)
		cup.material_override = Builder.create_material(Color(0.5, 0.35, 0.2), 0.2, 0.35)
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.parts.r_elbow.add_child(cup)
		p.cup = cup
	_pose_chair(p)
	_show_pose(p.parts)
	return p

# On a seat with the feet on the floor: vehicles keep their own pose, legs out to the pedals.
static func _pose_chair(p: Person) -> void:
	var parts := p.parts
	Vehicles.pose_seated(parts, false)
	parts.torso.rotation.x = 0.03
	for side in ["l", "r"]:
		var out := -1.0 if side == "l" else 1.0
		parts[side + "_hip"].rotation = Vector3(PI * 0.5 - p.pitch, 0, out * 0.08)
		parts[side + "_knee"].rotation.x = p.pitch - PI * 0.5
		parts[side + "_foot"].rotation.x = 0.0

# The one-piece bodies only move when the joints are copied to their skeleton.
static func _show_pose(parts: Dictionary) -> void:
	if parts.get("anatomy") != null:
		Figure.sync(parts)

# Someone who is not built like a fighter: `shape_it` hangs meshes on the rig. They bob as they go.
func add_creature(role: String, shape_it: Callable, at: Vector3, yaw: float, height: float) -> Person:
	var p := Person.new()
	p.crowd = self
	p.number = people.size()
	p.name = "Civilian%d" % p.number
	p.role = role
	p.home = at
	p.facing = yaw
	p.a = at
	p.position = at
	p.rotation.y = yaw
	p.sync_to_physics = false
	p.collision_layer = LAYER
	p.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = height
	shape.shape = capsule
	shape.position.y = height * 0.5
	p.add_child(shape)
	var rig := Node3D.new()
	p.add_child(rig)
	shape_it.call(rig)
	add_child(p)
	people.append(p)
	return p

# One commuter's pose for this tick, as a pure function of the train state, so
# every machine in a room sees the same commute without a word sent. A person
# waits on the platform, walks aboard while the doors are open, rides in view
# inside the carriage, and steps off at their station on a later visit;
# boarding and alighting alternate by person, so the platform keeps life at
# every stop. Returns {at, yaw, velocity, visible}.
static func _commute_pose(train: Dictionary, a: Vector3, b: Vector3, station: int, number: int, stops: Array) -> Dictionary:
	var n: int = train.n
	var last: int = n if n % 2 == station else n - 1      # last service that called here
	var visit: int = (last - station) / 2                  # which visit to my station that was
	var boarding: bool = (visit + number) % 2 == 0
	# Let people off before the next group boards. Both paths pass through
	# the opening, even for riders waiting well off-axis on the platform.
	var u := 1.0 if boarding else 0.0
	if train.station == station:
		u = clampf((train.waited - 5.0) / 3.9 if boarding else (4.9 - train.waited) / 3.9, 0.0, 1.0)
	var stop := float(stops[station])
	var centre := stop + signf(b.x - stop) * 5.0
	var door := Vector3(centre + clampf((b.x - centre) * 0.48, -1.14, 1.14), a.y, -10.7)
	var length := a.distance_to(door) + door.distance_to(b)
	var distance := length*u
	var on_platform := distance < a.distance_to(door)
	var at := a.move_toward(door,distance) if on_platform else door.move_toward(b,distance-a.distance_to(door))
	var velocity := Vector3.ZERO
	var yaw := PI if u == 1.0 and station == 0 else 0.0
	if u > 0.0 and u < 1.0:
		var dir := (door-a if on_platform else b-door) * (1.0 if boarding else -1.0)
		yaw = atan2(-dir.x,-dir.z)
		velocity = dir.normalized() * length / 3.9
	elif u == 1.0:
		at.x = train.x + (b.x-stop)
	return {"at": at, "yaw": yaw, "velocity": velocity, "visible": true, "aboard": u == 1.0}

# ---------------------------------------------------------------- harm

# A shot to the head is the end of them, and of the head.
func hurt(p: Person, amount: int, origin: Vector3, head := false) -> void:
	alarm(origin if origin != Vector3.ZERO else p.global_position, 30.0)
	if not p.alive or not p.present or amount <= 0:
		return
	p.health -= amount
	if head:
		p.health = 0
	elif p.health > 0:
		return
	kill(p.number, head, origin)
	var game = _game()
	if game != null and game.mp.connected():
		game.mp.send({"t": "civ", "i": p.number, "h": head})

func infect(p: Person) -> void:
	if not p.alive: return
	converted[p.number] = true
	p.alive = false
	p.visible = false
	p.collision_layer = 0

func kill(number: int, head := false, origin := Vector3.ZERO) -> void:
	if number < 0 or number >= people.size() or not people[number].alive:
		return
	var p: Person = people[number]
	p.alive = false
	p.down = 0.0
	p.collision_layer = 0
	if head:
		_behead(p, origin)
	fallen.append(p)
	# Never a growing pile: the oldest goes first.
	while not persistent and fallen.size() > CORPSES:
		var old: Person = fallen.pop_front()
		old.visible = false

func _behead(p: Person, origin: Vector3) -> void:
	p.headless = true
	if not p.parts.is_empty():
		Gore.take_head(p.parts)
	var game = _game()
	if game != null and game.riding != null and game.riding.gore != null and game.riding.gore.is_inside_tree():
		var away: Vector3 = p.global_position - (origin if origin != Vector3.ZERO else game.player.global_position)
		away.y = 0.0
		game.riding.gore.burst_head(p, away.normalized() if away.length() > 0.1 else Vector3.FORWARD)

# A blast: hurt by distance, unless something solid is in the way.
func splash(at: Vector3, radius: float, damage: int) -> void:
	alarm(at, 40.0)
	var space := get_world_3d().direct_space_state
	for p: Person in people:
		var chest := p.global_position + Vector3.UP
		var d := chest.distance_to(at)
		if not p.alive or d >= radius:
			continue
		var wall := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, chest, 1)
		if space.intersect_ray(wall).is_empty():
			hurt(p, int(damage * (1.0 - 0.7 * d / radius)), at)

func alarm(at: Vector3, radius: float) -> void:
	for p: Person in people:
		if not p.alive or p.global_position.distance_to(at) > radius:
			continue
		p.flee = 7.0
		var dir := p.global_position - at
		dir.y = 0.0
		p.away = dir.normalized() if dir.length() > 0.2 else Vector3(1, 0, 0).rotated(Vector3.UP, p.number)


# Something is coming for them (the Zombie Apocalypse): run, for longer than from a shot, and the way
# that is open: of eight bearings away from the threat, the first with no wall in the next 3 m.
func panic(p: Person, at: Vector3, seconds := 9.0) -> bool:
	if not p.alive or p.role == "commute":
		return false
	var fresh := p.flee <= 0.5
	p.flee = maxf(p.flee, seconds)
	var dir := p.global_position - at
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.2 else Vector3(1, 0, 0).rotated(Vector3.UP, p.number)
	var space := get_world_3d().direct_space_state
	var from := p.global_position + Vector3.UP * 0.8
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, PI]:
		var way := dir.rotated(Vector3.UP, turn)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 3.0, 1)).is_empty():
			p.away = way
			return fresh
	p.away = dir
	return fresh

# ---------------------------------------------------------------- living

var _weather

# Some keep hours, and some go in when it rains. Nobody is seen to appear or vanish: it happens far
# off, or behind the camera. A map without weather, or one overrun, has everyone out.
func _come_or_go(p: Person, near: float, camera: Camera3D) -> void:
	if near < 90.0 and (near < 22.0 or camera == null or camera.is_position_in_frustum(p.global_position + Vector3.UP)):
		return
	var game = _game()
	if game == null:
		return
	if not is_instance_valid(_weather):
		_weather = game.arena_root.get_node_or_null("DistrictWeather") if game.arena_root else null
	var out := true
	if _weather != null and not _weather.look.is_empty() and not game.zombie.active:
		var hour: float = _weather.look.hour
		if p.hours.x < p.hours.y:
			out = hour >= p.hours.x and hour < p.hours.y
		elif p.hours.x > p.hours.y:
			out = hour >= p.hours.x or hour < p.hours.y
		if p.fair and float(_weather.look.rain) > 0.25:
			out = false
	if out != p.present:
		p.present = out
		p.visible = out and near < SHOW
		p.collision_layer = LAYER if p.visible else 0

func _physics_process(delta: float) -> void:
	_own_clock += delta
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	_shot_heard -= delta
	var game = _game()
	if game != null and _shot_heard <= 0.0 and Input.is_action_pressed("fire") and game.game_state == "playing":
		_shot_heard = 1.0
		alarm(game.player.global_position, 18.0)
	if persistent and fallen.size() > Gore.KEEP:
		var spare := Gore.oldest_unseen(fallen, camera)
		if spare >= 0:
			(fallen.pop_at(spare) as Person).visible = false
	var t := clock()
	if game != null and not game.mp.civ_dead.is_empty():
		for number in game.mp.civ_dead:
			kill(number, game.mp.civ_headless.has(number))
		game.mp.civ_dead.clear()
		game.mp.civ_headless.clear()
	var now_tick := Engine.get_physics_frames()
	for p: Person in people:
		if not p.alive:
			if not converted.has(p.number): _lie(p, delta)
			continue
		if p.doze > now_tick and p.flee <= 0.0:
			continue
		var turn := p.number + now_tick
		# Out of sight and at peace: looked at eight times a second is enough.
		if not p.visible and turn % 8 and p.flee <= 0.0 and p.role != "commute":
			continue
		var near := p.global_position.distance_to(eye)
		if near > SHOW * 2.0 and not p.visible and p.role != "commute" and p.hours.x == p.hours.y and not p.fair and p.strayed.length() <= 0.05:
			p.doze = now_tick + 24 + p.number % 8
		if (p.hours.x != p.hours.y or p.fair) and (turn / 8) % 8 == 0 and turn % 8 == 0:
			_come_or_go(p, near, camera)
		if not p.present:
			continue
		var show := near < SHOW
		var velocity := Vector3.ZERO
		if p.flee > 0.0 and p.role == "commute":
			# A flee offset would carry over onto the moving train, dragging
			# passengers through walls. Duck in place on the boarding route.
			p.flee -= delta
		elif p.flee > 0.0:
			velocity = _run(p, delta)
		elif p.strayed.length() > 0.05:
			velocity = _return(p, delta)
		if not p.stood and near < SHOW * 1.5 and Engine.get_physics_frames() > 2:
			p.stood = true
			if p.role in STANDING:
				_find_feet(p)
		var at := p.home
		var yaw := p.facing
		if p.role == "walk":
			var length := p.a.distance_to(p.b)
			var u := fposmod(p.offset + t * p.speed / maxf(length, 1.0), 2.0)
			at = p.a.lerp(p.b, u if u < 1.0 else 2.0 - u)
			if near < SHOW * 1.5 and p.ground.is_empty() and Engine.get_physics_frames() > 2:
				_survey(p)
			if not p.ground.is_empty():
				var along := (u if u < 1.0 else 2.0 - u) * (p.ground.size() - 1)
				var k := mini(int(along), p.ground.size() - 2)
				at.y = lerpf(p.ground[k], p.ground[k + 1], along - k)
			var dir := (p.b - p.a) * (1.0 if u < 1.0 else -1.0)
			yaw = atan2(-dir.x, -dir.z)
			if velocity == Vector3.ZERO:
				velocity = dir.normalized() * p.speed
		elif p.role == "commute" and transit != null:
			# Waits, walks aboard while the doors are open, rides inside the carriage
			# and steps off here on a later service (the schedule in _commute_pose).
			var train: Dictionary = transit.state(t)
			var pose: Dictionary = _commute_pose(train, p.a, p.b, int(p.offset), p.number, transit.stops)
			at = pose.at
			yaw = pose.yaw
			velocity = pose.velocity
			near = at.distance_to(eye)
			show = near < SHOW and pose.visible
		if velocity != Vector3.ZERO and p.flee > 0.0:
			yaw = atan2(-velocity.x, -velocity.z)
		# Toggling visibility and the collision layer reaches the physics server; only do it
		# when the state actually changes.
		if p.visible != show:
			p.visible = show
			p.collision_layer = LAYER if show else 0
		# A seated person's origin is lowered to the stool; rise before moving away.
		if p.role == "sit":
			var target := 1.0 if p.flee <= 0.0 and p.strayed.length() < 0.05 else 0.0
			p.seated = move_toward(p.seated, target, delta * 2.5)
			at.y += p.rise * (1.0 - p.seated)   # onto the floor, not onto the stool
		var target := at + p.strayed
		if p.position != target:
			p.position = target
		if p.rotation.y != yaw:
			p.rotation.y = yaw
		# Anyone on the move is animated as far as they can be seen: a slide is worse than a cost.
		if not p.visible or (near > ANIMATE and velocity == Vector3.ZERO):
			continue
		# Nobody behind the camera is posed, and the further off the fewer poses a second.
		var every := 1 if near < 14.0 else (2 if near < 28.0 else 3)
		if turn % every or (near > 4.0 and camera != null and not camera.is_position_in_frustum(p.global_position + Vector3.UP) \
				and not camera.is_position_in_frustum(p.global_position + Vector3.UP * 0.1)):
			continue
		var pace := delta * every
		if p.parts.is_empty():
			var moving := velocity != Vector3.ZERO
			p.position.y += absf(sin(t * (9.0 if moving else 1.6) + p.number)) * (0.08 if moving else 0.015)
			continue
		if is_instance_valid(p.cup):
			p.cup.visible = p.flee <= 0.0 and p.strayed.length() < 0.05
		if p.role == "sit" and p.seated > 0.0:
			_pose_chair(p)
			if p.drinking:
				p.parts.r_shoulder.rotation.x = 0.55 + 0.4 * maxf(0.0, sin(t * 0.6 + p.number))
				p.parts.r_elbow.rotation.x = 1.3
			# Blend the limbs toward standing as the body rises.
			for side in ["l", "r"]:
				p.parts[side + "_hip"].rotation.x *= p.seated
				p.parts[side + "_knee"].rotation.x *= p.seated
		elif p.role == "work" and p.flee <= 0.0 and velocity == Vector3.ZERO:
			_work(p, t, pace)
		elif p.role == "dance" and p.flee <= 0.0 and velocity == Vector3.ZERO:
			_dance(p, t, pace)
		else:
			Fighter.animate(p.parts, p.state, velocity, pace, 0.0)
			p.parts.r_elbow.rotation.x = p.parts.l_elbow.rotation.x   # no gun to hold up
		if p.role == "commute" and p.flee > 0.0:
			var duck := minf(1.0, p.flee * 3.0)
			p.parts.torso.rotation.x = -0.56 * duck
			p.parts.head.rotation.x = -0.25 * duck
			p.parts.l_shoulder.rotation.x = 1.48 * duck
			p.parts.r_shoulder.rotation.x = 1.48 * duck
		if p.role in ["promoter", "talk"] and p.flee <= 0.0 and velocity == Vector3.ZERO:
			var phase := fposmod(t + p.number * 2.33, 7.8)
			var beat := smoothstep(0.0, 0.6, phase) * (1.0 - smoothstep(2.1, 2.9, phase))
			var wave := p.role == "promoter"
			p.parts.r_shoulder.rotation.x = beat * (1.5 if wave else 0.46)
			p.parts.r_shoulder.rotation.z = beat * (0.35 + sin(phase * 6.0) * 0.24)
			p.parts.r_elbow.rotation.x = beat * (1.1 if wave else 0.84 + 0.25 * sin(phase * 4.2))
		if is_instance_valid(p.pocket_prop):
			_pocket_pose(p, t, velocity == Vector3.ZERO and p.flee <= 0.0)
		_show_pose(p.parts)

func _pocket_pose(p: Person, t: float, at_ease: bool) -> void:
	p.pocket_prop.visible = at_ease
	var phase := fposmod(t + p.number * 1.83, 9.7)
	if is_instance_valid(p.breath):
		var exhale := clampf((phase - 2.5) / 1.3, 0.0, 1.0)
		p.breath.visible = at_ease and exhale > 0.0 and exhale < 1.0
		p.breath.position = Vector3(exhale * 0.12, 1.52 + exhale * 0.52, -0.16 - exhale * 0.51)
		p.breath.scale = Vector3(0.09, 0.055, 0.08) * (0.25 + exhale)
	if not at_ease:
		return
	var lift := smoothstep(0.25, 0.88, phase) * (1.0 - smoothstep(2.08, 2.65, phase))
	if p.role == "smoke":
		p.parts.r_shoulder.rotation.x = lerpf(0.20, 1.10, lift)
		p.parts.r_elbow.rotation.x = lerpf(0.23, 1.64, lift)
	else:
		p.parts.r_shoulder.rotation.x = 0.47 + 0.13 * lift
		p.parts.r_elbow.rotation.x = 1.26 + 0.10 * lift

# Straight away from the noise, stopping at whatever is in the road.
func _run(p: Person, delta: float) -> Vector3:
	p.flee -= delta
	var step := p.away * run_speed * delta
	var from := p.global_position + Vector3.UP * 0.8
	var space := get_world_3d().direct_space_state
	var ahead := PhysicsRayQueryParameters3D.create(from, from + p.away * 1.0, 1)
	var floor_below := PhysicsRayQueryParameters3D.create(from + step, from + step + Vector3.DOWN * 1.4, 1)
	if Vector2(p.strayed.x, p.strayed.z).length() >= stray_limit or not space.intersect_ray(ahead).is_empty() or space.intersect_ray(floor_below).is_empty():
		return Vector3.ZERO
	var remaining := maxf(0.0, stray_limit - p.strayed.length())
	step = step.limit_length(remaining)
	p.strayed += step
	# Up and down with the ground under the feet.
	var under := Corpse.ground(space, p.global_position + step, STEP, 0.6 + STEP)
	if not under.is_empty():
		p.strayed.y += clampf(under.position.y - p.global_position.y, -3.0 * delta, 3.0 * delta)
	return step / delta if delta > 0.0 else Vector3.ZERO

# Back to where they were, over whatever ground lies between.
func _return(p: Person, delta: float) -> Vector3:
	var flat := Vector3(p.strayed.x, 0, p.strayed.z)
	if flat.length() < 0.05:
		p.strayed = Vector3.ZERO
		return Vector3.ZERO
	var back := -flat.normalized() * minf(flat.length(), p.hurry * delta)
	p.strayed += back
	if absf(p.strayed.y) > 0.02 or flat.length() > 1.0:
		var under := Corpse.ground(get_world_3d().direct_space_state, p.global_position + back, STEP, 0.6 + STEP)
		if not under.is_empty():
			p.strayed.y += clampf(under.position.y - p.global_position.y, -3.0 * delta, 3.0 * delta)
	return back / delta

# The floor along a walk, from the solid world, so nobody wades through a slope or walks over a dip.
# It follows from the end: a table or a crate beside the line is not a step up. Every machine has the
# same walls, so they all walk alike.
func _survey(p: Person) -> void:
	var space := get_world_3d().direct_space_state
	var count := maxi(2, int(p.a.distance_to(p.b) / 0.5) + 1)
	var on := p.a.y
	var levels := PackedFloat32Array()
	# The longest stretch with nothing solid standing in it is the way they walk.
	var best := Vector2i(0, 0)
	var start := -1
	for i in count:
		var spot := p.a.lerp(p.b, float(i) / (count - 1))
		var line := spot.y
		spot.y = on
		var under := Corpse.ground(space, to_global(spot), STEP, 1.2)
		var level: float = to_local(under.position).y if not under.is_empty() else line
		# Paint, matting and kerbs are drawn a little above the slab they lie on, and have no solid
		# of their own: a map that says where the feet go knows better than the slab does.
		on = line if absf(level - line) < 0.12 else level
		levels.append(on)
		if not _room(space, Vector3(spot.x, on, spot.z)):
			start = -1
			continue
		if start < 0:
			start = i
		if i - start > best.y - best.x:
			best = Vector2i(start, i)
	if best.y - best.x < 3:
		best = Vector2i(0, count - 1)
	var from := p.a
	var to := p.b
	p.a = from.lerp(to, float(best.x) / (count - 1))
	p.b = from.lerp(to, float(best.y) / (count - 1))
	p.ground = levels.slice(best.x, best.y + 1)

# Whether a body fits here, above anything low enough to step over.
func _room(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	if _body == null:
		_body = PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.2
		capsule.height = 1.1
		_body.shape = capsule
		_body.collision_mask = Corpse.SOLID
	_body.transform = Transform3D(Basis.IDENTITY, to_global(feet + Vector3.UP * 1.05))
	for hit in space.intersect_shape(_body, 4):
		if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
			return false
	return true

# A map says about where somebody stands. If that is inside a crate, or under or over the floor,
# they take the nearest place on the same floor that is not.
func _find_feet(p: Person) -> void:
	var space := get_world_3d().direct_space_state
	for ring in 13:
		for k in (1 if ring == 0 else 8):
			# In front of them first: the thing they stand at is usually what they stand in.
			var way := Vector3.BACK.rotated(Vector3.UP, p.facing + (float(k + 1) / 2.0 if k % 2 else -float(k) / 2.0) * PI / 4.0)
			var spot := p.home + way * ring * 0.25
			var under := Corpse.ground(space, to_global(spot), STEP + 0.05, 0.6)
			if under.is_empty():
				continue
			var level := to_local(under.position).y
			spot.y = p.home.y if absf(level - p.home.y) < 0.12 else level
			if _room(space, spot):
				p.home = spot
				return

func _lie(p: Person, delta: float) -> void:
	p.down += delta
	if p.corpse == null:
		# Out of the chair first, onto the floor in front of it.
		if p.role == "sit" and p.seated > 0.5:
			p.position += Vector3(-sin(p.rotation.y), p.rise, -cos(p.rotation.y)) * Vector3(0.3, 1.0, 0.3)
		p.corpse = Corpse.new(p)
		if not p.parts.is_empty():
			_limp(p)
	if not p.corpse.settled:
		p.corpse.step(delta)
	var camera := get_viewport().get_camera_3d()
	var show: bool = not p.corpse.lost and fallen.has(p) \
		and (camera == null or camera.global_position.distance_to(p.global_position) < SHOW * 1.5)
	if not persistent and p.down > BODY_TIME:
		show = false
		fallen.erase(p)
	if p.visible != show:
		p.visible = show

# No longer sitting, waving or walking: the limbs lie loose.
func _limp(p: Person) -> void:
	var parts := p.parts
	Fighter.animate(parts, {}, Vector3.ZERO, 0.016, 0.0)
	parts.torso.rotation = Vector3.ZERO
	for side in ["l", "r"]:
		var out := -1.0 if side == "l" else 1.0
		var loose := sin(p.number * 2.1 + out)
		parts[side + "_hip"].rotation = Vector3(0.12 * loose, 0, out * (0.12 + 0.08 * loose))
		parts[side + "_knee"].rotation.x = -0.25 - 0.2 * loose
		parts[side + "_shoulder"].rotation = Vector3(0.5 * loose, 0, out * (0.55 + 0.3 * loose))
		parts[side + "_elbow"].rotation.x = 0.35
	for prop in [p.cup, p.pocket_prop, p.breath]:
		if is_instance_valid(prop):
			prop.visible = false
	_show_pose(parts)

func _dance(p: Person, t: float, delta: float) -> void:
	var parts: Dictionary = p.parts
	if p.has_meta("nightlife"):
		_floor_dance(p, t, delta)
		return
	var beat := t * 4.2 + p.number * 1.7
	Fighter.secondary(parts, p.state, Vector3.ZERO, delta, 0.0)
	p.position = p.home + Vector3(sin(beat * 0.5) * 0.18, absf(sin(beat)) * 0.07, 0)
	p.rotation.y = p.facing + sin(beat * 0.25) * 0.45
	parts.torso.rotation.z = sin(beat * 0.5) * 0.12
	parts.head.rotation.z = -sin(beat * 0.5) * 0.1
	for side in ["l", "r"]:
		var k := 1.0 if side == "l" else -1.0
		var wave := sin(beat * 0.5 + k)
		parts[side + "_shoulder"].rotation = Vector3(1.5 + wave * 0.9, 0, k * -0.35)
		parts[side + "_elbow"].rotation.x = 0.8 + 0.5 * sin(beat + k)
		parts[side + "_hip"].rotation.x = 0.14 * maxf(0.0, sin(beat) * k)
		parts[side + "_knee"].rotation.x = -0.28 * maxf(0.0, sin(beat) * k)

# Two steps per second, with alternate leads and a slower shoulder roll.
func _floor_dance(p: Person, t: float, delta: float) -> void:
	var parts := p.parts
	Fighter.secondary(parts, p.state, Vector3.ZERO, delta, 0.0)
	var style := p.number % 4
	var beat := TAU * t + (p.number % 2) * PI + sin(p.number * 4.1) * 0.38
	var sway := sin(beat)
	var bounce := 0.5 + 0.5 * cos(beat * 2.0)
	var roll := sin(beat * 0.5 + p.number)
	p.position = p.home + Vector3(0.13 * sway, -0.045 * bounce, 0).rotated(Vector3.UP, p.facing)
	p.rotation.y = p.facing + roll * 0.32
	parts.torso.rotation = Vector3(-0.12 * bounce, 0.18 * sway, 0.14 * sway)
	parts.head.rotation = Vector3(-0.2 * bounce, -0.12 * roll, -0.08 * sway)
	for side in ["l", "r"]:
		var k := 1.0 if side == "l" else -1.0
		var lift := maxf(0.0, sway * k)
		var arm := 0.45 + 0.38 * k * sway
		match style:
			1: arm = 1.9 + 0.55 * bounce + k * roll * 0.3
			2: arm = 2.1 + 0.6 * bounce if k > 0 else 0.45
			3: arm = 0.9 + k * roll * 0.7
		parts[side + "_shoulder"].rotation = Vector3(arm, k * roll * 0.26, -k * (0.38 + 0.22 * sway))
		parts[side + "_elbow"].rotation.x = 0.88 + 0.42 * sin(beat + k)
		parts[side + "_hip"].rotation.x = 0.3 * bounce + 0.41 * lift
		parts[side + "_knee"].rotation.x = -0.6 * bounce - 0.55 * lift

# Small repeated counter/workbench gestures, phased by stable civilian number.
func _work(p: Person, t: float, delta: float) -> void:
	Fighter.animate(p.parts, p.state, Vector3.ZERO, delta, 0.0)
	var phase := t * 1.4 + p.number * 1.7
	p.parts.r_shoulder.rotation.x = 0.65 + 0.22 * sin(phase)
	p.parts.r_elbow.rotation.x = 0.9 + 0.2 * sin(phase * 0.5)
	p.parts.l_shoulder.rotation.x = 0.4 + 0.12 * sin(phase + 1.0)
	p.parts.l_elbow.rotation.x = 0.7
