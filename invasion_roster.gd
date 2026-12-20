extends RefCounted
# Hull height includes the hover gap. The baked mount holds the measured
# scale and floor offset, leaving the outer node free for gameplay motion.
const STATS := {
	# hp, speed, damage, reach, recovery
	"crawler":[28, 7.1, 7, 1.55, 0.58],
	"hunter":[46, 6.7, 11, 1.9, 0.65],
	"hover":[40, 5.8, 9, 2.0, 0.70],
	"infantry":[58, 5.2, 12, 1.9, 0.65],
	"guard":[92, 4.9, 16, 2.15, 0.85],
	"heavy":[205, 4.4, 24, 2.6, 1.05],
}

const TYPES := {
	"alien_bug": ["crawler", 0.8, 0.0],
	"roach": ["crawler", 0.6, 0.0],
	"grub": ["crawler", 0.4, 0.0],
	"raptor": ["hunter", 1.3, 0.0],
	"boar": ["hunter", 1.0, 0.0],
	"forest_monster": ["heavy", 3.2, 0.0],
	"wolf_mutant": ["hunter", 2.0, 0.0],
	"grey_a": ["infantry", 1.8, 0.0],
	"grey_b": ["infantry", 1.6, 0.0],
	"blob_alien": ["crawler", 1.0, 0.0],
	"enemy_large": ["guard", 2.4, 0.0],
	"enemy_flying": ["hover", 1.0, 0.9],
	"qwasp": ["hover", 0.9, 0.9],
	"tentacle": ["guard", 2.2, 0.0],
	"squidle": ["hover", 1.2, 0.9],
	"hywirl": ["hover", 1.2, 0.9],
	"um_ghost": ["hover", 1.6, 0.9],
	"armabee_evo": ["hover", 1.1, 0.9],
	"dragon_evo": ["heavy", 3.0, 0.9],
	"mushroom_king": ["heavy", 2.8, 0.0],
	"blue_demon": ["heavy", 2.2, 0.0],
	"monkroose": ["hunter", 1.3, 0.0],
	"bot_small": ["infantry", 1.4, 0.0],
	"bot_legs": ["infantry", 1.5, 0.0],
	"bot_large": ["heavy", 2.4, 0.0],
	"bot_flyer": ["hover", 0.9, 0.9],
	"mech": ["heavy", 2.8, 0.0],
	"eye_drone": ["hover", 0.8, 0.9],
	"quad_shell": ["guard", 1.2, 0.0],
	"trilobite": ["crawler", 0.6, 0.0],
	"hazmat": ["infantry", 1.8, 0.0],
	"astronaut": ["infantry", 1.85, 0.0],
	"zombie_runner": ["hunter", 1.8, 0.0],
	"zombie_brute": ["heavy", 1.8, 0.0],
	"zombie_bloater": ["guard", 1.8, 0.0],
	"lbl_zombie": ["infantry", 1.75, 0.0],
	"lbl_dog": ["crawler", 0.9, 0.0],
	"alien_soldier": ["infantry", 1.85, 0.0],
	"alien_enforcer": ["guard", 1.85, 0.0],
	"alien_astronaut": ["infantry", 1.85, 0.0],
	"suture": ["heavy", 2.3, 0.0],
	"pf_mantis": ["hunter", 1.8, 0.0],
	"pf_chitin": ["guard", 2.0, 0.0],
	"pf_kraken": ["heavy", 4.0, 0.0],
	"octaminator": ["heavy", 2.2, 0.0],
}

static func build(base: Dictionary) -> Dictionary:
	var roster := base.duplicate(true)
	for id in TYPES:
		var path := "res://invasion_art/roster/%s.scn" % id
		if not ResourceLoader.exists(path): continue
		var role: String = TYPES[id][0]
		var stats: Array = STATS[role]
		# The narrow motel and shed doors have 3.2 m of clearance. Scale the
		# entire mount, including the hover offset, along with the hit hull.
		var native: float = TYPES[id][1]+TYPES[id][2]
		var height := clampf(native, 0.56, 2.90)
		roster[id] = {
			"path":path, "scale":height/native, "lift":0.0, "height":height,
			"radius":clampf(height*0.30,0.27,0.66), "hp":stats[0],
			"speed":stats[1], "walk_speed":3.5, "run_above":5.0,
			"damage":stats[2], "reach":stats[3], "rest":stats[4],
			"hover":TYPES[id][2]>0, "heavy":role=="heavy",
			"ranged":id in ["grey_a","grey_b","alien_soldier","alien_enforcer","alien_astronaut","bot_small","bot_flyer","eye_drone","pf_mantis","pf_chitin","suture"]
		}
	for id in roster:
		roster[id].id = id
	roster.brute.heavy = true
	roster.drone.ranged = true
	return roster

# Deal regular and heavy creatures from independent shuffled bags. Even
# across a refill, exhaust the other choices before duplicating a species.
var regular := []
var heavy := []
var remaining := []
var elites := []

func _init(roster: Dictionary):
	for id in roster:
		if roster[id].get("heavy", false): heavy.append(id)
		else: regular.append(id)

func _deal(pool: Array, bag: Array, drawn: Array) -> String:
	if bag.is_empty():
		bag.append_array(pool)
		bag.shuffle()
	for i in bag.size():
		if bag[i] not in drawn:
			return bag.pop_at(i)
	return bag.pop_back()

func wave(number: int, count: int) -> Array:
	var result := []
	var bosses := mini(number-1, count/4)
	for i in count:
		if i < bosses: result.append(_deal(heavy, elites, result))
		else: result.append(_deal(regular, remaining, result))
	result.shuffle()
	return result
