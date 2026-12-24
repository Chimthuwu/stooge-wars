extends Node
# RACING: a circuit race in the arena vehicles, alone against computer drivers or in a room.
# game.gd calls in through a few hooks, the same way it does for the Invasion.
#
# Authority is the host's (or yours alone): the grid, the clock, checkpoints, laps, recoveries,
# pickups, weapons and damage. Everyone simulates only the car they drive, as everywhere else in the
# game, and applies what the host sends back. Room messages ride on the relay's "ia" (host) and "ih"
# (anyone) envelopes, marked "race", so the server needs no change.

const Circuits := preload("res://racing/circuits.gd")
const State := preload("res://racing/state.gd")
const Driver := preload("res://racing/driver.gd")
const Dressing := preload("res://racing/dressing.gd")
const MapCatalog := preload("res://map_catalog.gd")
const Vehicles := preload("res://arena_vehicles.gd")
const Livery := preload("res://livery/livery.gd")

const MAX_FIELD := 12
const COUNTDOWN := 5.0            # seconds on the grid; the last three are counted aloud
const JOIN_WAIT := 25.0           # how long the host holds the grid for people still loading
const RECOVER_WAIT := 2.0         # the price of asking to be put back
const WRECK_WAIT := 3.5           # ...and of losing the car
const RECOVER_AGAIN := 8.0        # no asking again for this long
const SEND_EVERY := 0.1
const ITEM_EVERY := 230.0
const ITEM_BACK := 8.0
const ROCKET_SPEED := 95.0
const ROCKET_DAMAGE := 130.0
const CANNON_DAMAGE := 6          # the drivers' forward gun, a shot
const SHIELD_TIME := 6.0
const BOT_TOP := 45.5             # computer riders do not use all of a bike, or they walk the race
const DINO_CLEAR := 20.0          # no animal stands or walks closer to the line than this

var game
var armed := false               # the menu asked for the next start to be a race
var active := false
var config := {"laps": 3, "bots": 3, "skill": 1, "combat": false, "track": 0}
var kind := "car"                # what you drive
var picks := {}                  # peer id -> their choice
var looks := {}                  # peer id -> the livery they chose for it (cosmetic only)
var track
var state
var phase := "off"               # wait, countdown, racing, over
var clock := 0.0
var rid := 0
var field: Array = []            # [[id, vehicle kind, livery]] in grid order; the place in it is the vehicle id
var cars := {}                   # id -> what the race knows about them beyond the rules
var drivers := {}                # id -> Driver (computer racers, and you once you have finished)
var items: Array = []
var rockets: Array = []
var dressing
var notice := ""
var notice_left := 0.0
var wrong_for := 0.0
var spectating := false
var saved := {}
var _hidden: Array = []
var _send_wait := 0.0
var _lobby_wait := 0.0
var _waited := 0.0
var _seen := {}                  # what of the host's orders this machine has already carried out
var _count := 0
var _fire_wait := 0.0
var _hosting := false

func setup(owner) -> void:
	game = owner
	name = "Racing"
	process_physics_priority = 60   # after the cars have moved

func authority() -> bool:
	return game.mp.authority()

func manager():
	return game.riding.manager if game.riding.active() else null

func car(id: int):
	var slot := slot_of(id)
	return manager().by_id(slot) if slot >= 0 and manager() != null else null

func slot_of(id: int) -> int:
	for i in field.size():
		if int(field[i][0]) == id:
			return i
	return -1

func my_car():
	return car(game.mp.me())

# ---------------------------------------------------------------- start and stop

# The arena is built; lay the circuit over it.
func begin() -> void:
	if not saved.is_empty():
		_end()
	var mp = game.mp
	if manager() == null or game.arena_choice != Circuits.entry(int(config.track)).map:
		push_warning("Racing needs the track's map and its vehicles")
		return
	active = true
	saved = {"bots": mp.bot_count, "teams": mp.teams_mode}
	track = Circuits.make(int(config.track), game.arena_info)
	state = State.new()
	state.setup(track, int(config.laps))
	phase = "wait"
	_hosting = authority()
	clock = -COUNTDOWN
	_waited = 0.0
	field.clear()
	cars.clear()
	drivers.clear()
	_seen.clear()
	spectating = false
	if not authority():
		rid = 0
	wrong_for = 0.0
	notice = ""
	mp.park_survival = false
	mp.teams_mode = false
	_fill_field()
	_place_items()
	dressing = Dressing.new()
	dressing.build(game.arena_root, track, state.gates, items, Circuits.branches(int(config.track)), Circuits.entry(int(config.track)).name)
	_clear_animals()
	_clear_road()
	if game.arena_info.has("traffic"):
		# The island's own drivers stand down: their cars are about to become the race's.
		var traffic = game.arena_info.traffic
		saved.traffic = traffic.drivers
		traffic.drivers = []
		traffic.process_mode = Node.PROCESS_MODE_DISABLED
	manager().no_flight = true
	game.grapple_unlocked = false
	game._release_grapple()

