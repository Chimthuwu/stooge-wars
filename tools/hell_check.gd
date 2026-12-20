extends SceneTree
# Crawling Out of Hell, first slice. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/hell_check.gd
# Proves: the mode builds and is a selectable map, the player starts on the Furnace Throne platform
# (platform -1000) and stands there under real physics, the descent is already open, the grapple is
# locked until the campaign unlocks it, and City to Moon and the arenas still have it.
# tools/hell_play.gd traverses the encounters, guardian, the Hollow March and the pad ascent with player input.

var game: Node
var frame := 0
var passed := 0
var failed := 0
var phase := 0
var phase_frame := 0
var spawn := Vector3.ZERO

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT hell_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _build(choice: int) -> void:
	game.arena_choice = choice
	game.mp.bot_count = 0
	game._build_arena()
	game.mp.refresh()
	game._start_match()
	game.game_state = "playing"

func _physics_process(_delta: float) -> bool:
	if game.warming or game.game_state != "title" and phase == 0 and frame == 0:
		return false
	frame += 1
	phase_frame += 1
	if phase_frame > 60 * 60:
		_check("phase %d finished in time" % phase, false)
		_finish()
		return true
	match phase:
		0:
			if phase_frame == 2:
				_check("the mode is a selectable map", game.LAST_ARENA == game.JOURNEY and game.SKY_WORLDS.size() == 2 and game.screen.map_info(game.JOURNEY).name == "JOURNEY")
				_build(game.JOURNEY)
				_check("it builds the Hell world", game.sky_world != null and game.sky_world.get_script().resource_path == "res://sky/hell_world.gd")
				spawn = game.arena_info.get("hell_start", Vector3.INF)
				var throne: float = game.sky_world.height_of(-1000)
				_check("the start is on the -1000 platform (%.1f, platform at %.1f)" % [spawn.y, throne], absf(spawn.y - throne) < 8.0)
				_check("the descent is already open", game.sky_world.depths.opened)
				_check("the grapple is locked at the start", not game.grapple_unlocked)
				_check("starting the match puts the player there (no teleport) (%.1f m off)" % game.player.global_position.distance_to(spawn), game.player.global_position.distance_to(spawn) < 16.0)
				game.player.velocity = Vector3.ZERO
				phase = 1
				phase_frame = 0
		1:
			game.game_state = "playing"
			# Stand on it: real physics settle the player on the platform and keep them there.
			if phase_frame == 240:
				var p: Vector3 = game.player.global_position
				_check("the player stands on the throne platform (y %.2f, platform top %.2f)" % [p.y, spawn.y - 1.2], game.player.is_on_floor() and absf(p.y - (spawn.y - 1.2)) < 0.3 and Vector2(p.x - spawn.x, p.z - spawn.z).length() < 21.0)
				var w = game.sky_world
				_check("Undercrypt profile, hidden horizon and quiet rain", w.campaign.state == w.campaign.State.UNDERCRYPT and not w.horizon.visible and w.weather.profile == w.weather.Profile.UNDERCRYPT and not w.weather.rain.emitting)
				_check("giants stay out of the upper landing visibility update",w.critters.giants.is_empty() and not w.critters.is_physics_processing())
				var director = w.psychosis
				var initial: float = game.settings.hell_distortion
				game.settings.hell_distortion = 0
				director.scare("watcher")
				director.tick(0.25)
				_check("authored watcher has no physics and distortion can be suppressed",director.apparition != null and director.apparition.find_children("*","CollisionObject3D",true,false).is_empty() and director.apparition.find_children("*","CollisionShape3D",true,false).is_empty() and not director.overlay.visible)
				director.tick(2.0)
				director.scare("watcher")
				_check("completed scare cleans up and cannot repeat",director.apparition == null and director.seen.size()==1)
				game.settings.hell_distortion = initial
				var storm = w.weather
				var flashes: float = game.settings.hell_flashes
				game.settings.hell_flashes = 0
				var energy: float = game.arena_key_light.light_energy
				storm.flash = 1.25
				storm._apply_light()
				_check("flash disabled preserves the key light",is_equal_approx(energy,game.arena_key_light.light_energy))
				storm.flash = 0
				game.settings.hell_flashes = flashes
				var skins: Array = w.level.gore_spiral + w.level.gore_stages
				_check("one visual mesh on all forty steps, summit and twenty stages",w.level.gore_spiral.size()==41 and w.level.gore_stages.size()==20 and skins.all(func(n): return n.mesh.get_surface_count()==1 and n.get_child_count()==0))
				var sample: Dictionary = w.level.stages[7]
				var rebuilt := preload("res://sky/hell_gore.gd").landing(sample.index,sample.size.x*0.5,3.0,true)
				var vertices: PackedVector3Array = rebuilt.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				_check("stage gore rebuilds with identical vertices and extends below the slab",vertices == w.level.gore_stages[7].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] and rebuilt.mesh.get_aabb().position.y < -3.0)
				rebuilt.free()
				_check("twenty authored pads retain radius and launch velocity", w.level.stages.all(func(entry): return entry.recovery_pads.size() in [2,3]) and w.level.pads.size()==20 and w.level.pads.all(func(pad): return pad.radius == 2.6 and is_equal_approx(pad.impulse,sqrt(60.0*188))))
				# The passage is still walled on its east side, even though its south mouth now opens on the deck.
				var walled := true
				for side in [1.0]:   # the west wall is open to the nook here
					var along: Vector3 = w.level.start + Vector3(0, 1.7, -56)
					var ray := PhysicsRayQueryParameters3D.create(along, along + Vector3(side * 12.0, 0, 0))
					ray.exclude = [game.player.get_rid()]
					walled = walled and not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
				_check("the north passage is walled on its east side at (0, 1.7, -56)", walled)
				for origin in [Vector3(0,1.7,0),Vector3(0,2,-135),Vector3(-17,7,-145)]:
					var enclosed := true
					for elevation in [-0.12,0.0,0.28,1.35]:
						for i in 48:
							var direction := Vector3(cos(i*TAU/48),tan(elevation),sin(i*TAU/48)).normalized()
							var eye: Vector3 = w.level.start + origin
							var ray := PhysicsRayQueryParameters3D.create(eye, eye + direction * 180)
							ray.exclude = [game.player.get_rid()]
							if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
								enclosed = false
					if origin == Vector3(0, 1.7, 0):
						_check("the throne deck is open: sightlines leave it at " + str(origin), not enclosed)
					else:
						_check("enclosing architecture intercepts sightlines at " + str(origin), enclosed)
				# The hook does nothing until it is earned.
				game.grapple_cooldown_left = 0.0
				game._toggle_grapple()
				_check("firing the hook before platform 0 attaches nothing", not game.grapple_attached)
				var campaign = game.sky_world.campaign
				_check("nothing public unlocks the hook (it is earned by landing on platform 0: tools/hell_play.gd)", not campaign.has_method("unlock_grapple") and not game.grapple_unlocked and campaign.stage == "pit")
				# Into the fire: sent back to the start, not up to the city.
				game.player.global_position = Vector3(spawn.x + 60.0, -3040.0, spawn.z)
				game.player.velocity = Vector3.ZERO
				phase = 3
				phase_frame = 0
		3:
			if phase_frame == 30:
				var q: Vector3 = game.player.global_position
				_check("falling into the fire sends you back to the start (%.0f m away)" % q.distance_to(spawn), q.distance_to(spawn) < 16.0)
				phase = 2
				phase_frame = 0
		2:
			if phase_frame == 2:
				_build(game.CITY)
				_check("City to Moon still has the grapple", game.grapple_unlocked and game.sky_world.get_script().resource_path == "res://sky/city_world.gd")
				_build(0)
				_check("an arena still has the grapple", game.grapple_unlocked and game.sky_world == null)
				_finish()
				return true
	return false
