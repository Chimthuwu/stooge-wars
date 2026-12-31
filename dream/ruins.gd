extends Node3D
# Places to go into that stand on their own, a few hops off the way up: stepped pyramids with a chamber in
# them, and tall houses somebody lived in, with stairs all the way to the roof. Each hangs beside a resting
# step, where nothing else is. The old free-roam world had both; these are built again, out of real stone.

const Plan := preload("res://dream/plan.gd")

const WIDE := 18.0
const RISE := 1.5
const LEVELS := 13
const ROOM := 7.0
const DOOR := 1.8

var world
var parts
var places: Array = []             # {kind, at, spots, half, step}

func setup(owner_world, owner_parts) -> void:
	world = owner_world
	parts = owner_parts
	var wanted: Array = [["pyramid", 150.0], ["house", 250.0], ["pyramid", 380.0], ["house", 470.0], ["pyramid", 590.0], ["house", 690.0]]
	for want in wanted:
		var spot := _free(want[1], 21.0 if want[0] == "pyramid" else 13.0)
		if spot.is_empty(): continue
		var frame := Transform3D(Basis(Vector3.UP, atan2(-spot.out.x, -spot.out.z)), spot.at)
		var node := Node3D.new()
		node.transform = frame
		add_child(node)
		var made := {"kind": want[0], "at": spot.at, "half": spot.half, "step": spot.step, "spots": [], "woken": -999.0}
		if want[0] == "pyramid": _pyramid(node, frame, made, places.size())
		else: _house(node, frame, made, places.size())
		# Two stones across the gap.
		var from: Vector3 = spot.step.at + spot.out * float(spot.step.half)
		var to: Vector3 = spot.at - spot.out * (WIDE if want[0] == "pyramid" else 7.6)
		for t in [0.28, 0.72]:
			var at := from.lerp(to, t)
			parts._block(self, at - Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 3.2), _stone(places.size()), Vector3(0, atan2(spot.out.x, spot.out.z) + (t - 0.5) * 0.4, 0))
		world._root(node, {"id": 700 + places.size(), "piece": "ruin", "band": "low", "half": float(spot.half) - 2.5, "at": spot.at})
		places.append(made)
	world.wear(self)

func _stone(i: int) -> Material: return parts._stone([Color(0.72, 0.60, 0.42), Color(0.58, 0.52, 0.46), Color(0.66, 0.50, 0.36)][i % 3], ["old_stone_wall", "castle_brick_07", "red_sand"][0 if i % 3 != 1 else 1], 0.2, 0.12)

# Beside a resting step near this height, with room for it.
func _free(height: float, half: float) -> Dictionary:
	var rests: Array = []
	for route in world.plan.routes:
		for step in route.steps:
			if step.kind == "rest" and absf(step.at.y - height) < 70.0: rests.append(step)
	rests.sort_custom(func(a, b): return absf(a.at.y - height) < absf(b.at.y - height))
	for step in rests:
		for k in 8:
			var out := Vector3(sin(k * PI / 4.0), 0, cos(k * PI / 4.0))
			var gap := 11.0
			var at: Vector3 = step.at + out * (float(step.half) + gap + (WIDE if half > 15.0 else 7.6)) - Vector3(0, 0.6, 0)
			if places.any(func(p): return p.at.distance_to(at) < 60.0): continue
			var ok := true
			for y in [-14.0, -7.0, 0.0, 9.0, 18.0, 26.0]:
				if world.plan._taken(at + Vector3(0, y, 0), half * (0.6 if y < -5.0 else 1.0) + 1.0):
					ok = false
					break
			if not ok: continue
			for route in world.plan.routes:
				for other in route.steps:
					if is_same(other, step): continue
					var off: Vector3 = other.at - at
					if off.y > -half and off.y < 32.0 and Vector2(off.x, off.z).length() < half * 1.3 + float(other.half) + 2.0:
						ok = false
						break
				if not ok: break
			if ok and not world.plan.stones.any(func(s): return s.at.distance_to(at) < half + 16.0): return {"at": at, "out": out, "step": step, "half": half}
	return {}

