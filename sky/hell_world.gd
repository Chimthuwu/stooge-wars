extends "res://sky/base.gd"
# Crawling Out of Hell: a separate mode that starts at the bottom of the Depths (platform -1000, the
# Furnace Throne) with no way to look like the city above. It reuses the Depths layer (sky/depths.gd) for
# its ground, its fire and its caverns, with the descent already open, and changes only what the mode
# needs: where you start, no grapple until platform 0 (sky/hell_campaign.gd), nothing of the city.
#
# This is the first slice. What is here: the mode, the spawn on the throne platform, the grapple lock.
# What is not yet: authored chambers, enemies, the guardian, the rising platforms, the unlock at
# platform 0. See OPEN_WORLD_DESIGN.md.

const Campaign = preload("res://sky/hell_campaign.gd")

var campaign

func hostile() -> bool:
	return false   # no enemies yet: they go in deliberate encounter spaces

func uses_space() -> bool:
	return false

func uses_paths() -> bool:
	return false

func region_name() -> String:
	return depths.region_name(game.player.global_position) if is_instance_valid(game.player) else ""

func setup(owner_game) -> Dictionary:
	var info: Dictionary = super.setup(owner_game)
	# The way down is not part of this mode: everything below ground is already open.
	depths.opened = true
	depths.zero_altars.visible = true
	# Only the throne platform exists at the start; the rest of the last stretch stays hidden and
	# without collision until the campaign raises it.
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
	campaign = Campaign.new()
	campaign.setup(self)
	var spawn: Vector3 = depths.route[-1].at + Vector3(0, 1.2, 0)
	depths.hell_mode = true
	depths.hell_start = spawn + Vector3(0, 0.3, 0)
	peak = spawn.y
	info.player_spawn = spawn
	info.bot_spawn = spawn + Vector3(0, 0, -6)
	info.pickups = []
	info["grapple"] = false
	info["hell_start"] = spawn
	return info
