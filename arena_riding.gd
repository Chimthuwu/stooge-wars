extends Node
# Riding the arena vehicles: getting in and out, the seat cameras, the driver's cannon, damage,
# the bots that drive, and keeping every machine in a room agreeing about who sits where.
#
# The vehicles themselves (looks, hover physics, seats, wrecks, respawns) are arena_vehicles.gd. This
# file is the glue between them and the game: game.gd calls in through a few hooks and nothing else
# in the game needs to know what a vehicle is.
#
# Authority, the same as the rest of the game (mp.gd): the host decides who sits in which seat and
# how much health a vehicle has; whoever drives a vehicle simulates it (the host simulates the empty
# ones and the ones its bots drive) and sends its transform; everyone else only draws it.

const VEHICLES_PATH := "res://arena_vehicles.gd"
const Fighter := preload("res://fighter.gd")
const Navigation := preload("res://arena_navigation.gd")

const REACH := 4.5            # how close you must stand to a seat to take it
const SEND_EVERY := 0.05      # transform updates from the machine that simulates a vehicle
const REST_EVERY := 1.0       # ...and how often for one that is standing still
const BAIL_HOP := 6.0         # upward speed when you jump out of a moving vehicle
const BOOST_FOV := 17.0       # how far the view opens up while the boost is lit
const BOT_PACE := 30.0
const CHASE := {"car": [7.5, 2.4], "bike": [5.2, 1.7]}   # chase camera distance and height above the eye
const GUN := {"car": [0.12, 16, 220.0], "bike": [0.10, 12, 200.0]}   # driver cannon: seconds a shot, damage, range
const ENTER_CHECK := 9.0      # the host's limit on how far a requester may stand from a vehicle

const Gore := preload("res://gore.gd")
const Playground := preload("res://vehicle_playground.gd")
const MapCatalog := preload("res://map_catalog.gd")
const RUNOVER_SPEED := 9.0   # m/s: slower than this a vehicle only shoves
const BLAST_REACH := 8.0     # how far a vehicle going up hurts

var game
var gore
var _struck := {}            # body -> seconds before it can be run over again
var mp
var manager = null          # arena_vehicles.gd for the arena being played, or null
var ride = null             # the vehicle you sit in
var seat := -1
var third_person := true
var gun_wait := 0.0
var last_yaw := 0.0
var rig: Node3D             # your own body, drawn in the seat for the chase camera
var rig_parts := {}
var sent := {}              # vid -> [seconds until the next update, the state last sent]
var seated_peers := {}      # fighter id -> vid it was last drawn in (so collision is restored on leaving)
var bot_plans := {}         # bot id -> {"wait": s, "route": [], "route_wait": s, "leave": s}
var hint := ""              # what the HUD offers on foot beside a free seat
var hint_wait := 0.0

func _init(owner_game) -> void:
	game = owner_game
	mp = owner_game.mp
	name = "Riding"
	process_physics_priority = -1   # look for people ahead before the hull touches them

# Blood is for every map, not just the ones with vehicles; it lives beside this.
func _ready() -> void:
	gore = Gore.new()
	gore.game = game
	game.add_child.call_deferred(gore)

func _clean_up() -> void:
	_struck.clear()
	if gore != null and gore.is_inside_tree():
		gore.clear()

# Whoever is in the way of a moving vehicle with a driver. The machine driving it decides.
func _physics_process(delta: float) -> void:
	for key in _struck.keys():
		_struck[key] -= delta
		if _struck[key] <= 0.0:
			_struck.erase(key)
	if not active() or not game.game_state in ["playing", "paused"]:
		return
	for vehicle in manager.all():
		var driver := int(vehicle.seats[0]["occupant"])
		var speed: float = vehicle.velocity.length()
		if not vehicle.alive or not vehicle.local_control or driver == 0 or speed < RUNOVER_SPEED:
			continue
		var harm := int(clampf((speed - 6.0) * 12.0, 30.0, 1000.0))
		for id in mp.fighters():
			if id != driver and mp.hostile(driver, id) and manager.seat_of(id).is_empty():
				_run_down(vehicle, mp.body_of(id), driver, harm)
		if game.zombie.active:
			for z in game.zombie.actors.values():
				if z.alive and _run_down(vehicle,z,driver,harm):
					# A body under the wheels costs way and metal; a big one is a wall.
					var big: bool = z.kind_name in ["brute", "bloater", "giant"]
					vehicle.velocity *= 0.55 if big else 0.9
					hit(vehicle, 45.0 if big else 7.0, 0, z.global_position)
		if game.arena_info.has("wildlife"):
			for animal in game.arena_info.wildlife.animals:
				if animal.alive: _run_down(vehicle, animal, driver, harm)
		for crowd in get_tree().get_nodes_in_group("civilians"):
			for person in crowd.people:
				if person.alive and person.visible:
					_run_down(vehicle, person, driver, harm)

func _run_down(vehicle, body, driver: int, harm: int) -> bool:
	if body == null or not is_instance_valid(body) or _struck.has(body):
		return false
	var local: Vector3 = vehicle.global_transform.affine_inverse() * (body.global_position + Vector3.UP * 0.9)
	var half: Vector3 = vehicle.spec["half"]
	var ahead: float = half.z + 0.5 + vehicle.velocity.length() * 0.05
	if absf(local.x) > half.x + 0.55 or absf(local.y) > 1.7 or absf(local.z) > ahead:
		return false
	_struck[body] = 0.8
	game._play_cue_3d("gore", body.global_position)
	mp.hurt(driver, body, harm, vehicle.global_position)
	return true