func _fill_field() -> void:
	var mp = game.mp
	if authority():
		mp.bot_count = clampi(int(config.bots), 0, mini(mp.MAX_BOTS, MAX_FIELD - 1 - mp.humans().size()))
		mp.refresh()

# The host left and this machine has the room now. The computer racers and the clock lived only
# over there, so the race is run again from the grid.
func _take_over() -> void:
	_hosting = true
	phase = "wait"
	_waited = 0.0
	clock = -COUNTDOWN
	field.clear()
	cars.clear()
	drivers.clear()
	state.setup(track, int(config.laps))
	_clear_rockets()
	_fill_field()
	_say("NEW HOST  •  BACK TO THE GRID", 3.0)

func stop() -> void:
	armed = false
	if active or not saved.is_empty():
		_end()

func _end() -> void:
	active = false
	phase = "off"
	_clear_rockets()
	for i in mini(game.pickups.size(), game.pickup_nodes.size()):
		game.pickups[i].timer = 0.0
		game.pickup_nodes[i].visible = true
	if dressing != null and is_instance_valid(dressing.root):
		dressing.root.queue_free()
	dressing = null
	items.clear()
	field.clear()
	cars.clear()
	drivers.clear()
	for entry in _hidden:
		if is_instance_valid(entry[0]):
			entry[0].visible = true
			entry[0].collision_layer = entry[1]
			if entry[0].has_meta("race_hidden"):
				entry[0].remove_meta("race_hidden")
	_hidden.clear()
	var vehicles = manager()
	if vehicles != null:
		game.riding.leave_now()
		vehicles.no_flight = false
		vehicles.hold = false
		vehicles.auto_respawn = true
		vehicles.setup(game, game.arena_info)
		game.riding.sent.clear()
		game.riding.bot_plans.clear()
		game.riding._update_control()
	if game.arena_info.has("traffic") and is_instance_valid(game.arena_info.traffic):
		var traffic = game.arena_info.traffic
		traffic.process_mode = Node.PROCESS_MODE_INHERIT
		if saved.has("traffic"):
			traffic.drivers = saved.traffic
			if vehicles != null:
				traffic.attach(vehicles)
	for bot in game.mp.bots.values():
		bot.bot.visible = true
		bot.bot.collision_layer = 1
	if not saved.is_empty():
		game.mp.bot_count = saved.bots
		game.mp.teams_mode = saved.teams
		saved.clear()

func _clear_animals() -> void:
	if not game.arena_info.has("wildlife"):
		return
	for animal in game.arena_info.wildlife.animals:
		if animal is CollisionObject3D and track.project(animal.position).off < DINO_CLEAR + 4.0:
			_hidden.append([animal, animal.collision_layer])
			animal.visible = false
			animal.collision_layer = 0
			animal.set_meta("race_hidden", true)

# Loose crates and bollards left standing on the line stand aside for the race.
func _clear_road() -> void:
	for body in game.arena_root.find_children("*", "StaticBody3D", true, false):
		if dressing.root.is_ancestor_of(body):
			continue
		var shapes: Array = body.get_children().filter(func(n): return n is CollisionShape3D)
		if shapes.size() != 1 or not shapes[0].shape is BoxShape3D:
			continue
		var size: Vector3 = shapes[0].shape.size
		if maxf(size.x, size.z) > 2.5:
			continue
		var at: Dictionary = track.project(body.global_position)
		var above: float = body.global_position.y - track.at(at.s).y
		if at.off < 6.8 and above > -0.5 and above < 3.0:
			_hidden.append([body, body.collision_layer])
			body.visible = false
			body.collision_layer = 0

# For the island's animals: is this too close to the race?
func near_track(point: Vector3) -> bool:
	return active and track.project(point).off < DINO_CLEAR

func _place_items() -> void:
	items.clear()
	var rows := int(track.length / ITEM_EVERY)
	for row in rows:
		var s: float = 120.0 + row * track.length / rows
		var kinds := ["boost"]
		var lanes := [0.0]
		if bool(config.combat):
			kinds = ["rockets", "boost", "shield"] if row % 2 == 0 else ["rockets", "repair", "rockets"]
			lanes = [-4.6, 0.0, 4.6]
		else:
			lanes = [[-4.5, 4.5, 0.0][row % 3]]
		for i in kinds.size():
			var pos: Vector3 = track.at(s) + track.right(s) * lanes[i]
			items.append({"pos": pos, "kind": kinds[i], "off": 0.0})

