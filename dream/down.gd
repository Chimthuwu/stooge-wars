extends "res://sky/depths.gd"
# The way down in the open world. Platform 0 is a long way under everything, in the dark. Land on it and,
# after a moment, two or three more turn up. Land on one of those and there is more: never a stair you can
# see the end of. No two alike, nothing in a ring, and some of it moves.
#   route: every step in order, one `batch` each, so `unlocked` is how many exist (mp.gd sends that number).
#   Standing on step i brings the way as far as i + see. Never past a station until you stand on it.
# Moving pieces run off the wall clock, so a room sees them in the same place.

const Dress := preload("res://dream/dress.gd")
const WIDE := 62.0            # how far from the middle the way wanders
const CLEAR := 9.0            # height kept between steps that pass over one another
const GROUND := ["concrete_moss", "dark_rock", "castle_brick_07", "old_stone_wall", "rusty_metal_02", "burned_ground_01"]
# What turns up in each layer, commonest first by repetition.
const MIX := [
	["slab", "disc", "plank", "shards", "belt", "tilt", "stairs", "mover", "crumble", "cross"],
	["belt", "ring", "keys", "orbit", "plank", "phase", "tilt", "turntable", "disc", "swing", "shards"],
	["hand", "eye", "turntable", "phase", "belt", "orbit", "clock", "sinker", "keys", "ring", "swing", "spin"],
	["hand", "cross", "teeth", "sinker", "eye", "belt", "swing", "crumble", "clock", "shards"],
	["teeth", "belt", "belt", "swing", "crumble", "sinker", "mover", "shards", "plank", "cross"],
	["belt", "crumble", "spin", "swing", "shards", "sinker", "ring", "orbit", "tilt", "teeth"],
]
const STILL := ["slab", "disc", "shards", "tilt", "stairs", "cross", "ring", "keys", "hand", "eye", "clock", "teeth", "station"]

var dress
var moving: Array = []        # {kind, body, step, shapes, look, on, gone, stood, low, i}
var live := {}                # step index -> true once it can be stood on
var under := -1               # the step you are on
var first := false
var waits: Array = []         # [seconds left, step]
var clock_now := 0.0

func _init() -> void:
	thread = 80.0
	gate_from = 60

func _zone(at: Vector3) -> Dictionary: return _zone_of(world.number_at(at.y))

func _layer(number: int) -> int:
	var zones: Array = world.depth_zones()
	for i in zones.size():
		if number >= int(zones[i].below): return i
	return zones.size() - 1

# ---------------------------------------------------------------- the plan

func _shape(kind: String, rng: RandomNumberGenerator) -> Dictionary:
	# r: as far as any of it goes, moving or not. land: how far from the middle there is surely floor.
	var s := {"kind": kind, "a": 0.0, "b": 0.0, "r": 3.0, "land": 2.0, "seed": rng.randi()}
	match kind:
		"slab":
			s.a = rng.randf_range(3.2, 9.0)
			s.b = rng.randf_range(3.0, 5.5)
		"disc", "eye", "clock": s.a = rng.randf_range(2.6, 4.8)
		"plank", "spin":
			s.a = rng.randf_range(2.0, 2.6)
			s.b = rng.randf_range(12.0, 18.0)
		"cross":
			s.a = 2.0
			s.b = rng.randf_range(9.0, 13.0)
		"ring": s.a = rng.randf_range(4.6, 6.0)
		"turntable": s.a = rng.randf_range(4.0, 5.6)
		"belt":
			s.a = rng.randf_range(3.2, 4.2)
			s.b = rng.randf_range(12.0, 21.0)
		"tilt":
			s.a = rng.randf_range(5.5, 8.0)
			s.b = rng.randf_range(5.0, 7.0)
		"shards", "stairs", "teeth": s.a = rng.randf_range(4.0, 5.2)
		"keys":
			s.a = rng.randf_range(9.0, 14.0)
			s.b = 4.6
		"hand": s.a = 6.0
		_:   # mover, orbit, sinker, crumble, phase, swing
			s.a = rng.randf_range(3.4, 5.4)
			s.b = rng.randf_range(3.0, 4.6)
	s.r = maxf(s.a, s.b) * 0.5 if kind in ["slab", "plank", "spin", "cross", "belt", "tilt", "keys", "crumble", "phase", "sinker"] else float(s.a)
	s.r = {"mover": s.a * 0.5 + 5.5, "orbit": s.a * 0.5 + 4.5, "swing": s.a * 0.5 + 5.5, "hand": 7.5}.get(kind, s.r + 0.5)
	s.land = clampf((minf(s.a, s.b) if s.b > 0.0 else float(s.a) * 1.4) * 0.5, 1.0, 3.5)
	return s

