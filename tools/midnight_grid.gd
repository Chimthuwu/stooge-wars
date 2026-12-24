extends SceneTree
# How far every 4 m cell of Midnight Interchange's lowland is from a road (negative: on one, or on a
# slope), for tools/make_midnight_lots.py.
func _init() -> void:
	var plan = load("res://vault/midnight_plan.gd")
	var roads: Array = plan.roads()
	var index: Dictionary = plan.Line.index(roads)
	var ground: Dictionary = plan.ground_index(roads)
	var noise = plan.noise()
	var rows := []
	for j in 110:
		var row := []
		for i in 250:
			var x := -498.0 + i * 4
			var z := -26.0 + j * 4
			var away: float = plan.Line.clearance(index, x, z)
			if absf(plan.height(noise, ground, x, z)) > 0.3:
				away = -9.0
			row.append(snappedf(minf(away, 99.0), 0.1))
		rows.append(row)
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(rows))
	quit()
