extends RefCounted
# One computer fighter: its body, how it gets around the arena, and how it shoots.
# "bot" is its body and "player" is whoever it is currently going after.

const ArenaBuilder = preload("res://arena_builder.gd")
const DeadhallLevel = preload("res://deadhall_level.gd")

# react: seconds of seeing you before it fires. spread: how far off it aims.
const SKILLS := [
	{"name": "CHILL", "react": 0.9, "rate": 1.8, "spread": 1.1, "bolt": 22.0, "damage": 8, "speed": 0.75, "dodge": 0.1},
	{"name": "NORMAL", "react": 0.45, "rate": 1.0, "spread": 0.45, "bolt": 28.0, "damage": 14, "speed": 1.0, "dodge": 0.55},
	{"name": "NASTY", "react": 0.25, "rate": 0.7, "spread": 0.2, "bolt": 36.0, "damage": 17, "speed": 1.15, "dodge": 0.8},
	{"name": "NIGHTMARE", "react": 0.08, "rate": 0.45, "spread": 0.06, "bolt": 46.0, "damage": 20, "speed": 1.3, "dodge": 1.0},
]

var game
var id := 0
var team := 1
var skill: Dictionary = SKILLS[1]
var paint_material: StandardMaterial3D
var bot: CharacterBody3D
var player: CharacterBody3D
var retarget_in := 0.0
var seen_for := 0.0
var bot_mesh: MeshInstance3D
var bot_base_material: StandardMaterial3D
var bot_rig: Node3D
var bot_torso_pivot: Node3D
var bot_head_pivot: Node3D
var bot_left_shoulder_pivot: Node3D
var bot_right_shoulder_pivot: Node3D
var bot_carbine_muzzle: Marker3D
var bot_left_hip_pivot: Node3D
var bot_left_knee_pivot: Node3D
var bot_left_foot_pivot: Node3D
var bot_right_hip_pivot: Node3D
var bot_right_knee_pivot: Node3D
var bot_right_foot_pivot: Node3D
var bot_walk_phase := 0.0
var bot_airborne_blend := 0.0
var bot_flinch_pitch := 0.0
var bot_flinch_yaw := 0.0
var bot_flinch_offset := Vector3.ZERO
var bot_strafe_timer := 1.6
var bot_strafe_dir := 1.0
var bot_evasion_cooldown := 0.0
var bot_fire_wait := 0.0
var gun := 0  # the gun in hand: an index into game.WEAPON_NAMES; 0 rifle
var arsenal: Array = [0]   # every gun picked up since the last death
var hook_time := 0.0       # seconds left on a grapple swing
var hook_anchor := Vector3.ZERO
var hook_cooldown := 3.0
var hook_line: Node3D

# Which guns suit which range, best first. A bot swaps to the best one it owns.
const FAR_GUNS := [3, 5, 4, 9]
const NEAR_GUNS := [2, 10, 7, 6, 12]
const MID_GUNS := [1, 5, 8, 6, 7, 9, 11, 13, 4, 15]
var lava_timer := 0.0
var bot_route_mode := "direct"
var bot_route_active := false
var bot_bridge_route_active := false
var bot_route_on_ramp := false
var bot_bridge_route_on_ramp := false
var bot_route_entry := Vector3.ZERO
var bot_route_landing := Vector3.ZERO
var bot_route_pad_impulse := 16.0
var bot_route_target := Vector3.ZERO
var bot_route_side := 1.0
var bot_route_repath := 0.0
var bot_jump_cooldown := 0.0
var bot_watchdog_timer := 1.2
var bot_last_watchdog_pos := Vector3.ZERO
var bot_airborne_timer := 0.0
var orbital_bot_lift := false

func setup(owner_game, bot_id: int, bot_team: int, level: int, title: String, material: StandardMaterial3D) -> void:
	game = owner_game
	id = bot_id
	team = bot_team
	skill = SKILLS[level]
	paint_material = material
	player = game.player
	_make_bot()
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = title
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.modulate = material.albedo_color
	bot.add_child(tag)
	respawn(game.mp.spawn_point(id))

func paint(material: StandardMaterial3D) -> void:
	for part in bot.find_children("*", "MeshInstance3D", true, false):
		if part.material_override == paint_material:
			part.material_override = material
	paint_material = material
	(bot.get_node("Tag") as Label3D).modulate = material.albedo_color

func free_body() -> void:
	bot.queue_free()

func respawn(at: Vector3) -> void:
	bot.position = at
	bot.velocity = Vector3.ZERO
	bot.set_meta("health", 100)
	bot_fire_wait = randf_range(0.6, 1.4)
	seen_for = 0.0
	arsenal = [0]
	_end_hook()
	hook_cooldown = randf_range(2.0, 5.0)
	_hold(0)
	_reset_bot_navigation()

func _hold(kind: int) -> void:
	gun = kind
	var carbine = bot.find_child("BotIonCarbine", true, false)
	if carbine:
		# One silhouette per weapon kind: fourteen guns, so fourteen shapes and a clamp for safety.
		var shapes := [Vector3.ONE, Vector3(2.0, 1.9, 1.1), Vector3(2.2, 1.4, 0.85), Vector3(0.9, 0.9, 1.9), Vector3(1.4, 1.4, 1.3),
			Vector3(0.8, 0.8, 2.4), Vector3(2.3, 1.7, 1.0), Vector3(1.2, 2.1, 1.2), Vector3(1.9, 1.8, 1.5), Vector3(1.6, 1.2, 1.6),
			Vector3(1.8, 0.9, 1.4), Vector3(1.3, 1.6, 1.3), Vector3(2.4, 0.6, 1.0), Vector3(1.7, 1.7, 0.9)]
		carbine.scale = shapes[clampi(kind, 0, shapes.size() - 1)]

func tick(delta: float) -> void:
	bot_fire_wait = maxf(0.0, bot_fire_wait - delta)
	retarget_in -= delta
	if retarget_in <= 0.0 or not is_instance_valid(player) or not game.mp.hostile(id, game.mp.id_of(player)):
		_pick_target()
	if player == bot:
		# Nobody to fight: stand and wait.
		bot.velocity = Vector3(0, 0.0 if bot.is_on_floor() else bot.velocity.y - game.arena_gravity * game.gravity_scale(bot.global_position) * delta, 0)
		bot.move_and_slide()
		return
	_update_bot(delta)
	_update_bot_procedural_rig(delta)

func _pick_target() -> void:
	retarget_in = 0.8
	var best: CharacterBody3D = bot
	var best_distance := INF
	for body in game.mp.enemies_of(id):
		var distance: float = bot.position.distance_to(body.position)
		# Prefer whoever it is already chasing, so it doesn't dither.
		if body == player:
			distance *= 0.7
		if distance < best_distance:
			best = body
			best_distance = distance
	player = best

func damage(amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, visual_feedback: bool = true, attacker: int = 0) -> void:
	if directional:
		game._play_cue_3d("impact", origin)
	bot_flinch_pitch = -0.32 * clampf(amount / 30.0, 0.6, 1.5)
	bot_flinch_yaw = randf_range(-0.16, 0.16)
	bot_flinch_offset = Vector3(randf_range(-0.06, 0.06), 0.04, 0.08)
	if visual_feedback:
		bot_mesh.material_override = ArenaBuilder.create_material(Color(1.0, 0.78, 0.35), 0.2, 0.2, Color(1.0, 0.78, 0.35), 3.0)
		var flash_mat := bot_mesh.material_override
		game.get_tree().create_timer(0.12).timeout.connect(func():
			if is_instance_valid(bot_mesh) and bot_mesh.material_override == flash_mat:
				bot_mesh.material_override = bot_base_material
		)
	bot.set_meta("health", int(bot.get_meta("health", 100)) - amount)
	if int(bot.get_meta("health")) <= 0:
		game._spawn_elimination_burst(bot.global_position, true)
		var where: Vector3 = game.mp.spawn_point(id)
		respawn(where)
		game.mp.died(id, attacker)

