extends RefCounted
# What Reactor Foundry is built round: a containment vessel over the core that can be seen from every
# corner, the casting side to the east (blast furnaces, ladles, ingots) and the coolant side to the
# west (tanks, chilled mains, the control room). arena_builder.build_foundry calls build() last.

const Yard := preload("res://yard_kit.gd")

const SHELL := Color(0.44, 0.43, 0.41)
const SOOT := Color(0.24, 0.20, 0.18)
const FROST := Color(0.55, 0.68, 0.74)
const MELT := Color(1.0, 0.42, 0.08)

static func build(root: Node3D) -> void:
	var k := Yard.new(root, 823, 0.95)
	Yard.bounce(root, Vector3(-30, -90, 0), Color(1.0, 0.60, 0.36), 0.85)     # from the furnaces
	Yard.bounce(root, Vector3(-30, 90, 0), Color(0.55, 0.75, 0.95), 0.75)     # from the coolant side
	_vessel(k)
	_runways(k)
	_casting(k)
	_coolant(k)
	k.commit()
	var life := Life.new()
	life.name = "VesselLife"
	root.add_child(life)

static func _vessel(k) -> void:
	k.drum("plate", Vector3(0, 12.6, 0), 2.3, 4.7, 2.4, SOOT, true, 24)
	k.drum("plate", Vector3(0, 15, 0), 4.7, 4.7, 11.0, SHELL, true, 24)
	k.drum("plate", Vector3(0, 26, 0), 4.7, 3.4, 1.35, SHELL * 0.85, true, 24)
	# Slits that show how hot it is, and the bands that hold it shut.
	for i in 4:
		k.drum("glow", Vector3(0, 16.4 + i * 2.6, 0), 4.76, 4.76, 0.3, MELT * (1.0 - 0.12 * i), false, 24)
		k.drum("plate", Vector3(0, 17.3 + i * 2.6, 0), 4.95, 4.95, 0.5, SOOT * 1.3, false, 24)
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), 0, sin(a))
		k.box("plate", out * 4.95 + Vector3.UP * 20.5, Vector3(0.34, 11.0, 0.34), SOOT * 1.2, false, Vector3(0, -a, 0))
		k.box("metal", out * 5.05 + Vector3.UP * 17.55, Vector3(0.4, 0.34, 0.4), Yard.STEEL, false, Vector3(0, -a, 0))
	# Four legs down to the platform corners.
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.tube("plate", Vector3(x * 7.3, 8.0, z * 7.3), Vector3(x * 3.3, 16.2, z * 3.3), 0.42, SHELL * 0.8, true, 10)
			k.box("metal", Vector3(x * 7.3, 8.2, z * 7.3), Vector3(1.3, 0.4, 1.3), Yard.YELLOW, false)
	# Brackets out to the two high platforms, and mains off to either side of the hall.
	for s in [-1.0, 1.0]:
		k.box("plate", Vector3(s * 9.4, 20.2, 0), Vector3(9.6, 0.7, 1.3), SHELL * 0.8)
		k.tube("plate", Vector3(s * 4.6, 16.2, 0), Vector3(s * 14.5, 20.2, 0), 0.26, SHELL * 0.8, false, 8)
		for z in [-2.4, 2.4]:
			var tint: Color = FROST if s < 0.0 else Color(0.50, 0.24, 0.14)
			k.tube("metal", Vector3(s * 3.8, 24.4, z), Vector3(s * 24.0, 24.4, z), 0.6, tint, false, 12)
			k.tube("metal", Vector3(s * 24.0, 24.9, z), Vector3(s * 24.0, 17.6, z), 0.6, tint, false, 12)
			k.tube("metal", Vector3(s * 24.0, 17.6, z), Vector3(s * 43.5, 17.6, z * 7.0), 0.6, tint, false, 12)
			for i in 5:
				k.tube("metal", Vector3(s * (7.0 + i * 3.6), 24.4, z), Vector3(s * (7.3 + i * 3.6), 24.4, z), 0.78, tint * 0.6, false, 12)
	k.sign_board("CORE 01", Vector3(0, 21.6, 5.2), 0.0, 1.0, Color(1.0, 0.75, 0.35), SOOT * 0.6)
	k.sign_board("CORE 01", Vector3(0, 21.6, -5.2), PI, 1.0, Color(1.0, 0.75, 0.35), SOOT * 0.6)
	k.light(Vector3(0, 12.4, 0), Vector3(0, 8, 0), 14.0, 8.0, MELT, 80.0)

