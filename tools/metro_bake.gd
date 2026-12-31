extends SceneTree
# Turns a finished district into tiles the big city can load as you walk (metro/city.gd): everything
# drawn in a 64 m square merged by material, its small things apart so they can go first, a plain
# version for far off, everything solid in one body, and lists of its people, lamps and signs.
#   godot --screen 1 --path . --script res://tools/metro_bake.gd -- <district> [tx,tz]
# It needs a window: without a renderer batched things have no places.
const Plan := preload("res://metro/plan.gd")
const OUT := "res://metro/tiles/"
const MATS := "res://metro/mat/"
const SMALL := 2.4           # metres: anything whose longest side is under this is not seen from down the street
const TINY := 0.75          # and under this, not from across the road
const FAR := 5.5             # and only what is longer than this is there from across the city
var game
var id := ""
var spec: Dictionary
var offset := Vector3.ZERO
var tiles := {}              # Vector2i -> Tile
var solids := {}             # Vector2i -> PackedVector3Array
var mats := {}               # Material -> [key, colour, takes vertex colours]
var made := {}               # key -> Material
var cooked := {}             # [mesh, surface] -> expanded arrays
var textures := {}
var heavy := {}              # what the triangles are, for when a district comes out too big

class Bucket:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
class Tile:
	var near := {}
	var small := {}
	var tiny := {}
	var far := {}
	var people: Array = []
	var lamps: Array = []
	var signs: Array = []

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	id = OS.get_cmdline_user_args()[0]
	for dir in [OUT + id, MATS + "tex"]: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var top: Node3D
	var sound = Plan.HORROR.find_key(id)      # the horror of a quarter lies where the quarter does
	if Plan.DISTRICTS.has(sound if sound else id):
		spec = Plan.DISTRICTS[sound if sound else id].duplicate()
		offset = spec.at
	if spec.get("living", false):
		# Fogbound and the bayou as they were, straight from their own script.
		var streets = load("res://vault/streets.gd")
		streets.living = sound == null
		streets.unfenced = true
		var s = load("res://arena_site.gd").new()
		top = Node3D.new()
		root.add_child(top)
		s.root = top
		load("res://vault/hogpocalypse.gd").build(s)
		if streets.living:
			var works = load("res://vault/fogbound_works.gd")
			var yard = load("res://yard_kit.gd").new(top, 1409, 1.0)
			for i in works.HOMES.size(): works._house(yard, i)
			works._boatyard(yard)
			yard.commit()
		if sound: load("res://vault/hog_quarters.gd").dress(top, s, sound)
		streets.living = false
		streets.unfenced = false
		spec["info"] = {"pickups": s.pickups, "weapon_spots": s.spots, "nav_nodes": s.nav, "nav_edges": s.edges, "spawn_points": []}
		for i in 3: await process_frame
	elif not spec.is_empty():
		game = load("res://Main.tscn").instantiate()
		game.menu_city = false
		root.add_child(game)
		await process_frame
		while game.warming: await process_frame
		game.mp.bot_count = 0
		game.arena_choice = spec.map
		game._build_arena()
		for i in 3: await process_frame
		top = game.arena_root
	elif id in Plan.RUINS: top = await _ruined()
	elif Plan.GILD.has(id): top = await _gilded(Plan.GILD[id])
	else:
		top = Node3D.new()
		root.add_child(top)
		var fabric = load("res://metro/fabric.gd")
		if fabric == null or not fabric.can_instantiate():
			print("BAKE FAILED ", id)
			quit(1)
			return
		spec = fabric.raise(top, id)
		offset = Vector3.ZERO
		for i in 3: await process_frame
	print("INFO built ", Time.get_ticks_msec())
	_walk(top)
	print("INFO gathered ", Time.get_ticks_msec(), " tiles ", tiles.size(), " mats ", made.size())
	for old in DirAccess.get_files_at(OUT + id): DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + id + "/" + old))
	var sum := [0, 0, 0, 0, 0, 0]
	for key: Vector2i in tiles: _save(key, sum)
	for key: Vector2i in solids:
		if not tiles.has(key):
			tiles[key] = Tile.new()
			_save(key, sum)
	_facts()
	var most: Array = heavy.keys()
	most.sort_custom(func(a, b): return heavy[a] > heavy[b])
	for what in most.slice(0, 14): print("INFO heavy %d %s" % [heavy[what], what])
	print("BAKE %s tiles=%d near=%d small=%d far=%d solid=%d people=%d lamps=%d mats=%d ms=%d" % [id, tiles.size(), sum[0], sum[1], sum[2], sum[3], sum[4], sum[5], made.size(), Time.get_ticks_msec()])
	quit()

