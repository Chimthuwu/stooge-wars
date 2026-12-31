extends "res://vault/city_kit.gd"
# The city kit after the hogs came through. Redline's shops, Midnight's lanes and Lowline's tenements are
# written once, for living cities (redline_blocks, midnight_blocks); drawn through this kit the same
# pieces come out in one dead town's colours: paint gone to soot, most lamps out and the rest sick amber
# or red, dead trees, cars on flat tyres, nobody about, and the county's own names over the doors.
# Below them, the county's own pieces: sides of meat, cages, candles, bones, body bags, sandbags.

const BLOOD := Color(0.20, 0.012, 0.010)
const GORE := Color(0.34, 0.035, 0.028)
const HIDE := Color(0.46, 0.27, 0.23)
const BONE := Color(0.62, 0.57, 0.45)
const MUD := Color(0.10, 0.085, 0.065)
const PLANK := Color(0.25, 0.195, 0.145)
const SICK := Color(1.0, 0.52, 0.18)
const HELL := Color(1.0, 0.07, 0.03)
const PALE := Color(0.50, 0.90, 0.72)

const SHOPS := ["MERCY RX", "LAST CALL", "PAWN", "FISH & ICE", "OPEN 24H", "GUN REPAIR", "HOT PLATES", "TROTTER'S", "THE BRISKET", "LARD & SONS", "SOW'S EAR", "CLOSED", "NO MEAT TODAY", "BLESSED BACON", "RATTLE'S HARDWARE",
	"COUNTY LOANS", "WET WASH", "AM RADIO", "FUNERALS", "TEETH", "CHOPS", "THE TROUGH", "DENTURES", "BAIT", "PRAYER ROOM", "HIDE & HAIR", "KNIFE GRINDER", "SWILL BAR", "MA HOBB'S", "BUTTONS", "TALLOW", "LIVE EELS"]
const TALL := ["MEAT", "HOTEL", "LARD", "ROOMS", "BAR", "SAVED", "BONES", "PORK", "HELP", "EAT"]
const LONG := ["THEY EAT WHAT YOU ARE", "HOBB COUNTY PACKING", "KEEP THE GATES SHUT", "ALL HOGS MUST BE FED", "MERCY HAS A PRICE", "HOBB & DAUGHTER"]

var shines: Array = []       # [where, colour, radius, strength]
var calm := false           # the same places before any of it happened (metro/hobb.gd): set it before setup
var foreign := false        # drawing somebody else's lot: its signs are renamed

func setup(site, models, people) -> void:
	super(site, models, people)
	if not calm: skins.wall.set_shader_parameter("rot", 1.0)
	mats.leaf.roughness = 1.0
	var gore := StandardMaterial3D.new()
	gore.vertex_color_use_as_albedo = true
	gore.roughness = 0.22
	gore.metallic = 0.12
	mats.gore = gore
	var murk := StandardMaterial3D.new()
	murk.albedo_color = Color(0.105, 0.062, 0.048)
	murk.roughness = 0.12
	murk.metallic = 0.0
	mats.murk = murk

# What the county called things while there was still a county.
const CALM := {"SLAUGHTER SIDINGS": "HOBB COUNTY SIDINGS", "BONE & ASH": "HOBB FOUNDRY", "PARTS / WHOLE": "AUTO PARTS & SCRAP", "FEED THEM": "LIVESTOCK MARKET", "HIDES BOUGHT": "HOBB LEATHER WORKS",
	"POPCORN / GRISTLE": "POPCORN & SODA", "ST JUDE OF THE LAST CAUSES": "ST JUDE'S CHURCH", "RING THE SNOUT": "RING TOSS", "HOT FAT": "HOT DOGS", "THE HOG LADY": "FORTUNES", "MEAT": "FRUIT", "HOBB": "HOBB COUNTY"}

func _kind(col: Color) -> Color:
	if col == HELL: return Color(1.0, 0.82, 0.58, col.a)
	if col == SICK: return Color(1.0, 0.80, 0.52, col.a)
	return Color(0.92, 0.96, 1.0, col.a) if col == PALE else col

