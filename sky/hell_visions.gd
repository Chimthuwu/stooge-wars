extends Node
# You are not well. This is the illness that does not stop, as against the single authored frights of
# sky/hell_psychosis.gd: a `dread` that climbs the longer you stay down and the higher you get, and
# what it does to you.
#
#   ALWAYS     the stones breathe, vein, bleed and open their eyes (the crypt's material takes `dread`);
#              the picture swims, doubles and darkens on your pulse; somebody whispers behind you;
#              men chant behind the sealed doors.
#   FITS       now and then, one of these, never two at once:
#     behind     someone is standing at your back, nearer each time you do not look; looking ends it
#     ring       a circle of hooded figures round you, all facing in, while the lights are down
#     writing    a message on the wall you are looking at, gone when you look back
#     blackout   the lights go; when they return something is in front of you, for a moment
#     rush       someone runs at you and is not there when they arrive
#     cymbal     a wind-up toy ape sits there. It looks up, and then it starts. Nearer when you look away.
#     troop      a whole ring of them, when you are far enough gone
#     stick      a monkey that is mostly limbs, dancing a frame at a time, until it comes for you
#     ape        on the climb: a monkey that is not one of the real ones charges through you
#
# None of it is solid, hurts, moves you or blocks a shot, so it can never be the reason you fell. On the
# climb the lights never go out and nothing comes while you are in the air. Distortion in the options at
# zero switches off everything that is done to the picture and the walls; the figures stay.
const Beasts = preload("res://sky/hell_beasts.gd")
const Sculpt = preload("res://sky/sculpt.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Profane = preload("res://sky/hell_profane.gd")
const Crypt = preload("res://sky/hell_crypt.gd")
const Toys = preload("res://sky/hell_toys.gd")
# The layer the world's creatures sit on, which is the layer a bullet stops on. A hallucination carries a
# body on it and nothing else, so you can shoot the thing that is not there.
const SHOT_LAYER := 8

const LINES := ["BEHIND YOU", "YOU NEVER WOKE", "STILL IN THE BOX", "IT HAS YOUR FACE", "LIE DOWN", "WE DUG YOU UP", "HE LIKES YOU", "TURN AROUND", "NO ONE IS COMING", "YOU DID THIS"]
const SCREEN := """
shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float dread = 0.0;
uniform float pulse = 0.0;
uniform float shock = 0.0;
uniform float black = 0.0;
void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float edge = smoothstep(0.2, 0.75, length(c));
	// The picture swims, more at the edges than where you look.
	vec2 swim = vec2(sin(SCREEN_UV.y * 7.0 + TIME * 0.9), cos(SCREEN_UV.x * 6.0 + TIME * 0.7)) * 0.0065 * dread * (0.25 + edge);
	vec2 uv = SCREEN_UV + swim - c * pulse * 0.012 * dread - c * shock * 0.06;
	vec2 split = c * (0.006 * dread * edge + 0.03 * shock);
	vec3 here = vec3(texture(scene, uv + split).r, texture(scene, uv).g, texture(scene, uv - split).b);
	// A second pair of eyes, not quite lined up with yours.
	float drift = 0.012 + 0.006 * sin(TIME * 0.37);
	vec3 twin = texture(scene, uv + vec2(drift, drift * 0.3) * dread).rgb;
	here = mix(here, max(here, twin), smoothstep(0.35, 1.0, dread) * 0.42 * (0.3 + edge));
	float grey = dot(here, vec3(0.3, 0.6, 0.1));
	here = mix(here, vec3(grey) * vec3(1.05, 0.86, 0.8), edge * dread * 0.55);
	here *= 1.0 - edge * dread * (0.45 + 0.3 * pulse);
	here += vec3(0.16, 0.0, 0.0) * edge * pulse * dread;
	COLOR = vec4(here * (1.0 - black), 1.0);
}
"""

var world
var dread := 0.2
var clock := 0.0
var next := 16.0             # until the next fit
var fit := ""
var left := 0.0
var age := 0.0
var figures: Array = []
var seen_for := 0.0
var screen := ColorRect.new()
var beat := 0.0
var shock := 0.0
var whisper := 7.0
var chant := 5.0
var lamps := 1.0             # what the lamps are turned down to: read by the campaign's flicker
var last := ""
var said := 0
var struck := false
var claps := 0.0
var count := {}              # fit -> how many times, for tests

func setup(owner_world) -> void:
	world = owner_world
	world.add_child(self)
	var layer := CanvasLayer.new()
	layer.layer = -2
	add_child(layer)
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SCREEN
	var mat := ShaderMaterial.new()
	mat.shader = shader
	screen.material = mat
	screen.hide()
	Crypt.set_madness(0.0, world.level.start.y)

func _exit_tree() -> void:
	Crypt.set_madness(0.0, 0.0)

func _climbing() -> bool:
	return world.campaign.stage == "ascent"

# Where the illness is heading: up with time in the crypt, up with height on the climb, and quieter
# under the open sky between them.
func _goal() -> float:
	var c = world.campaign
	if c.arrived:
		return 0.0
	if c.stage == "ascent":
		return 0.35 + 0.5 * c.reached / 20.0
	if c.state == c.State.UNDERCRYPT:
		return 0.34 + 0.5 * smoothstep(0.0, 210.0, clock)
	return 0.4

func tick(delta: float) -> void:
	var game = world.game
	if game.game_state != "playing" or not is_instance_valid(game.player):
		return
	clock += delta
	dread = move_toward(dread, _goal(), delta * 0.03)
	shock = move_toward(shock, 0.0, delta * 1.6)
	_pulse(delta)
	_voices(delta)
	var black := 0.0
	if fit != "":
		age += delta
		left -= delta
		black = _live(delta)
		if left <= 0.0:
			clear()
	else:
		lamps = move_toward(lamps, 1.0, delta * 1.5)
		next -= delta
		if next <= 0.0 and game.player.is_on_floor():
			# The director decides whether anything may interrupt now (sky/hell_director.gd).
			if world.director and not world.director.allow("fit"):
				next = 3.0
			else:
				next = randf_range(13.0, 27.0) * lerpf(1.25, 0.65, dread)
				begin(_choose())
	var strength: float = clampf(game.settings.hell_distortion * 1.6, 0.0, 1.0)
	Crypt.set_madness(clampf(dread + shock * 0.3, 0.0, 1.0) * strength, world.level.start.y)
	screen.visible = strength > 0.0 and (dread > 0.02 or black > 0.0)
	var mat: ShaderMaterial = screen.material
	mat.set_shader_parameter("dread", dread * strength)
	mat.set_shader_parameter("pulse", exp(-fmod(beat, 1.0) * 5.0))
	mat.set_shader_parameter("shock", shock * strength)
	mat.set_shader_parameter("black", black * strength)

# The heart: slow to begin with. Heard only when things are bad.
func _pulse(delta: float) -> void:
	var was := floorf(beat)
	beat += delta * lerpf(0.85, 1.75, clampf(dread + shock, 0.0, 1.0))
	if floorf(beat) > was and dread + shock > 0.5:
		world.weather.sound_at("heart", world.game.camera.global_position + Vector3.DOWN * 0.5, lerpf(-22.0, -9.0, clampf(dread + shock, 0.0, 1.0)))

func _voices(delta: float) -> void:
	whisper -= delta
	if whisper <= 0.0:
		whisper = randf_range(5.0, 15.0) * lerpf(1.3, 0.6, dread)
		# At one ear or the other, and a little behind.
		var b: Basis = world.game.camera.global_basis
		world.weather.sound_at("whisper", world.game.camera.global_position + b.x * (1.1 if randf() < 0.5 else -1.1) + b.z * 0.9, lerpf(-19.0, -8.0, dread), randi() % 5)
	chant -= delta
	if chant <= 0.0 and world.campaign.state == world.campaign.State.UNDERCRYPT:
		chant = randf_range(11.0, 22.0)
		var doors := [world.level.at(26, 2, 0), world.level.at(-26, 2, 0), world.level.at(0, 2, 26)]
		world.weather.sound_at("chant", doors[randi() % 3], -5.0, randi() % 2)

func _choose() -> String:
	# The toy ape with the cymbals is not a fit any more: it is the percussion monkey, an event with a count
	# that changes the world (sky/hell_percussion.gd). The troop of them stays a vision, and a rare one.
	var kinds: Array = ["ape", "behind", "rush", "stick", "troop"] if _climbing() else ["behind", "writing", "blackout", "rush", "ring", "stick"]
	if not _climbing() and world.campaign.state != world.campaign.State.UNDERCRYPT:
		kinds = ["behind", "rush", "stick", "troop"]
	if dread < 0.45:
		kinds = kinds.filter(func(k): return k != "troop")
	# Going blind in a fight would be the game cheating, not you going mad.
	if world.critters and world.critters.alive.any(func(e): return is_instance_valid(e.node) and e.node.global_position.distance_to(_eye()) < 45.0):
		kinds = kinds.filter(func(k): return not k in ["blackout", "ring", "troop"])
	kinds = kinds.filter(func(k): return k != last)
	return kinds[randi() % kinds.size()]

# ---------------------------------------------------------------- fits

func _eye() -> Vector3:
	return world.game.camera.global_position

func _ahead() -> Vector3:
	var f: Vector3 = -world.game.camera.global_basis.z
	f.y = 0.0
	return f.normalized()

func _clear_to(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(_eye(), point, 1)
	ray.exclude = [world.game.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

# Floor under a point, or INF where there is none: nobody stands on air, even people who are not there.
func _ground(point: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.8, point + Vector3.DOWN * 3.5, 1)
	ray.exclude = [world.game.player.get_rid()]
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
	return Vector3.INF if hit.is_empty() else hit.position

func _gaze(point: Vector3) -> float:
	return (-world.game.camera.global_basis.z).dot((point - _eye()).normalized())

func _stand(look: String, at: Vector3, grow := 1.0) -> Node3D:
	var figure: MeshInstance3D = Beasts.build(look, {})
	add_child(figure)
	figure.scale *= grow
	var low := INF
	for part in [figure] + figure.find_children("*", "MeshInstance3D", true, false):
		low = minf(low, (figure.global_transform.affine_inverse() * part.global_transform * part.mesh.get_aabb()).position.y)
	figure.global_position = at - Vector3.UP * low * figure.scale.y
	figure.set_meta("lift", -low * figure.scale.y)
	_turn(figure)
	_hitbox(figure, 1.9, 0.5)
	figures.append(figure)
	return figure

# Something for a bullet to land on, and for nothing else. It cannot touch you, cannot block you, and it
# decides nothing: the shot is read in shaken(), from the world's splash.
func _hitbox(host: Node3D, height: float, radius: float) -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = SHOT_LAYER
	body.collision_mask = 0
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = maxf(height, radius * 2.0)
	cap.radius = radius
	shape.shape = cap
	shape.position = Vector3(0, height * 0.5, 0)
	body.add_child(shape)
	body.set_meta("height", height)
	body.set_meta("reach", radius + 0.35)
	host.add_child(body)
	host.set_meta("body", body)

# A shot that lands on a figure or a toy ends it: the gun is not fooled, and the lie gives way. It still
# cannot hurt you or stand in your way, and the fit goes on until its time is up or its figures are gone.
func shaken(at: Vector3, radius: float) -> void:
	var kept: Array = []
	var gone := false
	for figure in figures:
		if not is_instance_valid(figure):
			continue
		var body = figure.get_meta("body", null)
		var met := body != null and is_instance_valid(body)
		if met:
			var middle: float = float(body.get_meta("height", 1.0)) * 0.5
			met = (body.global_transform * Vector3(0, middle, 0)).distance_to(at) < radius + float(body.get_meta("reach", 0.6))
		if met:
			world.weather.sound_at("chitter", body.global_position + Vector3.UP * 0.6, -3.0, randi() % 3)
			figure.queue_free()
			gone = true
		else:
			kept.append(figure)
	if gone:
		figures = kept
		shock = maxf(shock, 0.4)
		if figures.is_empty():
			clear()

func _turn(figure: Node3D) -> void:
	var d := _eye() - figure.global_position
	figure.rotation.y = atan2(-d.x, -d.z)

# Starts one. False if the place will not take it.
func begin(kind: String) -> bool:
	clear()
	age = 0.0
	seen_for = 0.0
	struck = false
	claps = 0.0
	var feet: Vector3 = world.game.player.global_position
	var ahead := _ahead()
	var audio = world.weather
	match kind:
		"behind":
			for reach in [5.5, 4.0, 3.0]:
				var spot := _ground(feet - ahead * reach)
				if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 1.4):
					_stand(["mourner", "flayed", "stalker"][randi() % 3], spot, 1.25)
					left = 12.0
					audio.sound_at("breath", spot + Vector3.UP * 1.5, -6.0)
					break
		"ring":
			for i in 9:
				var out := ahead.rotated(Vector3.UP, i * TAU / 9.0)
				for reach in [6.5, 4.8]:
					var spot := _ground(feet + out * reach)
					if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 1.4):
						_stand("mourner", spot, 1.2)
						break
			left = 3.4 if figures.size() >= 4 else 0.0
			if left > 0.0:
				audio.sound_at("chant", feet + Vector3.UP * 3.0, 0.0)
		"writing":
			var ray := PhysicsRayQueryParameters3D.create(_eye(), _eye() + (-world.game.camera.global_basis.z) * 16.0, 1)
			ray.exclude = [world.game.player.get_rid()]
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and absf(hit.normal.y) < 0.2 and hit.position.distance_to(_eye()) > 2.0:
				var sc = Sculpt.new(900.0 + said)
				var right: Vector3 = Vector3.UP.cross(hit.normal).normalized()
				var line: String = LINES[said % LINES.size()]
				said += 1
				var words := line.split(" ")
				var half := words.size() / 2
				var rows := [" ".join(words.slice(0, half)), " ".join(words.slice(half))] if line.length() > 10 else [line]
				for r in rows.size():
					Profane.words(sc, rows[r], Vector3(0, 0.75 * (rows.size() * 0.5 - 0.5 - r), 0), right, hit.normal, 0.6, Profane.FRESH)
				var mesh := Gore.node_for(sc, "Writing")
				add_child(mesh)
				mesh.global_position = hit.position + hit.normal * 0.02
				figures.append(mesh)
				left = 9.0
				audio.sound_at("whisper", hit.position, -2.0, randi() % 5)
		"blackout":
			left = 2.3
			# What you see with the lights out is what was looking at you with them on.
			for i in 22:
				var spot := feet + ahead.rotated(Vector3.UP, (i - 10.5) * 0.16) * (5.0 + 4.0 * fposmod(i * 0.618, 1.0)) + Vector3.UP * (0.8 + 3.4 * fposmod(i * 0.371, 1.0))
				if _clear_to(spot):
					figures.append(load("res://sky/hell_eyes.gd").cluster(self, spot, -ahead, 0.4, 2, 0.16 + 0.1 * (i % 3), i * 1.0))
			audio.sound_at("collapse", feet + Vector3.UP * 4.0, -12.0)
		"rush":
			for reach in [17.0, 13.0, 9.0]:
				var spot := _ground(feet + ahead * reach)
				if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 1.4):
					_stand(["flayed", "stalker"][randi() % 2], spot, 1.3)
					left = 2.2
					audio.sound_at("scream", spot, -3.0, randi() % 3)
					break
		"cymbal":
			for turn in [0.45, -0.45, 0.9, -0.9, 0.0]:
				var spot := _ground(feet + ahead.rotated(Vector3.UP, turn) * 5.5)
				if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 0.9):
					_toy("cymbal", spot, 1.5)
					left = 9.0
					audio.sound_at("clockwork", spot, -2.0)
					break
		"troop":
			for i in 8:
				var spot := _ground(feet + ahead.rotated(Vector3.UP, (i + 0.5) * TAU / 8.0) * 4.6)
				if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 0.9):
					_toy("cymbal", spot, 1.25)
			left = 7.0 if figures.size() >= 3 else 0.0
			if left > 0.0:
				audio.sound_at("clockwork", feet, 0.0)
		"stick":
			for reach in [8.5, 7.0]:
				var spot := _ground(feet + ahead * reach)
				if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 1.6):
					_toy("stick", spot, 1.0)
					left = 8.0
					audio.sound_at("chitter", spot, -2.0)
					break
		"ape":
			var out := ahead.rotated(Vector3.UP, randf_range(-0.8, 0.8))
			for reach in [14.0, 10.0]:
				var spot := _ground(feet + out * reach)
				if spot != Vector3.INF:
					var ape := Node3D.new()
					add_child(ape)
					load("res://sky/hell_ape.gd").build(ape, false)
					ape.scale = Vector3.ONE * 1.9
					ape.global_position = spot
					ape.set_meta("lift", 0.0)
					figures.append(ape)
					_turn(ape)
					left = 2.0
					audio.sound_at("imp_screech", spot, -5.0)
					break
	if left <= 0.0:
		next = minf(next, 4.0)
		clear()
		return false
	fit = kind
	last = kind
	count[kind] = int(count.get(kind, 0)) + 1
	return true

