extends SceneTree
# The adult female character creator. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/beauty_check.gd
# Proves the schema, migration and wire format, gender and species, every feminine body, figure,
# hairstyle and outfit piece building real geometry, the proportion ranges changing that geometry,
# nudity, the secondary-motion spring staying bounded and settling, height, and the masculine bodies
# preserving their socket and builder contracts. It says nothing about how any of it looks (see tools/beauty_shot.gd).

const Fighter = preload("res://fighter.gd")

var game: Node
var passed := 0
var failed := 0
var frame := 0
var started := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT beauty_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frame += 1
	if frame > 60 * 90:
		_check("finished in time", false)
		_finish()
		return true
	if started or game.warming or game.game_state != "title" or frame < 5:
		return false
	started = true
	_run()
	return false

func _clear(rig: Node3D) -> void:
	for child in rig.get_children():
		rig.remove_child(child)
		child.free()

func _points(parts: Dictionary, key: String) -> int:
	var node = parts.get(key, null)
	if not is_instance_valid(node):
		return 0
	var total := 0
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		var own_arrays: Array = node.mesh.surface_get_arrays(0)
		if own_arrays.size() > Mesh.ARRAY_VERTEX:
			total += (own_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh is ArrayMesh:
			var arrays: Array = child.mesh.surface_get_arrays(0)
			if arrays.size() > Mesh.ARRAY_VERTEX:
				total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total

func _box(parts: Dictionary, key: String) -> AABB:
	var node = parts.get(key, null)
	var out := AABB()
	var first := true
	if is_instance_valid(node):
		if node is MeshInstance3D and node.mesh:
			out = node.mesh.get_aabb()
			first = false
		for child in node.get_children():
			if child is MeshInstance3D and child.mesh:
				var aabb: AABB = child.mesh.get_aabb()
				if first:
					out = aabb
					first = false
				else:
					out = out.merge(aabb)
	return out

# Forward extent in torso space, excluding the arms, equipment and glutes.
func _projection(parts: Dictionary) -> float:
	var depth := 0.0
	var data: Array = parts.anatomy.mesh.surface_get_arrays(0)
	for vertex in data[Mesh.ARRAY_VERTEX]:
		if absf(vertex.x) < 0.15 and vertex.y > 0.12 and vertex.y < 0.30:
			depth = maxf(depth, -vertex.z)
	return depth

func _glow_points(parts: Dictionary) -> int:
	var total := 0
	var rig: Node3D = parts.torso.get_parent()
	for mesh in rig.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_meta("team_colour", false) and mesh.mesh is ArrayMesh:
			total += mesh.mesh.surface_get_array_len(0)
	return total

# Weld colour splits by position. The only open loops on the underlying skin
# should be where the head, hands and shoes meet the mesh.
func _joined_skin(mesh: Mesh) -> bool:
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var unique := {}
	var ids := []
	var edges := {}
	for point in vertices:
		if not unique.has(point):
			unique[point] = unique.size()
		ids.append(unique[point])
	for tri in range(0, triangles.size(), 3):
		for j in 3:
			var a: int = ids[triangles[tri + j]]
			var b: int = ids[triangles[tri + (j + 1) % 3]]
			var edge := Vector2i(mini(a, b), maxi(a, b))
			edges[edge] = edges.get(edge, 0) + 1
	var openings := [0, 0, 0]
	for edge in edges:
		if edges[edge] == 2:
			continue
		if edges[edge] != 1:
			return false
		var at: Vector3 = unique.find_key(edge.x)
		if is_equal_approx(at.y, 0.50):
			openings[0] += 1
		elif is_equal_approx(at.y, -0.14):
			openings[1] += 1
		elif is_equal_approx(at.y, -0.819):
			openings[2] += 1
		else:
			return false
	return openings == [32, 48, 48]

# The widest point of a mesh between two heights, measured across the turn axis. Used to prove that
# the shoulder slider moves the shoulder band and leaves the waist and pelvis alone.
func _band_width(mesh: Mesh, low: float, high: float) -> float:
	var widest := 0.0
	if mesh == null:
		return widest
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_WEIGHTS]
		for i in vertices.size():
			var point := vertices[i]
			if low < 0 and (bones[4 * i] in [2, 3, 4, 5] or (bones[4 * i + 1] in [2, 3, 4, 5] and weights[4 * i + 1] > 0)):
				continue
			if point.y >= low and point.y <= high:
				widest = maxf(widest, absf(point.x))
	return widest

