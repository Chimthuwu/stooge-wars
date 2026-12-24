extends "res://vault/live.gd"
# What moves in Neon Shores: the train, the sea and its foam, the rings in the manta tanks, the fish,
# the club lights, the watching eye over the hotels, and the sounds. Cosmetic only.

const SEA := -1.2
const Rail := preload("res://rail/lines.gd")

var surge := 0.0
var neon: ShaderMaterial      # every tube and lamp poured by the city kit
var weather
var pupil: MeshInstance3D
var halo := Node3D.new()
var foam: Array[MeshInstance3D] = []
var fish: Array = []
var spinners: Array[Node3D] = []
var club_lamps: Array[OmniLight3D] = []

func setup():
	var builder = preload("res://arena_builder.gd")
	Rail.install(self, game, "neon")      # the Bayside monorail: a real train, rideable (rail/)
	water_plane(Vector3(0, SEA, 352), Vector2(1100, 400), Color("17607a"), Color("ffb58c"))
	_foam(builder)
	# The eye over the hotels, in its ring.
	add_child(halo)
	halo.position = Vector3(0, 66, -74)
	var hull = builder.create_material(Color("26324c"), 0.42, 0.45)
	var iris = builder.create_material(Color("42ddc4"), 0, 1, Color("2ce6b9"), 1.2)
	for i in 48:
		var a := TAU * i / 48
		var arm := Vector3(sin(a), cos(a), 0)
		builder.add_detail(halo, "Segment", arm * 18, Vector3(2.3, 3.0, 2), hull, Vector3(0, 0, -a))
		builder.add_detail(halo, "Slit", arm * 16.2, Vector3(1.9, 0.4, 2.3), iris, Vector3(0, 0, -a))
		if i % 3 == 0:
			builder.add_detail(halo, "Spine", arm * 22, Vector3(0.6, 8, 0.7), hull, Vector3(0, 0, -a))
	preload("res://arena_site.gd").join_static(halo)
	eye(halo.position, 29, Color("2effba"))
	pupil = eyes.back()
	eye(Vector3(64, 7.2, 88.6), 3.0, Color("ff5070"))
	_fish(builder)
	_club(builder)
	for x in [-91.0, -36.0, 36.0, 91.0]:
		light_pool(Vector3(x, 3.5, -12), Color("ffb08a"), 20, 2.0)
	for x in [-150.0, -60.0, 60.0, 150.0]:
		light_pool(Vector3(x, 6, 104), Color("ff6aa8") if x < 0 else Color("4ff0dd"), 24, 2.0)
	light_pool(Vector3(64, 5, 94), Color("4ff0dd"), 18, 2.5)
	light_pool(Vector3(-174, 5, 94), Color("ff4fa0"), 18, 3.0)
	light_pool(Vector3(-172, 6, -20), Color("ffb040"), 20, 2.5)
	# Tonight's picture at the Starlite: it watches the cars.
	eye(Vector3(190, 10.2, -188.35), 15.0, Color("ff7ab0"))
	# Surf along the shore, the club through its walls, the harbour bell, the clinic's alarm.
	for x in [-200.0, -60.0, 60.0, 200.0]:
		sound(Vector3(x, 0, 156), [49, 0, 0, 55, 0, 0, 0, 0], 0.9)
	sound(Vector3(-174, 4, 50), [110, 165, 220, 330, 277, 165, 220, 247, 98, 147, 196, 294, 247, 196, 147, 123], 0.28, true, "Music")
	sound(Vector3(-63, 4, 51), [392, 0, 494, 0, 587, 494, 0, 0, 440, 0, 523, 0, 659, 0, 0, 0], 0.34, true, "Music")
	sound(Vector3(-126, 4, 156), [523, 392, 0, 0, 0, 0, 0, 0, 0, 0], 0.7)
	sound(Vector3(-198, 5, -52), [311, 233, 0, 0, 0, 0], 0.8)

func _foam(builder):
	var z := 134.0 - SEA / 0.06
	for i in 3:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.94, 0.92, 0.5)
		var line := Node3D.new()
		# Broken into dashes so the edge is ragged.
		for k in 90:
			var x := -288.0 + k * 6.4 + (i * 2.1)
			if (x > -112 and x < -92) or (x > 64 and x < 224 and i > 0):
				continue
			builder.add_detail(line, "Foam", Vector3(x, 0, sin(k * 1.7 + i) * 0.7), Vector3(5.4 + sin(k * 2.3) * 1.4, 0.02, 0.45), mat, Vector3(0, sin(k * 0.9) * 0.08, 0))
		preload("res://arena_site.gd").join_static(line)
		line.position = Vector3(0, SEA + 0.08, z)
		add_child(line)
		var node: MeshInstance3D = line.find_children("*", "MeshInstance3D", true, false)[0]
		node.set_meta("line", line)
		foam.append(node)

