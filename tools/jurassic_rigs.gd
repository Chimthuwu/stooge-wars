extends SceneTree

func _initialize():
	for n in "tyrannosaurus-rex velociraptor brachiosaurus triceratops parasaurolophus stegosaurus ankylosaurus pteranodon cycad".split(" "):
		var m = load("res://jurassic/"+n+".glb").instantiate()
		root.add_child(m)
		for a in m.find_children("*","MeshInstance3D",true,false):
			print(n," ",a.get_aabb()," ",a.mesh.get_surface_count())
		if n != "cycad":
			var sk = m.find_children("*","Skeleton3D",true,false)[0]
			var ap = m.find_children("*","AnimationPlayer",true,false)[0]
			print(sk.get_bone_count(),ap.get_animation_list(),sk.get_bone_global_pose(sk.find_bone("Head")).origin)
			for clip in ap.get_animation_list():
				ap.play(clip)
				ap.advance(0)
				var i = sk.find_bone("Leg_HL" if n!="pteranodon" else "Wing_L")
				var q = sk.get_bone_pose_rotation(i)
				ap.advance(ap.current_animation_length*0.31)
				print(clip," ",snapped(ap.current_animation_length,.01)," ",snapped(q.angle_to(sk.get_bone_pose_rotation(i)),.01))
		m.free()
	quit()