# ------------------------------------------------------------------ the same pieces, gone off

func grim(col: Color) -> Color:
	if calm: return col
	if col.r > 0.12 and col.r > (col.g + col.b) * 1.3:
		return Color(col.r * 1.05, col.g * 0.9, col.b * 0.9, col.a)       # reds stay red, only older
	var grey := col.get_luminance()
	var out := col.lerp(Color(grey * 0.98, grey * 1.0, grey * 0.94), 0.50) * 1.12
	return Color(out.r, out.g, out.b, col.a)

func _shade(mat: String, col: Color) -> Color:
	if calm and mat == "gore": return super("paint", col)
	return col if mat in ["glow", "gore"] else super(mat, grim(col))

func front(a: Vector3, b: Vector3, high: float, style: int, col: Color, tone_ := -1.0, floors := 0) -> void:
	if calm:
		super(a, b, high, style, col, tone_, floors)
		return
	super(a, b, high, style, grim(col) * 1.25, tone_, floors)

func floor_(x0: float, x1: float, z0: float, z1: float, style: int, col: Color, y := 0.015) -> void:
	if calm:
		super(x0, x1, z0, z1, style, Color(0.27, 0.42, 0.20) if style == GRASS else col * 1.35, y)
		return
	super(x0, x1, z0, z1, GRAVEL if style == GRASS else style, (Color(0.33, 0.29, 0.19) if style == GRASS else grim(col) * (Color(0.92, 0.82, 0.70) if style in [GRAVEL, ASPHALT] else Color(0.98, 0.92, 0.84))), y)

# Most of them are dead. What still burns is amber, or red, or the green of a bad tube.
func lit(centre: Vector3, size: Vector3, col: Color, power := 0.7, turn := Vector3.ZERO) -> void:
	if calm:
		super(centre, size, _kind(col), power, turn)
		return
	if not foreign:
		super(centre, size, col, power, turn)
		return
	var where := (frame * centre).round()
	var roll := float(absi(hash(Vector2i(int(where.x / 4.0), int(where.z / 4.0)))) % 1000) / 1000.0
	if roll < 0.60:
		super(centre, size, grim(col) * 0.6, 0.0, turn)
	else:
		super(centre, size, SICK if roll < 0.80 else HELL if roll < 0.92 else PALE, power * 0.62, turn)

func pool(where: Vector3, warm := true, radius := 7.0) -> void:
	if calm:
		super(where, warm, radius)
		return
	if not foreign or rng.randf() < 0.22:
		super(where, warm, radius)

func person(_role: String, where: Vector3, _yaw := 0.0, _to = null, _speed := 1.1) -> void:
	if calm:
		super(_role, where, _yaw, _to, _speed)
		return
	if rng.randf() < 0.3: stain(where, rng.randf_range(0.8, 1.6))

func sitter(_seat: Vector3, _yaw := 0.0, _high := 0.475, _edge := 0.22) -> void:
	if calm: super(_seat, _yaw, _high, _edge)

func light(where: Vector3, aim: Vector3, reach := 18.0, energy := 5.0, col := Color(1.0, 0.76, 0.48), angle := 52.0) -> void:
	if calm:
		super(where, aim, reach, energy, _kind(col), angle)
		return
	if foreign:
		if rng.randf() < 0.65: return
		col = SICK if rng.randf() < 0.6 else HELL
		energy *= 0.7
	super(where, aim, reach, energy * 1.8, col, angle)
	# The renderer gives one mesh only a few lamps, and a block's ground is one mesh: so each lamp also
	# lays its light down itself.
	if aim.y < 3.5: shine(aim, col, reach * 0.55, clampf(energy * 0.09, 0.2, 0.7))

func shine(where: Vector3, col: Color, radius: float, power := 0.4) -> void:
	if calm: return
	shines.append([frame * where, col, radius, power])

