extends Node3D
# Something worth leaving a safe corner for. From the second wave there is one errand out on the map,
# never required: bring the lights back, put out a circle, hold a radio while it calls for help, reach
# a medical case before it is lost. Doing it makes noise and takes time in one spot; it pays in
# supplies, light or a life. The host decides what and where and counts it; the pay is each machine's own.
const Builder := preload("res://arena_builder.gd")
const KINDS := {
	"power": {"title": "RESTORE THE POWER", "do": "HOLD BY THE GENERATOR", "time": 12.0, "reach": 4.0, "done": "THE LIGHTS ARE BACK", "color": Color(1.0, 0.78, 0.25)},
	"ritual": {"title": "BREAK THE CIRCLE", "do": "STAND IN THE CIRCLE", "time": 9.0, "reach": 2.8, "done": "THE CIRCLE IS BROKEN", "color": Color(1.0, 0.2, 0.12)},
	"signal": {"title": "CALL FOR HELP", "do": "DEFEND THE RADIO", "time": 24.0, "reach": 8.0, "done": "HELP IS COMING  —  ONE MORE LIFE", "color": Color(0.4, 0.8, 1.0)},
	"medical": {"title": "REACH THE MEDICAL CASE", "do": "GET TO THE CASE", "time": 0.6, "reach": 2.6, "limit": 70.0, "done": "MEDICAL CASE SECURED", "color": Color(0.4, 1.0, 0.55)},
}
const ORDER := ["power", "ritual", "signal", "medical"]
var director
var dressing
var kind := ""
var at := Vector3.ZERO
var progress := 0.0          # 0..1
var left := 0.0              # medical: seconds before it is lost
var state := 0               # 0 none, 1 open, 2 done, 3 lost
var serial := 0
var prop: Node3D
var beacon: OmniLight3D
var noise := 0.0
var site := {}
var _paid := -1

func setup(d, dress) -> void:
	director = d
	dressing = dress

# Host: the errand for this wave.
func open(wave: int) -> void:
	close()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(director.game.mp.match_id), wave, 91])
	var ways := ORDER.duplicate()
	if dressing == null or dressing.occult == null or not dressing.occult.sites.any(func(s): return s.lit): ways.erase("ritual")
	if dressing == null or dressing.powered or dressing.stats.lights_dead < 3: ways.erase("power")
	if wave % 2 == 0 and director.mood == "blackout" and "power" in ways: ways = ["power"]
	var what: String = ways[rng.randi() % ways.size()]
	var where = _site(what, rng)
	if where == null: return
	serial += 1
	put(what, where, serial)
	director.game._feedback("%s  —  [%s] MAP" % [KINDS[kind].title, director.game.settings.key_name("map")], 4.0, 2)

func _site(what: String, rng: RandomNumberGenerator):
	var players: Array = director._players()
	if players.is_empty(): return null
	var from: Vector3 = players[0].global_position
	if what == "ritual":
		var lit: Array = dressing.occult.sites.filter(func(s): return s.lit and director.reachable(s.at))
		if lit.is_empty(): return null
		lit.sort_custom(func(a, b): return absf(a.at.distance_to(from) - 40.0) < absf(b.at.distance_to(from) - 40.0))
		return lit[0].at
	var best = null
	var cost := INF
	for e in director.entries:
		var gap: float = e.position.distance_to(from)
		if gap < 18.0 or not director.reachable(e.position): continue
		var under: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(e.position + Vector3.UP, e.position + Vector3.DOWN * 3.0, 1))
		if under.is_empty() or under.normal.y < 0.95: continue
		var price := absf(gap - 42.0) + rng.randf() * 30.0 + (12.0 if str(e.get("zone", "")) == "rooftop" else 0.0)
		if price < cost:
			cost = price
			best = under.position
	return best

# Every machine: the thing itself.
func put(what: String, where: Vector3, number: int) -> void:
	_clear()
	kind = what
	at = where
	serial = number
	progress = 0.0
	state = 1
	left = float(KINDS[kind].get("limit", 0.0))
	prop = Node3D.new()
	add_child(prop)
	prop.global_position = at
	match kind:
		"power": _generator()
		"signal": _radio()
		"medical": _case()
		"ritual":
			site = {}
			for s in dressing.occult.sites if dressing and dressing.occult else []:
				if s.at.distance_to(at) < 1.0: site = s
	beacon = OmniLight3D.new()
	beacon.light_color = KINDS[kind].color
	beacon.light_energy = 2.0
	beacon.omni_range = 7.0
	beacon.position = Vector3.UP * 2.0
	prop.add_child(beacon)

