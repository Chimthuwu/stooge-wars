extends RefCounted
# What the outbreak did to the big city. The city itself is one city, built once (metro/fabric.gd): this
# lays a ruin over the finished place, going by its own shopfronts, doors, walls and whatever stands in
# its streets, and is baked into tiles of its own that only the Hogpocalypse loads (metro/city.gd).
# Nothing here changes the living city. To ruin another quarter: give it a row in ZONES and bake it.
#   godot --screen 1 --path . --script res://tools/metro_bake.gd -- ruin_downtown
const Kit := preload("res://vault/hog_kit.gd")
const Fabric := preload("res://metro/fabric.gd")
const Plan := preload("res://metro/plan.gd")
const Lines := preload("res://metro/lines.gd")

const ZONES := {
	"ruin_downtown": {"of": "downtown", "area": Rect2(-180, -236, 702, 476), "heart": Plan.START},
	"ruin_midtown": {"of": "midtown", "area": Rect2(-506, -236, 326, 280), "heart": Vector3(-255, 0, -116)},
	"ruin_front": {"of": "front", "area": Rect2(-512, 306, 390, 496), "heart": Vector3(-255, 0, 561)},
	# Hobb is where they came from: what lies in its yards is the first Hogpocalypse's own (vault/hog_ghost.gd).
	"ruin_hobb_n": {"of": "hobb", "area": Rect2(1064, -700, 976, 414), "heart": Vector3(1570, 0, -286), "step": 14.0},
	"ruin_hobb_s": {"of": "hobb", "area": Rect2(1064, -286, 976, 500), "heart": Vector3(1570, 0, -236), "step": 14.0},
}
const STEP := 11.0          # metres between the places the dead can walk to
const SAID := ["THEY EAT WHAT YOU ARE", "NO SURVIVORS", "DON'T RING THE BELL", "MOTHER IS HUNGRY", "ALL HOGS MUST BE FED", "GO BACK DOWN", "LOOTERS WERE EATEN", "NOBODY IS COMING", "KEEP QUIET", "IT WEARS HIS FACE", "PRAY", "WE FED THEM", "TRAINS STILL RUN"]
const SHEETS := ["HELP US", "4 ALIVE", "NO FOOD", "SOS", "KIDS INSIDE", "TOO LATE", "2 ALIVE", "WHY"]
const ORANGE := Color(0.85, 0.30, 0.06)

var k: Kit
var city                     # the street kit that raised the living quarter
var space: PhysicsDirectSpaceState3D
var area: Rect2
var quarter := ""
var rng := RandomNumberGenerator.new()
var taken: Array = []        # [where, radius]
var pickups: Array = []
var count := {}
var probe := PhysicsShapeQueryParameters3D.new()
var ball := SphereShape3D.new()

func setup(kit, living, world, id: String) -> void:
	k = kit
	city = living
	space = world
	area = ZONES[id].area
	quarter = id
	rng.seed = hash(id)
	probe.shape = ball
	probe.collision_mask = 1
	for at: Vector3 in Plan.STARTS: taken.append([at, 2.6])
	for hole: Rect2 in Lines.DEEP_HOLES: taken.append([Vector3(hole.get_center().x, 0, hole.get_center().y), 7.0])

func _did(what: String) -> void: count[what] = int(count.get(what, 0)) + 1

# ------------------------------------------------------------------ where there is room

func _hit(a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

# The ground under the open sky here, or INF. Asked from above: a wall is hollow to a ray from inside.
func ground(x: float, z: float) -> float:
	var hit := _hit(Vector3(x, 160, z), Vector3(x, -2, z))
	return hit.position.y if not hit.is_empty() and hit.normal.y > 0.9 and hit.position.y < 0.9 and hit.position.y > (-1.6 if quarter == "ruin_front" else -0.9) else INF

func roomy(p: Vector3, r: float) -> bool:
	for t: Array in taken:
		if Vector2(p.x - t[0].x, p.z - t[0].z).length() < r + t[1]: return false
	if ground(p.x, p.z) == INF: return false
	for i in 8:
		var a := TAU * i / 8.0
		var y := ground(p.x + cos(a) * r, p.z + sin(a) * r)
		if y == INF or absf(y - p.y) > 0.3: return false
	ball.radius = r
	probe.transform.origin = p + Vector3.UP * (r + 0.4)
	return space.intersect_shape(probe, 1).is_empty()

# The nearest clear place to one wished for.
func find(want: Vector3, r: float, reach := 26.0) -> Vector3:
	var far := 0.0
	while far <= reach:
		var steps := maxi(1, int(TAU * far / 2.5))
		for i in steps:
			var a := TAU * i / steps + far
			var p := want + Vector3(cos(a), 0, sin(a)) * far
			var y := ground(p.x, p.z)
			if y == INF: continue
			p.y = y
			if roomy(p, r):
				taken.append([p, r])
				return p
		far += 1.5
	return Vector3.INF

func _here(p: Vector3, yaw := 0.0) -> void:
	k.frame = Transform3D(Basis(Vector3.UP, yaw), p)

# One thing by the nearest room for it. `draw` draws at the origin, front to +Z.
func put(want: Vector3, r: float, yaw: float, draw: Callable, reach := 26.0) -> Vector3:
	var p := find(want, r, reach)
	if p == Vector3.INF: return p
	_here(p, yaw)
	draw.call()
	return p

func build() -> void:
	match quarter:
		"ruin_downtown":
			camp()
			quarantine()
			shrine()
			pens()
		"ruin_midtown":
			clock()
			market()
			burials()
			last_house()
		"ruin_front":
			fair()
			evacuation()
			pier()
		"ruin_hobb_n":
			line()
			herd()
		"ruin_hobb_s":
			line()
			church()
			mercy()
			starvue()
	fronts()
	walls()
	streets()
	overhead()
	k.at(0, 0, 0)

# ------------------------------------------------------------------ the places

# Union Square: the last people downtown, dug in between two buses in front of the station.
func camp() -> void:
	var on := Plan.START
	var fire := put(on + Vector3(0, 0, -7), 3.4, 0.0, func():
		k.brazier(Vector3.ZERO)
		for a in 6:
			var p := Vector3(cos(a * 1.05), 0, sin(a * 1.05)) * 2.5
			k.drum("paint", p, 0.24, 0.24, 0.46, Kit.PLANK, false, 9)
		k.light(Vector3(0, 6.5, 0.5), Vector3.ZERO, 17, 6.5, Color(1.0, 0.62, 0.28), 68))
	if fire == Vector3.INF: fire = on
	for side in [-1.0, 1.0]:
		put(on + Vector3(side * 17.0, 0, 9.0), 5.4, side * 0.12, func(): bus(Color(0.86, 0.60, 0.16), "SCHOOL BUS"))
	put(on + Vector3(0, 0, 11), 2.6, 0.0, func():
		for s in [-2.4, 2.4]: k.tube("paint", Vector3(s, 0, 0), Vector3(s, 5.0, 0), 0.1, Kit.PLANK, true, 6)
		k.board("STILL HERE", Vector3(0, 4.4, 0.1), 0, 0.72, Color(1.0, 0.72, 0.34), Color(0.16, 0.11, 0.07), 4.6)
		k.light(Vector3(0, 6.0, 2.5), Vector3(0, 0, 2.0), 13, 5.0, Color(1.0, 0.66, 0.3), 60))
	for i in 8:
		var a := i * 0.8 + 0.2
		var way := Vector3(cos(a) * 15.0, 0, sin(a) * 10.0 - 6.0)
		var home := put(on + way, 3.3, atan2(-way.x, -way.z), func():
			if i % 4 == 3: k.trailer(Vector3.ZERO, 0.0, [Color(0.62, 0.60, 0.50), Color(0.42, 0.54, 0.52)][i / 4])
			else:
				k.tent(Vector3.ZERO, 0.0, 4.4, 5.4, [Color(0.50, 0.52, 0.40), Color(0.56, 0.42, 0.28), Color(0.38, 0.46, 0.50)][i % 3])
				k.cot(Vector3(-1.1, 0, -0.6), 0, 0)
				k.cot(Vector3(1.1, 0, -0.6), 0, 0))
		if home != Vector3.INF:
			k.at(0, 0, 0)
			k.bulbs(fire + Vector3.UP * 6.2, home + Vector3.UP * 3.0, 0.4)
	_here(fire)
	k.tube("paint", Vector3(0.9, 0, -1.8), Vector3(0, 6.4, 0), 0.09, Kit.PLANK, false, 6)
	put(on + Vector3(12, 0, -2), 1.8, 0.4, func(): k.generator(Vector3.ZERO))
	put(on + Vector3(-11, 0, -1), 1.6, 0.0, func(): k.drums(Vector3.ZERO, 5))
	for i in 5:      # guns laid out on crates
		var kind: String = ["shotgun", "nailer", "sniper", "saw", "launcher"][i]
		var at := put(on + Vector3(-7.0 + i * 3.5, 0, -2.0 - 1.5 * (i % 2)), 1.0, 0.0, func(): k.box("paint", Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 0.8), Kit.PLANK, false))
		if at != Vector3.INF: pickups.append({"kind": kind, "pos": at + Vector3.UP * 1.0, "fixed": true})
	for i in 4:
		var at := find(on + Vector3(-6.0 + i * 4.0, 0, 5.0), 0.8)
		if at != Vector3.INF: pickups.append({"kind": "health" if i % 2 else "ammo", "pos": at + Vector3.UP * 0.9, "fixed": true})
	# Sandbags round the outside, with gaps to go out by, and what was shot in front of them.
	for i in 14:
		var a := TAU * i / 14.0
		if i % 4 == 1: continue
		var way := Vector3(cos(a) * 31.0, 0, sin(a) * 19.0)
		put(on + way, 1.8, atan2(way.x, way.z), func():
			k.sandbags(Vector3(-1.7, 0, 0), Vector3(1.7, 0, 0), 4)
			k.stain(Vector3(0.6, 0, 3.0), 2.4)
			if i % 3 == 0: k.stain(Vector3(-1.0, 0, 5.0), 1.6), 9.0)

