extends SceneTree
# Exercise the driver's bound controls through the real game on both hulls.
var game: Node
var failed := 0
func check(ok: bool, label: String) -> void:
 print("CHECK ", "PASS " if ok else "FAIL ", label)
 if not ok: failed += 1
func _initialize() -> void:
 game=load("res://Main.tscn").instantiate()
 root.add_child(game)
 run.call_deferred()
func frames(n: int) -> void:
 for i in n: await physics_frame
func run() -> void:
 while game.warming or game.game_state != "title": await process_frame
 game.arena_choice=MapCatalog.QUARRY
 game.mp.bot_count=0
 game.mp.set_rules(0,0,true,false)
 game._build_arena()
 game.mp.refresh()
 game._start_match()
 game.game_state="playing"
 await frames(40)
 for kind in ["car", "bike"]:
  var vehicle = game.riding.manager.all().filter(func(v): return v.kind == kind)[0]
  vehicle.revive(Transform3D(Basis.IDENTITY, Vector3(0,25,0)))
  game.riding.manager.occupy(vehicle.vid,0,game.mp.me())
  game.riding._board(vehicle,0)
  await frames(10)
  var from: float=vehicle.global_position.y
  Input.action_press("alt_fire")
  Input.action_press("jump")
  await frames(90)
  check(vehicle.flying and vehicle.global_position.y>from+4.0, kind+" ascends using right-click and jump")
  Input.action_release("jump")
  Input.action_press("crouch")
  await frames(40)
  check(vehicle.velocity.y < -1.0, kind+" descends using crouch")
  Input.action_press("jump")
  await frames(20)
  check(vehicle.drifting and vehicle.flying, kind+" drifts using both altitude keys")
  Input.action_release("alt_fire")
  Input.action_release("jump")
  Input.action_release("crouch")
  game.riding.leave_now()
  await frames(4)
 print("RESULT flight_controls failed=",failed)
 quit(1 if failed else 0)
