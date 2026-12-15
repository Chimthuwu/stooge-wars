extends Node
# Journey's mind, going. All of it is for you alone and none of it can touch you:
#   authored apparitions   one at a time, at places (scare)
#   the watcher            a thin figure at the edge of your sight that is gone when you look at it
#   eyes                   the ones in the walls shut while stared at; pairs open in the dark of your screen
#   words                  that nobody said
#   beetles                sitting on floors until you come near, and then everywhere
#   the screen             colour drains, the edges breathe, and things crawl across the glass
# The Graphics options' "hell distortion" at 0 turns the screen effects off.
const Beasts = preload("res://sky/hell_beasts.gd")
const Eyes = preload("res://sky/eyes.gd")
const Tricks = preload("res://sky/hell_tricks.gd")
var tricks
var staring := 0.0               # while above 0 no eye will shut
const EDGE_SHADER := """
shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength;
uniform float pulse;
float hash12(vec2 q) { return fract(sin(dot(q, vec2(41.31, 289.17))) * 43758.5453); }
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.2,0.68,length(p));
	// The walls breathe, the colour leaves, the edges split.
	vec2 wobble = vec2(sin(SCREEN_UV.y*11.0+TIME*1.3), cos(SCREEN_UV.x*9.0-TIME*1.1))*0.004*strength*edge;
	vec2 uv = SCREEN_UV + wobble - p*0.012*pulse*strength;
	// Now and then the picture slips sideways for a frame or two, as a badly printed film does.
	float slip = step(0.986, hash12(vec2(floor(TIME*3.0), 7.0))) * strength;
	uv.x += slip * 0.008 * sin(TIME*41.0);
	vec2 offset = p * edge * strength * 0.014;
	vec3 base = texture(scene,uv).rgb;
	base.r = texture(scene,uv+offset).r;
	base.b = texture(scene,uv-offset).b;
	float grey = dot(base, vec3(0.3,0.5,0.2));
	base = mix(base, vec3(grey)*vec3(0.85,0.82,1.1), clamp(strength*0.7,0.0,0.7));
	// Grain, so nothing is ever quite still or quite clean.
	float grain = hash12(floor(SCREEN_UV*vec2(640.0,400.0)) + vec2(floor(TIME*24.0), fract(TIME*24.0)*37.0));
	base += (grain - 0.5) * 0.06 * strength;
	// The edges close in and go violet, and the whole picture darkens on the pulse.
	float breath = 1.0 + 0.06 * sin(TIME*0.8);
	float vig = smoothstep(0.3, 0.85, length(p) * breath);
	base *= 1.0 - vig * (0.28 + 0.22 * pulse) * strength;
	base += vec3(0.05, 0.015, 0.09) * vig * strength;
	COLOR = vec4(base,1.0);
}
"""
const SCREEN_EYES := """
shader_type canvas_item;
uniform float open = 0.0;
uniform vec2 gaze = vec2(0.0);
uniform vec3 iris : source_color = vec3(0.55, 0.95, 0.8);
%s
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec4 made = draw_eye(p, open, gaze, 0.6, iris, vec3(0.02, 0.01, 0.03), TIME);
	COLOR = vec4(made.rgb, made.a * open);
}
"""
const WORDS := ["it is watching", "do not look up", "you never woke", "count your eyes", "it knows your name", "she is so patient",
	"there is one behind you", "you have been here", "stop blinking", "they are under the skin", "the moon is shut", "we saw you first"]

var world
var seen := {}
var intensity := 0.2
var cooldown := 0.0
var remaining := 0.0
var duration := 0.0
var active := ""
var apparition: MeshInstance3D
var overlay := ColorRect.new()
var origin := Vector3.ZERO

