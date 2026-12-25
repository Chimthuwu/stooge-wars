extends Node3D
# What an outbreak does to your nerves when nothing is attacking you: a whisper at your shoulder, steps
# that stop when you do, a knock behind a wall, a radio nobody is holding, someone standing at the end
# of the street who is not there when you look, the lamps going out for a moment. One at a time, rarely,
# never in a fight, and none of it can touch you or be touched.
# settings.zombie_dread: 0 none of it, 1 no lamps going out, 2 all of it.
const Voices := preload("res://zombie/voices.gd")
const Kinds := preload("res://zombie/kinds.gd")
var director
var dressing
var rng := RandomNumberGenerator.new()
var wait := 20.0
var last := ""
var speaker: AudioStreamPlayer3D
var heart: AudioStreamPlayer
var figure: Node3D
var figure_left := 0.0
var figure_seen := 0.0
var steps_left := 0
var step_wait := 0.0
var step_from := Vector3.ZERO
var told := []                # what has happened, for the checks

func setup(d, dress) -> void:
	director = d
	dressing = dress
	rng.seed = hash([int(d.game.mp.match_id), 404])
	speaker = AudioStreamPlayer3D.new()
	speaker.bus = "Ambient"
	speaker.unit_size = 5.0
	speaker.max_distance = 60.0
	add_child(speaker)
	heart = AudioStreamPlayer.new()
	heart.bus = "SFX"
	add_child(heart)

func dread() -> int:
	return int(director.game.settings.zombie_dread)

func tick(dt: float) -> void:
	_heart()
	_figure(dt)
	_steps(dt)
	if dread() == 0: return
	wait -= dt
	if wait > 0.0: return
	if director.strain > 0.3 or _nearest() < 16.0 or director.down:
		wait = 4.0             # not now: there are real ones about
		return
	wait = rng.randf_range(16.0, 34.0) - minf(8.0, director.wave)
	var ways := ["whisper", "steps", "knock", "radio", "figure", "figure", "gunfire", "power"]
	ways.erase(last)
	happen(ways[rng.randi() % ways.size()])

func happen(what: String) -> bool:
	last = what
	var me: Node3D = director.game.player
	var at := me.global_position
	var back := me.global_basis.z
	match what:
		"whisper": _sound("whisper%d" % rng.randi_range(1, 3), at + Vector3.UP * 1.6 + back * 1.4 + me.global_basis.x * rng.randf_range(-1.2, 1.2), 0.7)
		"steps":
			steps_left = rng.randi_range(4, 7)
			step_from = back
		"knock":
			var wall = _wall_near(at)
			if wall == null: return false
			_sound("knock", wall, 1.0)
		"radio": _sound("radio", at + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 12.0, 0.6)
		"gunfire": _sound("gunfire_far", at + Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1)).normalized() * 40.0, 1.6)
		"figure": if not _stand(): return false
		"power":
			if dread() < 2 or dressing == null: return false
			dressing.black_out(rng.randf_range(3.5, 6.0))
			_sound("power_down", at + Vector3.UP * 4.0, 1.2)
	told.append(what)
	return true

func _sound(name: String, at: Vector3, loud: float) -> void:
	if DisplayServer.get_name() == "headless": return
	speaker.stream = Voices.clip(name)
	speaker.global_position = at
	speaker.volume_linear = loud
	speaker.pitch_scale = rng.randf_range(0.92, 1.06)
	speaker.play()

func _nearest() -> float:
	var best := INF
	for a in director.actors.values():
		if a.alive and a.state != "DORMANT": best = minf(best, a.position.distance_to(director.game.player.global_position))
	return best

func _wall_near(at: Vector3):
	var space := get_world_3d().direct_space_state
	var turn := rng.randf() * TAU
	for k in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * k / 8.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, at + Vector3.UP * 1.4 + way * 9.0, 1))
		if not hit.is_empty() and absf(hit.normal.y) < 0.3: return hit.position
	return null

# Steps behind you, as far off as they were, and one too many when you stop.
func _steps(dt: float) -> void:
	if steps_left <= 0: return
	step_wait -= dt
	if step_wait > 0.0: return
	step_wait = 0.46
	steps_left -= 1
	var me: Vector3 = director.game.player.global_position
	_sound("steps", me + step_from * (3.2 + steps_left * 0.3), 0.5)

# Your own heart, once there is not much of you left.
func _heart() -> void:
	var hp: int = director.game.health
	var want: bool = (hp < 32 or director.down) and director.game.game_state == "playing" and DisplayServer.get_name() != "headless"
	if want and not heart.playing:
		heart.stream = Voices.clip("heart")
		heart.volume_db = lerpf(-4.0, -14.0, clampf(hp / 32.0, 0.0, 1.0))
		heart.play()

# Somebody standing where the street ends, at the edge of what you can see. Look at them, or walk up,
# and there is nobody. A body with no collision and no mind.
func _stand() -> bool:
	if figure != null: return false
	var cam: Camera3D = director.game.camera
	var me := cam.global_position
	var ahead := -cam.global_basis.z
	var picks := []
	for e in director.entries:
		var to: Vector3 = e.position + Vector3.UP * 1.4 - me
		var gap := to.length()
		if gap < 18.0 or gap > 46.0 or absf(to.y) > 7.0: continue
		var off := ahead.angle_to(to)
		if off < 0.5 or off > 1.15: continue
		if director.line(director.game.player.global_position, e.position): picks.append(e.position)
	if picks.is_empty(): return false
	var at: Vector3 = picks[rng.randi() % picks.size()]
	var under := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 3.0, 1))
	if under.is_empty(): return false
	var names := ["zombie_bathrobe", "zombie_red_dress", "zombie_rotten_suit", "zombie_ragged"]
	figure = load(Kinds.scene_of(names[rng.randi() % names.size()])).instantiate()
	add_child(figure)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.006, 0.005, 0.007)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false): mesh.material_override = black
	figure.global_position = under.position
	var to := me - figure.global_position
	figure.rotation.y = atan2(to.x, to.z)
	figure.scale = Vector3.ONE * rng.randf_range(1.02, 1.2)
	figure_left = 14.0
	figure_seen = 0.0
	return true

func _figure(dt: float) -> void:
	if figure == null: return
	figure_left -= dt
	var cam: Camera3D = director.game.camera
	var to := figure.global_position + Vector3.UP * 1.2 - cam.global_position
	if (-cam.global_basis.z).angle_to(to) < 0.2: figure_seen += dt
	if figure_left <= 0.0 or figure_seen > 0.35 or to.length() < 13.0:
		if figure_seen > 0.0 or to.length() < 13.0: _sound("whisper1", figure.global_position, 0.8)
		figure.queue_free()
		figure = null