# City Hall: where they told everyone to wait.
func quarantine() -> void:
	var on := Fabric.block(240.0, 380.0, -116.0, 50.0)
	var mid := Vector3(on.get_center().x, 0, on.end.y - 24.0)
	put(mid + Vector3(0, 0, 15), 4.2, 0.0, func():
		k.board("QUARANTINE  -  WAIT TO BE CALLED", Vector3(0, 5.2, 0), 0, 0.6, Kit.PALE, Color(0.05, 0.07, 0.07), 14)
		for s in [-3.8, 3.8]: k.tube("metal", Vector3(s, 0, -0.1), Vector3(s, 5.6, -0.1), 0.1, Kit.STEEL, true, 7))
	for i in 10:
		put(mid + Vector3(-36.0 + (i % 5) * 17.0, 0, -6.0 + (i / 5) * 12.0), 4.0, PI if i / 5 else 0.0, func():
			k.tent(Vector3.ZERO, 0, 5.0, 7.0, Color(0.60, 0.60, 0.54) if i % 2 else Color(0.50, 0.52, 0.40))
			k.cot(Vector3(-1.5, 0, -1.2), 0, i % 3)
			k.cot(Vector3(1.5, 0, -1.2), 0, (i + 1) % 3)
			k.lit(Vector3(0, 2.4, 0), Vector3(0.3, 0.2, 0.3), Kit.PALE if i % 3 else Kit.HELL, 1.2))
	for i in 5:
		put(mid + Vector3(-30.0 + i * 15.0, 0, 4.0), 3.0, 0.0, func():
			for j in 8: k.body_bag(Vector3(-2.1 + (j % 4) * 1.4, 0, -1.3 + (j / 4) * 2.6), k.rng.randf_range(-0.12, 0.12)))
	for i in 4:
		put(mid + Vector3(-42.0 + i * 28.0, 0, -10.0), 1.6, i * 1.3, func():
			k.flood(Vector3.ZERO)
			k.light(Vector3(0, 7, 0), Vector3(0, 0, 4), 18, 5.0, Color(0.70, 0.95, 0.88), 56))

# The Great Park: something was built here, and candles are still being lit in front of it.
func shrine() -> void:
	var on := Fabric.block(-40.0, 110.0, 50.0, 150.0)
	var mid := Vector3(on.get_center().x, 0, on.get_center().y)
	var at := put(mid, 9.0, 0.0, func():
		var z := -4.0
		k.heap(Vector3(0, 0, z - 1), 7.4, 3.6, Color(0.20, 0.16, 0.13), 1.2)
		k.skull(Vector3(0, 2.2, z - 1.4), 10.5)
		for s in [-1.0, 1.0]:
			k.lit(Vector3(s * 1.58, 6.0, z + 0.7), Vector3(0.7, 0.5, 0.4), Kit.HELL, 1.6)
			var last := Vector3(s * 2.4, 7.0, z - 2.4)
			for i in 7:
				var a := i * 0.33
				var next := last + Vector3(s * cos(a) * 1.7, sin(a) * 1.7 + 0.5, 0.2)
				k.tube("metal", last, next, 0.52 - i * 0.065, Kit.RUST, false, 8)
				last = next
			for i in 4:
				var p := Vector3(s * (4.6 + i * 1.1), 0, z + 4 + i * 2.4)
				k.tube("paint", p, p + Vector3(0, 3.2 + 0.5 * (i % 2), 0), 0.08, Kit.PLANK, true, 6)
				k.skull(p + Vector3.UP * (3.1 + 0.5 * (i % 2)), 1.3, -s * 0.5)
				k.candles(p + Vector3(0.3, 0, 0.4), 0.7, 6)
		k.candles(Vector3(0, 0.02, z + 6.0), 3.2, 52)
		k.box("gore", Vector3(0, 0.035, z + 11), Vector3(2.0, 0.01, 9), Kit.BLOOD, false)
		k.light(Vector3(0, 4.5, z + 9), Vector3(0, 6.0, z), 22, 8.0, Kit.HELL, 56), 40.0)
	if at != Vector3.INF: _did("shrine")
	for i in 26:
		put(mid + Vector3(rng.randf_range(-0.46, 0.46) * on.size.x, 0, rng.randf_range(-0.44, 0.44) * on.size.y), 0.9, rng.randf() * TAU, relic.bind(i), 8.0)

