extends Node3D
# Ambient residents: simple, cheap, non-hostile walkers. They have no collision and no combat
# state; they exist to make the city feel lived in. The world says where they walk
# (crowd_paths(): loops of world points, at the height of the floor they walk on).

var world
var people: Array = []

const SHIRTS := [Color(0.85, 0.2, 0.3), Color(0.2, 0.55, 0.9), Color(0.9, 0.7, 0.15),
	Color(0.3, 0.8, 0.45), Color(0.7, 0.3, 0.85), Color(0.9, 0.9, 0.9)]

func setup(owner_world) -> void:
	world = owner_world
	var paths: Array = world.crowd_paths()
	for i in paths.size() * 4:
		var path: Array = paths[i % paths.size()]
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
		person.position = start + Vector3(0, 0.05, 0)
		add_child(person)
		people.append({"node": person, "path": path, "index": (i + 1) % path.size(), "speed": 1.2 + (i % 5) * 0.18})

func _process(delta: float) -> void:
	for person in people:
		var node: Node3D = person.node
		var path: Array = person.path
		var target: Vector3 = path[person.index]
		var to := Vector3(target.x - node.position.x, 0, target.z - node.position.z)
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