# One frame of the fit. Returns how black the picture is.
func _live(delta: float) -> float:
	var feet: Vector3 = world.game.player.global_position
	match fit:
		"behind":
			var who: Node3D = figures[0]
			var chest := who.global_position + Vector3.UP * 0.4
			if _gaze(chest) > 0.8:
				seen_for += delta
				if seen_for == delta:
					shock = 1.0
					world.weather.sound_at("flayed_moan", chest, -3.0)
				if seen_for > 0.4:
					left = 0.0
			else:
				# Not looked at: it comes on, without seeming to walk, to arm's length.
				var d: Vector3 = feet - who.global_position
				d.y = 0.0
				if d.length() > 1.9:
					var to := _ground(who.global_position + d.normalized() * 1.1 * delta)
					if to != Vector3.INF:
						who.global_position = to + Vector3.UP * float(who.get_meta("lift"))
				_turn(who)
		"ring":
			lamps = move_toward(lamps, 0.12, delta * 3.0)
			for who in figures:
				_turn(who)
				who.rotation.z = 0.06 * sin(age * 2.0)
			dread = minf(1.0, dread + delta * 0.06)
			if left < 0.35:
				shock = maxf(shock, 0.6)
				return 1.0
		"writing":
			if age > 1.4 and _gaze(figures[0].global_position) < 0.45:
				left = 0.0
		"blackout":
			lamps = 0.0
			if age < 1.5:
				return smoothstep(0.0, 0.12, age) * 0.97
			if not struck:
				struck = true
				_drop()
				for reach in [2.6, 1.9]:
					var spot := _ground(feet + _ahead() * reach)
					if spot != Vector3.INF and _clear_to(spot + Vector3.UP * 1.4):
						_stand(["flayed", "mourner", "stalker"][randi() % 3], spot, 1.35)
						world.weather.sound_at("scream", spot, 1.0, randi() % 3)
						shock = 1.0
						break
			lamps = 0.6
			if left < 0.25:
				return 1.0
		"cymbal", "troop":
			_play_toys(delta, feet)
		"stick":
			var who: Node3D = figures[0]
			var parts: Dictionary = who.get_meta("parts")
			var frame := int(age * 9.0)
			var d: Vector3 = feet - who.global_position
			d.y = 0.0
			if age < 4.2:
				Toys.pose_stick(parts, frame, 0.0)
				_turn(who)
				if fmod(age, 1.1) < delta:
					world.weather.sound_at("chitter", who.global_position + Vector3.UP * 2.0, -5.0, randi() % 3)
			elif d.length() < 1.5:
				# Over the top of you, and nobody there.
				shock = 1.0
				dread = minf(1.0, dread + 0.1)
				world.weather.sound_at("chitter", _eye(), 3.0, 1)
				left = 0.0
			else:
				# It comes in the same held frames it danced in.
				Toys.pose_stick(parts, frame, 1.0)
				if int((age - delta) * 9.0) != frame:
					who.global_position += d.normalized() * minf(d.length(), 1.25)
					_turn(who)
		"rush", "ape":
			var who: Node3D = figures[0]
			var d: Vector3 = feet - who.global_position
			d.y = 0.0
			if d.length() < 1.3:
				shock = 1.0
				dread = minf(1.0, dread + 0.08)
				world.weather.sound_at("whisper", _eye(), 0.0, randi() % 5)
				left = 0.0
			else:
				who.global_position += d.normalized() * minf(d.length(), (15.0 if fit == "rush" else 13.0) * delta * smoothstep(0.0, 0.45, age))
				_turn(who)
				if fit == "rush":
					who.rotation.z = 0.2 * sin(age * 27.0)
				else:
					who.rotation.x = -0.25
	return 0.0

