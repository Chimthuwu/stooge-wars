extends Node3D

const ArenaBuilder := preload("res://arena_builder.gd")
const TextureFactory := preload("res://texture_factory.gd")
const DeadhallLevel := preload("res://deadhall_level.gd")
const Multiplayer := preload("res://mp.gd")

const TARGET_FRAGS := 10
const MAX_SPEED := 12.0
const GROUND_ACCEL := 54.0
const AIR_ACCEL := 6.5
const GROUND_FRICTION := 18.0
const JUMP := 7.6
const GRAVITY := 15.0
const SPRINT_SPEED := 16.0
const CROUCH_SPEED := 6.0
const AIM_SPEED := 8.0
const HIP_FOV := 75.0
const AIM_FOV := 48.0
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.15
const STAND_EYE := 1.55
const CROUCH_EYE := 0.95
const SLIDE_SPEED := 22.0
const SLIDE_TIME := 0.65
const SLIDE_COOLDOWN := 0.9
const KICK_DAMAGE := 40
const KICK_REACH := 2.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12
# Preview regression checklist for every milestone: coyote 0.10s, jump buffer
# 0.12s, one air jump; right-click launcher swap; 1/2/3 weapon switching;
# arena rotation through all four arenas including SKYRIG; Q hook, spent-air-jump glide,
# mantle clearance, and void respawn.

# Future space tuning: g=7, ground=6.2, air=5.4. Ideal continuous
# apexes are 6.2²/(2*7)=2.75 m and, with the air jump at the first
# apex, 2.75 + 5.4²/(2*7)=4.83 m. Discrete physics and early
# air jumps reduce these heights; future routes need generous margins.
var arena_gravity := GRAVITY
var arena_jump := JUMP
var arena_air_jump := JUMP
var arena_dodge_speed := 10.0
var arena_dodge_time := 0.20
var arena_dodge_cooldown := 0.8
var dodge_time_left := 0.0
var dodge_cooldown_left := 0.0
var movement_clock := 0.0
var last_left_tap := -1.0
var last_right_tap := -1.0
var grapple_cooldown_left := 0.0
var grapple_attached := false
var grapple_anchor := Vector3.ZERO
var grapple_time_left := 0.0
var grapple_line: Node3D
var grapple_requested := false
var glide_hold_time := 0.0
var gliding := false
var mantle_cooldown_left := 0.0
var mantle_time := 0.0
var mantle_start := Vector3.ZERO
var mantle_top := Vector3.ZERO
var mantle_end := Vector3.ZERO
var jumps_used := 0
var coyote_left := 0.0
var jump_buffer_left := 0.0

# Backward-compatible spawn constants (defaults to Bridgeworks)
const PLAYER_SPAWN := Vector3(-38, 1, 0)
const BOT_SPAWN := Vector3(38, 1, 0)

var player: CharacterBody3D
var camera: Camera3D
var bot: CharacterBody3D
var bot_mesh: MeshInstance3D
var bot_base_material: StandardMaterial3D

# Overhauled Articulated Cybernetic Rival Rig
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

# Bot Procedural Animation Blending State
var bot_walk_phase := 0.0
var bot_airborne_blend := 0.0
var bot_flinch_pitch := 0.0
var bot_flinch_yaw := 0.0
var bot_flinch_offset := Vector3.ZERO

# Bot Tactical Combat & Reactive Evasion State
var bot_strafe_timer := 1.6
var bot_strafe_dir := 1.0
var bot_evasion_cooldown := 0.0
var bot_projectiles: Array[Dictionary] = []
var impact_marks: Array[Node3D] = []
var rifle_core_mat: StandardMaterial3D
var launcher_core_mat: StandardMaterial3D

var hud: CanvasLayer
var health_label: Label
var ammo_label: Label
var score_label: Label
var notice_label: Label
var notice_plate: Control
var health_value: Label
var rifle_value: Label
var rocket_value: Label
var flak_value: Label
var weapon_tag: Label
var player_score_value: Label
var bot_score_value: Label
var screen: Control
var weapon_art: Control
var muzzle_flash: Control
var damage_vignette: Control
var hitmarker: Control

# 3D Viewmodels & Procedural Animation Rig
var viewmodel_container: Node3D
var viewmodel_rifle: Node3D
var viewmodel_launcher: Node3D
var viewmodel_flak: Node3D
var viewmodel_flash_light: OmniLight3D
var rifle_muzzle_flash_geo: Node3D
var launcher_muzzle_flash_geo: Node3D
var flak_muzzle_flash_geo: Node3D
var rifle_barrel_heat_mat: StandardMaterial3D
var launcher_bore_heat_mat: StandardMaterial3D
var flak_bore_heat_mat: StandardMaterial3D

var viewmodel_recoil_pos := Vector3.ZERO
var viewmodel_recoil_rot := 0.0
var vm_bob_phase := 0.0
var vm_bob_offset := Vector3.ZERO
var vm_sway_pos := Vector3.ZERO
var vm_sway_rot := Vector3.ZERO

# Procedural Weapon Switching Transition State
enum SwitchState { NONE, LOWERING, RAISING }
var switch_state := SwitchState.NONE
var switch_timer := 0.0
var target_weapon := 0
var queued_rocket_fire := false
var vm_switch_offset_y := 0.0
var vm_switch_rot_x := 0.0
const SWITCH_DROP_TIME := 0.15
const SWITCH_RISE_TIME := 0.15
const SWITCH_DROP_OFFSET := -0.30

# Dynamic Barrel Heat Values
var rifle_heat := 0.0
var launcher_heat := 0.0
var flak_heat := 0.0

const VM_REST_POS := Vector3(0.24, -0.22, -0.42)

var health := 100
var ammo := 40
var rocket_ammo := 8
var flak_ammo := 8
var selected_weapon := 0
var rocket_wait := 0.0
var fire_wait := 0.0
var flak_wait := 0.0
var bot_fire_wait := 0.0

var projectiles: Array[Dictionary] = []
var flak_pellets: Array[Dictionary] = []
const FLAK_POOL_SIZE := 64
var flak_shards: Array[Node3D] = []
var flak_sparks: Array[CPUParticles3D] = []
var flak_shard_cursor := 0
var flak_spark_cursor := 0
var master_volume := 0.8
var notice_time := 0.0
var notice_tier := 0
var damage_notice_left := 0.0
var player_score := 0
var bot_score := 0
var mouse_sensitivity := 0.002
var game_state := "title"
var hud_detail_level := 2

var arena_choice := 0
var arena_root: Node3D
var arena_info: Dictionary = {}
var arena_selector: Button
var world_environment: WorldEnvironment
var arena_sky_material: PanoramaSkyMaterial
var arena_key_light: DirectionalLight3D

var pickup_nodes: Array[Node3D] = []
var pickups: Array[Dictionary] = []
var jump_pads: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var player_jump_cooldown := 0.0
var deadhall_lava_timer := 0.0
var bot_deadhall_lava_timer := 0.0
var sky_pad_side := 0.0

var audio_players: Array[AudioStreamPlayer] = []
var audio_cursor := 0
var audio_players_3d: Array[AudioStreamPlayer3D] = []
var audio_cursor_3d := 0
var glide_audio: AudioStreamPlayer

# Bot Navigation & Fallback state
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

func get_player_spawn() -> Vector3:
	if arena_choice == 0:
		return Vector3(-38, 1, 0)
	elif arena_choice == 2:
		return Vector3(0, 1.2, -30)
	elif arena_choice == 3:
		return Vector3(0, 1.2, -38)
	elif arena_choice == 4:
		var points: Array = arena_info.get("spawn_points", [])
		if points.is_empty():
			return Vector3(-33, 1.0, -32)
		var enemy_pos := bot.global_position if is_instance_valid(bot) else Vector3(34, 1.0, 30)
		var best: Vector3 = points[0]
		var best_distance := -1.0
		for point in points:
			var candidate: Vector3 = point
			var distance := candidate.distance_squared_to(enemy_pos)
			if distance > best_distance:
				best = candidate
				best_distance = distance
		return best + Vector3.UP * 0.3
	else:
		return Vector3(0, 1, -36)

func get_bot_spawn() -> Vector3:
	if arena_choice == 0:
		return Vector3(38, 1, 0)
	elif arena_choice == 2:
		return Vector3(0, 1.2, 30)
	elif arena_choice == 3:
		return Vector3(0, 1.2, 38)
	elif arena_choice == 4:
		return arena_info.get("bot_spawn", Vector3(34, 1.0, 30))
	else:
		return Vector3(0, 1, 36)

var mp
var room_input: LineEdit
var lock_grace := 0.0
var player_shape: CollisionShape3D
var flashlight: SpotLight3D
var crouching := false
var crouch_held := false
var slide_time := 0.0
var slide_wait := 0.0
var slide_direction := Vector3.ZERO
var kick_landed := false
var kick_leg: Node3D
var aiming := false
var aim_blend := 0.0

func _ready() -> void:
	_prepare_effects()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_world()
	_setup_audio()
	_build_flak_pool()
	_build_hud()
	_make_player()
	_make_bot()
	_build_arena()
	mp = Multiplayer.new()
	mp.game = self
	add_child(mp)
	mp.changed.connect(_on_room_changed)
	_show_title()

func _process(delta: float) -> void:
	_update_stance(delta)
	if OS.has_feature("web") and game_state == "playing" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		lock_grace += delta
		if lock_grace > 0.4:
			lock_grace = 0.0
			game_state = "paused"
			_show_overlay("PAUSED", "Click resume to carry on")
	else:
		lock_grace = 0.0
	if game_state == "playing":
		camera.rotation.z = move_toward(camera.rotation.z, 0.0, delta * 0.35)
		if grapple_attached:
			_update_grapple_line()
		fire_wait = maxf(0.0, fire_wait - delta)
		rocket_wait = maxf(0.0, rocket_wait - delta)
		flak_wait = maxf(0.0, flak_wait - delta)
		player_jump_cooldown = maxf(0.0, player_jump_cooldown - delta)
		bot_fire_wait = maxf(0.0, bot_fire_wait - delta)
		
		_update_weapon_switching(delta)
		_update_barrel_heat(delta)
		_update_viewmodel_motion(delta)
		
		_update_projectiles(delta)
		_update_flak_pellets(delta)
		_update_bot_projectiles(delta)
		_update_pickups(delta)
		_update_hud()
		
		# Pulsing amber reactor core illumination in Reactor Foundry (energy >= 2.5 with 10m radius)
		if arena_choice == 1 and is_instance_valid(arena_root):
			var core_light: OmniLight3D = arena_root.find_child("ReactorCoreLight", true, false)
			if is_instance_valid(core_light):
				core_light.light_energy = 3.0 + sin(Time.get_ticks_msec() * 0.0035) * 0.45
		if is_instance_valid(arena_root):
			for pad_light in arena_root.find_children("PadGlow", "OmniLight3D", true, false):
				pad_light.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.004) * 0.6
		if arena_choice == 4:
			var lava_mat := ArenaBuilder.quake_material("lava")
			lava_mat.emission_energy_multiplier = 1.25 + sin(Time.get_ticks_msec() * 0.004) * 0.35
	else:
		if is_instance_valid(viewmodel_container):
			viewmodel_container.visible = false
	if is_instance_valid(glide_audio):
		if game_state == "playing" and gliding:
			if not glide_audio.playing:
				glide_audio.play()
		elif glide_audio.playing:
			glide_audio.stop()
	
	notice_time = maxf(0.0, notice_time - delta)
	damage_notice_left = maxf(0.0, damage_notice_left - delta)
	if notice_time <= 0.0:
		notice_tier = 0
		if is_instance_valid(notice_label):
			notice_label.text = ""
	if is_instance_valid(notice_plate):
		notice_plate.visible = not notice_label.text.is_empty() and (hud_detail_level == 3 or notice_label.text == "ELIMINATED — RESPAWNED")

func _update_viewmodel_motion(delta: float) -> void:
	if not is_instance_valid(viewmodel_container) or not is_instance_valid(player):
		return
	
	viewmodel_container.visible = (game_state == "playing")
	if not viewmodel_container.visible:
		return

	# 1. Recoil kickback decay
	viewmodel_recoil_pos = viewmodel_recoil_pos.move_toward(Vector3.ZERO, delta * 3.5)
	viewmodel_recoil_rot = move_toward(viewmodel_recoil_rot, 0.0, delta * 4.0)

	# 2. Sinusoidal Viewmodel Bobbing driven by ground velocity and stride timing
	var horiz_vel := Vector2(player.velocity.x, player.velocity.z)
	var speed := horiz_vel.length()
	if player.is_on_floor() and speed > 0.5:
		var stride_freq := 9.6 * clampf(speed / MAX_SPEED, 0.45, 1.25)
		vm_bob_phase += delta * stride_freq
		var bob_strength := clampf(speed / MAX_SPEED, 0.25, 1.0)
		var target_lateral := cos(vm_bob_phase) * 0.012 * bob_strength
		var target_vertical := sin(vm_bob_phase * 2.0) * 0.009 * bob_strength
		vm_bob_offset.x = move_toward(vm_bob_offset.x, target_lateral, delta * 0.15)
		vm_bob_offset.y = move_toward(vm_bob_offset.y, target_vertical, delta * 0.15)
	else:
		vm_bob_offset = vm_bob_offset.move_toward(Vector3.ZERO, delta * 0.06)

	# 3. Mouse look sway decay returning smoothly to resting position
	vm_sway_pos = vm_sway_pos.lerp(Vector3.ZERO, delta * 8.5)
	vm_sway_rot = vm_sway_rot.lerp(Vector3.ZERO, delta * 8.5)

	# 4. Composite final viewmodel transform
	var rest := VM_REST_POS.lerp(Vector3(0.0, -0.205, -0.36), aim_blend)
	viewmodel_container.position = rest + viewmodel_recoil_pos + (vm_bob_offset + vm_sway_pos) * (1.0 - 0.75 * aim_blend) + Vector3(0, vm_switch_offset_y, 0)
	viewmodel_container.rotation = Vector3(viewmodel_recoil_rot + vm_sway_rot.x + vm_switch_rot_x, vm_sway_rot.y, vm_sway_rot.z)

func _update_weapon_switching(delta: float) -> void:
	if switch_state == SwitchState.LOWERING:
		switch_timer -= delta
		var progress := 1.0 - clampf(switch_timer / SWITCH_DROP_TIME, 0.0, 1.0)
		var curve := progress * progress
		vm_switch_offset_y = curve * SWITCH_DROP_OFFSET
		vm_switch_rot_x = -curve * 0.32
		if switch_timer <= 0.0:
			selected_weapon = target_weapon
			_switch_weapon_model(selected_weapon)
			_play_cue("switch")
			_update_hud()
			switch_state = SwitchState.RAISING
			switch_timer = SWITCH_RISE_TIME
	elif switch_state == SwitchState.RAISING:
		switch_timer -= delta
		var progress := clampf(switch_timer / SWITCH_RISE_TIME, 0.0, 1.0)
		var curve := progress * progress
		vm_switch_offset_y = curve * SWITCH_DROP_OFFSET
		vm_switch_rot_x = -curve * 0.32
		if switch_timer <= 0.0:
			vm_switch_offset_y = 0.0
			vm_switch_rot_x = 0.0
			switch_state = SwitchState.NONE
			if queued_rocket_fire:
				queued_rocket_fire = false
				if selected_weapon == 1:
					_fire_rocket()

func _request_weapon_switch(new_weapon: int, queue_fire: bool = false) -> void:
	if queue_fire:
		queued_rocket_fire = true
	if new_weapon == selected_weapon:
		if switch_state == SwitchState.NONE:
			if queue_fire and new_weapon == 1:
				queued_rocket_fire = false
				_fire_rocket()
			return
		elif switch_state == SwitchState.LOWERING:
			target_weapon = new_weapon
			switch_state = SwitchState.RAISING
			var curr := 1.0 - clampf(switch_timer / SWITCH_DROP_TIME, 0.0, 1.0)
			switch_timer = SWITCH_RISE_TIME * curr
			return

	target_weapon = new_weapon
	if switch_state == SwitchState.NONE:
		switch_state = SwitchState.LOWERING
		switch_timer = SWITCH_DROP_TIME
		_play_cue("switch")
	elif switch_state == SwitchState.RAISING:
		switch_state = SwitchState.LOWERING
		var curr := clampf(switch_timer / SWITCH_RISE_TIME, 0.0, 1.0)
		switch_timer = SWITCH_DROP_TIME * (1.0 - curr)

