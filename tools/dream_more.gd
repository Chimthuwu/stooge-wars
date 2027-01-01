extends SceneTree
# Finds room for the long belts and for everything in dream/more.gd, in the finished world, and saves it.
#   godot --headless --path . --script res://tools/dream_more.gd
# Then tools/dream_haul_check.gd with PART=more: it flies every flight. Any that does not come down where it
# should is taken out with DROP=0,6 (their numbers), and a
# belt that something stands in the way of with DROP=b0,b7. Nothing else changes.
const Plan := preload("res://dream/plan.gd")
const Haul := preload("res://dream/haul.gd")
const Gates := preload("res://dream/gates.gd")

# The planner, but it also asks the finished world what is there.
class Around extends "res://dream/plan.gd":
	var space: PhysicsDirectSpaceState3D
	var big: Array = []
	var box := BoxShape3D.new()
	var ask := PhysicsShapeQueryParameters3D.new()
	var hauls: Array = []
	var kept: Array = []              # the ways down from space that stay open; the others may be built in
	func solid(at: Vector3, size: Vector3, turn := Basis()) -> bool:
		box.size = size
		ask.shape = box
		ask.collision_mask = 1 | 2
		ask.transform = Transform3D(turn, at)
		return not space.intersect_shape(ask, 1).is_empty()
	func _taken(at: Vector3, half: float, but: Array = []) -> bool:
		# The quickest question first.
		if solid(at + Vector3(0, 1.4, 0), Vector3(half * 2.0 + 1.6, 6.0, half * 2.0 + 1.6)): return true
		if super._taken(at, half, but): return true
		for h: Transform3D in hauls:
			var p := h.affine_inverse() * at
			if absf(p.x) < 27.0 + half and absf(p.z) < 232.0 + half and p.y > -9.0 and p.y < 19.0: return true
		if at.y > 250.0:
			for s in kept:
				if Vector2(s.x - at.x, s.y - at.z).length() < half * 1.42 + 8.5: return true
		for thing in big:
			var d: Vector3 = thing[0] - at
			if absf(d.y) < 4.0 + float(thing[1]) * 0.6 and d.x * d.x + d.z * d.z < pow(half + float(thing[1]), 2.0): return true
		return false