# A vehicle going up takes the neighbourhood with it (and can set off the next one).
func _blast(at: Vector3, by: int, occupants: Array) -> void:
	if not active() or (mp.connected() and not mp.authority()):
		return
	var from := maxi(by, 0)
	for id in mp.fighters():
		var body = mp.body_of(id)
		if body == null or occupants.has(id) or (from > 0 and id != from and not mp.hostile(from, id)):
			continue
		var d: float = at.distance_to(body.global_position + Vector3.UP * 0.9)
		if d < BLAST_REACH:
			mp.hurt(from, body, int(lerpf(170.0, 35.0, d / BLAST_REACH)), at)
	for crowd in get_tree().get_nodes_in_group("civilians"):
		crowd.splash(at, BLAST_REACH, 120)
	if game.zombie.active: game.zombie.splash(at,BLAST_REACH,120)
	if game.arena_info.has("wildlife"): game.arena_info.wildlife.splash(at, BLAST_REACH, 120)
	splash(at, 6.0, 130.0, from)

# ---------------------------------------------------------------- arena lifetime

# Called by game._build_arena with the new arena's info.
func build(info: Dictionary) -> void:
	forget()
	if not info.has("vehicle_spawns") or info.vehicle_spawns.is_empty() or not game._vehicles_wanted(game.arena_choice):
		return
	if not ResourceLoader.exists(VEHICLES_PATH):
		push_warning("Vehicles are missing from this build")
		return
	manager = load(VEHICLES_PATH).new()
	manager.name = "Vehicles"
	game.arena_root.add_child(manager)
	var traffic=preload("traffic_director.gd").new()
	game.arena_root.add_child(traffic)
	traffic.process_physics_priority=-2
	manager.setup(game, traffic.prepare(game,info))
	traffic.attach(manager)
	info.traffic=traffic
	if info.has("civil_traffic"):
		traffic.civil = preload("civil_traffic.gd").new()
		traffic.civil.name = "CivilTraffic"
		game.arena_root.add_child(traffic.civil)
		traffic.civil.setup(game, info.civil_traffic)
	var wrecks=preload("wrecks.gd").new()
	game.arena_root.add_child(wrecks)
	wrecks.game=game
	info.wrecks=wrecks
	manager.destroyed.connect(_destroyed)
	manager.respawned.connect(_respawned)
	var look: String = {MapCatalog.DUSTBOWL: "dustbowl", MapCatalog.LOWLINE: "lowline", MapCatalog.BLACKWATER_LOCK: "blackwater", MapCatalog.VICE_DISTRICT: "vice"}.get(game.arena_choice, "")
	if look != "":
		var playground := Playground.new()
		playground.name = "Playground"
		playground.game = game
		playground.manager = manager
		playground.info = info
		playground.look = look
		game.arena_root.add_child(playground)
	_update_control()

# The arena is going away: let go of it without touching it.
func forget() -> void:
	if ride:
		_alight_to(game.player.global_position + Vector3.UP * 0.5)
	manager = null
	ride = null
	seat = -1
	sent.clear()
	seated_peers.clear()
	bot_plans.clear()
	_clean_up()

# A match starts (or starts again): everyone on foot, every vehicle back at its spawn.
func reset() -> void:
	leave_now()
	bot_plans.clear()
	_clean_up()
	if manager:
		if manager.has_method("reset_all"):
			manager.reset_all()
		else:
			manager.clear()
		_occupancy_changed()

func active() -> bool:
	return manager != null and is_instance_valid(manager)

func riding() -> bool:
	return ride != null and is_instance_valid(ride)

static func is_vehicle(body) -> bool:
	return body is Node and is_instance_valid(body) and (body as Node).is_in_group("arena_vehicle")

# ---------------------------------------------------------------- you

# The use key: get in the nearest free seat, or get out.
func use() -> void:
	if not active():
		return
	# In a race you stay in your seat; the key puts you back on the road instead.
	if game.race.active:
		if riding():
			game.race.request_recover(mp.me())
		return
	if riding():
		leave()
		return
	var found: Dictionary = manager.nearest_seat(game.player.global_position, REACH)
	if found.is_empty():
		return
	_request(found.vehicle.vid, found.seat)

# The seat key: the next free seat in the same vehicle.
func change_seat() -> void:
	if game.race.active:
		return
	if not riding():
		return
	var count: int = ride.seats.size()
	for step in range(1, count):
		var next := (seat + step) % count
		if int(ride.seats[next].occupant) == 0:
			_request(ride.vid, next)
			return
	game._feedback("NO FREE SEAT", 1.2, 1)

func toggle_camera() -> void:
	if riding():
		third_person = not third_person

func leave() -> void:
	if not riding():
		return
	var motion: Vector3 = ride.velocity
	var moving := motion.length() > 8.0
	var spot: Vector3 = ride.safe_exit(seat)
	if spot == Vector3.INF:
		if not moving:
			game._feedback("NO ROOM TO GET OUT HERE", 1.2, 2)
			return
		# Off a ramp or mid-flight there is no ground beside it: out over the roof.
		spot = ride.global_position + Vector3.UP * 2.2
	var vid: int = ride.vid
	_alight_to(spot)
	if moving:
		# You keep most of its speed and the vehicle carries on without you.
		game.player.velocity = Vector3(motion.x * 0.8, maxf(motion.y, 0.0) + BAIL_HOP, motion.z * 0.8)
		game.air_momentum = true
	manager.vacate(mp.me())
	if mp.connected() and not mp.authority():
		_send({"t": "vl", "v": vid})
	else:
		_occupancy_changed()

