extends SceneTree

# Blood and wrecks on a real vehicle map with the real game: a bot is shot, a bot is run over, a car
# is blown up beside a bot, and the stains are cleared by a new map. Says nothing about how it looks.
const MapCatalog := preload("res://map_catalog.gd")
const Crowd := preload("res://civilians.gd")
const Fighter := preload("res://fighter.gd")

var game
var frame := 0
var phase := 0
var wait := 0
var passed := 0
var failed := 0
var car
var bot
var laid := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _check(label: String, ok: bool) -> void:
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", label])
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	print("RESULT gore_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _process(_delta: float) -> bool:
	frame += 1
	if frame > 3600:
		_check("finished in time (phase %d)" % phase, false)
		_finish()
		return true
	if phase == 0 and (game.warming or game.game_state != "title"):
		return false
	if wait > 0:
		wait -= 1
		return false
	if phase == 6:
		_finish()
		return true
	var riding = game.riding
	var mp = game.mp
	match phase:
		0:
			game.arena_choice = MapCatalog.QUARRY
			mp.vehicles_on = true
			mp.configure(false, 1, 0, false)
			game._build_arena()
			game._start_match()
			wait = 30
			phase = 1
		1:
			_check("the quarry has a bot and vehicles", not mp.bots.is_empty() and riding.active())
			if mp.bots.is_empty() or not riding.active():
				_finish()
				return true
			bot = mp.bots.values()[0]
			car = riding.manager.all()[0]
			laid = riding.gore.stain_count
			bot.damage(30, bot.bot.global_position + Vector3.RIGHT, false, false, mp.me())
			wait = 40
			phase = 2
		2:
			_check("a wound bleeds onto the map (%d stains)" % (riding.gore.stain_count - laid), riding.gore.stain_count > laid)
			var stains: MultiMesh = riding.gore._stains.multimesh
			_check("the stain draw stops at the last painted slot", stains.visible_instance_count == riding.gore.stain_count)
			# Into the driver's seat, then straight at the bot.
			riding.manager.occupy(car.vid, 0, mp.me())
			riding._occupancy_changed(false)
			laid = riding.gore.stain_count
			var at: Vector3 = car.global_position
			var ahead: Vector3 = -car.global_transform.basis.z
			bot.bot.global_position = at + ahead * 6.0 - Vector3.UP * 0.6
			set_meta("deaths", int(mp.deaths.get(bot.id, 0)))
			car.velocity = ahead * 30.0
			wait = 30
			phase = 3
		3:
			_check("running someone over kills them", int(mp.deaths.get(bot.id, 0)) > int(get_meta("deaths")))
			_check("and paints the ground (%d stains)" % (riding.gore.stain_count - laid), riding.gore.stain_count - laid > 30)
			riding.leave_now()
			car.velocity = Vector3.ZERO
			bot.bot.global_position = car.global_position + Vector3(3.5, -0.5, 0)
			set_meta("deaths", int(mp.deaths.get(bot.id, 0)))
			car.damage(99999.0, mp.me(), car.global_position)
			wait = 4
			phase = 4
		4:
			_check("enough damage blows a vehicle up", not car.alive and get_nodes_in_group("vehicle_blasts").size() >= 1)
			_check("the blast kills whoever stands beside it", int(mp.deaths.get(bot.id, 0)) > int(get_meta("deaths")))
			# Head shots: a fighter leaves a headless body, someone who lives there dies of one.
			var seen: int = riding.gore.corpses.size()
			bot.damage(999, bot.bot.global_position + Vector3.RIGHT, false, false, mp.me(), true)
			_check("a killing head shot leaves a headless body", riding.gore.corpses.size() == seen + 1)
			var head: Node3D = riding.gore.corpses.back().body.find_children("*", "Node3D", true, false).filter(func(n): return n.scale.x < 0.01).front()
			_check("with its head gone", head != null)
			var crowd = Crowd.new()
			game.arena_root.add_child(crowd)
			var person = crowd.add("idle", Fighter.default_look(), game.player.global_position + Vector3(3, 0, 0), 0.0)
			var face: Vector3 = person.global_position + Vector3.UP * 1.6
			_check("a shot to a resident's head is a head shot", game._is_headshot(person, face) and not game._is_headshot(person, face - Vector3.UP))
			mp.hurt(mp.me(), person, 1, face, true, false, true)
			_check("it takes their head and kills them", not person.alive and person.headless and person.parts.head.scale.x < 0.01)
			crowd.reset()
			_check("a new match gives it back", person.alive and person.parts.head.scale.x > 0.9)
			crowd.queue_free()
			game.arena_choice = MapCatalog.BRIDGEWORKS
			game._build_arena()
			_check("headless bodies go with the map", riding.gore.corpses.is_empty())
			_check("a new map starts clean", riding.gore.stain_count == 0)
			var gore = riding.gore
			for pool in [gore._stains, gore._drops, gore._puffs, gore._chunks]:
				_check("%s has no submitted instances after reset" % pool.name, pool.multimesh.visible_instance_count == 0)
			gore.stain(Vector3.ZERO, Vector3.UP, 1.0)
			gore.puff(Vector3.ZERO, 1.0)
			_check("fresh effects reuse slot zero", gore._stains.multimesh.visible_instance_count == 1 and gore._puffs.multimesh.visible_instance_count == 1)
			gore._fade(0.3)
			_check("expired mist leaves the draw", gore._puffs.multimesh.visible_instance_count == 0)
			# Let the deferred arena change finish before destroying the tree.
			phase = 5
			wait = 5
		5:
			game.queue_free()
			phase = 6
			wait = 2
	return false
