extends Node3D
# Shared by the Bayou swarm and the merged outbreak. All props and
# audio live under the match owner, separate from static collision.
const Builder := preload("res://arena_builder.gd")
const Site := preload("res://arena_site.gd")
var halo: GradientTexture2D
var lamps: Array[OmniLight3D] = []
var yoke: Node3D
var bell: AudioStreamPlayer3D
var toll_wave := 0
var toll_age := 0.0
var doubled := false
var alarm := 0.0

var slick: PlaneMesh

func build(texture: GradientTexture2D, merged: bool, rain := false) -> void:
	halo = texture
	var site := Site.new()
	site.root = self
	var kit := preload("res://vault/bayou_kit.gd").new()
	if merged:
		if rain:
			_make_slick()
		# From the rally through downtown to the barn, the same work lights
		# lead the way. Keep the centre of each lane open.
		for z in [-112, -202, -263, -319, -379, -438, -479]:
			var rail := _rail(site, kit, Vector3(0, 0, z), 0.0)
			site.root = rail
			for i in 12:
				kit.stain(site, Vector3(1.6 + sin(i * 0.4), 0.0, 0.53 * i), 1.6 - i * 0.1, i - z * 7)
			# A single batch across the full route defeats frustum culling.
			_join_details(rail)
			if slick:
				var patch := MeshInstance3D.new()
				patch.mesh = slick
				patch.position.y = 0.008
				patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				patch.visibility_range_end = 76.0
				rail.add_child(patch)
		# Bleached light picks out the barn doors. Across downtown it silhouettes the first wave.
		for spot: Vector3 in [Vector3(-7, 3.7, -488), Vector3(7, 3.7, -488), Vector3(0, 4, -216), Vector3(0, 3, -133)]:
			var pool := OmniLight3D.new()
			pool.position = spot
			pool.light_color = Color("97c8c4")
			pool.light_energy = 3.3
			pool.omni_range = 13.0
			pool.distance_fade_enabled = true
			pool.distance_fade_begin = 46.0
			pool.distance_fade_length = 20.0
			add_child(pool)
		site.root = Node3D.new()
		add_child(site.root)
		for x in [-14, -9, 10, 13, 21]:
			Builder.add_detail_cylinder(site.root, "Chain", Vector3(x, 4.8, -490.6), 0.04, 0.04, 4.2, kit.steel(site))
			kit.carcass(site, Vector3(x, 2.7, -490.6), 1.2)
		_join_details(site.root)
	else:
		preload("res://vault/bayou_poopies.gd").supper(site, kit)
		_rail(site, kit, Vector3(-10, 0, -67), PI / 2)
		_rail(site, kit, Vector3(0, 0, -39), 0.0)
		_rail(site, kit, Vector3(21, 0, 40), -PI / 2)
		# Broken drag marks on the gravel, ending in pools under the rail.
		for road: Vector3 in [Vector3(0, 0.025, -50), Vector3(-54, 0.025, -32), Vector3(52, 0.025, -46)]:
			for i in 19:
				var trail := Vector3(1.25 * sin(i * 0.34), 0, i * 0.64)
				kit.stain(site, road + trail, 0.8 + i * 0.045, i)
		for i in 7:
			kit.stain(site, Vector3(-0.35 - 0.44 * i, 0.025, -67.4 - i * 0.41), 1.2, i)
		Site.join_static(self, 90.0, false)
	_hang_bell(Vector3(0, 5.48, -201.38) if merged else Vector3(-1.0, 5.24, 7.2))

func _join_details(group: Node3D) -> void:
	Site.join_static(group, 90.0, false)
	for part in group.get_children():
		if part is MeshInstance3D:
			part.visibility_range_end = 112.0

func _make_slick() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.045
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	grain.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://swarm/rain_slick.gdshader")
	mat.set_shader_parameter("grain", grain)
	mat.render_priority = -1
	slick = PlaneMesh.new()
	slick.size = Vector2(12, 36)
	slick.material = mat

