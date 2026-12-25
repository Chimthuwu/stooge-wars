extends SceneTree
# The Zombie Apocalypse on Vice District, through the menu: the opening outbreak round the player, the
# imported zombies and their clips, noise, the telegraphed bite, the wave loop (wave, prep, a bigger
# wave), civilians bitten and turned (and kept out of the wave count), the wire, the end and the cleanup.
#   godot --headless --path . --script res://tools/zombie_vice_check.gd
var g
var failures=0
var passed=0

func check(value,label):
	print("CHECK ","PASS " if value else "FAIL ",label)
	if value: passed+=1
	else: failures+=1

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	var z=g.zombie
	var ids:Array=z.Maps.enabled_ids()
	check("vice_district" in ids and ids.size()>=8 and not "jurassic_island" in ids,"Vice and the other arenas offered, Jurassic left out")
	g.screen.open_named("zombie")
	var enter=g.screen.find_child("enter_outbreak",true,false)
	check(enter and not enter.disabled,"outbreak setup allows entry")
	enter.pressed.emit()
	while g.loading_match: await process_frame
	for i in 6: await physics_frame
	check(z.active and g.arena_choice==MapCatalog.VICE_DISTRICT and not g.invasion.active and g.mp.bots.is_empty(),"standalone Vice")
	print("ENTRIES ",z.entries.size()," ACTORS ",z.actors.size()," CIVILIANS ",z.civilians.size())
	check(z.entries.size()>=30,"entries span streets, metro, sewers and interiors")
	check(z.phase=="opening" and z.wave==1 and z.wave_total==z.wave_size(1),"the outbreak opens wave 1")
	# The opening: a ring of the dead round where you stand, none on top of you, from several sides.
	var me:Vector3=g.player.global_position
	var near:=INF
	var sides:={}
	for a in z.actors.values():
		if a.origin!="wave": continue
		var d:Vector3=a.global_position-me
		near=minf(near,Vector2(d.x,d.z).length())
		sides[posmod(roundi(atan2(d.z,d.x)/(PI/4.0)),8)]=true
	print("OPENING nearest %.1f m, %d of 8 sides" % [near,sides.size()])
	check(near>=12.0,"nobody spawns on top of you (nearest %.1f m)" % near)
	var open:={}
	for e in z.entries:
		var d:Vector3=e.position-z.rally
		if Vector2(d.x,d.z).length()>26.0 and Vector2(d.x,d.z).length()<60.0:
			open[posmod(roundi(atan2(d.z,d.x)/(PI/4.0)),8)]=true
	check(sides.size()>=mini(3,open.size()),"surrounded from %d sides of the %d with ground" % [sides.size(),open.size()])
	check(z.conversions.size()>=1 and not z.civilians[z.conversions[0]].person.visible,"civilians already turned")
	var a=z.actors.values().back()
	check(a.model!=null and a.anim!=null,"imported zombie model")
	if a.anim:
		for key in ["idle","walk","attack"]:
			var n:String=a.clips.get(key,"")
			check(n!="" and a.anim.has_animation(n),"clip "+key)
	# Noise draws them.
	for other in z.actors.values():
		if other!=a: other.position+=Vector3(0,0,400)    # out of the way of this test
	g.player.position=a.position+Vector3.RIGHT*4
	a.state="WANDER"
	g._share_shot(0)
	check(a.state=="INVESTIGATE","gunshot attracts")
	# The bite: wound up first, then it lands on the swing.
	# On open ground, so a wall never decides it.
	g.player.global_position=z.rally+Vector3.UP*0.1
	g.player.velocity=Vector3.ZERO
	for i in 20: await physics_frame
	var beside:=Vector3.RIGHT
	for k in 8:
		var way:=Vector3.RIGHT.rotated(Vector3.UP,TAU*k/8.0)
		if z.clear_walk(g.player.global_position,g.player.global_position+way*2.5):
			beside=way
			break
	var biter=z.create(77100,g.player.global_position+beside*1.0,"shambler","ambient")
	await physics_frame
	biter.state="CHASE"
	biter.memory=9.0
	biter.wait=0.0
	biter.think=0.
	var hp=g.health
	biter.step(.01)
	print("BITE state ",biter.state," gap ",biter.position.distance_to(g.player.global_position))
	check(biter.state=="ATTACK" and g.health==hp,"bite telegraphed")
	for i in 60:
		biter.step(.05)
		if g.health<hp: break
	check(g.health<hp,"the bite lands")
	biter.queue_free()
	z.actors.erase(77100)
	g.health=100
	# The wave loop: kill everything of wave 1 and the breath comes, then a bigger wave 2.
	z.phase_left=0.0
	z.tick(.1)
	check(z.phase=="wave","the wave starts after the opening")
	var guard:=0
	while z.phase=="wave" and guard<3000:
		guard+=1
		for b in z.actors.values():
			if b.alive and b.origin=="wave": b.civilian_hurt(9999,Vector3.ZERO)
		g.health=100
		z.tick(.1)
		if guard%20==0: await physics_frame
	check(z.phase=="prep" and z.wave_killed>=z.wave_total,"wave 1 cleared (%d killed)" % z.wave_killed)
	check(z.drops.size()>=1,"a supply drop between waves")
	z.phase_left=0.0
	z.tick(.1)
	check(z.phase=="wave" and z.wave==2 and z.wave_total>z.wave_size(1),"wave 2 is bigger (%d)" % z.wave_total)
	# Ambient and turned dead never hold a wave open.
	var amb=z.create(77001,me+Vector3(300,0,300),"shambler","ambient")
	var turned=z.create(77002,me+Vector3(-300,0,300),"shambler","converted")
	guard=0
	while z.phase=="wave" and guard<3000:
		guard+=1
		for b in z.actors.values():
			if b.alive and b.origin=="wave": b.civilian_hurt(9999,Vector3.ZERO)
		g.health=100
		z.tick(.1)
		if guard%20==0: await physics_frame
	check(z.phase=="prep","ambient and converted zombies do not stall the wave")
	if is_instance_valid(amb): amb.queue_free()
	if is_instance_valid(turned): turned.queue_free()
	z.actors.erase(77001)
	z.actors.erase(77002)
	# A civilian killed by a bite rises after a delay as a converted zombie.
	var index:=-1
	for i in z.civilians.size():
		if not i in z.conversions and z.civilians[i].person.alive and z.civilians[i].person.role!="commute":
			index=i
			break
	if index>=0:
		var eater=z.create(77010,z.civilians[index].person.global_position+Vector3.RIGHT,"shambler","ambient")
		var person=z.civilians[index].person
		for i in 20:
			z.bite(eater,-index-1,999,0.0)
			if not person.alive: break
		for i in 120:
			z.tick(.1)
		var rose:int=z.actors.values().filter(func(b): return b.origin=="converted").size()
		check(not person.alive and index in z.conversions and rose>=1,"a bitten civilian rises as a converted zombie")
	else:
		check(false,"a living civilian to bite")
	# Survivors stay human: dying is a normal death and respawn, never an infection.
	g._player_damage(999)
	z.tick(.1)
	check(g.health>0 and g.viewmodel_container.visible and not g.mp.match_over,"human respawn, no infection")
	check(z.lives_left<z.lives_total,"a death spends a life")
	var packet=JSON.parse_string(JSON.stringify(z.snapshot()))
	check(JSON.stringify(packet).length()<8192,"relay limit (%d bytes)" % JSON.stringify(packet).length())
	check(packet.has("zw") and not packet.has("zi"),"wave state on the wire, no infection field")
	g.mp.host_id=1
	g.mp.my_id=2
	packet.from=1
	g.mp._receive(packet)
	check(g.mp.hostile(1,2) and z.actors.size()>=1,"client mirrors horde")
	g.mp.host_id=0
	g.mp.my_id=0
	check(z.survivors() and not z.lost(),"living survivors keep the round going")
	z.lives_left=-1
	z._fallen_base=-999
	z.tick(.1)
	check(g.mp.match_over and g.game_state=="finished" and z.overrun,"no lives left ends the outbreak")
	g._play_again()
	while g.loading_match: await process_frame
	await physics_frame
	check(z.active and g.health>0 and not g.mp.match_over and z.wave==1 and z.phase=="opening","clean rematch")
	g.end_match_now()
	check(g.mp.match_over and not z.overrun,"manual ending")
	g._go_to_menu()
	await process_frame
	check(not z.active and not g.mp.zombie and z.actors.is_empty() and z.drops.is_empty(),"cleanup")
	if OS.get_environment("FORCE_FAIL")=="1": check(false,"forced failure")
	print("RESULT zombie_vice_check passed=",passed," failed=",failures)
	quit(int(failures>0))
