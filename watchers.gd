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

# Where in the sky the great one hangs: high enough to clear the rooftops of every skyline.
const SKY_WAY := Vector3(-0.375, 0.7, -0.608)
var sky_way := SKY_WAY

var game
var cell := 14.0
var reach := 2                  # cells each way
var seed_base := 0
var walls: Dictionary = {}      # cell -> eye node, or null when there is none there
var queue: Array = []
var sky: MeshInstance3D
var no_sky := false              # the map has a great eye of its own, built into it
var grounded := false            # Jurassic Island: the park watches through security cameras, not eyes
static var _camera_parts := {}
var age := 0.0
var weather

static func haunt(owner_game, parent: Node, map: int, open_world: bool):
	var made = new()
	made.name = "Watchers"
	made.game = owner_game
	made.seed_base = map
	if open_world:
		made.cell = 34.0
	# Jurassic Island stays grounded: no great eye over the jungle.
	made.no_sky = map == MapCatalog.QUARRY or map == MapCatalog.DUSTBOWL or map == MapCatalog.JURASSIC
	# And nothing supernatural on its walls: the watching is done by the park's own cameras.
	made.grounded = map == MapCatalog.JURASSIC
	# Salvage Yard stands among towers on that side; the other side of its sky is open.
	if map == MapCatalog.YARD:
		made.sky_way = SKY_WAY.rotated(Vector3.UP, PI)
	# Over the strip at Neon Shores, and up the pass at Midnight Interchange, where each has its landmarks.
	elif map == MapCatalog.NEON_SHORES:
		made.sky_way = Vector3(0.0, 0.52, -0.85).normalized()
	elif map == MapCatalog.MIDNIGHT:
		made.sky_way = Vector3(0.16, 0.42, -0.89).normalized()
	parent.add_child(made)
	return made

func _ready() -> void:
	sky = Eyes.celestial(760.0, Color(0.55, 0.95, 0.8))
	sky.visible = not no_sky
	add_child(sky)

var odd := false
func _physics_process(delta: float) -> void:
	odd = not odd
	if odd: return          # nobody sees an eye move at 30 a second
	delta *= 2.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	age += delta
	var at := camera.global_position
	# The one above hangs in the same quarter of the sky wherever you go.
	sky.global_position = at + sky_way * 620.0
	_watch(sky, camera, delta, 0.0)
	_weather(delta)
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
		if node and grounded:
			_track(node, camera, delta)
		elif node:
			_watch(node, camera, delta, 26.0)

# In a bright sky the eye's cloud thins and pales; by night it is the dark it was.
func _weather(_delta: float) -> void:
	if not is_instance_valid(weather) and int(age * 10.0) % 10 == 0 and get_parent() != null:
		weather = get_parent().find_child("DistrictWeather", true, false)
	if is_instance_valid(weather):
		var dark: float = float(weather.look.get("dark", 1.0))
		(sky.material_override as ShaderMaterial).set_shader_parameter("day", 1.0 - clampf(dark * 1.6, 0.0, 1.0))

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
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("no_eyes") or absf(hit.normal.y) > 0.15:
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
		if grounded:
			var cam := _security_camera()
			add_child(cam)
			cam.global_transform = Transform3D(Basis.looking_at(-normal), hit.position + normal * 0.02 + Vector3.UP * rng.randf_range(0.6, 1.6))
			return cam
		var node := Eyes.mounted(wide, Color(0.55, 0.95, 0.8) if rng.randf() < 0.6 else Color(0.72, 0.45, 1.0))
		add_child(node)
		node.global_transform = Transform3D(Basis.looking_at(-normal), hit.position + normal * 0.06).scaled_local(Vector3.ONE * wide)
		return node
	return null

# A park security camera on a wall bracket: the mounting plate (this node's own mesh, its back on the wall),
# an arm out along +Z (out of the wall, as the eyes face), and a head that turns after you with a red light.
# No collision.
func _security_camera() -> MeshInstance3D:
	if _camera_parts.is_empty():
		for pair in [["body", Color(0.82, 0.83, 0.8), 0.45], ["dark", Color(0.12, 0.12, 0.13), 0.6], ["lens", Color(0.03, 0.04, 0.05), 0.15]]:
			var m := StandardMaterial3D.new()
			m.albedo_color = pair[1]
			m.roughness = pair[2]
			_camera_parts[pair[0]] = m
		var led := StandardMaterial3D.new()
		led.albedo_color = Color(1.0, 0.1, 0.06)
		led.emission_enabled = true
		led.emission = Color(1.0, 0.08, 0.04)
		led.emission_energy_multiplier = 3.0
		_camera_parts["led"] = led
	var plate := MeshInstance3D.new()
	plate.name = "SecurityCamera"
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.22, 0.3, 0.04)
	plate.mesh = plate_mesh
	plate.material_override = _camera_parts.dark
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.06, 0.06, 0.34)
	arm.mesh = arm_mesh
	arm.material_override = _camera_parts.dark
	arm.position = Vector3(0, 0.04, 0.18)
	plate.add_child(arm)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.1, 0.36)
	plate.add_child(head)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.16, 0.15, 0.4)
	body.mesh = body_mesh
	body.material_override = _camera_parts.body
	body.position = Vector3(0, 0, 0.08)
	head.add_child(body)
	var hood := MeshInstance3D.new()
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(0.2, 0.025, 0.46)
	hood.mesh = hood_mesh
	hood.material_override = _camera_parts.body
	hood.position = Vector3(0, 0.088, 0.1)
	head.add_child(hood)
	var lens := MeshInstance3D.new()
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.05
	lens_mesh.bottom_radius = 0.05
	lens_mesh.height = 0.03
	lens.mesh = lens_mesh
	lens.material_override = _camera_parts.lens
	lens.rotation.x = PI / 2
	lens.position = Vector3(0, 0, 0.29)
	head.add_child(lens)
	var light := MeshInstance3D.new()
	var light_mesh := SphereMesh.new()
	light_mesh.radius = 0.014
	light_mesh.height = 0.028
	light.mesh = light_mesh
	light.material_override = _camera_parts.led
	light.name = "Led"
	light.position = Vector3(0.055, 0.05, 0.285)
	head.add_child(light)
	for part in [arm, body, hood, lens, light]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return plate

# The camera's head follows you within its arc, slowly, and its light blinks.
func _track(node: MeshInstance3D, camera: Camera3D, delta: float) -> void:
	var head: Node3D = node.get_node_or_null("Head")
	if head == null:
		return
	var to := camera.global_position - head.global_position
	var local := node.global_basis.orthonormalized().inverse() * to
	# The plate's +Z points out of the wall: aim within 70 degrees either side, a little up and well down.
	var yaw := clampf(atan2(local.x, local.z), -1.2, 1.2)
	var pitch := clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -0.4, 0.7)
	if to.length() > 40.0:
		yaw = sin(age * 0.23 + node.position.x) * 0.9     # nobody near: it sweeps
		pitch = 0.25
	head.rotation.y = lerp_angle(head.rotation.y, yaw, minf(delta * 1.6, 1.0))
	head.rotation.x = lerp_angle(head.rotation.x, pitch, minf(delta * 1.6, 1.0))
	var led: Node3D = head.get_node_or_null("Led")
	if led:
		led.visible = fposmod(age + node.position.z * 0.1, 1.4) < 0.7
