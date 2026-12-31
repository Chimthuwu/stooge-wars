extends "res://yard_kit.gd"
# City blocks poured into a few batches: building fronts (city_wall.gdshader draws the wall, the
# windows and the rooms behind them on one quad), ground (city_ground), neon (city_neon) and the
# yard kit's vertex-coloured pieces. Everything goes in the current `frame`, whose +Z faces the
# road, so a building is written once and turned to its street.

# What a front looks like, and the width of one bay: a wall is stretched to a whole number of them.
const Places := preload("res://vault/kickflip_places.gd")
const Leaves := preload("res://vault/leaves.gd")

const FLATS := 0
const BRICK := 1
const RIBBON := 2
const GLASS := 3
const SHED := 4
const SHOP := 5
const BALCONY := 6
const PLAIN := 7
const PLAIN_BRICK := 8
const LOBBY := 9
const BAYS := [3.2, 2.6, 4.0, 1.8, 5.0, 3.4, 3.6, 0.0, 0.0, 3.4]
const STOREY := [3.4, 3.2, 3.4, 3.6, 6.0, 3.6, 3.2, 3.4, 3.2, 3.6]

const ASPHALT := 0
const PAVING := 1
const GRASS := 2
const SLAB := 3
const GRAVEL := 4
const TILES := 5

const CELL := 170.0

class Sheet:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var node: MeshInstance3D

var s                      # the map's arena_site
var kit                    # its models (neon_kit)
var sheets := {}
var skins := {}
var bodies := {}
var pools: Array = []      # [where, colour index, radius]: light lying on the ground
var neon: ShaderMaterial
var cars_root: Node3D

func setup(site, models, people) -> void:
	s = site
	kit = models
	cars_root = Node3D.new()
	cars_root.name = "Cars"
	root.add_child(cars_root)
	crowd.free()
	crowd = people
	var concrete: Texture2D = load("res://art/tex/concrete.jpg")
	var wall := ShaderMaterial.new()
	wall.shader = load("res://vault/city_wall.gdshader")
	wall.set_shader_parameter("concrete_tex", concrete)
	wall.set_shader_parameter("brick_tex", load("res://vault/sources/brick_modern_04.jpg"))
	wall.set_shader_parameter("metal_tex", load("res://vault/sources/Shed_Corrugated_Texture.png"))
	var ground := ShaderMaterial.new()
	ground.shader = load("res://vault/city_ground.gdshader")
	ground.set_shader_parameter("concrete_tex", concrete)
	ground.set_shader_parameter("road_tex", load("res://art/tex/road.jpg"))
	ground.set_shader_parameter("walk_tex", load("res://art/tex/walk.jpg"))
	neon = ShaderMaterial.new()
	neon.shader = load("res://vault/city_neon.gdshader")
	skins = {"wall": wall, "ground": ground, "leaves": Leaves.look()}
	mats.glow = neon
	mats.paint.metallic = 0.0
	# Clean cast concrete and painted steel, in place of the yards' boarded and rusted ones.
	for pair: Array in [["concrete", 0.9, 0.0, 0.16], ["metal", 0.42, 0.35, 0.3]]:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.albedo_texture = concrete
		plain.uv1_triplanar = true
		plain.uv1_world_triplanar = true
		plain.uv1_scale = Vector3.ONE * float(pair[3])
		plain.roughness = pair[1]
		plain.metallic = pair[2]
		mats[pair[0]] = plain
	mats.paint.roughness = 0.7
	var pane := StandardMaterial3D.new()
	pane.vertex_color_use_as_albedo = true
	pane.metallic = 0.4
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(1, 1, 1, 0.34)
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.roughness = 0.08
	mats.glass = pane
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.roughness = 1.0
	mats.leaf = leaf

func _bag(mat: String, near: Vector3) -> Bag:
	var key := [mat, floori(near.x / CELL), floori(near.z / CELL)]
	if not bags.has(key):
		bags[key] = Bag.new()
	if Props.recording():
		Props.touch(bags[key])
	return bags[key]

# One body per patch, not one for the district.
func _collide(shape: Shape3D, xf: Transform3D) -> void:
	var key := Vector2i(floori(xf.origin.x / 60.0), floori(xf.origin.z / 60.0))
	if not bodies.has(key):
		var made := StaticBody3D.new()
		made.name = "City%d_%d" % [key.x, key.y]
		root.add_child(made)
		bodies[key] = made
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	(Props.solid() if Props.recording() else bodies[key]).add_child(c)

func _sheet(skin: String, near: Vector3) -> Sheet:
	var key := [skin, floori(near.x / CELL), floori(near.z / CELL)]
	if not sheets.has(key):
		sheets[key] = Sheet.new()
	if Props.recording():
		Props.touch(sheets[key])
	return sheets[key]

func _quad(skin: String, corners: Array, normal: Vector3, uvs: Array, col: Color, extra: Vector2) -> void:
	var sheet := _sheet(skin, (corners[0] + corners[2]) * 0.5)
	for i in [0, 1, 2, 0, 2, 3]:
		sheet.v.append(corners[i])
		sheet.n.append(normal)
		sheet.c.append(col)
		sheet.uv.append(uvs[i])
		sheet.uv2.append(extra)

# ------------------------------------------------------------------ walls and ground

# A wall from `a` to `b` (left to right seen from outside), `high` metres up from a.y.
# `floors` fits that many whole storeys into it, whatever the style's own height.
func front(a: Vector3, b: Vector3, high: float, style: int, col: Color, tone_ := -1.0, floors := 0) -> void:
	var from := frame * a
	var to := frame * b
	var long := from.distance_to(to)
	if long < 0.05:
		return
	var right := (to - from) / long
	var out := right.cross(Vector3.UP).normalized()
	var bay: float = BAYS[style]
	var u := long if bay == 0.0 else maxf(1.0, roundf(long / bay)) * bay
	var up := Vector3.UP * high
	var seed_ := rng.randf() if tone_ < 0.0 else tone_
	# Clockwise seen from outside, which is what Godot draws.
	var v: float = floors * float(STOREY[style]) if floors > 0 else high
	_quad("wall", [from + up, to + up, to, from], out, [Vector2(0, v), Vector2(u, v), Vector2(u, 0), Vector2.ZERO], col, Vector2(seed_, style))

