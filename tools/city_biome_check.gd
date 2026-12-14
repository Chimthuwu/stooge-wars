extends SceneTree
# The city's biome transformation contract (BIOME_TRANSFORMATIONS.md). Strict.
#   godot --headless --path . --script res://tools/city_biome_check.gd
# Proves: City to Moon builds its six special platforms (two psychosis, two hellscape, two jungle)
# on rooftops inside the city, deterministically and from the seeded tower grid; landing on one turns
# the whole world to that biome, with the same blend numbers reaching the walls, the trees and the far
# skyline; and landing back on an ordinary roof restores the plain city. Headless: says nothing about
# how any of it looks.
const Biomes = preload("res://sky/biomes.gd")

var game: Node
var w
var frame := 0
var stage := 0
var stage_frame := 0
var passed := 0
var failed := 0
var platforms: Array = []

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT city_biome_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _next() -> void:
	stage += 1
	stage_frame = 0

func _block_of(pad: Vector3) -> Vector2i:
	return Vector2i(roundi(pad.x / w.BLOCK - 0.5), roundi(pad.z / w.BLOCK - 0.5))

func _pad(kind: int) -> Vector3:
	for entry in platforms:
		if entry[0] == kind:
			return entry[1]
	return Vector3.ZERO

func _land(pad: Vector3) -> void:
	game.player.global_position = pad + Vector3(0, 1.6, 0)
	game.player.velocity = Vector3.ZERO
	game.game_state = "playing"
	w._stream(game.player.global_position, 10000)

# One chunk built the way the world streams it in, before it is merged: the dark cities' parts are
# still plain pieces here, so their places can be read (a merged multimesh keeps no buffer headless).
func _chunk(key: Vector3i) -> Node3D:
	var chunk := Node3D.new()
	w.add_child(chunk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.SEED, key.x, key.y, key.z])
	w.fill_chunk(chunk, Vector3(key) * w.CHUNK, key, rng)
	return chunk

func _drop(chunk: Node3D) -> void:
	chunk.get_parent().remove_child(chunk)
	chunk.free()

# The two dark cities' own parts in a chunk: how many, how many of those are inside the walls (a
# room's marks) and how far the furthest one sits from the tower's middle (a body leaning off true).
func _gear(chunk: Node3D, middle: Vector3, width: float) -> Dictionary:
	var count := 0
	var inside := 0
	var out := 0.0
	for node in chunk.find_children("*", "MeshInstance3D", true, false):
		if not node.material_override in w.Batch.gear:
			continue
		var flat := Vector2(node.position.x - middle.x, node.position.z - middle.z).length()
		count += 1
		if flat < width * 0.5:
			inside += 1
		out = maxf(out, flat)
	return {"count": count, "inside": inside, "out": out}

func _tall_blocks(most: int) -> Array:
	var found: Array = []
	for x in range(-w.EDGE, w.EDGE + 1):
		for z in range(-w.EDGE, w.EDGE + 1):
			var here: Dictionary = w.tower(x, z)
			if here.top <= 400.0 or here.has("hall") or here.has("giant") or here.has("landmark") or (x == 0 and z == 0):
				continue
			found.append(Vector2i(x, z))
	found.sort_custom(func(a, b): return float(w.tower(a.x, a.y).top) > float(w.tower(b.x, b.y).top))
	return found.slice(0, most)

# Psychosis and Hellscape reach inside the halls and bend whole towers, not just their facades and
# roofs: a tower's top mass hangs far out from its own middle while its lower floors are true, and
# every room of a hall is marked inside its walls.
func _marks() -> void:
	var tall := _tall_blocks(8)
	_check("found tall towers to bend (%d)" % tall.size(), tall.size() > 0)
	var bent := 0
	var true_low := 0
	for block in tall:
		var here: Dictionary = w.tower(block.x, block.y)
		var middle := Vector3((block.x + 0.5) * w.BLOCK, 0, (block.y + 0.5) * w.BLOCK)
		var width := float(here.width)
		var roof_row := int(ceil(here.top / w.CHUNK.y)) - 1
		var top := _chunk(Vector3i(block.x, roof_row, block.y))
		var crown := _gear(top, middle, width)
		if crown.count > 0 and crown.out > width:
			bent += 1
		_drop(top)
		var low := _chunk(Vector3i(block.x, maxi(1, roof_row / 5), block.y))
		var foot := _gear(low, middle, width)
		if foot.out <= width * 0.9:
			true_low += 1
		_drop(low)
	_check("the dark cities bend whole towers: %d of %d tops lean more than a width off true" % [bent, tall.size()], bent > 0)
	_check("and their lower floors stay true (%d of %d)" % [true_low, tall.size()], true_low == tall.size())
	# A hall: every room of it carries marks inside the walls.
	var hall := Vector2i.ZERO
	for x in range(-w.EDGE, w.EDGE + 1):
		if hall != Vector2i.ZERO:
			break
		for z in range(-w.EDGE, w.EDGE + 1):
			var here: Dictionary = w.tower(x, z)
			if here.has("hall") and not (x == 0 and z == 0):
				hall = Vector2i(x, z)
				break
	_check("found a hall to look inside", hall != Vector2i.ZERO)
	if hall == Vector2i.ZERO:
		return
	var here: Dictionary = w.tower(hall.x, hall.y)
	var middle := Vector3((hall.x + 0.5) * w.BLOCK, 0, (hall.y + 0.5) * w.BLOCK)
	var rooms := 0
	var marked := 0
	for row in range(int(w.ROOM_FROM / w.CHUNK.y), int(here.top / w.CHUNK.y)):
		var key := Vector3i(hall.x, row, hall.y)
		var corner: Vector3 = Vector3(key) * w.CHUNK
		var upper := minf(corner.y + w.CHUNK.y, float(here.top) - 1.0)
		if w._room_slot(here, key, corner.y, upper, corner.y + w.CHUNK.y, float(here.width)) < 0:
			continue
		var chunk := _chunk(key)
		rooms += 1
		var marks := _gear(chunk, middle, float(here.width))
		if marks.inside > 0:
			marked += 1
		_drop(chunk)
	_check("the hall has rooms to look inside (%d)" % rooms, rooms > 0)
	_check("every room of it is marked inside the walls (%d of %d)" % [marked, rooms], rooms > 0 and marked == rooms)