func _toy(look: String, at: Vector3, grow: float) -> void:
	var toy := Node3D.new()
	add_child(toy)
	toy.global_position = at
	toy.scale = Vector3.ONE * grow
	toy.set_meta("parts", Toys.cymbal(toy) if look == "cymbal" else Toys.stick(toy))
	toy.set_meta("lift", 0.0)
	_turn(toy)
	# The stick is three and a half metres of limb; the cymbal ape is the size of a child.
	_hitbox(toy, 3.3, 0.4) if look == "stick" else _hitbox(toy, 1.25, 0.45)
	figures.append(toy)

# Still, head down, for a moment. Then the head comes up and round, and then it starts, faster and faster.
func _play_toys(delta: float, feet: Vector3) -> void:
	var was := floorf(claps)
	if age > 1.3:
		claps += delta * lerpf(2.2, 8.5, clampf((age - 1.3) / 5.5, 0.0, 1.0))
	for i in figures.size():
		var toy: Node3D = figures[i]
		# Out of step with each other until the end, then all as one.
		var off := 0.0 if left < 2.0 else i * 0.37
		var beat_at := fposmod(claps + off, 1.0)
		var clap := 0.0 if age < 1.3 else pow(absf(cos(beat_at * PI)), 3.0)
		var woken := smoothstep(0.75, 0.9, age)
		# Its body may face anywhere; its head does not. At the last it goes round and round.
		var turn := (1.0 - woken) * 2.4 + (maxf(0.0, 0.9 - left) * 22.0)
		Toys.pose_cymbal(toy.get_meta("parts"), age, clap, turn, lerpf(0.55, 0.0, woken))
	if floorf(claps) > was:
		var loud: Node3D = figures[int(claps) % figures.size()]
		world.weather.sound_at("cymbal", loud.global_position + Vector3.UP * 0.6, lerpf(-11.0, -2.0, clampf(age / 7.0, 0.0, 1.0)), int(claps) % 3)
	if not struck and age > 0.8:
		struck = true
		world.weather.sound_at("chitter", figures[0].global_position + Vector3.UP, -4.0, 2)
		shock = maxf(shock, 0.35)
	if fit == "cymbal" and age > 1.3:
		# Look away and it has moved up.
		var toy: Node3D = figures[0]
		var d: Vector3 = feet - toy.global_position
		d.y = 0.0
		if _gaze(toy.global_position + Vector3.UP * 0.7) < 0.35:
			seen_for += delta
			if seen_for > 0.5 and d.length() > 2.4:
				seen_for = 0.0
				var to := _ground(toy.global_position + d.normalized() * 1.5)
				if to != Vector3.INF:
					toy.global_position = to
		_turn(toy)
	if left < delta * 1.5:
		shock = 0.9
		world.weather.sound_at("chitter", _eye(), 0.0, 1)

func _drop() -> void:
	for figure in figures:
		if is_instance_valid(figure):
			figure.queue_free()
	figures.clear()

func clear() -> void:
	_drop()
	fit = ""
	left = 0.0