# Two crane runways over the slag troughs. They hold the corner platforms and the ladles.
static func _runways(k) -> void:
	for s in [-1.0, 1.0]:
		var z: float = s * 30.0
		k.box("plate", Vector3(0, 22, z), Vector3(100, 1.5, 0.9), SHELL * 0.75)
		k.box("plate", Vector3(0, 21.2, z), Vector3(100, 0.2, 1.6), SOOT * 1.3, false)
		for i in 24:
			k.box("plate", Vector3(-48.0 + i * 4.2, 22, z), Vector3(0.14, 1.5, 1.3), SOOT * 1.3, false)
		for x in [-49.0, 49.0]:
			k.box("plate", Vector3(x, 11, z), Vector3(1.0, 22, 1.2), SHELL * 0.75)
			k.tube("plate", Vector3(x, 16, z), Vector3(x - signf(x) * 6.0, 21.4, z), 0.2, SHELL * 0.75, false, 8)
		for x in [-30.0, 30.0]:
			for sx in [-4.1, 4.1]:
				for sz in [-4.1, 4.1]:
					k.tube("metal", Vector3(x + sx, 14.8, z + sz), Vector3(x + sx * 0.8, 21.4, z + signf(sz) * 0.4), 0.07, Yard.DARK * 1.5, false, 5)
			k.box("plate", Vector3(x, 14.2, z), Vector3(8.4, 0.35, 0.4), SOOT * 1.3, false)
		# A ladle on its trolley, brim full, over the trough.
		var x: float = s * 8.0
		var low := 6.2
		k.box("metal", Vector3(x, 20.6, z), Vector3(3.0, 1.0, 2.6), Yard.YELLOW, false)
		for side in [-1.6, 1.6]:
			k.tube("metal", Vector3(x + side, 20.2, z), Vector3(x + side, low + 2.6, z), 0.08, Yard.DARK * 1.5, false, 5)
		k.box("metal", Vector3(x, low + 2.9, z), Vector3(4.0, 0.4, 0.5), Yard.YELLOW, false)
		k.drum("plate", Vector3(x, low, z), 1.1, 1.5, 2.3, SOOT, true, 18, MELT)
		k.drum("glow", Vector3(x, low + 2.26, z), 1.3, 1.3, 0.08, Color(1.0, 0.62, 0.2), false, 18)
		k.drum("plate", Vector3(x, low + 1.6, z), 1.56, 1.56, 0.3, SOOT * 1.6, false, 18)
		k.light(Vector3(x, low + 6.5, z), Vector3(x, low, z), 9.0, 6.0, MELT, 60.0)

