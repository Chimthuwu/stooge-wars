extends SceneTree
# Descent recovery vs the Depths' solid scenery. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/descent_check.gd
# The player (game.player, the real controller and the world's own recovery in base.gd) is dropped from
# 3 m over a mushroom cap, a Sump pipe and a Hell spire, with ONE platform batch unlocked, so each of
# them is well under the last unlocked batch for the cap and the spire. It must stand there: no
# "AROUND AGAIN". Then it walks off with the real move input and falls; it must be recovered at the
# fire, and not before. fall_loops() is also asked directly at the edges of each case.
# Headless: says nothing about how any of it looks.

var game: Node
var w
var d
var frame := 0
var passed := 0
var failed := 0
var step := 0
var step_frame := 0
var cap_info: Dictionary
var pipe_info: Dictionary
var hell_info: Dictionary
var land_frames := 0
var start_y := 0.0
var min_y := 0.0
var unlocked_before := 0
var reached_before := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	Input.action_release("move_forward")
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT descent_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _rng_for(key: Vector3i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.SEED, key.x, key.y, key.z])
	return rng

func _scene(key: Vector3i) -> Dictionary:
	var corner: Vector3 = Vector3(key) * w.CHUNK
	var centre: Vector3 = corner + w.CHUNK * 0.5
	var rng := _rng_for(key)
	var out := {"boxes": [], "drums": [], "lights": [], "solids": [], "zone": d._zone(centre)}
	if rng.randf() < 0.4:
		d._scenery(out.zone, centre.y < w.height_of(w.HELL_FROM), corner, rng, out.boxes, out.drums, out.lights, out.solids)
	return out

func _build(key: Vector3i) -> Node3D:
	var node := Node3D.new()
	w.add_child(node)
	d.fill_chunk(node, Vector3(key) * w.CHUNK, key, _rng_for(key))
	return node

func _find(zone_name: String, band_low: float, band_high: float, kind: String, hell := false) -> Dictionary:
	var around := Vector2i(floori(d.middle.x / w.CHUNK.x), floori(d.middle.z / w.CHUNK.z))
	for ky in range(floori(band_low / w.CHUNK.y), floori(band_high / w.CHUNK.y)):
		for radius in range(2, 30):
			for kx in range(-radius, radius + 1):
				for kz in range(-radius, radius + 1):
					if absi(kx) != radius and absi(kz) != radius:
						continue
					var key := Vector3i(around.x + kx, ky, around.y + kz)
					var scene := _scene(key)
					if scene.zone.name != zone_name and not (hell and (Vector3(key) * w.CHUNK).y < w.height_of(w.HELL_FROM)):
						continue
					var wanted := false
					for piece in scene.solids:
						if piece.shape == kind:
							wanted = true
					if not wanted:
						continue
					var node := _build(key)
					if node.get_node_or_null("DepthsSolids") == null:
						node.queue_free()
						continue
					scene["key"] = key
					scene["node"] = node
					return scene
	return {}

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame == 2:
		game.arena_choice = game.CITY
		game.mp.bot_count = 0
		game._build_arena()
	elif frame == 4:
		game._start_match()
	elif frame == 60 and w == null:
		game.game_state = "playing"
		w = game.sky_world
		d = w.depths
	return false

func _next() -> void:
	step += 1
	step_frame = 0
	land_frames = 0
	Input.action_release("move_forward")

# The top of the first solid piece of a kind: a drum's cap or a box.
func _top_of(piece: Array) -> float:
	return piece[0].origin.y + piece[0].basis.get_scale().y * 0.5

# One landing case. Returns 1 when the player has stood on the spot for two seconds, -1 on a recovery
# (the player was thrown up to the sky) or when it never lands.
func _land(label: String, at: Vector3, top: float) -> int:
	var p = game.player
	if step_frame == 1:
		p.global_position = Vector3(at.x, top + 3.0, at.z)
		p.velocity = Vector3.ZERO
		start_y = p.global_position.y
		min_y = start_y
		unlocked_before = d.unlocked
		reached_before = d.reached
	min_y = minf(min_y, p.global_position.y)
	if p.global_position.y > start_y + 50.0 or w.dropping and p.global_position.y > start_y + 5.0:
		_check("%s: not respawned" % label, false)
		return -1
	if p.is_on_floor() and absf(p.global_position.y - top) < 2.0:
		land_frames += 1
	if land_frames >= 120:
		_check("%s: stood on it for two seconds, not respawned (feet near %.1f, drawn top %.1f)" % [label, p.global_position.y, top], true)
		_check("%s: no batch unlocked and no station reached by standing there" % label, d.unlocked == unlocked_before and d.reached == reached_before)
		return 1
	if step_frame > 60 * 12:
		_check("%s: landed on it (y %.1f, top %.1f, floor %s)" % [label, p.global_position.y, top, p.is_on_floor()], false)
		return -1
	return 0

# Walk away from `centre` with the move input until well clear of it and below the top.
func _walk_off(centre: Vector3, top: float) -> bool:
	var p = game.player
	var away := Vector3(p.global_position.x - centre.x, 0, p.global_position.z - centre.z)
	if away.length() < 0.05:
		away = Vector3(1, 0, 0)
	away = away.normalized()
	p.rotation.y = atan2(-away.x, -away.z)
	Input.action_press("move_forward")
	return p.global_position.y < top - 8.0

