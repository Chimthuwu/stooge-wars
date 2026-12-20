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