# ---------------------------------------------------------------- the pyramid

func _pyramid(node: Node3D, frame: Transform3D, made: Dictionary, index: int) -> void:
	var stone := _stone(index)
	var pale: Material = parts._stone(Color(0.78, 0.68, 0.50), "old_stone_wall", 0.28, 0.2)
	parts._block(node, Vector3(0, -0.8, 0), Vector3(WIDE * 2 + 3, 1.6, WIDE * 2 + 3), stone)
	for k in LEVELS:
		var h := WIDE - k * 1.36
		var y := RISE * (k + 0.5)
		var skin := stone if k % 4 else pale
		if k < 3:
			for q in 4:
				var b := Basis(Vector3.UP, q * PI * 0.5)
				parts._block(node, b * Vector3((ROOM + h) * 0.5, y, (DOOR + h) * 0.5), Vector3(h - ROOM, RISE, h - DOOR), skin, Vector3(0, q * PI * 0.5, 0))
				parts._block(node, b * Vector3((DOOR + ROOM) * 0.5, y, (ROOM + h) * 0.5), Vector3(ROOM - DOOR, RISE, h - ROOM), skin, Vector3(0, q * PI * 0.5, 0))
		elif k < 6:
			# Corbelled: each course leans in over the one below.
			var r := ROOM - (k - 3) * 1.3
			for q in 4: parts._block(node, Basis(Vector3.UP, q * PI * 0.5) * Vector3((r + h) * 0.5, y, (h - r) * 0.5), Vector3(h - r, RISE, h + r), skin, Vector3(0, q * PI * 0.5, 0))
		else: parts._block(node, Vector3(0, y, 0), Vector3(h * 2, RISE, h * 2), skin)
	# The doorways: a lintel and two leaning jambs on each side.
	for q in 4:
		var b := Basis(Vector3.UP, q * PI * 0.5)
		parts._block(node, b * Vector3(0, 4.9, WIDE - 0.1), Vector3(5.6, 0.9, 1.5), pale, Vector3(0, q * PI * 0.5, 0))
		for s in [-1.0, 1.0]: parts._block(node, b * Vector3(s * 2.3, 2.25, WIDE + 0.2), Vector3(0.9, 4.5, 1.1), pale, Vector3(0, q * PI * 0.5, 0))
	# In the chamber: whoever it was for, what they took with them, and light.
	parts._block(node, Vector3(0, 0.3, 0), Vector3(5.0, 0.6, 3.6), pale)
	parts._block(node, Vector3(0, 1.1, 0), Vector3(3.6, 1.0, 1.7), parts._stone(Color(0.35, 0.33, 0.32), "dark_rock", 0.5, 0.45))
	parts._block(node, Vector3(0.7, 1.72, 0.35), Vector3(3.8, 0.24, 1.9), parts._stone(Color(0.35, 0.33, 0.32), "dark_rock", 0.5, 0.45), Vector3(0, 0.22, 0.07))
	var gold: Material = parts._stone(Color(0.80, 0.58, 0.22), "metal_plate", 0.8, 0.7, 0.35)
	for k in 14:
		var a := k * 2.4
		var r := 3.9 + (k % 3) * 0.7
		var jar := CylinderMesh.new()
		jar.top_radius = 0.16 + 0.05 * (k % 3)
		jar.bottom_radius = 0.13
		jar.height = 0.55 + 0.2 * (k % 4)
		jar.radial_segments = 14
		parts._mesh(node, Vector3(cos(a) * r, jar.height * 0.5, sin(a) * r * 0.8 + 1.2 * signf(sin(a))), jar, gold if k % 3 == 0 else pale)
	for q in 4: world.weave._fire(node, Basis(Vector3.UP, q * PI * 0.5 + PI * 0.25) * Vector3(0, 0, 7.6), Color(1.0, 0.55, 0.2))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 2.2
	lamp.omni_range = 13.0
	lamp.position = Vector3(0, 5.0, 0)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 80.0
	node.add_child(lamp)
	# The top: four posts and a roof with a gap to stand in.
	var top := RISE * LEVELS
	for q in 4: parts._block(node, Basis(Vector3.UP, q * PI * 0.5 + PI * 0.25) * Vector3(0, top + 1.5, 1.8), Vector3(0.45, 3.0, 0.45), pale)
	parts._block(node, Vector3(0, top + 3.2, 0), Vector3(3.6, 0.45, 3.6), pale)
	for s in [Vector3(4.8, 0.1, 0), Vector3(-4.8, 0.1, 0), Vector3(0, 0.1, 5.0), Vector3(0, 0.1, -5.0)]: made.spots.append(frame * s)
	made["prize"] = frame * Vector3(0, top + 0.7, 0)

