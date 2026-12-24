extends SceneTree
# Every flight in every arena, walked with the real player controller:
#   godot --headless --path . --script res://tools/ramp_check.gd
#
# For each registered ramp (and each stair flight): put the player on the floor below it, hold
# forward, and see whether they get up it without jumping. Then turn round and walk back down.
# Nothing here teleports the player mid-walk and nothing presses jump: if a flight only works with
# a jump or a shove, this fails.
#
# It also prints the incline of every flight, so the numbers can be read rather than assumed.

const Navigation := preload("res://arena_navigation.gd")
const Builder := preload("res://arena_builder.gd")

var MAPS := [MapCatalog.BRIDGEWORKS, MapCatalog.FOUNDRY, MapCatalog.HELIX, MapCatalog.YARD,
	MapCatalog.PSYCHOSIS_BASIN, MapCatalog.QUARRY, MapCatalog.DUSTBOWL, MapCatalog.LOWLINE, MapCatalog.BLACKWATER_LOCK, MapCatalog.VICE_DISTRICT] + MapCatalog.VAULT.keys()
const CLIMB := 7.0      # seconds allowed to get up a flight
const DESCEND := 7.0
const APPROACH := 1.2   # metres of flat floor before the foot (some flights start at a ledge)

var game: Node
var frame := 0
var stage := "build"
var index := MAPS.find(MapCatalog.ORBITAL_SIEGE) if "vault" in OS.get_cmdline_user_args() else 0
var job := 0
var jobs: Array = []
var began := 0
var waited := 0
var passed := 0
var failed := 0
var climb_time := 0.0

func _initialize() -> void:
	# ONLY=6,8 limits the sweep to those map indices, for running it in pieces.
	var only := OS.get_environment("ONLY")
	if only != "":
		var ids := only.split(",", false)
		MAPS = MAPS.filter(func(m): return str(m) in ids)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("CHECK PASS ", what)
	else:
		failed += 1
		print("CHECK FAIL ", what)

func _elapsed() -> float:
	return float(Engine.get_physics_frames() - began) / 60.0

