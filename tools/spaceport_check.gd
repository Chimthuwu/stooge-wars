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
 for s in signs: print("BAR ",s.text," ",s.position)
 for person in crowd.people:
  if person.role == "sit":
   print("SEAT ",person.position," top=",person.seat_height)
 if signs.size()!=3 or crowd.people.size()!=12: quit(1)
 else: quit(0)