func _physics_process(_delta: float) -> bool:
	frame += 1
	stage_frame += 1
	if frame > 60 * 240:
		_check("finished in time (stage %d, frame %d)" % [stage, frame], false)
		_finish()
		return true
	if game.warming:
		return false
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
	elif frame == 4:
		game._start_match()
	elif stage == 0 and frame >= 60:
		w = game.sky_world
		_check("the open world is City to Moon", w != null and w.get_script().resource_path == "res://sky/city_world.gd")
		if w == null:
			_finish()
			return true
		platforms = w.special_platforms.duplicate()
		_check("it built six special platforms (%d)" % platforms.size(), platforms.size() == 6)
		var kinds := {}
		for entry in platforms:
			kinds[entry[0]] = kinds.get(entry[0], 0) + 1
		_check("two psychosis, two hellscape, two jungle (%s)" % str(kinds),
			kinds.get(Biomes.PSYCH, 0) == 2 and kinds.get(Biomes.HORROR, 0) == 2 and kinds.get(Biomes.JUNGLE, 0) == 2)
		var inside := true
		var on_roof := true
		var distinct := true
		var stable := true
		var seen: Array = []
		for entry in platforms:
			var at: Vector2i = _block_of(entry[1])
			var here: Dictionary = w.tower(at.x, at.y)
			inside = inside and maxi(absi(at.x), absi(at.y)) <= w.EDGE
			on_roof = on_roof and is_equal_approx(float(here.top) + 1.3, (entry[1] as Vector3).y) \
				and not here.has("hall") and not here.has("giant") and not here.has("landmark")
			distinct = distinct and not at in seen
			seen.append(at)
			stable = stable and is_equal_approx(float(w.tower(at.x, at.y).top), float(here.top))
		_check("every one stands inside the city bounds", inside)
		_check("on a plain tower roof, not a hall or a landmark", on_roof)
		_check("no two on the same block (%s)" % str(seen), distinct)
		_check("the seeded tower grid gives the same tower twice", stable)
		_marks()
		_land(_pad(Biomes.PSYCH))
		_next()
	elif stage == 1 and stage_frame >= 45:
		_check("landing on a psychosis platform turns the city to PSYCHOSIS (biome %d)" % w.biome, w.biome == Biomes.PSYCH)
		_check("the whole look rises into its slot (mixes2.y %.2f)" % w.look_mix2.y, w.look_mix2.y > 0.2)
		var far: Vector4 = w.far_material.get_shader_parameter("mixes2")
		_check("the far skyline is driven by the same numbers (%.2f near, %.2f far)" % [w.look_mix2.y, far.y], absf(far.y - w.look_mix2.y) < 0.25)
		_land(_pad(Biomes.HORROR))
		_next()
	elif stage == 2 and stage_frame >= 45:
		_check("landing on a hellscape platform turns it to HELLSCAPE (biome %d)" % w.biome, w.biome == Biomes.HORROR)
		_check("and that look takes over from the last (mixes2.w %.2f, y %.2f)" % [w.look_mix2.w, w.look_mix2.y], w.look_mix2.w > 0.2 and w.look_mix2.y <= w.look_mix2.w)
		_land(_pad(Biomes.JUNGLE))
		_next()
	elif stage == 3 and stage_frame >= 45:
		_check("landing on a jungle platform grows the forest (biome %d, jungle %.2f)" % [w.biome, w.look_mix.x], w.biome == Biomes.JUNGLE and w.look_mix.x > 0.2)
		var life = w.get("life")
		_check("the jungle brings its life out (birds %d, monkeys %d)" % [life.perched.visible_instance_count if life else -1, life.monkeys.visible_instance_count if life else -1],
			life != null and life.shown and life.flock.visible_instance_count > 0 and life.perched.visible_instance_count > 0)
		_check("and the highway traffic has become animals (herd %s)" % str(w.highways.herd), w.highways != null and w.highways.herd)
		# Back to the plain city: the home roof is never a biome platform.
		game.player.global_position = Vector3(22.0, w.HOME_HEIGHT + 1.5, 22.0)
		game.player.velocity = Vector3.ZERO
		game.game_state = "playing"
		w._stream(game.player.global_position, 10000)
		_next()
	elif stage == 4 and stage_frame >= 200:
		_check("landing on an ordinary roof restores the plain city (biome %d)" % w.biome, w.biome == Biomes.PLAIN)
		_check("and the look drains back out (mixes %.2f, mixes2 %.2f)" % [w.look_mix.length(), w.look_mix2.length()], w.look_mix.length() < 0.05 and w.look_mix2.length() < 0.05)
		var life = w.get("life")
		_check("the forest's life is gone again (birds %d, herd %s)" % [life.perched.visible_instance_count if life else -1, str(w.highways.herd)],
			life != null and not life.shown and life.perched.visible_instance_count == 0 and not w.highways.herd)
		_finish()
		return true
	return false