# The ruin of a quarter: the quarter is raised for its walls and doors, thrown away, and the ruin drawn
# among what the finished tiles have standing there.
func _ruined() -> Node3D:
	var script = load("res://metro/ruin.gd")
	var fabric = load("res://metro/fabric.gd")
	var top := Node3D.new()
	root.add_child(top)
	var s = load("res://arena_site.gd").new()
	s.root = top
	var models = load("res://vault/neon_kit.gd").new(top)
	var crowd = load("res://civilians.gd").new()
	top.add_child(crowd)
	var ghost = null
	if script.ZONES[id].of == "hobb":      # its own horror, where it was before there was a city round it
		ghost = load("res://vault/hog_ghost.gd").new(top, 6661)
		ghost.area = script.ZONES[id].area
		ghost.setup(s, models, crowd)
	fabric.ghost = ghost
	var away := Node3D.new()
	root.add_child(away)
	fabric.raise(away, script.ZONES[id].of)
	var living = fabric.last
	fabric.ghost = null
	away.free()
	if ghost:
		ghost.at(0, 0, 0)
		ghost.commit()
	var ground := StaticBody3D.new()
	root.add_child(ground)
	for part in Plan.NEW:
		var facts: Dictionary = load("res://metro/%s_facts.res" % part).get_meta("facts")
		for row: Array in facts.tiles:
			if not row[1] or not script.ZONES[id].area.grow(80.0).has_point(Vector2(row[0]) * Plan.TILE): continue
			var shape := CollisionShape3D.new()
			shape.shape = load("%s%s/solid_%d_%d.res" % [OUT, part, row[0].x, row[0].y])
			ground.add_child(shape)
	for i in 4: await physics_frame
	var k = load("res://vault/hog_kit.gd").new(top, 6661)
	k.setup(s, models, crowd)
	var ruin = script.new()
	ruin.setup(k, living, root.get_world_3d().direct_space_state, id)
	ruin.build()
	k.at(0, 0, 0)
	k.commit()
	models.commit()
	load("res://vault/redline_city.gd")._pools(s, k.pools)
	for i in 4: await physics_frame
	spec = {"crop": [-9000.0, 9000.0, -9000.0, 9000.0], "drop": [], "info": ruin.paths()}
	print("INFO ruin ", ruin.count)
	return top

# A finished district's own tiles stand there solid, and what the city adds is found room among them.
func _gilded(of: String) -> Node3D:
	var fabric = load("res://metro/fabric.gd")
	var top := Node3D.new()
	root.add_child(top)
	var s = load("res://arena_site.gd").new()
	s.root = top
	var models = load("res://vault/neon_kit.gd").new(top)
	models.prop_shade = Vector3(0.96, 0.94, 0.90)
	var crowd = load("res://civilians.gd").new()
	crowd.name = "People"
	top.add_child(crowd)
	var facts: Dictionary = load("res://metro/%s_facts.res" % of).get_meta("facts")
	var ground := StaticBody3D.new()
	root.add_child(ground)
	ground.position = facts.at
	for row: Array in facts.tiles:
		if not row[1]: continue
		var shape := CollisionShape3D.new()
		shape.shape = load("%s%s/solid_%d_%d.res" % [OUT, of, row[0].x, row[0].y])
		ground.add_child(shape)
	for i in 4: await physics_frame
	var k = load("res://metro/street_kit.gd").new(top, 20260 + hash(id) % 1000)
	k.setup(s, models, crowd)
	fabric._dress_ground(k)
	var gild = load("res://metro/gild.gd").new()
	gild.setup(k, root.get_world_3d().direct_space_state, of, facts)
	gild.build()
	k.commit()
	models.commit()
	load("res://vault/redline_city.gd")._pools(s, k.pools)
	for i in 3: await process_frame
	spec = {"crop": [-9000.0, 9000.0, -9000.0, 9000.0], "drop": [], "info": {}}
	print("INFO gild ", gild.count)
	return top

# Where things start, what lies about, and where the parked cars and traffic go.
func _facts() -> void:
	var info: Dictionary = game.arena_info if game else spec.get("info", {})
	var rows: Array = []
	for key: Vector2i in tiles: rows.append([key, solids.has(key), FileAccess.file_exists("%s%s/far_%d_%d.res" % [OUT, id, key.x, key.y])])
	var out := {"at": offset, "tiles": rows, "mats": made.keys()}
	for key in ["pickups", "vehicle_spawns", "weapon_spots", "spawn_points", "nav_nodes", "nav_edges", "civil_traffic", "stairs"]:
		if info.has(key): out[key] = info[key]
	var res := Resource.new()
	res.set_meta("facts", out)
	ResourceSaver.save(res, "res://metro/%s_facts.res" % id, ResourceSaver.FLAG_COMPRESS)

# ---------------------------------------------------------------- what counts

const NOT_THESE := ["Watchers", "Horizon", "DistrictWeather", "Vehicles", "CivilTraffic", "Surfaces", "ShadowFog", "Destruction", "LowlineMetro", "Metro", "Playground", "Dome", "Skyline"]
func _skip(node: Node) -> bool:
	if node is CharacterBody3D or node is RigidBody3D or node is Skeleton3D or node is Area3D or node is SubViewport or node is CPUParticles3D or node is GPUParticles3D: return true
	var label := str(node.name)
	if label == "Skyline" and offset == Plan.DISTRICTS.kickflip.at: return false      # its viaduct is in there
	return label in NOT_THESE or label.begins_with("Railway_") or label.begins_with("Pickup") or node.has_meta("backdrop")

func _kept(at: Vector3) -> bool:
	var c: Array = spec.crop
	if at.x < c[0] or at.x > c[1] or at.z < c[2] or at.z > c[3]: return false
	for box: AABB in spec.drop:
		if box.has_point(at): return false
	return true

# The old map is lit from its own sky; here its ground would be black.
func key_dim(key: String) -> bool: return key != "glow"

func _tile(at: Vector3) -> Tile:
	var key := Plan.tile_of(at + offset)
	if not tiles.has(key): tiles[key] = Tile.new()
	return tiles[key]

func _walk(node: Node) -> void:
	if node.is_in_group("civilians"):
		_people(node)
		return
	if _skip(node): return
	if node is Node3D and not node.visible: return
	if node is Label3D: _sign(node)
	elif node is GeometryInstance3D and node.visibility_range_begin <= 0.0:
		var fine: bool = node.visibility_range_end > 0.0 and node.visibility_range_end < 130.0
		if node is MeshInstance3D and node.mesh and not node.skin: _mesh(node, node.mesh, node.global_transform, null, fine)
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh and node.multimesh.transform_format == MultiMesh.TRANSFORM_3D:
			var many: MultiMesh = node.multimesh
			for i in (many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count):
				_mesh(node, many.mesh, node.global_transform * many.get_instance_transform(i), many.get_instance_color(i) if many.use_colors else null, fine)
	elif node is Light3D and not node is DirectionalLight3D and _kept(node.global_position):
		_tile(node.global_position).lamps.append([node.global_position + offset, node.light_color, node.light_energy, node.omni_range if node is OmniLight3D else node.spot_range * 0.7])
	elif node is CollisionShape3D and not node.disabled and node.shape and node.get_parent() is CollisionObject3D and node.get_parent().collision_layer & 1: _shape(node)
	for child in node.get_children(): _walk(child)

func _people(crowd: Node) -> void:
	for p in crowd.people:
		if not _kept(p.global_position) or not p.has_meta("look"): continue
		var at: Vector3 = crowd.global_position + p.home
		var who := {"role": p.role, "look": p.get_meta("look"), "at": at, "yaw": p.facing, "extra": {"a": p.a, "b": p.b, "offset": p.offset, "speed": p.speed, "hours": p.hours, "fair": p.fair}}
		if p.role == "commute": continue
		# The district brought its own crowd; a second one halves the frame rate.
		if Plan.GILD.has(id) and posmod(hash(Vector3i(p.home * 10.0)), 6): continue
		if p.has_meta("sit"): who["sit"] = p.get_meta("sit")
		_tile(at).people.append(who)

func _sign(label: Label3D) -> void:
	var high := label.pixel_size * label.font_size
	if label.text.strip_edges().is_empty() or high < 0.12 or not _kept(label.global_position): return
	_tile(label.global_position).signs.append({"text": label.text, "at": label.global_transform, "px": label.pixel_size, "font": label.font_size, "colour": label.modulate, "outline": label.outline_size, "rim": label.outline_modulate, "both": label.double_sided, "shaded": label.shaded, "wide": label.width, "wrap": label.autowrap_mode, "face": label.font.resource_path if label.font else "", "align": label.horizontal_alignment, "lines": label.line_spacing, "reach": clampf(30.0 + high * 60.0, 34.0, 130.0)})

# ---------------------------------------------------------------- what is drawn

func _mesh(node: GeometryInstance3D, mesh: Mesh, where: Transform3D, tint, fine: bool) -> void:
	var box := where * mesh.get_aabb()
	var c: Array = spec.crop
	if box.end.x < c[0] or box.position.x > c[1] or box.end.z < c[2] or box.position.z > c[3]: return
	var wide := maxf(box.size.x, box.size.z)
	var split := wide > 40.0
	if not split and not _kept(box.get_center()): return
	var long := maxf(wide, box.size.y)
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var material: Material = node.material_override
		if not material and node is MeshInstance3D: material = node.get_surface_override_material(s)
		if not material: material = mesh.surface_get_material(s)
		if not mats.has(material): mats[material] = _plain(material)
		var plain: Array = mats[material]
		if plain.is_empty(): continue
		var got := _cook(mesh, s, material)
		if got.v.is_empty(): continue
		if not fine and long >= SMALL:
			var what := "%s/%s end=%d at %s of %d %s" % [str(node.get_parent().name).rstrip("0123456789"), str(node.name).rstrip("0123456789"), node.visibility_range_end, Vector3i(box.get_center()), got.v.size() / 3, key_of(material)]
			heavy[what] = int(heavy.get(what, 0)) + got.v.size() / 3
		var v: PackedVector3Array = where * got.v
		var turn := Transform3D(where.basis.inverse().transposed(), Vector3.ZERO)
		var n: PackedVector3Array = turn * got.n
		if where.basis.determinant() < 0.0: _turn_over(v, n)
		var paint: Color = plain[1]
		if tint != null and plain[2]: paint *= tint
		if Plan.HORROR.values().has(id) and key_dim(plain[0]): paint = Color(paint.r * 1.5, paint.g * 1.45, paint.b * 1.4, paint.a)
		var colours: PackedColorArray
		if plain[2] and not got.c.is_empty():
			colours = got.c
			if paint != Color.WHITE:
				colours = colours.duplicate()
				for i in colours.size(): colours[i] *= paint
		else:
			colours = PackedColorArray()
			colours.resize(v.size())
			colours.fill(paint)
		var key: String = plain[0]
		var u2: PackedVector2Array = got.u2
		if key == "glow":
			u2 = PackedVector2Array()
			u2.resize(v.size())
			u2.fill(plain[3])
		if not fine and long > SMALL and (split or v.size() > 6000): _sift(key, v, n, colours, got.u, u2)
		else:
			var tile := _tile(box.get_center())
			_pour((tile.tiny if long < TINY else tile.small if fine or long < SMALL else tile.near), key, v, n, colours, got.u, u2)
			if long > FAR and not fine: _pour(tile.far, key, v, n, colours, got.u, u2)