# ---------------------------------------------------------------- the house

func _house(node: Node3D, frame: Transform3D, made: Dictionary, index: int) -> void:
	var brick: Material = parts._stone([Color(0.62, 0.48, 0.42), Color(0.60, 0.58, 0.54)][index % 2], ["red_brick_plaster_patch_02", "factory_brick"][index % 2], 0.24, 0.1)
	var plaster: Material = parts._stone(Color(0.62, 0.58, 0.46), "painted_plaster_wall", 0.3, 0.12)
	var boards: Material = parts._stone(Color(0.52, 0.40, 0.30), "wood_floor_deck", 0.4, 0.3)
	var trim: Material = parts._stone(Color(0.66, 0.62, 0.56), "concrete_slab_wall", 0.3, 0.2)
	var h := 7.0
	var tall := 4.2
	var floors := 5
	parts._block(node, Vector3(0, -0.7, 0), Vector3(20, 1.4, 20), parts._stone(Color(0.5, 0.48, 0.45), "herringbone_pavement", 0.25, 0.2))
	for f in floors:
		var y := f * tall
		for q in 4:
			var b := Basis(Vector3.UP, q * PI * 0.5)
			var turn := Vector3(0, q * PI * 0.5, 0)
			# Piers between openings: three windows to a side, or a door in the middle at the bottom.
			for x in [-6.35, -2.35, 2.35, 6.35]: parts._block(node, b * Vector3(x, y + tall * 0.5, h), Vector3(1.3 if absf(x) > 5.0 else 1.7, tall, 0.5), brick, turn)
			for x in [-4.45, 0.0, 4.45]:
				if f == 0 and x == 0.0 and q % 2 == 0:
					parts._block(node, b * Vector3(x, y + 3.75, h), Vector3(3.0, 0.9, 0.5), brick, turn)
					continue
				parts._block(node, b * Vector3(x, y + 0.5, h), Vector3(3.0, 1.0, 0.5), brick, turn)
				parts._block(node, b * Vector3(x, y + 3.75, h), Vector3(3.0, 0.9, 0.5), brick, turn)
				parts._mesh(node, b * Vector3(x, y + 1.06, h + 0.12), world.box_mesh(Vector3(2.9, 0.14, 0.75)), trim).rotation = turn
				parts._mesh(node, b * Vector3(x, y + 2.2, h), world.box_mesh(Vector3(0.09, 2.2, 0.09)), trim).rotation = turn
			parts._mesh(node, b * Vector3(0, y + tall - 0.1, h + 0.2), world.box_mesh(Vector3(14.8, 0.3, 0.35)), trim).rotation = turn
		# The floor above, less the well the stairs come up through; they climb one side, then the other.
		var side := 1.0 if f % 2 == 0 else -1.0
		var top := y + tall
		parts._block(node, Vector3(-side * 1.45, top - 0.15, 0), Vector3(11.0, 0.3, 13.5), boards)
		parts._block(node, Vector3(side * 5.35, top - 0.15, -5.38), Vector3(2.8, 0.3, 2.76), boards)
		# Steps to look at, a slope to walk on.
		for k in 18: parts._mesh(node, Vector3(side * 5.35, y + (k + 0.5) * tall / 18.0 - 0.05, 4.6 - (k + 0.5) * 8.6 / 18.0), world.box_mesh(Vector3(2.5, tall / 18.0, 0.56)), boards)
		var lean := atan2(tall, 8.6)
		parts._block(node, Vector3(side * 5.35, y + tall * 0.5 - 0.15 * cos(lean), 0.3 - 0.15 * sin(lean)), Vector3(2.5, 0.3, Vector2(8.6, tall).length()), null, Vector3(lean, 0, 0))
		_furnish(node, y + 0.0, f, -side, boards, plaster)
		if f % 2 == 0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.78, 0.52)
			lamp.light_energy = 1.7
			lamp.omni_range = 11.0
			lamp.position = Vector3(0, y + 3.2, 0)
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 70.0
			node.add_child(lamp)
		parts._mesh(node, Vector3(0, y + 3.35, 0), world.box_mesh(Vector3(0.34, 0.3, 0.34)), parts._glow(Color(1.0, 0.84, 0.6)))
		parts._mesh(node, Vector3(0, y + 3.7, 0), world.box_mesh(Vector3(0.03, 0.6, 0.03)), parts._iron())
		made.spots.append(frame * Vector3(0.0, y + 0.1, -3.6))
	# The roof: a parapet, a water tank and somebody's chair.
	var top := floors * tall
	for q in 4: parts._block(node, Basis(Vector3.UP, q * PI * 0.5) * Vector3(0, top + 0.45, h), Vector3(14.5, 0.9, 0.4), brick, Vector3(0, q * PI * 0.5, 0))
	var tank := CylinderMesh.new()
	tank.top_radius = 1.5
	tank.bottom_radius = 1.5
	tank.height = 2.6
	var body: StaticBody3D = parts._block(node, Vector3(-3.6, top + 3.0, -3.6), Vector3(2.4, 2.6, 2.4), null)
	parts._mesh(body, Vector3.ZERO, tank, parts._stone(Color(0.46, 0.36, 0.28), "weathered_planks", 0.4))
	var lid := CylinderMesh.new()
	lid.top_radius = 0.1
	lid.bottom_radius = 1.75
	lid.height = 0.9
	parts._mesh(body, Vector3(0, 1.75, 0), lid, parts._rust())
	for s in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]: parts._mesh(node, Vector3(-3.6, top + 0.85, -3.6) + s, world.box_mesh(Vector3(0.16, 1.7, 0.16)), parts._rust())
	made["prize"] = frame * Vector3(0, top + 0.7, 2.0)