func _update_barrel_heat(delta: float) -> void:
	# Cool down smoothly over 1.75s of non-firing
	rifle_heat = maxf(0.0, rifle_heat - delta / 1.75)
	launcher_heat = maxf(0.0, launcher_heat - delta / 1.75)
	flak_heat = maxf(0.0, flak_heat - delta / 1.75)
	var pulse := 2.2 + sin(Time.get_ticks_msec() * 0.003) * 0.45
	if is_instance_valid(rifle_core_mat):
		rifle_core_mat.emission_energy_multiplier = pulse
	if is_instance_valid(launcher_core_mat):
		launcher_core_mat.emission_energy_multiplier = pulse
	
	if is_instance_valid(rifle_barrel_heat_mat):
		rifle_barrel_heat_mat.emission_enabled = rifle_heat > 0.001
		rifle_barrel_heat_mat.emission = ArenaBuilder.AMBER
		rifle_barrel_heat_mat.emission_energy_multiplier = rifle_heat * 4.2
		
	if is_instance_valid(launcher_bore_heat_mat):
		launcher_bore_heat_mat.emission_enabled = launcher_heat > 0.001
		launcher_bore_heat_mat.emission = ArenaBuilder.AMBER
		launcher_bore_heat_mat.emission_energy_multiplier = launcher_heat * 4.8
	if is_instance_valid(flak_bore_heat_mat):
		flak_bore_heat_mat.emission_enabled = flak_heat > 0.001
		flak_bore_heat_mat.emission = ArenaBuilder.AMBER
		flak_bore_heat_mat.emission_energy_multiplier = flak_heat * 5.0

func _set_crouch(wanted: bool) -> void:
	if wanted == crouching:
		return
	# Stay down while something is overhead.
	if not wanted and player.test_move(player.global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)):
		return
	crouching = wanted
	var capsule: CapsuleShape3D = player_shape.shape
	capsule.height = CROUCH_HEIGHT if crouching else STAND_HEIGHT
	player_shape.position.y = capsule.height * 0.5

func _start_slide() -> void:
	slide_direction = Vector3(player.velocity.x, 0, player.velocity.z).normalized()
	slide_time = SLIDE_TIME
	slide_wait = SLIDE_COOLDOWN
	kick_landed = false
	kick_leg.visible = true
	kick_leg.position = Vector3(-0.2, -0.62, -0.35)
	kick_leg.rotation.x = 0.12
	camera.rotation.z = deg_to_rad(5.0)
	_play_cue("dodge")

func _end_slide() -> void:
	slide_time = 0.0
	if is_instance_valid(kick_leg):
		kick_leg.visible = false

func _update_slide_kick(delta: float) -> void:
	slide_time -= delta
	kick_leg.position = kick_leg.position.lerp(Vector3(-0.22, -0.4, -0.85), minf(1.0, delta * 16.0))
	if not kick_landed:
		for enemy in _enemies():
			var to_enemy: Vector3 = enemy.global_position - player.global_position
			var flat := Vector3(to_enemy.x, 0, to_enemy.z)
			if flat.length() <= KICK_REACH and absf(to_enemy.y) < 1.6 and flat.normalized().dot(slide_direction) > 0.4:
				kick_landed = true
				if enemy == bot:
					bot.move_and_collide(slide_direction * 1.5)
					bot.velocity.y = 6.0
				_trigger_hitmarker()
				_play_cue_3d("blast", enemy.global_position)
				_feedback("SLIDE KICK", 1.2, 2)
				_damage_enemy(enemy, KICK_DAMAGE, enemy.global_position, true)
				break
	if slide_time <= 0.0:
		_end_slide()

func _stance_speed(input_dir: Vector2) -> float:
	if crouching:
		return CROUCH_SPEED
	if aiming:
		return AIM_SPEED
	if Input.is_physical_key_pressed(KEY_SHIFT) and input_dir.y < -0.1:
		return SPRINT_SPEED
	return MAX_SPEED

func _update_stance(delta: float) -> void:
	aiming = game_state == "playing" and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 7.0)
	var running := Vector2(player.velocity.x, player.velocity.z).length() > MAX_SPEED + 0.5
	var wide := HIP_FOV + (6.0 if running and player.is_on_floor() else 0.0)
	camera.fov = lerpf(camera.fov, lerpf(wide, AIM_FOV, aim_blend), minf(1.0, delta * 14.0))
	camera.position.y = move_toward(camera.position.y, CROUCH_EYE if crouching else STAND_EYE, delta * 4.5)

func _physics_process(delta: float) -> void:
	if game_state != "playing":
		return
	
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (player.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var grounded := player.is_on_floor()
	var crouch_key := Input.is_physical_key_pressed(KEY_C)
	slide_wait = maxf(0.0, slide_wait - delta)
	if crouch_key and not crouch_held and grounded and slide_wait <= 0.0 and not grapple_attached and not aiming 			and Input.is_physical_key_pressed(KEY_SHIFT) and input_dir.y < -0.1 			and Vector2(player.velocity.x, player.velocity.z).length() >= MAX_SPEED - 0.5:
		_start_slide()
	crouch_held = crouch_key
	_set_crouch(crouch_key or slide_time > 0.0)
	var wish_speed := _stance_speed(input_dir)
	movement_clock += delta
	dodge_time_left = maxf(0.0, dodge_time_left - delta)
	dodge_cooldown_left = maxf(0.0, dodge_cooldown_left - delta)
	grapple_cooldown_left = maxf(0.0, grapple_cooldown_left - delta)
	mantle_cooldown_left = maxf(0.0, mantle_cooldown_left - delta)
	if mantle_time > 0.0:
		_update_mantle(delta)
		_update_bot(delta)
		_update_bot_procedural_rig(delta)
		return
	if grapple_requested:
		grapple_requested = false
		_toggle_grapple()
	var hook_jump := grapple_attached and Input.is_action_just_pressed("jump")
	if hook_jump:
		_release_grapple()
		player.velocity.y += 3.0
		jump_buffer_left = 0.0
	if grounded:
		jumps_used = 0
		coyote_left = COYOTE_TIME
	else:
		coyote_left = maxf(0.0, coyote_left - delta)
		if coyote_left <= 0.0 and jumps_used == 0:
			# Walking off a ledge spends the ground jump after coyote time.
			jumps_used = 1
	jump_buffer_left = maxf(0.0, jump_buffer_left - delta)
	if slide_time > 0.0 and (grapple_attached or Input.is_action_just_pressed("jump")):
		_end_slide()
	if Input.is_action_just_pressed("jump") and not hook_jump:
		jump_buffer_left = JUMP_BUFFER_TIME
		gliding = false
	
	if grapple_attached:
		grapple_time_left -= delta
		var toward_anchor := grapple_anchor - (player.global_position + Vector3.UP * 0.9)
		if toward_anchor.length() <= 1.8 or toward_anchor.length() > 30.0 or grapple_time_left <= 0.0:
			_release_grapple()
		else:
			player.velocity = toward_anchor.normalized() * 18.0 + direction * 2.0
	elif slide_time > 0.0:
		var glide := slide_direction * lerpf(MAX_SPEED, SLIDE_SPEED, clampf(slide_time / SLIDE_TIME, 0.0, 1.0))
		player.velocity.x = glide.x
		player.velocity.z = glide.z
		if not grounded:
			player.velocity.y -= arena_gravity * delta
		_update_slide_kick(delta)
		if game_state != "playing":
			return
	elif grounded and dodge_time_left <= 0.0:
		if input_dir.length_squared() > 0.001:
			_accelerate_player(direction, wish_speed, GROUND_ACCEL * delta)
			# Slow down after sprinting or when crouching, but keep the speed from pads and dodges.
			var run := Vector3(player.velocity.x, 0, player.velocity.z)
			if run.length() > wish_speed and run.length() <= SPRINT_SPEED + 0.1:
				run = run.normalized() * move_toward(run.length(), wish_speed, GROUND_FRICTION * delta)
				player.velocity.x = run.x
				player.velocity.z = run.z
		else:
			var horizontal := Vector3(player.velocity.x, 0, player.velocity.z)
			horizontal = horizontal.move_toward(Vector3.ZERO, GROUND_FRICTION * delta)
			player.velocity.x = horizontal.x
			player.velocity.z = horizontal.z
	elif not grounded:
		if dodge_time_left <= 0.0 and input_dir.length_squared() > 0.001:
			_accelerate_player(direction, MAX_SPEED, AIR_ACCEL * delta)
		player.velocity.y -= arena_gravity * delta

	if grounded or not Input.is_action_pressed("jump") or grapple_attached or jumps_used != 2 or player.velocity.y >= 0.0:
		glide_hold_time = 0.0
		gliding = false
	else:
		glide_hold_time += delta
		if glide_hold_time >= 0.15:
			gliding = true
		if gliding:
			if player.velocity.y < -3.5:
				player.velocity.y = move_toward(player.velocity.y, -3.5, 18.0 * delta)

	if not grounded and not grapple_attached and input_dir.y < -0.1:
		_try_mantle()
		if mantle_time > 0.0:
			_update_mantle(delta)
			_update_bot(delta)
			_update_bot_procedural_rig(delta)
			return

	if jump_buffer_left > 0.0 and not grapple_attached:
		if jumps_used == 0 and (grounded or coyote_left > 0.0):
			player.velocity.y = arena_jump
			jumps_used = 1
			coyote_left = 0.0
			jump_buffer_left = 0.0
		elif not grounded and jumps_used == 1:
			player.velocity.y = arena_air_jump
			jumps_used = 2
			jump_buffer_left = 0.0
			_spawn_double_jump_burst(player.global_position)
			_play_cue("double_jump")

	# Player Jump Pad detection
	if player_jump_cooldown <= 0.0 and not grapple_attached:
		for pad in jump_pads:
			var pad_pos: Vector3 = pad.pos
			var dist_h := Vector2(player.global_position.x - pad_pos.x, player.global_position.z - pad_pos.z).length()
			if dist_h < (0.8 if arena_choice == 3 else 2.0) and absf(player.global_position.y - pad_pos.y) < 1.4:
				player.velocity.y = pad.get("impulse", 16.0)
				# A pad replaces the ground jump and restores the air jump.
				jumps_used = 1
				coyote_left = 0.0
				jump_buffer_left = 0.0
				# Guide combatant towards center high deck
				if arena_choice == 0:
					player.velocity.x += sign(-pad_pos.x) * 9.0
				elif arena_choice == 2:
					player.velocity.z = sign(-pad_pos.z) * 4.0
				elif arena_choice == 3:
					sky_pad_side = sign(-pad_pos.x)
					player.velocity.x = 0.0
					player.velocity.z = 0.0
				elif arena_choice == 4:
					var target: Vector3 = pad.get("target_deck", pad_pos + Vector3(0, 0, 6))
					var launch_dir := Vector2(target.x - pad_pos.x, target.z - pad_pos.z).normalized()
					player.velocity.x += launch_dir.x * 9.0
					player.velocity.z += launch_dir.y * 9.0
				else:
					player.velocity.z += sign(-pad_pos.z) * 9.0
				player_jump_cooldown = 0.4
				_play_cue_3d("jump_pad", pad_pos)
				_feedback("GRAVITY LIFT BOOST", 2.0, 2)
				break

	if sky_pad_side != 0.0:
		if player.global_position.y >= 8.0:
			player.velocity.x += sky_pad_side * 4.0
			sky_pad_side = 0.0
		elif player.velocity.y <= 0.0:
			sky_pad_side = 0.0
	player.move_and_slide()
	if arena_choice == 4 and DeadhallLevel.in_lava(player.global_position):
		deadhall_lava_timer -= delta
		if deadhall_lava_timer <= 0.0:
			_player_damage(int(arena_info.get("lava_damage", 12)))
			deadhall_lava_timer = float(arena_info.get("lava_tick", 0.5))
			_play_cue_3d("impact", player.global_position)
			_feedback("LAVA — GET OUT", 1.0, 2)
	elif arena_choice == 4:
		deadhall_lava_timer = float(arena_info.get("lava_first_delay", 0.25))
	if grapple_attached and not grounded and player.is_on_floor():
		_release_grapple()
	if player.global_position.y < -5.0:
		_player_damage(100)
		if game_state != "playing":
			return

	_update_bot(delta)
	_update_bot_procedural_rig(delta)

func _dodge_tap(key: int) -> void:
	if mantle_time > 0.0:
		return
	var previous := last_left_tap if key == KEY_A else last_right_tap
	if key == KEY_A:
		last_left_tap = movement_clock
		last_right_tap = -1.0
	else:
		last_right_tap = movement_clock
		last_left_tap = -1.0
	if previous < 0.0 or movement_clock - previous > 0.25:
		return
	if key == KEY_A:
		last_left_tap = -1.0
	else:
		last_right_tap = -1.0
	if dodge_cooldown_left > 0.0 or grapple_attached or slide_time > 0.0:
		return
	var side := -1.0 if key == KEY_A else 1.0
	var strafe := player.global_transform.basis.x.normalized()
	var horizontal := strafe * (side * arena_dodge_speed)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	dodge_time_left = arena_dodge_time
	dodge_cooldown_left = arena_dodge_cooldown
	camera.rotation.z = -side * deg_to_rad(3.0)
	_play_cue("dodge")

func _movement_ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid(), bot.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _try_mantle() -> void:
	if mantle_cooldown_left > 0.0:
		return
	var feet := player.global_position
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var chest := feet + Vector3.UP * 0.45
	var wall := _movement_ray(chest, chest + forward * 0.9)
	if wall.is_empty() or not (wall.collider is StaticBody3D):
		return
	var upper := feet + Vector3.UP * 2.2
	if not _movement_ray(upper, upper + forward * 0.9).is_empty():
		return
	var top_start: Vector3 = wall.position + forward * 0.12
	top_start.y = feet.y + 2.21
	var top := _movement_ray(top_start, feet + forward * 0.12 + (wall.position - chest) + Vector3.UP * 0.5)
	if top.is_empty() or not (top.collider is StaticBody3D):
		return
	var height: float = top.position.y - feet.y
	var normal: Vector3 = top.normal
	if height < 0.5 or height > 1.6 or normal.y < 0.7:
		return
	gliding = false
	mantle_start = feet
	mantle_top = feet + Vector3.UP * (height + 0.08)
	mantle_end = mantle_top + forward * (feet.distance_to(Vector3(wall.position.x, feet.y, wall.position.z)) + 0.6)
	mantle_time = 0.3
	mantle_cooldown_left = 0.5
	jump_buffer_left = 0.0
	player.velocity = Vector3.ZERO
	_play_cue("mantle")

func _update_mantle(delta: float) -> void:
	mantle_time = maxf(0.0, mantle_time - delta)
	var progress := 1.0 - mantle_time / 0.3
	var target := mantle_start.lerp(mantle_top, minf(progress / 0.65, 1.0))
	if progress > 0.65:
		target = mantle_top.lerp(mantle_end, (progress - 0.65) / 0.35)
	# Sweep the player capsule instead of passing through ceilings or walls.
	if player.move_and_collide(target - player.global_position) != null:
		mantle_time = 0.0
	player.velocity = Vector3.ZERO

func _toggle_grapple() -> void:
	if grapple_attached:
		_release_grapple()
		return
	if grapple_cooldown_left > 0.0:
		return
	_play_cue("grapple_fire")
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_transform.basis.z * 30.0)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not (hit.collider is StaticBody3D):
		grapple_cooldown_left = 0.6
		return
	grapple_anchor = hit.position
	grapple_time_left = 3.0
	grapple_attached = true
	dodge_time_left = 0.0
	gliding = false
	_create_grapple_line()
	_play_cue("grapple_attach")

func _create_grapple_line() -> void:
	grapple_line = Node3D.new()
	grapple_line.name = "GrappleLine"
	add_child(grapple_line)
	for width in [0.055, 0.16]:
		var beam := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width, width, 1.0)
		beam.mesh = box
		var material := ArenaBuilder.palette_material("cyan")
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color.a = 0.9 if width < 0.1 else 0.22
		beam.material_override = material
		grapple_line.add_child(beam)
	var head := _sprite_quad(grapple_line, "hook", Vector2.ONE * 0.5, false)
	head.name = "HookHead"
	head.top_level = true
	head.global_position = grapple_anchor
	_update_grapple_line()

