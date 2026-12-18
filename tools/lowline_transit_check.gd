extends SceneTree
# Natural input boards and leaves the Lowline shuttle. The player starts on its platform.
var game: Node
var fail := 0
func check(ok: bool, text: String) -> void:
 print("CHECK ", "PASS " if ok else "FAIL ", text)
 if not ok: fail += 1
func _initialize() -> void:
 game=load("res://Main.tscn").instantiate()
 root.add_child(game)
 run.call_deferred()
func run() -> void:
 while game.warming or game.game_state != "title": await process_frame
 game.arena_choice=MapCatalog.LOWLINE
 game.mp.bot_count=0
 game._build_arena()
 game._start_match()
 game.game_state="playing"
 var metro=game.arena_root.get_node("LowlineMetro")
 for i in 2: await physics_frame
 check(metro.doors.size()==2 and is_instance_valid(metro.doors[0].mesh),"moving door meshes survive batching")
 game.mp.match_clock=2.0
 game.player.global_position=Vector3(45,-5.9,-97)
 game.player.velocity=Vector3.ZERO
 game.player.rotation.y=0.0
 game.camera.rotation=Vector3.ZERO
 for i in 20: await physics_frame
 Input.action_press("move_forward")
 for i in 50: await physics_frame
 Input.action_release("move_forward")
 var local: Vector3=game.player.global_position-metro.carriage.global_position
 check(absf(local.x)<9.0 and absf(local.z)<2.7,"player walks through the open train door (%s)" % local)
 for i in 1250: await physics_frame
 local=game.player.global_position-metro.carriage.global_position
 check(metro.carriage.position.x>95 and absf(local.x)<9 and absf(local.z)<3 and local.y<3.3,"train carries the player to the east stop (%s)" % local)
 game.player.rotation.y=PI
 for i in 30: await physics_frame
 Input.action_press("move_forward")
 for i in 55: await physics_frame
 Input.action_release("move_forward")
 check(game.player.global_position.z>-100.0 and game.player.global_position.y>-7.0,"player leaves onto the east platform (%s)" % game.player.global_position)
 game.arena_choice=MapCatalog.BRIDGEWORKS
 game._build_arena()
 await physics_frame
 check(not is_instance_valid(metro),"metro is freed when changing maps")
 print("RESULT lowline_transit failed=",fail)
 quit(1 if fail else 0)
