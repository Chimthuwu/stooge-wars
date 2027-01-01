extends RefCounted
# Vice District's places you can walk into. Each finds the nearest clear lot to where it wants to be,
# has a front door and a back door on one straight aisle, and is staffed. Everyone here is an adult;
# the strip club's performers stay in stage clothes and the parlour is a reception and a locked door.

const Architecture := preload("res://vice_architecture.gd")
const Builder := preload("res://arena_builder.gd")
const Life := preload("res://vice_life.gd")

const UP := 4.4           # ceiling height

# name, kind, width, depth, where it would like to be, sign colour
const VENUES := [
	["LUCKY STAR PACHINKO", "pachinko", 22.0, 18.0, Vector2(-70, 12), Color(1.0, 0.72, 0.2)],
	["THE VELVET ROOM  ·  ADULTS 18+", "strip", 26.0, 20.0, Vector2(45, -100), Color(1.0, 0.16, 0.62)],
	["HOUSE OF LANTERNS  ·  ADULTS 18+", "parlour", 16.0, 12.0, Vector2(78, -100), Color(1.0, 0.2, 0.25)],
	["SONG BOX KARAOKE", "karaoke", 18.0, 14.0, Vector2(130, 30), Color(0.6, 0.3, 1.0)],
	["ODDS AND ENDS  ·  BETTING", "betting", 16.0, 12.0, Vector2(-140, -40), Color(0.5, 1.0, 0.25)],
	["NIGHT CLINIC", "clinic", 14.0, 12.0, Vector2(-45, 105), Color(0.1, 0.9, 1.0)],
	["SECOND CHANCE PAWN", "pawn", 14.0, 12.0, Vector2(70, 105), Color(1.0, 0.6, 0.15)],
	["AFTER DARK  ·  ADULTS 18+", "adult", 14.0, 12.0, Vector2(100, -60), Color(1.0, 0.16, 0.62)],
]

static func build(s, crowd: Node3D, plan, rng: RandomNumberGenerator) -> void:
	for i in VENUES.size():
		var v: Array = VENUES[i]
		var lot := _find(plan, v[4], v[2], v[3])
		if lot.is_empty():
			push_warning("Vice District: no room for %s" % v[0])
			continue
		# Blocked before it is built, so its own routes cannot cut through its walls.
		plan.blocked.append(lot.rect as Rect2)
		_venue(s, crowd, plan, rng, i, v, lot.centre, lot.facing)
		var rooms: Array = s.root.get_meta("indoors", [])
		rooms.append(Life._foot(lot.centre, lot.facing, v[2], v[3]))
		s.root.set_meta("indoors", rooms)
	_market(s, crowd, plan, rng)

# The nearest free ground to the wish, searched outwards in rings.
static func _find(plan, wish: Vector2, width: float, depth: float) -> Dictionary:
	for ring in 24:
		for step in maxi(1, ring * 6):
			var at := wish + Vector2.from_angle(TAU * step / maxi(1, ring * 6)) * ring * 4.0
			var facing := Life._to_road(plan, at)
			var rect := Life._foot(at, facing, width + 1.0, depth + 4.0)
			if plan.clear_for(rect):
				return {"centre": at, "facing": facing, "rect": rect}
	return {}

