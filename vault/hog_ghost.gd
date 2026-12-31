extends "res://vault/hog_kit.gd"
# Only what the hogs did. Hobb County stands in the big city as it was before them (metro/hobb.gd, the
# kit's `calm`): this runs the same plans again and throws away all that is standing there already, so
# what is left falls where it belongs: on the beds, down the aisle, along the rails. See metro/ruin.gd.
var area := Rect2()
var depth := 0               # inside one of the county's own pieces
var waste := Bag.new()
var spare := Sheet.new()

func _wanted(near: Vector3) -> bool: return area.has_point(Vector2(near.x, near.z))

func _bag(mat: String, near: Vector3) -> Bag:
	if (depth > 0 or mat in ["gore", "murk"]) and _wanted(near): return super(mat, near)
	waste = Bag.new()
	return waste

func _sheet(skin: String, near: Vector3) -> Sheet:
	if depth > 0 and _wanted(near): return super(skin, near)
	spare = Sheet.new()
	return spare

func _collide(shape: Shape3D, xf: Transform3D) -> void:
	if depth > 0 and _wanted(xf.origin): super(shape, xf)

func _own(what: Callable) -> void:
	depth += 1
	what.call()
	depth -= 1

# ---- standing there already
func car(_w: Vector3, _y: float, _a := -1, _b := -1, _p := 1.0) -> void: pass
func tree(_w: Vector3, _s := 1.0, _g := Color.BLACK) -> void: pass
func planter(_a: float, _b: float, _c: float, _d: float, _y := 0.0) -> void: pass
func pool(_w: Vector3, _warm := true, _r := 7.0) -> void: pass
func grave(_w: Vector3, _y: float, _o := false) -> void: pass
func spray(_n: String, _w: Vector3, _o: Vector3, _r: Vector2, _u := Vector3.UP) -> void: pass

# ---- theirs
func box(mat: String, centre: Vector3, size: Vector3, col: Color, solid := true, turn := Vector3.ZERO) -> void:
	super(mat, centre + (Vector3.UP * 0.008 if depth == 0 else Vector3.ZERO), size, col, solid, turn)
func lit(centre: Vector3, size: Vector3, col: Color, power := 0.7, turn := Vector3.ZERO) -> void:
	if depth > 0: super(centre, size, col, power, turn)
	elif col == HELL and power > 0.0: _own(func(): super.lit(centre, size * 1.03 + Vector3.ONE * 0.025, col, power, turn))
func light(where: Vector3, aim: Vector3, reach := 18.0, energy := 5.0, col := Color(1.0, 0.76, 0.48), angle := 52.0) -> void:
	if _wanted(frame * where) and (depth > 0 or col in [HELL, SICK, PALE]): super(where, aim, reach, energy, col, angle)
func shine(where: Vector3, col: Color, radius: float, power := 0.4) -> void:
	if _wanted(frame * where): super(where, col, radius, power)
func words(text: String, where: Vector3, yaw: float, high: float, col: Color) -> void:
	if depth > 0: super(text, where, yaw, high, col)
	elif CALM.has(text) and _wanted(frame * where): _own(func():      # nailed over the old name
		var out := Basis(Vector3.UP, yaw) * Vector3.BACK
		super.box("paint", where + out * 0.10, Vector3(text.length() * high * 0.74 + 0.4, high * 1.5, 0.06), PLANK * 0.7, false, Vector3(0, yaw, 0.02))
		super.words(text, where + out * 0.15, yaw, high, col))
func board(text: String, where: Vector3, yaw: float, high: float, col: Color, back := Color(0.07, 0.065, 0.10), room := 40.0) -> void:
	if depth > 0: super(text, where, yaw, high, col, back, room)
	elif CALM.has(text) and _wanted(frame * where): _own(func(): super.board(text, where + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.16), yaw, high * 1.12, col, back, room))
func blade(_t: String, _x: float, _z: float, _y: float, _h: float, _c: Color) -> void: pass
func stain(where: Vector3, wide := 1.4) -> void: _own(func(): super.stain(where, wide))
func side_of_meat(hook: Vector3, size := 1.0, yaw := 0.0) -> void: _own(func(): super.side_of_meat(hook, size, yaw))
func meat_rail(a: Vector3, b: Vector3, high := 4.2, posts := true) -> void: _own(func(): super.meat_rail(a, b, high, posts))
func candle(where: Vector3, tall := 0.24) -> void: _own(func(): super.candle(where, tall))
func candles(where: Vector3, wide: float, count: int) -> void: _own(func(): super.candles(where, wide, count))
func skull(where: Vector3, size := 1.0, yaw := 0.0) -> void: _own(func(): super.skull(where, minf(size, 3.0), yaw))
func bones(where: Vector3, r: float, count := 26) -> void: _own(func(): super.bones(where, r * 1.07, count))
func body_bag(where: Vector3, yaw := 0.0) -> void: _own(func(): super.body_bag(where, yaw))
func sandbags(a: Vector3, b: Vector3, rows := 3) -> void: _own(func(): super.sandbags(a, b, rows))
func boarded(centre: Vector3, wide: float, tall: float, yaw := 0.0) -> void: _own(func(): super.boarded(centre, wide, tall, yaw))
func cage(where: Vector3, size := Vector3(2.4, 2.2, 2.4), yaw := 0.0, full := true) -> void: _own(func(): super.cage(where, size, yaw, full))
func litter(w: float, d: float, count: int) -> void: _own(func(): super.litter(w, d, count))