# Enough to say who lived on it. `side` is the wall away from the stairs.
func _furnish(node: Node3D, y: float, f: int, side: float, boards: Material, plaster: Material) -> void:
	var cloth: Material = parts._stone([Color(1.9, 0.75, 0.62), Color(0.95, 1.30, 1.05), Color(1.7, 1.45, 1.0)][f % 3], "dirty_carpet", 0.6, 0.05)
	var dark: Material = parts._stone(Color(0.30, 0.22, 0.17), "wood_floor_deck", 0.5, 0.45)
	# A wall across, with a way through it.
	parts._block(node, Vector3(side * 2.0, y + 2.0, -0.6), Vector3(3.9, 4.0, 0.22), plaster)
	parts._mesh(node, Vector3(side * 1.8, y + 0.03, 3.2), world.box_mesh(Vector3(4.4, 0.03, 3.4)), cloth)
	match f % 4:
		0:   # a kitchen table with everything still on it
			parts._block(node, Vector3(side * 1.8, y + 0.84, 3.2), Vector3(2.2, 0.08, 1.1), dark)
			for a in [-1.0, 1.0]:
				for b in [-0.46, 0.46]: parts._mesh(node, Vector3(side * 1.8 + a, y + 0.4, 3.2 + b), world.box_mesh(Vector3(0.09, 0.8, 0.09)), dark)
				parts._block(node, Vector3(side * 1.8 + a * 0.5, y + 0.45, 3.2 + a * 1.05), Vector3(0.5, 0.07, 0.5), dark)
				parts._mesh(node, Vector3(side * 1.8 + a * 0.5, y + 0.75, 3.2 + a * 1.28), world.box_mesh(Vector3(0.5, 0.62, 0.06)), dark)
			for k in 3: parts._ball(node, Vector3(side * 1.8 + (k - 1) * 0.6, y + 0.93, 3.1 + 0.2 * (k % 2)), 0.09, plaster)
		1:   # a room of books
			for k in 3:
				var x := side * (0.35 + k * 1.45)
				parts._block(node, Vector3(x, y + 1.3, -0.3), Vector3(1.4, 2.6, 0.36), dark)
				for r in 5:
					for n in 9:
						var tall := 0.28 + 0.03 * float((n * 5 + r + k) % 5)
						parts._mesh(node, Vector3(x - 0.58 + n * 0.145, y + 0.22 + r * 0.5 + tall * 0.5, -0.09), world.box_mesh(Vector3(0.11, snappedf(tall, 0.03), 0.2)), parts._stone([Color(1.3, 0.5, 0.4), Color(0.6, 0.85, 0.75), Color(1.7, 1.4, 0.85), Color(0.6, 0.58, 0.85)][(n * 3 + r) % 4], "dirty_carpet", 0.8, 0.15))
			parts._block(node, Vector3(side * 2.0, y + 0.4, 3.4), Vector3(1.0, 0.8, 1.0), cloth)
			parts._block(node, Vector3(side * 2.0, y + 0.95, 3.85), Vector3(1.0, 1.0, 0.22), cloth)
		2:   # beds, too many
			for k in 3:
				var x := side * (0.2 + k * 1.55)
				parts._block(node, Vector3(x, y + 0.35, 4.6), Vector3(1.15, 0.5, 2.1), dark)
				parts._mesh(node, Vector3(x, y + 0.68, 4.5), world.box_mesh(Vector3(1.08, 0.16, 1.9)), cloth)
				parts._mesh(node, Vector3(x, y + 0.80, 5.3), world.box_mesh(Vector3(0.7, 0.14, 0.4)), plaster)
		3:   # nothing but chairs, all facing the wall
			for k in 9:
				var at := Vector3(side * (0.2 + (k % 3) * 1.55), y, 1.8 + (k / 3) * 1.5)
				parts._block(node, at + Vector3(0, 0.45, 0), Vector3(0.5, 0.07, 0.5), dark)
				parts._mesh(node, at + Vector3(0, 0.75, 0.24), world.box_mesh(Vector3(0.5, 0.62, 0.06)), dark)
				for a in [-0.21, 0.21]:
					for b in [-0.21, 0.21]: parts._mesh(node, at + Vector3(a, 0.22, b), world.box_mesh(Vector3(0.05, 0.44, 0.05)), dark)

# Somebody is always in the pyramids.
func wake(at: Vector3) -> void:
	for place in places:
		if place.kind != "pyramid" or at.distance_to(place.at + Vector3(0, 3, 0)) > 24.0: continue
		var now := Time.get_ticks_msec() * 0.001
		if now - float(place.woken) < 140.0: return
		place.woken = now
		for i in 3:
			var spot: Vector3 = place.spots[i]
			if spot.distance_to(at) > 7.0: world.request_creature(["cultist", "skitter", "centipede"][i], spot + Vector3(0, 1.4, 0))