# ---------------------------------------------------------------- the grid

func _grid_place(slot: int) -> Transform3D:
	var row := slot / 2
	var side := 3.3 if slot % 2 == 1 else -3.3
	var s: float = track.length - 12.0 - row * 9.0 - (slot % 2) * 3.0
	var pos: Vector3 = track.at(s) + track.right(s) * side
	var t: Vector3 = track.tangent(s)
	return Transform3D(Basis(Vector3.UP, atan2(-t.x, -t.z)), pos)

# The same cars on every machine, in the same order, one to a driver.
func _make_field(list: Array) -> void:
	field = list.duplicate(true)
	game.riding.leave_now(false)
	game.riding.sent.clear()
	game.riding.bot_plans.clear()
	var spawns: Array = []
	for slot in field.size():
		var at := _grid_place(slot)
		spawns.append({"kind": field[slot][1], "pos": at.origin, "yaw": at.basis.get_euler().y, "look": field[slot][2] if field[slot].size() > 2 else Livery.default_look()})
	var vehicles = manager()
	vehicles.setup(game, {"vehicle_spawns": spawns, "void_y": -50.0, "vehicle_respawn": 1000000.0})
	vehicles.no_flight = true
	vehicles.auto_respawn = false
	state.setup(track, int(config.laps))
	cars.clear()
	drivers.clear()
	_seen.clear()
	_clear_rockets()
	for slot in field.size():
		var id := int(field[slot][0])
		state.add(id, _grid_place(slot).origin)
		cars[id] = {"rec_n": 0, "rec_s": 0.0, "pending": 0.0, "cool": 0.0, "boost_n": 0, "rockets": 0, "shield": 0.0,
			"cannon": 0.0, "burst": 0.0, "rocket_wait": 2.0, "lap": -1, "done": false}
		if game.mp.bots.has(id):
			var driver := Driver.new()
			driver.setup(track, int(config.skill), 977 * id + 13, minf(Vehicles.SPECS[field[slot][1]].top, BOT_TOP))
			drivers[id] = driver
	# Every machine seats the field itself: the host's seat table can arrive before these cars exist.
	for slot in field.size():
		vehicles.occupy(slot, 0, int(field[slot][0]))
	game.riding._occupancy_changed(false)

# Host: everyone is here. Computer racers at the front, people behind them.
func _grid() -> void:
	var mp = game.mp
	var list: Array = []
	var bot_ids: Array = mp.bots.keys()
	bot_ids.sort()
	for i in bot_ids.size():
		list.append([bot_ids[i], "bike" if i % 4 == 3 else "car"])
	var people: Array = mp.peers.keys().filter(func(id): return not mp.peers[id].bot and mp.peers[id].playing)
	people.sort()
	var human := looks.duplicate()
	for id in people:
		list.append([id, picks.get(id, "car")])
		if not human.has(id):
			human[id] = null
	list.append([mp.me(), kind])
	human[mp.me()] = Livery.chosen(kind)
	list = list.slice(0, MAX_FIELD)
	_give_looks(list, human)
	rid += 1
	_make_field(list)
	game.riding._occupancy_changed()
	phase = "countdown"
	clock = -COUNTDOWN
	_send_state()

# Paint for the grid, cosmetic only. A person wears what they chose for the vehicle; a computer racer wears
# the same livery every time, and no two in the field match. Every machine works the computer ones out
# itself from the field, so only the people's choices travel. Who is a person is read from `human`: a
# guest may get the field before it has heard of the computer racers.
func _give_looks(list: Array, human: Dictionary) -> void:
	var ai: Array = []
	for e in list:
		if not human.has(int(e[0])):
			ai.append(e)
	var painted := Livery.for_racers(ai)
	var n := 0
	for e in list:
		if not human.has(int(e[0])):
			e.append(painted[n])
			n += 1
		else:
			e.append(Livery.clean(str(e[1]), human.get(int(e[0]))))

func _looks_list() -> Array:
	var out: Array = []
	for e in field:
		if e.size() > 2 and not game.mp.bots.has(int(e[0])):
			out.append([int(e[0]), e[2]])
	return out

# ---------------------------------------------------------------- every step