func _plan() -> void:
	middle = Vector3.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ROUTE_SEED, "down"])
	zero = Vector3(0, world.zero_y, 0)
	zero_base = zero
	var taken: Array = [[zero, 5.0]]      # [at, radius]
	var walls: Array = []                 # the set pieces: [at, radius]
	var last := {"at": zero, "r": 4.0, "land": 3.0}
	var heading := rng.randf() * TAU
	var recent: Array = []
	var sets: Array = world.DEEP_SETS
	var next_set := 0
	for s in STATIONS.size():
		var goal: float = world.height_of(STATIONS[s][0])
		var guard := 0
		while guard < 400:
			guard += 1
			var left: float = last.at.y - goal
			var final := left < 34.0
			var layer := _layer(world.number_at(last.at.y - 4.0))
			var mix: Array = MIX[mini(layer, MIX.size() - 1)].filter(func(k): return not recent.has(k))
			var made: Dictionary = {}
			for attempt in 240:
				var kind: String = "station" if final else mix[rng.randi() % mix.size()]
				var here := _shape(kind, rng)
				if final:
					here.a = 20.0 if s < STATIONS.size() - 1 else 44.0
					here.r = here.a * 0.5 + 1.0
					here.land = here.a * 0.5
				# Now and then hardly down at all, or up a little; now and then a long way.
				var mood := rng.randf()
				var drop := rng.randf_range(-1.8, 4.0) if mood < 0.24 else (rng.randf_range(9.0, 19.0) if mood < 0.7 else rng.randf_range(20.0, 33.0))
				if final: drop = left
				elif left - drop < 9.0: drop = rng.randf_range(9.0, maxf(9.5, left - 9.0))
				var gap := rng.randf_range(2.5, 5.5) if drop < 5.0 else rng.randf_range(2.0, clampf(6.0 + drop * 0.3, 7.0, 13.0))
				if attempt > 120: gap *= 0.7
				# It doubles back, cuts across and wanders; it never settles into a turn.
				var way: float = heading + [0.0, 0.7, -0.8, 1.7, -1.6, 2.6, -2.7][rng.randi() % 7] + rng.randf_range(-0.35, 0.35)
				var long: float = float(last.land) + float(here.land) + gap
				var at: Vector3 = last.at + Vector3(sin(way) * long, -drop, cos(way) * long)
				if final: at.y = goal
				if Vector2(at.x, at.z).length() > WIDE: continue
				if taken.any(func(t): return absf(t[0].y - at.y) < CLEAR and Vector2(t[0].x - at.x, t[0].z - at.z).length() < float(t[1]) + float(here.r) + 1.0): continue
				if walls.any(func(w): return at.y < w[0].y + 50.0 and at.y > w[0].y - 34.0 and Vector2(w[0].x - at.x, w[0].z - at.z).length() < float(w[1]) + float(here.r)): continue
				heading = way
				made = here
				made.at = at
				break
			if made.is_empty():
				# Boxed in: straight on, a long way down, is always free.
				made = _shape("disc", rng)
				made.at = Vector3(last.at.x * 0.6 + 5.0, last.at.y - minf(30.0, left - 9.0), last.at.z * 0.6)
			made.merge({"half": float(made.a) * 0.5 if made.kind == "station" else float(made.land), "station": s if final else -1, "batch": route.size(), "mover": not made.kind in ["slab", "disc", "station"],
				"turn": rng.randf() * TAU, "way": heading, "phase": rng.randf(), "see": 1 if final else [1, 2, 2, 3][rng.randi() % 4], "enter": rng.randi() % 4, "extra": {}})
			route.append(made)
			taken.append([made.at, made.r])
			recent.append(made.kind)
			if recent.size() > 4: recent.pop_front()
			# A place to be found off to one side, once the way is down to it.
			if not final and next_set < sets.size() and made.kind in STILL and made.at.y < world.height_of(sets[next_set][1]) + 8.0:
				var half := 32.0
				for cut in world.Plan.Cuts.LIST:
					if cut.name == sets[next_set][0]: half = cut.half
				var best := -INF
				var side := Vector3.RIGHT
				for k in 24:
					var way := Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0))
					var centre: Vector3 = made.at + way * (float(made.half) + 26.0 + half)
					var room := INF
					for t in taken:
						if t[0].y > centre.y - 34.0 and t[0].y < centre.y + 50.0 and t[0] != made.at: room = minf(room, Vector2(t[0].x - centre.x, t[0].z - centre.z).length() - float(t[1]) - half * 1.3)
					room = minf(room, 20.0) + Vector2(centre.x, centre.z).length() * 0.05
					if room > best:
						best = room
						side = way
				made["set"] = next_set
				made["side"] = side
				walls.append([made.at + side * (float(made.half) + 26.0 + half), half * 1.35])
				next_set += 1
			# Something to one side that is not the way: worth it, or not.
			elif not final and rng.randf() < 0.3:
				for attempt in 30:
					var other := _shape(["slab", "disc", "shards", "eye", "cross"][rng.randi() % 5], rng)
					var way := heading + PI * rng.randf_range(0.4, 1.6)
					var long: float = float(made.land) + float(other.land) + rng.randf_range(4.0, 9.0)
					var at: Vector3 = made.at + Vector3(sin(way) * long, -rng.randf_range(1.0, 9.0), cos(way) * long)
					if taken.any(func(t): return absf(t[0].y - at.y) < CLEAR and Vector2(t[0].x - at.x, t[0].z - at.z).length() < float(t[1]) + float(other.r) + 1.0): continue
					if walls.any(func(w): return at.y < w[0].y + 50.0 and at.y > w[0].y - 34.0 and Vector2(w[0].x - at.x, w[0].z - at.z).length() < float(w[1]) + float(other.r)): continue
					other.merge({"at": at, "turn": rng.randf() * TAU, "gift": rng.randi() % 3})
					made.extra = other
					taken.append([at, other.r])
					break
			last = made
			if final: break

