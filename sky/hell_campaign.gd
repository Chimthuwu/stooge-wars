extends RefCounted
# The state of Crawling Out of Hell. Progress is state, not proximity or effects: encounters are
# opened by the player's position but completed by the creatures dying (Critters.died), the ascent is
# raised by the guardian's death and by nothing else, and the grapple by reaching platform zero.

const Level = preload("res://sky/hell_level.gd")

enum State { UNDERCRYPT, THRESHOLD, REVEALED, ASCENT }
var state := State.UNDERCRYPT
var revelations := 0

var world
var level
var grapple := false
var stage := "pit"            # pit -> ascent (guardian down) -> zero (grapple)
var guardian_down := false
var encounters: Array = []    # {id, center, radius, defs: [{kind, offset, entry, dead}], boss, elite, done}
var wait := 0.0
var rises := 0                # platforms raised so far
var reached := 0              # the highest landing stood on: 0 the summit of the spiral, 1..20 the stages
var raised_stage := 0         # the highest stage raised
var current_landing := -1
var checkpoint := Vector3.INF
var region_said := ""
var clock := 0.0
var arrived := false
var head_shown := false
var troops := {}              # landing -> {left: [alpha, ...] still alive, deck: Node3D or null, on: seconds you have stood there}

func setup(owner_world, built_level) -> void:
	world = owner_world
	level = built_level
	level.threshold.body_entered.connect(_threshold_entered)
	grapple = false
	stage = "pit"
	guardian_down = false
	for spec in level.encounters:
		var defs: Array = []
		for def in spec.defs:
			defs.append({"kind": def[0], "offset": def[1], "wall": def.size() > 2 and def[2] == "wall", "entry": null, "dead": false})
		encounters.append({"id": spec.id, "center": spec.center, "radius": spec.radius, "defs": defs,
			"boss": spec.boss, "elite": spec.elite, "done": false})
	if world.critters:
		world.critters.authored = true
		world.critters.died.connect(_creature_died)

func _threshold_entered(body: Node3D) -> void:
	if body == world.game.player and state == State.UNDERCRYPT:
		state = State.THRESHOLD
		world.weather.sound_at("collapse", level.threshold.global_position, -10)
		world.weather.drone.volume_db = -45
		var beat: Tween = level.gate.create_tween()
		beat.tween_interval(0.55)
		beat.tween_callback(reveal_hell)

func reveal_hell() -> void:
	if state != State.THRESHOLD:
		return
	state = State.REVEALED
	revelations += 1
	world.horizon.visible = true
	level.seals.queue_free()
	world.weather.set_profile(world.Weather.Profile.HELL_REVEAL)
	var opening: Tween = level.gate.create_tween()
	opening.tween_property(level.gate, "position:y", 9.0, 0.85)
	opening.tween_callback(func(): world.weather.strike("rare", Vector3.RIGHT))
	opening.tween_interval(2.1)
	opening.tween_callback(func():
		if state == State.REVEALED:
			world.weather.set_profile(world.Weather.Profile.OPEN_HELL))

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
	clock += delta
	_flicker()
	_reveal_head()
	if stage in ["ascent","zero"]:
		_climb(world.game.player)
		_troops(delta)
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
			var made: Dictionary = world.critters.request(def.kind, e.center + def.offset, def.get("wall", false))
			if not made.is_empty():
				def.entry = made
				if e.boss:
					world.game._narrate("THE MOTHER OF EYES", 3.0, 3)

# The guardian's death raises the way up.
func _guardian_falls() -> void:
	guardian_down = true
	level.alternatives.open()
	state = State.ASCENT
	world.weather.set_profile(world.Weather.Profile.ASCENT)
	stage = "ascent"
	world.game._narrate("SHE WAS ONLY THE FIRST TO SEE YOU", 3.0, 3)
	raise_ascent()

func raise_ascent() -> void:
	level.ascent_root.visible = true
	# The halls' own stonework has collision of its own, off until the match is on: it is raised with the
	# stones it holds up.
	if level.ascent_shell:
		level.depths._set_collisions_enabled(level.ascent_shell, true)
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
		# Only now may the wave (sky/hell_ascent.gd) start moving it.
		tween.tween_callback(func(): node.set_meta("risen", true))

# A great eye opens over the fire-that-is-water once you are past the bone chamber's side of the level:
# in the guardian's approach or out on the chain island. Not before.
func _reveal_head() -> void:
	if head_shown:
		return
	var at: Vector3 = world.game.player.global_position
	var rel: Vector3 = at - level.start
	if rel.z > 85.0 or rel.x > 85.0:
		head_shown = true
		world.open_the_eye()

# The lights in the opening rooms gutter. Cheap: a handful of nodes, one sum of sines each.
func _flicker() -> void:
	var held: float = world.visions.lamps if world.visions else 1.0
	for i in level.lights.size():
		var lamp: OmniLight3D = level.lights[i]
		var wave := 0.75 + 0.25 * sin(clock * (5.0 + i) + i) * sin(clock * 2.3 + i * 1.7)
		if lamp.get_meta("steady", false):
			wave = 0.88 + 0.12 * wave   # a fire big enough not to gutter
		elif fmod(clock * 0.37 + i * 0.29, 1.0) > 0.94:
			wave *= 0.15   # now and then one almost goes out
		lamp.light_energy = float(lamp.get_meta("energy", 1.5)) * wave * held

