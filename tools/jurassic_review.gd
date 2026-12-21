extends SceneTree
var g

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func capture(label):
	for i in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/review/"+label+".jpg",.93)
	print(label)

func run():
	DirAccess.make_dir_recursive_absolute("res://.godot/review")
	await process_frame
	await process_frame
	while g.warming: await process_frame
	g.mp.park_survival=true
	g.mp.park_grapple=false
	g.settings.park_role=2
	g.screen.pending_map=MapCatalog.JURASSIC
	g.screen.open("play")
	await capture("setup")
	await g._start_match()
	for i in 20: await physics_frame
	var d=g.arena_info.wildlife
	d.set_physics_process(false)
	d.rescue.request("camp")
	d.time=90.
	d.weather()
	g.camera.look_at(g.player.position+Vector3(0,.35,-2.3))
	await capture("camp")
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.far=7000
	cam.fov=67
	for c in g.find_children("*","CanvasLayer",true,false): c.visible=false
	for view in [
		["day",0,34,206,0,39,180,0],
		["dusk",0,34,206,0,39,180,.25],
		["night",0,34,206,0,39,180,.5],
		["dawn",0,34,206,0,39,180,.75],
		["rain",0,34,206,0,39,180,.16],
		["centre",16,37,61,0,41,0,0],
		["rex",389,37,73,420,36,43,0],
		["north",552,40,-63,549,36,-103,0],
		["tour",-14,36,60,-29,36,42,0],
		["bunker",-51,35,49,-56,34,29,0],
		["meadow",88,41,-464,76,36,-507,0],
		["compound",-320,38,49,-318,35,9,0]]:
		cam.position=Vector3(view[1],view[2],view[3])
		cam.look_at(Vector3(view[4],view[5],view[6]))
		d.time=d.climate.DAY_SECONDS*view[7]
		g.player.position=cam.position
		d.weather()
		if view[0]=="rain":
			for i in 60: await physics_frame
		await capture(view[0])
	quit()