# Rays and shoals circling inside the tanks.
func _fish(builder):
	var colours := [Color("ff8a5c"), Color("ffd94a"), Color("6ae0ff"), Color("ff6fb8"), Color("b8ff8a")]
	for tank: Array in [[20.0, 106.0, 17.5, 28.5, 26], [32.0, 84.0, 41.5, 45.5, 10], [32.0, 84.0, 58.5, 62.5, 10]]:
		for i in tank[4]:
			var body := Node3D.new()
			var mat = builder.create_material(colours[i % 5], 0, 0.6, colours[i % 5], 0.7)
			var ray: bool = i % 9 == 0
			# An oval body (a flat wide one for the rays) and a tail.
			var oval := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.5
			ball.height = 1.0
			ball.radial_segments = 8
			ball.rings = 4
			oval.mesh = ball
			oval.scale = Vector3(2.0, 0.22, 1.8) if ray else Vector3(0.95, 0.42, 0.2)
			oval.material_override = mat
			body.add_child(oval)
			var fin := MeshInstance3D.new()
			var wedge := PrismMesh.new()
			wedge.size = Vector3(0.42, 0.36, 0.05)
			fin.mesh = wedge
			fin.material_override = mat
			fin.position = Vector3(-0.58, 0, 0)
			fin.rotation.z = -PI / 2
			body.add_child(fin)
			if ray:
				fin.position = Vector3(0, 0, -1.6)
				fin.rotation = Vector3(PI / 2, 0, 0)
				fin.scale = Vector3(0.4, 4.0, 1.0)
			add_child(body)
			fish.append([body, tank, i * 0.37, 1.4 + (i * 7 % 40) * 0.1, ray])

# The club's light: the floor and the wall behind the stage are drawn by a shader from the match
# clock, on the music's own beat; the heads on the grid sweep in fours.
const BEAT := 0.56
var club_light: Array[ShaderMaterial] = []

func _club(builder):
	for spec: Array in [[Vector3(-174, 0.075, 37.25), Vector2(28, 18.5), 0.0, 0], [Vector3(-174, 5.4, 15.35), Vector2(18, 6.6), PI / 2, 1]]:
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = spec[1]
		sheet.mesh = plane
		sheet.position = spec[0]
		sheet.rotation.x = spec[2]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://vault/neon_club.gdshader")
		mat.set_shader_parameter("wall", spec[3])
		mat.set_shader_parameter("span", spec[1])
		sheet.material_override = mat
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sheet)
		club_light.append(mat)
	# A ring flown over the floor.
	var ring := Node3D.new()
	var chrome = builder.create_material(Color("b4bac6"), 0.85, 0.25)
	for i in 32:
		var a := TAU * i / 32
		builder.add_detail(ring, "Ring", Vector3(sin(a) * 7.5, 7.0, cos(a) * 5.6), Vector3(1.5, 0.22, 0.3), chrome, Vector3(0, a, 0))
		var lit = builder.create_material(Color("ff4fa0") if i % 2 else Color("55e6ff"), 0, 0.5, Color("ff4fa0") if i % 2 else Color("55e6ff"), 2.2)
		builder.add_detail(ring, "Lit", Vector3(sin(a) * 7.5, 6.86, cos(a) * 5.6), Vector3(1.3, 0.05, 0.12), lit, Vector3(0, a, 0))
		if i % 8 == 0:
			builder.add_detail(ring, "Cable", Vector3(sin(a) * 7.5, 8.9, cos(a) * 5.6), Vector3(0.04, 3.7, 0.04), chrome)
	preload("res://arena_site.gd").join_static(ring)
	ring.position = Vector3(-174, 0, 37.2)
	add_child(ring)
	for i in 12:
		var rig := Node3D.new()
		rig.position = Vector3(-192.0 + (i % 6) * 7.2, 7.9, 28.0 if i < 6 else 40.0)
		var colour: Color = [Color("ff4fa0"), Color("55e6ff"), Color("9a6bff")][i % 3]
		var beam := StandardMaterial3D.new()
		beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam.albedo_color = Color(colour, 0.055)
		builder.add_detail_cylinder(rig, "Beam", Vector3(0, -3.8, 0), 0.07, 0.95, 7.6, beam)
		add_child(rig)
		spinners.append(rig)
		if i % 3 == 0:
			var lamp = light_pool(rig.position + Vector3.DOWN * 4.0, colour, 14, 2.0)
			lamp.set_meta("animated", true)
			club_lamps.append(lamp)
	# Haze: a few wide, faint sheets that drift, catching the beams.
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	for i in 7:
		var puff := Sprite3D.new()
		puff.texture = soft
		puff.pixel_size = 0.2
		puff.scale.y = 0.4
		puff.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		puff.modulate = Color(0.75, 0.6, 1.0, 0.05)
		puff.position = Vector3(-190.0 + i * 5.4, 2.6 + (i % 3) * 1.1, 32.0 + (i * 7 % 16))
		puff.set_meta("home", puff.position)
		add_child(puff)
		haze.append(puff)
	# The kick, under the tune, both on the same beat.
	sound(Vector3(-174, 2, 27), [52, 0, 52, 0, 52, 0, 52, 41], BEAT * 0.5, true, "Music")

