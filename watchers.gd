extends Node3D
# The eye is always watching. Outside Journey (which has its own), this puts eyes on the walls round
# wherever you are, in any map, and one very large one high in the sky. Looks only: no collision.
# Which wall has an eye depends on the cell and the map, never on chance, so it is there again.

const Eyes = preload("res://sky/eyes.gd")

# A 2D eye for menus and screens. `follow` makes it look at the pointer.
class ScreenEye extends ColorRect:
	const CODE := """
shader_type canvas_item;
uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float dilate = 0.45;
uniform float fade = 1.0;
uniform vec3 iris : source_color = vec3(0.55, 0.95, 0.8);
%s
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec4 made = draw_eye(p, open, gaze, dilate, iris, vec3(0.05, 0.02, 0.08), TIME);
	COLOR = vec4(made.rgb, made.a * fade * smoothstep(0.0, 0.15, open));
}
"""
	static var shader: Shader
	var follow := true
	var wait := 0.0             # seconds before it opens
	var age := 0.0
	var shut_at := INF          # seconds after which it shuts again
	var opening := 0.0

	func _init(side: float = 200.0, iris: Color = Color(0.55, 0.95, 0.8), fade: float = 1.0) -> void:
		if not shader:
			shader = Shader.new()
			shader.code = CODE % Eyes.EYE_CODE
		var made := ShaderMaterial.new()
		made.shader = shader
		made.set_shader_parameter("iris", iris)
		made.set_shader_parameter("fade", fade)
		made.set_shader_parameter("open", 0.0)
		material = made
		size = Vector2(side, side)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		age += delta
		var want := 1.0 if age > wait and age < shut_at else 0.0
		opening = move_toward(opening, want, delta * (2.4 if want > opening else 6.0))
		var blink := 0.0 if fposmod((age + position.x * 0.01) * 0.23, 1.0) > 0.025 else 1.0
		(material as ShaderMaterial).set_shader_parameter("open", opening * (1.0 - blink))
		if follow:
			var to := get_viewport().get_mouse_position() - (global_position + size * 0.5)
			var look := (to / maxf(600.0, to.length())) * Vector2(0.3, -0.16)
			(material as ShaderMaterial).set_shader_parameter("gaze", look)

var game
var cell := 14.0
var reach := 2                  # cells each way
var seed_base := 0
var walls: Dictionary = {}      # cell -> eye node, or null when there is none there
var queue: Array = []
var sky: MeshInstance3D
var no_sky := false              # the map has a great eye of its own, built into it
var age := 0.0

static func haunt(owner_game, parent: Node, map: int, open_world: bool):
	var made = new()
	made.name = "Watchers"
	made.game = owner_game
	made.seed_base = map
	if open_world:
		made.cell = 34.0
	# Jurassic Island stays grounded: no great eye over the jungle (its wall eyes are unchanged).
	made.no_sky = map == MapCatalog.QUARRY or map == MapCatalog.DUSTBOWL or map == MapCatalog.JURASSIC
	parent.add_child(made)
	return made

func _ready() -> void:
	sky = Eyes.celestial(430.0, Color(0.55, 0.95, 0.8))
	sky.visible = not no_sky
	add_child(sky)

func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	age += delta
	var at := camera.global_position
	# The one above hangs in the same quarter of the sky wherever you go.
	sky.global_position = at + Vector3(-0.45, 0.5, -0.74) * 620.0
	_watch(sky, camera, delta, 0.0)
	var here := Vector3i((at / cell).floor())
	if queue.is_empty():
		for x in range(-reach, reach + 1):
			for y in range(-1, 2):
				for z in range(-reach, reach + 1):
					var key := here + Vector3i(x, y, z)
					if not walls.has(key):
						queue.append(key)
		for key in walls.keys():
			var off: Vector3i = key - here
			if maxi(absi(off.x), maxi(absi(off.y), absi(off.z))) > reach + 1:
				if walls[key]:
					walls[key].queue_free()
				walls.erase(key)
	for i in mini(3, queue.size()):
		var key: Vector3i = queue.pop_back()
		if not walls.has(key):
			walls[key] = _place(key)
	for key in walls:
		var node: MeshInstance3D = walls[key]
		if node:
			_watch(node, camera, delta, 26.0)

# Looks at you, wider the nearer you are, and blinks.
func _watch(node: MeshInstance3D, camera: Camera3D, delta: float, range_: float) -> void:
	var to := camera.global_position - node.global_position
	var far := to.length()
	var local := node.global_basis.orthonormalized().inverse() * (to / maxf(far, 0.01))
	if node == sky:
		local = Vector3(sin(age * 0.11) * 0.4, -0.5, 1.0).normalized()
	var material: ShaderMaterial = node.material_override
	var open := 1.0 if range_ == 0.0 or far < range_ else 0.0
	var now: float = node.get_meta("open", 0.0)
	now = move_toward(now, open, delta * 0.9)
	node.set_meta("open", now)
	var blink := 0.0 if fposmod(age * 0.17 + node.position.x * 0.31, 1.0) > 0.03 else 1.0
	material.set_shader_parameter("open", now * (1.0 - blink))
	material.set_shader_parameter("gaze", Vector2(clampf(local.x * 0.3, -0.22, 0.22), clampf(local.y * 0.16, -0.1, 0.1)))
	material.set_shader_parameter("dilate", clampf(1.0 - far / 30.0, 0.1, 1.0))
	if material.next_pass != null:             # the sky eye's halo moves with its lids and gaze
		var halo: ShaderMaterial = material.next_pass
		halo.set_shader_parameter("open", now * (1.0 - blink))
		halo.set_shader_parameter("gaze", Vector2(clampf(local.x * 0.3, -0.22, 0.22), clampf(local.y * 0.16, -0.1, 0.1)))
		halo.set_shader_parameter("dilate", clampf(1.0 - far / 30.0, 0.1, 1.0))

# A flat patch of wall in this cell, if it was chosen to have one.
func _place(key: Vector3i) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, seed_base, 661])
	if rng.randf() > 0.5:
		return null
	var from := (Vector3(key) + Vector3(rng.randf(), rng.randf(), rng.randf())) * cell
	var angle := rng.randf() * TAU
	var space := get_world_3d().direct_space_state
	for turn in 4:
		var way := Vector3(cos(angle + turn * PI / 2), 0, sin(angle + turn * PI / 2))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * cell * 1.4, 1))
		if hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y) > 0.15:
			continue
		var wide := rng.randf_range(1.1, 2.4) * (1.0 if cell < 20.0 else 2.6)
		var normal: Vector3 = hit.normal
		var side := normal.cross(Vector3.UP).normalized()
		# All four corners must be on the same wall, or it would hang in the air.
		var flat := true
		for corner in [Vector2(-0.45, -0.25), Vector2(0.45, -0.25), Vector2(-0.45, 0.25), Vector2(0.45, 0.25)]:
			var start: Vector3 = hit.position + normal * 0.5 + side * corner.x * wide + Vector3.UP * corner.y * wide
			var check := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start - normal * 0.7, 1))
			if check.is_empty() or (check.normal as Vector3).dot(normal) < 0.95 or absf((start - (check.position as Vector3)).dot(normal) - 0.5) > 0.05:
				flat = false
				break
		if not flat:
			continue
		var node := Eyes.mounted(wide, Color(0.55, 0.95, 0.8) if rng.randf() < 0.6 else Color(0.72, 0.45, 1.0))
		add_child(node)
		node.global_transform = Transform3D(Basis.looking_at(-normal), hit.position + normal * 0.06).scaled_local(Vector3.ONE * wide)
		return node
	return null
