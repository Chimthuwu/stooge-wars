extends Node
# Online play. A room relays small messages between up to six players. Each player
# simulates themselves: whoever shoots says "I hit you", and whoever is hit applies
# it and says when they died. That is fine among friends; it does not stop cheats.

const SERVER := "wss://stooge-wars-rooms.chimske.workers.dev/ws"
const SEND_EVERY := 0.05
const GONE := Vector3(0, -500, 0)

signal changed

var game
var socket: WebSocketPeer
var room := ""
var problem := ""
var my_id := 0
var my_slot := 0
var host_id := 0
var peers: Dictionary = {}   # id -> {body, rig, slot, playing, position, yaw, crouch}
var scores: Dictionary = {}  # id -> frags
var last_attacker := 0
var send_wait := 0.0
var connect_wait := 0.0
var bot_hidden := false
var bot_layers := Vector2i(1, 1)

func connected() -> bool:
	return my_id > 0

# Somebody else is in the match, so the computer rival stays away.
func active() -> bool:
	for id in peers:
		if peers[id].playing:
			return true
	return false

func player_count() -> int:
	return peers.size() + 1

func join(room_name: String) -> void:
	leave()
	room = ""
	for letter in room_name.strip_edges().to_lower():
		if letter in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			room += letter
	room = room.left(24)
	if room.is_empty():
		room = "lobby"
	var base := OS.get_environment("STOOGE_SERVER")
	if base.is_empty():
		base = SERVER
	socket = WebSocketPeer.new()
	problem = ""
	connect_wait = 10.0
	if socket.connect_to_url("%s?room=%s" % [base, room]) != OK:
		_drop("Could not start the connection.")
	changed.emit()

func leave() -> void:
	if socket:
		socket.close()
	socket = null
	my_id = 0
	host_id = 0
	for id in peers:
		peers[id].body.queue_free()
	peers.clear()
	scores.clear()
	problem = ""
	changed.emit()

func _drop(reason: String) -> void:
	var was := connected()
	leave()
	problem = reason
	if was:
		game._feedback("DISCONNECTED FROM ROOM", 3.0, 3)
	changed.emit()

func send(message: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(message))

func _process(delta: float) -> void:
	_poll(delta)
	_update_bot_presence()
	for id in peers:
		var p: Dictionary = peers[id]
		var body: CharacterBody3D = p.body
		body.visible = p.playing
		body.collision_layer = 1 if p.playing else 0
		if p.playing:
			body.position = body.position.lerp(p.position, minf(1.0, delta * 18.0))
			body.rotation.y = lerp_angle(body.rotation.y, p.yaw, minf(1.0, delta * 18.0))
			p.rig.scale.y = move_toward(p.rig.scale.y, 0.64 if p.crouch else 1.0, delta * 4.0)
		else:
			body.position = GONE
	if not connected():
		return
	send_wait -= delta
	if send_wait <= 0.0:
		send_wait = SEND_EVERY
		var at: Vector3 = game.player.position
		send({"t": "s", "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "y": snappedf(game.player.rotation.y, 0.001),
			"c": game.crouching, "i": game.game_state == "playing" or game.game_state == "paused"})

func _poll(delta: float) -> void:
	if not socket:
		return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING or (state == WebSocketPeer.STATE_OPEN and not connected()):
		connect_wait -= delta
		if connect_wait <= 0.0:
			_drop("The room server did not answer.")
			return
	while socket and socket.get_available_packet_count() > 0:
		var message = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if message is Dictionary and message.get("t") is String:
			_receive(message)
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_drop(problem if not problem.is_empty() else "The connection closed.")

func _vector(value) -> Vector3:
	if value is Array and value.size() == 3:
		var v := Vector3(float(value[0]), float(value[1]), float(value[2]))
		if v.is_finite():
			return v.limit_length(1000.0)
	return Vector3.ZERO

func _receive(m: Dictionary) -> void:
	var from := int(m.get("from", 0))
	match m.t:
		"hi":
			my_id = int(m.id)
			my_slot = int(m.slot)
			host_id = int(m.host)
			scores = {my_id: 0}
			for other in m.get("peers", []):
				_add_peer(int(other.id), int(other.slot))
			if int(m.get("arena", -1)) >= 0:
				game._set_arena(int(m.arena))
			elif host_id == my_id:
				send({"t": "arena", "a": game.arena_choice})
			changed.emit()
		"full":
			problem = "That room is full."
		"join":
			_add_peer(int(m.id), int(m.slot))
			game._feedback("PLAYER %d JOINED" % (int(m.slot) + 1), 2.5, 3)
			if host_id == my_id:
				var list := []
				for id in scores:
					list.append([id, scores[id]])
				send({"t": "sync", "to": int(m.id), "scores": list, "a": game.arena_choice})
			changed.emit()
		"leave":
			var id := int(m.id)
			if peers.has(id):
				peers[id].body.queue_free()
				peers.erase(id)
				scores.erase(id)
				game._feedback("A PLAYER LEFT", 2.5, 3)
				changed.emit()
		"host":
			host_id = int(m.id)
			changed.emit()
		"sync":
			if from != host_id:
				return
			for entry in m.get("scores", []):
				if entry is Array and entry.size() == 2:
					scores[int(entry[0])] = int(entry[1])
			game._set_arena(int(m.get("a", 0)))
			_show_scores()
		"arena":
			if from == host_id:
				game._set_arena(int(m.get("a", 0)))
		"s":
			if peers.has(from):
				var p: Dictionary = peers[from]
				var at := _vector(m.get("p"))
				var playing := bool(m.get("i", false))
				# Don't glide across the level after a respawn.
				if playing and (not p.playing or p.position.distance_to(at) > 8.0):
					p.body.position = at
				p.position = at
				p.yaw = float(m.get("y", 0.0))
				p.crouch = bool(m.get("c", false))
				p.playing = playing
		"fx":
			game._remote_shot(int(m.get("w", 0)), _vector(m.get("o")), _vector(m.get("d")))
		"hit":
			if peers.has(from) and (game.game_state == "playing" or game.game_state == "paused"):
				last_attacker = from
				game._player_damage(clampi(int(m.get("d", 0)), 0, 100), _vector(m.get("o")), true)
				last_attacker = 0
		"dead":
			if peers.has(from):
				game._spawn_elimination_burst(peers[from].body.position, true)
				var by := int(m.get("by", 0))
				if by == my_id:
					game._feedback("PLAYER %d ELIMINATED" % (peers[from].slot + 1), 2.0, 3)
					game._play_cue("elimination")
				_credit(by)
		"restart":
			reset_scores()
			if game.game_state != "title":
				game._start_match()

