extends CharacterBody3D

# One zombie of the Apocalypse. A capsule drives movement and bites; an imported, rigged and textured
# model supplies the look and its clips. Guns find it through `civilian_hurt` and `alive`, so every
# weapon, blast, flame and vehicle already works on it.
#
# Body: zombie/anatomy.gd. Shots land on a part. An arm gone means a weaker swing, both gone means it
# butts and bites; a bad leg limps, a lost one puts it on the ground and it keeps coming on its elbows;
# only the head, or the whole body's health, ends it.
#
# Mind: it does not know where you are. It sees ahead of it with nothing in the way, hears noise as a
# rough direction, goes to the last place it had you, looks about there, and follows others that have
# found something. The wave as a whole is given a rumour (the director's) so it always presses.
#
# Locomotion: the speed a zombie is *seen* to cover each step (not the speed it asks for: a zombie
# pressed against a wall does not run on the spot) picks a gait from its kind's `move` rows and plays
# it at that speed divided by the speed the clip was animated for, which the bake measured from the
# planted foot. Blocked, it feels its way round one side, then the other; faced with a ledge it can
# reach, it climbs.

const Kinds := preload("res://zombie/kinds.gd")
const Anatomy := preload("res://zombie/anatomy.gd")
const LowHull := preload("res://zombie/low_hull.gd")
const STATES := ["DORMANT", "WANDER", "INVESTIGATE", "CHASE", "ATTACK", "SCREAM", "STAGGER", "DEAD", "RISE", "FALL", "CLIMB"]
const TURN := 5.5            # rad/s at walking pace; a runner turns faster
const SIGHT := 0.25          # cosine of half its field of view

const LIMP := [[0.0, "drag"]]

static var _skins := {}

var director
var number: int
const Pursuit := preload("res://swarm/pursuit.gd")
const Family := preload("res://swarm/hog_folk.gd")
var family_face := ""
var fall_start := -INF
var crawl_left := 0.0
var standing_kind: Dictionary
var standing_speed := 0.0
var kind_name := "shambler"
var kind: Dictionary
var origin := "wave"         # wave, ambient or converted: only wave zombies hold a wave open
var health := 75.0
var max_health := 75.0
var alive := true
var state := "WANDER"
var goal := Vector3.ZERO
var wait := 0.0              # recovery after a bite
var memory := 0.0            # how much longer it cares about `goal`
var searching := 0           # places still to look at round the last one
var think := 0.0
var windup := 0.0            # time left in the attack (or scream, stagger, rise, fall)
var struck := false          # the blow of this attack has landed
var victim := 0
var net := Vector3.ZERO
var next := Vector3.ZERO
var model: Node3D
var anim: AnimationPlayer
var clips: Dictionary = {}
var speeds: Dictionary = {}
var clip := ""
var cruise := 1.0            # this zombie's own top speed
var seen_speed := 0.0        # what it actually covered, smoothed
var gait := -1
var last_pos := Vector3.INF
var hurt_sum := 0.0
var hurt_left := 0.0
var screamed := false
var corpse_left := 0.0
var progress := 0.0          # seconds without getting closer to its target (the director reads it)
var best_gap := INF
var credit := 0              # who hurt it last, for the kill count
var fire_left := 0.0
var size := 1.0
var body := Anatomy.new()
var hull: LowHull
var settling := 0.0       # what is left of a blend into the clip being played
var leg := Vector3.INF       # the corner it is cutting to, kept to until it is there
var leg_until := 0.0
var node_near = null         # nav node it last stood by (the director's routing)
var node_wait := 0.0
var blocked := 0.0           # seconds of trying to walk and not moving
var side := 1.0              # which way round it is feeling
var dodge := 0.0
var climb_from := Vector3.ZERO
var climb_to := Vector3.ZERO
static var _climb_balls := {}  # climb radius -> one shared SphereShape3D
var climb_t := 0.0
var idle_left := 0.0         # until it next groans
var stumble := 0.0
var trail := 0.0             # blood left to drip, in metres
var last_drip := Vector3.ZERO
var anim_debt := 0.0
var posed := 0.0             # how much of that its animation already had
var idle_since := 0.0        # seconds coasted since its last step
var far := 0.0               # distance to the camera, refreshed as it thinks
var fresh := true

func setup(d, id: int, point: Vector3, kind_id := "shambler", tag := "wave") -> void:
	director = d
	number = id
	_set_kind(kind_id)
	origin = tag
	position = point
	net = point
	goal = point
	last_pos = point
	last_drip = point
	collision_layer = 1 << 11
	collision_mask = 1
	floor_snap_length = 0.45
	max_slides = 3
	floor_max_angle = deg_to_rad(50)
	var h := _hash(id)
	side = 1.0 if id % 2 else -1.0
	idle_left = 1.0 + h * 6.0
	stumble = 12.0 + _hash(id * 3) * 40.0
	var spread: Array = kind.speed
	cruise = lerpf(spread[0], spread[1], h)
	var scales: Array = kind.scale
	size = lerpf(scales[0], scales[1], _hash(id * 7 + 3))
	var grow: float = director.hp_scale() if director.has_method("hp_scale") else 1.0
	max_health = float(kind.hp) * grow
	health = max_health
	var shape := CollisionShape3D.new()
	shape.name = "Hull"
	shape.shape = CapsuleShape3D.new()
	add_child(shape)
	_fit_hull()
	_build_model(id, h)

func _set_kind(kind_id: String) -> void:
	kind_name = kind_id if Kinds.KINDS.has(kind_id) else "shambler"
	kind = Kinds.KINDS[kind_name]

func _build_model(id: int, h: float) -> void:
	var pool: Array = director.cast_for(kind_name) if director.has_method("cast_for") else kind.models
	var pick: String = pool[(id * 5 + int(h * 97.0)) % pool.size()]
	if director.game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.BAYOU, MapCatalog.METRO] and kind_name == "shambler" and id % 3 == 1:
		family_face = "grinner" if id % 2 == 0 else "cletus"
		pick = "zombie_" + Family.Mutant.CAST[family_face].body
	model = director.new_model(pick)
	# No two of the same model are quite the same build.
	var build: Vector3 = kind.get("build", Vector3.ONE)
	var broad := lerpf(0.92, 1.12, _hash(id * 11 + 5))
	model.scale = Vector3(build.x * broad, build.y, build.z * broad) * size
	add_child(model)
	if model.has_meta("motion"):
		var motion: Dictionary = model.get_meta("motion")
		clips = motion.get("clips", {})
		speeds = motion.get("speeds", {})
	var players := model.find_children("*", "AnimationPlayer", true, false)
	anim = players.front() if not players.is_empty() else null
	body.setup(self, model, pick, max_health, kind.get("plates", {}))
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 150.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if family_face.is_empty(): _tint(mesh, pick, id)
	if not family_face.is_empty(): Family.Mutant.dress(model, family_face)
	if kind.has("plates"): body.dress(director.armour_look() if director.has_method("armour_look") else "riot")
	if _hash(id * 13 + 1) > 0.45: body.bloody(int(_hash(id * 17) * 2.99))
	if anim:
		# Advanced by hand (`_advance`): near ones every tick, far ones a few times a second.
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_play(kind.idle, float(kind.get("idle_rate", 1.0)))
	if anim and anim.current_animation != "":
		anim.seek(h * anim.current_animation_length, true)
	if kind.get("low", false): _lie_down()

static func _hash(n: int) -> float:
	var x := (n * 2654435761) & 0x7fffffff
	x = ((x >> 13) ^ x) * 1274126177 & 0x7fffffff
	return float(x % 10007) / 10007.0

func _fit_hull() -> void:
	var shape: CollisionShape3D = get_node("Hull")
	shape.shape.radius = float(kind.radius)
	shape.shape.height = maxf(float(kind.height) * size, float(kind.radius) * 2.0 + 0.05)
	shape.position.y = shape.shape.height * 0.5

# Four washes of the model's own skin, shared, so a street of them is not one coat of paint.
func _tint(mesh: MeshInstance3D, pick: String, id: int) -> void:
	var base := mesh.get_active_material(0) as BaseMaterial3D
	if base == null: return
	var shade := int(_hash(id * 19 + 2) * 3.99)
	var key := "%s/%s/%d" % [pick, kind_name if kind.has("tint") else "", shade]
	if not _skins.has(key):
		var m: BaseMaterial3D = base.duplicate()
		var wash: Color = [Color(1, 1, 1), Color(0.72, 0.78, 0.7), Color(0.82, 0.7, 0.68), Color(0.6, 0.64, 0.7)][shade]
		m.albedo_color = m.albedo_color * wash * (kind.get("tint", Color.WHITE) as Color)
		_skins[key] = m
	mesh.material_override = _skins[key]

# Down on its belly: the hull that is walked by shrinks, and what can be shot is a box along the body.
func _lie_down() -> void:
	if hull: return
	_fit_hull()
	collision_layer = 0
	hull = LowHull.new()
	hull.owner_actor = self
	hull.collision_layer = 1 << 11
	hull.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.85, 0.62, 1.8) * size
	shape.shape = box
	shape.position = Vector3(0, 0.3 * size, 0.42 * size)    # its head is over the capsule, its legs trail
	hull.add_child(shape)
	add_child(hull)

func clip_of(key: String) -> String:
	var name: String = clips.get(key, "")
	return name if anim != null and not name.is_empty() and anim.has_animation(name) else ""

func clip_length(key: String) -> float:
	var name := clip_of(key)
	return anim.get_animation(name).length if name != "" else 0.0

func _play(key: String, rate := 1.0, blend := 0.25, restart := false) -> void:
	if anim == null:
		return
	var name := clip_of(key)
	if name.is_empty():
		return
	if clip != name or restart:
		clip = name
		anim.play(name, blend)
		settling = blend
		if restart:
			anim.seek(0.0, true)
	# The speed drives the blend too: a pose that is to be held still is reached first, or it never is.
	anim.speed_scale = maxf(rate, 0.8) if settling > 0.0 else rate