# Many things already joined into one mesh: taken apart again where one stops and the next begins, so
# that the crockery can go before the building it stands in.
func _sift(key: String, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, u2: PackedVector2Array) -> void:
	var from := 0
	var lo := v[0]
	var hi := v[0]
	var count := v.size() - v.size() % 3
	for i in range(0, count + 1, 3):
		var ends := i == count
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		if not ends:
			a = v[i].min(v[i + 1]).min(v[i + 2])
			b = v[i].max(v[i + 1]).max(v[i + 2])
			ends = a.x > hi.x + 0.02 or a.y > hi.y + 0.02 or a.z > hi.z + 0.02 or b.x < lo.x - 0.02 or b.y < lo.y - 0.02 or b.z < lo.z - 0.02
		if ends and i > from:
			var mid := (lo + hi) * 0.5
			var size := hi - lo
			var long := maxf(size.x, maxf(size.y, size.z))
			if maxf(size.x, size.z) > 40.0: _split(key, v.slice(from, i), n.slice(from, i), c.slice(from, i), u.slice(from, i), u2.slice(from, i), false)
			elif _kept(mid):
				var tile := _tile(mid)
				var part := [v.slice(from, i), n.slice(from, i), c.slice(from, i), u.slice(from, i), u2.slice(from, i)]
				_pour((tile.tiny if long < TINY else tile.small if long < SMALL else tile.near), key, part[0], part[1], part[2], part[3], part[4])
				if long > FAR: _pour(tile.far, key, part[0], part[1], part[2], part[3], part[4])
			from = i
			lo = a
			hi = b
		elif i < count:
			lo = lo.min(a)
			hi = hi.max(b)

func key_of(m: Material) -> String:
	return (m.shader.resource_path if m is ShaderMaterial and m.shader else m.albedo_texture.resource_path if m is BaseMaterial3D and m.albedo_texture else m.get_class() if m else "") as String

func _turn_over(v: PackedVector3Array, n: PackedVector3Array) -> void:
	for i in range(0, v.size() - 2, 3):
		var a := v[i + 1]
		v[i + 1] = v[i + 2]
		v[i + 2] = a
		a = n[i + 1]
		n[i + 1] = n[i + 2]
		n[i + 2] = a

func _pour(into: Dictionary, key: String, v, n, c, u, u2) -> void:
	if not into.has(key): into[key] = Bucket.new()
	var b: Bucket = into[key]
	b.v.append_array(v)
	b.n.append_array(n)
	b.c.append_array(c)
	b.u.append_array(u)
	b.u2.append_array(u2)

# Something longer than half a street: each triangle to the tile it lies in, long ones cut first.
func _split(key: String, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, u2: PackedVector2Array, fine: bool) -> void:
	for i in range(0, v.size() - 2, 3):
		var todo: Array = _clip([[v[i], n[i], c[i], u[i], u2[i]], [v[i + 1], n[i + 1], c[i + 1], u[i + 1], u2[i + 1]], [v[i + 2], n[i + 2], c[i + 2], u[i + 2], u2[i + 2]]])
		while not todo.is_empty():
			var t: Array = todo.pop_back()
			var longest := 0.0
			var at := 0
			for k in 3:
				var l := Vector2(t[k][0].x - t[(k + 1) % 3][0].x, t[k][0].z - t[(k + 1) % 3][0].z).length()
				if l > longest:
					longest = l
					at = k
			var mid: Vector3 = (t[0][0] + t[1][0] + t[2][0]) / 3.0
			if longest > 24.0 and (longest > 60.0 or not _same(t)):
				var a: Array = t[at]
				var b: Array = t[(at + 1) % 3]
				var o: Array = t[(at + 2) % 3]
				var m: Array = []
				for k in 5: m.append(a[k].lerp(b[k], 0.5))
				todo.append([a, m, o])
				todo.append([m, b, o])
				continue
			if not _kept(mid): continue
			var tile := _tile(mid)
			for into: Dictionary in [tile.small if fine else tile.near, tile.far]:
				if fine and into == tile.far: continue
				if not into.has(key): into[key] = Bucket.new()
				var bucket: Bucket = into[key]
				for p in t:
					bucket.v.append(p[0])
					bucket.n.append(p[1])
					bucket.c.append(p[2])
					bucket.u.append(p[3])
					bucket.u2.append(p[4])

