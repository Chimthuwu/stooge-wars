extends Node
# Sitting down on a moving train. Lives under the moving body; the body's seats are {pos (local to it), yaw,
# who}. Press the use key beside a free seat to sit: your body is held on the seat every tick (so a train
# that is braking or turning round cannot shake you off), you crouch to seated height, and your collision is
# switched off. Jump, crouch, the use key or walking stands you up. Dying, a respawn, a teleport or a car
# also let go: if anything but this moves you off the seat, you are simply let go where you now are.

const REACH := 1.7

var game
var body: Node3D
var seats: Array = []
var aboard: Callable
var seated := -1
var _snap := Vector3.ZERO

func attach(game_ref, host: Node3D, seat_list: Array, aboard_test: Callable) -> void:
	game = game_ref
	body = host
	seats = seat_list
	aboard = aboard_test

func _physics_process(delta: float) -> void:
	if game == null or body == null:
		return
	var player = game.player
	if player == null or not is_instance_valid(player):
		return
	var riding = game.get("riding")
	var in_vehicle: bool = riding != null and riding.has_method("riding") and riding.riding()
	if seated >= 0:
		var asked := Input.is_action_just_pressed("use") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch")
		var walking := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.6
		if asked or walking or game.game_state != "playing" or game.health <= 0 or in_vehicle:
			stand()
			return
		if player.global_position.distance_to(_snap) > 0.6:
			stand(false)
			return
		_snap = body.to_global(seats[seated].pos + Vector3(0, 0.2, 0))
		player.global_position = _snap
		player.velocity = Vector3.ZERO
		game._set_crouch(true)
		if is_instance_valid(game.camera):
			game.camera.position.y = lerpf(game.camera.position.y, 1.22, minf(1.0, delta * 8.0))
		if riding != null:
			riding.hint = "SPACE  STAND UP"
		return
	if game.game_state != "playing" or in_vehicle or game.health <= 0 or not aboard.call(player.global_position):
		return
	var near := _nearest(player.global_position)
	if near < 0:
		return
	if riding != null:
		riding.hint = "%s  SIT" % game.settings.key_name("use")
	if Input.is_action_just_pressed("use"):
		sit(near)

func _nearest(point: Vector3) -> int:
	var best := -1
	var best_d := REACH
	for i in seats.size():
		if int(seats[i].who) != 0:
			continue
		var d: float = body.to_global(seats[i].pos).distance_to(point + Vector3(0, -0.3, 0))
		if d < best_d:
			best_d = d
			best = i
	return best

func sit(index: int) -> void:
	if index < 0 or index >= seats.size() or seated >= 0 or int(seats[index].who) != 0:
		return
	seated = index
	seats[index].who = 1
	var player = game.player
	player.collision_mask = 0
	player.velocity = Vector3.ZERO
	player.rotation.y = body.global_rotation.y + float(seats[index].yaw)
	_snap = player.global_position
	game._set_crouch(true)

func stand(reposition := true) -> void:
	if seated < 0:
		return
	var seat: Dictionary = seats[seated]
	seats[seated].who = 0
	seated = -1
	var player = game.player
	player.collision_mask = 1
	if reposition:
		var aisle := -signf(seat.pos.z) * 0.62
		player.global_position = body.to_global(Vector3(seat.pos.x, 0.06, aisle))
		player.velocity = Vector3.ZERO
	game._set_crouch(false)
	if game.get("riding") != null:
		game.riding.hint = ""

func _exit_tree() -> void:
	if seated >= 0 and game != null and is_instance_valid(game.player):
		game.player.collision_mask = 1
