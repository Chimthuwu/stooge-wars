extends SceneTree
var game
var t := 0
func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _physics_process(_d: float) -> bool:
	t += 1
	if game.warming or game.game_state != "title":
		return false
	if t < 5:
		return false
	game.arena_choice = game.JOURNEY
	game.mp.bot_count = 0
	game._build_arena()
	var w = game.sky_world
	var lv = w.level
	print("summit ", lv.ascent[-1].top, " size ", lv.ascent[-1].size)
	for s in lv.stages:
		print("stage ", s.index, " top ", s.top, " size ", s.size)
	# Every static/animatable body's global AABB from its box shapes, in bands of height.
	var boxes := []
	var stack: Array = [lv.root]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is CollisionShape3D and n.shape is BoxShape3D:
			var g: Transform3D = n.global_transform
			var aabb := g * AABB(-n.shape.size * 0.5, n.shape.size)
			boxes.append(aabb)
	var minx := 1e9; var maxx := -1e9; var minz := 1e9; var maxz := -1e9
	for b in boxes:
		if b.position.y > -2960 and b.end.y < 10:
			minx = min(minx, b.position.x); maxx = max(maxx, b.end.x)
			minz = min(minz, b.position.z); maxz = max(maxz, b.end.z)
	print("climb boxes ", boxes.size(), " x ", minx, "..", maxx, " z ", minz, "..", maxz)
	for y0 in range(-3000, 0, 250):
		var a := 1e9; var b2 := -1e9; var c := 1e9; var d := -1e9
		for b in boxes:
			if b.end.y > y0 and b.position.y < y0 + 250:
				a = min(a, b.position.x); b2 = max(b2, b.end.x); c = min(c, b.position.z); d = max(d, b.end.z)
		print("band ", y0, " x ", a, "..", b2, " z ", c, "..", d)
	quit(0)
	return true
