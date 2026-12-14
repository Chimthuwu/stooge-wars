extends SceneTree
# DIAGNOSTIC (no pass/fail): measures City to Moon at 1280x720 in a real window, from several
# views, plain and with the jungle forest on, from the same positions:
#   godot --path . --resolution 1280x720 --script res://tools/city_perf.gd
# For each view it prints FPS (average and minimum over 150 frames), draw calls, objects drawn,
# primitives, node count, active physics bodies, built chunks, and how many tree multimesh
# batches and instances exist and are drawn. Frame rate here is capped by the display, so read
# draw calls and frame spread as well as the average. Put the build SHA and GPU in the report.

var game: Node
var w
var frame := 0
var built := false
var views: Array = []
var index := -1
var phase := 0
var samples: Array = []
var settle := 0

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _halls(count: int) -> Array:
	var found: Array = []
	for x in range(-3, 4):
		for z in range(-3, 4):
			var here: Dictionary = w.tower(x, z)
			if not here.has("hall") or (x == 0 and z == 0):
				continue
			var middle := Vector3((x + 0.5) * w.BLOCK, 0, (z + 0.5) * w.BLOCK)
			for row in range(int(w.ROOM_FROM / w.CHUNK.y), int(here.top / w.CHUNK.y)):
				var y: float = row * w.CHUNK.y + 1.0
				var step: Vector2i = w.entrance_step(x, z, y)
				if step == Vector2i.ZERO:
					continue
				var out := Vector3(step.x, 0, step.y)
				found.append([middle + out * (float(here.width) * 0.5 - 2.0) + Vector3(0, y + 1.6, 0), middle + Vector3(0, y + 1.0, 0)])
				break
			if found.size() >= count:
				return found
	return found

func _plan() -> void:
	var home: Vector3 = w.home
	var base := [
		["start roof", home + Vector3(0, 1.7, 0), home + Vector3(-60, 10, -120)],
		["overview", home + Vector3(-260, 260, 380), home + Vector3(0, -40, 0)],
		["dense core", home + Vector3(40, 90, 90), home + Vector3(-40, 60, -60)],
		["looking down", home + Vector3(60, 2, 60), home + Vector3(62, -400, 62)],
	]
	var rooms := _halls(1)
	if not rooms.is_empty():
		base.append(["hall interior", rooms[0][0], rooms[0][1]])
	for view in base:
		for biome in [0, 1]:
			views.append({"name": view[0], "pos": view[1], "look": view[2], "biome": biome})
	# The two dark cities, from the dense core, so their cost is measured against the same view.
	for biome in [6, 8]:
		views.append({"name": base[2][0], "pos": base[2][1], "look": base[2][2], "biome": biome})

# Hold the view in one biome: its numbers set, and the walls and trees told about it.
func _hold(biome: int) -> void:
	w.biome = biome
	w.look_mix = Vector4(1, 0, 0, 0) if biome == 1 else Vector4.ZERO
	w.look_mix2 = Vector4(0, 1, 0, 0) if biome == 6 else (Vector4(0, 0, 0, 1) if biome == 8 else Vector4.ZERO)
	w.Batch.set_look(w.look_mix, Vector3.ONE, game.get_tree(), w.look_mix2)
	if w.far_material:
		w.far_material.set_shader_parameter("mixes", w.look_mix)
		w.far_material.set_shader_parameter("mixes2", w.look_mix2)
	w.far_look(w.look_mix.x > 0.001)

func _aim(pos: Vector3, look: Vector3) -> void:
	game.game_state = "playing"
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO
	var d := look - pos
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
		game._start_match()
		built = true
		return false
	frame += 1
	if frame < 30:
		return false
	if w == null:
		w = game.sky_world
		_plan()
	if index >= views.size():
		quit()
		return true
	# Each view: 150 frames to stream and settle (the player is held in place), then 150 sampled.
	if index < 0 or phase >= 300:
		index += 1
		phase = 0
		samples.clear()
		if index >= views.size():
			quit()
			return true
		var v: Dictionary = views[index]
		_hold(int(v.biome))
		_aim(v.pos, v.look)
		return false
	phase += 1
	var v: Dictionary = views[index]
	# Hold the look and the view against the world's own blend and the player's physics.
	_hold(int(v.biome))
	_aim(v.pos, v.look)
	if phase > 150:
		samples.append(Engine.get_frames_per_second())
	if phase == 299:
		var total := 0.0
		for s in samples:
			total += s
		var batches := 0
		var instances := 0
		var drawn := 0
		for node in game.get_tree().get_nodes_in_group("tree_grow"):
			batches += 1
			instances += node.multimesh.instance_count if node is MultiMeshInstance3D and node.multimesh else 0
			if node.visible:
				drawn += 1
		print("PERF view=%s biome=%s avg_fps=%.1f min_fps=%d draw_calls=%d objects=%d primitives=%d nodes=%d bodies=%d chunks=%d tree_batches=%d tree_instances=%d tree_batches_visible=%d" % [
			v.name, v.biome, total / maxf(1.0, samples.size()), samples.min(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), w.chunks.size(), batches, instances, drawn])
	return false
