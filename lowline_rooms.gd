extends RefCounted
# What is inside Lowline's rooms. A cell is [x0, x1, z0, z1] at floor height y; its back wall is z0, and
# any door is in a side wall half way down, so furniture keeps to the back, the front and the middle.
const Builder := preload("res://arena_builder.gd")
const Works := preload("res://lowline_works.gd")
const Life := preload("res://vice_life.gd")

const NAMES := {"shop": "CORNER STORE", "repair": "MENDING SHOP", "laundry": "WASH HOUSE", "kitchen": "SHARED KITCHEN", "flats": "ROOMS TO LET", "hall": "RESIDENTS' HALL"}
const GOODS := ["soda-can", "soda-bottle", "bottle-ketchup", "loaf", "bowl-broth", "pumpkin"]

static func furnish(site, kit, rng: RandomNumberGenerator, x0: float, x1: float, z0: float, z1: float, y: float, kind: String) -> void:
	var crowd = site.root.get_node("LowlineCivilians")
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var w := x1 - x0
	var d := z1 - z0
	var wood := Works._m(Color("654631"))
	var dark := Works._m(Color("1b1e20"), 0.3, 0.6)
	var floors := [Color("6b5844"), Color("56605f"), Color("74706a"), Color("704a3c")]
	Works._say(site, NAMES[kind], Vector3(cx, y + 3.5, z0 + 0.04), 0.0, 0.34, Color("e6dcc6"))
	Works._trim(site, x0, x1, y, y + 0.015, z0, z1, Works._m(floors[rng.randi() % floors.size()]))
	Works._trim(site, x0, x1, y, y + 1.1, z0, z0 + 0.03, Works._m(Color("46655c")))
	Works._trim(site, cx - 0.8, cx + 0.8, y + 4.12, y + 4.2, cz - 0.12, cz + 0.12, Works._m(Color(1.0, 0.78, 0.5), 0.0, 0.4, 2.0))
	Builder.add_arena_fill(site.root, Vector3(cx, y + 3.4, cz), Color(1.0, 0.72, 0.44), 5.5)
	_walls(site, kit, rng, x0, x1, z0, z1, y)
	match kind:
		"shop":
			# Shelving in aisles running front to back, chillers on the back wall, a counter in front.
			var sx := x0 + 1.6
			while sx < x1 - 1.4 and d > 6.0:
				var z := z0 + 2.4
				while z < z1 - 2.6:
					kit.prop("bookcaseOpen", Vector3(sx, y, z), PI * 0.5)
					for level in 3:
						if rng.randf() < 0.8:
							kit.food(GOODS[rng.randi() % GOODS.size()], Vector3(sx, y + 0.45 + level * 0.45, z + rng.randf_range(-0.2, 0.2)), 0.0, 0.5)
					z += 0.92
				kit.solid(Vector3(sx, y + 0.95, (z0 + 2.4 + z) * 0.5 - 0.46), Vector3(0.6, 1.9, z - z0 - 2.4))
				sx += 2.6
			var fx := x0 + 0.6
			while fx < x1 - 0.6:
				kit.prop("kitchenFridge", Vector3(fx, y, z0 + 0.4))
				fx += 1.0
			kit.solid(Vector3(cx, y + 1.0, z0 + 0.4), Vector3(w - 0.2, 2.0, 0.7))
			for k in 3:
				kit.prop("kitchenBar", Vector3(cx - 0.95 + k * 0.95, y, z1 - 1.5), PI)
				kit.food(GOODS[(k * 2) % GOODS.size()], Vector3(cx - 0.95 + k * 0.95, y + 0.93, z1 - 1.5))
			kit.solid(Vector3(cx, y + 0.46, z1 - 1.5), Vector3(2.9, 0.92, 0.5))
			crowd.add("work", Life._look(rng, rng.randf() < 0.5, false), Vector3(cx + 0.4, y, z1 - 0.7), PI)
		"kitchen":
			var line := ["kitchenStove", "kitchenCabinet", "kitchenSink", "kitchenCabinet", "kitchenFridge"]
			var x := x0 + 0.6
			var k := 0
			while x < x1 - 0.6:
				var item: String = line[k % line.size()]
				kit.prop(item, Vector3(x, y, z0 + 0.55))
				if item == "kitchenStove":
					kit.food("pot-stew", Vector3(x, y + 1.0, z0 + 0.55), rng.randf() * TAU, 0.7)
				elif item == "kitchenCabinet":
					kit.food(["steamer", "cutting-board", "plate-dinner"][k % 3], Vector3(x, y + 1.0, z0 + 0.6), 0.0, 0.6)
				if item != "kitchenFridge":
					kit.prop("kitchenCabinetUpper", Vector3(x, y + 2.0, z0 + 0.28))
				x += 0.96
				k += 1
			kit.solid(Vector3(cx, y + 0.5, z0 + 0.55), Vector3(w - 0.2, 1.0, 0.95))
			var tz := z0 + 3.4
			var t := 0
			while tz < z1 - 1.4 and t < 3:
				kit.prop("table", Vector3(cx, y, tz), 0.0, 1.2)
				kit.solid(Vector3(cx, y + 0.4, tz), Vector3(2.2, 0.8, 1.1))
				for s in [-1.0, 1.0]:
					for seat in 3:
						kit.prop("chair", Vector3(cx - 0.75 + seat * 0.75, y, tz + s * 0.85), 0.0 if s < 0.0 else PI)
					kit.food("bowl-soup", Vector3(cx + s * 0.6, y + 0.86, tz + s * 0.2), 0.0, 0.4)
				if t < 2:
					crowd.sit(Life._look(rng, rng.randf() < 0.5, false), Vector3(cx - 0.75 + t * 0.75, y + 0.53, tz + 0.85), PI, false, 0.51)
				tz += 2.8
				t += 1
			crowd.add("work", Life._look(rng, true, false), Vector3(x0 + 1.4, y, z0 + 1.6), PI)
		"laundry":
			var x := x0 + 0.6
			var k := 0
			while x < x1 - 0.6:
				kit.prop("washerDryerStacked" if k % 3 == 2 else "washer", Vector3(x, y, z0 + 0.55))
				x += 0.92
				k += 1
			kit.solid(Vector3(cx, y + 0.5, z0 + 0.55), Vector3(w - 0.2, 1.0, 0.9))
			kit.prop("table", Vector3(cx, y, cz + 0.4))
			kit.solid(Vector3(cx, y + 0.36, cz + 0.4), Vector3(1.85, 0.72, 0.98))
			for b in 3:
				kit.prop("bench", Vector3(cx - 1.0 + b * 1.0, y, z1 - 0.5), PI)
			for row in 2:
				var lz: float = z0 + 2.2 + row * 1.3
				Works._trim(site, x0, x1, y + 2.75, y + 2.78, lz, lz + 0.03, dark)
				var cl := x0 + 0.6
				while cl < x1 - 0.8:
					if rng.randf() < 0.7:
						Works._trim(site, cl, cl + 0.6, y + 2.75 - rng.randf_range(0.5, 0.95), y + 2.75, lz, lz + 0.025, Works._m(Works.CLOTH[rng.randi() % Works.CLOTH.size()]))
					cl += 0.75
			crowd.add("work", Life._look(rng, true, false), Vector3(x0 + 2.0, y, z0 + 1.7), PI)
		"flats":
			# Curtained bed spaces along the back and, where there is room, along the front.
			var rug := x0 + 2.0
			while rug < x1 - 2.0:
				kit.prop("rugRectangle", Vector3(rug, y + 0.02, z1 - 1.6), 0.0, 0.6)
				rug += 3.4
			for row in (2 if d >= 7.5 else 1):
				var back := z0 if row == 0 else z1
				var into := 1.0 if row == 0 else -1.0
				var yaw := 0.0 if row == 0 else PI
				var x := x0 + 0.1
				var k := row
				while x + 3.3 <= x1:
					Works._box(site, x, x + 0.12, y, y + 2.5, minf(back, back + into * 2.9), maxf(back, back + into * 2.9), wood)
					kit.prop("bedSingle", Vector3(x + 0.85, y, back + into * 1.35), yaw)
					kit.solid(Vector3(x + 0.85, y + 0.3, back + into * 1.35), Vector3(1.25, 0.6, 2.4))
					kit.prop("sideTable", Vector3(x + 2.2, y, back + into * 0.35), yaw, 0.8)
					kit.prop(["televisionVintage", "radio", "books"][k % 3], Vector3(x + 2.2, y + 0.68, back + into * 0.35), yaw, 0.9)
					kit.prop(["pottedPlant", "coatRackStanding", "cardboardBoxClosed", "bookcaseOpen"][k % 4], Vector3(x + 2.95, y, back + into * 0.45), yaw)
					kit.prop("chair", Vector3(x + 2.2, y, back + into * 1.3), yaw + PI)
					var curtain := Works._m(Works.CLOTH[k % Works.CLOTH.size()])
					Works._trim(site, x + 0.12, x + 0.9 + (k % 3) * 0.5, y + 0.15, y + 2.45, minf(back + into * 2.9, back + into * 2.94), maxf(back + into * 2.9, back + into * 2.94), curtain)
					if k % 3 == 1:
						crowd.add("idle", Life._look(rng, k % 2 == 0, false), Vector3(x + 2.6, y, back + into * minf(3.4, d * 0.5)), yaw)
					x += 3.4
					k += 1
		"repair":
			var x := x0 + 1.2
			var k := 0
			while x < x1 - 1.0:
				kit.prop("desk", Vector3(x, y, z0 + 0.6))
				kit.solid(Vector3(x, y + 0.42, z0 + 0.6), Vector3(1.6, 0.84, 0.86))
				kit.prop(["radio", "televisionVintage", "speaker"][k % 3], Vector3(x - 0.2, y + 0.85, z0 + 0.55))
				Works._trim(site, x - 0.8, x + 0.8, y + 1.5, y + 2.7, z0 + 0.03, z0 + 0.08, dark)
				for t in 6:
					Works._trim(site, x - 0.65 + t * 0.26, x - 0.57 + t * 0.26, y + 1.7 + (t % 3) * 0.15, y + 2.4 + (t % 2) * 0.2, z0 + 0.08, z0 + 0.13, Works._m(Color("7d868a"), 0.55, 0.45))
				x += 1.9
				k += 1
			for b in 9:
				var at := Vector3(x1 - 0.7 - (b % 3) * 0.6, y + (b / 3) * 0.46, z1 - 0.8 - (b % 2) * 0.3)
				kit.prop("cardboardBoxClosed" if b % 4 else "cardboardBoxOpen", at, rng.randf_range(-0.3, 0.3), 0.75)
			kit.solid(Vector3(x1 - 1.3, y + 0.6, z1 - 0.95), Vector3(1.9, 1.2, 1.0))
			kit.prop("televisionVintage", Vector3(x0 + 0.8, y, z1 - 0.6), PI)
			kit.prop("stoolBar", Vector3(cx, y, z0 + 1.6))
			crowd.add("work", Life._look(rng, false, false), Vector3(cx + 0.8, y, z0 + 1.6), PI)
		"hall":
			kit.prop("cabinetTelevision", Vector3(cx, y, z0 + 0.35))
			kit.prop("televisionVintage", Vector3(cx, y + 0.68, z0 + 0.35), 0.0, 1.5)
			kit.solid(Vector3(cx, y + 0.36, z0 + 0.35), Vector3(1.8, 0.72, 0.6))
			for row in 3:
				for seat in 6:
					var at := Vector3(cx + (seat - 2.5) * 0.85, y, z0 + 2.4 + row * 1.2)
					if at.x > x0 + 0.5 and at.x < x1 - 0.5 and at.z < z1 - 1.8 and rng.randf() > 0.15:
						kit.prop("chairCushion", at, PI)
			if d > 6.5:
				kit.prop("loungeSofa", Vector3(cx - 1.4, y, z1 - 0.55), PI)
				kit.prop("tableCoffee", Vector3(cx - 1.4, y, z1 - 1.7))
				kit.prop("bookcaseClosedWide", Vector3(cx + 1.6, y, z1 - 0.3), PI)
				kit.solid(Vector3(cx - 1.4, y + 0.45, z1 - 0.55), Vector3(2.15, 0.9, 0.9))
				kit.solid(Vector3(cx + 1.6, y + 0.87, z1 - 0.3), Vector3(1.76, 1.74, 0.55))
			for k in 12:
				var pz: float = z0 + 1.2 + (k % 6) * 0.7
				Works._trim(site, x0 + 0.02, x0 + 0.05, y + 1.3 + (k / 6) * 0.75, y + 1.85 + (k / 6) * 0.75, pz, pz + 0.48, Works._m(Color("b9b8ae")) if k % 3 else Works._m(Works.CLOTH[k % 4]))
			crowd.add("idle", Life._look(rng, true, false), Vector3(x0 + 0.9, y, z0 + 3.0), PI * 0.5)

