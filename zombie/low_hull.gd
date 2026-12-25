extends StaticBody3D
# A crawling zombie lies longer than the upright capsule it moves by. This is the shape that can be hit
# while it is down: it lies along the body and hands everything to the zombie. The capsule itself is
# taken off the weapons' layer, so nothing is struck twice.
var owner_actor
var alive: bool:
	get: return owner_actor != null and is_instance_valid(owner_actor) and owner_actor.alive
var credit: int:
	get: return owner_actor.credit
	set(v): owner_actor.credit = v
func civilian_hurt(amount, from, head := false) -> void:
	if alive: owner_actor.civilian_hurt(amount, from, head)