func _build_route() -> void:
	dress = Dress.new()
	add_child(dress)
	dress.ready_for(world)
	for i in route.size():
		var holder := Node3D.new()
		add_child(holder)
		holder.visible = false
		batches.append({"node": holder, "steps": [], "high": route[i].at.y, "low": route[i].at.y})

# ---------------------------------------------------------------- what they are made of

func _skin(layer: int) -> StandardMaterial3D:
	return world._shared(["down", layer], func():
		var zone: Dictionary = world.depth_zones()[layer]
		var made := StandardMaterial3D.new()
		var tint: Color = Color(zone.rim).lerp(Color.WHITE, 0.45)
		made.albedo_color = Color(tint.r * 1.5, tint.g * 1.5, tint.b * 1.5)
		made.albedo_texture = load("res://art/surface/%s_a.jpg" % GROUND[layer])
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/%s_n.jpg" % GROUND[layer])
		made.roughness = 0.9
		made.uv1_triplanar = true      # its own space, so what moves keeps its grain
		made.uv1_scale = Vector3.ONE * 0.4
		return made)

# One solid piece of a step: what you see and what you stand on.
func _part(body: Node3D, look: Node3D, at: Vector3, size: Vector3, material: Material, turn := Vector3.ZERO, drum := false) -> void:
	var where := Transform3D(Basis.from_euler(turn), at)
	var mesh: Mesh
	var shape := CollisionShape3D.new()
	if drum:
		mesh = world._shared(["down drum", size], func():
			var made := CylinderMesh.new()
			made.top_radius = size.x * 0.5
			made.bottom_radius = size.x * 0.44
			made.height = size.y
			made.radial_segments = 28
			made.rings = 0
			return made)
		var round_ := CylinderShape3D.new()
		round_.radius = size.x * 0.5
		round_.height = size.y
		shape.shape = round_
	else:
		mesh = world.box_mesh(size)
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
	shape.transform = where
	shape.disabled = true
	body.add_child(shape)
	var shown: MeshInstance3D = world.decoration(look, at, mesh, material)
	shown.transform = where

func _lit(look: Node3D, at: Vector3, size: Vector3, colour: Color, turn := 0.0) -> MeshInstance3D:
	return world.decoration(look, at, world.box_mesh(size), world.glow_of(colour), turn)

const BELT := """
shader_type spatial;
uniform vec3 tint;
uniform float speed;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float z = p.z - TIME * speed;
	float arrow = fract((z - abs(p.x) * 0.9 * -sign(speed)) * 0.42);
	float on = smoothstep(0.0, 0.05, arrow) * smoothstep(0.36, 0.3, arrow) * step(abs(p.x), 1.35);
	float slat = smoothstep(0.0, 0.08, abs(fract(z * 1.7) - 0.5));
	ALBEDO = mix(vec3(0.05), vec3(0.14, 0.13, 0.15), slat);
	EMISSION = tint * on * 0.9;
	ROUGHNESS = 0.6;
}
"""