func _update_grapple_line() -> void:
	if not is_instance_valid(grapple_line):
		return
	var start := _get_rifle_muzzle_pos()
	var distance := start.distance_to(grapple_anchor)
	if distance < 0.01:
		return
	grapple_line.global_position = (start + grapple_anchor) * 0.5
	var dir := (grapple_anchor - start).normalized()
	grapple_line.look_at(grapple_anchor, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
	grapple_line.scale = Vector3(1, 1, distance)

func _release_grapple() -> void:
	if not grapple_attached:
		return
	grapple_attached = false
	grapple_time_left = 0.0
	grapple_cooldown_left = 1.0
	if is_instance_valid(grapple_line):
		grapple_line.queue_free()
	grapple_line = null
	_play_cue("grapple_release")

func _reset_movement() -> void:
	sky_pad_side = 0.0
	if is_instance_valid(grapple_line):
		grapple_line.queue_free()
	grapple_line = null
	grapple_attached = false
	grapple_requested = false
	grapple_time_left = 0.0
	grapple_cooldown_left = 0.0
	dodge_time_left = 0.0
	dodge_cooldown_left = 0.0
	mantle_cooldown_left = 0.0
	mantle_time = 0.0
	glide_hold_time = 0.0
	gliding = false
	last_left_tap = -1.0
	last_right_tap = -1.0
	movement_clock = 0.0
	if is_instance_valid(camera):
		camera.rotation.z = 0.0
		camera.position.y = STAND_EYE
		camera.fov = HIP_FOV
	aiming = false
	aim_blend = 0.0
	crouching = false
	slide_wait = 0.0
	_end_slide()
	if is_instance_valid(player_shape):
		(player_shape.shape as CapsuleShape3D).height = STAND_HEIGHT
		player_shape.position.y = STAND_HEIGHT * 0.5

func _accelerate_player(direction: Vector3, wish_speed: float, amount: float) -> void:
	var horizontal := Vector3(player.velocity.x, 0, player.velocity.z)
	var previous_speed := horizontal.length()
	var speed_along := horizontal.dot(direction)
	var add_speed := wish_speed - speed_along
	if add_speed <= 0.0:
		return
	horizontal += direction * minf(amount, add_speed)
	var limit := maxf(wish_speed, previous_speed)
	if horizontal.length() > limit:
		horizontal = horizontal.normalized() * limit
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if game_state == "playing":
			game_state = "paused"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_show_overlay("PAUSED", "Escape to resume")
		elif game_state == "paused":
			game_state = "playing"
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			screen.visible = false
			if is_instance_valid(viewmodel_container):
				viewmodel_container.visible = true
	
	if event is InputEventMouseButton and event.pressed and game_state == "playing":
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_request_weapon_switch(((target_weapon if switch_state != SwitchState.NONE else selected_weapon) + 2) % 3)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_request_weapon_switch(((target_weapon if switch_state != SwitchState.NONE else selected_weapon) + 1) % 3)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# Block firing during weapon switch transitions
			if switch_state != SwitchState.NONE:
				return
			if selected_weapon == 0:
				_fire()
			elif selected_weapon == 1:
				_fire_rocket()
			else:
				_fire_flak()

	if game_state == "playing" and event.is_action_pressed("grapple") and not event.is_echo():
		grapple_requested = true
	if event is InputEventKey and event.pressed and not event.echo and game_state == "playing":
		if event.keycode == KEY_PLUS or event.keycode == KEY_KP_ADD or (event.keycode == KEY_EQUAL and event.shift_pressed):
			hud_detail_level = mini(3, hud_detail_level + 1)
			_update_hud()
		elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
			hud_detail_level = maxi(1, hud_detail_level - 1)
			_update_hud()
		elif event.keycode == KEY_A or event.keycode == KEY_D:
			_dodge_tap(event.keycode)
		elif event.keycode == KEY_F:
			flashlight.visible = not flashlight.visible
			_play_cue("switch")
		elif event.keycode == KEY_1:
			_request_weapon_switch(0)
		elif event.keycode == KEY_E or event.keycode == KEY_2:
			_request_weapon_switch(1)
		elif event.keycode == KEY_3:
			_request_weapon_switch(2)

	if event is InputEventMouseMotion and game_state == "playing" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn := mouse_sensitivity * (camera.fov / HIP_FOV if aiming else 1.0)
		player.rotate_y(-event.relative.x * turn)
		camera.rotate_x(-event.relative.y * turn)
		camera.rotation.x = clampf(camera.rotation.x, -1.45, 1.45)
		
		# Mouse look sway: translational and rotational reaction inversely to camera angular velocity
		vm_sway_pos.x = clampf(vm_sway_pos.x - event.relative.x * 0.00022, -0.035, 0.035)
		vm_sway_pos.y = clampf(vm_sway_pos.y + event.relative.y * 0.00022, -0.025, 0.025)
		vm_sway_rot.x = clampf(vm_sway_rot.x - event.relative.y * 0.00055, -0.10, 0.10)
		vm_sway_rot.y = clampf(vm_sway_rot.y - event.relative.x * 0.00055, -0.12, 0.12)
		vm_sway_rot.z = clampf(vm_sway_rot.z - event.relative.x * 0.00035, -0.08, 0.08)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game_state == "playing":
		game_state = "paused"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_show_overlay("PAUSED", "Focus lost — Escape or click resume")

func _build_world() -> void:
	world_environment = WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	
	var sky := Sky.new()
	arena_sky_material = PanoramaSkyMaterial.new()
	sky.sky_material = arena_sky_material
	environment.sky = sky
	
	# Explicit ambient fill keeps the dark generated panoramas from crushing
	# silhouettes on Compatibility renderers.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 1.05
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.2
	
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.45
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.02
	environment.adjustment_brightness = 1.18
	environment.adjustment_saturation = 0.55
	
	world_environment.environment = environment
	add_child(world_environment)

	arena_key_light = DirectionalLight3D.new()
	arena_key_light.rotation_degrees = Vector3(-50, -35, 0)
	arena_key_light.light_energy = 1.5
	arena_key_light.shadow_enabled = true
	arena_key_light.shadow_bias = 0.03
	arena_key_light.shadow_blur = 1.0
	arena_key_light.directional_shadow_max_distance = 150.0
	add_child(arena_key_light)
	_apply_arena_grade(arena_choice)

func _apply_arena_grade(choice: int) -> void:
	var environment := world_environment.environment
	arena_sky_material.panorama = TextureFactory.sky(choice)
	environment.glow_hdr_threshold = 1.1
	if choice == 0:
		arena_sky_material.energy_multiplier = 1.0
		environment.ambient_light_color = Color(0.568, 0.546, 0.508)
		environment.fog_light_color = Color(0.144, 0.138, 0.129)
		environment.fog_density = 0.006
		environment.ambient_light_energy = 1.2
		environment.tonemap_exposure = 1.15
		environment.glow_intensity = 0.50
		arena_key_light.rotation_degrees = Vector3(-50, -35, 0)
		arena_key_light.light_energy = 1.7
		arena_key_light.light_color = Color(0.814, 0.783, 0.728)
	elif choice == 1:
		arena_sky_material.energy_multiplier = 0.8
		environment.ambient_light_color = Color(0.60, 0.44, 0.35)
		environment.fog_light_color = Color(0.20, 0.075, 0.035)
		environment.fog_density = 0.006
		environment.ambient_light_energy = 1.2
		environment.tonemap_exposure = 1.15
		environment.glow_intensity = 0.52
		arena_key_light.rotation_degrees = Vector3(-38, 35, 0)
		arena_key_light.light_energy = 1.55
		arena_key_light.light_color = Color(1.0, 0.62, 0.38)
	elif choice == 3:
		arena_sky_material.energy_multiplier = 0.7
		environment.ambient_light_color = Color(0.424, 0.408, 0.379)
		environment.fog_light_color = Color(0.037, 0.036, 0.033)
		environment.fog_density = 0.004
		environment.ambient_light_energy = 1.25
		environment.tonemap_exposure = 1.2
		environment.glow_intensity = 0.48
		arena_key_light.rotation_degrees = Vector3(-65, -25, 0)
		arena_key_light.light_energy = 1.75
		arena_key_light.light_color = Color(0.805, 0.774, 0.72)
	elif choice == 4:
		var grade: Dictionary = DeadhallLevel.grade()
		arena_sky_material.energy_multiplier = grade.sky_energy
		environment.ambient_light_color = grade.ambient
		environment.fog_light_color = grade.fog
		environment.fog_density = grade.fog_density
		environment.ambient_light_energy = 1.15
		environment.tonemap_exposure = grade.exposure
		environment.glow_intensity = 0.48
		arena_key_light.rotation_degrees = Vector3(-52, -28, 0)
		arena_key_light.light_energy = 1.2
		arena_key_light.light_color = grade.light_a
	else:
		arena_sky_material.energy_multiplier = 0.7
		environment.ambient_light_color = Color(0.504, 0.485, 0.451)
		environment.fog_light_color = Color(0.066, 0.063, 0.059)
		environment.fog_density = 0.004
		environment.ambient_light_energy = 1.25
		environment.tonemap_exposure = 1.2
		environment.glow_intensity = 0.48
		arena_key_light.rotation_degrees = Vector3(-58, -20, 0)
		arena_key_light.light_energy = 1.8
		arena_key_light.light_color = Color(0.738, 0.71, 0.66)
	# Darker and grittier, but still readable without the flashlight.
	environment.ambient_light_energy *= 1.0 if choice == 4 else 1.3
	environment.tonemap_exposure *= 1.15 if choice == 4 else 0.95
	environment.glow_intensity *= 0.5
	environment.glow_hdr_threshold = 1.25
	arena_key_light.light_energy *= 1.1 if choice == 4 else 0.78
	arena_sky_material.energy_multiplier *= 0.7
	if choice == 4:
		# Deadhall is mostly indoors and was the hardest to see in.
		environment.ambient_light_color = environment.ambient_light_color.lightened(0.25)
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color(0.47, 0.49, 0.48), 0.85)
	# Coloured lamps and haze are what made everything read as one colour.
	arena_key_light.light_color = arena_key_light.light_color.lerp(Color(0.84, 0.85, 0.83), 0.8)
	var haze := environment.fog_light_color.get_luminance()
	environment.fog_light_color = environment.fog_light_color.lerp(Color(haze, haze, haze * 0.95), 0.8)

func _setup_audio() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_linear(bus, master_volume)
	for i in range(16):
		var player_audio := AudioStreamPlayer.new()
		player_audio.bus = "Master"
		add_child(player_audio)
		audio_players.append(player_audio)
	glide_audio = AudioStreamPlayer.new()
	glide_audio.bus = "Master"
	var wind := _tone_sound(220.0, 0.7, 0.92, 0.0)
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = int(wind.mix_rate * 0.7)
	glide_audio.stream = wind
	glide_audio.volume_db = linear_to_db(0.12)
	add_child(glide_audio)

	# Positional world-audio pool. The active Camera3D is the 3D listener automatically.
	for i in range(24):
		var spatial_audio := AudioStreamPlayer3D.new()
		spatial_audio.name = "SpatialAudio%d" % i
		spatial_audio.bus = "Master"
		spatial_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		spatial_audio.unit_size = 12.0
		spatial_audio.max_distance = 140.0
		spatial_audio.panning_strength = 1.0
		add_child(spatial_audio)
		audio_players_3d.append(spatial_audio)

func _tone_sound(frequency: float, duration: float, noise_mix: float = 0.0, descending: float = 0.0) -> AudioStreamWAV:
	const RATE := 22050
	var count := int(RATE * duration)
	var data := PackedByteArray()
	var phase := 0.0
	for i in range(count):
		var t := float(i) / RATE
		var envelope := pow(1.0 - float(i) / count, 2.0)
		var freq := maxf(45.0, frequency - descending * t)
		phase += TAU * freq / RATE
		var sample := sin(phase) * (1.0 - noise_mix) + randf_range(-1.0, 1.0) * noise_mix
		var value := int(clampi(int(sample * envelope * 19000.0), -32768, 32767))
		data.append(value & 255)
		data.append((value >> 8) & 255)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream

func _cue_params(kind: String) -> Dictionary:
	var freq := 240.0
	var duration := 0.16
	var grit := 0.0
	var drop := 0.0
	var gain := 0.65
	match kind:
		"rifle": freq = 255.0; duration = 0.15; grit = 0.64; drop = 480.0; gain = 0.52
		"rocket": freq = 85.0; duration = 0.48; grit = 0.48; drop = 80.0; gain = 0.62
		"flak": freq = 65.0; duration = 0.52; grit = 0.55; drop = 60.0; gain = 0.70
		"pellet_bounce": freq = 1550.0; duration = 0.09; grit = 0.48; drop = 900.0; gain = 0.25
		"impact": freq = 230.0; duration = 0.17; grit = 0.58; drop = 150.0; gain = 0.40
		"blast": freq = 78.0; duration = 0.55; grit = 0.62; drop = 55.0; gain = 0.70
		"damage": freq = 190.0; duration = 0.26; grit = 0.35; drop = 100.0; gain = 0.52
		"pickup": freq = 780.0; duration = 0.22; gain = 0.38
		"elimination": freq = 460.0; duration = 0.55; grit = 0.45; drop = 320.0; gain = 0.70
		"victory": freq = 540.0; duration = 0.75; gain = 0.58
		"defeat": freq = 210.0; duration = 0.75; drop = 90.0; gain = 0.55
		"jump_pad": freq = 330.0; duration = 0.32; grit = 0.32; drop = -300.0; gain = 0.55
		"double_jump": freq = 430.0; duration = 0.20; grit = 0.25; drop = -700.0; gain = 0.48
		"dodge": freq = 290.0; duration = 0.22; grit = 0.78; drop = 180.0; gain = 0.46
		"grapple_fire": freq = 650.0; duration = 0.12; grit = 0.25; drop = 650.0; gain = 0.45
		"grapple_attach": freq = 260.0; duration = 0.16; grit = 0.48; drop = 150.0; gain = 0.50
		"grapple_release": freq = 420.0; duration = 0.12; grit = 0.30; drop = 300.0; gain = 0.40
		"glide": freq = 300.0; duration = 0.35; grit = 0.75; drop = 100.0; gain = 0.25
		"mantle": freq = 115.0; duration = 0.20; grit = 0.62; drop = 90.0; gain = 0.48
		"switch": freq = 190.0; duration = 0.10; grit = 0.55; drop = 500.0; gain = 0.32
		"bot_plasma": freq = 620.0; duration = 0.14; grit = 0.22; drop = 280.0; gain = 0.48
		"hitmarker": freq = 1150.0; duration = 0.055; gain = 0.52
		"shield": freq = 880.0; duration = 0.30; grit = 0.30; drop = -480.0; gain = 0.50
	return {"freq": freq, "duration": duration, "grit": grit, "drop": drop, "gain": gain}

var cue_sounds: Dictionary = {}

# Each sound is synthesised once; doing it on every shot cost frames.
func _cue_sound(kind: String) -> AudioStreamWAV:
	if not cue_sounds.has(kind):
		var params := _cue_params(kind)
		cue_sounds[kind] = _tone_sound(float(params.freq), float(params.duration), float(params.grit), float(params.drop))
	return cue_sounds[kind]

# Effect pictures and sounds take long enough to make that doing it mid-fight freezes the game.
func _prepare_effects() -> void:
	for kind in ["hook","scorch","hole","fireball","cyan_flash","smoke","amber_flash","drum","shard","spark","glow"]:
		TextureFactory.sprite(kind)
	for kind in ["rifle","rocket","flak","pellet_bounce","impact","blast","damage","pickup","elimination","victory","defeat","jump_pad","double_jump","dodge","grapple_fire","grapple_attach","grapple_release","glide","mantle","switch","bot_plasma","hitmarker","shield"]:
		_cue_sound(kind)

func _play_cue(kind: String) -> void:
	if audio_players.is_empty():
		return
	var params := _cue_params(kind)
	var p := audio_players[audio_cursor]
	audio_cursor = (audio_cursor + 1) % audio_players.size()
	p.stop()
	p.stream = _cue_sound(kind)
	p.volume_db = linear_to_db(float(params.gain))
	p.play()

func _play_cue_3d(kind: String, origin: Vector3) -> void:
	if audio_players_3d.is_empty():
		return
	var params := _cue_params(kind)
	var p := audio_players_3d[audio_cursor_3d]
	audio_cursor_3d = (audio_cursor_3d + 1) % audio_players_3d.size()
	p.stop()
	p.stream = _cue_sound(kind)
	p.volume_db = linear_to_db(float(params.gain))
	p.global_position = origin
	p.play()

# Arena geometry absorbed the blast: emit a directional deflection ping from the impact.
func _trigger_shield_hit(attack_origin: Vector3, target_position: Vector3) -> void:
	var source := attack_origin
	if source.distance_squared_to(target_position) < 0.0001:
		source = target_position + Vector3.UP * 0.4
	_play_cue_3d("shield", source)

func _feedback(message: String, duration: float = 1.35, tier: int = 1) -> void:
	if not is_instance_valid(notice_label):
		return
	# Tiers 2 and 3 share one high-priority class: latest high notice wins.
	if notice_time > 0.0 and not notice_label.text.is_empty() and notice_tier >= 2 and tier < 2:
		return
	notice_label.text = message
	notice_time = maxf(duration, 0.0)
	notice_tier = tier

