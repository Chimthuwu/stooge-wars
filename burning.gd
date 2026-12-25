extends RefCounted
# Who is on fire. The machine that lit a fire (your own for your flames, the host for its bots')
# bites with it and spreads it; everyone else only draws it. Fighters are known by id, anything
# else that can be hurt (civilians, aliens, zombies, hellhogs) by its node.

const TIME := 3.5             # seconds alight from a flame
const BITE := 5               # health per bite, and
const EVERY := 0.5            # seconds between bites: 35 in all
const TOUCH := 1.15           # metres between two bodies, flat, that passes it on

var game
var fires := {}               # fighter id, or node -> {left, bite, by, mine, fx}
var _spread_wait := 0.0

func setup(owner) -> void:
	game = owner

func is_burning(who) -> bool:
	return fires.has(who)

# By fighter id or a civilian's instance id, which is what gore.gd watches: a burn does not bleed.
func alight(watched: int) -> bool:
	for key in fires:
		if (key is int and key == watched) or (key is Node and is_instance_valid(key) and key.get_instance_id() == watched):
			return true
	return false

func _key(body):
	var id: int = game.mp.id_of(body)
	return id if id != 0 else body

func _body(key):
	if key is int:
		return game.mp.body_of(key)
	return key if is_instance_valid(key) and key.get("alive") != false else null

# A flame (or a burning neighbour) reached `body`. Only the machine that owns the fire calls this.
func ignite(body, by: int, seconds := TIME) -> void:
	if body == null or not (body is Node3D) or game.riding.is_vehicle(body):
		return
	var key = _key(body)
	# Team mates do not catch light from you; you can catch your own fire back.
	if key is int and key != by and not game.mp.hostile(by, key):
		return
	var fresh := not fires.has(key)
	_light(key, by, seconds, true)
	if key is int and game.mp.connected() and (fresh or float(fires[key].told) <= 0.0):
		fires[key].told = 0.7
		game.mp.send({"t": "fx", "w": 0, "burn": key, "by": by, "s": seconds})

func _light(key, by: int, seconds: float, mine: bool) -> void:
	if fires.has(key):
		var f: Dictionary = fires[key]
		f.left = maxf(f.left, seconds)
		f.mine = f.mine or mine
		return
	fires[key] = {"left": seconds, "bite": EVERY, "by": by, "mine": mine, "fx": null, "told": 0.0}
	var body = _body(key)
	if body != null:
		game._play_cue_3d("ignite", body.global_position + Vector3.UP)

# Another machine's fire: flames to look at, nothing more.
func shown(id: int, by: int, seconds: float) -> void:
	_light(id, by, minf(seconds, TIME), false)

func clear(key) -> void:
	var f: Dictionary = fires.get(key, {})
	if f.is_empty():
		return
	if is_instance_valid(f.fx):
		f.fx.queue_free()
	fires.erase(key)

func reset() -> void:
	for key in fires.keys():
		clear(key)

# On the physics step.
func update(delta: float) -> void:
	if fires.is_empty():
		return
	_spread_wait -= delta
	var spread := _spread_wait <= 0.0
	if spread:
		_spread_wait = 0.1
	for key in fires.keys():
		if not fires.has(key):
			continue   # a death this step put it out
		var f: Dictionary = fires[key]
		f.left -= delta
		f.told -= delta
		var body = _body(key)
		if f.left <= 0.0 or body == null:
			clear(key)
			continue
		_draw(key, f, body)
		if not f.mine:
			continue
		if spread:
			_pass_on(body, f)
		f.bite -= delta
		if f.bite <= 0.0001:
			f.bite += EVERY
			game.mp.hurt(f.by, body, BITE, body.global_position + Vector3.UP, false, false)

func _draw(key, f: Dictionary, body: Node3D) -> void:
	# Your own body is around the camera: in first person the screen shows it instead (hud.gd).
	var own: bool = key is int and key == game.mp.me()
	if not is_instance_valid(f.fx):
		f.fx = game.shot_art.burning_body()
	f.fx.visible = not own or game.third_person
	f.fx.global_position = body.global_position
	f.fx.scale = Vector3.ONE * (0.4 if key is int and game.shrinking.is_small(key) else 1.0)

# Everything touching a burning body catches, for as long as the carrier has left.
func _pass_on(carrier: Node3D, f: Dictionary) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var reach := CylinderShape3D.new()
	reach.radius = TOUCH * 0.65
	reach.height = 1.6
	query.shape = reach
	query.transform = Transform3D(Basis.IDENTITY, carrier.global_position + Vector3.UP * 0.9)
	query.collision_mask = 0x7FFFFFFF
	if carrier is CollisionObject3D:
		query.exclude = [carrier.get_rid()]
	var near: Array = game.get_world_3d().direct_space_state.intersect_shape(query, 16).map(func(hit): return hit.collider)
	# Fighters are matched by distance too: a remote player's body may sit on no layer.
	for id in game.mp.fighters():
		var other = game.mp.body_of(id)
		if other != null and other != carrier and not near.has(other):
			var gap: Vector3 = other.global_position - carrier.global_position
			if Vector2(gap.x, gap.z).length() < TOUCH and absf(gap.y) < 1.6:
				near.append(other)
	for other in near:
		if other == null or other == carrier or not (other is Node3D):
			continue
		var alive: bool = game.mp.id_of(other) != 0 or other.has_method("civilian_hurt") or other.get_meta("hellhog", false)
		# The burning dead (nobody's fire) light the living, never the horde they walk in.
		if f.by == 0 and carrier.is_in_group("zombies") and other.is_in_group("zombies"): continue
		if not alive or fires.has(_key(other)) or not _clear_between(carrier, other):
			continue
		ignite(other, f.by, f.left)

func _clear_between(a: Node3D, b: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * 0.8, b.global_position + Vector3.UP * 0.8, 1)
	if a is CollisionObject3D and b is CollisionObject3D:
		query.exclude = [a.get_rid(), b.get_rid()]
	var wall: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	return wall.is_empty() or wall.collider is CharacterBody3D