func commit() -> void:
	super()
	if shines.is_empty(): return
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(0, 0, 0))
	fade.add_point(0.4, Color(0.42, 0.42, 0.42))
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = disc
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	mat.disable_receive_shadows = true
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s_: Array in shines:
		var c: Color = s_[1] * (s_[3] as float)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			tool.set_color(Color(c.r, c.g, c.b, 1.0))
			tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
			tool.add_vertex((s_[0] as Vector3) + Vector3(corner.x * s_[2], 0.07, corner.y * s_[2]))
	shines.clear()
	var node := MeshInstance3D.new()
	node.name = "LampShine"
	node.mesh = tool.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)

func rename(text: String) -> String:
	if calm: return CALM.get(text, text)
	if not foreign or text.length() < 2: return text
	var from: Array = TALL if text.length() < 4 else SHOPS if text.length() < 19 else LONG
	return from[absi(hash(text + str(frame.origin.round()))) % from.size()]

func words(text: String, where: Vector3, yaw: float, high: float, col: Color) -> void:
	if calm:
		super(CALM.get(text, text), where, yaw, high, col * 1.3)
		return
	if foreign:
		# Its own lettering is too fine or too foreign to keep, apart from the boards it hangs out.
		for i in text.length():
			if text.unicode_at(i) > 127:
				text = "MEAT" if text.length() < 5 else "NO MEAT"
				break
	super(text, where, yaw, high, grim(col.lerp(Color(0.75, 0.70, 0.60), 0.5)) * (1.0 if foreign else 1.5))

func board(text: String, where: Vector3, yaw: float, high: float, col: Color, back := Color(0.07, 0.065, 0.10), room := 40.0) -> void:
	super(rename(text), where, yaw, high, col, back, room)

func blade(text: String, x: float, z: float, y0: float, high: float, col: Color) -> void:
	super(TALL[absi(hash(text + str(frame.origin.round()))) % TALL.size()] if foreign else text, x, z, y0, high, col)

func spray(name: String, where: Vector3, out: Vector3, room: Vector2, up := Vector3.UP) -> void:
	if calm: return
	if not foreign: super(name, where, out, room, up)

func car(where: Vector3, yaw: float, which := -1, coat := -1, press := 1.0) -> void:
	if calm:
		super(where, yaw, which, coat, press)
		return
	var fate := rng.randf()
	if foreign and fate < 0.35: return
	super(where + Vector3(0, -0.06, 0), yaw + rng.randf_range(-0.25, 0.25), which, coat, press * rng.randf_range(0.78, 0.98))
	if fate > 0.8: stain(where + frame.basis.inverse() * Vector3(1.4, 0, 0.6), 1.6)

func planter(x0: float, x1: float, z0: float, z1: float, y := 0.0) -> void:
	if calm:
		super(x0, x1, z0, z1, y)
		return
	var mid := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	box("concrete", mid + Vector3.UP * 0.26, Vector3(x1 - x0, 0.52, z1 - z0), Color(0.58, 0.55, 0.58))
	box("paint", mid + Vector3.UP * 0.53, Vector3(x1 - x0 - 0.3, 0.04, z1 - z0 - 0.3), MUD, false)
	for i in 3:
		var p := mid + Vector3(rng.randf_range(-0.4, 0.4) * (x1 - x0), 0.5, rng.randf_range(-0.3, 0.3) * (z1 - z0))
		tube("paint", p, p + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.4, 0.9), 0), 0.02, PLANK, false, 4)

# The outbreak keeps its lumpy greens as they were.
func _clump(centre: Vector3, r: float, col: Color, heart := Vector3.INF, crown := 0.0, cards := 14, throws := 72) -> void:
	if calm:
		super(centre, r, col, heart, crown, cards, throws)
		return
	var middle := frame * centre
	var bag := _bag("leaf", middle)
	var rows: Array = []
	for i in 5:
		var ring := PackedVector3Array()
		var up := PI * (i + 0.35) / 4.7
		for j in 8:
			var a := TAU * (j + 0.5 * (i % 2)) / 8.0
			ring.append(middle + Vector3(sin(up) * cos(a), cos(up) * 0.82, sin(up) * sin(a)) * r * rng.randf_range(0.82, 1.16))
		rows.append(ring)
	var top := middle + Vector3.UP * r * 0.9
	for j in 8:
		var n := (j + 1) % 8
		_tri(bag, top, rows[0][j], rows[0][n], col * 1.25, middle)
		for i in 4:
			var shade := col * lerpf(1.2, 0.55, i / 3.0) * rng.randf_range(0.9, 1.1)
			_tri(bag, rows[i][j], rows[i][n], rows[i + 1][j], shade, middle)
			_tri(bag, rows[i][n], rows[i + 1][n], rows[i + 1][j], shade * 0.94, middle)

