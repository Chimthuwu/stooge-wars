extends SceneTree
# What the player sees of the world outside the crypt (sky/hell_expanse.gd), through the player's own
# camera at standing height, the HUD on. A diagnostic with no pass or fail; it needs a window.
#   godot --audio-driver Dummy --path . --script res://tools/expanse_shot.gd -- <output folder> [filter]
# The way out is opened by the campaign's own reveal; each view puts the player somewhere and turns them
# toward something. "cult" views stand three cultists in front of you; "monkey" starts the percussion
# monkey and waits for its third clap; "turned" changes the choir's layout first.
var game: Node
var w
var level
var folder := "user://expanseshots"
var only := ""
var shots: Array = []
var index := -1
var settle := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func P(x: float, y: float, z: float) -> Vector3:
	return level.at(x, y, z)

func _view(name: String, at: Vector3, look: Vector3, extra := "", wait := 50) -> void:
	shots.append({"name": name, "pos": at, "look": look, "extra": extra, "wait": wait})

func _plan() -> void:
	var hub: Vector3 = level.expanse.choir_center
	_view("x01_east_door_out", P(16, 0, 0), P(80, 4, 0))
	_view("x02_ossuary_gate_out", P(30, 0, -136), P(70, 6, -86))
	_view("x03_processional_mid", P(52, 0, -114), P(80, 14, -75))
	_view("x04_spire_climb", P(68, 0, -66), P(76, 8, -74))
	_view("x05_lookout_south", P(80, 19.5, -72), P(80, 0, 40))
	_view("x06_lookout_west", P(78, 19.5, -75), P(0, 0, 0))
	_view("x07_aqueduct", P(80, 0, -55), P(80, 3, 0))
	_view("x08_cloister_court", P(70, 0, -12), P(86, 1, 6))
	_view("x09_cloister_east", P(90, 0, 0), P(150, 9, 0))
	_view("x10_chain_bridge", P(108, 2.2, 0), P(150, 11, 0))
	_view("x11_choir_from_cloister", P(80, 0, 16), hub + Vector3(0, 3, 0))
	_view("x12_choir_hub", hub + Vector3(-4, 0, 6), hub + Vector3(10, 2, -24))
	_view("x13_choir_turned", hub + Vector3(-4, 0, 6), hub + Vector3(10, 2, -24), "turned")
	_view("x14_monkey", hub + Vector3(-6, 0, 8), hub, "monkey", 30)
	_view("x15_crypt_west_out", P(-16, 0, 0), P(-72, 6, 0))
	_view("x16_brood_tower", P(-60, 0, 2), P(-72, 8, 0))
	_view("x17_hung_line", P(-84, 0, 2), P(-150, -3, 0))
	_view("x18_crown_line", P(-84, 0, 2), P(-137, 10, 0), "hauled")
	_view("x19_south_causeway", P(0, 0, 30), P(0, 6, 72))
	_view("x20_gatehouse", P(0, 0, 66), P(0, 6, 84))
	_view("x21_domain_causeway", P(0, 0, 88), P(0, 8, 170))
	_view("x22_cultists", P(0, 0, 92), P(0, 1.5, 104), "cult", 90)
	_view("x23_domain_colossus", P(0, 0, 150), P(0, 30, 232))

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if w == null:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		level = w.level
		for e in w.campaign.encounters:
			e.done = true
		w.campaign.state = w.campaign.State.THRESHOLD
		w.campaign.reveal_hell()
		w.percussion.first_done = true
		w.percussion.state = w.percussion.State.COOLDOWN
		w.percussion.cool = 99999.0
		_plan()
		if only != "":
			shots = shots.filter(func(s): return (s.name as String).contains(only))
		settle = 480     # past the waking (sky/hell_world._wake)
		return false
	game.game_state = "playing"
	game.health = 100
	# A window that is not in front pauses the game: these pictures are of the world, not the menu.
	game.screen.visible = false
	if is_instance_valid(game.viewmodel_container):
		game.viewmodel_container.visible = true
	w.visions.next = 999.0
	if settle > 0:
		settle -= 1
		if settle == 0:
			_shoot()
		return false
	return false

func _place(shot: Dictionary) -> void:
	var p: CharacterBody3D = game.player
	p.global_position = (shot.pos as Vector3) + Vector3.UP * 0.2
	p.velocity = Vector3.ZERO
	var d: Vector3 = (shot.look as Vector3) - (shot.pos as Vector3 + Vector3.UP * 1.6)
	p.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -0.9, 0.9))
	w.peak = p.global_position.y
	w.level.reality.reset()
	w.visions.clear()
	match shot.extra:
		"turned":
			w.level.reality._apply_now(w.level.reality.sectors.choir, 1)
		"hauled":
			w.level.reality._apply_now(w.level.reality.sectors.brood, 1)
		"monkey":
			var spot: Vector3 = w.percussion.stage_for(w.level.reality.sectors.choir)
			w.percussion.start("choir", spot)
		"cult":
			for x in [-2.5, 0.0, 2.5]:
				w.critters.spawn("cultist", (shot.look as Vector3) + Vector3(x, 0.0, absf(x) * 0.6))

func _shoot() -> void:
	index += 1
	if index > 0:
		var last: Dictionary = shots[index - 1]
		root.get_texture().get_image().save_png(folder.path_join("%s.png" % last.name))
		print("shot ", last.name)
		if last.extra == "cult":
			for e in w.critters.alive.duplicate():
				w.critters._die(e, false)
		if last.extra == "monkey":
			w.percussion.kill()
			w.percussion.state = w.percussion.State.COOLDOWN
			w.percussion.cool = 99999.0
	if index >= shots.size():
		quit(0)
		return
	var shot: Dictionary = shots[index]
	_place(shot)
	settle = shot.wait if shot.extra != "monkey" else int(60 * 6.6)
