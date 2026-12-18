extends RefCounted
# The port's off-worlders, original to this game: tall stalk-eyed traders, and short hooded scrappers
# in brown robes with one green lens. They are townsfolk like any other (civilians.gd).

const Builder := preload("res://arena_builder.gd")
const Civilians := preload("res://civilians.gd")

static func _part(rig: Node3D, mesh: Mesh, at: Vector3, color: Color, glow: float = 0.0, turn: Vector3 = Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Builder.create_material(color, 0.15, 0.75, color if glow > 0.0 else Color.BLACK, glow)
	node.position = at
	node.rotation = turn
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(node)

static func _ball(r: float, tall: float = 2.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * tall
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh

static func _tube(top: float, bottom: float, h: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = 10
	return mesh

# Lanky, grey-green, a wide flat head with two eyes on stalks and an orange trader's coat.
static func trader(rig: Node3D) -> void:
	var skin := Color(0.42, 0.55, 0.45)
	var coat := Color(0.72, 0.34, 0.1)
	for side in [-1.0, 1.0]:
		_part(rig, _tube(0.07, 0.1, 0.8), Vector3(side * 0.16, 0.4, 0), Color(0.16, 0.12, 0.1))
		_part(rig, _tube(0.05, 0.06, 0.85), Vector3(side * 0.34, 1.12, 0), coat, 0.0, Vector3(0, 0, side * 0.14))
		_part(rig, _ball(0.09), Vector3(side * 0.41, 0.66, 0), skin)
		_part(rig, _tube(0.035, 0.05, 0.3), Vector3(side * 0.2, 1.98, -0.02), skin, 0.0, Vector3(0, 0, -side * 0.35))
		_part(rig, _ball(0.09), Vector3(side * 0.26, 2.14, -0.02), Color(0.95, 0.85, 0.5))
		_part(rig, _ball(0.04), Vector3(side * 0.26, 2.14, -0.1), Color(0.03, 0.02, 0.02))
	_part(rig, _tube(0.2, 0.33, 0.95), Vector3(0, 1.15, 0), coat)
	_part(rig, _tube(0.23, 0.23, 0.08), Vector3(0, 1.0, 0), Color(0.12, 0.08, 0.06))
	_part(rig, _ball(0.3, 1.1), Vector3(0, 1.82, 0), skin)
	_part(rig, _tube(0.1, 0.14, 0.14), Vector3(0, 1.73, -0.3), skin, 0.0, Vector3(PI * 0.5, 0, 0))

# Knee-high-and-a-bit: a long hooded robe, one green lens in the shadow of the hood, a bag of scrap.
static func scrapper(rig: Node3D) -> void:
	var cloth := Color(0.3, 0.17, 0.08)
	var fold := Color(0.19, 0.1, 0.05)
	var brass := Color(0.6, 0.45, 0.18)
	for side in [-1.0, 1.0]:
		_part(rig, _ball(0.1, 1.2), Vector3(side * 0.13, 0.07, -0.06), Color(0.14, 0.1, 0.08))
		_part(rig, _tube(0.06, 0.13, 0.42), Vector3(side * 0.28, 0.56, -0.03), fold, 0.0, Vector3(0, 0, side * 0.55))
		_part(rig, _ball(0.06), Vector3(side * 0.4, 0.4, -0.04), brass)
	_part(rig, _tube(0.16, 0.38, 0.76), Vector3(0, 0.44, 0), cloth)
	_part(rig, _tube(0.27, 0.29, 0.06), Vector3(0, 0.46, 0), Color(0.55, 0.3, 0.12))
	_part(rig, _ball(0.24), Vector3(0, 0.98, 0.02), cloth)
	_part(rig, _tube(0.0, 0.17, 0.3), Vector3(0, 1.15, 0.13), cloth, 0.0, Vector3(0.75, 0, 0))
	_part(rig, _ball(0.17), Vector3(0, 0.95, -0.1), Color(0.02, 0.01, 0.02))
	_part(rig, _ball(0.055), Vector3(0, 0.97, -0.27), Color(0.3, 1.0, 0.45), 2.4)
	_part(rig, _ball(0.2), Vector3(0, 0.6, 0.3), Color(0.35, 0.26, 0.16))

static func build(root: Node3D, ground: Callable, crowd = null) -> void:
	if crowd == null:
		crowd = Civilians.new()
		crowd.name = "Civilians"
		root.add_child(crowd)
	for spot in [[48.0, -90.0, 0.4], [70.0, -95.0, -2.2], [84.0, -86.0, 2.6]]:
		crowd.add_creature("idle", trader, ground.call(spot[0], spot[1], 0.0), spot[2], 2.0)
	for spot in [[52.0, -96.0, 1.0], [53.6, -95.0, -1.4], [76.0, -88.0, 0.2], [77.4, -89.4, 2.9]]:
		crowd.add_creature("work", scrapper, ground.call(spot[0], spot[1], 0.0), spot[2], 1.2)
	for line in [[46.0, -84.0, 66.0, -84.0, 0.0], [58.0, -103.0, 82.0, -101.0, 0.7], [80.0, -83.0, 62.0, -92.0, 1.3]]:
		var p = crowd.add_creature("walk", scrapper, ground.call(line[0], line[1], 0.0), 0.0, 1.2)
		p.b = ground.call(line[2], line[3], 0.0)
		p.offset = line[4]
		p.speed = 1.6