static func _venue(s, crowd: Node3D, plan, rng: RandomNumberGenerator, index: int, v: Array, c: Vector2, f: Vector2) -> void:
	var kind: String = v[1]
	var w: float = v[2] * 0.5
	var d: float = v[3] * 0.5
	var color: Color = v[5]
	var wall: StandardMaterial3D = s.m(Color(0.1, 0.07, 0.11), 0.15, 0.7)
	var inner: StandardMaterial3D = s.m({"clinic": Color(0.55, 0.62, 0.66), "pawn": Color(0.24, 0.18, 0.12)}.get(kind, Color(0.16, 0.06, 0.12)), 0.2, 0.6)
	var dark: StandardMaterial3D = s.m(Color(0.03, 0.02, 0.05), 0.3, 0.5)
	var steel: StandardMaterial3D = s.m(Color(0.3, 0.3, 0.35), 0.7, 0.3)
	var neon := Life._glow(s, color, 2.0)
	var soft := Life._glow(s, color, 0.6)
	var aisle := w - 2.2
	var p := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, solid := true) -> void:
		Life._part(s, c, f, x0, x1, z0, z1, y0, y1, mat, solid)
	var person := func(role: String, x: float, z: float, turn: float, female: bool, stage: bool = false, height: float = 0.0) -> void:
		var at := Life._at(c, f, x, z)
		# `turn` 0 faces the venue's front (+z); a body's own forward is -z, hence the half turn.
		crowd.add(role, Life._look(rng, female, stage), Vector3(at.x, height, at.y), Life._yaw(f) + turn + PI)
	# Walls, with a door at both ends of the aisle, then the roof and a storey over it.
	for z in [-d, d - 0.4]:
		p.call(-w, aisle - 1.4, z, z + 0.4, 0.0, UP, wall)
		p.call(aisle + 1.4, w, z, z + 0.4, 0.0, UP, wall)
		p.call(aisle - 1.4, aisle + 1.4, z, z + 0.4, 3.1, UP, wall)
	p.call(-w, -w + 0.4, -d + 0.4, d - 0.4, 0.0, UP, wall)
	p.call(w - 0.4, w, -d + 0.4, d - 0.4, 0.0, UP, wall)
	p.call(-w, w, -d, d, UP, UP + 0.4, inner)
	var top := rng.randf_range(8.0, 13.0)
	p.call(-w + 1.0, w - 1.0, -d + 1.0, d - 1.0, UP + 0.4, top, wall)
	# Close the street wall above the through-aisle, leaving both doors intact.
	var crown: float = top + [39.0,36.0,42.0,25.0,17.0,52.0,21.0,30.0][index]
	if kind not in ["strip", "parlour", "adult", "karaoke"]:
		var use: int = {"pachinko": Architecture.Family.CLUB, "betting": Architecture.Family.ENTERTAINMENT, "clinic": Architecture.Family.CORPORATE, "pawn": Architecture.Family.APARTMENTS}[kind]
		Architecture.mass(s, Life._foot(c,f,w*2-2.2,d*2-2.2),top,crown,use,index+210,true)
	var high := Life._at(c,f,0,d+0.3)
	var frontage := Architecture.Site.Facade.new(s.root,Vector3(high.x,0,high.y),Life._yaw(f))
	var campaign: String = ["LUCKY STAR","VELVET","LANTERNS","SONG BOX","ODDS / ENDS","NIGHT CLINIC","SECOND CHANCE","AFTER DARK"][index]
	Architecture.screen(s,frontage.frame*Vector3(0,top+6,0),Life._yaw(f),Vector2(1.61*w,11),[0,3,3,1,0,2,2,1][index],campaign,"O P E N   /   2 4 H",14)
	for edge: float in [-1,1]:
		var x := edge*(w-0.58)
		frontage.panel(x,top*0.5+6,0,0.69,top+6,1.32,dark)
		frontage.panel(x,top*0.5+6,0.72,0.17,top+6,0.16,soft)
		for floor_index in 3:
			frontage.panel(x,6.7+floor_index*1.21,0.81,1.17,0.8,0.19,steel)
	var rear := Life._at(c,f,2,-d-0.1)
	var yard := Architecture.Site.Facade.new(s.root,Vector3(rear.x,0,rear.y),Life._yaw(f)+PI)
	yard.panel(0,1.65,0,4.9,3.3,0.13,steel)
	for blade in 18:
		yard.panel(0,0.16+blade*0.17,0.09,4.75,0.05,0.08,dark)
	yard.panel(0,3.69,0.57,5.5,0.25,1.4,dark)
	yard.panel(0,3.52,0.98,3.1,0.07,0.08,soft)
	yard.sign_text(["RENT STRIKE","NO SIGNAL","ORBIT LIES","PAY US"][index%4],Vector3(0,1.66,0.16),0.58,Color("ee8a5f"))
	if kind in ["strip", "parlour", "adult", "karaoke"]:
		var family := Architecture.Family.HOTEL if kind in ["parlour", "adult"] else Architecture.Family.ENTERTAINMENT
		Architecture.mass(s, Life._foot(c, f, w * 2 - 2.2, d * 2 - 2.2), top, crown, family, 6108 + index, true)
		if kind in ["strip", "parlour", "adult"]:
			# Append to the population only after the seeded commuter pass.
			var staff: Array = s.root.get_meta("vice_hosts", [])
			for i in 2:
				var street := Life._at(c, f, -w + 1.8 + i * 1.42, d + 0.92)
				staff.append([Vector3(street.x, 0, street.y), Life._yaw(f) + PI + (1.1 if i == 0 else -1.1), "talk" if i == 0 else "idle"])
			s.root.set_meta("vice_hosts", staff)
		if kind == "parlour":
			var panel := Life._at(c, f, 0, d - 0.66)
			Architecture.screen(s, Vector3(panel.x, top + 8, panel.y), Life._yaw(f), Vector2(11, 13), 3,
				"LOVE.exe", "REST  3800  /  STAY  7200", 14)
			var walk := Life._at(c, f, -1.0, d + 6.0)
			var entrance := Life._at(c, f, -4.0, d)
			s.root.set_meta("vice_hosts_view", [Vector3(walk.x, 0.22, walk.y), Vector3(entrance.x, 1.8, entrance.y)])
			var rate := Life._at(c, f, -2.5, d + 0.18)
			p.call(-4.35, -0.65, d, d + 0.15, 0.61, 2.44, dark, false)
			for room in 8:
				var left := -4.04 + (room % 4) * 0.8
				var low := 0.83 + floori(room / 4.0) * 0.32
				p.call(left, left + 0.64, d + 0.15, d + 0.19, low, low + 0.24, soft if room in [2, 5] else steel, false)
			Life._text(s, "ROOMS AVAILABLE\nREST 3800   STAY 7200", Vector3(rate.x, 1.91, rate.y), Life._yaw(f), color, 0.28)
			s.root.set_meta("vice_hotel_view", [Vector3(Life._at(c, f, 0, d + 9).x, 0.4, Life._at(c, f, 0, d + 9).y), Vector3(c.x, 13.5, c.y)])

	for k in 5:
		var x := -w + 2.5 + k * (w * 2.0 - 5.0) / 4.0
		p.call(x - 0.6, x + 0.6, d - 1.0, d - 0.94, UP + 1.6, UP + 3.0, Life._glow(s, Color(1.0, 0.75, 0.45), 0.5 if (k + index) % 3 else 1.4), false)
	p.call(-w + 0.4, w - 0.4, -d + 0.4, d - 0.4, 0.0, 0.03, s.m(inner.albedo_color.darkened(0.75), 0.3, 0.35), false)
	for z in [-d + 0.5, d - 0.6]:
		p.call(-w + 0.5, aisle - 1.6, z, z + 0.08, 3.6, 3.7, neon, false)
	p.call(-w + 0.5, -w + 0.58, -d + 0.5, d - 0.5, 3.6, 3.7, neon, false)
	p.call(aisle - 1.55, aisle - 1.4, d - 0.02, d + 0.06, 0.0, 3.1, neon, false)
	p.call(aisle + 1.4, aisle + 1.55, d - 0.02, d + 0.06, 0.0, 3.1, neon, false)
	p.call(-w, w, d, d + 1.3, 3.5, 3.7, s.m(color.darkened(0.65), 0.1, 0.6), false)
	var front := Life._at(c, f, 0.0, d + 0.1)
	Life._text(s, v[0], Vector3(front.x, UP + 0.6, front.y), Life._yaw(f), color, minf(1.2, w * 0.11))
	var back := Life._at(c, f, aisle, -d - 0.1)
	Life._text(s, "EXIT", Vector3(back.x, 3.6, back.y), Life._yaw(f) + PI, Color(0.3, 1.0, 0.4), 0.4)
	# A dim, coloured room light; the neon and the lamps do the rest.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x, 3.4, c.y)
	lamp.light_color = color.lerp(Color(1.0, 0.85, 0.7), 0.45)
	lamp.light_energy = 0.45
	lamp.omni_range = minf(w, d) * 1.5
	lamp.shadow_enabled = false
	s.root.add_child(lamp)
	# Wainscot, pilasters and lit frames down both side walls; lamps over the floor.
	var wood: StandardMaterial3D = s.m(Color(0.07, 0.035, 0.03), 0.35, 0.35)
	for side: float in [-1.0, 1.0]:
		var face: float = side * (w - 0.4)
		p.call(face, face - side * 0.06, -d + 0.4, d - 0.4, 0.0, 1.2, wood, false)
		p.call(face, face - side * 0.09, -d + 0.4, d - 0.4, 1.2, 1.28, steel, false)
		var z := -d + 2.0
		var n := 0
		while z < d - 2.0:
			p.call(face, face - side * 0.14, z - 0.15, z + 0.15, 0.0, UP, wood, false)
			p.call(face, face - side * 0.05, z + 0.6, z + 2.0, 1.7, 3.0, dark, false)
			p.call(face, face - side * 0.07, z + 0.75, z + 1.85, 1.85, 2.85, Life._glow(s, Life.NEONS[(index + n) % Life.NEONS.size()], 0.35), false)
			z += 3.0
			n += 1
	for x in [-w * 0.5, w * 0.25]:
		for z in [-d * 0.45, d * 0.45]:
			p.call(x - 0.7, x + 0.7, z - 0.25, z + 0.25, UP - 0.12, UP - 0.02, Life._glow(s, Color(1.0, 0.82, 0.62), 1.3), false)
	match kind:
		"pachinko":
			var cabinet: StandardMaterial3D = s.m(Color("3a1622"), 0.35, 0.4)
			var trim_: StandardMaterial3D = s.m(Color("a07a3c"), 0.5, 0.4)
			for row in 3:
				var z := -d + 3.0 + row * (d * 2.0 - 6.0) / 2.0
				var x := -w + 1.2
				while x < aisle - 3.0:
					p.call(x, x + 1.1, z - 0.4, z + 0.4, 0.0, 2.1, cabinet)
					p.call(x + 0.04, x + 1.06, z - 0.44, z - 0.4, 0.25, 1.95, trim_, false)
					p.call(x + 0.06, x + 1.04, z + 0.4, z + 0.62, 0.62, 0.86, trim_, false)
					p.call(x + 0.05, x + 1.05, z + 0.4, z + 0.5, 1.92, 2.08, Life._glow(s, Color(1.0, 0.8, 0.45), 0.9), false)
					p.call(x + 0.1, x + 1.0, z + 0.4, z + 0.46, 0.9, 1.9, Life._glow(s, Life.NEONS[rng.randi() % Life.NEONS.size()], 1.1), false)
					p.call(x + 0.35, x + 0.75, z + 0.75, z + 1.15, 0.0, 0.55, dark, false)
					if rng.randf() < 0.3:
						var player := Life._at(c, f, x + 0.55, z + 0.95)
						crowd.sit(Life._look(rng, rng.randf() < 0.4, false), Vector3(player.x, 0.55, player.y), Life._yaw(f), false, 0.52, 0.2)
					x += 1.5
			p.call(aisle - 3.0, aisle - 2.2, d - 6.0, d - 2.0, 0.0, 1.15, dark)
			person.call("work", aisle - 3.6, d - 4.0, PI * 0.5, true)
		"strip":
			# Vestibule screen and reception.
			p.call(-w + 0.4, aisle - 3.0, d - 5.0, d - 4.7, 0.0, 3.0, inner)
			p.call(aisle - 6.0, aisle - 3.4, d - 3.0, d - 2.2, 0.0, 1.15, dark)
			person.call("work", aisle - 4.7, d - 3.7, 0.0, true)
			person.call("idle", aisle + 1.0, d + 1.2, 0.0, false)
			# The stage, its lights and two performers.
			p.call(-7.0, 3.0, -4.0, 0.0, 0.0, 0.7, s.m(Color(0.22, 0.05, 0.18), 0.4, 0.3))
			p.call(-7.0, 3.0, -0.05, 0.02, 0.55, 0.68, neon, false)
			for x in [-4.5, 0.5]:
				p.call(x - 0.06, x + 0.06, -2.1, -1.9, 0.7, UP, steel, false)
				p.call(x - 1.0, x + 1.0, -3.0, -1.0, 0.7, 0.72, soft, false)
				person.call("dance", x, -1.6, 0.0, true, true, 0.7)
			for x in [-6.0, -3.0, 0.0, 2.0]:
				p.call(x - 0.4, x + 0.4, 1.2, 2.0, 0.0, 0.55, inner, false)
				if rng.randf() < 0.75:
					var seat := Life._at(c, f, x, 1.6)
					crowd.sit(Life._look(rng, rng.randf() < 0.2, false), Vector3(seat.x, 0.55, seat.y), Life._yaw(f), true, 0.52, 0.4)
			# Booths down the far wall, the bar, and the dressing corridor behind the stage.
			for z in [-3.5, 0.5]:
				p.call(-w + 0.4, -w + 3.0, z - 0.2, z, 0.0, 1.6, inner)
				p.call(-w + 1.0, -w + 2.4, z + 0.9, z + 1.9, 0.0, 0.8, dark)
			p.call(3.8, 5.0, -5.0, 2.0, 0.0, 1.15, dark)
			p.call(3.74, 3.8, -5.0, 2.0, 0.95, 1.05, neon, false)
			person.call("work", 5.7, -1.5, -PI * 0.5, true)
			p.call(-w + 0.4, aisle - 3.0, -d + 4.0, -d + 4.3, 0.0, UP, inner)
			var staff := Life._at(c, f, aisle - 4.5, -d + 4.4)
			Life._text(s, "STAFF  ·  DRESSING ROOMS", Vector3(staff.x, 3.0, staff.y), Life._yaw(f), Color(1.0, 0.75, 0.2), 0.35)
			person.call("idle", aisle - 3.5, -d + 5.2, 0.0, false)
		"parlour":
			p.call(-3.0, 0.5, -0.4, 0.5, 0.0, 1.15, dark)
			person.call("work", -1.2, -1.2, 0.0, true)
			for z in [1.5, 3.3]:
				p.call(-w + 0.6, -w + 1.6, z, z + 1.4, 0.0, 0.6, inner)
			person.call("idle", -w + 2.2, 2.2, PI * 0.5, false)
			person.call("idle", aisle + 0.9, d + 1.2, 0.0, false)
			for x in [-w + 2.5, -1.0]:
				p.call(x, x + 1.6, -d + 0.4, -d + 0.46, 0.0, 2.8, s.m(Color(0.35, 0.03, 0.08), 0.1, 0.8), false)
				var door := Life._at(c, f, x + 0.8, -d + 0.55)
				Life._text(s, "PRIVATE", Vector3(door.x, 3.1, door.y), Life._yaw(f), Color(1.0, 0.75, 0.2), 0.3)
			for x in [-w + 1.5, -2.0, 1.5]:
				p.call(x - 0.3, x + 0.3, 0.8, 1.4, 3.3, 3.9, Life._glow(s, Color(1.0, 0.25, 0.2), 1.6), false)
		"karaoke":
			for x in [-w + 0.4, -w + 6.0]:
				p.call(x + 5.4, x + 5.6, -d + 0.4, 2.0, 0.0, 3.0, inner)
				p.call(x + 0.8, x + 4.6, -d + 0.45, -d + 0.52, 1.2, 2.8, Life._glow(s, Color(0.3, 0.6, 1.0), 0.8), false)
				p.call(x + 0.6, x + 4.8, -0.8, 0.0, 0.0, 0.6, inner)
				person.call("dance", x + 2.6, -d + 2.0, 0.0, true)
				person.call("idle", x + 1.8, -1.45, PI, rng.randf() < 0.5)
			p.call(aisle - 4.0, aisle - 2.0, d - 3.0, d - 2.2, 0.0, 1.15, dark)
			person.call("work", aisle - 3.0, d - 3.8, 0.0, false)
		"betting":
			for k in 4:
				var x := -w + 1.0 + k * 2.6
				p.call(x, x + 2.2, -d + 0.45, -d + 0.52, 1.7, 3.0, Life._glow(s, Life.NEONS[(k + 1) % Life.NEONS.size()], 0.7), false)
			p.call(-w + 0.4, aisle - 3.0, -1.5, -0.8, 0.0, 1.2, dark)
			person.call("work", -2.0, -2.4, 0.0, false)
			for x in [-w + 2.0, -w + 4.4, -0.5]:
				person.call("idle", x, 0.4 + rng.randf(), PI, rng.randf() < 0.3)
			p.call(-w + 1.0, -w + 5.0, d - 2.0, d - 1.2, 0.0, 0.55, inner)
		"clinic":
			for z in [-3.0, 0.5]:
				p.call(-w + 0.8, -w + 3.4, z, z + 1.0, 0.0, 0.8, s.m(Color(0.75, 0.8, 0.82), 0.1, 0.5))
				p.call(-w + 0.4, -w + 3.8, z + 1.6, z + 1.68, 0.0, 2.4, s.m(Color(0.2, 0.5, 0.55), 0.0, 0.9), false)
			p.call(-1.0, 1.5, d - 3.0, d - 2.2, 0.0, 1.15, steel)
			person.call("work", 0.2, d - 3.8, 0.0, true)
			person.call("work", -w + 4.2, -2.4, -PI * 0.5, false)
			person.call("idle", -w + 1.6, d - 1.8, PI * 0.5, false)
		"pawn", "adult":
			for x in [-w + 1.4, -w + 4.4]:
				p.call(x, x + 0.8, -d + 2.0, d - 3.0, 0.0, 1.8, dark)
				for k in 8:
					var z := -d + 2.3 + k * (d * 2.0 - 5.6) / 8.0
					p.call(x + 0.8, x + 0.86, z, z + 0.45, 1.0, 1.55, Life._glow(s, Life.NEONS[rng.randi() % Life.NEONS.size()], 0.45), false)
			p.call(0.0, aisle - 2.0, -d + 2.0, -d + 2.8, 0.0, 1.15, dark)
			if kind == "pawn":
				p.call(-w + 0.5, -w + 1.45, -1.95, 1.2, 0, 1.06, steel)
				for row in 4:
					var z := -1.76 + row * 0.62
					p.call(-w + 0.59, -w + 1.18, z, z + 0.44, 1.06, 1.59, dark)
					p.call(-w + 1.18, -w + 1.22, z + 0.04, z + 0.4, 1.15, 1.51, Life._glow(s, Color("65dca4"), 0.61 if row % 2 == 0 else 0.25), false)
				var sign_at := Life._at(c, f, -w + 0.46, -0.25)
				Life._text(s, "PHOSPHOR FIELD REPAIRS\nTUNERS  /  CRT  /  PATCH LEADS", Vector3(sign_at.x, 2.38, sign_at.y),
					Life._yaw(f) + PI * 0.5, Color("a3e8c3"), 0.19)
			person.call("work", 1.2, -d + 1.2, 0.0, kind == "adult")
			person.call("idle", -w + 3.3, 0.5, -PI * 0.5, false)
	_link(s, plan, index, Life._at(c, f, aisle, d + 2.0), Life._at(c, f, aisle, 0.0), Life._at(c, f, aisle, -d - 2.0))