# Dead wood: a leaning trunk that forks and forks again, clawing at nothing.
func tree(where: Vector3, size := 1.0, _green := Color.BLACK) -> void:
	if calm:
		super(where, size, Color(0.19, 0.37, 0.16) if _green == Color.BLACK else _green)
		return
	var bark := Color(0.20, 0.165, 0.14)
	var top := where + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(2.6, 3.8), rng.randf_range(-0.6, 0.6)) * size
	tube("paint", where, top, 0.20 * size, bark, true, 7)
	for i in 4:
		var a := TAU * i / 4.0 + rng.randf()
		var elbow := top + Vector3(cos(a) * 1.3, rng.randf_range(0.4, 1.4), sin(a) * 1.3) * size
		tube("paint", top, elbow, 0.09 * size, bark, false, 5)
		for j in 3:
			var b := a + (j - 1) * 0.8 + rng.randf_range(-0.3, 0.3)
			tube("paint", elbow, elbow + Vector3(cos(b) * 1.2, rng.randf_range(-0.2, 1.3), sin(b) * 1.2) * size, 0.035 * size, bark, false, 4)

# ------------------------------------------------------------------ the county's own pieces

# What dried on the ground: a few flat pools running into one another.
func stain(where: Vector3, wide := 1.4) -> void:
	if calm: return
	for i in 4:
		var off := Vector3(rng.randf_range(-0.4, 0.4), 0.018 + i * 0.002, rng.randf_range(-0.4, 0.4)) * Vector3(wide, 1, wide)
		var r := wide * rng.randf_range(0.18, 0.42)
		drum("gore", where + off, r, r, 0.004, BLOOD, false, 9)

func blob(mat: String, centre: Vector3, size: Vector3, col: Color, turn := Vector3.ZERO) -> void:
	if calm and mat == "gore" and size.z > 0.1: return
	var xf := frame * Transform3D(Basis.from_euler(turn) * Basis.from_scale(size * 0.5), centre)
	var bag := _bag(mat, xf.origin)
	var shade := _shade(mat, col)
	var rows := 6
	var sides := 9
	for i in rows:
		for j in sides:
			var p: Array = []
			for c: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var up := PI * float(c[0]) / rows
				var a := TAU * float(c[1]) / sides
				p.append(xf * Vector3(sin(up) * cos(a), cos(up), sin(up) * sin(a)))
			if i > 0: _tri(bag, p[0], p[1], p[2], shade, xf.origin)
			if i < rows - 1: _tri(bag, p[0], p[2], p[3], shade, xf.origin)

# A side of hog on a hook, head down, opened up the front. `hook` is what it hangs from.
func side_of_meat(hook: Vector3, size := 1.0, yaw := 0.0) -> void:
	if calm: return
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), hook)
	tube("metal", Vector3.ZERO, Vector3(0, -0.3, 0), 0.03, STEEL, false, 4)
	for d in [-1.0, 1.0]:
		tube("gore", Vector3(0, -0.2, 0), Vector3(d * 0.2, -0.75, 0), 0.07, HIDE, false, 6)
		tube("gore", Vector3(d * 0.24, -1.45, 0.04), Vector3(d * 0.34, -2.0, 0.12), 0.05, HIDE, false, 5)
	blob("gore", Vector3(0, -0.95, 0), Vector3(0.66, 0.66, 0.48), HIDE)
	blob("gore", Vector3(0, -1.4, 0), Vector3(0.58, 0.95, 0.44), HIDE * 0.92)
	blob("gore", Vector3(0, -1.28, 0.13), Vector3(0.32, 1.05, 0.24), GORE)
	for i in 4:
		box("paint", Vector3(0, -1.02 - i * 0.15, 0.245), Vector3(0.27, 0.03, 0.02), BONE, false)
	blob("gore", Vector3(0, -2.0, 0.03), Vector3(0.36, 0.46, 0.36), HIDE * 0.9)
	tube("gore", Vector3(0, -2.16, 0.08), Vector3(0, -2.32, 0.12), 0.1, GORE, false, 8)
	frame = keep

