extends SceneTree
# Journey's insects as bodies, not pictures. Strict: exits 1 on a failed check, a timeout or when nothing
# ran.   godot --headless --path . --script res://tools/bug_check.gd
# Proves: a skitter asked for on a wall is set against the brick and holds it; it crawls along the wall
# after you instead of falling, and comes down the wall when you are below it; a centipede takes the wall
# between you and it instead of standing at the foot of it; a mantis never leaves its feet; and a wall
# asked for where there is none puts the thing on the floor, not in the air.
# Headless: says nothing about how any of it looks or how it feels to be come down at.

var game: Node
var w
var level
var camp
var p: CharacterBody3D
var frame := 0
var step := 0
var mark := 0
var passed := 0
var failed := 0
var holder: Dictionary
var from := Vector3.ZERO
var want := Vector3.ZERO
var held := 0
var down_held := 0
var descended := false
var took_wall := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT bug_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _to(next: int) -> void:
	step = next
	mark = frame

# You are only ever a chest position to them: the walls do the rest.
func _put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO

func _drop(entry: Dictionary) -> void:
	if is_instance_valid(entry.node):
		entry.node.queue_free()
	w.critters.alive.erase(entry)

func _physics_process(_d: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame > 60 * 100:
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
			game.arena_choice = game.JOURNEY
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
			# The rooms' own fights are not this test's business.
			for e in camp.encounters:
				e.done = true
			# A skitter put on the wall of the Meat Tunnel, with you down the passage from it.
			want = level.at(6.4, 3.4, -95)
			holder = w.critters.spawn("skitter", want, true)
			_put(level.at(0, 0.1, -105))
			_to(2)
		2:
			if t < 2:
				return false
			var at: Vector3 = holder.node.position
			_check("a skitter asked for on a wall is set on the brick, holding it", holder.grip != Vector3.ZERO and absf(at.x - want.x) < 1.0 and at.y > want.y - 0.8)
			from = at
			held = 0
			_to(3)
		3:
			if holder.grip != Vector3.ZERO:
				held += 1
			if t < 60:
				return false
			var at: Vector3 = holder.node.position
			_check("it holds the wall rather than falling off it (%d of 60 frames)" % held, held > 55)
			_check("it crawls along the wall after you (%.1f m)" % (from.z - at.z), at.z < from.z - 1.5)
			_check("and is still up the wall while it does (%.1f m down, never on the floor)" % (want.y - at.y), at.y > want.y - 2.0)
			_drop(holder)
			# The same, from above you: it should come down the wall at you.
			want = level.at(6.4, 6.6, -95)
			holder = w.critters.spawn("skitter", want, true)
			_put(level.at(0, 0.1, -97))
			_to(4)
		4:
			if holder.grip != Vector3.ZERO:
				down_held += 1
			if (holder.node.position as Vector3).y < want.y - 4.5:
				descended = true
			if t < 200:
				return false
			_check("it comes down the wall when you are below it (on the wall %d frames)" % down_held, descended and down_held > 20)
			_drop(holder)
			# A centipede on the same wall: it holds it too, and comes along it.
			want = level.at(6.4, 3.4, -95)
			holder = w.critters.spawn("centipede", want, true)
			_put(level.at(0, 0.1, -105))
			from = holder.node.position
			_to(5)
		5:
			if holder.grip != Vector3.ZERO:
				took_wall = true
			if t < 90:
				return false
			var at: Vector3 = holder.node.position
			_check("a centipede holds the wall it is put on (on it %d of 90 frames)" % (90 if took_wall else 0), took_wall)
			_check("and crawls along it after you (%.1f m, still on the wall)" % (from.z - at.z), at.z < from.z - 1.2 and at.y > want.y - 2.0)
			_drop(holder)
			# The mantis does not climb: it waits, and it is a wall to you, not on one.
			holder = w.critters.spawn("mantis", level.at(6.4, 3.4, -95), true)
			_put(level.at(0, 0.1, -105))
			took_wall = false
			_to(6)
		6:
			if holder.grip != Vector3.ZERO:
				took_wall = true
			if t < 90:
				return false
			_check("the mantis never takes a wall", not took_wall)
			_drop(holder)
			# A wall asked for where there is none: the middle of the passage. It lands, it does not hang.
			want = level.at(0, 3.4, -100)
			holder = w.critters.spawn("skitter", want, true)
			_to(7)
		7:
			if t == 2:
				_check("no wall within reach means no grip", holder.grip == Vector3.ZERO)
			if t < 60:
				return false
			_check("and it falls to the floor as it would have anyway (%.2f m down)" % (want.y - (holder.node.position as Vector3).y), (holder.node.position as Vector3).y < want.y - 2.0)
			_drop(holder)
			# The drowned gate on the Drowned Chamber island: real stone for the skitter the encounter puts
			# on it.
			want = level.at(-150, -5, 0) + Vector3(-9.2, 3.0, -4.0)
			holder = w.critters.spawn("skitter", want, true)
			_put(level.at(-150, -5, 0) + Vector3(0, 0.1, 0))
			_to(8)
		8:
			if t == 2:
				_check("the drowned gate holds a skitter put against it", holder.grip != Vector3.ZERO and (holder.node.position as Vector3).x < want.x)
			if t < 20:
				return false
			print("INFO drowned gate: %.1f m down the stone after a third of a second (%s)" % [want.y - (holder.node.position as Vector3).y, "still holding" if holder.grip != Vector3.ZERO else "let go at the edge"])
			_drop(holder)
			_finish()
			return true
	return false
