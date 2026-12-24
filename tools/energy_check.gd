extends SceneTree
# The pulse rifle, the Hellion beam cannon and shrink-and-crush. Strict.
#   godot --headless --path . --script res://tools/energy_check.gd
# Headless: says nothing about how any of it looks or sounds.

var game: Node
var frame := 0
var passed := 0
var failed := 0
var a
var b
var step := 0
var wait := 0
var kills_before := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT energy_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.arena_choice = 0

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame == 2:
		game.arena_choice = 0
		game.mp.bot_count = 2
		game.mp.skill = 0
		game._build_arena()
		game.mp.refresh()
	elif frame == 4:
		game._start_match()
	if frame > 20000:
		_check("finished within 20000 frames", false)
		_finish()
		return true
	return false

func _physics_process(_delta: float) -> bool:
	if frame < 60 or game.mp.bots.size() < 2:
		return false
	game.game_state = "playing"
	if a == null:
		a = game.mp.bots.values()[0]
		b = game.mp.bots.values()[1]
	# The test places everyone and calls the weapons itself: bots do not think meanwhile.
	for bot in [a, b]:
		bot.bot_fire_wait = 99.0
	if wait > 0:
		wait -= 1
		return false
	match step:
		0: _stage()
		1: _beam()
		2: _heat()
		3: _pulse()
		4: _shrink()
		5: _walls()
		6: _crush()
		7: _after_crush()
		8: _expiry()
		9: _fire()
		10: _fire_spread()
		11: _fire_wall()
		_:
			_finish()
			return true
	step += 1
	return false

# You at the middle of an empty stretch of floor looking at bot A, eight metres off; bot B far away.
func _stage() -> void:
	var at := Vector3(0, 40, 0)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(60, 1, 60)
	shape.shape = slab
	floor_body.add_child(shape)
	root.add_child(floor_body)
	floor_body.global_position = at + Vector3.DOWN * 0.5
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.rotation = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	_put(a, at + Vector3(0, 0, -8))
	_put(b, at + Vector3(20, 0, 20))
	wait = 20

func _put(who, at: Vector3) -> void:
	who.bot.global_position = at
	who.bot.velocity = Vector3.ZERO
	who.bot.set_meta("health", 100)

func _aim() -> void:
	var target: Vector3 = a.bot.global_position + Vector3.UP * 1.0
	game.camera.look_at(target, Vector3.UP)

func _hp(who) -> int:
	return int(who.bot.get_meta("health"))

func _own(kind: int) -> void:
	game.owned[kind] = true
	game.ammo[kind] = -1
	game.selected_weapon = kind
	game.target_weapon = kind
	game.switch_state = game.SwitchState.NONE

# Holds the beam for `seconds` in steps of `delta` and returns the bites it took.
func _hold(seconds: float, delta: float) -> int:
	game.arms.reset()
	var before: int = game.arms.hits
	for i in roundi(seconds / delta):
		_aim()
		a.bot.set_meta("health", 100)
		game.arms.tick_beam(delta, true)
	return game.arms.hits - before

func _beam() -> void:
	_own(21)
	_aim()
	var slow := _hold(2.0, 1.0 / 30.0)
	var fast := _hold(2.0, 1.0 / 240.0)
	_check("two seconds of beam bites the same at 30 and 240 frames a second (%d, %d)" % [slow, fast], slow == fast and slow == 21)
	game.arms.reset()
	a.bot.set_meta("health", 100)
	_aim()
	game.arms.tick_beam(1.0 / 60.0, true)
	_check("one bite takes the beam's damage (%d)" % (100 - _hp(a)), 100 - _hp(a) == game.arms.BEAM_DAMAGE)
	_check("the beam is drawn and humming while held", game.arms.firing and game.arms._beam.visible and game.arms._hum.playing)
	game.arms.tick_beam(1.0 / 60.0, false)
	_check("letting go takes the beam and its sound away", not game.arms.firing and not game.arms._beam.visible and not game.arms._hum.playing)
	# Switching away stops it too.
	game.arms.forced = true
	game.arms.update(1.0 / 60.0)
	_check("holding the trigger fires through the normal update", game.arms.firing)
	game.selected_weapon = 0
	game.arms.update(1.0 / 60.0)
	_check("switching weapons stops it", not game.arms.firing and not game.arms._hum.playing)
	game.arms.forced = false

func _heat() -> void:
	_own(21)
	var bites := _hold(4.4, 1.0 / 60.0)
	_check("a held beam overheats after about 3.6 s (%d bites)" % bites, game.arms.overheated and bites >= 34 and bites <= 37)
	game.arms.tick_beam(1.0 / 60.0, true)
	_check("an overheated cannon does not fire", not game.arms.firing)
	for i in 180:
		game.arms.tick_beam(1.0 / 60.0, false)
	_check("it cools and fires again", not game.arms.overheated)
	game.arms.reset()
	_own(21)
	game.arms.overload()
	var before: int = game.arms.hits
	for i in 90:
		_aim()
		a.bot.set_meta("health", 100)
		game.arms.tick_beam(1.0 / 60.0, game.arms.overload_left > 0.0)
	_check("an overload is a short burst and then an overheat (%d bites)" % (game.arms.hits - before), game.arms.overheated and game.arms.hits - before >= 8 and game.arms.hits - before <= 10)
	game.arms.reset()

func _pulse() -> void:
	_own(4)
	a.bot.set_meta("health", 100)
	_aim()
	game.arms._wait = 0.0
	game.arms.fire_pulse()
	_check("a trigger pull sends one pulse", game.arms.pulses.size() == 1)
	_check("it has not arrived on the frame it leaves", _hp(a) == 100)
	for i in 30:
		game.arms._step_pulses(1.0 / 60.0)
	_check("the pulse flies there and hurts (%d)" % (100 - _hp(a)), 100 - _hp(a) == game.arms.PULSE_DAMAGE)
	_check("and is gone", game.arms.pulses.is_empty())

func _shrink() -> void:
	_own(19)
	a.bot.set_meta("health", 100)
	_aim()
	game.extras.waits.fill(0.0)
	game.extras.fire(19)
	var shape: CapsuleShape3D = a.bot.get_child(0).shape
	_check("the shrink ray shrinks what it hits", game.shrinking.is_small(a.id) and absf(a.bot_rig.scale.x - 0.4) < 0.01 and absf(shape.height - 0.72) < 0.01)
	game.shrinking.apply(game.mp.me(), 8.0)
	var mine: CapsuleShape3D = game.player_shape.shape
	_check("you can be shrunk too", absf(mine.height - 0.72) < 0.01)
	game.shrinking.clear(game.mp.me())
	_check("and you grow back", absf(mine.height - 1.8) < 0.01 and absf(mine.radius - 0.38) < 0.001)

func _walls() -> void:
	var under: Vector3 = a.bot.global_position
	var over := CharacterBody3D.new()
	root.add_child(over)
	over.global_position = under + Vector3(0.4, 0, 0)
	_check("a foot beside them treads", game.shrinking.treads(over, a.bot))
	over.global_position = under + Vector3(0.4, 2.4, 0)
	_check("a floor above does not", not game.shrinking.treads(over, a.bot))
	over.global_position = under + Vector3(1.4, 0, 0)
	_check("a metre and more away does not", not game.shrinking.treads(over, a.bot))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, 3, 3)
	shape.shape = box
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = under + Vector3(0.35, 1.0, 0)
	over.global_position = under + Vector3(0.7, 0, 0)
	wait = 0
	# The wall is in the space from the next physics step.
	set_meta("over", over)
	set_meta("wall", wall)

func _crush() -> void:
	var over: CharacterBody3D = get_meta("over")
	_check("nothing is crushed through a wall", not game.shrinking.treads(over, a.bot))
	get_meta("wall").free()
	over.free()
	kills_before = int(game.mp.scores.get(game.mp.me(), 0))
	game.shrinking.apply(a.id, 8.0)
	a.bot.set_meta("health", 100)
	# Walking through the spot they are standing on.
	game.player.global_position = a.bot.global_position + Vector3(0, 0, 0.5)
	game.player.velocity = Vector3(0, 0, -4)
	set_meta("crushes", game.shrinking.crushes)
	game.shrinking.update(1.0 / 60.0)
	game.shrinking.update(1.0 / 60.0)