# What accumulates on every wall: a service pipe and conduit under the ceiling, pinned papers, a shelf of
# odds and ends, a meter.
static func _walls(site, kit, rng: RandomNumberGenerator, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var rust := Works._m(Color("6e4a34"), 0.35, 0.75)
	var wood := Works._m(Color("654631"))
	Works._trim(site, x0, x1, y + 3.82, y + 3.96, z0 + 0.06, z0 + 0.2, rust)
	Works._trim(site, x0, x1, y + 3.7, y + 3.76, z1 - 0.1, z1 - 0.04, iron)
	for face: Array in [[z0, 1.0], [z1, -1.0]]:
		var z: float = face[0]
		var s: float = face[1]
		var x := x0 + 1.0
		while x < x1 - 1.0:
			var roll := rng.randf()
			if roll < 0.35:
				for k in 3:
					var py := y + rng.randf_range(2.25, 2.8)
					Works._trim(site, x + k * 0.34, x + k * 0.34 + 0.28, py, py + 0.38, minf(z, z + s * 0.035), maxf(z, z + s * 0.035), Works._m(Color("b9b8ae") if rng.randf() < 0.5 else Works.CLOTH[rng.randi() % Works.CLOTH.size()]))
			elif roll < 0.6:
				Works._trim(site, x, x + 1.1, y + 2.45, y + 2.5, minf(z, z + s * 0.28), maxf(z, z + s * 0.28), wood)
				for k in 3:
					kit.prop(["books", "cardboardBoxClosed", "radio", "plantSmall1"][rng.randi() % 4], Vector3(x + 0.2 + k * 0.35, y + 2.5, z + s * 0.14), 0.0 if s > 0.0 else PI, 0.55)
			elif roll < 0.72:
				Works._trim(site, x, x + 0.45, y + 2.3, y + 2.95, minf(z, z + s * 0.12), maxf(z, z + s * 0.12), iron)
				Works._trim(site, x + 0.2, x + 0.25, y + 2.95, y + 3.82, minf(z, z + s * 0.07), maxf(z, z + s * 0.07), iron)
			x += 1.9
