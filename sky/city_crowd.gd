extends Node3D
# Ambient residents: simple, cheap, non-hostile walkers on the sidewalks. They have no
# collision and no combat state; they exist to make the city feel lived in.

var world
var people: Array = []

const PATHS := [
	[Vector3(-30, 0, 30), Vector3(30, 0, 30), Vector3(30, 0, -30), Vector3(-30, 0, -30)],
	[Vector3(-60, 0, 28), Vector3(60, 0, 28), Vector3(60, 0, 20), Vector3(-60, 0, 20)],
	[Vector3(-20, 0, 56), Vector3(20, 0, 56), Vector3(20, 0, 76), Vector3(-20, 0, 76)],
	[Vector3(84, 0, -60), Vector3(84, 0, 60), Vector3(76, 0, 60), Vector3(76, 0, -60)],
]

const SHIRTS := [Color(0.85, 0.2, 0.3), Color(0.2, 0.55, 0.9), Color(0.9, 0.7, 0.15),
	Color(0.3, 0.8, 0.45), Color(0.7, 0.3, 0.85), Color(0.9, 0.9, 0.9)]

func setup(owner_world) -> void:
	world = owner_world
	for i in 24:
		var path: Array = PATHS[i % PATHS.size()]
		var person := Node3D.new()
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.3
		capsule.height = 1.3
		body.mesh = capsule
		body.material_override = _mat(SHIRTS[i % SHIRTS.size()])
		body.position.y = 0.85
		person.add_child(body)
		var head := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.22
		sphere.height = 0.44
		head.mesh = sphere
		head.material_override = _mat(Color(0.75, 0.6, 0.5))
		head.position.y = 1.7
		person.add_child(head)
		var start: Vector3 = path[i % path.size()]
		person.position = Vector3(start.x, world.HOME_Y + 0.25, start.z)
		add_child(person)
		people.append({"node": person, "path": path, "index": (i + 1) % path.size(), "speed": 1.2 + (i % 5) * 0.18})

func _process(delta: float) -> void:
	for person in people:
		var node: Node3D = person.node
		var path: Array = person.path
		var target: Vector3 = path[person.index]
		var at := Vector3(node.position.x, 0, node.position.z)
		var to := Vector3(target.x, 0, target.z) - at
		if to.length() < 0.6:
			person.index = (person.index + 1) % path.size()
			continue
		var dir := to.normalized()
		node.position += dir * person.speed * delta
		node.rotation.y = atan2(-dir.x, -dir.z)

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat
