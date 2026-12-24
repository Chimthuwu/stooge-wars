extends SceneTree
# The five new guns: pump shotgun (16), flamethrower (17), lightning gun (18), shrinker (19) and
# freezer (20). Every table carries them; each one fires at a real bot; the pump's fan hits and
# spends a shell; the lightning chains to a second bot; the shrinker shrinks (and body and capsule,
# with 1.5x damage taken while small) and restores; the freezer slows and restores.
#   godot --headless --path . --script res://tools/five_guns_check.gd

const NEW_KINDS := [16, 17, 18, 19, 20]
const NEW_NAMES := ["PUMP SHOTGUN", "FLAMETHROWER", "LIGHTNING GUN", "SHRINKER", "FREEZER"]

var game: Node
var frame := 0
var started := false
var passed := 0
var failed := 0
var steps: Array = []
var step_i := 0
var settle := 0
var bot_a
var bot_b

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT five_guns_check passed=%d failed=%d" % [passed, failed])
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
	elif frame >= 60 and not started:
		if game.mp.bots.size() < 2:
			return false
		started = true
		game.game_state = "playing"
		var ids: Array = game.mp.bots.keys()
		ids.sort()
		bot_a = game.mp.bots[ids[0]]
		bot_b = game.mp.bots[ids[1]]
		_queue_all()
		return false
	elif started:
		if settle > 0:
			settle -= 1
			return false
		if step_i < steps.size():
			steps[step_i].call()
			step_i += 1
			settle = 3   # physics catches up with any body that was moved
			return false
		_finish()
		return true
	if frame > 20000:
		_check("finished within 20000 frames", false)
		_finish()
		return true
	return false

func _queue_all() -> void:
	steps.append(_roster)
	steps.append(_rarity)
	steps.append(_every_gun_fires)
	steps.append(_pump_setup)
	steps.append(_pump_fire)
	steps.append(_flame_setup)
	steps.append(_flame_fire)
	steps.append(_lightning_setup)
	steps.append(_lightning_fire)
	steps.append(_shrink_setup)
	steps.append(_shrink_fire)
	steps.append(_shrink_restore)
	steps.append(_freeze_setup)
	steps.append(_freeze_fire)
	steps.append(_freeze_restore)

# Hand the player one of the guns, with ammo, and clear every wait.
func _own(kind: int, rounds: int = 10) -> void:
	game.owned[kind] = true
	game.ammo[kind] = rounds
	game.selected_weapon = kind
	game.target_weapon = kind
	game.switch_state = game.SwitchState.NONE
	game.extras.waits.fill(0.0)
	game.fire_wait = 0.0

# Stand a bot dist metres in front of the camera (side metres to the right), on the floor.
func _place(bot_obj, dist: float, side: float = 0.0) -> void:
	var cam: Camera3D = game.camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var feet := cam.global_position + Vector3.DOWN * 1.4
	bot_obj.bot.global_position = feet + fwd * dist + right * side
	bot_obj.bot.velocity = Vector3.ZERO
	bot_obj.bot.set_meta("health", 100)

func _health(bot_obj) -> int:
	return int(bot_obj.bot.get_meta("health", 100))

func _roster() -> void:
	_check("22 weapons in the table", game.WEAPON_NAMES.size() == 22)
	_check("extras has 16 slots of names", game.extras.NAMES.size() == 16)
	for i in NEW_KINDS.size():
		var kind: int = NEW_KINDS[i]
		var name: String = NEW_NAMES[i]
		_check("%s is weapon %d" % [name, kind], game.WEAPON_NAMES[kind] == name and game.extras.NAMES[kind - game.extras.FIRST] == name)
	var kinds := {"pump": 16, "flame": 17, "lightning": 18, "shrink": 19, "freeze": 20}
	var all_kinds := true
	for k in kinds:
		all_kinds = all_kinds and game.WEAPON_KINDS.get(k, -1) == kinds[k]
	_check("the five pickup kinds are in WEAPON_KINDS", all_kinds)
	_check("WEAPON_AMMO and WEAPON_AMMO_MAX cover all 22", game.WEAPON_AMMO.size() == 22 and game.WEAPON_AMMO_MAX.size() == 22)
	_check("ALT_HINTS covers all 22", game.ALT_HINTS.size() == 22)
	var ex = game.extras
	_check("extras arrays cover 16 slots", ex.AMMO.size() == 16 and ex.AMMO_MAX.size() == 16 and ex.WAIT.size() == 16 and ex.COLOURS.size() == 16 and ex.CUES.size() == 16 and ex.ALT_WAIT.size() == 16 and ex.ALT_COST.size() == 16)
	_check("pump, flame and lightning are common pickups", ex.POOL.has("pump") and ex.POOL.has("flame") and ex.POOL.has("lightning"))
	_check("shrinker and freezer are kept out of the common pool", not ex.POOL.has("shrink") and not ex.POOL.has("freeze"))
	var wire := []
	for slot in range(11, 16):
		wire.append(ex.REMOTE + slot)
	_check("the five new primary wire codes are 21 to 25", wire == [21, 22, 23, 24, 25])
	var free := true
	for c in wire:
		free = free and c > ex.REMOTE + 10 and c < ex.ALT_REMOTE
	_check("the new wire codes clear the existing ones", free)

