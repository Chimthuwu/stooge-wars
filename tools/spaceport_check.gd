extends SceneTree
var game
func _initialize():
 game=load("res://Main.tscn").instantiate()
 root.add_child(game)
 run.call_deferred()
func run():
 while game.warming or game.game_state != "title": await process_frame
 game.arena_choice=MapCatalog.DUSTBOWL
 game._build_arena()
 await physics_frame
 var crowd=game.arena_root.get_node("PortCivilians")
 var signs=game.arena_root.find_children("BarSign*","Label3D",true,false)
 print("PORT people=",crowd.people.size()," bars=",signs.size())
 var failures := 0
 for s in signs:
  print("BAR ",s.text," ",s.position)
  var center: Vector3 = s.position - Vector3(0,3.0,4.04)
  var space = game.get_world_3d().direct_space_state
  for dir in [-1.0,1.0]:
   var q = PhysicsRayQueryParameters3D.create(center + Vector3(0,1.0,dir*5.2), center + Vector3(0,1.0,dir*2.8), 1)
   var hit = space.intersect_ray(q)
   if not hit.is_empty():
    print("FAIL doorway blocked ",s.text," ",dir," ",hit.position)
    failures += 1
   var floor_query = PhysicsRayQueryParameters3D.create(center + Vector3(0,3,dir*4.8), center + Vector3(0,-3,dir*4.8), 1)
   var floor_hit = space.intersect_ray(floor_query)
   if floor_hit.is_empty() or absf(floor_hit.position.y - center.y) > 0.7:
    print("FAIL doorway step ",s.text," ",dir," ",floor_hit)
    failures += 1
 for person in crowd.people:
  if person.role == "sit":
   print("SEAT ",person.position," top=",person.seat_height)
 if signs.size()!=3 or crowd.people.size()!=25: failures += 1
 print("RESULT spaceport_check failed=", failures)
 quit(1 if failures else 0)
