extends SceneTree
# Deck16 player systems, measured (strict: exits 1 on failure):
#   godot --headless --path . --script res://tools/deck16_lift_check.gd
# Phase 1: stand the player on a twin-lift platform at the bottom; the lift must carry them
# to the top without launching or dropping them. Phase 2: stand the player on the teleporter
# inlet pad; they must arrive at the outlet. Phase 3: stand the player in a slime volume;
# health must fall.

var game: Node
var frame := 0
var stage := 0
var start_y := 0.0
var max_y := -INF
var start_health := 100.0
var passed := 0
var failed := 0
var lift_base := Vector3.ZERO
var lift_top_y := 0.0
var tp_in := Vector3.ZERO
var tp_out := Vector3.ZERO
var grounded_top := false

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s%s" % ["PASS" if ok else "FAIL", name, (" (" + detail + ")") if not detail.is_empty() else ""])

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _build() -> void:
	game.arena_choice = MapCatalog.DECK16
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	game.screen.visible = false

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if stage == 0:
		if frame < 5:
			return false
		_build()
		var lifts: Dictionary = game.arena_info.get("nav_lifts", {})
		if lifts.is_empty():
			_check("DECK 16 publishes lift data", false)
			_finish()
			return true
		var mv: Dictionary = lifts.values()[0]
		lift_base = mv.base
		lift_top_y = float(mv.top_local_y)
		var start := lift_base + Vector3(0, lift_top_y + 0.3, 0)
		game.player.global_position = start
		game.player.velocity = Vector3.ZERO
		start_y = start.y
		max_y = -INF
		frame = 0
		stage = 1
		return false
	if stage == 1:
		# Stand still and ride. Only lift-off is prevented by the controller summoning a rider.
		game.health = 1000.0
		max_y = maxf(max_y, game.player.global_position.y)
		if game.player.is_on_floor() and game.player.global_position.y > lift_base.y + float(lifts_top()) - 1.0:
			grounded_top = true
		if frame >= int(12.0 * 60.0):
			# A StandOpenTimed mover only dwells at the top for a few seconds, then cycles back
			# down with the rider still aboard — so transport is judged by the peak reached
			# while grounded up there, not the final height after 12 s.
			var gain: float = max_y - start_y
			_check("the lift carries the player up (peak gain %.1f m)" % gain, gain >= 8.0)
			_check("the player is not launched by the lift (peak %.1f m over start)" % gain, gain <= 14.5)
			_check("the player is grounded at the lift top during the ride", grounded_top)
			# Phase 2: teleporter. Place the player at the inlet pad.
			var teleports: Array = game.arena_info.get("teleports", [])
			if teleports.is_empty():
				_check("DECK 16 publishes teleporters", false)
				_finish()
				return true
			tp_in = teleports[0].pos
			tp_out = teleports[0].target
			game.player.global_position = tp_in + Vector3(0, 0.4, 0)
			game.player.velocity = Vector3.ZERO
			frame = 0
			stage = 2
		return false
	if stage == 2:
		# _check_teleports runs in game physics; arriving means landing near the outlet.
		if game.player.global_position.distance_to(tp_out) < 3.0:
			game.player.velocity = Vector3.ZERO
			_check("the teleporter carries the player to its outlet", true)
			# Phase 3: slime. Stand in the first hazard box.
			var boxes: Array = game.arena_info.get("hazard_boxes", [])
			if boxes.is_empty():
				_check("DECK 16 publishes slime hazard boxes", false)
				_finish()
				return true
			var b: Dictionary = boxes[0]
			var mid: Vector3 = (b.min + b.max) * 0.5
			game.player.global_position = mid
			game.player.velocity = Vector3.ZERO
			game.health = 100.0
			start_health = 100.0
			frame = 0
			stage = 3
			return false
		if frame >= int(6.0 * 60.0):
			_check("the teleporter carries the player to its outlet", false,
				"at %s inlet %s outlet %s" % [game.player.global_position.round(), tp_in.round(), tp_out.round()])
			_finish()
			return true
		return false
	if stage == 3:
		if game.health < start_health - 1.0:
			_check("slime damages the player standing in it (%.0f hp left)" % game.health, true)
			_finish()
			return true
		if frame >= int(8.0 * 60.0):
			_check("slime damages the player standing in it", false, "hp still %.0f" % game.health)
			_finish()
			return true
	return false

func lifts_top() -> float:
	var lifts: Dictionary = game.arena_info.get("nav_lifts", {})
	if lifts.is_empty():
		return 12.7
	var mv: Dictionary = lifts.values()[0]
	var top: Vector3 = mv.get("top", Vector3(0, 12.7, 0))
	return top.y

func _finish() -> void:
	print("RESULT deck16_lift_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