func relic(i: int) -> void:
	match i % 3:
		0: k.grave(Vector3.ZERO, 0.0, i % 2 == 0)
		1: k.bones(Vector3.ZERO, 0.8, 12)
		2:
			k.tube("paint", Vector3.ZERO, Vector3(0, 2.8, 0), 0.07, Kit.PLANK, false, 5)
			k.skull(Vector3(0, 2.7, 0), 1.2)
			k.candles(Vector3(0.2, 0, 0.3), 0.6, 5)

# Round the tall tower: the hogs' own yard. Cages, troughs, rails of meat.
func pens() -> void:
	var on := Fabric.block(110.0, 240.0, -116.0, 50.0)
	var mid := Vector3(on.get_center().x, 0, on.get_center().y)
	for i in 9:
		var a := TAU * i / 9.0
		var way := Vector3(cos(a) * on.size.x * 0.40, 0, sin(a) * on.size.y * 0.42)
		put(mid + way, 2.4 if i % 3 else 5.0, atan2(way.x, way.z), func():
			if i % 3:
				k.cage(Vector3.ZERO, Vector3(2.8, 2.3, 2.8), 0.0, true)
				k.trough(Vector3(0, 0, 2.1), 2.6, 0.0)
			else:
				k.meat_rail(Vector3(-4.2, 0, 0), Vector3(4.2, 0, 0), 4.0)
				k.stain(Vector3.ZERO, 3.4))
	put(mid + Vector3(-34, 0, 52), 4.0, 0.0, func(): k.bones(Vector3.ZERO, 3.2, 60))

# ---- Old Town

func _guns(on: Vector3, kinds: Array) -> void:
	for i in kinds.size():
		var a := TAU * i / kinds.size()
		var at := put(on + Vector3(cos(a), 0, sin(a)) * 4.5, 1.0, a, func(): k.box("paint", Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 0.8), Kit.PLANK, false), 14.0)
		if at != Vector3.INF: pickups.append({"kind": kinds[i], "pos": at + Vector3.UP * 1.0, "fixed": true})

# The clock square: twelve graves for the hours, and a bell nobody is to ring.
func clock() -> void:
	var on := Fabric.block(-330.0, -180.0, -236.0, -116.0)
	var mid := Vector3(on.get_center().x, 0, on.get_center().y)
	for i in 12:
		var a := TAU * i / 12.0
		var way := Vector3(sin(a) * on.size.x * 0.34, 0, -cos(a) * on.size.y * 0.34)
		var at := put(mid + way, 1.9, atan2(way.x, way.z), func():
			k.grave(Vector3.ZERO, 0.0, i == 11)
			k.candles(Vector3(0, 0.02, 1.5), 1.0, 9)
			k.words(["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"][i], Vector3(0, 0.06, 0), 0.0, 0.5, Kit.GORE)
			if i % 3 == 0:
				k.tube("paint", Vector3(1.4, 0, -1.0), Vector3(1.4, 3.4, -1.0), 0.08, Kit.PLANK, true, 6)
				k.skull(Vector3(1.4, 3.3, -1.0), 1.4)
				k.light(Vector3(0, 4.6, 1.0), Vector3.ZERO, 14, 5.0, Kit.HELL, 60), 12.0)
		if at != Vector3.INF: _did("hours")
	for side in [-1.0, 1.0]:
		put(mid + Vector3(side * 20.0, 0, on.size.y * 0.5 - 9.0), 3.0, 0.0, func():
			for s in [-2.6, 2.6]: k.tube("paint", Vector3(s, 0, 0), Vector3(s, 4.6, 0), 0.1, Kit.PLANK, true, 6)
			k.board("DON'T RING THE BELL" if side < 0 else "IT COUNTS US", Vector3(0, 3.9, 0.1), 0, 0.5, Color(0.9, 0.2, 0.12), Color(0.07, 0.05, 0.045), 5.4)
			k.stain(Vector3(0, 0, 1.6), 2.0))
	for i in 9:      # hung up round the square to be seen
		var a := TAU * (i + 0.5) / 9.0
		put(mid + Vector3(cos(a) * on.size.x * 0.42, 0, sin(a) * on.size.y * 0.42), 1.5, -a, func():
			k.tube("metal", Vector3(-1.0, 0, 0), Vector3(-1.0, 5.6, 0), 0.1, Kit.RUST, true, 7)
			k.tube("metal", Vector3(-1.0, 5.5, 0), Vector3(0.7, 5.5, 0), 0.07, Kit.RUST, false, 6)
			k.side_of_meat(Vector3(0.6, 5.4, 0), 1.2, a)
			k.stain(Vector3(0.6, 0, 0), 1.5), 10.0)

# The old market still trades. Nobody asks in what.
func market() -> void:
	for b: Rect2 in [Fabric.block(-480.0, -330.0, -236.0, -116.0), Fabric.block(-480.0, -330.0, -116.0, 36.0)]:
		var mid := Vector3(b.get_center().x, 0, b.get_center().y)
		for i in 10:
			var want := mid + Vector3((i % 5 - 2) * 15.0, 0, (i / 5) * 18.0 - 9.0)
			var name: String = ["FRESH TODAY", "BY THE POUND", "NO RETURNS", "LOCAL ONLY", "ASK INSIDE"][i % 5]
			if put(want, 3.4, PI if i / 5 else 0.0, func():
				k.box("paint", Vector3(0, 0.5, 0.6), Vector3(4.4, 1.0, 1.1), Kit.PLANK * (0.8 + 0.1 * (i % 3)))
				k.box("gore", Vector3(0, 1.02, 0.6), Vector3(4.0, 0.03, 0.9), Kit.BLOOD, false)
				for s in [-2.2, 2.2]: k.tube("paint", Vector3(s, 0, -1.4), Vector3(s, 3.2, -1.4), 0.08, Kit.PLANK, true, 6)
				k.box("paint", Vector3(0, 3.1, -0.3), Vector3(5.0, 0.07, 3.0), Color(0.26, 0.10, 0.08) if i % 2 else Color(0.28, 0.27, 0.22), false, Vector3(0.14, 0, 0))
				k.tube("metal", Vector3(-2.2, 2.7, -1.0), Vector3(2.2, 2.7, -1.0), 0.05, Kit.RUST, false, 6)
				for j in 3: k.side_of_meat(Vector3(-1.4 + j * 1.4, 2.7, -1.0), 0.72, j * 1.3 + i)
				k.board(name, Vector3(0, 2.75, 1.25), 0, 0.34, Color(0.92, 0.72, 0.42), Color(0.10, 0.05, 0.04), 4.0)
				k.stain(Vector3(0.4, 0, 2.2), 1.8)
				if i % 3 == 0: k.light(Vector3(0, 4.4, 2.5), Vector3(0, 0.8, 0), 12, 5.0, Kit.SICK, 58), 16.0) != Vector3.INF: _did("stalls")
		for i in 4: put(mid + Vector3(cos(i * 1.6) * 30.0, 0, sin(i * 1.6) * 30.0), 2.2, i, func(): k.cage(Vector3.ZERO, Vector3(2.8, 2.3, 2.8), 0.0, i % 3 != 0), 18.0)

