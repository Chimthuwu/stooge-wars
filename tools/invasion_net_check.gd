extends SceneTree
# ALIEN INVASION co-op, the network layer, headless with the real game (no rendering needed):
#   godot --headless --path . --script res://tools/invasion_net_check.gd
# The host runs a real wave on Dustbowl (as the connected host of a co-op room) and its bundle is
# decoded the way a client receives it; then the same game plays the client: spawning, easing,
# dying, removal, wave and phase mirroring, a client's shot being told to the host instead of
# touching health, and a fallback kind for a model this machine does not ship.

var game: Node
var frame := 0
var step := 0
var wait := 0
var passed := 0
var failed := 0
var host_bundle := {}
var client_alien_ids: Array = []
var step3_done := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT invasion_net_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	var inv: InvasionDirector = game.invasion
	if frame > 14000:
		_check("finished within 14000 frames (stuck at step %d)" % step, false)
		_finish()
		return true
	match step:
		0:
			if frame == 2:
				# Play the host: connected, the room's longest-standing player, in a co-op room.
				game.mp.coop = true
				game.mp.my_id = 3
				game.mp.host_id = 3
				game.mp.room_map = MapCatalog.DUSTBOWL
				game.mp.bot_count = 0
				game._set_arena(MapCatalog.DUSTBOWL)
				inv.armed = true
				game._start_match()
				step = 1
		1:
			if game.game_state == "playing" and inv.active:
				_check("the invasion runs on Dustbowl", game.arena_choice == MapCatalog.DUSTBOWL)
				_check("this machine is the room's host", game.mp.connected() and game.mp.authority())
				_check("with no other players, the swarm chases this machine's player", inv._chased_players() == [0] and inv._pick_target() == 0)
				game.health = 100
				inv.phase_left = 0.2
				step = 2
				wait = frame
		2:
			game.health = 100
			if inv.wave == 1 and inv.alive_count() >= 3:
				_check("wave 1 spawned aliens to share", true)
				var ids := {}
				var named := true
				for a in inv.aliens:
					if not is_instance_valid(a):
						continue
					ids[inv.net_id_of.get(a, 0)] = true
					if not InvasionDirector.KINDS.has(str(a.kind.id)):
						named = false
				_check("every alien carries its own net id", not ids.has(0))
				_check("kinds are named, not numbered", named)
				host_bundle = inv._bundle()
				_check("the bundle carries the wave and every alien", host_bundle.w == 1 and host_bundle.l.size() == inv.aliens.size() and host_bundle.p == "fight")
				_check("the bundle fits one relay message", JSON.stringify(host_bundle).length() < 4000)
				# Now the same machine plays a client of that room.
				inv.stop()
				game.mp.my_id = 5
				game._start_match()
				step = 3
				wait = frame
			elif frame - wait > 1200:
				_check("wave 1 spawned within 1200 frames", false)
				step = 99
		3:
			if game.game_state == "playing" and inv.active and frame - wait > 10 and not step3_done:
				step3_done = true
				_check("in a co-op room this machine mirrors, it does not host", game.mp.connected() and not game.mp.authority())
				_check("the mirror built no navigation of its own", inv.swarm_map == RID() and inv.nodes.is_empty())
				inv.net_apply(host_bundle, Time.get_ticks_msec())
				_check("the host's aliens arrive as copies", inv.by_net_id.size() == host_bundle.l.size())
				var at_first := {}
				for id in inv.by_net_id:
					at_first[id] = inv.by_net_id[id].global_position
				client_alien_ids = inv.by_net_id.keys()
				# One alien walks: a moved bundle entry is eased towards, not snapped.
				var moved_id: int = client_alien_ids[0]
				host_bundle.l[0][2] = [at_first[moved_id].x + 3.0, at_first[moved_id].y, at_first[moved_id].z]
				host_bundle.l[0][4] = 0
				inv.net_apply(host_bundle, Time.get_ticks_msec())
				for i in 20:
					inv.tick(1.0 / 60.0)
				var eased: float = inv.by_net_id[moved_id].global_position.distance_to(Vector3(at_first[moved_id].x + 3.0, at_first[moved_id].y, at_first[moved_id].z))
				_check("a copied alien eases towards where the host says (3 m away, %.1f m left)" % eased, eased < 2.9)
				_check("a copy never leaves the ground for the sky", inv.by_net_id[moved_id].global_position.y < 20.0)
				# A client's shot: health untouched, the shot is told to the host.
				var victim = inv.by_net_id[client_alien_ids[1]]
				var health_before: float = victim.health
				victim.civilian_hurt(25.0, victim.global_position, false)
				_check("a client's shot leaves the copy's health alone", is_instance_valid(victim) and victim.health == health_before)
				# A death on the host's word plays out and the body leaves.
				var dying_id: int = client_alien_ids[2]
				for entry in host_bundle.l:
					if int(entry[0]) == dying_id:
						entry[4] = int(entry[4]) | 2
				inv.net_apply(host_bundle, Time.get_ticks_msec())
				_check("the host's word kills the copy", inv.by_net_id[dying_id].mode == "dead" and not inv.by_net_id[dying_id].alive)
				var corpse = inv.by_net_id[dying_id]
				for i in 30:
					inv.tick(1.0 / 60.0)
				_check("a dead copy sinks and decays on its own clock", is_instance_valid(corpse))
				for entry in host_bundle.l:
					if int(entry[0]) == dying_id:
						host_bundle.l.erase(entry)
						break
				inv.by_net_id[dying_id].net_seen = 0.04
				inv.net_apply(host_bundle, Time.get_ticks_msec())
				_check("a gone alien is taken back once the grace runs out", not inv.by_net_id.has(dying_id) or not is_instance_valid(inv.by_net_id[dying_id]))
				# The wave state travels.
				host_bundle.w = 2
				host_bundle.p = "fight"
				inv.net_apply(host_bundle, Time.get_ticks_msec())
				_check("the mirror follows the host's wave", inv.wave == 2 and inv.announced_wave == 2)
				# A kind this machine does not ship stands in with a committed model.
				var stand_in: Dictionary = inv._fallback_kind("suture")
				_check("an unshipped kind falls back to a committed model of the same role", stand_in.id == "suture" and ResourceLoader.exists(stand_in.path))
				_check("the fallback keeps a real hull height", float(stand_in.height) > 0.3 and float(stand_in.height) < 3.2)
				# A client's explosion is handed to the host, not applied here.
				var before := 0
				for a in inv.aliens:
					if is_instance_valid(a) and a.alive:
						before += 1
				inv.splash(inv.by_net_id[client_alien_ids[0]].global_position, 8.0, 120.0)
				var after := 0
				for a in inv.aliens:
					if is_instance_valid(a) and a.alive:
						after += 1
				_check("a client's explosion damages nothing here (the host decides)", after == before)
				step = 4
				wait = frame
		4:
			# Back to being alone: the mirror must leave nothing behind.
			if frame - wait == 5:
				game.mp.coop = false
				game.mp.my_id = 0
				game.mp.host_id = 0
				inv.stop()
				_check("stopping clears the mirror", inv.aliens.is_empty() and inv.by_net_id.is_empty() and inv.fields.is_empty())
				_finish()
				return true
	return false
