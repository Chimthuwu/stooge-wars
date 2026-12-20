extends "res://vault/live.gd"
const B = preload("res://arena_builder.gd")
var screens := []
var silhouettes := []
var phase := -1
func setup():
	eye(Vector3(-83,25,-38),7,Color("ff6432"))
	sound(Vector3(67,4,40),[65,0,62,0,0,0],1.2)
	for p in [Vector3(-27,4,-15),Vector3(-62,3,64),Vector3(76,3,56)]:
		B.add_detail(self,"TV",p,Vector3(9,5,1),B.create_material(Color.BLACK,0,1))
		var screen := Label3D.new()
		screen.position = p+Vector3.BACK*0.6
		screen.pixel_size = 0.025
		screen.font_size = 38
		screen.modulate = Color("c2ffce")
		add_child(screen)
		screens.append(screen)
	for i in 6:
		silhouettes.append(B.add_detail(self,"Shadow",Vector3(44+i*9,8,53.3),Vector3(1.4,4,0.15),B.create_material(Color("172335"),0,1)))
		silhouettes.append(B.add_detail(self,"Reflection",Vector3(44+i*9,-0.92,95),Vector3(2,0.1,12),B.create_material(Color("628585"),0,1)))
func _physics_process(_delta):
	if game.game_state!="playing": return
	var t: float = game.mp.match_clock
	var next := int(t/30.0)%2
	if phase != next:
		phase = next
		for item in silhouettes: item.visible = phase==1
		game.world_environment.environment.fog_light_color = Color("4d626a") if phase==0 else Color("775444")
	for i in screens.size():
		var prev := maxi(0,int((t-i*3-2)/30))%2
		screens[i].text = "LIVE  /  32 C\nCLEAR SKIES" if prev==0 else "BELOW ZERO\nHEAVY SNOW"

func light_probe() -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(-9,1.65,0))

static func grade() -> Dictionary:
	return {"sky":Color("0e202f"),"horizon":Color("6d787b"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("4d626a"),"fog_density":0.013,"sky_mul":0.52,"exposure":0.87,"ambient_mul":0.38,"light_a":Color("b2bdcc"),"light_energy":0.42}