# What is left of a triangle inside the crop, as triangles: the edge of a district is a straight cut.
func _clip(t: Array) -> Array:
	var c: Array = spec.crop
	var inside := true
	for p in t: inside = inside and p[0].x >= c[0] and p[0].x <= c[1] and p[0].z >= c[2] and p[0].z <= c[3]
	if inside: return [t]
	var ring := t
	for side in 4:
		var axis := 0 if side < 2 else 2
		var way := 1.0 if side % 2 == 0 else -1.0
		var edge: float = c[side]
		var next: Array = []
		for k in ring.size():
			var a: Array = ring[k]
			var b: Array = ring[(k + 1) % ring.size()]
			var da: float = (a[0][axis] - edge) * way
			var db: float = (b[0][axis] - edge) * way
			if da >= 0.0: next.append(a)
			if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
				var m: Array = []
				for q in a.size(): m.append(a[q].lerp(b[q], da / (da - db)))
				next.append(m)
		ring = next
		if ring.size() < 3: return []
	var out: Array = []
	for k in range(1, ring.size() - 1): out.append([ring[0], ring[k], ring[k + 1]])
	return out

func _same(t: Array) -> bool:
	var a := Plan.tile_of(t[0][0] + offset)
	return a == Plan.tile_of(t[1][0] + offset) and a == Plan.tile_of(t[2][0] + offset)

func _cook(mesh: Mesh, s: int, material: Material) -> Bucket:
	var key := [mesh, s]
	if cooked.has(key): return cooked[key]
	var out := Bucket.new()
	cooked[key] = out
	var arrays := mesh.surface_get_arrays(s)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if v.is_empty(): return out
	var n = arrays[Mesh.ARRAY_NORMAL]
	var c = arrays[Mesh.ARRAY_COLOR]
	var u = arrays[Mesh.ARRAY_TEX_UV]
	var u2 = arrays[Mesh.ARRAY_TEX_UV2]
	var index = arrays[Mesh.ARRAY_INDEX]
	var srgb: bool = material is BaseMaterial3D and material.vertex_color_is_srgb
	if index == null or index.is_empty():
		index = PackedInt32Array(range(v.size()))
	var has_c: bool = c != null and c.size() == v.size()
	var has_n: bool = n != null and n.size() == v.size()
	var has_u: bool = u != null and u.size() == v.size()
	var has_u2: bool = u2 != null and u2.size() == v.size()
	out.v.resize(index.size())
	out.n.resize(index.size())
	out.u.resize(index.size())
	out.u2.resize(index.size())
	if has_c: out.c.resize(index.size())
	for i in index.size():
		var k: int = index[i]
		out.v[i] = v[k]
		out.n[i] = n[k] if has_n else Vector3.UP
		if has_u: out.u[i] = u[k]
		if has_u2: out.u2[i] = u2[k]
		if has_c: out.c[i] = c[k].srgb_to_linear() if srgb else c[k]
	return out

# [key, colour painted into the vertices, whether vertex colours count]. Materials that differ only by
# colour become one. Things that glow keep their own strength, because the hour turns them up and down.
func _plain(material: Material) -> Array:
	if material is BaseMaterial3D:
		var m: BaseMaterial3D = material
		var tex := _texture(m.albedo_texture)
		if m.albedo_texture and not tex: return []
		var bump := _texture(m.normal_texture) if m.normal_enabled and tex else null
		var lit := m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		var glows: bool = m.emission_enabled and m.emission_energy_multiplier * m.emission.get_luminance() > 0.06
		var lamp: bool = m.has_meta("street_light")
		var shine := _texture(m.emission_texture) if glows else null
		if glows and lit and not tex and not shine and not lamp and m.transparency == 0:
			if not made.has("glow"):
				var one := ShaderMaterial.new()
				one.shader = load("res://metro/glow.gdshader")
				made["glow"] = _keep(one, "glow")
			var most := maxf(m.emission.get_luminance(), 0.02)
			return ["glow", m.emission.srgb_to_linear(), false, Vector2(m.emission_energy_multiplier, clampf(m.albedo_color.get_luminance() / most, 0.0, 1.0))]
		var parts: Array = [lit, m.transparency, snappedf(m.roughness, 0.34), snappedf(m.metallic, 0.5), tex.resource_path if tex else "", bump.resource_path if bump else "", m.uv1_scale if tex else Vector3.ONE, m.uv1_offset if tex else Vector3.ZERO, m.uv1_triplanar, m.uv1_world_triplanar, m.cull_mode, m.blend_mode, m.texture_filter if tex else 0]
		if glows: parts.append_array([m.emission.to_html(), snappedf(m.emission_energy_multiplier, 0.25), shine.resource_path if shine else "", lamp])
		var key := "p" + str(parts).md5_text().left(14)
		if not made.has(key):
			var out := StandardMaterial3D.new()
			out.vertex_color_use_as_albedo = true
			out.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
			for prop in ["transparency", "alpha_scissor_threshold", "cull_mode", "blend_mode", "normal_scale", "uv1_scale", "uv1_offset", "uv1_triplanar", "uv1_world_triplanar", "uv1_triplanar_sharpness", "texture_filter", "disable_fog", "metallic_specular"]: out.set(prop, m.get(prop))
			out.roughness = snappedf(m.roughness, 0.34)
			out.metallic = minf(snappedf(m.metallic, 0.5), 0.5)
			out.albedo_texture = tex
			if bump:
				out.normal_enabled = true
				out.normal_texture = bump
			if glows:
				out.emission_enabled = true
				out.emission = m.emission
				out.emission_texture = shine
				out.emission_operator = m.emission_operator
				out.emission_energy_multiplier = snappedf(m.emission_energy_multiplier, 0.25)
			if lamp: out.set_meta("street_light", true)
			made[key] = _keep(out, key)
		return [key, m.albedo_color.srgb_to_linear(), m.vertex_color_use_as_albedo]
	if material is ShaderMaterial and material.shader:
		var parts: Array = [material.shader.resource_path if material.shader.resource_path else material.shader.code.md5_text()]
		var values := {}
		for u in material.shader.get_shader_uniform_list():
			var value = material.get_shader_parameter(u.name)
			if value is Texture2D: value = _texture(value)
			if value == null: continue
			values[u.name] = value
			parts.append([u.name, value.resource_path if value is Resource else value])
		var home: bool = material.shader.code.contains("MAP_ORIGIN")
		if home: parts.append(id)
		var key := "s" + str(parts).md5_text().left(14)
		if not made.has(key):
			var out := ShaderMaterial.new()
			out.shader = material.shader
			if home: out.shader = _at_home(material.shader)
			for name in values: out.set_shader_parameter(name, values[name])
			if material.has_meta("street_light"): out.set_meta("street_light", true)
			made[key] = _keep(out, key)
		return [key, Color.WHITE, true]
	if not made.has("none"):
		var out := StandardMaterial3D.new()
		out.vertex_color_use_as_albedo = true
		made["none"] = _keep(out, "none")
	return ["none", Color(0.21, 0.21, 0.21), true]