func _physics_process(delta: float) -> void:
	if not active:
		_lobby(delta)
		return
	if game.warming or manager() == null:
		return
	if not (game.game_state in ["playing", "finished"] or (game.mp.connected() and game.game_state == "paused")):
		return
	notice_left = maxf(0.0, notice_left - delta)
	if authority() and not _hosting:
		_take_over()
	var vehicles = manager()
	vehicles.hold = phase in ["wait", "countdown"]
	if phase == "wait":
		if authority():
			_waited += delta
			# Tell the room now, so that everyone on the setup page loads in alongside.
			_send_wait -= delta
			if game.mp.connected() and _send_wait <= 0.0:
				_send_wait = 0.5
				game.mp.send({"t": "ia", "race": "wait", "cfg": _config_list()})
			var loading: bool = game.mp.peers.values().any(func(p): return not p.bot and not p.playing)
			if _waited > 0.3 and (not loading or _waited > JOIN_WAIT):
				_grid()
		return
	clock += delta
	if phase == "countdown":
		var n := ceili(-clock)
		if n != _count and n >= 1 and n <= 3:
			game._play_cue("hitmarker")
		_count = n
		if clock >= 0.0 and authority():
			phase = "racing"
	if phase == "racing" and _count != 0:
		_count = 0
		game._play_cue("announce_big")
	if authority() and phase in ["racing", "over"]:
		_run(delta)
	_hold_cars()
	_mine(delta)
	_move_rockets(delta)
	_dress()
	if authority() and game.mp.connected():
		_send_wait -= delta
		if _send_wait <= 0.0:
			_send_wait = SEND_EVERY
			_send_state()

# Until the lights go out nobody creeps, however they lean on the pedals.
func _hold_cars() -> void:
	if phase != "countdown":
		return
	for slot in field.size():
		var v = manager().by_id(slot)
		if v != null and v.local_control:
			var at := _grid_place(slot)
			v.global_position.x = at.origin.x
			v.global_position.z = at.origin.z
			v.velocity = Vector3(0, v.velocity.y, 0)
			v.yaw_rate = 0.0

# Host: the rules, recoveries, pickups and the computer racers' weapons.
func _run(delta: float) -> void:
	for entry in field:
		var id := int(entry[0])
		var info: Dictionary = cars[id]
		var v = car(id)
		info.cool = maxf(0.0, info.cool - delta)
		info.shield = maxf(0.0, info.shield - delta)
		info.rocket_wait = maxf(0.0, info.rocket_wait - delta)
		# Somebody who has left the room is not waited for.
		if game.mp.connected() and id != game.mp.me() and not game.mp.bots.has(id) and not game.mp.peers.has(id):
			state.racers[id].out = true
			continue
		if info.pending > 0.0:
			info.pending -= delta
			if info.pending <= 0.0:
				info.pending = 0.0
				_recover(id)
			continue
		if v == null or not v.alive:
			continue
		if state.racers[id].finish < 0.0 and not state.racers[id].out:
			state.advance(id, v.global_position, clock)
			# Off a deck or through the world: there is no driving back up.
			if v.global_position.y < -4.0 or v.global_position.y < track.at(state.racers[id].s).y - 7.0:
				request_recover(id)
		if bool(config.combat) and phase == "racing":
			_take_items(id, v, info)
			if drivers.has(id) and game.mp.bots.has(id):
				_bot_weapons(id, v, info, delta)
		elif phase == "racing":
			_take_items(id, v, info)
	for i in items.size():
		items[i].off = maxf(0.0, items[i].off - delta)
	if phase == "racing" and state.over(clock):
		phase = "over"
		_send_state()
		_results()

func _take_items(id: int, v, info: Dictionary) -> void:
	for item in items:
		if item.off > 0.0:
			continue
		var gap: Vector3 = v.global_position - item.pos
		if Vector2(gap.x, gap.z).length() > 3.0 or absf(gap.y) > 5.0:
			continue
		item.off = ITEM_BACK
		match item.kind:
			"boost":
				info.boost_n += 1
			"rockets":
				info.rockets = mini(6, info.rockets + 3)
			"shield":
				info.shield = SHIELD_TIME
			"repair":
				v.health = minf(v.max_health, v.health + 180.0)
				if game.mp.connected():
					game.riding._send({"t": "vd", "v": v.vid, "h": snappedf(v.health, 0.1)})

func shielded(vehicle) -> bool:
	if not active or vehicle.vid >= field.size():
		return false
	var info: Dictionary = cars.get(int(field[vehicle.vid][0]), {})
	return not info.is_empty() and info.shield > 0.0

# ---------------------------------------------------------------- recovery

