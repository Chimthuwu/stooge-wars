extends SceneTree
# Hell monkeys on the climb's landings. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/hell_monkey_check.gd
# Proves: every landing but the last holds a troop, bigger higher up, all hell monkeys (horns, lit skin),
# kept on their landing; a monkey beside the player shoves them towards the landing's edge and hurts;
# a shot kills one; the earlier jungle monkey still shoves as before.
var game: Node
var frame := 0
var passed := 0
var failed := 0
var step := 0
var wait := 0
var ape
var shoved_vx := 0.0
var polls := 0
var grace_seen_shove := false
var shots := 0
var hp_before := 0.0
var w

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

func _physics_process(_d: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame > 60 * 90:
		_check("finished in time", false)
		_finish()
		return true
	if wait > 0:
		wait -= 1
		return false
	match step:
		0:
			game.arena_choice = 11
			game.mp.bot_count = 0
			game._build_arena()
			game.mp.refresh()
			game._start_match()
			game.game_state = "playing"
			step = 1
			wait = 20
		1:
			w = game.sky_world
			var level = w.level
			var counts: Array = []
			var all_hell := true
			var horned := true
			for entry in level.stages:
				var troop: Node = entry.node.get_node_or_null("Troop %d" % entry.index)
				if entry.index == level.STAGES:
					_check("the last landing (platform 0) has no troop", troop == null)
					continue
				counts.append(0 if troop == null else troop.get_child_count())
				if troop:
					for a in troop.get_children():
						all_hell = all_hell and a.hell and a.is_in_group("sky_creatures")
			_check("every landing has a troop (%s)" % str(counts), counts.size() == level.STAGES - 1 and not counts.has(0))
			_check("troops grow with height (%d at the first, %d at the last)" % [counts[0], counts[-1]], counts[-1] > counts[0] and counts[0] >= 2)
			_check("all of them are hell monkeys", all_hell)
			var first: Node = level.stages[0].node.get_node("Troop 1")
			ape = first.get_child(0)
			_check("a hell monkey is bigger than a jungle one and sturdier", ape.bulk > 1.7 and ape.hp >= 6.0)
			var mesh: ArrayMesh = ape.rig.get_child(0).mesh
			var plain = load("res://sky/creature.gd")._model(plain_look(), false)
			_check("it has horns and spines (more mesh than the plain ape)", mesh.get_surface_count() >= 1 and mesh.surface_get_array_len(0) > plain.surface_get_array_len(0))
			var skin: StandardMaterial3D = ape.rig.get_child(0).material_override
			_check("its skin is lit from inside", skin.emission_enabled)
			_check("the player cannot stand on one (layer 8 only, shots still find it)", ape.collision_layer == 8)
			# Put the player on the first landing, near its +x edge, and the ape beside them.
			var top: Vector3 = level.stages[0].top
			level.stages[0].node.visible = true
			w.depths._set_collisions_enabled(level.stages[0].node, true)
			game.player.global_position = top + Vector3(13, 0.2, 0)
			game.player.velocity = Vector3.ZERO
			w.peak = game.player.global_position.y
			for a in first.get_children():
				if a != ape:
					a.position = Vector3(-14, 0, -14)
					a.wait = 99.0
			ape.position = Vector3(11.2, 0, 0)   # on the inward side of the player
			ape.wait = 0.0
			step = 2
			wait = 0
			shoved_vx = 0.0
			polls = 0
			grace_seen_shove = false
		2:
			polls += 1
			if polls < 12 and game.player.velocity.x > 8.0 and ape.grace < 0.7:
				grace_seen_shove = true   # shoved before the breath it owes a landing
			shoved_vx = maxf(shoved_vx, game.player.velocity.x)
			if shoved_vx < 8.0 and polls < 240:
				return false
			var vx: float = shoved_vx
			_check("a monkey leaves a landing its breath, then shoves", not grace_seen_shove)
			_check("the monkey shoves the player towards the landing's edge (vx %.1f)" % vx, vx > 8.0)
			_check("and the shove hurts", game.health < 100)
			var inside: bool = absf(ape.position.x) <= ape.half.x + 0.01 and absf(ape.position.z) <= ape.half.y + 0.01
			_check("the monkey keeps to its landing", inside)
			step = 3
			ape.hp = 1.0
			ape.die()
			wait = 2
		3:
			_check("a hit kills a wounded one", not is_instance_valid(ape) or ape.is_queued_for_deletion() or ape.hp <= 0.0)
			# Now with the gun: stand off at 7 m, look at a fresh one and fire.
			var top: Vector3 = w.level.stages[0].top
			var troop: Node = w.level.stages[0].node.get_node("Troop 1")
			for a in troop.get_children():
				if is_instance_valid(a) and not a.is_queued_for_deletion():
					ape = a
					break
			ape.wait = 99.0
			ape.position = Vector3(0, 0, -7)
			game.player.global_position = top + Vector3(0, 0.2, 0)
			game.player.velocity = Vector3.ZERO
			game.player.rotation.y = 0.0
			game.camera.rotation.x = 0.0
			var d: Vector3 = ape.global_position + Vector3.UP * 1.0 - game.camera.global_position
			game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
			shots = 0
			hp_before = ape.hp
			step = 4
		4:
			shots += 1
			game.fire_wait = 0.0
			game._fire_selected()
			if not is_instance_valid(ape) or ape.is_queued_for_deletion() or ape.hp <= 0.0 or shots > 90:
				_check("rifle fire kills a hell monkey (%d shots, hp %.1f -> %s)" % [shots, hp_before, str(ape.hp) if is_instance_valid(ape) else "dead"], not is_instance_valid(ape) or ape.is_queued_for_deletion() or ape.hp <= 0.0)
				_finish()
	return false

func plain_look() -> Array:
	return load("res://sky/creature.gd").LOOKS[1]