# A rail of them, on posts that stand where nobody walks.
func meat_rail(a: Vector3, b: Vector3, high := 4.2, posts := true) -> void:
	if calm:
		for i in range(1, maxi(2, int(a.distance_to(b) / 4.5))): crates(a.lerp(b, i / maxf(2.0, a.distance_to(b) / 4.5)), 3 + i % 4)
		return
	tube("metal", a + Vector3.UP * high, b + Vector3.UP * high, 0.07, RUST)
	if posts:
		for p in [a, b]:
			tube("metal", p, p + Vector3.UP * high, 0.09, RUST, true, 7)
	var count := maxi(1, int(a.distance_to(b) / 1.7))
	var yaw := atan2(b.x - a.x, b.z - a.z) + PI * 0.5
	for i in range(1, count):
		if rng.randf() < 0.24: continue
		side_of_meat(a.lerp(b, float(i) / count) + Vector3.UP * high, rng.randf_range(0.85, 1.2), yaw + rng.randf_range(-0.5, 0.5))
	for i in range(1, count, 2): stain(a.lerp(b, float(i) / count), 1.3)

func candle(where: Vector3, tall := 0.24) -> void:
	if calm: return
	drum("paint", where, 0.045, 0.04, tall, BONE * 1.4, false, 6)
	lit(where + Vector3.UP * (tall + 0.05), Vector3(0.035, 0.09, 0.035), Color(1.0, 0.55, 0.16), 1.5)

func candles(where: Vector3, wide: float, count: int) -> void:
	if calm:
		if count > 12: planter(where.x - 1.1, where.x + 1.1, where.z - 0.7, where.z + 0.7, where.y)
		return
	shine(where, Color(1.0, 0.45, 0.14), wide + 2.2, minf(0.42, 0.12 + count * 0.012))
	for i in count:
		var a := i * 2.399
		var r := wide * sqrt(float(i) / count)
		candle(where + Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(0.10, 0.34))

func skull(where: Vector3, size := 1.0, yaw := 0.0) -> void:
	if calm: return
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), where)
	blob("paint", Vector3(0, 0.30, -0.1), Vector3(0.52, 0.5, 0.56), BONE)
	tube("paint", Vector3(0, 0.24, 0.05), Vector3(0, 0.16, 0.62), 0.15, BONE * 0.95, false, 8)
	box("paint", Vector3(0, 0.05, 0.3), Vector3(0.22, 0.05, 0.5), BONE * 0.8, false)
	for d in [-1.0, 1.0]:
		blob("paint", Vector3(d * 0.15, 0.36, 0.15), Vector3(0.14, 0.13, 0.1), Color(0.02, 0.01, 0.01))
		tube("paint", Vector3(d * 0.12, 0.14, 0.5), Vector3(d * 0.24, 0.34, 0.62), 0.03, BONE * 1.2, false, 5)
		blob("paint", Vector3(d * 0.05, 0.17, 0.64), Vector3(0.05, 0.07, 0.04), Color(0.02, 0.01, 0.01))
	frame = keep

func bones(where: Vector3, r: float, count := 26) -> void:
	if calm:
		heap(where, r, r * 0.42, Color(0.46, 0.38, 0.22))
		return
	heap(where, r, r * 0.42, Color(0.34, 0.31, 0.25))
	for i in count:
		var a := rng.randf() * TAU
		var f := sqrt(rng.randf())
		var p := where + Vector3(cos(a) * r * f, r * 0.42 * (1.0 - f) + 0.1, sin(a) * r * f)
		if i % 6 == 0: skull(p - Vector3.UP * 0.1, rng.randf_range(0.8, 1.3), rng.randf() * TAU)
		else:
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.7), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.3, 0.7)
			tube("paint", p, p + way, 0.035, BONE, false, 5)
			blob("paint", p + way, Vector3.ONE * 0.12, BONE)