# A block x0..x1, z0..z1 standing at y0. `styles` is one style, or [south, east, north, west].
func mass(x0: float, x1: float, z0: float, z1: float, y0: float, high: float, styles, col: Color, roof := Color(0.30, 0.29, 0.31), solid := true) -> void:
	var st: Array = styles if styles is Array else [styles, styles, styles, styles]
	front(Vector3(x0, y0, z1), Vector3(x1, y0, z1), high, st[0], col)
	front(Vector3(x1, y0, z1), Vector3(x1, y0, z0), high, st[1], col)
	front(Vector3(x1, y0, z0), Vector3(x0, y0, z0), high, st[2], col)
	front(Vector3(x0, y0, z0), Vector3(x0, y0, z1), high, st[3], col)
	floor_(x0, x1, z0, z1, SLAB, roof, y0 + high)
	if solid:
		_solid_box(Vector3((x0 + x1) * 0.5, y0 + high * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, high, z1 - z0))

func floor_(x0: float, x1: float, z0: float, z1: float, style: int, col: Color, y := 0.015) -> void:
	var step := 40.0
	var nx := maxi(1, ceili((x1 - x0) / step))
	var nz := maxi(1, ceili((z1 - z0) / step))
	for i in nx:
		for j in nz:
			var a := Vector2(lerpf(x0, x1, float(i) / nx), lerpf(z0, z1, float(j) / nz))
			var b := Vector2(lerpf(x0, x1, float(i + 1) / nx), lerpf(z0, z1, float(j + 1) / nz))
			_quad("ground", [frame * Vector3(a.x, y, a.y), frame * Vector3(b.x, y, a.y), frame * Vector3(b.x, y, b.y), frame * Vector3(a.x, y, b.y)], Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], col, Vector2(0, style))

func line(x0: float, x1: float, z0: float, z1: float, col := Color(0.80, 0.79, 0.74), y := 0.024) -> void:
	box("paint", Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.012, z1 - z0), col, false)

func lit(centre: Vector3, size: Vector3, col: Color, power := 0.7, turn := Vector3.ZERO) -> void:
	box("glow", centre, size, Color(col.r, col.g, col.b, power), false, turn)

func pool(where: Vector3, warm := true, radius := 7.0) -> void:
	pools.append([frame * where, warm, radius])