# The gardens: dug up in rows while there was somebody to dig, and then not.
func burials() -> void:
	var b := Fabric.block(-330.0, -180.0, -116.0, 36.0)
	for half in 2:
		var mid := Vector3(b.get_center().x, 0, b.position.y + b.size.y * (0.25 + 0.5 * half))
		for i in 28:
			if put(mid + Vector3((i % 7 - 3) * 6.0, 0, (i / 7 - 1.5) * 6.5), 1.5, rng.randf_range(-0.12, 0.12), func(): k.grave(Vector3.ZERO, 0.0, i > 22 - half * 8), 5.0) != Vector3.INF: _did("graves")
		for i in 3:
			put(mid + Vector3((i - 1) * 18.0, 0, 15.0), 2.6, 0.0, func():
				for j in 6: k.body_bag(Vector3(-1.4 + (j % 3) * 1.4, 0, -1.2 + (j / 3) * 2.5), k.rng.randf_range(-0.2, 0.2)), 12.0)
		put(mid + Vector3(0, 0, -15.0), 1.6, 0.0, func():
			k.flood(Vector3.ZERO)
			k.light(Vector3(0, 7, 0), Vector3(0, 0, 9), 24, 5.0, Color(0.70, 0.95, 0.88), 58), 14.0)

# Somebody held out here as well. Their things are where they left them.
func last_house() -> void:
	var on := Vector3(-330, 0, -116)
	var at := put(on + Vector3(12, 0, 12), 3.3, 0.6, func():
		k.tent(Vector3.ZERO, 0.0, 4.4, 5.4, Color(0.42, 0.40, 0.34))
		k.cot(Vector3(-1.1, 0, -0.6), 0, 2)
		k.stain(Vector3(0, 0, 3.0), 2.2), 60.0)
	if at == Vector3.INF: return
	put(at + Vector3(5, 0, 3), 1.8, 0.3, func(): k.brazier(Vector3.ZERO))
	put(at + Vector3(-5, 0, 4), 2.6, 0.0, func():
		k.sandbags(Vector3(-2.0, 0, 0), Vector3(2.0, 0, 0), 4)
		k.board("STILL HERE", Vector3(0, 1.7, 0.1), 0, 0.42, Color(0.5, 0.42, 0.30), Color(0.12, 0.09, 0.07), 3.0))
	_guns(at, ["shotgun", "ammo", "nailer", "health", "saw"])

# ---- the Front

# The fair never closed. The lights are on, and the queue is still there.
func fair() -> void:
	var on := Fabric.block(-330.0, -180.0, 457.0, 561.0)
	var mid := Vector3(on.get_center().x, 0, on.get_center().y)
	if put(mid + Vector3(-34, 0, 24), 5.0, 0.0, func():      # what the queue is for
		k.heap(Vector3(0, 0, -1.5), 4.2, 2.0, Color(0.20, 0.15, 0.13), 1.0)
		for j in 46:      # heaped up like the coconuts they used to be
			var a := j * 2.399
			var r := 3.5 * sqrt(j / 46.0)
			k.skull(Vector3(cos(a) * r, 2.0 * (1.0 - pow(r / 4.2, 2.0)) - 0.05, sin(a) * r - 1.5), k.rng.randf_range(0.7, 1.15), k.rng.randf_range(-0.9, 0.9))
		k.candles(Vector3(0, 0.02, 2.4), 2.6, 34)
		k.board("EVERYONE GETS A PRIZE", Vector3(0, 6.6, -1.0), 0, 0.62, Color(1.0, 0.76, 0.3), Color(0.34, 0.03, 0.05), 8.0)
		for s in [-4.0, 4.0]: k.tube("metal", Vector3(s, 0, -1.2), Vector3(s, 7.2, -1.2), 0.12, Color(0.6, 0.16, 0.14), true, 7)
		k.light(Vector3(0, 5.0, 6.0), Vector3(0, 1.5, 0), 20, 8.0, Kit.HELL, 60), 30.0) != Vector3.INF: _did("prize")
	for i in 16:      # the queue
		put(mid + Vector3(-30.0 + i * 3.2, 0, 34.0 - 3.0 * sin(i * 0.5)), 0.8, i * 1.7, func():
			k.tube("paint", Vector3.ZERO, Vector3(0, 1.7, 0), 0.07, Kit.PLANK, false, 5)
			k.tube("paint", Vector3(-0.5, 1.3, 0), Vector3(0.5, 1.3, 0), 0.05, Kit.PLANK, false, 5)
			k.box("paint", Vector3(0, 1.0, 0), Vector3(0.6, 0.9, 0.24), [Color(0.45, 0.20, 0.18), Color(0.20, 0.27, 0.36), Color(0.50, 0.46, 0.34)][i % 3], false)
			k.skull(Vector3(0, 1.65, 0), 0.62), 5.0)
	for i in 12:
		var a := TAU * i / 12.0
		put(mid + Vector3(cos(a) * on.size.x * 0.36, 0, sin(a) * on.size.y * 0.34), 2.4 if i % 3 else 4.8, a, booth.bind(i), 16.0)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		put(mid + Vector3(cos(a) * 26.0, 0, sin(a) * 18.0), 0.9, 0.0, func():
			k.tube("metal", Vector3.ZERO, Vector3(0, 5.0, 0), 0.07, Kit.RUST, true, 6)
			var col: Color = [Kit.HELL, Kit.SICK, Color(0.45, 0.95, 0.65)][i % 3]
			k.lit(Vector3(0, 5.0, 0), Vector3(0.5, 0.4, 0.5), col, 1.8)
			k.light(Vector3(0, 5.2, 0), Vector3.ZERO, 17, 5.5, col, 66), 12.0)

func booth(i: int) -> void:
	match i % 3:
		0:
			k.meat_rail(Vector3(-4.0, 0, 0), Vector3(4.0, 0, 0), 3.8)
			k.stain(Vector3.ZERO, 3.2)
		1: k.cage(Vector3.ZERO, Vector3(2.8, 2.3, 2.8), 0.0, true)
		2:
			for j in 4: k.body_bag(Vector3(-1.5 + j, 0, 0), k.rng.randf_range(-0.3, 0.3))