# Out at once, wherever you are (death, respawn, a restart, the end of a match).
# `tell` false: only this machine steps out, because the cars themselves are being replaced.
func leave_now(tell: bool = true) -> void:
	if not riding():
		ride = null
		seat = -1
		return
	var spot: Vector3 = ride.safe_exit(seat)
	_alight_to(spot if spot != Vector3.INF else ride.global_position + Vector3.UP * 2.0)
	if active() and tell:
		manager.vacate(mp.me())
		if mp.connected() and not mp.authority():
			_send({"t": "vl", "v": -1})
		else:
			_occupancy_changed()

func _request(vid: int, wanted_seat: int) -> void:
	if mp.connected() and not mp.authority():
		_send({"t": "ve", "v": vid, "s": wanted_seat})
		return
	if _seat_for(mp.me(), vid, wanted_seat):
		_occupancy_changed()

# The host's rule for anyone taking a seat: the vehicle is alive, the seat is free, and a person
# already sitting somewhere moves (their old seat is freed only when the new one is theirs).
func _seat_for(fighter: int, vid: int, wanted_seat: int) -> bool:
	var vehicle = manager.by_id(vid)
	if vehicle == null or not vehicle.alive or wanted_seat < 0 or wanted_seat >= vehicle.seats.size():
		return false
	if int(vehicle.seats[wanted_seat].occupant) != 0:
		return false
	var was: Array = manager.seat_of(fighter)
	manager.vacate(fighter)
	if manager.occupy(vid, wanted_seat, fighter):
		if wanted_seat==0 and game.arena_info.has("traffic"): game.arena_info.traffic.abandon(vid)
		return true
	if not was.is_empty():
		manager.occupy(was[0], was[1], fighter)
	return false

func _board(vehicle, wanted_seat: int) -> void:
	var switching: bool = ride == vehicle
	if riding() and not switching:
		_alight_to(ride.global_position + Vector3.UP * 2.0)
	game._release_grapple()
	ride = vehicle
	seat = wanted_seat
	var player: CharacterBody3D = game.player
	player.velocity = Vector3.ZERO
	# In the car you are behind its panels: shots hit the car. On the bike you are out in the open.
	if vehicle.kind == "bike":
		player.collision_layer = 1
	else:
		player.collision_layer = 0
	player.collision_mask = 0
	# The vehicle and you stop colliding, and its hover probes look through you.
	vehicle.attach_body(wanted_seat, player)
	third_person = seat == 0
	last_yaw = vehicle.global_rotation.y
	if not switching:
		player.rotation.y = vehicle.global_rotation.y
		game.camera.rotation.x = -0.12
	_make_rig()
	_update_control()
	var role := "DRIVING" if seat == 0 else ("GUNNER" if seat == 2 else "PASSENGER")
	var keys := "%s GET OUT  •  %s SEAT  •  %s CAMERA" % [_key("use"), _key("seat"), _key("camera")]
	if game.race.active:
		player.collision_layer = 0   # a racer is hit through the car, on the bike too
		game._feedback("W/S GO AND BRAKE  •  A/D STEER  •  %s DRIFT  •  %s BOOST  •  %s BACK ON THE ROAD" % [_key("jump"), _key("sprint"), _key("use")], 5.0, 2)
	elif seat == 0:
		var fly := "  •  %s DRIFT (EVEN IN THE AIR)  •  RIGHT CLICK FLY (%s DOWN)  •  IN AIR %s + W A S D FLIP" % [_key("jump"), _key("crouch"), _key("crouch")]
		game._feedback("%s  •  W/S GO AND BRAKE  •  A/D STEER  •  %s BOOST%s  •  FIRE CANNON  •  %s" % [role, _key("sprint"), fly, keys], 4.0, 2)
	else:
		game._feedback("%s  •  YOUR GUNS WORK FROM HERE  •  %s" % [role, keys], 3.0, 2)

func _alight_to(spot: Vector3) -> void:
	var player: CharacterBody3D = game.player
	if riding():
		ride.detach_body(seat)
		ride.remove_collision_exception_with(player)
		player.remove_collision_exception_with(ride)
	ride = null
	seat = -1
	# Feet on the ground with the collision back on: never left floating or collisionless.
	player.global_position = spot
	player.collision_layer = 1
	player.collision_mask = 1
	player.velocity = Vector3.ZERO
	game.camera.position = Vector3(0, game.STAND_EYE, 0)
	game.camera.rotation.x = 0.0
	game.camera.fov = game.HIP_FOV
	if is_instance_valid(rig):
		rig.queue_free()
	rig = null
	rig_parts = {}
	if is_instance_valid(game.viewmodel_container):
		game.viewmodel_container.visible = game.game_state == "playing"
	_update_control()

func _make_rig() -> void:
	if is_instance_valid(rig):
		rig.queue_free()
	# The seat transform goes on this holder; Fighter.build scales the figure inside it by height.
	rig = Node3D.new()
	rig.name = "SeatedSelf"
	game.add_child(rig)
	var figure := Node3D.new()
	rig.add_child(figure)
	rig_parts = Fighter.build(figure, game.settings.match_look(), mp.material(mp.color_of(mp.me()), Fighter.emission_of(game.settings.match_look())), game.settings.adult_detail)