var game
var w
var going := false
func _initialize() -> void:
	if OS.has_environment("DROP"):
		var made: Resource = load("res://dream/more.res")
		var flights: Array = made.get_meta("flights")
		var out := OS.get_environment("DROP").split(",")
		made.set_meta("flights", range(flights.size()).filter(func(i): return not str(i) in out and flights[i].goal.y < Plan.WALL_FROM - 20.0).map(func(i): return flights[i]))
		var belts: Array = made.get_meta("belts")
		made.set_meta("belts", range(belts.size()).filter(func(i): return not "b%d" % i in out).map(func(i): return belts[i]))
		print("DROPPED, ", made.get_meta("flights").size(), " left, ", ResourceSaver.save(made, "res://dream/more.res", ResourceSaver.FLAG_COMPRESS))
		quit()
		return
	OS.set_environment("DREAM_BARE", "1")
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	w.foes.tick = 1e9
	for i in 20: await physics_frame
	var p := Around.new()
	p.load_or_make()
	p.space = game.get_world_3d().direct_space_state
	p.big = w.orbit.solid.filter(func(t): return float(t[1]) > 5.0)
	for pool in w.folds.pools: p.big.append([pool.at, 15.0])
	p.kept = p.shafts.slice(0, 16)
	for r in p.routes.duplicate():
		p.routes.erase(r)
		p._keep(r)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	var cities: Array = p.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	var began := Time.get_ticks_msec()
	# The long lines: halfway between one city and the next, well apart from each other.
	for i in 5:
		var best := Transform3D()
		var most := -INF
		for k in 72:
			for y in [40.0, 50.0, 60.0, 70.0]:
				for r in [340.0, 365.0, 390.0]:
					var a: float = TAU * k / 72.0
					var mid := Vector3(sin(a) * r, cities[i].at.y + y, cos(a) * r)
					var frame := Transform3D(Basis(Vector3.UP, a + PI * 0.5), mid)
					# Near both cities, not over the last one, and as low as it goes.
					var score: float = -absf(y - 50.0) - r * 0.1 - absf(angle_difference(a, i * TAU * 0.4)) * 12.0
					if score <= most or p.solid(mid + Vector3(0, 5, 0), Vector3(50, 26, 476), frame.basis): continue
					var ok := true
					for z in range(-12, 13):
						for x in [-20.0, 0.0, 12.0]:
							if ok and p._taken(frame * Vector3(x, 2, z * 19.5), 9.0): ok = false
					if ok:
						most = score
						best = frame
		if most == -INF: print("NO ROOM for line ", i)
		else: p.hauls.append(best)
		print("LINE ", i, " ", best.origin.round(), " ms ", Time.get_ticks_msec() - began)
	# What needs the most room goes first.
	var made: Array = []
	var firm: Array = []
	for route in p.routes:
		for step in route.steps:
			if step.kind in ["rest", "biome"]: firm.append([step, 0])
	var mixed := range(firm.size())
	for k in range(mixed.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var keep = mixed[k]
		mixed[k] = mixed[j]
		mixed[j] = keep
	var flights := _flights(p, firm, mixed)
	print("FLIGHTS ", flights.map(func(f): return [int(f.base.y), int(f.goal.y)]), " ms ", Time.get_ticks_msec() - began)
	# Round the sides of every city, up from its gates: what you see when you look over the edge.
	var round_: int = made.size()
	for i in cities.size():
		for k in 3:
			# Out of a gate; or, if something stands there, on from a step that is outside already.
			var route := {}
			var from: Array = []
			for g in 6: from.append([cities[i].doors[(k * 2 + g) % 6][0], 1.5])
			for f in firm:
				var off := Vector2(f[0].at.x - cities[i].at.x, f[0].at.z - cities[i].at.z).length()
				if off > 180.0 and off < 262.0 and f[0].at.y > cities[i].at.y - 14.0 and f[0].at.y < cities[i].at.y + 22.0: from.insert(3 + rng.randi() % (from.size() - 2), [f[0].at, float(f[0].half)])
			var enough := Time.get_ticks_msec() + 1800
			for start in from:
				if Time.get_ticks_msec() > enough: break
				for spin in [1.0, -1.0]:
					var one := _spiral(p, cities[i], start, spin * (1.0 if (k + i) % 2 else -1.0), rng)
					if not one.is_empty() and (route.is_empty() or one.steps.size() > route.steps.size()): route = one
				if not route.is_empty() and route.steps.size() > 30: break
			if route.is_empty(): continue
			p._keep(route)
			made.append(route)
	print("ROUND ", made.slice(round_).map(func(r): return r.steps.size()), " ms ", Time.get_ticks_msec() - began)
	# More ways up, out of every gate, and to the docks of the lines.
	for i in cities.size():
		var from: Dictionary = cities[i]
		var goals: Array = p.islands.filter(func(q): return q.piece == "#lotus" and q.at.y > from.at.y + 50.0 and q.at.y < from.at.y + 330.0)
		if goals.is_empty(): goals = p.islands.filter(func(q): return q.band == "heaven")
		if i < p.hauls.size():
			for k in 2:
				var dock: Vector3 = p.hauls[i] * Vector3(Haul.DOCK_X - 6.0, 0, Haul.DOCKS[k] + 9.0)
				goals.push_front({"id": -5, "at": dock, "piece": "dock", "half": 5.0, "doors": [[dock, -p.hauls[i].basis.x]], "band": from.band})
		var got := 0
		# From a step of a way that is there already, so what is new hangs together with what is old.
		var starts: Array = []
		for r in p.routes:
			for step in r.steps:
				if step.kind in ["rest", "hop", "biome", "ledge"] and step.at.y > from.at.y - 12.0 and step.at.y < from.at.y + 62.0: starts.append(step)
		var until := Time.get_ticks_msec() + 3500
		var tries := 0
		while got < 9 and Time.get_ticks_msec() < until and not starts.is_empty():
			tries += 1
			var step: Dictionary = starts[rng.randi() % starts.size()]
			var out := Vector3(step.at.x - from.at.x, 0, step.at.z - from.at.z).normalized().rotated(Vector3.UP, rng.randf_range(-1.4, 1.4))
			var route := p._try_route(step.at, float(step.half), goals[tries % goals.size()], from.band, [from.id], false, out, 3 + tries)
			if route.is_empty() or route.steps.size() < 6: continue
			route.from = from.id
			p._keep(route)
			made.append(route)
			got += 1
		print("CITY ", i, " more ways ", got, " of ", tries, " tries, from ", starts.size(), " ms ", Time.get_ticks_msec() - began)
	# Belts from one way to another.
	var rests: Array = []
	for r in p.routes.size():
		for step in p.routes[r].steps:
			if step.kind in ["rest", "biome", "hop"] and float(step.half) > 1.9: rests.append([step, r])
	var belts: Array = []
	var used := {}
	var order := range(rests.size())
	for k in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var keep = order[k]
		order[k] = order[j]
		order[j] = keep
	for a in order:
		if belts.size() >= 44: break
		var from: Dictionary = rests[a][0]
		if from.at.y > 790.0 or belts.any(func(b): return b[0].distance_to(from.at) < 42.0 or b[1].distance_to(from.at) < 24.0): continue
		var pick := []
		for b in rests:
			var d: Vector3 = b[0].at - from.at
			var flat := Vector2(d.x, d.z).length()
			if b[1] == rests[a][1] or flat < 40.0 or flat > 130.0 or absf(d.y) > flat * 0.16: continue
			var way := Vector3(d.x, 0, d.z) / flat
			var start: Vector3 = from.at + way * (float(from.half) + 1.6) + Vector3(0, 0.1, 0)
			var end: Vector3 = b[0].at - way * (float(b[0].half) + 1.6) + Vector3(0, 0.1, 0)
			if not pick.is_empty() and pick[0].distance_to(pick[1]) > start.distance_to(end): continue
			var line: float = start.distance_to(end)
			var turn := Basis.looking_at(start - end, Vector3.UP)
			if p.solid((start + end) * 0.5 + Vector3(0, 1.2, 0), Vector3(4.6, 5.0, line - 1.0), turn): continue
			var ok := true
			for k in range(1, int(line / 6.0)):
				if ok and _over(p, start.lerp(end, k * 6.0 / line)): ok = false
			if ok: pick = [start, end]
		if pick.is_empty(): continue
		belts.append(pick)
		for k in range(0, int(pick[0].distance_to(pick[1]) / 4.0) + 1):
			var at: Vector3 = pick[0].move_toward(pick[1], k * 4.0)
			p._mark(at, {"at": at, "half": 2.4})
	print("BELTS ", belts.size(), " long ", belts.map(func(b): return int(b[0].distance_to(b[1]))), " ms ", Time.get_ticks_msec() - began)
	# The rest: beside something you can stand on.
	var found := {"fields": [], "mills": [], "beams": []}
	for kind in [["mills", 14.0, 5.0, 26], ["beams", 17.0, 5.0, 22], ["fields", 9.5, 20.0, 34]]:
		for a in order:
			if found[kind[0]].size() >= kind[3]: break
			var from: Dictionary = rests[a][0]
			if from.at.y > (790.0 if kind[0] == "fields" else 1150.0) or found[kind[0]].any(func(f): return f.distance_to(from.at) < 62.0): continue
			for k in 8:
				var out := Vector3(sin(k * PI / 4.0), 0, cos(k * PI / 4.0))
				var at: Vector3 = from.at + out * (float(from.half) + float(kind[1]) + (4.0 if kind[0] == "fields" else 2.6)) + Vector3(0, 0.3, 0)
				if p.solid(at + Vector3(0, float(kind[2]) * 0.5 - 1.0, 0), Vector3(float(kind[1]) * 2.0, float(kind[2]) + 6.0, float(kind[1]) * 2.0)): continue
				var ok := true
				for q in 9:
					var spot := at + (Vector3.ZERO if q == 8 else Vector3(sin(q * PI / 4.0), 0, cos(q * PI / 4.0)) * float(kind[1]) * 0.75)
					if ok and (_over(p, spot, 3.0 if kind[0] == "fields" else 4.5) or (kind[0] == "fields" and _over(p, spot + Vector3(0, 9, 0), 2.0))): ok = false
				if not ok: continue
				found[kind[0]].append(at)
				for q in 9: p._mark(at + (Vector3.ZERO if q == 8 else Vector3(sin(q * PI / 4.0), 0, cos(q * PI / 4.0)) * float(kind[1]) * 0.75), {"at": at + (Vector3.ZERO if q == 8 else Vector3(sin(q * PI / 4.0), 0, cos(q * PI / 4.0)) * float(kind[1]) * 0.75), "half": float(kind[1]) * 0.45})
				break
		print(kind[0], " ", found[kind[0]].size(), " ms ", Time.get_ticks_msec() - began)
	var out := Resource.new()
	out.set_meta("hauls", p.hauls)
	out.set_meta("routes", made)
	out.set_meta("belts", belts)
	out.set_meta("shafts", p.kept)
	out.set_meta("flights", flights)
	for key in found: out.set_meta(key, found[key])
	out.set_meta("source", Plan.source())
	var err := ResourceSaver.save(out, "res://dream/more.res", ResourceSaver.FLAG_COMPRESS)
	print("MORE saved ", err, " lines=", p.hauls.size(), " routes=", made.size(), " steps=", made.reduce(func(a, r): return a + r.steps.size(), 0))
	quit()

# A way round the outside of a city, going up as it goes.
func _spiral(p: Around, city: Dictionary, from: Array, spin: float, rng: RandomNumberGenerator) -> Dictionary:
	var start: Vector3 = from[0]
	var steps: Array = []
	var here: Vector3 = start
	var half: float = from[1]
	var kinds := ["hop", "hop", "pad", "hop", "ledge", "hop", "mover", "rest", "hop", "biome", "hop", "spin", "pad", "hop", "crumble", "hop", "rest"]
	var plain := false
	while steps.size() < 46:
		var kind: String = kinds[steps.size() % kinds.size()] if steps.size() > 0 and not plain else "hop"
		if here.y > city.at.y + 84.0 and kind == "pad": kind = "hop"
		var spec: Array = p.KINDS[kind]
		var wide: float = spec[2] if kind != "hop" else rng.randf_range(1.9, 2.8)
		var want: float = half + float(spec[1]) + wide
		var out := Vector3(here.x - city.at.x, 0, here.z - city.at.z)
		var along := out.normalized().cross(Vector3.UP) * spin
		var put := {}
		for bend in [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.3, 1.6]:
			for rise in [float(spec[0]), float(spec[0]) * 0.4, -0.8]:
				if kind == "pad" and rise < 5.0: continue
				# Outwards when something is in the way, and back in towards 205 m off when nothing is.
				var lean: float = bend + clampf((205.0 - out.length()) / 60.0, -0.5, 0.6)
				if steps.is_empty(): lean = 1.45 - absf(bend)
				var dir := (along * cos(lean) + out.normalized() * sin(lean)).normalized()
				var at := here + dir * want
				at.y = here.y + rise
				if p._step_blocked(at, wide, kind, here, steps): continue
				put = {"kind": kind, "at": at, "half": wide, "dir": dir, "phase": rng.randf()}
				if kind == "pad": put.foot = here
				if kind == "biome": put.biome = rng.randi()
				break
			if not put.is_empty(): break
		if put.is_empty():
			# Once more with something small, and if that will not go either, this is where it ends.
			if not plain:
				plain = true
				continue
			break
		steps.append(put)
		plain = false
		here = put.at
		half = wide
	if steps.size() < 9: return {}
	return {"from": city.id, "to": -1, "band": city.band, "hard": false, "goal": here, "steps": steps, "start": start, "start_half": from[1]}

# Four doors that throw you from one to the next, beside a step, and a step a hundred metres up to come down on.
func _flights(p: Around, rests: Array, order: Array) -> Array:
	var out: Array = []
	var until := Time.get_ticks_msec() + 12000
	var why := [0, 0, 0]
	for a in order:
		if out.size() >= 18 or Time.get_ticks_msec() > until: break
		var from: Dictionary = rests[a][0]
		if from.at.y > 900.0 or not from.kind in ["rest", "biome"] or out.any(func(f): return f.base.distance_to(from.at) < 80.0): continue
		for q in 12:
			var way := Vector3(sin(q * PI / 6.0), 0, cos(q * PI / 6.0))
			var base: Vector3 = from.at + way * (float(from.half) + 7.0) + Vector3(0, 0.4, 0)
			why[0] += 1
			if _over(p, base, 3.0): continue
			why[1] += 1
			var catches: Array = []
			var throws: Array = []
			# To and fro across a gap 34 m wide, each throw starting over where the last was caught.
			var ok := true
			var side := way.cross(Vector3.UP)
			for k in 4:
				var s := 1.0 if k % 2 else -1.0
				throws.append(base + way * 18.0 + way * s * 17.0 + side * (k * 3.0 - 4.5) + Vector3(0, 9.0 + k * 25.0, 0))
				if k < 3: catches.append(base + way * 18.0 - way * s * 17.0 + side * (k * 3.0 - 3.0) + Vector3(0, 9.0 + k * 25.0 + 14.0, 0))
			for k in 3:
				if ok and (_blocked(p, throws[k] + Vector3(0, 0.9, 0), catches[k], 6.0) or p.solid(catches[k], Vector3(8, 8, 8)) or p.solid(throws[k], Vector3(6, 7, 6))): ok = false
			if not ok: continue
			why[2] += 1
			var goal := Vector3.INF
			for b in rests:
				var to: Vector3 = b[0].at
				if to.y > Plan.WALL_FROM - 20.0: continue      # the wall is climbed, not flown over
				var flat := Vector2(to.x - throws[3].x, to.z - throws[3].z).length()
				if float(b[0].half) < 2.3 or flat < 16.0 or flat > 85.0 or absf(to.y - throws[3].y - 5.0) > 13.0: continue
				if _blocked(p, throws[3], to + Vector3(0, 2.0, 0), 5.0): continue
				goal = to
				break
			if not goal.is_finite(): continue
			out.append({"base": base, "way": way, "throws": throws, "catches": catches, "goal": goal})
			for at in throws + catches + [base]: p._mark(at, {"at": at, "half": 4.5})
			for k in 3:
				for t in [0.25, 0.5, 0.75]:
					var mid: Vector3 = throws[k].lerp(catches[k], t) + Vector3(0, 4, 0)
					p._mark(mid, {"at": mid, "half": 3.0})
			break
	print("tried, with a foot, with a clear way up: ", why)
	return out

# Whether anything is in the way of a throw, by the box it stays inside.
func _blocked(p: Around, a: Vector3, b: Vector3, over: float) -> bool:
	var top := maxf(a.y, b.y) + over
	for i in range(1, 14):
		var t := i / 14.0
		var at := a.lerp(b, t)
		# Near enough the shape of it.
		at.y = lerpf(a.y, b.y, t) + 4.0 * t * (1.0 - t) * (top - (a.y + b.y) * 0.5)
		if i < 13 and i > 1 and (p.solid(at, Vector3(4, 5, 4)) or _over(p, at, 1.6)): return true
	return false

# Whether something else is there, by the plan and by the ways made here, which are not built yet.
func _over(p: Around, at: Vector3, half := 1.9) -> bool:
	if p._taken(at, half): return true
	var cell := Vector3i((at / 16.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for step in p._step_cells.get(cell + Vector3i(x, y, z), []):
					if absf(step.at.y - at.y) < 5.0 and Vector2(step.at.x - at.x, step.at.z - at.z).length() < float(step.half) * 1.42 + half + 0.4: return true
	return false
