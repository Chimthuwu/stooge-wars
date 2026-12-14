extends SceneTree
# The Jungle city: landing on a jungle platform turns the whole city into a forest, and leaving
# turns it back.
#   godot --headless --path . --script res://tools/jungle_city_check.gd
#
# What it proves (headless: no GPU, so nothing here says how it looks; see tools/city_shot.gd):
#   - landing on a jungle-tagged platform under real physics enters Jungle and the blend rises;
#     landing on a plain one takes it back to nothing; three round trips leave no stale state;
#   - towers in the core, a hall, the transition ring and the railway corridor, in the lowest,
#     a middle and the roof chunk, are built with their trunk, ribs, roots and canopy, and
#     those parts are merged into batches (a handful of multimeshes per chunk);
#   - the same chunk builds the same fingerprint twice and in any order;
#   - a chunk streamed in while jungle is on is drawn at once; one streamed in after leaving is not;
#   - the trees add no collision at all;
#   - a hall's rooms keep their way in clear of the trunk;
#   - the Tree Park is gone, its blocks hold ordinary towers, and its Railgun and health pack
#     are on roofs.
# Exits 1 on any failed check, a failed prerequisite or a timeout. FORCE_FAIL=1 forces a failure.

var game: Node
var w
var frame := 0
var passed := 0
var failed := 0
var stage := "boot"
var stage_frame := 0
var rounds := 0
var jungle_deck
var plain_deck
var jungle_spot := Vector3.ZERO
var jungle_high := 10.0
var plain_spot := Vector3.ZERO
var plain_high := 10.0
var group_count := 0
var spots: Array = []

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT jungle_city_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

# ---------------------------------------------------------------- chunk helpers

func _build(key: Vector3i, forest := true) -> Node3D:
	var chunk := Node3D.new()
	w.add_child(chunk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.SEED, key.x, key.y, key.z])
	w.forest_on = forest
	w.fill_chunk(chunk, Vector3(key) * w.CHUNK, key, rng)
	w.forest_on = true
	w.Batch.merge(chunk)
	return chunk

# Instances per shape, over the merged tree parts in a chunk.
func _parts(chunk: Node3D) -> Dictionary:
	var count := {"cylinder": 0, "taper": 0, "box": 0, "ball": 0, "card": 0, "batches": 0}
	for node in chunk.get_children():
		if node is MultiMeshInstance3D and node.is_in_group("tree_grow"):
			count.batches += 1
			var mesh: Mesh = node.multimesh.mesh
			var kind := "box"
			if mesh is CylinderMesh:
				# A limb tapers; a straight column does not.
				kind = "taper" if not is_equal_approx((mesh as CylinderMesh).top_radius, (mesh as CylinderMesh).bottom_radius) else "cylinder"
			elif mesh is SphereMesh:
				kind = "ball"
			elif mesh is ArrayMesh:
				# The crossed quads of the leaf cards.
				kind = "card"
			count[kind] += node.multimesh.instance_count
	return count

func _fingerprint(chunk: Node3D) -> int:
	var text := ""
	for node in chunk.get_children():
		if node is MultiMeshInstance3D and node.is_in_group("tree_grow"):
			var many: MultiMesh = node.multimesh
			text += "%s:%d:" % [many.mesh.get_class(), many.instance_count]
			for i in many.instance_count:
				var t := many.get_instance_transform(i)
				text += "%.2f,%.2f,%.2f/%.2f;" % [t.origin.x, t.origin.y, t.origin.z, t.basis.get_scale().x]
	return hash(text)

func _collision(chunk: Node3D) -> int:
	var total := 0
	for body in chunk.find_children("*", "CollisionShape3D", true, false):
		total += 1
	return total

func _free(chunk: Node3D) -> void:
	chunk.get_parent().remove_child(chunk)
	chunk.free()

# A tower of each kind, with the chunk rows that matter: the lowest, a middle one, the roof's.
func _towers() -> Dictionary:
	var found := {}
	for x in range(-w.EDGE, w.EDGE + 1):
		for z in range(-w.EDGE, w.EDGE + 1):
			var here: Dictionary = w.tower(x, z)
			if here.top <= 100.0 or here.has("giant") or here.has("landmark") or (x == 0 and z == 0):
				continue
			var ring: int = w._ring(x, z)
			var kind := ""
			if w._rail_block(x, z) and ring > w.CORE:
				kind = "rail corridor"
			elif here.has("hall") and ring <= w.CORE:
				kind = "hall (core)"
			elif ring <= w.CORE:
				kind = "core"
			elif ring > w.CORE and not w._rail_block(x, z):
				kind = "transition ring"
			if kind != "" and not found.has(kind):
				found[kind] = Vector2i(x, z)
	return found