# Where the player is standing among the landings, if on one: -1 for none.
func _landing_under(player: CharacterBody3D) -> int:
	if not player.is_on_floor():
		return -1
	var p := player.global_position
	var summit: Dictionary = level.ascent[-1]
	if _over(p, summit.top, summit.size.x * 0.5 + 0.5):
		return 0
	for stage_entry in level.stages:
		var half: Vector2 = stage_entry.size * 0.5 + Vector2(0.5,0.5)
		var delta: Vector3 = (p-stage_entry.top).abs()
		if delta.x < half.x and delta.z < half.y and delta.y < 1.6:
			return stage_entry.index
	return -1

func _over(p: Vector3, top: Vector3, half: float) -> bool:
	return absf(p.x - top.x) < half and absf(p.z - top.z) < half and absf(p.y - top.y) < 1.6

func _top_of(index: int) -> Vector3:
	return level.ascent[-1].top if index == 0 else level.stages[index - 1].top

func _climb(player: CharacterBody3D) -> void:
	var here := _landing_under(player)
	if here >= 0:
		reached = maxi(reached, here)
		current_landing = here
		checkpoint = _top_of(here) + Vector3.UP * 1.4
		world.depths.hell_start = checkpoint
		world.peak = player.global_position.y
		# The next landing rises when you stand on this one.
		if here + 1 > raised_stage and here + 1 <= level.STAGES:
			_raise_stage(here + 1)
		var name: String = level.region_of(here)
		if name != "" and name != region_said:
			region_said = name
			world.game._narrate(name, 3.0, 3)
		if here == level.STAGES and not arrived:
			_arrive()
	if player.is_on_floor():
		for rest in level.rests:
			if _over(player.global_position, rest.top, rest.half):
				if guardian_down and rest.get("raises", 0) > raised_stage:
					# The two detours rejoin the equipment landing. Leave the skipped
					# landings available to catch a fall, without firing their encounters.
					for i in range(raised_stage + 1, rest.raises + 1):
						_raise_stage(i)
				checkpoint = rest.top + Vector3(0, 1.4, 0)
				world.depths.hell_start = checkpoint
# ---------------------------------------------------------------- the monkeys

const GRACE := 1.1            # seconds on a landing before the first one is over the rim

# Only the landing you are on has its troop out. They come over its edges shortly after you land, stay
# as long as you are near (a shove and a fall do not reset them) and are put away once you are gone.
# The dead are struck off `left`, so going back meets only whoever is still alive.
func _troops(delta: float) -> void:
	var player: CharacterBody3D = world.game.player
	var here := _landing_under(player)
	for i in troops.keys():
		var troop: Dictionary = troops[i]
		if troop.deck != null and player.global_position.distance_to(level.stages[i - 1].top) > 120.0 and here != i:
			troop.deck.queue_free()
			troop.deck = null
			troop.on = 0.0
	if here < 1 or here >= level.STAGES or here > raised_stage:
		return
	if not troops.has(here):
		troops[here] = {"left": level.troop_for(here), "deck": null, "on": 0.0}
	var troop: Dictionary = troops[here]
	if troop.deck != null or troop.left.is_empty():
		return
	troop.on += delta
	if troop.on >= GRACE:
		_call_troop(here)

func _call_troop(i: int) -> void:
	var troop: Dictionary = troops[i]
	var entry: Dictionary = level.stages[i - 1]
	var deck := Node3D.new()
	deck.name = "Troop %d" % i
	entry.node.add_child(deck)
	deck.position = entry.top
	troop.deck = deck
	var half: Vector2 = entry.size * 0.5 - Vector2(0.5, 0.5)
	var prey: Vector3 = world.game.player.global_position - entry.top
	# Over all four sides, the far ones first: never out of the ground at your feet.
	var sides := [Vector3(half.x, 0, 0), Vector3(-half.x, 0, 0), Vector3(0, 0, half.y), Vector3(0, 0, -half.y)]
	sides.sort_custom(func(a, b): return a.distance_to(prey) > b.distance_to(prey))
	var most := 1 if i <= 6 else 2
	for k in troop.left.size():
		var big: bool = troop.left[k]
		var ape = world.Creature.new()
		deck.add_child(ape)
		ape.setup(world.game, world, ape.HELL, 0.0, entry.size * 0.5, k, big)
		var side: Vector3 = sides[k % 3]
		var along: Vector3 = Vector3.UP.cross(side).normalized() * level._jitter(i, 40 + k) * half.x * 0.6
		ape.climb_in(side + along, 0.3 * k, most)
		ape.fallen.connect(func(): troop.left.erase(big))
	world.weather.sound_at("imp_screech", entry.top + sides[0], -2.0)

func _raise_stage(index: int) -> void:
	if index <= raised_stage:
		return
	raised_stage = index
	var entry: Dictionary = level.stages[index - 1]
	var node: Node3D = entry.node
	node.visible = true
	node.position.y = -10.0
	level.depths._set_collisions_enabled(node, true)
	world.game.jump_pads.append_array(entry.recovery_pads)
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", 0.0, 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	rises += 1

# Landing on platform 0 itself is what gives the hook back: nothing else calls this.
func _arrive() -> void:
	arrived = true
	world.visions.clear()
	world.districts.build_interchange(true)
	world.game.jump_pads.append_array(world.districts.launches)
	stage = "zero"
	grapple = true
	world.game.grapple_unlocked = true
	world.game._narrate("PLATFORM ZERO", 3.0, 3)
	world.game._feedback("GRAPPLING HOOK", 3.0, 2)
