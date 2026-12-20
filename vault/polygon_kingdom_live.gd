extends "res://vault/live.gd"
var rung := {}
var reward: MeshInstance3D
func setup():
	eye(Vector3(0,25,-1.8),5,Color("4499ff"))
	sound(Vector3(0,5,-24),[196,294,0,392,0,0],0.44)
	reward = Eyes.mounted(5,Color.GOLD)
	reward.position = Vector3(0,22,-38)
	reward.visible = false
	add_child(reward)

func reset_life():
	rung.clear()
	reward.visible = false

func _physics_process(_delta):
	if game.game_state != "playing": return
	for x in [-24,0,24]:
		var at := Vector3(x,18,18)
		if not rung.has(x) and game.player.position.distance_to(at)<5:
			rung[x] = true
			sound(at,[{ -24:330,0:415,24:494 }[x]],1.5,false,"SFX")
			game._feedback("BELLS   %d / 3" % rung.size(),1.3,1)
			if rung.size()==3:
				sound(at,[330,415,494,660,587,830],0.23,false,"SFX")
				reward.visible = true
				game._feedback("THREE BELLS  /  OVERLOOK BEHIND THE TOWER",4,2)

static func grade() -> Dictionary:
	return {"sky":Color("275bd9"),"horizon":Color("cffcff"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("cde3f5"),"fog_density":0.002,"exposure":0.88,"ambient_mul":0.55,"sky_mul":0.95,"light_a":Color("fff4b4"),"light_energy":1.8}
