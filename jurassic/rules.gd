extends RefCounted

const DURATION := 180.0
const LIVES := 3
const ROLES := ["MY FIGHTER", "CHAOS ANALYST", "FOSSIL HUNTER", "PARK FOUNDER"]
const KITS := [[], [3, 11, 2, 2, 14, 5, 0], [2, 1, 0, 3, 9, 3, 2], [1, 8, 8, 11, 13, 8, 0]]

static func spawn(slot: int) -> Vector3:
	return Vector3(-342 + 7 * posmod(slot, 6), 32.45, 61)

static func look(personal: Array, role: int) -> Array:
	return personal if role == 0 else preload("res://fighter.gd").clean(KITS[role].duplicate())

static func objective() -> String:
	return "Survive 3 minutes anywhere. The third shared death ends the run. Eat and drink to recover energy. Cook at a campfire."
