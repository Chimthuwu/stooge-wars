extends SceneTree
# The hell monkeys of Journey's climb. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/hell_monkey_check.gd
# The landings are raised and the player is put on them directly; from there the hunt runs by itself.
# Proves: how many each landing holds and where the alphas are; none exist until you stand there; they
# climb in and keep to the landing; they chase, spread out and take turns; a wind-up comes before every
# charge and stepping aside beats it; a shove throws a real player off the edge; alphas hit harder; the
# dead stay dead and a landing left behind is put away; the jungle monkey is as it was.
# Headless: says nothing about how they look.
const Creature = preload("res://sky/creature.gd")
var game: Node
var w
var level
var camp
var p: CharacterBody3D
var frame := 0
var passed := 0
var failed := 0
var step := 0
var mark := 0
var deck: Node3D
var top := Vector3.ZERO
var bad_bounds := 0
var most_busy := 0
var winds := {}             # ape -> frames spent winding up before its last rush
var short_winds := 0
var rushes := 0
var max_out := 0.0
var fell := false
var start_gap := 0.0
var bearing := 0.0
var dodge_hit := false
var watched
var hurled := Vector3.ZERO

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT hell_monkey_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _to(next: int) -> void:
	step = next
	mark = frame

func _put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	w.peak = at.y

func _apes() -> Array:
	return [] if not is_instance_valid(deck) else deck.get_children().filter(func(a): return a.hp > 0.0 and not a.is_queued_for_deletion())

func _stand_on(i: int) -> void:
	camp.reached = i
	camp.checkpoint = level.stages[i - 1].top
	top = level.stages[i - 1].top
	_put(top + Vector3(0, 0.1, 0))

# Every frame of the live hunt: bounds, how many attack at once, and that each charge was announced.
func _watch() -> void:
	var busy := 0
	for a in _apes():
		if a.mood == "climb":
			continue
		if absf(a.position.x) > a.half.x + 0.01 or absf(a.position.z) > a.half.y + 0.01 or absf(a.position.y) > 0.6:
			bad_bounds += 1
		if a.mood == "wind":
			winds[a] = winds.get(a, 0) + 1
		if a.mood in ["wind", "rush"]:
			busy += 1
		if a.mood == "rush" and winds.get(a, 0) > 0:
			rushes += 1
			if winds[a] < 30:
				print("INFO short wind ", winds[a], " alpha ", a.alpha, " t ", frame - mark)
				short_winds += 1
			winds[a] = 0
	most_busy = maxi(most_busy, busy)

