extends SceneTree
var g
func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	while g.warming: await process_frame
	g.mp.bot_count=0
	g.mp.vehicles_on=true
	g._set_arena(MapCatalog.JURASSIC)
	await g._start_match()
	for i in 8: await physics_frame
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.far=7000
	cam.fov=67
	for c in g.find_children("*","CanvasLayer",true,false): c.visible=false
	var env=g.world_environment.environment
	var director=g.arena_info.wildlife
	director.set_physics_process(false)
	for a in director.animals:
		if a.kind==1:
			a.play("Walk")
			a.rotation.y=1.
		if a.kind==0: a.rotation.y=-1.22
	env.adjustment_saturation=1.08
	print("CAPTURE ",g.game_state," ",g.arena_info.size())
	DirAccess.make_dir_recursive_absolute("res://.godot/park")
	for view in [
		["island",0,2210,1070,0,0,185],
		["gate",1,34,208,0,39,180],
		["centre",16,37,61,0,41,0],
		["rotunda",3,35,13,0,39,0],
		["lab",35,35,4,31,34.6,9],
		["rex",389,37,73,420,36,43],
		["scale",412,34,68,411,35,49],
		["compound",-310,47,54,-320,35,3],
		["raptors",-316,33.3,18,-320,33,13],
		["valley",-31,35,-470,-58,39,-513],
		["herd",24,34,-488,9,34,-508],
		["dock",1335,46,261,1210,10,195],
		["falls",-767,64,331,-780,71,231],
		["road",513,34,64,586,33,64],
		["aviary",-750,116,-196,-750,96,-280],
		["fossil",0,41.5,18.4,0,42.8,0],
		["night",0,34,207,0,39,180],
		["storm",0,34,206,0,39,180],
		["combat",414,34,58,414,35,45]]:
		env.fog_density=.00004 if view[0]=="island" else .00155
		if view[0] in ["night","storm"]:
			director.time=director.climate.DAY_SECONDS*(.5 if view[0]=="night" else .17)
			director.weather()
		cam.position=Vector3(view[1],view[2],view[3])
		cam.look_at(Vector3(view[4],view[5],view[6]))
		if view[0]=="combat":
			director.time=15
			director.weather()
			var rex=director.animals[0]
			g.player.position=rex.position+Vector3(0,.3,13)
			g.player.rotation=Vector3.ZERO
			rex.rotation.y=.12
			rex.target=g.player
			rex.goal=g.player.position
			rex.think=.6
			director.set_physics_process(true)
			g.camera.make_current()
			for i in 12: await physics_frame
			g.camera.look_at(rex.position+Vector3.UP*3.5)
			g._rifle_shot()
			await RenderingServer.frame_post_draw
		else:
			for i in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/park/"+view[0]+".jpg",.93)
		print(view[0])
	quit()