func _trigger_hitmarker() -> void:
	if not is_instance_valid(hitmarker):
		return
	hitmarker.modulate.a = 1.0
	hitmarker.scale = Vector2(1.35, 1.35)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(hitmarker, "modulate:a", 0.0, 0.22)
	tw.tween_property(hitmarker, "scale", Vector2.ONE, 0.22)
	_play_cue("hitmarker")

func _blast_exposed(impact: Vector3, target: Vector3, target_body: CollisionObject3D, impact_normal: Vector3 = Vector3.ZERO) -> bool:
	var toward_target := target - impact
	var distance := toward_target.length()
	if distance <= 0.02:
		return true
	var direction := toward_target / distance
	var offset := impact_normal.normalized() if impact_normal.length_squared() > 0.0001 else direction
	var start := impact + offset * 0.04
	var finish := target - direction * minf(0.04, distance * 0.25)
	if start.distance_squared_to(finish) <= 0.0001:
		return true
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [target_body.get_rid(), player.get_rid(), bot.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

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
			if not nearest_ramp.is_empty():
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

func _sprite_quad(parent: Node3D, kind: String, size: Vector2, additive: bool = true, billboard: bool = true) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	quad.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	mat.albedo_texture = TextureFactory.sprite(kind)
	quad.material_override = mat
	parent.add_child(quad)
	return quad

func _place_impact_mark(hit: Dictionary, large: bool) -> void:
	if hit.is_empty() or not (hit.get("collider") is StaticBody3D):
		return
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if normal.length_squared() < 0.001:
		return
	normal = normal.normalized()
	var mark := _sprite_quad(self, "scorch" if large else "hole", Vector2.ONE * (1.2 if large else 0.26), false, false)
	mark.name = "ImpactMark"
	mark.global_position = hit.position + normal * 0.015
	mark.look_at(mark.global_position + normal, Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
	impact_marks.append(mark)
	if impact_marks.size() > 40:
		var oldest: Node3D = impact_marks.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var tween := create_tween().bind_node(mark)
	tween.tween_interval(5.5)
	tween.tween_property(mark.material_override, "albedo_color:a", 0.0, 1.5)
	tween.tween_callback(mark.queue_free)

func _impact_effect(pos: Vector3, rocket: bool, impact_normal: Vector3 = Vector3.UP) -> void:
	var effect := Node3D.new()
	effect.name = "ImpactEffect"
	add_child(effect)
	effect.global_position = pos
	
	var orb := _sprite_quad(effect, "fireball" if rocket else "cyan_flash", Vector2.ONE * (1.4 if rocket else 0.5))
	var orb_mat: StandardMaterial3D = orb.material_override
	if rocket:
		for i in range(3):
			var smoke := _sprite_quad(effect, "smoke", Vector2.ONE * 1.2, false)
			smoke.position = Vector3(randf_range(-0.35, 0.35), randf_range(0.05, 0.45), randf_range(-0.35, 0.35))
			var smoke_mat: StandardMaterial3D = smoke.material_override
			var smoke_tween := create_tween().bind_node(effect)
			smoke_tween.tween_property(smoke_mat, "albedo_color:a", 0.0, 0.42)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.28 if not rocket else 0.62
	torus.outer_radius = 0.4 if not rocket else 0.82
	ring.mesh = torus
	var ring_mat := ArenaBuilder.palette_material("cyan" if rocket else "amber")
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color.a = 0.9
	ring.material_override = ring_mat
	ring.rotation.x = PI * 0.5
	effect.add_child(ring)

	effect.scale = Vector3.ONE * (0.35 if not rocket else 0.3)
	var tween := create_tween()
	tween.tween_property(effect, "scale", Vector3.ONE * (1.5 if not rocket else 2.8), 0.22 if not rocket else 0.42)
	tween.parallel().tween_property(orb_mat, "albedo_color:a", 0.0, 0.22 if not rocket else 0.42)
	tween.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.22 if not rocket else 0.42)
	tween.tween_callback(effect.queue_free)

	_spawn_impact_sparks(pos, impact_normal, rocket)

func _spawn_impact_sparks(pos: Vector3, normal: Vector3, rocket: bool) -> void:
	var sparks := CPUParticles3D.new()
	sparks.name = "ImpactSparks"
	var align_normal := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	sparks.position = pos + align_normal * 0.05
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 18 if not rocket else 36
	sparks.lifetime = 0.35 if not rocket else 0.50
	
	sparks.direction = align_normal
	sparks.spread = 52.0
	sparks.initial_velocity_min = 5.0 if not rocket else 8.5
	sparks.initial_velocity_max = 10.5 if not rocket else 16.0
	sparks.gravity = Vector3(0, -18.0, 0)
	
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.035, 0.08) if not rocket else Vector3(0.06, 0.06, 0.12)
	sparks.mesh = box
	
	var spark_mat := ArenaBuilder.palette_material("amber" if rocket else "cyan")
	sparks.material_override = spark_mat
	
	add_child(sparks)
	sparks.restart()
	sparks.emitting = true
	
	get_tree().create_timer(sparks.lifetime + 0.1).timeout.connect(sparks.queue_free)

func _spawn_double_jump_burst(pos: Vector3) -> void:
	var burst := CPUParticles3D.new()
	burst.name = "DoubleJumpBurst"
	burst.position = pos + Vector3.UP * 0.12
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 32
	burst.lifetime = 0.35
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	burst.emission_ring_axis = Vector3.UP
	burst.emission_ring_radius = 0.7
	burst.emission_ring_inner_radius = 0.45
	burst.emission_ring_height = 0.05
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 0.3
	burst.initial_velocity_max = 1.2
	burst.gravity = Vector3.ZERO
	var shard := BoxMesh.new()
	shard.size = Vector3(0.06, 0.025, 0.12)
	burst.mesh = shard
	burst.material_override = ArenaBuilder.palette_material("cyan")
	add_child(burst)
	burst.restart()
	burst.emitting = true
	get_tree().create_timer(burst.lifetime + 0.1).timeout.connect(burst.queue_free)

func _spawn_elimination_burst(pos: Vector3, is_bot: bool) -> void:
	var burst := CPUParticles3D.new()
	burst.name = "EliminationBurst"
	burst.position = pos + Vector3.UP * 0.9
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.96
	burst.amount = 80
	burst.lifetime = 0.65
	burst.spread = 180.0
	burst.initial_velocity_min = 7.0
	burst.initial_velocity_max = 16.0
	burst.gravity = Vector3(0, -16.0, 0)
	
	var cube := BoxMesh.new()
	cube.size = Vector3(0.09, 0.09, 0.09)
	burst.mesh = cube
	
	var burst_mat := ArenaBuilder.palette_material("amber" if is_bot else "cyan")
	burst.material_override = burst_mat
	add_child(burst)
	burst.restart()
	burst.emitting = true
	get_tree().create_timer(burst.lifetime + 0.1).timeout.connect(burst.queue_free)

	# The player can respawn at the death position. A camera inside the large
	# billboard or expanding ring would have its view filled by the effect.
	# Keep the particle burst and sound, but reserve those large shapes for rivals.
	if not is_bot:
		return
	
	# Expanding dynamic shockwave torus ring
	var ring_effect := MeshInstance3D.new()
	ring_effect.name = "EliminationRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.85
	ring_effect.mesh = torus
	var ring_mat := ArenaBuilder.palette_material("amber" if is_bot else "cyan")
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color.a = 0.9
	ring_effect.material_override = ring_mat
	ring_effect.position = pos + Vector3.UP * 0.9
	ring_effect.scale = Vector3.ONE * 0.3
	add_child(ring_effect)
	
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring_effect, "scale", Vector3.ONE * 4.8, 0.42)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.42)
	tw.chain().tween_callback(ring_effect.queue_free)
	var fireball := _sprite_quad(self, "fireball", Vector2.ONE * 2.4)
	fireball.name = "EliminationFireball"
	fireball.global_position = pos + Vector3.UP * 0.9
	var fire_mat: StandardMaterial3D = fireball.material_override
	var fire_tween := create_tween().bind_node(fireball)
	fire_tween.tween_property(fireball, "scale", Vector3.ONE * 1.8, 0.4)
	fire_tween.parallel().tween_property(fire_mat, "albedo_color:a", 0.0, 0.4)
	fire_tween.tween_callback(fireball.queue_free)
	
func _spawn_tracer_beam(from: Vector3, to: Vector3) -> void:
	var dist := from.distance_to(to)
	if dist < 0.15:
		return
	var beam := MeshInstance3D.new()
	beam.name = "IonTracerBeam"
	var box := BoxMesh.new()
	box.size = Vector3(0.065, 0.065, dist)
	beam.mesh = box
	
	var beam_mat := ArenaBuilder.palette_material("cyan")
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color.a = 0.92
	beam.material_override = beam_mat
	
	add_child(beam)
	beam.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	beam.look_at(to, up_ref)
	var sheath := MeshInstance3D.new()
	var sheath_box := BoxMesh.new()
	sheath_box.size = Vector3(0.20, 0.20, dist)
	sheath.mesh = sheath_box
	var sheath_mat := StandardMaterial3D.new()
	sheath_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheath_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheath_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sheath_mat.albedo_color = Color(0.68, 0.2, 0.09, 0.28)
	sheath.material_override = sheath_mat
	beam.add_child(sheath)
	
	var tween := create_tween()
	tween.tween_property(beam_mat, "albedo_color:a", 0.0, 0.10)
	tween.parallel().tween_property(sheath_mat, "albedo_color:a", 0.0, 0.10)
	tween.tween_callback(beam.queue_free)

func _spawn_rocket_exhaust(pos: Vector3) -> void:
	var exhaust := _sprite_quad(self, "amber_flash", Vector2.ONE * 0.4)
	exhaust.name = "RocketExhaust"
	var mat: StandardMaterial3D = exhaust.material_override
	mat.albedo_color.a = 0.75
	exhaust.material_override = mat
	exhaust.global_position = pos
	exhaust.scale = Vector3.ONE * randf_range(0.8, 1.1)
	
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(exhaust, "scale", Vector3.ONE * 2.2, 0.28)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tween.chain().tween_callback(exhaust.queue_free)

func _build_arena() -> void:
	_apply_arena_grade(arena_choice)
	deadhall_lava_timer = float(DeadhallLevel.LAVA_FIRST_DELAY)
	bot_deadhall_lava_timer = float(DeadhallLevel.LAVA_FIRST_DELAY)
	if is_instance_valid(arena_root):
		arena_root.queue_free()
	arena_root = Node3D.new()
	arena_root.name = "ArenaGeometry"
	add_child(arena_root)
	
	pickup_nodes.clear()
	pickups.clear()
	jump_pads.clear()
	ramps.clear()

	if arena_choice == 0:
		arena_info = ArenaBuilder.build_bridgeworks(arena_root)
	elif arena_choice == 1:
		arena_info = ArenaBuilder.build_foundry(arena_root)
	elif arena_choice == 2:
		arena_info = ArenaBuilder.build_orbital_scaffold(arena_root)
	elif arena_choice == 3:
		arena_info = ArenaBuilder.build_sky_rig(arena_root)
	elif arena_choice == 4:
		arena_info = DeadhallLevel.build(arena_root)
	else:
		arena_info = ArenaBuilder.build_orbital_scaffold(arena_root)
	if arena_choice < 4:
		ArenaBuilder.add_landmarks(arena_root, arena_choice)
	
	arena_gravity = float(arena_info.get("gravity", GRAVITY))
	arena_jump = float(arena_info.get("jump", JUMP))
	arena_air_jump = float(arena_info.get("air_jump", arena_jump))
	arena_dodge_speed = float(arena_info.get("dodge_speed", 10.0))
	arena_dodge_time = float(arena_info.get("dodge_time", 0.20))
	arena_dodge_cooldown = float(arena_info.get("dodge_cooldown", 0.8))
	jump_pads.assign(arena_info.get("jump_pads", []))
	ramps.assign(arena_info.get("ramps", []))
	_spawn_pickups(arena_info.get("pickups", []))

func _spawn_pickups(pickup_specs: Array) -> void:
	for spec in pickup_specs:
		var item := Node3D.new()
		item.name = "HealthPickup" if spec.kind == "health" else ("FlakPickup" if spec.kind == "flak" else "AmmoPickup")
		item.position = spec.pos
		arena_root.add_child(item)

		var base := MeshInstance3D.new()
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.48
		base_mesh.bottom_radius = 0.58
		base_mesh.height = 0.22
		base.mesh = base_mesh
		base.position.y = -0.48
		base.material_override = ArenaBuilder.palette_material("steel")
		item.add_child(base)

		var halo := MeshInstance3D.new()
		var halo_mesh := TorusMesh.new()
		halo_mesh.inner_radius = 0.43
		halo_mesh.outer_radius = 0.57
		halo.mesh = halo_mesh
		halo.position.y = -0.37
		halo.material_override = ArenaBuilder.palette_material("health" if spec.kind == "health" else ("flak" if spec.kind == "flak" else "amber"))
		item.add_child(halo)

		if spec.kind == "health":
			for turn in [0.0, PI * 0.5]:
				var cross := Node3D.new()
				cross.rotation.y = turn
				item.add_child(cross)
				_pickup_box(cross, "CrossV", Vector3(0, 0.02, 0), Vector3(0.28, 0.65, 0.20), Color(0.88, 0.95, 0.92))
				_pickup_box(cross, "CrossH", Vector3(0, 0.02, 0), Vector3(0.65, 0.28, 0.20), Color(0.88, 0.95, 0.92))
				_pickup_box(cross, "CrossInsetV", Vector3(0, 0.02, -0.11), Vector3(0.12, 0.45, 0.02), ArenaBuilder.HEALTH)
				_pickup_box(cross, "CrossInsetH", Vector3(0, 0.02, -0.11), Vector3(0.45, 0.12, 0.02), ArenaBuilder.HEALTH)
		elif spec.kind == "flak":
			_sprite_quad(item, "drum", Vector2(1.25, 1.25), false)
		else:
			var cartridge := MeshInstance3D.new()
			var case_mesh := CylinderMesh.new()
			case_mesh.top_radius = 0.15
			case_mesh.bottom_radius = 0.24
			case_mesh.height = 0.68
			case_mesh.radial_segments = 8
			cartridge.mesh = case_mesh
			cartridge.material_override = ArenaBuilder.palette_material("light_steel")
			item.add_child(cartridge)
			
			for rib_y in [-0.20, -0.06, 0.08, 0.22]:
				_pickup_box(item, "AmmoBand", Vector3(0, rib_y, 0), Vector3(0.44, 0.05, 0.44), ArenaBuilder.AMBER)

		pickup_nodes.append(item)
		pickups.append({"node": item, "kind": spec.kind, "timer": 0.0, "origin": spec.pos})

func _pickup_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	if color == ArenaBuilder.HEALTH:
		mesh.material_override = ArenaBuilder.palette_material("health")
	elif color == ArenaBuilder.AMBER:
		mesh.material_override = ArenaBuilder.palette_material("amber")
	elif color == ArenaBuilder.FLAK:
		mesh.material_override = ArenaBuilder.palette_material("flak")
	else:
		mesh.material_override = ArenaBuilder.palette_material("light_steel")
	parent.add_child(mesh)

func _make_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = get_player_spawn()
	add_child(player)
	
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	player_shape = shape

	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.current = true
	camera.fov = HIP_FOV
	player.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.light_color = Color(1.0, 0.96, 0.88)
	flashlight.light_energy = 6.0
	flashlight.spot_range = 45.0
	flashlight.spot_angle = 30.0
	flashlight.shadow_enabled = false
	flashlight.visible = false
	camera.add_child(flashlight)

	kick_leg = Node3D.new()
	kick_leg.name = "KickLeg"
	kick_leg.visible = false
	camera.add_child(kick_leg)
	ArenaBuilder.add_detail(kick_leg, "Shin", Vector3(0, 0, 0.28), Vector3(0.17, 0.17, 0.6), ArenaBuilder.palette_material("carbon"))
	ArenaBuilder.add_detail(kick_leg, "Boot", Vector3(0, 0.05, -0.1), Vector3(0.22, 0.3, 0.2), ArenaBuilder.palette_material("steel"))
	ArenaBuilder.add_detail(kick_leg, "Sole", Vector3(0, 0.05, -0.215), Vector3(0.23, 0.31, 0.04), ArenaBuilder.palette_material("hazard"))
	
	_build_viewmodels()