var glass := Control.new()         # everything drawn on the screen
var rng := RandomNumberGenerator.new()
var clock := 0.0
var surge := 0.0                   # a passing fit: something just happened to you
var figure: MeshInstance3D         # the one at the edge of your sight
var figure_time := 0.0
var next_figure := 8.0
var next_eyes := 9.0
var next_word := 16.0
var word := Label.new()
var word_time := 0.0
var screen_eyes: Array = []        # [rect, time left, whole time]
var bugs: Array = []               # crawling on the glass: {at, way, turn, size}
var bug_time := 0.0
var swarms: Array = []             # {at, node, home: [], pos: [], way: [], scatter, rest}

func setup(owner_world) -> void:
	world = owner_world
	world.add_child(self)
	rng.randomize()
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = EDGE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	overlay.material = mat
	overlay.hide()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.draw.connect(_draw_bugs)
	layer.add_child(glass)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.add_theme_font_size_override("font_size", 24)
	word.add_theme_color_override("font_color", Color(0.75, 0.72, 0.9))
	word.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.08))
	word.add_theme_constant_override("outline_size", 6)
	word.modulate.a = 0.0
	glass.add_child(word)
	_make_swarms()
	tricks = Tricks.new()
	tricks.setup(world, self)

# Every eye wide open, and on you.
func stare(seconds: float) -> void:
	staring = seconds
	next_eyes = 0.0

func say(text: String) -> void:
	word.text = text
	word.position = Vector2(0.3, 0.3) * glass.size
	word_time = 3.0
	_whisper_near()

func _whisper_near() -> void:
	world.weather.sound_at("whisper", world.game.player.global_position, -8.0)

func set_intensity(value: float) -> void:
	intensity = clampf(value,0,1)

func scare(id: String) -> void:
	if seen.has(id) or remaining > 0 or cooldown > 0:
		return
	var l = world.level
	var look := "stalker"
	var cue := "drag"
	var scale_factor := 1.2
	duration = 1.65
	match id:
		"watcher":
			# A great lidded eye on legs, standing in the passage, looking at you.
			origin = l.at(-3.7,1.6,-29)
			look = "harvestman"
			cue = "whisper"
		"ceiling":
			origin = l.at(-5,3.9,-44)
			look = "centipede"
			cue = "skitter"
		"backflow":
			origin = l.at(-6.90,1,-56)
			cue = "blood"
		"bier":
			origin = l.at(4.8,0.6,-98)
			look = "flayed"
			cue = "flayed_moan"
		"witness":
			origin = l.at(20,2,-135)
			look = "mantis"
			cue = "stalker_rattle"
		"colossus":
			origin = l.at(254,24,-129)
			look = "harvestman"
			scale_factor = 20
			duration = 0.7
			cue = "chain"
		"mourner":
			var landing: Dictionary = l.stages[world.campaign.reached-1]
			origin = landing.top + Vector3(22,3,-13)
			look = "mourner"
		_: return
	seen[id] = true
	active = id
	remaining = duration
	if id == "backflow":
		var blood = preload("res://sky/sculpt.gd").new(234)
		var gore = preload("res://sky/hell_gore.gd")
		gore.bleed(blood,Vector3.ZERO,Vector3.BACK,Vector3.RIGHT,6,1.6)
		apparition = gore.node_for(blood,"Reversed seep")
	else:
		apparition = Beasts.build(look,{})
	add_child(apparition)
	apparition.global_position = origin
	apparition.scale *= scale_factor
	var facing: Vector3 = world.game.player.global_position - origin
	if id != "backflow": apparition.rotation.y = atan2(-facing.x,-facing.z)
	world.weather.sound_at(cue,origin,-12)

# Something got onto you: the glass crawls.
func on_your_face() -> void:
	if world.game.settings.hell_distortion <= 0.0:
		return
	# The glass crawls only now and then (the director's cooldown); the rest of the time it is the jolt.
	if world.get("director") != null and world.director and not world.director.allow("face"):
		world.weather.sound_at("skitter", world.game.player.global_position, -8.0)
		return
	surge = 0.65
	_crawl(9, 1.8)
	world.weather.sound_at("skitter", world.game.player.global_position, -4.0)