func _key(action: String) -> String:
	var events := InputMap.action_get_events(action) if InputMap.has_action(action) else []
	for event in events:
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	return action.to_upper()

# Every physics tick while you sit. True means the on-foot movement does not run.
func physics(delta: float) -> bool:
	if not riding():
		if ride != null:
			# The vehicle went away under you (the arena was rebuilt).
			ride = null
			seat = -1
		return false
	if seat == 0 and ride.local_control and ride.alive and not game.race.autopilot(ride, delta):
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		# Jump (Space) is always the handbrake and alt fire (right click) always flies, so you can
		# drift in mid-air. Crouch is the handbrake too, except in flight, where it brings you down.
		var lift: bool = Input.is_action_pressed("alt_fire")
		var down: bool = Input.is_action_pressed("crouch")
		# Off the ground, crouch is the trick key instead: W and S flip, A and D roll.
		var trick: bool = down and not lift   # the vehicle flips only on a fresh press in mid-air
		var brake: bool = Input.is_action_pressed("jump") or (down and not lift and ride.grounded)
		ride.drive(delta, input, Input.is_action_pressed("sprint"), brake, lift, -1.0 if down else 1.0, trick)
	if not riding():      # it was wrecked under you by that very step, whoever was driving
		return false
	var player: CharacterBody3D = game.player
	var at: Transform3D = ride.seat_transform(seat)
	player.global_position = at.origin
	player.velocity = Vector3.ZERO
	# The vehicle turns you with it; the mouse still looks round on top of that.
	var yaw: float = ride.global_rotation.y
	# A car rolling over has no heading worth following: hold the view still until it lands.
	if not ride.tumbling and ride.global_transform.basis.y.y > 0.6:
		player.rotation.y += wrapf(yaw - last_yaw, -PI, PI)
	last_yaw = yaw
	return true

# Every frame: the camera and your own seated body.
func frame(delta: float) -> void:
	_net_tick(delta)
	_place_seated()
	if not riding():
		_update_hint(delta)
		return
	hint = ""
	var camera: Camera3D = game.camera
	var open_up: float = BOOST_FOV if seat == 0 and ride.boosting else 0.0
	camera.fov = lerpf(camera.fov, game.HIP_FOV + open_up, minf(1.0, delta * 7.0))
	var eye := Vector3(0, game.STAND_EYE, 0)
	if third_person:
		var setting: Array = CHASE.get(ride.kind, CHASE.car)
		var pivot := eye + Vector3(0, float(setting[1]) * 0.35, 0)
		var wanted: Vector3 = pivot + Basis(Vector3.RIGHT, camera.rotation.x) * Vector3(0, float(setting[1]) * 0.4, float(setting[0]))
		# Keep the camera out of walls: pull it in along the line from your head.
		var from: Vector3 = game.player.to_global(pivot)
		var to: Vector3 = game.player.to_global(wanted)
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = game.own_rids()
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			wanted = pivot + (wanted - pivot) * maxf(0.15, from.distance_to(hit.position) / from.distance_to(to) - 0.08)
		camera.position = camera.position.lerp(wanted, minf(1.0, delta * 14.0)) if camera.position.distance_to(wanted) < 4.0 else wanted
	else:
		camera.position = game.player.global_transform.basis.inverse() * (ride.eye(seat) - game.player.global_position)
	if is_instance_valid(game.viewmodel_container):
		game.viewmodel_container.visible = game.game_state == "playing" and not third_person and seat != 0
	if is_instance_valid(rig):
		rig.visible = third_person
		rig.global_transform = ride.seat_transform(seat)
		_pose(ride, rig_parts, seat)

func _update_hint(delta: float) -> void:
	hint_wait -= delta
	if hint_wait > 0.0:
		return
	hint_wait = 0.15
	hint = ""
	if not active() or game.game_state != "playing":
		return
	var found: Dictionary = manager.nearest_seat(game.player.global_position, REACH)
	if found.is_empty():
		return
	var what := "DRIVE" if int(found.seat) == 0 else "RIDE IN"
	hint = "%s  %s THE %s" % [_key("use"), what, _name_of(found.vehicle)]

static func _name_of(vehicle) -> String:
	return "WRAITH" if vehicle.kind == "bike" else "INTERCEPTOR"

func vehicle_name() -> String:
	return _name_of(ride) if riding() else ""

func seat_name() -> String:
	if not riding():
		return ""
	return "DRIVER" if seat == 0 else ("GUNNER" if seat == 2 else "PASSENGER")

# True while the driver's hands are on the controls: the cannon fires instead of your guns.
func driver_controls() -> bool:
	return riding() and seat == 0