# Ask to be put back on the road. It costs time and never gains ground.
func request_recover(id: int) -> void:
	if not active or phase != "racing" or not cars.has(id):
		return
	if not authority():
		if id == game.mp.me():
			game.mp.send({"t": "ih", "race": "recover", "rid": rid})
		return
	var info: Dictionary = cars[id]
	if info.pending > 0.0 or info.cool > 0.0 or state.racers[id].finish >= 0.0:
		return
	info.pending = RECOVER_WAIT

# arena_riding.gd: a racer's car has blown up. Nobody dies; the car comes back further down.
func wrecked(vid: int) -> void:
	if not active or vid >= field.size() or not authority():
		return
	var id := int(field[vid][0])
	cars[id].pending = WRECK_WAIT
	cars[id].shield = 0.0
	if game.mp.bots.has(id):
		game.mp.bots[id].bot.visible = false
		game.mp.bots[id].bot.collision_layer = 0

func _recover(id: int) -> void:
	var info: Dictionary = cars[id]
	var slot := slot_of(id)
	var v = manager().by_id(slot)
	if v == null:
		return
	state.recovered(id)
	info.rec_n += 1
	info.rec_s = state.recover_s(id)
	info.cool = RECOVER_AGAIN
	if not v.alive:
		v.spawn = _recovery_place(info.rec_s, slot, v)
		manager().respawn(slot)
		manager().occupy(slot, 0, id)
		if game.mp.bots.has(id):
			game.mp.bots[id].bot.visible = true
		game.riding._occupancy_changed()
		info.shield = 2.0

func _recovery_place(s: float, slot: int, v) -> Transform3D:
	var t: Vector3 = track.tangent(s)
	var pos: Vector3 = track.at(s) + track.right(s) * ((slot % 3 - 1) * 3.2)
	return Transform3D(Basis(Vector3.UP, atan2(-t.x, -t.z)), pos + Vector3.UP * (float(v.spec.ride) + 0.2))

# ---------------------------------------------------------------- this machine's part

# Carry out the host's orders for the cars simulated here, and read your own controls.
func _mine(delta: float) -> void:
	for entry in field:
		var id := int(entry[0])
		var v = car(id)
		var info: Dictionary = cars.get(id, {})
		if v == null or info.is_empty() or not v.alive or not v.local_control:
			continue
		var seen: Dictionary = _seen.get_or_add(id, {"rec": 0, "boost": 0})
		if info.rec_n > seen.rec:
			seen.rec = info.rec_n
			v.global_transform = _recovery_place(info.rec_s, slot_of(id), v)
			v.velocity = Vector3.ZERO
			v.yaw_rate = 0.0
			v.tumbling = false
			v.spin = Vector3.ZERO
			v.wake()
			if drivers.has(id):
				drivers[id].s = -1.0
				drivers[id].stranded = 0.0
		if info.boost_n > seen.boost:
			seen.boost = info.boost_n
			v.boost_meter = v.boost_max
			v.velocity += -v.global_transform.basis.z * 9.0

	var me: int = game.mp.me()
	if not state.racers.has(me):
		return
	var record: Dictionary = state.racers[me]
	var mine: Dictionary = cars[me]
	if record.finish >= 0.0:
		if not mine.done:
			mine.done = true
			_say("FINISHED  •  %s" % _ordinal(state.place(me)), 5.0)
			game._play_cue("victory" if state.place(me) == 1 else "announce_big")
			# A slow lap of honour, so you are not parked across the line.
			var driver := Driver.new()
			driver.setup(track, 0, 5, Vehicles.SPECS[kind].top)
			drivers[me] = driver
	elif record.lap > mine.lap:
		mine.lap = record.lap
		if record.lap >= 1:
			_say("FINAL LAP" if record.lap == state.laps - 1 else "LAP %d / %d" % [record.lap + 1, state.laps], 2.5)
			game._play_cue("announce_big" if record.lap == state.laps - 1 else "announce")

	var v = my_car()
	if v == null or not v.alive:
		return
	var here: Dictionary = track.project(v.global_position, record.s)
	var backwards: bool = v.velocity.dot(track.tangent(here.s)) < -5.0
	wrong_for = wrong_for + delta if backwards and phase == "racing" else 0.0
	if not authority():
		record.s = here.s
	if phase == "racing" and here.off > 60.0:
		request_recover(me)
	_fire_wait = maxf(0.0, _fire_wait - delta)
	if bool(config.combat) and phase == "racing" and game.game_state == "playing" and record.finish < 0.0:
		if Input.is_action_just_pressed("alt_fire") and _fire_wait <= 0.0 and mine.rockets > 0:
			_fire_wait = 0.45
			if authority():
				_fire_rocket(me)
			else:
				game.mp.send({"t": "ih", "race": "fire", "rid": rid})