# Procedural 3D First-Person Weapon Viewmodels
func _build_viewmodels() -> void:
	viewmodel_container = Node3D.new()
	viewmodel_container.name = "ViewModelRig"
	viewmodel_container.position = VM_REST_POS
	camera.add_child(viewmodel_container)

	# 1. 3D Hitscan Ion Rifle
	viewmodel_rifle = Node3D.new()
	viewmodel_rifle.name = "ViewmodelRifle"
	viewmodel_container.add_child(viewmodel_rifle)
	
	var steel_mat := ArenaBuilder.palette_material("light_steel")
	var carbon_mat := ArenaBuilder.palette_material("carbon")
	var cyan_glow := ArenaBuilder.palette_material("cyan")
	rifle_core_mat = cyan_glow
	var bronze_mat := ArenaBuilder.create_material(Color(0.48, 0.29, 0.14), 0.85, 0.38)
	
	# Rifle barrel heat material (incandescent emissive intensity modulated at runtime)
	rifle_barrel_heat_mat = ArenaBuilder.create_material(Color(0.283, 0.272, 0.253), 0.85, 0.25, Color(1.0, 0.52, 0.15), 0.0)
	
	# Rifle Body & Barrel
	ArenaBuilder.add_detail(viewmodel_rifle, "Receiver", Vector3(0, 0, 0), Vector3(0.13, 0.13, 0.42), carbon_mat)
	ArenaBuilder.add_detail(viewmodel_rifle, "StockPact", Vector3(0, -0.02, 0.20), Vector3(0.05, 0.08, 0.14), steel_mat)
	ArenaBuilder.add_detail(viewmodel_rifle, "Foregrip", Vector3(0, -0.055, -0.12), Vector3(0.035, 0.06, 0.10), carbon_mat)
	ArenaBuilder.add_detail_cylinder(viewmodel_rifle, "Barrel", Vector3(0, 0.02, -0.32), 0.032, 0.035, 0.38, rifle_barrel_heat_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail_cylinder(viewmodel_rifle, "BarrelThermalRing", Vector3(0, 0.02, -0.50), 0.028, 0.028, 0.02, rifle_barrel_heat_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail(viewmodel_rifle, "CyanRailL", Vector3(-0.038, 0.02, -0.15), Vector3(0.012, 0.015, 0.32), cyan_glow)
	ArenaBuilder.add_detail(viewmodel_rifle, "CyanRailR", Vector3(0.038, 0.02, -0.15), Vector3(0.012, 0.015, 0.32), cyan_glow)
	ArenaBuilder.add_detail(viewmodel_rifle, "SightOptic", Vector3(0, 0.065, -0.05), Vector3(0.04, 0.04, 0.14), steel_mat)
	ArenaBuilder.add_detail(viewmodel_rifle, "OpticReticle", Vector3(0, 0.075, -0.05), Vector3(0.02, 0.01, 0.02), cyan_glow)
	ArenaBuilder.add_detail(viewmodel_rifle, "ReceiverPlate", Vector3(0.036, -0.005, 0.02), Vector3(0.008, 0.055, 0.19), steel_mat)
	ArenaBuilder.add_detail(viewmodel_rifle, "EnergyCell", Vector3(0.071, 0.012, 0.035), Vector3(0.018, 0.065, 0.16), cyan_glow)
	var rifle_amber := ArenaBuilder.palette_material("amber")
	ArenaBuilder.add_detail(viewmodel_rifle, "AmberCell", Vector3(-0.071, 0.012, 0.035), Vector3(0.025, 0.06, 0.14), rifle_amber)
	for z in [-0.12, 0.08]:
		ArenaBuilder.add_detail_cylinder(viewmodel_rifle, "ReceiverBolt", Vector3(0.07, 0.035, z), 0.018, 0.018, 0.014, bronze_mat, Vector3(0, 0, PI * 0.5))
	for z in [-0.46, -0.39, -0.32, -0.25]:
		var coil := MeshInstance3D.new()
		var coil_mesh := TorusMesh.new()
		coil_mesh.inner_radius = 0.033
		coil_mesh.outer_radius = 0.052
		coil.mesh = coil_mesh
		coil.material_override = bronze_mat
		coil.position = Vector3(0, 0.02, z)
		coil.rotation.x = PI * 0.5
		viewmodel_rifle.add_child(coil)
	for z in [0.10, 0.14, 0.18]:
		ArenaBuilder.add_detail(viewmodel_rifle, "StockVent", Vector3(0.068, 0.025, z), Vector3(0.012, 0.018, 0.018), bronze_mat)

	var rifle_muzzle_marker := Marker3D.new()
	rifle_muzzle_marker.name = "RifleMuzzleMarker"
	rifle_muzzle_marker.position = Vector3(0, 0.02, -0.52)
	viewmodel_rifle.add_child(rifle_muzzle_marker)

	# Multi-axis 3D muzzle flash geometry for rifle
	rifle_muzzle_flash_geo = Node3D.new()
	rifle_muzzle_flash_geo.name = "RifleMuzzleFlashGeo"
	rifle_muzzle_flash_geo.position = Vector3(0, 0.02, -0.53)
	rifle_muzzle_flash_geo.visible = false
	viewmodel_rifle.add_child(rifle_muzzle_flash_geo)
	_sprite_quad(rifle_muzzle_flash_geo, "cyan_flash", Vector2.ONE * 0.36)

	# 2. 3D Projectile Ion Launcher
	viewmodel_launcher = Node3D.new()
	viewmodel_launcher.name = "ViewmodelLauncher"
	viewmodel_launcher.visible = false
	viewmodel_container.add_child(viewmodel_launcher)

	var heavy_mat := ArenaBuilder.palette_material("deck")
	var amber_glow := ArenaBuilder.palette_material("amber")
	launcher_core_mat = amber_glow
	var hazard_mat := ArenaBuilder.create_material(Color.WHITE, 0.7, 0.5)
	hazard_mat.albedo_texture = TextureFactory.surface("hazard").albedo
	hazard_mat.uv1_triplanar = true
	launcher_bore_heat_mat = ArenaBuilder.create_material(Color(0.204, 0.196, 0.183), 0.85, 0.25, Color(1.0, 0.40, 0.08), 0.0)

	# Launcher heavy barrel & rotary core
	ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "HeavyBore", Vector3(0, 0, -0.28), 0.065, 0.075, 0.45, launcher_bore_heat_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "BoreThermalRing", Vector3(0, 0, -0.50), 0.076, 0.076, 0.025, launcher_bore_heat_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "AmberCoreDrum", Vector3(0, -0.03, -0.05), 0.075, 0.075, 0.18, amber_glow, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail(viewmodel_launcher, "LauncherChassis", Vector3(0, -0.04, 0.08), Vector3(0.10, 0.12, 0.28), carbon_mat)
	ArenaBuilder.add_detail(viewmodel_launcher, "HazardStripe", Vector3(0, 0.045, -0.22), Vector3(0.12, 0.015, 0.06), hazard_mat)
	ArenaBuilder.add_detail(viewmodel_launcher, "TopShield", Vector3(0, 0.065, -0.08), Vector3(0.08, 0.03, 0.22), steel_mat)
	ArenaBuilder.add_detail(viewmodel_launcher, "CyanRail", Vector3(0.055, 0.005, 0.02), Vector3(0.012, 0.025, 0.22), cyan_glow)
	ArenaBuilder.add_detail(viewmodel_launcher, "CyanOptic", Vector3(0, 0.085, -0.02), Vector3(0.04, 0.012, 0.06), cyan_glow)
	ArenaBuilder.add_detail(viewmodel_launcher, "ArmoredChassis", Vector3(0, -0.045, 0.09), Vector3(0.16, 0.15, 0.25), heavy_mat)
	ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "DrumHousing", Vector3(0.09, -0.045, -0.04), 0.09, 0.09, 0.13, bronze_mat, Vector3(0, 0, PI * 0.5))
	for i in range(6):
		var a := TAU * i / 6.0
		ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "ShellCell", Vector3(0.16, -0.045 + cos(a) * 0.06, -0.04 + sin(a) * 0.06), 0.015, 0.015, 0.025, amber_glow, Vector3(0, 0, PI * 0.5))
	ArenaBuilder.add_detail_cylinder(viewmodel_launcher, "MuzzleCollar", Vector3(0, 0, -0.49), 0.09, 0.09, 0.045, bronze_mat, Vector3(PI * 0.5, 0, 0))

	var launcher_muzzle_marker := Marker3D.new()
	launcher_muzzle_marker.name = "LauncherMuzzleMarker"
	launcher_muzzle_marker.position = Vector3(0, 0, -0.52)
	viewmodel_launcher.add_child(launcher_muzzle_marker)

	# Multi-axis 3D muzzle flash geometry for launcher
	launcher_muzzle_flash_geo = Node3D.new()
	launcher_muzzle_flash_geo.name = "LauncherMuzzleFlashGeo"
	launcher_muzzle_flash_geo.position = Vector3(0, 0, -0.53)
	launcher_muzzle_flash_geo.visible = false
	viewmodel_launcher.add_child(launcher_muzzle_flash_geo)
	_sprite_quad(launcher_muzzle_flash_geo, "amber_flash", Vector2.ONE * 0.54)

	viewmodel_flak = Node3D.new()
	viewmodel_flak.name = "ViewmodelFlak"
	viewmodel_flak.visible = false
	viewmodel_container.add_child(viewmodel_flak)
	flak_bore_heat_mat = ArenaBuilder.create_material(Color(0.22, 0.20, 0.18), 0.85, 0.25, ArenaBuilder.AMBER, 0.0)
	ArenaBuilder.add_detail(viewmodel_flak, "SteelChassis", Vector3(0, -0.02, 0.02), Vector3(0.20, 0.16, 0.36), heavy_mat)
	ArenaBuilder.add_detail(viewmodel_flak, "Stock", Vector3(0, -0.03, 0.25), Vector3(0.10, 0.12, 0.20), carbon_mat)
	ArenaBuilder.add_detail_cylinder(viewmodel_flak, "WideBore", Vector3(0, 0.02, -0.31), 0.075, 0.075, 0.40, flak_bore_heat_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail_cylinder(viewmodel_flak, "BronzeCollar", Vector3(0, 0.02, -0.50), 0.095, 0.095, 0.05, bronze_mat, Vector3(PI * 0.5, 0, 0))
	ArenaBuilder.add_detail(viewmodel_flak, "Pump", Vector3(0, -0.075, -0.25), Vector3(0.19, 0.09, 0.18), bronze_mat)
	ArenaBuilder.add_detail(viewmodel_flak, "FlakCell", Vector3(-0.105, 0.015, 0.02), Vector3(0.025, 0.06, 0.18), amber_glow)
	for z in [-0.10, 0.08]:
		ArenaBuilder.add_detail_cylinder(viewmodel_flak, "FlakBolt", Vector3(0.105, 0.045, z), 0.022, 0.022, 0.018, bronze_mat, Vector3(0, 0, PI * 0.5))
	ArenaBuilder.add_detail_cylinder(viewmodel_flak, "ShellDrum", Vector3(0.11, -0.04, 0.02), 0.11, 0.11, 0.12, bronze_mat, Vector3(0, 0, PI * 0.5))
	for i in range(6):
		var a := TAU * i / 6.0
		ArenaBuilder.add_detail_cylinder(viewmodel_flak, "Shell", Vector3(0.18, -0.04 + cos(a) * 0.07, 0.02 + sin(a) * 0.07), 0.018, 0.018, 0.025, amber_glow, Vector3(0, 0, PI * 0.5))
	var flak_marker := Marker3D.new()
	flak_marker.name = "FlakMuzzleMarker"
	flak_marker.position = Vector3(0, 0.02, -0.54)
	viewmodel_flak.add_child(flak_marker)
	flak_muzzle_flash_geo = Node3D.new()
	flak_muzzle_flash_geo.name = "FlakMuzzleFlashGeo"
	flak_muzzle_flash_geo.position = flak_marker.position
	flak_muzzle_flash_geo.visible = false
	viewmodel_flak.add_child(flak_muzzle_flash_geo)
	_sprite_quad(flak_muzzle_flash_geo, "fireball", Vector2.ONE * 0.58)
	_sprite_quad(flak_muzzle_flash_geo, "amber_flash", Vector2.ONE * 0.82)

	# Viewmodel localized muzzle flash light
	viewmodel_flash_light = OmniLight3D.new()
	viewmodel_flash_light.position = Vector3(0, 0.02, -0.55)
	viewmodel_flash_light.light_energy = 0.0
	viewmodel_flash_light.omni_range = 4.0
	viewmodel_container.add_child(viewmodel_flash_light)

func _get_rifle_muzzle_pos() -> Vector3:
	if is_instance_valid(viewmodel_rifle) and viewmodel_rifle.visible:
		var marker: Node3D = viewmodel_rifle.find_child("RifleMuzzleMarker", false, false)
		if is_instance_valid(marker):
			return marker.global_position
	return camera.global_position + camera.global_transform.basis * Vector3(0.24, -0.20, -0.55)

func _switch_weapon_model(kind: int) -> void:
	if is_instance_valid(viewmodel_rifle) and is_instance_valid(viewmodel_launcher):
		viewmodel_rifle.visible = (kind == 0)
		viewmodel_launcher.visible = (kind == 1)
	if is_instance_valid(viewmodel_flak):
		viewmodel_flak.visible = (kind == 2)

# Overhauled Articulated Cybernetic Rival Model & Hierarchical Rig
func _make_bot() -> void:
	bot = CharacterBody3D.new()
	bot.name = "Rival"
	bot.position = get_bot_spawn()
	add_child(bot)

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
	var hazard_mat := ArenaBuilder.palette_material("amber")
	var visor_glow := ArenaBuilder.palette_material("amber")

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

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	
	# Screen-edge crimson flash vignette overlay
	damage_vignette = Control.new()
	damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_vignette.modulate.a = 0.0
	hud.add_child(damage_vignette)

	var fill := ColorRect.new()
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.color = Color(0.75, 0.12, 0.06, 0.16)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_vignette.add_child(fill)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var cyan := ArenaBuilder.CYAN
	var amber := ArenaBuilder.AMBER
	var health_panel := _combat_panel(root, Control.PRESET_BOTTOM_LEFT, Vector2(18, -74), Vector2(150, 56), cyan)
	_ui_text(health_panel, Vector2(10, 5), Vector2(130, 17), "HEALTH", 12, cyan.lightened(0.25))
	health_label = _ui_text(health_panel, Vector2(10, 20), Vector2(130, 31), "100", 25, Color(1, 0.935, 0.791))
	var weapon_panel := _combat_panel(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-238, -74), Vector2(220, 56), amber)
	_ui_text(weapon_panel, Vector2(10, 5), Vector2(200, 17), "WEAPON / AMMO", 12, amber.lightened(0.25))
	ammo_label = _ui_text(weapon_panel, Vector2(10, 22), Vector2(200, 28), "RIFLE   40", 21, Color(1.0, 0.95, 0.87))
	var ammo_panel := _combat_panel(root, Control.PRESET_BOTTOM_RIGHT, Vector2(-238, -107), Vector2(220, 27), amber)
	weapon_art = ammo_panel
	weapon_tag = _ui_text(ammo_panel, Vector2(9, 3), Vector2(205, 21), "", 13, Color(0.88, 0.91, 0.93))
	var score_panel := _combat_panel(root, Control.PRESET_TOP_RIGHT, Vector2(-190, 18), Vector2(172, 37), cyan)
	score_label = _ui_text(score_panel, Vector2(8, 6), Vector2(156, 25), "", 16, Color(0.94, 0.97, 1.0))
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Dark under-stroke keeps the bracket cross legible over bright surfaces.
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.add_child(cross)
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for layer in range(2):
			var tick := Line2D.new()
			tick.points = PackedVector2Array([dir * 5.0, dir * 13.0])
			tick.width = 5.0 if layer == 0 else 2.5
			tick.default_color = Color(0.023, 0.022, 0.021) if layer == 0 else ArenaBuilder.CYAN.lightened(0.45)
			cross.add_child(tick)
	_rule(cross, Vector2(-2, -2), Vector2(4, 4), Color(0.023, 0.022, 0.021))
	_rule(cross, Vector2(-1, -1), Vector2(2, 2), Color.WHITE)

	# Animated center crosshair hitmarker ticks
	hitmarker = Control.new()
	hitmarker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hitmarker.pivot_offset = Vector2.ZERO
	hitmarker.modulate.a = 0.0
	root.add_child(hitmarker)

	for dir in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var tick := Line2D.new()
		tick.points = PackedVector2Array([dir * 7.0, dir * 16.0])
		tick.width = 2.5
		tick.default_color = ArenaBuilder.AMBER.lightened(0.45)
		hitmarker.add_child(tick)

	notice_plate = _combat_panel(root, Control.PRESET_CENTER_TOP, Vector2(-170, 65), Vector2(340, 28), cyan)
	notice_plate.visible = false
	notice_label = _label(notice_plate, Vector2(6, 3), 328, 22, "", Color(0.95, 0.95, 1.0))
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_size_override("font_size", 14)
	notice_label.add_theme_constant_override("outline_size", 2)
	notice_label.add_theme_color_override("font_outline_color", Color(0.01, 0.009, 0.007))

	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(screen)