# ---------------------------------------------------------------- static checks

func _static_checks() -> void:
	var towers := _towers()
	print("INFO towers ", towers)
	_check(towers.has("core") and towers.has("hall (core)") and towers.has("transition ring"), "found a core tower, a hall and a transition-ring tower")
	for kind in towers:
		var at: Vector2i = towers[kind]
		var here: Dictionary = w.tower(at.x, at.y)
		var roof_row := int(ceil(here.top / w.CHUNK.y)) - 1
		var rows := [1, roof_row / 2, roof_row]
		var saw_trunk := false
		var saw_roots := false
		var saw_canopy := false
		var batches_ok := true
		for row in rows:
			var key := Vector3i(at.x, maxi(row, 1), at.y)
			var corner: Vector3 = Vector3(key) * w.CHUNK
			var chunk := _build(key)
			var parts := _parts(chunk)
			var upper := minf(corner.y + w.CHUNK.y, here.top - 1.0)
			var opened: bool = w._forest_open(here, key, Vector3(corner.x + w.BLOCK * 0.5, 0, corner.z + w.BLOCK * 0.5), corner.y, upper, corner.y + w.CHUNK.y, w._width_at(here, corner.y))
			if parts.cylinder + parts.taper > 0:
				saw_trunk = true
			if key.y == 1 and parts.taper >= 8:
				saw_roots = true
			if here.top <= corner.y + w.CHUNK.y and parts.card >= 18:
				saw_canopy = true
			if opened:
				_check(parts.cylinder + parts.taper == 0, "%s %s row %d: the rooms and the railway are not walled in by a trunk" % [kind, at, key.y])
			# Bark and leaf card, one material each: a chunk's whole tree is two draw calls, and the
			# ceiling is three so a second shape cannot creep in unnoticed. city_perf measures the cost.
			batches_ok = batches_ok and parts.batches <= 3
			_free(chunk)
		_check(saw_trunk, "%s %s: a trunk in the chunks that are not rooms" % [kind, at])
		_check(saw_roots, "%s %s: buttress roots under the lowest chunk" % [kind, at])
		_check(saw_canopy, "%s %s: a layered canopy over the roof" % [kind, at])
		_check(batches_ok, "%s %s: its tree parts are merged into 3 batches or fewer per chunk" % [kind, at])
	# Determinism: twice, and in another order.
	var at: Vector2i = towers.get("core", Vector2i(1, 1))
	var keys: Array = []
	for row in [1, 2, 3, 4, 5]:
		keys.append(Vector3i(at.x, row, at.y))
	var first := {}
	for key in keys:
		var chunk := _build(key)
		first[key] = _fingerprint(chunk)
		_free(chunk)
	var reversed := keys.duplicate()
	reversed.reverse()
	var same := true
	for key in reversed:
		var chunk := _build(key)
		same = same and first[key] == _fingerprint(chunk)
		_free(chunk)
	_check(same, "the same chunks build the same trees in reverse order")
	var twice := _build(keys[2])
	_check(_fingerprint(twice) == first[keys[2]] and first[keys[2]] != hash(""), "the same chunk builds the same trees twice, and not nothing")
	_free(twice)
	# The trees add no collision.
	var plain := _build(keys[1], false)
	var forest := _build(keys[1], true)
	_check(_collision(plain) == _collision(forest) and _collision(plain) > 0, "trees add no collision (%d shapes either way)" % _collision(plain))
	_check(_parts(plain).batches == 0 and _parts(forest).batches > 0, "with the forest off a chunk holds no tree parts")
	_free(plain)
	_free(forest)

