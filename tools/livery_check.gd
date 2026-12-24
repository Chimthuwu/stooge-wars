extends SceneTree
# Vehicle liveries (cosmetics only):
#   godot --headless --path . --script res://tools/livery_check.gd
#
# Proves: the catalogue is whole (factory finishes, street, futuristic, the ten Stooge Editions, valid graphics,
# stickers and colours); a look is cleaned whatever it is handed (missing, damaged, out of range, from JSON);
# vehicles on a map wear different liveries, the same on every machine; a computer field has no two alike;
# each vehicle owns its material, so paint on one never reaches another; and that none of it touches the
# vehicles: the same drive in the same place ends in the same place in every livery, hulls and collision
# are untouched, and paint stays on through a wreck and a respawn. The choice is saved per vehicle.
# Headless: says nothing about how it looks (tools/livery_shot.gd does).

const Vehicles := preload("res://arena_vehicles.gd")
const Livery := preload("res://livery/livery.gd")
const Builder := preload("res://arena_builder.gd")

const KNOWN_GRAPHICS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 17, 20, 21, 22, 23, 24]

class Driver extends Node:
	var targets: Array = []
	var input := Vector2(0.0, -1.0)

	func _ready() -> void:
		process_physics_priority = -10

	func _physics_process(delta: float) -> void:
		for t in targets:
			if is_instance_valid(t) and t.alive:
				t.drive(delta, input, false, false)

var passed := 0
var failed := 0
var finished := false
var world: Node3D
var manager
var driver: Driver
var saved_file := PackedByteArray()
var had_file := false

func _initialize() -> void:
	world = Node3D.new()
	root.add_child(world)
	Builder.add_box(world, "Floor", Vector3(0, -0.5, 0), Vector3(400, 1, 400), Builder.quake_material("stone"))
	driver = Driver.new()
	world.add_child(driver)
	had_file = FileAccess.file_exists(Livery.SAVE)
	if had_file:
		saved_file = FileAccess.get_file_as_bytes(Livery.SAVE)
	_run()

func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("CHECK PASS ", what)
	else:
		failed += 1
		print("CHECK FAIL ", what)