func fire_cannon(delta: float) -> void:
	gun_wait = maxf(0.0, gun_wait - delta)
	if gun_wait > 0.0 or not Input.is_action_pressed("fire") or not ride.alive:
		return
	var racing: bool = game.race.active
	if racing and game.race.phase != "racing":
		return
	var spec: Array = GUN.get(ride.kind, GUN.car)
	gun_wait = float(spec[0])
	var camera: Camera3D = game.camera
	var from := camera.global_position
	var forward := -camera.global_transform.basis.z
	var reach := float(spec[2])
	if racing:
		# The gun is fixed to the nose, with a little help finding the car in front.
		from = ride.global_transform * Vector3(0, 0.75, -2.7)
		var target = game.race.aim_target(ride, 90.0, 0.12)
		forward = -ride.global_transform.basis.z if target == null else from.direction_to(target.global_position + Vector3.UP * 0.6)
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * reach)
	query.exclude = game.own_rids()
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	var nose: Vector3 = ride.global_transform * Vector3(0, 0.55, -2.4 if ride.kind == "car" else -1.6)
	var end: Vector3 = from + forward * reach if hit.is_empty() else hit.position
	game._spawn_tracer_beam(nose, end, true)
	game._play_cue_3d("laser" if ride.kind == "bike" else "rifle", nose)
	game._share_shot(0)
	if hit.is_empty():
		return
	game._impact_effect(hit.position, false, hit.get("normal", Vector3.UP))
	if game._is_enemy(hit.collider):
		game._damage_enemy(hit.collider, game.race.CANNON_DAMAGE if racing else int(spec[1]), hit.position, true)
		game._trigger_hitmarker()

# ---------------------------------------------------------------- damage

func hostile_to(vehicle, attacker: int) -> bool:
	for entry in vehicle.seats:
		var occupant := int(entry.occupant)
		if occupant != 0 and not mp.hostile(attacker, occupant):
			return false
	return true

# A hit on a vehicle, from any weapon of anyone this machine speaks for.
func hit(vehicle, amount: float, by: int, at: Vector3) -> void:
	if not is_vehicle(vehicle) or not vehicle.alive or not hostile_to(vehicle, by):
		return
	if mp.connected() and not mp.authority():
		_send({"t": "vh", "v": vehicle.vid, "d": clampf(amount, 0.0, 400.0), "by": by})
		return
	_apply_hit(vehicle, amount, by, at)

func _apply_hit(vehicle, amount: float, by: int, at: Vector3) -> void:
	if game.race.shielded(vehicle):
		return
	vehicle.damage(amount, by, at)
	if mp.connected():
		_send({"t": "vd", "v": vehicle.vid, "h": snappedf(vehicle.health, 0.1)})
	if vehicle.alive and vehicle.health <= 0.0:
		vehicle.wreck(by)

# Blasts reach vehicles too, at full strength at the centre and a third at the edge.
func splash(at: Vector3, radius: float, damage: float, by: int) -> void:
	# Every blast comes through here once, on the machine that owns it: the props feel it too.
	if is_instance_valid(game.destruction):
		game.destruction.splash(at, radius, damage)
	if not active():
		return
	for vehicle in manager.all():
		if not vehicle.alive:
			continue
		var d: float = at.distance_to(vehicle.global_position)
		if d < radius + 1.5 and vehicle.local_control and damage * (1.0 - 0.6 * d / (radius + 1.5)) > 40.0:
			# A big enough bang throws it over.
			var away: Vector3 = vehicle.global_position - at
			away.y = 0.0
			away = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
			vehicle.velocity += away * 9.0
			vehicle.toss(Vector3.UP.cross(away) * 8.0, 9.0)
		if d < radius + 1.5:
			hit(vehicle, damage * (1.0 - 0.65 * clampf((d - 1.5) / radius, 0.0, 1.0)), by, at)

func _destroyed(vid: int, by: int, occupants: Array) -> void:
	if mp.connected() and mp.authority():
		_send({"t": "vx", "v": vid, "by": by, "o": occupants})
	var vehicle = manager.by_id(vid) if active() else null
	if game.race.active:
		# The car is lost, not the racer: no death, no wreck left on the road.
		if vehicle:
			game._play_cue_3d("blast", vehicle.global_position)
		game.race.wrecked(vid)
		_occupancy_changed(false)
		return
	var where: Vector3 = vehicle.global_position if vehicle else game.player.global_position
	if vehicle and where.y > manager.void_y + 2.0:
		game._play_cue_3d("blast", where)
		if game.arena_info.has("wrecks"): game.arena_info.wrecks.add(where,vehicle.rotation.y)
		_blast.call_deferred(where, by, occupants)
	# Whoever was inside dies with it, credited to whoever wrecked it. Each machine kills its own.
	for fighter in occupants:
		var id := int(fighter)
		if id == mp.me():
			if riding() and ride.vid == vid:
				_alight_to(where + Vector3.UP * 1.0)
			game._player_damage(500, where, true, by)
		elif mp.bots.has(id):
			mp.bots[id].damage(500, where, true, true, by)
	_occupancy_changed(false)

func _respawned(vid: int) -> void:
	if mp.connected() and mp.authority():
		_send({"t": "vr", "v": vid})
	_update_control()

# ---------------------------------------------------------------- seats on every machine

# After any change to the seating: follow it yourself, and as the host tell everyone.
func _occupancy_changed(share: bool = true) -> void:
	if not active():
		return
	if share and mp.connected() and mp.authority():
		_send({"t": "vo", "l": manager.occupancy()})
	_follow_seating()
	_update_control()

# Your own seat as the table says. The table is the host's; this machine only obeys it.
func _follow_seating() -> void:
	var mine: Array = manager.seat_of(mp.me())
	if mine.is_empty():
		if riding():
			leave_now()
		return
	var vehicle = manager.by_id(mine[0])
	if vehicle and (ride != vehicle or seat != int(mine[1])):
		_board(vehicle, int(mine[1]))