func _crawl(count: int, seconds: float) -> void:
	bug_time = maxf(bug_time, seconds)
	var area: Vector2 = glass.size
	for i in count:
		var from := Vector2(rng.randf() * area.x, -30.0 if i % 2 else area.y + 30.0)
		if i % 3 == 0:
			from = Vector2(-30.0 if i % 2 else area.x + 30.0, rng.randf() * area.y)
		bugs.append({"at": from, "way": (area * 0.5 - from).angle() + rng.randf_range(-0.9, 0.9), "turn": 0.0, "size": rng.randf_range(9.0, 22.0), "age": 0.0})

func _draw_bugs() -> void:
	var ink := Color(0.015, 0.0, 0.03, 0.93)
	for bug in bugs:
		var size: float = bug.size
		var forward := Vector2.from_angle(bug.way)
		var side := forward.orthogonal()
		var at: Vector2 = bug.at
		for i in 3:
			for s in [-1.0, 1.0]:
				var step := sin(bug.age * 26.0 + i * 2.1 + s) * 0.25
				var root: Vector2 = at + forward * (i - 1) * size * 0.45
				var knee: Vector2 = root + (side * s + forward * ((i - 1) * 0.6 + step)).normalized() * size
				glass.draw_polyline(PackedVector2Array([root, knee, knee + (side * s * 0.35 + forward * ((i - 1) + step)).normalized() * size * 0.8]), ink, maxf(1.5, size * 0.11), true)
		glass.draw_circle(at - forward * size * 0.45, size * 0.5, ink)
		glass.draw_circle(at + forward * size * 0.25, size * 0.34, ink)
		glass.draw_circle(at + forward * size * 0.62, size * 0.22, ink)

# ---------------------------------------------------------------- the beetles on the floor

func _make_swarms() -> void:
	var shell := preload("res://sky/sculpt.gd").new(511)
	var black := Color(0.05, 0.035, 0.09, 1.0)
	shell.blob(Vector3(0, 0.035, 0.02), Vector3(0.05, 0.035, 0.075), black, 0.1, 3, 6)
	shell.blob(Vector3(0, 0.03, -0.065), Vector3(0.03, 0.025, 0.03), black, 0.1, 3, 6)
	for side in [-1.0, 1.0]:
		for i in 3:
			shell.tube([[Vector3(side * 0.03, 0.035, -0.04 + i * 0.04), 0.007, 0.007], [Vector3(side * 0.1, 0.05, -0.07 + i * 0.07), 0.005, 0.005], [Vector3(side * 0.14, 0.0, -0.09 + i * 0.09), 0.0, 0.0]], black, 3)
		shell.blob(Vector3(side * 0.016, 0.047, -0.088), Vector3.ONE * 0.011, Color(0.35, 1.0, 0.75, 0.0), 0.0, 2, 4)
	var mesh: ArrayMesh = shell.to_mesh()
	var count := maxi(12, int(46 * world.game.settings.effects_scale()))
	for spot in world.level.swarm_spots:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = count
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = Beasts.material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = spot
		add_child(node)
		var swarm := {"at": spot, "node": node, "home": [], "pos": [], "way": [], "scatter": 0.0}
		var local := RandomNumberGenerator.new()
		local.seed = hash([Vector3i(spot.round()), 3301])
		for i in count:
			var p := Vector3(local.randf_range(-1, 1), 0, local.randf_range(-1, 1)) * local.randf_range(0.2, 1.5)
			swarm.home.append(p)
			swarm.pos.append(p)
			swarm.way.append(local.randf() * TAU)
			_place_bug(swarm, i, 1.0)
		swarms.append(swarm)

func _place_bug(swarm: Dictionary, i: int, size: float) -> void:
	var basis := Basis(Vector3.UP, swarm.way[i]).scaled(Vector3.ONE * size * (0.8 + 0.5 * fposmod(i * 0.37, 1.0)))
	swarm.node.multimesh.set_instance_transform(i, Transform3D(basis, swarm.pos[i]))

