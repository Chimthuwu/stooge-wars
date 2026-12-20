extends SceneTree
# Times constructing every arena, stage by stage, and then what it costs the menu to step
# from one map to the next (which is the arena-selector freeze this exists to measure).
#
#   godot --headless --path . --script res://tools/build_time.gd
#
# The build stage table comes from build_clock.gd; the tool forces it on, no env needed.
# Prints one BUILD TIME block per map, then one BROWSE line per menu step.

const BuildClock := preload("res://build_clock.gd")

var game: Node
var step := 0
var maps: Array = []

func _initialize() -> void:
	BuildClock.on = true
	BuildClock.asked = true
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if step == 0:
		maps = MapCatalog.arenas()
		game.game_state = "title"
		game.mp.bot_count = 0
		step += 1
		return false
	if step <= maps.size():
		# What one step of the old arena selector cost: the whole build, on the spot.
		game.arena_choice = maps[step - 1]
		game._build_arena()
		step += 1
		return false
	var browse := step - 1 - maps.size()
	if browse < maps.size():
		# The same step through _choose_arena, the way the menu's next/prev button does it.
		var index: int = maps[browse]
		var next: int = maps[(browse + 1) % maps.size()]
		var before: int = game.arena_builds
		var started := Time.get_ticks_usec()
		game._choose_arena(next)
		print("BROWSE %s -> %s: %d us, built=%s" % [
			MapCatalog.name_of(index), MapCatalog.name_of(next),
			Time.get_ticks_usec() - started, str(game.arena_builds != before)])
		step += 1
		return false
	print("build_time: done")
	quit(0)
	return true
