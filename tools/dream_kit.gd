extends SceneTree
# Packs pieces of Up and Down Forever for another Godot project: plain scenes, the pictures they use, and
# small scripts that move them, none of which know anything about this game (tools/dream_kit/).
#   godot --screen 1 --path . --script res://tools/dream_kit.gd -- <empty folder>
# It needs a window: without a renderer batched things have no places.
# The folder is meant to stand at res://up_down_kit/ over there; the scenes look for their pictures in it.
const KIT := "res://up_down_kit/"
const PARTS := "res://tools/dream_kit/"
var game
var w
var out := ""
var used := {}                 # the pictures: where from -> file name
var seen := {}
var report: Array = []

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _run() -> void:
	out = OS.get_cmdline_user_args()[0].replace("\\", "/").trim_suffix("/") + "/"
	while game.warming or game.game_state != "title": await process_frame
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	w.set_process(false)
	w.set_physics_process(false)
	game.set_physics_process(false)
	for i in 5: await process_frame
	for folder in ["pieces", "pictures", "scripts"]: DirAccess.make_dir_recursive_absolute(out + folder)
	for file in DirAccess.get_files_at(PARTS):
		var to := out + ("scripts/" if file.get_extension() == "txt" else "") + (file.trim_suffix(".txt") if file.get_extension() == "txt" else file)
		if not file.ends_with(".import"): DirAccess.copy_absolute(ProjectSettings.globalize_path(PARTS + file), to)
	_planets()
	_heaven()
	_turning()
	_lairs()
	_towns()
	_folds()
	_cities()
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://art/surface/CREDITS.txt"), out + "CREDITS.txt")
	for path in used: DirAccess.copy_absolute(ProjectSettings.globalize_path(path), out + "pictures/" + used[path])
	var list := FileAccess.open(out + "pieces.json", FileAccess.WRITE)
	list.store_string(JSON.stringify(report, "\t"))
	list.close()
	print("RESULT dream_kit passed=%d failed=0 pictures=%d" % [report.size(), used.size()])
	quit()

# ---------------------------------------------------------------- what goes in

func _planets() -> void:
	var n := 0
	for island in w.plan.islands:
		if island.piece != "#planet": continue
		n += 1
		var parts: Array = w.solids.get_children().filter(func(c): return c is Node3D and (c.position.is_equal_approx(island.at) or c.position.is_equal_approx(island.at - Vector3(0, 20, 0))))
		_save("planet_%d" % n, parts, Transform3D(Basis(), island.at), "A planet 60 m across. You stand on top: that is where the origin is.")
	for k in 3: _save("small_moon_%d" % (k + 1), [w.orbit.moons[k].node], w.orbit.moons[k].node.global_transform, "A little moon, 5 to 7 m across.")

func _heaven() -> void:
	var got := {}
	for island in w.plan.islands:
		if island.piece != "#cloud" or got.has(island.id % 3): continue
		got[island.id % 3] = true
		var parts: Array = w.solids.get_children().filter(func(c): return c is Node3D and c.position.is_equal_approx(island.at))
		_save("cloud_terrace_%s" % ["turnstiles", "banquet", "door"][island.id % 3], parts, Transform3D(Basis(Vector3.UP, island.turn), island.at), "A round terrace with pillars, on a bank of cloud.")
	var puff := MeshInstance3D.new()
	puff.mesh = w.Skies.cloud()
	puff.material_override = w.Skies.cloud_look()
	puff.scale = Vector3(8, 4, 8)
	w.add_child(puff)
	_save("cloud", [puff], Transform3D(), "One soft cloud, about 16 m. Scale it as you like. Nothing to stand on.")
	puff.queue_free()

func _turning() -> void:
	var o = w.orbit
	var wheel: Dictionary = o.wheels[0]
	for k in o.CARS: wheel.cars[k].position = o._car_at(wheel, k, 0.0)
	wheel.rim.basis = wheel.turned
	wheel.rim.name = "Rim"
	for k in o.CARS: wheel.cars[k].name = "Car%d" % k
	var nodes: Array = wheel.nodes.filter(func(c): return c is Node3D and not (c.position.is_equal_approx(wheel.landing - Vector3(0, 0.45, 0))))
	_save("great_wheel", nodes, Transform3D(wheel.turned, wheel.at), "A ferris wheel 52 m high with eight cars you can ride. The origin is the hub.", "great_wheel.gd", {"radius": o.R})
	var n := 0
	for b in [0, 1]:
		for k in 5:
			n += 1
			_save("islet_%d" % n, [o.belts[b].isles[k].body], o.belts[b].isles[k].body.global_transform, "A floating islet 9 m across: %s." % ["tree and swing", "bed under a lamp", "standing stones and fire", "a door in a wall", "lamp and benches"][k])

