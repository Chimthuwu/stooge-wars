extends "res://vault/live.gd"
var train: Node3D
var pupil: MeshInstance3D
var halo := Node3D.new()
func setup():
	train = carriages(7,Color("7cecff"))
	water_plane(Vector3(0,-3.85,338),Vector2(1000,366),Color("08152c"),Color("25e6c3"))
	add_child(halo)
	halo.position = Vector3(0,51,-39)
	var builder = preload("res://arena_builder.gd")
	var hull = builder.create_material(Color("13202c"),0.42,0.45)
	var iris = builder.create_material(Color("42ddc4"),0,1,Color("2ce6b9"),1.2)
	for i in 48:
		var a := TAU*i/48
		var arm := Vector3(sin(a),cos(a),0)
		builder.add_detail(halo,"Segment",arm*24,Vector3(2.98,4.0,3),hull,Vector3(0,0,-a))
		builder.add_detail(halo,"Slit",arm*21.8,Vector3(2.5,0.52,3.3),iris,Vector3(0,0,-a))
		if i%3==0: builder.add_detail(halo,"Spine",arm*29,Vector3(0.87,11,1),hull,Vector3(0,0,-a))
	preload("res://arena_site.gd").join_static(halo)
	eye(Vector3(0,51,-39),39,Color("2effba"))
	pupil = eyes.back()
	for d in [-1,1]:
		light_pool(Vector3(d*20,6,55),Color("19ebda"),22,3)
		light_pool(Vector3(d*134,8,8),Color("f53187"),33,4)
		for x in [45,95,148,215]:
			light_pool(Vector3(d*x,7,101),Color("ff346c") if x%2 else Color("2cffdf"),21,3)
	light_pool(Vector3(-147,7,70),Color("fc3573"),22,4)
	light_pool(Vector3(0,6,79),Color("18e3dc"),20,5)
	sound(Vector3(0,5,21),[61,63,92,0,0,0,0,0],0.86)
	eye(Vector3(0,9,75),6,Color("ff5070"))
	sound(Vector3(-148,4,70),[110,165,220,330,277,165,220,247,98,147,196,294,247,196,147,123],0.28,true,"Music")
	sound(Vector3(-27,2,196),[98,98,0,0,0,0,0,0],0.72)
func _process(delta):
	super(delta)
	var t: float = game.mp.match_clock
	halo.rotation.z = t*0.065
	pupil.material_override.set_shader_parameter("open",smoothstep(0,0.5,absf(fposmod(t,13)-6.5)))
	train.position = Vector3(fposmod(t*29+175,900)-470,24,-156)
	train.visible = train.position.x<329 and train.position.x> -432
	water_shader.set_shader_parameter("clock",t)
	water_shader.set_shader_parameter("beacon",Vector3(12,18,190))
	water_shader.set_shader_parameter("strength",1.0)

func _physics_process(_delta):
	if game.game_state=="playing" and game.player.position.y < -2.0:
		if game.riding.riding():
			game.riding.ride.revive(Transform3D(Basis.IDENTITY,Vector3(0,1,130)))
		else:
			game.player.position = Vector3(0,1,130)
			game.player.velocity = Vector3.ZERO

static func grade() -> Dictionary:
	return {"panorama":"res://vault/neon_shores_sky.png","sky":Color("110d2e"),"horizon":Color("7b3053"),"identity":1.0,"ambient":Color("8797ba"),"fog":Color("263652"),"fog_density":0.0031,"exposure":1.02,"ambient_mul":0.45,"sky_mul":0.82,"light_a":Color("8bb1ec"),"light_energy":0.63}