func _swarms(delta: float, player_at: Vector3) -> void:
	for swarm in swarms:
		var off: Vector3 = player_at - swarm.at
		var near := off.length()
		if near > 45.0:
			continue
		if near < 5.0 and swarm.scatter == 0.0:
			swarm.scatter = 0.001
			world.weather.sound_at("skitter", swarm.at, -6.0)
			for i in swarm.pos.size():
				var away: Vector3 = swarm.pos[i] - Vector3(off.x, 0, off.z)
				swarm.way[i] = atan2(-away.x, -away.z) + rng.randf_range(-0.7, 0.7)
		if swarm.scatter > 0.0:
			# Away from you, into the cracks; they come back when you have gone.
			swarm.scatter += delta
			var gone := clampf(1.0 - (swarm.scatter - 1.4) / 0.6, 0.0, 1.0)
			if swarm.scatter > 2.0 and near > 16.0:
				swarm.scatter = 0.0
				for i in swarm.pos.size():
					swarm.pos[i] = swarm.home[i]
					_place_bug(swarm, i, 1.0)
			elif swarm.scatter < 2.2:
				for i in swarm.pos.size():
					swarm.way[i] += sin(swarm.scatter * 17.0 + i) * delta * 5.0
					swarm.pos[i] += Vector3(-sin(swarm.way[i]), 0, -cos(swarm.way[i])) * delta * (2.4 + fposmod(i * 0.71, 2.0))
					_place_bug(swarm, i, gone)
		elif near < 25.0:
			# At rest, a few of them turning on the spot.
			for k in 3:
				var i: int = rng.randi() % swarm.pos.size()
				swarm.way[i] += rng.randf_range(-0.9, 0.9)
				_place_bug(swarm, i, 1.0)

# ---------------------------------------------------------------- the things that are not there

func _watcher_at_the_edge(delta: float) -> void:
	var camera: Camera3D = world.game.camera
	if figure:
		figure_time -= delta
		var to := (figure.global_position - camera.global_position).normalized()
		# Look at it and it was never there.
		if figure_time <= 0.0 or (-camera.global_basis.z).dot(to) > 0.93:
			figure.queue_free()
			figure = null
			surge = maxf(surge, 0.35)
		return
	next_figure -= delta
	if next_figure > 0.0 or intensity < 0.15:
		return
	if world.director and not world.director.allow("edge"):
		next_figure = 4.0
		return
	next_figure = rng.randf_range(11.0, 26.0)
	var ahead := -camera.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var way := ahead.rotated(Vector3.UP, rng.randf_range(0.65, 0.95) * (-1.0 if rng.randf() < 0.5 else 1.0))
	var from: Vector3 = camera.global_position
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 16.0, 1))
	var reach: float = 16.0 if wall.is_empty() else from.distance_to(wall.position) - 0.8
	if reach < 4.0:
		return
	var at: Vector3 = from + way * reach
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 5.0, 1))
	if floor_hit.is_empty():
		return
	figure = Beasts.build("stalker", {})
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.004, 0.0, 0.012)
	black.disable_fog = true
	for part in [figure] + figure.find_children("*", "MeshInstance3D", true, false):
		part.material_override = black
	add_child(figure)
	figure.global_position = floor_hit.position + Vector3.UP * 1.3
	figure.scale = Vector3(0.8, 1.5, 0.8)
	figure.rotation.y = atan2(way.x, way.z)
	for side in [-1.0, 1.0]:
		var spark := Eyes.eye(0.2, Color(0.8, 1.0, 0.9))
		spark.position = Vector3(side * 0.12, 0.95, -0.35)
		figure.add_child(spark)
	figure_time = rng.randf_range(2.5, 5.0)