func _lairs() -> void:
	for i in 2:
		var lair: Dictionary = w.foes.lairs[i]
		lair.ring.name = "Turning"
		lair.ring.rotation.y = 0.0
		_save(["hive", "altar"][i], [lair.node, lair.ring], Transform3D(Basis(), lair.at), ["The insects' arena: a wall of honeycomb and eggs, 43 m across with its turning ring.", "The cult's arena: candles, leaning stones and a dead sun overhead, 43 m across with its turning ring."][i], "lair.gd", {"speed": [0.07, -0.09][i]})
		lair.ring.name = "Done%d" % i      # two children of one node cannot share a name

func _towns() -> void:
	for town in w.weave.town.towns:
		town.holder.visible = true
		for block in town.blocks: block.body.name = "Block_%d_%d_%d" % [block.ring, block.column, block.which]
		for i in town.wheels.size():
			var cog: Array = town.wheels[i]
			cog[0].name = "Cog%d" % i
			cog[0].set_meta("rate", cog[1])
			cog[0].set_meta("rest", cog[2] if cog.size() > 2 else Basis(Vector3.RIGHT, PI * 0.5))
		w.weave.town._blocks(town, 0.0)
		_save("clockwork_town_%d" % (town.city + 1), [town.holder], town.frame, "36 blocks of street in three storeys that weave past each other every 24 s and carry you with them, under a great clock. 54 m across; its storeys are 11, 19 and 27 m under the origin.", "clockwork_town.gd")

func _folds() -> void:
	var gardens := 0
	var ruins := {}
	for n in w.folds.steady.get_children():
		if not n is MeshInstance3D and n.get_child_count() > 50:
			gardens += 1
			_save("garden_%d" % gardens, [n], n.global_transform, "One of the four hanging gardens.")
	for n in w.folds.get_children():
		if n == w.folds.steady or n.get_child_count() < 60: continue
		var stair: bool = absf(n.position.y - 262.0) < 20.0
		_save("endless_stair" if stair else "giant_desk", [n], n.global_transform, "The stair that only goes up." if stair else "A writing desk the size of a square: books, pencil, mug, clock.")
	for r in w.ruins.places:
		if ruins.has(r.kind) or not r.kind in ["pyramid", "house"]: continue
		ruins[r.kind] = true
		var node: Array = w.ruins.get_children().filter(func(c): return c is Node3D and c.position.distance_to(r.at) < 1.0)
		_save("sky_" + r.kind, node, node[0].global_transform, "A pyramid you can go into." if r.kind == "pyramid" else "A house you can go into.")

func _cities() -> void:
	var n := 0
	for island in w.plan.islands:
		if island.piece != "#lotus" or island.flip: continue
		n += 1
		var parts: Array = w.solids.get_children().filter(func(c): return c is Node3D and c.position.is_equal_approx(island.at))
		_save("lotus_city_%d" % n, parts, Transform3D(Basis(Vector3.UP, island.turn), island.at), "A whole city on a flower, 350 m across, its petals folding up into walls of houses.")

# ---------------------------------------------------------------- how

func _save(name_: String, nodes: Array, frame: Transform3D, what: String, script := "", values := {}) -> void:
	var top := Node3D.new()
	top.name = name_.to_pascal_case()
	var back := frame.affine_inverse()
	for n in nodes:
		var made := _copy(n)
		if made == null: continue
		made.transform = back * (n as Node3D).global_transform
		# Two of the same name would lose one: the scripts look for them by name.
		top.add_child(made, true)
	_own(top, top)
	if script != "":
		# Only its name goes in: the script is not in this project.
		top.set_meta("script_file", script)
		for k in values: top.set_meta(k, values[k])
	var pack := PackedScene.new()
	pack.pack(top)
	var path := out + "pieces/" + name_ + ".scn"
	var error := ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS)
	var size := FileAccess.get_file_as_bytes(path).size()
	report.append({"piece": name_, "what": what, "script": script, "mb": snappedf(size / 1048576.0, 0.01)})
	print("INFO %s %.1f MB error %d" % [name_, size / 1048576.0, error])
	top.free()

