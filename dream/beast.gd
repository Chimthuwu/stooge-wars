extends CharacterBody3D
# Something that lives on one patch of ground: it wanders, notices you, chases and bites, and never leaves.
# What it IS depends on the biome. A raptor is a raptor at home and in the jungle; in the horror it is one
# of the dead, on the ice a boar, in the bad trip an insect as tall as you. Each machine in a room runs its
# own; bites are yours alone.

const HogModel := preload("res://hog_model.gd")
const Dino := preload("res://dream/dino_model.gd")
const Rigs := preload("res://sky/hell_beasts.gd")
const Zombies := preload("res://zombie/kinds.gd")

# look, scale, middle height, half width, speed, sees, bites from, hp, bite
const KINDS := {
	"raptor": ["dino", 1.35, 1.3, 0.6, 9.0, 32.0, 2.9, 95, 14],
	"trex": ["dino", 1.0, 3.2, 1.4, 7.0, 40.0, 6.6, 700, 38],
	"trike": ["triceratops", 1.15, 1.6, 1.2, 6.5, 11.0, 4.6, 420, 26],
	"grazer": ["parasaurolophus", 1.05, 1.9, 0.9, 4.5, 0.0, 0.0, 240, 0],
	"hog": ["hog", 1.0, 1.3, 0.6, 8.0, 24.0, 2.3, 110, 15],
	"boar": ["hog", 1.35, 1.75, 0.8, 9.0, 26.0, 2.8, 150, 18],
	"dead": ["zombie", 1.0, 1.0, 0.42, 4.6, 34.0, 2.0, 70, 14],
	"drowned": ["zombie", 1.05, 1.0, 0.42, 3.2, 26.0, 2.1, 90, 16],
	"giant": ["zombie", 1.95, 1.9, 0.8, 3.4, 40.0, 3.9, 620, 42],
	"mantis": ["rig", 1.25, 1.1, 0.7, 7.5, 28.0, 2.8, 130, 17],
	"centipede": ["rig", 1.5, 0.7, 0.7, 7.0, 24.0, 2.6, 160, 14],
	"harvestman": ["rig", 1.5, 1.2, 0.8, 5.5, 24.0, 3.0, 150, 16],
	"queen": ["rig", 2.6, 2.4, 1.3, 5.4, 36.0, 4.6, 560, 34],
	"cultist": ["rig", 1.05, 1.0, 0.5, 3.4, 28.0, 2.4, 140, 20],
}
# What each becomes, by biome. "folk" are the people of the place: every one of them, or one in so many.
const FORMS := {
	1: {"hog": "raptor", "folk": "raptor", "one in": 3},
	2: {"raptor": "mantis", "trex": "queen", "trike": "harvestman", "grazer": "centipede", "hog": "centipede"},
	3: {"raptor": "centipede", "trex": "queen", "trike": "harvestman", "grazer": "cultist", "hog": "cultist", "folk": "cultist", "one in": 5},
	4: {"raptor": "drowned", "trex": "giant", "trike": "giant", "grazer": "drowned", "hog": "drowned", "folk": "drowned", "one in": 3},
	5: {"raptor": "boar", "trex": "giant", "trike": "boar", "grazer": "boar", "hog": "boar", "folk": "boar", "one in": 5},
	6: {"raptor": "mantis", "trex": "queen", "trike": "centipede", "grazer": "harvestman", "hog": "centipede", "folk": "mantis", "one in": 4},
	7: {"raptor": "hog", "trex": "giant", "trike": "hog", "grazer": "hog"},
	8: {"raptor": "dead", "trex": "giant", "trike": "centipede", "grazer": "cultist", "hog": "hog", "folk": "dead", "one in": 1},
}
# The new skin's coat, for the biomes that put one on what is not theirs by nature.
const COATED := [2, 3, 4, 5, 7]
const RIG := {"queen": "mantis"}   # one body can be more than one creature

var game
var spec: Array
var born := ""                   # what it is when nothing is wrong
var kind := ""
var biome := 0
var home := Vector3.ZERO
var spots: Array = []
var ground := 30.0
var goal := Vector3.ZERO
var health := 100.0
var alive := true
var anger := 0.0
var bite := 0.0
var think := 0.0
var gone := 0.0
var gait := 0.0
var age := 0.0
var last_at := Vector3.ZERO
var model: Node3D
var parts := {}                  # a rig's joints
var clips := {}
var anim: AnimationPlayer
var hull: CollisionShape3D
var rng := RandomNumberGenerator.new()

static func form_of(which: String, fate: int) -> String:
	return String((FORMS.get(fate, {}) as Dictionary).get(which, which))

