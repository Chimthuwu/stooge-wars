extends SceneTree
# Runtime scenes only, without the external lab or the source model folders.
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		print("FAIL ",label)

func _initialize():
	run.call_deferred()

func run():
	var all := InvasionDirector.KINDS
	var roster := InvasionDirector.Roster.new(all)
	var seen := {}
	var local_only := ["roach","suture","pf_chitin","pf_mantis","pf_kraken","wolf_mutant"]
	for id in InvasionDirector.Roster.TYPES:
		if id not in local_only or "--full" in OS.get_cmdline_user_args():
			check(all.has(id),"missing "+id)
	check(all.size()>=42,"incomplete base rotation")
	for wave in range(1,8):
		var mix := roster.wave(wave,6+wave*3)
		var distinct := {}
		for id in mix:
			seen[id] = true
			distinct[id] = true
		check(mix.size()==distinct.size(),"variety in wave %d" % wave)
		print("WAVE ",wave, " unique ",distinct.size()," total seen ",seen.size())
	check(seen.size()==all.size(),"full rotation")
	var director := InvasionDirector.new()
	root.add_child(director)
	var index := 0
	for id in all:
		var a := InvasionAlien.new()
		root.add_child(a)
		var row := index/8
		var col := index%8
		a.setup(all[id],director,Vector3((col-3.5)*5, (2.5-row)*4.7-1,0),1,1)
		a.rotation.y = PI
		check(a.anim!=null and a.model.find_children("*","MeshInstance3D",true,false).size()>0,id+" model")
		if not a.anim: continue
		for role in a.kind.clips:
			var clip: String = a.kind.clips[role]
			if not clip.is_empty():
				check(a.anim.has_animation(clip),id+" missing "+clip)
				a._play(role)
				a.anim.advance(0.04)
		check(a.kind.windup>0 and a.kind.windup<a.kind.length,id+" bite timing")
		a._play("walk",1,0.0)
		a.anim.advance(0.1)
		var label := Label3D.new()
		label.text = id
		label.pixel_size = 0.012
		label.font_size = 24
		label.position = a.position+Vector3(0,-0.56,2)
		root.add_child(label)
		index+=1
	if DisplayServer.get_name()!="headless":
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 30
		cam.position = Vector3(0,0,36)
		cam.environment = Environment.new()
		cam.environment.background_mode = Environment.BG_COLOR
		cam.environment.background_color = Color("182133")
		cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		cam.environment.ambient_light_color = Color("bbc8e5")
		cam.environment.ambient_light_energy = 0.75
		root.add_child(cam)
		var light := DirectionalLight3D.new()
		light.rotation = Vector3(-0.6,-0.4,0)
		root.add_child(light)
		for j in 10: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(1100,825)
		img.save_jpg("res://.godot/hive.jpg",0.94)
	print("RESULT invasion_roster count=",all.size()," failures=",failures)
	quit(1 if failures else 0)