# The pieces of a step, round its own middle, its top at 0. Returns the body that holds you.
func _make(node: Node3D, step: Dictionary, layer: int, rim: Color, index: int) -> Dictionary:
	var kind: String = step.kind
	var moves := kind in ["mover", "orbit", "sinker", "crumble", "phase", "swing", "spin"]
	var body: PhysicsBody3D = AnimatableBody3D.new() if moves else StaticBody3D.new()
	if moves:
		body.sync_to_physics = false
		body.collision_layer = 3
	body.rotation.y = step.turn
	body.set_meta("down", index)
	node.add_child(body)
	var look := Node3D.new()
	body.add_child(look)
	var skin := _skin(layer)
	var dark: Material = world.matte_of(Color(0.09, 0.08, 0.09))
	var bone: Material = world.matte_of(Color(0.72, 0.66, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = step.seed
	var a: float = step.a
	var b: float = step.b
	match kind:
		"disc": _part(body, look, Vector3(0, -0.6, 0), Vector3(a * 2.0, 1.2, a * 2.0), skin, Vector3.ZERO, true)
		"station":
			_part(body, look, Vector3(0, -0.8, 0), Vector3(a, 1.6, a), skin, Vector3.ZERO, true)
			for k in 28:
				var way := TAU * k / 28.0
				_lit(look, Vector3(sin(way), 0, cos(way)) * (a * 0.5 - 0.5) + Vector3(0, 0.02, 0), Vector3(1.0, 0.05, 0.18), rim, way)
		"plank":
			for k in 5: _part(body, look, Vector3(rng.randf_range(-0.12, 0.12), -0.3, (k - 2) * b / 5.0), Vector3(a, 0.6, b / 5.0 - 0.1), skin, Vector3(0, rng.randf_range(-0.03, 0.03), 0))
		"spin":
			_part(body, look, Vector3(0, -0.35, 0), Vector3(a, 0.7, b), skin)
			_part(body, look, Vector3(0, -0.4, 0), Vector3(a * 1.7, 0.78, a * 1.7), dark, Vector3.ZERO, true)
			for end in [-1.0, 1.0]: _lit(look, Vector3(0, 0.02, end * (b * 0.5 - 0.3)), Vector3(a, 0.05, 0.25), Color(1.0, 0.85, 0.2))
		"cross":
			_part(body, look, Vector3(0, -0.5, 0), Vector3(a, 1.0, b), skin)
			_part(body, look, Vector3(0, -0.49, b * 0.16), Vector3(b * 0.62, 0.98, a), skin)
		"ring":
			for k in 12:
				var way := TAU * k / 12.0
				_part(body, look, Vector3(sin(way), 0, cos(way)) * (a - 1.3) + Vector3(0, -0.45, 0), Vector3(TAU * (a - 1.3) / 12.0 + 0.55, 0.9, 2.6), skin, Vector3(0, way, 0))
				_lit(look, Vector3(sin(way), 0, cos(way)) * (a - 2.55) + Vector3(0, 0.02, 0), Vector3(TAU * (a - 2.5) / 12.0 - 0.2, 0.05, 0.12), rim, way)
		"turntable":
			_part(body, look, Vector3(0, -0.4, 0), Vector3(a * 2.0, 0.8, a * 2.0), skin, Vector3.ZERO, true)
			for k in 6: _lit(look, Vector3(sin(TAU * k / 6.0), 0, cos(TAU * k / 6.0)) * a * 0.55 + Vector3(0, 0.02, 0), Vector3(0.16, 0.05, a * 0.75), rim if k % 2 else rim.lightened(0.5), TAU * k / 6.0)
			var fast: float = 1.7 if step.phase > 0.5 else -1.7
			body.constant_angular_velocity = Vector3(0, fast, 0)
			moving.append({"kind": kind, "look": look, "node": node, "speed": fast, "i": index})
		"belt":
			_part(body, look, Vector3(0, -0.45, 0), Vector3(a, 0.9, b), dark)
			var speed: float = (6.5 + 2.5 * step.phase) * (1.0 if int(step.seed) % 2 else -1.0)
			body.constant_linear_velocity = Basis(Vector3.UP, step.turn) * Vector3(0, 0, speed)
			var strip := ShaderMaterial.new()
			strip.shader = world._shared(["belt shader"], func():
				var made := Shader.new()
				made.code = BELT
				return made)
			strip.set_shader_parameter("tint", Vector3(rim.r, rim.g, rim.b).lerp(Vector3(1.0, 0.75, 0.25), 0.45))
			strip.set_shader_parameter("speed", speed)
			world.decoration(look, Vector3(0, 0.0, 0), world.box_mesh(Vector3(a - 0.5, 0.04, b)), strip)
			for end in [-1.0, 1.0]:
				var roll: MeshInstance3D = world.decoration(look, Vector3(0, -0.5, end * b * 0.5), dress.meshes.tube, bone)
				roll.rotation.z = PI * 0.5
				roll.scale = Vector3(1.0, a + 0.5, 1.0)
		"tilt": _part(body, look, Vector3(0, -0.6, 0), Vector3(a, 1.0, b), skin, Vector3(rng.randf_range(0.12, 0.3) * (1.0 if rng.randf() < 0.5 else -1.0), 0, rng.randf_range(-0.12, 0.12)))
		"shards":
			for k in 6:
				var way := TAU * k / 6.0 + rng.randf_range(-0.25, 0.25)
				var out := 0.0 if k == 0 else a * rng.randf_range(0.5, 0.72)
				_part(body, look, Vector3(sin(way) * out, -0.6 + rng.randf_range(-0.5, 0.4), cos(way) * out), Vector3(rng.randf_range(1.9, 3.2), 1.0, rng.randf_range(1.9, 3.2)), skin, Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14)))
		"stairs":   # up to a door that is not there
			for k in 7: _part(body, look, Vector3(0, -0.5 + k * 0.42, (k - 2.5) * 1.15), Vector3(3.4 - k * 0.12, 0.9, 1.3), skin)
			for x in [-1.1, 1.1]: _lit(look, Vector3(x, 4.2, 4.0), Vector3(0.14, 3.4, 0.14), rim)
			_lit(look, Vector3(0, 5.9, 4.0), Vector3(2.34, 0.14, 0.14), rim)
		"keys":
			var many := int(a / 1.25)
			for k in many:
				var x := (k - (many - 1) * 0.5) * 1.25
				_part(body, look, Vector3(x, -0.4 - 0.12 * float(rng.randi() % 3), 0), Vector3(1.17, 0.8, b), bone)
				if k % 7 in [0, 1, 3, 4, 5] and k < many - 1: world.decoration(look, Vector3(x + 0.62, 0.05, -b * 0.18), world.box_mesh(Vector3(0.62, 0.3, b * 0.6)), dark)
		"hand":
			_part(body, look, Vector3(0, -0.8, 0), Vector3(5.6, 1.6, 5.6), skin)
			for k in 4:
				var long := [2.7, 3.7, 3.4, 2.4][k] as float
				_part(body, look, Vector3((k - 1.5) * 1.42, -0.75, 2.7 + long * 0.5), Vector3(1.2, 1.1, long), skin, Vector3(0.12, (k - 1.5) * 0.1, 0))
				world.decoration(look, Vector3((k - 1.5) * 1.56, -0.32, 2.5 + long), world.box_mesh(Vector3(0.7, 0.12, 0.7)), bone, (k - 1.5) * 0.1)
			_part(body, look, Vector3(3.5, -0.8, 0.2), Vector3(1.3, 1.2, 3.4), skin, Vector3(0, 0.7, 0))
			_part(body, look, Vector3(0, -1.5, -5.2), Vector3(3.6, 1.8, 5.6), skin, Vector3(0.18, 0, 0))
		"eye":
			_part(body, look, Vector3(0, -0.5, 0), Vector3(a * 2.0, 1.0, a * 2.0), bone, Vector3.ZERO, true)
			for ring_ in [[0.62, rim], [0.44, rim.darkened(0.45)], [0.24, Color(0.01, 0.0, 0.02)]]:
				var iris: MeshInstance3D = world.decoration(look, Vector3(0, 0.01 + (0.62 - ring_[0]) * 0.05, 0), dress.meshes.tube, world.glow_of(ring_[1]))
				iris.scale = Vector3(a * 2.0 * ring_[0], 0.04, a * 2.0 * ring_[0])
		"clock":
			_part(body, look, Vector3(0, -0.5, 0), Vector3(a * 2.0, 1.0, a * 2.0), dark, Vector3.ZERO, true)
			for k in 12: _lit(look, Vector3(sin(TAU * k / 12.0), 0, cos(TAU * k / 12.0)) * a * 0.86 + Vector3(0, 0.02, 0), Vector3(0.18, 0.05, 0.7 if k % 3 == 0 else 0.35), rim.lightened(0.3), TAU * k / 12.0)
			for hand in [[0.75, -1.9], [0.5, -0.16]]:
				var pivot := Node3D.new()
				look.add_child(pivot)
				_lit(pivot, Vector3(0, 0.04, a * hand[0] * 0.5), Vector3(0.16, 0.05, a * hand[0]), Color(1.0, 0.3, 0.2))
				moving.append({"kind": "turntable", "look": pivot, "node": node, "speed": hand[1], "i": index})
		"teeth":
			for k in 11:
				var way := PI * 1.5 * (k / 10.0 - 0.5)
				_part(body, look, Vector3(sin(way) * (a - 1.0), -0.7 + 0.25 * float(k % 2), cos(way) * (a - 1.0)), Vector3(1.55, 1.4, 1.7), bone, Vector3(0, way, 0))
			_part(body, look, Vector3(0, -0.9, 0.3), Vector3(a * 1.15, 0.9, a * 1.3), world.matte_of(Color(0.42, 0.1, 0.13)))
		_:
			_part(body, look, Vector3(0, -0.4, 0), Vector3(a, 0.8, b), skin)
			var mark: Color = {"mover": Color(0.2, 0.8, 1.0), "orbit": Color(0.3, 1.0, 0.7), "phase": Color(0.95, 0.35, 1.0), "crumble": Color(1.0, 0.45, 0.1), "sinker": Color(1.0, 0.15, 0.2), "swing": Color(0.9, 0.8, 0.5)}.get(kind, rim)
			if kind != "slab":
				for side in [-1.0, 1.0]:
					_lit(look, Vector3(side * (a * 0.5 - 0.1), 0.02, 0), Vector3(0.16, 0.06, b), mark)
					_lit(look, Vector3(0, 0.02, side * (b * 0.5 - 0.1)), Vector3(a, 0.06, 0.16), mark)
			if kind == "swing":
				for x in [-1.0, 1.0]:
					for z in [-1.0, 1.0]: world.decoration(look, Vector3(x * (a * 0.5 - 0.2), 15.0, z * (b * 0.5 - 0.2)), world.box_mesh(Vector3(0.09, 30.0, 0.09)), dark)
			if kind == "sinker":
				for k in 3: _lit(look, Vector3(0, 0.02, (k - 1) * 0.8), Vector3(1.2 - k * 0.35, 0.05, 0.2), mark)
	if moves: moving.append({"kind": kind, "body": body, "look": look, "node": node, "step": step, "on": false, "gone": 0.0, "stood": 0.0, "low": 0.0, "i": index})
	return {"body": body, "look": look}

