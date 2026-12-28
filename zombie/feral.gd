extends "res://zombie_actor.gd"
# A herd animal occupies a wave slot. The outbreak owns its navigation,
# victims, bites, loot, score and lifetime. The Bayou owns its charge.
const HogFolk := preload("res://swarm/hog_folk.gd")
const HogCharge := preload("res://swarm/hog_charge.gd")
const Blood := preload("res://swarm/blood.gd")
const GRAVITY := 19.0
var charge := HogCharge.new()
var net_flags := 0

func _set_kind(kind_id: String) -> void:
	kind_name = kind_id
	kind = HogFolk.info(kind_id)
	kind.look = number
	HogFolk.cast(kind)
	kind.speed = [4.5, 5.5]
	kind.scale = [1.0, 1.0]
	kind.wander = 1.1
	kind.sense = 36.0
	kind.hit = ""
	kind.attack = {"clip": "headbutt", "at": kind.windup / kind.length, "damage": kind.damage,
		"reach": kind.reach, "rest": kind.rest, "rate": 1.0 / kind.length}

func _build_model(_id: int, _h: float) -> void:
	kind.scale = size
	model = HogFolk.build(kind)
	add_child(model)
	body.setup(self, model, kind_name, max_health, {})
	stumble = INF

func busy() -> bool:
	return charge.stage != 0 or super()

func _decide() -> void:
	super()
	if state != "CHASE" or wait > 0 or director.phase not in ["wave","explore"] or director.charge_wait > 0:
		return
	var distance := position.distance_to(goal)
	if distance < 6.0 or distance > 13.0 or absf(goal.y - position.y) > 1.2:
		return
	for player in director._players():
		if player.global_position.is_equal_approx(goal) and director.line(position, goal):
			charge.start(self, goal, director.game.mp.id_of(player))
			next = position
			velocity = Vector3.ZERO
			break

func _pace() -> float:
	return 0.0 if charge.stage != 0 else super()

func step(dt: float) -> void:
	if not alive or not director.game.mp.authority() or charge.stage == 0:
		super(dt)
		if alive and not director.game.mp.authority():
			velocity = -basis.z * seen_speed
			charge.mirror(self, dt)
		return
	var target = director.game.mp.body_of(charge.victim)
	charge.advance(self, target.global_position if target else Vector3.INF, dt)
	if charge.stage == 0:
		wait = 0.35
		node_wait = 0.0

func charge_hit() -> void:
	director.bite(self, charge.victim, roundi((kind.damage + 5) * director.harm_scale()))

func say(what: String, _loud := 0.5, _urgent := 0.0) -> void:
	if what == "attack":
		model.toss()
		HogFolk.squeal(self, false)

func civilian_hurt(amount, from, _head := false) -> void:
	take(float(amount), from if from is Vector3 else position, "torso")

func take(amount: float, at: Vector3, zone: String) -> void:
	if not alive: return
	if not director.game.mp.authority():
		director.request(number, amount, zone)
		return
	health -= amount * (1.5 if charge.stage == HogCharge.STUN else 1.0)
	if health <= 0.0:
		die(false, position - at, amount)
		return
	model.flinch()
	HogFolk.squeal(self, false)
	Blood.wet(model, 2 if health < max_health * 0.5 else 1)
	var gore = director.game.riding.gore if director.game.riding else null
	if gore: gore.maul(position + Vector3.UP * 0.65, (position - at).normalized(), amount)

func die(_head := false, push := Vector3.ZERO, _blow := 0.0) -> void:
	if not alive: return
	alive = false
	state = "DEAD"
	collision_layer = 0
	velocity = Vector3.ZERO
	charge._change(self, 0)
	corpse_left = 1.6
	model.die()
	HogFolk.squeal(self, true)
	var gore = director.game.riding.gore if director.game.riding else null
	if gore: gore.butcher(position + Vector3.UP * 0.65, push.normalized())
	director.died(self)

func _settle() -> void:
	model.queue_free()
	model = null
