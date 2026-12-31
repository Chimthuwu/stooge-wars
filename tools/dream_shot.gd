extends SceneTree
# Pictures of the open world. Needs a window on the second screen:
#   godot --screen 1 --resolution 1280x720 --path . --script res://tools/dream_shot.gd -- <out folder> [name part]
var game
var w
var frame := 0
var views: Array = []
var at := 0
var wait := 0
var out := ""
var only := ""
func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	if OS.get_cmdline_user_args().size() > 1: only = OS.get_cmdline_user_args()[1]
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _look(from: Vector3, to: Vector3, fate := 0) -> Array: return [from, to, fate]
func _process(_d: float) -> bool:
	frame += 1
	if w == null and (game.warming or game.game_state != "title"): return false
	if w == null:
		var t := Time.get_ticks_msec()
		game.mp.bot_count = 0
		game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
		game._build_arena()
		game._start_match()
		print("BUILD ms=", Time.get_ticks_msec() - t)
		w = game.sky_world
		game.player.set_physics_process(false)
		game.set_physics_process(false)
		var p = w.plan
		var by := {}
		for i in p.places(): by[i.piece + "_" + i.band] = i
		for i in p.islands:
			if i.piece != "#lotus": continue
			var spin := Basis(Vector3.UP, i.turn)
			var f := -1.0 if i.flip else 1.0
			views.append(["city%d_far" % i.look, _look(i.at + spin * Vector3(210, 120.0 * f, 250), i.at + Vector3(0, 5.0 * f, 0))])
			if i.flip: continue
			var lane: Vector3 = i.doors[0][1]
			views.append(["city%d_roof" % i.look, _look(i.at + lane * 38.0 + Vector3(0, 27, 0), i.at - lane * 150.0 + Vector3(0, 22, 0))])
			views.append(["city%d_gate" % i.look, _look(i.at + lane * 215.0 + Vector3(0, 7, 0), i.at + Vector3(0, 14, 0))])
			views.append(["city%d_street" % i.look, _look(i.at + lane * 62.0 + Vector3(0, 1.7, 0) + lane.cross(Vector3.UP) * 2.0, i.at + lane * 170.0 + Vector3(0, 22, 0) + lane.cross(Vector3.UP) * 40.0)])
			views.append(["city%d_plaza" % i.look, _look(i.at + lane * 47.0 + Vector3(0, 1.7, 0) + lane.cross(Vector3.UP) * 2.0, i.at + Vector3(0, 13, 0))])
		for s in 4: views.append(["stone%d" % s, _look(p.stones[s].at + (p.stones[s].at - p.stones[s].look).normalized() * 7.0 + Vector3(0, 3.5, 0), p.stones[s].look)])
		for i in p.blocks:
			if not i.piece.begins_with("hog_"): continue
			var hub: Vector3 = p.islands.filter(func(q): return q.piece == "#lotus" and q.look == i.city)[0].at if i.city is int else Vector3(0, i.at.y, 0)
			var f2 := -1.0 if i.flip else 1.0
			views.append([i.piece, _look(i.at + (hub - i.at).normalized() * i.half * 1.45 + Vector3(0, 9.0 * f2, 0), i.at + Vector3(0, 6.0 * f2, 0))])
		views.append(["whole", _look(Vector3(900, 520, 900), Vector3(0, 480, 0))])
		for name in ["lowline_market_low", "jungle_a_wild", "bayou_swamp_low", "vice_strip_neon", "helix_neon", "#cloud_heaven", "#planet_space", "orbital_space"]:
			var i = by[name]
			var out_dir := Vector3(i.at.x, 0, i.at.z).normalized().rotated(Vector3.UP, 0.7)
			views.append([name.replace("#", ""), _look(i.at + out_dir * i.half * 2.1 + Vector3(0, i.half * (0.9 if not i.flip else -0.7), 0), i.at + Vector3(0, 0 if not i.flip else -10, 0))])
		var st = p.rail.stations[1]
		views.append(["station", _look(st.frame * Vector3(-19, 3.4, st.side * 7.0), st.frame * Vector3(6, 1, st.side * 2.0))])
		views.append(["tunnel", _look(p.rail_frame(p.rail.tunnels[0][0] + 60).origin + Vector3(0, 1.4, 0), p.rail_frame(p.rail.tunnels[0][0] + 95).origin + Vector3(0, 1.2, 0))])
		var hard = p.routes.filter(func(r): return r.hard)[0].steps
		views.append(["wall", _look(hard[30].at + Vector3(0, 2.2, 0) - hard[31].dir * 5.0, hard[36].at)])
		views.append(["moon_up", _look(Vector3(60, 1180, 330), w.moon + Vector3(0, -70, 0))])
		for f in range(1, 9):
			var i = by[["", "vice_strip_neon", "vice_strip_neon", "lowline_market_low", "lowline_market_low", "jungle_a_wild", "vice_strip_neon", "helix_neon", "lowline_market_low"][f]]
			var out_dir := Vector3(i.at.x, 0, i.at.z).normalized().rotated(Vector3.UP, 0.7)
			views.append(["fate%d" % f, _look(i.at + out_dir * i.half * 1.7 + Vector3(0, i.half * 0.7, 0), i.at, f)])
		var car: Dictionary = w.roads.sample(w.roads.loops[0], 200.0)
		var on := Vector3(car.at.x, w.roads.loops[0].y, car.at.y)
		views.append(["stampede", _look(on + Vector3(0, 5.5, 0) - Vector3(car.dir.x, 0, car.dir.y) * 26.0, on + Vector3(0, 1, 0), 1)])
		views.append(["zero", _look(p.zeros[0] + Vector3(14, 8, 14), p.zeros[0])])
		w.depths.opened = true
		for n in (45 if only.contains("down") else 0): w.depths._unlock()
		if only.contains("down"):
			for n in [1, 4, 9, 15, 22, 30, 38]:
				var r: Dictionary = w.depths.route[n]
				views.append(["down%d" % n, _look(r.at + Vector3(5, 6.5, 9), w.depths.route[n + 1].at)])
			views.append(["down_zero", _look(p.zeros[0] + Vector3(9, 40, 9), p.zeros[0])])
		w.depths.unlocked = w.depths.batches.size()
		for d in w.deep_sets:
			var away: Vector3 = Vector3(d.at.x, 0, d.at.z).normalized().rotated(Vector3.UP, 2.2)
			views.append(["deep%d" % w.number_at(d.at.y), _look(d.at + away * d.half * 1.5 + Vector3(0, d.half * 0.8, 0), d.at)])
		if only != "": views = views.filter(func(v): return Array(only.split(",")).any(func(o): return o in v[0]))
	if game.warming: return false
	if at >= views.size(): return true
	var v: Array = views[at][1]
	game.game_state = "watching"
	game.hud_ui.visible = false
	game.player.global_position = v[0] - Vector3(0, 1.5, 0)
	game.player.velocity = Vector3.ZERO
	if wait == 0 and w.biome != v[2]:
		w.enter(v[2])
		w.skin.reach = 900.0
	game.camera.global_position = v[0]
	game.camera.look_at(v[1])
	wait += 1
	if wait > (150 if v[2] == 1 else 35):
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, views[at][0]], 0.85)
		print("SHOT ", views[at][0], " fps ", Engine.get_frames_per_second(), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		at += 1
		wait = 0
	return false
