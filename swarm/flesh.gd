extends RefCounted
# Builds lumpy, vertex-coloured organic meshes: heads, teeth, hair, straps. One surface to a paint.

const SKIN := 0     # sweating flesh
const WET := 1      # teeth, gums, raw meat
const EYE := 2      # wet, and catches what little light there is
const MATTE := 3    # hair, cloth, leather, straw

var tools: Array = []
var counts: Array = [0, 0, 0, 0]
static var _paints := {}

func _init() -> void:
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)

static func paint(kind: int) -> StandardMaterial3D:
	if _paints.has(kind):
		return _paints[kind]
	var made := StandardMaterial3D.new()
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true
	made.roughness = [0.55, 0.22, 0.06, 0.95][kind]
	if kind == EYE:
		made.emission_enabled = true
		made.emission = Color(0.55, 0.52, 0.36)
		made.emission_energy_multiplier = 0.07
	if kind == SKIN:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.09
		noise.fractal_octaves = 4
		var bumps := NoiseTexture2D.new()
		bumps.noise = noise
		bumps.seamless = true
		bumps.as_normal_map = true
		bumps.bump_strength = 7.0
		made.normal_enabled = true
		made.normal_texture = bumps
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 9.0
	_paints[kind] = made
	return made

## A closed grid, `rings` from one pole to the other and `sides` round; `at(ring, side)` gives each
## vertex as [position, colour].
func grid(kind: int, rings: int, sides: int, at: Callable) -> void:
	var st: SurfaceTool = tools[kind]
	var base: int = counts[kind]
	for i in rings:
		for j in sides:
			var v: Array = at.call(i, j)
			st.set_color(v[1])
			st.add_vertex(v[0])
	for i in rings - 1:
		for j in sides:
			var a := base + i * sides + j
			var b := base + i * sides + (j + 1) % sides
			for index in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(index)
	counts[kind] = base + rings * sides

## A tube through `points`, `radii` thick at each; thin ends close it. `tints` is one colour or one
## for each point; `squash` flattens it across and up.
func tube(kind: int, points: Array, radii: Array, tints: Variant, sides: int = 6, squash: Vector2 = Vector2.ONE) -> void:
	var n := points.size()
	grid(kind, n, sides, func(i: int, j: int) -> Array:
		var t: Vector3 = ((points[mini(i + 1, n - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref := Vector3.UP if absf(t.y) < 0.95 else Vector3.RIGHT
		var u := t.cross(ref).normalized()
		var v := u.cross(t)
		var a := TAU * j / sides
		var r: float = radii[i]
		return [(points[i] as Vector3) + (u * cos(a) * squash.x + v * sin(a) * squash.y) * r, tints[i] if tints is Array else tints])

func ball(kind: int, at: Vector3, r: float, tint: Color, sides: int = 9, squash: Vector3 = Vector3.ONE) -> void:
	grid(kind, sides, sides, func(i: int, j: int) -> Array:
		var lat := PI * i / (sides - 1) - PI / 2
		var lon := TAU * j / sides
		return [at + Vector3(sin(lon) * cos(lat), sin(lat), -cos(lon) * cos(lat)) * squash * r, tint])

func mesh() -> ArrayMesh:
	var made := ArrayMesh.new()
	for kind in 4:
		if int(counts[kind]) == 0:
			continue
		var st: SurfaceTool = tools[kind]
		st.generate_normals()
		st.commit(made)
		made.surface_set_material(made.get_surface_count() - 1, paint(kind))
	return made
