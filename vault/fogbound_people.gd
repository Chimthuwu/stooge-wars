extends RefCounted
# Who is still in Mist Lake, and what they have about them. Fogbound itself is baked, so this is laid
# in as the map loads: people waiting for a ferry that does not come, the arcade's regulars, the
# motel's guests, and the signs, furniture and paint that go with them. Nothing solid stands on a
# route: keep the street, the arcade's cross aisle (z -45..-39), its door (x -14..-4), the motel's
# through passage (z 47..50) and the middle of the terminal (x 60..74) clear.

const B := preload("res://arena_builder.gd")
const Site := preload("res://arena_site.gd")
const Kit := preload("res://lowline_kit.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Graffiti := preload("res://graffiti.gd")
const KERB := 0.09         # the pavements are drawn this far above their slab
const NORTH := 0.0         # yaws: which way somebody faces
const SOUTH := PI
const WEST := PI / 2
const EAST := -PI / 2

var s = Site.new()
var kit
var crowd
var rng := RandomNumberGenerator.new()
var iron: StandardMaterial3D
var wood: StandardMaterial3D
var pale: StandardMaterial3D
var amber: StandardMaterial3D
var teal: StandardMaterial3D
var red: StandardMaterial3D

func fill(live: Node3D) -> void:
	rng.seed = 6620
	var base := Node3D.new()
	base.name = "MistLake"
	live.add_child(base)
	s.root = base
	kit = Kit.new(base)
	kit.prop_shade = Vector3(0.62, 0.62, 0.66)
	crowd = preload("res://civilians.gd").new()
	crowd.name = "MistLakeCivilians"
	live.add_child(crowd)
	iron = s.m(Color("1b242c"), 0.4, 0.7)
	wood = s.m(Color("5a4636"), 0.0, 0.9)
	pale = s.m(Color("8d8c80"), 0.0, 0.9)
	amber = s.m(Color("ffb064"), 0.0, 0.5, 1.6)
	teal = s.m(Color("7fd8c8"), 0.0, 0.5, 1.2)
	red = s.m(Color("ee3b28"), 0.0, 0.6, 1.6)
	_street(live)
	_arcade(live)
	_terminal(live)
	_motel(live)
	_shore(live)
	_paint()
	kit.commit()
	Site.join_static(base)

func one(role: String, at: Vector3, yaw: float, extra := {}) -> void:
	Places.person(s, crowd, rng, role, at, yaw, extra)

func seat(top: Vector3, yaw: float, edge: float, drinking := false) -> void:
	crowd.sit(Places.face(rng, rng.randf() < 0.5, false), top, yaw, drinking, top.y, edge)

func say(text: String, at: Vector3, yaw: float, size: float, colour: Color) -> void:
	Places.say(s, text, at, yaw, size, colour)

# ---------------------------------------------------------------- the street
func _street(live) -> void:
	for walk: Array in [[-116.0, -66.0, 10.95, 0.9], [-46.0, 8.0, 10.95, 0.7], [24.0, 88.0, 10.95, 1.0], [96.0, 40.0, -10.95, 0.8], [-20.0, -96.0, -10.95, 0.75]]:
		one("walk", Vector3(walk[0], KERB, walk[2]), 0.0, {"b": Vector3(walk[1], KERB, walk[2]), "speed": walk[3]})
	# The bus stop: two on the bench, two past caring, and a timetable that is all one time.
	seat(Vector3(-57.6, 0.6, 11.95), NORTH, 0.45)
	seat(Vector3(-54.6, 0.6, 11.95), NORTH, 0.45, true)
	one("smoke", Vector3(-51.9, KERB, 11.4), NORTH + 0.4)
	one("phone", Vector3(-60.2, KERB, 11.2), NORTH - 0.3)
	s.trim(-57.6, -54.4, 12.94, 12.99, 1.5, 2.8, s.m(Color("d8d2bc"), 0.0, 0.8, 0.35))
	for k in 5:
		say("06:20", Vector3(-57.1 + k * 0.55, 2.55, 12.92), PI, 0.17, Color("30342f"))
		say("06:20", Vector3(-57.1 + k * 0.55, 2.2, 12.92), PI, 0.17, Color("30342f"))
	live.light_pool(Vector3(-56, 3.0, 11.8), Color("ffc684"), 7, 2.4)
	s.trim(-58, -54, 11.6, 12.0, 3.3, 3.39, amber)
	# The pharmacy is the one shop still serving; the others have somebody at the glass anyway.
	for k in 3:
		one("idle", Vector3(60.4 + k * 1.3, 0.0, -23.9), EAST)
	one("work", Vector3(58.6, 0.0, -24.0), EAST)
	for arm: Array in [[63.0 - 0.35, 63.0 + 0.35, 5.7, 7.9], [61.9, 64.1, 6.45, 7.15]]:
		s.trim(arm[0], arm[1], -25.4, -25.2, arm[2], arm[3], s.m(Color("62f08a"), 0.0, 0.5, 2.0))
	live.light_pool(Vector3(63, 5.0, -22.5), Color("6df08f"), 13, 2.4)
	one("idle", Vector3(80.0, 0.0, -24.3), NORTH)
	one("smoke", Vector3(43.0, 0.0, -24.0), SOUTH)
	live.light_pool(Vector3(80, 3.2, -23.8), Color("ff8bb0"), 8, 2.0)
	s.trim(74, 86, -23.1, -23.0, 3.9, 4.0, s.m(Color("ff6f9f"), 0.0, 0.5, 1.8))
	# Ice chests outside the bait shop.
	for x in [39.6, 41.2]:
		s.box(x, x + 1.4, -25.2, -24.3, 0, 1.0, pale)
		s.trim(x + 0.05, x + 1.35, -25.15, -24.35, 1.0, 1.06, teal)
	# A car that has stopped, and its driver.
	one("phone", Vector3(-24.4, 0.0, 8.3), WEST)
	# Fingerposts, so the fog can be steered through: lit boards, all from the middle of the street.
	for post: Array in [[-14.0, 13.4, "MOTEL", "<", "ARCADE", "^"], [26.0, 13.4, "SIGNAL 06", "<", "FERRY", ">"], [-70.0, -13.4, "WATER TOWER", "^", "ARCADE", ">"], [36.0, -13.4, "ARCADE", "<", "PHARMACY", ">"]]:
		var x: float = post[0]
		var z: float = post[1]
		var out := -signf(z)
		var yaw := SOUTH if out < 0.0 else 0.0
		s.box(x - 0.1, x + 0.1, z - 0.1, z + 0.1, 0, 4.3, iron)
		for k in 2:
			var y := 3.75 - k * 0.8
			s.trim(x - 1.7, x + 1.7, z + out * 0.12, z + out * 0.2, y - 0.32, y + 0.32, s.m(Color("e9dcb4"), 0.0, 0.7, 0.8))
			say("%s   %s" % [post[2 + k * 2], post[3 + k * 2]], Vector3(x, y, z + out * 0.23), yaw, 0.42, Color("1a2226"))
	# Bills for the missing, on the shelter and along the arcade's front.
	var faces := ["HAVE YOU SEEN HER", "HE TOOK THE 06:20", "STILL WAITING", "ASK AT THE PIER"]
	for k in 6:
		var x := -40.6 + k * 1.3
		_bill(Vector3(x, 1.9 + (k % 2) * 0.15, -23.08), 0.0, faces[k % 4])
	one("idle", Vector3(-37.5, 0.0, -21.6), NORTH)

# A sheet of paper: a dark shape where the face should be, and a line under it.
func _bill(at: Vector3, yaw: float, text: String) -> void:
	var out := Vector3(sin(yaw), 0, cos(yaw))
	var turn := Vector3(0, yaw, 0)
	B.add_detail(s.root, "Bill", at, Vector3(0.8, 1.05, 0.02), s.m(Color("cfc7ae"), 0.0, 0.95, 0.12), turn)
	B.add_detail_cylinder(s.root, "Face", at + out * 0.02 + Vector3.UP * 0.18, 0.15, 0.15, 0.02, s.m(Color("23282b")), Vector3(PI / 2, yaw, 0))
	B.add_detail(s.root, "Shoulders", at + out * 0.02 + Vector3.DOWN * 0.1, Vector3(0.46, 0.2, 0.02), s.m(Color("23282b")), turn)
	say(text, at + out * 0.035 + Vector3.DOWN * 0.38, yaw, 0.075, Color("3a1512"))

# ---------------------------------------------------------------- the arcade
func _arcade(live) -> void:
	# At the machines: they stand at the south side of each row.
	for spot: Array in [[-30.3, -51.0], [-25.4, -51.0], [-18.3, -51.0], [4.7, -51.0], [19.4, -51.0], [-28.6, -33.0], [-14.9, -33.0], [6.4, -33.0], [21.0, -33.0]]:
		one("work", Vector3(spot[0], 0, spot[1] + 2.75), NORTH)
	one("idle", Vector3(-26.4, 0, -46.6), NORTH + 0.4)
	one("smoke", Vector3(8.2, 0, -46.4), NORTH - 0.6)
	# The prize counter, and its keeper.
	s.box(20, 30, -29.6, -28.7, 0, 1.1, wood)
	s.trim(19.9, 30.1, -29.7, -28.6, 1.1, 1.17, red)
	for shelf in 4:
		s.trim(20, 30, -24.1, -23.55, 1.0 + shelf * 0.8, 1.06 + shelf * 0.8, iron)
		for k in 11:
			var tint: Color = [Color("a8483f"), Color("3f7f84"), Color("c49a4c"), Color("6d5890")][(k * 3 + shelf) % 4]
			var size := 0.3 + 0.12 * ((k + shelf) % 3)
			B.add_detail(s.root, "Prize", Vector3(20.6 + k * 0.9, 1.06 + shelf * 0.8 + size * 0.5, -23.85), Vector3(size, size, size), s.m(tint, 0.0, 0.9, 0.1))
	say("PRIZES", Vector3(25, 4.75, -23.5), SOUTH, 0.9, Color("ffb35e"))
	say("PRIZES", Vector3(25, 0.62, -29.62), SOUTH, 0.5, Color("ffdc8d"))
	one("work", Vector3(25, 0, -26.6), NORTH)
	one("idle", Vector3(23.0, 0, -30.9), SOUTH)
	live.light_pool(Vector3(25, 4.2, -27.5), Color("ffb56a"), 11, 2.6)
	# Pool tables under long lamps, west of the machines.
	for z in [-52.0, -34.0]:
		s.box(-42.3, -39.3, z - 0.85, z + 0.85, 0, 0.9, wood)
		s.trim(-42.15, -39.45, z - 0.7, z + 0.7, 0.9, 0.92, s.m(Color("2c6f5c"), 0.0, 0.95, 0.12))
		for k in 8:
			B.add_detail(s.root, "Ball", Vector3(-41.8 + (k * 0.37), 0.96, z - 0.5 + fmod(k * 0.43, 1.0)), Vector3(0.09, 0.09, 0.09), s.m([Color("c8402e"), Color("d9a93c"), Color("e9e3d0"), Color("32548a")][k % 4], 0.1, 0.3))
		s.trim(-42.2, -39.4, z - 0.22, z + 0.22, 2.75, 2.95, iron)
		s.trim(-42.1, -39.5, z - 0.16, z + 0.16, 2.7, 2.75, amber)
		for x in [-42.0, -39.6]:
			s.trim(x, x + 0.03, z - 0.01, z + 0.02, 2.95, 9.0, iron)
		live.light_pool(Vector3(-40.8, 2.5, z), Color("ffc27c"), 7, 2.4)
		one("idle", Vector3(-38.4, 0, z + 0.4), WEST)
	one("work", Vector3(-40.8, 0, -50.4), NORTH)
	# Pinball along the front wall, backs to the shutters.
	for k in 7:
		var x := -37.0 + k * 1.9
		s.box(x - 0.42, x + 0.42, -26.0, -24.2, 0.55, 1.0, iron)
		for d: Array in [[-0.36, -25.9], [0.3, -25.9], [-0.36, -24.4], [0.3, -24.4]]:
			s.trim(x + d[0], x + d[0] + 0.06, d[1], d[1] + 0.06, 0, 0.55, pale)
		s.trim(x - 0.36, x + 0.36, -25.9, -24.5, 1.0, 1.02, [amber, teal, red][k % 3])
		s.trim(x - 0.45, x + 0.45, -24.4, -24.1, 1.0, 2.1, iron)
		s.trim(x - 0.38, x + 0.38, -24.45, -24.4, 1.15, 2.0, [teal, red, amber][k % 3])
	one("work", Vector3(-33.2, 0, -26.75), SOUTH)
	one("work", Vector3(-27.5, 0, -26.75), SOUTH)
	# Overhead ducts, the house rules, the high scores: every name on the board is the same one.
	for z in [-48.0, -36.5]:
		s.trim(-44, 31, z - 0.45, z + 0.45, 7.4, 8.3, pale)
		for k in 12:
			s.trim(-42.0 + k * 6.2, -41.8 + k * 6.2, z - 0.5, z + 0.5, 7.35, 8.35, iron)
	s.trim(-30, -18, -60.45, -60.3, 4.2, 8.4, s.m(Color("0c1116")))
	say("HIGH  SCORES", Vector3(-24, 7.7, -60.25), 0.0, 0.8, Color("ff6b42"))
	for k in 4:
		say("%d   YOU   %s" % [k + 1, ["999990", "062000", "062000", "062000"][k]], Vector3(-24, 6.8 - k * 0.7, -60.25), 0.0, 0.55, Color("8ae0cc"))
	for x in [-2.0, 20.0]:
		s.trim(x - 3.2, x + 3.2, -60.45, -60.3, 4.4, 6.4, s.m(Color("0c1116")))
	say("ONE  MORE  GO", Vector3(-2, 5.4, -60.25), 0.0, 0.75, Color("ffb35e"))
	say("NOBODY  LEAVES  EARLY", Vector3(20, 5.4, -60.25), 0.0, 0.5, Color("ffb35e"))
	# A lit runner from the door to the cross aisle.
	for d in [-14.6, -3.6]:
		s.trim(d, d + 0.2, -39.0, -24.6, 0.0, 0.03, red)
	# The change machine by the door.
	s.box(-1.4, -0.2, -25.6, -24.7, 0, 2.0, iron)
	s.trim(-1.2, -0.4, -25.65, -25.6, 1.1, 1.8, amber)
	say("CHANGE", Vector3(-0.8, 2.2, -25.6), SOUTH, 0.35, Color("ffdc8d"))

# ---------------------------------------------------------------- the ferry terminal
func _terminal(live) -> void:
	# Benches face the lake; most of the seats are taken.
	for spot: Array in [[45.4, 27.0], [48.2, 27.0], [54.0, 27.0], [56.6, 40.0], [46.6, 40.0], [45.2, 46.0], [54.2, 46.0], [77.0, 27.0], [87.2, 27.0], [85.0, 40.0], [78.8, 40.0], [87.6, 46.0], [76.6, 46.0]]:
		seat(Vector3(spot[0], 0.56, spot[1] + 0.6), SOUTH, 0.4, rng.randf() < 0.3)
	# Two queues at closed windows.
	for k in 4:
		one("idle" if k != 2 else "phone", Vector3(51.0, 0, 34.4 + k * 1.25), NORTH)
	for k in 3:
		one("idle", Vector3(82.0, 0, 34.4 + k * 1.25), NORTH)
	one("walk", Vector3(59.0, 0, 23.2), 0.0, {"b": Vector3(76.0, 0, 23.2), "speed": 0.55})
	one("work", Vector3(91.4, 0, 30.0), EAST)
	# The board: one crossing, still boarding.
	s.trim(57, 77, 19.55, 19.7, 5.6, 10.6, s.m(Color("0b1013")))
	say("DEPARTURES", Vector3(67, 9.8, 19.75), 0.0, 0.95, Color("ffcf8a"))
	for k in 4:
		say(["06:20    FAR SHORE     WAIT", "06:20    FAR SHORE     WAIT", "06:20    FAR SHORE     WAIT", "06:20    HOME          GONE"][k], Vector3(67, 8.8 - k * 0.85, 19.75), 0.0, 0.62, Color("ffb35e") if k < 3 else Color("ff5a3a"))
	live.light_pool(Vector3(67, 7.6, 23.0), Color("ffb873"), 14, 2.6)
	# A chart of the lake on the west wall: the route goes out and does not arrive.
	s.trim(40.5, 40.58, 24.0, 34.0, 3.2, 8.6, s.m(Color("23454c"), 0.0, 0.9, 0.16))
	for k in 9:
		var z := 25.0 + k * 0.8
		s.trim(40.58, 40.62, z, z + 0.45, 4.2 + sin(k * 0.5) * 1.4, 4.32 + sin(k * 0.5) * 1.4, amber)
	say("MIST LAKE   DEPTH UNKNOWN", Vector3(40.64, 8.0, 29.0), WEST, 0.42, Color("cfe6dc"))
	# Vending machines, still humming.
	for k in 4:
		var z := 36.4 + k * 1.5
		s.box(92.5, 93.4, z, z + 1.2, 0, 2.2, iron)
		s.trim(92.44, 92.5, z + 0.1, z + 0.85, 0.7, 2.0, [teal, amber, red, teal][k])
		for row in 3:
			for j in 3:
				B.add_detail(s.root, "Can", Vector3(92.42, 0.9 + row * 0.4, z + 0.25 + j * 0.22), Vector3(0.05, 0.22, 0.12), iron)
	live.light_pool(Vector3(90.6, 2.4, 39.3), Color("8fe6d6"), 8, 2.4)
	one("idle", Vector3(91.2, 0, 38.6), EAST)
	# Luggage nobody came back for, against the walls.
	for spot: Vector3 in [Vector3(42.4, 0, 21.2), Vector3(44.6, 0, 20.8), Vector3(90.6, 0, 21.4), Vector3(42.2, 0, 50.6), Vector3(91.4, 0, 50.4), Vector3(57.4, 0, 50.9)]:
		for k in 4:
			var size := Vector3(0.5 + 0.12 * (k % 3), 0.4 + 0.16 * ((k + 1) % 3), 0.34)
			B.add_detail(s.root, "Case", spot + Vector3((k % 2) * 0.72, size.y * 0.5 + (0.56 if k == 3 else 0.0), (k / 2) * 0.55 if k != 3 else 0.0), size, s.m([Color("5b3a34"), Color("3b4f56"), Color("7a6846"), Color("41384f")][k], 0.1, 0.8), Vector3(0, k * 0.5, 0))
	# Painted lane through the hall to the boarding doors, and a clock stopped over them.
	for x in [61.8, 72.0]:
		s.trim(x, x + 0.2, 20.0, 52.4, 0.0, 0.03, amber)
	say("BOARD HERE", Vector3(67, 0.04, 45.0), 0.0, 1.2, Color("ffcf8a"))
	(s.root.get_child(s.root.get_child_count() - 1) as Node3D).rotation = Vector3(-PI / 2, PI, 0)
	B.add_detail_cylinder(s.root, "Clock", Vector3(67, 7.6, 52.35), 1.3, 1.3, 0.12, s.m(Color("e6dfc6"), 0.0, 0.7, 0.7), Vector3(PI / 2, 0, 0))
	B.add_detail_cylinder(s.root, "Rim", Vector3(67, 7.6, 52.42), 1.45, 1.45, 0.12, iron, Vector3(PI / 2, 0, 0))
	for hand: Array in [[-2.09, 0.95, 0.09], [3.32, 0.62, 0.13]]:
		B.add_detail(s.root, "Hand", Vector3(67 + sin(hand[0]) * hand[1] * 0.45, 7.6 + cos(hand[0]) * hand[1] * 0.45, 52.26), Vector3(hand[2], hand[1], 0.03), iron, Vector3(0, 0, -hand[0]))
	# Pillars break the hall up and carry its lamps.
	for x in [60.4, 73.6]:
		for z in [26.0, 36.0, 46.0]:
			s.box(x - 0.35, x + 0.35, z - 0.35, z + 0.35, 0, 12, pale)
			s.trim(x - 0.4, x + 0.4, z - 0.4, z + 0.4, 0, 0.9, iron)
			s.trim(x - 0.42, x + 0.42, z - 0.42, z + 0.42, 3.4, 3.6, amber)
	for spot: Vector3 in [Vector3(51, 4.6, 30), Vector3(83, 4.6, 30), Vector3(51, 4.6, 44), Vector3(83, 4.6, 44)]:
		live.light_pool(spot, Color("ffbe85"), 17, 3.4)
		s.trim(spot.x - 1.6, spot.x + 1.6, spot.z - 0.12, spot.z + 0.12, 5.6, 5.75, amber)
		for d in [-1.4, 1.4]:
			s.trim(spot.x + d, spot.x + d + 0.03, spot.z, spot.z + 0.03, 5.75, 12.0, iron)

# ---------------------------------------------------------------- the motel
func _motel(live) -> void:
	for j in 6:
		var x := -96.0 + j * 15.0
		# A rug by the bed, a chair and a lamp in the window corner, a coat stand, a picture.
		s.trim(x + 4.2, x + 8.0, 36.0, 43.0, 0.0, 0.02, s.m([Color("5a2e34"), Color("2f4a4e"), Color("5a4a2c"), Color("40345a"), Color("2f4a4e"), Color("5a2e34")][j], 0.0, 1.0))
		kit.prop("loungeChair", Vector3(x + 12.6, 0, 52.8), -PI / 2 - 0.4, 1.3)
		kit.solid(Vector3(x + 12.6, 0.4, 52.8), Vector3(1.1, 0.8, 1.1))
		kit.prop("sideTable", Vector3(x + 13.4, 0, 54.6), PI, 1.2)
		kit.prop("lampRoundFloor", Vector3(x + 10.8, 0, 54.7), 0.0, 1.2)
		kit.prop("coatRackStanding", Vector3(x + 1.4, 0, 54.6), 0.0, 1.2)
		kit.prop("trashcan", Vector3(x + 8.4, 0, 41.6), 0.0, 1.0)
		s.trim(x + 0.42, x + 0.5, 36.6, 39.8, 1.9, 3.5, wood)
		s.trim(x + 0.5, x + 0.53, 36.75, 39.65, 2.05, 3.35, s.m(Color("2e4f57"), 0.0, 0.9, 0.12))
		B.add_detail_cylinder(s.root, "Moon", Vector3(x + 0.55, 2.95, 38.9), 0.2, 0.2, 0.02, s.m(Color("e4dcc0"), 0.0, 0.8, 0.4), Vector3(0, 0, PI / 2))
	# 11: packed, and not going. 12: a visitor's wall of paper and string. 13: nobody asks.
	for k in 3:
		B.add_detail(s.root, "Case", Vector3(-90.0 + k * 0.8, 0.35, 44.4), Vector3(0.62, 0.7, 0.36), s.m([Color("5b3a34"), Color("3b4f56"), Color("7a6846")][k], 0.1, 0.8))
	one("idle", Vector3(-90.6, 0, 52.4), SOUTH)
	# Room 12, inside the west wall. Keep the cork and all the threads
	# clear of the motel window and its opening.
	var board := Vector3(-80.48, 2.35, 45.6)
	B.add_detail(s.root, "CaseFrame", board, Vector3(0.12, 2.95, 6.1), wood)
	B.add_detail(s.root, "Cork", board + Vector3.RIGHT * 0.07, Vector3(0.04, 2.76, 5.88), s.m(Color("784932"), 0.0, 0.95))
	var pins: Array = []
	for k in 14:
		var at := board + Vector3(0.11, (k / 5 - 1) * 0.83 + rng.randf_range(-0.1, 0.1), (k % 5 - 2) * 1.13 + rng.randf_range(-0.16, 0.16))
		pins.append(at + Vector3.RIGHT * 0.03)
		B.add_detail(s.root, "Note", at, Vector3(0.02, 0.62, 0.5), s.m(Color("cfc7ae"), 0.0, 0.95, 0.15), Vector3(rng.randf_range(-0.15, 0.15), 0, 0))
		B.add_detail(s.root, "Pin", pins.back(), Vector3(0.04, 0.06, 0.06), red)
	for k in range(1, pins.size()):
		var a: Vector3 = pins[k - 1]
		var b: Vector3 = pins[(k * 5) % pins.size()]
		if a.distance_to(b) > 0.1:
			var string := B.add_detail(s.root, "String", (a + b) * 0.5, Vector3(0.015, 0.015, a.distance_to(b)), red)
			string.basis = Basis.looking_at(b - a, Vector3.RIGHT)
	one("idle", Vector3(-76.4, 0, 35.6), NORTH)
	# 14: the same time, written until the wall ran out.
	for row in 5:
		for k in 4:
			say("06:20", Vector3(-49.6 + k * 1.5 + row * 0.13, 1.3 + row * 0.52, 33.54), 0.0, 0.46, Color("9b2a1e"))
	one("smoke", Vector3(-41.0, 0, 51.6), SOUTH + 0.3)
	# 15: watching the set. 16: housekeeping has not been told.
	one("idle", Vector3(-25.2, 0, 46.6), NORTH)
	s.box(-14.6, -12.8, 51.4, 52.2, 0.15, 1.1, pale)
	for k in 4:
		B.add_detail(s.root, "Towels", Vector3(-14.3 + k * 0.42, 1.24, 51.8), Vector3(0.36, 0.28, 0.6), s.m(Color("c9c6ba"), 0.0, 1.0))
	one("work", Vector3(-15.4, 0, 51.8), EAST)
	# Out on the porch.
	seat(Vector3(-93.0, 0.74, 57.75), SOUTH, 0.65)
	seat(Vector3(-33.0, 0.74, 57.75), SOUTH, 0.65, true)
	one("smoke", Vector3(-72.6, 0, 60.4), SOUTH - 0.5)
	one("phone", Vector3(-48.4, 0, 58.4), SOUTH)
	one("walk", Vector3(-90.0, 0, 66.0), 0.0, {"b": Vector3(-40.0, 0, 66.0), "speed": 0.6})
	one("idle", Vector3(-20.6, 0, 73.0), WEST + 0.6)
	# The ice machine at the end of the row.
	s.box(-7.4, -5.6, 56.6, 57.6, 0, 2.1, pale)
	s.trim(-7.2, -5.8, 57.6, 57.66, 1.3, 1.95, teal)
	say("ICE", Vector3(-6.5, 1.62, 57.69), 0.0, 0.4, Color("10242a"))
	live.light_pool(Vector3(-6.5, 2.0, 59.0), Color("9fe8ea"), 6, 2.0)

# ---------------------------------------------------------------- the shore, the signal box, the tower
func _shore(live) -> void:
	# Anglers on the pier's edges, and one at the end of it who is not fishing.
	for spot: Array in [[19.4, 84.0, WEST], [34.4, 78.5, EAST], [34.4, 90.5, EAST]]:
		var at := Vector3(spot[0], 0.2, spot[1])
		one("idle", at, spot[2])
		var out := -1.0 if spot[2] == WEST else 1.0
		var rod := B.add_detail(s.root, "Rod", at + Vector3(out * 1.5, 1.7, 0.35), Vector3(0.035, 0.035, 2.9), wood)
		rod.basis = Basis.looking_at(Vector3(out, 0.55, 0))
		B.add_detail(s.root, "Line", at + Vector3(out * 2.7, 0.9, 0.35), Vector3(0.012, 3.0, 0.012), pale)
		s.trim(at.x - out * 0.9 - 0.2, at.x - out * 0.9 + 0.2, at.z + 0.6, at.z + 1.0, 0.2, 0.6, pale)
	one("idle", Vector3(27.0, 0.2, 95.6), SOUTH)
	# Lanterns down the middle of the deck lead out to them.
	for k in 4:
		var z := 74.5 + k * 6.6
		for x in [22.0, 32.0]:
			B.add_detail(s.root, "Lantern", Vector3(x, 0.48, z), Vector3(0.24, 0.36, 0.24), amber)
			B.add_detail(s.root, "Cap", Vector3(x, 0.7, z), Vector3(0.32, 0.06, 0.32), iron)
	live.light_pool(Vector3(27, 3.0, 93.0), Color("ffb469"), 12, 2.4)
	# The rails that the inspection lane's striped awnings hang from.
	for run: Array in [[39.0, 57.4], [76.0, 94.4]]:
		s.trim(run[0], run[1], 60.12, 60.34, 4.82, 4.94, iron)
	# Customs: a guard, and people with their papers ready.
	one("work", Vector3(85.0, 0, 73.2), NORTH)
	for k in 2:
		one("idle", Vector3(85.0 + k * 1.3, 0, 71.2 - k * 0.9), SOUTH)
	one("idle", Vector3(51.0, 0, 72.8), SOUTH)
	# The signalman's desk already has its lamps; now it has its signalman.
	one("work", Vector3(12.0, 6.5, 48.9), SOUTH)
	live.light_pool(Vector3(12.5, 9.6, 49.0), Color("ffbf7c"), 9, 2.4)
	kit.prop("chair", Vector3(16.8, 6.5, 48.4), PI, 1.0)
	# The water board's crew under the tank, with the lamp's mast up to its light.
	one("work", Vector3(-79.0, 0, -36.0), NORTH)
	one("phone", Vector3(-86.6, 0, -35.2), WEST)
	s.trim(-83.12, -82.88, -50.12, -49.88, 40.5, 42.6, iron)
	for k in 3:
		s.box(-81.6 + k * 1.2, -80.8 + k * 1.2, -38.4, -37.6, 0, 0.7, s.m(Color("a06a34"), 0.1, 0.8))
	live.light_pool(Vector3(-83, 5.0, -36), Color("ffb469"), 13, 2.2)
	# What came ashore: a boat hauled out and left on its side by the sheds.
	var hull: StandardMaterial3D = s.m(Color("4d5f62"), 0.1, 0.85)
	for d in [-1.0, 1.0]:
		var plank := B.add_box(s.root, "Hull", Vector3(66.0, 0.75, 78.0 + d * 0.75), Vector3(7.0, 0.16, 1.5), hull)
		plank.rotation.x = d * 0.85 + 0.25
	B.add_detail(s.root, "Keel", Vector3(66.0, 0.2, 78.0), Vector3(7.4, 0.24, 0.2), wood)
	for k in 5:
		B.add_detail(s.root, "Thwart", Vector3(63.4 + k * 1.3, 0.95, 78.0), Vector3(0.24, 0.08, 1.7), wood, Vector3(0.25, 0, 0))
	say("SLOOMA", Vector3(64.6, 0.9, 76.55), PI, 0.5, Color("d8d2bc"))

# ---------------------------------------------------------------- the paint
func _paint() -> void:
	var at_wall := func(name: String, at: Vector3, out: Vector3, room: Vector2): Graffiti.spray(s.root, name, at, out, room, Vector3.UP, 0.1)
	# The railway's piers are ten metres across: the biggest walls in the place.
	at_wall.call("piece_hellman", Vector3(-31.0, 3.2, -79.0), Vector3.LEFT, Vector2(9.0, 5.4))
	at_wall.call("piece_skullfuck", Vector3(-9.0, 3.2, -79.0), Vector3.RIGHT, Vector2(9.0, 5.4))
	at_wall.call("old_gleegack", Vector3(29.0, 3.2, -79.0), Vector3.LEFT, Vector2(9.0, 5.0))
	at_wall.call("piece_greedo", Vector3(51.0, 3.0, -79.0), Vector3.RIGHT, Vector2(9.0, 5.0))
	# The arcade's blind end walls, the sheds, and the back of the motel.
	at_wall.call("piece_gooch", Vector3(-45.0, 3.0, -52.0), Vector3.LEFT, Vector2(9.0, 5.0))
	at_wall.call("old_dixon", Vector3(32.0, 3.0, -32.0), Vector3.RIGHT, Vector2(9.0, 4.6))
	at_wall.call("piece_chimi", Vector3(-89.7, 3.1, 33.0), Vector3.FORWARD, Vector2(5.2, 4.4))
	at_wall.call("tag_peta", Vector3(-59.7, 2.4, 33.0), Vector3.FORWARD, Vector2(4.6, 3.0))
	at_wall.call("tag_doz", Vector3(-29.7, 2.6, 33.0), Vector3.FORWARD, Vector2(4.6, 3.0))
	at_wall.call("stencil_gooch", Vector3(40.0, 3.4, 29.0), Vector3.LEFT, Vector2(6.0, 4.0))
	at_wall.call("tag_slooma", Vector3(94.0, 3.0, 40.0), Vector3.RIGHT, Vector2(6.0, 3.6))
	at_wall.call("tag_gleegack", Vector3(56.0, 1.9, 78.5), Vector3.RIGHT, Vector2(4.6, 2.4))
