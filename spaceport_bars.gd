extends RefCounted
# Three compact bars are placed on cleared town lots by Dustbowl's own route-aware planner.
const Civilians = preload("res://civilians.gd")
const Life = preload("res://vice_life.gd")
const NAMES = ["THE RUSTED COMET", "LAST STOP", "THE SAND RAT"]

static func build(site, center: Vector3, index: int, crowd: Node3D) -> void:
 var names: Array = NAMES
 var floor_y: float = center.y
 var plaster := Color(0.64, 0.47, 0.32)
 var metal := Color(0.31, 0.18, 0.11)
 var wood := Color(0.35, 0.19, 0.10)
 var dark := Color(0.12, 0.09, 0.08)
 var lamp := Color(1.0, 0.66, 0.32)
 var p = func(offset: Vector3, size: Vector3, color: Color, solid := true, material := "concrete"):
  site.box(material, center + offset, size, color, solid)
 # 7 by 8 metres, with a 2.4 metre entrance and an accessible rear exit.
 p.call(Vector3(0,-0.16,0), Vector3(7,0.32,8), plaster)
 for x in [-3.35,3.35]:
  p.call(Vector3(x,1.7,0), Vector3(0.3,3.4,8), plaster)
 for z in [-3.85,3.85]:
  for x in [-2.4,2.4]:
   p.call(Vector3(x,1.7,z), Vector3(2.2,3.4,0.3), plaster)
  p.call(Vector3(0,3.05,z), Vector3(2.5,0.7,0.3), plaster)
 p.call(Vector3(0,3.52,0), Vector3(7.2,0.24,8.2), metal, true, "metal")
 # Counter, shelving, bottles, stools and a small kitchen at the back.
 p.call(Vector3(-1.1,0.55,-0.4), Vector3(0.9,1.1,4.8), wood, true, "metal")
 p.call(Vector3(-2.85,1.65,-0.5), Vector3(0.5,0.12,4.5), wood, false, "metal")
 for i in 9:
  p.call(Vector3(-2.85,1.9,-2.4+i*0.46), Vector3(0.12,0.35,0.12), [Color(0.25,0.45,0.30),Color(0.5,0.27,0.12),Color(0.35,0.42,0.48)][i%3], false, "metal")
 p.call(Vector3(-2.65,0.6,-3.2), Vector3(1.0,1.2,0.9), metal, true, "metal")
 p.call(Vector3(2.6,0.52,-2.65), Vector3(1.0,1.04,1.0), dark, true, "metal")
 # Each establishment keeps its own equipment and decoration.
 if index == 0:
  # A salvaged flight console and a lit star chart above the counter.
  p.call(Vector3(2.95,1.65,-0.7), Vector3(0.18,1.0,2.8), metal, false, "metal")
  for n in 6:
   p.call(Vector3(2.83,1.65,-1.8+n*0.43), Vector3(0.05,0.12,0.18), lamp, false, "lamp")
  p.call(Vector3(-2.8,2.55,1.8), Vector3(0.15,0.7,1.6), Color(0.18,0.27,0.31), false, "metal")
 elif index == 1:
  # A compact kitchen with a hood, stove, and warm lanterns.
  p.call(Vector3(2.65,0.6,-3.2), Vector3(1.1,1.2,0.7), metal, true, "metal")
  p.call(Vector3(2.65,2.25,-3.3), Vector3(1.3,0.45,0.6), dark, false, "metal")
  for z in [-1.6,0.0,1.6]:
   p.call(Vector3(2.8,2.6,z), Vector3(0.4,0.7,0.4), lamp, false, "lamp")
 else:
  # The old jukebox and a scarred gambling table occupy the far wall.
  p.call(Vector3(2.75,0.85,-2.6), Vector3(0.7,1.7,0.8), metal, true, "metal")
  p.call(Vector3(2.36,1.05,-2.6), Vector3(0.08,0.7,0.5), lamp, false, "lamp")
  p.call(Vector3(2.35,0.46,0.9), Vector3(1.4,0.9,1.6), wood, true, "metal")
  for z in [0.55,1.15]:
   p.call(Vector3(2.3,0.94,z), Vector3(0.25,0.05,0.25), dark, false, "metal")
 var rng := RandomNumberGenerator.new()
 rng.seed = 4250 + index
 crowd.add("work", Life._look(rng, false, false), center + Vector3(-2.1,0,-0.4), -PI/2)
 for i in 3:
  var stool := center + Vector3(0.1,0.48,-1.7+i*1.25)
  p.call(Vector3(0.1,0.24,-1.7+i*1.25),Vector3(0.35,0.48,0.35),metal,false,"metal")
  p.call(Vector3(0.1,0.50,-1.7+i*1.25),Vector3(0.6,0.12,0.6),wood,false,"metal")
  crowd.sit(Life._look(rng, i == 1, false), stool + Vector3.UP*0.08, PI/2, true)
 site.light(center + Vector3(0,2.8,0), lamp, 8.5)
 for i in 3:
  p.call(Vector3(-2.3+i*2.3,3.28,0.1), Vector3(0.5,0.15,0.5), lamp, false,"lamp")
 var sign := Label3D.new()
 sign.name = "BarSign%d" % index
 sign.text = names[index]
 sign.font_size = 48
 sign.pixel_size = 0.01
 sign.modulate = Color(1.0,0.8,0.48)
 sign.position = center + Vector3(0,3.0,4.04)
 site.root.add_child(sign)
 # The first two buildings have shaded exterior seating, the third salvaged machinery.
 if index < 2:
  p.call(Vector3(0,2.75,4.8), Vector3(6.4,0.1,1.8), Color(0.53,0.32,0.20),false,"metal")
 else:
  p.call(Vector3(2.3,0.65,3.2), Vector3(1.1,1.3,0.65),metal,true,"metal")
