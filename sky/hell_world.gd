extends "res://sky/base.gd"
# Crawling Out of Hell: a separate mode that starts at the bottom of the Depths (platform -1000, the
# Furnace Throne). It reuses the Depths layer (sky/depths.gd) for its dark, its fire and the throne,
# with the descent already open, and adds an authored level (sky/hell_level.gd), deliberate enemy
# encounters and a guardian (sky/hell_campaign.gd). No grapple until platform zero.
const Campaign = preload("res://sky/hell_campaign.gd")
const Level = preload("res://sky/hell_level.gd")
const Weather = preload("res://sky/hell_weather.gd")
const Castles = preload("res://sky/hell_castles.gd")

const Psychosis = preload("res://sky/hell_psychosis.gd")
const Eyes = preload("res://sky/hell_eyes.gd")
const Watchers = preload("res://watchers.gd")
var great_eye: MeshInstance3D
var psychosis
var campaign
var level
var weather
var horizon

# Only on your own: the enemies and pickups are not shared, so a room is not offered this.
func hostile() -> bool:
	return is_instance_valid(game) and not game.mp.connected()

func uses_space() -> bool:
	return false

func look_point() -> Vector3:
	return level.at(-3,1.7,-27) if level else super.look_point()

func uses_paths() -> bool:
	return false

func region_name() -> String:
	if campaign and campaign.state < Campaign.State.REVEALED:
		return "THE UNDERCRYPT"
	return depths.region_name(game.player.global_position) if is_instance_valid(game.player) else ""

func setup(owner_game) -> Dictionary:
	# The base leaves the moon at the origin, which here is platform 0: a bowl 140 m deep under it.
	# Hang it where the city does, far above everything this mode uses.
	moon = Vector3(home.x, 1480, home.z)
	var info: Dictionary = super.setup(owner_game)
	# The way down is not part of this mode: everything below ground is already open.
	wonder.visible = false
	depths.opened = true
	depths.zero_altars.visible = false
	depths.hell_mode = true
	# Only the throne platform of the descent's last stretch exists; the rest stays hidden and solid-free.
	var last: int = depths.batches.size() - 1
	depths._build_batch(last)
	var batch: Dictionary = depths.batches[last]
	batch.node.visible = true
	for i in batch.steps.size():
		var step: Node3D = batch.steps[i]
		if i == batch.steps.size() - 1:
			depths._set_collisions_enabled(step, true)
		else:
			step.visible = false
	depths.altars.clear()   # "the way up" light would carry you out of hell
	var throne: Vector3 = depths.route[-1].at
	level = Level.new()
	level.build(self, throne)
	# The ruined civilisation on the horizon, standing in the fire: far out, so the level is not in it.
	horizon = Castles.build(throne, depths.LAKE)
	horizon.visible = false
	add_child(horizon)
	# The city's sky giants (an eye, whales, a serpent) roam the whole height of the world and are solid:
	# one hung in the climb's lane. Not part of this mode.
	if critters:
		for giant in critters.get_children():
			if giant is AnimatableBody3D:
				giant.collision_layer = 0
				giant.collision_mask = 0
				giant.visible = false
		if critters.serpent:
			critters.serpent.visible = false
		# The regular sky update shows this list again near platform zero.
		critters.giants.clear()
		critters.set_physics_process(false)
	# The head is not seen until the guardian's side of the level: out of the draw list until then.
	depths.sections.erase(depths.throne_section)
	depths.throne_section[0].visible = false
	# The ring of columns that walled the fire in is not part of this mode: the horizon is the ruined
	# civilisation's (sky/hell_castles.gd), and the fire runs out to it.
	depths.sections.erase(depths.pillars_section)
	depths.pillars_section[0].visible = false
	depths.lake.scale = Vector3(3.2, 1.0, 3.2)
	# Not fire down there: black water, and eyes opening in it.
	depths.lake.material_override = Eyes.mire()
	for spark in depths.embers.find_children("*", "GeometryInstance3D", true, false):
		spark.transparency = 1.0
	# What looks down on the climb, once it is seen.
	great_eye = Eyes.eye(150.0, Color(0.45, 0.95, 0.78), 0.0)
	great_eye.position = Vector3(throne.x - 260.0, throne.y + 190.0, throne.z + 560.0)
	great_eye.visible = false
	add_child(great_eye)
	depths.hell_axis = PackedVector3Array([level.ascent[-1].top, depths.zero])
	campaign = Campaign.new()
	campaign.setup(self, level)
	weather = Weather.new()
	weather.setup(self)
	psychosis = Psychosis.new()
	psychosis.setup(self)
	var spawn: Vector3 = throne + Vector3(0, 1.2, 0)
	depths.hell_start = spawn + Vector3(0, 0.3, 0)
	peak = spawn.y
	info.player_spawn = spawn
	info.bot_spawn = spawn + Vector3(0, 0, -6)
	info.pickups = level.pickups.duplicate()
	info["jump_pads"] = level.pads
	info["grapple"] = false
	info["hell_start"] = spawn
	return info