func _rarity() -> void:
	var counts := {"pump": 0, "flame": 0, "lightning": 0, "shrink": 0, "freeze": 0}
	for x in 40:
		for z in 40:
			var got: String = game.extras.swap("launcher", Vector3(x * 1.7, 0.0, z * 1.3))
			if counts.has(got):
				counts[got] += 1
	print("INFO swapped pickups over 1600 places: ", counts)
	_check("the shrinker turns up at all", counts["shrink"] > 0)
	_check("the freezer turns up at all", counts["freeze"] > 0)
	_check("the shrinker is much rarer than a common gun", counts["shrink"] * 2 < counts["pump"])
	_check("the freezer is much rarer than a common gun", counts["freeze"] * 2 < counts["pump"])

func _every_gun_fires() -> void:
	for kind in NEW_KINDS:
		var slot: int = kind - game.extras.FIRST
		_own(kind, 10)
		game.extras.fire(kind)
		_check("%s fires" % game.WEAPON_NAMES[kind], game.extras.waits[slot] > 0.0)
		_check("%s spent a round" % game.WEAPON_NAMES[kind], game.ammo[kind] == 9)
		game.extras.waits.fill(0.0)
		game.extras.alt_fire(kind)
		_check("%s has no alternate fire" % game.WEAPON_NAMES[kind], game.extras.waits[slot] == 0.0 and game.ammo[kind] == 9)
		game.extras.waits.fill(0.0)

func _pump_setup() -> void:
	_own(16, 10)
	_place(bot_a, 4.0)
	_place(bot_b, 30.0, 6.0)

func _pump_fire() -> void:
	var before: int = game.get_child_count()
	game.extras.fire(16)
	_check("the pump shotgun throws eight pellets (lines drawn: %d)" % (game.get_child_count() - before), game.get_child_count() - before >= 8)
	_check("the pump's fan hits a fighter in front", _health(bot_a) < 100)
	_check("the pump has a pump wait", game.extras.waits[11] > 0.5)
	_check("the pump spent one shell", game.ammo[16] == 9)

func _flame_setup() -> void:
	_own(17, 10)
	_place(bot_a, 3.0)
	bot_a.bot.set_meta("health", 100)

func _flame_fire() -> void:
	game.extras.fire(17)
	_check("the flamethrower hurts a fighter in its cone", _health(bot_a) < 100)
	_check("the flamethrower waits only a moment", game.extras.waits[12] > 0.0 and game.extras.waits[12] <= 0.1)

func _lightning_setup() -> void:
	_own(18, 10)
	_place(bot_a, 4.0)
	_place(bot_b, 4.0, 3.0)

func _lightning_fire() -> void:
	game.extras.fire(18)
	_check("the lightning hits the first fighter in line (%d)" % _health(bot_a), _health(bot_a) == 80)
	_check("the lightning chains to a second fighter near the first (%d)" % _health(bot_b), _health(bot_b) == 86)
	_check("the lightning gun waits 0.2 s", game.extras.waits[13] > 0.1)

func _shrink_setup() -> void:
	_own(19, 10)
	_place(bot_a, 4.0)
	bot_a.bot.set_meta("health", 100)

func _shrink_fire() -> void:
	game.extras.fire(19)
	var scale: float = bot_a.bot_rig.scale.x
	_check("the shrinker shrinks the body (scale %.2f)" % scale, absf(scale - 0.4) < 0.01)
	_check("the shrink lasts about 8 s", float(game.shrinking.left.get(bot_a.id, 0.0)) > 7.0 and float(game.shrinking.left.get(bot_a.id, 0.0)) <= 8.0)
	var cap = bot_a.bot.get_child(0)
	_check("the collision shrinks with the body", cap is CollisionShape3D and absf((cap.shape as CapsuleShape3D).radius - 0.18) < 0.001 and absf((cap.shape as CapsuleShape3D).height - 0.72) < 0.001)
	bot_a.bot.set_meta("health", 100)
	bot_a.damage(10)
	_check("a shrunk fighter takes 1.5x damage (took %d)" % (100 - _health(bot_a)), _health(bot_a) == 85)
	bot_a.bot.set_meta("health", 100)
	game.shrinking.update(5.0)
	var level: Basis = game.camera.global_transform.basis
	game.camera.look_at(bot_a.bot.global_position + Vector3.UP * 0.35)   # it is a small target now
	game.extras.waits.fill(0.0)
	game.extras.fire(19)
	game.camera.global_transform.basis = level
	_check("a second shot refreshes the timer", float(game.shrinking.left.get(bot_a.id, 0.0)) > 7.0)

func _shrink_restore() -> void:
	game.shrinking.update(8.5)
	_check("the body is back to full size afterwards", absf(bot_a.bot_rig.scale.x - 1.0) < 0.001)
	_check("no shrink is left running", bot_a.shrink_left <= 0.0)

func _freeze_setup() -> void:
	_own(20, 10)
	_place(bot_a, 4.0)

func _freeze_fire() -> void:
	game.extras.fire(20)
	var factor: float = bot_a.speed_factor()
	_check("the freezer slows the fighter (factor %.2f)" % factor, absf(factor - 0.35) < 0.01)
	_check("the freeze lasts about 4 s", bot_a.freeze_left > 3.0 and bot_a.freeze_left <= 4.0)
	_check("the frost veil shows", bot_a.frost != null and bot_a.frost.visible)

func _freeze_restore() -> void:
	bot_a.effects_tick(4.5)
	_check("the speed comes back after the freeze", absf(bot_a.speed_factor() - 1.0) < 0.001)
	_check("the frost veil clears", not bot_a.frost.visible)