func _credit(id: int) -> void:
	if id == my_id or peers.has(id):
		scores[id] = int(scores.get(id, 0)) + 1
		_show_scores()
		if game.game_state == "playing" or game.game_state == "paused":
			game._check_end()

# The game's two score numbers become "you" and "the best of the others".
func _show_scores() -> void:
	var best := 0
	for id in peers:
		best = maxi(best, int(scores.get(id, 0)))
	game.player_score = int(scores.get(my_id, 0))
	game.bot_score = best
	game._update_hud()

func after_start() -> void:
	if connected():
		_show_scores()

func reset_scores() -> void:
	for id in scores:
		scores[id] = 0
	game.player_score = 0
	game.bot_score = 0

func died() -> void:
	send({"t": "dead", "by": last_attacker})
	_credit(last_attacker)

func is_enemy(body) -> bool:
	for id in peers:
		if peers[id].body == body:
			return peers[id].playing
	return false

func enemies() -> Array:
	var list := []
	for id in peers:
		if peers[id].playing:
			list.append(peers[id].body)
	return list

func hit(body, amount: int, origin: Vector3) -> void:
	for id in peers:
		if peers[id].body == body:
			send({"t": "hit", "to": id, "d": amount, "o": [origin.x, origin.y, origin.z]})
			return

# The spot farthest from everyone else.
func spawn_point() -> Vector3:
	var points: Array = [game.get_player_spawn(), game.get_bot_spawn()]
	for point in game.arena_info.get("spawn_points", []):
		points.append(point + Vector3.UP * 0.3)
	var best: Vector3 = points[my_slot % points.size()]
	var best_distance := -1.0
	for point in points:
		var nearest := INF
		for id in peers:
			if peers[id].playing:
				nearest = minf(nearest, point.distance_to(peers[id].position))
		if nearest != INF and nearest > best_distance:
			best = point
			best_distance = nearest
	return best

func _update_bot_presence() -> void:
	var hide := active()
	var bot: CharacterBody3D = game.bot
	if hide:
		if not bot_hidden:
			bot_layers = Vector2i(bot.collision_layer, bot.collision_mask)
			game._clear_impact_effects()
		bot.visible = false
		bot.collision_layer = 0
		bot.collision_mask = 0
		bot.position = GONE
	elif bot_hidden:
		bot.visible = true
		bot.collision_layer = bot_layers.x
		bot.collision_mask = bot_layers.y
		bot.position = game.get_bot_spawn()
		bot.velocity = Vector3.ZERO
		game._reset_bot_navigation()
	bot_hidden = hide

func _add_peer(id: int, slot: int) -> void:
	if peers.has(id):
		return
	var body := CharacterBody3D.new()
	body.name = "Player%d" % id
	body.position = GONE
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	var rig := Node3D.new()
	body.add_child(rig)
	var colours := [Color(0.55, 0.12, 0.08), Color(0.36, 0.42, 0.18), Color(0.72, 0.52, 0.16), Color(0.46, 0.44, 0.40), Color(0.45, 0.2, 0.34), Color(0.75, 0.34, 0.08)]
	var armour: StandardMaterial3D = game.ArenaBuilder.create_material(colours[slot % colours.size()], 0.4, 0.55, colours[slot % colours.size()], 0.25)
	var dark: StandardMaterial3D = game.ArenaBuilder.palette_material("carbon")
	var glow: StandardMaterial3D = game.ArenaBuilder.palette_material("amber")
	for side in [-0.16, 0.16]:
		game.ArenaBuilder.add_detail(rig, "Leg", Vector3(side, 0.42, 0), Vector3(0.2, 0.84, 0.24), dark)
		game.ArenaBuilder.add_detail(rig, "Arm", Vector3(side * 2.5, 1.12, -0.06), Vector3(0.14, 0.56, 0.18), armour)
	game.ArenaBuilder.add_detail(rig, "Torso", Vector3(0, 1.14, 0), Vector3(0.58, 0.62, 0.34), armour)
	game.ArenaBuilder.add_detail(rig, "Head", Vector3(0, 1.62, 0), Vector3(0.3, 0.3, 0.3), dark)
	game.ArenaBuilder.add_detail(rig, "Visor", Vector3(0, 1.64, -0.16), Vector3(0.22, 0.07, 0.02), glow)
	game.ArenaBuilder.add_detail(rig, "Gun", Vector3(0.3, 1.02, -0.4), Vector3(0.12, 0.14, 0.7), dark)
	var tag := Label3D.new()
	tag.text = "P%d" % (slot + 1)
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.pixel_size = 0.006
	body.add_child(tag)
	game.add_child(body)
	peers[id] = {"body": body, "rig": rig, "slot": slot, "playing": false, "position": GONE, "yaw": 0.0, "crouch": false}
	scores[id] = int(scores.get(id, 0))
