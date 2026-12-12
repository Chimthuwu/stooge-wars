extends SceneTree
var game
var frame := 0
var started := false
var n := 0
var busy := false
func _initialize():
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _physics_process(_d):
	if busy:
		return false
	if game.warming or (not started and game.game_state != "title") or (not started and frame < 90):
		frame += 1
		return false
	if not started:
		started = true
		busy = true
		game.screen.open("main")
		game.mp.bot_count = 0
		game.screen.open("loading", "", "X")
		await process_frame
		await process_frame
		print("J before y ", game.player.position.y, " fly ", game.flyover.active)
		game._set_arena(11)
		print("J after set_arena y ", game.player.position.y, " spawn ", game.get_player_spawn(), " hs ", game.arena_info.get("hell_start"), " sp ", game.mp.spawn_point(game.mp.me()))
		game._start_match()
		print("J after start_match y ", game.player.position.y)
		busy = false
		return false
	n += 1
	if n < 40:
		print("J f%d state=%s choice=%d y=%.1f fly=%s page=%s" % [n, game.game_state, game.arena_choice, game.player.position.y, str(game.flyover.active), game.screen.page])
	if n % 100 == 0 and n < 800:
		var start = game.arena_info.get("hell_start", Vector3.INF) if game.arena_choice == 11 else Vector3.INF
		print("J n=%d state=%s warming=%s choice=%d y=%.1f vy=%.1f start_y=%.1f" % [n, game.game_state, str(game.warming), game.arena_choice, game.player.position.y, game.player.velocity.y, start.y])
	if n >= 800:
		quit()
	return false