func _combat_panel(parent: Control, preset: Control.LayoutPreset, pos: Vector2, dimensions: Vector2, accent: Color) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset)
	panel.offset_left = pos.x
	panel.offset_top = pos.y
	panel.offset_right = pos.x + dimensions.x
	panel.offset_bottom = pos.y + dimensions.y
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.024, 0.022, 0.84)
	style.border_color = accent.darkened(0.15)
	style.border_width_left = 2
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _label(parent: Control, pos: Vector2, width: float, height: float, text: String, color: Color = Color(1, 0.881, 0.745)) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = Vector2(width, height)
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl

func _hud_sprite(parent: Control, kind: String, pos: Vector2, dimensions: Vector2) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.texture = TextureFactory.sprite(kind)
	sprite.position = pos
	sprite.size = dimensions
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(sprite)
	return sprite

func _plate_style(accent: Color, base: Color = Color(0.039, 0.037, 0.035, 0.97)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = base
	style.border_color = accent.darkened(0.25)
	style.set_border_width_all(3)
	style.set_corner_radius_all(1)
	style.corner_detail = 1
	style.shadow_color = Color(0, 0, 0, 0.65)
	style.shadow_size = 4
	return style

func _rule(parent: Control, pos: Vector2, dimensions: Vector2, color: Color) -> void:
	var rule := ColorRect.new()
	rule.position = pos
	rule.size = dimensions
	rule.color = color
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func _plate(parent: Control, pos: Vector2, dimensions: Vector2, accent: Color) -> Panel:
	var plate := Panel.new()
	plate.position = pos
	plate.size = dimensions
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _plate_style(accent))
	parent.add_child(plate)
	_rule(plate, Vector2(8, 5), Vector2(dimensions.x - 16, 4), Color(0.351, 0.337, 0.314, 0.5))
	_rule(plate, Vector2(8, 6), Vector2(dimensions.x - 16, 1), Color(0.63, 0.65, 0.60, 0.55))
	_rule(plate, Vector2(8, dimensions.y - 6), Vector2(dimensions.x - 16, 2), accent)
	_rule(plate, Vector2(2, 2), Vector2(10, 4), accent)
	_rule(plate, Vector2(dimensions.x - 12, 2), Vector2(10, 4), accent)
	_rule(plate, Vector2(2, 2), Vector2(3, 12), accent)
	_rule(plate, Vector2(dimensions.x - 5, 2), Vector2(3, 12), accent)
	_rule(plate, Vector2(8, dimensions.y - 10), Vector2(dimensions.x - 16, 1), Color(0.489, 0.471, 0.438, 0.18))
	for x in [15.0, dimensions.x - 19.0]:
		_rule(plate, Vector2(x, dimensions.y - 14), Vector2(4, 4), Color(0.65, 0.51, 0.34))
	return plate

func _ui_text(parent: Control, pos: Vector2, dimensions: Vector2, text: String, font_size: int, color: Color) -> Label:
	var lbl := _label(parent, pos, dimensions.x, dimensions.y, text, color)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.009, 0.007))
	return lbl

func _style_overlay_button(button: Button, accent: Color) -> void:
	button.add_theme_stylebox_override("normal", _plate_style(accent))
	button.add_theme_stylebox_override("hover", _plate_style(accent, Color(0.159, 0.153, 0.142)))
	button.add_theme_stylebox_override("pressed", _plate_style(accent, Color(0.22, 0.212, 0.197)))
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color(1, 0.902, 0.762))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_constant_override("outline_size", 2)
	button.add_theme_color_override("font_outline_color", Color(0.019, 0.018, 0.017))

func _show_title() -> void:
	room_input = null
	var heading := "FIRST TO 10 FRAGS" if not mp.connected() else "ROOM  %s   •   %d PLAYER%s%s" % [mp.room.to_upper(), mp.player_count(), "" if mp.player_count() == 1 else "S", "   •   YOU HOST" if mp.host_id == mp.my_id else ""]
	_show_overlay("STOOGE WARS", heading + "\nWASD MOVE  •  SHIFT SPRINT  •  C CROUCH  •  SPRINT + C SLIDE KICK  •  SPACE JUMP / GLIDE\nLEFT CLICK FIRE  •  RIGHT CLICK AIM  •  WHEEL OR 1 / 2 / 3 WEAPONS\nQ GRAPPLE  •  F FLASHLIGHT  •  DOUBLE-TAP A / D DODGE  •  ESC PAUSE")

func _go_to_menu() -> void:
	game_state = "title"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_impact_effects()
	for projectile in projectiles:
		if is_instance_valid(projectile.node):
			projectile.node.queue_free()
	projectiles.clear()
	_reset_movement()
	_show_title()

# The room's arena, as chosen by its host.
func _set_arena(choice: int) -> void:
	var wanted := clampi(choice, 0, 4)
	if wanted == arena_choice:
		return
	arena_choice = (wanted + 4) % 5
	_toggle_arena()
	if game_state == "playing" or game_state == "paused":
		_restore_player_spawn()

func _play_again() -> void:
	if mp.connected():
		mp.reset_scores()
		mp.send({"t": "restart"})
	_start_match()

func _next_arena() -> void:
	_toggle_arena()
	if mp.connected():
		mp.send({"t": "arena", "a": arena_choice})
	_show_title()

func _on_room_changed() -> void:
	if not screen.visible:
		return
	if game_state == "title":
		if is_instance_valid(room_input) and not mp.connected() and mp.socket == null:
			_show_multiplayer()
		elif mp.connected() or not is_instance_valid(room_input):
			_show_title()

func _room_from_address() -> String:
	if OS.has_feature("web"):
		var found = JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''")
		if found is String:
			return found
	return ""

func _show_multiplayer() -> void:
	_show_overlay("MULTIPLAYER", mp.problem if not mp.problem.is_empty() else "Everyone who types the same room name plays together.\nUp to six players. First to 10 frags.")
	room_input = LineEdit.new()
	room_input.placeholder_text = "ROOM NAME"
	room_input.text = mp.room if not mp.room.is_empty() else _room_from_address()
	room_input.max_length = 24
	room_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_input.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	room_input.position = Vector2(-210, 302)
	room_input.size = Vector2(420, 44)
	room_input.text_submitted.connect(func(text): _join_room(text))
	screen.add_child(room_input)
	_menu_button("JOIN ROOM", 352, ArenaBuilder.CYAN, func(): _join_room(room_input.text))
	_menu_button("BACK", 402, ArenaBuilder.AMBER, func():
		mp.leave()
		_show_title())
	room_input.grab_focus()

func _join_room(room_name: String) -> void:
	mp.join(room_name)
	if is_instance_valid(room_input) and mp.problem.is_empty():
		room_input.editable = false
		room_input.text = "CONNECTING…"

func _menu_button(text: String, y: float, accent: Color, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	button.position = Vector2(-210, y)
	button.size = Vector2(420, 44)
	button.focus_mode = Control.FOCUS_ALL
	_style_overlay_button(button, accent)
	button.add_theme_stylebox_override("focus", _overlay_focus_style())
	button.pressed.connect(action)
	screen.add_child(button)
	return button

func _show_overlay(title: String, body: String) -> void:
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = false
	screen.visible = true
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	for child in screen.get_children():
		child.queue_free()

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.024, 0.023, 0.022, 0.88)
	screen.add_child(shade)

	var panel := _plate(screen, Vector2(-390, -310), Vector2(780, 620), ArenaBuilder.CYAN)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	# Offsets, because "position" would count from the screen's corner once the panel is on it.
	panel.offset_left = -390
	panel.offset_top = -310
	panel.offset_right = 390
	panel.offset_bottom = 310
	_rule(panel, Vector2(18, 17), Vector2(360, 4), ArenaBuilder.CYAN)
	_rule(panel, Vector2(382, 17), Vector2(380, 4), ArenaBuilder.AMBER)
	_rule(panel, Vector2(30, 125), Vector2(720, 2), ArenaBuilder.CYAN)
	_rule(panel, Vector2(30, 130), Vector2(720, 1), ArenaBuilder.AMBER)
	_plate(panel, Vector2(30, 136), Vector2(720, 104), Color(0.414, 0.398, 0.37))
	for i in range(36):
		_rule(panel, Vector2(30 + i * 20, 113), Vector2(10, 5), ArenaBuilder.AMBER if i % 2 == 0 else Color(0.092, 0.088, 0.082))

	var title_label := Label.new()
	title_label.text = title
	title_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title_label.position = Vector2(-350, 76)
	title_label.size = Vector2(700, 76)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 60)
	title_label.add_theme_color_override("font_color", ArenaBuilder.CYAN.lightened(0.18))
	title_label.add_theme_constant_override("outline_size", 4)
	title_label.add_theme_color_override("font_outline_color", Color(0.01, 0.009, 0.007))
	screen.add_child(title_label)

	var body_label := Label.new()
	body_label.text = body
	body_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	body_label.position = Vector2(-350, 190)
	body_label.add_theme_constant_override("line_spacing", 2)
	body_label.size = Vector2(700, 96)
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.add_theme_font_size_override("font_size", 16)
	body_label.add_theme_color_override("font_color", Color(1, 0.881, 0.745))
	screen.add_child(body_label)

	var first: Button
	if title == "PAUSED":
		first = _menu_button("RESUME MATCH", 302, ArenaBuilder.CYAN, _overlay_primary)
		if not mp.connected():
			_menu_button("RESTART MATCH", 352, ArenaBuilder.CYAN, _start_match)
		_menu_button("MAIN MENU", 402, ArenaBuilder.AMBER, _go_to_menu)
	elif title == "MULTIPLAYER":
		_add_settings(screen, 540)
		return
	else:
		first = _menu_button("START MATCH" if title == "STOOGE WARS" else "PLAY AGAIN", 302, ArenaBuilder.CYAN, _start_match if title == "STOOGE WARS" else _play_again)
		if title == "STOOGE WARS":
			arena_selector = _menu_button("ARENA: " + _arena_name() + "   [CHANGE]", 352, ArenaBuilder.AMBER, _next_arena)
			arena_selector.disabled = mp.connected() and mp.host_id != mp.my_id
			if mp.connected():
				_menu_button("LEAVE ROOM", 402, ArenaBuilder.CYAN, func(): mp.leave())
			else:
				_menu_button("MULTIPLAYER", 402, ArenaBuilder.CYAN, _show_multiplayer)
		else:
			_menu_button("MAIN MENU", 402, ArenaBuilder.AMBER, _go_to_menu)
	# A web page can't close itself.
	if not OS.has_feature("web"):
		_menu_button("QUIT GAME", 452, ArenaBuilder.AMBER, func(): get_tree().quit())
	first.grab_focus()
	_add_settings(screen, 540)

func _overlay_focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = ArenaBuilder.CYAN
	style.set_border_width_all(2)
	style.set_corner_radius_all(0)
	style.shadow_color = Color(0.598, 0.176, 0.079, 0.38)
	style.shadow_size = 7
	return style

func _arena_name() -> String:
	return ["BRIDGEWORKS", "REACTOR FOUNDRY", "ORBITAL SCAFFOLD", "SKYRIG", "E1M1 DEADHALL"][arena_choice]

func _toggle_arena() -> void:
	arena_choice = (arena_choice + 1) % 5
	_clear_impact_effects()
	for projectile in projectiles:
		var p_node: Node3D = projectile.node
		if is_instance_valid(p_node):
			p_node.queue_free()
	projectiles.clear()
	for bp in bot_projectiles:
		var bp_node: Node3D = bp.get("node")
		if is_instance_valid(bp_node):
			bp_node.queue_free()
	bot_projectiles.clear()
	_build_arena()

	if is_instance_valid(player):
		player.position = get_player_spawn()
		bot.position = get_bot_spawn()
		player.velocity = Vector3.ZERO
		bot.velocity = Vector3.ZERO
		_reset_player_jump()
		_reset_bot_navigation()

	if is_instance_valid(arena_selector):
		arena_selector.text = "ARENA: " + _arena_name() + "   [CHANGE]"
		arena_selector.grab_focus()

func _overlay_primary() -> void:
	if game_state == "paused":
		game_state = "playing"
		screen.visible = false
		if is_instance_valid(viewmodel_container):
			viewmodel_container.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_start_match()

func _add_settings(parent: Control, y: float) -> void:
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.0005
	sensitivity.max_value = 0.006
	sensitivity.step = 0.0001
	sensitivity.value = mouse_sensitivity
	sensitivity.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	sensitivity.position = Vector2(-170, y)
	sensitivity.size = Vector2(340, 28)
	sensitivity.value_changed.connect(func(val: float): mouse_sensitivity = val)
	parent.add_child(sensitivity)

	var sens_label := Label.new()
	sens_label.text = "MOUSE SENSITIVITY"
	sens_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	sens_label.position = Vector2(-170, y - 26)
	sens_label.size = Vector2(340, 24)
	sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sens_label.add_theme_font_size_override("font_size", 16)
	parent.add_child(sens_label)

	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = master_volume
	volume.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	volume.position = Vector2(-170, y + 48)
	volume.size = Vector2(340, 28)
	volume.value_changed.connect(_set_volume)
	parent.add_child(volume)

	var vol_label := Label.new()
	vol_label.text = "MASTER VOLUME"
	vol_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	vol_label.position = Vector2(-170, y + 23)
	vol_label.size = Vector2(340, 24)
	vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vol_label.add_theme_font_size_override("font_size", 16)
	parent.add_child(vol_label)

func _set_volume(value: float) -> void:
	master_volume = value
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Master"), value)

func _start_match() -> void:
	_clear_impact_effects()
	damage_notice_left = 0.0
	player_score = 0
	bot_score = 0
	health = 100
	ammo = 40
	rocket_ammo = 8
	flak_ammo = 8
	selected_weapon = 0
	target_weapon = 0
	switch_state = SwitchState.NONE
	switch_timer = 0.0
	queued_rocket_fire = false
	vm_switch_offset_y = 0.0
	vm_switch_rot_x = 0.0
	rifle_heat = 0.0
	launcher_heat = 0.0
	flak_heat = 0.0
	_update_barrel_heat(0.0)
	
	for projectile in projectiles:
		var projectile_node: Node3D = projectile.node
		if is_instance_valid(projectile_node):
			projectile_node.queue_free()
	projectiles.clear()

	for bp in bot_projectiles:
		var bp_node: Node3D = bp.get("node")
		if is_instance_valid(bp_node):
			bp_node.queue_free()
	bot_projectiles.clear()

	_restore_player_spawn()
	bot.position = get_bot_spawn()
	bot.velocity = Vector3.ZERO
	_reset_bot_navigation()
	bot.set_meta("health", 100)

	fire_wait = 0.0
	rocket_wait = 0.0
	flak_wait = 0.0
	bot_fire_wait = 0.0
	player_jump_cooldown = 0.0

	for i in range(pickups.size()):
		var data: Dictionary = pickups[i]
		data.timer = 0.0
		pickups[i] = data
		pickup_nodes[i].visible = true

	game_state = "playing"
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = true
	_switch_weapon_model(0)
	screen.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mp.after_start()
	_update_hud()

func _fire() -> void:
	if switch_state != SwitchState.NONE:
		return
	if fire_wait > 0.0 or ammo <= 0:
		return
	fire_wait = 0.22
	_share_shot(0)
	_play_cue("rifle")
	_trigger_weapon_recoil(0)
	ammo -= 1
	rifle_heat = minf(1.0, rifle_heat + 0.30)

	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + -camera.global_transform.basis.z * 120.0)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var muzzle_pos := _get_rifle_muzzle_pos()
	
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.position
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP)
		_spawn_tracer_beam(muzzle_pos, hit_pos)
		_impact_effect(hit_pos, false, hit_normal)
		if _is_enemy(hit.collider):
			_damage_enemy(hit.collider, 34, hit_pos, true)
			_trigger_hitmarker()
			_feedback("HIT", 1.35, 1)
		else:
			_place_impact_mark(hit, false)
			_play_cue_3d("impact", hit_pos)
	else:
		var end_pos := from + -camera.global_transform.basis.z * 120.0
		_spawn_tracer_beam(muzzle_pos, end_pos)
		
	_update_hud()