# Near ones move every tick; far ones and those out of sight catch up a few times a second.
func _advance(dt: float) -> void:
	if anim == null: return
	anim_debt += dt
	var every := 0.0 if far < 12.0 else 0.03 if far < 24.0 else (0.045 if far < 40.0 else 0.11)
	# Save skeleton updates behind the camera. Keep close and combat
	# poses at full cadence, and pay back the elapsed time on turning.
	if alive and far > 6.0 and far < 40.0 and not busy():
		var camera := get_viewport().get_camera_3d()
		if camera and camera.is_position_behind(global_position + Vector3.UP):
			every = 0.11
	if anim_debt >= every:
		anim.advance(anim_debt)
		settling -= anim_debt * anim.speed_scale
		anim_debt = 0.0

func say(what: String, loud := 0.5, urgent := 0.0) -> void:
	if director.voices == null: return
	var pitch: float = {"brute": 0.72, "bloater": 0.8, "wretch": 1.05, "runner": 1.08, "crawler": 1.12, "kid": 1.38, "giant": 0.58}.get(kind_name, 1.0) * lerpf(0.88, 1.14, _hash(number))
	director.voices.say(what, position + Vector3.UP * (0.3 if kind.get("low", false) else 1.6), loud, pitch, urgent)

func _call() -> void:
	if not family_face.is_empty() and far < 24.0:
		Family.squeal(self, false)
	idle_left = randf_range(3.5, 9.0) if state == "CHASE" else randf_range(7.0, 18.0)
	var own: String = kind.get("voice", "")
	if own != "": say(own, 0.45, 0.4)
	elif kind_name == "runner" and state == "CHASE": say("chase", 0.6, 0.4)
	else: say("chase" if state == "CHASE" and number % 3 == 0 else "idle", 0.4)

# ---------------------------------------------------------------- senses

func busy() -> bool:
	return state in ["ATTACK", "STAGGER", "RISE", "SCREAM", "FALL", "CLIMB"]

# A noise: a direction more than a place. The further off, the wider of it the zombie goes.
func hear(at: Vector3, radius: float, sure := false) -> void:
	var gap := position.distance_to(at)
	if not alive or gap >= radius: return
	if state == "CHASE" and memory > 5.0 and not sure: return      # it has better than a noise
	var miss := 0.0 if sure else minf(9.0, gap * 0.16)
	goal = at + Vector3(randf_range(-miss, miss), 0, randf_range(-miss, miss))
	memory = maxf(memory, 7.0 + gap * 0.25)
	searching = 2
	if busy(): return
	if state == "DORMANT" or state == "WANDER":
		state = "INVESTIGATE"
	think = minf(think, 0.05)

# Sees `target`: near enough, in front of it (or right on top of it), and nothing in the way.
func sees(target: Node3D) -> bool:
	var to := target.global_position - position
	var gap := to.length()
	if gap > float(kind.sense) + 14.0: return false
	if gap > 5.0 and (-global_basis.z).dot(to / gap) < SIGHT: return false
	return director.line(position + Vector3.UP * (-0.5 if kind.get("low", false) else 0.4), target.global_position)

# ---------------------------------------------------------------- harm

# `from` is where a shot landed, or where a blow or blast came from. On the shooter's own machine the
# part it struck is read from their line of sight; a client's part comes with its message.
func civilian_hurt(amount, from, head := false) -> void:
	if not alive: return
	var at: Vector3 = from if from is Vector3 else position
	# A burning zombie's own fire (burning.gd bites at the body's own chest) does not burn it down.
	if kind.get("fire", false) and at.distance_to(position + Vector3.UP) < 0.06: return
	var zone := "torso"
	var gap := Vector2(at.x - position.x, at.z - position.z).length()
	var eye: Camera3D = director.game.camera
	if gap < 1.35 and is_instance_valid(eye) and at.distance_to(position + Vector3.UP * 0.8) > 0.03 and at.distance_to(position + Vector3.UP) > 0.06:
		zone = body.zone_along(eye.global_position, at)
	elif at.distance_to(position + Vector3.UP * 0.8) <= 0.03:
		# A blade or an arc is aimed at the middle of it: it takes whichever limb it meets.
		var left: Array = ["larm", "rarm", "lleg", "rleg"].filter(func(z): return not body.has(Anatomy.BIT[z]))
		if amount >= 40 and not left.is_empty(): zone = left[int(health + number) % left.size()]
	elif head: zone = "head"
	take(float(amount), at, zone)

func blasted(amount: float, at: Vector3) -> void:
	take(amount, at, "blast")

