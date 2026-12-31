extends Node3D
# The railway: one closed line twice round the world, from the low town up into the neon and down again,
# through tunnels that are not really there. Trains run it one way by the wall clock, so everyone in a
# room sees the same ones. Each carriage follows the curve by itself and carries whoever is inside.

const Car := preload("res://rail/car.gd")
const SPEED := 27.0
const ACCEL := 3.0
const DWELL := 14.0
const CARS := 3
const TRAINS := 2

class Carriage extends AnimatableBody3D:
	var cars := 1
	var body: AnimatableBody3D
	var doors: Array = []
	var seats: Array = []
	var dest_labels: Array = []
	var stops: Array = []
	var turn := [0.0, 0.0]
	var was := Transform3D()
	func inside(at: Vector3) -> bool:
		var local := was.affine_inverse() * at
		return absf(local.x) < Car.LENGTH * 0.5 + Car.GAP * 0.5 and absf(local.z) < Car.WIDTH * 0.5 and local.y > -0.5 and local.y < Car.HEIGHT + 1.0

var world
var plan
var trains: Array = []       # arrays of carriages
var legs: Array = []         # {t0, from, d, time, ta, v}
var period := 1.0
var struck := 0.0
var aboard = null            # the carriage you are in
var clock_override := -1.0
var screens: Array = []      # [label, station]

func setup(owner_world, owner_plan) -> void:
	world = owner_world
	plan = owner_plan
	_timetable()
	_track()
	_tunnels()
	for i in plan.rail.stations.size(): _station(i)
	for n in TRAINS:
		var cars: Array = []
		for i in CARS:
			var car := Carriage.new()
			car.body = car
			car.collision_layer = 1
			car.collision_mask = 0
			car.sync_to_physics = false
			Car.build(car, {"cab": false, "shell": [Color("c9b8d8"), Color("b7d4c4")][n], "stripe": [Color("7b2bc4"), Color("e0572b")][n], "seat": Color("8a2f5f"), "wear": 0.4,
				"line": ["ROUND", "ROUND AGAIN"][n], "number": "%d%d" % [n + 1, i + 1], "ads": [["YOU ARE HERE", Color("ffdc3a")], ["SO ARE YOU", Color("e8453c")]]})
			add_child(car)
			cars.append(car)
		trains.append(cars)
	_place(true)

func _timetable() -> void:
	var stations: Array = plan.rail.stations
	var t := 0.0
	for i in stations.size():
		var d := fposmod(float(stations[(i + 1) % stations.size()].s) - float(stations[i].s), float(plan.rail.total))
		var ta := SPEED / ACCEL
		var time := DWELL + d / SPEED + ta
		legs.append({"t0": t, "from": float(stations[i].s), "d": d, "time": time})
		t += time
	period = t

func clock() -> float:
	return clock_override if clock_override >= 0.0 else fposmod(Time.get_unix_time_from_system(), period * 1000.0)

# {s, v, stop (index while standing), open (0..1), next}
func state(t: float) -> Dictionary:
	t = fposmod(t, period)
	for i in legs.size():
		var leg: Dictionary = legs[i]
		if t >= leg.t0 + leg.time: continue
		var u: float = t - leg.t0
		if u < DWELL:
			return {"s": leg.from, "v": 0.0, "stop": i, "open": minf(clampf(u - 1.0, 0.0, 1.0), clampf(DWELL - 2.0 - u, 0.0, 1.0)), "next": i}
		u -= DWELL
		var ta := SPEED / ACCEL
		var run: float = leg.time - DWELL
		var s := 0.0
		var v := SPEED
		if u < ta:
			s = 0.5 * ACCEL * u * u
			v = ACCEL * u
		elif u < run - ta: s = 0.5 * ACCEL * ta * ta + SPEED * (u - ta)
		else:
			var left := run - u
			s = leg.d - 0.5 * ACCEL * left * left
			v = ACCEL * left
		return {"s": leg.from + s, "v": v, "stop": -1, "open": 0.0, "next": (i + 1) % legs.size()}
	return {"s": legs[0].from, "v": 0.0, "stop": 0, "open": 0.0, "next": 0}

func _place(first := false) -> void:
	var now := clock()
	for n in trains.size():
		var here := state(now + period * n / trains.size())
		for i in CARS:
			var car: Carriage = trains[n][i]
			var to: Transform3D = plan.rail_frame(here.s + ((CARS - 1) * 0.5 - i) * (Car.LENGTH + Car.GAP))
			if first: car.was = to
			car.global_transform = to
			_doors(car, here)