func _build_batch(index: int) -> void:
	var step: Dictionary = route[index]
	var at: Vector3 = step.at
	var layer := _layer(world.number_at(at.y))
	var zone: Dictionary = world.depth_zones()[layer]
	var rim := Color(zone.rim).lightened(0.15)
	var node := Node3D.new()
	node.position = at
	batches[index].node.add_child(node)
	batches[index].steps.append(node)
	var made := _make(node, step, layer, rim, index)
	# Its number, painted on; not always the right way up.
	if not step.kind in ["ring", "eye", "clock", "belt"]:
		var label: Label3D = Label3D.new()
		label.text = str(world.number_at(at.y))
		label.font_size = 96
		label.pixel_size = 0.03 if step.station >= 0 else 0.011
		label.modulate = rim.lightened(0.3)
		label.rotation = Vector3(-PI * 0.5, step.phase * TAU, 0)
		label.position = Vector3(0, 0.03 if step.kind != "keys" else 0.24, 0)
		label.visibility_range_end = 120.0 if step.station >= 0 else 40.0
		made.look.add_child(label)
	var lamp := OmniLight3D.new()
	lamp.light_color = rim.lerp(Color(1.0, 0.8, 0.6), 0.35)
	lamp.light_energy = 1.7
	lamp.omni_range = 11.0 + float(step.r)
	lamp.position = Vector3(0, 5.5, 0)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.distance_fade_length = 25.0
	node.add_child(lamp)
	_trim(node, step, layer, rim)
	if step.station >= 0:
		# altars are in the route's own space.
		var out := Vector3(sin(step.turn), 0, cos(step.turn))
		altars.append(at + out * (float(step.half) - 3.0))
		var place: Vector3 = out * (float(step.half) - 3.0)
		world.decoration(node, place + Vector3(0, 0.06, 0), world.box_mesh(Vector3(3.4, 0.1, 3.4)), world.glow(Color(0.52, 0.56, 0.36)), PI * 0.25)
		_lights(node, [[place + Vector3(0, 19.0, 0), Vector3(0.22, 30.0, 0.22), Color(0.62, 0.66, 0.42)]])
		var sign_ := _altar_sign()
		sign_.position = place + Vector3(0, 3.6, 0)
		node.add_child(sign_)
	if not step.extra.is_empty():
		var other: Dictionary = step.extra
		var aside := Node3D.new()
		aside.position = other.at - at
		node.add_child(aside)
		_make(aside, other.merged({"phase": 0.3}), layer, rim.darkened(0.25), -1)
		_trim(aside, other, layer, rim)

