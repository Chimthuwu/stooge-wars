extends SceneTree
# Fred's Grenade Launcher: which arenas get one, and one grenade followed from the trigger
# to its hundredth bounce in Reactor Foundry.
#   godot --headless --path . --script res://tools/fred_check.gd
var game: Node
var frame := 0
var fred: Dictionary = {}
var fired_at := 0.0
var clock := 0.0
var top := 0.0
var marks := {}
var last_count := 0

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _process(delta: float) -> bool:
	frame += 1
	# One arena every 10 frames, so its floors are in the physics world before spots are tried.
	if frame < 104:
		if frame % 10 == 3:
			game.mp.bot_count = 0
			game.arena_choice = (frame - 3) / 10
			game._build_arena()
		elif frame % 10 == 9:
			var list: Array = game._with_weapons(game.arena_info.get("pickups", []), 2)
			var freds: Array = list.filter(func(s): return s.kind == "fred")
			print("CHECK arena ", game.arena_choice, " fred pickups=", freds.size(), (" at " + str(freds[0].pos)) if not freds.is_empty() else "")
		return false
	if frame == 104:
		game.arena_choice = 1
		game._build_arena()
		game._start_match()
	elif frame == 160:
		game.game_state = "playing"
		game.give_weapon(15)
		game.selected_weapon = 15
		game.target_weapon = 15
		game.switch_state = game.SwitchState.NONE
		print("CHECK holding ", game.WEAPON_NAMES[game.selected_weapon], " owned=", game.owned[15], " model=", game.extras.models[10].visible)
		game.camera.rotation.x = -0.35
		game._fire_selected()
		var mine: Array = game.extras.bolts.filter(func(b): return b.kind == "fred")
		if mine.is_empty():
			print("CHECK FAIL no grenade")
			quit()
			return true
		fred = mine[0]
		print("CHECK grenade colour=", fred.node.material_override.albedo_color, " counter=", fred.counter.text)
	elif frame > 160:
		clock += delta
		game.health = 100
		if game.extras.bolts.has(fred):
			top = maxf(top, fred.v.length())
			for n in [1, 10, 30, 60, 90, 99]:
				if fred.count >= n and not marks.has(n):
					marks[n] = true
					print("CHECK bounce ", fred.count, " at ", snappedf(clock, 0.01), " s, speed ", snappedf(fred.v.length(), 0.1), " m/s, counter ", fred.counter.text)
			last_count = fred.count
		else:
			print("CHECK grenade gone after ", snappedf(clock, 0.01), " s, last count ", last_count, " (went off on bounce ", last_count + 1, "), top speed ", snappedf(top, 0.1))
			quit()
			return true
		if clock > 300.0:
			print("CHECK FAIL still bouncing after 300 s, count ", fred.count)
			quit()
			return true
	return false