func _doors(car: Carriage, here: Dictionary) -> void:
	var side: float = plan.rail.stations[here.stop].side if here.stop >= 0 else 0.0
	for door in car.doors:
		var f: float = here.open if here.stop >= 0 and signf(float(door.side)) == side else 0.0
		if is_equal_approx(door.get("shown", -1.0), f): continue
		door.shown = f
		for leaf in door.leaves:
			leaf.shape.position.x = leaf.x + leaf.dir * Car.DOOR_TRAVEL * f
			leaf.mesh.position.x = leaf.shape.position.x
			leaf.shape.disabled = f > 0.9

func _physics_process(delta: float) -> void:
	if world == null: return
	_place()
	var game = world.game
	if not is_instance_valid(game.player): return
	var player: CharacterBody3D = game.player
	struck = maxf(0.0, struck - delta)
	var before = aboard
	aboard = null
	for n in trains.size():
		for car: Carriage in trains[n]:
			var to := car.global_transform
			if car.inside(player.global_position):
				aboard = car
				var moved: Transform3D = to * car.was.affine_inverse()
				player.global_position = moved * player.global_position
				player.rotation.y += wrapf(to.basis.get_euler().y - car.was.basis.get_euler().y, -PI, PI)
			elif struck <= 0.0 and to.origin.distance_squared_to(car.was.origin) > 0.01:
				# On the line in front of it.
				var local := to.affine_inverse() * player.global_position
				if absf(local.x) < Car.LENGTH * 0.5 + 1.0 and absf(local.z) < Car.WIDTH * 0.5 + 0.2 and local.y > -1.6 and local.y < Car.HEIGHT - 0.4:
					struck = 1.5
					game._player_damage(45, to.origin, true)
					player.velocity = to.basis.x * 24.0 + to.basis.z * signf(local.z + 0.01) * 12.0 + Vector3.UP * 11.0
			car.was = to
	if aboard != null and before == null: game._narrate("MIND THE GAP", 1.8, 2)
	if aboard == null and before != null and not player.is_on_floor(): pass
	if Engine.get_physics_frames() % 30 == 0: _boards()

func _boards() -> void:
	var now := clock()
	for entry in screens:
		var wait := INF
		for n in trains.size():
			var t := fposmod(now + period * n / trains.size(), period)
			var due := fposmod(float(legs[entry[1]].t0) - t, period)
			if t >= legs[entry[1]].t0 and t < legs[entry[1]].t0 + DWELL - 3.0: due = 0.0
			wait = minf(wait, due)
		entry[0].text = "%s\n%s" % [plan.rail.stations[entry[1]].name, "NOW" if wait <= 0.0 else "%d:%02d" % [int(wait) / 60, int(wait) % 60]]
	for n in trains.size():
		var here := state(now + period * n / trains.size())
		for car in trains[n]:
			for label in car.dest_labels: label.text = plan.rail.stations[here.next].name

# ---------------------------------------------------------------- what it runs on

func _strip(from: float, to: float, step: float, section: Array, colour: Callable, tool: SurfaceTool) -> void:
	# A ribbon: each side of the section swept along the line.
	var many := maxi(2, ceili((to - from) / step))
	var last: Transform3D = plan.rail_frame(from)
	for i in many:
		var next: Transform3D = plan.rail_frame(from + (to - from) * (i + 1) / many)
		for k in section.size():
			var a: Vector2 = section[k]
			var b: Vector2 = section[(k + 1) % section.size()]
			var quad := [last * Vector3(0, a.y, a.x), next * Vector3(0, a.y, a.x), next * Vector3(0, b.y, b.x), last * Vector3(0, b.y, b.x)]
			var uv := [Vector2(float(i) / many, float(k) / section.size()), Vector2(float(i + 1) / many, float(k) / section.size()), Vector2(float(i + 1) / many, float(k + 1) / section.size()), Vector2(float(i) / many, float(k + 1) / section.size())]
			for j in [0, 2, 1, 0, 3, 2]:
				tool.set_color(colour.call(float(i) / many))
				tool.set_uv(uv[j])
				tool.add_vertex(quad[j])
		last = next