# They were told there would be boats. Shore Drive is where the cars stopped, and the sand is where they waited.
func evacuation() -> void:
	for i in 3:
		put(Vector3(-440.0 + i * 130.0, 0, 561.0), 5.4, PI * 0.5 + 0.2 * (i - 1), func(): bus([Color(0.86, 0.60, 0.16), Color(0.22, 0.36, 0.42), Color(0.70, 0.16, 0.12)][i], "EVACUATION %d" % (i + 1)), 24.0)
	for i in 3:
		put(Vector3(-470.0 + i * 140.0, 0, 584.0), 4.4, PI, func():
			k.board(["BOATS AT DAWN", "ONE BAG EACH", "THERE ARE NO BOATS"][i], Vector3(0, 4.4, 0), 0, 0.62, Kit.PALE if i < 2 else Color(0.9, 0.16, 0.1), Color(0.05, 0.07, 0.07), 9.0)
			for s in [-3.6, 3.6]: k.tube("metal", Vector3(s, 0, -0.1), Vector3(s, 5.0, -0.1), 0.1, Kit.STEEL, true, 7), 22.0)
	for i in 84:
		var want := Vector3(-498.0 + (i % 28) * 13.2, 0, 583.0 + (i / 28) * 7.5 + 1.6 * sin(i * 2.3))
		if absf(want.x + 255.0) < 11.0: continue
		if put(want, 2.5, rng.randf_range(-0.5, 0.5), left.bind(i), 6.0) != Vector3.INF: _did("left behind")
	for i in 5:
		put(Vector3(-480.0 + i * 84.0, 0, 590.0), 1.6, PI, func():
			k.flood(Vector3.ZERO)
			k.light(Vector3(0, 7, 0), Vector3(0, 0, -10), 26, 5.0, Color(0.70, 0.95, 0.88), 58), 14.0)

func left(i: int) -> void:
	match i % 6:
		0, 3:
			for j in 6: k.body_bag(Vector3(-1.8 + (j % 3) * 1.8, 0, -1.2 + (j / 3) * 2.6), k.rng.randf_range(-0.25, 0.25))
		1: k.tent(Vector3.ZERO, 0, 4.4, 5.4, Color(0.60, 0.60, 0.54))
		2:      # what they brought
			for j in 9: k.box("paint", Vector3(k.rng.randf_range(-2.2, 2.2), 0.2, k.rng.randf_range(-1.8, 1.8)), Vector3(0.7, 0.42, 0.26) * k.rng.randf_range(0.8, 1.3), [Color(0.30, 0.17, 0.10), Color(0.16, 0.20, 0.28), Color(0.36, 0.10, 0.10), Color(0.30, 0.30, 0.26)][j % 4], false, Vector3(0, k.rng.randf() * TAU, 0))
		4:
			k.sandbags(Vector3(-2.3, 0, 0), Vector3(2.3, 0, 0), 4)
			k.stain(Vector3(0, 0, -2.0), 2.4)
		5: k.bones(Vector3.ZERO, 2.0, 30)

# The last ones went out along the pier and shut it behind them.
func pier() -> void:
	var x := -255.0
	for i in 3:
		put(Vector3(x + (i % 2) * 7.0 - 3.5, 0, 592.0 + i * 22.0), 2.4, 0.0, func():
			k.sandbags(Vector3(-2.0, 0, 0), Vector3(2.0, 0, 0), 4)
			k.stain(Vector3(0, 0, -2.4), 2.2)
			k.lit(Vector3(1.4, 1.2, 0), Vector3(0.2, 0.2, 0.2), Kit.HELL, 1.5), 6.0)
	for i in 9: put(Vector3(x + 3.0 * (1 if i % 2 else -1), 0, 660.0 + i * 13.0), 0.8, 0.0, func(): k.candles(Vector3.ZERO, 0.9, 8), 6.0)
	var end := Vector3(x + 17.0, 0, 696.0)
	if put(end, 2.2, 0.0, func():
		k.brazier(Vector3.ZERO)
		k.light(Vector3(0, 6.0, 0), Vector3.ZERO, 18, 6.0, Color(1.0, 0.62, 0.28), 68), 16.0) != Vector3.INF: _did("last stand")
	_guns(end, ["launcher", "ammo", "sniper", "health", "ammo"])

# ---- Hobb County

# Where the roads cross into the county somebody had tried to shut it.
func line() -> void:
	for z: float in ([-616.0, -496.0, -376.0] if quarter == "ruin_hobb_n" else [-236.0, -116.0, -6.0, 88.0, 180.0]):
		put(Vector3(1100, 0, z + 11.0), 3.4, -PI * 0.5, func():
			k.board(["HOBB COUNTY", "TURN BACK"][int(absf(z)) / 4 % 2], Vector3(0, 4.0, 0), 0, 0.7, Color(0.92, 0.72, 0.42), Color(0.10, 0.06, 0.045), 6.4)
			for s in [-2.7, 2.7]: k.tube("paint", Vector3(s, 0, -0.1), Vector3(s, 4.8, -0.1), 0.12, Kit.PLANK, true, 6)
			k.skull(Vector3(0, 4.6, 0), 1.3)
			k.light(Vector3(0, 6.0, 4.0), Vector3(0, 1.0, 1.0), 14, 5.0, Kit.SICK, 60), 14.0)
		for side in [-1.0, 1.0]:
			put(Vector3(1088, 0, z + side * 5.0), 2.6, PI * 0.5, func():
				k.sandbags(Vector3(-2.3, 0, 0), Vector3(2.3, 0, 0), 4)
				k.stain(Vector3(0, 0, 2.2), 2.2), 8.0)

# Up the middle of the yards, the way they were driven in, and the way they came out.
func herd() -> void:
	for i in 26:
		var x := 1130.0 + (i % 13) * 68.0
		var z := -496.0 if i < 13 else -376.0
		if absf(x - 1570.0) < 150.0: continue
		if put(Vector3(x, 0, z + 7.5 * (1 if i % 2 else -1)), 2.4, PI * 0.5 * (i % 2), func():
			k.cage(Vector3.ZERO, Vector3(2.8, 2.3, 2.8), 0.0, i % 3 == 0)
			for j in 5: k.stain(Vector3(0.3 * sin(j), 0, 2.0 + j), 1.2), 9.0) != Vector3.INF: _did("cages")
	for i in 12:
		put(Vector3(1150.0 + (i % 6) * 40.0 + (0.0 if i < 6 else 650.0), 0, -484.0 + 118.0 * (i % 2)), 3.0, i * 0.7, func(): k.bones(Vector3.ZERO, 2.4, 40), 12.0)
	# The fairground: lights on, nobody on the rides.
	var fair := Vector3(1780, 0, -566)
	for i in 8:
		var a := TAU * i / 8.0
		put(fair + Vector3(cos(a) * 30.0, 0, sin(a) * 26.0), 0.9, 0.0, func():
			k.tube("metal", Vector3.ZERO, Vector3(0, 5.0, 0), 0.07, Kit.RUST, true, 6)
			var col: Color = Kit.HELL if i % 2 else Kit.SICK
			k.lit(Vector3(0, 5.0, 0), Vector3(0.5, 0.4, 0.5), col, 1.8)
			k.light(Vector3(0, 5.2, 0), Vector3.ZERO, 18, 6.0, col, 66), 12.0)
		put(fair + Vector3(cos(a + 0.4) * 20.0, 0, sin(a + 0.4) * 18.0), 3.2, a, booth.bind(i), 12.0)
	_guns(Vector3(1310, 0, -376), ["saw", "ammo", "health"])
	_guns(Vector3(1830, 0, -496), ["launcher", "ammo", "nailer"])