func _make_bot() -> void:
	bot = CharacterBody3D.new()
	bot.name = "Bot%d" % id
	bot.platform_floor_layers = 0
	bot.position = game.get_bot_spawn()
	game.add_child(bot)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	bot.add_child(shape)

	bot_rig = Node3D.new()
	bot_rig.name = "BotRig"
	bot.add_child(bot_rig)

	var carbon_mat := ArenaBuilder.palette_material("carbon")
	var armor_steel := ArenaBuilder.palette_material("light_steel")
	var hazard_mat: StandardMaterial3D = paint_material
	var visor_glow: StandardMaterial3D = paint_material

	bot_base_material = carbon_mat

	# 1. Independent Torso Pivot (aim pitch & flinch tracking)
	bot_torso_pivot = Node3D.new()
	bot_torso_pivot.name = "TorsoPivot"
	bot_torso_pivot.position = Vector3(0, 0.88, 0)
	bot_rig.add_child(bot_torso_pivot)

	bot_mesh = ArenaBuilder.add_detail(bot_torso_pivot, "ArmoredTorso", Vector3(0, 0.16, 0), Vector3(0.56, 0.52, 0.32), carbon_mat)
	ArenaBuilder.add_detail(bot_torso_pivot, "ChestArmor", Vector3(0, 0.20, -0.19), Vector3(0.46, 0.38, 0.10), armor_steel)
	ArenaBuilder.add_detail(bot_torso_pivot, "PowerCoreBackpack", Vector3(0, 0.20, 0.20), Vector3(0.40, 0.44, 0.14), armor_steel)
	ArenaBuilder.add_detail(bot_torso_pivot, "PowerCoreExhaust", Vector3(0, 0.20, 0.28), Vector3(0.20, 0.24, 0.04), hazard_mat)
	ArenaBuilder.add_detail(bot_torso_pivot, "CoreGlowVent", Vector3(0, 0.20, -0.25), Vector3(0.12, 0.24, 0.04), visor_glow)

	# Helmet & Head Pivot
	bot_head_pivot = Node3D.new()
	bot_head_pivot.name = "HeadPivot"
	bot_head_pivot.position = Vector3(0, 0.46, 0)
	bot_torso_pivot.add_child(bot_head_pivot)

	ArenaBuilder.add_detail(bot_head_pivot, "HelmetBase", Vector3(0, 0.12, 0), Vector3(0.32, 0.24, 0.32), armor_steel)
	ArenaBuilder.add_detail(bot_head_pivot, "HelmetBrow", Vector3(0, 0.20, -0.11), Vector3(0.28, 0.06, 0.12), carbon_mat)
	ArenaBuilder.add_detail(bot_head_pivot, "VisorSlit", Vector3(0, 0.14, -0.17), Vector3(0.26, 0.07, 0.04), visor_glow)

	# Left Shoulder & Arm (Pumping counter-arm)
	bot_left_shoulder_pivot = Node3D.new()
	bot_left_shoulder_pivot.name = "LeftShoulderPivot"
	bot_left_shoulder_pivot.position = Vector3(-0.35, 0.34, 0)
	bot_torso_pivot.add_child(bot_left_shoulder_pivot)

	ArenaBuilder.add_detail(bot_left_shoulder_pivot, "LeftPauldron", Vector3(0, 0, 0), Vector3(0.20, 0.18, 0.22), armor_steel)
	ArenaBuilder.add_detail(bot_left_shoulder_pivot, "LeftPauldronStripe", Vector3(0, 0.06, 0), Vector3(0.18, 0.04, 0.18), hazard_mat)
	ArenaBuilder.add_detail(bot_left_shoulder_pivot, "LeftStripeCut", Vector3(0, 0.085, 0), Vector3(0.045, 0.015, 0.18), carbon_mat, Vector3(0, 0.45, 0))
	ArenaBuilder.add_detail(bot_left_shoulder_pivot, "LeftUpperArm", Vector3(0, -0.14, 0), Vector3(0.13, 0.22, 0.13), carbon_mat)

	var left_elbow := Node3D.new()
	left_elbow.name = "LeftElbowPivot"
	left_elbow.position = Vector3(0, -0.24, 0)
	bot_left_shoulder_pivot.add_child(left_elbow)
	ArenaBuilder.add_detail(left_elbow, "LeftForearm", Vector3(0, -0.12, 0), Vector3(0.11, 0.20, 0.11), armor_steel)
	ArenaBuilder.add_detail(left_elbow, "LeftHand", Vector3(0, -0.23, 0), Vector3(0.09, 0.09, 0.09), carbon_mat)

	# Right Shoulder & Weapon Arm (Holding Ion Carbine)
	bot_right_shoulder_pivot = Node3D.new()
	bot_right_shoulder_pivot.name = "RightShoulderPivot"
	bot_right_shoulder_pivot.position = Vector3(0.35, 0.34, 0)
	bot_torso_pivot.add_child(bot_right_shoulder_pivot)

	ArenaBuilder.add_detail(bot_right_shoulder_pivot, "RightPauldron", Vector3(0, 0, 0), Vector3(0.20, 0.18, 0.22), armor_steel)
	ArenaBuilder.add_detail(bot_right_shoulder_pivot, "RightPauldronStripe", Vector3(0, 0.06, 0), Vector3(0.18, 0.04, 0.18), hazard_mat)
	ArenaBuilder.add_detail(bot_right_shoulder_pivot, "RightStripeCut", Vector3(0, 0.085, 0), Vector3(0.045, 0.015, 0.18), carbon_mat, Vector3(0, -0.45, 0))
	ArenaBuilder.add_detail(bot_right_shoulder_pivot, "RightUpperArm", Vector3(0, -0.14, 0), Vector3(0.13, 0.22, 0.13), carbon_mat)

	var right_elbow := Node3D.new()
	right_elbow.name = "RightElbowPivot"
	right_elbow.position = Vector3(0, -0.24, 0)
	bot_right_shoulder_pivot.add_child(right_elbow)
	ArenaBuilder.add_detail(right_elbow, "RightForearm", Vector3(0, -0.12, 0), Vector3(0.11, 0.20, 0.11), armor_steel)
	ArenaBuilder.add_detail(right_elbow, "RightHand", Vector3(0, -0.23, 0), Vector3(0.09, 0.09, 0.09), carbon_mat)

	# Ion Carbine model
	var carbine := Node3D.new()
	carbine.name = "BotIonCarbine"
	carbine.position = Vector3(0, -0.20, -0.20)
	right_elbow.add_child(carbine)

	ArenaBuilder.add_detail(carbine, "CarbineReceiver", Vector3(0, 0, 0), Vector3(0.07, 0.09, 0.32), carbon_mat)
	ArenaBuilder.add_detail_cylinder(carbine, "CarbineBarrel", Vector3(0, 0.01, -0.26), 0.022, 0.025, 0.26, armor_steel, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail(carbine, "CarbineGlowRail", Vector3(0, 0.05, -0.10), Vector3(0.025, 0.02, 0.24), visor_glow)
	ArenaBuilder.add_detail(carbine, "CarbineMag", Vector3(0, -0.07, 0.02), Vector3(0.05, 0.10, 0.07), carbon_mat)
	for z in [-0.34, -0.28, -0.22]:
		ArenaBuilder.add_detail_cylinder(carbine, "CoilBand", Vector3(0, 0.01, z), 0.038, 0.038, 0.015, armor_steel, Vector3(PI * 0.5, 0, 0))

	bot_carbine_muzzle = Marker3D.new()
	bot_carbine_muzzle.name = "CarbineMuzzle"
	bot_carbine_muzzle.position = Vector3(0, 0.01, -0.40)
	carbine.add_child(bot_carbine_muzzle)

	# 2. Segmented Hip / Knee / Foot Leg Pivots
	# Left Leg
	bot_left_hip_pivot = Node3D.new()
	bot_left_hip_pivot.name = "LeftHipPivot"
	bot_left_hip_pivot.position = Vector3(-0.20, 0.72, 0)
	bot_rig.add_child(bot_left_hip_pivot)

	ArenaBuilder.add_detail(bot_left_hip_pivot, "LeftThigh", Vector3(0, -0.16, 0), Vector3(0.16, 0.30, 0.16), carbon_mat)

	bot_left_knee_pivot = Node3D.new()
	bot_left_knee_pivot.name = "LeftKneePivot"
	bot_left_knee_pivot.position = Vector3(0, -0.32, 0)
	bot_left_hip_pivot.add_child(bot_left_knee_pivot)

	ArenaBuilder.add_detail(bot_left_knee_pivot, "LeftGreave", Vector3(0, -0.16, 0), Vector3(0.15, 0.30, 0.15), armor_steel)
	ArenaBuilder.add_detail(bot_left_knee_pivot, "LeftKneeCap", Vector3(0, -0.04, -0.08), Vector3(0.14, 0.08, 0.06), hazard_mat)
	ArenaBuilder.add_detail(bot_left_knee_pivot, "LeftGreaveStripe", Vector3(0, -0.19, -0.081), Vector3(0.13, 0.07, 0.025), hazard_mat)
	ArenaBuilder.add_detail(bot_left_knee_pivot, "LeftGreaveCut", Vector3(0, -0.19, -0.096), Vector3(0.035, 0.07, 0.008), carbon_mat, Vector3(0, 0, 0.4))

	bot_left_foot_pivot = Node3D.new()
	bot_left_foot_pivot.name = "LeftFootPivot"
	bot_left_foot_pivot.position = Vector3(0, -0.32, 0)
	bot_left_knee_pivot.add_child(bot_left_foot_pivot)

	ArenaBuilder.add_detail(bot_left_foot_pivot, "LeftFoot", Vector3(0, -0.04, -0.06), Vector3(0.16, 0.08, 0.24), carbon_mat)

	# Right Leg
	bot_right_hip_pivot = Node3D.new()
	bot_right_hip_pivot.name = "RightHipPivot"
	bot_right_hip_pivot.position = Vector3(0.20, 0.72, 0)
	bot_rig.add_child(bot_right_hip_pivot)

	ArenaBuilder.add_detail(bot_right_hip_pivot, "RightThigh", Vector3(0, -0.16, 0), Vector3(0.16, 0.30, 0.16), carbon_mat)

	bot_right_knee_pivot = Node3D.new()
	bot_right_knee_pivot.name = "RightKneePivot"
	bot_right_knee_pivot.position = Vector3(0, -0.32, 0)
	bot_right_hip_pivot.add_child(bot_right_knee_pivot)

	ArenaBuilder.add_detail(bot_right_knee_pivot, "RightGreave", Vector3(0, -0.16, 0), Vector3(0.15, 0.30, 0.15), armor_steel)
	ArenaBuilder.add_detail(bot_right_knee_pivot, "RightKneeCap", Vector3(0, -0.04, -0.08), Vector3(0.14, 0.08, 0.06), hazard_mat)
	ArenaBuilder.add_detail(bot_right_knee_pivot, "RightGreaveStripe", Vector3(0, -0.19, -0.081), Vector3(0.13, 0.07, 0.025), hazard_mat)
	ArenaBuilder.add_detail(bot_right_knee_pivot, "RightGreaveCut", Vector3(0, -0.19, -0.096), Vector3(0.035, 0.07, 0.008), carbon_mat, Vector3(0, 0, -0.4))

	bot_right_foot_pivot = Node3D.new()
	bot_right_foot_pivot.name = "RightFootPivot"
	bot_right_foot_pivot.position = Vector3(0, -0.32, 0)
	bot_right_knee_pivot.add_child(bot_right_foot_pivot)

	ArenaBuilder.add_detail(bot_right_foot_pivot, "RightFoot", Vector3(0, -0.04, -0.06), Vector3(0.16, 0.08, 0.24), carbon_mat)

func _reset_bot_navigation() -> void:
	orbital_bot_lift = false
	bot_route_mode = "direct"
	bot_route_active = false
	bot_bridge_route_active = false
	bot_route_on_ramp = false
	bot_bridge_route_on_ramp = false
	bot_route_entry = Vector3.ZERO
	bot_route_landing = Vector3.ZERO
	bot_route_pad_impulse = 16.0
	bot_route_target = Vector3.ZERO
	bot_route_side = 1.0
	bot_route_repath = 0.0
	bot_jump_cooldown = 0.0
	bot_evasion_cooldown = 0.0
	bot_strafe_timer = randf_range(1.2, 2.4)
	bot_strafe_dir = 1.0 if randf() > 0.5 else -1.0
	bot_watchdog_timer = 1.2
	bot_last_watchdog_pos = bot.global_position if is_instance_valid(bot) else Vector3.ZERO
	bot_airborne_timer = 0.0
	bot_walk_phase = 0.0
	bot_airborne_blend = 0.0
	bot_flinch_pitch = 0.0
	bot_flinch_yaw = 0.0
	bot_flinch_offset = Vector3.ZERO
	if is_instance_valid(bot) and is_instance_valid(player):
		var to_p := player.global_position - bot.global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			bot.rotation.y = atan2(-to_p.x, -to_p.z)

func _abort_bot_route(reason: String = "") -> void:
	bot_route_active = false
	bot_bridge_route_active = false
	bot_route_on_ramp = false
	bot_bridge_route_on_ramp = false
	bot_route_mode = "direct"
	if reason == "jump_failed":
		bot_jump_cooldown = 2.0
		# Fall back to pathfinding toward nearest ramp
		if is_instance_valid(player) and is_instance_valid(bot):
			var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
			if not nearest_ramp.is_empty() and bot.global_position.distance_to(nearest_ramp.entry) < 28.0:
				bot_route_mode = "ramp"
				bot_route_active = true
				bot_bridge_route_active = true
				bot_route_on_ramp = false
				bot_bridge_route_on_ramp = false
				bot_route_entry = nearest_ramp.entry
				bot_route_landing = nearest_ramp.landing
				bot_route_target = nearest_ramp.entry
	elif reason == "ramp_obstruction":
		bot_route_repath = 0.0 # Force immediate tangent probe re-evaluation around cover

func _update_bot(delta: float) -> void:
	if not is_instance_valid(bot):
		return
	if bot.global_position.y < -5.0:
		damage(1000)
		return
	if game.Lava.contains(game.arena_choice, bot.global_position):
		lava_timer -= delta
		if lava_timer <= 0.0:
			damage(game.Lava.DAMAGE)
			lava_timer = game.Lava.TICK
	else:
		lava_timer = game.Lava.FIRST_DELAY
	# The orbital lift steers to the deck rather than losing its impulse to
	# ground movement. Its timeout handles a missed or obstructed landing.
	if orbital_bot_lift:
		bot_airborne_timer += delta
		if bot.is_on_floor() and bot_airborne_timer > 0.15:
			orbital_bot_lift = false
			_clear_bot_route()
			bot_airborne_timer = 0.0
		elif bot_airborne_timer > 4.0:
			orbital_bot_lift = false
			_abort_bot_route("airborne_timeout")
		else:
			var offset := Vector3(bot_route_landing.x - bot.global_position.x, 0, bot_route_landing.z - bot.global_position.z)
			var steer := offset.limit_length(1.0) * minf(offset.length() * 2.0, 4.0)
			# Clear the high slab before moving inward from the launch shaft.
			if game.arena_choice == 3 and bot.global_position.y < 8.0:
				steer = Vector3.ZERO
			bot.velocity.x = steer.x
			bot.velocity.z = steer.z
			bot.velocity.y -= game.arena_gravity * game.gravity_scale(bot.global_position) * delta
			bot.move_and_slide()
			_update_bot_chassis_rotation(delta)
			return

	# Timers update
	bot_jump_cooldown = maxf(0.0, bot_jump_cooldown - delta)
	bot_route_repath = maxf(0.0, bot_route_repath - delta)
	hook_cooldown = maxf(0.0, hook_cooldown - delta)
	if hook_time > 0.0:
		_swing(delta)
		return
	_try_hook()

	# Watchdog timer for horizontal displacement progress
	bot_watchdog_timer -= delta
	if bot_watchdog_timer <= 0.0:
		if bot_route_active:
			var horiz_progress := Vector2(bot.global_position.x - bot_last_watchdog_pos.x, bot.global_position.z - bot_last_watchdog_pos.z).length()
			if horiz_progress < 0.5:
				_abort_bot_route("ramp_obstruction" if bot_route_on_ramp else "stuck_watchdog")
		bot_watchdog_timer = 1.2
		bot_last_watchdog_pos = bot.global_position

	# Knocked off ramp mid-ascent fallback (below the foot, not just the first step)
	if bot_route_on_ramp and bot.is_on_floor() and bot.global_position.y < bot_route_entry.y - 0.5:
		_abort_bot_route("ramp_obstruction")

	# Airborne / falling watchdog
	if not bot.is_on_floor():
		bot_airborne_timer += delta
		if bot_airborne_timer > 1.5:
			_abort_bot_route("airborne_timeout")
	else:
		if bot_airborne_timer > 0.0:
			# Landed on floor! If jump pad boost failed to reach upper deck, trigger jump pad fallback
			if bot_route_mode == "jump_pad" and bot.global_position.y < 2.4:
				_abort_bot_route("jump_failed")
		bot_airborne_timer = 0.0

	var py := player.global_position.y
	var by := bot.global_position.y
	var to_player := player.global_position - bot.global_position
	var distance := to_player.length()

	# Drop-Down Re-engagement: When player drops back to ground floor (y < 2.2)
	if py < 2.2 and by >= 2.2:
		_abort_bot_route("player_dropped")
		# Step off ledge directly toward player
		var drop_dir := Vector3(to_player.x, 0, to_player.z).normalized()
		bot.velocity.x = drop_dir.x * 6.0
		bot.velocity.z = drop_dir.z * 6.0
		if not bot.is_on_floor():
			bot.velocity.y -= game.arena_gravity * game.gravity_scale(bot.global_position) * delta
		bot.move_and_slide()
		if bot.is_on_floor() and bot.global_position.y < 1.2:
			bot.velocity.y = 0.0
		_update_bot_chassis_rotation(delta)
		return

	var pursuit_target := player.global_position
	if game.arena_choice >= 4 and game.arena_choice < game.SKY:
		var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
		var edges: Array = game.arena_info.get("nav_edges", [])
		var start_id := DeadhallLevel.nearest_node(nodes, bot.global_position)
		var goal_id := DeadhallLevel.nearest_node(nodes, player.global_position)
		var route_ids := DeadhallLevel.route(nodes, edges, start_id, goal_id)
		if route_ids.size() > 1:
			var waypoint: Vector3 = nodes[route_ids[1]]
			if bot.global_position.distance_to(waypoint) < float(game.arena_info.get("nav_reach", 1.0)) and route_ids.size() > 2:
				waypoint = nodes[route_ids[2]]
			pursuit_target = waypoint

	# Tier traversal state machine:
	if py >= 6.5 and by < 2.4: # Player is on elevated bridge deck or reactor platform
		if not bot_route_active:
			if bot_jump_cooldown <= 0.0:
				# Route to nearest jump pad
				var nearest_pad := _find_nearest_jump_pad(bot.global_position)
				if not nearest_pad.is_empty():
					bot_route_mode = "jump_pad"
					bot_route_active = true
					bot_bridge_route_active = true
					bot_route_target = nearest_pad.pos
					bot_route_landing = nearest_pad.get("target_deck", Vector3(0, 7.0, 0))
					bot_route_pad_impulse = float(nearest_pad.get("impulse", 16.0))
				else:
					# No pad on this map: the ramps are the way up.
					var no_pad_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
					if not no_pad_ramp.is_empty() and bot.global_position.distance_to(no_pad_ramp.entry) < 28.0:
						bot_route_mode = "ramp"
						bot_route_active = true
						bot_bridge_route_active = true
						bot_route_on_ramp = false
						bot_bridge_route_on_ramp = false
						bot_route_entry = no_pad_ramp.entry
						bot_route_landing = no_pad_ramp.landing
						bot_route_target = no_pad_ramp.entry
			else:
				# Jump pad on cooldown: fall back to pathfinding toward nearest ramp!
				var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
				if not nearest_ramp.is_empty() and bot.global_position.distance_to(nearest_ramp.entry) < 28.0:
					bot_route_mode = "ramp"
					bot_route_active = true
					bot_bridge_route_active = true
					bot_route_on_ramp = false
					bot_bridge_route_on_ramp = false
					bot_route_entry = nearest_ramp.entry
					bot_route_landing = nearest_ramp.landing
					bot_route_target = nearest_ramp.entry

	elif py > 2.2 and by < 2.4: # Player is on mid-catwalks or cooling ring
		if not bot_route_active:
			var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
			if not nearest_ramp.is_empty() and bot.global_position.distance_to(nearest_ramp.entry) < 28.0:
				bot_route_mode = "ramp"
				bot_route_active = true
				bot_bridge_route_active = true
				bot_route_on_ramp = false
				bot_bridge_route_on_ramp = false
				bot_route_entry = nearest_ramp.entry
				bot_route_landing = nearest_ramp.landing
				bot_route_target = nearest_ramp.entry

	elif py - by > 2.2 and not bot_route_active: # Both of us are up, and they are higher
		var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
		if not nearest_ramp.is_empty() and bot.global_position.distance_to(nearest_ramp.entry) < 28.0:
			bot_route_mode = "ramp"
			bot_route_active = true
			bot_bridge_route_active = true
			bot_route_on_ramp = false
			bot_bridge_route_on_ramp = false
			bot_route_entry = nearest_ramp.entry
			bot_route_landing = nearest_ramp.landing
			bot_route_target = nearest_ramp.entry

	# Active Route Following
	if bot_route_active:
		if bot_route_mode == "ramp":
			if not bot_route_on_ramp:
				pursuit_target = bot_route_entry
				if bot.global_position.distance_to(bot_route_entry) < 2.0:
					bot_route_on_ramp = true
					bot_bridge_route_on_ramp = true
			elif bot.global_position.y < bot_route_entry.y - 0.3 and bot.global_position.distance_to(bot_route_entry) > 2.5:
				# Walked past the foot and ended up under the ramp: back out and try again.
				bot_route_on_ramp = false
				bot_bridge_route_on_ramp = false
				pursuit_target = bot_route_entry
			if bot_route_on_ramp:
				pursuit_target = bot_route_landing
				var h_dist := Vector2(bot.global_position.x - bot_route_landing.x, bot.global_position.z - bot_route_landing.z).length()
				if h_dist < 1.8:
					_clear_bot_route()
					pursuit_target = player.global_position

		elif bot_route_mode == "jump_pad":
			pursuit_target = bot_route_target
			var h_dist_pad := Vector2(bot.global_position.x - bot_route_target.x, bot.global_position.z - bot_route_target.z).length()
			if h_dist_pad < (0.8 if game.arena_choice == 3 else 1.8) and absf(bot.global_position.y - bot_route_target.y) < 1.2:
				# Trigger vertical boost
				bot.velocity.y = bot_route_pad_impulse
				if game.arena_choice == 2 or game.arena_choice == 3:
					if game.arena_choice == 3:
						bot.velocity.x = 0.0
						bot.velocity.z = 0.0
					orbital_bot_lift = true
					bot_airborne_timer = 0.0
					game._play_cue_3d("jump_pad", bot.global_position)
					bot.move_and_slide()
					return
				game._play_cue_3d("jump_pad", bot.global_position)
				# Air-steer toward upper landing deck
				var air_steer := Vector3(bot_route_landing.x - bot.global_position.x, 0, bot_route_landing.z - bot.global_position.z).normalized()
				bot.velocity.x = air_steer.x * 12.0
				bot.velocity.z = air_steer.z * 12.0
			
			if by >= 6.0:
				var h_dist_deck := Vector2(bot.global_position.x - bot_route_landing.x, bot.global_position.z - bot_route_landing.z).length()
				if h_dist_deck < 1.8:
					_clear_bot_route()
					pursuit_target = player.global_position

	# With only a rifle, a gun lying in view is worth a detour.
	var seeking := false
	var found: int = game.bot_take_weapon(bot.global_position, arsenal)
	if found > 0:
		arsenal.append(found)
		_hold(found)
	elif arsenal.size() < 5 and not bot_route_active and distance > 4.0:
		var prize: Vector3 = game.weapon_in_sight(bot.global_position, arsenal)
		if prize != Vector3.INF:
			pursuit_target = prize
			seeking = true

	# Steering towards pursuit target
	to_player = pursuit_target - bot.global_position
	var eye := bot.global_position + Vector3.UP * 0.9
	var sight_probe := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 0.9)
	sight_probe.exclude = [bot.get_rid(), player.get_rid()]
	var sight_blocked = not game.get_world_3d().direct_space_state.intersect_ray(sight_probe).is_empty()

	if distance > 6.0 or sight_blocked or bot_route_active or seeking:
		var to_target := pursuit_target - bot.global_position
		var direction := to_target.normalized()
		var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(to_target.length(), 4.0))
		probe.exclude = [bot.get_rid(), player.get_rid()]
		var obstruction = game.get_world_3d().direct_space_state.intersect_ray(probe)

		if not obstruction.is_empty():
			var normal: Vector3 = obstruction.normal
			normal.y = 0.0
			if normal.length_squared() > 0.01:
				normal = normal.normalized()
				var tangent := Vector3(-normal.z, 0, normal.x)
				var side := tangent * bot_route_side
				if bot_route_repath <= 0.0:
					var left_probe := PhysicsRayQueryParameters3D.create(eye, eye + tangent * 3.2)
					var right_probe := PhysicsRayQueryParameters3D.create(eye, eye - tangent * 3.2)
					left_probe.exclude = [bot.get_rid(), player.get_rid()]
					right_probe.exclude = [bot.get_rid(), player.get_rid()]
					var left_hit = game.get_world_3d().direct_space_state.intersect_ray(left_probe)
					var right_hit = game.get_world_3d().direct_space_state.intersect_ray(right_probe)
					if left_hit.is_empty() and not right_hit.is_empty():
						bot_route_side = 1.0
					elif right_hit.is_empty() and not left_hit.is_empty():
						bot_route_side = -1.0
					elif not left_hit.is_empty() and not right_hit.is_empty():
						bot_route_side *= -1.0
					side = tangent * bot_route_side
					bot_route_repath = 0.45
				direction = (direction * 0.55 + normal * 0.35 + side * 0.9).normalized()
		else:
			bot_route_repath = 0.0

		bot.velocity.x = direction.x * 5.6 * skill.speed
		bot.velocity.z = direction.z * 5.6 * skill.speed
	# Reactive Evasion logic: detect incoming rockets within 8m and trigger rapid lateral dodges or evasion jumps
	bot_evasion_cooldown = maxf(0.0, bot_evasion_cooldown - delta)
	var evading := false
	if bot_evasion_cooldown <= 0.0:
		for p in game.projectiles:
			var p_node: Node3D = p.get("node")
			if not is_instance_valid(p_node):
				continue
			var r_pos := p_node.global_position
			var r_vel: Vector3 = p.get("velocity", Vector3.ZERO)
			var to_bot := (bot.global_position + Vector3.UP * 0.9) - r_pos
			var dist_r := to_bot.length()
			if dist_r < 8.0 and to_bot.dot(r_vel) > 0.0:
				bot_evasion_cooldown = 0.95
				if randf() > skill.dodge:
					break
				evading = true
				var r_dir := r_vel.normalized()
				var lateral := Vector3(-r_dir.z, 0, r_dir.x)
				if randf() > 0.5:
					lateral = -lateral
				bot.velocity.x = lateral.x * 12.0
				bot.velocity.z = lateral.z * 12.0
				if bot.is_on_floor() and randf() < 0.70:
					bot.velocity.y = game.arena_jump * 1.15
					game._play_cue_3d("jump_pad", bot.global_position)
				break

	if not evading:
		if distance > 6.0 or sight_blocked or bot_route_active or seeking:
			var direction := to_player.normalized()
			var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(distance, 4.0))
			probe.exclude = [bot.get_rid(), player.get_rid()]
			var obstruction = game.get_world_3d().direct_space_state.intersect_ray(probe)

			if not obstruction.is_empty():
				var normal: Vector3 = obstruction.normal
				normal.y = 0.0
				if normal.length_squared() > 0.01:
					normal = normal.normalized()
					var tangent := Vector3(-normal.z, 0, normal.x)
					var side := tangent * bot_route_side
					if bot_route_repath <= 0.0:
						var left_probe := PhysicsRayQueryParameters3D.create(eye, eye + tangent * 3.2)
						var right_probe := PhysicsRayQueryParameters3D.create(eye, eye - tangent * 3.2)
						left_probe.exclude = [bot.get_rid(), player.get_rid()]
						right_probe.exclude = [bot.get_rid(), player.get_rid()]
						var left_hit = game.get_world_3d().direct_space_state.intersect_ray(left_probe)
						var right_hit = game.get_world_3d().direct_space_state.intersect_ray(right_probe)
						if left_hit.is_empty() and not right_hit.is_empty():
							bot_route_side = 1.0
						elif right_hit.is_empty() and not left_hit.is_empty():
							bot_route_side = -1.0
						elif not left_hit.is_empty() and not right_hit.is_empty():
							bot_route_side *= -1.0
						side = tangent * bot_route_side
						bot_route_repath = 0.45
					direction = (direction * 0.55 + normal * 0.35 + side * 0.9).normalized()
			else:
				bot_route_repath = 0.0

			bot.velocity.x = direction.x * 5.6 * skill.speed
			bot.velocity.z = direction.z * 5.6 * skill.speed
		else:
			# Active combat strafing perpendicular to the player line-of-sight with randomized direction switching (1.2–2.4s intervals)
			bot_strafe_timer -= delta
			if bot_strafe_timer <= 0.0:
				bot_strafe_timer = randf_range(1.2, 2.4)
				bot_strafe_dir = -bot_strafe_dir if randf() < 0.85 else bot_strafe_dir

			var los_dir := Vector3(to_player.x, 0, to_player.z).normalized()
			var strafe_vec := Vector3(-los_dir.z, 0, los_dir.x) * bot_strafe_dir

			# Tactical spacing
			if distance > 18.0:
				strafe_vec = (strafe_vec * 0.65 + los_dir * 0.55).normalized()
			elif distance < 6.5:
				strafe_vec = (strafe_vec * 0.65 - los_dir * 0.55).normalized()

			# Check wall obstruction in strafe path
			var wall_probe := PhysicsRayQueryParameters3D.create(eye, eye + strafe_vec * 2.0)
			wall_probe.exclude = [bot.get_rid(), player.get_rid()]
			if not game.get_world_3d().direct_space_state.intersect_ray(wall_probe).is_empty():
				bot_strafe_dir = -bot_strafe_dir
				strafe_vec = Vector3(-los_dir.z, 0, los_dir.x) * bot_strafe_dir

			bot.velocity.x = strafe_vec.x * 6.4 * skill.speed
			bot.velocity.z = strafe_vec.z * 6.4 * skill.speed

	if not bot.is_on_floor():
		bot.velocity.y -= game.arena_gravity * game.gravity_scale(bot.global_position) * delta
	else:
		bot.velocity.y = 0.0
		if distance > 4.0 and (randf() < 0.008 or (bot.get_slide_collision_count() > 0 and randf() < 0.025)):
			bot.velocity.y = game.arena_jump * 0.85

	bot.move_and_slide()
	_update_bot_chassis_rotation(delta)

	# Dodgeable Plasma Bolt Firing with line of sight (replaces instantaneous raycast)
	seen_for = 0.0 if sight_blocked else seen_for + delta
	if distance < (90.0 if gun == 3 else 36.0) and bot_fire_wait <= 0.0 and seen_for >= skill.react:
		var pace := [1.0, 1.5, 1.35, 2.2, 0.4, 2.4, 1.2, 1.1, 1.7, 2.0, 1.3, 1.6, 1.2, 1.8]
		_choose_gun(distance)
		bot_fire_wait = randf_range(1.05, 1.35) * skill.rate * pace[clampi(gun, 0, pace.size() - 1)]
		_bot_fire(distance)