# Bot routes through the aisle, joined to the street graph wherever nothing stands between.
static func _link(s, plan, index: int, front: Vector2, inside: Vector2, back: Vector2) -> void:
	var ids := ["v%d_f" % index, "v%d_i" % index, "v%d_b" % index]
	var at := [front, inside, back]
	for k in 3:
		s.node(ids[k], Vector3(at[k].x, 0.2, at[k].y))
	s.chain(ids)
	var solids := _solids(s)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-125, -105, 251, 211)
	grid.cell_size = Vector2(2, 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for body in solids:
		# Grown past one cell, so a thin wall cannot slip between two grid points.
		var rect: Rect2 = body.grow(0.45)
		for x in range(ceili(rect.position.x / 2.0), floori(rect.end.x / 2.0) + 1):
			for y in range(ceili(rect.position.y / 2.0), floori(rect.end.y / 2.0) + 1):
				if grid.is_in_boundsv(Vector2i(x, y)):
					grid.set_point_solid(Vector2i(x, y))
	for k in [0, 2]:
		_join(s, plan, grid, solids, ids[k], at[k])

# From a door to the nearest street node that can be walked to, as a few straight legs.
static func _join(s, plan, grid: AStarGrid2D, solids: Array[Rect2], id: String, door: Vector2) -> void:
	var street: Array = []
	for other in s.nav:
		var n: Vector3 = s.nav[other]
		if not str(other).begins_with("v") and absf(n.y - 0.2) < 0.5:
			street.append([Vector2(n.x, n.z).distance_to(door), other])
	street.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry in street.slice(0, 10):
		var n: Vector3 = s.nav[entry[1]]
		var goal := Vector2(n.x, n.z)
		var from := Vector2i((door / 2.0).round())
		var to := Vector2i((goal / 2.0).round())
		if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to) or grid.is_point_solid(from) or grid.is_point_solid(to):
			continue
		var cells := grid.get_id_path(from, to)
		if cells.is_empty():
			continue
		var points: Array[Vector2] = []
		for cell in cells:
			points.append(Vector2(cell) * 2.0)
		points[0] = door
		points[-1] = goal
		# Only the corners that matter.
		var last := 0
		var from_id := id
		var made := 0
		while last < points.size() - 1:
			var reach := points.size() - 1
			while reach > last + 1 and not _open(solids, points[last], points[reach]):
				reach -= 1
			plan.paths.append([points[last], points[reach]])
			var next := str(entry[1])
			if reach < points.size() - 1:
				next = "%s_%d" % [id, made]
				made += 1
				s.node(next, Vector3(points[reach].x, 0.2, points[reach].y))
			s.chain([from_id, next])
			from_id = next
			last = reach
		return
	push_warning("Vice District: no route to %s" % id)