# What hangs under it and grows on it.
func _trim(node: Node3D, step: Dictionary, layer: int, rim: Color) -> void:
	var rng: RandomNumberGenerator = dress.rng
	rng.seed = int(step.seed) + 5
	var land: float = step.land
	if step.kind in ["slab", "disc", "eye", "clock", "stairs", "cross", "hand"]:
		dress.put("rock", Vector3(0, -1.5, 0), Vector3(land * 1.7, 3.0 + land, land * 1.7), Color(0.2, 0.17, 0.19), rng.randf() * TAU)
	if step.kind in ["slab", "disc", "tilt", "station", "cross"]:
		for k in 5:
			var way := rng.randf() * TAU
			var spot := Vector3(sin(way), 0, cos(way)) * land * 0.8
			if layer < 2: dress.put("tuft", spot, Vector3.ONE * rng.randf_range(0.25, 0.6), Color(0.3, 0.34, 0.16) if layer == 0 else Color(0.4, 0.25, 0.55), way)
			elif k < 4: dress._candle(spot, rng.randf_range(0.15, 0.55), Color(0.3, 0.05, 0.06), rim.lightened(0.2))
	if not step.kind in ["mover", "orbit", "sinker", "crumble", "phase", "swing", "spin", "turntable"]:
		for k in 3:
			var way := rng.randf() * TAU
			var from := Vector3(sin(way) * land * 0.7, -1.0, cos(way) * land * 0.7)
			dress.rod(from, from + Vector3(rng.randf_range(-0.8, 0.8), -rng.randf_range(3.0, 11.0), rng.randf_range(-0.8, 0.8)), rng.randf_range(0.05, 0.16), Color(0.14, 0.1, 0.11))
	dress._close(node)