func _update_bot_chassis_rotation(delta: float) -> void:
	if not is_instance_valid(bot) or not is_instance_valid(player):
		return
	var horiz_vel := Vector2(bot.velocity.x, bot.velocity.z)
	var to_p := player.global_position - bot.global_position
	to_p.y = 0.0
	if to_p.length_squared() < 0.001:
		return
	var player_yaw := atan2(-to_p.x, -to_p.z)

	if horiz_vel.length() > 0.6:
		var move_yaw := atan2(-bot.velocity.x, -bot.velocity.z)
		bot.rotation.y = lerp_angle(bot.rotation.y, move_yaw, clampf(delta * 7.5, 0.0, 1.0))
	else:
		bot.rotation.y = lerp_angle(bot.rotation.y, player_yaw, clampf(delta * 5.0, 0.0, 1.0))

	var yaw_diff := wrapf(player_yaw - bot.rotation.y, -PI, PI)
	if absf(yaw_diff) > 1.3:
		bot.rotation.y = lerp_angle(bot.rotation.y, player_yaw, clampf(delta * 8.5, 0.0, 1.0))

func _update_bot_procedural_rig(delta: float) -> void:
	if not is_instance_valid(bot) or not is_instance_valid(bot_torso_pivot):
		return

	var horiz_vel := Vector2(bot.velocity.x, bot.velocity.z)
	var speed := horiz_vel.length()
	var on_floor := bot.is_on_floor()

	# 1. Ground Locomotion leg swing & arm counter-pump proportional to horizontal velocity
	if on_floor and speed > 0.4:
		bot_walk_phase += delta * speed * 2.2
		var leg_swing := sin(bot_walk_phase) * 0.52 * clampf(speed / 6.0, 0.45, 1.0)
		var arm_swing := -leg_swing * 0.70

		bot_airborne_blend = move_toward(bot_airborne_blend, 0.0, delta * 5.0)

		if is_instance_valid(bot_left_hip_pivot):
			bot_left_hip_pivot.rotation.x = leg_swing
			bot_left_knee_pivot.rotation.x = maxf(0.0, -leg_swing * 0.95)
			bot_left_foot_pivot.rotation.x = -leg_swing * 0.25
			bot_left_hip_pivot.rotation.z = 0.0

		if is_instance_valid(bot_right_hip_pivot):
			bot_right_hip_pivot.rotation.x = -leg_swing
			bot_right_knee_pivot.rotation.x = maxf(0.0, leg_swing * 0.95)
			bot_right_foot_pivot.rotation.x = leg_swing * 0.25
			bot_right_hip_pivot.rotation.z = 0.0

		if is_instance_valid(bot_left_shoulder_pivot):
			bot_left_shoulder_pivot.rotation.x = arm_swing
			bot_left_shoulder_pivot.rotation.z = 0.0
		if is_instance_valid(bot_right_shoulder_pivot):
			bot_right_shoulder_pivot.rotation.x = -arm_swing * 0.25
			bot_right_shoulder_pivot.rotation.z = 0.0

	elif on_floor:
		# Neutral stance resting decay
		bot_airborne_blend = move_toward(bot_airborne_blend, 0.0, delta * 5.0)
		if is_instance_valid(bot_left_hip_pivot):
			bot_left_hip_pivot.rotation.x = move_toward(bot_left_hip_pivot.rotation.x, 0.0, delta * 4.0)
			bot_left_knee_pivot.rotation.x = move_toward(bot_left_knee_pivot.rotation.x, 0.0, delta * 4.0)
			bot_left_foot_pivot.rotation.x = move_toward(bot_left_foot_pivot.rotation.x, 0.0, delta * 4.0)
			bot_left_hip_pivot.rotation.z = 0.0
		if is_instance_valid(bot_right_hip_pivot):
			bot_right_hip_pivot.rotation.x = move_toward(bot_right_hip_pivot.rotation.x, 0.0, delta * 4.0)
			bot_right_knee_pivot.rotation.x = move_toward(bot_right_knee_pivot.rotation.x, 0.0, delta * 4.0)
			bot_right_foot_pivot.rotation.x = move_toward(bot_right_foot_pivot.rotation.x, 0.0, delta * 4.0)
			bot_right_hip_pivot.rotation.z = 0.0
		if is_instance_valid(bot_left_shoulder_pivot):
			bot_left_shoulder_pivot.rotation.x = move_toward(bot_left_shoulder_pivot.rotation.x, 0.0, delta * 4.0)
			bot_left_shoulder_pivot.rotation.z = 0.0
		if is_instance_valid(bot_right_shoulder_pivot):
			bot_right_shoulder_pivot.rotation.x = move_toward(bot_right_shoulder_pivot.rotation.x, 0.0, delta * 4.0)
			bot_right_shoulder_pivot.rotation.z = 0.0
	else:
		# 2. Airborne leap-tuck pose during jump pad lifts and falls
		bot_airborne_blend = move_toward(bot_airborne_blend, 1.0, delta * 4.5)
		if is_instance_valid(bot_left_hip_pivot):
			bot_left_hip_pivot.rotation.x = lerpf(bot_left_hip_pivot.rotation.x, -0.45, bot_airborne_blend)
			bot_left_knee_pivot.rotation.x = lerpf(bot_left_knee_pivot.rotation.x, 0.85, bot_airborne_blend)
			bot_left_foot_pivot.rotation.x = lerpf(bot_left_foot_pivot.rotation.x, 0.35, bot_airborne_blend)
			bot_left_hip_pivot.rotation.z = lerpf(bot_left_hip_pivot.rotation.z, -0.15, bot_airborne_blend)
		if is_instance_valid(bot_right_hip_pivot):
			bot_right_hip_pivot.rotation.x = lerpf(bot_right_hip_pivot.rotation.x, -0.35, bot_airborne_blend)
			bot_right_knee_pivot.rotation.x = lerpf(bot_right_knee_pivot.rotation.x, 0.75, bot_airborne_blend)
			bot_right_foot_pivot.rotation.x = lerpf(bot_right_foot_pivot.rotation.x, 0.30, bot_airborne_blend)
			bot_right_hip_pivot.rotation.z = lerpf(bot_right_hip_pivot.rotation.z, 0.15, bot_airborne_blend)
		if is_instance_valid(bot_left_shoulder_pivot):
			bot_left_shoulder_pivot.rotation.x = lerpf(bot_left_shoulder_pivot.rotation.x, -0.30, bot_airborne_blend)
			bot_left_shoulder_pivot.rotation.z = lerpf(bot_left_shoulder_pivot.rotation.z, -0.35, bot_airborne_blend)
		if is_instance_valid(bot_right_shoulder_pivot):
			bot_right_shoulder_pivot.rotation.z = lerpf(bot_right_shoulder_pivot.rotation.z, 0.20, bot_airborne_blend)

	# 3. Torso Aiming Tracking (aim pitch and independent torso aim yaw tracking the player)
	var to_player := (player.global_position + Vector3(0, 1.4, 0)) - (bot.global_position + Vector3(0, 1.2, 0))
	var h_dist := Vector2(to_player.x, to_player.z).length()
	var aim_pitch := -atan2(to_player.y, maxf(0.1, h_dist))
	aim_pitch = clampf(aim_pitch, -0.85, 0.85)

	# Compute independent torso yaw offset toward the player relative to bot chassis orientation
	var target_world_yaw := atan2(-to_player.x, -to_player.z)
	var raw_yaw_offset := wrapf(target_world_yaw - bot.rotation.y, -PI, PI)
	var aim_yaw := clampf(raw_yaw_offset, -1.35, 1.35)

	# 4. Kinetic Hit-Flinch Recoil Offsets decay smoothly
	bot_flinch_pitch = move_toward(bot_flinch_pitch, 0.0, delta * 2.8)
	bot_flinch_yaw = move_toward(bot_flinch_yaw, 0.0, delta * 2.8)
	bot_flinch_offset = bot_flinch_offset.move_toward(Vector3.ZERO, delta * 2.0)

	bot_torso_pivot.position = Vector3(0, 0.88, 0) + bot_flinch_offset
	bot_torso_pivot.rotation.x = aim_pitch + bot_flinch_pitch
	bot_torso_pivot.rotation.y = aim_yaw + bot_flinch_yaw

	if is_instance_valid(bot_head_pivot):
		bot_head_pivot.rotation.x = 0.0
		var head_extra_yaw := clampf(raw_yaw_offset - aim_yaw, -0.45, 0.45)
		bot_head_pivot.rotation.y = head_extra_yaw