static func _wave(seconds: float, sample: Callable) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 16000
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var count := int(seconds * wave.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in count:
		pcm.encode_s16(i * 2, int(clampf(sample.call(float(i) / wave.mix_rate), -1.0, 1.0) * 30000.0))
	wave.data = pcm
	return wave

# The road out of the trailer camp and the two approaches to the restaurant.
# Hang the sides at the edges, out of the way of traffic and the rifle sight.
func _rail(s, kit, at: Vector3, yaw: float) -> Node3D:
	var rail := Node3D.new()
	rail.position = at
	rail.rotation.y = yaw
	add_child(rail)
	s.root = rail
	var wood: StandardMaterial3D = kit.planks(s)
	var iron: StandardMaterial3D = kit.rust(s)
	for side in [-1.0, 1.0]:
		Builder.add_detail(rail, "Post", Vector3(5.3 * side, 2.4, 0), Vector3(0.22, 7, 0.24), wood)
		Builder.add_detail(rail, "Brace", Vector3(4.55 * side, 4.76, 0), Vector3(0.16, 2.2, 0.14), wood, Vector3(0, 0, side * 0.78))
	Builder.add_detail(rail, "Rail", Vector3(0, 5.54, 0), Vector3(11.7, 0.25, 0.26), iron)
	for x: float in [-4.0, -2.85, -1.2, 1.6, 2.64, 3.76]:
		var drop := 0.95 + 0.53 * sin(x * 3.0 + at.z)
		Builder.add_detail_cylinder(rail, "Chain", Vector3(x, 5.45 - drop * 0.5, 0), 0.026, 0.026, drop, iron)
		if absf(x) > 2.0:
			kit.carcass(s, Vector3(x, 5.45 - drop, 0), 1.06 + 0.18 * cos(x + at.x))
		else:
			Builder.add_detail(rail, "Hook", Vector3(x + 0.07, 5.45 - drop, 0), Vector3(0.24, 0.05, 0.06), iron, Vector3(0, 0, 0.45))
	var bulb := Vector3(0, 5.14, 0)
	Builder.add_detail_cylinder(rail, "Shade", bulb + Vector3.UP * 0.16, 0.14, 0.44, 0.26, iron)
	Builder.add_detail_cylinder(rail, "Bulb", bulb, 0.12, 0.09, 0.26, kit.glow(s, Color("ff5526"), 4.0))
	var light := OmniLight3D.new()
	light.light_color = Color("ff391c")
	light.light_energy = 5.6
	light.omni_range = 11.0
	light.omni_attenuation = 0.75
	light.position = bulb + Vector3(0, -0.6, 1.1)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42.0
	light.distance_fade_length = 20.0
	rail.add_child(light)
	lamps.append(light)
	var bloom := Sprite3D.new()
	bloom.texture = halo
	bloom.position = bulb
	bloom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bloom.modulate = Color(1.0, 0.12, 0.03, 0.75)
	bloom.pixel_size = 0.12
	rail.add_child(bloom)
	s.root = self
	return rail

# Mounted outside the parapet, above the door. All the metal swings
# from one pivot. No collision or grapple surface in the doorway.
func _hang_bell(at: Vector3) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("372221")
	iron.metallic = 0.52
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("c58b47")
	brass.metallic = 0.61
	brass.roughness = 0.38
	yoke = Node3D.new()
	yoke.position = at
	add_child(yoke)
	Builder.add_detail(self, "Bracket", yoke.position - Vector3(0, 0, 0.55), Vector3(0.21, 0.20, 1.5), iron)
	Builder.add_detail_cylinder(yoke, "Stem", Vector3.DOWN * 0.22, 0.09, 0.09, 0.44, iron)
	Builder.add_detail_cylinder(yoke, "Shoulder", Vector3.DOWN * 0.40, 0.18, 0.36, 0.2, brass)
	Builder.add_detail_cylinder(yoke, "Bell", Vector3.DOWN * 0.80, 0.36, 0.46, 0.6, brass)
	Builder.add_detail_cylinder(yoke, "Lip", Vector3.DOWN * 1.21, 0.46, 0.66, 0.22, brass)
	Builder.add_detail_cylinder(yoke, "Mouth", Vector3.DOWN * 1.33, 0.66, 0.64, 0.04, iron)
	Builder.add_detail_cylinder(yoke, "Clapper", Vector3.DOWN * 1.45, 0.09, 0.14, 0.25, iron)
	for part in yoke.get_children():
		part.visibility_range_end = 85.0

# A cracked iron bell over the restaurant. Inharmonic partials beat
# against each other after the short clapper impact. One cached effect.
static var clang: AudioStreamWAV

func tick(delta: float, current: int, stampede: bool) -> void:
	if current == 0:
		if toll_wave > 0:
			toll_wave = 0
			alarm = 0.0
			if slick: slick.material.set_shader_parameter("alarm", alarm)
			yoke.rotation.z = 0.0
			bell.stop()
			for lamp in lamps:
				lamp.light_energy = 5.6
		return
	if toll_wave != current:
		if not bell:
			if clang == null:
				clang = _wave(3.6, func(t: float):
					var a := TAU * t
					var iron := sin(a * 119.0) * 0.28 + sin(a * 122.2) * 0.22 + sin(a * 286.0) * 0.22
					var crack := sin(a * 746.0) * 0.17 + sin(a * 1361.0) * 0.14 + sin(a * 2033.0) * 0.16
					return (iron * exp(-1.6 * t) + crack * exp(-5.5 * t)) * minf(1.0, t * 500.0))
			bell = AudioStreamPlayer3D.new()
			bell.stream = clang
			bell.position = yoke.position
			bell.unit_size = 60.0
			bell.max_distance = 390.0
			bell.volume_db = -4.0
			add_child(bell)
			bell.bus = "SFX"
		toll_wave = current
		toll_age = 0.0
		doubled = false
		bell.play()
	toll_age += delta
	if stampede and not doubled and toll_age >= 1.35:
		doubled = true
		bell.play()
	var age := toll_age - (1.35 if doubled else 0.0)
	yoke.rotation.z = 0.94 * sin(age * 9.0) * exp(-age * 1.25)
	# A slow surge through the lamps. Leave enough light to pick a route.
	var last := alarm
	alarm = maxf(0.28 if stampede else 0.0, smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.55, 4.0, age)))
	if alarm != last:
		if slick: slick.material.set_shader_parameter("alarm", alarm)
		for lamp in lamps:
			lamp.light_energy = 5.6 + 6.0 * alarm
