extends Node
# Launch with -- --astra-playtest to replay the controller trace in the Windows export.
var game
var ticks := 0
var index := 0
var captures := 0
var w
var began := 0
var folder := ""
var jobs := []
var active := false
var grounded := false

var report: FileAccess

func _ready() -> void:
	game = get_parent()
	folder = OS.get_user_data_dir().path_join("astra-replay")
	DirAccess.make_dir_recursive_absolute(folder)
	report = FileAccess.open(folder.path_join("run.txt"), FileAccess.WRITE)
	_record(OS.get_executable_path())

func _record(line: String) -> void:
	report.store_line(line)
	report.flush()
	print(line)

func _physics_process(_dt: float) -> void:
	if game.warming or (not active and game.game_state != "title"):
		return
	if not active:
		active = true
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
		game._start_match()
		return
	if game.game_state != "playing":
		return
	if not w:
		w = game.sky_world
		_record(str("ASTRA city confirmed ",w.districts.sites.size()," districts; user data ",OS.get_user_data_dir()," deck ",FileAccess.file_exists("res://ut99_imported/dm_deck16/deck16_arena.json")))
		var pad: Vector3 = w.special_platforms[4][1]
		for side in [-1,1]:
			jobs.append([pad+Vector3(0,0.3,8),Vector3(side*4.32,0.9,13.31)+pad,"jump"])
		jobs.append([pad+Vector3(0,0.4,4),pad+Vector3(0,12,-14),"canopy"])
		var sample = w.Highways.sample(w.Highways.loops[0],80.0)
		var road := Vector3(sample.at.x,553,sample.at.y)
		jobs.append([road,road+Vector3(sample.dir.x*22,-4,sample.dir.y*22),"herd"])
		jobs.append([pad+Vector3(17,40,0),pad+Vector3(17,200,-1),"up"])
		jobs.append([pad+Vector3(19,85,0),pad+Vector3(19,-200,-1),"fall"])
	var job: Array = jobs[index]
	var player: CharacterBody3D = game.player
	if ticks == 0:
		began = Time.get_ticks_msec()
		grounded = false
		player.position = job[0]
		player.velocity = Vector3.DOWN*42 if job[2]=="fall" else Vector3.ZERO
		var d: Vector3 = job[1]-job[0]
		player.rotation.y = atan2(-d.x,-d.z)
		game.camera.rotation.x = asin(d.normalized().y)
		w.enter(1 if index < 4 else 0)
	if job[2]=="jump":
		if ticks==34:
			Input.action_press("move_forward")
			Input.action_press("jump")
		if ticks==37:
			Input.action_release("jump")
		if ticks==62:
			Input.action_release("move_forward")
		if ticks>53 and player.is_on_floor() and player.position.distance_to(job[1])<2.6:
			grounded = true
	if ticks%4==0 and DisplayServer.get_name()!="headless":
		var img := get_viewport().get_texture().get_image()
		img.resize(768,432)
		img.save_jpg(folder.path_join("play%04d.jpg"%captures),0.88)
		captures+=1
	ticks+=1
	if ticks==96:
		_record(str("ASTRA ",job[2]," landed=",grounded," end=",player.position," biome=",w.biome," 96 ticks ms=",Time.get_ticks_msec()-began))
		ticks=0
		index+=1
		if index==jobs.size():
			get_tree().quit()
			return
	return
