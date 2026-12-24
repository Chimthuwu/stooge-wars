extends RefCounted
# Three intimate cantinas placed on cleared town lots by Dustbowl's own route-aware planner.
# Each is 7 by 8 metres with a 2.4 m front door and a rear service exit, a counter with bartender,
# recessed booths, hanging lamps, old electronics, an exterior smoking porch and service clutter.
const Civilians = preload("res://civilians.gd")
const Life = preload("res://vice_life.gd")
const NAMES = ["THE RUSTED COMET", "LAST STOP", "THE SAND RAT"]

static func build(site, center: Vector3, index: int, crowd: Node3D) -> void:
 var names: Array = NAMES
 var plaster := Color(0.64, 0.47, 0.32)
 var plaster_dark := Color(0.48, 0.34, 0.24)
 var metal := Color(0.31, 0.18, 0.11)
 var wood := Color(0.35, 0.19, 0.10)
 var wood_light := Color(0.52, 0.36, 0.22)
 var dark := Color(0.12, 0.09, 0.08)
 var cloth := [Color(0.58, 0.26, 0.20), Color(0.32, 0.42, 0.39), Color(0.68, 0.54, 0.34)]
 var canvas: Color = cloth[index % 3]
 var lamp := Color(1.0, 0.66, 0.32)
 var cyan := Color(0.35, 0.75, 0.85)
 var steel := Color(0.32, 0.34, 0.34)
 var p = func(offset: Vector3, size: Vector3, color: Color, solid := true, material := "concrete", yaw := 0.0):
  var b := Basis(Vector3.UP, yaw)
  site.geo.box(material, center + offset, size, color, b)
  if solid:
   site.solid(center + offset, size, b)
 # Floor, thickened exterior walls and recessed ceiling slab.
 p.call(Vector3(0, -0.16, 0), Vector3(7.2, 0.32, 8.2), plaster_dark)
 for x in [-3.35, 3.35]:
  p.call(Vector3(x, 1.7, 0), Vector3(0.32, 3.4, 8), plaster)
 # Rear wall with its service door.
 p.call(Vector3(-2.45, 1.7, -3.9), Vector3(2.2, 3.4, 0.34), plaster)
 p.call(Vector3(2.45, 1.7, -3.9), Vector3(2.2, 3.4, 0.34), plaster)
 p.call(Vector3(0, 3.05, -3.9), Vector3(2.7, 0.7, 0.34), plaster)
 p.call(Vector3(0, 2.46, -3.9), Vector3(2.9, 0.14, 0.42), wood)
 # Front wall: side piers and a lintel leave a recessed sign band over the door.
 p.call(Vector3(-2.92, 1.7, 3.9), Vector3(1.25, 3.4, 0.34), plaster)
 p.call(Vector3(2.92, 1.7, 3.9), Vector3(1.25, 3.4, 0.34), plaster)
 p.call(Vector3(0, 2.54, 3.9), Vector3(2.6, 0.16, 0.34), plaster)
 p.call(Vector3(0, 2.46, 3.9), Vector3(2.9, 0.14, 0.42), wood)
 p.call(Vector3(0, 3.0, 3.86), Vector3(4.6, 0.82, 0.12), dark, false, "metal")
 p.call(Vector3(0, 3.56, 0), Vector3(7.5, 0.28, 8.4), metal)
 # Angled corner piers break up the rectangular plan.
 for sx in [-1.0, 1.0]:
  for sz in [-1.0, 1.0]:
   p.call(Vector3(sx * 2.92, 1.7, sz * 3.5), Vector3(0.62, 3.4, 0.62), plaster_dark, true, "concrete", 0.78)
 # Ceiling beams and a central soffit run along the room.
 for z in [-2.7, -0.9, 0.9, 2.7]:
  p.call(Vector3(0, 3.3, z), Vector3(7.0, 0.2, 0.24), wood, false)
 p.call(Vector3(0, 3.16, 0.9), Vector3(0.26, 0.34, 7.4), wood, false)
 p.call(Vector3(0, 3.4, 0), Vector3(6.9, 0.04, 7.9), Color(0.45, 0.36, 0.28), false)
 # Rounded bar counter on the west side with an angled return and brass foot rail.
 p.call(Vector3(-1.25, 0.55, -0.2), Vector3(0.92, 1.1, 4.5), wood)
 p.call(Vector3(-1.25, 1.12, -0.2), Vector3(1.08, 0.09, 4.7), wood_light)
 p.call(Vector3(-0.72, 0.55, -2.55), Vector3(0.72, 1.1, 0.72), wood, true, "metal", 0.78)
 p.call(Vector3(-0.72, 1.12, -2.55), Vector3(0.84, 0.09, 0.84), wood_light, true, "metal", 0.78)
 for z in range(-2, 3):
  p.call(Vector3(-0.82, 0.9, z * 1.0 - 0.3), Vector3(0.05, 0.3, 0.9), metal, false, "metal")
 p.call(Vector3(-0.76, 0.2, -0.2), Vector3(0.06, 0.06, 4.4), Color(0.62, 0.48, 0.2), false, "metal")
 for z in [-1.9, -0.6, 0.7, 1.9]:
  p.call(Vector3(-0.3, 0.26, z), Vector3(0.34, 0.5, 0.34), metal, false, "metal")
  p.call(Vector3(-0.3, 0.51, z), Vector3(0.58, 0.11, 0.58), wood, false, "metal")
 # Back bar: shelves, bottles, mirror panel, lit sign strip and an old terminal.
 p.call(Vector3(-2.9, 1.65, -0.2), Vector3(0.5, 0.12, 4.6), wood, false, "metal")
 p.call(Vector3(-2.92, 2.85, -0.2), Vector3(0.12, 2.2, 4.5), Color(0.14, 0.2, 0.23), false, "metal")
 for i in 11:
  var bottle: Color = [Color(0.25, 0.45, 0.30), Color(0.5, 0.27, 0.12), Color(0.35, 0.42, 0.48), Color(0.55, 0.4, 0.16)][i % 4]
  p.call(Vector3(-2.82, 1.93, -2.35 + i * 0.42), Vector3(0.13, 0.38, 0.13), bottle, false, "metal")
  if i % 3 == 0:
   p.call(Vector3(-2.82, 2.42, -2.35 + i * 0.42), Vector3(0.1, 0.28, 0.1), bottle.lightened(0.15), false, "metal")
 p.call(Vector3(-2.84, 3.0, -0.2), Vector3(0.06, 0.1, 4.2), lamp, false, "lamp")
 p.call(Vector3(-2.86, 0.95, -2.7), Vector3(0.42, 0.9, 1.0), metal, false, "metal")
 p.call(Vector3(-2.62, 1.2, -2.7), Vector3(0.1, 0.52, 0.72), dark, false, "metal")
 p.call(Vector3(-2.56, 1.24, -2.7), Vector3(0.04, 0.38, 0.56), cyan, false, "lamp")
 p.call(Vector3(-2.6, 0.74, -0.9), Vector3(0.34, 0.22, 0.5), dark, false, "metal")
 for k in 4:
  p.call(Vector3(-2.54, 0.82, -1.06 + k * 0.1), Vector3(0.04, 0.06, 0.06), lamp, false, "lamp")
 # Recessed booths on the east wall: high backs, bench seats, tables and wall lamps.
 for bz in [-1.85, 1.75]:
  p.call(Vector3(3.05, 1.25, bz), Vector3(0.3, 2.5, 2.0), wood, true, "metal")
  p.call(Vector3(3.02, 2.54, bz), Vector3(0.38, 0.14, 2.16), wood_light, false, "metal")
  p.call(Vector3(2.68, 0.24, bz), Vector3(0.62, 0.48, 1.82), plaster_dark)
  p.call(Vector3(2.68, 0.52, bz), Vector3(0.66, 0.12, 1.88), cloth[(index + 1) % 3])
  for side in [-1.0, 1.0]:
   p.call(Vector3(2.88, 1.35, bz + side * 0.94), Vector3(0.26, 1.5, 0.2), wood, false, "metal")
  p.call(Vector3(1.82, 0.74, bz), Vector3(0.86, 0.08, 1.5), wood_light)
  p.call(Vector3(1.82, 0.37, bz), Vector3(0.14, 0.74, 0.18), wood, true, "metal")
  p.call(Vector3(2.98, 2.05, bz), Vector3(0.14, 0.14, 0.34), lamp, false, "lamp")
 # Hanging lamps over the counter and booths: cord, cone shade and warm bulb.
 for spec in [[-1.25, -1.6], [-1.25, 0.0], [-1.25, 1.6], [1.35, -1.8], [1.35, 1.8]]:
  var lx: float = spec[0]
  var lz: float = spec[1]
  p.call(Vector3(lx, 2.98, lz), Vector3(0.035, 0.76, 0.035), dark, false, "metal")
  site.geo.prism("metal", center + Vector3(lx, 2.36, lz), 0.3, 0.08, 0.26, 10, metal)
  p.call(Vector3(lx, 2.3, lz), Vector3(0.16, 0.14, 0.16), lamp, false, "lamp")
 # Each establishment keeps its own equipment and decoration.
 if index == 0:
  # Salvaged flight console, a lit star chart and a projector over the bar.
  p.call(Vector3(2.9, 1.65, 0.0), Vector3(0.2, 1.0, 2.8), metal, false, "metal")
  for n in 7:
   p.call(Vector3(2.76, 1.4 + (n % 2) * 0.36, -1.05 + n * 0.35), Vector3(0.06, 0.14, 0.2), cyan if n % 2 == 0 else lamp, false, "lamp")
  p.call(Vector3(-2.74, 2.5, 1.8), Vector3(0.14, 1.0, 1.8), Color(0.14, 0.25, 0.28), false, "metal")
  for n in 5:
   p.call(Vector3(-2.64, 2.5 + sin(n * 1.7) * 0.3, 1.1 + n * 0.34), Vector3(0.05, 0.12, 0.12), lamp, false, "lamp")
  p.call(Vector3(-1.25, 3.0, 0.0), Vector3(0.42, 0.3, 0.42), metal, false, "metal")
  site.geo.prism("metal", center + Vector3(3.2, 3.7, -2.9), 0.9, 0.2, 0.3, 12, steel, Basis(Vector3.RIGHT, -0.8))
 elif index == 1:
  # A compact kitchen with hood, stove, steamer pots and a long communal table.
  p.call(Vector3(2.62, 0.6, -3.1), Vector3(1.15, 1.2, 0.72), metal, true, "metal")
  p.call(Vector3(2.62, 2.28, -3.2), Vector3(1.35, 0.45, 0.62), dark, false, "metal")
  p.call(Vector3(2.62, 1.35, -3.0), Vector3(1.0, 0.1, 0.56), steel, false, "metal")
  for k in 3:
   site.geo.prism("metal", center + Vector3(2.3 + k * 0.34, 1.44, -3.0), 0.16, 0.14, 0.22, 8, steel)
  p.call(Vector3(2.9, 2.6, -1.6), Vector3(0.36, 0.7, 0.36), lamp, false, "lamp")
  p.call(Vector3(-0.35, 0.77, -1.75), Vector3(1.1, 0.09, 1.9), wood_light)
  for sz in [-2.35, -1.15]:
   p.call(Vector3(-0.35, 0.37, sz), Vector3(0.78, 0.74, 0.14), wood, true, "metal")
  p.call(Vector3(-2.6, 2.6, 2.2), Vector3(0.36, 0.7, 0.36), lamp, false, "lamp")
 else:
  # The old jukebox, a scarred gambling table and salvaged machinery outside.
  p.call(Vector3(2.75, 0.9, -2.5), Vector3(0.72, 1.8, 0.85), metal, true, "metal")
  p.call(Vector3(2.34, 1.15, -2.5), Vector3(0.09, 0.72, 0.56), lamp, false, "lamp")
  p.call(Vector3(2.34, 0.72, -2.74), Vector3(0.07, 0.3, 0.2), dark, false, "metal")
  p.call(Vector3(2.34, 0.72, -2.26), Vector3(0.07, 0.3, 0.2), dark, false, "metal")
  p.call(Vector3(2.5, 0.48, 0.9), Vector3(1.4, 0.94, 1.6), wood, true, "metal")
  p.call(Vector3(2.5, 0.98, 0.9), Vector3(1.5, 0.08, 1.7), wood_light, true, "metal")
  for z in [0.45, 1.35]:
   p.call(Vector3(2.44, 1.06, z), Vector3(0.28, 0.07, 0.28), dark, false, "metal")
   p.call(Vector3(2.44, 1.12, z), Vector3(0.2, 0.06, 0.2), lamp if z < 1.0 else cyan, false, "lamp")
  p.call(Vector3(1.3, 2.35, -3.05), Vector3(1.3, 0.22, 0.12), cyan, false, "lamp")
 # Exterior: canvas porch over benches and a smoking corner, plus service clutter out back.
 p.call(Vector3(0, 2.86, 5.0), Vector3(7.0, 0.09, 2.1), canvas, false)
 p.call(Vector3(0, 2.75, 3.98), Vector3(7.3, 0.2, 0.16), wood, false)
 for sx in [-3.1, 3.1]:
  for sz in [4.15, 5.85]:
   p.call(Vector3(sx, 1.4, sz), Vector3(0.13, 2.8, 0.13), wood)
 for k in 7:
  p.call(Vector3(-3.0 + k * 1.0, 2.72, 6.02), Vector3(0.78, 0.24, 0.07), cloth[(index + k) % 3], false)
 p.call(Vector3(-2.2, 2.74, 5.0), Vector3(0.1, 0.1, 2.1), wood, false)
 for bx in [-2.0, 0.8]:
  p.call(Vector3(bx, 0.45, 5.15), Vector3(1.3, 0.1, 0.42), wood, true, "metal")
  for sx in [-0.5, 0.5]:
   p.call(Vector3(bx + sx, 0.22, 5.15), Vector3(0.12, 0.44, 0.36), wood)
  p.call(Vector3(bx, 0.75, 5.55), Vector3(1.3, 0.1, 0.1), wood, false)
  for sx in [-0.6, 0.6]:
   p.call(Vector3(bx + sx, 0.55, 5.55), Vector3(0.08, 0.5, 0.08), wood, false)
 p.call(Vector3(2.65, 0.38, 5.0), Vector3(0.5, 0.76, 0.5), metal, true, "metal")
 p.call(Vector3(2.65, 0.78, 5.0), Vector3(0.44, 0.04, 0.44), dark, false, "metal")
 p.call(Vector3(2.65, 0.92, 5.0), Vector3(0.12, 0.2, 0.12), Color(0.8, 0.75, 0.65), false, "metal")
 if index < 2:
  p.call(Vector3(2.2, 0.9, 5.8), Vector3(0.7, 0.7, 0.7), wood, false, "concrete", 0.3)
 else:
  p.call(Vector3(2.35, 0.66, 4.5), Vector3(1.2, 1.32, 0.72), metal, true, "metal")
  p.call(Vector3(2.35, 1.42, 4.5), Vector3(1.0, 0.2, 0.56), steel, false, "metal")
  site.geo.tube("metal", center + Vector3(2.9, 0.9, 4.5), center + Vector3(3.2, 0.2, 4.0), 0.14, steel)
 # Rear service passage: small canopy, crates, barrel, lamp and a sign over the back door.
 p.call(Vector3(0, 2.72, -4.85), Vector3(3.4, 0.09, 1.9), canvas, false)
 p.call(Vector3(-1.65, 1.36, -4.9), Vector3(0.12, 2.72, 0.12), wood)
 p.call(Vector3(1.65, 1.36, -4.9), Vector3(0.12, 2.72, 0.12), wood)
 p.call(Vector3(0, 2.62, -4.05), Vector3(3.0, 0.14, 0.18), wood, false)
 p.call(Vector3(0, 2.3, -4.02), Vector3(0.8, 0.16, 0.12), lamp, false, "lamp")
 for spec in [[-2.4, 0.38, -4.6, 0.74], [2.5, 0.32, -4.5, 0.62], [-2.5, 0.3, -5.2, 0.58]]:
  p.call(Vector3(spec[0], spec[1], spec[2]), Vector3(spec[3], spec[1] * 2.0, spec[3]), wood, true, "concrete", 0.25)
 site.geo.prism("metal", center + Vector3(2.55, 0.0, -5.35), 0.34, 0.32, 0.86, 9, metal)
 p.call(Vector3(-3.25, 2.5, -1.2), Vector3(0.12, 0.12, 0.6), metal, false, "metal")
 p.call(Vector3(-3.25, 2.5, 1.2), Vector3(0.12, 0.12, 0.6), metal, false, "metal")
 # Rooftop parapet, cooler, water tank and aerial.
 for e in [[Vector3(0, 3.86, 4.12), Vector3(7.1, 0.4, 0.3)], [Vector3(0, 3.86, -4.12), Vector3(7.1, 0.4, 0.3)], [Vector3(3.47, 3.86, 0), Vector3(0.3, 0.4, 7.6)], [Vector3(-3.47, 3.86, 0), Vector3(0.3, 0.4, 7.6)]]:
  p.call(e[0], e[1], plaster_dark, false)
 p.call(Vector3(-2.2, 4.15, -2.7), Vector3(1.4, 0.9, 1.2), steel, false, "metal")
 p.call(Vector3(-2.2, 4.6, -2.7), Vector3(1.0, 0.08, 0.9), dark, false, "metal")
 site.geo.prism("metal", center + Vector3(2.35, 3.7, 2.7), 0.62, 0.58, 1.3, 10, steel.lerp(metal, 0.4))
 site.geo.tube("metal", center + Vector3(2.35, 5.0, 2.7), center + Vector3(2.35, 6.7, 2.7), 0.05, dark, 4)
 p.call(Vector3(2.35, 6.2, 2.7), Vector3(1.2, 0.06, 0.06), dark, false, "metal")
 p.call(Vector3(2.35, 6.55, 2.7), Vector3(0.6, 0.05, 0.05), dark, false, "metal")
 # Lighting: warm room fill, a porch light and a smaller glow over the bar counter.
 var room := OmniLight3D.new()
 room.light_color = Color(1.0, 0.63, 0.31)
 room.light_energy = 3.4
 room.omni_range = 12.0
 room.omni_attenuation = 1.2
 room.shadow_enabled = false
 room.position = center + Vector3(0, 2.25, 0.2)
 site.root.add_child(room)
 var bar_glow := OmniLight3D.new()
 bar_glow.light_color = Color(1.0, 0.58, 0.26)
 bar_glow.light_energy = 1.6
 bar_glow.omni_range = 6.0
 bar_glow.shadow_enabled = false
 bar_glow.position = center + Vector3(-1.8, 1.7, -0.2)
 site.root.add_child(bar_glow)
 var porch := OmniLight3D.new()
 porch.light_color = Color(1.0, 0.59, 0.29)
 porch.light_energy = 2.2
 porch.omni_range = 8.5
 porch.shadow_enabled = false
 porch.position = center + Vector3(0, 2.35, 5.1)
 site.root.add_child(porch)
 # Names and signs.
 var sign := Label3D.new()
 sign.name = "BarSign%d" % index
 sign.text = names[index]
 sign.font_size = 38
 sign.pixel_size = 0.0095
 sign.modulate = Color(1.0, 0.8, 0.48)
 sign.outline_size = 2
 sign.outline_modulate = Color(0.12, 0.07, 0.04)
 sign.position = center + Vector3(0, 3.0, 4.04)
 site.root.add_child(sign)
 var back_sign := Label3D.new()
 back_sign.text = "SERVICE"
 back_sign.font_size = 36
 back_sign.pixel_size = 0.009
 back_sign.modulate = Color(0.95, 0.74, 0.42)
 back_sign.outline_size = 0
 back_sign.double_sided = false
 back_sign.position = center + Vector3(0, 2.58, -4.2)
 back_sign.rotation.y = PI
 site.root.add_child(back_sign)
 var sub := Label3D.new()
 sub.text = ["COLD DRINKS  /  STAR CHARTS", "NOODLES  /  TEA  /  ROOMS", "OPEN ALL NIGHT  /  GAMES"][index]
 sub.font_size = 22
 sub.pixel_size = 0.007
 sub.modulate = Color(0.92, 0.72, 0.44)
 sub.outline_size = 0
 sub.double_sided = false
 sub.position = center + Vector3(0, 3.53, 4.22)
 site.root.add_child(sub)
 # People: bartender, counter drinkers, booth sitters, a talker and a smoker outside.
 var rng := RandomNumberGenerator.new()
 rng.seed = 4250 + index
 crowd.add("work", Life._look(rng, false, false), center + Vector3(-2.15, 0, -0.4), -PI / 2)
 var stool_z := [-1.9, -0.6, 0.7, 1.9]
 crowd.sit(Life._look(rng, index % 2 == 1, false), center + Vector3(-0.3, 0.565, stool_z[0]), PI / 2, true, 0.565, 0.28)
 crowd.sit(Life._look(rng, index % 2 == 0, false), center + Vector3(-0.3, 0.565, stool_z[2]), PI / 2, true, 0.565, 0.28)
 crowd.sit(Life._look(rng, true, false), center + Vector3(2.68, 0.58, -1.85 if index != 1 else 1.75), PI / 2, index != 1, 0.54, 0.33)