# ---------------------------------------------------------------- turning up

func _unlock() -> void:
	if unlocked >= route.size(): return
	var index := unlocked
	unlocked += 1
	_build_batch(index)
	var step: Dictionary = route[index]
	var node: Node3D = batches[index].steps[0]
	batches[index].node.visible = true
	_make_room(step.at + shift, float(step.r))
	var home: Vector3 = node.position
	var tween := node.create_tween().set_parallel()
	match int(step.enter):
		0:   # up out of the dark
			node.position = home + Vector3(0, -26, 0)
			tween.tween_property(node, "position", home, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		1:   # out of nothing
			node.scale = Vector3.ONE * 0.02
			tween.tween_property(node, "scale", Vector3.ONE, 0.75).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		2:   # round and in from one side
			node.position = home + Vector3(cos(step.phase * TAU), 0.2, sin(step.phase * TAU)) * 34.0
			node.rotation.y = 4.0
			tween.tween_property(node, "position", home, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(node, "rotation:y", 0.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		3:   # unfolding, a sheet of paper
			node.scale = Vector3(1.0, 1.0, 0.02)
			tween.tween_property(node, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(func():
		live[index] = true
		_set_collisions_enabled(node, true)
		if step.station >= 0: _station_loot(step)
		elif not step.extra.is_empty() and int(step.extra.gift) < 2:
			game.take_sky_loot([{"pos": step.extra.at + shift + Vector3(0, 0.8, 0), "kind": ["health", "ammo"][int(step.extra.gift)]}]))
	world.wonder.burst(home + shift, Color(world.depth_zones()[_layer(world.number_at(home.y))].rim).lightened(0.3), 2.2)
	game._play_cue("pickup")
	if not opened:
		opened = true
		zero_altars.visible = true
		for root in locked_chunks:
			if is_instance_valid(root):
				root.visible = true
				_set_collisions_enabled(root, true)
		locked_chunks.clear()

# Scenery that was already standing where a step has turned up.
func _make_room(at: Vector3, reach: float) -> void:
	for key: Vector3i in world.chunks:
		var root: Node3D = world.chunks[key]
		if not is_instance_valid(root): continue
		var centre: Vector3 = (Vector3(key) + Vector3.ONE * 0.5) * world.CHUNK
		if Vector2(centre.x - at.x, centre.z - at.z).length() < reach + 30.0 and absf(centre.y - at.y) < 26.0:
			root.visible = false
			_set_collisions_enabled(root, false)

# What you are standing on, by the body itself: nothing here is a plain square at a known height.
func _landing(_player_at: Vector3, deck: Vector3) -> void:
	if unlocked == 0 and deck != Vector3.INF and not first:
		first = true
		waits = [[1.3, 0], [2.0, 1]]
	var player: CharacterBody3D = game.player
	var on := -1
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i).get_collider()
		if hit is Node and hit.has_meta("down"): on = int(hit.get_meta("down"))
	if on < 0 or on == under: return
	under = on
	var step: Dictionary = route[on]
	if step.station > reached: _arrive(step)
	var to := on
	for k in int(step.see):
		to += 1
		if to >= route.size() or route[to].station >= 0: break
	# If you skipped some, they come too, all of a rush.
	var wait := 0.25
	for i in range(unlocked, mini(to, route.size() - 1) + 1):
		if waits.any(func(w): return w[1] == i): continue
		waits.append([wait, i])
		wait += 0.45

func update(delta: float, player_at: Vector3) -> void:
	super.update(delta, player_at)
	if waits.is_empty(): return
	for w in waits: w[0] -= delta
	if waits[0][0] <= 0.0:
		var i: int = waits.pop_front()[1]
		if i == unlocked:
			_unlock()
			if i == 0: game._narrate("THE BOTTOM WAS NOT THE BOTTOM", 3.0, 3)

func reset() -> void:
	super.reset()
	under = -1

func _physics_process(delta: float) -> void:
	if world == null or not is_instance_valid(game) or not is_instance_valid(game.player): return
	clock_now = fmod(Time.get_unix_time_from_system(), 10000.0)
	var stood_on: Object = null
	var player: CharacterBody3D = game.player
	if player.is_on_floor() and player.position.y < zero.y:
		for i in player.get_slide_collision_count():
			if player.get_slide_collision(i).get_normal().y > 0.5: stood_on = player.get_slide_collision(i).get_collider()
	for m in moving:
		if not m.node.is_visible_in_tree(): continue
		if m.kind == "turntable":
			m.look.rotation.y = fposmod(clock_now * float(m.speed), TAU)
			continue
		if not live.has(m.i): continue
		var body: AnimatableBody3D = m.body
		var step: Dictionary = m.step
		var t: float = clock_now + float(step.phase) * 40.0
		var on: bool = stood_on == body
		match m.kind:
			"mover": body.position = Vector3(sin(step.way + 1.2), 0, cos(step.way + 1.2)) * sin(t * 0.8) * 5.0
			"orbit": body.position = Vector3(sin(t * 0.7), 0, cos(t * 0.7)) * 4.0
			"spin": body.rotation.y = step.turn + fposmod(t * 0.65, TAU)
			"swing":
				var lean := sin(t * 1.05) * 0.17
				body.position = Basis(Vector3.UP, step.turn) * Vector3(0, 30.0 - cos(lean) * 30.0, sin(lean) * 30.0)
				body.basis = Basis(Vector3.UP, step.turn) * Basis(Vector3.RIGHT, -lean)
			"sinker":
				# It takes your weight, and then it does not.
				m.low = clampf(float(m.low) + delta * (5.0 if on else -7.0), 0.0, 9.0)
				body.position.y = -smoothstep(0.0, 9.0, m.low) * 9.0
			"phase":
				var u := fposmod(t, 5.6)
				_hold(m, u < 3.8)
				m.look.scale = Vector3.ONE * (1.0 if u < 3.0 else (0.88 + 0.06 * sin(t * 30.0) if u < 3.8 else 0.25))
			"crumble":
				if m.gone > 0.0:
					m.gone -= delta
					m.look.position.y -= delta * 24.0
					m.look.visible = m.gone > 2.6
					if m.gone <= 0.0:
						m.stood = 0.0
						m.look.position = Vector3.ZERO
						m.look.visible = true
						_hold(m, true)
				elif on or m.stood > 0.0:
					m.stood += delta
					m.look.position = Vector3(sin(t * 60.0), 0, cos(t * 53.0)) * 0.06
					if m.stood > 0.9:
						m.gone = 3.6
						_hold(m, false)

func _hold(m: Dictionary, there: bool) -> void:
	for shape in m.body.get_children():
		if shape is CollisionShape3D and shape.disabled == there: shape.disabled = not there

# ---------------------------------------------------------------- the dark round it

func fill_chunk(root: Node3D, corner: Vector3, _key: Vector3i, rng: RandomNumberGenerator) -> void:
	var centre: Vector3 = corner + world.CHUNK * 0.5
	if centre.y > zero.y - 30.0 or corner.y < LAKE: return
	var from := centre - shift
	if centre.y < -2850.0 and Vector2(from.x, from.z).length() < 170.0: return
	if route.any(func(s): return absf(s.at.y - from.y) < 28.0 and Vector2(s.at.x - from.x, s.at.z - from.z).length() < float(s.r) + 32.0) or world.deep_blocked(from): return
	if rng.randf() > 0.4: return
	var boxes: Array = []
	var drums: Array = []
	var lights: Array = []
	var solids: Array = []
	_scenery(_zone(centre), centre.y < world.height_of(world.HELL_FROM), corner, rng, boxes, drums, lights, solids)
	_shapes(root, Far.box(), boxes)
	_shapes(root, Far.drum(), drums)
	_lights(root, lights)
	_collide(root, solids)
	if not opened:
		root.visible = false
		_set_collisions_enabled(root, false)
		locked_chunks.append(root)

# Great dim walls a long way off and a floor that is not one. No ledges and no lights in a row: nothing
# out there may be mistaken for the way, and nothing gives it away.
func _build_shaft() -> void:
	shaft = Node3D.new()
	add_child(shaft)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ROUTE_SEED, "dark"])
	var shapes: Array = []
	for i in 170:
		var out := 260.0 + pow(rng.randf(), 0.7) * 1200.0
		var low := zero.y - rng.randf_range(260.0, 1500.0)
		var tall := rng.randf_range(80.0, 260.0)
		var wide := rng.randf_range(20.0, 70.0) * (1.0 + out / 1100.0)
		var zone := _zone_of(world.number_at(low))
		var way := rng.randf() * TAU
		shapes.append(Far.item(_spot(way, out, low + tall * 0.5), Vector3(wide, tall, wide), Color(zone.rock) * 0.6, way + rng.randf()))
	Far.fill(Far.batch(shaft, Far.box(), rock_material), shapes)

func _anchor(deck: Vector3) -> void:
	super._anchor(deck)
	shaft.position = shift

func region_name(at: Vector3) -> String:
	if at.y > zero.y - 3.0: return "THE DARK UNDER IT ALL" if at.y < -40.0 else ""
	return super.region_name(at)

func fall_loops(at: Vector3, fallen: float) -> int:
	return 0 if at.y >= zero.y else super.fall_loops(at, fallen)
