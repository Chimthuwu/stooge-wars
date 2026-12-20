extends "res://vault/live.gd"
func setup():
	eye(Vector3(0,9,75),6,Color("ff5070"))
	sound(Vector3(-148,4,70),[110,165,220,330,277,165,220,247,98,147,196,294,247,196,147,123],0.28,true,"Music")
	sound(Vector3(-27,2,196),[98,98,0,0,0,0,0,0],0.72)
func _physics_process(_delta):
	if game.game_state=="playing" and game.player.position.y < -2.0:
		if game.riding.riding():
			game.riding.ride.revive(Transform3D(Basis.IDENTITY,Vector3(0,1,130)))
		else:
			game.player.position = Vector3(0,1,130)
			game.player.velocity = Vector3.ZERO

static func grade() -> Dictionary:
	return {"sky":Color("4a2974"),"horizon":Color("ff9474"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("965767"),"fog_density":0.0015,"exposure":0.88,"ambient_mul":0.55,"sky_mul":0.95,"light_a":Color("ffb08f"),"light_energy":1.8}