func _after_crush() -> void:
	_check("walking over them crushes them once (%d)" % (game.shrinking.crushes - int(get_meta("crushes"))), game.shrinking.crushes - int(get_meta("crushes")) == 1)
	_check("the kill is yours", int(game.mp.scores.get(game.mp.me(), 0)) == kills_before + 1)
	_check("death puts them back to size", not game.shrinking.is_small(a.id) and absf(a.bot_rig.scale.x - 1.0) < 0.01)

func _expiry() -> void:
	game.player.global_position = Vector3(0, 40, 0)
	_put(a, Vector3(0, 40, -8))
	game.shrinking.apply(a.id, 1.0)
	game.shrinking.apply(a.id, 3.0)
	game.shrinking.update(2.0)
	_check("a second hit refreshes it", game.shrinking.is_small(a.id))
	game.shrinking.update(1.5)
	_check("it wears off", not game.shrinking.is_small(a.id) and absf((a.bot.get_child(0).shape as CapsuleShape3D).height - 1.8) < 0.01)
	_check("standing still beside someone small is not a stomp", _still())

func _still() -> bool:
	game.shrinking.apply(a.id, 5.0)
	game.player.global_position = a.bot.global_position + Vector3(0.4, 0, 0)
	game.player.velocity = Vector3.ZERO
	var before: int = game.shrinking.crushes
	game.shrinking.update(1.0 / 60.0)
	game.shrinking.clear(a.id)
	return game.shrinking.crushes == before

# Burning: it bites, it wears off, touching passes it on for no longer than the carrier has left.
func _fire() -> void:
	game.shrinking.reset()
	game.burning.reset()
	game.player.global_position = Vector3(0, 40, 6)
	game.player.velocity = Vector3.ZERO
	_put(a, Vector3(0, 40, -8))
	_put(b, Vector3(20, 40, 20))
	game.burning.ignite(a.bot, game.mp.me())
	_check("a flame sets a fighter alight", game.burning.is_burning(a.id))
	for i in 240:
		game.burning.update(1.0 / 60.0)
	_check("it takes about 35 health over its life (%d)" % (100 - _hp(a)), 100 - _hp(a) >= 30 and 100 - _hp(a) <= 35)
	_check("and then goes out", not game.burning.is_burning(a.id))
	_put(a, Vector3(0, 40, -8))
	_put(b, Vector3(0.8, 40, -8))
	wait = 3

func _fire_spread() -> void:
	_put(a, Vector3(0, 40, -8))
	_put(b, Vector3(1.0, 40, -8))
	game.burning.ignite(a.bot, game.mp.me())
	game.burning.update(1.0)
	game.burning.update(0.2)
	_check("touching passes it on", game.burning.is_burning(b.id))
	_check("for no longer than the carrier has left", game.burning.is_burning(b.id) and float(game.burning.fires[b.id].left) <= float(game.burning.fires[a.id].left) + 0.01)
	for i in 240:
		game.burning.update(1.0 / 60.0)
	_check("two of them touching still burn out", not game.burning.is_burning(a.id) and not game.burning.is_burning(b.id))
	var npc := StaticBody3D.new()
	npc.set_script(load("res://tools/energy_npc.gd"))
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	npc.add_child(shape)
	root.add_child(npc)
	npc.global_position = Vector3(0, 40, -8.8)
	set_meta("npc", npc)
	_put(a, Vector3(0, 40, -8))
	_put(b, Vector3(1.6, 40, -8))
	var wall := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, 3, 3)
	solid.shape = box
	wall.add_child(solid)
	root.add_child(wall)
	wall.global_position = Vector3(0.8, 41, -8)
	set_meta("wall", wall)
	wait = 3

func _fire_wall() -> void:
	game.burning.ignite(a.bot, game.mp.me())
	for i in 90:
		game.burning.update(1.0 / 60.0)
	var npc = get_meta("npc")
	_check("an NPC touching them catches and is hurt (%d)" % npc.hurt, game.burning.is_burning(npc) and npc.hurt > 0)
	_check("fire does not pass through a wall", not game.burning.is_burning(b.id))
	a.damage(1000)
	_check("dying puts it out", not game.burning.is_burning(a.id))
	game.burning.reset()
	get_meta("wall").free()
	npc.free()