var haze: Array[Sprite3D] = []

func _process(delta):
	if neon == null:
		var poured = game.arena_root.find_child("City", true, false)
		if poured != null and poured.has_meta("neon"):
			neon = poured.get_meta("neon")
	if not is_instance_valid(weather):
		weather = game.arena_root.find_child("DistrictWeather", true, false)
	elif neon != null:
		neon.set_shader_parameter("level", lerpf(0.28, 1.0, weather.look.get("dark", 1.0)))
	super(delta)
	var t: float = game.mp.match_clock
	halo.rotation.z = t * 0.065
	pupil.material_override.set_shader_parameter("open", smoothstep(0, 0.5, absf(fposmod(t, 13) - 6.5)))
	water_shader.set_shader_parameter("clock", t)
	water_shader.set_shader_parameter("beacon", Vector3(0, 14, 520))
	water_shader.set_shader_parameter("strength", 1.0)
	for i in foam.size():
		var wave := fposmod(t * 0.16 + i / 3.0, 1.0)
		var line: Node3D = foam[i].get_meta("line")
		line.position.z = 134.0 - SEA / 0.06 + 2.6 - wave * 4.6 * (1.0 + surge * 0.9)
		line.position.y = SEA + 0.07 + wave * (0.12 + surge * 0.18)
		var mat: StandardMaterial3D = foam[i].material_override
		mat.albedo_color.a = sin(wave * PI) * (0.6 + surge * 0.3)
	for f: Array in fish:
		var body: Node3D = f[0]
		var tank: Array = f[1]
		var a: float = f[2] + t * (0.09 if f[4] else 0.2)
		var mid := Vector3((tank[0] + tank[1]) * 0.5, f[3], (tank[2] + tank[3]) * 0.5)
		body.position = mid + Vector3(cos(a) * (tank[1] - tank[0]) * 0.46, sin(a * 3.0) * 0.35, sin(a) * (tank[3] - tank[2]) * 0.38)
		var ahead := Vector2(-sin(a) * (tank[1] - tank[0]) * 0.46, cos(a) * (tank[3] - tank[2]) * 0.38)
		body.rotation.y = atan2(ahead.x, ahead.y) if f[4] else atan2(-ahead.y, ahead.x)
	var beat := t / BEAT
	for mat in club_light:
		mat.set_shader_parameter("beat", fposmod(beat, 256.0))
	for i in spinners.size():
		# Four bars sweeping together, then four bars crossing.
		var part := fposmod(beat, 32.0) < 16.0
		var swing := beat * PI / 4.0 + (0.0 if part else i * 0.9)
		spinners[i].rotation = Vector3(sin(swing) * 0.6, 0, cos(swing * 0.5 + i * 0.5) * 0.55)
		spinners[i].visible = part or (int(beat) + i) % 3 != 0
	for i in club_lamps.size():
		club_lamps[i].light_energy = 1.1 + 2.4 * pow(1.0 - fposmod(beat + i * 0.5, 1.0), 2.0)
	for i in haze.size():
		var home: Vector3 = haze[i].get_meta("home")
		haze[i].position = home + Vector3(sin(t * 0.13 + i) * 3.0, sin(t * 0.21 + i * 2.0) * 0.3, cos(t * 0.1 + i) * 2.0)

# Wading is fine; swimming out to sea puts you back on the boardwalk.
func _physics_process(_delta):
	if game.game_state == "playing" and game.player.position.y < -2.0:
		if game.riding.riding():
			game.riding.ride.revive(Transform3D(Basis.IDENTITY, Vector3(0, 1, 122)))
		else:
			game.player.position = Vector3(0, 1, 122)
			game.player.velocity = Vector3.ZERO

static func grade() -> Dictionary:
	# The last light over the water: warm from the south, indigo overhead, a thin violet haze.
	return {"panorama":"res://art/neon/sky.jpg","sky":Color("2a2c66"),"horizon":Color("e8788a"),"identity":1.0,"ambient":Color("9d92c4"),"fog":Color("a96c92"),"fog_density":0.0008,"exposure":0.98,"ambient_mul":0.66,"sky_mul":0.95,"light_a":Color("ffab84"),"light_energy":0.95}
