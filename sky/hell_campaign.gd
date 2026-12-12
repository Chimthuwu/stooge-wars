extends RefCounted
# The state of Crawling Out of Hell. Progress is state, not proximity or effects: encounters are
# opened by the player's position but completed by the creatures dying (Critters.died), the ascent is
# raised by the guardian's death and by nothing else, and the grapple by reaching platform zero.

const Level = preload("res://sky/hell_level.gd")

var world
var level
var grapple := false
var stage := "pit"            # pit -> ascent (guardian down) -> zero (grapple)
var guardian_down := false
var encounters: Array = []    # {id, center, radius, defs: [{kind, offset, entry, dead}], boss, elite, done}
var wait := 0.0
var rises := 0                # platforms raised so far

func setup(owner_world, built_level) -> void:
	world = owner_world
	level = built_level
	grapple = false
	stage = "pit"
	guardian_down = false
	for spec in level.encounters:
		var defs: Array = []
		for def in spec.defs:
			defs.append({"kind": def[0], "offset": def[1], "entry": null, "dead": false})
		encounters.append({"id": spec.id, "center": spec.center, "radius": spec.radius, "defs": defs,
			"boss": spec.boss, "elite": spec.elite, "done": false})
	if world.critters:
		world.critters.authored = true
		world.critters.died.connect(_creature_died)

func encounter(id: String) -> Dictionary:
	for e in encounters:
		if e.id == id:
			return e
	return {}

func _creature_died(entry: Dictionary) -> void:
	for e in encounters:
		for def in e.defs:
			if def.entry == entry:
				def.dead = true
		if not e.done and e.defs.all(func(d): return d.dead):
			e.done = true
			if e.boss:
				_guardian_falls()

func tick(delta: float) -> void:
	if not world.critters or not is_instance_valid(world.game.player) or world.game.game_state != "playing":
		return
	wait -= delta
	if wait > 0.0:
		return
	wait = 0.4
	var at: Vector3 = world.game.player.global_position
	for e in encounters:
		if e.done or at.distance_to(e.center) > e.radius:
			continue
		for def in e.defs:
			if def.dead:
				continue
			if def.entry != null and world.critters.alive.has(def.entry):
				continue
			var made: Dictionary = world.critters.request(def.kind, e.center + def.offset)
			if not made.is_empty():
				def.entry = made
				if e.boss:
					world.game._narrate("THE ARCHFIEND", 3.0, 3)

# The guardian's death raises the way up.
func _guardian_falls() -> void:
	guardian_down = true
	stage = "ascent"
	world.game._narrate("THE WALLS ARE MOVING", 3.0, 3)
	raise_ascent()

func raise_ascent() -> void:
	level.ascent_root.visible = true
	var tree: SceneTree = world.get_tree()
	for i in level.ascent.size():
		var node: Node3D = level.ascent[i].node
		var tween := node.create_tween()
		tween.tween_interval(0.4 + i * 0.12)
		tween.tween_callback(func():
			node.visible = true
			node.position.y = -6.0
			level.depths._set_collisions_enabled(node, true)
			rises += 1)
		tween.tween_property(node, "position:y", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func unlock_grapple() -> void:
	if grapple:
		return
	grapple = true
	stage = "zero"
	if world and is_instance_valid(world.game):
		world.game.grapple_unlocked = true
		world.game._feedback("GRAPPLING HOOK", 2.5, 2)
