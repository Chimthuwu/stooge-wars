extends SceneTree
# Crawling Out of Hell, first slice. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/hell_check.gd
# Proves: the mode builds and is a selectable map, the player starts on the Furnace Throne platform
# (platform -1000) and stands there under real physics, the descent is already open, the grapple is
# locked until the campaign unlocks it, and City to Moon and the arenas still have it.
# Not yet covered (not yet built): chambers, enemies, the guardian, rising platforms, platform 0.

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
				_check("the mode is a selectable map", game.LAST_ARENA == 11 and game.SKY_WORLDS.size() == 2 and game.Menu.MAPS[11].name == "CRAWLING OUT OF HELL")
				_build(11)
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
				_build(10)
				_check("City to Moon still has the grapple", game.grapple_unlocked and game.sky_world.get_script().resource_path == "res://sky/city_world.gd")
				_build(0)
				_check("an arena still has the grapple", game.grapple_unlocked and game.sky_world == null)
				_finish()
				return true
	return false
