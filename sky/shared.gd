extends RefCounted
# Online, everyone in a room meets the same creatures. The host runs them all (round every
# player, however far apart) and sends each player the ones near them. The others only
# draw them, report their hits and take what the host says lands on them. A new host
# carries on from what it was already drawing. Alone, none of this is used.
#
# To a player, about 8 times a second:
#   cs  l: [id, kind, x, y, z (dm), yaw (/100), hp, full (/10), size (/100)]
#   ce  e: things that happened: orbs, sounds, bites, deaths
# To the host:  cd (a hit)   cr (a layer wants a creature somewhere)

const SEND_EVERY := 0.125
const MOST_SENT := 55        # keeps a message under the relay's 4096
const EVENT_ROOM := 3500
const HEARD := 150.0         # orbs and sounds further off than this are not sent

var critters
var game
var mp
var target := 0              # who is being bitten just now; 0 is you
var target_yaw := 0.0
var send_wait := 0.0
var serial := 0
var outbox: Dictionary = {}  # player id -> events
var seen: Dictionary = {}    # player id -> where they were: the first fill, and after a leap
var boss_waits: Dictionary = {}
var spawn_waits: Dictionary = {}
var met: Dictionary = {}     # boss ids you have been told about

func setup(owner_critters) -> void:
	critters = owner_critters
	game = critters.game
	mp = game.mp

func on() -> bool:
	return mp != null and mp.connected()

func runs() -> bool:
	return mp.authority()

func new_id() -> int:
	serial += 1
	return (mp.my_id if mp else 0) * 1000000 + serial

# Everyone in the match: {id, chest, yaw}. You are first when you are in it.
func players() -> Array:
	var list := []
	if mp._in_match():
		list.append({"id": mp.my_id, "chest": game.player.global_position + Vector3.UP * 0.8, "yaw": game.player.rotation.y})
	for id in mp.peers:
		var p: Dictionary = mp.peers[id]
		if p.playing and not p.bot:
			list.append({"id": id, "chest": (p.position as Vector3) + Vector3.UP * 0.8, "yaw": p.yaw})
	return list

# ---------------------------------------------------------------- the frame

func step(delta: float) -> void:
	var playing: bool = mp._in_match()
	var chest: Vector3 = game.player.global_position + Vector3.UP * 0.8
	target = 0
	critters.hurt_wait = maxf(0.0, critters.hurt_wait - delta)
	critters.marker_wait = maxf(0.0, critters.marker_wait - delta)
	critters.marked_time = maxf(0.0, critters.marked_time - delta)
	if runs():
		_run(delta, players())
		target = 0
	else:
		_follow(delta)
	var boss: Dictionary = {}
	for entry in critters.alive:
		var node: CharacterBody3D = entry.node
		var far := node.position.distance_to(chest)
		node.visible = far < critters.GONE * 1.6
		if entry.rank >= 4 and far < 75.0 and (boss.is_empty() or far < boss.node.position.distance_to(chest)):
			boss = entry
		if playing and entry.rank >= 4 and far < 60.0 and not met.has(entry.id):
			met[entry.id] = true
			game._narrate(entry.kind.title, 3.0, 3)
			game._play_cue_3d("blast", node.position)
	critters.boss = boss
	if not playing:
		critters.bar.hide_bar()
		return
	critters._update_orbs(delta, chest)
	critters._catch_pellets()
	critters._update_drops(delta, chest)
	critters._update_bar(chest)

# ---------------------------------------------------------------- the host

func _near(at: Vector3, list: Array, reach: float) -> bool:
	return list.any(func(p): return at.distance_to(p.chest) < reach)

func _run(delta: float, list: Array) -> void:
	var alive: Array = critters.alive
	for i in range(alive.size() - 1, -1, -1):
		var entry: Dictionary = alive[i]
		if not _near(entry.node.position, list, critters.GONE * (1.6 if entry.rank >= 4 else 1.0)):
			entry.node.queue_free()
			alive.remove_at(i)
	for p in list:
		_fill(delta, p, list)
	for entry in alive.duplicate():
		if entry.node.is_queued_for_deletion() or list.is_empty():
			continue
		var prey: Dictionary = list[0]
		for p in list:
			if entry.node.position.distance_squared_to(p.chest) < entry.node.position.distance_squared_to(prey.chest):
				prey = p
		target = 0 if prey.id == mp.my_id else prey.id
		target_yaw = prey.yaw
		critters._behave(entry, delta, prey.chest)
	# Deaths are told before the snapshot that no longer has them.
	_flush()
	send_wait -= delta
	if send_wait <= 0.0:
		send_wait = maxf(send_wait + SEND_EVERY, 0.0)
		for p in list:
			if p.id != mp.my_id:
				_snapshot(p)

