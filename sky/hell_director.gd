extends RefCounted
# THE DIRECTOR. Every hallucination that interrupts you asks here first. One budget for all of them: a
# global gap between any two, a cooldown of each one's own, and moments when none may come at all
# (in the air, during the boss, with something alive close by, while another is under way, while the
# percussion monkey is counting). The visions (sky/hell_visions.gd), the apparitions at the edge of sight,
# the eyes and words on the glass and the insects on it (sky/hell_psychosis.gd), and the lies the climb
# tells (sky/hell_tricks.gd) all go through allow(). What does not interrupt (the breathing stone, the
# heartbeat, the whispers, the authored apparitions met at fixed places) is left to its own pace.
#
# The best of it is doubt, not noise: so the budget is tight, and it gets tighter with combat near.

const GLOBAL := 10.0          # seconds between any two interruptions
const COMBAT := 40.0          # metres: something alive this close and nothing disruptive starts
const COOLDOWN := {
	"fit": 38.0,              # a vision (sky/hell_visions.gd)
	"face": 50.0,             # insects crawling over the glass: only when something real reached you
	"edge": 32.0,             # the thin figure at the edge of sight
	"screen_eyes": 26.0,
	"words": 40.0,
	"lie": 60.0,              # the climb's small lies (sky/hell_tricks.gd)
}
# What may still happen with a fight close by (it is about the fight, or too small to matter).
const IN_COMBAT := ["face"]

var world
var clock := 0.0
var last_any := -1000.0
var last := {}                # effect -> clock when it last went
var count := {}               # effect -> how many times, for tests
var refused := {}             # effect -> how many times it was turned away, for tests
var busy_until := 0.0         # something long is under way (a fit, the monkey): nothing else starts

func setup(owner_world) -> void:
	world = owner_world

func tick(delta: float) -> void:
	clock += delta

# Why nothing may start just now, or "" when something may.
func reason(effect: String) -> String:
	var game = world.game
	if not is_instance_valid(game.player):
		return "no player"
	if world.get("percussion") != null and world.percussion.active():
		return "monkey"
	if effect != "fit" and world.visions and world.visions.fit != "":
		return "fit"
	if clock < busy_until:
		return "busy"
	if effect != "face" and not game.player.is_on_floor():
		return "airborne"
	if world.critters and not world.critters.boss.is_empty() and world.critters.alive.has(world.critters.boss):
		return "boss"
	if not effect in IN_COMBAT and world.critters:
		var at: Vector3 = game.player.global_position
		for e in world.critters.alive:
			if is_instance_valid(e.node) and e.node.global_position.distance_to(at) < COMBAT:
				return "combat"
	if clock - last_any < GLOBAL:
		return "global"
	if clock - float(last.get(effect, -1000.0)) < float(COOLDOWN.get(effect, 20.0)):
		return "cooldown"
	return ""

# Asks for one, and books it if it may go.
func allow(effect: String) -> bool:
	var why := reason(effect)
	if why != "":
		refused[effect] = int(refused.get(effect, 0)) + 1
		return false
	note(effect)
	return true

func note(effect: String, hold := 0.0) -> void:
	last[effect] = clock
	last_any = clock
	count[effect] = int(count.get(effect, 0)) + 1
	busy_until = maxf(busy_until, clock + hold)
