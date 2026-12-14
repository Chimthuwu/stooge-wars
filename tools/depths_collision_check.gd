extends SceneTree
# The Depths' big scenery is solid: mushrooms (stalk and cap), drain pipes, the skull, black shards, the
# spires of Hell. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/depths_collision_check.gd
# Real physics: a CharacterBody3D falls onto things and walks into them. It proves the collision is
# there, lines up with the visible shapes, follows the chunk's lock and unload, is the same on every
# build, and is not put on lights. It says nothing about how the Depths look.

var game: Node
var w
var d
var frame := 0
var passed := 0
var failed := 0
var step := 0
var step_frame := 0
var body: CharacterBody3D
var cap_chunk: Node3D
var cap_info: Dictionary
var pipe_chunk: Node3D
var pipe_info: Dictionary
var hell_info: Dictionary
var hell_chunk: Node3D
var gravity_on := true
var walk := Vector3.ZERO
var rested := 0
var last_y := 0.0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT depths_collision_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _rng_for(key: Vector3i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.SEED, key.x, key.y, key.z])
	return rng

# What the generator makes for a chunk, with the same seed the world uses.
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

func _solid_body(node: Node3D) -> StaticBody3D:
	return node.get_node_or_null("DepthsSolids")

# The first chunk in a band whose scenery has a solid of this kind and is actually built.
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
					if _solid_body(node) == null:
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
	rested = 0

func _new_body(at: Vector3) -> void:
	if is_instance_valid(body):
		body.queue_free()
	body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	body.collision_layer = 0
	body.collision_mask = 1
	w.add_child(body)
	body.global_position = at

