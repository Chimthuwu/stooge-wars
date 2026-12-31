extends SceneTree
# The moving floors and what is under them (dream/weave.gd), the places to go into (dream/ruins.gd), and what a
# biome does to people, beasts and the ground (dream/bloom.gd, beast.gd). PART=floor | street | under | doors | ruin | biome, or all.
#   godot --headless --path . --script res://tools/dream_biome_check.gd
const Weave := preload("res://dream/weave.gd")
const Beast := preload("res://dream/beast.gd")
const Catalog := preload("res://map_catalog.gd")
var game
var w
var p: CharacterBody3D
var passed := 0
var failed := 0
var going := false

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false

func _ticks(n: int) -> void:
	for i in n: await physics_frame

func _put(at: Vector3) -> void:
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	await _ticks(1)

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = Catalog.OPEN_WORLD
	game._build_arena()
	game._start_match()
	while game.game_state != "playing" or game.warming: await process_frame
	w = game.sky_world
	w.foes.tick = 1e9                 # nobody knocks you about while this is measured: tools/dream_foes_check.gd has them
	p = game.player
	var part := OS.get_environment("PART")
	if part in ["", "floor"]: await _floors()
	if part in ["", "street"]: await _streets()
	if part in ["", "tiles"]: await _fates()
	if part in ["", "under"]: await _under()
	if part in ["", "doors"]: await _doors()
	if part in ["", "ruin"]: await _ruins()
	if part in ["", "biome"]: await _biomes()
	print("RESULT dream_biome passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _local(f: Dictionary, q: Vector2) -> Vector3: return f.frame * Vector3(q.x, 0, q.y)

func _floors() -> void:
	var weave = w.weave
	_check(weave.floors.size() >= 6, "%d moving floors, %d crypts" % [weave.floors.size(), weave.crypts.size()])
	# What it says and what holds you up are the same thing, on every floor.
	for f in weave.floors:
		if f.name in ["street", "croft"] or (f.name == "lace" and (f.city + int(f.fold)) % 5 != 0): continue
		var some: Array = range(0, f.cells.size(), 1 if f.name == "plaza" else 9).map(func(i): return f.cells.values()[i])
		var ever_open := 0
		var whole := 0
		var share := 0.0
		var cycle := 0.0
		for entry in f.plan: cycle += float(entry[1])
		for s in int(cycle * 4.0):
			var n := 0
			for q in some: if weave.open_at(f, q, s * 0.25 - f.shift) < 0.5: n += 1
			var part: float = float(n) / some.size()
			share += part
			if part < 0.999: ever_open += 1
			else: whole += 1
		share /= int(cycle * 4.0)
		_check(whole * 0.25 >= 1.5 and whole * 0.25 <= 4.5 * f.plan.size() and share > 0.2 and share < 0.95, "%s of city %d: whole %.1f s in %.0f, %.0f%% there on average" % [f.name, f.city, whole * 0.25, cycle, share * 100])
	# Stand on tiles until they go.
	for index in [0, 3, 5]:
		await _tiles(weave.floors.filter(func(f): return f.name == ["plaza", "croft", "lace"][[0, 3, 5].find(index)])[index], 14)

func _tiles(f: Dictionary, many: int) -> void:
		var weave = w.weave
		var stood := 0
		var fell := 0
		var wrong := 0
		var tries := 0
		var cells: Array = f.cells.values()
		for k in many:
			var q: Vector2 = cells[(k * 37) % cells.size()]
			var solid: bool = weave.open_at(f, q, weave.clock()) < 0.05 and weave.open_at(f, q, weave.clock() + 0.3) < 0.1
			var gone: bool = weave.open_at(f, q, weave.clock()) > 0.95 and weave.open_at(f, q, weave.clock() + 0.3) > 0.9
			if not solid and not gone: continue
			tries += 1
			var at: Vector3 = _local(f, q)
			await _put(at + Vector3(0, 0.25, 0))
			await _ticks(14)
			var on: bool = absf(p.global_position.y - at.y) < 0.35 and p.is_on_floor()
			if solid and on: stood += 1
			elif gone and not on: fell += 1
			else:
				wrong += 1
				print("INFO tile at ", weave.open_at(f, q, weave.clock()), q, " solid ", solid, " but you are at ", p.global_position - at)
		_check(tries >= 5 and wrong <= 1, "%s %d: %d tiles held, %d let you through, %d wrong" % [f.name, f.city, stood, fell, wrong])

# The paving of the streets: some of it always open, most of it always there, nowhere for long; and under it a street.
func _streets() -> void:
	var weave = w.weave
	var streets: Array = weave.floors.filter(func(f): return f.name == "street")
	_check(streets.size() >= 30, "%d avenues with loose paving" % streets.size())
	for city in 6:
		var mine: Array = streets.filter(func(f): return f.city == city)
		var open := 0
		var all := 0
		var longest := 0.0
		var never := 0
		var out := 0.0
		for f in mine:
			var cells: Array = f.cells.values()
			for k in range(0, cells.size(), 9):
				var run := 0
				var ever := false
				out = maxf(out, cells[k].length())
				for s in 240:
					all += 1
					if weave.open_at(f, cells[k], 1000.0 + s * 0.5) > 0.5:
						open += 1
						run += 1
						ever = true
						longest = maxf(longest, run * 0.5)
					else: run = 0
				if not ever: never += 1
		_check(out > 135.0 and open > all * 0.06 and open < all * 0.35 and longest < 25.0, "city %d: %.0f%% of the street open at a time, out to %.0f m, longest %.0f s, %d never in two minutes" % [city, 100.0 * open / all, out, longest, never])
	for k in [1, 14, 27]: await _tiles(streets[k % streets.size()], 24)
	# Through it: the street below, not the bottom of the world. And its doors.
	var caught := 0
	var tries := 0
	var deeper := 0
	for k in 24:
		var f: Dictionary = streets[(k * 5) % streets.size()]
		var cells: Array = f.cells.values()
		var q: Vector2 = cells[(k * 53 + 7) % cells.size()]
		tries += 1
		await _put(_local(f, q) - Vector3(0, 2.6, 0))
		for i in 110:
			await physics_frame
			if p.is_on_floor(): break
		var low: float = (f.back * p.global_position).y
		if low > Weave.HALL - 2.0 and p.is_on_floor(): caught += 1
		elif low > Weave.DEEP - 14.0 and p.is_on_floor(): deeper += 1
		else: print("INFO city %d at %s: fell to %.1f" % [f.city, q, low])
	_check(caught >= tries * 0.7, "through the paving: of %d, %d land on the street below, %d on what is under that, %d on nothing" % [tries, caught, deeper, tries - caught - deeper])
	var led := 0
	var ways := 0
	for f in streets:
		for gate in w.gates.gates:
			if gate.front: continue      # these stand against a wall
			var at: Vector3 = f.back * gate.frame.origin
			if absf(at.y - Weave.HALL - 2.5) > 0.6 or Vector2(at.x, at.z).length() < 140.0 or Vector2(at.x, at.z).length() > 150.0: continue
			if not f.has("seen"): f.seen = true
			if int(fposmod(atan2(at.x, at.z), TAU) / TAU * f.fold) != int(fposmod(atan2(f.cells.values()[0].x, f.cells.values()[0].y), TAU) / TAU * f.fold): continue
			ways += 1
			var normal: Vector3 = gate.frame.basis.z.normalized()
			var before: int = w.gates.passed
			await _put(gate.frame.origin + normal * 1.6 - Vector3(0, 2.0, 0))
			for i in 50:
				p.velocity = Vector3(-normal.x * 7.0, p.velocity.y, -normal.z * 7.0)
				await physics_frame
				if w.gates.passed > before: break
			await _ticks(25)
			if w.gates.passed > before and (f.back * p.global_position).y > -1.0: led += 1
			else: print("INFO street door in %d left you at %s" % [f.city, f.back * p.global_position])
	_check(ways >= 10 and led == ways, "%d of %d doors down there lead up to the street" % [led, ways])

# Tiles that belong to another biome, on all four floors, and the people who live on the paving.
func _fates() -> void:
	var weave = w.weave
	var per := {}
	for f in weave.floors:
		for cell in f.cells: if Weave.fate_of(cell, f.city, f.name) > 0: per[f.name] = per.get(f.name, 0) + 1
	_check(per.size() == 4 and per.street > 900 and per.croft > 700, "tiles with a biome of their own: %s" % per)
	var changed := 0
	var tries := 0
	for f in [weave.floors.filter(func(g): return g.name == "street")[2], weave.floors.filter(func(g): return g.name == "croft")[9]]:
		for cell in f.cells:
			var kind := Weave.fate_of(cell, f.city, f.name) - 1
			if kind < 0 or kind == w.biome or tries >= 16: continue
			var q: Vector2 = f.cells[cell]
			if weave.open_at(f, q, weave.clock()) > 0.01 or weave.open_at(f, q, weave.clock() + 1.0) > 0.01: continue
			tries += 1
			await _put(_local(f, q) + Vector3(0, 0.6, 0))
			await _ticks(30)
			if w.biome == kind: changed += 1
			else: print("INFO tile of ", kind, " left it at ", w.biome, " floor ", p.is_on_floor())
	_check(tries >= 12 and changed >= tries - 1, "%d of %d of them change the world" % [changed, tries])
	# A minute with the people of one street.
	var city = weave.floors.filter(func(g): return g.name == "street")[0]
	await _put(city.frame * Vector3(0, 40, 90))
	var folk: Array = w.folk.people.filter(func(q): return (city.back * q.global_position).length() < 100.0 and absf((city.back * q.global_position).y) < 3.0)
	Weave.held = 900.0
	var on_air := 0
	var looked := 0
	var walked := 0.0
	var was := {}
	for i in 1800:
		Weave.held += 1.0 / 60.0
		p.global_position = city.frame * Vector3(0, 13, 70)
		p.velocity = Vector3.ZERO
		await physics_frame
		if i < 300 or i % 20: continue
		for q in folk.filter(func(o): return o.visible):
			var f: Dictionary = q.get_meta("floor", {})
			if f.is_empty(): continue
			var at: Vector3 = f.back * q.global_position
			looked += 1
			walked += at.distance_to(was.get(q, at))
			was[q] = at
			var cell: Vector2i = Weave.cell_at(Vector2(at.x, at.z))
			if f.cells.has(cell) and weave.open_at(f, f.cells[cell], Weave.held) > 0.5: on_air += 1
	Weave.held = -1.0
	_check(folk.size() >= 4 and looked > 200 and on_air < looked * 0.05, "%d people, seen %d times: stood on nothing %.1f%% of the time, walked %.0f m" % [folk.size(), looked, 100.0 * on_air / maxi(1, looked), walked])

func _under() -> void:
	var weave = w.weave
	# Through the plaza: the hall or the crypt catches you, and no fall is to the bottom of the world.
	for c in weave.crypts:
		var top: float = c.at.y - Weave.CRYPT
		var kept := 0
		for k in 4:
			var a: float = k * TAU / 4.0 + 0.3 + c.city
			await _put(Vector3(c.at.x + sin(a) * 20.0, top - 2.0, c.at.z + cos(a) * 20.0))
			var low := 0.0
			var trail := []
			var through: int = w.gates.passed
			for i in 190:
				await physics_frame
				low = p.global_position.y - top
				if i % 12 == 0: trail.append([(w.weave.floors[c.city].back * p.global_position).snapped(Vector3.ONE * 0.1), w.gates.passed - through])
				if p.is_on_floor() and low < Weave.HALL - 3.0: break
			if low > Weave.CRYPT - 3.0: kept += 1
			else: print("INFO city %d from %d: fell to %.0f, %s" % [c.city, k, low, trail])
		_check(kept == 4, "under city %d something catches you: %d of 4" % [c.city, kept])

func _doors() -> void:
	var weave = w.weave
	# And the doors take you back.
	var back := 0
	for c in weave.crypts:
		var top: float = c.at.y - Weave.CRYPT
		for gate in w.gates.gates if "gates" in w.gates else []:
			if gate.front: continue
			var from: Vector3 = gate.frame.origin
			if from.distance_to(c.at) > 31.0 or from.y > c.at.y + 6.0: continue
			var normal: Vector3 = gate.frame.basis.z.normalized()
			var before: int = w.gates.passed
			await _put(from + normal * 1.6)
			for i in 50:
				p.velocity = Vector3(-normal.x * 7.0, p.velocity.y, -normal.z * 7.0)
				await physics_frame
				if w.gates.passed > before: break
			await _ticks(60)
			if w.gates.passed > before and p.global_position.y > top - 1.0: back += 1
			else: print("INFO door in %d left you at %.1f from the plaza, passed %d" % [c.city, p.global_position.y - top, w.gates.passed - before])
	_check(back >= weave.crypts.size(), "%d crypt doors lead back up" % back)

func _ruins() -> void:
	var kinds: Array = w.ruins.places.map(func(r): return r.kind)
	_check(kinds.count("pyramid") >= 2 and kinds.count("house") >= 2, "pyramids and houses to go into: %s" % [kinds])
	for r in w.ruins.places:
		var good := 0
		for spot in r.spots:
			await _put(spot + Vector3(0, 0.3, 0))
			await _ticks(20)
			if p.is_on_floor() and p.global_position.distance_to(spot) < 1.2: good += 1
			else: print("INFO spot off by ", p.global_position - spot)
		_check(good == r.spots.size(), "%s at %d m: %d of %d places inside to stand" % [r.kind, r.at.y, good, r.spots.size()])
		# Up it, in jumps, the way a person would.
		var top: Vector3 = r.prize
		var node = w.ruins.get_children().filter(func(c): return c.position.distance_to(r.at) < 0.1)[0]
		if r.kind == "house":
			var at := 0
			for f in 5:
				var side := 1.0 if f % 2 == 0 else -1.0
				await _put(node.transform * Vector3(side * 5.35, f * 4.2 + 0.4, 5.6))
				var goal: Vector3 = node.transform * Vector3(side * 5.35, f * 4.2 + 4.2, -5.0)
				for i in 150:
					var d: Vector3 = goal - p.global_position
					p.rotation.y = atan2(-d.x, -d.z)
					Input.action_press("move_forward")
					await physics_frame
					if Vector2(d.x, d.z).length() < 0.8: break
				Input.action_release("move_forward")
				await _ticks(6)
				if absf(p.global_position.y - goal.y) < 0.5: at += 1
				else: print("INFO stairs ", f, " ended ", p.global_position - goal)
			_check(at == 5, "you can walk up all five flights: %d" % at)
		else:
			await _put(node.transform * Vector3(0.0, 0.5, 22.0 - 2.6))
			var goal: Vector3 = node.transform * Vector3(0, 0, 2.0)
			for i in 200:
				var d: Vector3 = goal - p.global_position
				p.rotation.y = atan2(-d.x, -d.z)
				Input.action_press("move_forward")
				await physics_frame
				if Vector2(d.x, d.z).length() < 5.0: break
			Input.action_release("move_forward")
			_check(Vector2(p.global_position.x - r.at.x, p.global_position.z - r.at.z).length() < 7.0, "and walk in at the door")

func _biomes() -> void:
	# In the lowest city, with people about and a dinosaur or two.
	var home: Vector3 = w.weave.crypts[1].at - Vector3(0, Weave.CRYPT, 0)
	await _put(home + Vector3(0, 1.4, 0))
	await _ticks(10)
	var kinds := {}
	for kind in [1, 2, 3, 4, 5, 6, 7, 8, 1]:
		p.global_position = home + Vector3(0, 1.4, 0)
		w.enter(kind)
		for i in 330:
			game.health = 100
			await physics_frame
		var near: Array = w.beasts.filter(func(b): return is_instance_valid(b) and b.alive and b.global_position.distance_to(home) < 110.0)
		var turned := near.filter(func(b): return b.biome == kind).size()
		var bodies := {}
		for b in near: bodies[b.kind] = int(bodies.get(b.kind, 0)) + 1
		var people: Array = w.folk.people.filter(func(q): return q.global_position.distance_to(home) < 80.0)
		var changed := people.filter(func(q): return int(q.get_meta("biome")) == kind).size()
		var monsters := people.filter(func(q): return q.has_meta("beast")).size()
		print("INFO biome %d: beasts %d/%d %s, people %d/%d, %d of them monsters" % [kind, turned, near.size(), bodies, changed, people.size(), monsters])
		_check(near.size() == 0 or turned >= near.size() * 0.7, "biome %d changes what hunts you" % kind)
		_check(people.size() == 0 or changed >= people.size() * 0.5, "biome %d changes the people" % kind)
		if kind == 8: _check(monsters > 0 and monsters >= changed * 0.8, "in horror they are all monsters: %d" % monsters)
		kinds[kind] = bodies.keys()
	_check(w.bloom.get_child_count() > 0, "the ground grew something")
	_check(w.beasts.size() < 60, "and the monsters do not pile up: %d" % w.beasts.size())