func _share_shot(weapon: int) -> void:
	if mp.connected():
		var from := camera.global_position - Vector3.UP * 0.25
		var forward := -camera.global_transform.basis.z
		mp.send({"t": "fx", "w": weapon, "o": [from.x, from.y, from.z], "d": [forward.x, forward.y, forward.z]})

# Only the look and sound: the player who fired decides what was hit.
func _remote_shot(weapon: int, from: Vector3, direction: Vector3) -> void:
	if game_state != "playing" or direction.length_squared() < 0.01:
		return
	var forward := direction.normalized()
	var reach := 14.0 if weapon == 2 else 120.0
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * reach)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * reach if hit.is_empty() else hit.position
	_play_cue_3d(["rifle", "rocket", "flak"][clampi(weapon, 0, 2)], from)
	if weapon == 1:
		var rocket := Node3D.new()
		add_child(rocket)
		rocket.position = from + forward * 0.9
		ArenaBuilder.add_detail(rocket, "Warhead", Vector3.ZERO, Vector3(0.3, 0.3, 0.3), ArenaBuilder.palette_material("amber"))
		var flight := create_tween().bind_node(rocket)
		flight.tween_property(rocket, "position", end, from.distance_to(end) / 24.0)
		flight.tween_callback(func():
			_impact_effect(end, true)
			_play_cue_3d("blast", end)
			rocket.queue_free())
		return
	_spawn_tracer_beam(from + forward * 0.8, end)
	if not hit.is_empty():
		_spawn_impact_sparks(end, hit.get("normal", Vector3.UP), false)

func _fire_rocket() -> void:
	if switch_state != SwitchState.NONE and not queued_rocket_fire:
		return
	if rocket_wait > 0.0 or rocket_ammo <= 0:
		return
	rocket_wait = 0.85
	_share_shot(1)
	_play_cue("rocket")
	launcher_heat = minf(1.0, launcher_heat + 0.65)
	selected_weapon = 1
	_switch_weapon_model(1)
	_trigger_weapon_recoil(1)
	rocket_ammo -= 1

	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var spawn_pos := origin + forward * 0.85
	var spawn_query := PhysicsRayQueryParameters3D.create(origin, spawn_pos)
	spawn_query.exclude = [player.get_rid()]
	var spawn_hit := get_world_3d().direct_space_state.intersect_ray(spawn_query)
	if not spawn_hit.is_empty():
		_resolve_rocket_impact(spawn_hit.position, spawn_hit, null)
		_update_hud()
		return

	var body := Node3D.new()
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	mesh.mesh = sphere
	mesh.material_override = ArenaBuilder.palette_material("amber")
	body.add_child(mesh)
	body.position = spawn_pos
	add_child(body)

	projectiles.append({
		"node": body,
		"velocity": forward * 24.0,
		"life": 2.5,
		"last_exhaust": spawn_pos
	})
	_feedback("LAUNCHER FIRED", 2.0, 2)
	_update_hud()

func _build_flak_pool() -> void:
	var shard_mesh := QuadMesh.new()
	shard_mesh.size = Vector2(0.18, 0.24)
	var shard_material := StandardMaterial3D.new()
	shard_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shard_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shard_material.albedo_texture = TextureFactory.sprite("shard")
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.12, 0.20)
	var spark_material := StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	spark_material.albedo_texture = TextureFactory.sprite("spark")
	for i in range(FLAK_POOL_SIZE):
		var shard := MeshInstance3D.new()
		shard.name = "PooledFlakShard"
		shard.mesh = shard_mesh
		shard.material_override = shard_material
		shard.visible = false
		add_child(shard)
		flak_shards.append(shard)
		var sparks := CPUParticles3D.new()
		sparks.name = "PooledFlakSparks"
		sparks.visible = false
		sparks.emitting = false
		sparks.one_shot = true
		sparks.explosiveness = 0.96
		sparks.amount = 18
		sparks.lifetime = 0.35
		sparks.spread = 52.0
		sparks.initial_velocity_min = 5.0
		sparks.initial_velocity_max = 10.5
		sparks.gravity = Vector3(0, -18, 0)
		sparks.mesh = spark_mesh
		sparks.material_override = spark_material
		add_child(sparks)
		flak_sparks.append(sparks)

func _flak_spark_batch(pos: Vector3, normal: Vector3) -> void:
	var sparks := flak_sparks[flak_spark_cursor]
	flak_spark_cursor = (flak_spark_cursor + 1) % FLAK_POOL_SIZE
	sparks.emitting = false
	sparks.global_position = pos + normal * 0.05
	sparks.direction = normal
	sparks.visible = true
	sparks.restart()
	sparks.emitting = true

func _fire_flak() -> void:
	if switch_state != SwitchState.NONE or flak_wait > 0.0 or flak_ammo <= 0:
		return
	flak_wait = 0.8
	flak_ammo -= 1
	flak_heat = minf(1.0, flak_heat + 0.8)
	_play_cue("flak")
	_share_shot(2)
	_trigger_weapon_recoil(2)
	var origin := camera.global_position
	var basis := camera.global_transform.basis
	# All pellets in a shot share the hitmarker latch.
	var burst := {"hitmarker": false}
	for i in range(9):
		var angle := randf_range(0.0, TAU)
		var radius := sqrt(randf()) * tan(deg_to_rad(9.0))
		var direction := (-basis.z + basis.x * cos(angle) * radius + basis.y * sin(angle) * radius).normalized()
		var pellet := flak_shards[flak_shard_cursor]
		flak_shard_cursor = (flak_shard_cursor + 1) % FLAK_POOL_SIZE
		# Reclaim the oldest slot if it is still in flight.
		for index in range(flak_pellets.size() - 1, -1, -1):
			if flak_pellets[index].node == pellet:
				flak_pellets.remove_at(index)
		pellet.global_position = origin
		pellet.visible = true
		flak_pellets.append({"node": pellet, "velocity": direction * 34.0, "life": 1.2, "bounces": 0, "origin": origin, "distance": 0.0, "burst": burst})
	_update_hud()

func _update_flak_pellets(delta: float) -> void:
	var impact_batch := false
	var bot_feedback := false
	for i in range(flak_pellets.size() - 1, -1, -1):
		if game_state != "playing":
			break
		var data: Dictionary = flak_pellets[i]
		var pellet: Node3D = data.node
		if not is_instance_valid(pellet):
			flak_pellets.remove_at(i)
			continue
		var velocity: Vector3 = data.velocity
		var start := pellet.global_position
		var travel := minf(delta, float(data.life))
		var finish := start + velocity * travel
		var query := PhysicsRayQueryParameters3D.create(start, finish)
		query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		data.distance += start.distance_to(finish if hit.is_empty() else hit.position)
		data.life -= delta
		var remove := false
		if not hit.is_empty():
			var pos: Vector3 = hit.position
			var normal: Vector3 = hit.normal
			if not impact_batch:
				_flak_spark_batch(pos, normal)
				_play_cue_3d("pellet_bounce", pos)
				impact_batch = true
			if _is_enemy(hit.collider):
				var damage := maxi(2, roundi(9.0 - 0.35 * float(data.distance)))
				_damage_enemy(hit.collider, damage, pos, false, not bot_feedback)
				bot_feedback = true
				var burst: Dictionary = data.burst
				if not burst.hitmarker:
					burst.hitmarker = true
					_trigger_hitmarker()
				remove = true
			elif data.bounces < 2:
				data.bounces += 1
				data.velocity = velocity.bounce(normal) * 0.60
				pellet.global_position = pos + normal * 0.04
			else:
				remove = true
		else:
			pellet.global_position = finish
		if data.life <= 0.0:
			remove = true
		if remove:
			pellet.visible = false
			flak_pellets.remove_at(i)
		else:
			flak_pellets[i] = data

func _trigger_weapon_recoil(kind: int) -> void:
	if is_instance_valid(flak_muzzle_flash_geo):
		flak_muzzle_flash_geo.visible = false
	if kind == 0:
		viewmodel_recoil_pos = Vector3(0.01, 0.015, 0.06)
		viewmodel_recoil_rot = 0.08
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_color = ArenaBuilder.CYAN
			viewmodel_flash_light.light_energy = 2.8
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = true
			rifle_muzzle_flash_geo.rotation.z = randf() * TAU
			rifle_muzzle_flash_geo.scale = Vector3.ONE * randf_range(0.9, 1.25)
		if is_instance_valid(launcher_muzzle_flash_geo):
			launcher_muzzle_flash_geo.visible = false
	elif kind == 1:
		viewmodel_recoil_pos = Vector3(0.02, 0.03, 0.12)
		viewmodel_recoil_rot = 0.16
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_color = ArenaBuilder.AMBER
			viewmodel_flash_light.light_energy = 3.8
		if is_instance_valid(launcher_muzzle_flash_geo):
			launcher_muzzle_flash_geo.visible = true
			launcher_muzzle_flash_geo.rotation.z = randf() * TAU
			launcher_muzzle_flash_geo.scale = Vector3.ONE * randf_range(0.9, 1.25)
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = false
	else:
		viewmodel_recoil_pos = Vector3(0.025, 0.04, 0.16)
		viewmodel_recoil_rot = 0.22
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_color = ArenaBuilder.AMBER
			viewmodel_flash_light.light_energy = 4.2
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = false
		if is_instance_valid(launcher_muzzle_flash_geo):
			launcher_muzzle_flash_geo.visible = false
		if is_instance_valid(flak_muzzle_flash_geo):
			flak_muzzle_flash_geo.visible = true
			flak_muzzle_flash_geo.rotation.z = randf() * TAU

	get_tree().create_timer(0.08).timeout.connect(func():
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_energy = 0.0
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = false
		if is_instance_valid(launcher_muzzle_flash_geo):
			launcher_muzzle_flash_geo.visible = false
		if is_instance_valid(flak_muzzle_flash_geo):
			flak_muzzle_flash_geo.visible = false
	)

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		if game_state != "playing":
			break
		var data: Dictionary = projectiles[i]
		var node: Node3D = data.node
		if not is_instance_valid(node):
			projectiles.remove_at(i)
			continue
		var velocity: Vector3 = data.velocity
		var start := node.global_position
		var finish := start + velocity * delta

		var last_ex: Vector3 = data.get("last_exhaust", start)
		if last_ex.distance_to(finish) >= 0.38:
			_spawn_rocket_exhaust(finish)
			data.last_exhaust = finish

		var query := PhysicsRayQueryParameters3D.create(start, finish)
		query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		data.life -= delta

		if not hit.is_empty() or data.life <= 0:
			var impact: Vector3 = finish if hit.is_empty() else hit.position
			_resolve_rocket_impact(impact, hit, node)
			node.queue_free()
			projectiles.remove_at(i)
			if game_state != "playing":
				break
		else:
			node.global_position = finish
			projectiles[i] = data

func _resolve_rocket_impact(impact: Vector3, hit: Dictionary, projectile: Node3D) -> void:
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	_impact_effect(impact, true, normal)
	_place_impact_mark(hit, true)
	_play_cue_3d("blast", impact)
	var player_target := player.global_position + Vector3.UP * 0.8
	var direct_target: Object = hit.get("collider") if not hit.is_empty() else null

	for enemy in _enemies():
		var target: Vector3 = enemy.global_position + Vector3.UP * 0.8
		if direct_target == enemy:
			_damage_enemy(enemy, 60, impact, true)
			_trigger_hitmarker()
		elif impact.distance_to(target) < 2.8:
			if _blast_exposed(impact, target, enemy, normal):
				_damage_enemy(enemy, 60, impact, true)
				_trigger_hitmarker()
			else:
				_trigger_shield_hit(impact, target)

	if game_state != "playing":
		if is_instance_valid(projectile):
			projectile.queue_free()
		return

	if direct_target == player:
		_player_damage(30, impact, true)
	elif impact.distance_to(player_target) < 2.8:
		if _blast_exposed(impact, player_target, player, normal):
			_player_damage(30, impact, true)
		else:
			_trigger_shield_hit(impact, player_target)
	_feedback("BLAST IMPACT", 2.0, 2)

# Complete Bot Tier Traversal, Combat, and Fallback Behaviors
func _update_bot(delta: float) -> void:
	if mp.active():
		return
	if not is_instance_valid(bot):
		return
	if bot.global_position.y < -5.0:
		_bot_damage(1000)
		return
	if arena_choice == 4 and DeadhallLevel.in_lava(bot.global_position):
		bot_deadhall_lava_timer -= delta
		if bot_deadhall_lava_timer <= 0.0:
			_bot_damage(int(arena_info.get("lava_damage", 12)))
			bot_deadhall_lava_timer = float(arena_info.get("lava_tick", 0.5))
	else:
		bot_deadhall_lava_timer = float(arena_info.get("lava_first_delay", 0.25))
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
			if arena_choice == 3 and bot.global_position.y < 8.0:
				steer = Vector3.ZERO
			bot.velocity.x = steer.x
			bot.velocity.z = steer.z
			bot.velocity.y -= arena_gravity * delta
			bot.move_and_slide()
			_update_bot_chassis_rotation(delta)
			return

	# Timers update
	bot_jump_cooldown = maxf(0.0, bot_jump_cooldown - delta)
	bot_route_repath = maxf(0.0, bot_route_repath - delta)

	# Watchdog timer for horizontal displacement progress
	bot_watchdog_timer -= delta
	if bot_watchdog_timer <= 0.0:
		if bot_route_active:
			var horiz_progress := Vector2(bot.global_position.x - bot_last_watchdog_pos.x, bot.global_position.z - bot_last_watchdog_pos.z).length()
			if horiz_progress < 0.5:
				_abort_bot_route("ramp_obstruction" if bot_route_on_ramp else "stuck_watchdog")
		bot_watchdog_timer = 1.2
		bot_last_watchdog_pos = bot.global_position

	# Knocked off ramp mid-ascent fallback
	if bot_route_on_ramp and bot.is_on_floor() and bot.global_position.y < 0.6:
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
			bot.velocity.y -= arena_gravity * delta
		bot.move_and_slide()
		if bot.is_on_floor() and bot.global_position.y < 1.2:
			bot.velocity.y = 0.0
		_update_bot_chassis_rotation(delta)
		return

	var pursuit_target := player.global_position
	if arena_choice == 4:
		var nodes: Dictionary = arena_info.get("nav_nodes", {})
		var edges: Array = arena_info.get("nav_edges", [])
		var start_id := DeadhallLevel.nearest_node(nodes, bot.global_position)
		var goal_id := DeadhallLevel.nearest_node(nodes, player.global_position)
		var route_ids := DeadhallLevel.route(nodes, edges, start_id, goal_id)
		if route_ids.size() > 1:
			var waypoint: Vector3 = nodes[route_ids[1]]
			if bot.global_position.distance_to(waypoint) < float(arena_info.get("nav_reach", 1.0)) and route_ids.size() > 2:
				waypoint = nodes[route_ids[2]]
			pursuit_target = waypoint

	# Tier traversal state machine:
	if py >= 6.5: # Player is on elevated bridge deck or reactor platform
		if by < 2.4 and not bot_route_active:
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
				# Jump pad on cooldown: fall back to pathfinding toward nearest ramp!
				var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
				if not nearest_ramp.is_empty():
					bot_route_mode = "ramp"
					bot_route_active = true
					bot_bridge_route_active = true
					bot_route_on_ramp = false
					bot_bridge_route_on_ramp = false
					bot_route_entry = nearest_ramp.entry
					bot_route_landing = nearest_ramp.landing
					bot_route_target = nearest_ramp.entry

	elif py > 2.2: # Player is on mid-catwalks or cooling ring
		if by < 2.4 and not bot_route_active:
			var nearest_ramp := _find_nearest_ramp(bot.global_position, player.global_position)
			if not nearest_ramp.is_empty():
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
			if bot_route_on_ramp:
				pursuit_target = bot_route_landing
				var h_dist := Vector2(bot.global_position.x - bot_route_landing.x, bot.global_position.z - bot_route_landing.z).length()
				if h_dist < 1.8:
					_clear_bot_route()
					pursuit_target = player.global_position

		elif bot_route_mode == "jump_pad":
			pursuit_target = bot_route_target
			var h_dist_pad := Vector2(bot.global_position.x - bot_route_target.x, bot.global_position.z - bot_route_target.z).length()
			if h_dist_pad < (0.8 if arena_choice == 3 else 1.8) and absf(bot.global_position.y - bot_route_target.y) < 1.2:
				# Trigger vertical boost
				bot.velocity.y = bot_route_pad_impulse
				if arena_choice == 2 or arena_choice == 3:
					if arena_choice == 3:
						bot.velocity.x = 0.0
						bot.velocity.z = 0.0
					orbital_bot_lift = true
					bot_airborne_timer = 0.0
					_play_cue_3d("jump_pad", bot.global_position)
					bot.move_and_slide()
					return
				_play_cue_3d("jump_pad", bot.global_position)
				# Air-steer toward upper landing deck
				var air_steer := Vector3(bot_route_landing.x - bot.global_position.x, 0, bot_route_landing.z - bot.global_position.z).normalized()
				bot.velocity.x = air_steer.x * 12.0
				bot.velocity.z = air_steer.z * 12.0
			
			if by >= 6.0:
				var h_dist_deck := Vector2(bot.global_position.x - bot_route_landing.x, bot.global_position.z - bot_route_landing.z).length()
				if h_dist_deck < 1.8:
					_clear_bot_route()
					pursuit_target = player.global_position

	# Steering towards pursuit target
	to_player = pursuit_target - bot.global_position
	var eye := bot.global_position + Vector3.UP * 0.9
	var sight_probe := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 0.9)
	sight_probe.exclude = [bot.get_rid(), player.get_rid()]
	var sight_blocked := not get_world_3d().direct_space_state.intersect_ray(sight_probe).is_empty()

	if distance > 6.0 or sight_blocked or bot_route_active:
		var direction := to_player.normalized()
		var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(distance, 4.0))
		probe.exclude = [bot.get_rid(), player.get_rid()]
		var obstruction := get_world_3d().direct_space_state.intersect_ray(probe)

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
					var left_hit := get_world_3d().direct_space_state.intersect_ray(left_probe)
					var right_hit := get_world_3d().direct_space_state.intersect_ray(right_probe)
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

		bot.velocity.x = direction.x * 5.6
		bot.velocity.z = direction.z * 5.6
	# Reactive Evasion logic: detect incoming rockets within 8m and trigger rapid lateral dodges or evasion jumps
	bot_evasion_cooldown = maxf(0.0, bot_evasion_cooldown - delta)
	var evading := false
	if bot_evasion_cooldown <= 0.0:
		for p in projectiles:
			var p_node: Node3D = p.get("node")
			if not is_instance_valid(p_node):
				continue
			var r_pos := p_node.global_position
			var r_vel: Vector3 = p.get("velocity", Vector3.ZERO)
			var to_bot := (bot.global_position + Vector3.UP * 0.9) - r_pos
			var dist_r := to_bot.length()
			if dist_r < 8.0 and to_bot.dot(r_vel) > 0.0:
				bot_evasion_cooldown = 0.95
				evading = true
				var r_dir := r_vel.normalized()
				var lateral := Vector3(-r_dir.z, 0, r_dir.x)
				if randf() > 0.5:
					lateral = -lateral
				bot.velocity.x = lateral.x * 12.0
				bot.velocity.z = lateral.z * 12.0
				if bot.is_on_floor() and randf() < 0.70:
					bot.velocity.y = arena_jump * 1.15
					_play_cue_3d("jump_pad", bot.global_position)
				break

	if not evading:
		if distance > 6.0 or sight_blocked or bot_route_active:
			var direction := to_player.normalized()
			var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(distance, 4.0))
			probe.exclude = [bot.get_rid(), player.get_rid()]
			var obstruction := get_world_3d().direct_space_state.intersect_ray(probe)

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
						var left_hit := get_world_3d().direct_space_state.intersect_ray(left_probe)
						var right_hit := get_world_3d().direct_space_state.intersect_ray(right_probe)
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

			bot.velocity.x = direction.x * 5.6
			bot.velocity.z = direction.z * 5.6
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
			if not get_world_3d().direct_space_state.intersect_ray(wall_probe).is_empty():
				bot_strafe_dir = -bot_strafe_dir
				strafe_vec = Vector3(-los_dir.z, 0, los_dir.x) * bot_strafe_dir

			bot.velocity.x = strafe_vec.x * 6.4
			bot.velocity.z = strafe_vec.z * 6.4

	if not bot.is_on_floor():
		bot.velocity.y -= arena_gravity * delta
	else:
		bot.velocity.y = 0.0
		if distance > 4.0 and (randf() < 0.008 or (bot.get_slide_collision_count() > 0 and randf() < 0.025)):
			bot.velocity.y = arena_jump * 0.85

	bot.move_and_slide()
	_update_bot_chassis_rotation(delta)

	# Dodgeable Plasma Bolt Firing with line of sight (replaces instantaneous raycast)
	if distance < 36.0 and bot_fire_wait <= 0.0 and not sight_blocked:
		bot_fire_wait = randf_range(1.05, 1.35)
		_bot_fire_plasma_bolt()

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

