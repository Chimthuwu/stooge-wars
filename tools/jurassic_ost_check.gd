extends SceneTree
var g
var failed=0
var passed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("CHECK ", "PASS " if ok else "FAIL ",label)

func cue():
	return g.arena_info.wildlife.get_node("IslandOst")

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	var mp=g.mp
	mp.park_survival=false
	mp.park_grapple=false
	mp.bot_count=0
	g._set_arena(MapCatalog.JURASSIC)
	await g._start_match()
	g.game_state="paused"
	var d=g.arena_info.wildlife
	var o=cue()
	var terrain=g.arena_info.terrain
	var spots={"gate":[0,200],"centre":[0,0],"compound":[-320,0],"paddock":[420,-65],
		"dock":[1180,200],"falls":[-780,280],"aviary":[-750,-280],"lake":[-80,-665],
		"roads":[300,400]}
	var zone_index={"gate":0,"centre":1,"compound":2,"paddock":3,
		"dock":4,"falls":5,"aviary":6,"lake":7}
	for key in zone_index:
		var p=spots[key]
		g.player.position=Vector3(p[0],terrain.y(p[0],p[1])+2.0,p[1])
		d.time=d.climate.DAY_SECONDS*.06
		check(o._cue()==o.ZONES[zone_index[key]].day,"day cue "+key)
	var here=Vector3(300,terrain.y(300,400)+2.0,400)
	g.player.position=here
	d.time=d.climate.DAY_SECONDS*.06
	check(o._cue()==o.OPENING,"open road by day is the opening titles")
	d.time=d.climate.DAY_SECONDS*.30
	check(o._cue()==o.LANE,"open road by night remembers petticoat lane")
	d.time=d.climate.DAY_SECONDS*.65
	check(o._cue()==o.RESCUE,"the storm takes the rescue finale")
	g.player.position=Vector3(0,terrain.y(0,0)+2.0,0)
	d.time=d.climate.DAY_SECONDS*.06
	check(o._cue()==o.THEME,"the visitor centre keeps the theme")
	mp.match_over=true
	check(o._cue()==o.OVER_CUE,"the end credits after the match")
	mp.match_over=false
	d.time=d.climate.DAY_SECONDS*.30
	g.player.position=Vector3(-322,terrain.y(-322,9)+2.0,9)
	mp.park_survival=true
	check(o._cue()==o.HUNT_CUE,"survival night stalked by raptors")
	mp.park_survival=false
	d.time=d.climate.DAY_SECONDS*.06
	g.player.position=Vector3(418,terrain.y(418,-60)+2.0,-60)
	check(o._cue()==o.INCIDENT,"rex country in daylight")
	# The held cue really reaches the music system.
	g.player.position=here
	o.decide()
	check(o.pending==o.OPENING and o.current==0,"a new cue waits before it takes over")
	o.pending_wait=o.HOLD
	o.decide()
	check(o.current==o.OPENING and g.music.cues==PackedStringArray(["res://music/jurassic/jp01.mp3"]),"the island takes the music over")
	check(g.music.speaker==null or g.music.speaker.playing,"the score is playing")
	g._set_arena(MapCatalog.BRIDGEWORKS)
	await process_frame
	await process_frame
	check(not is_instance_valid(o) and g.music.cues.is_empty(),"leaving the island gives the shuffle back")
	print("RESULT jurassic_ost_check passed=",passed," failed=",failed)
	quit(1 if failed else 0)