func _physics_process(_d: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame > 60 * 200:
		_check("finished in time (step %d)" % step, false)
		_finish()
		return true
	var t := frame - mark
	if step > 0:
		game.game_state = "playing"
		game.health = 100
		w.visions.next = 999.0
	match step:
		0:
			game.arena_choice = 11
			game.mp.bot_count = 0
			game._build_arena()
			game.mp.refresh()
			game._start_match()
			game.game_state = "playing"
			w = game.sky_world
			level = w.level
			camp = w.campaign
			p = game.player
			_to(1)
		1:
			if t < 20:
				return false
			var sizes: Array = []
			var alphas: Array = []
			for i in range(1, level.STAGES + 1):
				sizes.append(level.troop_for(i).size())
				alphas.append(level.troop_for(i).count(true))
			print("INFO troops ", sizes, " alphas ", alphas)
			_check("two early, three in the middle, four at the top", sizes[0] == 2 and sizes[9] == 3 and sizes[18] == 4)
			_check("never fewer than on the landing below, and none on platform zero", range(1, 19).all(func(i): return sizes[i] >= sizes[i - 1]) and sizes[19] == 0)
			_check("no alpha on the first three, always one from the fourteenth", alphas.slice(0, 3).all(func(n): return n == 0) and alphas.slice(13, 19).all(func(n): return n > 0))
			_check("nothing is spawned before you get there", get_nodes_in_group("sky_creatures").is_empty())
			# The fights on the landings are not this test's business.
			for e in camp.encounters:
				e.done = true
			camp.state = camp.State.THRESHOLD
			camp.reveal_hell()
			camp.stage = "ascent"
			camp.guardian_down = true
			camp.state = camp.State.ASCENT
			for i in range(camp.raised_stage + 1, level.STAGES + 1):
				camp._raise_stage(i)
			_to(2)
		2:
			if t < 200:         # the landings take a moment to rise
				_put(w.level.stages[0].top + Vector3(0, 60, 0))
				return false
			_stand_on(1)
			_to(3)
		3:
			if t == 30:
				_check("a breath on the landing before the first of them", camp.troops.get(1, {"deck": null}).deck == null)
			if t == 120:
				deck = camp.troops[1].deck
				_check("then landing 1 has its two, and no other landing has any", deck != null and _apes().size() == 2 and get_nodes_in_group("sky_creatures").size() == 2)
				_check("they are hell monkeys, ordinary ones", _apes().all(func(a): return a.hell and not a.alpha and a.hp == 5.0))
				_check("shots can find them but nobody stands on them", _apes().all(func(a): return a.collision_layer == 8))
			if t == 200:
				for a in _apes():
					a.position = Vector3(-a.half.x + 1.0, 0, 3.0 if a.position.z > 0.0 else -3.0)
					a._set_mood("stalk", 99.0)
				_put(top + Vector3(level.stages[0].size.x * 0.5 - 4.0, 0.1, 0))
				start_gap = _apes()[0].global_position.distance_to(p.global_position)
			if t == 440:
				var gaps: Array = _apes().map(func(a): return a.global_position.distance_to(p.global_position))
				_check("they run the player down across the landing (%.0f m to %.1f m)" % [start_gap, gaps.max()], gaps.max() < 8.5 and start_gap > 15.0)
				var b: Array = _apes().map(func(a): return atan2(a.global_position.z - p.global_position.z, a.global_position.x - p.global_position.x))
				_check("and come from different sides (%.0f degrees apart)" % rad_to_deg(absf(angle_difference(b[0], b[1]))), absf(angle_difference(b[0], b[1])) > 0.4)
				_check("both on the inside of him: the edge is at his back", _apes().all(func(a): return a.position.x < deck.to_local(p.global_position).x))
				for a in _apes():
					a.mood_left = 0.3 if a == _apes()[0] else 99.0
				watched = _apes()[0]
				_to(4)
		4:
			# Nobody at the controls: stand there and be hit.
			_watch()
			var local := deck.to_local(p.global_position)
			max_out = maxf(max_out, p.velocity.x)
			if hurled == Vector3.ZERO and p.velocity.length() > 12.0:
				hurled = p.velocity
			if local.y < -2.0 or t > 600:
				_check("a shove is announced, strong and outward (%.1f m/s out, %.1f up)" % [hurled.x, hurled.y], hurled.x > 12.0 and hurled.y > 4.0)
				_check("and throws a player near the edge off the landing", local.y < -2.0 and local.x > level.stages[0].size.x * 0.5)
				_to(5)
		5:
			# Caught by the landing again, and the same monkeys, not new ones.
			if t < 60 * 8 and p.global_position.y < top.y - 1.0:
				return false
			if t < 60:
				return false
			_check("the fall returns the player to landing 1 (%.1f m)" % p.global_position.distance_to(top), p.global_position.distance_to(top) < 14.0)
			_check("the same two are there", camp.troops[1].deck == deck and _apes().size() == 2)
			# A charge, dodged.
			watched = _apes()[0]
			for a in _apes():
				a._set_mood("stalk", 99.0)
			_put(top + Vector3(0, 0.1, 0))
			watched.position = Vector3(0, 0, -6)
			_apes()[1].position = Vector3(-12, 0, 12)
			_to(6)
		6:
			if t == 10:
				watched.mood_left = 0.0
			if watched.mood == "wind" and watched.mood_left < 0.12 and bearing == 0.0:
				bearing = watched.aim.angle_to(Vector3.BACK)
				var side: Vector3 = watched.aim.cross(Vector3.UP)
				_put(p.global_position + side * 3.0)     # one sidestep, after it has chosen its line
			if bearing != 0.0 and p.velocity.length() > 12.0:
				dodge_hit = true
			if watched.mood == "spent":
				_check("a step aside once it has chosen its line beats the charge", bearing != 0.0 and not dodge_hit)
				_to(7)
			elif t > 400:
				_check("the watched monkey charged (mood %s)" % watched.mood, false)
				_to(7)
		7:
			watched.hp = 1.0
			watched.die()
			_to(8)
		8:
			if t == 5:
				_check("one killed is struck off", camp.troops[1].left.size() == 1 and _apes().size() == 1)
				_stand_on(10)
			if t == 30:
				_check("leaving puts the landing's monkeys away", camp.troops[1].deck == null and not is_instance_valid(deck))
			if t == 200:
				deck = camp.troops[10].deck
				_check("landing 10 has three, one an alpha", _apes().size() == 3 and _apes().filter(func(a): return a.alpha).size() == 1)
				_stand_on(1)
			if t == 400:
				deck = camp.troops[1].deck
				_check("going back, the dead one is still dead (%d left)" % _apes().size(), _apes().size() == 1)
				_stand_on(19)
				_to(9)
		9:
			if t == 200:
				deck = camp.troops[19].deck
				var big: Array = _apes().filter(func(a): return a.alpha)
				_check("landing 19 has four, two of them alphas", _apes().size() == 4 and big.size() == 2)
				_check("an alpha is bigger and takes more killing", big[0].bulk > 2.4 and big[0].hp > 15.0)
				winds.clear()
				for a in _apes():
					if a.mood == "wind":
						winds[a] = 1000     # already under way when the counting started
				bad_bounds = 0
				rushes = 0
				short_winds = 0
				most_busy = 0
			if t > 200:
				# Twenty seconds of it, the player put back in the middle whenever he is thrown off.
				_watch()
				if absf(deck.to_local(p.global_position).x) > 16.0 or absf(deck.to_local(p.global_position).z) > 16.0 or p.global_position.y < top.y - 1.0:
					fell = true
					_put(top + Vector3(0, 0.1, 0))
			if t == 200 + 60 * 20:
				_check("the troop keeps charging (%d in 20 s)" % rushes, rushes >= 6)
				_check("every charge was wound up for half a second or more", short_winds == 0)
				_check("no more than two come at once (%d)" % most_busy, most_busy == 2)
				_check("not one left the landing or sank into it", bad_bounds == 0)
				_check("and they did throw the player about", fell)
				# The blow itself, both kinds, from the same place.
				var small = _apes().filter(func(a): return not a.alpha)[0]
				var large = _apes().filter(func(a): return a.alpha)[0]
				var speeds: Array = []
				var hurts: Array = []
				for a in [small, large]:
					_put(top + Vector3(12, 0.1, 0))
					a.aim = Vector3.RIGHT
					game.health = 100
					game.set("invulnerable", 0.0)
					a._hurl(Vector3(12, 0, 0))
					speeds.append(p.velocity.x)
					hurts.append(100 - game.health)
				_check("an alpha throws harder (%.0f, %.0f m/s)" % speeds, speeds[1] > speeds[0] + 3.0 and speeds[0] > 15.0)
				_check("and hurts more (%d, %d)" % hurts, hurts[1] > hurts[0] and hurts[0] > 0)
				# With the gun, on one standing still.
				watched = small
				for a in _apes():
					a._set_mood("spent", 99.0)
					a.position = Vector3(-14, 0, 14)
				_put(top + Vector3(0, 0.1, 0))
				watched.position = Vector3(0, 0, -7)
				_to(10)
		10:
			if t > 10:
				game.selected_weapon = 0     # not whatever the landing's crate held
				p.rotation.y = 0.0
				var d: Vector3 = watched.global_position + Vector3.UP * 1.2 - game.camera.global_position if is_instance_valid(watched) else Vector3.FORWARD
				game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
				game.fire_wait = 0.0
				game._fire_selected()
				if not is_instance_valid(watched) or watched.hp <= 0.0 or t > 120:
					if is_instance_valid(watched) and watched.hp > 0.0:
						var ray := PhysicsRayQueryParameters3D.create(game.camera.global_position, game.camera.global_position - game.camera.global_basis.z * 20.0)
						ray.exclude = [p.get_rid()]
						var met: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
						print("  missed: hp %s, mood %s, at %s from the middle, player at %s, ray met %s" % [watched.hp, watched.mood, watched.position, p.global_position - top, met.get("collider")])
					_check("the rifle kills one (%d shots)" % (t - 10), not is_instance_valid(watched) or watched.hp <= 0.0)
					_jungle()
					_finish()
					return true
	return false

# The jungle's own, built the way sky/wonder.gd builds it.
func _jungle() -> void:
	var node := Node3D.new()
	w.add_child(node)
	var ape = Creature.new()
	node.add_child(ape)
	ape.setup(game, w, load("res://sky/biomes.gd").JUNGLE, 0.0, Vector2(10, 10), 0)
	_check("a jungle monkey is no hell monkey", not ape.hell and ape.parts.is_empty())
	_check("same body, layer and skin as before", ape.collision_layer == 1 and ape.rig.get_child_count() == 1 and ape.rig.get_child(0).material_override == Creature._fur_material() and ape.rig.get_child(0).mesh == Creature._model(Creature.LOOKS[clampi(ape.biome, 0, Creature.LOOKS.size() - 1)], ape.alpha))
	_put(node.global_position + Vector3(0.5, 0, 0))
	ape._shove(Vector3(1, 0, 0))
	print("INFO jungle shove ", p.velocity)
	_check("same shove: level push plus 8 up", absf(p.velocity.y - 8.0) < 0.01 and Vector2(p.velocity.x, p.velocity.z).length() < 18.0)