# Procedural Animation Blending Rig Driver
func _update_bot_procedural_rig(delta: float) -> void:
	if mp.active():
		return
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

# Dodgeable Rival Projectile Spawning (28 m/s, 2.5s life)
func _bot_fire_plasma_bolt() -> void:
	var muzzle_pos: Vector3
	if is_instance_valid(bot_carbine_muzzle):
		muzzle_pos = bot_carbine_muzzle.global_position
	else:
		muzzle_pos = bot.global_position + Vector3(0.35, 1.25, -0.3)
	if is_instance_valid(bot_carbine_muzzle):
		var flash := _sprite_quad(bot_carbine_muzzle, "amber_flash", Vector2.ONE * randf_range(0.45, 0.65))
		flash.rotation.z = randf() * TAU
		get_tree().create_timer(0.1).timeout.connect(flash.queue_free)

	var target := player.global_position + Vector3(randf_range(-0.15, 0.15), (0.65 if crouching else 1.0) + randf_range(-0.12, 0.12), randf_range(-0.15, 0.15))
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
	var halo := _sprite_quad(bolt, "glow", Vector2.ONE * 0.65)
	var halo_mat: StandardMaterial3D = halo.material_override
	halo_mat.albedo_color = Color(1.0, 0.36, 0.08, 0.85)

	var bolt_light := OmniLight3D.new()
	bolt_light.light_color = ArenaBuilder.AMBER
	bolt_light.light_energy = 1.6
	bolt_light.omni_range = 3.5
	bolt.add_child(bolt_light)

	add_child(bolt)
	bolt.global_position = muzzle_pos
	bolt.look_at(muzzle_pos + dir, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT)

	bot_projectiles.append({
		"node": bolt,
		"velocity": dir * 28.0,
		"life": 2.5,
		"origin": muzzle_pos
	})
	_play_cue_3d("bot_plasma", muzzle_pos)

# Frame-by-Frame Raycast Sweep for Rival Projectiles
func _update_bot_projectiles(delta: float) -> void:
	for i in range(bot_projectiles.size() - 1, -1, -1):
		if game_state != "playing":
			break
		var data: Dictionary = bot_projectiles[i]
		var bolt: Node3D = data.get("node")
		if not is_instance_valid(bolt):
			bot_projectiles.remove_at(i)
			continue
		var velocity: Vector3 = data.velocity
		var start := bolt.global_position
		var finish := start + velocity * delta

		var query := PhysicsRayQueryParameters3D.create(start, finish)
		query.exclude = [bot.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		data.life -= delta

		if not hit.is_empty() or data.life <= 0.0:
			if not hit.is_empty():
				var impact: Vector3 = hit.position
				var normal: Vector3 = hit.get("normal", Vector3.UP)
				_spawn_impact_sparks(impact, normal, false)
				if hit.collider == player:
					var bolt_origin: Vector3 = data.get("origin", impact)
					_player_damage(14, bolt_origin, true)
				else:
					_play_cue_3d("impact", impact)
			bolt.queue_free()
			bot_projectiles.remove_at(i)
			if game_state != "playing":
				break
		else:
			bolt.global_position = finish
			bot_projectiles[i] = data

func _clear_bot_route() -> void:
	bot_route_active = false
	bot_bridge_route_active = false
	bot_route_on_ramp = false
	bot_bridge_route_on_ramp = false
	bot_route_mode = "direct"

func _find_nearest_jump_pad(bot_pos: Vector3) -> Dictionary:
	var best_pad: Dictionary = {}
	var best_dist := 9999.0
	for pad in jump_pads:
		var d: float = bot_pos.distance_to(pad.pos)
		if d < best_dist:
			best_dist = d
			best_pad = pad
	return best_pad

func _find_nearest_ramp(bot_pos: Vector3, player_pos: Vector3) -> Dictionary:
	var best_ramp: Dictionary = {}
	var best_cost := 9999.0
	for ramp in ramps:
		var entry: Vector3 = ramp.entry
		var landing: Vector3 = ramp.landing
		var cost: float = bot_pos.distance_to(entry) + entry.distance_to(landing) + landing.distance_to(player_pos)
		if cost < best_cost:
			best_cost = cost
			best_ramp = ramp
	return best_ramp

# The computer rival when playing alone, otherwise the other players.
func _enemies() -> Array:
	return mp.enemies() if mp.active() else [bot]

func _is_enemy(body) -> bool:
	return mp.is_enemy(body) if mp.active() else body == bot

func _damage_enemy(body, amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, visual_feedback: bool = true) -> void:
	if body == bot:
		_bot_damage(amount, origin, directional, visual_feedback)
		return
	if directional:
		_play_cue_3d("impact", origin)
	mp.hit(body, amount, origin)

func _bot_damage(amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, visual_feedback: bool = true) -> void:
	# Directional metallic hull-impact cue at the hit location.
	if directional:
		_play_cue_3d("impact", origin)

	# Kinetic hit-flinch recoil offsets (decaying smoothly in _update_bot_procedural_rig)
	bot_flinch_pitch = -0.32 * clampf(amount / 30.0, 0.6, 1.5)
	bot_flinch_yaw = randf_range(-0.16, 0.16)
	bot_flinch_offset = Vector3(randf_range(-0.06, 0.06), 0.04, 0.08)

	if visual_feedback:
		bot_mesh.material_override = ArenaBuilder.create_material(Color(1.0, 0.78, 0.35), 0.2, 0.2, Color(1.0, 0.78, 0.35), 3.0)
		var flash_mat := bot_mesh.material_override
		get_tree().create_timer(0.12).timeout.connect(func():
			if is_instance_valid(bot_mesh) and bot_mesh.material_override == flash_mat:
				bot_mesh.material_override = bot_base_material
		)
	bot.set_meta("health", int(bot.get_meta("health", 100)) - amount)
	if int(bot.get_meta("health")) <= 0:
		_spawn_elimination_burst(bot.global_position, true)
		_play_cue("elimination")
		player_score += 1
		bot.position = get_bot_spawn()
		bot.velocity = Vector3.ZERO
		_reset_bot_navigation()
		bot.set_meta("health", 100)
		_feedback("RIVAL ELIMINATED", 2.0, 3)
		_check_end()

func _player_damage(amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false) -> void:
	health -= amount
	# Keep the local damage sting, layered with a directional hull-impact cue from the source.
	_play_cue("damage")
	if directional:
		_play_cue_3d("impact", origin)
	if damage_notice_left <= 0.0 and (notice_time <= 0.0 or notice_tier < 2 or not is_instance_valid(notice_label) or notice_label.text.is_empty()):
		if is_instance_valid(notice_label):
			_feedback("DAMAGE TAKEN", 1.0, 1)
			damage_notice_left = 2.0

	# Screen-edge crimson flash vignette fading via tween over 0.35s
	if is_instance_valid(damage_vignette):
		damage_vignette.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_property(damage_vignette, "modulate:a", 0.0, 0.35)

	if health <= 0:
		var was_paused := game_state == "paused"
		var online: bool = mp.connected() and mp.active()
		if not online:
			bot_score += 1
		_spawn_elimination_burst(player.global_position, false)
		_play_cue("elimination")
		health = 100
		_restore_player_spawn()
		_reset_bot_navigation()
		_feedback("ELIMINATED — RESPAWNED", 1.2, 3)
		if online:
			mp.died()
		else:
			_check_end()
		# Dying with the menu open leaves it open.
		if was_paused and game_state == "playing":
			game_state = "paused"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud()

func _restore_player_spawn() -> void:
	player.position = mp.spawn_point() if mp.active() else get_player_spawn()
	player.velocity = Vector3.ZERO
	_reset_player_jump()
	# Godot's forward direction is -Z; point horizontally at the arena center.
	var toward_center := -player.position
	player.rotation = Vector3(0, atan2(-toward_center.x, -toward_center.z), 0)
	camera.rotation = Vector3.ZERO
	camera.make_current()
	game_state = "playing"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _reset_player_jump() -> void:
	jumps_used = 0
	coyote_left = 0.0
	jump_buffer_left = 0.0
	player_jump_cooldown = 0.0
	_reset_movement()

func _check_end() -> void:
	if player_score >= TARGET_FRAGS or bot_score >= TARGET_FRAGS:
		game_state = "finished"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var result := "VICTORY" if player_score >= TARGET_FRAGS else "DEFEAT"
		_play_cue("victory" if result == "VICTORY" else "defeat")
		_show_overlay(result, "Final score   %d  —  %d\nClick to play again" % [player_score, bot_score])

func _update_pickups(delta: float) -> void:
	for i in range(pickups.size()):
		var data: Dictionary = pickups[i]
		if data.timer > 0.0:
			data.timer -= delta
			if data.timer <= 0.0:
				pickup_nodes[i].visible = true
			pickups[i] = data
			continue

		if not pickup_nodes[i].visible:
			continue
		# Animate only the artwork; the pickup's collection origin stays fixed.
		var phase := Time.get_ticks_msec() * 0.001
		for child in pickup_nodes[i].get_children():
			if child is Node3D and child != pickup_nodes[i].get_child(0) and child != pickup_nodes[i].get_child(1):
				if not child.has_meta("art_origin"):
					child.set_meta("art_origin", child.position)
				var art_origin: Vector3 = child.get_meta("art_origin")
				child.rotation.y += delta * 0.7
				child.position.y = art_origin.y + sin(phase * 2.0 + float(i)) * 0.09

		if player.global_position.distance_to(pickup_nodes[i].global_position) < 1.6:
			if data.kind == "health":
				health = mini(100, health + 40)
				_feedback("PICKUP — HEALTH +40", 2.0, 2)
			elif data.kind == "flak":
				flak_ammo = mini(24, flak_ammo + 8)
				_feedback("PICKUP — FLAK SHELLS +8", 2.0, 2)
			else:
				ammo = mini(40, ammo + 15)
				rocket_ammo = mini(16, rocket_ammo + 4)
				flak_ammo = mini(24, flak_ammo + 2)
				_feedback("PICKUP — AMMO +15 / +4 / +2", 2.0, 2)
			
			data.timer = 8.0
			pickup_nodes[i].visible = false
			pickups[i] = data
			_play_cue_3d("pickup", pickup_nodes[i].global_position)

func _clear_impact_effects() -> void:
	flak_pellets.clear()
	for shard in flak_shards:
		shard.visible = false
	for sparks in flak_sparks:
		sparks.emitting = false
		sparks.restart()
		sparks.emitting = false
		sparks.visible = false
	flak_shard_cursor = 0
	flak_spark_cursor = 0
	for mark in impact_marks:
		if is_instance_valid(mark):
			mark.queue_free()
	impact_marks.clear()
	for child in get_children():
		if child.name == "ImpactEffect" or child.name == "ImpactSparks" or child.name == "IonTracerBeam" or child.name == "RocketExhaust" or child.name == "EliminationBurst" or child.name == "EliminationRing" or child.name == "BotPlasmaBolt" or child.name == "DoubleJumpBurst" or child.name == "FlakPellet":
			child.queue_free()
	for bp in bot_projectiles:
		var bp_node: Node3D = bp.get("node")
		if is_instance_valid(bp_node):
			bp_node.queue_free()
	bot_projectiles.clear()

func _mat(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	return ArenaBuilder.create_material(color, 0.6, 0.4, color if emission > 0.0 else Color.BLACK, emission)

func _draw_weapon(kind: int) -> void:
	_switch_weapon_model(kind)

func _trigger_muzzle_flash(kind: int) -> void:
	_trigger_weapon_recoil(kind)

func _update_hud() -> void:
	health_label.text = str(health)
	ammo_label.text = "%s   %02d" % [["RIFLE", "LAUNCHER", "FLAK"][selected_weapon], [ammo, rocket_ammo, flak_ammo][selected_weapon]]
	score_label.text = "YOU %d   —   %d %s" % [player_score, bot_score, "BEST" if mp and mp.active() else "RIVAL"]
	weapon_tag.text = "1 RIFLE %02d   2 LAUNCH %02d   3 FLAK %02d" % [ammo, rocket_ammo, flak_ammo]
	weapon_art.visible = hud_detail_level >= 2
	notice_plate.visible = not notice_label.text.is_empty() and (hud_detail_level == 3 or notice_label.text == "ELIMINATED — RESPAWNED")