func _keep(material: Material, key: String) -> Material:
	var path := MATS + key + ".res"
	if not ResourceLoader.exists(path): ResourceSaver.save(material, path, ResourceSaver.FLAG_COMPRESS)
	return load(path)

# Lowline's and Vice's ground reads its road and lamp maps by where it stands in the world. The mesh
# stays in the district's own metres, so it goes on reading them there.
func _at_home(shader: Shader) -> Shader:
	var code := shader.code
	for pair in [
			["wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;", "wp = VERTEX;"],
			["wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);", "wn = normalize(NORMAL);"],
			["vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;", "vec3 eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;"]]:
		if not code.contains(pair[0]): push_error("arena_art.gd changed: " + pair[0])
		code = code.replace(pair[0], pair[1])
	var path := MATS + "home_" + code.md5_text().left(12) + ".res"
	if not ResourceLoader.exists(path):
		var out := Shader.new()
		out.code = code
		ResourceSaver.save(out, path)
	return load(path)

func _texture(texture: Texture2D) -> Texture2D:
	if not texture or texture is ViewportTexture: return null
	if texture.resource_path.begins_with("res://") and not texture.resource_path.contains("::"): return texture
	if textures.has(texture): return textures[texture]
	var image := texture.get_image()
	if not image or image.is_empty(): return null
	image = image.duplicate()
	if image.get_format() in [Image.FORMAT_RGF, Image.FORMAT_RGH]:
		# How far it is to the middle of the road, in metres and signed by side: numbers, not a picture.
		# As a picture everything left of the middle was the middle, and all beyond a metre was road.
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGH)
		var sums := MATS + "tex/" + image.get_data().hex_encode().md5_text().left(16) + ".res"
		if not ResourceLoader.exists(sums): ResourceSaver.save(ImageTexture.create_from_image(image), sums, ResourceSaver.FLAG_COMPRESS)
		textures[texture] = load(sums)
		return textures[texture]
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	while maxi(image.get_width(), image.get_height()) > 512: image.shrink_x2()
	var path := MATS + "tex/" + image.get_data().hex_encode().md5_text().left(16) + ".res"
	if not ResourceLoader.exists(path):
		if image.get_width() % 4 or image.get_height() % 4: image.resize(nearest_po2(image.get_width()), nearest_po2(image.get_height()))
		var clear := image.detect_alpha() != Image.ALPHA_NONE
		image.convert(Image.FORMAT_RGBA8 if clear else Image.FORMAT_RGB8)
		image.generate_mipmaps()
		image.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGBA if clear else Image.USED_CHANNELS_RGB)
		ResourceSaver.save(ImageTexture.create_from_image(image), path, ResourceSaver.FLAG_COMPRESS)
	textures[texture] = load(path)
	return textures[texture]

# ---------------------------------------------------------------- what is solid