# riding.gd asks each step whether your controls are yours.
func autopilot(vehicle, delta: float) -> bool:
	var me: int = game.mp.me()
	if not active or not drivers.has(me) or vehicle.vid != slot_of(me):
		return false
	var out: Dictionary = drivers[me].drive(vehicle, _others(vehicle), delta)
	vehicle.drive(delta, Vector2(out.steer, -out.throttle), false, out.handbrake)
	return true

func _others(vehicle) -> Array:
	var list: Array = []
	for slot in field.size():
		var v = manager().by_id(slot)
		if v != null and v != vehicle and v.alive:
			list.append(v.global_position)
	return list

# arena_riding.gd, for a computer racer's car (host only).
func bot_drive(bot, delta: float) -> void:
	var v = car(bot.id)
	if v == null or not v.alive or not v.local_control or not drivers.has(bot.id):
		return
	if phase != "racing" and phase != "over":
		v.drive(delta, Vector2.ZERO, false, true)
		return
	var driver = drivers[bot.id]
	var out: Dictionary = driver.drive(v, _others(v), delta)
	var done: bool = state.racers[bot.id].finish >= 0.0
	v.drive(delta, Vector2(out.steer, -out.throttle * (0.5 if done else 1.0)), out.boost and not done, out.handbrake)
	if driver.stranded > 3.5:
		driver.stranded = 0.0
		request_recover(bot.id)

# ---------------------------------------------------------------- weapons

# The car a forward weapon would find: the nearest inside `cone` radians ahead.
func aim_target(vehicle, reach: float, cone: float):
	var forward: Vector3 = -vehicle.global_transform.basis.z
	var best = null
	var best_d := reach
	for slot in field.size():
		var other = manager().by_id(slot)
		if other == null or other == vehicle or not other.alive:
			continue
		var to: Vector3 = other.global_position - vehicle.global_position
		var d := to.length()
		if d < best_d and forward.angle_to(to) < cone + 1.5 / maxf(d, 1.0):
			best = other
			best_d = d
	return best

func _nose(vehicle) -> Vector3:
	return vehicle.global_transform * Vector3(0, 0.75, -2.7)

func _bot_weapons(id: int, v, info: Dictionary, delta: float) -> void:
	if state.racers[id].finish >= 0.0:
		return
	var skill := int(config.skill)
	info.cannon = maxf(0.0, info.cannon - delta)
	info.burst -= delta
	if info.burst < -2.5:
		info.burst = 0.5 + 0.35 * skill
	var target = aim_target(v, 45.0, 0.1)
	if target != null and info.burst > 0.0 and info.cannon <= 0.0:
		info.cannon = 0.16
		var from := _nose(v)
		if randf() < 0.4 + 0.2 * skill:
			game.riding.hit(target, CANNON_DAMAGE, id, target.global_position)
		_shot_line(from, target.global_position + Vector3.UP * 0.6)
	if info.rockets > 0 and info.rocket_wait <= 0.0 and aim_target(v, 80.0, 0.12) != null:
		info.rocket_wait = 4.5 - skill
		_fire_rocket(id)

func _shot_line(from: Vector3, to: Vector3) -> void:
	game._spawn_tracer_beam(from, to, true)
	game._play_cue_3d("rifle", from)
	if game.mp.connected():
		game.mp.send({"t": "ia", "race": "line", "rid": rid, "a": [from.x, from.y, from.z], "b": [to.x, to.y, to.z]})

func _fire_rocket(id: int) -> void:
	var v = car(id)
	var info: Dictionary = cars.get(id, {})
	if v == null or not v.alive or info.is_empty() or info.rockets <= 0:
		return
	info.rockets -= 1
	var from := _nose(v)
	var way: Vector3 = -v.global_transform.basis.z
	var velocity := way * (ROCKET_SPEED + maxf(0.0, v.speed()))
	_launch(id, from, velocity)
	if game.mp.connected():
		game.mp.send({"t": "ia", "race": "rocket", "rid": rid, "by": id,
			"a": [from.x, from.y, from.z], "b": [velocity.x, velocity.y, velocity.z]})

func _launch(id: int, from: Vector3, velocity: Vector3) -> void:
	var node: Node3D = game.shot_art.rocket(false)
	node.position = from
	game.arena_root.add_child(node)
	node.look_at(from + velocity, Vector3.UP)
	rockets.append({"node": node, "v": velocity, "by": id, "left": 1.8})
	game._play_cue_3d("rocket", from)