# Creatures and bosses come round each player; people standing together share them.
func _fill(delta: float, p: Dictionary, list: Array) -> void:
	var chest: Vector3 = p.chest
	var id: int = p.id
	var leapt: bool = not seen.has(id) or chest.distance_to(seen[id]) > 60.0
	seen[id] = chest
	spawn_waits[id] = float(spawn_waits.get(id, 0.0)) - delta
	var near := count(chest)
	if leapt:
		for i in critters.strays(chest) - near:
			if count(chest) < critters.strays(chest):
				critters._populate(chest, list)
	elif spawn_waits[id] <= 0.0:
		spawn_waits[id] = 0.5
		if near < critters.strays(chest):
			critters._populate(chest, list)
		critters._packs(chest, list)
	if critters.alive.any(func(e): return e.rank >= 4 and e.node.position.distance_to(chest) < critters.GONE * 1.6):
		boss_waits[id] = maxf(float(boss_waits.get(id, 0.0)), 30.0)
		return
	boss_waits[id] = float(boss_waits.get(id, critters.BOSS_FIRST)) - delta
	if boss_waits[id] <= 0.0:
		boss_waits[id] = 5.0
		critters._call_boss(chest)

func count(at: Vector3) -> int:
	return critters.alive.filter(func(e): return e.node.position.distance_to(at) < critters.GONE).size()

func _snapshot(p: Dictionary) -> void:
	var chest: Vector3 = p.chest
	var near: Array = critters.alive.filter(func(e):
		return e.node.position.distance_to(chest) < critters.GONE * (1.6 if e.rank >= 4 else 1.0))
	if near.size() > MOST_SENT:
		near.sort_custom(func(a, b):
			return a.node.position.distance_to(chest) - a.rank * 50.0 < b.node.position.distance_to(chest) - b.rank * 50.0)
		near.resize(MOST_SENT)
	var names: Array = critters.KINDS.keys()
	var list := []
	for e in near:
		var at: Vector3 = e.node.position * 10.0
		list.append([e.id, names.find(e.name), roundi(at.x), roundi(at.y), roundi(at.z), roundi(e.node.rotation.y * 100.0),
			ceili(e.hp * 10.0), ceili(e.full * 10.0), roundi(e.look.scale.x / e.big * 100.0), int(e.get("form", 0))])
	mp.send({"t": "cs", "to": p.id, "a": game.arena_choice, "l": list})

# Something for one player (yours is done at once by the caller).
func tell(id: int, event: Array) -> void:
	if not outbox.has(id):
		outbox[id] = []
	outbox[id].append(event)

# And for every other player near enough to notice.
func tell_near(at: Vector3, event: Array) -> void:
	for p in players():
		if p.id != mp.my_id and at.distance_to(p.chest) < HEARD:
			tell(p.id, event)

func _flush() -> void:
	for id in outbox:
		var batch := []
		var size := 0
		for event in outbox[id]:
			var long := JSON.stringify(event).length() + 1
			if size + long > EVENT_ROOM and not batch.is_empty():
				mp.send({"t": "ce", "to": id, "a": game.arena_choice, "e": batch})
				batch = []
				size = 0
			batch.append(event)
			size += long
		mp.send({"t": "ce", "to": id, "a": game.arena_choice, "e": batch})
	outbox.clear()

# Who gets what a kill leaves. Elites and bosses: all who hit it or stand near.
# Anything smaller: whoever finished it.
func died(entry: Dictionary, killer: int) -> bool:
	var at: Vector3 = entry.node.position
	var by: Dictionary = entry.get("by", {})
	var kind: int = critters.KINDS.keys().find(entry.name)
	var mine := false
	for p in players():
		var near: bool = at.distance_to(p.chest) < 100.0
		var credit: bool = (near or by.has(p.id)) if entry.rank >= 3 else p.id == killer
		if p.id == mp.my_id:
			mine = credit
		elif credit or at.distance_to(p.chest) < HEARD:
			tell(p.id, ["d", entry.id, at.x, at.y, at.z, entry.rank, kind, credit])
	if entry.rank >= 4:
		for p in players():
			if at.distance_to(p.chest) < critters.GONE * 1.6:
				boss_waits[p.id] = critters.BOSS_AGAIN
	return mine