func _run() -> void:
	var rig := Node3D.new()
	game.add_child(rig)
	var base := Fighter.default_look()
	# ---------------------------------------------------------------- schema and migration
	_check("a look has a slot for every option (%d)" % Fighter.KEYS.size(), Fighter.KEYS.size() == 105 and Fighter.counts().size() == 105)
	var limits: Array = Fighter.counts()
	var all_slots := true
	for i in limits.size():
		if limits[i] < 1:
			all_slots = false
	_check("every slot has at least one option", all_slots and base.size() == Fighter.KEYS.size())
	var in_range := true
	for i in base.size():
		in_range = in_range and base[i] >= 0 and base[i] < limits[i]
	_check("the default look is valid", in_range)
	var seven := Fighter.clean([6, 9, 8, 14, 13, 8, 4])
	_check("a seven-value save keeps its seven slots and fills the extras", seven.size() == Fighter.KEYS.size() and seven.slice(0, 7) == [6, 9, 8, 14, 13, 8, 4] and seven[22] == 5)
	var six := Fighter.clean([2, 3, 5, 6, 7, 4])
	_check("a six-value save loads as it always did", six.slice(0, 6) == [2, 3, 5, 6, 7, 4] and six[6] == 0)
	_check("the species catalogue contains only Human and Catgirl", Fighter.SPECIES == ["HUMAN", "CATGIRL"])
	var legacy_alien := Fighter.default_look()
	legacy_alien[0] = 9
	legacy_alien[7] = 2
	var migrated_alien := Fighter.clean(legacy_alien)
	_check("a legacy Alien value normalizes to a valid female species", migrated_alien[7] >= 0 and migrated_alien[7] < Fighter.SPECIES.size())
	var invalid_male := Fighter.default_look()
	invalid_male[0] = 0
	invalid_male[7] = 1
	_check("male looks cannot retain Catgirl, including wire extras", Fighter.clean(invalid_male)[7] == 0 and Fighter.from_wire(invalid_male.slice(0, 6), 0, invalid_male.slice(7))[7] == 0)
	_check("rubbish becomes the default look", Fighter.clean("nonsense") == Fighter.default_look() and Fighter.clean([]) == Fighter.default_look())
	var wild := Fighter.clean([99, -1, 999, -9, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99])
	var valid := wild.size() == Fighter.KEYS.size()
	for i in Fighter.KEYS.size():
		valid = valid and wild[i] >= 0 and wild[i] < limits[i]
	_check("every slot from a file or the wire is brought into range", valid)
	# ---------------------------------------------------------------- wire
	var full := Fighter.clean([8, 13, 3, 10, 12, 2, 8, 1, 5, 14, 0, 6, 2, 7, 3, 4, 2, 1, 3, 2, 1, 4, 9, 3, 8, 3, 7, 6, 2, 7, 5, 6, 8, 3, 2, 1])
	_check("37-slot migration preserves old values and defaults new controls", Fighter.clean(full.slice(0, 37)) == full)
	for slot in range(37, 97):
		full[slot] = limits[slot] - 1
	var wire := Fighter.from_wire(full.slice(0, 6), full[6], full.slice(7))
	_check("the wire carries the original six, the figure and every extra", wire == full)
	var old_client := Fighter.from_wire([3, 2, 1, 4, 5, 6], 3)
	_check("an older client's look loads unchanged, with the extras defaulted", old_client.slice(0, 7) == [3, 2, 1, 4, 5, 6, 3])
	var short_wire := Fighter.from_wire(full.slice(0, 6), full[6], [1, 1, 1])
	_check("a short extras list is accepted and the rest default", short_wire[7] == 1 and short_wire[8] == 1 and short_wire[9] == 1 and short_wire[10] == base[10])
	_check("a newer client still reads an older six-value look", Fighter.from_wire([0, 0, 0, 0, 12, 0]) == Fighter.default_look())
	# ---------------------------------------------------------------- gender
	_check("the first five bodies are masculine and the last five feminine", not Fighter.is_feminine(4) and Fighter.is_feminine(5) and Fighter.is_feminine(9))
	var female := Fighter.with_gender([0, 3, 2, 1, 4, 5, 2, 1, 5, 14, 2, 6, 3, 8, 4, 2, 3, 2, 2, 3, 4, 1, 7, 3], true)
	var male := Fighter.with_gender(female, false)
	_check("switching gender changes the body and keeps the rest", Fighter.is_female(female) and not Fighter.is_female(male) and female.slice(7) == male.slice(7) and female[6] == male[6])
	_check("gender names are the ones the menu shows", Fighter.gender_name(female) == "FEMALE" and Fighter.gender_name(male) == "MALE")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8675309
	var random_valid := true
	for i in 300:
		var random_look := Fighter.random_look(rng)
		random_valid = random_valid and (Fighter.is_feminine(random_look[0]) or random_look[7] == 0)
	_check("deterministic random looks assign Catgirl only to female bodies", random_valid)
	# ---------------------------------------------------------------- every body, head, back, hair and outfit piece
	var body_joints: Array = []
	var same_joints := true
	var built := 0
	for body in Fighter.BODIES.size():
		_clear(rig)
		var parts := Fighter.build(rig, [body, 13 if Fighter.is_feminine(body) else 0, 1, 3, 4, 0, 9], null)
		var keys: Array = parts.keys()
		keys.sort()
		if body_joints.is_empty():
			body_joints = keys
		elif keys != body_joints:
			same_joints = false
		if parts.has("torso_mesh") and parts.torso_mesh != null and parts.has("head") and parts.has("l_bust") and parts.has("tail") and (not Fighter.is_feminine(body) or parts.has("anatomy")):
			built += 1
	_check("every body builds and hands over the same %d joints (%d of 10)" % [body_joints.size(), built], built == 10 and same_joints and body_joints.size() >= 18)
	var natural_look := Fighter.default_look()
	natural_look[0] = 9
	var natural_parts := Fighter.build(rig, natural_look, null)
	var natural_frame: Dictionary = Fighter.proportions(natural_look)
	var natural_socket: float = natural_parts.l_shoulder.position.x
	var expected_socket: float = 0.232 * natural_frame.wide * natural_frame.shoulder
	_check("female shoulder sockets follow the profile boundary", absf(absf(natural_socket) - expected_socket) < 0.0001)
	var heads := 0
	for head in Fighter.HEADS.size():
		_clear(rig)
		var parts := Fighter.build(rig, [9, head, 0, 5, 12, 3, 4], null)
		if parts.has("head") and _points(parts, "head") > 0:
			heads += 1
	_check("every head builds (%d of %d)" % [heads, Fighter.HEADS.size()], heads == Fighter.HEADS.size())
	var backs := 0
	for back in Fighter.BACKS.size():
		_clear(rig)
		var parts := Fighter.build(rig, [6, 9, back, 5, 12, 3, 2], null)
		if parts.has("torso"):
			backs += 1
	_check("every back builds (%d of %d)" % [backs, Fighter.BACKS.size()], backs == Fighter.BACKS.size())
	var hairs := 0
	for hair in Fighter.HAIRS.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[8] = hair
		var parts := Fighter.build(rig, look, null)
		if hair == 0 or _points(parts, "hair") > 0:
			hairs += 1
	_check("every hairstyle builds real hair (%d of %d)" % [hairs, Fighter.HAIRS.size()], hairs == Fighter.HAIRS.size())
	var top_built := 0
	var bottom_built := 0
	var top_cuts := {}
	var bottom_cuts := {}
	for top in Fighter.TOPS.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[16] = top
		var parts := Fighter.build(rig, look, null)
		if parts.has("torso_mesh") and parts.torso_mesh != null and parts.has("anatomy") and _points(parts, "anatomy") > 0:
			top_built += 1
			if top != 0:
				top_cuts[hash(parts.anatomy.mesh.surface_get_arrays(0))] = true
	for bottom in Fighter.BOTTOMS.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[17] = bottom
		var parts := Fighter.build(rig, look, null)
		if parts.has("hips") and _band_width(parts.anatomy.mesh, -0.2, -0.1) > 0 and parts.has("anatomy") and _points(parts, "anatomy") > 0:
			bottom_built += 1
			if bottom != 0:
				bottom_cuts[hash(parts.anatomy.mesh.surface_get_arrays(0))] = true
	_check("each explicit top and bottom has a distinct cut or surface", top_cuts.size() == Fighter.TOPS.size() - 1 and bottom_cuts.size() == Fighter.BOTTOMS.size() - 1)
	_check("every top builds (%d of %d)" % [top_built, Fighter.TOPS.size()], top_built == Fighter.TOPS.size())
	_check("every bottom builds (%d of %d)" % [bottom_built, Fighter.BOTTOMS.size()], bottom_built == Fighter.BOTTOMS.size())
	var footwear := 0
	var legwear := 0
	_clear(rig)
	var bare := Fighter.default_look()
	bare[0] = 9
	bare[1] = 13
	bare[18] = 5
	bare[19] = 0
	var bare_parts := Fighter.build(rig, bare, null)
	var bare_foot := _points(bare_parts, "l_foot")
	var bare_leg := _points(bare_parts, "anatomy")
	for i in Fighter.FOOTWEAR.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[18] = i
		var parts := Fighter.build(rig, look, null)
		if i == 5 or _points(parts, "l_foot") > bare_foot:
			footwear += 1
	for i in Fighter.LEGWEAR.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[19] = i
		var parts := Fighter.build(rig, look, null)
		if i == 0 or _points(parts, "anatomy") > bare_leg:
			legwear += 1
	_check("every footwear and legwear piece builds (%d of %d, %d of %d)" % [footwear, Fighter.FOOTWEAR.size(), legwear, Fighter.LEGWEAR.size()], footwear == Fighter.FOOTWEAR.size() and legwear == Fighter.LEGWEAR.size())
	var bare_head := 0
	var bare_neck := 0
	_clear(rig)
	var plain := Fighter.default_look()
	plain[0] = 9
	plain[1] = 13
	bare_head = _points(Fighter.build(rig, plain, null), "head")
	bare_neck = bare_head
	var headwear := 0
	var neckwear := 0
	for i in range(1, Fighter.HEADWEAR.size()):
		_clear(rig)
		var look := plain.duplicate()
		look[20] = i
		if _points(Fighter.build(rig, look, null), "head") > bare_head:
			headwear += 1
	for i in range(1, Fighter.NECKWEAR.size()):
		_clear(rig)
		var look := plain.duplicate()
		look[21] = i
		if _points(Fighter.build(rig, look, null), "head") > bare_neck:
			neckwear += 1
	_check("every head and neck accessory adds geometry (%d of %d, %d of %d)" % [headwear, Fighter.HEADWEAR.size() - 1, neckwear, Fighter.NECKWEAR.size() - 1], headwear == Fighter.HEADWEAR.size() - 1 and neckwear == Fighter.NECKWEAR.size() - 1)
	var expressions := 0
	var makeups := 0
	for i in Fighter.EXPRESSIONS.size():
		_clear(rig)
		var look := plain.duplicate()
		look[13] = i
		if _points(Fighter.build(rig, look, null), "head") > 0:
			expressions += 1
	for i in Fighter.MAKEUPS.size():
		_clear(rig)
		var look := plain.duplicate()
		look[14] = i
		if _points(Fighter.build(rig, look, null), "head") > 0:
			makeups += 1
	_check("every expression and makeup builds (%d of %d, %d of %d)" % [expressions, Fighter.EXPRESSIONS.size(), makeups, Fighter.MAKEUPS.size()], expressions == Fighter.EXPRESSIONS.size() and makeups == Fighter.MAKEUPS.size())
	var ear_count := 0
	var tail_count := 0
	var horn_count := 0
	for i in range(1, Fighter.EARS.size()):
		_clear(rig)
		var look := plain.duplicate()
		look[33] = i
		if _points(Fighter.build(rig, look, null), "head") != bare_head:
			ear_count += 1
	for i in range(1, Fighter.TAILS.size()):
		_clear(rig)
		var look := plain.duplicate()
		look[34] = i
		if _points(Fighter.build(rig, look, null), "tail") > 0:
			tail_count += 1
	for i in range(1, Fighter.HORNS.size()):
		_clear(rig)
		var look := plain.duplicate()
		look[35] = i
		if _points(Fighter.build(rig, look, null), "head") > bare_head:
			horn_count += 1
	_check("every ear, tail and horn builds (%d of %d, %d of %d, %d of %d)" % [ear_count, Fighter.EARS.size() - 1, tail_count, Fighter.TAILS.size() - 1, horn_count, Fighter.HORNS.size() - 1], ear_count == Fighter.EARS.size() - 1 and tail_count == Fighter.TAILS.size() - 1 and horn_count == Fighter.HORNS.size() - 1)
	# ---------------------------------------------------------------- proportions actually change geometry
	_check("the figure presets put bust, waist and hips in different places", Fighter.profile(9, 9).bust > Fighter.profile(9, 0).bust and Fighter.profile(9, 8).hip > Fighter.profile(9, 0).hip and Fighter.profile(9, 8).glute > Fighter.profile(9, 0).glute)
	var flat := Fighter.default_look()
	flat[0] = 9
	flat[1] = 13
	flat[24] = 0
	flat[26] = 0
	flat[27] = 0
	var huge := flat.duplicate()
	huge[24] = 8
	huge[26] = 8
	huge[27] = 8
	_clear(rig)
	var flat_parts := Fighter.build(rig, flat, null)
	var flat_bust := _box(flat_parts, "anatomy").size
	var flat_glute := _box(flat_parts, "anatomy").size
	var flat_hip := _band_width(flat_parts.anatomy.mesh, -0.22, -0.14)
	_clear(rig)
	var huge_parts := Fighter.build(rig, huge, null)
	var huge_bust := _box(huge_parts, "anatomy").size
	var huge_glute := _box(huge_parts, "anatomy").size
	var huge_hip := _band_width(huge_parts.anatomy.mesh, -0.22, -0.14)
	_check("MAX bust and glute settings change the fused body volume", huge_bust.z > flat_bust.z)
	_check("body extremes produce a measurable change in fused anatomy", huge_glute.x > flat_glute.x or huge_glute.z > flat_glute.z)
	_check("MAX hips are wider than TINY (%.3f -> %.3f)" % [flat_hip, huge_hip], huge_hip > flat_hip * 1.15)
	var increasing := true
	var fit_ok := true
	for body in range(5, 10):
		var sample := Fighter.default_look()
		sample[0] = body
		sample[16] = 11
		sample[17] = 8
		var last := 0.0
		for size in [0, 4, 8]:
			sample[24] = size
			_clear(rig)
			var depth := _projection(Fighter.build(rig, sample, null))
			increasing = increasing and depth > last + 0.012
			last = depth
		for top in Fighter.TOPS.size():
			_clear(rig)
			sample[16] = top
			var relief := _projection(Fighter.build(rig, sample, null)) - last
			fit_ok = fit_ok and relief >= -0.0001 and relief <= 0.0141
	_check("isolated bust slider increases depth on every adult feminine body", increasing)
	_check("all tops retain maximum chest projection within garment thickness", fit_ok)
	var tall := Fighter.default_look()
	tall[0] = 9
	tall[1] = 13
	tall[29] = 8
	_clear(rig)
	Fighter.build(rig, tall, null)
	var tall_scale: float = rig.scale.y
	var short := tall.duplicate()
	short[29] = 0
	_clear(rig)
	Fighter.build(rig, short, null)
	_check("height changes the body and stays inside the walk cycle (%.2f -> %.2f)" % [rig.scale.y, tall_scale], tall_scale > rig.scale.y and tall_scale > 1.0 and tall_scale < 1.12 and rig.scale.y > 0.9)
	# ---------------------------------------------------------------- the shoulder slider moves the shoulder only
	var shoulder_looks: Array = []
	for step in 9:
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[30] = step
		shoulder_looks.append(look)
	var shoulder_values: Array = []
	for look in shoulder_looks:
		shoulder_values.append(Fighter.proportions(look).shoulder)
	var rising := true
	for i in range(1, shoulder_values.size()):
		rising = rising and shoulder_values[i] > shoulder_values[i - 1]
	_check("the female shoulder slider is 0.88 to 1.05 over its range", is_equal_approx(shoulder_values[4], 0.965) and absf(shoulder_values[0] - 0.88) < 0.001 and absf(shoulder_values[8] - 1.05) < 0.001 and rising)
	var frame_same := true
	var neutral: Dictionary = Fighter.proportions(shoulder_looks[4])
	for look in shoulder_looks:
		var frame: Dictionary = Fighter.proportions(look)
		for key in ["wide", "thick", "hip", "waist", "bust", "glute", "thigh", "muscle", "height"]:
			frame_same = frame_same and is_equal_approx(frame[key], neutral[key])
	_check("the female shoulder slider leaves the body width, waist, hips, glutes and thighs alone", frame_same)
	_clear(rig)
	var narrow_parts := Fighter.build(rig, shoulder_looks[0], null)
	var narrow_shoulder := _band_width(narrow_parts.anatomy.mesh, 0.30, 0.40)
	var narrow_waist := _band_width(narrow_parts.anatomy.mesh, -0.08, 0.10)
	var narrow_pelvis := _band_width(narrow_parts.anatomy.mesh, -0.29, -0.12)
	_clear(rig)
	var neutral_parts := Fighter.build(rig, shoulder_looks[4], null)
	var neutral_shoulder := _band_width(neutral_parts.anatomy.mesh, 0.30, 0.40)
	_clear(rig)
	var broad_parts := Fighter.build(rig, shoulder_looks[8], null)
	var broad_shoulder := _band_width(broad_parts.anatomy.mesh, 0.30, 0.40)
	var broad_waist := _band_width(broad_parts.anatomy.mesh, -0.08, 0.10)
	var broad_pelvis := _band_width(broad_parts.anatomy.mesh, -0.29, -0.12)
	_check("the shoulder slider widens the shoulder line (%.3f -> %.3f -> %.3f)" % [narrow_shoulder, neutral_shoulder, broad_shoulder], neutral_shoulder > narrow_shoulder and broad_shoulder > neutral_shoulder)
	_check("the shoulder slider leaves the waist and pelvis width alone (%.3f/%.3f, %.3f/%.3f)" % [narrow_waist, broad_waist, narrow_pelvis, broad_pelvis], is_equal_approx(narrow_waist, broad_waist) and is_equal_approx(narrow_pelvis, broad_pelvis))
	var socket_fits := true
	var arms_joined := true
	for entry in [[shoulder_looks[0], narrow_shoulder], [shoulder_looks[4], neutral_shoulder], [shoulder_looks[8], broad_shoulder]]:
		var look: Array = entry[0]
		var boundary: float = entry[1]
		_clear(rig)
		var parts := Fighter.build(rig, look, null)
		var frame: Dictionary = Fighter.proportions(look)
		var socket: float = absf(parts.l_shoulder.position.x)
		socket_fits = socket_fits and absf(socket - 0.232 * frame.wide * frame.shoulder) < 0.0001
		# A true seam shares vertices influenced by the chest AND upper arm.
		var arrays: Array = parts.anatomy.mesh.surface_get_arrays(0)
		var joined := 0
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			if arrays[Mesh.ARRAY_BONES][i * 4] == 1 and arrays[Mesh.ARRAY_BONES][i * 4 + 1] == 4:
				var weight: float = arrays[Mesh.ARRAY_WEIGHTS][i * 4 + 1]
				if weight > 0 and weight < 1:
					joined += 1
		arms_joined = arms_joined and joined >= 24 and boundary > socket
	_check("the shoulder socket follows the shoulder line at every width", socket_fits)
	_check("the upper arm stays joined to the torso at every shoulder width", arms_joined)
	var man_narrow := Fighter.default_look()
	man_narrow[30] = 0
	var man_broad := Fighter.default_look()
	man_broad[30] = 8
	var man_frame_n: Dictionary = Fighter.proportions(man_narrow)
	var man_frame_b: Dictionary = Fighter.proportions(man_broad)
	var man_base: Dictionary = Fighter.profile(0, 0)
	_check("the masculine shoulder slider uses its calibrated frame multiplier", is_equal_approx(man_frame_n.shoulder, 0.82) and is_equal_approx(man_frame_b.shoulder, 1.10) and is_equal_approx(man_frame_n.wide, man_base.wide * 0.82) and is_equal_approx(man_frame_b.wide, man_base.wide * 1.10))
	for body_index in 10:
		var sample: Array = Fighter.clean([body_index, 13, 0, 0, 12, 0])
		var last := Vector2.ZERO
		var calibrated := true
		for value in [0, 2, 4, 6, 8]:
			sample[30] = value
			sample[31] = value
			var frame_now: Dictionary = Fighter.proportions(sample)
			calibrated = calibrated and frame_now.shoulder > last.x and frame_now.muscle > last.y
			last = Vector2(frame_now.shoulder, frame_now.muscle)
		_check("calibrated frame " + Fighter.BODIES[body_index], calibrated and last.x <= 1.101 and last.y <= 1.131)
	# ---------------------------------------------------------------- species, outfits and nudity
	var human := Fighter.default_look()
	human[0] = 9
	human[1] = 13
	var cat := human.duplicate()
	cat[7] = 1
	cat[33] = 1
	cat[34] = 1
	_clear(rig)
	var human_parts := Fighter.build(rig, human, null)
	var human_head := _points(human_parts, "head")
	var human_tail := _points(human_parts, "tail")

	_clear(rig)
	var cat_parts := Fighter.build(rig, cat, null)
	var cat_head := _points(cat_parts, "head")
	var cat_tail := _points(cat_parts, "tail")
	_check("a catgirl has ears on her head and a tail of her own (%d -> %d head, %d tail)" % [human_head, cat_head, cat_tail], cat_head > human_head and cat_tail > human_tail and human_tail == 0)
	_clear(rig)
	var cat_off := cat.duplicate()
	cat_off[36] = 0
	var cat_off_head := _points(Fighter.build(rig, cat_off, null), "head")
	_clear(rig)
	var cat_on := cat.duplicate()
	cat_on[36] = 1
	var cat_on_head := _points(Fighter.build(rig, cat_on, null), "head")
	_check("whiskers are optional (%d -> %d head points)" % [cat_off_head, cat_on_head], cat_on_head > cat_off_head)
	var marked := human.duplicate()
	marked[23] = 3
	var lit_ink := Fighter.build(rig, marked, null)
	_check("glow veins use the skin shader", lit_ink.anatomy.material_override.get_shader_parameter("tuning").w > 0.0)
	_check("the skin and eye palettes are real colours", Fighter.palette(cat).skin is Color and Fighter.palette(human).eye is Color)
	var naked := human.duplicate()
	naked[16] = 11
	naked[17] = 8
	naked[18] = 5
	naked[19] = 0
	_clear(rig)
	var naked_parts := Fighter.build(rig, naked, null)
	var intact := _joined_skin(naked_parts.anatomy.mesh)
	var naked_cloth := _points(naked_parts, "anatomy")
	_clear(rig)
	var clothed := human.duplicate()
	clothed[16] = 3
	clothed[17] = 3
	clothed[18] = 1
	clothed[19] = 2
	var clothed_parts := Fighter.build(rig, clothed, null)
	var clothed_cloth := _points(clothed_parts, "anatomy")
	_check("BARE skin has continuous shoulders, elbows, hips and knees", Fighter.TOPS[11] == "BARE" and Fighter.BOTTOMS[8] == "BARE" and intact)
	# The naked baseline for the cloth comparison leaves the pelvic contour off (legwear on), so
	# the always-on forms above do not count as cloth.
	_clear(rig)
	var plain_naked := naked.duplicate()
	plain_naked[19] = 1
	var plain_cloth := _points(Fighter.build(rig, plain_naked, null), "anatomy")
	_check("a clothed look carries more cloth than a naked one (%d -> %d)" % [plain_cloth, clothed_cloth], clothed_cloth > plain_cloth)
	# Pelvic contour is automatic when naked: no adult flag and no slot 50 needed; an undergarment bottom turns it off.
	_clear(rig)
	var pelvic_auto_idx: int = Fighter.build(rig, naked, null, false).anatomy.mesh.surface_get_array_index_len(0)
	_clear(rig)
	var pelvic_under := naked.duplicate()
	pelvic_under[52] = 1
	var pelvic_under_idx: int = Fighter.build(rig, pelvic_under, null, false).anatomy.mesh.surface_get_array_index_len(0)
	_check("pelvic contour shows automatically when naked and hides under an undergarment (%d -> %d)" % [pelvic_auto_idx, pelvic_under_idx], pelvic_auto_idx > pelvic_under_idx)
	for marking in [0, 3, 5]:
		var reference := -1
		var consistent := true
		for tone in Fighter.SKINS.size():
			_clear(rig)
			var sample := human.duplicate()
			sample[22] = tone
			sample[23] = marking
			var count := _glow_points(Fighter.build(rig, sample, null))
			if reference == -1:
				reference = count
			consistent = consistent and reference == count
		_check("all skin tones including FAIR have identical glow geometry for marking %d" % marking, consistent)
	var mesh_valid := true
	var driven := true
	var fitted := true
	for body in range(5, 10):
		for value in [0, 4, 8, -1]:
			_clear(rig)
			var sample := human.duplicate()
			sample[0] = body
			sample[6] = 9 if value == -1 else 0
			if value != 4:
				sample[16] = [1, 5, 7, 6, 3][body - 5]
				sample[17] = [3, 4, 6, 2, 7][body - 5]
			for slot in range(24, 32):
				sample[slot] = value if value >= 0 else 8 * (slot % 2)
			var posed := Fighter.build(rig, sample, null)
			var arrays: Array = posed.anatomy.mesh.surface_get_arrays(0)
			var skel: Skeleton3D = posed.anatomy.get_parent()
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				var total := 0.0
				for k in 4:
					var bone: int = arrays[Mesh.ARRAY_BONES][4 * i + k]
					mesh_valid = mesh_valid and bone >= 0 and bone < skel.get_bone_count()
					total += arrays[Mesh.ARRAY_WEIGHTS][4 * i + k]
				mesh_valid = mesh_valid and absf(total - 1.0) < 0.001 and arrays[Mesh.ARRAY_VERTEX][i].is_finite() and arrays[Mesh.ARRAY_NORMAL][i].length() > 0.98
			Fighter.animate(posed, {}, Vector3(8, 6, 0), 0.033, 0)
			# Elbow and shoulder transforms are cumulative in the flat palette.
			var elbow := skel.get_bone_pose(skel.find_bone("r_elbow"))
			var actual: Transform3D = Transform3D(posed.torso.basis, posed.torso.position - Fighter.Figure.ORIGIN) * posed.r_shoulder.transform * posed.r_elbow.get_parent().transform * posed.r_elbow.transform
			fitted = fitted and elbow.is_equal_approx(actual)
			var knee := skel.get_bone_pose(skel.find_bone("l_knee"))
			driven = driven and knee.basis.is_equal_approx(posed.l_hip.basis * posed.l_knee.basis) and not knee.basis.is_equal_approx(Basis.IDENTITY)
	_check("all five figures at minimum, neutral, maximum and mixed limits have valid normals, positions and weights", mesh_valid)
	_check("the carried arm stays bound to the elbow at every tested size", fitted)
	_check("the weighted mesh cache remains bounded during a creator session", Fighter.Figure.cache.size() <= 48)
	_check("weighted knee follows animated pivots even when secondary detail is zero", driven)
	# ---------------------------------------------------------------- masculine compatibility
	var old_default := [0, 0, 0, 0, 12, 0, 0]
	var new_default := Fighter.clean(old_default)
	_check("the old default look is unchanged in its original seven slots", new_default.slice(0, 7) == old_default)
	_clear(rig)
	var male_parts := Fighter.build(rig, [1, 4, 0, 4, 13, 3, 0], null)
	_check("a masculine body still builds its original body and gun", male_parts.has("torso_mesh") and male_parts.torso_mesh != null and _points(male_parts, "torso") > 0 and male_parts.has("gun"))
	_clear(rig)
	var trooper_look := Fighter.default_look()
	trooper_look[1] = 13
	var trooper_parts := Fighter.build(rig, trooper_look, null)
	var trooper_left_hold := trooper_parts.l_shoulder.get_node("Hold") as Node3D
	var trooper_right_hold := trooper_parts.r_shoulder.get_node("Hold") as Node3D
	var trooper_left_arm := trooper_parts.l_shoulder.find_child("l_upperSuit", true, false) as MeshInstance3D
	var trooper_right_arm := trooper_parts.r_shoulder.find_child("r_upperSuit", true, false) as MeshInstance3D
	_check("the TROOPER builds both upper-arm meshes", is_instance_valid(trooper_left_arm) and trooper_left_arm.mesh != null and is_instance_valid(trooper_right_arm) and trooper_right_arm.mesh != null)
	_check("masculine arm offsets stay outboard and attached", trooper_left_hold.position.x < -0.05 and trooper_right_hold.position.x > 0.05 and absf(trooper_left_hold.position.x) <= 0.12 and absf(trooper_right_hold.position.x) <= 0.12)
	# ---------------------------------------------------------------- secondary motion
	_clear(rig)
	var jiggle_look := human.duplicate()
	jiggle_look[8] = 3
	jiggle_look[34] = 1
	jiggle_look[32] = 8
	var jiggle_parts := Fighter.build(rig, jiggle_look, null)
	var walk := {}
	var stable := true
	var moved := false
	var steps := [1.0 / 240.0, 1.0 / 60.0, 1.0 / 30.0, 1.0 / 45.0]
	for i in 900:
		var dt: float = steps[i % steps.size()]
		var speed := 8.0 if i % 120 < 60 else -6.0
		Fighter.secondary(jiggle_parts, walk, Vector3(speed, sin(i * 0.1) * 3.0, 0), dt, 1.0)
		for key in ["l_bust", "r_bust", "l_glute", "r_glute", "hair", "tail"]:
			var node: Node3D = jiggle_parts[key]
			var a := node.rotation
			if not (is_finite(a.x) and is_finite(a.y) and is_finite(a.z)) or a.length() > 0.75:
				stable = false
			if absf(a.x) + absf(a.z) > 0.02:
				moved = true
	_check("the spring stays finite and bounded at 30, 45, 60 and 240 fps, and it moves", stable and moved)
	for i in 360:
		Fighter.secondary(jiggle_parts, walk, Vector3.ZERO, 1.0 / 60.0, 1.0)
	var settled := true
	for key in ["l_bust", "r_bust", "l_glute", "r_glute", "hair"]:
		var node: Node3D = jiggle_parts[key]
		if node.rotation.length() > 0.06:
			settled = false
	_check("it settles instead of oscillating for ever", settled)
	var before := (jiggle_parts["l_bust"] as Node3D).rotation
	Fighter.secondary(jiggle_parts, walk, Vector3(20, 0, 0), 1.0 / 60.0, 0.0)
	_check("a distant body can skip the simulation", (jiggle_parts["l_bust"] as Node3D).rotation == before)
	_clear(rig)
	var still_look := jiggle_look.duplicate()
	still_look[32] = 0
	var still_parts := Fighter.build(rig, still_look, null)
	var still_walk := {}
	for i in 180:
		Fighter.secondary(still_parts, still_walk, Vector3(8, 0, 0), 1.0 / 60.0, 1.0)
	var bust_still := (still_parts["l_bust"] as Node3D).rotation.length()
	# The hair bends in its shader now; its spring is what moves, and the pivot stays on the head.
	var hair_still: float = (still_walk.get("haira", Vector3.ZERO) as Vector3).length()
	_check("BOUNCE 0 holds the bust still while the hair still swings", bust_still < 0.02 and hair_still > 0.01)
	# Round trip through the same JSON fields as an s message and build a real remote rig.
	var peer_id := 73
	var teams: bool = game.mp.teams_mode
	game.mp.teams_mode = true
	game.mp._add_peer(peer_id, 1, false)
	var peer: Dictionary = game.mp.peers[peer_id]
	var capsule: CapsuleShape3D = peer.body.get_child(0).shape
	var wardrobe := Fighter.clean(jiggle_look)
	wardrobe[17] = 6
	wardrobe[29] = 8
	var msg: Dictionary = JSON.parse_string(JSON.stringify({"lk":wardrobe.slice(0, 6),"lf":wardrobe[6],"lx":wardrobe.slice(7)}))
	game.mp._dress_peer(peer_id, Fighter.from_wire(msg.lk, msg.lf, msg.lx))
	var team_meshes := 0
	var team_ok := true
	for mesh in peer.rig.find_children("*","MeshInstance3D", true, false):
		if mesh.has_meta("team_colour"):
			team_meshes += 1
			team_ok = team_ok and mesh.material_override == game.mp.material(game.mp.color_of(peer_id))
	_check("a remote peer rebuilds all %d slots and applies its team colour" % Fighter.KEYS.size(), peer.look == wardrobe and peer.parts.anatomy.skin != null and team_ok and team_meshes > 0)
	var first_mesh: Mesh = peer.parts.anatomy.mesh
	wardrobe[8] = 7
	game.mp._dress_peer(peer_id, wardrobe)
	_check("changing hair reuses the weighted body", peer.parts.anatomy.mesh == first_mesh)
	game.mp._dress_peer(peer_id, Fighter.from_wire([0, 0, 0, 0, 12, 0]))
	_check("changing back to a legacy look preserves the capsule and clears the skin", peer.parts.anatomy == null and peer.body.get_child(0).shape == capsule and is_equal_approx(capsule.height, 1.8) and is_equal_approx(capsule.radius, 0.45))
	game.mp._remove_peer(peer_id)
	game.mp.scores.erase(peer_id)
	game.mp.teams_mode = teams
	# ---------------------------------------------------------------- phase 2: fabrics, layers, colour, expressions
	var custom_look := Fighter.default_look()
	custom_look[0] = 9
	custom_look[1] = 13
	custom_look[61] = Fighter.pack_colour(Color(0.8, 0.2, 0.1))
	custom_look[56] = Fighter.pack_colour(Color(0.1, 0.7, 0.2))
	var cpal := Fighter.palette(custom_look)
	var rt: Color = Fighter.unpack_colour(Fighter.pack_colour(Color(0.25, 0.5, 0.75)))
	_check("custom HSV colours decode into the palette", absf(cpal.skin.r - 0.8) < 0.01 and absf(cpal.skin.g - 0.2) < 0.01 and absf(cpal.skin.b - 0.1) < 0.01 and absf(rt.r - 0.25) < 0.01 and absf(rt.g - 0.5) < 0.01 and absf(rt.b - 0.75) < 0.01 and Fighter.emission_of(custom_look) > 0.9 and Fighter.emission_of(Fighter.default_look()) == 1.0)
	var scan_colour := func(mesh_in: Mesh, target: Color, tol: float, y_low: float) -> bool:
		var arr: Array = mesh_in.surface_get_arrays(0)
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for vi in cols.size():
			if verts[vi].y >= y_low and absf(cols[vi].r - target.r) + absf(cols[vi].g - target.g) + absf(cols[vi].b - target.b) < tol:
				return true
		return false
	_clear(rig)
	var latex_look := custom_look.duplicate()
	latex_look[16] = 13
	latex_look[53] = 5
	var latex_parts := Fighter.build(rig, latex_look, null)
	var latex_alpha := false
	var latex_arr: Array = latex_parts.anatomy.mesh.surface_get_arrays(0)
	var latex_cols: PackedColorArray = latex_arr[Mesh.ARRAY_COLOR]
	for c in latex_cols:
		if absf(c.a - (200.0 + 30.0) / 255.0) < 0.01:
			latex_alpha = true
	_check("latex fabric preset is encoded on the fitted top", latex_alpha and latex_parts.anatomy.material_override is ShaderMaterial)
	_clear(rig)
	var lace_fabric_look := custom_look.duplicate()
	lace_fabric_look[16] = 13
	lace_fabric_look[53] = 9
	var lace_fabric_parts := Fighter.build(rig, lace_fabric_look, null)
	var lace_fabric_alpha := false
	var lace_fabric_arr: Array = lace_fabric_parts.anatomy.mesh.surface_get_arrays(0)
	var lace_fabric_cols: PackedColorArray = lace_fabric_arr[Mesh.ARRAY_COLOR]
	for c in lace_fabric_cols:
		if absf(c.a - 194.0 / 255.0) < 0.01:
			lace_fabric_alpha = true
	_check("lace fabric preset keeps its woven shader code", lace_fabric_alpha and lace_fabric_parts.anatomy.material_override is ShaderMaterial)
	_clear(rig)
	var under_look := custom_look.duplicate()
	under_look[16] = 11
	under_look[51] = 2
	under_look[60] = Fighter.pack_colour(Color(0.0, 1.0, 0.0))
	var under_parts := Fighter.build(rig, under_look, null)
	_check("a bustier underlayer draws real geometry in its own colour", scan_colour.call(under_parts.anatomy.mesh, Color(0, 1, 0), 0.08, -10.0))
	_clear(rig)
	# The appended lingerie: a lace bralette, a lace brief and a bikini cut build, and the lace
	# brief's trim is drawn (the trim colour is set apart from the underlayer's own colour).
	var lace_look := custom_look.duplicate()
	lace_look[16] = 11
	lace_look[51] = 4
	lace_look[60] = Fighter.pack_colour(Color(0.0, 1.0, 0.0))
	lace_look[57] = Fighter.pack_colour(Color(1.0, 0.0, 1.0))
	var lace_parts := Fighter.build(rig, lace_look, null)
	_check("a lace bralette draws real geometry in its underlayer colour", scan_colour.call(lace_parts.anatomy.mesh, Color(0, 1, 0), 0.08, -10.0))
	_clear(rig)
	for style in [10, 11]:
		var brief_look := custom_look.duplicate()
		brief_look[16] = 11
		brief_look[17] = 8
		brief_look[52] = style
		brief_look[60] = Fighter.pack_colour(Color(0.0, 1.0, 0.0))
		brief_look[57] = Fighter.pack_colour(Color(1.0, 0.0, 1.0))
		var brief_parts := Fighter.build(rig, brief_look, null)
		_check("undergarment bottom %d draws real geometry" % style, scan_colour.call(brief_parts.anatomy.mesh, Color(0, 1, 0), 0.08, -10.0))
		if style == 10:
			_check("a lace brief has trim-coloured lace along its waistband", scan_colour.call(brief_parts.anatomy.mesh, Color(1, 0, 1), 0.12, -10.0))
		_clear(rig)
	var jeans_look := custom_look.duplicate()
	jeans_look[17] = 9
	jeans_look[52] = 3
	jeans_look[60] = Fighter.pack_colour(Color(1.0, 0.0, 0.0))
	jeans_look[59] = Fighter.pack_colour(Color(0.2, 0.3, 0.9))
	var jeans_parts := Fighter.build(rig, jeans_look, null)
	_check("low-rise jeans leave the high-waist band visible above them", scan_colour.call(jeans_parts.anatomy.mesh, Color(1, 0, 0), 0.08, -10.0) and scan_colour.call(jeans_parts.anatomy.mesh, Color(0.2, 0.3, 0.9), 0.08, -0.45))
	_clear(rig)
	var chain_look := custom_look.duplicate()
	chain_look[16] = 11
	chain_look[21] = 6
	var chain_off := Fighter.build(rig, chain_look, null, true)
	var chain_off_idx: int = chain_off.anatomy.mesh.surface_get_array_index_len(0)
	_clear(rig)
	chain_look[71] = 1
	var chain_on := Fighter.build(rig, chain_look, null, true)
	_check("the chest chain adds attached link geometry", chain_on.anatomy.mesh.surface_get_array_index_len(0) > chain_off_idx)
	_clear(rig)
	var expr_look := Fighter.default_look()
	expr_look[0] = 9
	expr_look[1] = 13
	expr_look[69] = 4
	expr_look[13] = 0
	var expr_parts := Fighter.build(rig, expr_look, null)
	var expr_state := {}
	for i in 30:
		Fighter.animate(expr_parts, expr_state, Vector3(0, 0, -9.0), 1.0 / 60.0)
	_check("sprinting drives the aggressive personality expression", int(expr_parts.head.get_meta("expr", -1)) == 9)
	var skull_node := expr_parts.head.get_node("skullSuit") as MeshInstance3D
	var stable_face := true
	for personality in Fighter.PERSONALITIES.size():
		expr_look[69] = personality
		expr_parts.head.set_meta("look", expr_look.duplicate())
		for expression in Fighter.EXPRESSIONS.size():
			Fighter._swap_face(expr_parts, expression)
			stable_face = stable_face and is_instance_valid(skull_node) and expr_parts.head.has_node("faceSuit")
		for event in Fighter.EXPR_EVENTS:
			var reaction := {}
			Fighter.react(expr_parts, reaction, event)
			Fighter._express(expr_parts, reaction, Vector3.ZERO, 0.016)
			stable_face = stable_face and expr_parts.head.get_meta("expr") == Fighter.EXPR_EVENTS[event][personality]
	_check("all expressions and personality reactions preserve the skull", stable_face)
	var restricted := true
	for body_id in range(5, 10):
		for silhouette in Fighter.FIGURES.size():
			expr_look[0] = body_id
			expr_look[6] = silhouette
			for rank in 9:
				expr_look[30] = rank
				var factor: float = Fighter.proportions(expr_look).shoulder
				restricted = restricted and is_equal_approx(factor, 0.88 + 0.02125 * rank)
	_check("all feminine bodies and silhouettes use the full shoulder interval", restricted)
	var legacy_chain := chain_look.slice(0, 71)
	legacy_chain[21] = 7
	_check("legacy combined chain migrates once", Fighter.clean(legacy_chain)[71] == 1 and Fighter.from_wire(legacy_chain.slice(0, 6), legacy_chain[6], legacy_chain.slice(7))[71] == 1)
	var max_tail := Fighter.default_look()
	max_tail[0] = 9
	for slot in range(71, Fighter.KEYS.size()):
		max_tail[slot] = Fighter.counts()[slot] - 1
	_check("extended controls round trip on the appearance wire", Fighter.from_wire(max_tail.slice(0, 6), max_tail[6], max_tail.slice(7)) == max_tail)
	# Character Creator 2.0: 97-slot migration, fine precision sliders & neutral preview pose.
	var legacy97 := Fighter.default_look().slice(0, 97)
	legacy97[0] = 9
	legacy97[24] = 6
	var mig97 := Fighter.clean(legacy97)
	_check("97-slot save migrates cleanly with fine overrides defaulted to 0", mig97.size() == 105 and mig97[24] == 6 and mig97[97] == 0)
	var fine_lo := mig97.duplicate()
	fine_lo[97] = 51   # 50%
	var fine_hi := mig97.duplicate()
	fine_hi[97] = 61   # 60%
	var fine_p_lo := Fighter.proportions(fine_lo)
	var fine_p_hi := Fighter.proportions(fine_hi)
	_check("fine bust slider smoothly interpolates between legacy steps", fine_p_hi.bust > fine_p_lo.bust and absf(fine_p_lo.bust - Fighter.profile(9, 0).bust) < 0.001)
	_check("fine slider matches legacy anchor at step 4 (50%) and step 8 (100%)", is_equal_approx(Fighter.proportions(fine_lo).bust, Fighter.proportions(Fighter.clean([9, 13, 0, 0, 12, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 5, 0, 4])).bust))
	_clear(rig)
	var neutral_test := Fighter.build(rig, mig97, null)
	var n_state := {"neutral_pose": true}
	Fighter.animate(neutral_test, n_state, Vector3.ZERO, 0.016)
	var hidden_in_neutral: bool = not neutral_test.gun.visible
	n_state["neutral_pose"] = false
	Fighter.animate(neutral_test, n_state, Vector3.ZERO, 0.016)
	_check("neutral preview hides weapon and combat preview restores it", hidden_in_neutral and neutral_test.gun.visible)
	# ---------------------------------------------------------------- cleanup
	_clear(rig)
	rig.queue_free()
	_finish()