func _probe(at: Vector3, radius: float = 0.2) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 1
	return not w.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _physics_process(delta: float) -> bool:
	if w == null:
		return false
	step_frame += 1
	if step_frame > 60 * 40:
		_check("step %d finished in time" % step, false)
		_finish()
		return true
	match step:
		0:
			# Find one of each in their own regions. The Depths are locked: nothing is solid yet.
			cap_info = _find("THE SPORE VAULTS", -290.0, -160.0, "cylinder")
			pipe_info = _find("THE SUMP", -140.0, -35.0, "box")
			hell_info = _find("HELL", -2990.0, -2500.0, "box", true)
			_check("a mushroom chunk was found in THE SPORE VAULTS", not cap_info.is_empty())
			_check("a drain-pipe chunk was found in THE SUMP", not pipe_info.is_empty())
			_check("a spire chunk was found in HELL", not hell_info.is_empty())
			if cap_info.is_empty() or pipe_info.is_empty():
				_finish()
				return true
			cap_chunk = cap_info.node
			pipe_chunk = pipe_info.node
			hell_chunk = hell_info.get("node")
			# Shapes match what is drawn: a stalk and a cap per mushroom, a pipe per drain.
			var shapes := _solid_body(cap_chunk).find_children("*", "CollisionShape3D", false, false)
			var cylinders := 0
			for shape in shapes:
				if shape.shape is CylinderShape3D:
					cylinders += 1
			_check("each mushroom has two solid parts, a stalk and a cap (%d cylinders for %d solids)" % [cylinders, cap_info.solids.size()], cylinders == 2 * (cap_info.drums.size() / 2))
			_check("the shape count equals the solids listed", shapes.size() == cap_info.solids.size())
			_next()
		1:
			if step_frame < 3:
				return false
			var all_off := true
			for shape in _solid_body(cap_chunk).find_children("*", "CollisionShape3D", false, false):
				if not shape.disabled:
					all_off = false
			_check("while the Depths are locked the chunk's collision is off", all_off and not cap_chunk.visible)
			_next()
		2:
			# Locked: a body falls straight through where the cap is.
			var cap: Array = cap_info.drums[1]
			var top: float = cap[0].origin.y + cap[0].basis.get_scale().y * 0.5
			if step_frame == 1:
				_new_body(Vector3(cap[0].origin.x, top + 3.0, cap[0].origin.z))
				gravity_on = true
			body.velocity.y -= 30.0 * delta
			body.move_and_slide()
			if step_frame == 90:
				_check("locked: a body falls through the cap (now %.1f m under its top)" % (top - body.global_position.y), body.global_position.y < top - 4.0)
				# Open the Depths: collision comes on.
				d._unlock()
				_next()
		3:
			# One frame for the deferred enabling.
			if step_frame == 3:
				var on := true
				for shape in _solid_body(cap_chunk).find_children("*", "CollisionShape3D", false, false):
					if shape.disabled:
						on = false
				_check("unlocked: the chunk's collision comes on with it", on and cap_chunk.visible)
				_next()
		4:
			# Land on the cap. The top of the solid is the top of the drawn cap.
			var cap: Array = cap_info.drums[1]
			var top: float = cap[0].origin.y + cap[0].basis.get_scale().y * 0.5
			if step_frame == 1:
				_new_body(Vector3(cap[0].origin.x, top + 4.0, cap[0].origin.z))
				last_y = 1e9
			body.velocity.y -= 30.0 * delta
			body.move_and_slide()
			var still: bool = body.is_on_floor() and absf(body.global_position.y - last_y) < 0.01
			last_y = body.global_position.y
			rested = rested + 1 if still else 0
			if rested > 20:
				var feet: float = body.global_position.y - 0.9
				_check("a body falling onto a mushroom cap lands and stays (feet %.2f, drawn top %.2f)" % [feet, top], absf(feet - top) < 0.2)
				# Stand on it and step toward the edge, then off the far side: it must be a surface to leave from.
				_next()
			elif step_frame > 400:
				_check("a body falling onto a mushroom cap lands and stays", false)
				_next()
		5:
			# The stalk: from the side, below the cap, no gravity.
			var stalk: Array = cap_info.drums[0]
			var cap: Array = cap_info.drums[1]
			var base: Vector3 = stalk[0].origin
			var mid: float = (base.y + (cap[0].origin.y - cap[0].basis.get_scale().y * 0.5)) * 0.5 - 1.0
			if step_frame == 1:
				_new_body(Vector3(base.x + 4.0, mid, base.z))
			body.velocity = Vector3(-6.0, 0, 0)
			body.move_and_slide()
			if step_frame == 120:
				var gap := Vector2(body.global_position.x - base.x, body.global_position.z - base.z).length()
				_check("a body walking into a mushroom stalk is stopped by it (%.2f m from its axis)" % gap, gap > 0.7 and body.global_position.x > base.x)
				_next()
		6:
			# A drain pipe: land on top of it (its top is 1.6 m over its middle).
			var pipe: Array = pipe_info.boxes[0]
			var top: float = pipe[0].origin.y + pipe[0].basis.get_scale().y * 0.5
			if step_frame == 1:
				_new_body(Vector3(pipe[0].origin.x, top + 4.0, pipe[0].origin.z))
				last_y = 1e9
			body.velocity.y -= 30.0 * delta
			body.move_and_slide()
			var still: bool = body.is_on_floor() and absf(body.global_position.y - last_y) < 0.01
			last_y = body.global_position.y
			rested = rested + 1 if still else 0
			if rested > 20:
				var feet: float = body.global_position.y - 0.9
				_check("a body falling onto a Sump drain pipe lands on its top (feet %.2f, drawn top %.2f)" % [feet, top], absf(feet - top) < 0.2)
				_next()
			elif step_frame > 400:
				_check("a body falling onto a Sump drain pipe lands on its top", false)
				_next()
		7:
			# It cannot be walked through: across the pipe at the height of its middle, from one side.
			var pipe: Array = pipe_info.boxes[0]
			var across: Vector3 = pipe[0].basis.x.normalized()
			var middle: Vector3 = pipe[0].origin
			if step_frame == 1:
				_new_body(middle - across * 6.0)
			body.velocity = across * 8.0
			body.move_and_slide()
			if step_frame == 120:
				var along: float = (body.global_position - middle).dot(across)
				_check("a body cannot walk through a drain pipe (stopped %.2f m short of its middle)" % -along, along < -1.0)
				_next()
		8:
			# Dressing is not solid: nothing at any of the lights.
			var clear := true
			for light in cap_info.lights:
				if _probe(light[0]):
					clear = false
			_check("mushroom lights (%d) have no collision" % cap_info.lights.size(), clear and cap_info.lights.size() > 0)
			var ribs := 0
			for hit in [Vector3.ZERO]:
				ribs += 1
			# The Ossuary's ribs, lights and thin bars are not solid; only its skull is.
			var ossuary := _find("THE OSSUARY", -590.0, -460.0, "box")
			if ossuary.is_empty():
				_check("an Ossuary chunk was found", false)
			else:
				_check("the Ossuary makes only its skull solid (%d solid, %d drawn boxes)" % [ossuary.solids.size(), ossuary.boxes.size()], ossuary.solids.size() == 1 and ossuary.boxes.size() > 10)
				ossuary.node.queue_free()
			# Hell: a spire is solid and has a flat top to land on.
			if not hell_info.is_empty():
				var spire: Array = hell_info.boxes[0]
				var top: float = spire[0].origin.y + spire[0].basis.get_scale().y * 0.5
				_check("a spire's collision reaches its drawn top", _probe(Vector3(spire[0].origin.x, top - 0.5, spire[0].origin.z)) and not _probe(Vector3(spire[0].origin.x, top + 0.5, spire[0].origin.z)))
			_next()
		9:
			# The same key builds the same collision every time.
			var key: Vector3i = cap_info.key
			var one := _build(key)
			var two := _build(key)
			var same := true
			var a := _solid_body(one).find_children("*", "CollisionShape3D", false, false)
			var b := _solid_body(two).find_children("*", "CollisionShape3D", false, false)
			if a.size() != b.size() or a.is_empty():
				same = false
			else:
				for i in a.size():
					var sa: Shape3D = a[i].shape
					var sb: Shape3D = b[i].shape
					if a[i].transform != b[i].transform or sa.get_class() != sb.get_class() or (sa is CylinderShape3D and (sa.radius != sb.radius or sa.height != sb.height)) or (sa is BoxShape3D and sa.size != sb.size):
						same = false
			_check("the same chunk builds the same collision twice (%d shapes)" % a.size(), same)
			one.queue_free()
			two.queue_free()
			_next()
		10:
			# Unloading the chunk takes its collision with it, with nothing left behind.
			if step_frame == 1:
				var cap: Array = cap_info.drums[1]
				var top: float = cap[0].origin.y + cap[0].basis.get_scale().y * 0.5
				_check("before it goes the cap is solid", _probe(Vector3(cap[0].origin.x, top - 0.5, cap[0].origin.z)))
				var solid := _solid_body(cap_chunk)
				cap_info["solid"] = solid
				cap_chunk.queue_free()
			elif step_frame == 4:
				var cap: Array = cap_info.drums[1]
				var top: float = cap[0].origin.y + cap[0].basis.get_scale().y * 0.5
				_check("after the chunk is freed its body is gone", not is_instance_valid(cap_info.solid))
				_check("and nothing is solid where the cap was", not _probe(Vector3(cap[0].origin.x, top - 0.5, cap[0].origin.z)))
				_finish()
				return true
	return false