# What each gun does in a bot's hands, scaled by its skill.
func _bot_fire(distance: float) -> void:
	var hit: int = skill.damage
	var fast: float = skill.bolt
	match gun:
		1:
			_bot_fire_plasma_bolt(mini(45, hit * 2), fast * 0.85, skill.spread, 2.4)
		2:
			if distance > 20.0:
				_bot_fire_plasma_bolt(hit, fast, skill.spread, 1.0)
			else:
				for i in 5:
					_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.45)), fast, skill.spread + distance * 0.07, 0.6)
		4:
			# No beam for bots: a fast stream of light bolts.
			_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.5)), fast * 1.8, skill.spread, 0.7)
		3:
			_bot_fire_plasma_bolt(mini(75, hit * 3), 160.0, skill.spread * 0.6, 1.0)
			game._play_cue_3d("sniper", bot.global_position + Vector3.UP)
		5:
			# Railgun: one hard, very fast bolt.
			_bot_fire_plasma_bolt(mini(80, hit * 4), 190.0, skill.spread * 0.5, 1.0)
		6:
			# Nailer: a quick, weak stream.
			_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.4)), fast * 1.6, skill.spread * 1.3, 0.6)
		7:
			_bot_fire_plasma_bolt(roundi(hit * 1.3), fast * 1.2, skill.spread, 0.9)
		8, 11, 13:
			# Lobbed explosives: slow, fat, heavy.
			_bot_fire_plasma_bolt(mini(60, hit * 3), fast * 0.55, skill.spread, 2.2)
		9:
			_bot_fire_plasma_bolt(mini(55, roundi(hit * 2.5)), fast * 0.75, skill.spread, 2.0)
		10, 12:
			for i in 2:
				_bot_fire_plasma_bolt(roundi(hit * 1.1), fast * 1.1, skill.spread + distance * 0.04, 1.3)
		_:
			_bot_fire_plasma_bolt(hit, fast, skill.spread, 1.0)