func setup(owner_game, which: String, at: Vector3, places: Array, radius: float) -> void:
	game = owner_game
	born = which
	home = at
	spots = places
	ground = radius
	goal = at
	rng.seed = hash([which, at.round()])
	age = rng.randf() * 9.0
	position = at + Vector3.UP * 0.4
	last_at = position
	collision_layer = 1 << 11
	collision_mask = 1
	hull = CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	add_child(hull)
	become(which)

# The same animal in another body: hurt as much as it was, standing where it stood.
func turn(fate: int, coat: Material) -> void:
	biome = fate
	var next := form_of(born, fate)
	if next != kind: become(next)
	if spec[0] == "rig":
		Rigs.dress(parts, fate)          # its own coat of that biome, instead of paint over the top
		return
	for mesh in model.find_children("*", "MeshInstance3D", true, false): mesh.material_overlay = coat if fate in COATED else null

func become(which: String) -> void:
	var left := health / float(spec[7]) if spec else 1.0
	kind = which
	spec = KINDS[which]
	health = float(spec[7]) * left
	hull.shape.size = Vector3(spec[3] * 2.0, spec[2] * 1.5, spec[3] * 2.4)
	hull.position.y = spec[2] * 0.75 + 0.1
	if model: model.queue_free()
	anim = null
	clips = {}
	parts = {}
	match spec[0]:
		"dino":
			model = Dino.new()
			add_child(model)
			model.setup(which)
			model.scale = Vector3.ONE * float(spec[1]) * rng.randf_range(0.92, 1.1)
		"hog":
			model = HogModel.new()
			model.set("variant", HogModel.TUSKER if which == "boar" else [HogModel.ROTBACK, HogModel.WRONG, 0, HogModel.TUSKER][rng.randi() % 4])
			model.scale = Vector3.ONE * float(spec[1])
			add_child(model)
		"zombie":
			var cast: Array = Zombies.BRUTES if which == "giant" else (Zombies.WASTED if which == "drowned" else Zombies.SHAMBLERS)
			model = load(Zombies.scene_of(cast[rng.randi() % cast.size()])).instantiate()
			model.scale = Vector3.ONE * float(spec[1]) * rng.randf_range(0.95, 1.06)
			add_child(model)
			if model.has_meta("motion"): clips = model.get_meta("motion").get("clips", {})
			anim = model.find_children("*", "AnimationPlayer", true, false)[0]
			for key in ["idle", "run", "walk", "stride", "lurch"]:
				if clips.has(key) and anim.has_animation(clips[key]): anim.get_animation(clips[key]).loop_mode = Animation.LOOP_LINEAR
			for mesh in model.find_children("*", "MeshInstance3D", true, false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"rig":
			model = Node3D.new()
			var body: Node3D = Rigs.build(RIG.get(which, which), parts)
			model.add_child(body)
			model.scale = Vector3.ONE * float(spec[1])
			# They are built about their middle: stood on their feet.
			body.position.y = 0.0
			var low := INF
			var top := -INF
			for mesh: MeshInstance3D in [body] + body.find_children("*", "MeshInstance3D", true, false):
				var up := Transform3D()
				var node: Node3D = mesh
				while node != model:
					up = node.transform * up
					node = node.get_parent()
				var name_ := String(mesh.name)
				if name_ == "thread" or mesh.mesh == null: continue
				var box: AABB = up * mesh.mesh.get_aabb()
				low = minf(low, box.position.y)
				top = maxf(top, box.end.y)
			# What you see is what you can hit: these stand far taller than their middle says.
			if low < INF:
				hull.shape.size.y = maxf(hull.shape.size.y, (top - low) * float(spec[1]) - 0.1)
				hull.position.y = hull.shape.size.y * 0.5 + 0.1
			if parts.has("thread"): parts.thread.visible = false
			var lift := Node3D.new()
			model.remove_child(body)
			model.add_child(lift)
			lift.add_child(body)
			lift.position.y = -low if low < INF else 0.0
			add_child(model)
		_:
			model = load("res://jurassic/" + spec[0] + ".glb").instantiate()
			model.scale = Vector3.ONE * float(spec[1])
			add_child(model)
			anim = model.find_children("*", "AnimationPlayer", true, false)[0]
			clips = {"idle": "Idle", "run": "Run", "walk": "Walk", "attack": "Attack", "death": "Death"}
			for clip in anim.get_animation_list():
				if not clip in ["Death", "Attack"]: anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			for mesh in model.find_children("*", "MeshInstance3D", true, false): mesh.visibility_range_end = 320.0
	_play("idle")

# On its feet again, somewhere else (the hordes of dream/foes.gd).
func rouse(at: Vector3) -> void:
	position = at
	last_at = at
	velocity = Vector3.ZERO
	health = float(spec[7])
	alive = true
	anger = 0.0
	bite = 0.0
	gone = 0.0
	think = 0.0
	collision_layer = 1 << 11
	reset_physics_interpolation()
	_play("idle")

func _play(key: String, rate := 1.0) -> void:
	if anim == null: return
	var clip: String = clips.get(key, "")
	if clip == "" or not anim.has_animation(clip): return
	if anim.current_animation != clip: anim.play(clip, 0.2)
	anim.speed_scale = rate

func civilian_hurt(amount: int, _origin: Vector3, _head := false) -> void:
	if not alive: return
	anger = 12.0
	health -= amount
	if model.has_method("flinch"): model.flinch()
	if health > 0.0: return
	alive = false
	gone = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	if model.has_method("die"): model.die()
	_play("death")

var skipped := randi() % 3
func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player): return
	var to: Vector3 = game.player.global_position - global_position
	var far := to.length()
	if not alive:
		gone += delta
		if not parts.is_empty(): Rigs.collapse(RIG.get(kind, kind), parts, minf(1.0, gone * 1.4))
		if gone > 6.0: visible = false
		if gone > 70.0 and far > 90.0 and not has_meta("horde"):
			alive = true
			visible = true
			position = home + Vector3.UP * 0.4
			collision_layer = 1 << 11
			spec = []
			become(kind)
		return
	# One you cannot make out costs nothing: its bones stop and it is not drawn.
	var asleep := far > 135.0
	if model.visible == asleep:
		model.visible = not asleep
		model.process_mode = Node.PROCESS_MODE_DISABLED if asleep else Node.PROCESS_MODE_INHERIT
	if asleep: return
	# Out of reach and not after you: one tick in three.
	if far > 32.0 and anger <= 0.0 and is_on_floor():
		skipped += 1
		if skipped % 3: return
		delta *= 3.0
	age += delta
	anger = maxf(0.0, anger - delta)
	bite = maxf(0.0, bite - delta)
	think -= delta
	var hunting: bool = spec[8] > 0 and game.game_state == "playing" and absf(to.y) < 7.0 and (far < spec[5] or anger > 0.0) \
		and Vector2(game.player.global_position.x - home.x, game.player.global_position.z - home.z).length() < ground * 1.3
	if hunting: goal = game.player.global_position
	elif think <= 0.0:
		think = rng.randf_range(3.0, 9.0)
		goal = spots[rng.randi() % spots.size()] if not spots.is_empty() else home
	var way := Vector3(goal.x - position.x, 0, goal.z - position.z)
	var speed := 0.0
	if hunting and far < float(spec[6]) + 0.6:
		if bite <= 0.0:
			bite = 1.5
			_play("attack", 1.4)
			if model.has_method("toss"): model.toss()
			if model.has_method("bite"): model.bite()
			game._player_damage(spec[8], global_position, true)
			game.player.velocity += to.normalized() * Vector3(9, 0, 9) + Vector3.UP * 4.0
	elif way.length() > 1.6:
		speed = spec[4] if hunting else spec[4] * 0.3
	if speed > 0.0:
		var ahead := position + way.normalized() * (float(spec[3]) + 1.4)
		# Not over an edge.
		var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 1.5, ahead + Vector3.DOWN * 3.0, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			speed = 0.0
			think = 0.0
	var run := way.normalized() * speed
	velocity.x = move_toward(velocity.x, run.x, delta * 30.0)
	velocity.z = move_toward(velocity.z, run.z, delta * 30.0)
	velocity.y = -1.0 if is_on_floor() else velocity.y - 30.0 * delta
	if way.length() > 0.8: rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z) if spec[0] in ["hog", "rig"] else atan2(way.x, way.z), minf(1.0, delta * 4.0))
	move_and_slide()
	if position.y < home.y - 7.0:          # through the paving: it finds its own way back
		position = home + Vector3.UP * 0.4
		velocity = Vector3.ZERO
	if not parts.is_empty() and far < 90.0:
		var walked := Vector2(position.x - last_at.x, position.z - last_at.z).length() / float(spec[1])
		gait += walked * 2.3
		Rigs.animate(RIG.get(kind, kind), parts, gait, clampf(walked / maxf(delta, 0.001) / 6.0, 0.0, 1.0), clampf(1.0 - bite, 0.0, 1.0) * float(hunting and far < 6.0), clampf((bite - 1.1) * 2.5, 0.0, 1.0), age, 0.0)
	last_at = position
	if bite < 0.8:
		if speed <= 0.0: _play("idle")
		elif spec[0] == "zombie": _play("run" if hunting and kind == "dead" else ("lurch" if clips.has("lurch") else "walk"), 1.0 if hunting else 0.8)
		else: _play("run" if hunting else "walk", 1.2)
