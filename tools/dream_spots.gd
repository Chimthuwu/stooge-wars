extends SceneTree
# Works out, from the baked pieces, where each can be stepped onto from outside (doors) and stood on
# (spots), and writes dream/spots.gd. Run after tools/dream_bake.gd:
#   godot --headless --path . --script res://tools/dream_spots.gd
const Cuts := preload("res://dream/cuts.gd")
var at := 0
var wait := 0
var node: Node3D
var text := "extends RefCounted\n# Written by tools/dream_spots.gd. doors: [x, y, z, facing out x, z]. spots: open ground to stand on.\nconst OF := {\n"

func _physics_process(_d: float) -> bool:
	if node == null:
		if at >= Cuts.LIST.size():
			var file := FileAccess.open("res://dream/spots.gd", FileAccess.WRITE)
			file.store_string(text + "}\n")
			return true
		node = load("res://dream/chunks/%s.scn" % Cuts.LIST[at].name).instantiate()
		root.add_child(node)
		wait = 0
		return false
	wait += 1
	if wait < 3: return false
	var half: float = Cuts.LIST[at].half
	var doors: Array = []
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var best: Array = []
		for k in range(-6, 7):
			var spot: Vector3 = side * (half - 1.6) + side.cross(Vector3.UP) * (k * half * 0.13)
			var y := _open(spot)
			if y == INF: continue
			# Open going in, and nothing across the edge.
			var room := 0.0
			for reach in [3.0, 6.0, 9.0, 12.0]:
				var hit := _ray(Vector3(spot.x, y + 1.0, spot.z), Vector3(spot.x, y + 1.0, spot.z) - side * reach)
				if hit.is_empty(): room = reach
			if not _ray(Vector3(spot.x, y + 0.7, spot.z), Vector3(spot.x, y + 0.7, spot.z) + side * 3.0).is_empty(): continue
			if room < 3.0: continue
			var score := room - absf(k) * 0.3
			if best.is_empty() or score > best[0]: best = [score, spot, y]
		if not best.is_empty(): doors.append("[%.1f, %.2f, %.1f, %d, %d]" % [best[1].x, best[2], best[1].z, side.x, side.z])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Cuts.LIST[at].name)
	var spots: Array = []
	for i in 400:
		if spots.size() >= 14: break
		var spot := Vector3(rng.randf_range(-0.8, 0.8) * half, 0, rng.randf_range(-0.8, 0.8) * half)
		var y := _open(spot)
		if y == INF: continue
		spot.y = y
		if spots.any(func(s): return s.distance_to(spot) < 6.0): continue
		var clear := true
		for a in 6:
			if not _ray(spot + Vector3.UP, spot + Vector3.UP + Vector3(cos(a * TAU / 6), 0, sin(a * TAU / 6)) * 1.3).is_empty(): clear = false
		if clear: spots.append(spot)
	print("SPOTS %s doors=%d spots=%d" % [Cuts.LIST[at].name, doors.size(), spots.size()])
	text += "\t\"%s\": {\"doors\": [%s], \"spots\": [%s]},\n" % [Cuts.LIST[at].name, ", ".join(doors), ", ".join(spots.map(func(s): return "[%.1f, %.2f, %.1f]" % [s.x, s.y, s.z]))]
	node.free()
	node = null
	at += 1
	return false

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))

# The height of open, level ground at a place with room to stand, or INF.
func _open(spot: Vector3) -> float:
	for from in [1.6, 4.0]:
		var hit := _ray(Vector3(spot.x, from, spot.z), Vector3(spot.x, -3.0, spot.z))
		if hit.is_empty() or absf(hit.normal.y) < 0.9 or hit.position.y > 1.55: continue
		if _ray(hit.position + Vector3.UP * 0.1, hit.position + Vector3.UP * 2.6).is_empty(): return hit.position.y
	return INF