func take(amount: float, at: Vector3, zone: String) -> void:
	if not alive: return
	if not director.game.mp.authority():
		var mine = director.game.riding.gore if director.game.riding else null
		if mine: mine.hit(position + Vector3.UP * (0.4 if kind.get("low", false) else 1.1), position - at, amount)
		director.request(number, amount, zone)
		return
	var away := position - at
	if away.length() < 1.4 and is_instance_valid(director.game.camera) and credit == director.game.mp.me():
		away = position - director.game.camera.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var push := away * clampf(amount * 0.05, 1.0, 6.0) + Vector3.UP * randf_range(2.0, 4.5)
	# Armour takes what lands on it until it breaks.
	var cover := "head" if zone == "head" else ("torso" if zone in ["torso", "blast"] else "")
	if body.worn.has(cover):
		body.worn[cover] -= amount
		if body.worn[cover] <= 0.0:
			body.drop_gear(cover, push)
			say("clank", 0.6, 1.0)
		else:
			say("clank", 0.35, 0.6)
		amount *= 0.18 if zone != "blast" else 0.5
	var dealt: float = amount * float(Anatomy.COST.get(zone, 1.0))
	health -= dealt
	hurt_sum += dealt
	hurt_left = 0.45
	var struck_at := position + Vector3.UP * (0.4 if kind.get("low", false) else 1.1)
	if Anatomy.LINES.has(zone): struck_at = body.at_bone(Anatomy.LINES[zone][0])
	var gore = director.game.riding.gore if director.game.riding else null
	if gore: gore.hit(struck_at, away, amount)
	body.bloody(3 if health < max_health * 0.35 else 2 if health < max_health * 0.7 else 1)
	if zone == "blast":
		for limb in body.nearest_limbs(at): _wound(limb, amount * 0.75, push)
	elif Anatomy.BIT.has(zone): _wound(zone, amount, push)
	hear(position - away * 14.0, 180.0)
	if health <= 0.0 or body.has(Anatomy.HEAD):
		die(body.has(Anatomy.HEAD), push, amount)
		return
	if randf() < 0.35: say("pain", 0.4, 0.5)
	if busy() and state != "ATTACK" or kind.get("low", false): return
	if (amount >= 55.0 and zone != "head" or zone == "blast" and amount > 28.0) and kind_name not in ["brute", "bloater", "giant"]:
		knock_down()
	elif hurt_sum >= float(kind.stagger) and state != "ATTACK" and clip_of(kind.hit) != "":
		hurt_sum = 0.0
		state = "STAGGER"
		windup = 0.5
		_play(kind.hit, 1.6, 0.08, true)

func _wound(zone: String, amount: float, push: Vector3) -> void:
	if body.has(Anatomy.BIT[zone]): return
	body.hp[zone] -= amount
	if body.hp[zone] > 0.0:
		if zone in ["lleg", "rleg"] and body.hp[zone] < max_health * 0.3: body.lost |= Anatomy.LAME
		return
	body.sever(zone, push)
	trail = 26.0
	say("headpop" if zone == "head" else "tear", 0.6, 1.5)
	var gore = director.game.riding.gore if director.game.riding else null
	if gore: gore.sever(body.at_bone(Anatomy.LINES[zone][0]), push.normalized())
	if zone in ["lleg", "rleg"] and alive and not kind.get("low", false) and health > 0.0: _drop_to_crawl()
	elif zone != "head" and state == "ATTACK":
		state = "CHASE"
		windup = 0.0

# A leg gone. It goes down where it stands and comes on along the ground, slower, slower still with none.
func _drop_to_crawl() -> void:
	var was := kind
	kind = was.duplicate()
	for key in Kinds.DOWNED: kind[key] = Kinds.DOWNED[key]
	kind.attack = Kinds.KINDS.crawler.attack
	kind.erase("climb")
	kind.erase("scream")
	kind.erase("weave")
	cruise = lerpf(0.65, 1.0, _hash(number)) + (0.35 if was.speed[1] > 2.5 else 0.0)
	gait = -1
	_lie_down()
	state = "STAGGER"
	windup = 0.9
	_play("crawl", 0.0, 0.45)
	say("thud", 0.4, 0.6)

# Off its feet, and up again.
func knock_down() -> void:
	if clip_of("death") == "": return
	state = "FALL"
	windup = 2.6
	hurt_sum = 0.0
	_play("death", 1.8, 0.1, true)
	say("thud", 0.35, 0.3)

func die(head := false, push := Vector3.ZERO, blow := 0.0) -> void:
	if not alive: return
	state = "DEAD"
	alive = false
	collision_layer = 0
	if hull: hull.collision_layer = 0
	velocity = Vector3.ZERO
	var gore = director.game.riding.gore if director.game.riding else null
	var middle := position + Vector3.UP * (0.4 if kind.get("low", false) else 1.0)
	if gore:
		if head and not body.has(Anatomy.HEAD): body.sever("head", push)
		if head: gore.burst(body.at_bone("Neck"), push.normalized() if push.length() > 0.1 else Vector3.UP)
		# Blown apart rather than shot down.
		if blow > 85.0 and health < -30.0:
			for zone in ["larm", "rarm", "lleg", "rleg"]:
				if _hash(number * 3 + Anatomy.BIT[zone]) < 0.55: body.sever(zone, push + Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)))
			gore.death(middle, Vector3.UP)
		else: gore.fell(middle, push.normalized())
	body.bloody(3)
	say("headpop" if head else "death", 0.55, 1.0)
	var deaths: Array = kind.death
	var key: String = deaths[number % deaths.size()]
	if kind.get("bursts", false):
		corpse_left = 0.35
	elif kind.get("low", false):
		# A crawler holds its chest up off the floor: that has to give way too, from where it lies. One that
		# lost its leg to this very burst is still on its way down, and falls like the rest.
		if clip_of("death") != "" and body.at_bone("Hips").y - position.y < 0.42 * size:
			_play("death", 1.0, 0.35, true)
			anim.seek(clip_length("death") * 0.8, false)
			corpse_left = 0.55
		elif clip_of("death") != "":
			_play("death", 1.8, 0.12, true)
			corpse_left = clip_length("death") / 1.8
		else:
			if anim: anim.speed_scale = 0.0
			corpse_left = 0.6
	elif clip_of(key) != "":
		# The clips are leisurely: at their own pace it kneels there, dead, for two seconds.
		_play(key, 1.8, 0.1, true)
		corpse_left = clip_length(key) / 1.8
	else:
		corpse_left = 0.4
	director.died(self, head)

