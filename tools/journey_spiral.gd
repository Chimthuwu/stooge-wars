extends "res://tools/hell_play.gd"
# The Hollow March, walked stone by stone with the real controller, from the first stone to the summit.
# While it is walked every stone is sampled on a clock: none may lose its collision, and none may move
# further than the breath it is allowed (0.4 m down, nothing sideways). That is the bug this test exists
# for: a stone that switches its collision off, or slides out from under the feet, puts the player inside
# its box and then through it.
var broken := ""
var sampled := 0

func _physics_process(_delta: float) -> bool:
	if game.warming or done:
		return false
	frame += 1
	if w == null:
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		level = w.level
		campaign = w.campaign
		campaign._guardian_falls()
		for e in campaign.encounters:
			e.done = true
		return false
	if frame < 500:
		return false
	if frame == 500:
		_check(level.ascent.size() == 41, "the march is forty stones and a summit (%d places)" % level.ascent.size())
		var walls: int = level.ascent_shell.find_children("*", "CollisionShape3D", true, false).size()
		_check(walls > 80, "the halls are built, with walls of their own (%d shapes)" % walls)
		_p().global_position = level.ascent[0].top + Vector3(0, 0.2, 0)
		_p().velocity = Vector3.ZERO
		var points: Array = []
		for step in level.ascent.slice(0, 40):
			points.append(step.top)
		_go(points, "climb")
	if frame > 500:
		if frame % 20 == 0:
			sampled += 1
			var why := _broken()
			if why != "" and broken == "":
				broken = why
		if frame % 600 == 0:
			print("MARCH stone ", leg, " height ", _p().global_position.y - level.start.y)
		if _walk():
			_check(broken == "", "no stone lost its collision or moved under the player on the whole march (%s)" % ("held" if broken == "" else broken))
			_check(sampled > 100, "the stones were sampled through the walk (%d samples)" % sampled)
			_check(_p().is_on_floor() and leg == 40, "all forty stones of the march reached on foot")
			_finish()
			return true
		if frame > 60 * 210:
			_check(false, "the march timed out at stone %d" % leg)
			_finish()
			return true
	return false

# Every stone solid, and never more than its own breath from where it was laid.
func _broken() -> String:
	if not level.ascent_root.visible:
		return "the march is not raised"
	for step in level.ascent:
		var node: Node3D = step.node
		var solid := false
		for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
			if not shape.disabled:
				solid = true
		if not solid:
			return "%s has no collision" % node.name
		var slide := Vector2(node.position.x, node.position.z).length()
		var dip := 0.45 if int(step.get("kind", 0)) == 1 else 0.01
		if slide > 0.01 or absf(node.position.y) > dip:
			return "%s moved to %s" % [node.name, node.position]
	return ""