# Everybody went to St Jude's first. The queue for the door is still in its good clothes.
func church() -> void:
	var on := Fabric.block(1210.0, 1310.0, -116.0, -6.0)
	var door := Vector3(on.get_center().x, 0, on.end.y - 6.0)
	for i in 14:
		put(door + Vector3(4.0 * (1 if i % 2 else -1), 0, -9.0 + i * 1.6), 0.8, 0.0, func(): k.candles(Vector3.ZERO, 0.8, 9), 4.0)
	put(door + Vector3(14, 0, 2), 2.8, -0.3, func():
		k.board("HE IS NOT IN", Vector3(0, 3.0, 0), 0, 0.6, Color(0.9, 0.2, 0.12), Color(0.07, 0.05, 0.045), 5.0)
		for s in [-1.8, 1.8]: k.tube("paint", Vector3(s, 0, -0.1), Vector3(s, 3.6, -0.1), 0.1, Kit.PLANK, true, 6)
		k.light(Vector3(0, 5.2, 3.0), Vector3(0, 1.0, 0), 13, 5.0, Kit.HELL, 60), 14.0)
	for i in 10: put(door + Vector3(-34.0 + i * 7.4, 0, 16.0 + 2.0 * (i % 2)), 2.0, 0.2 * (i % 3 - 1), func(): k.body_bag(Vector3.ZERO, 0.0), 8.0)
	_guns(door + Vector3(-16, 0, 2), ["shotgun", "ammo", "health"])

# Mercy General took them in until it could not, and then the street did.
func mercy() -> void:
	var on := Fabric.block(1830.0, 1930.0, -116.0, -6.0)
	var door := Vector3(on.get_center().x, 0, on.end.y - 6.0)
	for i in 8:
		put(door + Vector3(-30.0 + (i % 4) * 20.0, 0, 6.0 + (i / 4) * 9.0), 3.4, PI if i / 4 else 0.0, func():
			k.tent(Vector3.ZERO, 0, 5.0, 6.0, Color(0.60, 0.60, 0.54))
			k.cot(Vector3(-1.5, 0, -0.8), 0, i % 3)
			k.cot(Vector3(1.5, 0, -0.8), 0, (i + 1) % 3)
			k.lit(Vector3(0, 2.4, 0), Vector3(0.3, 0.2, 0.3), Kit.PALE if i % 3 else Kit.HELL, 1.2), 14.0)
	for i in 4:
		put(door + Vector3(-27.0 + i * 18.0, 0, 12.0), 2.6, 0.0, func():
			for j in 6: k.body_bag(Vector3(-1.4 + (j % 3) * 1.4, 0, -1.2 + (j / 3) * 2.5), k.rng.randf_range(-0.12, 0.12)), 12.0)
	put(door + Vector3(26, 0, 0), 1.6, 0.0, func():
		k.flood(Vector3.ZERO)
		k.light(Vector3(0, 7, 0), Vector3(-6, 0, 6), 22, 5.0, Color(0.70, 0.95, 0.88), 56), 14.0)
	_guns(door + Vector3(-22, 0, 1), ["health", "health", "sniper", "ammo"])

# The Starvue still has a full house. Nobody has started the picture.
func starvue() -> void:
	var on := Fabric.block(1310.0, 1410.0, 88.0, 180.0)
	var mid := Vector3(on.get_center().x, 0, on.get_center().y)
	for i in 14:
		put(mid + Vector3(-27.0 + (i % 7) * 9.0, 0, -8.0 + (i / 7) * 14.0), 0.9, PI, func():
			k.box("paint", Vector3(0, 0.45, 0), Vector3(0.6, 0.08, 0.6), Kit.PLANK, false)
			k.box("paint", Vector3(0, 0.85, -0.28), Vector3(0.6, 0.8, 0.07), Kit.PLANK, false)
			k.box("paint", Vector3(0, 0.95, 0), Vector3(0.5, 0.9, 0.24), [Color(0.45, 0.20, 0.18), Color(0.20, 0.27, 0.36), Color(0.50, 0.46, 0.34)][i % 3], false)
			k.skull(Vector3(0, 1.45, 0), 0.7), 6.0)
	put(mid, 1.4, 0.0, func(): k.candles(Vector3.ZERO, 1.2, 20), 16.0)

func bus(col: Color, name: String) -> void:
	k.box("paint", Vector3(0, 1.1, 0), Vector3(10.6, 1.4, 2.5), col)
	k.box("paint", Vector3(-0.4, 2.35, 0), Vector3(9.8, 1.15, 2.4), Color(0.04, 0.045, 0.05))
	k.box("paint", Vector3(-0.4, 3.0, 0), Vector3(10.0, 0.22, 2.5), col, false)
	for i in 8:
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(-4.9 + i * 1.3, 2.35, s * 1.22), Vector3(0.16, 1.15, 0.06), col, false)
			if i % 2: k.box("paint", Vector3(-4.3 + i * 1.3, 2.3, s * 1.27), Vector3(1.3, 0.24, 0.05), Kit.PLANK, false, Vector3(0, 0, 0.1 * (i % 3 - 1)))
	for x in [-3.4, 3.4]:
		for s in [-1.15, 1.15]: k._wheel(Vector3(x, 0.45, s), Vector3.BACK, 0.48, 0.3)
	for s in [-1.0, 1.0]: k.words(name, Vector3(0, 1.0, s * 1.275), 0 if s > 0 else PI, 0.5, Color(0.08, 0.07, 0.05))
	_did("buses")

# ------------------------------------------------------------------ the buildings