# Everything solid at walking height, with a body's width round it.
static func _solids(s) -> Array[Rect2]:
	var out: Array[Rect2] = []
	# Open holes are as impassable as walls.
	for hole: Rect2 in Life.Sewer.HOLES + Life.Sewer.OPEN_DECK + Life.Metro.ENTRANCES:
		out.append(hole.grow(0.6))
	var stack: Array = [[s.root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		for child in item[0].get_children():
			var xf: Transform3D = item[1]
			if child is Node3D:
				xf = xf * child.transform
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				var box := xf * AABB(-size * 0.5, size)
				if box.end.y > 0.5 and box.position.y < 1.8:
					out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.45))
			stack.append([child, xf])
	return out

static func _open(solids: Array[Rect2], a: Vector2, b: Vector2) -> bool:
	for rect in solids:
		if Life.Plan._crosses(rect, a, b):
			return false
	return true

# The night market: a lantern gate, two rows of food stalls, cooks and people eating.
static func _market(s, crowd: Node3D, plan, rng: RandomNumberGenerator) -> void:
	var lot := _find(plan, Vector2(-100, 110), 40.0, 18.0)
	if lot.is_empty():
		push_warning("Vice District: no room for the market")
		return
	var c: Vector2 = lot.centre
	var f: Vector2 = lot.facing
	var wood: StandardMaterial3D = s.m(Color(0.22, 0.1, 0.08), 0.1, 0.8)
	var cloth: StandardMaterial3D = s.m(Color(0.5, 0.06, 0.07), 0.0, 0.9)
	var canopies: Array[StandardMaterial3D] = [cloth, s.m(Color("554635"), 0.0, 0.92), s.m(Color("394847"), 0.0, 0.9), s.m(Color("463b4b"), 0.0, 0.92), s.m(Color("705c43"), 0.0, 0.92), s.m(Color("49312d"), 0.0, 0.9)]
	var dark_wood: StandardMaterial3D = s.m(Color("302724"), 0.06, 0.9)
	var crockery: StandardMaterial3D = s.m(Color("c4b296"), 0.02, 0.6)
	var lantern := Life._glow(s, Color(1.0, 0.22, 0.09), 0.91)
	var warm := Life._glow(s, Color(1.0, 0.59, 0.25), 0.76)
	var names := ["GOLDEN CRANE IZAKAYA", "AUNTIE MEI DUMPLINGS", "TEA HOUSE", "404 LISTENING BAR", "JADE GROCERS", "ROAST DUCK"]
	for i in 6:
		var x := -12.0 + (i % 3) * 10.0
		var z := -6.0 if i < 3 else 6.0
		var turn := 1.0 if i < 3 else -1.0          # counters face the middle
		if i != 0:
			_market_frontage(s, c, f, x, z, turn, wood, cloth, warm)
		if i == 0:
			_izakaya(s, c, f, x, z, wood, cloth, lantern, warm)
		elif i == 3:
			_listening_bar(s, c, f, x, z, wood, cloth, warm)
		else:
			Life._part(s, c, f, x - 3.0, x + 3.0, z - 0.4, z + 0.4, 0.0, 1.15, wood)
		if i != 3:
			Life._part(s, c, f, x - 3.0, x + 3.0, z - turn * 2.6, z - turn * 2.3, 0.0, 3.0, wood)
		Life._part(s, c, f, x - 3.4, x + 3.4, z - 2.8, z + 2.8, 3.0, 3.15, canopies[i], false)
		# Different trades fill their counters and rear walls differently.
		if i != 0 and i != 3:
			for shelf in 3:
				Life._part(s, c, f, x - 2.7, x + 2.7, z - turn * 2.35, z - turn * 2.15, 1.05 + shelf * 0.58, 1.13 + shelf * 0.58, dark_wood, false)
				for item in 5:
					var px := x - 2.3 + item * 0.96
					Life._part(s, c, f, px, px + 0.38 + (i % 2) * 0.17, z - turn * 2.25, z - turn * 1.98, 1.13 + shelf * 0.58, 1.44 + shelf * 0.58, crockery if (item + shelf + i) % 3 == 0 else dark_wood, false)
			for stool in [-2.0, 0.0, 2.0]:
				Life._part(s, c, f, x + stool - 0.28, x + stool + 0.28, z + turn * 1.2, z + turn * 1.75, 0.42, 0.50, dark_wood, false)
				Life._part(s, c, f, x + stool - 0.07, x + stool + 0.07, z + turn * 1.4, z + turn * 1.55, 0.0, 0.42, dark_wood, false)
		for k in 4:
			if i != 0 and i != 3:
				Life._part(s, c, f, x - 2.6 + k * 1.5, x - 1.8 + k * 1.5, z - 0.25, z + 0.25, 1.15, 1.35, warm, false)
		var sign_at := Life._at(c, f, x, z + turn * 2.85)
		Life._text(s, names[i], Vector3(sign_at.x, 3.5, sign_at.y), Life._yaw(f) + (0.0 if turn > 0.0 else PI), Color(1.0, 0.75, 0.25), 0.55)
		# Ribbed paper lamps with black end caps and short hanging wires.
		for slot in [-2.75, -1.96, 2.75]:
			var hang := Life._at(c, f, x + slot, z + turn * 2.76)
			var hook := Vector3(hang.x, 2.51, hang.y)
			Builder.add_detail_cylinder(s.root, "Lantern", hook, 0.205, 0.205, 0.57, lantern if slot != -1.96 else warm)
			for rib in [-0.29, -0.14, 0.14, 0.29]:
				Builder.add_detail_cylinder(s.root, "Hoop", hook + Vector3.UP * rib, 0.209, 0.209, 0.042 if absf(rib) > 0.2 else 0.012, wood)
			Builder.add_detail_cylinder(s.root, "Cord", hook + Vector3.UP * 0.41, 0.018, 0.018, 0.26, wood)
		var cook := Life._at(c, f, x, z - turn * 1.4)
		crowd.add("work", Life._look(rng, rng.randf() < 0.5, false), Vector3(cook.x, 0, cook.y), Life._yaw(f) + (PI if turn > 0.0 else 0.0))
		for k in 2:
			if rng.randf() < 0.7:
				var eater := Life._at(c, f, x - 1.6 + k * 3.0, z + turn * 1.2)
				var look := Life._look(rng, rng.randf() < 0.5, false)
				if i == 0:
					var seat := Life._at(c, f, x - 1.55 + k * 1.35, z + 0.82)
					crowd.sit(look, Vector3(seat.x, 0.55, seat.y), Life._yaw(f), true)
				else:
					crowd.add("idle", look, Vector3(eater.x, 0, eater.y), Life._yaw(f) + (0.0 if turn > 0.0 else PI))
	_market_block(s, c, f)
	# A covered shopping arcade with a slatted ridge and illuminated shop banners.
	for i in 9:
		var x := -16.0+i*4
		var at := Life._at(c,f,x,0)
		var rib := Architecture.Site.Facade.new(s.root,Vector3(at.x,0,at.y),Life._yaw(f)+PI/2)
		for side: float in [-1,1]:
			# Both rib layers stopped short of the ridge line: 3.03*cos(0.36) is 2.836 and
			# 2.98*cos(0.36) is 2.789, both under the 2.84 centre offset, so the arch halves
			# met in an 8 mm miter gap and the warm strips below them left a full 8 cm of
			# open sky at every rib. Both halves now cross the line and the ridge is closed.
			rib.panel(side*2.94,6.23,0,6.06,0.29,0.23,dark_wood,-side*0.36)
			rib.panel(side*2.94,6.04,0,5.96,0.062,0.08,warm,-side*0.36)
			if i<8:
				rib.panel(side*3.52,6.17,2,4.53,0.12,3.99,canopies[(i/2)%6],-side*0.36)
				rib.panel(side*1.36,6.95,2,0.15,0.28,4,dark_wood)
			if i%2==0:
				var bx := side*2.44
				rib.panel(bx,4.47,0.2,0.92,2.66,0.14,cloth if side<0 else dark_wood)
				rib.panel(bx,5.84,0.2,1.17,0.1,0.17,wood)
				var word: String = ["SAKE","BEER","GRILL","SOBA","FOOD"][i/2]
				for front: float in [-1,1]:
					var banner := Architecture.Site.Facade.new(s.root,rib.frame*Vector3(bx,4.47,0.2+front*0.09),Life._yaw(f)+front*PI/2)
					banner.sign_text("\n".join(word.split("")),Vector3.ZERO,0.34,Color("ffd69b"))
			for n in 5:
				var a := Life._at(c,f,x+0.8*n,side*3.11)
				Builder.add_detail_cylinder(s.root,"Eave",Vector3(a.x,3.11,a.y),0.095,0.095,0.38,lantern if (i+n)%3 else warm)
		if i in [1,4,7]:
			Builder.add_arena_fill(s.root,Vector3(at.x,2.67,at.y),Color("ff753e"),7.4)
	for side: float in [-1,1]:
		for n in 4:
			var at := Life._at(c,f,-13.1+n*8.71,side*6.9)
			var upper_lot := Life._foot(at,f,8.65,3.8)
			var base := 13.6
			var h := 18.0+posmod(n*13+int(side)*7,23)
			Life._part(s,c,f,-17.42+n*8.71,-8.73+n*8.71,side*5.55,side*8.54,7.0,base,dark_wood)
			Architecture.mass(s,upper_lot,base,h,Architecture.Family.HOTEL if n%2 else Architecture.Family.APARTMENTS,n+77)
	# Lanterns strung across, and the gate at each end.
	for x in range(-14, 15, 4):
		for z in [-2.2, 0.0, 2.2]:
			var lamp := Life._at(c, f, x, z)
			Builder.add_detail_cylinder(s.root, "MarketPaperLantern", Vector3(lamp.x, 3.87, lamp.y), 0.16, 0.22, 0.42, lantern if z != 0.0 else warm)
		Life._part(s, c, f, x - 0.03, x + 0.03, -6.0, 6.0, 4.15, 4.2, wood, false)
	for x in [-16.0, 16.0]:
		for z in [-4.0, 3.6]:
			Life._part(s, c, f, x - 0.3, x + 0.3, z, z + 0.4, 0.0, 5.0, cloth)
		Life._part(s, c, f, x - 0.4, x + 0.4, -5.0, 5.0, 5.0, 5.7, cloth, false)
		var at := Life._at(c, f, x + signf(x) * 0.45, 0.0)
		Life._text(s, "LANTERN ROW NIGHT MARKET", Vector3(at.x, 5.35, at.y), Life._yaw(f) + signf(x) * PI * 0.5, Color(1.0, 0.8, 0.3), 0.5)
	var alley_light := OmniLight3D.new()
	alley_light.position = Vector3(c.x, 4.5, c.y)
	alley_light.light_color = Color("ffac70")
	alley_light.light_energy = 0.48
	alley_light.omni_range = 16.0
	s.root.add_child(alley_light)
	var rooms: Array = s.root.get_meta("indoors", [])
	rooms.append(Life._foot(c, f, 35.1, 14.8))
	s.root.set_meta("indoors", rooms)
	for i in 6:
		var x := -12.0 + (i % 3) * 10.0
		var z := -6.0 if i < 3 else 6.0
		var stall := Life._at(c, f, x, z)
		plan.blocked.append(Life._foot(stall, f, 6.6, 5.6))
	var outside := Life._at(c, f, -7.2, -5.7)
	var inside := Life._at(c, f, -7.2, -4.2)
	var yaw := Life._yaw(f)
	s.root.set_meta("vice_market_regulars", [[Vector3(outside.x, 0, outside.y), yaw + PI, "smoke"],
		[Vector3(inside.x, 0, inside.y), yaw, "idle"]])
	# Reserve only the building strips. Both ends of the lane and the bar's
	# service passage stay open; the main grid can still reach the market.
	for z in [-8.85, 7.9]:
		var back := Life._at(c, f, 0.0, z + 0.47)
		plan.blocked.append(Life._foot(back, f, 35.5, 1.1))
	var side_door := Life._at(c, f, 3.3, -10.45)
	plan.blocked.append(Life._foot(side_door, f, 1.9, 3.6))
	# A walkway down the middle for bots.
	_link(s, plan, 20, Life._at(c, f, -20.0, 0.0), Life._at(c, f, 0.0, 0.0), Life._at(c, f, 20.0, 0.0))
	_link(s, plan, 21, Life._at(c, f, 3.3, -11.35), Life._at(c, f, 3.3, -1.1), Life._at(c, f, 3.3, 0.0))
	s.chain(["v21_b", "v20_i"])