func _wall_eyes(delta: float) -> void:
	var camera: Camera3D = world.game.camera
	var forward := -camera.global_basis.z
	for entry in world.level.eyes:
		var node: MeshInstance3D = entry.node
		var to: Vector3 = node.global_position - camera.global_position
		var far := to.length()
		if far > 60.0:
			continue
		var stared := forward.dot(to / maxf(far, 0.01)) > 0.96 and far < 14.0 and staring <= 0.0
		entry.open = move_toward(entry.open, 0.0 if stared else 1.0, delta * (7.0 if stared else (4.0 if staring > 0.0 else 0.5)))
		var blink := 0.0 if fposmod(clock * 0.19 + node.position.x * 0.37, 1.0) > 0.03 else 1.0
		var material: ShaderMaterial = node.material_override
		material.set_shader_parameter("open", entry.open * (1.0 - blink))
		# The pupil follows you across.
		var local := camera.global_basis.inverse() * to
		var gaze := Vector2(clampf(-local.x * 0.04, -0.2, 0.2), clampf(-local.y * 0.03, -0.1, 0.1))
		if entry.get("mounted", false):
			local = node.global_basis.orthonormalized().inverse() * (-to / maxf(far, 0.01))
			gaze = Vector2(clampf(local.x * 0.3, -0.22, 0.22), clampf(local.y * 0.16, -0.1, 0.1))
		material.set_shader_parameter("gaze", gaze)
		material.set_shader_parameter("dilate", clampf(1.0 - far / 25.0, 0.1, 1.0))

func _screen_eyes(delta: float, allowed: float) -> void:
	for i in range(screen_eyes.size() - 1, -1, -1):
		var item: Array = screen_eyes[i]
		item[1] -= delta
		var done: float = 1.0 - item[1] / item[2]
		var material: ShaderMaterial = item[0].material
		material.set_shader_parameter("open", smoothstep(0.0, 0.18, done) * smoothstep(1.0, 0.9, done) * allowed)
		material.set_shader_parameter("gaze", ((glass.size * 0.5 - item[0].position) / glass.size) * Vector2(0.28, -0.14))
		if item[1] <= 0.0:
			item[0].queue_free()
			screen_eyes.remove_at(i)
	next_eyes -= delta
	if next_eyes > 0.0 or allowed <= 0.0 or intensity < 0.15:
		return
	if world.director and not world.director.allow("screen_eyes"):
		next_eyes = 4.0
		return
	next_eyes = rng.randf_range(6.0, 17.0) * (1.6 - intensity)
	var shader := Shader.new()
	shader.code = SCREEN_EYES % Eyes.EYE_CODE
	var wide: float = glass.size.x * rng.randf_range(0.08, 0.19)
	# Always out at the side, never where you are aiming.
	var at := Vector2(rng.randf_range(0.02, 0.2) if rng.randf() < 0.5 else rng.randf_range(0.78, 0.94), rng.randf_range(0.14, 0.7)) * glass.size
	for side in (2 if rng.randf() < 0.55 else 1):
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("iris", Color(0.55, 0.95, 0.8) if rng.randf() < 0.5 else Color(0.7, 0.45, 1.0))
		rect.material = material
		rect.size = Vector2(wide, wide)
		rect.position = at + Vector2(side * wide * 0.8, side * wide * 0.06)
		glass.add_child(rect)
		var whole := rng.randf_range(2.0, 3.6)
		screen_eyes.append([rect, whole, whole])

func _words(delta: float, allowed: float) -> void:
	if word_time > 0.0:
		word_time -= delta
		word.modulate.a = sin(PI * clampf(word_time / 3.0, 0.0, 1.0)) * 0.7 * allowed
		word.position += Vector2(sin(clock * 9.0) * 0.4, -delta * 6.0)
		return
	word.modulate.a = 0.0
	next_word -= delta
	if next_word > 0.0:
		return
	if world.director and not world.director.allow("words"):
		next_word = 4.0
		return
	next_word = rng.randf_range(14.0, 34.0)
	word.text = WORDS[rng.randi() % WORDS.size()]
	word.position = Vector2(rng.randf_range(0.08, 0.68), rng.randf_range(0.16, 0.74)) * glass.size
	word_time = 3.0
	world.weather.sound_at("whisper", world.game.player.global_position, -10.0)