func _finish() -> void:
	if finished:
		return
	finished = true
	# Put the player's saved choices back exactly as they were.
	if had_file:
		var f := FileAccess.open(Livery.SAVE, FileAccess.WRITE)
		f.store_buffer(saved_file)
		f.close()
	elif FileAccess.file_exists(Livery.SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Livery.SAVE))
	Livery.reload()
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL deliberate failure")
	print("RESULT livery_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	_catalogue()
	_cleaning()
	_variety()
	_materials_and_saving()
	await _same_handling()
	await _persistence_through_wrecks()
	_finish()

func _find(id: String) -> Dictionary:
	return Livery.LIVERIES[Livery.index_of(id)]

# ------------------------------------------------------------------ the catalogue

func _catalogue() -> void:
	var seen := {}
	var dupes := 0
	var groups := {}
	for e in Livery.LIVERIES:
		if seen.has(e.id):
			dupes += 1
		seen[e.id] = true
		groups[e.group] = int(groups.get(e.group, 0)) + 1
	_check(dupes == 0, "every livery id is unique (%d liveries)" % Livery.LIVERIES.size())
	_check(groups.get("FACTORY", 0) >= 10 and groups.get("STREET", 0) >= 9 and groups.get("FUTURE", 0) >= 8 and groups.get("STOOGE", 0) >= 10,
		"%s" % ("factory %d, street %d, futuristic %d, stooge %d" % [groups.get("FACTORY", 0), groups.get("STREET", 0), groups.get("FUTURE", 0), groups.get("STOOGE", 0)]))
	var wanted := ["midnight_black", "arctic_white", "gunmetal_grey", "cherry_red", "electric_blue", "british_green", "burnt_orange", "metallic_purple", "champagne_gold",
		"tuner_sweep", "two_tone", "racing_stripes", "drift_team", "sponsor_livery", "retro_racer", "geometric", "flames", "graffiti",
		"cyber_neon", "circuit", "synthwave", "holographic", "hazard", "stealth", "iridescent", "team_future",
		"stooge", "chimi", "hellman", "greedo", "dixon", "gooch", "gleegack", "slooma", "doz", "peta"]
	var missing: Array = wanted.filter(func(id): return not seen.has(id))
	_check(missing.is_empty(), "every livery the brief names is there (missing: %s)" % str(missing))
	var bad: Array = []
	for e in Livery.LIVERIES:
		if not (int(e.graphic) in KNOWN_GRAPHICS) or int(e.finish) < 0 or int(e.finish) >= Livery.FINISHES.size() or int(e.decal) >= 16:
			bad.append(e.id)
		for key in ["p", "s", "a"]:
			var c: Color = e[key]
			if c.r < 0.0 or c.r > 1.0 or c.g < 0.0 or c.b < 0.0 or c.g > 1.0 or c.b > 1.0:
				bad.append(e.id + ":" + key)
	_check(bad.is_empty(), "every graphic, finish, sticker and colour is valid (%s)" % str(bad))
	# The Stooge Editions are each their own: no two share a graphic and a sticker.
	var stooge: Array = Livery.LIVERIES.filter(func(e): return e.group == "STOOGE")
	var combos := {}
	for e in stooge:
		combos["%d/%d" % [int(e.graphic), int(e.decal)]] = true
	_check(stooge.size() == 10 and combos.size() == 10 and stooge.all(func(e): return int(e.decal) >= 0), "the ten Stooge Editions each have their own sticker")
	# The decal atlas the stickers come from is there, 16 cells.
	_check(Livery.ATLAS != null and Livery.ATLAS.get_width() == 2048 and Livery.ATLAS.get_height() == 1024, "the decal atlas is loaded")
	var finishes := ["GLOSS", "MATTE", "SATIN", "METALLIC", "PEARL", "CARBON"]
	_check(Livery.FINISHES == finishes, "gloss, matte, satin, metallic, pearlescent and carbon-fibre finishes")
	var bike_distinct := 0
	for g in Livery.BIKE_GRAPHIC.values():
		bike_distinct += 1 if int(g) >= 20 else 0
	_check(bike_distinct == Livery.BIKE_GRAPHIC.size() and Livery.resolve("bike", Livery.default_look()).graphic == 0, "bikes use designs of their own, not the car's")
	var tuner := Livery.default_look()
	tuner[0] = "tuner_sweep"
	_check(Livery.resolve("car", tuner).graphic == 4 and Livery.resolve("bike", tuner).graphic == 21, "the same livery is drawn differently for a car and a bike")

# ------------------------------------------------------------------ cleaning

func _cleaning() -> void:
	var def := Livery.default_look()
	_check(Livery.clean("car", null) == def and Livery.clean("car", []) == def and Livery.clean("car", "cherry_red") == def and Livery.clean("car", 7) == def,
		"missing or wrong-shaped data is the factory finish")
	_check(Livery.clean("car", ["no_such_livery", 1, 2, 3, 4, 5]) == def, "an unknown livery id is the factory finish")
	var odd = Livery.clean("car", ["flames", 99, -50, 1000, "x", 3.0])
	_check(odd[0] == "flames" and odd[1] == 5 and odd[2] == -1 and odd[3] == Livery.PALETTE.size() - 1 and odd[4] == -1 and odd[5] == 3, "out-of-range and non-numeric slots are clamped or dropped %s" % str(odd))
	var short = Livery.clean("bike", ["stooge"])
	_check(short.size() == 6 and short[0] == "stooge" and short.slice(1).all(func(v): return v == -1), "a short look is padded")
	var made := Livery.clean("car", ["gooch", 2, 4, 5, 6, 7])
	var parsed = JSON.parse_string(JSON.stringify(made))
	_check(Livery.clean("car", parsed) == made, "a look survives the wire (JSON turns its numbers to floats)")
	_check(Livery.clean("car", ["cherry_red", 0, 3, 3, 3, 3]).size() == 6 and Livery.clean("tank", ["peta"])[0] == "peta", "an unknown hull class still gets a valid look")
	# A hand-made look for a hull the game has never heard of must not crash the paint.
	_check(Livery.material("tank", ["peta"]) != null, "a new hull falls back to the car's fittings")
	var r := Livery.resolve("car", ["cherry_red", -1, 7, -1, -1, -1])
	_check(is_equal_approx(r.p.r, Livery.PALETTE[7][1].r), "a custom primary colour replaces the livery's own")

# ------------------------------------------------------------------ variety

func _variety() -> void:
	var seen := {}
	for i in 12:
		seen[Livery.for_arena("car", 3, i)[0]] = true
	_check(seen.size() == 12, "twelve cars on a map wear twelve different liveries")
	var again := true
	for i in 12:
		again = again and Livery.for_arena("car", 3, i) == Livery.for_arena("car", 3, i)
	_check(again, "the same map and place always gives the same paint (so every machine agrees)")
	var other := 0
	for i in 8:
		other += 1 if Livery.for_arena("car", 3, i)[0] != Livery.for_arena("car", 9, i)[0] else 0
	_check(other >= 6, "different maps paint their vehicles differently")
	var field: Array = []
	for i in 10:
		field.append([100 + i, "bike" if i % 4 == 3 else "car"])
	var looks := Livery.for_racers(field)
	var ids := {}
	for l in looks:
		ids[l[0]] = true
	_check(looks.size() == 10 and ids.size() == 10, "a ten-car field has ten different liveries")
	_check(Livery.for_racers(field) == looks, "a racer keeps the same livery from race to race")
	_check(not ids.has(Livery.DEFAULT_ID), "computer racers never wear the plain factory steel")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var surprise: Array = []
	for i in 20:
		surprise.append(Livery.random_look(rng, "car"))
	_check(surprise.all(func(l): return Livery.clean("car", l) == l) and surprise.map(func(l): return l[0]).size() > 0, "SURPRISE ME always makes a valid look")

# ------------------------------------------------------------------ materials and saving

func _materials_and_saving() -> void:
	var stock := Livery.material("car", Livery.default_look())
	_check(stock == null, "the factory steel is the hull's own material, unchanged")
	var look := ["flames", -1, -1, -1, -1, -1]
	var a := Livery.material("car", look)
	var b := Livery.material("car", look)
	_check(a != null and b != null and a != b and a.shader == b.shader, "each vehicle gets its own material over one shared shader")
	Livery.set_wet(a, 1.0)
	_check(is_equal_approx(float(a.get_shader_parameter("wet")), 1.0) and is_equal_approx(float(b.get_shader_parameter("wet")), 0.0), "wet paint on one vehicle leaves the other dry")
	var finishes := {}
	for f in 6:
		var m := Livery.material("car", ["cherry_red", f, -1, -1, -1, -1])
		finishes[int(m.get_shader_parameter("finish"))] = true
	_check(finishes.size() == 6, "all six finishes reach the shader")
	# Saving is per vehicle.
	Livery.choose("car", ["hellman", 4, 2, -1, -1, 9])
	Livery.choose("bike", ["peta", -1, -1, -1, -1, -1])
	Livery.reload()
	_check(Livery.chosen("car") == ["hellman", 4, 2, -1, -1, 9] and Livery.chosen("bike")[0] == "peta", "the choice is saved per vehicle and read back")
	Livery.reset("car")
	Livery.reload()
	_check(Livery.chosen("car") == Livery.default_look() and Livery.chosen("bike")[0] == "peta", "RESET puts one vehicle back and leaves the other")
	var f := FileAccess.open(Livery.SAVE, FileAccess.WRITE)
	f.store_string("[look]\ncar=\"damaged\"\nbike=[\"nonsense\", 5]\n")
	f.close()
	Livery.reload()
	_check(Livery.chosen("car") == Livery.default_look() and Livery.chosen("bike") == Livery.default_look(), "a damaged save falls back to the factory finish")

# ------------------------------------------------------------------ the vehicles

func _spawns(kind: String, looks: Array, spacing := 12.0) -> Array:
	var out: Array = []
	for i in looks.size():
		out.append({"kind": kind, "pos": Vector3(i * spacing, 0, 0), "yaw": 0.0, "look": looks[i]})
	return out

func _same_handling() -> void:
	var looks := [Livery.default_look(), ["flames", 1, -1, -1, -1, -1], ["hazard", 3, 5, -1, -1, 4], ["stooge", 4, -1, -1, -1, -1], ["doz", 5, 9, 9, 9, 9]]
	for kind in ["car", "bike"]:
		manager = Vehicles.new()
		world.add_child(manager)
		manager.setup(null, {"vehicle_spawns": _spawns(kind, looks), "vehicle_respawn": 1000.0})
		await _ticks(6)
		var vs: Array = manager.vehicles
		_check(vs.size() == 5 and vs[1].look[0] == "flames" and vs[3].look[0] == "stooge", "%s: a spawn's own look is the one it wears" % kind)
		var mats := {}
		for v in vs:
			if v.paint_mat != null:
				mats[v.paint_mat.get_instance_id()] = true
		_check(mats.size() == 4 and vs[0].paint_mat == null, "%s: four painted vehicles, four materials, one stock" % kind)
		var spec: Dictionary = Vehicles.SPECS[kind]
		var same_hull := true
		for v in vs:
			var box: BoxShape3D = v.shape_node.shape
			same_hull = same_hull and box.size.is_equal_approx(spec["box"]) and is_equal_approx(v.max_health, float(spec["health"]))
		_check(same_hull, "%s: hull collision and health are the same in every livery" % kind)
		# The same drive from the same place, once in each livery on the same vehicle. Real physics, every
		# tick, started at the same point of the vehicle's 30-tick cycle so nothing but the paint differs.
		var ends: Array = []
		var home: Transform3D = vs[1].global_transform
		for l in looks:
			vs[1].set_look(l)
			vs[1].revive(home)
			vs[1].velocity = Vector3.ZERO
			while Engine.get_physics_frames() % 30 != 0:
				await physics_frame
			var begin: Vector3 = vs[1].global_position
			driver.targets = [vs[1]]
			driver.input = Vector2(0.4, -1.0)
			await _ticks(240)
			driver.input = Vector2(-0.3, -1.0)
			await _ticks(120)
			driver.targets = []
			ends.append([vs[1].global_position - begin, vs[1].velocity])
		var worst := 0.0
		for i in range(1, ends.size()):
			worst = maxf(worst, (ends[i][0] - ends[0][0]).length())
			worst = maxf(worst, (ends[i][1] - ends[0][1]).length())
		_check(ends[0][0].length() > 40.0 and worst < 0.001, "%s: the same drive in all %d liveries goes the same %.0f m, to %.5f m (the paint changes nothing)" % [kind, looks.size(), ends[0][0].length(), worst])
		vs[1].set_look(looks[1])
		# Underglow follows the look, and nothing else.
		var glow: Color = vs[2].glow_light.light_color
		_check(glow.is_equal_approx(Livery.PALETTE[4][1]) and vs[0].glow_light.light_color.is_equal_approx(spec["pad"]), "%s: the underglow is the look's, and the stock glow is untouched" % kind)
		# Rain reaches the paint through the map's weather.
		var stub := GDScript.new()
		stub.source_code = "extends Node3D\nvar wet := 0.8\n"
		stub.reload()
		var weather := Node3D.new()
		weather.name = "DistrictWeather"
		weather.set_script(stub)
		world.add_child(weather)
		manager._weather = null
		await _ticks(90)
		_check(is_equal_approx(float(vs[1].paint_mat.get_shader_parameter("wet")), 0.8), "%s: paint answers the weather's rain" % kind)
		world.remove_child(weather)
		weather.free()
		manager.queue_free()
		await _ticks(2)
	# A map's vehicles, with no look given, are varied.
	manager = Vehicles.new()
	world.add_child(manager)
	var plain: Array = []
	for i in 8:
		plain.append({"kind": "car", "pos": Vector3(i * 10, 0, 40), "yaw": 0.0})
	manager.setup(null, {"vehicle_spawns": plain, "vehicle_respawn": 1000.0})
	var seen := {}
	for v in manager.vehicles:
		seen[v.look[0]] = true
	_check(seen.size() == 8, "a map's own vehicles are painted differently (%d of 8)" % seen.size())
	manager.queue_free()
	await _ticks(2)

func _persistence_through_wrecks() -> void:
	manager = Vehicles.new()
	world.add_child(manager)
	manager.setup(null, {"vehicle_spawns": _spawns("car", [["gooch", 3, -1, -1, -1, 5]]), "vehicle_respawn": 1000.0})
	await _ticks(4)
	var v = manager.vehicles[0]
	var paint = v.paint_mat
	v._char(true)
	_check(v.skin.get_surface_override_material(v.surfaces["body"]) != paint, "a wreck is charred over its paint")
	manager.respawn(0)
	await _ticks(4)
	_check(v.skin.get_surface_override_material(v.surfaces["body"]) == paint and v.look[0] == "gooch" and v.paint_mat == paint, "a respawned vehicle has its paint back")
	var at: Transform3D = v.global_transform
	v.revive(at)
	_check(v.skin.get_surface_override_material(v.surfaces["body"]) == paint, "being put back on the road keeps the paint")
	v.set_look(["peta", -1, -1, -1, -1, -1])
	_check(v.paint_mat != paint and v.look[0] == "peta", "a look can be changed in place")
	manager.queue_free()
	await _ticks(2)
