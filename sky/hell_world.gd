extends "res://sky/base.gd"
# Crawling Out of Hell: a separate mode that starts at the bottom of the Depths (platform -1000, the
# Furnace Throne). It reuses the Depths layer (sky/depths.gd) for its dark, its fire and the throne,
# with the descent already open, and adds an authored level (sky/hell_level.gd), deliberate enemy
# encounters and a guardian (sky/hell_campaign.gd). No grapple until platform zero.
#
# Built: the start, four ways out of it (a tunnel and bone chamber, a chain to an elite's island, a
# drowned chamber, the guardian's domain), enemies, rewards, the guardian (the Archfiend), and the
# ascent that rises when it dies (a 40-step spiral, 82 m).
# Not built: the climb on from the top of that spiral, platform zero and the grapple unlock, the
# rest of the campaign. See OPEN_WORLD_DESIGN.md.

const Campaign = preload("res://sky/hell_campaign.gd")
const Level = preload("res://sky/hell_level.gd")
const Weather = preload("res://sky/hell_weather.gd")
const Castles = preload("res://sky/hell_castles.gd")

var campaign
var level
var weather
var horizon

# Only on your own: the enemies and pickups are not shared, so a room is not offered this.
func hostile() -> bool:
	return is_instance_valid(game) and not game.mp.connected()

func uses_space() -> bool:
	return false

func uses_paths() -> bool:
	return false

func region_name() -> String:
	return depths.region_name(game.player.global_position) if is_instance_valid(game.player) else ""

func setup(owner_game) -> Dictionary:
	# The base leaves the moon at the origin, which here is platform 0: a bowl 140 m deep under it.
	# Hang it where the city does, far above everything this mode uses.
	moon = Vector3(home.x, 1480, home.z)
	var info: Dictionary = super.setup(owner_game)
	# The way down is not part of this mode: everything below ground is already open.
	depths.opened = true
	depths.zero_altars.visible = true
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
	# The head is not seen until the guardian's side of the level: out of the draw list until then.
	depths.sections.erase(depths.throne_section)
	depths.throne_section[0].visible = false
	# The ring of columns that walled the fire in is not part of this mode: the horizon is the ruined
	# civilisation's (sky/hell_castles.gd), and the fire runs out to it.
	depths.sections.erase(depths.pillars_section)
	depths.pillars_section[0].visible = false
	depths.lake.scale = Vector3(3.2, 1.0, 3.2)
	depths.hell_axis = PackedVector3Array([level.ascent[-1].top, depths.zero])
	campaign = Campaign.new()
	campaign.setup(self, level)
	weather = Weather.new()
	weather.setup(self)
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

func _process(delta: float) -> void:
	super._process(delta)
	if campaign:
		campaign.tick(delta)
	if weather:
		weather.tick(delta)
