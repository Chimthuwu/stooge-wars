extends RefCounted
# One computer driver. It follows the circuit's line, brakes for what is coming, picks a lane to
# get past whoever is ahead and backs out when it is stuck. It drives the same car with the same
# pedals as a player: difficulty changes how well it drives, never how fast the car can go.

#                 cornering m/s², braking, share of top speed it dares, uses boost
const LEVELS := [
	{"name": "EASY", "corner": 11.0, "brake": 13.0, "pace": 0.74, "boost": 0.0},
	{"name": "NORMAL", "corner": 16.0, "brake": 18.0, "pace": 0.90, "boost": 0.35},
	{"name": "HARD", "corner": 21.0, "brake": 23.0, "pace": 1.0, "boost": 1.0},
]

var track
var profile := PackedFloat32Array()
var level: Dictionary
var aggression := 0.5     # how close it will run and how much of a corner it cuts
var nerve := 1.0          # its own share of the level's pace
var reaction := 1.0       # how fast it changes lane and steers
var s := -1.0
var lane := 0.0
var stuck := 0.0
var reversing := 0.0
var stranded := 0.0       # seconds of getting nowhere: past a few it asks to be recovered
var lane_home := 0.0

func setup(circuit, skill: int, seed_value: int, top: float) -> void:
	track = circuit
	level = LEVELS[clampi(skill, 0, LEVELS.size() - 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	aggression = rng.randf_range(0.2, 1.0)
	nerve = rng.randf_range(0.94, 1.03)
	reaction = rng.randf_range(0.8, 1.2)
	lane_home = rng.randf_range(-3.0, 3.0)
	profile = track.speed_profile(float(level.corner) * nerve, float(level.brake) * rng.randf_range(0.9, 1.1), top * float(level.pace) * nerve)
	s = -1.0
	lane = 0.0

func _speed_at(at: float) -> float:
	return profile[int(fposmod(at, track.length) / track.step) % profile.size()]

# `others` is the positions of every other car. Returns what the pedals and wheel should do.
func drive(vehicle, others: Array, delta: float) -> Dictionary:
	var pos: Vector3 = vehicle.global_position
	var here: Dictionary = track.project(pos, s) if s >= 0.0 else track.project(pos)
	s = here.s
	var forward: Vector3 = -vehicle.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var side := forward.cross(Vector3.UP)
	var speed: float = vehicle.velocity.dot(forward)

	# A line of its own, pulled to the inside of the corner coming up.
	var ahead_bend: float = track.bend(s + 30.0)
	var want := lane_home
	if absf(ahead_bend) < 90.0:
		want = signf(ahead_bend) * (2.0 + 3.0 * aggression)
	var lift := 1.0
	for other in others:
		var rel: Vector3 = other - pos
		var front := rel.dot(forward)
		var across := rel.dot(side)
		if front < -2.0 or front > 26.0 or absf(across) > 3.4:
			continue
		# Somebody in the way: go round on the side with room.
		var pass_side := -1.0 if across > 0.0 else 1.0
		if absf(here.lateral + pass_side * 4.0) > track.half_width - 1.2:
			pass_side = -pass_side
		want = here.lateral + pass_side * 4.2
		if front < 7.0 and absf(across) < 2.0 and aggression < 0.6:
			lift = 0.6
	want = clampf(want, -track.half_width + 2.0, track.half_width - 2.0)
	lane = move_toward(lane, want, 7.0 * reaction * delta)

	var look := 8.0 + maxf(speed, 0.0) * 0.38
	var aim: Vector3 = track.at(s + look) + track.right(s + look) * lane
	var to := aim - pos
	to.y = 0.0
	var turn := forward.signed_angle_to(to.normalized(), Vector3.UP)
	var steer := clampf(-turn * 2.4 * reaction, -1.0, 1.0)

	var target := _speed_at(s + maxf(speed, 0.0) * 0.3) * lift
	var throttle := 0.0
	if speed < target - 0.5:
		throttle = 1.0
	elif speed > target + 2.5:
		throttle = -1.0
	else:
		throttle = 0.35
	# A tight bend taken fast is slid through on the handbrake.
	var handbrake := absf(turn) > 0.55 and speed > 20.0
	var boost := false
	if float(level.boost) > 0.0 and absf(steer) < 0.15 and speed > target - 4.0:
		boost = true
		for k in 6:
			if _speed_at(s + 15.0 + k * 20.0) < speed + 6.0:
				boost = false
		boost = boost and aggression < float(level.boost)

	# Pointing the wrong way or against something: back out, then carry on.
	if reversing > 0.0:
		reversing -= delta
		throttle = -1.0
		steer = -steer
		boost = false
		handbrake = false
	else:
		stuck = stuck + delta if absf(speed) < 3.0 else 0.0
		if stuck > 1.4 or (absf(turn) > 2.2 and speed < 8.0):
			reversing = 1.1
			stuck = 0.0
	var lost: bool = absf(speed) < 5.0 or here.off > 45.0 or vehicle.global_transform.basis.y.y < 0.2
	stranded = stranded + delta if lost else maxf(0.0, stranded - delta * 2.0)
	return {"steer": steer, "throttle": throttle, "handbrake": handbrake, "boost": boost}