func words(text: String, where: Vector3, yaw: float, high: float, col: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = high / 96.0
	label.modulate = col
	label.outline_size = 0
	label.double_sided = false
	label.visibility_range_end = 60.0 + 95.0 * high
	label.transform = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	root.add_child(label)

# A lettered board standing on or hung from something; its rim is lit.
func board(text: String, where: Vector3, yaw: float, high: float, col: Color, back := Color(0.07, 0.065, 0.10), room := 40.0) -> void:
	var tall := high
	var wide := text.length() * high * 0.60 + high * 0.9
	if wide > room:
		high *= room / wide
		wide = room
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	box("paint", where, Vector3(wide, tall * 1.55, 0.22), back, false, t)
	for d in [-1.0, 1.0]:
		lit(where + Vector3.UP * d * tall * 0.80, Vector3(wide + 0.1, 0.07, 0.28), col, 0.75, t)
		lit(where + b * Vector3(d * (wide * 0.5 + 0.02), 0, 0), Vector3(0.07, tall * 1.6, 0.28), col, 0.75, t)
	words(text, where + b * Vector3(0, 0, 0.13), yaw, high, col.lerp(Color.WHITE, 0.35))

func spray(name: String, where: Vector3, out: Vector3, room: Vector2, up := Vector3.UP) -> void:
	var node = load("res://graffiti.gd").spray(root, name, frame * where, frame.basis * out, room, frame.basis * up, 0.10)
	node.visibility_range_end = 170.0

# ------------------------------------------------------------------ pieces of a building

func parapet(x0: float, x1: float, z0: float, z1: float, y: float, col: Color, high := 0.9) -> void:
	for e: Array in [[x0, x1, z1 - 0.25, z1 + 0.12], [x0, x1, z0 - 0.12, z0 + 0.25], [x0 - 0.12, x0 + 0.25, z0, z1], [x1 - 0.25, x1 + 0.12, z0, z1]]:
		box("concrete", Vector3((e[0] + e[1]) * 0.5, y + high * 0.5 - 0.2, (e[2] + e[3]) * 0.5), Vector3(e[1] - e[0], high + 0.4, e[3] - e[2]), col)

func cornice(x0: float, x1: float, z1: float, y: float, col: Color, deep := 0.5) -> void:
	box("concrete", Vector3((x0 + x1) * 0.5, y, z1 + deep * 0.4), Vector3(x1 - x0 + 0.4, 0.28, deep), col, false)
	box("concrete", Vector3((x0 + x1) * 0.5, y - 0.26, z1 + deep * 0.25), Vector3(x1 - x0 + 0.2, 0.24, deep * 0.6), col * 0.86, false)

func aircon(where: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	box("paint", where + b * Vector3(0, 0, 0.24), Vector3(0.9, 0.62, 0.42), Color(0.74, 0.74, 0.70), false, t)
	box("paint", where + b * Vector3(-0.12, 0, 0.46), Vector3(0.5, 0.5, 0.02), Color(0.20, 0.21, 0.22), false, t)

func balcony(x: float, y: float, z: float, wide: float, col: Color, extra: int) -> void:
	box("concrete", Vector3(x, y, z + 0.6), Vector3(wide, 0.16, 1.2), col * 0.9, false)
	match extra % 3:
		0:
			box("paint", Vector3(x, y + 0.55, z + 1.17), Vector3(wide, 0.95, 0.05), col * 1.05, false)
		1:
			box("glass", Vector3(x, y + 0.55, z + 1.17), Vector3(wide, 0.95, 0.04), Color(0.30, 0.42, 0.46), false)
		2:
			for i in int(wide / 0.24):
				box("metal", Vector3(x - wide * 0.5 + 0.12 + i * 0.24, y + 0.52, z + 1.16), Vector3(0.03, 0.9, 0.03), DARK, false)
	box("metal", Vector3(x, y + 1.05, z + 1.17), Vector3(wide, 0.06, 0.08), DARK, false)
	for d in [-1.0, 1.0]:
		box("metal", Vector3(x + d * wide * 0.5, y + 0.55, z + 0.6), Vector3(0.05, 1.0, 1.16), DARK if extra % 3 else col, false)
	if extra % 5 == 1:
		for i in 4:
			box("paint", Vector3(x - wide * 0.32 + i * 0.42, y + 0.92, z + 0.75), Vector3(0.34, 0.6, 0.02), [Color(0.7, 0.3, 0.3), Color(0.8, 0.8, 0.75), Color(0.25, 0.42, 0.6), Color(0.75, 0.62, 0.3)][(extra + i) % 4], false)
	elif extra % 5 == 3:
		for i in 3:
			drum("paint", Vector3(x - 0.7 + i * 0.6, y + 0.08, z + 0.85), 0.14, 0.18, 0.3, Color(0.55, 0.30, 0.2), false, 7)
			drum("paint", Vector3(x - 0.7 + i * 0.6, y + 0.36, z + 0.85), 0.26, 0.05, 0.5, Color(0.20, 0.42, 0.22), false, 6)

# Iron landings and ladders down a brick front.
func fire_escape(x: float, z: float, y0: float, floors: int, step := 3.2) -> void:
	for f in floors:
		var y := y0 + f * step + 0.55
		box("metal", Vector3(x, y, z + 0.62), Vector3(4.4, 0.06, 1.1), DARK, false)
		for h in [0.5, 1.0]:
			box("metal", Vector3(x, y + h, z + 1.15), Vector3(4.4, 0.04, 0.04), DARK, false)
			for d in [-2.2, 2.2]:
				box("metal", Vector3(x + d, y + h, z + 0.62), Vector3(0.04, 0.04, 1.1), DARK, false)
		for i in 8:
			box("metal", Vector3(x - 2.2 + i * 0.63, y + 0.5, z + 1.15), Vector3(0.03, 1.0, 0.03), DARK, false)
		if f < floors - 1:
			var way := 1.0 if f % 2 else -1.0
			for d in [0.35, 0.85]:
				tube("metal", Vector3(x - way * 1.6, y, z + d), Vector3(x + way * 1.4, y + step, z + d), 0.035, DARK, false, 4)
			for i in 9:
				box("metal", Vector3(x - way * 1.6 + way * 3.0 * i / 9.0, y + step * i / 9.0, z + 0.6), Vector3(0.24, 0.03, 0.5), DARK, false)

func water_tank(where: Vector3, r := 1.5) -> void:
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		tube("metal", where + Vector3(cos(a) * r * 0.8, 0, sin(a) * r * 0.8), where + Vector3(cos(a) * r * 0.75, 2.2, sin(a) * r * 0.75), 0.08, DARK, false, 5)
	drum("paint", where + Vector3.UP * 2.2, r, r * 0.97, 2.6, Color(0.36, 0.25, 0.18), false, 12)
	drum("paint", where + Vector3.UP * 4.8, r * 1.08, 0.1, 0.9, Color(0.20, 0.20, 0.22), false, 12)
	for y in [2.7, 3.5, 4.3]:
		drum("metal", where + Vector3.UP * y, r * 1.02, r * 1.02, 0.07, DARK, false, 12)
	_solid_box(where + Vector3.UP * 2.6, Vector3(r * 1.7, 5.2, r * 1.7))

# Plant, ducts, a stairhead, dishes and aerials on a roof.
func roof_gear(x0: float, x1: float, z0: float, z1: float, y: float, rich := true) -> void:
	var w := x1 - x0
	var d := z1 - z0
	if w < 6.0 or d < 6.0:
		return
	var grey := Color(0.60, 0.60, 0.58)
	var hx := x0 + w * rng.randf_range(0.25, 0.4)
	var hz := z0 + d * rng.randf_range(0.25, 0.45)
	box("concrete", Vector3(hx, y + 1.35, hz), Vector3(3.0, 2.7, 2.6), grey * 0.8)
	box("concrete", Vector3(hx, y + 2.78, hz), Vector3(3.4, 0.16, 3.0), grey * 0.6, false)
	box("paint", Vector3(hx, y + 1.05, hz + 1.32), Vector3(1.0, 2.1, 0.06), Color(0.30, 0.34, 0.38), false)
	lit(Vector3(hx, y + 2.35, hz + 1.36), Vector3(0.34, 0.14, 0.08), Color(1.0, 0.8, 0.5), 0.8)
	for i in rng.randi_range(1, 3 if rich else 2):
		var px := x1 - 2.2 - i * 2.6
		if px < x0 + 1.5:
			break
		var pz := z0 + d * 0.72
		box("paint", Vector3(px, y + 0.75, pz), Vector3(1.9, 1.3, 1.5), grey)
		drum("paint", Vector3(px, y + 1.4, pz), 0.58, 0.58, 0.14, DARK, false, 12)
		box("metal", Vector3(px, y + 0.75, pz + 0.77), Vector3(1.6, 0.9, 0.03), DARK, false)
	tube("metal", Vector3(x0 + 1.2, y + 0.5, z0 + d * 0.8), Vector3(x1 - 1.4, y + 0.5, z0 + d * 0.8), 0.18, grey, false, 6)
	var ax := x0 + w * 0.8
	var az := z0 + d * 0.25
	match rng.randi() % 4:
		0:
			water_tank(Vector3(ax, y, az), minf(1.6, minf(w, d) * 0.14))
		1:
			tube("metal", Vector3(ax, y, az), Vector3(ax, y + 7.5, az), 0.06, DARK, false, 5)
			for i in 4:
				box("metal", Vector3(ax, y + 4.6 + i * 0.8, az), Vector3(1.7 - i * 0.3, 0.04, 0.04), DARK, false)
			lit(Vector3(ax, y + 7.6, az), Vector3(0.16, 0.2, 0.16), Color(1.0, 0.12, 0.08), 1.0)
		2:
			for i in 2:
				drum("paint", Vector3(ax + i * 1.7 - 0.8, y + 1.0, az), 0.1, 0.62, 0.3, Color(0.8, 0.8, 0.78), false, 12)
				tube("metal", Vector3(ax + i * 1.7 - 0.8, y, az), Vector3(ax + i * 1.7 - 0.8, y + 1.05, az), 0.05, DARK, false, 5)
		3:
			for i in 3:
				drum("metal", Vector3(ax - 1.0 + i, y, az), 0.17, 0.17, 1.5 + 0.3 * i, STEEL, false, 8)
				drum("metal", Vector3(ax - 1.0 + i, y + 1.5 + 0.3 * i, az), 0.28, 0.28, 0.22, STEEL * 0.8, false, 8)

# Lettered hoarding on legs along a roof's front edge.
func roof_sign(text: String, x: float, y: float, z: float, room: float, high: float, col: Color) -> void:
	var wide := minf(room, text.length() * high * 0.60 + high * 0.9)
	for d in [-0.4, 0.0, 0.4]:
		tube("metal", Vector3(x + d * wide, y, z), Vector3(x + d * wide, y + high * 2.0, z), 0.08, DARK, false, 5)
		tube("metal", Vector3(x + d * wide, y, z - 1.6), Vector3(x + d * wide, y + high * 1.8, z), 0.05, DARK, false, 5)
	board(text, Vector3(x, y + 0.7 + high * 0.8, z + 0.12), 0.0, high, col, Color(0.07, 0.065, 0.10), room)

# A tall sign hung out over the pavement, letters down it.
func blade(text: String, x: float, z: float, y0: float, high: float, col: Color) -> void:
	box("paint", Vector3(x, y0 + high * 0.5, z + 0.85), Vector3(0.28, high, 1.2), Color(0.06, 0.055, 0.09), false)
	for d in [0.22, 1.48]:
		lit(Vector3(x, y0 + high * 0.5, z + d), Vector3(0.32, high + 0.1, 0.07), col, 0.85)
	for y in [y0 + 0.4, y0 + high - 0.4]:
		box("metal", Vector3(x, y, z + 0.12), Vector3(0.08, 0.08, 0.3), DARK, false)
	var step := minf(high / (text.length() + 0.6), 1.0)
	for side in [-1.0, 1.0]:
		for i in text.length():
			words(text[i], Vector3(x + side * 0.155, y0 + high - step * (i + 0.8), z + 0.85), side * PI / 2, step * 0.95, col.lerp(Color.WHITE, 0.4))

# The street floor of a shop: glass with the goods behind it, a fascia with its name, an awning or a
# canopy, a lamp or two, and the light it throws on the pavement.
func shop(x0: float, x1: float, z: float, name: String, col: Color, y := 0.0, clutter := true) -> void:
	var mid := (x0 + x1) * 0.5
	var wide := x1 - x0
	front(Vector3(x0 + 0.3, y, z + 0.03), Vector3(x1 - 0.3, y, z + 0.03), 3.6, SHOP, Color(0.42, 0.40, 0.44))
	for x in [x0 + 0.15, x1 - 0.15]:
		box("concrete", Vector3(x, y + 1.9, z + 0.12), Vector3(0.34, 3.8, 0.34), Color(0.40, 0.38, 0.42), false)
	box("paint", Vector3(mid, y + 0.14, z + 0.08), Vector3(wide - 0.4, 0.28, 0.16), Color(0.14, 0.13, 0.16), false)
	board(name, Vector3(mid, y + 4.15, z + 0.2), 0.0, 0.62, col, Color(0.07, 0.065, 0.10), wide - 0.5)
	if rng.randf() < 0.6:
		var cloth := col.lerp(Color(0.5, 0.45, 0.45), 0.35)
		var strips := maxi(3, int(wide / 0.9))
		for i in strips:
			var x := x0 + 0.3 + (wide - 0.6) * (i + 0.5) / strips
			box("paint", Vector3(x, y + 3.18, z + 0.75), Vector3((wide - 0.6) / strips, 0.05, 1.5), cloth if i % 2 else Color(0.82, 0.79, 0.74), false, Vector3(0.32, 0, 0))
			box("paint", Vector3(x, y + 2.84, z + 1.46), Vector3((wide - 0.6) / strips, 0.24, 0.03), cloth if i % 2 else Color(0.82, 0.79, 0.74), false)
	else:
		box("metal", Vector3(mid, y + 3.4, z + 0.7), Vector3(wide - 0.3, 0.16, 1.4), DARK, false)
		lit(Vector3(mid, y + 3.3, z + 1.38), Vector3(wide - 0.3, 0.06, 0.06), col, 0.9)
	pool(Vector3(mid, y, z + 2.6), true, minf(wide * 0.42, 6.5))
	if clutter:
		doorstep(x0 + 0.6, x1 - 0.6, z + 1.0, y)

# What stands on the pavement outside.
func doorstep(x0: float, x1: float, z: float, y := 0.0) -> void:
	var x := x0 + rng.randf_range(0.4, 1.4)
	while x < x1 - 0.6:
		match rng.randi() % 9:
			0:
				vending(Vector3(x, y, z - 0.45), 0.0)
				x += 1.2
			1:
				for i in 2:
					var pot := Props.begin(self)
					drum("paint", Vector3(x + i * 0.9, y, z), 0.24, 0.32, 0.5, Color(0.42, 0.40, 0.44), true, 8)
					drum("paint", Vector3(x + i * 0.9, y + 0.5, z), 0.45, 0.1, 0.9, Color(0.18, 0.40, 0.22), false, 7)
					Props.end(pot, "pot")
			2:
				var mark := Props.begin(self)
				box("paint", Vector3(x, y + 0.5, z + 0.2), Vector3(0.6, 1.0, 0.06), Color(0.13, 0.12, 0.15), false, Vector3(-0.22, 0, 0))
				box("paint", Vector3(x, y + 0.55, z + 0.24), Vector3(0.46, 0.7, 0.05), Color(0.85, 0.72, 0.42), false, Vector3(-0.22, 0, 0))
				Props.end(mark, "sign_board", [], true)
			3:
				crates(Vector3(x, y, z - 0.1), 3)
			4:
				bin(Vector3(x, y, z))
			5:
				bikes(Vector3(x, y, z - 0.1), 3)
				x += 1.6
			_:
				pass
		x += rng.randf_range(1.8, 3.6)

func vending(where: Vector3, yaw: float) -> void:
	var mark := Props.begin(self)
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	var col: Color = [Color(0.72, 0.13, 0.15), Color(0.13, 0.32, 0.68), Color(0.86, 0.86, 0.84), Color(0.12, 0.48, 0.38)][rng.randi() % 4]
	box("paint", where + Vector3.UP * 0.95, Vector3(1.05, 1.9, 0.75), col, true, t)
	lit(where + b * Vector3(-0.1, 1.32, 0.38), Vector3(0.74, 0.8, 0.03), Color(0.75, 0.88, 1.0), 0.45, t)
	for r in 3:
		for i in 5:
			box("paint", where + b * Vector3(-0.38 + i * 0.14, 1.06 + r * 0.26, 0.405), Vector3(0.08, 0.17, 0.02), [Color(0.8, 0.2, 0.1), Color(0.9, 0.7, 0.1), Color(0.1, 0.4, 0.7), Color(0.2, 0.6, 0.3)][(i + r * 2) % 4], false, t)
	box("paint", where + b * Vector3(-0.1, 0.42, 0.385), Vector3(0.7, 0.24, 0.03), DARK, false, t)
	lit(where + b * Vector3(0.4, 1.2, 0.385), Vector3(0.12, 0.3, 0.03), Color(1.0, 0.5, 0.3), 0.6, t)
	Props.end(mark, "vending")

func crates(where: Vector3, count := 4) -> void:
	var mark := Props.begin(self)
	for i in count:
		var tall := 0.34
		var at_ := where + Vector3((i % 2) * 0.62 - 0.3, (i / 2) * tall, 0)
		box("paint", at_ + Vector3.UP * tall * 0.5, Vector3(0.58, tall - 0.03, 0.42), [Color(0.70, 0.30, 0.16), Color(0.20, 0.38, 0.56), Color(0.52, 0.40, 0.25)][(i + int(where.x)) % 3 if where.x >= 0 else i % 3], false, Vector3(0, 0.08 * (i % 3 - 1), 0))
	_solid_box(where + Vector3.UP * 0.34, Vector3(1.2, 0.68, 0.5))
	Props.end(mark, "crate")

func bin(where: Vector3) -> void:
	var mark := Props.begin(self)
	drum("paint", where, 0.26, 0.3, 0.85, Color(0.17, 0.24, 0.22), true, 10, DARK)
	drum("metal", where + Vector3.UP * 0.82, 0.32, 0.32, 0.06, STEEL, false, 10)
	Props.end(mark, "bin")

func skip(where: Vector3, yaw := 0.0, col := Color(0.16, 0.34, 0.24)) -> void:
	var mark := Props.begin(self)
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	box("paint", where + Vector3.UP * 0.72, Vector3(1.9, 1.15, 1.1), col, true, t)
	for d in [-0.48, 0.48]:
		box("paint", where + b * Vector3(d, 1.36, -0.05), Vector3(0.92, 0.07, 1.15), DARK, false, t + Vector3(-0.12, 0, 0))
	for i in 5:
		box("paint", where + b * Vector3(-0.8 + i * 0.4, 0.72, 0.57), Vector3(0.05, 1.0, 0.05), col * 0.7, false, t)
	for i in 3:
		box("paint", where + b * Vector3(1.3 + (i % 2) * 0.35, 0.22 + 0.32 * (i / 2), 0.1), Vector3(0.6, 0.42, 0.5), [Color(0.10, 0.10, 0.12), Color(0.55, 0.42, 0.28), Color(0.09, 0.09, 0.10)][i], false, t + Vector3(0, i * 0.7, 0.1))
	Props.end(mark, "skip")

func bikes(where: Vector3, count := 3) -> void:
	var mark := Props.begin(self)
	for i in count:
		var x := where.x + i * 0.6
		var col: Color = [Color(0.65, 0.16, 0.18), Color(0.15, 0.42, 0.56), Color(0.78, 0.66, 0.22), Color(0.75, 0.75, 0.75)][(i + count) % 4]
		for z in [-0.5, 0.5]:
			tube("paint", Vector3(x - 0.02, where.y + 0.34, where.z + z), Vector3(x + 0.02, where.y + 0.34, where.z + z), 0.33, TYRE, false, 12)
			tube("paint", Vector3(x - 0.025, where.y + 0.34, where.z + z), Vector3(x + 0.025, where.y + 0.34, where.z + z), 0.27, Color(0.55, 0.55, 0.56), false, 10)
		tube("paint", Vector3(x, where.y + 0.34, where.z - 0.5), Vector3(x, where.y + 0.8, where.z - 0.1), 0.02, col, false, 4)
		tube("paint", Vector3(x, where.y + 0.8, where.z - 0.12), Vector3(x, where.y + 0.78, where.z + 0.4), 0.02, col, false, 4)
		tube("paint", Vector3(x, where.y + 0.34, where.z + 0.5), Vector3(x, where.y + 0.98, where.z + 0.36), 0.02, col, false, 4)
		box("paint", Vector3(x, where.y + 0.98, where.z + 0.36), Vector3(0.46, 0.03, 0.03), DARK, false)
		box("paint", Vector3(x, where.y + 0.86, where.z - 0.16), Vector3(0.14, 0.05, 0.24), DARK, false)
	box("metal", Vector3(where.x + (count - 1) * 0.3, where.y + 0.4, where.z - 0.75), Vector3(count * 0.6 + 0.3, 0.05, 0.05), STEEL, false)
	Props.end(mark, "bikes", [], true)

func lamp(where: Vector3, reach := 1.6, yaw := 0.0, warm := true, tall := 6.2) -> void:
	var mark := Props.begin(self)
	var b := Basis(Vector3.UP, yaw)
	tube("metal", where, where + Vector3.UP * tall, 0.08, DARK, true, 7)
	drum("metal", where, 0.18, 0.13, 0.5, DARK, false, 8)
	tube("metal", where + Vector3.UP * (tall - 0.1), where + Vector3.UP * (tall + 0.15) + b * Vector3(0, 0, reach), 0.05, DARK, false, 5)
	var head := where + Vector3.UP * (tall + 0.1) + b * Vector3(0, 0, reach)
	box("metal", head + Vector3.UP * 0.05, Vector3(0.36, 0.1, 0.8), DARK, false, Vector3(0, yaw, 0))
	lit(head - Vector3.UP * 0.02, Vector3(0.28, 0.05, 0.66), Color(1.0, 0.78, 0.48) if warm else Color(0.72, 0.88, 1.0), 1.0, Vector3(0, yaw, 0))
	pool(Vector3(head.x, where.y, head.z), warm, 8.0)
	Props.end(mark, "lamp")

func bollards(a: Vector3, b: Vector3, step := 2.4) -> void:
	var count := maxi(1, int(a.distance_to(b) / step))
	for i in count + 1:
		var mark := Props.begin(self)
		var p := a.lerp(b, float(i) / count)
		drum("paint", p, 0.1, 0.1, 0.8, Color(0.24, 0.24, 0.28), true, 8)
		drum("paint", p + Vector3.UP * 0.62, 0.105, 0.105, 0.1, Color(0.9, 0.72, 0.2), false, 8)
		Props.end(mark, "bollard")

# A chain-link fence: posts, two rails and a mesh of thin wires.
func fence(a: Vector3, b: Vector3, high := 2.4) -> void:
	var lengths := maxi(1, int(a.distance_to(b) / 3.0))
	for i in lengths:
		var mark := Props.begin(self)
		_fence_length(a.lerp(b, float(i) / lengths), a.lerp(b, float(i + 1) / lengths), high)
		Props.end(mark, "fence")

func _fence_length(a: Vector3, b: Vector3, high: float) -> void:
	var long := a.distance_to(b)
	var way := (b - a) / long
	var yaw := atan2(-way.z, way.x)
	var t := Vector3(0, yaw, 0)
	var posts := maxi(1, int(long / 3.0))
	for i in posts + 1:
		tube("metal", a + way * long * i / posts, a + way * long * i / posts + Vector3.UP * high, 0.045, STEEL, false, 5)
	for y in [0.12, high * 0.5, high - 0.05]:
		box("metal", (a + b) * 0.5 + Vector3.UP * y, Vector3(long, 0.04, 0.04), STEEL, false, t)
	for i in int(long / 0.5):
		box("metal", a + way * (i + 0.5) * 0.5 + Vector3.UP * high * 0.5, Vector3(0.012, high, 0.012), STEEL * 0.9, false, t)
	_solid_box((a + b) * 0.5 + Vector3.UP * high * 0.5, Vector3(long, high, 0.12), t)

func planter(x0: float, x1: float, z0: float, z1: float, y := 0.0) -> void:
	var mark := Props.begin(self)
	var mid := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	box("concrete", mid + Vector3.UP * 0.26, Vector3(x1 - x0, 0.52, z1 - z0), Color(0.58, 0.55, 0.58))
	box("paint", mid + Vector3.UP * 0.53, Vector3(x1 - x0 - 0.3, 0.04, z1 - z0 - 0.3), Color(0.20, 0.15, 0.11), false)
	var long := maxf(x1 - x0, z1 - z0)
	for i in maxi(2, int(long / 0.9)):
		var f := (i + 0.5) / maxi(2, int(long / 0.9))
		var p := Vector3(lerpf(x0 + 0.4, x1 - 0.4, f if x1 - x0 >= z1 - z0 else 0.5), y + 0.5, lerpf(z0 + 0.4, z1 - 0.4, f if z1 - z0 > x1 - x0 else 0.5))
		var green := Color(0.16, 0.36, 0.18).lerp(Color(0.30, 0.46, 0.20), rng.randf())
		var high := rng.randf_range(0.45, 0.8)
		Leaves.clump(_sheet("leaves", frame * p), frame * p, high * 1.05, green, frame * p, high, 14, true)
		if i % 3 == 1:
			for q in 5:
				var turn := q * 1.257 + p.x
				Leaves.clump(_sheet("leaves", frame * p), frame * (p + Vector3(cos(turn) * 0.16, high * 0.75 + 0.05 * (q % 2), sin(turn) * 0.16)), 0.13, [Color(0.85, 0.25, 0.45), Color(0.92, 0.72, 0.25), Color(0.75, 0.55, 0.85)][(i / 3 + int(absf(p.x))) % 3] * 1.3, frame * (p + Vector3.UP * high * 0.6), 0.3, 5)
	Props.end(mark, "planter")

# A clump of leaves (vault/leaves.gd). The dice are thrown as often as when it was a faceted ball, so
# everything built after a tree stands where it always did.
func _clump(centre: Vector3, r: float, col: Color, heart := Vector3.INF, crown := 0.0, cards := 14, throws := 72) -> void:
	if heart == Vector3.INF:      # a clump by itself
		heart = centre
		crown = r * 1.4
	for i in throws: rng.randf()
	Leaves.clump(_sheet("leaves", frame * heart), frame * centre, r, col, frame * heart, crown, cards)

func tree(where: Vector3, size := 1.0, green := Color(0.17, 0.35, 0.17)) -> void:
	var mark := Props.begin(self)
	var tall := 2.5 * size
	var bark := Color(0.27, 0.20, 0.16)
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
	var heart := where + lean + Vector3.UP * (tall * 1.2 + 0.55 * size)
	drum("paint", where, 0.27 * size, 0.17 * size, 0.5, bark, false, 9)
	tube("paint", where, where + Vector3.UP * tall + lean, 0.14 * size, bark, true, 9)
	tube("paint", where + Vector3.UP * tall * 0.95 + lean, heart + Vector3.UP * 0.9 * size, 0.08 * size, bark, false, 6)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf() * 0.8
		var out := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.9, 1.35) * size
		var tip := where + lean + out + Vector3.UP * (tall * 1.2 + rng.randf_range(-0.2, 0.5) * size)
		tube("paint", where + lean * 0.8 + Vector3.UP * tall * 0.8, tip, 0.06 * size, bark, false, 6)
		_clump(tip, rng.randf_range(0.85, 1.15) * size, green * rng.randf_range(0.85, 1.15), heart, 2.1 * size, 26)
	_clump(where + lean + Vector3.UP * (tall * 1.2 + 1.0 * size), 1.25 * size, green, heart, 2.1 * size, 32)
	Props.end(mark, "tree")

# A hall you go into: walls drawn on both faces, a roof, a ceiling. Each gap is [side, middle, half
# its width, height], side one of n e s w in the frame.
func hall(x0: float, x1: float, z0: float, z1: float, h: float, gaps: Array, outer: int, col: Color, inner: int, inside: Color, roof := Color(0.32, 0.31, 0.33)) -> void:
	var t := 0.4
	for side: String in ["s", "e", "n", "w"]:
		var along_x := side in ["s", "n"]
		var lo := x0 if along_x else z0
		var hi := x1 if along_x else z1
		var cuts: Array = gaps.filter(func(g): return g[0] == side)
		cuts.sort_custom(func(a, b): return a[1] < b[1])
		var parts: Array = []
		var at_ := lo
		for g: Array in cuts:
			parts.append([at_, g[1] - g[2], 0.0])
			parts.append([g[1] - g[2], g[1] + g[2], g[3]])
			at_ = g[1] + g[2]
		parts.append([at_, hi, 0.0])
		for p: Array in parts:
			if p[1] - p[0] < 0.05:
				continue
			var y: float = p[2]
			var mid: float = (p[0] + p[1]) * 0.5
			var line_: float = {"s": z1, "n": z0, "e": x1, "w": x0}[side]
			var in_: float = line_ - t if side in ["s", "e"] else line_ + t
			var c := (line_ + in_) * 0.5
			var size := Vector3(p[1] - p[0], h - y, t) if along_x else Vector3(t, h - y, p[1] - p[0])
			_solid_box(Vector3(mid, (h + y) * 0.5, c) if along_x else Vector3(c, (h + y) * 0.5, mid), size)
			var a := Vector3(p[0], y, line_) if along_x else Vector3(line_, y, p[0])
			var b := Vector3(p[1], y, line_) if along_x else Vector3(line_, y, p[1])
			var a2 := Vector3(p[0], y, in_) if along_x else Vector3(in_, y, p[0])
			var b2 := Vector3(p[1], y, in_) if along_x else Vector3(in_, y, p[1])
			if side in ["n", "e"]:
				front(b, a, h - y, outer, col)
				front(a2, b2, h - y, inner, inside)
			else:
				front(a, b, h - y, outer, col)
				front(b2, a2, h - y, inner, inside)
			if y > 0.0:      # the underside of the lintel and the cheeks of the way in
				box("concrete", Vector3(mid, y + 0.05, c) if along_x else Vector3(c, y + 0.05, mid), Vector3(p[1] - p[0], 0.1, t + 0.1) if along_x else Vector3(t + 0.1, 0.1, p[1] - p[0]), col * 0.6, false)
				for e: float in [p[0], p[1]]:
					box("concrete", Vector3(e, y * 0.5, c) if along_x else Vector3(c, y * 0.5, e), Vector3(0.3, y, t + 0.16) if along_x else Vector3(t + 0.16, y, 0.3), col * 0.7, false)
	_solid_box(Vector3((x0 + x1) * 0.5, h + 0.15, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.3, z1 - z0))
	floor_(x0, x1, z0, z1, SLAB, roof, h + 0.3)
	box("paint", Vector3((x0 + x1) * 0.5, h - 0.03, (z0 + z1) * 0.5), Vector3(x1 - x0 - 0.8, 0.05, z1 - z0 - 0.8), inside * 0.45, false)
	if h < 5.5:
		return
	var wide := x1 - x0 > z1 - z0
	var from := x0 if wide else z0
	var length := (x1 - x0) if wide else (z1 - z0)
	var ribs := maxi(2, roundi(length / 7.0))
	for i in range(1, ribs):
		var at_ := from + length * i / ribs
		box("metal", Vector3(at_, h - 0.32, (z0 + z1) * 0.5) if wide else Vector3((x0 + x1) * 0.5, h - 0.32, at_), Vector3(0.28, 0.55, z1 - z0 - 0.8) if wide else Vector3(x1 - x0 - 0.8, 0.55, 0.28), inside * 0.62, false)
	for d: float in [0.22, 0.78]:
		var a := Vector3(x0 + 1.0, h - 0.95, lerpf(z0, z1, d)) if wide else Vector3(lerpf(x0, x1, d), h - 0.95, z0 + 1.0)
		var b := Vector3(x1 - 1.0, a.y, a.z) if wide else Vector3(a.x, a.y, z1 - 1.0)
		tube("metal", a, b, 0.34, STEEL * 1.25, false, 12)
		for i in ribs * 2:
			var p := a.lerp(b, (i + 0.5) / (ribs * 2.0))
			box("metal", p + Vector3.DOWN * 0.36, Vector3(0.7, 0.12, 0.4) if wide else Vector3(0.4, 0.12, 0.7), DARK, false)

func seat(where: Vector3, yaw := 0.0, people := 0) -> void:
	var mark := Props.begin(self) if people == 0 else {}
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	for k in 3:
		box("paint", where + b * Vector3(0, 0.44, -0.16 + k * 0.17), Vector3(2.0, 0.06, 0.14), WOOD, false, t)
	for k in 2:
		box("paint", where + b * Vector3(0, 0.66 + k * 0.2, -0.3), Vector3(2.0, 0.14, 0.05), WOOD, false, t)
	for d in [-0.8, 0.8]:
		box("metal", where + b * Vector3(d, 0.21, 0), Vector3(0.08, 0.42, 0.44), DARK, false, t)
		box("metal", where + b * Vector3(d, 0.66, -0.34), Vector3(0.08, 0.5, 0.05), DARK, false, t)
	_solid_box(where + Vector3.UP * 0.235, Vector3(2.0, 0.47, 0.5), t)
	for i in people:
		sitter(where + b * Vector3(-0.5 + i, 0.47, 0.02), yaw + PI, 0.47, 0.24)
	if people == 0:
		Props.end(mark, "bench")

# An everyday car standing where it was left (art/traffic); none of these can be entered.
# [model, picture, the picture's own bodywork colour or null to leave it as painted]
const CARS := [["sedan", "car5_green", Color8(44, 76, 72)], ["hatchback", "car", Color8(68, 92, 52)], ["minivan", "car4", Color8(36, 76, 132)],
	["compact", "car3", Color8(36, 68, 60)], ["coupe", "car2", Color8(44, 44, 76)], ["van", "car8", null], ["sedan", "car5_green", Color8(44, 76, 72)],
	["taxi", "car5_taxi", null], ["coupe", "car2", Color8(44, 44, 76)], ["van", "car8_mail", null], ["compact", "car3", Color8(36, 68, 60)], ["hatchback", "car", Color8(68, 92, 52)]]
const PAINTS := [Color(0.50, 0.52, 0.55), Color(0.08, 0.085, 0.10), Color(0.62, 0.61, 0.58), Color(0.42, 0.05, 0.06), Color(0.05, 0.13, 0.36),
	Color(0.10, 0.28, 0.25), Color(0.62, 0.30, 0.05), Color(0.26, 0.27, 0.30), Color(0.33, 0.10, 0.36), Color(0.64, 0.52, 0.10), Color(0.05, 0.36, 0.44), Color(0.58, 0.16, 0.30)]
var car_parts := {}
var car_box := {}

# A parked car, or a flattened one (`press` is what is left of its height). All that share a picture go into one batch per patch of the district.
func car(where: Vector3, yaw: float, which := -1, coat := -1, press := 1.0) -> void:
	var pick: Array = CARS[(rng.randi() if which < 0 else which) % CARS.size()]
	var model: String = pick[0]
	if not car_parts.has(model):
		var mesh: Mesh = load("res://art/traffic/%s.obj" % model)
		var parts: Array = []
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var index = arrays[Mesh.ARRAY_INDEX]
			if index != null and index.size() > 0:
				var v2 := PackedVector3Array()
				var n2 := PackedVector3Array()
				var uv2 := PackedVector2Array()
				for j: int in index:
					v2.append(v[j])
					n2.append(n[j])
					uv2.append(uv[j])
				parts.append([v2, n2, uv2])
			else:
				parts.append([v, n, uv])
		car_parts[model] = parts
		car_box[model] = mesh.get_aabb()
	var skin := "car:" + str(pick[1])
	if not skins.has(skin):
		var shade := ShaderMaterial.new()
		shade.shader = load("res://vault/city_car.gdshader")
		shade.set_shader_parameter("skin", load("res://art/traffic/%s.png" % pick[1]))
		if pick[2] != null:
			shade.set_shader_parameter("body", pick[2])
		skins[skin] = shade
	var bounds: AABB = car_box[model]
	var turn := frame.basis * Basis(Vector3.UP, yaw)
	var spot := frame * where
	var middle := bounds.get_center()
	var xf := Transform3D(turn * Basis.from_scale(Vector3(0.74, 0.74 * press, 0.74)), spot) * Transform3D(Basis(), -Vector3(middle.x, 0, middle.z))
	var sheet := _sheet(skin, spot)
	var paint: Color = PAINTS[(rng.randi() if coat < 0 else coat) % PAINTS.size()]
	paint.a = 0.0 if pick[2] == null else 1.0
	for part: Array in car_parts[model]:
		var count: int = part[0].size()
		var col := PackedColorArray()
		col.resize(count)
		col.fill(paint)
		var spare := PackedVector2Array()
		spare.resize(count)
		sheet.v.append_array(xf * (part[0] as PackedVector3Array))
		sheet.n.append_array(Transform3D(turn, Vector3.ZERO) * (part[1] as PackedVector3Array))
		sheet.c.append_array(col)
		sheet.uv.append_array(part[2])
		sheet.uv2.append_array(spare)
	var shape := BoxShape3D.new()
	shape.size = Vector3(bounds.size.x, bounds.size.y * 0.9 * press, bounds.size.z) * 0.74
	_collide(shape, Transform3D(turn, spot + Vector3.UP * bounds.size.y * 0.35 * press))

func commit() -> void:
	super()
	for key: Array in sheets:
		var sheet: Sheet = sheets[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = sheet.v
		arrays[Mesh.ARRAY_NORMAL] = sheet.n
		arrays[Mesh.ARRAY_COLOR] = sheet.c
		arrays[Mesh.ARRAY_TEX_UV] = sheet.uv
		arrays[Mesh.ARRAY_TEX_UV2] = sheet.uv2
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = "City_" + key[0]
		node.mesh = mesh
		node.material_override = skins[key[0]]
		if key[0] == "ground":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		sheet.node = node
	sheets.clear()

# People share a handful of faces: a new body is a mesh build of its own, a repeated one is free.
func person(role: String, where: Vector3, yaw := 0.0, to = null, speed := 1.1) -> void:
	var more := {}
	if to != null:
		more = {"b": frame * (to as Vector3), "speed": speed * rng.randf_range(0.75, 1.1)}
	if role == "idle":
		role = ["idle", "talk", "talk", "phone", "smoke"][rng.randi() % 5]
	crowd.add(role, Places.face(rng, rng.randf() < 0.5, role == "dance"), frame * where, frame.basis.get_euler().y + yaw, more)

func sitter(seat_: Vector3, yaw := 0.0, high := 0.475, edge := 0.22) -> void:
	crowd.sit(Places.face(rng, rng.randf() < 0.5, false), frame * seat_, frame.basis.get_euler().y + yaw, rng.randf() < 0.3, high, edge)