# Every machine flies the rocket; only the host's copy does any harm.
func _move_rockets(delta: float) -> void:
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		var node: Node3D = r.node
		if not is_instance_valid(node):
			rockets.remove_at(i)
			continue
		r.left -= delta
		var own = car(r.by)
		var from: Vector3 = node.global_position
		# It leans gently after whatever is just ahead of it.
		var target = null
		var best := 70.0
		for slot in field.size():
			var other = manager().by_id(slot)
			if other == null or other == own or not other.alive:
				continue
			var to: Vector3 = other.global_position + Vector3.UP * 0.6 - from
			if to.length() < best and r.v.angle_to(to) < 0.35:
				target = other
				best = to.length()
		if target != null:
			var want: Vector3 = (target.global_position + Vector3.UP * 0.6 - from).normalized() * r.v.length()
			r.v = r.v.slerp(want, minf(1.0, delta * 2.6))
		var to_point: Vector3 = from + r.v * delta
		node.global_position = to_point
		node.look_at(to_point + r.v, Vector3.UP)
		var struck = null
		for slot in field.size():
			var other = manager().by_id(slot)
			if other == null or other == own or not other.alive:
				continue
			var closest := Geometry3D.get_closest_point_to_segment(other.global_position + Vector3.UP * 0.6, from, to_point)
			if closest.distance_to(other.global_position + Vector3.UP * 0.6) < 2.4:
				struck = other
		var query := PhysicsRayQueryParameters3D.create(from, to_point, 1)
		query.exclude = game.own_rids()
		for slot in field.size():
			var other = manager().by_id(slot)
			if other != null:
				query.exclude = query.exclude + [other.get_rid()]
		var wall: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		if struck == null and wall.is_empty() and r.left > 0.0:
			continue
		if struck != null and authority():
			game.riding.hit(struck, ROCKET_DAMAGE, r.by, struck.global_position)
		game._impact_effect(to_point, true, Vector3.UP, false)
		game._play_cue_3d("blast", to_point)
		node.queue_free()
		rockets.remove_at(i)

func _clear_rockets() -> void:
	for r in rockets:
		if is_instance_valid(r.node):
			r.node.queue_free()
	rockets.clear()

# ---------------------------------------------------------------- presentation

func _say(text: String, seconds: float) -> void:
	notice = text
	notice_left = seconds

static func _ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dTH" % n
	return "%d%s" % [n, {1: "ST", 2: "ND", 3: "RD"}.get(n % 10, "TH")]

func _dress() -> void:
	if dressing == null:
		return
	for i in mini(items.size(), dressing.item_nodes.size()):
		dressing.item_nodes[i].visible = items[i].off <= 0.0
	var me: int = game.mp.me()
	if state.racers.has(me):
		dressing.light_gate(state.racers[me].next)

func _results() -> void:
	if game.game_state in ["playing", "paused"]:
		game.game_state = "finished"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		game.screen.open("race_results")

# [place text, name, time or gap, best lap, is you]
func results() -> Array:
	var rows: Array = []
	if state == null:
		return rows
	var place := 1
	for id in state.standings():
		var r: Dictionary = state.racers[id]
		var total: String = State.time_text(r.finish) if r.finish >= 0.0 else "DID NOT FINISH"
		rows.append([_ordinal(place), game.mp.name_of(id), total, State.time_text(r.best), id == game.mp.me()])
		place += 1
	return rows

# ---------------------------------------------------------------- the room

func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

func _config_list() -> Array:
	return [int(config.laps), int(config.bots), int(config.skill), int(bool(config.combat)), int(config.track)]

func _take_config(list) -> void:
	if list is Array and list.size() == 5:
		config = {"laps": clampi(int(list[0]), 1, 9), "bots": clampi(int(list[1]), 0, 9), "skill": clampi(int(list[2]), 0, 2), "combat": int(list[3]) == 1,
			"track": clampi(int(list[4]), 0, Circuits.LIST.size() - 1)}

# In a racing room before the start: the host shares its rules, everyone else their vehicle.
func _lobby(delta: float) -> void:
	var mp = game.mp
	if not mp.connected() or not mp.racing:
		return
	_lobby_wait -= delta
	if _lobby_wait > 0.0:
		return
	_lobby_wait = 1.0
	if authority():
		mp.send({"t": "ia", "race": "lobby", "cfg": _config_list()})
	else:
		mp.send({"t": "ih", "race": "pick", "k": kind, "lv": Livery.chosen(kind)})