# Swap to the best gun it owns for the range, with a short delay for the swap.
func _choose_gun(distance: float) -> void:
	var wanted: Array = FAR_GUNS if distance > 45.0 else (NEAR_GUNS if distance < 10.0 else MID_GUNS)
	var pick := 0
	for kind in wanted:
		if arsenal.has(kind):
			pick = kind
			break
	if pick == 0 and gun != 0 and arsenal.has(gun) and not (distance > 45.0 or distance < 10.0):
		return
	if pick != gun:
		_hold(pick)
		bot_fire_wait = maxf(bot_fire_wait, 0.25)

# The grapple: when its target is well above, it hooks something overhead and is pulled up,
# as a player does (same pull, top speed and range).
func _try_hook() -> void:
	if hook_cooldown > 0.0 or not bot.is_on_floor() or orbital_bot_lift or not is_instance_valid(player) or player == bot:
		return
	var up: float = player.global_position.y - bot.global_position.y
	var flat := Vector2(player.global_position.x - bot.global_position.x, player.global_position.z - bot.global_position.z).length()
	if up < 5.0 or flat > 60.0 or randf() > 0.06:
		return
	var eye := bot.global_position + Vector3.UP * 1.4
	var aim: Vector3 = player.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(eye, eye + (aim - eye).normalized() * game.GRAPPLE_RANGE)
	query.exclude = [bot.get_rid(), player.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	hook_cooldown = randf_range(3.0, 6.0)
	if hit.is_empty() or not (hit.collider is StaticBody3D) or hit.collider.has_meta("slick") or hit.collider.has_meta("knot"):
		return
	if hit.position.y < bot.global_position.y + 3.0:
		return
	hook_anchor = hit.position
	hook_time = 1.8
	_clear_bot_route()
	_make_hook_line()
	game._play_cue_3d("grapple_fire", bot.global_position + Vector3.UP)

func _swing(delta: float) -> void:
	hook_time -= delta
	var toward: Vector3 = hook_anchor - (bot.global_position + Vector3.UP * 1.2)
	if toward.length() < 2.6 or hook_time <= 0.0:
		# Let go with a lift, as the player's hook does.
		bot.velocity.y = maxf(bot.velocity.y, 5.0)
		_end_hook()
		return
	bot.velocity += toward.normalized() * game.GRAPPLE_PULL * delta
	bot.velocity.y -= game.arena_gravity * 0.15 * delta
	bot.velocity = bot.velocity.limit_length(game.GRAPPLE_TOP_SPEED)
	bot.move_and_slide()
	_update_bot_chassis_rotation(delta)
	_update_hook_line()
	if hook_time < 1.5 and bot.is_on_floor():
		_end_hook()

func _end_hook() -> void:
	hook_time = 0.0
	hook_cooldown = maxf(hook_cooldown, randf_range(3.0, 6.0))
	if is_instance_valid(hook_line):
		hook_line.queue_free()
	hook_line = null

func _make_hook_line() -> void:
	hook_line = Node3D.new()
	hook_line.name = "BotGrappleLine"
	game.add_child(hook_line)
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.07, 1.0)
	beam.mesh = box
	var material := ArenaBuilder.palette_material("cyan")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = material
	hook_line.add_child(beam)
	_update_hook_line()