# Its hips, or its shoulders, are nowhere near the ground.
func _upright() -> bool:
	return maxf(body.at_bone("Hips").y, body.at_bone("Neck").y) - position.y > 0.42 * size

# The death clip has played: leave the body to the gore layer (lying already) and go.
func _settle() -> void:
	if anim:
		anim.advance(anim_debt)
		# Whatever cut its fall short, nothing dead is left on its feet.
		if _upright() and clip_of("death") != "":
			anim.play(clip_of("death"))
			anim.seek(clip_length("death"), true)
		# The big ones end with their heads through the floor.
		var sunk := position.y - body.at_bone("Neck").y
		if sunk > 0.0 and is_instance_valid(model):
			# Inside the model: the gore layer puts the model itself on the ground.
			for part in model.get_children():
				if part is Node3D: part.global_position.y += minf(sunk, 0.4)
		anim.pause()
	var gore = director.game.riding.gore if director.game.riding else null
	if kind.get("bursts", false):
		director.burst(self)
		for zone in ["larm", "rarm", "lleg", "rleg", "head"]:
			body.sever(zone, Vector3(randf_range(-5, 5), randf_range(4, 8), randf_range(-5, 5)))
	elif gore and gore.persistent and position.y > director.game.void_y and is_instance_valid(model):
		model.reparent(gore)
		gore.corpses.append({"body": model, "age": 0.0, "floor": position.y, "lying": true})
		director.keep_corpse(model)
	model = null

# ---------------------------------------------------------------- animation

func animate(dt: float) -> void:
	if anim == null: return
	if not alive:
		_advance(dt)
		return
	match state:
		"ATTACK":
			var a := swing()
			_play(a.clip, float(a.rate), 0.12)
		"STAGGER", "FALL": pass
		"RISE": pass
		"CLIMB": _play("lurch_b" if clip_of("lurch_b") != "" else kind.move[0][1], 1.6, 0.2)
		"SCREAM": _play(kind.get("scream", "idle"), 1.1, 0.15)
		_: _walk()
	_advance(maxf(0.0, dt - posed))
	posed = 0.0

func _walk() -> void:
	var flat := seen_speed
	var rows: Array = kind.move
	if body.has(Anatomy.LAME) and not kind.get("low", false): rows = LIMP
	if flat < 0.12:
		gait = -1
		_play(kind.idle, float(kind.get("idle_rate", 1.0)), 0.3)
		return
	# The fastest row this speed has reached, with a little hysteresis so a gait does not flicker.
	var pick := 0
	for i in rows.size():
		var floor_speed: float = rows[i][0]
		if gait == i:
			floor_speed *= 0.85
		if flat >= floor_speed:
			pick = i
	gait = pick
	var key: String = rows[pick][1]
	var natural: float = float(speeds.get(key, 0.0)) * size
	var rate := 1.0
	if natural > 0.01:
		# The stride decides the rate; the only limit is the cadence it gives. Several of these clips
		# were animated in slow motion (a four-second walk cycle), so the limit is on the cycle that
		# results, never a fixed multiple: no stride faster than CYCLE.x nor slower than CYCLE.y.
		var length := clip_length(key)
		var lo := maxf(Kinds.RATE.x, length / Kinds.CYCLE.y) if length > 0.0 else Kinds.RATE.x
		var hi := minf(Kinds.RATE.y, length / Kinds.CYCLE.x) if length > 0.0 else Kinds.RATE.y
		rate = clampf(flat / natural, lo, maxf(lo, hi))
	_play(key, rate, 0.3)

# How it hits with what it has left.
func swing() -> Dictionary:
	var a: Dictionary = kind.attack
	if kind.get("low", false) or a.clip == "headbutt" or body.arms() == 2: return a
	a = a.duplicate()
	if body.arms() == 1: a.damage = roundi(float(a.damage) * 0.7)
	else:
		a.merge({"clip": "headbutt", "at": 0.42, "damage": roundi(float(a.damage) * 0.6), "reach": 1.45}, true)
	return a

# ---------------------------------------------------------------- the step

# Between its turns to think and collide, a zombie further off simply keeps going the way it was.
func coast(dt: float) -> void:
	idle_since += dt
	if state == "DORMANT": return
	position += Vector3(velocity.x, 0.0, velocity.z) * dt
	if far < 24.0 and anim: _advance(dt)

