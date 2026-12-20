extends SceneTree
# Use a disposable APPDATA. Windowed diagnostic for shader variants and actual seats.
var failed := false
func _initialize():
	run.call_deferred()

func ticks(n):
	for i in n: await physics_frame

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	while game.warming: await process_frame
	game.mp.configure(false,0,1)
	game.mp.vehicles_on = true
	for id in MapCatalog.VAULT:
		game.settings.retro = {11:511,12:45,13:284,14:0}[id]
		game._choose_arena(id)
		await game._start_match()
		await ticks(15)
		if game.riding.active():
			for v in game.riding.manager.all().slice(0,2):
				game.player.global_position = v.safe_exit(0)
				game.player.velocity = Vector3.ZERO
				await ticks(3)
				game.riding.use()
				await ticks(3)
				var start: Vector3 = v.global_position
				Input.action_press("move_forward")
				await ticks(105)
				Input.action_release("move_forward")
				var travel := start.distance_to(v.global_position)
				print(id," ",v.kind," moved ",travel)
				if travel < 5 or game.riding.ride != v: failed = true
				game.riding.leave_now()
				await ticks(5)
		elif id != 11 and id != MapCatalog.FOGBOUND: failed = true
		if id==MapCatalog.FOGBOUND:
			game.player.position = Vector3(-9,0.2,0)
			game.player.rotation = Vector3.ZERO
			await ticks(5)
			for lit in [true,false,true]:
				var t := Time.get_ticks_usec()
				game.flashlight.visible = lit
				await RenderingServer.frame_post_draw
				print("Flashlight ",lit," frame ms ",(Time.get_ticks_usec()-t)/1000.0)
				await ticks(4)
				root.get_texture().get_image().save_jpg("res://.godot/fog-"+str(lit)+".jpg")
			game.mp.match_clock = 31
			await ticks(4)
			if game.arena_root.get_node("Vault/Live").phase != 1: failed = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/filter-"+str(id)+".jpg")
		game._go_to_menu()
		await ticks(3)
	print("RESULT visual failed=",failed)
	quit(1 if failed else 0)