# A low street wall with flats above the cooks, and service courts behind.
# Everything is inside the settled market lot. The 404 rear door opens
# through the original frontage line at local x = -10.07.
static func _market_block(s, c: Vector2, f: Vector2) -> void:
	var brick: StandardMaterial3D = s.m(Color("2d2021"), 0.08, 0.92)
	var tile: StandardMaterial3D = s.m(Color("352b26"), 0.11, 0.78)
	var sheet: StandardMaterial3D = s.m(Color("24212a"), 0.31, 0.75)
	var dark: StandardMaterial3D = s.m(Color("1d1c24"), 0.11, 0.89)
	var warm := Life._glow(s, Color("eaa66b"), 0.48)
	var red := Life._glow(s, Color("e25338"), 0.68)
	var p := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, solid := false) -> void:
		Life._part(s, c, f, x0, x1, z0, z1, y0, y1, mat, solid)
	for side: float in [-1.0, 1.0]:
		var z := 8.35 * side
		var facade_z := 5.30 * side
		var bays := [[-17.65, -11.31, 8.4], [-11.31, -8.77, 8.4], [-8.77, 2.3, 12.2], [2.3, 4.35, 9.7], [4.35, 10.4, 9.7], [10.4, 17.65, 7.1]]
		for bay in bays:
			var lo: float = bay[0]
			var hi: float = bay[1]
			var h: float = bay[2] + (1.3 if side < 0.0 and lo > -9 else 0.0)
			var passage := is_equal_approx(lo, -11.31) if side > 0.0 else is_equal_approx(lo, 2.3)
			p.call(lo, hi, z - 0.45, z + 0.45, 3.1 if passage else 0.0, h, brick if lo < 3.0 else tile, true)
			p.call(lo, hi, facade_z, z - side * 0.3, 5.07, h, brick if lo < 3.0 else tile, true)
			p.call(lo, hi, facade_z - side * 0.14, z + side * 0.58, h - 0.16, h + 0.13, sheet)
			p.call(lo + 0.52, minf(lo + 2.1, hi - 0.15), 6.05 * side, 7.62 * side, h + 0.13, h + 0.64, dark)
			p.call(lo + 0.65, minf(lo + 1.9, hi - 0.16), 6.16 * side, 7.51 * side, h + 0.64, h + 0.77, tile)
			var width := hi - lo
			var count := maxi(1, floori(width / 2.2))
			for col in count:
				var x := lerpf(lo, hi, (col + 0.5) / count)
				for row in range(6, int(h - 1.2), 3):
					var lit := (col + row + int(lo) + int(side)) % 4 == 0
					for face in [facade_z - side * 0.05, z + side * 0.47]:
						p.call(x - 0.72, x + 0.72, face - 0.035, face + 0.035, row + 0.08, row + 1.38, dark)
						p.call(x - 0.55, x + 0.51, face - 0.059, face + 0.059, row + 0.22, row + 1.23, warm if lit else sheet)
					p.call(x - 0.71, x + 0.71, facade_z - 0.22, facade_z + 0.22, row - 0.03, row + 0.08, tile)
					if (col + row) % 3 == 0:
						p.call(x + 0.64, x + 1.16, facade_z - 0.26, facade_z + 0.26, row + 0.28, row + 0.76, sheet)
			p.call(hi - 0.21, hi - 0.08, facade_z - 0.12, facade_z + 0.12, 5.08, h, sheet)
		# Offset second-floor eaves cast a readable ceiling over each edge
		# of the lane while the middle remains open to the skyline.
		for x in [-15.9, -9.4, -3.3, 3.8, 10.3, 15.8]:
			var edge := 1.9 * side if int(x) % 2 == 0 else 2.65 * side
			p.call(x - 2.85, x + 2.85, edge, 8.1 * side, 4.82, 5.03, sheet)
			p.call(x - 2.84, x + 2.84, edge - 0.06, edge + 0.06, 4.68, 4.98, brick)
			p.call(x - 1.86, x + 1.86, edge - 0.065, edge + 0.065, 4.72, 4.8, red if x < -5.0 else warm)
	# Bands across the lane mark each threshold. Brick paving and a narrow
	# drain give the passage a continuous surface at street level.
	for x in range(-17, 18, 3):
		p.call(x - 0.08, x + 2.86, -3.2, 3.2, 0.004, 0.024, brick if x % 2 else tile)
		p.call(x, x + 2.78, -0.24, 0.24, 0.027, 0.044, sheet)
		for slat in 4:
			p.call(x + 0.18 + slat * 0.64, x + 0.26 + slat * 0.64, -0.195, 0.195, 0.045, 0.054, dark)
	for x in [-16.9, 16.9]:
		p.call(x - 0.48, x + 0.48, -3.45, -2.88, 0, 4.78, brick, true)
		p.call(x - 0.48, x + 0.48, 2.88, 3.45, 0, 4.78, brick, true)
		p.call(x - 0.49, x + 0.49, -3.45, 3.45, 4.51, 4.8, sheet)
		p.call(x - 0.50, x + 0.50, -2.8, 2.8, 4.65, 4.74, red)
	for x in [-16.1, -6.9, 2.05, 11.8]:
		for n in 3:
			var rear := -7.43 if int(x) % 2 else 7.43
			p.call(x + 0.22 * n, x + 0.62 + 0.22 * n, rear - 0.31, rear + 0.24, 0.04, 0.27 + 0.27 * n, tile if n == 1 else sheet)
	p.call(2.32, 4.33, -8.94, -8.79, 3.17, 3.65, sheet)
	p.call(2.34, 4.31, -8.95, -8.92, 3.17, 3.28, red)
	var side_door := Life._at(c, f, 3.3, -11.35)
	var side_inside := Life._at(c, f, 3.3, -1.1)
	var side_sign := Life._at(c, f, 3.3, -8.99)
	Life._text(s, "LANTERN ROW", Vector3(side_sign.x, 3.46, side_sign.y), Life._yaw(f) + PI, Color("f3be81"), 0.22)
	s.root.set_meta("vice_market_side_walk", [Vector3(side_door.x, 0, side_door.y), Vector3(side_inside.x, 0, side_inside.y)])
	s.root.set_meta("vice_lantern_side", [Vector3(side_door.x, 0.24, side_door.y), Vector3(side_inside.x, 2.15, side_inside.y)])
	var entry := Life._at(c, f, -20.0, 0.0)
	var inside := Life._at(c, f, -12.0, 0.0)
	var exit := Life._at(c, f, 20.0, 0.0)
	s.root.set_meta("vice_market_walk", [Vector3(entry.x, 0, entry.y), Vector3(inside.x, 0, inside.y), Vector3(exit.x, 0, exit.y)])
	s.root.set_meta("vice_lantern_threshold", [Vector3(entry.x, 0.2, entry.y), Vector3(inside.x, 2.9, inside.y)])
	s.root.set_meta("vice_lantern_lane", [Vector3(inside.x, 0.23, inside.y), Vector3(exit.x, 2.1, exit.y)])
	var overlook := Life._at(c, f, -22.0, 0.0)
	s.root.set_meta("vice_lantern_aerial", [Vector3(overlook.x, 18.0, overlook.y), Vector3(c.x, 3.0, c.y)])

