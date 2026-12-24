extends RefCounted
# The maps the Zombie Apocalypse can be played on, by the id a room sends (`zm`). Vice District has a
# provider of its own; every other supported arena uses the shared one (zombie/profiles.gd lists them
# and says why the rest are left out).
const Profiles := preload("res://zombie/profiles.gd")
const Arena := preload("res://zombie/arena_provider.gd")
const ENTRIES := {"vice_district": preload("res://vice_zombie_provider.gd")}

static func enabled_ids() -> Array:
	return Profiles.ids()

static func supports(id: String) -> bool:
	return id in Profiles.ids()

static func provider_for(id: String):
	if ENTRIES.has(id): return ENTRIES[id].new()
	var index := Profiles.index_of(id)
	return Arena.new(index) if index >= 0 else null