func _streaming_checks() -> void:
	var tree := game.get_tree()
	var at := Vector2i(1, 1)
	var before := tree.get_nodes_in_group("tree_grow").size()
	for i in 3:
		w.Batch.set_look(Vector4(1, 0, 0, 0), Vector3.ONE, tree, Vector4.ZERO)
		var fresh := _build(Vector3i(at.x, 3, at.y))
		var shown := true
		for node in fresh.get_children():
			if node is MultiMeshInstance3D and node.is_in_group("tree_grow") and not node.visible:
				shown = false
		_check(shown and _parts(fresh).batches > 0, "round %d: a chunk streamed in while jungle is on is drawn at once" % (i + 1))
		w.Batch.set_look(Vector4.ZERO, Vector3.ONE, tree, Vector4.ZERO)
		var hidden := true
		for node in tree.get_nodes_in_group("tree_grow"):
			if node.visible:
				hidden = false
		_check(hidden, "round %d: leaving jungle hides every tree part" % (i + 1))
		var late := _build(Vector3i(at.x, 3, at.y))
		var late_hidden := true
		for node in late.get_children():
			if node is MultiMeshInstance3D and node.is_in_group("tree_grow") and node.visible:
				late_hidden = false
		_check(late_hidden, "round %d: a chunk streamed in after leaving stays hidden" % (i + 1))
		_free(fresh)
		_free(late)
	_check(tree.get_nodes_in_group("tree_grow").size() == before, "three round trips leave no extra tree nodes behind (%d)" % before)

func _park_checks() -> void:
	_check(not w.has_method("park_centre") and not w.has_method("_build_park") and not w.has_method("park_route"), "the world has no Tree Park code")
	var constants: Dictionary = w.get_script().get_script_constant_map()
	var park_constants := constants.keys().filter(func(k): return str(k).begins_with("PARK"))
	_check(park_constants.is_empty(), "no PARK constants remain")
	var labels: Array = w.find_children("*", "Label3D", true, false).filter(func(n): return "PARK" in str(n.text).to_upper())
	_check(labels.is_empty(), "no Tree Park label stands in the world")
	var built := 0
	for x in range(3, 5):
		for z in range(-1, 1):
			if w.tower(x, z).top > 0.0:
				built += 1
	_check(built >= 3, "the old park blocks hold ordinary towers again (%d of 4)" % built)
	var rail: Array = w.starter.filter(func(s): return s.kind == "rail" and s.get("fixed", false))
	var health: Array = w.starter.filter(func(s): return s.kind == "health" and s.get("fixed", false))
	_check(rail.size() == 1 and health.size() == 1, "the Railgun and the health pack are still in the world, as fixed rewards")
	for spec in rail + health:
		var bx := floori(spec.pos.x / w.BLOCK)
		var bz := floori(spec.pos.z / w.BLOCK)
		_check(bx >= 3 and bx <= 4 and bz >= -1 and bz <= 0 and absf(spec.pos.y - 1.6 - w.tower(bx, bz).top) < 0.01, "the %s sits on a roof of the old park blocks" % spec.kind)

# ---------------------------------------------------------------- landing (real physics)

# A deck in the loaded chunks with the given fate, wide enough to land on.
func _decks(fate: int) -> Array:
	var found: Array = []
	for chunk in w.chunks.values():
		for piece in chunk.get_children():
			if piece is StaticBody3D and piece.has_meta("fate") and piece.get_meta("fate") == fate and piece.has_meta("deck") \
				and piece.get_meta("deck").y > 2.0 and piece.get_meta("deck").z > 2.0 and piece.global_position.distance_to(w.home) > 70.0 and piece.get_meta("deck").y > 5.0:
				found.append(piece)
	return found

# A jungle deck and a plain one close together, so both stay built while you hop between them.
func _pair() -> Array:
	for jungle in _decks(w.Biomes.JUNGLE):
		for plain in _decks(w.Biomes.PLAIN):
			if jungle.global_position.distance_to(plain.global_position) < 100.0:
				return [jungle, plain]
	return []

func _fates() -> Dictionary:
	var found := {}
	for chunk in w.chunks.values():
		for piece in chunk.get_children():
			if piece is StaticBody3D and piece.has_meta("fate"):
				found[piece.get_meta("fate")] = int(found.get(piece.get_meta("fate"), 0)) + 1
	return found

func _sample(fate: int):
	for chunk in w.chunks.values():
		for piece in chunk.get_children():
			if piece is StaticBody3D and piece.has_meta("fate") and piece.get_meta("fate") == fate:
				return [piece.has_meta("deck"), piece.get_meta("deck", Vector3.ZERO), piece.global_position.distance_to(w.home)]
	return null