func open_the_eye() -> void:
	great_eye.visible = true
	var material: ShaderMaterial = great_eye.material_override
	great_eye.create_tween().tween_method(func(value: float): material.set_shader_parameter("open", value), 0.0, 1.0, 4.0).set_trans(Tween.TRANS_SINE)
	weather.sound_at("heartbeat", great_eye.position, 6.0)

# Something got onto your face: the director shows it.
func on_your_face() -> void:
	psychosis.on_your_face()

var woke := false

# The first seconds: you come to out of the dark, not into a lit room.
func _wake() -> void:
	woke = true
	var layer := CanvasLayer.new()
	layer.layer = 80
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	add_child(layer)
	# Before you can see anything, you can see that you are seen.
	var area := get_viewport().get_visible_rect().size
	var spots := [[0.18, 0.3, 0.07], [0.78, 0.22, 0.05], [0.86, 0.66, 0.09], [0.1, 0.72, 0.06], [0.33, 0.14, 0.035], [0.66, 0.8, 0.045], [0.27, 0.55, 0.03], [0.7, 0.45, 0.03], [0.5, 0.45, 0.34]]
	for i in spots.size():
		var side: float = area.x * spots[i][2]
		var lid := Watchers.ScreenEye.new(side, Color(0.55, 0.95, 0.8) if i % 2 else Color(0.72, 0.45, 1.0))
		lid.follow = false
		lid.position = Vector2(spots[i][0], spots[i][1]) * area - Vector2(side, side) * 0.5
		lid.wait = 0.3 + i * 0.22
		lid.shut_at = 2.9
		layer.add_child(lid)
	weather.sound_at("heartbeat", game.player.global_position, 4.0)
	var fade := black.create_tween()
	fade.tween_interval(3.1)
	fade.tween_property(black, "color:a", 0.0, 2.4).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(layer.queue_free)

func _process(delta: float) -> void:
	super._process(delta)
	if not woke and game.game_state == "playing":
		_wake()
	if campaign:
		campaign.tick(delta)
	if weather:
		weather.tick(delta)
	if psychosis:
		psychosis.tick(delta)

func _blend_air(delta: float) -> void:
	super._blend_air(delta)
	if not campaign or not game.camera:
		return
	var air: Environment = game.world_environment.environment
	var crypt: bool = campaign.state < Campaign.State.REVEALED or level.indoors(game.camera.global_position)
	if crypt:
		air.ambient_light_color = Color(0.42,0.44,0.62)
		air.ambient_light_energy = 1.5
		air.fog_density = 0.009
		air.fog_light_color = Color(0.014,0.013,0.03)
		game.arena_key_light.light_energy = 0.34
	else:
		air.ambient_light_color = Color(0.37,0.38,0.56)
		air.ambient_light_energy = 1.4
		air.fog_density = 0.0012 if campaign.state == Campaign.State.REVEALED else 0.0023
		air.fog_light_color = Color(0.07,0.05,0.14)
		# The Depths' sky is a furnace; here it is a starless violet.
		air.background_mode = Environment.BG_COLOR
		air.background_color = Color(0.022, 0.014, 0.05)
		air.fog_sky_affect = 1.0
		game.camera.far = 1800