func _update_hook_line() -> void:
	if not is_instance_valid(hook_line):
		return
	var start: Vector3 = bot.global_position + Vector3.UP * 1.2
	var span := start.distance_to(hook_anchor)
	if span < 0.05:
		return
	hook_line.global_position = (start + hook_anchor) * 0.5
	var dir := (hook_anchor - start).normalized()
	hook_line.look_at(hook_anchor, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
	hook_line.scale = Vector3(1, 1, span)

func _bot_fire_plasma_bolt(amount: int, speed: float, wild: float, bulk: float) -> void:
	var muzzle_pos: Vector3
	if is_instance_valid(bot_carbine_muzzle):
		muzzle_pos = bot_carbine_muzzle.global_position
	else:
		muzzle_pos = bot.global_position + Vector3(0.35, 1.25, -0.3)
	if is_instance_valid(bot_carbine_muzzle):
		var flash = game._sprite_quad(bot_carbine_muzzle, "amber_flash", Vector2.ONE * randf_range(0.45, 0.65))
		flash.rotation.z = randf() * TAU
		game.get_tree().create_timer(0.1).timeout.connect(flash.queue_free)

	var low: bool = player == game.player and game.crouching
	var target := player.global_position + Vector3(randf_range(-wild, wild), (0.65 if low else 1.0) + randf_range(-wild, wild) * 0.8, randf_range(-wild, wild))
	var dir := (target - muzzle_pos).normalized()

	var bolt := Node3D.new()
	bolt.name = "BotPlasmaBolt"

	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.055
	cyl.height = 0.42
	mesh_inst.mesh = cyl
	mesh_inst.rotation.x = PI * 0.5
	var bolt_mat := ArenaBuilder.palette_material("amber")
	mesh_inst.material_override = bolt_mat
	bolt.add_child(mesh_inst)

	var core_mesh := MeshInstance3D.new()
	var core_sph := SphereMesh.new()
	core_sph.radius = 0.08
	core_sph.height = 0.16
	core_mesh.mesh = core_sph
	var core_mat := ArenaBuilder.create_material(Color(1.0, 0.85, 0.35), 0.1, 0.1, Color(1.0, 0.90, 0.45), 5.5)
	core_mesh.material_override = core_mat
	bolt.add_child(core_mesh)
	var halo = game._sprite_quad(bolt, "glow", Vector2.ONE * 0.65)
	var halo_mat: StandardMaterial3D = halo.material_override
	halo_mat.albedo_color = Color(1.0, 0.36, 0.08, 0.85)

	var bolt_light := OmniLight3D.new()
	bolt_light.light_color = ArenaBuilder.AMBER
	bolt_light.light_energy = 1.6
	bolt_light.omni_range = 3.5
	# A burst of shards lights the room once, not five times.
	if bulk >= 1.0:
		bolt.add_child(bolt_light)
	else:
		bolt_light.free()

	game.add_child(bolt)
	bolt.global_position = muzzle_pos
	bolt.look_at(muzzle_pos + dir, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT)
	bolt.scale = Vector3.ONE * bulk
	if gun == 3:
		game._spawn_sniper_trail(muzzle_pos, muzzle_pos + dir * muzzle_pos.distance_to(target))

	game.bot_projectiles.append({
		"node": bolt,
		"velocity": dir * speed,
		"owner": id,
		"damage": amount,
		"life": 2.5,
		"origin": muzzle_pos
	})
	game._play_cue_3d("bot_plasma", muzzle_pos)
	if game.mp.connected():
		game.mp.send({"t": "fx", "w": 4 if gun == 3 else 3, "o": [muzzle_pos.x, muzzle_pos.y, muzzle_pos.z], "d": [dir.x, dir.y, dir.z]})

func _clear_bot_route() -> void:
	bot_route_active = false
	bot_bridge_route_active = false
	bot_route_on_ramp = false
	bot_bridge_route_on_ramp = false
	bot_route_mode = "direct"

func _find_nearest_jump_pad(bot_pos: Vector3) -> Dictionary:
	var best_pad: Dictionary = {}
	var best_dist := 9999.0
	for pad in game.jump_pads:
		var d: float = bot_pos.distance_to(pad.pos)
		# A pad overhead needs its own climb first: cost it as the detour it is.
		d += maxf(0.0, pad.pos.y - bot_pos.y - 1.5) * 5.0
		if d < best_dist:
			best_dist = d
			best_pad = pad
	return best_pad

func _find_nearest_ramp(bot_pos: Vector3, player_pos: Vector3) -> Dictionary:
	var best_ramp: Dictionary = {}
	var best_cost := 9999.0
	for ramp in game.ramps:
		var entry: Vector3 = ramp.entry
		var landing: Vector3 = ramp.landing
		var cost: float = bot_pos.distance_to(entry) + entry.distance_to(landing) + landing.distance_to(player_pos)
		# An entry overhead is not a way up: favour ramps whose foot is at our level.
		cost += maxf(0.0, entry.y - bot_pos.y - 1.0) * 12.0
		if cost < best_cost:
			best_cost = cost
			best_ramp = ramp
	return best_ramp
