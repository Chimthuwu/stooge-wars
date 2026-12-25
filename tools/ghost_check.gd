extends SceneTree
# Psychosis Basin: nothing big that you can reach may be drawn without being solid. The map had walls beside
# its stairs, a fallen span at head height across the east walk and whole staircases you went straight through.
# Strict: exits 1. Every steep triangle of 0.8 m2 or more is felt for with a small ball.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var root3 := Node3D.new(); root.add_child(root3)
	load("res://psychosis_basin.gd").build(root3)
	for i in 4: await physics_frame
	var space := root3.get_world_3d().direct_space_state
	var cells := {}
	for mi: MeshInstance3D in root3.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.material_override is ShaderMaterial: continue
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := mi.global_transform * f[i]; var b := mi.global_transform * f[i + 1]; var c := mi.global_transform * f[i + 2]
			var n := (b - a).cross(c - a)
			if n.length() < 1.6 or absf(n.normalized().y) > 0.7: continue   # steep, 0.8 m2 or more
			for w in [Vector3(1, 1, 1) / 3.0, Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				var p: Vector3 = a * w.x + b * w.y + c * w.z
				if p.y < 0.2 or p.y > 10.0 or Vector2(p.x, p.z).length() > 85.0: continue
				var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.35
				q.shape = s; q.transform.origin = p
				if space.intersect_shape(q, 1).is_empty():
					var key := "%s %s" % [mi.name, Vector3i((p / 4.0).round() * 4.0)]
					cells[key] = cells.get(key, 0.0) + n.length() * 0.125
	var keys := cells.keys(); keys.sort_custom(func(x, y): return cells[x] > cells[y])
	var bad := []
	# Round things have no big faces for the scan above: feel for them where they stand.
	for p: Vector3 in [Vector3(-9, 7, 58), Vector3(4.5, 7, 60.5), Vector3(26.71, 0.97, 18.23), Vector3(21, 0.6, 20), Vector3(48.4, 5.6, 0)]:
		var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.45
		q.shape = s; q.transform.origin = p
		if space.intersect_shape(q, 1).is_empty(): bad.append("round %s" % p)
	# And a body has to have room to walk the east span from end to end.
	for x in range(31, 54):
		var q := PhysicsShapeQueryParameters3D.new(); var s := CapsuleShape3D.new(); s.radius = 0.38; s.height = 1.8
		q.shape = s; q.transform.origin = Vector3(x, 0.1 * (x - 30) + 1.12, 0)
		if not space.intersect_shape(q, 1).is_empty(): bad.append("blocked %s" % q.transform.origin)
	for k in keys:
		if cells[k] >= 4.0: bad.append("%.1f m2 %s" % [cells[k], k])
	var tried := root3.find_children("*", "MeshInstance3D", true, false).size() > 20 and root3.has_node("Yard")
	if OS.get_environment("FORCE_FAIL") == "1": bad.append("forced")
	print("CHECK %s nothing large within reach is only a picture %s" % ["PASS" if tried and bad.is_empty() else "FAIL", bad.slice(0, 12)])
	print("RESULT ghost_check passed=%d failed=%d" % [int(tried and bad.is_empty()), int(not (tried and bad.is_empty()))])
	quit(0 if tried and bad.is_empty() else 1)
