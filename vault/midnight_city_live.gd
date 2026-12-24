extends "res://vault/live.gd"
# What glows and sounds in Midnight Interchange; the weather sits on top of this.

const Lines := preload("res://vault/midnight_venues.gd")
var neon: ShaderMaterial      # every tube and lamp poured by the city kit
var weather

func setup():
	coaches(5, Color("3f9a6a"))
	eye(Vector3(63, 8.6, -132.5), 4.4, Color("ffb52f"))
	eye(Vector3(98, 108, -470), 22.0, Color("ff5a3c"))
	for p: Array in [[Vector3(-90, 5.5, 230), "ff5aa0"], [Vector3(-30, 5.5, 225), "d8ecff"], [Vector3(-130, 5.5, 205), "ffb052"], [Vector3(-90, 5.5, 310), "ffa860"],
			[Vector3(63, 9.5, -127), "ffb060"], [Vector3(-90, 4, -82), "ff9a50"], [Vector3(150, 4, -82), "ff9a50"], [Vector3(22, 59, -350), "ffd090"],
			[Vector3(-430, 6, 104), "ffb45a"], [Vector3(98, 62, -390), "ffb45a"], [Vector3(291, 5.5, 250), "cfe4ff"], [Vector3(351, 5.5, 250), "ffd090"]]:
		light_pool(p[0], Color(p[1]), 26.0, 2.2)
	sound(Vector3(-90, 4, 265), [55, 0, 82, 55, 0, 110, 73, 0, 55, 0, 98, 82, 0, 65, 0, 0], 0.24, true, "Music")
	sound(Vector3(63, 9, -125), [392, 0, 0, 0, 0, 294, 0, 0, 0, 0, 0, 0], 0.9)
	sound(Vector3(321, 6, 320), [62, 0, 58, 0, 0, 0], 0.7)

# The train: in from one end, a stop at Midnight Station, and away to the other.
const LAP := 74.0
const STOP := 16.0
const PULL := 14.0           # seconds to stop, and to get away again
const FAST := 24.0
static func train_head(t: float) -> float:
	var at := 174.0          # where its nose stands
	var u := fposmod(t, LAP)
	var stop_at := 40.0
	if u < stop_at - PULL:
		return at - FAST * PULL * 0.5 - FAST * (stop_at - PULL - u)
	if u < stop_at:
		var left := (stop_at - u) / PULL
		return at - FAST * PULL * 0.5 * left * left
	if u < stop_at + STOP:
		return at
	var on := u - stop_at - STOP
	if on < PULL:
		return at + FAST * 0.5 * on * on / PULL
	return at + FAST * PULL * 0.5 + FAST * (on - PULL)

func _process(delta):
	super(delta)
	if neon == null:
		var blocks = game.arena_root.find_child("Blocks", true, false)
		if blocks != null and blocks.has_meta("neon"):
			neon = blocks.get_meta("neon")
	if not is_instance_valid(weather):
		weather = game.arena_root.find_child("DistrictWeather", true, false)
	elif neon != null:
		neon.set_shader_parameter("level", lerpf(0.28, 1.0, weather.look.get("dark", 1.0)))
	var t: float = game.mp.match_clock
	var head := train_head(t)
	for i in convoy.size():
		var x := head - 8.0 - i * 17.0
		convoy[i].position = Vector3(x, Lines.RAIL_H, Lines.RAIL_Z)
		convoy[i].visible = absf(x) <= 518.0

static func grade() -> Dictionary:
	# Deep blue night over sodium orange, hazier than the city maps so the mountain recedes.
	return {"sky": Color("0e1230"), "horizon": Color("a05a58"), "identity": 1.0, "ambient": Color("8a84a8"), "fog": Color("3c3c60"), "fog_density": 0.0011, "exposure": 1.0, "ambient_mul": 0.62, "sky_mul": 0.9, "light_a": Color("ffa882"), "light_energy": 0.85}