func _process(_delta: float) -> bool:
	frame += 1
	if game.warming:
		return false
	match stage:
		"build":
			if index >= MAPS.size():
				_finish()
				return true
			game.arena_choice = MAPS[index]
			game.mp.bot_count = 0
			game.game_state = "title"
			game._build_arena()
			game.game_state = "playing"
			for id in game.mp.bots:
				game.mp.bots[id].free_body()   # their bodies would stand on the ramps
			game.mp.bots.clear()
			game.menu_city = false
			jobs = []
			for entry: Dictionary in game.arena_info.get("ramps", []):
				jobs.append({"name": "ramp", "from": entry["entry"], "to": entry["landing"]})
			for entry: Dictionary in game.arena_info.get("stairs", []):
				jobs.append({"name": "stair", "from": entry["entry"], "to": entry["landing"]})
			job = 0
			stage = "report"
			print("--- %s: %d flights" % [MapCatalog.name_of(MAPS[index]), jobs.size()])
		"report":
			if job >= jobs.size():
				index += 1
				stage = "build"
				return false
			var flight: Dictionary = jobs[job]
			var degrees: float = Builder.ramp_degrees(flight.from, flight.to)
			print("FLIGHT %s %s -> %s: %.1f degrees, %.1f m of run" % [flight.name,
				str(flight.from), str(flight.to), degrees,
				Vector2(flight.to.x - flight.from.x, flight.to.z - flight.from.z).length()])
			_check(degrees <= Builder.RAMP_MAX_DEGREES,
				"%s %s is under %.0f degrees (%.1f)" % [MapCatalog.name_of(MAPS[index]),
				flight.name, Builder.RAMP_MAX_DEGREES, degrees])
			_about(flight, -APPROACH)
			began = Engine.get_physics_frames()
			waited = 0
			stage = "climb"
		"climb":
			var flight: Dictionary = jobs[job]
			var along: Vector3 = _along(flight)
			var run: float = _run(flight)
			if waited < 20:
				waited += 1
				return false
			_face(game.player.global_position + along)
			Input.action_press("move_forward")
			var climbed: float = (game.player.global_position - flight.from).dot(along)
			var here: Vector3 = game.player.global_position
			if climbed >= run - 0.8 and here.y >= flight.to.y - 0.35 and game.player.is_on_floor():
				Input.action_release("move_forward")
				climb_time = _elapsed()
				_check(true, "%s %s is walked up in %.1f s (%.1f degrees)" % [MapCatalog.name_of(MAPS[index]),
					flight.name, climb_time, Builder.ramp_degrees(flight.from, flight.to)])
				_about(flight, APPROACH)
				began = Engine.get_physics_frames()
				waited = 0
				stage = "descend"
			elif _elapsed() > CLIMB or here.y < flight.from.y - 2.5:
				Input.action_release("move_forward")
				_check(false, "%s %s: walking up (%.1f of %.1f m after %.1f s, at %s, velocity %s, touching %s)" % [
					MapCatalog.name_of(MAPS[index]), flight.name, climbed, run, _elapsed(),
					str(here.snappedf(0.1)), str(game.player.velocity.snappedf(0.1)), _touching()])
				job += 1
				stage = "report"
		"descend":
			var flight: Dictionary = jobs[job]
			var along: Vector3 = _along(flight)
			var run: float = _run(flight)
			if waited < 20:
				waited += 1
				return false
			_face(game.player.global_position - along)
			Input.action_press("move_forward")
			var descended: float = (flight.to - game.player.global_position).dot(along)
			var here: Vector3 = game.player.global_position
			if descended >= run - 2.0 and here.y <= flight.from.y + 0.6:
				Input.action_release("move_forward")
				_check(true, "%s %s is walked back down (%.1f s)" % [MapCatalog.name_of(MAPS[index]),
					flight.name, _elapsed()])
				job += 1
				stage = "report"
			elif _elapsed() > DESCEND or here.y < flight.from.y - 2.5:
				Input.action_release("move_forward")
				_check(false, "%s %s: walking down (%.1f of %.1f m after %.1f s, at %s, touching %s)" % [
					MapCatalog.name_of(MAPS[index]), flight.name, descended, run, _elapsed(),
					str(here.snappedf(0.1)), _touching()])
				job += 1
				stage = "report"
	return false

func _finish() -> void:
	Input.action_release("move_forward")
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL deliberate failure")
	print("RESULT ramp_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _along(flight: Dictionary) -> Vector3:
	var delta: Vector3 = flight.to - flight.from
	delta.y = 0.0
	return delta.normalized()

func _run(flight: Dictionary) -> float:
	var delta: Vector3 = flight.to - flight.from
	delta.y = 0.0
	return delta.length()

# Stand the player `offset` metres along the flight from its foot: negative is the approach, which
# is what the climb starts from; positive is on the landing, which is what the descent starts from.
# A flight whose foot is hard against a wall or the edge of a deck gets a shorter run-up rather than
# being put inside the wall, which would fail for the test's own reason.
func _about(flight: Dictionary, offset: float) -> void:
	var along: Vector3 = _along(flight)
	# The approach is measured back from the foot, the landing on from the top.
	var at: Vector3 = (flight.from if offset < 0.0 else flight.to) + along * offset
	var floor_y: float = flight.from.y if offset < 0.0 else flight.to.y
	if offset < 0.0 and not _has_floor(at, floor_y):
		at = flight.from - along * 0.4
	game.player.global_position = Vector3(at.x, floor_y + 1.0, at.z)
	game.player.velocity = Vector3.ZERO

func _has_floor(at: Vector3, floor_y: float) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.0, 0), at - Vector3(0, 2.5, 0))
	query.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(query)
	return not hit.is_empty() and absf(hit.position.y - floor_y) < 0.6

func _face(target: Vector3) -> void:
	var d: Vector3 = target - game.player.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)

func _touching() -> String:
	var out: Array = []
	for k in game.player.get_slide_collision_count():
		var hit: KinematicCollision3D = game.player.get_slide_collision(k)
		out.append("%s at %s normal %s" % [hit.get_collider().name,
			str(hit.get_collider().global_position.snappedf(0.1)), str(hit.get_normal().snappedf(0.01))])
	return str(out)