# Which machine simulates each vehicle: its driver's, or the host's when nobody drives or a bot does.
func _update_control() -> void:
	if not active():
		return
	# Only the host runs the respawn clocks; everyone else waits for its "vr".
	manager.auto_respawn = mp.authority() and not game.race.active
	for vehicle in manager.all():
		vehicle.local_control = _controller(vehicle) == mp.me() or (not mp.connected())

func _controller(vehicle) -> int:
	var driver := int(vehicle.seats[0].occupant)
	if driver == 0 or (driver >= mp.FIRST_BOT and driver < mp.FIRST_BOT + mp.MAX_BOTS):
		return mp.host_id if mp.connected() else mp.me()
	return driver

# Other people and bots in seats: drawn sitting where the vehicle says, and out of its way.
func _place_seated() -> void:
	if not active():
		return
	var still := {}
	for entry in manager.occupancy():
		var vid := int(entry[0])
		var id := int(entry[2])
		if id == mp.me():
			continue
		var vehicle = manager.by_id(vid)
		var body = mp.body_of(id)
		if vehicle == null or body == null or not is_instance_valid(body):
			continue
		still[id] = vid
		var where := [vid, int(entry[1])]
		if seated_peers.get(id, []) != where:
			vehicle.attach_body(int(entry[1]), body)
		seated_peers[id] = where
		body.global_transform = vehicle.seat_transform(int(entry[1]))
		body.velocity = Vector3.ZERO
		# A bot keeps its body's layer for shots on the bike and loses it in the car.
		if mp.bots.has(id):
			body.collision_layer = 1 if vehicle.kind == "bike" else 0
		var parts = _parts_of(id)
		if parts is Dictionary and not parts.is_empty():
			_pose(vehicle, parts, int(entry[1]))
	for id in seated_peers.keys():
		if still.has(id):
			continue
		var body = mp.body_of(id)
		var vehicle = manager.by_id(int(seated_peers[id][0]))
		if body and is_instance_valid(body):
			if vehicle:
				vehicle.remove_collision_exception_with(body)
				body.remove_collision_exception_with(vehicle)
			if mp.bots.has(id):
				body.collision_layer = 1
			body.rotation = Vector3(0, body.rotation.y, 0)
		seated_peers.erase(id)

func _pose(vehicle, parts: Dictionary, seat_index: int) -> void:
	if vehicle.has_method("pose_seated"):
		vehicle.pose_seated(parts, vehicle.kind == "bike")
	elif manager.has_method("pose_seated"):
		manager.pose_seated(parts, vehicle.kind == "bike")
	# Front occupants sit below the canopy. The exposed rear gunner,
	# gameplay capsule, exit anchors and first-person camera stay put.
	if vehicle.kind == "car" and seat_index < 2:
		var tall: float = maxf(0.5, parts.hips.get_parent().scale.y)
		parts.torso.position.y -= (0.29 + maxf(0.0, tall - 1.0) * 1.05) / tall
		parts.torso.rotation.x = 0.24

# The vehicle a fighter sits in, for rays that must not stop on it.
func seat_rids(id: int) -> Array:
	if not active():
		return []
	var mine: Array = manager.seat_of(id)
	if mine.is_empty() or manager.by_id(mine[0]) == null:
		return []
	return [manager.by_id(mine[0]).get_rid()]

func is_seated(id: int) -> bool:
	return active() and not manager.seat_of(id).is_empty()

func _parts_of(id: int):
	if mp.bots.has(id):
		return mp.bots[id].bot_parts
	if mp.peers.has(id):
		return mp.peers[id].get("parts", {})
	return {}

# ---------------------------------------------------------------- network

func _send(message: Dictionary) -> void:
	message.a = game.arena_choice
	message.cv = MapCatalog.VERSION
	mp.send(message)

func _net_tick(delta: float) -> void:
	if not active() or not mp.connected():
		return
	for vehicle in manager.all():
		if not vehicle.local_control or not vehicle.alive:
			continue
		var vid: int = vehicle.vid
		var entry: Array = sent.get(vid, [0.0, []])
		entry[0] = float(entry[0]) - delta
		var state: Array = vehicle.net_state()
		var moving: bool = entry[1].is_empty() or Vector3(state[0], state[1], state[2]).distance_to(Vector3(entry[1][0], entry[1][1], entry[1][2])) > 0.03
		if entry[0] <= 0.0 and (moving or entry[0] <= SEND_EVERY - REST_EVERY):
			entry[0] = SEND_EVERY
			entry[1] = state
			_send({"t": "vt", "v": vid, "st": state.map(func(x): return snappedf(float(x), 0.001)), "ms": Time.get_ticks_msec()})
		sent[vid] = entry

# A late joiner hears the seating and every vehicle's health from the host.
func share(to: int) -> void:
	if not active() or not mp.authority():
		return
	if game.arena_info.has("wrecks"):
		for id in game.arena_info.wrecks.bodies: game.arena_info.wrecks.share_one(id,to)
	var health := []
	for vehicle in manager.all():
		health.append([vehicle.vid, snappedf(vehicle.health, 0.1), vehicle.alive])
	_send({"t": "vsync", "to": to, "l": manager.occupancy(), "h": health})

# A person left the room: their seat is free. The host tells everyone.
func peer_left(id: int) -> void:
	if not active():
		return
	if not manager.seat_of(id).is_empty():
		manager.vacate(id)
		_occupancy_changed()

func host_changed() -> void:
	_update_control()
	# A new host inherits the wrecks the old one was timing: start their clocks here.
	if active() and mp.authority():
		for vehicle in manager.all():
			if not vehicle.alive and not manager._timers.has(vehicle.vid):
				manager._timers[vehicle.vid] = manager.respawn_time

