extends RefCounted
# The state of Crawling Out of Hell. Progress is state, not proximity or effects: the grapple is
# unlocked by reaching platform zero and by nothing else.

var world
var grapple := false
var stage := "pit"   # pit -> guardian -> ascent -> zero

func setup(owner_world) -> void:
	world = owner_world
	grapple = false
	stage = "pit"

func unlock_grapple() -> void:
	if grapple:
		return
	grapple = true
	stage = "zero"
	if world and is_instance_valid(world.game):
		world.game.grapple_unlocked = true
		world.game._feedback("GRAPPLING HOOK", 2.5, 2)
