extends SceneTree
var g
var failed=0
var passed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("CHECK ", "PASS " if ok else "FAIL ",label)

func press_f5():
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F5
	key.keycode = KEY_F5
	key.pressed = true
	root.push_input(key)
	key = key.duplicate()
	key.pressed = false
	root.push_input(key)

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	check(g.settings.bindings.get("third_person")==["k",KEY_F5],"F5 is the third person default")
	check(InputMap.has_action("third_person"),"the action is in the InputMap")
	var found_f5=false
	for event in InputMap.action_get_events("third_person"):
		if event is InputEventKey and event.physical_keycode==KEY_F5: found_f5=true
	check(found_f5,"F5 reaches the InputMap")
	g.mp.bot_count=0
	await g._start_match()
	for i in 30: await process_frame
	check(not g.third_person and absf(g.camera.position.z)<0.05,"first person to start")
	press_f5()
	for i in 5: await process_frame
	check(g.third_person,"F5 enters third person")
	for i in 60: await process_frame
	check(g.camera.position.z>2.0,"the camera pulled back behind you")
	check(is_instance_valid(g.tp_body) and g.tp_body.visible,"your own fighter is shown")
	check(g.tp_body.global_position.distance_to(g.player.global_position)<0.15,"your fighter stands where you stand")
	check(not g.viewmodel_container.visible,"the first person gun is put away")
	press_f5()
	for i in 5: await process_frame
	check(not g.third_person,"F5 again returns to first person")
	check(absf(g.camera.position.z)<0.05 and absf(g.camera.position.y-g.STAND_EYE)<0.05,"the camera is back at your eye")
	for i in 10: await process_frame
	check(not g.tp_body.visible and g.viewmodel_container.visible,"body hidden and gun back in hand")
	g._set_arena(MapCatalog.JURASSIC)
	await process_frame
	g.player.position=Vector3(0,g.arena_info.terrain.y(0,0)+2.0,0)
	var day=g.arena_info.wildlife.climate.DAY_SECONDS
	check(day>=600.0,"the island day lasts ten minutes")
	var rain=0
	for i in 200:
		rain+=1 if g.arena_info.wildlife.climate.sample(day*i/200.0).z>0.5 else 0
	check(rain>15,"rain holds for over a minute of the day")
	print("RESULT third_person_check passed=",passed," failed=",failed)
	quit(1 if failed else 0)