func close() -> void:
	if state == 1: state = 3
	_clear()

func _clear() -> void:
	if is_instance_valid(prop): prop.queue_free()
	prop = null

func tick(dt: float) -> void:
	if state != 1: return
	if is_instance_valid(beacon): beacon.light_energy = 1.2 + 1.2 * absf(sin(director.elapsed * 2.4))
	if not director.game.mp.authority(): return
	var spec: Dictionary = KINDS[kind]
	if spec.has("limit"):
		left -= dt
		if left <= 0.0:
			state = 3
			director.game._feedback("THE MEDICAL CASE IS LOST", 3.0, 1)
			_clear()
			return
	var here := 0
	for b in director._players():
		var to: Vector3 = b.global_position - at
		if absf(to.y) < 3.0 and Vector2(to.x, to.z).length() < float(spec.reach): here += 1
	if here == 0: return
	progress = minf(1.0, progress + dt * (1.0 + 0.5 * (here - 1)) / float(spec.time))
	noise -= dt
	if noise <= 0.0 and kind != "medical":
		noise = 2.2
		director.report_noise(at, 55.0)
	if progress >= 1.0: finish()

# Done: everyone is paid on their own machine, once.
func finish() -> void:
	if _paid == serial: return
	_paid = serial
	state = 2
	progress = 1.0
	var game = director.game
	game._feedback(KINDS[kind].done, 4.0, 3)
	var specs := []
	match kind:
		"power":
			if dressing: dressing.power_back()
			specs = [{"kind": "ammo"}, {"kind": "ammo"}]
		"ritual":
			if dressing and dressing.occult and not site.is_empty(): dressing.occult.quench(site)
			specs = [{"kind": "fury"}, {"kind": "health"}]
		"signal":
			if game.mp.authority(): director.lives_total += 1
			specs = [{"kind": "launcher"}, {"kind": "health"}, {"kind": "ammo"}]
		"medical": specs = [{"kind": "health"}, {"kind": "health"}, {"kind": "flak"}]
	var before: int = game.pickup_nodes.size()
	for i in specs.size():
		specs[i].fixed = true
		specs[i].pos = _beside(TAU * i / specs.size())
	game._spawn_pickups(specs)
	for i in range(before, game.pickup_nodes.size()): director.drops.append(game.pickup_nodes[i])
	if is_instance_valid(beacon): beacon.visible = false

func _beside(a: float) -> Vector3:
	for reach in [2.0, 1.4, 0.0]:
		var p: Vector3 = at + Vector3(sin(a), 0, cos(a)) * reach
		if director.clear_walk(at + Vector3.UP * 0.05, p + Vector3.UP * 0.05): return p + Vector3.UP * 0.9
	return at + Vector3.UP * 0.9

func wire() -> Array:
	return [ORDER.find(kind), snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), roundi(progress * 100), state, serial, ceili(left)]

func read(m: Array) -> void:
	if m.size() < 8 or int(m[0]) < 0: return
	var number := int(m[6])
	var to := clampi(int(m[5]), 0, 3)
	if to == 1 and (number != serial or state == 0):
		put(ORDER[clampi(int(m[0]), 0, ORDER.size() - 1)], Vector3(m[1], m[2], m[3]), number)
		director.game._feedback(KINDS[kind].title, 4.0, 2)
	if number != serial: return
	progress = float(m[4]) * 0.01
	left = float(m[7])
	if to == 2 and state == 1: finish()
	elif to == 3 and state == 1:
		state = 3
		_clear()

# ---------------------------------------------------------------- the things

func _part(name: String, pos: Vector3, size: Vector3, color: Color, metal := 0.4, rough := 0.6, turn := Vector3.ZERO) -> void:
	Builder.add_detail(prop, name, pos, size, Builder.create_material(color, metal, rough), turn)