# Messages about vehicles. Each must name this map and this catalog, or it is about another game.
func receive(m: Dictionary, from: int) -> void:
	if not active():
		return
	if int(m.get("a", -1)) != game.arena_choice or int(m.get("cv", -1)) != MapCatalog.VERSION:
		return
	var vid := int(m.get("v", -1))
	var vehicle = manager.by_id(vid)
	match m.t:
		"ve":
			# Someone asks for a seat. The host checks it is free and that they are standing by it.
			if not mp.authority() or not mp.peers.has(from) or vehicle == null:
				return
			var body = mp.peers[from].body
			if not mp.peers[from].playing or body.global_position.distance_to(vehicle.global_position) > ENTER_CHECK and manager.seat_of(from).is_empty():
				return
			if _seat_for(from, vid, int(m.get("s", 0))):
				_occupancy_changed()
		"vl":
			if mp.authority() and not manager.seat_of(from).is_empty():
				manager.vacate(from)
				_occupancy_changed()
		"vo", "vsync":
			if from != mp.host_id:
				return
			var table = m.get("l", [])
			if table is Array:
				manager.set_occupancy(table.filter(func(e): return e is Array and e.size() == 3))
			for entry in m.get("h", []):
				if entry is Array and entry.size() == 3 and manager.by_id(int(entry[0])):
					var known = manager.by_id(int(entry[0]))
					known.health = clampf(float(entry[1]), 0.0, known.max_health)
					if not bool(entry[2]) and known.alive:
						known.wreck(0)
			_follow_seating()
			_update_control()
		"vt":
			# Only the machine that simulates a vehicle may move it.
			if vehicle == null or vehicle.local_control or from != _controller(vehicle):
				return
			var state = m.get("st")
			if state is Array and state.size() >= 10:
				for x in state:
					if not is_finite(float(x)):
						return
				vehicle.apply_net_state(state, float(m.get("ms", Time.get_ticks_msec())) / 1000.0)
		"vh":
			if mp.authority() and vehicle and mp.peers.has(from):
				var by := int(m.get("by", from))
				if by != from:
					return
				hit(vehicle, clampf(float(m.get("d", 0.0)), 0.0, 400.0), by, vehicle.global_position)
		"vd":
			if from == mp.host_id and vehicle and vehicle.alive:
				vehicle.health = clampf(float(m.get("h", vehicle.health)), 0.0, vehicle.max_health)
		"vx":
			if from == mp.host_id and vehicle and vehicle.alive:
				vehicle.wreck(int(m.get("by", 0)))
		"vr":
			if from == mp.host_id and vehicle and not vehicle.alive:
				manager.respawn(vid)

# ---------------------------------------------------------------- bots

# Called first thing in every bot's tick. True means the bot is busy with a vehicle this tick and
# its usual movement must not run (its aim and gun still do, from the seat, through bot_fire()).
func bot_tick(bot, delta: float) -> bool:
	if not active():
		return false
	if game.race.active:
		game.race.bot_drive(bot, delta)
		return true
	var plan: Dictionary = bot_plans.get(bot.id, {"wait": randf_range(2.0, 5.0), "route": [], "route_wait": 0.0, "stuck": 0.0, "last": Vector3.ZERO})
	bot_plans[bot.id] = plan
	plan.wait = float(plan.wait) - delta
	var mine: Array = manager.seat_of(bot.id)
	if mine.is_empty():
		_bot_on_foot(bot, plan)
		return false
	var vehicle = manager.by_id(mine[0])
	if vehicle == null or not vehicle.alive:
		manager.vacate(bot.id)
		_occupancy_changed()
		return false
	var target = bot.player
	var far: float = INF if target == null or target == bot.bot or not is_instance_valid(target) else vehicle.global_position.distance_to(target.global_position)
	# Out when the fight is close, when the vehicle is about to go, or on a small arena's whim.
	# Out when the road has run out under a target on another level (a roof or a walkway): it is a walk from here.
	var road_ended: bool = bool(plan.get("arrived", false)) and absf(vehicle.speed()) < 8.0
	# Wedged: rocking to and fro in one spot for six seconds. On from here on foot.
	if vehicle.global_position.distance_to(plan.get("held_at", Vector3.INF)) > 9.0:
		plan.held_at = vehicle.global_position
		plan.held = 0.0
	plan.held = float(plan.get("held", 0.0)) + delta
	var wedged: bool = plan.held > 6.0 and absf(vehicle.speed()) < 8.0
	if int(mine[1]) == 0 and (far < 22.0 and absf(vehicle.speed()) < 8.0 or road_ended or wedged or vehicle.health < vehicle.max_health * 0.2):
		var spot: Vector3 = vehicle.safe_exit(int(mine[1]))
		if spot != Vector3.INF:
			manager.vacate(bot.id)
			bot.bot.global_position = spot
			bot.bot.collision_layer = 1
			plan.wait = randf_range(8.0, 14.0)
			plan.erase("held_at")
			_occupancy_changed()
			return false
	if int(mine[1]) == 0 and vehicle.local_control:
		_bot_drive(bot, vehicle, plan, delta)
	return true