func _send_state() -> void:
	if not game.mp.connected():
		return
	var rows: Array = []
	for entry in field:
		var id := int(entry[0])
		var r: Dictionary = state.racers[id]
		var c: Dictionary = cars[id]
		rows.append([id, entry[1], r.lap, r.next, snappedf(r.s, 0.1), snappedf(r.finish, 0.01), snappedf(r.best, 0.01), snappedf(r.last, 0.01), snappedf(r.lapped_at, 0.01),
			c.rec_n, snappedf(c.rec_s, 0.1), c.boost_n, c.rockets, snappedf(c.shield, 0.1), snappedf(c.pending, 0.1)])
	var taken: Array = []
	for i in items.size():
		if items[i].off > 0.0:
			taken.append(i)
	game.mp.send({"t": "ia", "race": "st", "rid": rid, "ph": phase, "ck": snappedf(clock, 0.01), "cfg": _config_list(), "r": rows, "it": taken, "lv": _looks_list()})

# Room messages. The caller has already checked the sender is in the room.
func receive(m: Dictionary, from: int) -> void:
	var mp = game.mp
	var what := str(m.get("race", ""))
	if m.t == "ih":
		if not authority():
			return
		if what == "pick":
			var choice := str(m.get("k", "car"))
			picks[from] = choice if Vehicles.SPECS.has(choice) else "car"
			looks[from] = Livery.clean(str(picks[from]), m.get("lv"))
		elif active and int(m.get("rid", -1)) == rid and cars.has(from):
			if what == "recover":
				request_recover(from)
			elif what == "fire" and phase == "racing" and bool(config.combat):
				_fire_rocket(from)
		return
	if from != mp.host_id or authority():
		return
	match what:
		"lobby":
			var before := str(_config_list())
			_take_config(m.get("cfg"))
			if str(_config_list()) != before and game.screen.visible and game.screen.page == "play":
				game.screen.open("play")
		"wait":
			_take_config(m.get("cfg"))
			_follow()
		"st":
			_take_state(m)
		"rocket", "line":
			if not active or int(m.get("rid", -1)) != rid:
				return
			var a = m.get("a")
			var b = m.get("b")
			if not (a is Array and b is Array and a.size() == 3 and b.size() == 3):
				return
			if what == "rocket":
				_launch(int(m.get("by", 0)), Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]))
			else:
				game._spawn_tracer_beam(Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]), true)

# The host has started: a racer waiting on the setup page (or the last results) goes with them.
func _follow() -> void:
	var waiting: bool = game.game_state == "title" and game.screen.page == "play"
	if waiting and not active and not game.loading_match:
		game._start_match()

func _take_state(m: Dictionary) -> void:
	var rows = m.get("r")
	if not rows is Array or rows.is_empty() or rows.size() > MAX_FIELD:
		return
	if not active:
		return
	var me: int = game.mp.me()
	if int(m.get("rid", -1)) != rid:
		_take_config(m.get("cfg"))
		var list: Array = []
		for row in rows:
			if not (row is Array and row.size() == 15 and Vehicles.SPECS.has(str(row[1]))):
				return
			list.append([int(row[0]), str(row[1])])
		var human := {}
		var shared = m.get("lv")
		if shared is Array:
			for pair in shared:
				if pair is Array and pair.size() == 2:
					human[int(pair[0])] = pair[1]
		_give_looks(list, human)
		rid = int(m.get("rid", 0))
		_make_field(list)
		spectating = not cars.has(me)
	phase = str(m.get("ph", phase))
	var host_clock := float(m.get("ck", clock))
	if absf(host_clock - clock) > 0.25:
		clock = host_clock
	for row in rows:
		if not (row is Array and row.size() == 15):
			continue
		var id := int(row[0])
		if not cars.has(id):
			continue
		var r: Dictionary = state.racers[id]
		var c: Dictionary = cars[id]
		r.lap = int(row[2])
		r.next = clampi(int(row[3]), 0, state.gates.size() - 1)
		r.s = float(row[4])
		r.finish = float(row[5])
		r.best = float(row[6])
		r.last = float(row[7])
		r.lapped_at = float(row[8])
		c.rec_n = int(row[9])
		c.rec_s = float(row[10])
		c.boost_n = int(row[11])
		c.rockets = int(row[12])
		c.shield = float(row[13])
		c.pending = float(row[14])
		if state.first_finish < 0.0 and r.finish >= 0.0:
			state.first_finish = r.finish
	var taken = m.get("it", [])
	if taken is Array:
		for i in items.size():
			items[i].off = 1.0 if i in taken else 0.0
	if phase == "over":
		_results()
