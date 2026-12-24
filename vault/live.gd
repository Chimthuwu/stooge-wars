extends Node3D
const Eyes = preload("res://sky/eyes.gd")
var eyes: Array[MeshInstance3D] = []
var game
var elapsed := 0.0

func _ready():
	game = get_parent().get_parent().get_parent()
	setup()

func setup(): pass

func eye(at: Vector3, width: float, iris: Color, yaw := 0.0):
	var mesh := Eyes.mounted(width,iris)
	mesh.position = at
	mesh.rotation.y = yaw
	add_child(mesh)
	eyes.append(mesh)

func sound(at: Vector3, notes: Array, interval: float, repeat := true, bus := "Ambient"):
	var audio := AudioStreamPlayer3D.new()
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var length := int(interval*wave.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(length*notes.size()*2)
	for i in notes.size():
		var phase: float = TAU*notes[i]/wave.mix_rate
		for j in length:
			var envelope := minf(1,j/180.0)*pow(1.0-float(j)/length,2)
			var v := sin(j*phase)+0.33*sin(j*phase*2.01)+0.2*sin(j*phase*3.04)
			pcm.encode_s16((i*length+j)*2,int(envelope*v*7500))
	wave.data = pcm
	if repeat:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = length*notes.size()
	audio.stream = wave
	audio.position = at
	audio.unit_size = 14
	audio.max_distance = 85
	audio.bus = bus
	add_child(audio)
	if not repeat: audio.finished.connect(audio.queue_free)
	audio.play()
	return audio

func _process(delta):
	elapsed += delta
	var camera := get_viewport().get_camera_3d()
	if camera:
		for lens in eyes:
			var d := lens.to_local(camera.global_position).normalized()
			lens.material_override.set_shader_parameter("gaze",Vector2(d.x*0.2,d.y*0.12))
			lens.material_override.set_shader_parameter("open",smoothstep(0,0.14,absf(fposmod(elapsed,5)-2)))

# Non-solid scenery driven by match time. Never advances simulation or damage.
var water_shader: ShaderMaterial
func water_plane(at: Vector3, span: Vector2, base: Color, glow: Color):
	var node := MeshInstance3D.new()
	var sea := PlaneMesh.new()
	sea.size = span
	sea.subdivide_depth = 52
	sea.subdivide_width = 64
	node.mesh = sea
	node.position = at
	water_shader = ShaderMaterial.new()
	water_shader.shader = preload("res://vault/lake_surface.gdshader")
	water_shader.set_shader_parameter("water",base)
	water_shader.set_shader_parameter("glimmer",glow)
	node.material_override = water_shader
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func light_pool(at: Vector3, color: Color, radius: float, energy: float):
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 0.54
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 32
	lamp.distance_fade_length = 28
	add_child(lamp)
	return lamp

func carriages(count: int,accent: Color):
	var train := Node3D.new()
	var builder = preload("res://arena_builder.gd")
	var shell = builder.create_material(Color("293340"),0.65,0.36)
	var belt = builder.create_material(accent,0,0.5,accent,0.75)
	var dark = builder.create_material(Color("090d19"),0.5,0.6)
	for i in count:
		var x := i*17.0
		builder.add_detail(train,"Coach",Vector3(x,2.16,0),Vector3(16.6,3.3,3.8),shell)
		builder.add_detail(train,"Roof",Vector3(x,3.99,0),Vector3(15.6,0.38,3.2),dark)
		builder.add_detail(train,"Undercarriage",Vector3(x,0.35,0),Vector3(14,0.5,3),dark)
		for d in [-1,1]:
			builder.add_detail(train,"Line",Vector3(x,1,d*1.92),Vector3(16.6,0.17,0.06),belt)
			for j in 7:
				builder.add_detail(train,"Window",Vector3(x-6+j*2,2.6,d*1.93),Vector3(1.6,1,0.08),dark if (j+i)%4==0 else belt)
	for d in [-1,1]: builder.add_detail(train,"Headlight",Vector3((count-1)*17+8.36,1,d),Vector3(0.13,0.32,0.7),belt)
	preload("res://arena_site.gd").join_static(train)
	add_child(train)
	return train

# A train as separate coaches, so each can be put out as it goes into a building at the end of the line.
var convoy: Array[Node3D] = []

func coaches(count: int,accent: Color):
	for i in count: convoy.append(carriages(1,accent))

# Run it along x between -end and end at height y; `lap` is the seconds from one run to the next.
func run_convoy(t: float,speed: float,lap: float,end: float,y: float,z: float):
	var head := fposmod(t,lap)*speed-end
	for i in convoy.size():
		var x := head-i*17.0
		convoy[i].position = Vector3(x,y,z)
		convoy[i].visible = absf(x)<=end