func _physics_process(_delta: float) -> bool:
	if w == null:
		return false
	step_frame += 1
	if step_frame > 60 * 120:
		_check("step %d finished in time" % step, false)
		_finish()
		return true
	var p = game.player
	match step:
		0:
			cap_info = _find("THE SPORE VAULTS", -290.0, -160.0, "cylinder")
			pipe_info = _find("THE SUMP", -140.0, -35.0, "box")
			hell_info = _find("HELL", -2990.0, -2500.0, "box", true)
			_check("a mushroom, a pipe and a spire chunk were found", not cap_info.is_empty() and not pipe_info.is_empty() and not hell_info.is_empty())
			if cap_info.is_empty() or pipe_info.is_empty() or hell_info.is_empty():
				_finish()
				return true
			# fall_loops itself, before anything is open: the way down starts from platform 0.
			_check("nothing open: a fall under the sky's floor starts again", d.fall_loops(Vector3(0, -50, 0), 50.0) == 1 and d.fall_loops(Vector3(0, -5, 0), 5.0) == 0)
			d._unlock()
			_check("one batch is unlocked (low %.0f)" % d.batches[0].low, d.unlocked == 1 and d.opened)
			_next()
		1:
			if step_frame < 10:
				return false
			var cap: Array = cap_info.drums[1]
			var low: float = d.batches[d.unlocked - 1].low
			_check("the cap is under the last unlocked batch (cap top %.1f, batch low %.1f)" % [_top_of(cap), low], _top_of(cap) < low - 10.0)
			var spire: Array = hell_info.boxes[0]
			_check("the spire is far under it (top %.1f)" % _top_of(spire), _top_of(spire) < low - 1000.0)
			# fall_loops with the batches as they are: open space deep under them is not a recovery,
			# the fire is.
			_check("under the last batch is not itself a recovery", d.fall_loops(Vector3(0, low - 100.0, 0), 100.0) == 0 and d.fall_loops(Vector3(0, low - 1500.0, 0), 1500.0) == 0)
			_check("the fire still is (lava lake %.0f)" % d.LAKE, d.fall_loops(Vector3(0, d.LAKE + 1.0, 0), 50.0) == 1)
			_check("the sky is not part of it", d.fall_loops(Vector3(0, 40, 0), 0.0) == -1)
			_next()
		2:
			var cap: Array = cap_info.drums[1]
			var r := _land("mushroom cap", cap[0].origin, _top_of(cap))
			if r != 0:
				_next()
				if r < 0:
					_next()
		3:
			var cap: Array = cap_info.drums[1]
			if step_frame == 1:
				start_y = _top_of(cap)
			var off := _walk_off(cap[0].origin, _top_of(cap))
			if off and p.global_position.y < start_y - 25.0:
				_check("walking off the cap: falling (%.0f m under its top), not recovered" % (start_y - p.global_position.y), p.global_position.y < start_y - 25.0 and not w.dropping)
				_next()
			elif step_frame > 60 * 15:
				_check("walking off the cap: it fell away", false)
				_next()
		4:
			var pipe: Array = pipe_info.boxes[0]
			var r := _land("Sump drain pipe", pipe[0].origin, _top_of(pipe))
			if r != 0:
				_next()
				if r < 0:
					_next()
		5:
			var pipe: Array = pipe_info.boxes[0]
			if step_frame == 1:
				start_y = _top_of(pipe)
			var off := _walk_off(pipe[0].origin, _top_of(pipe))
			if off and p.global_position.y < start_y - 25.0:
				_check("walking off the pipe: falling, not recovered", not w.dropping)
				_next()
			elif step_frame > 60 * 15:
				_check("walking off the pipe: it fell away", false)
				_next()
		6:
			var spire: Array = hell_info.boxes[0]
			var r := _land("Hell spire", spire[0].origin, _top_of(spire))
			if r != 0:
				_next()
				if r < 0:
					_finish()
					return true
		7:
			# Off the spire and down: still falling at 40 m, then the fire takes it back to the sky.
			var spire: Array = hell_info.boxes[0]
			if step_frame == 1:
				start_y = _top_of(spire)
				min_y = start_y
			min_y = minf(min_y, p.global_position.y)
			_walk_off(spire[0].origin, _top_of(spire))
			if p.global_position.y > min_y + 400.0:
				Input.action_release("move_forward")
				_check("walking off the spire and falling: recovered at the fire (lowest %.1f, lake %.0f), now at %.0f" % [min_y, d.LAKE, p.global_position.y], min_y < d.LAKE + 12.0 and min_y > d.LAKE - 12.0)
				_next()
		8:
			# The bottom of the world itself is a recovery wherever the fire is not.
			_check("fall_loops: below the lake is a recovery", d.fall_loops(Vector3(0, d.floor_y() - 1.0, 0), 10.0) == 1)
			# The same key builds the same collision: a second build.
			var key: Vector3i = cap_info.key
			var a := _build(key).get_node("DepthsSolids").find_children("*", "CollisionShape3D", false, false)
			var b := _build(key).get_node("DepthsSolids").find_children("*", "CollisionShape3D", false, false)
			var same := a.size() == b.size() and a.size() > 0
			if same:
				for i in a.size():
					if a[i].transform != b[i].transform or a[i].shape.get_class() != b[i].shape.get_class():
						same = false
			_check("the same chunk builds the same collision twice (%d shapes)" % a.size(), same)
			# Unloading a chunk and its collision is depths_collision_check's step 10: the world streams its own
			# copy of the chunk around the player here, so a probe could not tell.
			_finish()
			return true
	return false