# Shops, by the note the living city keeps of them: shuttered with planks, smashed, or painted on.
func fronts() -> void:
	for shop: Array in city.shops:
		if quarter.begins_with("ruin_hobb") and not area.has_point(Vector2(shop[0].origin.x, shop[0].origin.z)): continue
		var wide: float = shop[1]
		var roll := rng.randf()
		k.frame = shop[0]
		if roll < 0.62:
			var n := maxi(1, int(wide / 2.5))
			for i in n:
				if rng.randf() < 0.16: continue
				var x := -wide * 0.5 + wide * (i + 0.5) / n
				k.boarded(Vector3(x, 1.55, 0.24), wide / n - 0.2, rng.randf_range(1.9, 2.7), rng.randf_range(-0.03, 0.03))
			_did("boarded")
		elif roll < 0.82:      # smashed in: glass on the pavement, a dark hole, something dragged out
			k.box("paint", Vector3(0, 1.5, 0.11), Vector3(minf(wide * 0.6, 3.6), 2.3, 0.04), Color(0.012, 0.011, 0.012), false)
			for i in 16: k.box("glass", Vector3(rng.randf_range(-0.4, 0.4) * wide, 0.03, rng.randf_range(0.6, 2.2)), Vector3(rng.randf_range(0.08, 0.3), 0.01, rng.randf_range(0.08, 0.3)), Color(0.5, 0.62, 0.62), false, Vector3(0, i, 0))
			for i in 5: k.stain(Vector3(0.2 * sin(i), 0, 1.0 + i * 0.7), 1.1)
			_did("smashed")
		if rng.randf() < 0.34 and wide > 3.6:
			k.words(SAID[rng.randi() % SAID.size()], Vector3(0, 1.75, 0.32), 0.0, minf(0.42, wide * 0.055), Kit.GORE * 1.4 if rng.randf() < 0.6 else ORANGE)
			_did("words")

# Whether there is wall behind this place on it: some begin above an archway, some have a way through.
func _backed(x: float, y: float) -> bool:
	return not _hit(k.frame * Vector3(x, y, 1.2), k.frame * Vector3(x, y, -0.6)).is_empty()

# The other walls: soot over burnt windows, sheets hung out, rubble at the foot, hands.
func walls() -> void:
	for w: Array in city.walls + city.fronts:
		var long: float = w[2]
		var high: float = w[3]
		if long < 5.0 or not area.has_point(Vector2(w[0].x, w[0].z)): continue
		var out: Vector3 = w[1]
		k.frame = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), w[0])
		var n := int(long / 9.0) + 1
		for i in n:
			var x := (float(i) + rng.randf_range(0.25, 0.75)) / n * long - long * 0.5
			var roll := rng.randf()
			if roll < 0.20 and high > 11.0:
				# Burnt out: a black mouth and what it breathed up the wall.
				var y := rng.randf_range(6.0, minf(high - 4.0, 24.0))
				if not _backed(x, y) or not _backed(x, y + 3.6): continue
				for j in 7:
					var wide := 2.6 * (1.0 - j * 0.09) * rng.randf_range(0.8, 1.1)
					k.box("paint", Vector3(x + rng.randf_range(-0.2, 0.2), y + j * 0.62, 0.07 + j * 0.002), Vector3(wide, 0.72, 0.02), Color(0.012, 0.011, 0.011).lerp(Color(0.09, 0.08, 0.075), j / 7.0), false)
				for j in 3: k.box("paint", Vector3(x + (j - 1) * 0.8, y - 0.4, 0.14), Vector3(0.12, 1.4, 0.08), Color(0.05, 0.04, 0.035), false, Vector3(0, 0, rng.randf_range(-0.3, 0.3)))
				_did("burnt")
			elif roll < 0.34 and high > 9.0:
				var y := rng.randf_range(5.0, minf(high - 2.5, 15.0))
				if not _backed(x, y): continue
				k.box("paint", Vector3(x, y, 0.16), Vector3(2.7, 1.7, 0.03), Color(0.62, 0.58, 0.48), false, Vector3(0.04, 0, rng.randf_range(-0.07, 0.07)))
				k.words(SHEETS[rng.randi() % SHEETS.size()], Vector3(x, y, 0.21), 0.0, 0.46, Color(0.30, 0.03, 0.02))
				_did("sheets")
			elif roll < 0.385:
				var foot: Vector3 = k.frame * Vector3(x, 0, 1.2)
				if absf(k.frame.origin.y) > 0.6 or ground(foot.x, foot.z) == INF or not _backed(x, 1.2) or not _backed(x, 0.5): continue
				# Something was held against this wall.
				for j in 5: k.box("gore", Vector3(x + rng.randf_range(-0.5, 0.5), rng.randf_range(0.5, 1.9), 0.05 + j * 0.002), Vector3(rng.randf_range(0.10, 0.34), rng.randf_range(0.4, 1.3), 0.01), Kit.BLOOD, false, Vector3(0, 0, rng.randf_range(-0.2, 0.2)))
				k.stain(Vector3(x, 0, 0.7), 1.5)
				_did("smears")
			elif roll < 0.47:
				var foot: Vector3 = k.frame * Vector3(x, 0, 2.4)
				var y := ground(foot.x, foot.z)
				if absf(k.frame.origin.y) > 0.6 or y == INF or not _backed(x, 0.6): continue
				foot.y = y
				if roomy(foot, 1.7):
					taken.append([foot, 1.7])
					k.heap(Vector3(x, 0, 1.5), 1.9, 1.1, Color(0.34, 0.30, 0.27))
					for j in 9: k.box("concrete", Vector3(x + rng.randf_range(-2, 2), rng.randf_range(0.1, 0.8), 1.5 + rng.randf_range(-1.0, 1.4)), Vector3(0.6, 0.25, 0.4) * rng.randf_range(0.6, 1.8), Kit.CONC, false, Vector3(rng.randf(), rng.randf() * TAU, rng.randf()))
					_did("rubble")

# ------------------------------------------------------------------ the streets

func _along(draw: Callable) -> void:
	for r: Array in Fabric.ROADS:
		var u := maxf(r[3], area.position.x if r[1] == "x" else area.position.y) + 8.0
		var end := minf(r[4], area.end.x if r[1] == "x" else area.end.y) - 8.0
		var i := 0
		while u < end:
			var at := Vector3(u, 0.03, r[2]) if r[1] == "x" else Vector3(r[2], 0.03, u)
			if area.has_point(Vector2(at.x, at.z)): draw.call(r, at, i)
			u += 13.0
			i += 1

