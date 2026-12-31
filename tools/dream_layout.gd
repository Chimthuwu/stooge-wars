extends SceneTree
# Works out the open world's layout (dream/plan.gd) and saves it to dream/layout.res.
#   godot --headless --path . --script res://tools/dream_layout.gd
func _initialize() -> void:
	var plan = load("res://dream/plan.gd").new()
	var began := Time.get_ticks_msec()
	plan.make()
	plan.save()
	print("LAYOUT ms=%d islands=%d stones=%d routes=%d steps=%d grinds=%d shafts=%d rail=%d" % [Time.get_ticks_msec() - began, plan.islands.size(), plan.stones.size(), plan.routes.size(), plan.routes.reduce(func(a, r): return a + r.steps.size(), 0), plan.grinds.size(), plan.shafts.size(), plan.rail.total])
	for i in plan.islands:
		print("ISLAND %d %s %s %s doors=%d up=%s" % [i.id, i.band, i.piece, i.at.round(), i.doors.size(), plan.routes.filter(func(r): return r.from == i.id).map(func(r): return [r.to, r.steps.size()])])
	quit()
