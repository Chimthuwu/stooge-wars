extends RefCounted
# Times the stages of an arena build, so "which map is slow, and slow where" has numbers
# instead of a guess. Off unless BUILD_TIME is set in the environment; a build then prints
# a stage table next to its wall total. Every mark is one clock read, so leaving the calls
# in costs nothing anyone can measure.
#
#   BUILD_TIME=1 godot --headless --path . --script res://tools/build_time.gd
#
# Stages nest: a parent's number includes its children's (the table notes which do).

static var on := false
static var asked := false
static var marks := {}         # stage name -> microseconds, accumulated
static var order: Array = []   # first-seen order, so the table reads top-down
static var stack: Array = []   # [[name, tick], ...] for the open stages

static func _live() -> bool:
	if not asked:
		asked = true
		on = OS.get_environment("BUILD_TIME") != ""
	return on

static func begin(stage: String) -> void:
	if _live():
		stack.append([stage, Time.get_ticks_usec()])

static func end() -> void:
	if not _live() or stack.is_empty():
		return
	var top: Array = stack.pop_back()
	var stage: String = top[0]
	var took: int = Time.get_ticks_usec() - int(top[1])
	if not marks.has(stage):
		marks[stage] = 0
		order.append(stage)
	marks[stage] += took

# Once per build: the caller's own wall time, then the stage table, then a clean slate.
static func report(label: String, wall_usec: int) -> void:
	if not _live():
		return
	print("BUILD TIME %s: %d ms" % [label, wall_usec / 1000])
	for stage in order:
		print("    %6d ms  %s" % [int(marks[stage]) / 1000, stage])
	marks.clear()
	order.clear()
	stack.clear()