# A through-room behind the market's south counter. The registered route
# follows its open side, past the bar and out the service door.
static func _listening_bar(s, c: Vector2, f: Vector2, x: float, z: float, wood: StandardMaterial3D,
		cloth: StandardMaterial3D, warm: StandardMaterial3D) -> void:
	var p := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, solid := false) -> void:
		Life._part(s, c, f, x + x0, x + x1, z + z0, z + z1, y0, y1, mat, solid)
	var charcoal: StandardMaterial3D = s.m(Color("2e232b"), 0.14, 0.72)
	var amber := Life._glow(s, Color("df9051"), 0.45)
	for side: float in [-1.0, 1.0]:
		p.call(side * 3.0, side * 3.17, -2.52, 2.54, 0, 3.0, wood, true)
		p.call(-3.0, 0.85, side * 2.49, side * 2.7, 0, 3.0, wood, true)
		p.call(0.85, 3.0, side * 2.49, side * 2.7, 2.45, 3.0, wood, true)
	p.call(-3.0, 0.65, -0.31, 0.32, 0, 1.1, charcoal, true)
	p.call(-3.0, 0.78, -0.36, 0.45, 1.10, 1.17, cloth)
	p.call(-2.97, 0.73, 2.22, 2.48, 1.14, 1.30, charcoal)
	p.call(-2.77, -2.08, 2.18, 2.4, 1.3, 2.12, charcoal)
	p.call(-2.65, -2.19, 2.15, 2.18, 1.42, 1.82, amber)
	p.call(-1.55, -0.14, 2.24, 2.47, 1.3, 1.54, cloth)
	for i in 4:
		var bin := -2.8 + i * 0.84
		p.call(bin, bin + 0.58, -2.43, -2.19, 1.05, 1.70, charcoal)
		p.call(bin + 0.035, bin + 0.54, -2.15, -2.11, 1.17, 1.57, cloth)
		p.call(bin + 0.42, bin + 0.48, 0.03, 0.14, 1.17, 1.30, amber)
	p.call(-2.4, 0.38, -0.14, 0.09, 2.8, 2.87, warm)
	p.call(-2.9, -0.9, -2.0, -1.68, 0, 0.58, charcoal)
	var sign_at := Life._at(c, f, x - 1.23, z + 2.11)
	Life._text(s, "LIVE SETS / NO RECORDING", Vector3(sign_at.x, 2.3, sign_at.y), Life._yaw(f) + PI, Color("ffb96b"), 0.165)
	var route: Array[Vector3] = []
	for pz in [-3.55, 0.0, 3.45]:
		var at := Life._at(c, f, x + 1.93, z + pz)
		route.append(Vector3(at.x, 0, at.y))
	s.root.set_meta("vice_listening_route", route)
	s.root.set_meta("vice_listening_bar", [route[0] + Vector3.UP * 0.17, Vector3(sign_at.x, 1.8, sign_at.y)])
	var rooms: Array = s.root.get_meta("indoors", [])
	rooms.append(Life._foot(Life._at(c, f, x, z), f, 6.0, 5.0))
	s.root.set_meta("indoors", rooms)

