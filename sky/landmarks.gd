extends RefCounted
# Famous things, lifted out of their own cities and set down in this one as easter eggs:
# the pyramids of Giza, an iron tower from Paris, the clock tower from Westminster, a
# needle from Seattle and the Colosseum. Each is built bigger than life and from solid
# blocks, so all of it can be climbed, and each has a gun waiting on top. No signs say
# what they are.

# Where each stands (world x, z), and how far out its footing reaches.
static var SITES := {
	"giza": {"at": Vector2(1000.0, -120.0), "foot": 135.0},
	"eiffel": {"at": Vector2(-640.0, 330.0), "foot": 80.0},
	"bigben": {"at": Vector2(300.0, 480.0), "foot": 24.0},
	"needle": {"at": Vector2(-420.0, -520.0), "foot": 42.0},
	"colosseum": {"at": Vector2(560.0, 560.0), "foot": 100.0},
}
const CLEAR := 36.0     # towers keep this much further off than the footing

# A world can set its landmarks down somewhere else (same keys, new "at").
static func place(sites: Dictionary) -> void:
	SITES = sites

# Whether a city block is given over to a landmark, so no tower is built on it.
static func clears(bx: int, bz: int, block: float) -> bool:
	var middle := Vector2((bx + 0.5) * block, (bz + 0.5) * block)
	for key in SITES:
		if middle.distance_to(SITES[key].at) < float(SITES[key].foot) + CLEAR + block * 0.5:
			return true
	return false

# Whether a spot is on a landmark's footing, so nothing else is built there.
static func blocks(at: Vector3, half: float) -> bool:
	var here := Vector2(at.x, at.z)
	for key in SITES:
		if here.distance_to(SITES[key].at) < float(SITES[key].foot) + half:
			return true
	return false

var world
var stone: StandardMaterial3D
var sand: StandardMaterial3D
var iron: StandardMaterial3D
var clock_face: StandardMaterial3D
var gold: StandardMaterial3D

func build(owner_world) -> void:
	world = owner_world
	stone = _weathered(Color(0.25, 0.23, 0.21))
	sand = _weathered(Color(0.27, 0.225, 0.165))
	iron = _weathered(Color(0.15, 0.14, 0.14))
	clock_face = world.glow(Color(0.8, 0.58, 0.24))
	gold = world.glow(Color(1.0, 0.8, 0.4))
	_giza(SITES.giza.at)
	_eiffel(SITES.eiffel.at)
	_bigben(SITES.bigben.at)
	_needle(SITES.needle.at)
	_colosseum(SITES.colosseum.at)

# ---------------------------------------------------------------- helpers