func _drop_on(deck, spot: Vector3, high: float) -> void:
	# The chunk can have gone out of range since the hunt found it (the player has moved roofs, and
	# the forest made every chunk dearer to build): stream it back before dropping.
	var at: Vector3 = spot
	if is_instance_valid(deck) and deck.has_meta("deck"):
		at = deck.global_position
		high = deck.get_meta("deck").x
	w._stream(at, 10000)
	game.player.global_position = at + Vector3(0, high + 2.5, 0)
	game.player.velocity = Vector3.ZERO
	game.game_state = "playing"

func _physics_process(_delta: float) -> bool:
	frame += 1
	stage_frame += 1
	if frame > 9000:
		_check(false, "finished within 9000 frames (stuck in stage %s)" % stage)
		_finish()
		return true
	match stage:
		"boot":
			if frame == 2:
				game.mp.bot_count = 0
				game.arena_choice = game.CITY
				game._build_arena()
			elif frame == 4:
				game._start_match()
			elif frame == 60:
				w = game.sky_world
				_check(w != null and w.get_script().resource_path == "res://sky/city_world.gd", "the open world is City to Moon")
				_static_checks()
				_streaming_checks()
				_park_checks()
				stage = "search"
				stage_frame = 0
		"search":
			# Walk the player round the sky until streaming has built a jungle platform and a plain one.
			game.game_state = "paused"
			# Roofs only stand in the band of chunks around you, so the search flies to the height of
			# one tower roof after another, until a jungle roof and a plain one stand close together.
			if spots.is_empty():
				for x in range(-3, 4):
					for z in range(-3, 4):
						var here: Dictionary = w.tower(x, z)
						if here.top > 120.0 and maxi(absi(x), absi(z)) >= 2 and not here.has("giant") and not here.has("landmark"):
							spots.append(Vector3((x + 0.5) * w.BLOCK, here.top + 3.0, (z + 0.5) * w.BLOCK))
			var i := (stage_frame / 120) % spots.size()
			if stage_frame % 120 == 1:
				game.player.global_position = spots[i]
				game.player.velocity = Vector3.ZERO
			if stage_frame % 120 == 119:
				print("INFO search ", stage_frame, " fates=", _fates(), " big jungle=", _decks(w.Biomes.JUNGLE).size(), " big plain=", _decks(w.Biomes.PLAIN).size())
				var pair := _pair()
				if not pair.is_empty():
					jungle_deck = pair[0]
					plain_deck = pair[1]
					jungle_spot = jungle_deck.global_position
					jungle_high = jungle_deck.get_meta("deck").x
					plain_spot = plain_deck.global_position
					plain_high = plain_deck.get_meta("deck").x
					print("INFO landing pair: jungle ", jungle_deck.global_position, " plain ", plain_deck.global_position)
					stage = "to_jungle"
					stage_frame = 0
			if stage_frame > 120 * spots.size() + 60:
				_check(false, "streaming built a jungle platform and a plain platform to land on")
				_finish()
				return true
		"to_jungle":
			if stage_frame == 1:
				_drop_on(jungle_deck, jungle_spot, jungle_high)
			# The blend is eased toward its target by the world's own frame update.
			if w.biome == w.Biomes.JUNGLE and w.look_mix.x > 0.95:
				_check(true, "round %d: landing on a jungle platform enters Jungle (blend %.2f)" % [rounds + 1, w.look_mix.x])
				_check(w.Batch.trees_on, "round %d: the tree parts are switched on" % (rounds + 1))
				stage = "to_plain"
				stage_frame = 0
			elif stage_frame > 700:
				_check(false, "round %d: landing on a jungle platform enters Jungle (biome %d, blend %.2f)" % [rounds + 1, w.biome, w.look_mix.x])
				_finish()
				return true
		"to_plain":
			if stage_frame == 1:
				_drop_on(plain_deck, plain_spot, plain_high)
			if w.biome == w.Biomes.PLAIN and not w.Batch.trees_on:
				_check(true, "round %d: landing on a plain platform returns the city to normal (blend %.3f)" % [rounds + 1, w.look_mix.x])
				_check(w.look_mix.x < 0.01, "round %d: the blend is back to nothing (%.4f)" % [rounds + 1, w.look_mix.x])
				rounds += 1
				if rounds >= 2:
					_finish()
					return true
				stage = "to_jungle"
				stage_frame = 0
			elif stage_frame > 700:
				_check(false, "round %d: landing on a plain platform returns the city to normal (biome %d, blend %.2f)" % [rounds + 1, w.biome, w.look_mix.x])
				_finish()
				return true
	return false