func _shape(node: CollisionShape3D) -> void:
	var t := node.global_transform
	var soup := PackedVector3Array()
	var shape := node.shape
	if shape is ConcavePolygonShape3D: soup = shape.get_faces()
	elif shape is HeightMapShape3D:
		var w: int = shape.map_width
		var d: int = shape.map_depth
		var data: PackedFloat32Array = shape.map_data
		for z in d - 1:
			for x in w - 1:
				var p := [Vector3(x - (w - 1) * 0.5, data[z * w + x], z - (d - 1) * 0.5), Vector3(x + 1 - (w - 1) * 0.5, data[z * w + x + 1], z - (d - 1) * 0.5), Vector3(x - (w - 1) * 0.5, data[(z + 1) * w + x], z + 1 - (d - 1) * 0.5), Vector3(x + 1 - (w - 1) * 0.5, data[(z + 1) * w + x + 1], z + 1 - (d - 1) * 0.5)]
				soup.append_array([p[0], p[1], p[2], p[1], p[3], p[2]])
	else:
		var solid: Mesh
		if shape is BoxShape3D:
			solid = BoxMesh.new()
			solid.size = shape.size
		elif shape is CylinderShape3D:
			solid = CylinderMesh.new()
			solid.top_radius = shape.radius
			solid.bottom_radius = shape.radius
			solid.height = shape.height
			solid.radial_segments = 10
			solid.rings = 0
		elif shape is SphereShape3D:
			solid = SphereMesh.new()
			solid.radius = shape.radius
			solid.height = shape.radius * 2.0
			solid.radial_segments = 8
			solid.rings = 4
		elif shape is ConvexPolygonShape3D: solid = shape.get_debug_mesh()
		if shape is ConvexPolygonShape3D:
			var hull := _hull(shape.points)
			soup = hull
		elif solid: soup = solid.get_faces()
	soup = t * soup
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in soup:
		lo = lo.min(p)
		hi = hi.max(p)
	if maxf(hi.x - lo.x, hi.z - lo.z) <= 40.0:
		var mid := (lo + hi) * 0.5
		if _kept(mid): _put_solid(Plan.tile_of(mid + offset), soup)
		return
	for i in range(0, soup.size() - 2, 3):
		var todo: Array = _clip([[soup[i]], [soup[i + 1]], [soup[i + 2]]]).map(func(t): return [t[0][0], t[1][0], t[2][0]])
		while not todo.is_empty():
			var a: Array = todo.pop_back()
			var longest := 0.0
			var at := 0
			for k in 3:
				var l := Vector2(a[k].x - a[(k + 1) % 3].x, a[k].z - a[(k + 1) % 3].z).length()
				if l > longest:
					longest = l
					at = k
			if longest > 24.0 and (longest > 60.0 or not _same([[a[0]], [a[1]], [a[2]]])):
				var m: Vector3 = (a[at] + a[(at + 1) % 3]) * 0.5
				todo.append([a[at], m, a[(at + 2) % 3]])
				todo.append([m, a[(at + 1) % 3], a[(at + 2) % 3]])
				continue
			var mid: Vector3 = (a[0] + a[1] + a[2]) / 3.0
			if _kept(mid): _put_solid(Plan.tile_of(mid + offset), PackedVector3Array(a))

func _put_solid(key: Vector2i, soup: PackedVector3Array) -> void:
	if not solids.has(key): solids[key] = [PackedVector3Array()]
	solids[key][0].append_array(soup)