func step(dt: float) -> void:
	posed = idle_since if far < 24.0 else 0.0
	idle_since = 0.0
	if not alive:
		animate(dt)
		if corpse_left > 0.0:
			corpse_left -= dt
			if corpse_left <= 0.0:
				_settle()
		return
	idle_left -= dt
	if idle_left <= 0.0 and state != "DORMANT": _call()
	_bleed()
	var mp = director.game.mp
	if not mp.authority():
		var from := position
		position = position.lerp(net, minf(1.0, dt * 12.0))
		_measure(from, dt)
		_mirror_state(dt)
		animate(dt)
		return
	if crawl_left > 0.0:
		crawl_left = maxf(0.0, crawl_left - dt)
		if crawl_left == 0.0: end_spill()
	wait -= dt
	memory -= dt
	think -= dt
	hurt_left -= dt
	node_wait -= dt
	if hurt_left <= 0.0:
		hurt_sum = 0.0
	if kind.get("fire", false):
		fire_left -= dt
		if fire_left <= 0.0:
			fire_left = 2.0
			director.game.burning.ignite(self, 0, 3.0)
	if state == "DORMANT" and think > 0.0 and is_on_floor():
		if far < 60.0: animate(dt)
		return
	if state == "CLIMB":
		_climb(dt)
		return
	var speed := 0.0
	match state:
		"ATTACK":
			speed = _attack(dt)
		"FALL":
			windup -= dt
			if windup <= 1.0:
				state = "RISE"
				# Up the way it went down.
				if anim and clip_of("death") != "":
					clip = clip_of("death")
					anim.play(clip, 0.1, -1.0, true)
					anim.seek(anim.get_animation(clip).length * 0.75, true)
					anim.speed_scale = 1.5
				windup = clip_length("death") * 0.75 / 1.5
		"STAGGER", "RISE", "SCREAM":
			windup -= dt
			if windup <= 0.0:
				state = "CHASE" if memory > 0.0 else "INVESTIGATE"
				think = 0.0
		_:
			if think <= 0.0:
				_decide()
			speed = _pace()
			if state == "CLIMB": return
	var from := position
	var dir := next - position
	dir.y = 0.0
	var want := Vector3.ZERO
	if speed > 0.0 and dir.length() > 0.25:
		want = dir.normalized()
		if dodge > 0.0:
			dodge -= dt
			want = want.rotated(Vector3.UP, 1.25 * side)
		elif kind.has("weave") and dir.length() > 3.0:
			want = want.rotated(Vector3.UP, sin(director.elapsed * 2.3 + number) * 0.75 * float(kind.weave))
		elif speed < 2.0:
			want = want.rotated(Vector3.UP, sin(director.elapsed * 0.9 + number * 1.7) * 0.22)
		want *= speed
	if speed > 0.0:
		want += director.separation(self) * minf(speed, 1.2)
	# Momentum: a zombie leans into a change of pace rather than snapping to it.
	var flat := Vector3(velocity.x, 0, velocity.z)
	var accel := 3.0 if speed < 2.0 else 9.0
	flat = flat.move_toward(Vector3(want.x, 0, want.z), accel * dt * maxf(1.0, flat.length()))
	if flat.length() > 0.08:
		var face := atan2(-flat.x, -flat.z)
		rotation.y = rotate_toward(rotation.y, face, TURN * (1.6 if speed > 3.0 else 1.0) * dt)
	elif state == "ATTACK" or state == "CHASE":
		var look := goal - position
		if look.length() > 0.2:
			rotation.y = rotate_toward(rotation.y, atan2(-look.x, -look.z), TURN * dt)
	velocity = Vector3(flat.x, velocity.y - 19.0 * dt, flat.z)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = -1.0
	move_and_slide()
	if is_on_floor():
		if fall_start - position.y > 3.5: _land(fall_start - position.y)
		fall_start = -INF
		if not alive: return
	elif velocity.y < 0.0:
		fall_start = maxf(fall_start, from.y)
	_measure(from, get_physics_process_delta_time())
	_feel_round(dt, speed, dir)
	if not director.game.sky_world and position.y < director.game.void_y:
		if origin == "wave": director.recover(self)
		else: die()
		return
	animate(dt)

func _land(drop: float) -> void:
	var heavy := kind_name in ["brute", "bloater", "giant"]
	var nimble := kind_name in ["kid", "runner", "hog_feral"]
	var harm := (drop - 3.5) * (1.5 if nimble else 3.0 if heavy else 5.0)
	health -= harm
	if health <= 0.0:
		die()
	elif not nimble and not kind.get("low", false) and (heavy or health < max_health * 0.68 or drop > 6.0):
		start_spill()
	elif not nimble and not busy():
		state = "STAGGER"
		windup = 0.35
		think = 0.0

func start_spill() -> void:
	if kind.get("low", false) or clip_of("crawl") == "": return
	standing_kind = kind
	standing_speed = cruise
	_drop_to_crawl()
	windup = 0.35
	crawl_left = 2.65

func end_spill() -> void:
	crawl_left = 0.0
	if standing_kind.is_empty() or body.legs() < 2: return
	kind = standing_kind
	standing_kind = {}
	cruise = standing_speed
	hull.collision_layer = 0
	hull.queue_free()
	hull = null
	collision_layer = 1 << 11
	_fit_hull()
	gait = -1
	think = 0.0