func _lit(pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.mesh.size = size
	mi.mesh.material = dressing._glow_mat(color, 3.0) if dressing else null
	mi.position = pos
	prop.add_child(mi)

func _generator() -> void:
	for z in [-0.42, 0.42]: _part("Skid", Vector3(0, 0.07, z), Vector3(1.9, 0.12, 0.1), Color("1c1c1e"))
	_part("Tank", Vector3(0, 0.3, 0), Vector3(1.7, 0.3, 0.8), Color("a8761a"), 0.3, 0.5)
	_part("Engine", Vector3(-0.35, 0.72, 0), Vector3(0.8, 0.54, 0.62), Color("2b2d30"), 0.6, 0.5)
	for k in 5: _part("Fin", Vector3(-0.65 + k * 0.15, 1.02, 0), Vector3(0.05, 0.1, 0.56), Color("44474a"), 0.7, 0.4)
	_part("Alternator", Vector3(0.45, 0.72, 0), Vector3(0.66, 0.5, 0.54), Color("8f2a1c"), 0.3, 0.5)
	_part("Panel", Vector3(0.45, 1.12, 0.1), Vector3(0.5, 0.34, 0.12), Color("17191b"), 0.3, 0.6)
	_lit(Vector3(0.35, 1.16, 0.17), Vector3(0.07, 0.07, 0.02), Color(1.0, 0.2, 0.1))
	_lit(Vector3(0.5, 1.16, 0.17), Vector3(0.07, 0.07, 0.02), Color(1.0, 0.75, 0.15))
	for x in [-0.92, 0.92]:
		for z in [-0.42, 0.42]: _part("Post", Vector3(x, 0.68, z), Vector3(0.05, 1.2, 0.05), Color("a8761a"), 0.3, 0.5)
	for z in [-0.42, 0.42]: _part("Rail", Vector3(0, 1.28, z), Vector3(1.9, 0.05, 0.05), Color("a8761a"), 0.3, 0.5)
	_part("Exhaust", Vector3(-0.7, 1.3, 0.2), Vector3(0.07, 0.6, 0.07), Color("3a2a22"), 0.7, 0.7)

func _radio() -> void:
	_part("Case", Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.6), Color("3b4531"), 0.2, 0.7)
	_part("Set", Vector3(0, 0.78, 0), Vector3(0.62, 0.36, 0.4), Color("22261f"), 0.3, 0.6)
	_lit(Vector3(-0.12, 0.82, 0.21), Vector3(0.26, 0.12, 0.02), Color(0.3, 0.9, 0.6))
	_lit(Vector3(0.2, 0.86, 0.21), Vector3(0.04, 0.04, 0.02), Color(1.0, 0.15, 0.1))
	for k in 3: _part("Mast", Vector3(0.42, 1.4 + k * 1.2, -0.16), Vector3(0.05 - k * 0.012, 1.2, 0.05 - k * 0.012), Color("8d9296"), 0.7, 0.4)
	for k in 4: _part("Arm", Vector3(0.42, 3.0 + k * 0.3, -0.16), Vector3(0.9 - k * 0.16, 0.025, 0.025), Color("8d9296"), 0.7, 0.4)
	_lit(Vector3(0.42, 4.24, -0.16), Vector3(0.08, 0.08, 0.08), Color(1.0, 0.1, 0.05))

func _case() -> void:
	_part("Case", Vector3(0, 0.24, 0), Vector3(1.0, 0.48, 0.62), Color("b9b5a8"), 0.1, 0.6)
	_part("Lid", Vector3(0, 0.62, -0.3), Vector3(1.0, 0.1, 0.62), Color("b9b5a8"), 0.1, 0.6, Vector3(1.1, 0, 0))
	_part("CrossA", Vector3(0, 0.26, 0.313), Vector3(0.28, 0.09, 0.01), Color("b01818"), 0.0, 0.7)
	_part("CrossB", Vector3(0, 0.26, 0.314), Vector3(0.09, 0.28, 0.01), Color("b01818"), 0.0, 0.7)
	for k in 5: _part("Pack", Vector3(-0.36 + k * 0.18, 0.5, 0.05 * (k % 2)), Vector3(0.14, 0.1, 0.3), Color("d8d4c6") if k % 2 else Color("6f8f86"), 0.0, 0.8, Vector3(0, k * 0.3, 0))