func body_bag(where: Vector3, yaw := 0.0) -> void:
	if calm: return
	var b := Basis(Vector3.UP, yaw)
	blob("gore", where + Vector3.UP * 0.16, Vector3(0.62, 0.36, 1.9), Color(0.035, 0.038, 0.04), Vector3(0, yaw, 0))
	blob("gore", where + b * Vector3(0, 0.17, 0.72), Vector3(0.36, 0.34, 0.4), Color(0.035, 0.038, 0.04), Vector3(0, yaw, 0))
	box("paint", where + b * Vector3(0, 0.345, 0), Vector3(0.03, 0.01, 1.3), Color(0.5, 0.5, 0.45), false, Vector3(0, yaw, 0))

func sandbags(a: Vector3, b: Vector3, rows := 3) -> void:
	if calm: return
	var count := maxi(2, int(a.distance_to(b) / 0.72))
	var yaw := atan2(-(b.z - a.z), b.x - a.x)
	for r in rows:
		for i in count - (r % 2):
			blob("paint", a.lerp(b, (i + 0.5 + 0.5 * (r % 2)) / count) + Vector3.UP * (0.15 + r * 0.27), Vector3(0.82, 0.33, 0.46), Color(0.47, 0.41, 0.28) * rng.randf_range(0.8, 1.1), Vector3(0, yaw, 0))
	_solid_box((a + b) * 0.5 + Vector3.UP * rows * 0.14, Vector3(a.distance_to(b), rows * 0.28, 0.42), Vector3(0, yaw, 0))

func wire(a: Vector3, b: Vector3, sag := 1.0, r := 0.025) -> void:
	sling(a, b, sag, r, Color(0.05, 0.05, 0.055))

# A string of bulbs, some of them still going. Only where somebody is alive to change them.
func bulbs(a: Vector3, b: Vector3, sag := 0.8, col := Color(1.0, 0.66, 0.30)) -> void:
	wire(a, b, sag, 0.015)
	var count := int(a.distance_to(b) / 1.1)
	for i in count:
		var f := (i + 0.5) / count
		if rng.randf() < 0.15: continue
		blob("glow", a.lerp(b, f) - Vector3.UP * (4.0 * sag * f * (1.0 - f) + 0.09), Vector3(0.12, 0.16, 0.12), Color(col.r, col.g, col.b, 1.2))

# Boards nailed over a way in.
func boarded(centre: Vector3, wide: float, tall: float, yaw := 0.0) -> void:
	if calm: return
	var b := Basis(Vector3.UP, yaw)
	for i in int(tall / 0.42):
		box("paint", centre + b * Vector3(rng.randf_range(-0.1, 0.1), (i + 0.5) * 0.42 - tall * 0.5, 0), Vector3(wide * rng.randf_range(0.95, 1.12), 0.27, 0.05), PLANK * rng.randf_range(0.7, 1.4), false, Vector3(0, yaw, rng.randf_range(-0.09, 0.09)))

# Cage of bars, its door hanging. Big enough for a hog, or for what they kept instead.
func cage(where: Vector3, size := Vector3(2.4, 2.2, 2.4), yaw := 0.0, full := true) -> void:
	if calm:
		crates(where, 5)
		return
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	var h := size * 0.5
	for y in [0.05, size.y]:
		for d in [-1.0, 1.0]:
			box("metal", Vector3(0, y, d * h.z), Vector3(size.x, 0.09, 0.09), RUST, false)
			box("metal", Vector3(d * h.x, y, 0), Vector3(0.09, 0.09, size.z), RUST, false)
	for side in 3:
		for i in int(size.x / 0.24) + 1:
			var f := -h.x + i * 0.24
			var p := Vector3(f, 0, -h.z) if side == 0 else Vector3(-h.x, 0, f) if side == 1 else Vector3(h.x, 0, f)
			box("metal", p + Vector3.UP * h.y, Vector3(0.035, size.y, 0.035), RUST * 0.8, false)
	box("metal", Vector3(0, size.y, 0), Vector3(size.x, 0.05, size.z), RUST * 0.6, false)
	_solid_box(Vector3(0, h.y, 0), size)
	if full:
		blob("gore", Vector3(0.1, 0.4, -0.2), Vector3(1.0, 0.8, 1.5), HIDE * 0.8, Vector3(0, 0.6, 0))
		stain(Vector3(0, 0, h.z + 0.3), 1.5)
	frame = keep