# Pressed against something: up it if it is low enough, otherwise round one side, then the other.
func _feel_round(dt: float, speed: float, dir: Vector3) -> void:
	if speed <= 0.0 or dir.length() < 0.6 or seen_speed > speed * 0.35:
		blocked = maxf(0.0, blocked - dt * 2.0)
		return
	blocked += dt
	if blocked < 0.45 or dodge > 0.0: return
	if try_climb(dir.normalized(), 1.35): return
	side = -side
	dodge = 0.5 + 0.35 * minf(3.0, blocked)
	node_wait = 0.0

# Onto a ledge ahead no higher than `most`. True when it has started.
func try_climb(way: Vector3, most: float) -> bool:
	if kind.get("low", false) and most > 1.0: most = 0.7
	var space := get_world_3d().direct_space_state
	var out: Vector3 = way * (float(kind.radius) + 0.6)
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(position + out + Vector3.UP * (most + 0.6), position + out + Vector3.UP * 0.25, 1))
	if top.is_empty() or top.normal.y < 0.7: return false
	var up: float = top.position.y - position.y
	if up < 0.3 or up > most: return false
	var room := PhysicsShapeQueryParameters3D.new()
	# The ball is shared, not allocated per probe: every wedged actor used to
	# mint a fresh SphereShape3D each time it looked for a ledge to climb.
	var radius: float = float(kind.radius) * 0.9
	var ball: SphereShape3D = _climb_balls.get(radius)
	if ball == null:
		ball = SphereShape3D.new()
		ball.radius = radius
		_climb_balls[radius] = ball
	room.shape = ball
	room.transform.origin = top.position + Vector3.UP * (ball.radius + 0.15)
	room.collision_mask = 1
	if not space.intersect_shape(room, 1).is_empty(): return false
	# Nothing over its head on the way up.
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(position + Vector3.UP, position + Vector3.UP * (up + 1.2), 1)).is_empty(): return false
	climb_from = position
	climb_to = top.position + Vector3.UP * 0.04
	climb_t = 0.0
	state = "CLIMB"
	blocked = 0.0
	rotation.y = atan2(-way.x, -way.z)
	return true

func _climb(dt: float) -> void:
	var up := maxf(0.4, climb_to.y - climb_from.y)
	climb_t += dt * (2.6 if kind.has("climb") else 1.25) / up
	var rise := smoothstep(0.0, 0.8, climb_t)
	var over := smoothstep(0.65, 1.0, climb_t)
	position = Vector3(lerpf(climb_from.x, climb_to.x, over), lerpf(climb_from.y, climb_to.y, rise), lerpf(climb_from.z, climb_to.z, over))
	velocity = Vector3.ZERO
	seen_speed = 0.6
	animate(dt)
	if climb_t >= 1.0:
		position = climb_to
		state = "CHASE"
		think = 0.0
		node_wait = 0.0

func _bleed() -> void:
	if trail <= 0.0 or position.distance_to(last_drip) < 0.55: return
	trail -= position.distance_to(last_drip)
	last_drip = position
	if far < 50.0 and director.game.riding and director.game.riding.gore:
		director.game.riding.gore.drip(position + Vector3.UP * 0.6, 0.55 if kind.get("low", false) else 0.3)

func _measure(from: Vector3, dt: float) -> void:
	var moved := position - from
	moved.y = 0.0
	var now := moved.length() / maxf(dt, 0.0001)
	seen_speed = lerpf(seen_speed, now, minf(1.0, dt * 8.0))