func tick(delta: float) -> void:
	if world.game.game_state != "playing" or not is_instance_valid(world.game.player):
		glass.hide()
		return
	glass.show()
	clock += delta
	staring = maxf(0.0, staring - delta)
	tricks.tick(delta)
	surge = maxf(0.0, surge - delta * 0.55)
	var amount: float = world.game.settings.hell_distortion
	var player_at: Vector3 = world.game.player.global_position
	_swarms(delta, player_at)
	_wall_eyes(delta)
	_watcher_at_the_edge(delta)
	_screen_eyes(delta, amount)
	_words(delta, amount)
	if bug_time > 0.0 or not bugs.is_empty():
		bug_time -= delta
		for i in range(bugs.size() - 1, -1, -1):
			var bug: Dictionary = bugs[i]
			bug.age += delta
			bug.turn = lerpf(bug.turn, rng.randf_range(-6.0, 6.0), delta * 4.0)
			bug.way += bug.turn * delta
			bug.at += Vector2.from_angle(bug.way) * delta * 260.0 * (1.0 if fposmod(bug.age * 2.3, 1.0) < 0.7 else 0.0)
			if bug.age > 1.0 and (bug_time <= 0.0 or not Rect2(Vector2(-60, -60), glass.size + Vector2(120, 120)).has_point(bug.at)):
				bugs.remove_at(i)
		if amount <= 0.0:
			bugs.clear()
		glass.queue_redraw()

	var rel: Vector3 = player_at - world.level.start
	var state = world.campaign.state
	var strength := 0.0
	if remaining > 0:
		remaining = maxf(0,remaining-delta)
		var elapsed := duration-remaining
		match active:
			"backflow": apparition.position = origin + Vector3.UP * elapsed * 1.5
			"ceiling": apparition.position = origin + Vector3(elapsed*4.2,-elapsed*elapsed,0)
			"bier": apparition.rotation.z = lerpf(1.45,0,smoothstep(0.35,1.25,elapsed))
			"watcher","witness":
				if apparition.global_position.distance_to(world.game.player.global_position)<5:
					remaining = 0
		strength = sin(PI*elapsed/duration)*intensity
		if remaining == 0:
			apparition.queue_free()
			apparition = null
			cooldown = 1.1 if active == "witness" else 2.2
			active = ""
	strength = maxf(strength, surge * 0.9)
	# A slow tide of its own, deeper as you go on.
	strength = maxf(strength, maxf(0.0, sin(clock * 0.11) * sin(clock * 0.047) - 0.25) * intensity * 1.3)
	strength *= amount
	overlay.visible = strength > 0.008
	if overlay.visible:
		overlay.material.set_shader_parameter("strength", strength)
		var beat := pow(maxf(0.0, sin(clock * TAU * 0.83)), 8.0)
		overlay.material.set_shader_parameter("pulse", beat)

	if remaining > 0:
		return
	cooldown = maxf(0,cooldown-delta)
	if state == world.campaign.State.UNDERCRYPT:
		if rel.z < -112:
			set_intensity(0.65)
			if rel.x > 5 and absf(rel.z+136)<7: scare("witness")
		elif rel.x < -8 and absf(rel.z+56)<7:
			scare("backflow")
		elif rel.z < -75:
			set_intensity(0.5)
			scare("bier")
		elif rel.z < -33:
			set_intensity(0.35)
			scare("ceiling")
		elif rel.z < -10: scare("watcher")
	elif state == world.campaign.State.REVEALED:
		set_intensity(0.8)
		if world.weather.flash > 0.1:
			scare("colossus")
	elif state == world.campaign.State.ASCENT:
		set_intensity(0.45 + 0.025 * world.campaign.reached)
		if world.campaign.reached >= 8:
			scare("mourner")
