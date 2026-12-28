extends RefCounted
# What both swarm modes put within reach of the stand, and how much of everything a room gets. Only
# people count: a gun for each way of fighting at the start, more of them the fuller the room.
#
# Pickups are each machine's own (see loot.gd), so nobody can take another's gun; the extra ones spread a
# crowd out and give it more to choose from.

# Dealt out in this order, skipping what a mode already hands you.
const GUNS := ["shotgun", "plasma", "launcher", "nailer", "flame", "rail", "sniper", "grenade", "saw", "arc", "thump", "sticky"]
const NEAREST := 3.5          # not under your feet
const FARTHEST := 23.0        # tight maps need the outer rings for a full room
const APART := 2.6

var game
var nodes: Array = []         # what this put down
var laid_for := 0             # how many people it was laid for

func _init(owner_game) -> void:
	game = owner_game

# Humans in the match: this one and every other that is playing. Bots are not people.
static func people(game) -> int:
	var n := 1
	if game.mp.connected():
		for id in game.mp.peers:
			var p: Dictionary = game.mp.peers[id]
			if int(id) != game.mp.me() and p.get("playing", false) and not p.get("bot", false):
				n += 1
	return n

static func guns_for(count: int) -> int:
	return mini(5 + maxi(1, count), GUNS.size())

# Health packs, ammunition and the like come in this many helpings.
static func helpings(count: int) -> int:
	return 1 + maxi(1, count) / 2

# Call every tick: it lays the stock once the map's own pickups are down, again if the map lays them
# afresh (that sweeps these away with them), and more when somebody joins.
func tick(rally: Vector3, given: Array, extras: Array) -> void:
	if game.pickups_wait > 0 or game.player == null or game.arena_root == null:
		return
	var now := people(game)
	var there: bool = not nodes.is_empty() and is_instance_valid(nodes[0]) and game.pickup_nodes.has(nodes[0])
	if there and now <= laid_for:
		return
	clear()
	laid_for = now
	var kinds := []
	for gun: String in GUNS:
		if kinds.size() < guns_for(now) and not gun in given:
			kinds.append(gun)
	for i in helpings(now):
		kinds.append_array(extras)
	var places := spots(rally, kinds.size())
	var specs := []
	for i in mini(kinds.size(), places.size()):
		specs.append({"pos": places[i], "kind": kinds[i], "fixed": true})
	var before: int = game.pickup_nodes.size()
	game._spawn_pickups(specs)
	for i in range(before, game.pickup_nodes.size()):
		var pickup: Node3D = game.pickup_nodes[i]
		nodes.append(pickup)
		# The rally guns sit close to the camera beneath the hanging sides.
		# Keep their colour-coded rings and leave the animal silhouettes clear.
		if (game.invasion.active and game.invasion.hogs()) or (game.zombie.active and game.arena_choice == MapCatalog.Z_HOG):
			for tag in pickup.get_children():
				if tag is Label3D:
					tag.pixel_size *= 0.63
					tag.position.y -= 0.33
					tag.modulate = tag.modulate.lerp(Color("ffe1bb"), 0.62)

# Flat, dry floor round the stand that can be walked to in a straight line, clear of other pickups.
func spots(rally: Vector3, want: int) -> Array:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var found: Array = []
	var taken: Array = game.pickups.map(func(data): return data.origin)
	var dry: float = float(game.arena_info.get("toxic_y", -INF)) + 0.15
	var room := SphereShape3D.new()
	room.radius = 0.4
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = room
	fits.collision_mask = 1
	var radius := NEAREST
	while radius <= FARTHEST and found.size() < want:
		for k in 16:
			if found.size() >= want:
				break
			# Alternate rings are turned a little, so they do not line up in spokes.
			var at := rally + Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * (k * 5 % 16) / 16.0 + radius * 0.4)
			# From downtown the road to the bell is also the herd's approach.
			if game.arena_choice == MapCatalog.Z_HOG and at.z < rally.z and absf(at.x - rally.x) < 1.7:
				continue
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.DOWN * 2.5, 1))
			if ground.is_empty() or (ground.normal as Vector3).y < 0.9 or not ground.collider is StaticBody3D:
				continue
			var spot: Vector3 = ground.position + Vector3.UP * 0.9
			if ground.position.y < dry or absf(ground.position.y - rally.y) > 1.3:
				continue
			fits.transform = Transform3D(Basis.IDENTITY, spot)
			if not space.intersect_shape(fits, 1).is_empty():
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(rally + Vector3.UP * 0.9, spot, 1)).is_empty():
				continue
			if taken.any(func(other): return (other as Vector3).distance_to(spot) < APART):
				continue
			taken.append(spot)
			found.append(spot)
		radius += 2.0
	return found

func clear() -> void:
	for node in nodes:
		if not is_instance_valid(node):
			continue
		var at: int = game.pickup_nodes.find(node)
		if at >= 0:
			game.pickup_nodes.remove_at(at)
			game.pickups.remove_at(at)
		node.queue_free()
	nodes.clear()
	laid_for = 0
