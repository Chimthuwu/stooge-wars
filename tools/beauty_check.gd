extends SceneTree
# The adult female character creator. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/beauty_check.gd
# Proves the schema, migration and wire format, gender and species, every feminine body, figure,
# hairstyle and outfit piece building real geometry, the proportion ranges changing that geometry,
# nudity, the secondary-motion spring staying bounded and settling, height, and the masculine bodies
# still building exactly as they did. It says nothing about how any of it looks (see tools/beauty_shot.gd).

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

func _glow_points(parts: Dictionary) -> int:
	var total := 0
	for key in parts:
		var node = parts[key]
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		for child in node.get_children():
			if child is MeshInstance3D and child.get_meta("team_colour", false) and child.mesh is ArrayMesh:
				var arrays: Array = child.mesh.surface_get_arrays(0)
				if arrays.size() > Mesh.ARRAY_VERTEX:
					total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total

# The widest point of a mesh between two heights, measured across the turn axis. Used to prove that
# the shoulder slider moves the shoulder band and leaves the waist and pelvis alone.
func _band_width(mesh: Mesh, low: float, high: float) -> float:
	var widest := 0.0
	if mesh == null:
		return widest
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point in vertices:
			if point.y >= low and point.y <= high:
				widest = maxf(widest, absf(point.x))
	return widest

func _run() -> void:
	var rig := Node3D.new()
	game.add_child(rig)
	var base := Fighter.default_look()
	# ---------------------------------------------------------------- schema and migration
	_check("a look has a slot for every option (%d)" % Fighter.KEYS.size(), Fighter.KEYS.size() == 37 and Fighter.counts().size() == 37)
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
	for top in Fighter.TOPS.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[16] = top
		var parts := Fighter.build(rig, look, null)
		if parts.has("torso_mesh") and parts.torso_mesh != null and parts.has("anatomy") and _points(parts, "anatomy") > 0:
			top_built += 1
	for bottom in Fighter.BOTTOMS.size():
		_clear(rig)
		var look := Fighter.default_look()
		look[0] = 9
		look[1] = 13
		look[17] = bottom
		var parts := Fighter.build(rig, look, null)
		if parts.has("hips") and _points(parts, "hips") > 0 and parts.has("anatomy") and _points(parts, "anatomy") > 0:
			bottom_built += 1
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
	var bare_leg := _points(bare_parts, "l_hip") + _points(bare_parts, "l_knee")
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
		if i == 0 or _points(parts, "l_hip") + _points(parts, "l_knee") > bare_leg:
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
	var flat_hip := _box(flat_parts, "hips").size
	_clear(rig)
	var huge_parts := Fighter.build(rig, huge, null)
	var huge_bust := _box(huge_parts, "anatomy").size
	var huge_glute := _box(huge_parts, "anatomy").size
	var huge_hip := _box(huge_parts, "hips").size
	_check("MAX bust and glute settings change the fused body volume", huge_bust.z > flat_bust.z)
	_check("body extremes produce a measurable change in fused anatomy", huge_glute.x > flat_glute.x or huge_glute.z > flat_glute.z)
	_check("MAX hips are wider than TINY (%.3f -> %.3f)" % [flat_hip.x, huge_hip.x], huge_hip.x > flat_hip.x * 1.15)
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
	_check("the female shoulder slider is neutral at the middle and 0.90 to 1.10 over its range", is_equal_approx(shoulder_values[4], 1.0) and absf(shoulder_values[0] - 0.90) < 0.001 and absf(shoulder_values[8] - 1.10) < 0.001 and rising)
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
	_check("the shoulder slider widens the shoulder line (%.3f -> %.3f -> %.3f)" % [narrow_shoulder, neutral_shoulder, broad_shoulder], neutral_shoulder > narrow_shoulder and broad_shoulder > narrow_shoulder * 1.15)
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
		# The upper arm has to reach back into the torso's shoulder band, or it hangs beside the body
		# instead of from it.
		var arm := parts.l_shoulder.find_child("l_upperSuit", true, false) as MeshInstance3D
		var arm_box := arm.mesh.get_aabb() if is_instance_valid(arm) else AABB()
		arms_joined = arms_joined and socket + arm_box.position.x < boundary
	_check("the shoulder socket follows the shoulder line at every width", socket_fits)
	_check("the upper arm stays joined to the torso at every shoulder width", arms_joined)
	var man_narrow := Fighter.default_look()
	man_narrow[30] = 0
	var man_broad := Fighter.default_look()
	man_broad[30] = 8
	var man_frame_n: Dictionary = Fighter.proportions(man_narrow)
	var man_frame_b: Dictionary = Fighter.proportions(man_broad)
	var man_base: Dictionary = Fighter.profile(0, 0)
	_check("the masculine shoulder slider keeps its old frame multiplier", is_equal_approx(man_frame_n.shoulder, 0.82) and is_equal_approx(man_frame_b.shoulder, 1.2) and is_equal_approx(man_frame_n.wide, man_base.wide * 0.82) and is_equal_approx(man_frame_b.wide, man_base.wide * 1.2))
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
	var human_glow := _glow_points(human_parts)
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
	_check("standalone glow markings still create lit geometry", _glow_points(Fighter.build(rig, marked, null)) > human_glow)
	_check("the skin and eye palettes are real colours", Fighter.palette(cat).skin is Color and Fighter.palette(human).eye is Color)
	var naked := human.duplicate()
	naked[16] = 11
	naked[17] = 8
	naked[18] = 5
	naked[19] = 0
	_clear(rig)
	var naked_parts := Fighter.build(rig, naked, null)
	var naked_bust := _points(naked_parts, "anatomy")
	var naked_glute := _points(naked_parts, "anatomy")
	var naked_cloth := _points(naked_parts, "torso") + _points(naked_parts, "hips")
	_clear(rig)
	var clothed := human.duplicate()
	clothed[16] = 3
	clothed[17] = 3
	clothed[18] = 1
	clothed[19] = 2
	var clothed_parts := Fighter.build(rig, clothed, null)
	var clothed_cloth := _points(clothed_parts, "torso") + _points(clothed_parts, "hips")
	_check("BARE builds, with bare cups and glutes", Fighter.TOPS[11] == "BARE" and Fighter.BOTTOMS[8] == "BARE" and naked_bust > 0 and naked_glute > 0)
	_check("a clothed look carries more cloth than a naked one (%d -> %d)" % [naked_cloth, clothed_cloth], clothed_cloth > naked_cloth)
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
	var hair_still := (still_parts["hair"] as Node3D).rotation.length()
	_check("BOUNCE 0 holds the bust still while the hair still swings", bust_still < 0.02 and hair_still > 0.01)
	# ---------------------------------------------------------------- cleanup
	_clear(rig)
	rig.queue_free()
	_finish()
