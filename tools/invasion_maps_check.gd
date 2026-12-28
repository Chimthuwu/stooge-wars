extends SceneTree
# Exercise menu, restarts and natural pursuit. A lost straggler fails the wave.
var g
var failed := 0

func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failed += 1

func _initialize():
	run.call_deferred()

func run():
	g = load("res://Main.tscn").instantiate()
	root.add_child(g)
	while g.warming or g.game_state != "title": await process_frame
	await process_frame
	g.menu_city = false
	if "--siege" in OS.get_cmdline_user_args():
		await siege()
		return
	var inv: InvasionDirector = g.invasion
	for id in InvasionDirector.MAPS:
		if OS.has_environment("ONLY") and int(OS.get_environment("ONLY")) != id:
			continue
		var label := MapCatalog.name_of(id)
		g.mp.bot_count = 3
		g.mp.set_rules(0,0,true,false)
		g.screen.open("swarms")   # SINGLEPLAYER > SWARMS
		if id == MapCatalog.BAYOU:
			# The menu now launches the merged outbreak. Exercise the original
			# Bayou director through its retained solo route.
			g.screen.find_child("HOGPOCALYPSE",true,false).pressed.emit()
			g.screen.find_child("hog_world", true, false).pressed.emit()
			check(g.screen.page == "zombie" and g.screen.zombie_map_id == "hogpocalypse", "merged outbreak picker")
			g.screen._start_invasion(id)
		else:
			g.screen.find_child("INVASION",true,false).pressed.emit()
			check(g.screen.page == "invasion", label+" picker")
			g.screen.find_child("inv_%s" % id,true,false).pressed.emit()
		for i in 600:
			await physics_frame
			if inv.active: break
		check(inv.active and g.arena_choice == id and g.mp.bots.is_empty(), label+" started solo")
		if not inv.active: break
		var count: int = g.arena_info.nav_nodes.size()
		var walked: int = count     # the map's own graph, without the swarm's wading ways
		for lane: Array in g.arena_info.get("wade", []):
			count += lane.size()
		g.game_state = "paused"
		g.screen.open("pause")
		var controls: Node = g.screen.find_child("match_controls",true,false)
		check(controls != null, label+" offers match controls for the weather")
		if controls:
			controls.pressed.emit()
			await process_frame
		check(g.screen.find_child("match_weather_forward",true,false) != null and not g.screen.find_child("match_bots_forward",true,false), label+" offers the weather and hides arena controls")
		g.screen.open("pause")
		await process_frame
		g.screen.find_child("restart_match",true,false).pressed.emit()
		for i in 60:
			await physics_frame
			if inv.active and g.game_state == "playing": break
		check(inv.active and inv.nodes.size() == count and count > 0 and inv.wave == 0, label+" restart")
		# Reproduce the blocked approaches found during the first pursuit runs.
		var holds := {MapCatalog.YARD:Vector3(-39,0.25,-44), MapCatalog.FOUNDRY:Vector3(5,0.25,-36), MapCatalog.DUSTBOWL:Vector3(118,0.25,26)}
		if holds.has(id):
			g.player.position = holds[id]
		inv.phase_left = 0.1
		print("START ",label," ",g.player.position," nodes ",count)
		for frame in 3600:
			await physics_frame
			g.health = 100
			if inv.phase == "break":
				print("clear time ",frame / 60.0)
				break
			for alien in inv.aliens:
				if not is_instance_valid(alien) or not alien.alive: continue
				if alien.position.distance_to(g.player.position) < 5 and inv.can_see(alien.position+Vector3.UP,g.player.position):
					alien.civilian_hurt(500, g.player.position)
				elif frame % 900 == 899:
					print("straggler ",alien.position," heading ",alien.route_to," goal ",inv.goal_node," player ",g.player.position)
		for alien in inv.aliens:
			if is_instance_valid(alien) and alien.alive:
				print("left standing ",alien.kind.id," ",alien.position," heading ",alien.route_to," sees player ",inv.can_see(alien.position+Vector3.UP,g.player.position))
		check(inv.phase=="break" and inv.kills==inv.wave_size(1), label+" reached player, kills %d of %d" % [inv.kills, inv.wave_size(1)])
		if id==MapCatalog.DUSTBOWL:
			var car = g.riding.manager.all()[0]
			g.player.position = car.safe_exit(0)
			g.riding.use()
			check(g.riding.riding(),"boarded a vehicle in Dustbowl")
		else:
			g.selected_weapon = 3
			g.aim_toggled = true
			g.aim_blend = 1
			g._update_scope()
			check(g.scoped,label+" scoped before down")
		g._player_damage(1000)
		for i in 50: await physics_frame
		check(inv.down and not g.scoped and not g.riding.riding() and g.camera.position.y<0.5,label+" down view and controls")
		inv.down_left=0.03
		for i in 5: await physics_frame
		check(not inv.down and g.health==100 and inv.grace>0,label+" protected respawn")
		inv.wave = 7
		inv._start_wave()
		var heavy: int = inv.wave_mix.filter(func(k): return inv.kind_of(k).get("heavy",false)).size()
		# Aliens: up to a quarter of the wave. Hogs: butchers, tuskers and one armoured rider.
		var count8: int = inv.wave_size(8)
		var want: int = mini(6, count8 / 8) + mini(5, count8 / 10) + 1 if inv.hogs() else mini(7, count8 / 4)
		check(heavy==want, label+" wave eight mix (%d heavy of %d)" % [heavy, count8])
		for kind in (inv.HogFolk.KINDS if inv.hogs() else InvasionDirector.KINDS):
			check(inv._spawn_spot(inv.kind_of(kind))!=Vector3.INF, label+" room for "+kind)
		g._go_to_menu()
		await physics_frame
		check(g.mp.bot_count==3 and not inv.active and g.arena_info.nav_nodes.size()==walked, label+" arena restored")
	print("RESULT invasion_maps failed=",failed)
	quit(1 if failed else 0)

# Reproduce the wave-six kraken bottleneck outside the motel. Hold the street
# and kill only visible attackers within eight metres. No steering or warps.
func siege():
	seed(271828)
	g.screen._start_invasion(MapCatalog.FOGBOUND)
	while not g.invasion.active: await physics_frame
	g.player.position = Vector3(0,0.2,68)
	var inv: InvasionDirector = g.invasion
	var seen := {}
	for wave in range(1,7):
		inv.phase_left = 0.05
		for frame in 4200:
			await physics_frame
			g.health = 100
			if inv.phase == "break" and inv.wave == wave: break
			for a in inv.aliens:
				if not is_instance_valid(a) or not a.alive: continue
				seen[a.kind.id] = true
				if a.position.distance_to(g.player.position)<8 and inv.can_see(a.position+Vector3.UP,g.player.position):
					a.civilian_hurt(9999,g.player.position)
				elif frame == 4199:
					print("Stranded ",a.kind.id," ",a.position," -> ",a.route_to)
		check(inv.phase=="break" and inv.wave==wave,"cleared wave %d" % wave)
		if failed: break
	check(seen.size()==InvasionDirector.KINDS.size() and inv.kills==99,"full roster reached the street")
	print("RESULT siege types=",seen.size()," kills=",inv.kills," failures=",failed)
	g._go_to_menu()
	quit(1 if failed else 0)
