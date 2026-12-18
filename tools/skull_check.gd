extends SceneTree
# The skull, the announcer and the hellhogs, in a real arena, headless:
#   godot --headless --path . --script res://tools/skull_check.gd
#
# Headshot detection, the headshot-kill streak granting THE SKULL, the skull's
# buff and its fall, the announcer's calls, and the hellhogs a five-kill
# streak sends at everyone but the streaker.

var game: Node
var frame := 0
var step := 0
var bot_id := 0
var passed := 0
var failed := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT skull_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.arena_choice = 0

func _kill(victim: int, by: int, head: bool) -> void:
	game.mp.died(victim, by, head)

func _process(_delta: float) -> bool:
	# Wait out the shader warm-up and the title screen.
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame == 2:
		game.arena_choice = 0
		game.mp.bot_count = 1
		game.mp.skill = 0
		game._build_arena()
		game.mp.refresh()
	elif frame == 4:
		game._start_match()
	elif frame == 60:
		if game.mp.bots.is_empty():
			return false
		game.game_state = "playing"
		bot_id = game.mp.bots.keys()[0]
		var bot = game.mp.bots[bot_id].bot
		# A shot at the neck and above is a headshot; the belt is not.
		_check("head zone above the shoulders", game._is_headshot(bot, bot.global_position + Vector3(0, 1.6, 0)))
		_check("the belt is not a headshot", not game._is_headshot(bot, bot.global_position + Vector3(0, 0.4, 0)))
		_kill(bot_id, game.mp.me(), true)
		_check("the first kill is FIRST BLOOD", game.hud_ui.announce_text == "FIRST BLOOD")
	elif frame == 64:
		_kill(bot_id, game.mp.me(), true)
		_check("a headshot kill is SKULLFUCKED", game.hud_ui.announce_text == "SKULLFUCKED")
		_check("two headshot kills in a row counted", int(game.mp.headstreaks.get(game.mp.me(), 0)) == 2)
	elif frame == 68:
		_kill(bot_id, game.mp.me(), true)
		_check("three in a row grants THE SKULL", game.mp.skull_holder == game.mp.me())
		_check("the skull flies over its holder", game.skull.holder == game.mp.me())
	elif frame == 72:
		_kill(bot_id, game.mp.me(), false)
		_check("a plain kill keeps the skull", game.mp.skull_holder == game.mp.me())
		_check("a plain kill breaks the headshot run", int(game.mp.headstreaks.get(game.mp.me(), 0)) == 0)
		# The holder's headshots bite half again as hard.
		var bot = game.mp.bots[bot_id].bot
		bot.set_meta("health", 100)
		game.mp.hurt(game.mp.me(), bot, 10, bot.global_position, false, false, true)
		_check("the skull sharpens headshots (10 -> 15)", int(bot.get_meta("health", 100)) == 85)
	elif frame == 78:
		# Four more frags: the fifth sends the hellhogs.
		for i in 4:
			_kill(bot_id, game.mp.me(), true)
		_check("a five-kill streak unleashes the hellhogs", game.hellhogs.active())
		_check("the hogs know their master", game.hellhogs.streaker == game.mp.me())
	elif frame == 84:
		# A few frames on, the hogs have picked their first victims: never their master.
		_check("the hogs hunt everyone else", game.hellhogs.hogs.size() == 2 and game.hellhogs.hogs[0].target != null and game.hellhogs.hogs[0].target != game.player)
	elif frame == 86:
		# A hog is shot at.
		var hog: CharacterBody3D = game.hellhogs.hogs[0].body
		var health: int = game.hellhogs.hogs[0].health
		game.mp.hurt(game.mp.me(), hog, 50, hog.global_position + Vector3.UP, false, false)
		_check("a hog takes a bullet", int(game.hellhogs.hogs[0].health) == health - 50 if game.hellhogs.hogs.size() > 0 else health - 50 <= 0)
	elif frame == 90:
		# The streaker falls: the skull drops where they lie and the hogs collapse.
		var at: Vector3 = game.player.global_position
		_kill(game.mp.me(), bot_id, false)
		_check("the skull falls with its holder", game.mp.skull_holder == 0 and game.skull.drop_at != Vector3.INF)
		_check("the skull drops where the holder fell", game.skull.drop_at.distance_to(at) < 3.0)
		_check("the streak falls, the hogs drop dead", not game.hellhogs.active())
	elif frame == 100:
		# Walking over the fallen skull claims it, once the drop pause has passed.
		game.player.global_position = game.skull.drop_at
		game.player.velocity = Vector3.ZERO
		game.skull.drop_cooldown = 0.0
	elif frame == 106:
		_check("the fallen skull is claimed on foot", game.mp.skull_holder == game.mp.me())
		_finish()
		return true
	return false
