extends RefCounted
const ENTRIES := {"vice_district": preload("res://vice_zombie_provider.gd")}

static func enabled_ids() -> Array:
	return ENTRIES.keys()

static func provider_for(id: String):
	return ENTRIES[id].new() if ENTRIES.has(id) else null