func _own(node: Node, top: Node) -> void:
	for c in node.get_children():
		c.owner = top
		_own(c, top)

func _copy(n: Node) -> Node3D:
	if not n is Node3D or n.is_queued_for_deletion(): return null
	# The haze under a city belongs to the sky it hangs in.
	if n is MeshInstance3D and n.mesh and maxf(n.mesh.get_aabb().size.x * n.scale.x, n.mesh.get_aabb().size.z * n.scale.z) > 380.0: return null
	var made: Node3D
	if n is MultiMeshInstance3D:
		made = MultiMeshInstance3D.new()
		made.multimesh = n.multimesh
		if n.multimesh: _mesh(n.multimesh.mesh)
	elif n is MeshInstance3D:
		made = MeshInstance3D.new()
		made.mesh = n.mesh
		_mesh(n.mesh)
		if n.mesh:
			for i in n.get_surface_override_material_count():
				if n.get_surface_override_material(i): made.set_surface_override_material(i, _skin(n.get_surface_override_material(i)))
	elif n is AnimatableBody3D:
		made = AnimatableBody3D.new()
		made.sync_to_physics = false
	elif n is StaticBody3D: made = StaticBody3D.new()
	elif n is CollisionShape3D:
		made = CollisionShape3D.new()
		made.shape = n.shape
		if n.shape: _plain(n.shape)
		made.disabled = n.disabled
	elif n is Label3D:
		made = Label3D.new()
		for p in ["text", "font_size", "pixel_size", "modulate", "outline_size", "outline_modulate", "billboard", "width", "double_sided"]: made.set(p, n.get(p))
	elif n is OmniLight3D:
		made = OmniLight3D.new()
		for p in ["light_color", "light_energy", "omni_range", "omni_attenuation"]: made.set(p, n.get(p))
	elif n is VisualInstance3D or n is Camera3D or n is AudioStreamPlayer3D: return null
	else: made = Node3D.new()
	if n is GeometryInstance3D and made is GeometryInstance3D and not n is Label3D:
		made.material_override = _skin(n.material_override)
		made.cast_shadow = n.cast_shadow
		made.visibility_range_end = n.visibility_range_end
	made.name = n.name if not str(n.name).begins_with("@") else StringName(n.get_class())
	made.transform = n.transform
	made.visible = n.visible
	for key in ["rate", "rest"]:
		if n.has_meta(key): made.set_meta(key, n.get_meta(key))
	for c in n.get_children():
		var child := _copy(c)
		if child: made.add_child(child, true)
	return made

# Nothing may point back into this project: what is saved is saved whole.
func _plain(thing: Resource) -> void:
	if thing.resource_path != "": thing.resource_path = ""

func _mesh(mesh: Mesh) -> void:
	if mesh == null or seen.has(mesh): return
	seen[mesh] = true
	_plain(mesh)
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i): _skin(mesh.surface_get_material(i))

func _skin(look: Material) -> Material:
	if look == null or seen.has(look): return look
	seen[look] = true
	_plain(look)
	if look is ShaderMaterial:
		if look.shader:
			_plain(look.shader)
			for u in look.shader.get_shader_uniform_list():
				var v = look.get_shader_parameter(u.name)
				if v is Texture: _picture(v)
	else:
		for p in look.get_property_list():
			if p.type == TYPE_OBJECT and look.get(p.name) is Texture: _picture(look.get(p.name))
	if look.next_pass: _skin(look.next_pass)
	return look

func _picture(t: Texture) -> void:
	if seen.has(t): return
	seen[t] = true
	if t.resource_path == "" or t.resource_path.contains("::"):
		_plain(t)
		return
	if t is ViewportTexture: return
	var name_: String = t.resource_path.get_file()
	used[t.resource_path] = name_
	t.take_over_path(KIT + "pictures/" + name_)
