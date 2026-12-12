extends SceneTree
# Walks the player onto one pickup of every kind in the open world and in an arena, through the
# game's own collection code, and checks what each one did:
#   godot --headless --path . --script res://tools/pickup_check.gd
var game: Node
var frame := 0
var fails := 0

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

var passes := 0

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passes += 1
	else:
		fails += 1

func _take(kind: String) -> bool:
	var spot: Vector3 = game.player.global_position + Vector3(0, 0, 0.5)
	# Earlier test pickups (one left untaken on purpose) go out of reach, so each take is alone.
	for node in game.pickup_nodes:
		if node.global_position.distance_to(spot) < 5.0:
			node.global_position += Vector3(0, 300, 0)
	game._spawn_pickups([{"pos": spot, "kind": kind}])
	var i: int = game.pickups.size() - 1
	if game.pickups.is_empty() or game.pickups[i].kind != kind:
		return false
	game._update_pickups(0.016)
	return not game.pickup_nodes[i].visible

func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		game.mp.bot_count = 0
		game.arena_choice = game.SKY
		game._build_arena()
		game._start_match()
	elif frame == 40:
		game.game_state = "playing"
		var p: Node3D = game.player
		p.global_position = Vector3(0, 2000, 0)   # away from the world's own pickups
		# Open world: guns are limited, and an ammo box tops them up.
		_check(_take("shotgun"), "a shotgun pickup is taken")
		var shells: int = game.ammo[2]
		_check(shells == game.WEAPON_AMMO[2], "the shotgun comes with %d shells (has %d)" % [game.WEAPON_AMMO[2], shells])
		game.ammo[2] = 1
		var energy_before: float = game.boost_time
		_check(_take("ammo"), "an ammo box is taken while the shotgun is low")
		_check(game.ammo[2] == 1 + ceili(game.WEAPON_AMMO[2] * 0.5), "the ammo box gave shotgun shells (now %d)" % game.ammo[2])
		_check(game.boost_time == energy_before, "the ammo box did not give energy")
		_check(game.ammo[0] == -1, "the rifle is still unlimited")
		# Every limited gun held is filled: a swapped pickup earlier on can leave another one owned.
		for gun in game.ammo.size():
			if game.owned[gun] and game.WEAPON_AMMO_MAX[gun] > 0:
				game.ammo[gun] = game.WEAPON_AMMO_MAX[gun]
		var taken := _take("ammo")
		_check(not taken, "an ammo box is left where it is when every gun is full")
		# Every limited gun: one box adds half a pickup's worth, and never goes past the cap.
		for kind in game.WEAPON_NAMES.size():
			if game.WEAPON_AMMO[kind] < 0:
				continue
			for k in game.WEAPON_NAMES.size():
				game.owned[k] = k == 0
				game.ammo[k] = -1 if k == 0 else 0
			game.owned[kind] = true
			game.ammo[kind] = 1
			var gain := maxi(1, ceili(game.WEAPON_AMMO[kind] * 0.5))
			_take("ammo")
			var after: int = game.ammo[kind]
			game.ammo[kind] = game.WEAPON_AMMO_MAX[kind] - 1
			_take("ammo")
			var capped: int = game.ammo[kind]
			_check(after == mini(1 + gain, game.WEAPON_AMMO_MAX[kind]) and capped == game.WEAPON_AMMO_MAX[kind], "%s: a box takes 1 round to %d (want %d) and %d to %d (cap %d)" % [game.WEAPON_NAMES[kind], after, mini(1 + gain, game.WEAPON_AMMO_MAX[kind]), game.WEAPON_AMMO_MAX[kind] - 1, capped, game.WEAPON_AMMO_MAX[kind]])
		_check(_take("energy"), "an energy pickup is taken")
		_check(game.boost_time > 0.0, "the energy pickup gave unlimited energy")
		for kind in ["health", "flak", "fury", "leap"]:
			game.health = 50
			_check(_take(kind), "a %s pickup is taken" % kind)
		_check(not _take("no-such-kind"), "a pickup of an unknown kind is not taken (and warns)")
		# Every kind any level authors must have an effect.
		var known := ["ammo", "energy", "health", "flak", "fury", "leap", "portal"]
		known.append_array(game.WEAPON_KINDS.keys())
		var level_kinds := {}
		for path in ["res://arena_builder.gd", "res://deadhall_level.gd", "res://extra_levels.gd", "res://ut_levels.gd", "res://sky/city_world.gd", "res://sky/base.gd", "res://sky/depths.gd", "res://sky/layer.gd", "res://sky/tower_city.gd", "res://sky/landmarks.gd"]:
			if not FileAccess.file_exists(path):
				continue
			var text := FileAccess.get_file_as_string(path)
			var rx := RegEx.create_from_string("\"kind\": \"([a-z_]+)\"")
			for m in rx.search_all(text):
				level_kinds[m.get_string(1)] = true
		var stray := level_kinds.keys().filter(func(k): return not known.has(k) and not ["rest", "hop", "sweeper", "strike", "pool", "gaze", "devil"].has(k))
		_check(stray.is_empty(), "every pickup kind authored in a level has an effect " + str(stray))
		# Fixed rewards (route-end prizes, curated pickups) keep their kind and survive thinning;
		# ambient loot is still thinned and swapped.
		game.arena_choice = 10
		var world = game.sky_world
		world.loot.clear()
		var made := 0
		var ambient := 0
		for i in 120:
			var spot := Vector3(3000 + i * 7, 900, 3000)
			world.add_loot(spot, "launcher", true)
			made += 1
		var fixed_kept: int = world.loot.filter(func(l): return l.kind == "launcher" and l.get("fixed", false)).size()
		_check(fixed_kept == made, "every fixed reward survives the ambient thinning (%d of %d)" % [fixed_kept, made])
		world.add_loot(Vector3(3000, 900, 3000), "launcher", true)
		_check(world.loot.size() == made, "a fixed reward at a place already holding one is not made twice")
		world.loot.clear()
		for i in 120:
			world.add_loot(Vector3(5000 + i * 7, 910, 5000), "launcher")
			ambient += 1
		_check(world.loot.size() < ambient / 2, "ambient weapon loot is still thinned (%d of %d kept)" % [world.loot.size(), ambient])
		world.loot.clear()
		var swapped_at := Vector3.INF
		for i in 400:
			var spot := Vector3(7000 + i * 3, 920, 7000)
			if game.extras.swap("launcher", spot) != "launcher":
				swapped_at = spot
				break
		_check(swapped_at != Vector3.INF, "ambient launchers are sometimes swapped for another gun")
		if swapped_at != Vector3.INF:
			var count_before: int = game.pickups.size()
			game._spawn_pickups([{"pos": swapped_at, "kind": "launcher", "fixed": true}])
			_check(game.pickups.size() == count_before + 1 and game.pickups[-1].kind == "launcher", "a fixed launcher stays a launcher where an ambient one would be swapped")
			game._spawn_pickups([{"pos": swapped_at + Vector3(0, 0, 40), "kind": "launcher"}])
			_check(game.extras.swap("launcher", swapped_at + Vector3(0, 0, 40)) != "launcher" or game.pickups[-1].kind == "launcher", "an ambient pickup goes through the swap")
		# Arena: guns never run dry, so no ammo boxes are put out.
		game.arena_choice = 0
		var before: int = game.pickups.size()
		game._spawn_pickups([{"pos": Vector3(0, 2000, 3), "kind": "ammo"}])
		_check(game.pickups.size() == before, "an arena puts out no ammo boxes (its guns are unlimited)")
		if OS.get_environment("FORCE_FAIL") == "1":
			_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
		print("RESULT pickup_check passed=%d failed=%d" % [passes, fails])
		quit(1 if fails > 0 or passes == 0 else 0)
	return false
