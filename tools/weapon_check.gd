extends SceneTree
# Fires every gun once at a bot (one trigger pull: one laser bite, one nail) in a real arena and reports the damage done,
# then lists which guns every arena's pickups turned into:
#   godot --headless --path . --script res://tools/weapon_check.gd

const GUNS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]
const ARENAS := MapCatalog.ARENA_COUNT  # ids; loops use MapCatalog.arenas()

var game: Node
var frame := 0
var step := 0
var gun_index := 0
var fired_at := 0
var target
var report: Array = []
var spot := Vector3.ZERO
var mine_at := Vector3.INF
var kills_before := 0

var passed := 0
var failed := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish(tool: String) -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT %s passed=%d failed=%d" % [tool, passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.arena_choice = 0

func _process(_delta: float) -> bool:
	# Wait out the shader warm-up and the title screen, or the match it starts is thrown away.
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame == 2:
		game.arena_choice = 0   # not whatever mode was played last (the settings file remembers it)
		game.mp.bot_count = 1
		game.mp.skill = 0
		game._build_arena()
		game.mp.refresh()   # the bots are made here, not when the count is set
	elif frame == 4:
		game._start_match()
	elif frame >= 60 and target == null:
		if game.mp.bots.is_empty():
			return false
		game.game_state = "playing"
		target = game.mp.bots.values()[0]
		_next_gun()
	elif target != null and gun_index < GUNS.size():
		_hold_target()
		# The bot is put in place first and the shot taken a few frames later, once the
		# physics world has it where it now stands.
		if frame == fired_at:
			kills_before = int(game.mp.scores.get(game.mp.me(), 0))
			target.bot.set_meta("health", 100)
			game._fire_selected()
		if frame - fired_at > 150:
			var left: int = int(target.bot.get_meta("health", 100))
			var killed: bool = int(game.mp.scores.get(game.mp.me(), 0)) > kills_before
			_check("%s damages the bot" % game.WEAPON_NAMES[GUNS[gun_index]], killed or left < 100)
			report.append("%s: %s, player health %d, player speed after %.1f" % [game.WEAPON_NAMES[GUNS[gun_index]], "KILLED the bot (100+ damage)" if killed else "bot health 100 -> %d (%d damage)" % [left, 100 - left], game.health, game.player.velocity.length()])
			game.health = 100
			gun_index += 1
			if gun_index < GUNS.size():
				_next_gun()
	elif gun_index >= GUNS.size():
		_pickups()
		for line in report:
			print("INFO ", line)
		_finish("weapon_check")
		return true
	if frame > 20000:
		_check("finished within 20000 frames (stuck at gun %d)" % gun_index, false)
		_finish("weapon_check")
		return true
	return false

func _next_gun() -> void:
	var kind: int = GUNS[gun_index]
	game.owned[kind] = true
	game.ammo[kind] = -1
	game.selected_weapon = kind
	game.target_weapon = kind
	game.switch_state = game.SwitchState.NONE
	game.extras.waits.fill(0.0)
	game.player.velocity = Vector3.ZERO
	target.bot.set_meta("health", 100)
	var camera: Camera3D = game.camera
	var forward := -camera.global_transform.basis.z
	forward = Vector3(forward.x, 0, forward.z).normalized()
	camera.global_transform = camera.global_transform.looking_at(camera.global_position + forward, Vector3.UP)
	var reach: float = {2: 4.0, 10: 8.0, 11: 8.0, 12: 10.0, 13: 5.0}.get(kind, 8.0)
	spot = camera.global_position + forward * reach - Vector3.UP * 0.8
	mine_at = Vector3.INF
	_hold_target()
	fired_at = frame + 8

# The bot stands still where it is put; for the mines, it walks onto the first one once it is down.
func _hold_target() -> void:
	if GUNS[gun_index] == 11 and frame - fired_at > 60:
		for b in game.extras.bolts:
			if b.kind == "sticky" and b.stuck:
				mine_at = b.node.global_position
		if mine_at != Vector3.INF:
			spot = mine_at - Vector3.UP * 0.8
	target.bot.global_position = spot
	target.bot.velocity = Vector3.ZERO

func _pickups() -> void:
	for arena in MapCatalog.arenas():
		game.arena_choice = arena
		game._build_arena()
		game._place_pickups()
		var kinds: Array = game.pickups.map(func(p): return p.kind).filter(func(k): return game.WEAPON_KINDS.has(k))
		var fresh := kinds.filter(func(k): return k in ["saw", "sticky", "glaive", "thump"])
		_check("arena %d puts out guns" % arena, kinds.size() > 0)
		report.append("arena %d: %d guns, new ones: %s" % [arena, kinds.size(), ", ".join(fresh)])
