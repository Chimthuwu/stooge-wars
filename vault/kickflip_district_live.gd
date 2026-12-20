extends "res://vault/live.gd"

var train: Node3D
var vents := []

func setup():
	train = carriages(5,Color("ffaa4a"))
	eye(Vector3(82,9,43),8,Color("eaff3d"))
	for x in [-61,-37,-13]:
		eye(Vector3(x,5,-32.99),9,Color("b8ef48"))
		vents.append(light_pool(Vector3(x,1,-30),Color("93f83d"),17,3))
	for x in [-120,-80,-40,0,40,80,120]:
		light_pool(Vector3(x,8,-99),Color("ff953d"),18,3)
		light_pool(Vector3(x,9,91),Color("ffc96d"),22,4)
	for x in [57,82,108]:
		light_pool(Vector3(x,9,65),Color("ff5427"),17,3.3)
	for x in [-70,76]:
		light_pool(Vector3(x,4,-48),Color("5fc0e1"),14,2.4)
	sound(Vector3(84,6,66),[82,0,164,110,0,98,164,82],0.24)
	sound(Vector3(-37,0,-33),[53,55,49,0,0,0],1.5)

func _process(delta):
	super(delta)
	var t: float = game.mp.match_clock
	train.position = Vector3(fposmod(t*19+50,550)-265,23,92)
	train.visible = train.position.x<177 and train.position.x> -245
	for i in vents.size():
		var pulse := smoothstep(0,2,sin(t*0.74-i*1.45)+1)
		vents[i].light_energy = 1.2+4.8*pulse
		eyes[i+1].material_override.set_shader_parameter("open",pulse)

static func grade() -> Dictionary:
	return {"panorama":"res://vault/kickflip_district_sky.png","sky":Color("24263c"),"horizon":Color("9b6153"),"identity":1.0,"ambient":Color("968c91"),"fog":Color("805246"),"fog_density":0.0042,"exposure":0.94,"ambient_mul":0.49,"sky_mul":0.72,"light_a":Color("ffc698"),"light_energy":0.75}
