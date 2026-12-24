extends Node
# Brings an older shuttle (transit.gd) up to the standard of the new trains without changing how it runs:
# handrails and straps, adverts, a route strip, a destination display, an extinguisher, dirt, seats the
# player can sit in (rail/seating.gd), and the sound of a train (motor and track by speed, a chime as the
# doors open and again before they close). The shuttle keeps its schedule, doors and commuters.

const Builder := preload("res://arena_builder.gd")
const Sound := preload("res://rail/sound.gd")
const Seating := preload("res://rail/seating.gd")

var transit
var motor: AudioStreamPlayer3D
var track: AudioStreamPlayer3D
var chime: AudioStreamPlayer3D
var seating
var seats: Array = []
var _last_x := 0.0
var _flags := {}

static func _mat(c: Color, metallic := 0.2, rough := 0.7, glow := 0.0) -> StandardMaterial3D:
	return Builder.create_material(c, metallic, rough, c if glow > 0.0 else Color.BLACK, glow)

static func _label(parent: Node3D, text: String, at: Vector3, yaw: float, size: float, colour: Color, font := 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.rotation.y = yaw
	l.pixel_size = size
	l.font_size = font
	l.modulate = colour
	l.shaded = false
	l.double_sided = false
	parent.add_child(l)
	return l

# `style`: {ads: [[text, colour]], line: String, ends: [String, String], wear: 0..1, bench_z: z of the
# benches (local), accent: Color}. The shuttle must already be built.
static func attach(transit, game, style: Dictionary) -> Node:
	var fit = load("res://rail/fitout.gd").new()
	fit.name = "Fitout"
	fit.transit = transit
	var body: Node3D = transit.carriage
	body.sync_to_physics = false       # the seat follows the carriage on the same tick, not one behind it
	var ps: float = transit.platform_side
	var length: float = transit.LENGTH
	var width: float = transit.WIDTH
	var accent: Color = style.get("accent", Color("ff9a2e"))
	var wear: float = style.get("wear", 0.3)
	var steel := _mat(Color("8d9298").darkened(wear * 0.3), 0.8, 0.4)
	var dark := _mat(Color("1b1d22"), 0.2, 0.6)
	var strap := _mat(accent, 0.1, 0.7)
	var screen := _mat(Color("0b1a24"), 0.0, 0.3)
	var inner_far: float = -(width * 0.5 - 0.1) * ps          # the solid wall's inside face
	var inner_near: float = (width * 0.5 - 0.1) * ps          # the doors' side
	var look_in_far: float = 0.0 if ps > 0.0 else PI          # a label on the far wall faces the aisle
	var look_in_near: float = PI if ps > 0.0 else 0.0
	# Handrails along the ceiling and straps hanging from them.
	for z in [-0.9, 0.9]:
		Builder.add_detail(body, "Handrail", Vector3(0, 3.02, z), Vector3(length - 1.2, 0.05, 0.05), steel)
	for x in range(-8, 9, 2):
		for z in [-0.9, 0.9]:
			Builder.add_detail(body, "Strap", Vector3(x, 2.66, z), Vector3(0.05, 0.62, 0.05), strap)
			Builder.add_detail(body, "Grip", Vector3(x, 2.32, z), Vector3(0.22, 0.05, 0.05), strap)
	# Door poles.
	for x in [-5.0, 5.0]:
		for dx in [-1.5, 1.5]:
			Builder.add_detail_cylinder(body, "Pole", Vector3(x + dx, 1.5, inner_near - ps * 0.5), 0.03, 0.03, 3.0, steel)
	# Adverts between the windows, a route strip over the middle of the platform side, a display at each end.
	var ads: Array = style.get("ads", [["VOLT ENERGY", Color("ffdc3a")], ["KAZE COLA", Color("e8453c")]])
	for k in 2:
		var ad: Array = ads[k % ads.size()]
		var x: float = [-3.0, 3.0][k]
		Builder.add_detail(body, "Ad", Vector3(x, 2.2, inner_far + ps * 0.03), Vector3(1.8, 0.9, 0.05), _mat((ad[1] as Color).darkened(0.45), 0.0, 0.5, 0.5))
		_label(body, ad[0], Vector3(x, 2.2, inner_far + ps * 0.07), look_in_far, 0.0042, ad[1], 52)
	var names: Array = style.get("ends", ["WEST", "EAST"])
	var map_z: float = inner_near - ps * 0.05
	Builder.add_detail(body, "RouteStrip", Vector3(0, 2.55, map_z), Vector3(4.6, 0.55, 0.05), _mat(Color("e9ebee"), 0.0, 0.7))
	Builder.add_detail(body, "RouteLine", Vector3(0, 2.5, map_z - ps * 0.03), Vector3(3.6, 0.07, 0.02), strap)
	_label(body, "%s  •  %s" % [str(style.get("line", "LINE")), "  ›  ".join(PackedStringArray(names))], Vector3(0, 2.72, map_z - ps * 0.06), look_in_near, 0.003, Color(0.1, 0.1, 0.14), 44)
	for end in [-1.0, 1.0]:
		Builder.add_detail(body, "Display", Vector3(end * (length * 0.5 - 0.3), 2.9, 0.0), Vector3(0.05, 0.4, 1.6), screen)
		_label(body, "TO " + str(names[0 if end < 0.0 else 1]), Vector3(end * (length * 0.5 - 0.34), 2.9, 0.0), PI * 0.5 if end < 0.0 else -PI * 0.5, 0.0036, Color("ffb648"), 44)
	# Emergency equipment.
	Builder.add_detail(body, "Extinguisher", Vector3(-length * 0.5 + 0.5, 1.0, inner_far + ps * 0.12), Vector3(0.16, 0.5, 0.16), _mat(Color("c3262a"), 0.2, 0.5))
	Builder.add_detail(body, "EmergencyHandle", Vector3(length * 0.5 - 0.5, 1.3, inner_far + ps * 0.06), Vector3(0.22, 0.12, 0.06), _mat(Color("d6342b"), 0.0, 0.6, 0.4))
	_label(body, "EMERGENCY", Vector3(length * 0.5 - 0.5, 1.15, inner_far + ps * 0.09), look_in_far, 0.0026, Color.WHITE, 40)
	# Worn paint: streaks of grime down the far wall.
	for i in int(6 + wear * 10.0):
		var x: float = -length * 0.5 + 1.0 + i * (length - 2.0) / maxf(1.0, 5.0 + wear * 10.0)
		Builder.add_detail(body, "Grime", Vector3(x, 1.5 + (i % 3) * 0.3, inner_far + ps * 0.02), Vector3(0.05 + (i % 4) * 0.04, 1.2 + (i % 3) * 0.5, 0.02), _mat(Color(0.08, 0.07, 0.06), 0.0, 1.0))
	# Seats: two to a stretch of bench.
	var bench_z: float = float(style.get("bench_z", -(width * 0.5 - 0.6) * ps))
	for bx in [-8.0, -2.0, 2.0, 8.0]:
		for dx in [-0.6, 0.6]:
			fit.seats.append({"pos": Vector3(bx + dx, 0.1, bench_z * 0.62), "yaw": 0.0 if bench_z > 0.0 else PI, "who": 0})
	fit._audio(body)
	fit.seating = Seating.new()
	fit.seating.attach(game, body, fit.seats, func(p: Vector3) -> bool:
		var local: Vector3 = p - body.global_position
		return absf(local.x) < length * 0.5 and absf(local.z) < width * 0.5 and local.y > -0.35 and local.y < 3.4)
	fit.seating.game = game
	body.add_child(fit.seating)
	body.add_child(fit)
	fit._last_x = body.global_position.x
	return fit

func _audio(body: Node3D) -> void:
	motor = _player(body, Sound.motor(), -14.0, 45.0)
	track = _player(body, Sound.clatter(), -18.0, 50.0)
	chime = _player(body, Sound.chime(), -4.0, 60.0)
	motor.play()
	track.play()

func _player(body: Node3D, stream: AudioStream, volume: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume
	p.unit_size = 10.0
	p.max_distance = reach
	p.bus = "SFX"
	body.add_child(p)
	return p

func _physics_process(delta: float) -> void:
	if transit == null or transit.carriage == null:
		return
	var body: Node3D = transit.carriage
	if seating.game == null and transit.crowd != null:
		seating.game = transit.crowd._game()      # the map builds before the match exists
	var speed := absf(body.global_position.x - _last_x) / maxf(delta, 0.0001)
	_last_x = body.global_position.x
	var f := clampf(speed / 11.0, 0.0, 1.0)
	motor.pitch_scale = 0.55 + f * 1.3
	motor.volume_db = -34.0 + f * 22.0 if speed > 0.2 else -60.0
	track.pitch_scale = 0.5 + f
	track.volume_db = -42.0 + f * 26.0 if speed > 0.2 else -60.0
	var now: Dictionary = transit.state(transit.clock())
	if now.station >= 0:
		var key := "%d:%d" % [int(now.n), int(now.station)]
		if now.waited > 0.8 and now.waited < 2.5 and not _flags.has("o" + key):
			_flags["o" + key] = true
			chime.stream = Sound.chime()
			chime.play()
		if now.waited > transit.DWELL - 2.6 and not _flags.has("c" + key):
			_flags["c" + key] = true
			chime.stream = Sound.chime(true)
			chime.play()