func streets() -> void:
	_along(func(r: Array, at: Vector3, i: int):
		var yaw := PI * 0.5 if r[1] == "x" else 0.0      # a car's length lies along the street
		var across := Vector3(0, 0, 1) if r[1] == "x" else Vector3(1, 0, 0)
		var half: float = r[5]
		var want := at + across * rng.randf_range(-0.55, 0.55) * half
		var roll := rng.randf()
		_here(at + across * rng.randf_range(-0.6, 0.6) * half, yaw)
		if ground(k.frame.origin.x, k.frame.origin.z) != INF or i % 2:
			k.litter(half * 1.6, 11.0, 5)
			if rng.randf() < 0.5:      # a long drag to somewhere
				for j in 7: k.stain(Vector3(sin(j * 0.4 + i) * 0.7, 0, -4.0 + j * 1.2), 0.9)
		if roll < 0.40:
			if put(want, 2.7, yaw + rng.randf_range(-1.0, 1.0), func():
				k.car(Vector3.ZERO, 0.0)
				k.stain(Vector3(1.7, 0, 0.8), 1.4), 5.0) != Vector3.INF: _did("cars")
		elif roll < 0.47:
			put(want, 5.4, yaw + PI * 0.5 + rng.randf_range(-0.5, 0.5), func(): bus([Color(0.70, 0.16, 0.12), Color(0.22, 0.36, 0.42), Color(0.86, 0.60, 0.16)][i % 3], ["OUT OF SERVICE", "EVACUATION 3", "SPECIAL"][i % 3]), 6.0)
		elif roll < 0.60:
			if put(want, 2.6, yaw + PI * 0.5, func():
				k.sandbags(Vector3(-2.3, 0, 0), Vector3(2.3, 0, 0), 3)
				for s in [-1.4, 1.4]: k.barrier(Vector3(s - 0.9, 0, 1.4), Vector3(s + 0.9, 0, 1.5))
				k.lit(Vector3(0, 1.0, 0.1), Vector3(0.18, 0.18, 0.18), Kit.HELL, 1.4), 5.0) != Vector3.INF: _did("barricades")
		elif roll < 0.68:
			put(want, 1.9, rng.randf() * TAU, func(): k.bones(Vector3.ZERO, 1.5, 22), 5.0)
		elif roll < 0.76:
			put(want, 2.2, rng.randf() * TAU, func(): k.cage(Vector3.ZERO, Vector3(2.4, 2.2, 2.4), 0.0, rng.randf() < 0.7), 5.0)
		elif roll < 0.84:
			put(want, 2.0, yaw, func():
				for j in 3: k.body_bag(Vector3(-1.2 + j * 1.2, 0, 0), rng.randf_range(-0.3, 0.3)), 5.0))
	# Lamps still burning on somebody's generator: few, so the dark between them is long.
	_along(func(r: Array, at: Vector3, i: int):
		if (i + int(r[2])) % 5 != 0: return
		var across := Vector3(0, 0, 1) if r[1] == "x" else Vector3(1, 0, 0)
		put(at + across * (r[5] + 1.0), 0.8, 0.0, func():
			var red := (i / 5) % 3 == 1
			k.tube("metal", Vector3.ZERO, Vector3(0, 4.4, 0), 0.07, Kit.RUST, true, 6)
			k.lit(Vector3(0, 4.4, 0), Vector3(0.5, 0.24, 0.5), Kit.HELL if red else Kit.SICK, 1.6)
			k.light(Vector3(0, 4.6, 0), Vector3.ZERO, 16, 4.5, Kit.HELL if red else Kit.SICK, 64), 7.0))

# Meat on wires, from one side of the street to the other, over the heads of whoever walks under it.
func overhead() -> void:
	_along(func(r: Array, at: Vector3, i: int):
		if (i + int(absf(r[2]))) % 3 != 0: return
		var across := Vector3(0, 0, 1) if r[1] == "x" else Vector3(1, 0, 0)
		var high := Vector3.UP * rng.randf_range(7.4, 9.0)
		var a := _hit(at + high, at + high + across * 26.0)
		var b := _hit(at + high, at + high - across * 26.0)
		if a.is_empty() or b.is_empty() or absf(a.normal.y) > 0.3 or absf(b.normal.y) > 0.3: return
		k.at(0, 0, 0)
		k.wire(a.position, b.position, 1.1, 0.035)
		for j in range(1, 6):
			var f := (j + rng.randf_range(-0.25, 0.25)) / 6.0
			if rng.randf() < 0.30: continue
			var hook: Vector3 = (a.position as Vector3).lerp(b.position, f) - Vector3.UP * 4.4 * f * (1.0 - f)
			k.side_of_meat(hook, rng.randf_range(0.9, 1.25), rng.randf() * TAU)
			k.stain(Vector3(hook.x, 0.05, hook.z), 1.2)
		_did("wires"))

# ------------------------------------------------------------------ where the dead can walk

# Asked once the ruin itself is solid: a net of open places, joined where a body fits through.
func paths() -> Dictionary:
	var at := {}
	var step: float = ZONES[quarter].get("step", STEP)
	var wide := int(area.size.x / step)
	var deep := int(area.size.y / step)
	taken.clear()
	for i in wide:
		for j in deep:
			for nudge: Vector2 in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				var x := area.position.x + (i + 0.5) * step + nudge.x
				var z := area.position.y + (j + 0.5) * step + nudge.y
				var y := ground(x, z)
				if y == INF or not roomy(Vector3(x, y, z), 0.7): continue
				at[Vector2i(i, j)] = Vector3(x, y, z)
				break
	var next := {}
	var pairs: Array = []
	for key: Vector2i in at:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			if not at.has(key + way) or not passable(at[key], at[key + way]): continue
			pairs.append([key, key + way])
			for e: Array in [[key, key + way], [key + way, key]]:
				if not next.has(e[0]): next[e[0]] = []
				next[e[0]].append(e[1])
	# Only the piece you start in: a courtyard nobody can get out of is no use to anyone.
	var start := Vector2i.ZERO
	var best := INF
	for key: Vector2i in next:
		var off: float = at[key].distance_to(ZONES[quarter].heart)
		if off < best:
			best = off
			start = key
	var reached := _piece(start, next)
	if quarter != "ruin_downtown":      # nobody starts here: the biggest piece, and any other worth walking
		var seen := {}
		var sizes: Array = []
		reached = {}
		for key: Vector2i in next:
			if seen.has(key): continue
			var piece := _piece(key, next)
			seen.merge(piece)
			sizes.append(piece.size())
			if piece.size() > 24: reached.merge(piece)
		sizes.sort()
		sizes.reverse()
		print("INFO pieces ", sizes.slice(0, 8))
	var nodes := {}
	var edges: Array = []
	for key: Vector2i in reached: nodes["%d_%d" % [key.x, key.y]] = at[key]
	for e: Array in pairs:
		if reached.has(e[0]): edges.append(["%d_%d" % [e[0].x, e[0].y], "%d_%d" % [e[1].x, e[1].y]])
	count["paths"] = nodes.size()
	count["cut off"] = at.size() - nodes.size()
	# Something to pick up every so often.
	var n := 0
	for name: String in nodes:
		n += 1
		if n % 34 == 0 and nodes[name].distance_to(Plan.START) > 40.0:
			pickups.append({"kind": ["health", "ammo", "health", "ammo", "shotgun", "ammo", "nailer"][(n / 34) % 7], "pos": nodes[name] + Vector3.UP * 0.9, "fixed": true})
	return {"nav_nodes": nodes, "nav_edges": edges, "pickups": pickups}

func _piece(start: Vector2i, next: Dictionary) -> Dictionary:
	var out := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		for key: Vector2i in next.get(todo.pop_back(), []):
			if out.has(key): continue
			out[key] = true
			todo.append(key)
	return out

func passable(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 0.6: return false
	var side := (b - a).normalized().cross(Vector3.UP) * 0.45
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		for high in [0.55, 1.4]:
			if not _hit(a + off + Vector3.UP * high, b + off + Vector3.UP * high).is_empty(): return false
	var mid := (a + b) * 0.5
	return not _hit(mid + Vector3.UP * 1.5, mid - Vector3.UP).is_empty()
