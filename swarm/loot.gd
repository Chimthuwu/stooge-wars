extends RefCounted
# What the dead leave behind, and what is put down between waves, for both swarm modes.
#
# Pickups are each machine's own, so a drop is each player's own copy and nothing is sent. Whether an
# enemy drops anything is worked out from the match and the enemy's number, so every machine in a room
# finds the same thing in the same place and nobody can take another's.

const LIFE := 30.0            # seconds a drop lies there
const MOST := 6               # drops lying about at once for one player, two more for each other
const NEAR := 60.0            # further than this from you, there is nothing for you to find
const APART := 3.0            # not on top of another pickup

# kind: [chance weight, weapon or health amount]. "tonic" is a small health pack.
const PLAIN := 0.07           # chance an ordinary enemy drops anything
const TOUGH := 0.4            # and a big one
const ZOMBIE_TABLE := {"tonic": 38, "ammo": 30, "health": 18, "power": 9, "gun": 5}
const ALIEN_TABLE := {"tonic": 55, "health": 25, "power": 15, "gun": 5}
const POWERS := ["fury", "leap", "flak"]
const GUNS := ["shotgun", "launcher", "plasma", "rail", "nailer", "flame"]

var game
var lying: Array = []         # {node, life}

func _init(owner_game) -> void:
	game = owner_game

# What an enemy leaves: "" for nothing. `people` thins the chance, since a bigger room kills more.
func roll(number: int, tough: bool, table: Dictionary, wave: int, people: int) -> String:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(game.mp.match_id), number, 4177])
	var chance: float = (TOUGH if tough else PLAIN) * (1.0 + minf(0.5, 0.03 * wave)) / sqrt(float(maxi(1, people)))
	if dice.randf() >= chance:
		return ""
	var total := 0
	for kind in table:
		total += int(table[kind])
	var pick := dice.randi() % total
	for kind in table:
		pick -= int(table[kind])
		if pick < 0:
			if kind == "power":
				return POWERS[dice.randi() % POWERS.size()]
			if kind == "gun":
				return GUNS[dice.randi() % GUNS.size()]
			return kind
	return ""

# An enemy died at `at`: leave what it leaves, on the floor under it.
func fell(number: int, at: Vector3, tough: bool, table: Dictionary, wave: int, people: int) -> void:
	if game.player == null or lying.size() >= MOST + 2 * (people - 1) or game.player.global_position.distance_to(at) > NEAR:
		return
	var kind := roll(number, tough, table, wave, people)
	if kind != "":
		put(kind, at)

# Puts one pickup down that goes away once taken or left too long. False if there was no floor for it.
func put(kind: String, at: Vector3) -> bool:
	if game.arena_root == null:
		return false
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 4.0, 1))
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
		return false
	var ground: Vector3 = hit.position
	# What falls in poisoned water washes up on the nearest dry path, or is lost.
	if ground.y < float(game.arena_info.get("toxic_y", -INF)):
		var near := 14.0
		var found := Vector3.INF
		for node: Vector3 in game.arena_info.get("nav_nodes", {}).values():
			var gap := Vector2(node.x - ground.x, node.z - ground.z).length()
			if gap < near and node.y > float(game.arena_info.toxic_y) + 0.2:
				near = gap
				found = node
		if found == Vector3.INF:
			return false
		ground = found - Vector3.UP * 0.1
	var spot: Vector3 = ground + Vector3.UP * 0.9
	for data in game.pickups:
		if spot.distance_to(data.origin) < APART:
			return false
	var before: int = game.pickup_nodes.size()
	game._spawn_pickups([{"pos": spot, "kind": "health" if kind == "tonic" else kind, "fixed": true}])
	if game.pickup_nodes.size() == before:
		return false
	var node: Node3D = game.pickup_nodes[before]
	if kind == "tonic":
		node.scale = Vector3.ONE * 0.65
		game.pickups[before]["heal"] = 15
	lying.append({"node": node, "life": LIFE})
	return true

func tick(delta: float) -> void:
	for i in range(lying.size() - 1, -1, -1):
		var drop: Dictionary = lying[i]
		var at: int = game.pickup_nodes.find(drop.node) if is_instance_valid(drop.node) else -1
		if at < 0:
			lying.remove_at(i)
			continue
		drop.life -= delta
		# Taken (its respawn timer started) or left too long.
		if float(game.pickups[at].timer) > 0.0 or drop.life <= 0.0:
			_remove(at)
			lying.remove_at(i)

func clear() -> void:
	for drop in lying:
		var at: int = game.pickup_nodes.find(drop.node) if is_instance_valid(drop.node) else -1
		if at >= 0:
			_remove(at)
	lying.clear()

func _remove(at: int) -> void:
	game.pickup_nodes[at].queue_free()
	game.pickup_nodes.remove_at(at)
	game.pickups.remove_at(at)