# The same weathering the city's walls carry, kept as its own material (a textured one is
# not batched away) so the biome's tint reaches it.
func _weathered(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = world.matte(color)
	material.albedo_texture = world.Batch.grain()
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.125
	return material

# A support column the width of what stands on it, up from the ground like a tower.
func _stem(at: Vector2, wide: float, deep: float, top: float) -> void:
	world.block(world, Vector3(at.x, top * 0.5, at.y), Vector3(wide, top, deep), world.concrete_types[0], -1, 0.0, true)

# What a landmark stands on: a floating island of sandstone, the full width of its base at the
# top and stepping in below like an upturned stair, so it reads as ground and not as a tower.
func _island(at: Vector2, wide: float, deep: float, top: float) -> void:
	var thick := [6.0, 8.0, 9.0, 10.0, 11.0]
	var shrink := [1.0, 0.82, 0.62, 0.42, 0.22]
	var y := top
	for i in thick.size():
		y -= thick[i]
		world.block(world, Vector3(at.x, y + thick[i] * 0.5, at.y), Vector3(wide * shrink[i], thick[i], deep * shrink[i]), sand, -1, 0.0, true)

func _b(at: Vector3, size: Vector3, material: Material, rim: int = -1, turn: float = 0.0) -> StaticBody3D:
	return world.block(world, at, size, material, rim, turn)

# A solid beam from one point to another.
func _beam(a: Vector3, b: Vector3, thick: float, material: Material) -> void:
	var d := b - a
	var body := _b((a + b) * 0.5, Vector3(thick, d.length(), thick), material)
	body.basis = Basis(Quaternion(Vector3.UP, d.normalized()))

func _gun(at: Vector3, kind: String) -> void:
	world.add_loot(at, kind)

# ---------------------------------------------------------------- Giza

# Stepped, so a pyramid is a stair to the top. `foot` is the middle of its base.
func _pyramid(foot: Vector3, wide: float, tall: float) -> Vector3:
	var tiers := ceili(tall / 1.5)
	for i in tiers:
		var w := lerpf(wide, wide * 0.08, float(i) / tiers)
		_b(Vector3(foot.x, foot.y + i * 1.5 + 0.75, foot.z), Vector3(w, 1.5, w), sand)
	var top := Vector3(foot.x, foot.y + tiers * 1.5, foot.z)
	world.decoration(world, top + Vector3(0, 2.0, 0), world.box_mesh(Vector3(3, 4, 3)), gold)
	return top

func _giza(at: Vector2) -> void:
	var plinth := 560.0
	# Three pyramids with their bases touching, so you can walk from one to the next, and the
	# Sphinx in front. Each stands on an island exactly as wide as its base.
	var great_at := Vector2(at.x - 55.0, at.y)
	var second_at := Vector2(at.x + 36.0, at.y + 18.0)
	var third_at := Vector2(at.x + 93.0, at.y + 40.0)
	var sphinx_at := Vector2(at.x - 55.0, at.y + 80.0)
	_island(great_at, 110.0, 110.0, plinth)
	_island(second_at, 74.0, 74.0, plinth)
	_island(third_at, 46.0, 46.0, plinth)
	_island(sphinx_at, 44.0, 24.0, plinth)
	var great := _pyramid(Vector3(great_at.x, plinth, great_at.y), 110.0, 66.0)
	var second := _pyramid(Vector3(second_at.x, plinth, second_at.y), 74.0, 45.0)
	var third := _pyramid(Vector3(third_at.x, plinth, third_at.y), 46.0, 28.0)
	_gun(great + Vector3(0, 1.2, 0), "sniper")
	_gun(second + Vector3(0, 1.2, 0), "launcher")
	_gun(third + Vector3(0, 1.2, 0), "shotgun")
	var sphinx := Vector3(sphinx_at.x, plinth, sphinx_at.y)
	_b(sphinx + Vector3(0, 4.0, 0), Vector3(34, 8, 11), sand)
	_b(sphinx + Vector3(-19, 8.5, 0), Vector3(9, 11, 9), sand)
	_b(sphinx + Vector3(-24, 1.5, -4.5), Vector3(12, 3, 3), sand)
	_b(sphinx + Vector3(-24, 1.5, 4.5), Vector3(12, 3, 3), sand)
	_gun(sphinx + Vector3(8, 9.2, 0), "flak")

# ---------------------------------------------------------------- Paris

func _eiffel(at: Vector2) -> void:
	# Height, and how far the four legs stand from the middle at that height.
	var levels := [[0.0, 64.0], [240.0, 38.0], [470.0, 20.0], [620.0, 9.0], [780.0, 1.0]]
	var thick := [7.0, 6.0, 4.5, 3.0]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for i in levels.size() - 1:
				var a := Vector3(at.x + sx * levels[i][1], levels[i][0], at.y + sz * levels[i][1])
				var b := Vector3(at.x + sx * levels[i + 1][1], levels[i + 1][0], at.y + sz * levels[i + 1][1])
				_beam(a, b, thick[i], iron)
	# The three floors you can stand on, and a gun on each.
	var floors := [[240.0, 92.0, "shotgun"], [470.0, 56.0, "launcher"], [620.0, 34.0, "sniper"]]
	for fi in floors.size():
		var f: Array = floors[fi]
		_b(Vector3(at.x, float(f[0]) - 1.0, at.y), Vector3(f[1], 2, f[1]), iron)
		_gun(Vector3(at.x + float(f[1]) * 0.3, float(f[0]) + 1.2, at.y - float(f[1]) * 0.3), f[2])
		_gun(Vector3(at.x - float(f[1]) * 0.3, float(f[0]) + 1.2, at.y + float(f[1]) * 0.3), ["rail", "glaive", "thump"][fi])
	_b(Vector3(at.x, 700.0, at.y), Vector3(3, 160, 3), iron)
	world.decoration(world, Vector3(at.x, 786.0, at.y), world.box_mesh(Vector3(6, 6, 6)), gold)

# ---------------------------------------------------------------- Westminster

func _bigben(at: Vector2) -> void:
	_b(Vector3(at.x, 280.0, at.y), Vector3(14, 560, 14), stone)
	_b(Vector3(at.x, 559.0, at.y), Vector3(30, 2, 30), stone)
	_b(Vector3(at.x, 580.0, at.y), Vector3(20, 40, 20), stone)
	# A glowing face on each side, standing proud of the wall so it never fights it.
	for side in 4:
		var turn := side * PI * 0.5
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var disc := CylinderMesh.new()
		disc.top_radius = 7.0
		disc.bottom_radius = 7.0
		disc.height = 1.6
		var face: MeshInstance3D = world.decoration(world, Vector3(at.x, 583.0, at.y) + out * 10.4, disc, clock_face)
		face.rotation = Vector3(PI * 0.5 if side % 2 == 0 else 0.0, 0.0, PI * 0.5 if side % 2 == 1 else 0.0)
	for i in 4:
		var w := 18.0 - 4.0 * i
		_b(Vector3(at.x, 605.0 + i * 10.0, at.y), Vector3(w, 10, w), stone)
	_b(Vector3(at.x, 660.0, at.y), Vector3(2, 40, 2), iron)
	world.decoration(world, Vector3(at.x, 682.0, at.y), world.box_mesh(Vector3(3, 3, 3)), gold)
	_gun(Vector3(at.x + 11.0, 561.2, at.y + 11.0), "laser")

# ---------------------------------------------------------------- Seattle

func _needle(at: Vector2) -> void:
	_b(Vector3(at.x, 300.0, at.y), Vector3(7, 600, 7), iron)
	world.disc(world, Vector3(at.x, 603.5, at.y), 30.0, 8.0, iron)
	world.disc(world, Vector3(at.x, 608.5, at.y), 38.0, 2.0, stone, 1)
	world.disc(world, Vector3(at.x, 615.5, at.y), 15.0, 12.0, iron)
	_b(Vector3(at.x, 677.5, at.y), Vector3(1.6, 112, 1.6), iron)
	world.decoration(world, Vector3(at.x, 735.0, at.y), world.box_mesh(Vector3(3, 3, 3)), gold)
	_gun(Vector3(at.x + 24.0, 610.8, at.y), "flak")
	_gun(Vector3(at.x - 24.0, 610.8, at.y), "laser")

# ---------------------------------------------------------------- Rome

# A ring of wall of `count` pieces round an ellipse, alternate pieces of the two heights.
func _ring(at: Vector2, floor_y: float, a: float, b: float, count: int, depth: float, heights: Array, material: Material) -> void:
	for i in count:
		var t := TAU * (i + 0.5) / count
		var p := Vector2(a * cos(t), b * sin(t))
		var tangent := Vector2(-a * sin(t), b * cos(t))
		var long := tangent.length() * TAU / count * 1.04
		var h: float = heights[i % 2]
		_b(Vector3(at.x + p.x, floor_y + h * 0.5, at.y + p.y), Vector3(long, h, depth), material, -1, atan2(-tangent.y, tangent.x))

func _colosseum(at: Vector2) -> void:
	var y := 540.0
	# The ground it stands on is nine columns side by side, following the oval of the wall.
	var slices := 9
	for i in slices:
		var x := (i + 0.5) / slices * 2.0 - 1.0
		var deep := 2.0 * 68.0 * sqrt(maxf(0.0, 1.0 - x * x)) + 10.0
		_stem(Vector2(at.x + x * 88.0, at.y), 2.0 * 88.0 / slices + 0.2, deep, y)
	# The outer wall with its arches, then the seating stepping down towards the sand.
	_ring(at, y, 88.0, 68.0, 28, 6.0, [38.0, 24.0], stone)
	_ring(at, y, 75.7, 58.5, 24, 7.0, [12.0, 12.0], sand)
	_ring(at, y, 65.0, 50.0, 22, 7.0, [8.0, 8.0], sand)
	_ring(at, y, 54.6, 42.2, 18, 7.0, [4.0, 4.0], sand)
	_gun(Vector3(at.x, y + 1.2, at.y), "launcher")
	_gun(Vector3(at.x + 30.0, y + 1.2, at.y - 14.0), "shotgun")