func _track() -> void:
	var total: float = plan.rail.total
	var steel := StandardMaterial3D.new()
	steel.vertex_color_use_as_albedo = true
	steel.metallic = 0.3
	steel.roughness = 0.6
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	# In pieces, so what is behind you is not drawn.
	for part in 12:
		var from := total * part / 12.0
		var to := total * (part + 1) / 12.0
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rail in [-0.75, 0.75]:
			_strip(from, to, 6.0, [Vector2(rail - 0.07, -1.0), Vector2(rail - 0.07, -0.86), Vector2(rail + 0.07, -0.86), Vector2(rail + 0.07, -1.0)], func(_f): return Color(0.62, 0.58, 0.6), tool)
		_strip(from, to, 6.0, [Vector2(-1.7, -1.5), Vector2(-1.7, -1.06), Vector2(1.7, -1.06), Vector2(1.7, -1.5)], func(_f): return Color(0.2, 0.17, 0.2), tool)
		tool.generate_normals()
		var visual := MeshInstance3D.new()
		visual.mesh = tool.commit()
		visual.material_override = steel
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual)
		world.skin.add(visual)
		var solid := SurfaceTool.new()
		solid.begin(Mesh.PRIMITIVE_TRIANGLES)
		_strip(from, to, 6.0, [Vector2(-1.7, -1.5), Vector2(-1.7, -1.06), Vector2(1.7, -1.06), Vector2(1.7, -1.5)], func(_f): return Color.WHITE, solid)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var faces := ConcavePolygonShape3D.new()
		faces.backface_collision = true
		faces.set_faces(solid.commit().get_faces())
		shape.shape = faces
		body.add_child(shape)
		add_child(body)
	var sleepers := MultiMesh.new()
	sleepers.transform_format = MultiMesh.TRANSFORM_3D
	sleepers.mesh = world.box_mesh(Vector3(0.5, 0.14, 3.0))
	sleepers.instance_count = int(total / 2.4)
	for i in sleepers.instance_count: sleepers.set_instance_transform(i, plan.rail_frame(i * 2.4) * Transform3D(Basis(), Vector3(0, -1.0, 0)))
	var ties := MultiMeshInstance3D.new()
	ties.multimesh = sleepers
	ties.material_override = world.matte_of(Color(0.33, 0.22, 0.16))
	ties.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ties)