# What lies about a yard nobody sweeps: standing water, planks, bricks, weeds, a bone or two. None of it
# is solid, so none of it is in the way.
func litter(w: float, d: float, count: int) -> void:
	if calm: return
	for i in count:
		var p := Vector3(rng.randf_range(-0.49, 0.49) * w, 0, rng.randf_range(-0.49, 0.49) * d)
		match i % 7:
			0:
				for j in 3:
					var r := rng.randf_range(0.5, 1.5)
					drum("murk", p + Vector3(rng.randf_range(-1.6, 1.6), 0.022 + j * 0.001, rng.randf_range(-1.2, 1.2)), r, r, 0.003, Color.BLACK, false, 13)
			1:
				for j in 3: box("paint", p + Vector3(rng.randf_range(-0.7, 0.7), 0.05 + j * 0.05, rng.randf_range(-0.7, 0.7)), Vector3(rng.randf_range(1.0, 2.4), 0.05, 0.22), PLANK * rng.randf_range(0.7, 1.4), false, Vector3(0, rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
			2, 3:
				for j in 9:
					var a := rng.randf() * TAU
					var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.9)
					tube("leaf", q, q + Vector3(cos(a) * 0.3, rng.randf_range(0.35, 1.0), sin(a) * 0.3), 0.022, Color(0.40, 0.36, 0.20), false, 3)
			4:
				for j in 6: box("concrete", p + Vector3(rng.randf_range(-1, 1), 0.08, rng.randf_range(-1, 1)), Vector3(0.32, 0.16, 0.2) * rng.randf_range(0.8, 2.0), Color(0.42, 0.26, 0.21) if i % 2 else CONC, false, Vector3(rng.randf() * 0.5, rng.randf() * TAU, 0))
			5: stain(p, rng.randf_range(1.0, 2.6))
			6:
				if rng.randf() < 0.4: skull(p, 1.0, rng.randf() * TAU)
				else: tyres(p, 1)

# A length of two-rail pen fence.
func pen(a: Vector3, b: Vector3) -> void:
	var long := a.distance_to(b)
	var yaw := atan2(-(b.z - a.z), b.x - a.x)
	for i in int(long / 2.4) + 1:
		var p := a.lerp(b, minf(1.0, i * 2.4 / long))
		box("paint", p + Vector3.UP * 0.7, Vector3(0.16, 1.4 + 0.1 * (i % 3), 0.16), PLANK, false, Vector3(0, i * 0.4, 0.05 * (i % 3 - 1)))
	for y in [0.45, 0.85, 1.25]:
		box("paint", (a + b) * 0.5 + Vector3.UP * y, Vector3(long, 0.15, 0.05), PLANK * rng.randf_range(0.8, 1.3), false, Vector3(0, yaw, 0))
	_solid_box((a + b) * 0.5 + Vector3.UP * 0.7, Vector3(long, 1.4, 0.14), Vector3(0, yaw, 0))

func trough(where: Vector3, long := 3.0, yaw := 0.0) -> void:
	var t := Vector3(0, yaw, 0)
	box("metal", where + Vector3.UP * 0.24, Vector3(long, 0.48, 0.7), RUST, true, t)
	box("murk", where + Vector3.UP * 0.485, Vector3(long - 0.16, 0.02, 0.54), BLOOD, false, t)

func tent(where: Vector3, yaw: float, wide := 5.0, deep := 7.0, col := CANVAS) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	var slope := Vector2(wide * 0.5, 1.4).length()
	for d in [-1.0, 1.0]:
		box("paint", Vector3(d * wide * 0.25, 2.55, 0), Vector3(slope, 0.05, deep), col, false, Vector3(0, 0, -d * atan2(1.4, wide * 0.5)))
		box("paint", Vector3(d * wide * 0.5, 0.95, 0), Vector3(0.06, 1.9, deep), col * 0.85)
		for z in [-deep * 0.5, deep * 0.5]:
			tube("metal", Vector3(d * wide * 0.5, 1.9, z), Vector3(d * (wide * 0.5 + 1.2), 0, z), 0.015, STEEL, false, 4)
	box("paint", Vector3(0, 0.95, -deep * 0.5), Vector3(wide, 1.9, 0.06), col * 0.8)
	for d in [-1.0, 1.0]: tube("metal", Vector3(0, 0, d * deep * 0.5), Vector3(0, 3.25, d * deep * 0.5), 0.05, STEEL, false, 5)
	frame = keep

func cot(where: Vector3, yaw := 0.0, taken := 0) -> void:
	var t := Vector3(0, yaw, 0)
	var b := Basis(Vector3.UP, yaw)
	box("metal", where + Vector3.UP * 0.42, Vector3(0.9, 0.08, 2.0), STEEL, true, t)
	box("paint", where + Vector3.UP * 0.54, Vector3(0.84, 0.16, 1.9), Color(0.62, 0.62, 0.55), false, t)
	for x in [-0.4, 0.4]:
		for z in [-0.9, 0.9]: box("metal", where + b * Vector3(x, 0.2, z), Vector3(0.05, 0.42, 0.05), STEEL, false, t)
	box("metal", where + b * Vector3(0, 0.75, -0.98), Vector3(0.9, 0.7, 0.05), STEEL * 0.8, false, t)
	if taken == 1: body_bag(where + Vector3.UP * 0.6, yaw)
	elif taken == 2 and not calm:
		box("gore", where + b * Vector3(0, 0.63, 0.1), Vector3(0.6, 0.02, 1.1), BLOOD, false, t)

func grave(where: Vector3, yaw: float, open := false) -> void:
	if calm: open = false
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	var kind := rng.randi() % 3
	var lean := Vector3(rng.randf_range(-0.2, 0.12), 0, rng.randf_range(-0.14, 0.14))
	if kind == 0: box("concrete", Vector3(0, 0.5, -1.0), Vector3(0.7, 1.05, 0.16), CONC, true, lean)
	elif kind == 1:
		box("concrete", Vector3(0, 0.65, -1.0), Vector3(0.16, 1.4, 0.14), CONC, true, lean)
		box("concrete", Vector3(0, 0.95, -1.0), Vector3(0.75, 0.16, 0.14), CONC, false, lean)
	else: drum("concrete", Vector3(0, 0, -1.0), 0.3, 0.22, 1.1, CONC, true, 6)
	if open:
		box("paint", Vector3(0, 0.03, 0.35), Vector3(0.95, 0.03, 2.0), Color(0.008, 0.007, 0.006), false)
		heap(Vector3(1.25, 0, 0.3), 0.8, 0.55, MUD * 1.4, 0.8)
	else: heap(Vector3(0, -0.1, 0.35), 0.62, 0.32, MUD * 1.7)
	frame = keep

# Lines carried over a street from pole to pole.
func pole(where: Vector3, yaw := 0.0, tall := 8.5) -> void:
	tube("paint", where, where + Vector3(0.1, tall, 0), 0.13, PLANK, true, 7)
	var b := Basis(Vector3.UP, yaw)
	for y in [tall - 0.5, tall - 1.3]:
		box("paint", where + Vector3.UP * y, Vector3(2.0, 0.12, 0.12), PLANK, false, Vector3(0, yaw, 0.04))
		for x in [-0.85, -0.4, 0.4, 0.85]: drum("paint", where + Vector3.UP * (y + 0.06) + b * Vector3(x, 0, 0), 0.05, 0.03, 0.14, Color(0.4, 0.5, 0.45), false, 6)