# Low roofs and layered fabric mark the change from the open road to the
# market aisle. Keep the central four metres clear and the cooks' stations open.
static func _market_frontage(s, c: Vector2, f: Vector2, x: float, z: float, turn: float,
		wood: StandardMaterial3D, cloth: StandardMaterial3D, warm: StandardMaterial3D) -> void:
	var front := Life._at(c, f, x, z + turn * 2.6)
	var facade := Architecture.Site.Facade.new(s.root, Vector3(front.x, 0, front.y), Life._yaw(f) + (0.0 if turn > 0.0 else PI))
	var canvas: StandardMaterial3D = s.m(Color("594232"), 0.02, 0.91)
	var soot: StandardMaterial3D = s.m(Color("2a2126"), 0.24, 0.74)
	facade.panel(0, 2.85, 0.55, 6.45, 0.15, 1.24, canvas)
	facade.panel(0, 2.68, 1.13, 6.4, 0.27, 0.12, cloth)
	for lx in [-2.88, 2.88]:
		facade.panel(lx, 1.43, 0.33, 0.12, 2.87, 0.13, wood)
		facade.panel(lx * 0.82, 2.48, 0.87, 0.24, 0.39, 0.26, warm)
	for j in 4:
		facade.panel(-1.4 + j * 0.91, 2.60, 1.2, 0.038, 0.22, 0.028, canvas)
		facade.panel(2.57, 0.10 + j * 0.03, 0.1 + j * 0.13, 0.65, 0.09, 0.26, soot, j * 0.06)
	# Each stall gets its own little handwritten special.
	var special := ["STEW / 450", "TEA / 180", "GRILL / 300", "PICKLES / 160", "DUCK / 500"]
	facade.panel(-2.42, 1.53, 0.31, 0.64, 0.83, 0.12, soot, -0.09)
	facade.sign_text(special[posmod(roundi(x) + (0 if turn > 0 else 2), special.size())],
		Vector3(-2.42, 1.55, 0.385), 0.105, Color("edcf97"))