# ---------------------------------------------------------------- everyone else

func _follow(delta: float) -> void:
	var blend := 1.0 - exp(-12.0 * delta)
	for entry in critters.alive:
		var node: CharacterBody3D = entry.node
		var to: Vector3 = entry.get("net_at", node.position)
		node.position = to if node.position.distance_to(to) > 12.0 else node.position.lerp(to, blend)
		node.rotation = Vector3(0, lerp_angle(node.rotation.y, float(entry.get("net_yaw", node.rotation.y)), blend), 0)
		if entry.kind.act == "dance":
			entry.look.rotation.y += delta * 2.5
		if entry.flash > 0.0:
			entry.flash -= delta
			if entry.flash <= 0.0:
				entry.look.material_override = entry.skin
		if entry.flash <= 0.0:
			entry.look.scale = Vector3.ONE * entry.big * float(entry.get("net_size", 1.0))

func receive(m: Dictionary, from: int) -> void:
	if int(m.get("a", game.arena_choice)) != game.arena_choice:
		return
	match m.t:
		"cs":
			if from == mp.host_id and not runs():
				_take(m.get("l", []))
		"ce":
			if from == mp.host_id and mp._in_match():
				for event in m.get("e", []):
					_happen(event)
		"cd":
			if runs():
				var id := int(m.get("i", 0))
				for entry in critters.alive:
					if entry.id == id:
						critters._wound(entry, clampf(float(m.get("d", 0.0)), 0.0, 7.0), from)
						break
				_flush()
		"cr":
			if runs():
				critters.request(str(m.get("k", "")), mp._vector(m.get("p")))

func _take(list: Array) -> void:
	var names: Array = critters.KINDS.keys()
	var have := {}
	for entry in critters.alive:
		have[entry.id] = entry
	var kept := []
	for row in list:
		if not (row is Array and row.size() >= 9):
			continue
		var id := int(row[0])
		var kind := int(row[1])
		if kind < 0 or kind >= names.size():
			continue
		var at := Vector3(row[2], row[3], row[4]) / 10.0
		var entry: Dictionary = have.get(id, {})
		if entry.is_empty():
			entry = critters.spawn(names[kind], at)
			critters.alive.erase(entry)
			entry.id = id
		if row.size() > 9:
			critters._form(entry, [0, critters.Biomes.GLITCH, critters.Biomes.RAIN][clampi(int(row[9]), 0, 2)])
		have.erase(id)
		entry.net_at = at
		entry.net_yaw = float(row[5]) / 100.0
		entry.home = at
		entry.hp = float(row[6]) / 10.0
		entry.full = maxf(0.1, float(row[7]) / 10.0)
		entry.net_size = float(row[8]) / 100.0
		kept.append(entry)
	# Whatever the host no longer speaks of is gone.
	for entry in have.values():
		entry.node.queue_free()
	critters.alive = kept

func _happen(e: Array) -> void:
	target = 0
	match e[0]:
		"o":
			critters._orb(Vector3(e[1], e[2], e[3]), Vector3(e[4], e[5], e[6]), int(e[7]), float(e[8]), float(e[9]), bool(e[10]))
		"c":
			game._play_cue_3d(str(e[1]), Vector3(e[2], e[3], e[4]))
		"b":
			game._spawn_double_jump_burst(Vector3(e[1], e[2], e[3]))
		"f":
			game._narrate(str(e[1]), float(e[2]), int(e[3]))
		"h":
			critters._hurt(int(e[1]), Vector3(e[2], e[3], e[4]), str(e[5]))
		"v":
			critters._shove(Vector3(e[1], 0, e[2]), float(e[3]))
		"d":
			var id := int(e[1])
			var at := Vector3(e[2], e[3], e[4])
			var names: Array = critters.KINDS.keys()
			var entry: Dictionary = {}
			for other in critters.alive:
				if other.id == id:
					entry = other
			if not entry.is_empty():
				entry.node.position = at
				critters._die(entry, bool(e[7]))
			elif bool(e[7]):
				# Killed from out of sight of it: the reward still comes.
				critters._reward(game.player.global_position + Vector3.UP * 3.0, int(e[5]))
				game._narrate(str(critters.KINDS[names[int(e[6])]].get("title", "IT")) + " IS DOWN", 3.0, 3)
