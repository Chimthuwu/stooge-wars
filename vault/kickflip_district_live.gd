extends "res://vault/live.gd"

const Rail := preload("res://rail/lines.gd")

var vents := []

func setup():
	Rail.install(self, game, "kickflip")      # the Canal Line: a real train from tower to tower, rideable (rail/)
	eye(Vector3(67,6.2,43.3),3.4,Color("eaff3d"))
	for x in [-100,-90,-80]:
		eye(Vector3(x,4.2,-19.65),5,Color("b8ef48"))
		vents.append(light_pool(Vector3(x,1,-16),Color("93f83d"),14,1.6))
		vents.back().set_meta("animated",true)
	for x in [70,87,103]:
		light_pool(Vector3(x,-1.6,0),Color("ffc98a"),14,1.8)
	sound(Vector3(107,4,44),[82,0,164,110,0,98,164,82],0.24)
	sound(Vector3(-90,0,-20),[53,55,49,0,0,0],1.5)

func _process(delta):
	super(delta)
	var t: float = game.mp.match_clock
	# On the viaduct kickflip_district builds: out of one tower's side and into the other's.
	for i in vents.size():
		var pulse := smoothstep(0,2,sin(t*0.74-i*1.45)+1)
		vents[i].light_energy = 1.2+4.8*pulse
		eyes[i+1].material_override.set_shader_parameter("open",pulse)

static func grade() -> Dictionary:
	# Late golden afternoon: warm low sun, a violet zenith, long haze over the roofs.
	return {"panorama":"res://art/kickflip/sky.jpg","sky":Color("4a6cb4"),"horizon":Color("f6b98c"),"identity":1.0,"ambient":Color("aa9aa8"),"fog":Color("d79a86"),"fog_density":0.0006,"exposure":0.95,"ambient_mul":0.64,"sky_mul":1.0,"light_a":Color("ffc98e"),"light_energy":1.5}