static func _izakaya(s, c: Vector2, f: Vector2, x: float, z: float, wood: StandardMaterial3D,
		cloth: StandardMaterial3D, lantern: StandardMaterial3D, warm: StandardMaterial3D) -> void:
	var p := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, solid := false) -> void:
		# The newer rear wall reaches z = -1.9. Bring the shelf and menu forward.
		if z1 <= -1.65:
			z0 += 0.46
			z1 += 0.46
		Life._part(s, c, f, x + x0, x + x1, z + z0, z + z1, y0, y1, mat, solid)
	var black: StandardMaterial3D = s.m(Color("272023"), 0.3, 0.7)
	var cream: StandardMaterial3D = s.m(Color("54412f"), 0.08, 0.78)
	var green: StandardMaterial3D = s.m(Color("485539"), 0.0, 0.5, 0.62)
	p.call(-3.25, -3.03, -2.4, 2.7, 0.0, 3.0, wood, true)
	p.call(3.04, 3.25, -2.4, 2.7, 0.0, 3.0, wood, true)
	for i in 12:
		var slat := -2.19 + i * 0.396
		p.call(-3.03, -2.96, slat, slat + 0.08, 0, 3.0, black)
	for j in 3:
		var poster := Life._at(c, f, x - 2.91, z - 1.14 + j * 1.19)
		var board := Architecture.Site.Facade.new(s.root, Vector3(poster.x, 1.78, poster.y), Life._yaw(f) + PI * 0.5)
		board.panel(0, 0, 0, 0.94, 1.39, 0.08, cloth if j == 1 else black)
		board.sign_text(["DRAFT\n290", "BIRD\nGRILL", "LAST\nCALL\n03:00"][j], Vector3(0, 0, 0.06), 0.22, Color("ffc67e"))
	p.call(-3.0, 0.65, -0.36, 0.30, 0.0, 1.02, wood, true)
	p.call(-3.0, 0.72, -0.45, 0.37, 1.02, 1.12, cream)
	p.call(-3.0, 0.7, 2.49, 2.72, 0.0, 0.83, wood, true)
	p.call(-3.0, 0.7, 2.49, 2.65, 0.83, 2.61, cream)
	for i in 6:
		var a := -2.96 + i * 0.96
		p.call(a, a + 0.88, 2.59, 2.73, 2.37 + 0.07 * (i % 2), 2.96, cloth)
		p.call(a, a + 0.07, 2.73, 2.8, 2.45, 2.92, cream)
		p.call(a, a + 0.12, -2.26, -2.11, 1.4, 1.68 + 0.11 * (i % 3), green if i % 2 == 0 else black)
	for i in 3:
		var a := -1.55 + i * 1.35
		p.call(a - 0.18, a + 0.18, 0.66, 0.98, 0, 0.5, black)
		p.call(a - 0.24, a + 0.24, 0.58, 1.06, 0.50, 0.55, cloth)
		p.call(a - 0.15, a + 0.15, 0.01, 0.28, 1.12, 1.16, cream)
		p.call(a + 0.2, a + 0.28, 0.08, 0.17, 1.12, 1.23, green)
		p.call(a - 0.54, a - 0.36, 2.68, 2.86, 2.05, 2.38, lantern)
	p.call(-2.9, 0.7, -2.32, -1.93, 1.31, 1.4, wood)
	p.call(-2.9, -1.85, -2.3, -1.73, 1.4, 2.16, black)
	p.call(-2.8, -1.95, -1.73, -1.68, 1.55, 2.07, green)
	p.call(-0.9, 0.9, -2.24, -2.08, 2.12, 2.88, black)
	p.call(-1.94, 0.7, -0.35, -0.17, 2.89, 2.96, warm)
	for j in 9:
		var offset := -2.94 + j * 0.38
		p.call(offset, offset + 0.34, -2.28, -2.22, 0.08, 1.3, wood if j % 3 else black)
		p.call(offset, offset + 0.34, -0.41, -0.36, 0.05, 1.01, black if j % 3 else cream)
	for j in 5:
		var left := -2.78 + j * 0.51
		p.call(left, left + 0.43, -0.08, -0.03, 2.4, 2.9, cream)
		var tab := Life._at(c, f, x + left + 0.215, z - 0.01)
		Life._text(s, ["BEER", "GIN", "SAKE", "EEL", "RICE"][j] + "\n" + str(220 + j * 40), Vector3(tab.x, 2.64, tab.y), Life._yaw(f), Color("ffd482"), 0.12)
	for j in 7:
		var a := -1.7 + j * 0.24
		p.call(a, a + 0.14, -2.08, -1.94, 1.4, 1.72, green if j % 2 else cream)
		p.call(a + 0.04, a + 0.10, -2.04, -1.98, 1.72, 1.84, black)
	var menu := Life._at(c, f, x, z - 1.61)
	Life._text(s, "GRILL\nLIVER  280   LEEK  160\nHIGHBALL  390", Vector3(menu.x, 2.52, menu.y), Life._yaw(f), Color("ffe0a0"), 0.16)
	var inside := Life._at(c, f, x + 1.8, z + 1.38)
	var look := Life._at(c, f, x - 1.6, z - 1.0)
	var door := Life._at(c, f, x + 1.85, z + 4.85)
	s.root.set_meta("vice_izakaya_route", [Vector3(door.x, 0, door.y), Vector3(inside.x, 0, inside.y)])
	s.root.set_meta("vice_izakaya_in", [Vector3(inside.x, 0.19, inside.y), Vector3(look.x, 1.35, look.y)])
	s.root.set_meta("vice_izakaya_out", [Vector3(door.x, 0.32, door.y), Vector3(inside.x, 2.15, inside.y)])
	var rooms: Array = s.root.get_meta("indoors", [])
	rooms.append(Life._foot(Life._at(c, f, x, z), f, 6.2, 5.0))
	s.root.set_meta("indoors", rooms)

# People waiting on the metro platforms, who board when the train stops.
static func commuters(crowd: Node3D, rng: RandomNumberGenerator) -> void:
	for station in 2:
		var x: float = [-100.0, 100.0][station]
		for k in 7:
			var from := Vector3(x - 8.0 + k * 2.6 + rng.randf(), -16.0, rng.randf_range(-9.0, -7.2))
			var look := Life._look(rng, rng.randf() < 0.5, false)
			# Keep the original random draw and ID order. Each station has its
			# own side of the aisle even when both groups ride together.
			var slot: float = [-7.55,-5.95,-4.35,-2.75,3.35,5.15,6.95][k] + rng.randf_range(-0.07,0.07)
			crowd.add("commute", look, from, 0.0, {
				"b": Vector3(x + slot, -16.0, -14.54 if station == 0 else -12.51), "offset": float(station)})