static func _casting(k) -> void:
	for z in [-17.0, 17.0]:
		var at := Vector3(43.5, 0, z)
		k.drum("concrete", at, 4.6, 4.6, 0.7, Yard.CONC * 0.6, true, 20)
		k.drum("plate", at + Vector3.UP * 0.7, 3.4, 4.2, 4.0, SOOT, true, 20)
		k.drum("plate", at + Vector3.UP * 4.7, 4.2, 2.6, 8.6, SOOT * 1.2, true, 20)
		k.drum("plate", at + Vector3.UP * 13.3, 2.6, 2.6, 4.6, SOOT, true, 20)
		for y in [2.2, 6.4, 9.4, 12.6]:
			var r: float = 4.0 if y < 4.0 else lerpf(4.2, 2.6, (y - 4.7) / 8.6)
			k.drum("plate", at + Vector3.UP * y, r + 0.2, r + 0.14, 0.4, SHELL * 0.7, false, 20)
		k.tube("metal", at + Vector3(0, 3.4, -5.0), at + Vector3(0, 3.4, 5.0), 0.34, Color(0.50, 0.24, 0.14), false, 10)
		# Tap hole on the trough side, with the last pour still glowing on its runner.
		var face := at + Vector3(-3.5, 0, 0)
		k.box("concrete", face + Vector3(-0.1, 1.5, 0), Vector3(1.2, 1.8, 2.0), Yard.CONC * 0.5)
		k.box("glow", face + Vector3(-0.73, 1.3, 0), Vector3(0.06, 0.7, 0.7), Color(1.0, 0.66, 0.24), false)
		k.box("glow", Vector3(36.6, 0.05, z), Vector3(5.6, 0.03, 0.5), MELT, false)
		for s in [-0.45, 0.45]:
			k.box("concrete", Vector3(36.6, 0.07, z + s), Vector3(5.6, 0.12, 0.3), Yard.CONC * 0.45, false)
		k.light(Vector3(37.5, 6.0, z), Vector3(39.0, 0, z), 11.0, 7.0, MELT, 62.0)
	k.sign_board("FURNACE A", Vector3(39.0, 6.6, -17), -PI * 0.5, 0.8, Color(1.0, 0.75, 0.35), SOOT * 0.6)
	k.sign_board("FURNACE B", Vector3(39.0, 6.6, 17), -PI * 0.5, 0.8, Color(1.0, 0.75, 0.35), SOOT * 0.6)
	# Ingots cooling in rows, the newest still red.
	for side in [-1.0, 1.0]:
		for i in 5:
			for j in 2:
				var p := Vector3(38.0 + i * 2.0, 0.35, side * (35.6 + j * 1.6))
				k.box("plate", p, Vector3(1.5, 0.7, 1.0), SOOT * 0.9)
				k.box("glow" if i < 2 else "plate", p + Vector3.UP * 0.36, Vector3(1.2, 0.04, 0.7), MELT * (0.8 - 0.3 * i) if i < 2 else SOOT * 1.6, false)
	k.heap(Vector3(47.0, 0, -37.0), 3.0, 2.2, Color(0.16, 0.14, 0.13))
	k.generator(Vector3(49.0, 0, 7.5), PI * 0.5, SOOT * 1.5)

static func _coolant(k) -> void:
	for z in [-17.0, 17.0]:
		var at := Vector3(-43.5, 0, z)
		k.tank(at, 3.6, 13.5, FROST, "COOLANT %s" % ("1" if z < 0 else "2"))
		k.tube("metal", at + Vector3(0, 13.4, 0), at + Vector3(0, 17.6, 0), 0.6, FROST, false, 12)
		# Chilled main at ankle height along the wall, lagged and frosted.
		k.tube("metal", at + Vector3(3.6, 1.0, -signf(z) * 1.4), Vector3(-39.9, 1.0, signf(z) * 6.4), 0.42, FROST * 1.15, true, 12)
		for i in 4:
			k.box("glow", at + Vector3(3.72, 3.0 + i * 2.6, 0), Vector3(0.05, 1.6, 0.14), Color(0.25, 0.75, 1.0), false)
		k.light(at + Vector3(7.0, 9.0, 0), at + Vector3(4.0, 0, 0), 13.0, 5.0, Color(0.45, 0.78, 1.0), 60.0)
	k.cabin(Vector3(-47.8, 0, 0), PI * 0.5, Color(0.40, 0.47, 0.50), "REACTOR CONTROL")
	for side in [-1.0, 1.0]:
		k.pipes(Vector3(-43, 0, side * 36.5), 8.0, 3, 0.36, FROST)
		k.drums(Vector3(-48.5, 0, side * 39.0), 5)

# The vessel breathes: one lamp inside its throat, slow and never quite steady.
class Life extends Node3D:
	var lamp: OmniLight3D
	var clock := 0.0

	func _ready() -> void:
		lamp = OmniLight3D.new()
		lamp.position = Vector3(0, 11.4, 0)
		lamp.light_color = Color(1.0, 0.45, 0.12)
		lamp.omni_range = 26.0
		add_child(lamp)

	func _process(delta: float) -> void:
		clock += delta
		lamp.light_energy = 2.6 + 0.9 * sin(clock * 1.3) + 0.25 * sin(clock * 9.1)
