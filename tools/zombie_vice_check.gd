extends SceneTree
var g
var failures=0

func check(value,label):
	print("CHECK ","PASS " if value else "FAIL ",label)
	if not value: failures+=1

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	var z=g.zombie
	check(z.Maps.enabled_ids()==["vice_district"],"only approved provider")
	g.screen.open_named("zombie")
	var enter=g.screen.find_child("enter_outbreak",true,false)
	check(enter and not enter.disabled,"outbreak setup allows entry")
	enter.pressed.emit()
	while g.loading_match: await process_frame
	for i in 6: await physics_frame
	check(z.active and g.arena_choice==MapCatalog.VICE_DISTRICT and not g.invasion.active and g.mp.bots.is_empty(),"standalone Vice")
	print("ENTRIES ",z.entries.size()," ACTORS ",z.actors.size()," CIVILIANS ",z.civilians.size())
	check(z.used.size()>=3,"multiple sides")
	check(z.conversions.size()>=1 and not z.civilians[0].person.visible,"converted civilians")
	var a=z.actors.values().back()
	g.player.position=a.position+Vector3.RIGHT*4
	g._share_shot(0)
	check(a.state=="INVESTIGATE","gunshot")
	g.player.position=a.position+Vector3.RIGHT*1.3
	a.think=0.
	var hp=g.health
	a.step(.01)
	check(a.windup>0 and g.health==hp,"bite telegraphed")
	a.step(.4)
	check(g.health<hp,"bite deals damage")
	var initial=z.serial
	for i in 610:
		if i%50==0: z.actors.values().front().civilian_hurt(999,Vector3.ZERO)
		z.tick(.1)
		if i%10==0: await physics_frame
	check(z.elapsed>=60 and z.serial>initial+12 and z.actors.size()<=z.rules.cap and not "phase" in z,"continuous pressure and replenishment")
	g._player_damage(999)
	check(z.local_infected() and not g.viewmodel_container.visible,"playable infection")
	z.cooldown.clear()
	g._fire_selected()
	check(z.cooldown.has(g.mp.me()),"melee input")
	var packet=JSON.parse_string(JSON.stringify(z.snapshot()))
	check(JSON.stringify(packet).length()<4096,"relay limit")
	g.mp.host_id=1
	g.mp.my_id=2
	packet.from=1
	z.infected.clear()
	g.mp._receive(packet)
	check(z.infected.has(1) and not z.local_infected() and g.mp.hostile(1,2),"client mirrors infection")
	g.mp.host_id=0
	g.mp.my_id=0
	check(z.survivors() and not g.mp.match_over,"civilians keep infected solo playable")
	for i in z.civilians.size(): z.turn_civilian(i)
	z.tick(.1)
	check(g.mp.match_over and g.game_state=="finished" and z.overrun,"last survivor ends outbreak")
	g._play_again()
	while g.loading_match: await process_frame
	await physics_frame
	check(z.active and not z.local_infected() and not g.mp.match_over,"clean rematch")
	g.end_match_now()
	check(g.mp.match_over and not z.overrun,"manual ending")
	g._go_to_menu()
	await process_frame
	check(not z.active and not g.mp.zombie and z.actors.is_empty(),"cleanup")
	print("RESULT zombie_vice_check failed=",failures)
	quit(int(failures>0))