func _bot_on_foot(bot, plan: Dictionary) -> void:
	if float(plan.wait) > 0.0 or not game.arena_info.get("large", false):
		return
	plan.wait = randf_range(1.0, 2.0)
	# It walks straight at the vehicle, so a wall in between held it there for the rest of the match.
	if bot.get("errand") != Vector3.INF and float(bot.get("stuck_time")) >= 3.0:
		bot.set("errand", Vector3.INF)
		plan.wait = randf_range(20.0, 30.0)
		return
	var target = bot.player
	if target == null or target == bot.bot or not is_instance_valid(target):
		bot.set("errand", Vector3.INF)
		return
	var far: float = bot.bot.global_position.distance_to(target.global_position)
	# Choose foot access for a roof that has no road at its elevation.
	if game.arena_info.has("walk_surface") and target.position.y-bot.bot.position.y>3.:
		bot.errand=Vector3.INF
		return
	# A free driver's seat close by: take it. One further off becomes the bot's errand.
	var best = null
	var best_d := INF
	for vehicle in manager.all():
		if vehicle.has_meta("civilian_car") or not vehicle.alive or int(vehicle.seats[0].occupant) != 0:
			continue
		var d: float = bot.bot.global_position.distance_to(vehicle.global_position)
		if d < best_d:
			best = vehicle
			best_d = d
	if best == null:
		bot.set("errand", Vector3.INF)
		return
	# Already at the seat: climb in whatever the fight is doing; if the seat went, drop the errand.
	if best_d < REACH:
		if manager.occupy(best.vid, 0, bot.id):
			bot.set("errand", Vector3.INF)
			plan.route = []
			_occupancy_changed()
		else:
			bot.set("errand", Vector3.INF)
		return
	# The fight is here: stop walking to a vehicle and turn to it (an old errand is dropped too).
	if far < 45.0:
		bot.set("errand", Vector3.INF)
		return
	if best_d < 40.0:
		bot.set("errand", best.global_position)

# Drives along the map's lane graph towards the bot's target, and straight at it once in the open.
func _bot_drive(bot, vehicle, plan: Dictionary, delta: float) -> void:
	var target = bot.player
	var goal: Vector3 = vehicle.global_position if target == null or not is_instance_valid(target) or target == bot.bot else target.global_position
	var nodes: Dictionary = game.arena_info.get("vehicle_ai_nodes", game.arena_info.get("vehicle_nodes", {}))
	var edges: Array = game.arena_info.get("vehicle_ai_edges", game.arena_info.get("vehicle_edges", []))
	plan.route_wait = float(plan.route_wait) - delta
	if not nodes.is_empty() and (float(plan.route_wait) <= 0.0 or plan.route.is_empty()):
		plan.route_wait = 1.5
		var start := Navigation.nearest_node(nodes, vehicle.global_position)
		var finish := Navigation.nearest_node(nodes, goal)
		plan.route = Navigation.route(nodes, edges, start, finish) if start != finish else []
	var aim := goal
	while not plan.route.is_empty():
		var point: Vector3 = nodes[str(plan.route[0])]
		if Vector2(point.x - vehicle.global_position.x, point.z - vehicle.global_position.z).length() < 9.0:
			plan.passed = str(plan.route.pop_front())
			continue
		aim = point
		break
	plan.arrived = bool(game.arena_info.get("road_only", false)) and not nodes.is_empty() and plan.route.is_empty() and absf(goal.y - vehicle.global_position.y) > 5.0 and Vector2(goal.x - vehicle.global_position.x, goal.z - vehicle.global_position.z).length() > 22.0
	var flat := Vector3(aim.x - vehicle.global_position.x, 0, aim.z - vehicle.global_position.z)
	var forward: Vector3 = -vehicle.global_transform.basis.z
	forward.y = 0.0
	var steer := 0.0
	var throttle := 0.0
	if flat.length() > 3.0 and forward.length() > 0.01:
		var turn := forward.normalized().signed_angle_to(flat.normalized(), Vector3.UP)
		steer = clampf(-turn * 1.6, -1.0, 1.0)
		throttle = 1.0 if absf(turn) < 1.2 else 0.35
		# Slow into a sharp turn; reverse out of one behind it.
		if absf(turn) > 2.4:
			throttle = -0.6
			steer = -steer
	# Stuck against something: back off and turn.
	var moved: float = vehicle.global_position.distance_to(plan.last)
	plan.last = vehicle.global_position
	plan.stuck = float(plan.stuck) + delta if moved < 0.4 * delta * 10.0 and throttle > 0.0 else 0.0
	if float(plan.stuck) > 1.5:
		throttle = -1.0
		steer = 1.0
		if float(plan.stuck) > 3.0:
			plan.stuck = 0.0
	# A jump on the route (the dam's gap) is taken flat out and on boost, or not at all.
	var leaping := false
	if not plan.route.is_empty():
		for jump in game.arena_info.get("vehicle_jumps", []):
			if str(jump[0]) == str(plan.get("passed", "")) and str(jump[1]) == str(plan.route[0]):
				leaping = true
	# Bots are not stunt drivers: they ease off at the pace their routes were laid out for.
	var fast: float = vehicle.velocity.length()
	if fast > BOT_PACE and throttle > 0.0:
		throttle = 0.0
	if leaping:
		throttle = 1.0
	vehicle.drive(delta, Vector2(steer, -throttle), leaping or (flat.length() > 60.0 and absf(steer) < 0.3 and fast < BOT_PACE), false)

# Whether a seated bot should aim and fire this tick (the driver's cannon or a passenger's gun).
func bot_can_fire(bot) -> bool:
	return not game.race.active   # a race has its own weapons