const TUNNEL := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float seed = 0.0;
uniform float length_m = 290.0;
vec3 hue(float t) { return 0.5 + 0.5 * cos(6.2832 * (t + vec3(0.0, 0.33, 0.67))); }
void fragment() {
	float along = UV.x * length_m;
	float a = UV.y * 6.2832;
	float t = TIME;
	float kind = mod(seed, 3.0);
	float v;
	if (kind < 0.5) v = sin(a * 5.0 + along * 0.22 - t * 1.6) + 0.5 * sin(a * 2.0 - along * 0.09 + t);
	else if (kind < 1.5) v = sin(along * 0.5 + 1.6 * sin(a * 4.0 + t * 0.8) - t * 2.0);
	else v = sin(a * 8.0) * sin(along * 0.4 - t * 1.4) * 1.4;
	float line = smoothstep(0.62, 0.95, abs(v));
	vec3 c = hue(along * 0.004 + seed * 0.21 + t * 0.03 + v * 0.06);
	// It comes out of nothing and goes back into it.
	float fade = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	ALBEDO = mix(c * 0.13, c * 0.95, line);
	ALPHA = fade * (FRONT_FACING ? 0.55 : 0.97);
}
"""

func _tunnels() -> void:
	var shader := Shader.new()
	shader.code = TUNNEL
	var ring: Array = []
	for i in 14: ring.append(Vector2(cos(TAU * i / 14.0) * 6.2, 1.2 + sin(TAU * i / 14.0) * 5.4))
	for i in plan.rail.tunnels.size():
		var span: Array = plan.rail.tunnels[i]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_strip(span[0], span[1], 5.0, ring, func(_f): return Color.WHITE, tool)
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("seed", float(i))
		material.set_shader_parameter("length_m", span[1] - span[0])
		var visual := MeshInstance3D.new()
		visual.mesh = tool.commit()
		visual.material_override = material
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual)

func _globe() -> SphereMesh:
	return world._shared(["station globe"], func():
		var made := SphereMesh.new()
		made.radius = 0.24
		made.height = 0.48
		made.radial_segments = 20
		made.rings = 10
		return made)

# A vault of iron and coloured glass over the platform, a tiled wall at the back of it, and somewhere to sit.
func _canopy(holder: Node3D, side: float) -> void:
	var iron: StandardMaterial3D = world.matte_of(Color(0.20, 0.27, 0.30))
	var brass: StandardMaterial3D = world.matte_of(Color(0.34, 0.28, 0.20))
	var tile: StandardMaterial3D = world.matte_of(Color(0.62, 0.60, 0.55))
	var teal: StandardMaterial3D = world.matte_of(Color(0.16, 0.25, 0.25))
	var lamp: StandardMaterial3D = world.glow(Color(1.0, 0.84, 0.55))
	var panes := [Color(0.40, 0.47, 0.46), Color(0.34, 0.41, 0.42), Color(0.45, 0.50, 0.47), Color(0.30, 0.36, 0.38)]
	var middle := side * 5.6
	var last := Vector3.INF
	for j in 9:
		var a := PI * j / 8.0
		var p := Vector3(0, 3.5 + sin(a) * 2.3, middle + cos(a) * 3.3)
		if last != Vector3.INF:
			var mid := (p + last) * 0.5
			var way := p - last
			var turn := Basis(Vector3.RIGHT, -atan2(way.y, way.z))
			for x in 6:
				var pane: MeshInstance3D = world.decoration(holder, mid + Vector3((x - 2.5) * (Car.LENGTH + 1.4) / 6.0, 0, 0), world.box_mesh(Vector3((Car.LENGTH + 1.4) / 6.0 - 0.12, 0.05, way.length() - 0.08)), world.matte_of(panes[(j + x) % 4]))
				pane.basis = turn
			for x in [-0.5, -0.17, 0.17, 0.5]:
				var rib: MeshInstance3D = world.decoration(holder, mid + Vector3(x * (Car.LENGTH + 1.4), 0, 0), world.box_mesh(Vector3(0.18, 0.16, way.length() + 0.06)), iron)
				rib.basis = turn
		last = p
	for x in [-0.34, 0.0, 0.34]:
		var foot := Vector3(x * Car.LENGTH, 0, side * 8.7)
		world.decoration(holder, foot + Vector3(0, 1.75, 0), world.box_mesh(Vector3(0.24, 3.5, 0.24)), iron)
		world.decoration(holder, foot + Vector3(0, 0.2, 0), world.box_mesh(Vector3(0.44, 0.4, 0.44)), brass)
		world.decoration(holder, Vector3(foot.x, 4.9, middle), world.box_mesh(Vector3(0.05, 1.0, 0.05)), brass)
		world.decoration(holder, Vector3(foot.x, 4.3, middle), _globe(), lamp)
	world.decoration(holder, Vector3(0, 0.75, side * 8.85), world.box_mesh(Vector3(Car.LENGTH + 1.4, 1.5, 0.12)), tile)
	world.decoration(holder, Vector3(0, 1.45, side * 8.8), world.box_mesh(Vector3(Car.LENGTH + 1.4, 0.18, 0.18)), teal)
	world.decoration(holder, Vector3(0, 0.2, side * 8.8), world.box_mesh(Vector3(Car.LENGTH + 1.4, 0.3, 0.18)), teal)
	# A bench, and a checkered edge to the floor.
	for x in [-0.22, 0.22]:
		world.decoration(holder, Vector3(x * Car.LENGTH, 0.46, side * 8.2), world.box_mesh(Vector3(2.4, 0.1, 0.6)), world.matte_of(Color(0.45, 0.24, 0.12)))
		for e in [-0.95, 0.95]: world.decoration(holder, Vector3(x * Car.LENGTH + e, 0.22, side * 8.2), world.box_mesh(Vector3(0.12, 0.44, 0.5)), iron)
	for x in 12: world.decoration(holder, Vector3((x - 5.5) * (Car.LENGTH + 1.6) / 12.0, 0.015, side * 2.9), world.box_mesh(Vector3((Car.LENGTH + 1.6) / 24.0, 0.03, 0.5)), tile if x % 2 else teal)

func _station(index: int) -> void:
	var station: Dictionary = plan.rail.stations[index]
	var side: float = station.side
	var top: StandardMaterial3D = world.matte_of(Color(0.36, 0.31, 0.36))
	var edge: StandardMaterial3D = world.glow(Color(1.0, 0.8, 0.2))
	# One straight length of platform for each carriage, so the gap stays the same round the bend.
	for i in CARS:
		var frame: Transform3D = plan.rail_frame(float(station.s) + (i - (CARS - 1) * 0.5) * (Car.LENGTH + Car.GAP))
		var holder := Node3D.new()
		holder.transform = frame
		add_child(holder)
		var deck: StaticBody3D = world.block(holder, Vector3(0, -0.6, side * 5.4), Vector3(Car.LENGTH + 1.8, 1.2, 6.9), top, -1, 0.0, true)
		world.decoration(holder, Vector3(0, 0.02, side * 2.25), world.box_mesh(Vector3(Car.LENGTH + 1.0, 0.05, 0.3)), edge)
		world.skin.add(deck)
		_canopy(holder, side)
		if i == 1:
			var board := Label3D.new()
			board.font_size = 64
			board.pixel_size = 0.009
			board.position = Vector3(0, 3.1, side * 7.6)
			board.rotation.y = PI if side > 0.0 else 0.0
			board.modulate = Color(1.0, 0.78, 0.35)
			board.double_sided = true
			holder.add_child(board)
			screens.append([board, index])
			world.block(holder, Vector3(3.4, 0.3, side * 7.7), Vector3(3.0, 0.5, 0.8), world.matte_of(Color(0.35, 0.2, 0.12)), -1, 0.0, true)
