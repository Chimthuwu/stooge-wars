extends "res://vault/live.gd"
func setup():
	eye(Vector3(82,10,43),5,Color("eaff3d"))
	sound(Vector3(84,6,66),[82,0,164,110,0,98,164,82],0.24)

static func grade() -> Dictionary:
	return {"sky":Color("265579"),"horizon":Color("ffb880"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("827f84"),"fog_density":0.0018,"exposure":0.88,"ambient_mul":0.55,"sky_mul":0.95,"light_a":Color("ffe3c8"),"light_energy":1.8}
