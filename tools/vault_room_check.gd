extends SceneTree
# Two processes, host and guest. Use only a local test room.
var game
var mp

func _initialize():
	if not OS.get_environment("STOOGE_SERVER").begins_with("ws://127.0.0.1:"):
		quit(2)
		return
	run.call_deferred()

func until(condition: Callable, label: String):
	var deadline := Time.get_ticks_msec() + 30000
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			print("FAIL ",label," ",mp.problem," ",game.screen.page," ",game.screen.selection())
			quit(1)
			await create_timer(5).timeout
		await process_frame
	print("PASS ",label)

func run():
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	mp = game.mp
	var host := "host" in OS.get_cmdline_user_args()
	game.screen.open_named("multiplayer_arena")
	mp.join("vault-test","",MapCatalog.ORBITAL_SIEGE)
	await until(func(): return mp.connected() and mp.authority()==host,"joined")
	if host:
		mp.configure(false,0,1)
		await until(func(): return mp.player_count()==2,"guest arrived")
		game._choose_arena(MapCatalog.FOUNDRY)
		await create_timer(2).timeout
		await game._start_match()
		await until(func(): return mp.peers.values().any(func(p): return p.playing),"guest spawned")
		for index in [12,13,14,15,11]:
			game.switch_map(index)
			await create_timer(3).timeout
		await create_timer(3).timeout
		game._play_again()
		await create_timer(8).timeout
	else:
		await until(func(): return game.screen.selection()==MapCatalog.FOUNDRY and not mp.can_start() and game.built_choice==0,"lobby only")
		await until(func(): return mp.can_start(),"committed")
		await game._start_match()
		await until(func(): return game.built_choice==MapCatalog.FOUNDRY,"foundry")
		for index in [12,13,14,15,11]:
			await until(func(): return game.built_choice==index,"host switch "+str(index))
		var mid: int = mp.match_id
		await until(func(): return mp.match_id>mid,"restart")
		mp.leave()
		game._go_to_menu()
		game.screen.open_named("multiplayer_arena")
		mp.join("vault-test")
		await until(func(): return mp.connected() and mp.can_start() and game.screen.selection()==11,"late join")
		mp._receive({"t":"arena","from":mp.host_id,"a":12,"cv":6})
		await until(func(): return not mp.can_start() and game.built_choice==11,"catalog mismatch")
	print("RESULT room PASS")
	quit()