func _hull(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var unique: Array = []
	for p in points:
		if not unique.any(func(q): return q.distance_squared_to(p) < 0.0001): unique.append(p)
	var seen: Array = []
	for i in unique.size():
		for j in range(i + 1, unique.size()):
			for k in range(j + 1, unique.size()):
				var normal: Vector3 = (unique[j] - unique[i]).cross(unique[k] - unique[i])
				if normal.length() < 0.0001: continue
				normal = normal.normalized()
				var d: float = normal.dot(unique[i])
				var over: bool = unique.any(func(q): return normal.dot(q) > d + 0.002)
				var below: bool = unique.any(func(q): return normal.dot(q) < d - 0.002)
				if over and below: continue
				if over:
					normal = -normal
					d = -d
				if seen.any(func(s): return s[0].dot(normal) > 0.9999 and absf(s[1] - d) < 0.003): continue
				seen.append([normal, d])
				var ring: Array = unique.filter(func(q): return absf(normal.dot(q) - d) < 0.003)
				var mid := Vector3.ZERO
				for q in ring: mid += q
				mid /= ring.size()
				var a: Vector3 = (ring[0] - mid).normalized()
				var b := normal.cross(a)
				ring.sort_custom(func(p, q): return atan2((p - mid).dot(b), (p - mid).dot(a)) < atan2((q - mid).dot(b), (q - mid).dot(a)))
				for q in range(1, ring.size() - 1): out.append_array([ring[0], ring[q + 1], ring[q]])
	return out

# ---------------------------------------------------------------- onto the disk

func _build(from: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	for key: String in from:
		var b: Bucket = from[key]
		if b.v.size() < 3: continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		arrays[Mesh.ARRAY_TEX_UV] = b.u
		var material: Material = made[key]
		if material is ShaderMaterial: arrays[Mesh.ARRAY_TEX_UV2] = b.u2
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		if material is BaseMaterial3D and material.normal_enabled: tool.generate_tangents()
		tool.index()
		tool.optimize_indices_for_cache()
		tool.set_material(material)
		tool.commit(out)
	return out

func _averages(image_of: Texture2D) -> Color:
	if textures.has([image_of]): return textures[[image_of]]
	var out := Color(0.5, 0.5, 0.5)
	var image := image_of.get_image()
	if image and not image.is_empty():
		image = image.duplicate()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(4, 4, Image.INTERPOLATE_BILINEAR)
		var sum := Vector3.ZERO
		for y in 4:
			for x in 4:
				var p := image.get_pixel(x, y).srgb_to_linear()
				sum += Vector3(p.r, p.g, p.b)
		out = Color(sum.x / 16.0, sum.y / 16.0, sum.z / 16.0)
	textures[[image_of]] = out
	return out

# From across the city: the walls keep their windows, everything else is its average colour, and
# nothing under a few square metres is there at all.
func _far(from: Dictionary) -> ArrayMesh:
	var keep := {}
	var flat := Bucket.new()
	var lit := Bucket.new()
	for key: String in from:
		var material: Material = made[key]
		var b: Bucket = from[key]
		if material is ShaderMaterial and material.shader.resource_path.ends_with("city_wall.gdshader"):
			keep[key] = b
			continue
		if material is BaseMaterial3D and (material.transparency != 0 or material.blend_mode != 0): continue
		var tone := Color.WHITE
		var into := flat
		var ground: bool = material is ShaderMaterial and material.shader.resource_path.ends_with("city_ground.gdshader")
		if material is BaseMaterial3D:
			if material.albedo_texture: tone = _averages(material.albedo_texture)
			if material.emission_enabled and material.emission_energy_multiplier > 0.5: into = lit
		elif key == "glow": into = lit
		elif not material.shader.resource_path.ends_with("city_ground.gdshader"): 
			var own = material.get_shader_parameter("tint")
			tone = Color(own.x, own.y, own.z) if own is Vector3 and not material.get_shader_parameter("use_vertex") else Color(own.r, own.g, own.b) if own is Color and not material.get_shader_parameter("use_vertex") else Color(0.55, 0.55, 0.55)
			# Some tints are over 1, made to lift a dark photograph: without it they are white.
			var photo = material.get_shader_parameter("set_a")
			if own is Vector3 and photo is Texture2D: tone = tone * _averages(photo)
		else: tone = Color(0.6, 0.6, 0.6)
		for i in range(0, b.v.size() - 2, 3):
			var cross := (b.v[i + 1] - b.v[i]).cross(b.v[i + 2] - b.v[i])
			if cross.length() < 5.0 or cross.y > 0.001 and cross.normalized().y > 0.9: continue     # clockwise is outward: this one looks down
			var worn := 0.24 if ground and b.u2[i].y < 0.5 else 1.0      # asphalt is painted by its shader
			for k in 3:
				into.v.append(b.v[i + k])
				into.n.append(b.n[i + k])
				into.c.append(b.c[i + k] * tone * worn * (0.42 if into == lit else 1.0))
				into.u.append(Vector2.ZERO)
				into.u2.append(Vector2.ZERO)
	for pair in [["farflat", flat, false], ["farlit", lit, true]]:
		if pair[1].v.is_empty(): continue
		if not made.has(pair[0]):
			var out := StandardMaterial3D.new()
			out.vertex_color_use_as_albedo = true
			out.roughness = 1.0
			out.metallic_specular = 0.2
			if pair[2]: out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			made[pair[0]] = _keep(out, pair[0])
		keep[pair[0]] = pair[1]
	return _build(keep)

func _save(key: Vector2i, sum: Array) -> void:
	var tile: Tile = tiles[key]
	var holder := Node3D.new()
	holder.name = "T%d_%d" % [key.x, key.y]
	holder.position = offset
	for part in [["Near", tile.near, 0], ["Small", tile.small, 1], ["Tiny", tile.tiny, 1]]:
		var mesh := _build(part[1])
		if mesh.get_surface_count() == 0: continue
		for s in mesh.get_surface_count(): sum[part[2]] += mesh.surface_get_array_index_len(s) / 3
		var node := MeshInstance3D.new()
		node.name = part[0]
		node.mesh = mesh
		if part[2] == 1:
			node.visibility_range_end = 105.0 if part[0] == "Small" else 58.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(node)
		node.owner = holder
	if solids.has(key):
		# On its own, because the ground is there from the start and the rest comes and goes.
		var soup := ConcavePolygonShape3D.new()
		soup.backface_collision = true
		soup.set_faces(solids[key][0])
		sum[3] += solids[key][0].size() / 3
		ResourceSaver.save(soup, "%s%s/solid_%d_%d.res" % [OUT, id, key.x, key.y], ResourceSaver.FLAG_COMPRESS)
	sum[4] += tile.people.size()
	sum[5] += tile.lamps.size()
	holder.set_meta("people", tile.people)
	holder.set_meta("lamps", tile.lamps)
	holder.set_meta("signs", tile.signs)
	var packed := PackedScene.new()
	packed.pack(holder)
	ResourceSaver.save(packed, "%s%s/%d_%d.scn" % [OUT, id, key.x, key.y], ResourceSaver.FLAG_COMPRESS)
	holder.free()
	var far := _far(tile.far)
	if far.get_surface_count() > 0:
		for s in far.get_surface_count(): sum[2] += far.surface_get_array_index_len(s) / 3
		ResourceSaver.save(far, "%s%s/far_%d_%d.res" % [OUT, id, key.x, key.y], ResourceSaver.FLAG_COMPRESS)
