extends Node3D
# The ways up and down: stand on a plate and you are carried along its line, thrown in
# an arc or drawn up a current. Jump to let go. Motes run along each line to show it.

const RADIUS := 2.6

var game
var rides: Array = []
var current: Dictionary = {}
var clock := 0.0
var rest := 0.0
var motes: MultiMeshInstance3D
var spots: Array = []     # [ride index, start along 0..1]
var age := 0.0

# Shared by every world and never freed.
static var materials: Dictionary = {}
static var mote_material: StandardMaterial3D

static func glow(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		material.disable_fog = true  # so the way up shows from far off
		materials[color] = material
	return materials[color]

# `from` and `to` are where your feet are. arc: how high it bows. twist: how wide it winds.
func add(title: String, from: Vector3, to: Vector3, color: Color, speed: float, arc: float = 0.0, twist: float = 0.0) -> void:
	rides.append({"title": title, "from": from, "to": to, "arc": arc, "twist": twist,
		"time": maxf(1.2, (from.distance_to(to) + arc * 1.4) / speed), "color": color})
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.35
	ring.outer_radius = RADIUS
	var plate := CylinderMesh.new()
	plate.top_radius = RADIUS - 0.8
	plate.bottom_radius = RADIUS - 0.6
	plate.height = 0.16
	for part in [[ring, 0.2, color], [plate, 0.08, color * 0.45]]:
		var visual := MeshInstance3D.new()
		visual.mesh = part[0]
		visual.material_override = glow(part[2])
		visual.position = from + Vector3(0, part[1], 0)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual)
	var label := Label3D.new()
	label.text = title
	label.modulate = color
	label.font_size = 96
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = from + Vector3(0, 4.4, 0)
	add_child(label)

# Call once every ride is added.
func finish() -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3.ONE
	if not mote_material:
		mote_material = StandardMaterial3D.new()
		mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mote_material.vertex_color_use_as_albedo = true
		mote_material.disable_fog = true
	for i in rides.size():
		var count := int(rides[i].from.distance_to(rides[i].to) / 7.0)
		for j in count:
			spots.append([i, float(j) / count])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = shape
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_color(i, rides[spots[i][0]].color)
	motes = MultiMeshInstance3D.new()
	motes.multimesh = many
	motes.material_override = mote_material
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
	_move_motes()
	# They move, so give the whole batch room rather than have it culled.
	motes.custom_aabb = AABB(Vector3(-2000, 0, -2000), Vector3(4000, 2500, 4000))

func point(ride: Dictionary, s: float, phase: float = 0.0) -> Vector3:
	var at: Vector3 = ride.from.lerp(ride.to, s)
	at.y += ride.arc * 4.0 * s * (1.0 - s)
	if ride.twist > 0.0:
		var turn := s * TAU * 3.0 + phase
		at += Vector3(cos(turn), 0, sin(turn)) * ride.twist * sin(PI * s)
	return at

func _process(delta: float) -> void:
	age += delta
	if motes:
		_move_motes()

func _move_motes() -> void:
	var many := motes.multimesh
	for i in spots.size():
		var ride: Dictionary = rides[spots[i][0]]
		var s := fposmod(spots[i][1] + age * 9.0 / ride.from.distance_to(ride.to), 1.0)
		var size := 0.3 if i % 4 else 0.75
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), point(ride, s, (i % 3) * TAU / 3.0) + Vector3(0, 0.6, 0)))

func riding() -> bool:
	return not current.is_empty()

func stop() -> void:
	current = {}
	rest = 0.0

# Moves the player if on a ride, and returns whether it did. Called from the game's
# physics step in place of ordinary movement.
func carry(delta: float) -> bool:
	var player: CharacterBody3D = game.player
	rest = maxf(0.0, rest - delta)
	if current.is_empty():
		if rest > 0.0:
			return false
		for ride in rides:
			var from: Vector3 = ride.from
			if absf(player.position.y - from.y) < 1.8 and Vector2(player.position.x - from.x, player.position.z - from.z).length() < RADIUS:
				current = ride
				clock = 0.0
				game._reset_movement()
				game.jumps_used = 1
				game._play_cue("double_jump")
				game._feedback("%s — jump to let go" % ride.title, 2.0, 2)
				break
		if current.is_empty():
			return false
	clock += delta
	var s := minf(1.0, clock / current.time)
	# Ease away and ease in.
	var eased := lerpf(s, s * s * (3.0 - 2.0 * s), 0.7)
	# Into the line from wherever on the plate you stepped.
	var next := player.position.lerp(point(current, eased), minf(1.0, clock * 3.0))
	player.velocity = (next - player.position) / delta
	player.position = next
	if s >= 1.0:
		player.position = current.to + Vector3(0, 0.15, 0)
		player.velocity = Vector3.ZERO
		current = {}
		rest = 0.5
	elif clock > 0.5 and Input.is_action_just_pressed("jump"):
		player.velocity = player.velocity.limit_length(30.0)
		current = {}
		rest = 1.0
	return true