# On a client the host's state names the clip; its position eases in, and the legs follow the motion.
func _mirror_state(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam: far = position.distance_to(cam.global_position)
	if state == "ATTACK":
		windup -= dt
		var a := swing()
		if clip != clip_of(a.clip):
			_play(a.clip, float(a.rate), 0.1, true)
	elif state == "STAGGER" and kind.hit != "" and clip != clip_of(kind.hit):
		_play(kind.hit, 1.6, 0.08, true)
	elif state == "FALL" and clip != clip_of("death"):
		_play("death", 1.8, 0.1, true)
	elif state == "RISE" and clip == clip_of("death") and anim.speed_scale > 0.0 and anim.get_playing_speed() > 0.0:
		anim.play(clip, 0.1, -1.0, true)
		anim.speed_scale = 1.5

# What the host says has been shot off it.
func mirror_body(mask: int) -> void:
	if mask == body.lost: 
		fresh = false
		return
	body.match_mask(mask, fresh)
	fresh = false
	if body.legs() < 2 and not kind.get("low", false): _drop_to_crawl()

func _decide() -> void:
	think = (0.2 if far < 30.0 else 0.45) + (number % 7) * 0.025
	var cam := get_viewport().get_camera_3d()
	if cam: far = position.distance_to(cam.global_position)
	if state == "DORMANT":
		# Asleep on its feet. Only something close, or a noise (hear), wakes it.
		think = 0.6 + (number % 5) * 0.1
		var close = director.prey(self)
		if close != null and position.distance_to(close.global_position) < 9.0 and director.line(position, close.global_position):
			say(kind.get("voice", "chase"), 0.6, 1.0)
			goal = close.global_position
			memory = 8.0
			state = "CHASE"
		next = position
		return
	var target = director.prey(self)
	if target != null:
		var gap: float = director.gap_to(self, target)
		goal = target.global_position
		memory = 9.0
		searching = 3
		if state != "CHASE":
			director.found(self, goal)
			if kind.has("scream") and not screamed and gap > 7.0 and gap < 40.0:
				# A runner sees you and screams before it comes: the telegraph.
				screamed = true
				state = "SCREAM"
				windup = minf(1.4, clip_length(kind.scream) / 1.1 * 0.6)
				director.screamed(self)
				return
		state = "CHASE"
		if gap < best_gap - 0.5:
			best_gap = gap
			progress = 0.0
		var a := swing()
		var rise: float = target.global_position.y - position.y
		if wait <= 0.0 and gap < float(a.reach) and absf(rise) < 1.7:
			victim = director.victim_id(target)
			_begin_attack()
			return
		# You are up there and it is under you: a wretch goes up the wall, the rest need a crowd to climb.
		if rise > 1.4 and Vector2(goal.x - position.x, goal.z - position.z).length() < 4.0:
			var most := float(kind.get("climb", 0.0))
			if most == 0.0 and director.crowd_round(self) >= 4: most = 3.6
			var way := goal - position
			way.y = 0.0
			if most > 0.0 and way.length() > 0.2 and try_climb(way.normalized(), minf(most, rise + 0.8)): return
	elif state == "CHASE" or state == "INVESTIGATE":
		var near := Vector2(goal.x - position.x, goal.z - position.z).length() < 1.6
		if near and searching > 0:
			# Nobody here. Look about before giving up.
			searching -= 1
			state = "INVESTIGATE"
			goal = director.look_about(self)
		elif near or memory <= 0.0 or blocked > 4.0:
			state = "WANDER"
			best_gap = INF
			goal = director.wander_goal(self)
			memory = 0.0
	if state == "WANDER" and origin == "wave" and memory <= 0.0:
		# The wave knows roughly where you are.
		goal = director.rumour(self)
		memory = 10.0
		searching = 1
		state = "INVESTIGATE"
	elif state == "WANDER" and (position.distance_to(goal) < 1.8 or blocked > 3.0):
		goal = director.wander_goal(self)
	stumble -= think
	if stumble <= 0.0 and not kind.get("low", false) and seen_speed > 0.4:
		stumble = randf_range(25.0, 70.0)
		if randf() < 0.3 and kind_name not in ["brute", "bloater", "giant"]: knock_down()
		elif clip_of(kind.hit) != "":
			state = "STAGGER"
			windup = 0.45
			_play(kind.hit, 1.3, 0.1, true)
		return
	if state == "CHASE" or state == "INVESTIGATE":
		if fall_start > -INF and next.y < position.y - 1.0: return
		var landing := Pursuit.drop_point(self, goal, maxf(director.game.void_y, director.game.arena_info.get("toxic_y", -INF)))
		if landing.is_finite():
			next = landing
			return
		if crawl_left <= 0 and target is CharacterBody3D and absf(goal.y - position.y) < 1.5:
			var flank := Pursuit.intercept(position, goal, target.velocity, number % 5 - 2)
			if flank != goal and director.clear_walk(position, flank):
				next = flank
				return
	next = director.way_for(self, goal, target)

func _pace() -> float:
	var pace := 0.0
	match state:
		"DORMANT":
			return 0.0
		"WANDER":
			pace = float(kind.wander)
		"INVESTIGATE":
			pace = cruise * (0.72 if cruise > 2.0 else 0.95)
		_:
			pace = cruise * director.pace_scale()
			# A crawler closes the last few metres in a scrabbling rush.
			if kind.has("lunge") and position.distance_to(goal) < 6.0:
				pace = float(kind.lunge)
	if body.legs() == 0: pace *= 0.6
	elif body.has(Anatomy.LAME) and not kind.get("low", false): pace = minf(pace * 0.6, 1.4)
	return pace

func _begin_attack() -> void:
	var a := swing()
	state = "ATTACK"
	struck = false
	var length := clip_length(a.clip)
	if length <= 0.0:
		length = 1.0
	windup = length * float(a.get("span", 1.0)) / float(a.rate)
	_play(a.clip, float(a.rate), 0.1, true)
	say("attack", 0.45, 0.9)

func _attack(dt: float) -> float:
	var a := swing()
	var length := clip_length(a.clip)
	if length <= 0.0:
		length = 1.0
	var total := length * float(a.get("span", 1.0)) / float(a.rate)
	windup -= dt
	var into := total - windup
	# The blow lands on the frame the clip swings through, not when the attack starts.
	if not struck and into >= float(a.at) * length / float(a.rate):
		struck = true
		director.bite(self, victim, int(round(float(a.damage) * director.harm_scale())), float(a.get("shove", 0.0)))
	if windup <= 0.0:
		wait = float(a.rest)
		state = "CHASE"
		think = 0.0
	# A runner carries on into its swing; everyone else plants.
	return 1.2 if kind_name in ["runner", "wretch"] and not struck else 0.0

func code() -> int:
	return STATES.find(state)
