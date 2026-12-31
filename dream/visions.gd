extends Node3D
# Things that are not there. They happen to the world, never to the screen or the controls: nothing here
# covers the view, makes a sudden noise or touches you.
#   the moon opens an eye if you look at it long enough;
#   a skyline on the horizon is something asleep, and breathes;
#   someone who looks like you is always one step ahead, until you get close.

const Fighter := preload("res://fighter.gd")
var world
var eye: MeshInstance3D
var eye_look: ShaderMaterial
var stared := 0.0
var open := 0.0
var giant: Node3D
var ahead: Node3D
var ahead_parts := {}
var ahead_wait := 20.0
var ahead_left := 0.0

const EYE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float open = 0.0;
uniform vec2 gaze = vec2(0.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lid = (1.0 - p.x * p.x) * 0.62 * open;
	float inside = smoothstep(0.02, 0.0, abs(p.y) - lid);
	vec2 q = p - gaze * 0.22;
	float r = length(q);
	float a = atan(q.y, q.x);
	vec3 iris = mix(vec3(0.95, 0.45, 0.1), vec3(0.35, 0.05, 0.4), smoothstep(0.1, 0.4, r)) * (0.8 + 0.3 * sin(a * 40.0));
	vec3 c = mix(vec3(0.9, 0.87, 0.8), iris, smoothstep(0.42, 0.4, r));
	c = mix(c, vec3(0.01, 0.0, 0.02), smoothstep(0.03, 0.0, abs(q.x) - 0.09 * (1.0 - abs(q.y) * 2.6)) * step(abs(q.y), 0.36));
	float rim = smoothstep(0.05, 0.0, abs(abs(p.y) - lid)) * step(abs(p.x), 0.98);
	ALBEDO = mix(c, vec3(0.12, 0.05, 0.14), rim);
	ALPHA = max(inside, rim) * smoothstep(0.0, 0.08, open);
}
"""

func setup(owner_world) -> void:
	world = owner_world
	eye = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(150, 150)
	eye.mesh = quad
	var shader := Shader.new()
	shader.code = EYE
	eye_look = ShaderMaterial.new()
	eye_look.shader = shader
	eye.material_override = eye_look
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(eye)
	_sleeper()

# It lies on its side round a third of the horizon. From most places it is a row of towers.
func _sleeper() -> void:
	giant = Node3D.new()
	giant.set_meta("whole", true)
	add_child(giant)
	var skin: StandardMaterial3D = world.matte(Color(0.17, 0.13, 0.2))
	var lamp: StandardMaterial3D = world.glow(Color(0.9, 0.6, 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var bodies: Array = []
	var windows: Array = []
	for i in 130:
		var t := i / 129.0
		var a := lerpf(0.5, 2.5, t)
		# Feet, legs, hip, waist, shoulder, neck, head.
		var tall: float = Curve2.at(t) * 520.0
		for row in 3:
			var out := 1250.0 + row * 70.0
			var here := tall * (1.0 - row * 0.18) * rng.randf_range(0.9, 1.0)
			bodies.append(Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(66, here, 34)), Vector3(cos(a) * out, here * 0.5 - 40.0, sin(a) * out)))
			for w in 2: windows.append(Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(3, 5, 36)), Vector3(cos(a) * out, rng.randf() * here * 0.85, sin(a) * out) * 0.995))
	for spec in [[bodies, skin], [windows, lamp]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = world.box_mesh(Vector3.ONE)
		many.instance_count = spec[0].size()
		for i in spec[0].size(): many.set_instance_transform(i, spec[0][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = spec[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		giant.add_child(node)

class Curve2:
	const P := [[0.0, 0.25], [0.04, 0.42], [0.09, 0.2], [0.25, 0.3], [0.34, 0.5], [0.42, 0.66], [0.52, 0.4], [0.62, 0.5], [0.72, 0.74], [0.79, 0.52], [0.82, 0.36], [0.88, 0.62], [0.94, 0.66], [1.0, 0.3]]
	static func at(t: float) -> float:
		for i in P.size() - 1:
			if t <= P[i + 1][0]: return lerpf(P[i][1], P[i + 1][1], smoothstep(P[i][0], P[i + 1][0], t))
		return 0.3

func update(delta: float) -> void:
	var game = world.game
	var camera: Camera3D = game.camera
	if not is_instance_valid(camera) or not is_instance_valid(game.player): return
	var from := camera.global_position
	var middle: Vector3 = world.moon + Vector3(0, -75, 0)
	var way := (middle - from).normalized()
	stared = clampf(stared + (delta if -camera.global_basis.z.dot(way) > 0.96 else -delta * 1.5), 0.0, 6.0)
	open = move_toward(open, 1.0 if stared > 2.6 and not world.on_moon else 0.0, delta * 0.6)
	eye.visible = open > 0.01 and from.y < world.moon.y - 160.0
	if eye.visible:
		eye.global_position = middle - way * 150.0
		eye.look_at(from, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT, true)
		eye_look.set_shader_parameter("open", open)
		eye_look.set_shader_parameter("gaze", Vector2(sin(Time.get_ticks_msec() * 0.0006) * 0.3, 0.0))
	giant.scale.y = 1.0 + 0.035 * sin(Time.get_ticks_msec() * 0.00055)
	giant.visible = from.y > -60.0
	_follow_me(delta, game)

# You, a few steps further up the way you are on.
func _follow_me(delta: float, game) -> void:
	if ahead_left > 0.0:
		ahead_left -= delta
		var gap: float = ahead.global_position.distance_to(game.player.global_position)
		if gap < 9.0 or ahead_left <= 0.0:
			world.wonder.burst(ahead.global_position + Vector3.UP, Color(0.75, 0.6, 1.0), 1.6)
			ahead.visible = false
			ahead_left = 0.0
			ahead_wait = randf_range(50.0, 110.0)
		else:
			var to: Vector3 = game.player.global_position - ahead.global_position
			ahead.rotation.y = atan2(-to.x, -to.z)
			Fighter.animate(ahead_parts, {"hold_expression": true}, Vector3.ZERO, delta)
		return
	ahead_wait -= delta
	if ahead_wait > 0.0 or game.game_state != "playing" or not game.player.is_on_floor(): return
	ahead_wait = 4.0
	var spot: Vector3 = world.further_on(game.player.global_position)
	if spot == Vector3.INF: return
	if ahead == null:
		ahead = Node3D.new()
		ahead.set_meta("whole", true)
		add_child(ahead)
		var look: Array = game.settings.match_look()
		ahead_parts = Fighter.build(ahead, look, game.mp.material(game.mp.color_of(game.mp.me()), Fighter.emission_of(look)))
	ahead.global_position = spot
	ahead.visible = true
	ahead_left = 24.0
