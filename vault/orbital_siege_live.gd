extends Node3D
const Site = preload("res://arena_site.gd")
const Eyes = preload("res://sky/eyes.gd")
var lift: AnimatableBody3D
var eyes: Array[MeshInstance3D] = []
var rotor: Node3D
var clock := 0.0
func _ready():
	load("res://vault/orbital_siege_works.gd").build(self)
	for side in [-1, 1]:
		var eye := Eyes.mounted(17, Color("ffbe32"))
		eye.position = Vector3(0,23,2*side)
		if side == -1: eye.rotation.y = PI
		add_child(eye)
		eyes.append(eye)
	lift = AnimatableBody3D.new()
	lift.name = "Freight"
	lift.position = Vector3(-24,-0.32,-35)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(8,0.8,9)
	lift.add_child(hit)
	var s := Site.new()
	Site.Builder.add_detail(lift,"Platform",Vector3.ZERO,hit.shape.size,s.m(Color("ff9326"),0.3,0.6,0.4))
	add_child(lift)
	rotor = Node3D.new()
	rotor.position = Vector3(0,23,0)
	add_child(rotor)
	for i in 12:
		var a := TAU*i/12
		Site.Builder.add_detail(rotor,"Tooth",Vector3(sin(a),cos(a),0)*9,Vector3(1.7,2,4.8),s.m(Color("ffc050"),0.2,0.6,1.0),Vector3(0,0,-a))
	var sound := AudioStreamPlayer3D.new()
	var hum := AudioStreamWAV.new()
	hum.format = AudioStreamWAV.FORMAT_16_BITS
	hum.mix_rate = 22050
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = 44100
	var samples := PackedByteArray()
	samples.resize(88200)
	for i in 44100:
		var t := TAU*i/22050
		var tone := sin(t*65+0.5*sin(t)) + 0.3*sin(t*131)
		samples.encode_s16(i*2,int(4400*tone))
	hum.data = samples
	sound.stream = hum
	sound.position = rotor.position
	sound.unit_size = 15
	sound.max_distance = 95
	sound.bus = "Ambient"
	sound.autoplay = true
	add_child(sound)

func _physics_process(delta):
	clock += delta
	if lift:
		var phase := fposmod(clock,8)
		lift.position.y = -0.32 + 7.92 * smoothstep(1.5,4.0,minf(phase,8-phase+1.5))
		rotor.rotation.z = clock*0.45
	var camera := get_viewport().get_camera_3d()
	if camera:
		for eye in eyes:
			var dir := eye.to_local(camera.global_position).normalized()
			eye.material_override.set_shader_parameter("gaze",Vector2(dir.x*0.2,dir.y*0.13))
			eye.material_override.set_shader_parameter("open",smoothstep(0,0.12,absf(fposmod(clock,4)-2)))

static func grade() -> Dictionary:
	return {"identity":1.0,"ambient":Color("8994ac"),"fog":Color("162253"),"fog_density":0.002,"sky_mul":0.15,"light_a":Color("ffdda6"),"light_energy":1.8}
