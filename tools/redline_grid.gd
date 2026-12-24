extends SceneTree
# How far every 4 m cell of Redline City is from a road, for tools/make_redline_lots.py.
func _init() -> void:
	var plan = load("res://vault/redline_plan.gd")
	var index = plan.index(plan.roads())
	var rows := []
	for j in 189:
		var row := []
		for i in 260:
			row.append(snappedf(plan.clearance(index, -518.0 + i * 4, -378.0 + j * 4), 0.1))
		rows.append(row)
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(rows))
	quit()
