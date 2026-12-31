extends RefCounted
# What Fogbound and the bayou get on top of their first horror when they stand in the ruined city
# (tools/metro_bake.gd, `horror_*`): light, which the old map makes as it runs and a tile must carry, and
# what the hogs have done with both places since.
const Kit := preload("res://vault/hog_kit.gd")

static func dress(top: Node3D, s, which: String) -> void:
	var models = load("res://vault/neon_kit.gd").new(top)
	var crowd = load("res://civilians.gd").new()
	top.add_child(crowd)
	var k = Kit.new(top, 7411)
	k.setup(s, models, crowd)
	if which == "fogbound": _fogbound(k)
	else: _bayou(k)
	k.commit()

static func _fogbound(k) -> void:
	# Every other lamp on the high street still burns, and not in the colour it used to.
	var n := 0
	for x in range(-90, 91, 30):
		for d in [-1, 1]:
			n += 1
			if n % 3 == 0: continue
			var col: Color = [Color(1.0, 0.62, 0.30), Kit.HELL, Kit.SICK, Color(1.0, 0.62, 0.30)][n % 4]
			k.light(Vector3(x, 7.4, 15 * d), Vector3(x, 0, 12 * d), 24, 7.0, col, 70)
	for z in range(-152, -104, 16): k.light(Vector3(11.2 if z % 32 else -11.2, 5.4, z), Vector3(0, 0, z), 18, 5.0, Color(1.0, 0.55, 0.22), 70)
	k.light(Vector3(-24, 4.4, -129), Vector3(-24, 0, -129), 20, 6.0, Kit.SICK, 74)
	k.light(Vector3(-6, 7, -42), Vector3(-6, 0, -42), 26, 7.0, Kit.HELL, 74)
	k.light(Vector3(66, 9, 36), Vector3(66, 0, 36), 28, 7.0, Kit.SICK, 74)
	k.light(Vector3(-83, 20, -36), Vector3(-83, 28, -44), 26, 8.0, Kit.HELL, 60)
	k.light(Vector3(27, 5, 84), Vector3(27, 0, 80), 22, 6.0, Color(1.0, 0.62, 0.30), 74)
	# The arcade: what the machines are fed now.
	k.meat_rail(Vector3(-34, 0, -34), Vector3(-18, 0, -34))
	k.meat_rail(Vector3(4, 0, -50), Vector3(24, 0, -50))
	k.candles(Vector3(-9, 0, -46), 5.0, 26)
	k.skull(Vector3(-9, 0, -48), 1.6)
	k.bones(Vector3(-9, 0, -50), 4.0, 40)
	# The terminal: they were told to wait here.
	for i in 14: k.body_bag(Vector3(47 + (i % 7) * 6.2, 0.02, 30 + (i / 7) * 12), 0.2 * sin(i * 2.1))
	k.candles(Vector3(67, 0, 24), 6.0, 20)
	for x in [-104, 104]:
		k.sandbags(Vector3(x, 0, -8), Vector3(x, 0, -2.5))
		k.sandbags(Vector3(x, 0, 3), Vector3(x, 0, 8.5))
		k.light(Vector3(x, 5, 9), Vector3(x, 0, 0), 20, 6.0, Kit.HELL, 74)
	for p in [[-52, 9], [-20, -9], [34, 8], [73, -8], [8, 60], [-60, 66]]:
		k.stain(Vector3(p[0], 0.03, p[1]), 2.4)
		k.bones(Vector3(p[0] + 2.0, 0, p[1]), 1.8, 12)
	k.cage(Vector3(-60, 0, 62), Vector3(3, 2.4, 3))
	k.cage(Vector3(12, 0, 58), Vector3(2.6, 2.4, 2.6), 0.5)
	k.words("THE FERRY IS NOT FOR YOU", Vector3(67, 7.2, 18.7), PI, 0.9, Kit.HELL)

static func _bayou(k) -> void:
	# A candlelit road through the water, and things in cages beside it.
	for i in 9:
		var z := -320 - i * 15
		var d := -1 if i % 2 else 1
		k.candles(Vector3(d * 6.1, 0, z), 0.9, 7)
		k.light(Vector3(d * 6.0, 2.6, z), Vector3(d * 2.0, 0, z), 15, 4.5, Color(1.0, 0.55, 0.20), 78)
		if i % 3 == 1: k.cage(Vector3(-d * 5.4, 0, z - 5), Vector3(2.2, 2.2, 2.2), 0.3 * i)
		if i % 3 == 2: k.bones(Vector3(-d * 5.2, 0, z - 4), 1.7, 16)
	k.light(Vector3(-20, 3.0, -400), Vector3(-20, -2, -400), 30, 6.0, Kit.SICK, 78)
	k.light(Vector3(24, 3.0, -365), Vector3(24, -2, -365), 30, 6.0, Kit.SICK, 78)
	# The yard before the barn, and the open doors.
	for d in [-1, 1]:
		k.pole(Vector3(d * 15, 0, -474), 0.0, 8.5)
		k.light(Vector3(d * 15, 7.4, -474), Vector3(d * 10, 0, -480), 26, 7.0, Kit.HELL if d < 0 else Color(1.0, 0.60, 0.28), 72)
		k.meat_rail(Vector3(d * 11, 0, -486), Vector3(d * 25, 0, -486))
	# The killing floor.
	for z in [-498.0, -505.0, -512.0]:
		k.meat_rail(Vector3(-18, 0, z), Vector3(-5, 0, z))
		k.meat_rail(Vector3(5, 0, z), Vector3(18, 0, z))
	k.light(Vector3(-11, 7.6, -505), Vector3(-11, 0, -505), 24, 8.0, Kit.HELL, 76)
	k.light(Vector3(11, 7.6, -505), Vector3(11, 0, -505), 24, 8.0, Kit.HELL, 76)
	k.candles(Vector3(0, 0, -515), 5.0, 34)
	k.skull(Vector3(0, 0, -516.5), 2.2)
	for i in 7: k.stain(Vector3(sin(i * 2.3) * 11, 0.05, -505 + cos(i * 1.7) * 7), 3.0)
	# The pens, the pits and the shack that still cooks.
	for i in 3:
		k.bones(Vector3(45, 0, -499 + i * 14), 4.5, 30)
		k.light(Vector3(33, 5, -499 + i * 14), Vector3(45, 0, -499 + i * 14), 20, 5.0, Kit.SICK if i == 1 else Color(1.0, 0.55, 0.22), 74)
	for p in [[-40, -530], [-30, -536], [-20, -531]]:
		k.bones(Vector3(p[0], 0, p[1]), 3.0, 34)
		k.candles(Vector3(p[0], 0, p[1] + 3.6), 1.6, 8)
	k.light(Vector3(-30, 6, -526), Vector3(-30, 0, -533), 24, 7.0, Kit.HELL, 74)
	k.light(Vector3(-57, 3.2, -454), Vector3(-57, 0, -452), 18, 6.0, Color(1.0, 0.62, 0.30), 76)
