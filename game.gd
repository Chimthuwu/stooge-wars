extends Node3D

signal map_pickups_replaced

const ArenaBuilder := preload("res://arena_builder.gd")
const DistrictWeather := preload("res://weather/district_weather.gd")
const ShadowFog := preload("res://weather/shadow_fog.gd")
const TextureFactory := preload("res://texture_factory.gd")
const ExtraLevels := preload("res://extra_levels.gd")
const PsychosisBasin := preload("res://psychosis_basin.gd")
const Navigation := preload("res://arena_navigation.gd")
const Extras := preload("res://extras.gd")
const Multiplayer := preload("res://mp.gd")
const Hud := preload("res://hud.gd")
const SkyWorld := preload("res://sky/base.gd")
const SkyAir := preload("res://sky/air.gd")
const Watchers := preload("res://watchers.gd")
const SKY_WORLDS := [preload("res://sky/city_world.gd"), preload("res://sky/hell_world.gd"), preload("res://dream/dream_world.gd")]   # City to Moon, on the Tower City generator; Crawling Out of Hell; the open world
# Map indices all come from map_catalog.gd, which is the one list of maps in the game. Nothing
# compares against a bare number any more: `arena_choice < SKY` is "an arena", `>= SKY` a world.
const BRIDGEWORKS := MapCatalog.BRIDGEWORKS
const FOUNDRY := MapCatalog.FOUNDRY
const HELIX := MapCatalog.HELIX
const YARD := MapCatalog.YARD
const BASIN := MapCatalog.PSYCHOSIS_BASIN
const DECK16 := MapCatalog.DECK16
const CITY := MapCatalog.CITY_TO_MOON
const JOURNEY := MapCatalog.JOURNEY
const SKY := MapCatalog.SKY
const LAST_ARENA := MapCatalog.LAST
const ARENA_COUNT := MapCatalog.ARENA_COUNT
const WarmUp := preload("res://warm_up.gd")
const BuildClock := preload("res://build_clock.gd")
const Lava := preload("res://lava.gd")
const Ut99Arena := preload("res://ut99_arena.gd")
const Menu := preload("res://menu.gd")
const Settings := preload("res://settings.gd")
const Flyover := preload("res://menu_flyover.gd")
const Music := preload("res://music.gd")
const Portals := preload("res://portals.gd")
const GunKit := preload("res://gun_kit.gd")
const Riding := preload("res://arena_riding.gd")
const Destruction := preload("res://destruction/destruction.gd")
const Fighter := preload("res://fighter.gd")
const PORTAL_RESPAWN := 45.0

const VIEWMODEL_LAYER := 2
const GRAPPLE_RANGE := 140.0
const GRAPPLE_PULL := 85.0
const GRAPPLE_TOP_SPEED := 46.0

const SPRINT_DRAIN := 24.0
const ENERGY_REGEN := 20.0
const SLIDE_COST := 15.0

const TARGET_FRAGS := 10
const MAX_SPEED := 12.0
const GROUND_ACCEL := 54.0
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

# Landing control. [arena, open world]
const AIR_STEER := [14.0, 42.0]     # speeding up the way you push
const AIR_BRAKE := [18.0, 48.0]     # pushing against your own speed
const AIR_GRIP := [7.0, 28.0]       # shedding sideways drift while steering
const AIR_DRAG := [0.0, 16.0]       # letting go of the keys, unless something threw you
const STOP_FRICTION := [30.0, 55.0]
const LAND_KEEP := [0.55, 0.2]      # share of speed kept on touchdown with no keys held
const LAND_COAST := [6.0, 3.0]      # and never more than this

# Weapons: 0 rifle, 1 launcher, 2 flak cannon, 3 sniper, 4 pulse rifle (kind "laser") ... 21 beam cannon.
const Energy := preload("res://energy.gd")
const Shrinking := preload("res://shrinking.gd")
const Guns := preload("res://gun_kit.gd")
const ShotArt := preload("res://shot_art.gd")
const Burning := preload("res://burning.gd")
const Racing := preload("res://racing/director.gd")
const WEAPON_NAMES := ["RIFLE", "LAUNCHER", "FLAK", "SNIPER", "PULSE RIFLE", "NAILGUN", "NAILER", "ARC RIFLE", "GRENADIER", "PLASMA CANNON", "SAWBLADE", "STICKY MINES", "GLAIVE", "THUMPER", "PORTAL GUN", "SUPER NAILGUN", "PUMP SHOTGUN", "FLAMETHROWER", "LIGHTNING GUN", "SHRINKER", "FREEZER", "HELLION BEAM CANNON"]
const PORTAL_GUN := 14   # its own gun: LMB places portal A, RMB (alt fire) portal B
const DEV_SECRET_CODE := "#STOOGEDEVuwu"
const WEAPON_KINDS := {"launcher": 1, "shotgun": 2, "sniper": 3, "laser": 4, "rail": 5, "nailer": 6, "arc": 7, "grenade": 8, "plasma": 9, "saw": 10, "sticky": 11, "glaive": 12, "thump": 13, "supernail": 15,
	"pump": 16, "flame": 17, "lightning": 18, "shrink": 19, "freeze": 20, "beam": 21}
const WEAPON_AMMO := [-1, 8, 12, 6, 70, 6, 60, 14, 8, 3, 10, 6, 12, 8, -1, 40, 8, 240, 12, 6, 6, 100]   # open worlds: what one pickup gives
const WEAPON_AMMO_MAX := [-1, 24, 36, 18, 210, 18, 180, 42, 24, 9, 30, 18, 36, 24, -1, 120, 24, 480, 36, 18, 18, 300]
const WEAPON_RESPAWN := 7.0
# Right-click alternate fire, one line per gun (shown in the HUD on weapon switch).
# LMB fire, RMB alt fire, MMB aim/scope, wheel cycles (settings.gd defaults).
const ALT_HINTS := ["3-ROUND BURST", "AIRBURST ROCKET / DETONATE", "CONCENTRATED SLUG", "HOLD TO AIM / SCOPE", "CHARGED PULSE (HOLD)", "OVERCHARGE PIERCE x5", "FOCUSED STREAM", "DOUBLE CHAIN", "SHORT-FUSE GRENADE", "RAPID PLASMA BOLTS", "AREA-DENIAL DISC", "DETONATE MINES", "RECALL ALL BLADES", "RADIAL PULSE", "PLACE PORTAL B", "3-NAIL SUPER BURST", "NONE", "NONE", "NONE", "NONE", "NONE", "OVERLOAD BURST"]
const RIFLE_DAMAGE := 22    # 5 shots, 0.88 s: the baseline every pickup should beat somehow
# The starter gun is the original ion rifle. The short ion pistol (gun_kit.pistol, green tracer, its own
# muzzle) is kept for later: set this to true to make it the starter sidearm again. Nothing else changes.
const STARTER_PISTOL := false
const SNIPER_DAMAGE := 100  # health never goes over 100, so this is always a one-shot kill
const SNIPER_WAIT := 1.4
const SNIPER_FOV := 20.0
const SNIPER_RANGE := 600.0
const ROCKET_DAMAGE := 85
const ROCKET_RADIUS := 4.0
# The pulse rifle's charged alternate fire: a hitscan lance of the same amber energy.
const LASER_RANGE := 55.0
const LASER_COLOR := Color(1.0, 0.6, 0.1)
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
# How far below the map a fall stops being recoverable. Set per arena (`void_y`); a map with
# a lower chamber puts this under the chamber rather than at a fixed height.
var void_y := -5.0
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
var grapple_line: Node3D
var cable_mesh: CylinderMesh
var grapple_requested := false
const HOOK_BUFFER := 0.12
const HOOK_RELEASE_RADIUS := 2.6
const HOOK_RECOVERY := 0.25
const HOOK_MISS := 0.35
var hook_ready := false
var hook_recovery := HOOK_RECOVERY
var weapon_power := 1.0            # Journey: raised by each eye you give your weapon
var grapple_unlocked := true   # open worlds can hold it back (Crawling Out of Hell, until platform 0)
const GLIDE_HOLD_TIME := 0.15
var glide_hold_time := 0.0
var glide_used := 0.0
var sky_world
const CITY_EXIT_SPEED := 9.0
var driving = null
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
# On-foot third-person camera (F5): pulled back behind you, your own fighter shown.
var third_person := false
var tp_body: Node3D
var tp_parts := {}
var tp_walk := {}
const TP_DISTANCE := 3.4

# Overhauled Articulated Cybernetic Rival Rig

# Bot Procedural Animation Blending State

# Bot Tactical Combat & Reactive Evasion State
var bot_projectiles: Array[Dictionary] = []
var impact_marks: Array[Node3D] = []

var hud: CanvasLayer
var notice_label: Label
var notice_plate: Control
var health_value: Label
var rifle_value: Label
var rocket_value: Label
var flak_value: Label
var screen
var muzzle_flash: Control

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
var vm_drift := Vector2.ZERO
var vm_landing := 0.0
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
var energy := 100.0
var energy_wait := 0.0
var exhausted := false
var sprinting := false
var boost_time := 0.0
var mayhem_time := 0.0
var fury_time := 0.0        # open worlds: double damage to creatures
var leap_time := 0.0        # open worlds: higher jumps
var hud_ui
var announcer  # the arena announcer (announcer.gd)
var skull      # THE SKULL (skull.gd)
var hellhogs   # the feral hogs a long streak earns (hellhogs.gd)
const Outbreak = preload("res://zombie_director.gd")
var zombie: Outbreak
var invasion: InvasionDirector   # ALIEN INVASION (invasion.gd); idle unless the menu armed it
var crosshair: Control
var selected_weapon := 0
# For the HUD: which guns you hold, and rounds left in each (-1 is unlimited).
var owned: Array[bool] = [true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false]
var ammo: Array[int] = [-1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, 0]
var extras
var dev_code_buffer := ""
var dev_code_time_left := 0.0
var sniper_wait := 0.0
var laser_wait := 0.0
var laser_charge := 0.0
var rifle_burst_left := 0
var rifle_burst_t := 0.0
var alt_held_prev := false
var charge_orb: Node3D
var remote_rockets: Array = []
var viewmodel_laser: Node3D
var laser_glow_mat: StandardMaterial3D
var viewmodel_cannon: Node3D
var arms := Energy.new()       # pulse rifle and beam cannon (energy.gd)
var shrinking := Shrinking.new() # who is small, and stepping on them (shrinking.gd)
var remote_bolt_gun := 0         # which gun the last bot shot from another machine came from
var burning := Burning.new()     # who is on fire (burning.gd)
var race := Racing.new()         # RACING (racing/director.gd); idle unless the menu armed it
var shot_art := ShotArt.new()    # flames, tracers, blades and the rest in flight (shot_art.gd)
var scoped := false
var scope_overlay: Control
var viewmodel_sniper: Node3D
var sniper_muzzle_flash_geo: Node3D
var sniper_glow_mat: StandardMaterial3D
var sniper_beam_mat: StandardMaterial3D
var landing_marker: MeshInstance3D
var air_momentum := false   # something threw you, so letting go of the keys keeps the speed
var air_time := 0.0
var left_speed := 0.0
var knot_used: Object = null  # the climb knot hooked since you last stood on something
var pickups_wait := 0
var pickup_fighters := -1
var rocket_wait := 0.0
var fire_wait := 0.0
var flak_wait := 0.0

var projectiles: Array[Dictionary] = []
var flak_pellets: Array[Dictionary] = []
const FLAK_POOL_SIZE := 64
var flak_shards: Array[Node3D] = []
var flak_sparks: Array[CPUParticles3D] = []
var flak_shard_cursor := 0
var flak_spark_cursor := 0
var master_volume := 0.35
var settings
var music
var notice_time := 0.0
var notice_tier := 0
var mouse_sensitivity := 0.002
var game_state := "title"
var flyover      # the rainy city flight behind the main menu
var menu_city := true   # false in headless tests, which build the maps they need themselves
var hud_detail_level := 2

var arena_choice := 0
var built_ruined := false
var built_choice := -1      # the arena_choice whose map arena_root actually holds; -1 before the first build
var arena_root: Node3D
var arena_info: Dictionary = {}
var world_environment: WorldEnvironment
var arena_sky_material: PanoramaSkyMaterial
var arena_key_light: DirectionalLight3D

const TOXIC_DAMAGE := 6       # a swamp's poison: about four seconds from full health
const TOXIC_TICK := 0.25
var toxic_until := 0          # ms: the screen says you are in it until then
var pickup_nodes: Array[Node3D] = []
var pickups: Array[Dictionary] = []
var jump_pads: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var teleports: Array[Dictionary] = []
var teleport_cooldown := 0.0
var player_jump_cooldown := 0.0
var lava_timer := 0.0
var sky_pad_side := 0.0

var audio_players: Array[AudioStreamPlayer] = []
var audio_cursor := 0
var audio_players_3d: Array[AudioStreamPlayer3D] = []
var audio_cursor_3d := 0
var glide_audio: AudioStreamPlayer

# Bot Navigation & Fallback state

func get_player_spawn() -> Vector3:
	if arena_choice >= SKY:
		return arena_info.get("player_spawn", Vector3(0, 601, 5))
	var points: Array = arena_info.get("spawn_points", [])
	if points.size() < 2:
		return arena_info.get("player_spawn", Vector3(0, 1, -36)) + Vector3.UP * 0.3
	# Start as far from the other end's spawn as the map allows.
	var enemy_pos: Vector3 = points[1]
	var best: Vector3 = points[0]
	var best_distance := -1.0
	for point in points:
		var candidate: Vector3 = point
		var distance := candidate.distance_squared_to(enemy_pos)
		if distance > best_distance:
			best = candidate
			best_distance = distance
	return best + Vector3.UP * 0.3

func get_bot_spawn() -> Vector3:
	if arena_choice >= SKY:
		return arena_info.get("bot_spawn", Vector3(0, 601, -5))
	var points: Array = arena_info.get("spawn_points", [])
	if points.size() < 2:
		return arena_info.get("bot_spawn", Vector3(0, 1, 36)) + Vector3.UP * 0.3
	# The opposite end from the player.
	var player_spawn := get_player_spawn()
	var best: Vector3 = points[1]
	var best_distance := -1.0
	for point in points:
		var candidate: Vector3 = point
		var distance := candidate.distance_squared_to(player_spawn)
		if distance > best_distance:
			best = candidate
			best_distance = distance
	return best + Vector3.UP * 0.3

var mp
var console   # console.gd
var riding   # arena_riding.gd: the arena vehicles, as the player, the bots and the room see them
var destruction   # destruction/destruction.gd: the arena's breakable props, or null
var lock_grace := 0.0
var warming := false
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
var aim_toggled := false   # middle-click aim toggle; dropped on switch/portal/driving
var aim_blend := 0.0
var portals
var has_portal := false
var portal_module: Node3D
var viewmodel_portal: Node3D
var portal_tip: MeshInstance3D
var sky_portal_spot := Vector3.INF

# True when the portal gun is in your hands: LMB/RMB place portals, MMB does not aim it.
func portal_ready() -> bool:
	return has_portal and owned[PORTAL_GUN] and selected_weapon == PORTAL_GUN and switch_state == SwitchState.NONE

func _shoot_portal(slot: int) -> void:
	portals.shoot(slot)
	if is_instance_valid(portal_tip):
		portal_tip.material_override = Portals._paint(portals.next, true)

# A sky world may call this from setup() to say where its module lies.
func add_portal_pickup(at: Vector3) -> void:
	sky_portal_spot = at

func _portal_spot() -> Vector3:
	if arena_choice < SKY:
		return arena_info.get("portal_spot", Vector3.INF)
	if sky_portal_spot != Vector3.INF:
		return sky_portal_spot
	# Until the world says otherwise: the third resting place up the climb.
	var rests: Array = sky_world.climb.steps.slice(1).filter(func(step): return step.kind == "rest")
	return rests[mini(2, rests.size() - 1)].at + Vector3(0, 0.7, 3) if not rests.is_empty() else Vector3.INF

func _set_portal_module(on: bool) -> void:
	has_portal = on
	owned[PORTAL_GUN] = on
	ammo[PORTAL_GUN] = -1
	if not on and (selected_weapon == PORTAL_GUN or target_weapon == PORTAL_GUN):
		selected_weapon = 0
		target_weapon = 0
		_switch_weapon_model(0)

func _ready() -> void:
	arms.setup(self)
	shrinking.setup(self)
	shot_art.setup(self)
	burning.setup(self)
	_prepare_effects()
	# Arena checks can place the expanded Vault pickups before the first spawn refill.
	owned.resize(WEAPON_NAMES.size())
	owned.fill(false)
	owned[0] = true
	ammo.resize(WEAPON_NAMES.size())
	ammo.fill(0)
	ammo[0] = -1
	ammo[PORTAL_GUN] = -1
	settings = Settings.new(self)
	settings.load_file()
	settings.apply_audio()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_world()
	settings.apply_display()
	settings.apply_graphics()
	_setup_audio()
	_build_flak_pool()
	_build_landing_marker()
	_build_hud()
	portals = Portals.new()
	portals.game = self
	add_child(portals)
	extras = Extras.new()
	_make_player()
	mp = Multiplayer.new()
	mp.game = self
	announcer = Announcer.new()
	announcer.game = self
	add_child(announcer)
	skull = Skull.new()
	skull.game = self
	add_child(skull)
	hellhogs = Hellhogs.new()
	hellhogs.game = self
	add_child(hellhogs)
	invasion = InvasionDirector.new()
	invasion.game = self
	add_child(invasion)
	race.setup(self)
	add_child(race)
	zombie = preload("res://zombie_director.gd").new()
	zombie.game = self
	add_child(zombie)
	riding = Riding.new(self)
	add_child(riding)
	settings.load_match()
	# Behind the menu is the real City to Moon; the chosen arena is built when you pick one.
	menu_city = DisplayServer.get_name() != "headless" and settings.menu_live_city
	if menu_city:
		arena_choice = CITY
	elif DisplayServer.get_name() != "headless" and (arena_choice >= SKY or arena_choice == DECK16 or MapCatalog.has_vehicles(arena_choice)):
		# Nothing shows this arena until one is picked, so start on one that builds in a moment.
		arena_choice = MapCatalog.BRIDGEWORKS
	_build_arena()
	flyover = Flyover.new()
	add_child(flyover)
	flyover.setup(self)
	add_child(mp)
	mp.changed.connect(_on_room_changed)
	# The bots need the level's floors to exist before choosing where to stand.
	mp.refresh()
	music = Music.new()
	add_child(music)
	console = load("res://console.gd").new(self)
	add_child(console)
	_set_volume(master_volume)
	_show_title()
	if OS.get_cmdline_user_args().has("--astra-playtest"):
		add_child(preload("res://tools/astra_play.gd").new())
	if DisplayServer.get_name() != "headless":
		_warm_up()
	var args := OS.get_cmdline_user_args()
	var custom := args.find("--custom-map")
	if custom >= 0 and custom+1 < args.size():
		_launch_package.call_deferred(args[custom+1])

func _warm_up() -> void:
	warming = true
	AudioServer.set_bus_mute(0, true)
	game_state = "playing"
	screen.visible = false
	# Draw the portals and the module once, so a browser builds their shaders now.
	var samples := Node3D.new()
	add_child(samples)
	for slot in 2:
		var sample := Portals.art(slot)
		samples.add_child(sample)
		sample.global_position = camera.global_position - camera.global_transform.basis.z * 5.0 + camera.global_transform.basis.x * (slot * 2.0 - 1.0)
	viewmodel_portal.visible = true
	await WarmUp.run(self)
	samples.queue_free()
	viewmodel_portal.visible = false
	warming = false
	AudioServer.set_bus_mute(0, false)
	mp.reset_scores()
	health = 100
	_go_to_menu()

# Pulsing light cache (see _process): the arena these were found in, its core light and its pad lights.
var glow_root: Node3D
var glow_core: Node
var glow_pads: Array = []

func _process(delta: float) -> void:
	_look_with_stick(delta)
	# Behind the still picture there is nothing to draw.
	get_viewport().disable_3d = not warming and is_instance_valid(screen) and screen.still_showing()
	if dev_code_time_left > 0.0:
		dev_code_time_left -= delta
		if dev_code_time_left <= 0.0:
			dev_code_buffer = ""
	_update_stance(delta)
	if OS.has_feature("web") and not warming and game_state == "playing" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		lock_grace += delta
		if lock_grace > 0.4:
			lock_grace = 0.0
			game_state = "paused"
			_show_overlay("PAUSED", "Click resume to carry on")
	else:
		lock_grace = 0.0
	if game_state == "playing":
		camera.rotation.z = move_toward(camera.rotation.z, 0.0, delta * 0.35)
		fire_wait = maxf(0.0, fire_wait - delta)
		rocket_wait = maxf(0.0, rocket_wait - delta)
		flak_wait = maxf(0.0, flak_wait - delta)
		sniper_wait = maxf(0.0, sniper_wait - delta)
		laser_wait = maxf(0.0, laser_wait - delta)
		player_jump_cooldown = maxf(0.0, player_jump_cooldown - delta)
		boost_time = maxf(0.0, boost_time - delta)
		mayhem_time = maxf(0.0, mayhem_time - delta)
		fury_time = maxf(0.0, fury_time - delta)
		leap_time = maxf(0.0, leap_time - delta)
		_update_weapon_switching(delta)
		if not laid_low():
			_hold_to_fire()
			_update_alt_fire(delta)
		_update_barrel_heat(delta)
		_update_viewmodel_motion(delta)
		if grapple_attached:
			_update_grapple_line()
		
		_update_projectiles(delta)
		_update_flak_pellets(delta)
		extras.update(delta)
		_update_pickups(delta)
		_update_hud()
		
		# Pulsing amber reactor core illumination in Reactor Foundry (energy >= 2.5 with 10m radius)
		# The pulsing lights are found once per arena, not by searching the whole arena tree every frame.
		if is_instance_valid(arena_root) and arena_root != glow_root:
			glow_root = arena_root
			glow_core = arena_root.find_child("ReactorCoreLight", true, false) if arena_choice == FOUNDRY else null
			glow_pads = arena_root.find_children("PadGlow", "OmniLight3D", true, false)
		if is_instance_valid(glow_core) and arena_choice == FOUNDRY:
			glow_core.light_energy = 3.0 + sin(Time.get_ticks_msec() * 0.0035) * 0.45
		for pad_light in glow_pads:
			if is_instance_valid(pad_light):
				pad_light.light_energy = 2.4 + sin(Time.get_ticks_msec() * 0.004) * 0.6
	else:
		if is_instance_valid(viewmodel_container):
			viewmodel_container.visible = false
	if is_instance_valid(glide_audio):
		if game_state == "playing" and gliding:
			if not glide_audio.playing:
				glide_audio.play()
		elif glide_audio.playing:
			glide_audio.stop()
	
	_update_scope()
	arms.update(delta)
	shot_art.update(delta)
	_update_landing_marker()
	riding.frame(delta)
	_third_person_frame(delta)

	notice_time = maxf(0.0, notice_time - delta)
	if notice_time <= 0.0:
		notice_tier = 0
		if is_instance_valid(notice_label):
			notice_label.text = ""
	if is_instance_valid(notice_plate):
		notice_plate.visible = not notice_label.text.is_empty() and (notice_tier >= 2 or hud_detail_level == 3)

func _update_viewmodel_motion(delta: float) -> void:
	if not is_instance_valid(viewmodel_container) or not is_instance_valid(player):
		return
	
	viewmodel_container.visible = game_state == "playing" and not laid_low() and not driving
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
	var settle := 1.0 - exp(-8.5 * delta)
	vm_sway_pos = vm_sway_pos.lerp(Vector3.ZERO, settle)
	vm_sway_rot = vm_sway_rot.lerp(Vector3.ZERO, settle)

	# The weapon trails a strafe or a rising swing and dips on landing.
	# Only move the model. The camera and the firing ray stay on target.
	var side := clampf(player.velocity.dot(player.global_basis.x) / 14.0, -1.0, 1.0)
	var lift := 0.0 if player.is_on_floor() else clampf(player.velocity.y / 10.0, -1.0, 1.0)
	vm_drift = vm_drift.lerp(Vector2(side, lift), settle)
	vm_landing *= exp(-13.0 * delta)
	var motion: float = (1.0 - aim_blend) * settings.effects_scale()
	var dip := (vm_drift.y * 0.024 + vm_landing) * motion

	# 4. Composite final viewmodel transform
	var rest := VM_REST_POS.lerp(Vector3(0.0, -0.205, -0.36), aim_blend)
	viewmodel_container.position = rest + viewmodel_recoil_pos + (vm_bob_offset + vm_sway_pos) * (1.0 - 0.75 * aim_blend) + Vector3(0, vm_switch_offset_y, 0)
	viewmodel_container.rotation = Vector3(viewmodel_recoil_rot + vm_sway_rot.x + vm_switch_rot_x, vm_sway_rot.y, vm_sway_rot.z)
	viewmodel_container.position += Vector3(-vm_drift.x * motion * 0.018, -dip, 0)
	viewmodel_container.rotation += Vector3(-dip * 0.7, 0, vm_drift.x * motion * 0.07)
	# Shrunk, the gun is as small as you are: it looks the same in your hands and stays out of the floor.
	viewmodel_container.position *= _size()
	viewmodel_container.scale = Vector3.ONE * _size()
	camera.near = 0.08 * _size()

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
			# Carry the remainder of this frame through the midpoint.
			delta = -switch_timer
			switch_timer = SWITCH_RISE_TIME
	if switch_state == SwitchState.RAISING:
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
	aim_toggled = false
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
	# Emission stays on, so the shader a browser built at warm-up is the one used.
	for spec in [[rifle_barrel_heat_mat, rifle_heat, 2.6], [launcher_bore_heat_mat, launcher_heat, 2.9], [flak_bore_heat_mat, flak_heat, 3.0]]:
		if is_instance_valid(spec[0]):
			spec[0].emission = Color(0.022, 0.021, 0.02).lerp(ArenaBuilder.AMBER, spec[1])
			spec[0].emission_energy_multiplier = 1.0 + spec[1] * spec[2]

func _set_crouch(wanted: bool) -> void:
	if wanted == crouching:
		return
	# Stay down while something is overhead.
	if not wanted and player.test_move(player.global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)):
		return
	crouching = wanted
	var capsule: CapsuleShape3D = player_shape.shape
	capsule.height = (CROUCH_HEIGHT if crouching else STAND_HEIGHT) * _size()
	player_shape.position.y = capsule.height * 0.5

func _size() -> float:
	return Shrinking.SCALE if shrinking.is_small(mp.me()) else 1.0

# shrinking.gd: your own body gets small or comes back. Under a low ceiling you come back crouched.
func set_small(small: bool) -> void:
	if not is_instance_valid(player_shape):
		return
	var capsule: CapsuleShape3D = player_shape.shape
	if not small and not crouching and player.test_move(player.global_transform, Vector3.UP * (STAND_HEIGHT * (1.0 - Shrinking.SCALE))):
		crouching = true
	capsule.radius = 0.38 * (Shrinking.SCALE if small else 1.0)
	capsule.height = (CROUCH_HEIGHT if crouching else STAND_HEIGHT) * (Shrinking.SCALE if small else 1.0)
	player_shape.position.y = capsule.height * 0.5
	if small:
		_feedback("SHRUNK - DON'T GET STEPPED ON", 2.5, 3)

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
		for enemy in _foes():
			var to_enemy: Vector3 = enemy.global_position - player.global_position
			var flat := Vector3(to_enemy.x, 0, to_enemy.z)
			if flat.length() <= KICK_REACH and absf(to_enemy.y) < 1.6 and flat.normalized().dot(slide_direction) > 0.4:
				kick_landed = true
				if mp.bots.has(mp.id_of(enemy)):
					enemy.move_and_collide(slide_direction * 1.5)
					enemy.velocity.y = 6.0
				_trigger_hitmarker()
				_play_cue_3d("blast", enemy.global_position)
				_arena_notice("SLIDE KICK", 1.2, 2)
				_damage_enemy(enemy, KICK_DAMAGE, enemy.global_position, true)
				break
	if slide_time <= 0.0:
		_end_slide()

func _update_energy(delta: float, input_dir: Vector2) -> void:
	sprinting = Input.is_action_pressed("sprint") and input_dir.y < -0.1 and not aiming and not exhausted
	if boost_time > 0.0:
		energy = 100.0
		exhausted = false
		return
	if sprinting and not crouching:
		energy = maxf(0.0, energy - SPRINT_DRAIN * delta)
		energy_wait = 0.7
		if energy <= 0.0:
			# Run dry and you have to catch your breath.
			exhausted = true
			sprinting = false
		return
	energy_wait = maxf(0.0, energy_wait - delta)
	if energy_wait <= 0.0:
		var recovery: float = arena_info.wildlife.rescue.recovery(mp.me()) if mp.surviving() and arena_info.has("wildlife") else 1.0
		energy = minf(100.0, energy + ENERGY_REGEN * delta * recovery)
	if energy >= 30.0:
		exhausted = false

func _hold_to_fire() -> void:
	if riding.driver_controls():
		riding.fire_cannon(get_process_delta_time())
		return
	if selected_weapon == PORTAL_GUN or driving:
		return
	if switch_state != SwitchState.NONE or not Input.is_action_pressed("fire") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_fire_selected()

func _fire_selected() -> void:
	if laid_low():
		return
	if selected_weapon == PORTAL_GUN:
		_shoot_portal(0)
		return
	if selected_weapon == Energy.CANNON:
		return   # the beam runs on the trigger itself, in energy.gd
	if selected_weapon >= Extras.FIRST:
		extras.fire(selected_weapon)
		return
	[_fire, _fire_rocket, _fire_flak, _fire_sniper, arms.fire_pulse][selected_weapon].call()

func _fire_alt_selected() -> void:
	if laid_low():
		return
	if selected_weapon == PORTAL_GUN:
		_shoot_portal(1)
		return
	if selected_weapon == Energy.CANNON:
		arms.overload()
		return
	if selected_weapon >= Extras.FIRST:
		extras.alt_fire(selected_weapon)
		return
	match selected_weapon:
		0:
			_fire_rifle_alt()
		1:
			_fire_rocket_alt()
		2:
			_fire_flak_alt()
		4:
			pass  # charged discharge is released by _update_alt_fire
		_: # sniper: middle-click scope is its alternate identity; alt fire stays empty
			pass

# Held alternate fire: automatic alt modes repeat through their waits, semi-auto
# ones (rifle burst) start only on a fresh press, the laser charges while held.
func _update_alt_fire(delta: float) -> void:
	if rifle_burst_left > 0:
		rifle_burst_t -= delta
		if rifle_burst_t <= 0.0:
			rifle_burst_t = 0.07
			rifle_burst_left -= 1
			if selected_weapon == 0:
				_rifle_shot()
	var alt_now: bool = Input.is_action_pressed("alt_fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and switch_state == SwitchState.NONE and not driving and not riding.driver_controls()
	var just: bool = alt_now and not alt_held_prev
	alt_held_prev = alt_now
	if selected_weapon == 4 and owned[4]:
		if alt_now and laser_wait <= 0.0:
			laser_charge = minf(1.0, laser_charge + delta)
			_update_charge_orb()
		elif laser_charge > 0.0 and not alt_now:
			_laser_alt_release()
		return
	if laser_charge > 0.0:
		laser_charge = 0.0
		if is_instance_valid(charge_orb):
			charge_orb.visible = false
	if not alt_now or selected_weapon == PORTAL_GUN:
		return
	if selected_weapon == 0:
		if just:
			_fire_rifle_alt()
		return
	_fire_alt_selected()

func _fire_rifle_alt() -> void:
	if switch_state != SwitchState.NONE or fire_wait > 0.0 or rifle_burst_left > 0:
		return
	fire_wait = 0.55 * _fire_rate()
	_share_shot(Extras.ALT_REMOTE + 0)
	_rifle_shot()
	rifle_burst_left = 2
	rifle_burst_t = 0.07

func _update_charge_orb() -> void:
	if not is_instance_valid(charge_orb):
		charge_orb = _sprite_quad(self, "glow", Vector2.ONE * 0.5)
		charge_orb.name = "LaserChargeOrb"
	var eye := camera.global_transform
	charge_orb.global_position = eye.origin + eye.basis * Vector3(0.2 * (1.0 - aim_blend), -0.19, -0.75)
	charge_orb.scale = Vector3.ONE * (0.25 + laser_charge * 1.1)
	charge_orb.visible = true

func _laser_alt_release() -> void:
	var charge: float = laser_charge
	laser_charge = 0.0
	if is_instance_valid(charge_orb):
		charge_orb.visible = false
	if charge < 0.3 or switch_state != SwitchState.NONE or not owned[4]:
		return
	laser_wait = 0.9 * _fire_rate()
	_share_shot(Extras.ALT_REMOTE + 4)
	_play_cue("laser")
	_trigger_weapon_recoil(4)
	_spend(4, ceili(2.0 + 6.0 * charge))
	var from := camera.global_position
	var basis := camera.global_transform.basis
	var forward := -basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * LASER_RANGE * 1.35)
	query.exclude = own_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * LASER_RANGE * 1.35 if hit.is_empty() else hit.position
	var muzzle := from + basis * Vector3(0.2 * (1.0 - aim_blend), -0.19, -0.75)
	_spawn_tracer_beam(muzzle, end, false, Energy.AMBER)
	if not hit.is_empty():
		_spawn_impact_sparks(end, hit.get("normal", Vector3.UP), false)
		if sky_world and is_instance_valid(sky_world):
			sky_world.splash(end, 1.5)
		if _is_enemy(hit.collider):
			_damage_enemy(hit.collider, int(25.0 + 70.0 * charge), end, true)
			_trigger_hitmarker()
	_update_hud()

func _fire_flak_alt() -> void:
	if switch_state != SwitchState.NONE or flak_wait > 0.0 or not (owned[2] or warming):
		return
	flak_wait = 0.85 * _fire_rate()
	flak_heat = minf(1.0, flak_heat + 0.8)
	_play_cue("flak")
	_share_shot(Extras.ALT_REMOTE + 2)
	_trigger_weapon_recoil(2)
	_spend(2, 2)
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var pellet := flak_shards[flak_shard_cursor]
	flak_shard_cursor = (flak_shard_cursor + 1) % FLAK_POOL_SIZE
	for index in range(flak_pellets.size() - 1, -1, -1):
		if flak_pellets[index].node == pellet:
			flak_pellets.remove_at(index)
	pellet.global_position = origin + direction * 0.8
	pellet.scale = Vector3.ONE * 2.6
	pellet.look_at(origin + direction * 2.0, Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT)
	pellet.visible = true
	shot_art.blast(_viewmodel_muzzle(viewmodel_flak, 2), direction, true)
	flak_pellets.append({"node": pellet, "velocity": direction * 65.0, "life": 1.4, "bounces": 0, "origin": origin, "distance": 0.0, "burst": {"hitmarker": false}, "slug": true})
	_update_hud()

# Launcher alt: an airburst rocket; pressing alt again with one in flight detonates it.
func _fire_rocket_alt() -> void:
	for i in range(projectiles.size()):
		if projectiles[i].get("alt", false):
			var node: Node3D = projectiles[i].node
			if is_instance_valid(node):
				var at: Vector3 = node.global_position
				node.queue_free()
				projectiles.remove_at(i)
				_resolve_rocket_impact(at, {}, null, 6.0, 95)
			rocket_wait = maxf(rocket_wait, 0.35)
			_share_shot(Extras.ALT_REMOTE + 1)
			return
	_fire_rocket(true)

func _fire_rate() -> float:
	return 0.35 if mayhem_time > 0.0 else 1.0

func _stance_speed(input_dir: Vector2) -> float:
	if crouching:
		return CROUCH_SPEED
	if aiming:
		return AIM_SPEED
	if sprinting:
		return SPRINT_SPEED
	return MAX_SPEED

func _update_stance(delta: float) -> void:
	if laid_low(): return
	# Aim: the aim button (middle mouse by default) toggles; the sniper also aims
	# while its alternate-fire button (right mouse by default) is held.
	if portal_ready() or driving:
		aim_toggled = false
	aiming = game_state == "playing" and not driving and not portal_ready() and (aim_toggled or (selected_weapon == 3 and Input.is_action_pressed("alt_fire")))
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 7.0)
	var running := Vector2(player.velocity.x, player.velocity.z).length() > MAX_SPEED + 0.5
	var wide := HIP_FOV + (6.0 if running and player.is_on_floor() else 0.0)
	var zoom := SNIPER_FOV if selected_weapon == 3 and switch_state == SwitchState.NONE else AIM_FOV
	camera.fov = lerpf(camera.fov, lerpf(wide, zoom, aim_blend), minf(1.0, delta * 14.0))
	# In third person the camera is placed behind you each frame instead (below).
	if not (third_person and not riding.riding()):
		camera.position.y = move_toward(camera.position.y, (CROUCH_EYE if crouching else STAND_EYE) * _size(), delta * 4.5)

# The right stick turns the view like the mouse does. Radians a second at full tilt = sensitivity.
func _look_with_stick(delta: float) -> void:
	if game_state != "playing" or warming or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick == Vector2.ZERO:
		return
	var turn: float = settings.controller_sensitivity * delta * (camera.fov / HIP_FOV if aiming else 1.0)
	if not driving:
		player.rotate_y(-stick.x * turn)
	camera.rotate_x(-stick.y * turn)
	camera.rotation.x = clampf(camera.rotation.x, -1.56, 1.56)

func _physics_process(delta: float) -> void:
	# Counted here so the level's floors are solid before spots are chosen.
	if pickups_wait > 0:
		pickups_wait -= 1
		if pickups_wait == 0:
			_place_pickups()
	if game_state != "playing":
		return
	if arena_choice in [MapCatalog.Z_HOG, MapCatalog.METRO] and arena_info.has("county_bounds"):
		_county_rescue()
	shrinking.update(delta)
	burning.update(delta)
	if invasion.active:
		invasion.tick(delta)
		if laid_low():
			return   # out for the count: the view lies on the ground until the respawn
	if zombie.active and zombie.down:
		zombie.lie(delta)
		return
	# The hogs and the fallen skull live beside everything else in the arena.
	if hellhogs.active():
		hellhogs.tick(delta)
	skull.tick_claim(delta)
	if riding.physics(delta):
		return
	if console and console.physics(delta):
		return
	if driving and is_instance_valid(driving):
		_drive_vehicle(delta)
		return
	
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if sky_world and sky_world.depths.reverses(player.position):
		input_dir = -input_dir
	var direction := (player.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var grounded := player.is_on_floor()
	var open := 1 if arena_choice >= SKY else 0
	var gravity := arena_gravity * gravity_scale(player.global_position)
	# Sideways speed that appeared since last frame came from a pad, a shove or a current.
	if Vector2(player.velocity.x, player.velocity.z).length() > left_speed + 2.0:
		air_momentum = true
	var crouch_key := Input.is_action_pressed("crouch")
	slide_wait = maxf(0.0, slide_wait - delta)
	_update_energy(delta, input_dir)
	if crouch_key and not crouch_held and grounded and slide_wait <= 0.0 and not grapple_attached and not aiming 			and sprinting and (energy >= SLIDE_COST or boost_time > 0.0) 			and Vector2(player.velocity.x, player.velocity.z).length() >= MAX_SPEED - 0.5:
		_start_slide()
		if boost_time <= 0.0:
			energy = maxf(0.0, energy - SLIDE_COST)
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
		return
	if grounded:
		if air_time > 0.12:
			_touch_down(open, direction, wish_speed, crouch_key)
		air_time = 0.0
		air_momentum = false
		knot_used = null
	else:
		air_time += delta
	_update_hook_request()
	var hook_jump := grapple_attached and Input.is_action_just_pressed("jump")
	if hook_jump:
		_release_grapple(true)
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
	
	if grapple_attached and not Input.is_action_pressed("grapple"):
		_release_grapple(true)
	if grapple_attached:
		var toward_anchor := grapple_anchor - (player.global_position + Vector3.UP * 1.2)
		if toward_anchor.length() < HOOK_RELEASE_RADIUS:
			_release_grapple(true)
		else:
			# A pull, not a teleport: your own speed carries into the swing.
			player.velocity += toward_anchor.normalized() * GRAPPLE_PULL * delta + direction * 12.0 * delta
			player.velocity.y -= gravity * 0.15 * delta
			player.velocity = player.velocity.limit_length(GRAPPLE_TOP_SPEED)
	elif slide_time > 0.0:
		var glide := slide_direction * lerpf(MAX_SPEED, SLIDE_SPEED, clampf(slide_time / SLIDE_TIME, 0.0, 1.0))
		player.velocity.x = glide.x
		player.velocity.z = glide.z
		if not grounded:
			player.velocity.y -= gravity * delta
		air_momentum = true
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
			_grip(direction, STOP_FRICTION[open] * delta)
		else:
			var horizontal := Vector3(player.velocity.x, 0, player.velocity.z)
			horizontal = horizontal.move_toward(Vector3.ZERO, STOP_FRICTION[open] * delta)
			player.velocity.x = horizontal.x
			player.velocity.z = horizontal.z
	elif not grounded:
		if dodge_time_left <= 0.0:
			_air_control(open, direction, input_dir.length_squared() > 0.001, delta)
		player.velocity.y -= gravity * delta

	_update_glide(grounded, gravity, delta)

	if not grounded and not grapple_attached and input_dir.y < -0.1:
		_try_mantle()
		if mantle_time > 0.0:
			_update_mantle(delta)
			return

	if jump_buffer_left > 0.0 and not grapple_attached:
		if jumps_used == 0 and (grounded or coyote_left > 0.0):
			player.velocity.y = arena_jump * (1.35 if leap_time > 0.0 else 1.0)
			jumps_used = 1
			coyote_left = 0.0
			jump_buffer_left = 0.0
		elif not grounded and jumps_used == 1:
			player.velocity.y = arena_air_jump * (1.35 if leap_time > 0.0 else 1.0)
			jumps_used = 2
			jump_buffer_left = 0.0
			_spawn_double_jump_burst(player.global_position)
			_play_cue("double_jump")

	# Player Jump Pad detection
	if player_jump_cooldown <= 0.0 and not grapple_attached:
		for pad in jump_pads:
			var pad_pos: Vector3 = pad.pos
			var dist_h := Vector2(player.global_position.x - pad_pos.x, player.global_position.z - pad_pos.z).length()
			var reach: float = float(pad.get("radius", 2.0))
			if dist_h < reach and absf(player.global_position.y - pad_pos.y) < 1.4 and not (is_instance_valid(portals) and portals.covers(pad_pos, reach)):
				player.velocity.y = pad.get("impulse", 16.0)
				if pad.has("bounce"):
					player.velocity.y *= pad.bounce.call()
				air_momentum = true
				# A pad replaces the ground jump and restores the air jump.
				jumps_used = 1
				coyote_left = 0.0
				jump_buffer_left = 0.0
				# Aim the launch at the deck the pad names.
				if pad.has("target_deck"):
					var target: Vector3 = pad.target_deck
					var launch_dir := Vector2(target.x - pad_pos.x, target.z - pad_pos.z).normalized()
					player.velocity.x += launch_dir.x * 9.0
					player.velocity.z += launch_dir.y * 9.0
				elif arena_choice == BRIDGEWORKS:
					player.velocity.x += sign(-pad_pos.x) * 9.0
				elif arena_choice < SKY:
					player.velocity.z += sign(-pad_pos.z) * 9.0
				player_jump_cooldown = 0.4
				if not pad.has("bounce"):  # a trampoline makes its own noise
					_play_cue_3d("jump_pad", pad_pos)
				if not pad.get("quiet", false):
					_feedback("GRAVITY LIFT BOOST", 2.0, 2)
				break

	if sky_pad_side != 0.0:
		if player.global_position.y >= 8.0:
			player.velocity.x += sky_pad_side * 4.0
			sky_pad_side = 0.0
		elif player.velocity.y <= 0.0:
			sky_pad_side = 0.0
	portals.travel(delta, direction)
	player.move_and_slide()
	left_speed = Vector2(player.velocity.x, player.velocity.z).length()
	_check_teleports(delta)
	var hazard := Ut99Arena.hazard_at(arena_info, player.global_position)
	var toxic: bool = player.global_position.y < float(arena_info.get("toxic_y", -INF))
	if toxic or Lava.contains(arena_choice, player.global_position) or not hazard.is_empty():
		if toxic:
			if Time.get_ticks_msec() > toxic_until:
				_play_cue("overheat")     # the sizzle as you go in
			toxic_until = Time.get_ticks_msec() + 250
		lava_timer -= delta
		if lava_timer <= 0.0:
			_player_damage(TOXIC_DAMAGE if toxic else int(hazard.get("damage", Lava.DAMAGE)))
			lava_timer += TOXIC_TICK if toxic else Lava.TICK
			_play_cue_3d("impact", player.global_position)
			_feedback("TOXIC WATER — GET OUT" if toxic else "SLIME — GET OUT" if not hazard.is_empty() else "LAVA — GET OUT", 1.0, 2)
	else:
		lava_timer = Lava.FIRST_DELAY
	if player.global_position.y < void_y and arena_choice < SKY:
		_player_damage(100)
		if game_state != "playing":
			return


func _county_rescue() -> void:
	var p := player.global_position
	var bounds: Rect2 = arena_info.county_bounds
	if p.y > void_y and bounds.has_point(Vector2(p.x,p.z)): return
	if riding.riding(): riding.leave_now()
	var safe: Vector3 = arena_info.open_world_spawn
	var cost := INF
	var space := get_world_3d().direct_space_state
	for at: Vector3 in arena_info.nav_nodes.values():
		var dist := Vector2(at.x,at.z).distance_squared_to(Vector2(p.x,p.z))
		if dist >= cost or absf(at.y)>0.3: continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.1,at-Vector3.UP*0.5,1))
		if hit.is_empty() or absf(hit.position.y-at.y)>0.22: continue
		cost = dist
		safe = at + Vector3.UP*0.3
	_reset_movement()
	player.global_position = safe
	player.velocity = Vector3.ZERO
	_feedback("BACK ON SOLID GROUND",2.0,2)

# Map teleporters (Facing Worlds' three pads). Bots use the ramps beside them.
# ---------------------------------------------------------------- vehicles

func _toggle_vehicle() -> void:
	if driving:
		_exit_vehicle()
		return
	if arena_info.has("wildlife") and not riding.riding() and arena_info.wildlife.use_panel(player.position):
		return
	if not riding.riding() and arena_info.has("wrecks") and arena_info.wrecks.use(): return
	if riding.active():
		riding.use()
		return
	# The city's cars and trucks are still one player's: they are not simulated for a room.
	if mp.connected():
		_feedback("CITY CARS ARE SINGLE-PLAYER IN THIS BUILD", 2.0, 2)
		return
	if sky_world and sky_world.has_method("nearest_vehicle"):
		var found = sky_world.nearest_vehicle(player.global_position)
		if found:
			_enter_vehicle(found)

# F5: in a vehicle it is the same chase/first-person toggle as the vehicle camera key;
# on foot it pulls the camera back behind you and shows your own fighter.
func _toggle_third_person() -> void:
	if riding.riding():
		riding.toggle_camera()
		return
	if driving:
		return
	third_person = not third_person
	if third_person:
		_ensure_tp_body()
		_feedback("THIRD PERSON", 1.2, 2)
	else:
		camera.position = Vector3(0, CROUCH_EYE if crouching else STAND_EYE, 0)
		if is_instance_valid(viewmodel_container):
			viewmodel_container.visible = game_state == "playing"
		_feedback("FIRST PERSON", 1.2, 2)

func _ensure_tp_body() -> void:
	if is_instance_valid(tp_body):
		return
	tp_body = Node3D.new()
	tp_body.name = "ThirdPersonSelf"
	add_child(tp_body)
	var figure := Node3D.new()
	tp_body.add_child(figure)
	tp_parts = Fighter.build(figure, settings.match_look(), mp.material(mp.color_of(mp.me()), Fighter.emission_of(settings.match_look())), settings.adult_detail)

func _third_person_frame(delta: float) -> void:
	var shown: bool = third_person and not riding.riding() and not driving and not laid_low()
	if is_instance_valid(tp_body):
		tp_body.visible = shown and game_state == "playing"
	if not shown or game_state != "playing":
		return
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = false
	if is_instance_valid(tp_body):
		tp_body.global_transform = player.global_transform
		Fighter.animate(tp_parts, tp_walk, player.velocity, delta)
		Guns.hold(tp_parts.get("gun"), selected_weapon)
	tp_body.scale = Vector3.ONE * _size()
	var pivot := Vector3(0, STAND_EYE, 0)
	var wanted: Vector3 = pivot + Basis(Vector3.RIGHT, camera.rotation.x) * Vector3(0, 0.55, TP_DISTANCE)
	# Keep the camera out of walls: pull it in along the line from your head.
	var from: Vector3 = player.to_global(pivot)
	var to: Vector3 = player.to_global(wanted)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = own_rids()
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		wanted = pivot + (wanted - pivot) * maxf(0.18, from.distance_to(hit.position) / maxf(from.distance_to(to), 0.001) - 0.06)
	camera.position = camera.position.lerp(wanted, minf(1.0, delta * 16.0)) if camera.position.distance_to(wanted) < 4.0 else wanted

# What your own shots and rays pass through: you, and the vehicle you sit in.
func own_rids() -> Array:
	var list := [player.get_rid()]
	if riding and riding.riding():
		list.append(riding.ride.get_rid())
	return list

func map_has_vehicles(index: int) -> bool:
	return MapCatalog.has_vehicles(index)

func _reset_vehicles() -> void:
	if arena_info.has("district"): arena_info.district.begin()
	if arena_info.has("traffic"): arena_info.traffic.reset()
	if arena_info.has("wrecks"): arena_info.wrecks.reset()
	riding.reset()
	if is_instance_valid(destruction): destruction.restore()
	if arena_info.has("wildlife"): arena_info.wildlife.reset()

func _leave_vehicle_now() -> void:
	riding.leave_now()

# mp.gd: a newcomer needs the seating and the vehicles' health.
func share_vehicles(to: int) -> void:
	riding.share(to)
	if is_instance_valid(destruction): destruction.share(to)

func host_changed() -> void:
	riding.host_changed()
	# A host leaving mid-invasion hands the swarm over: the aliens lived only on the old
	# host's machine, so the new one restarts the wave it was on, and the fight continues.
	if invasion and invasion.active and mp.authority() and mp.connected():
		invasion.host_migration()

func _enter_vehicle(car) -> void:
	_release_grapple()
	_reset_movement()
	jump_buffer_left = 0.0
	_cancel_weapon_actions()
	camera.position = Vector3(0, STAND_EYE, 0)
	driving = car
	car.set_driver(true)
	# The body steps out of the world while it drives: no collision, no gravity, no hits.
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector3.ZERO
	player.global_position = car.chase()
	player.rotation.y = car.rotation.y
	camera.rotation.x = -0.18
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = false

# Map changes and respawns must detach even if there's nowhere safe to stand.
func _leave_city_vehicle() -> void:
	if driving == null:
		return
	if is_instance_valid(driving):
		driving.set_driver(false)
	driving = null
	player.collision_layer = 1
	player.collision_mask = 1

func _exit_vehicle() -> void:
	var car = driving
	if is_instance_valid(car):
		if absf(car.speed()) > CITY_EXIT_SPEED:
			_feedback("SLOW DOWN TO GET OUT", 1.2, 2)
			return
		var spot: Vector3 = car.safe_exit()
		if spot == Vector3.INF:
			_feedback("NO ROOM TO GET OUT HERE", 1.2, 2)
			return
		player.global_position = spot - Vector3(0, 1.3, 0)
	_leave_city_vehicle()
	player.velocity = Vector3.ZERO
	camera.rotation.x = 0.0
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = true
	_feedback("ON FOOT", 1.2, 1)

func _drive_vehicle(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	driving.drive(delta, input)
	player.global_position = driving.chase()
	player.velocity = Vector3.ZERO
	player.rotation.y = lerp_angle(player.rotation.y, driving.rotation.y, minf(1.0, delta * 8.0))

func _check_teleports(delta: float) -> void:
	teleport_cooldown = maxf(0.0, teleport_cooldown - delta)
	if teleport_cooldown > 0.0 or teleports.is_empty():
		return
	for pad in teleports:
		var at: Vector3 = pad.pos
		if player.global_position.distance_to(at + Vector3.UP * 1.0) < float(pad.get("radius", 1.7)):
			player.global_position = pad.target + Vector3.UP * 0.2
			player.velocity = Vector3.ZERO
			teleport_cooldown = 0.7
			_play_cue("portal_through")
			return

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
	var query := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF & ~(1 << 11))  # not civilians
	query.exclude = mp.bodies().map(func(body): return body.get_rid())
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

func _update_hook_request() -> void:
	hook_ready = false
	if grapple_attached or grapple_cooldown_left > 0.0:
		# Only a fresh press during the last part of recovery may carry over.
		# Holding the original shot never repeats it after an automatic release.
		grapple_requested = grapple_requested and not grapple_attached and grapple_unlocked \
			and grapple_cooldown_left <= HOOK_BUFFER and Input.is_action_pressed("grapple")
		return
	if grapple_requested:
		grapple_requested = false
		if Input.is_action_pressed("grapple"):
			_toggle_grapple()
	elif grapple_unlocked and not scoped and not race.active:
		hook_ready = _hook_target().has("position")

func _hook_target() -> Dictionary:
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_transform.basis.z * GRAPPLE_RANGE)
	query.exclude = own_rids()
	query.collision_mask = 1 | ArenaBuilder.GRAPPLE_LAYER
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not (hit.collider is StaticBody3D) or hit.collider.has_meta("slick"):
		return {}
	# Inside this radius the pull would immediately let go and grant a free boost.
	if hit.position.distance_to(player.global_position + Vector3.UP * 1.2) < HOOK_RELEASE_RADIUS:
		return {"blocked": "TOO CLOSE"}
	if hit.collider.has_meta("knot") and knot_used != null and knot_used != hit.collider:
		return {"blocked": "LAND FIRST"}
	return hit

func _hook_missed(message: String) -> void:
	hook_recovery = HOOK_MISS
	grapple_cooldown_left = hook_recovery
	_feedback(message, 0.8, 2)

func _toggle_grapple() -> void:
	if grapple_attached or grapple_cooldown_left > 0.0:
		return
	hook_ready = false
	if not grapple_unlocked:
		_hook_missed("NO GRAPPLING HOOK YET" if arena_choice == JOURNEY else "GRAPPLE OFF FOR THIS MATCH")
		return
	_play_cue("grapple_fire")
	var hit := _hook_target()
	if not hit.has("position"):
		_hook_missed(hit.get("blocked", "NOTHING TO HOOK"))
		return
	# One knot per landing, or they could be swung from one to the next past the whole climb.
	if hit.collider.has_meta("knot"):
		knot_used = hit.collider
	grapple_anchor = hit.position
	grapple_attached = true
	dodge_time_left = 0.0
	gliding = false
	mantle_time = 0.0
	_create_grapple_line()
	_play_cue("grapple_attach")

# Bots and the player share one cable mesh. Only the transform changes in flight.
func make_grapple_line(label: String) -> Node3D:
	if not cable_mesh:
		cable_mesh = CylinderMesh.new()
		cable_mesh.top_radius = 0.018
		cable_mesh.bottom_radius = 0.018
		cable_mesh.height = 1.0
		cable_mesh.radial_segments = 10
		cable_mesh.rings = 0
		var material := ShaderMaterial.new()
		material.shader = preload("res://grapple.gdshader")
		cable_mesh.material = material
	var line := Node3D.new()
	line.name = label
	add_child(line)
	var cable := MeshInstance3D.new()
	cable.mesh = cable_mesh
	cable.rotation.x = -PI * 0.5
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.add_child(cable)
	return line

func _create_grapple_line() -> void:
	grapple_line = make_grapple_line("GrappleLine")
	var head := _sprite_quad(grapple_line, "hook", Vector2.ONE * 0.5, false)
	head.name = "HookHead"
	head.top_level = true
	head.global_position = grapple_anchor
	_update_grapple_line()

func _update_grapple_line() -> void:
	if not is_instance_valid(grapple_line):
		return
	var start := player.to_global(Vector3(0.32, 1.28, -0.3) * _size()) if third_person else _get_rifle_muzzle_pos()
	stretch_grapple_line(grapple_line, start, grapple_anchor)

func stretch_grapple_line(line: Node3D, start: Vector3, anchor: Vector3) -> void:
	var distance := start.distance_to(anchor)
	line.visible = distance > 0.01
	if not line.visible:
		return
	var dir := (anchor - start) / distance
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up).scaled_local(Vector3(1, 1, distance))
	line.global_transform = Transform3D(basis, (start + anchor) * 0.5)

func _release_grapple(boost: bool = false) -> void:
	if not grapple_attached:
		return
	grapple_attached = false
	air_momentum = true
	hook_recovery = HOOK_RECOVERY
	grapple_cooldown_left = hook_recovery
	if boost and not player.is_on_floor():
		player.velocity.y += 4.0
	# Letting go leaves you a double jump and a glide.
	jumps_used = 1
	coyote_left = 0.0
	if is_instance_valid(grapple_line):
		grapple_line.queue_free()
	grapple_line = null
	_play_cue("grapple_release")

# Count a held second jump on the way up. Only descent spends the glide budget.
func _update_glide(grounded: bool, gravity: float, delta: float) -> void:
	if grounded or grapple_attached:
		glide_used = 0.0
	var budget := float(arena_info.get("glide_seconds", INF))
	if grounded or grapple_attached or jumps_used != 2 or glide_used >= budget or not Input.is_action_pressed("jump"):
		glide_hold_time = 0.0
		gliding = false
		return
	glide_hold_time += delta
	gliding = player.velocity.y < 0.0 and glide_hold_time >= GLIDE_HOLD_TIME
	if gliding:
		var step := minf(delta, budget - glide_used)
		glide_used += step
		var fall := float(arena_info.get("glide_fall", 3.5))
		if player.velocity.y < -fall:
			player.velocity.y = move_toward(player.velocity.y, -fall, maxf(18.0, gravity * 1.6) * step)

func _reset_movement() -> void:
	glide_used = 0.0
	vm_drift = Vector2.ZERO
	vm_landing = 0.0
	sky_pad_side = 0.0
	air_momentum = false
	air_time = 0.0
	left_speed = 0.0
	knot_used = null
	if is_instance_valid(grapple_line):
		grapple_line.queue_free()
	grapple_line = null
	grapple_attached = false
	grapple_requested = false
	hook_ready = false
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

# A level may thin or thicken gravity by place: arena_info.gravity_at is a Callable
# taking a position and returning a multiplier.
func gravity_scale(at: Vector3) -> float:
	var rule = arena_info.get("gravity_at")
	return float(rule.call(at)) if rule is Callable and rule.is_valid() else 1.0

# Takes away speed that is not going the way you are pushing.
func _grip(direction: Vector3, amount: float) -> void:
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	var forward := direction * flat.dot(direction)
	var drift := (flat - forward).move_toward(Vector3.ZERO, amount)
	player.velocity.x = forward.x + drift.x
	player.velocity.z = forward.z + drift.z

func _air_control(open: int, direction: Vector3, pushing: bool, delta: float) -> void:
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	if pushing:
		if flat.dot(direction) < 0.0:
			# Fighting your own speed: brake hard, and it is yours again.
			air_momentum = false
			var against: float = minf(-flat.dot(direction), AIR_BRAKE[open] * delta)
			player.velocity.x += direction.x * against
			player.velocity.z += direction.z * against
		_grip(direction, AIR_GRIP[open] * delta)
		_accelerate_player(direction, MAX_SPEED, AIR_STEER[open] * delta)
	elif not air_momentum and flat.length() <= SPRINT_SPEED + 0.5:
		flat = flat.move_toward(Vector3.ZERO, AIR_DRAG[open] * delta)
		player.velocity.x = flat.x
		player.velocity.z = flat.z

# Most leftover speed goes into your knees, unless you meant to slide or hop on.
func _touch_down(open: int, direction: Vector3, wish_speed: float, crouch_key: bool) -> void:
	vm_landing = 0.05 * smoothstep(0.12, 1.0, air_time)
	if crouch_key or slide_time > 0.0 or jump_buffer_left > 0.0 or Input.is_action_just_pressed("jump") or dodge_time_left > 0.0:
		return
	var flat := Vector3(player.velocity.x, 0, player.velocity.z)
	if direction.length_squared() > 0.001:
		flat = direction * clampf(flat.dot(direction), 0.0, wish_speed if open == 1 else maxf(wish_speed, flat.length() * 0.8))
	else:
		flat = (flat * LAND_KEEP[open]).limit_length(LAND_COAST[open])
	player.velocity.x = flat.x
	player.velocity.z = flat.z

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

func _handle_dev_secret_input(event: InputEvent) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	if game_state != "playing" or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		dev_code_buffer = ""
		dev_code_time_left = 0.0
		return false

	var key_event := event as InputEventKey
	var typed := String.chr(key_event.unicode) if key_event.unicode > 0 else ""
	if dev_code_buffer.is_empty():
		if typed != "#":
			return false
		dev_code_buffer = "#"
		dev_code_time_left = 3.0
		get_viewport().set_input_as_handled()
		return true

	if key_event.keycode == KEY_BACKSPACE:
		dev_code_buffer = dev_code_buffer.left(maxi(0, dev_code_buffer.length() - 1))
		dev_code_time_left = 3.0 if not dev_code_buffer.is_empty() else 0.0
		get_viewport().set_input_as_handled()
		return true

	if typed.is_empty():
		return false
	var candidate := dev_code_buffer + typed
	if DEV_SECRET_CODE.begins_with(candidate):
		dev_code_buffer = candidate
		dev_code_time_left = 3.0
		if dev_code_buffer == DEV_SECRET_CODE:
			dev_code_buffer = ""
			dev_code_time_left = 0.0
			_grant_dev_loadout()
		get_viewport().set_input_as_handled()
		return true

	dev_code_buffer = "#" if typed == "#" else ""
	dev_code_time_left = 3.0 if not dev_code_buffer.is_empty() else 0.0
	get_viewport().set_input_as_handled()
	return true

func _grant_dev_loadout() -> void:
	for i in WEAPON_NAMES.size():
		owned[i] = true
		ammo[i] = -1
	has_portal = true
	_update_hud()
	_feedback("DEV LOADOUT: ALL WEAPONS", 2.5, 2)

func _unhandled_input(event: InputEvent) -> void:
	if game_state == "playing" and not warming and event.is_action_pressed("retro_cycle", false):
		get_viewport().set_input_as_handled()
		set_retro_profile((settings.retro_preset + 1) % Retro.PRESETS.size())
		settings.save_retro()
		_feedback("GRAPHICS   /   " + Retro.PRESETS[settings.retro_preset].to_upper(), 1.6, 2)
		return
	if _handle_dev_secret_input(event):
		return
	if game_state == "playing" and not laid_low() and not event.is_echo():
		if zombie.active and zombie.chart and zombie.chart._press(event):
			return
		if invasion.active and is_instance_valid(invasion.chart) and invasion.chart._press(event):
			return
		if event.is_action_pressed("use"):
			_toggle_vehicle()
			return
		if event.is_action_pressed("seat"):
			riding.change_seat()
			return
		if event.is_action_pressed("camera"):
			riding.toggle_camera()
			return
		if event.is_action_pressed("third_person"):
			_toggle_third_person()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if game_state == "playing":
			game_state = "paused"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_show_overlay("PAUSED", "")
		elif game_state == "paused":
			game_state = "playing"
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			screen.visible = false
			if is_instance_valid(viewmodel_container):
				viewmodel_container.visible = true
	
	if game_state == "playing" and not laid_low() and not event.is_echo() and not driving and not riding.driver_controls():
		var held: int = target_weapon if switch_state != SwitchState.NONE else selected_weapon
		var number := -1
		# Fifteen guns have a key of their own; the rest are reached with next and last weapon.
		for i in WEAPON_NAMES.size():
			# Only guns with a key bound have a weapon_N action (the newest guns are wheel-only).
			var action := "weapon_%d" % (i + 1)
			if InputMap.has_action(action) and event.is_action_pressed(action):
				number = i
		if event.is_action_pressed("weapon_prev"):
			_cycle_weapon(held, -1)
		elif event.is_action_pressed("weapon_next"):
			_cycle_weapon(held, 1)
		elif number >= 0:
			if owned[number]:
				_request_weapon_switch(number)
		elif event.is_action_pressed("alt_fire") and portal_ready():
			_shoot_portal(1)
		elif event.is_action_pressed("fire") and portal_ready():
			_shoot_portal(0)
		elif event.is_action_pressed("aim") and not portal_ready():
			aim_toggled = not aim_toggled
		elif event.is_action_pressed("fire") and switch_state == SwitchState.NONE:
			_fire_selected()
		elif event.is_action_pressed("grapple") and not riding.riding():
			grapple_requested = true
		elif event.is_action_pressed("move_left"):
			_dodge_tap(KEY_A)
		elif event.is_action_pressed("move_right"):
			_dodge_tap(KEY_D)
		elif mp.surviving() and event.is_action_pressed("camp"):
			arena_info.wildlife.rescue.request("camp")
		elif mp.surviving() and event.is_action_pressed("eat"):
			arena_info.wildlife.rescue.request("eat")
		elif mp.surviving() and event.is_action_pressed("drink"):
			arena_info.wildlife.rescue.request("drink")
		elif event.is_action_pressed("next_wave") and (zombie.active or invasion.active):
			if invasion.active:
				invasion.hurry()
			else:
				zombie.hurry()
		elif event.is_action_pressed("flashlight"):
			if mp.surviving(): arena_info.wildlife.rescue.request("flashlight")
			else: flashlight.visible = not flashlight.visible
			_play_cue("switch")

	if event is InputEventKey and event.pressed and not event.echo and game_state == "playing":
		# + holds the scoreboard (hud.gd), so - alone steps round the HUD's levels of detail.
		if event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
			hud_detail_level = hud_detail_level % 3 + 1
			_update_hud()

	if event is InputEventMouseMotion and game_state == "playing" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn := mouse_sensitivity * (camera.fov / HIP_FOV if aiming else 1.0)
		if not driving:
			player.rotate_y(-event.relative.x * turn)
		camera.rotate_x(-event.relative.y * turn)
		camera.rotation.x = clampf(camera.rotation.x, -1.56, 1.56)
		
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
	environment.adjustment_brightness = 1.04
	environment.adjustment_saturation = 0.55
	
	world_environment.environment = environment
	add_child(world_environment)

	arena_key_light = DirectionalLight3D.new()
	arena_key_light.rotation_degrees = Vector3(-50, -35, 0)
	arena_key_light.light_energy = 1.5
	arena_key_light.shadow_enabled = true
	arena_key_light.shadow_bias = 0.022
	arena_key_light.shadow_normal_bias = 0.72
	arena_key_light.shadow_blur = 1.0
	arena_key_light.directional_shadow_max_distance = 150.0
	arena_key_light.light_cull_mask = 0xFFFFF & ~(1 << 18)   # arena_site.gd UNDERGROUND
	add_child(arena_key_light)
	_apply_arena_grade(arena_choice)

func _apply_arena_grade(choice: int) -> void:
	var environment := world_environment.environment
	# The map's own grade. Empty means "use the house defaults", which is what the older arenas
	# do; a map that wants its air back fills the `*_wash` keys below.
	var grade := {}
	if choice < SKY:
		arena_sky_material.panorama = TextureFactory.sky(choice)
	environment.glow_hdr_threshold = 1.1
	if choice == BRIDGEWORKS:
		# Cool skylight separates the steel in shadow from the warm work lamps.
		grade = {"identity": 0.9, "ambient_mul": 0.86, "key_mul": 0.78}
		arena_sky_material.energy_multiplier = 1.0
		environment.ambient_light_color = Color(0.49, 0.62, 0.79)
		environment.fog_light_color = Color(0.144, 0.138, 0.129)
		environment.fog_density = 0.006
		environment.ambient_light_energy = 1.2
		environment.tonemap_exposure = 1.15
		environment.glow_intensity = 0.50
		arena_key_light.rotation_degrees = Vector3(-50, -35, 0)
		arena_key_light.light_energy = 1.7
		arena_key_light.light_color = Color(1.0, 0.8, 0.62)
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
	elif choice >= HELIX and choice < SKY:
		var large = _large_script(choice)
		grade = Ut99Arena.grade() if choice == DECK16 else (PsychosisBasin.grade() if choice == BASIN else ExtraLevels.grade(choice))
		if MapCatalog.VAULT.has(choice):
			grade = Vault.grade(choice)
			if grade.has("horizon"):
				arena_sky_material.panorama = Vault.panorama(grade)
		if large and large.has_method("grade"):
			grade = large.grade()
		if large and large.has_method("sky"):
			arena_sky_material.panorama = large.sky()
		arena_sky_material.energy_multiplier = grade.get("sky_energy", 0.7)
		environment.ambient_light_color = grade.get("ambient", Color(0.424, 0.408, 0.379))
		environment.fog_light_color = grade.get("fog", Color(0.037, 0.036, 0.033))
		environment.fog_density = grade.get("fog_density", 0.004)
		environment.ambient_light_energy = 1.15
		environment.tonemap_exposure = grade.get("exposure", 1.2)
		environment.glow_intensity = grade.get("glow", 0.48)
		arena_key_light.rotation_degrees = grade.get("light_rotation", Vector3(-52, -28, 0))
		arena_key_light.light_energy = grade.get("light_energy", 1.2)
		arena_key_light.light_color = grade.get("light_a", Color(0.8, 0.8, 0.8))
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
	var indoors := choice == HELIX
	environment.ambient_light_energy *= 1.0 if indoors else 1.3
	environment.tonemap_exposure *= 1.15 if indoors else 0.95
	environment.glow_intensity *= 0.5
	environment.glow_hdr_threshold = 1.25
	arena_key_light.light_energy *= 1.1 if indoors else 0.78
	arena_sky_material.energy_multiplier *= grade.get("sky_mul", 0.5)
	environment.ambient_light_energy *= grade.get("ambient_mul", 0.66)
	environment.tonemap_exposure *= grade.get("exposure_mul", 0.86)
	arena_key_light.light_energy *= grade.get("key_mul", 0.7)
	environment.fog_light_color = environment.fog_light_color.darkened(grade.get("fog_dark", 0.3))
	if indoors:
		# Deadhall and the station are mostly indoors and was the hardest to see in.
		environment.ambient_light_color = environment.ambient_light_color.lightened(0.25)
	# Coloured lamps and haze are what made everything read as one colour. A map that has earned
	# its own palette asks for less of this wash through `identity` in grade(); the older arenas
	# keep the full amount and look exactly as they did.
	var identity: float = clampf(grade.get("identity", 0.0), 0.0, 1.0)
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color(0.47, 0.49, 0.48), 0.85 * (1.0 - identity))
	arena_key_light.light_color = arena_key_light.light_color.lerp(Color(0.84, 0.85, 0.83), 0.8 * (1.0 - identity))
	var haze := environment.fog_light_color.get_luminance()
	environment.fog_light_color = environment.fog_light_color.lerp(Color(haze, haze, haze * 0.95), 0.8 * (1.0 - identity * 0.7))
	# The sky worlds have their own air, and this puts the arenas' sky back after them.
	SkyAir.apply(self, choice)
	if choice == BRIDGEWORKS:
		environment.adjustment_saturation = 0.94
	if MapCatalog.VAULT.has(choice) or choice == MapCatalog.JURASSIC:
		environment.adjustment_saturation = 1.06
		environment.ambient_light_sky_contribution = 0.18

func _setup_audio() -> void:
	settings.apply_audio()
	for i in range(16):
		var player_audio := AudioStreamPlayer.new()
		player_audio.bus = "SFX"
		add_child(player_audio)
		audio_players.append(player_audio)
	glide_audio = AudioStreamPlayer.new()
	glide_audio.bus = "SFX"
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
		spatial_audio.bus = "SFX"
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
		"rifle": gain = 0.62
		"gore": freq = 120.0; duration = 0.13; grit = 0.8; drop = 400.0; gain = 0.5
		"rocket": freq = 85.0; duration = 0.48; grit = 0.48; drop = 80.0; gain = 0.62
		"sniper": freq = 150.0; duration = 0.75; grit = 0.5; drop = 150.0; gain = 0.80
		"laser": freq = 440.0; duration = 0.2; grit = 0.2; drop = -200.0; gain = 0.30
		"pulse": freq = 760.0; duration = 0.11; grit = 0.12; drop = 3600.0; gain = 0.36
		"beam": freq = 210.0; duration = 0.14; grit = 0.6; drop = -100.0; gain = 0.3
		"overload": freq = 120.0; duration = 0.55; grit = 0.35; drop = -700.0; gain = 0.6
		"overheat": freq = 620.0; duration = 0.5; grit = 0.85; drop = 700.0; gain = 0.4
		"shrink": freq = 1300.0; duration = 0.42; grit = 0.08; drop = 2600.0; gain = 0.5
		"ignite": freq = 160.0; duration = 0.5; grit = 0.95; drop = -240.0; gain = 0.45
		"squash": freq = 95.0; duration = 0.3; grit = 0.85; drop = 190.0; gain = 0.85
		"sniper_bolt": freq = 900.0; duration = 0.09; grit = 0.7; drop = 2500.0; gain = 0.30
		"flak": freq = 65.0; duration = 0.52; grit = 0.55; drop = 60.0; gain = 0.70
		"pellet_bounce": freq = 1550.0; duration = 0.09; grit = 0.48; drop = 900.0; gain = 0.25
		"impact": freq = 230.0; duration = 0.17; grit = 0.58; drop = 150.0; gain = 0.40
		"blast": freq = 78.0; duration = 0.55; grit = 0.62; drop = 55.0; gain = 0.70
		"damage": freq = 190.0; duration = 0.26; grit = 0.35; drop = 100.0; gain = 0.52
		"pickup": freq = 780.0; duration = 0.22; gain = 0.38
		"growl": freq = 58.0; duration = 0.7; grit = 0.45; drop = 22.0; gain = 0.75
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
		"portal_fire": freq = 520.0; duration = 0.18; grit = 0.15; drop = -1400.0; gain = 0.42
		"portal_open": freq = 240.0; duration = 0.45; grit = 0.20; drop = -600.0; gain = 0.45
		"portal_through": freq = 700.0; duration = 0.40; grit = 0.35; drop = 1300.0; gain = 0.50
		"boing1": freq = 130.0; duration = 0.34; drop = -520.0; gain = 0.60
		"boing2": freq = 165.0; duration = 0.34; drop = -650.0; gain = 0.60
		"boing3": freq = 210.0; duration = 0.36; drop = -800.0; gain = 0.60
		"trap_warn": freq = 780.0; duration = 0.22; grit = 0.10; drop = 900.0; gain = 0.55
		"portal_fail": freq = 140.0; duration = 0.14; grit = 0.45; drop = 200.0; gain = 0.35
		# The announcer's horn, under the voice clips when they exist.
		"announce": freq = 260.0; duration = 0.42; grit = 0.1; drop = -60.0; gain = 0.55
		"announce_big": freq = 175.0; duration = 0.7; grit = 0.15; drop = -40.0; gain = 0.7
		"skull_take": freq = 130.0; duration = 0.5; grit = 0.4; drop = 90.0; gain = 0.7
		"skull_drop": freq = 210.0; duration = 0.3; grit = 0.5; drop = 260.0; gain = 0.6
	return {"freq": freq, "duration": duration, "grit": grit, "drop": drop, "gain": gain}

var cue_sounds: Dictionary = {}

# Each sound is synthesised once; doing it on every shot cost frames.
func _cue_sound(kind: String) -> AudioStreamWAV:
	if not cue_sounds.has(kind):
		var params := _cue_params(kind)
		cue_sounds[kind] = _rifle_sound() if kind == "rifle" else _tone_sound(float(params.freq), float(params.duration), float(params.grit), float(params.drop))
	return cue_sounds[kind]

# The first gun is heard more than anything else: a hard crack, a low thump and a short tail.
func _rifle_sound() -> AudioStreamWAV:
	const RATE := 22050
	var count := int(RATE * 0.24)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var tail := 0.0
	for i in count:
		var t := float(i) / RATE
		phase += TAU * (55.0 + 150.0 * exp(-t * 38.0)) / RATE
		var noise := randf_range(-1.0, 1.0)
		tail = lerpf(tail, noise, 0.18)
		var sample := noise * exp(-t * 90.0) * 0.9 + sin(phase) * exp(-t * 20.0) * 1.1 + tail * exp(-t * 17.0) * 0.8 + sin(TAU * (900.0 * t + 420.0 * (1.0 - exp(-t * 30.0)) / 30.0)) * exp(-t * 34.0) * 0.55
		# Driven into a soft limit, which is what makes it punch.
		data.encode_s16(i * 2, int(tanh(sample * 1.8) * 22000.0 * minf(1.0, (0.24 - t) * 25.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

# Effect pictures and sounds take long enough to make that doing it mid-fight freezes the game.
func _prepare_effects() -> void:
	for kind in ["hook","scorch","hole","fireball","cyan_flash","smoke","amber_flash","drum","shard","spark","glow"]:
		TextureFactory.sprite(kind)
	for kind in ["laser","sniper","sniper_bolt","rifle","rocket","flak","pellet_bounce","impact","blast","damage","pickup","elimination","victory","defeat","jump_pad","double_jump","dodge","grapple_fire","grapple_attach","grapple_release","glide","mantle","switch","bot_plasma","hitmarker","shield","portal_fire","portal_open","portal_through","portal_fail","boing1","boing2","boing3","trap_warn","growl","gore","announce","announce_big","skull_take","skull_drop","pulse","beam","overload","overheat","shrink","squash","ignite"]:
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
	p.pitch_scale = randf_range(0.93, 1.07) if kind == "rifle" else 1.0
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

# The open worlds say nothing: sound and the world itself carry it.
func _arena_notice(message: String, duration: float, tier: int) -> void:
	if arena_choice < SKY:
		_feedback(message, duration, tier)

func _narrate(_message: String, _duration: float = 0.0, _tier: int = 0) -> void:
	pass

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
	if is_instance_valid(hud_ui) and hud_ui.confirm_hit():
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
	var query := PhysicsRayQueryParameters3D.create(start, finish, 0xFFFFFFFF & ~(1 << 11))
	query.exclude = mp.bodies().map(func(body): return body.get_rid())
	query.exclude = query.exclude + [target_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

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
	mark.global_position = hit.position + normal * 0.03
	# Thin decal: hide it past the distance where the depth buffer can still resolve it.
	mark.visibility_range_end = 120.0
	mark.look_at(mark.global_position + normal, Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
	impact_marks.append(mark)
	if impact_marks.size() > 40:
		var oldest = impact_marks.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var tween := create_tween().bind_node(mark)
	tween.tween_interval(5.5)
	tween.tween_property(mark.material_override, "albedo_color:a", 0.0, 1.5)
	tween.tween_callback(mark.queue_free)

func _impact_effect(pos: Vector3, rocket: bool, impact_normal: Vector3 = Vector3.UP, mine: bool = true) -> void:
	# Someone else's blast hurts creatures on their machine, not again on yours.
	if mine and sky_world and is_instance_valid(sky_world):
		sky_world.splash(pos, 5.0 if rocket else 1.0)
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

	var core := _sprite_quad(effect, "amber_flash", Vector2.ONE * (2.2 if rocket else 0.8))
	create_tween().bind_node(core).tween_property(core.material_override, "albedo_color:a", 0.0, 0.1)
	if not rocket:
		var puff := _sprite_quad(effect, "smoke", Vector2.ONE * 0.55, false)
		puff.position = impact_normal * 0.2
		create_tween().bind_node(puff).tween_property(puff.material_override, "albedo_color:a", 0.0, 0.22)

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
	# Chips of whatever was hit, slower and heavier than the sparks.
	_spawn_chips(pos + align_normal * 0.05, align_normal, 8 if not rocket else 22, 0.07 if not rocket else 0.14, 4.0 if not rocket else 9.0)

func _spawn_chips(pos: Vector3, normal: Vector3, amount: int, size: float, speed: float) -> void:
	var chips := CPUParticles3D.new()
	chips.position = pos
	chips.one_shot = true
	chips.explosiveness = 0.97
	chips.amount = amount
	chips.lifetime = 0.7
	chips.direction = normal
	chips.spread = 65.0
	chips.initial_velocity_min = speed * 0.4
	chips.initial_velocity_max = speed
	chips.gravity = Vector3(0, -17.0, 0)
	chips.angle_max = 360.0
	chips.scale_amount_min = 0.4
	chips.scale_amount_max = 1.4
	var chunk := BoxMesh.new()
	chunk.size = Vector3(size, size * 0.6, size * 1.3)
	chips.mesh = chunk
	chips.material_override = ArenaBuilder.dress_material("metal")
	add_child(chips)
	get_tree().create_timer(chips.lifetime + 0.15).timeout.connect(chips.queue_free)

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

	_spawn_chips(pos + Vector3.UP * 0.9, Vector3.UP, 26, 0.18, 9.0)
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
	for i in 4:
		var smoke := _sprite_quad(self, "smoke", Vector2.ONE * 1.5, false)
		smoke.global_position = pos + Vector3(randf_range(-0.6, 0.6), randf_range(0.4, 1.4), randf_range(-0.6, 0.6))
		var rise := create_tween().bind_node(smoke).set_parallel(true)
		rise.tween_property(smoke, "position:y", smoke.position.y + 1.6, 0.9)
		rise.tween_property(smoke, "scale", Vector3.ONE * 1.7, 0.9)
		rise.tween_property(smoke.material_override, "albedo_color:a", 0.0, 0.9)
		rise.chain().tween_callback(smoke.queue_free)
	
# The ion tracer. The starter rifle fires cyan; the optional pistol (STARTER_PISTOL) fires green (acid).
func _spawn_tracer_beam(from: Vector3, to: Vector3, green := false, tint := Color(0, 0, 0, 0)) -> void:
	var dist := from.distance_to(to)
	if dist < 0.15:
		return
	var beam := MeshInstance3D.new()
	beam.name = "IonTracerBeam"
	var box := BoxMesh.new()
	box.size = Vector3(0.065, 0.065, dist)
	beam.mesh = box
	
	var beam_mat: StandardMaterial3D = ArenaBuilder.create_material(ArenaBuilder.ACID.darkened(0.35), 0.7, 0.55, ArenaBuilder.ACID, 0.18) if green else ArenaBuilder.palette_material("cyan")
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color.a = 0.92
	if tint.a > 0.0:
		beam_mat = beam_mat.duplicate()
		beam_mat.albedo_color = tint.lightened(0.45)
		beam_mat.emission = tint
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
	sheath_mat.albedo_color = Color(0.3, 0.9, 0.2, 0.26) if green else (Color(tint, 0.3) if tint.a > 0.0 else Color(0.05, 0.42, 0.95, 0.26))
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

const Vault = preload("res://vault/vault_builder.gd")
var prepared_vault: Node3D
var arena_builds := 0

const OfflinePackage = preload("res://vault/package.gd")
var offline_map := {}

func _launch_package(path: String):
	while warming: await get_tree().process_frame
	if mp.connected(): return
	offline_map = OfflinePackage.read_package(path)
	if offline_map.is_empty():
		push_error("Rejected custom arena")
		return
	arena_choice = BRIDGEWORKS
	_build_arena()
	mp.configure(false,2,1)
	mp.refresh()
	await _start_match()
	print("Offline arena ",offline_map.id," ",game_state)

const Retro := preload("res://vault/retro.gd")
var retro_layer

func set_retro_profile(index: int) -> void:
	settings.retro_preset = index
	settings.retro = Retro.MASKS[index]
	if game_state in ["playing","paused"]:
		_refresh_retro()

func _refresh_retro() -> void:
	_clear_retro()
	if settings.retro:
		retro_layer = Retro.new()
		add_child(retro_layer)
		retro_layer.apply(self, settings.retro)

func _clear_retro():
	if is_instance_valid(retro_layer): retro_layer.restore(self)
	retro_layer = null

func _build_arena() -> void:
	race.stop()
	_clear_retro()
	arena_builds += 1
	var build_started := Time.get_ticks_usec()
	BuildClock.begin("arena:whole")
	BuildClock.begin("retire previous")
	riding.forget()
	_leave_city_vehicle()
	sky_world = null
	weapon_power = 1.0
	sky_portal_spot = Vector3.INF
	portals.clear_all()
	_set_portal_module(false)
	_apply_arena_grade(arena_choice)
	lava_timer = Lava.FIRST_DELAY
	if is_instance_valid(arena_root):
		# queue_free() leaves it running until the end of the frame: the old world would still see
		# the player and "recover" them (the Hell start is far below the city).
		arena_root.process_mode = Node.PROCESS_MODE_DISABLED
		arena_root.queue_free()
	BuildClock.end()
	BuildClock.begin("attach root")
	arena_root = Node3D.new()
	arena_root.name = "ArenaGeometry"
	add_child(arena_root)
	BuildClock.end()
	BuildClock.begin("construct and attach content")
	
	pickup_nodes.clear()
	pickups.clear()
	jump_pads.clear()
	ramps.clear()

	if arena_choice >= SKY:
		# Journey sits past City to Moon in the catalog, so a room can never reach it.
		var world_index: int = clampi(arena_choice - SKY, 0, SKY_WORLDS.size() - 1)
		var world = SKY_WORLDS[world_index].new()
		sky_world = world
		arena_root.add_child(world)
		jump_pads.clear()
		arena_info = world.setup(self)
	elif not offline_map.is_empty() and not mp.connected():
		arena_info = OfflinePackage.build(arena_root,offline_map)
	elif arena_choice == BRIDGEWORKS:
		arena_info = ArenaBuilder.build_bridgeworks(arena_root)
	elif arena_choice == FOUNDRY:
		arena_info = ArenaBuilder.build_foundry(arena_root)
	elif arena_choice == HELIX:
		arena_info = ExtraLevels.build_station(arena_root)
	elif arena_choice == YARD:
		arena_info = ExtraLevels.build_yard(arena_root)
	elif arena_choice == BASIN:
		arena_info = PsychosisBasin.build(arena_root)
	elif arena_choice == DECK16:
		arena_info = Ut99Arena.build_deck16(arena_root)
	elif MapCatalog.VAULT.has(arena_choice):
		var level = prepared_vault if prepared_vault else Vault.prepare(arena_choice)
		prepared_vault = null
		if not level:
			push_error("Invalid Vault arena")
			return
		arena_root.add_child(level)
		arena_info = level.info
	elif arena_choice == MapCatalog.JURASSIC:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.JURASSIC])
	elif arena_choice == MapCatalog.METRO:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.METRO])
	elif arena_choice == MapCatalog.QUARRY:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.QUARRY])
	elif arena_choice == MapCatalog.DUSTBOWL:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.DUSTBOWL])
	elif arena_choice == MapCatalog.LOWLINE:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.LOWLINE])
	elif arena_choice == MapCatalog.BLACKWATER_LOCK:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.BLACKWATER_LOCK])
	elif arena_choice == MapCatalog.VICE_DISTRICT:
		arena_info = _build_large(LARGE_MAPS[MapCatalog.VICE_DISTRICT])
	else:
		# An index no map owns builds nothing rather than quietly building a deleted arena.
		push_error("No arena for map index %d" % arena_choice)
		arena_info = {"player_spawn": Vector3(0, 1, 0), "bot_spawn": Vector3(4, 1, 4)}
	if arena_choice < HELIX and offline_map.is_empty():
		ArenaBuilder.add_landmarks(arena_root, arena_choice)
	Lava.dress(arena_root, arena_choice, ArenaBuilder.quake_material("lava"))
	
	if offline_map.is_empty() and DistrictWeather.Forecast.has(arena_choice):
		BuildClock.begin("weather")
		DistrictWeather.attach(self, arena_root, arena_choice)
		BuildClock.end()
	if offline_map.is_empty() and not MapCatalog.is_open_world(arena_choice):
		ShadowFog.attach(self, arena_root, arena_choice)
	# Journey has its own watchers; every other map gets these.
	if offline_map.is_empty() and arena_choice != MapCatalog.METRO and not (sky_world and sky_world.has_method("open_the_eye")):
		Watchers.haunt(self, arena_root, arena_choice, arena_choice >= SKY)
	if arena_choice in [MapCatalog.QUARRY,MapCatalog.LOWLINE,MapCatalog.BLACKWATER_LOCK] and mp.authority():
		var surface = preload("walk_surface.gd").new()
		arena_root.add_child(surface)
		surface.build(arena_root)
		arena_info.walk_surface=surface
	grapple_unlocked = bool(arena_info.get("grapple", true)) and (mp.park_grapple or not _grapple_switched())
	arena_gravity = float(arena_info.get("gravity", GRAVITY))
	arena_jump = float(arena_info.get("jump", JUMP))
	arena_air_jump = float(arena_info.get("air_jump", arena_jump))
	arena_dodge_speed = float(arena_info.get("dodge_speed", 10.0))
	arena_dodge_time = float(arena_info.get("dodge_time", 0.20))
	arena_dodge_cooldown = float(arena_info.get("dodge_cooldown", 0.8))
	jump_pads.assign(arena_info.get("jump_pads", []))
	void_y = float(arena_info.get("void_y", -5.0))
	ramps.assign(arena_info.get("ramps", []))
	teleports.assign(arena_info.get("teleports", []))
	teleport_cooldown = 0.0
	built_vehicles = _vehicles_wanted(arena_choice)
	BuildClock.begin("riding")
	riding.build(arena_info)
	BuildClock.end()
	destruction = Destruction.new()
	destruction.name = "Destruction"
	arena_root.add_child(destruction)
	BuildClock.begin("destruction")
	destruction.adopt(self, arena_root)
	BuildClock.end()
	BuildClock.begin("seams")
	preload("res://seams.gd").apply(arena_root, arena_choice)
	BuildClock.end()
	# The level's own pickups at once; the guns follow when its floors are solid.
	pickup_fighters = -1
	_spawn_pickups(arena_info.get("pickups", []))
	# The open worlds list all their own. Placing them again would throw away
	# everything found while streaming.
	pickups_wait = 3 if arena_choice < SKY else 0
	BuildClock.end()
	built_choice = arena_choice
	built_ruined = _ruin_wanted(arena_choice)
	BuildClock.end()
	BuildClock.report(_arena_name(), Time.get_ticks_usec() - build_started)

# The active arena and the installed geometry must agree.
func arena_built() -> bool:
	return arena_choice == built_choice and built_ruined == _ruin_wanted(built_choice)

# The big city stands in two states, the living one and the Hogpocalypse's (metro/city.gd).
func _ruin_wanted(index: int) -> bool: return index == MapCatalog.METRO and mp.zombie

# The large vehicle arenas each live in their own file.
# The big vehicle maps live in scripts of their own, loaded when first wanted.
const LARGE_MAPS := {MapCatalog.METRO: "res://metro/city.gd", MapCatalog.JURASSIC: "res://jurassic/island.gd", MapCatalog.QUARRY: "res://quarry_expanse.gd", MapCatalog.DUSTBOWL: "res://dustbowl_divide.gd", MapCatalog.LOWLINE: "res://lowline.gd", MapCatalog.BLACKWATER_LOCK: "res://blackwater_lock.gd", MapCatalog.VICE_DISTRICT: "res://vice_district.gd"}

func _large_script(choice: int):
	if not LARGE_MAPS.has(choice) or not ResourceLoader.exists(LARGE_MAPS[choice]):
		return null
	return load(LARGE_MAPS[choice])

func _build_large(path: String) -> Dictionary:
	if ResourceLoader.exists(path):
		BuildClock.begin("large:" + path.get_file().get_basename())
		var info: Dictionary = load(path).build(arena_root)
		BuildClock.end()
		return info
	push_warning("%s is missing; building the small quarry instead" % path)
	return ExtraLevels.build_quarry(arena_root)

func fighter_count() -> int:
	if not mp:
		return 2
	return mp.player_count() + (mp.bot_count if arena_choice < SKY else 0)

# More people, more guns.
func weapon_pickup_count(fighters: int) -> int:
	return clampi(9 + fighters * 2, 13, 28) + (14 if arena_choice == MapCatalog.VICE_DISTRICT else 0)

# Called when people or bots come and go.
func refresh_pickups() -> void:
	if pickup_fighters >= 0 and weapon_pickup_count(fighter_count()) != weapon_pickup_count(pickup_fighters):
		pickups_wait = maxi(pickups_wait, 1)

# Pickups found while streaming the open worlds.
func take_sky_loot(list: Array) -> void:
	if arena_choice >= SKY:
		_spawn_pickups(list)

func _place_pickups() -> void:
	for node in pickup_nodes:
		node.queue_free()
	pickup_nodes.clear()
	pickups.clear()
	pickup_fighters = fighter_count()
	_spawn_pickups(_with_weapons(arena_info.get("pickups", []), pickup_fighters))
	map_pickups_replaced.emit()

# The level's pickups plus enough guns: its own weapon specs first, then its
# arena_info.weapon_spots, then places found beside its other pickups.
func _with_weapons(specs: Array, fighters: int) -> Array:
	var list := specs.duplicate()
	var have := {}
	var total := 0
	for spec in specs:
		if WEAPON_KINDS.has(spec.kind):
			have[spec.kind] = int(have.get(spec.kind, 0)) + 1
			total += 1
	# Not on the portal gun: many maps name their first gun spot as its place.
	var module := _portal_spot()
	var spots: Array = arena_info.get("weapon_spots", []).filter(func(p): return not module.is_finite() or p.distance_to(module) > 2.5)
	var need := maxi(weapon_pickup_count(fighters) - total, have.values().count(0))
	if spots.size() < need:
		spots.append_array(_spare_spots(specs, spots, need - spots.size()))
	# The full roster rotates through every arena (shifted per map, so no two maps
	# favour the same gun in the same corner); snipers take high spots, close-range
	# guns take low ones. Spots are the map's own, topped up with validated floor
	# beside its existing pickups by _spare_spots, so nothing lands in a wall.
	var roster := ["launcher", "shotgun", "sniper", "laser", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma"]
	var shift := posmod(arena_choice * 5 + 3, roster.size())
	var sequence: Array = []
	for i in roster.size():
		sequence.append(roster[posmod(shift + i, roster.size())])
	for i in need:
		if spots.is_empty():
			break
		var kind: String = sequence[i % sequence.size()]
		var best := 0
		if kind == "sniper":
			for j in spots.size():
				if spots[j].y > spots[best].y:
					best = j
		elif kind in ["shotgun", "thump", "saw"]:
			for j in spots.size():
				if spots[j].y < spots[best].y:
					best = j
		list.append({"pos": spots[best], "kind": kind})
		spots.remove_at(best)
		have[kind] = int(have.get(kind, 0)) + 1
	_spread_guns(list, sequence, need)
	_spread_supplies(list)
	if module != Vector3.INF:
		list.append({"pos": module, "kind": "portal"})
	_add_bonus_thumper(list)
	return list

# Big maps: no walkable neighbourhood is left without a gun, and every arena gets a beam cannon
# somewhere worth going to. Candidates are the map's own nav points and weapon spots, so each one
# can be walked to; the choice depends only on the map, so every machine agrees.
const GUN_GAP := 55.0      # fill until no candidate is farther than this from a gun
const GUN_FILL_MAX := 56
# Floor a pickup can stand on: the map's own weapon spots and nav points, checked for a flat solid floor,
# clear of pads, lava and hazards. {pos, roofed}. Only the map decides it, so every machine agrees.
func _pickup_candidates() -> Array:
	var space := get_world_3d().direct_space_state
	var candidates: Array = []
	var clear := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	clear.shape = ball
	var module := _portal_spot()
	var raw: Array = arena_info.get("weapon_spots", []).duplicate()
	raw.append_array(arena_info.get("nav_nodes", {}).values())
	for point in raw:
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.6, point + Vector3.DOWN * 2.0, 1))
		if floor_hit.is_empty() or not (floor_hit.collider is StaticBody3D) or floor_hit.normal.y < 0.9:
			continue
		var at: Vector3 = floor_hit.position + Vector3.UP * 0.7
		if at.y < void_y + 1.0 or jump_pads.any(func(pad): return pad.pos.distance_to(at) < 2.8) \
				or Lava.contains(arena_choice, floor_hit.position) or not Ut99Arena.hazard_at(arena_info, floor_hit.position).is_empty():
			continue
		# Not inside a counter or a door that a nav point happens to pass, and not on the portal gun.
		clear.transform.origin = at + Vector3.UP * 0.35
		if module.is_finite() and module.distance_to(at) < 2.5 or space.intersect_shape(clear, 4).any(func(hit): return hit.collider is StaticBody3D):
			continue
		var roofed := not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 14.0, 1)).is_empty()
		candidates.append({"pos": at, "roofed": roofed})
	return candidates

func _spread_guns(list: Array, sequence: Array, given: int) -> void:
	if arena_choice >= SKY or list.is_empty():
		return
	# One pulse rifle stays a pulse rifle whatever extras.swap() does with the others.
	var pulses := list.filter(func(spec): return spec.kind == "laser")
	if pulses.is_empty():
		for spec in list:
			if WEAPON_KINDS.has(spec.kind) and not spec.get("fixed", false) and spec.kind != "sniper":
				spec.kind = "laser"
				spec.fixed = true
				break
	else:
		pulses[0].fixed = true
	var guns: Array = list.filter(func(spec): return WEAPON_KINDS.has(spec.kind)).map(func(spec): return spec.pos)
	# Never on top of a health pack the level already put there.
	var packs: Array = list.filter(func(spec): return not WEAPON_KINDS.has(spec.kind))
	var candidates: Array = _pickup_candidates().filter(func(c): return not packs.any(func(spec): return spec.pos.distance_to(c.pos) < 1.5))
	var nearest := func(p: Vector3, others: Array) -> float:
		var best := 100000.0
		for q in others:
			best = minf(best, p.distance_to(q))
		return best
	# The beam first: far from where anyone starts, indoors or high up, never beside another gun.
	var spawns: Array = arena_info.get("spawn_points", [])
	var beams: Array = []
	var span := 0.0
	for c in candidates:
		for q in guns:
			span = maxf(span, c.pos.distance_to(q))
	for i in (2 if span > 220.0 else 1):
		var found := Vector3.INF
		var score := -100000.0
		for c in candidates:
			if nearest.call(c.pos, guns) < 4.0:
				continue
			var value: float = minf(nearest.call(c.pos, spawns), 60.0) + minf(nearest.call(c.pos, beams), 200.0) * 0.5 \
				+ (14.0 if c.roofed else 0.0) + clampf(c.pos.y, 0.0, 20.0) * 1.5
			if value > score:
				score = value
				found = c.pos
		if found == Vector3.INF:
			break
		list.append({"pos": found, "kind": "beam", "fixed": true})
		guns.append(found)
		beams.append(found)
	for i in GUN_FILL_MAX:
		var found := Vector3.INF
		var score := 0.0
		for c in candidates:
			var gap: float = nearest.call(c.pos, guns)
			if gap <= GUN_GAP:
				continue
			var value: float = gap * (1.35 if c.roofed or c.pos.y > 4.0 else 1.0)
			if value > score:
				score = value
				found = c.pos
		if found == Vector3.INF:
			break
		list.append({"pos": found, "kind": sequence[(given + i) % sequence.size()]})
		guns.append(found)

# Health and power, spread the way guns are. A big map used to have two or three health packs for a
# quarter of a kilometre (Blackwater: 175 m to the nearest), so a hurt player had nowhere to go. Health
# fills until no walkable point is farther than HEALTH_GAP from a pack; the biggest maps also get one or two
# Mayhem packs and a Fury far from the spawns, and a pack where a dead-end path ends with nothing near it.
const HEALTH_GAP := 70.0
const HEALTH_FILL_MAX := 26
func _spread_supplies(list: Array) -> void:
	if arena_choice >= SKY:
		return
	var candidates: Array = _pickup_candidates()
	if candidates.is_empty():
		return
	var nearest := func(p: Vector3, others: Array) -> float:
		var best := 100000.0
		for q in others:
			best = minf(best, p.distance_to(q))
		return best
	var taken: Array = list.map(func(spec): return spec.pos)
	var health: Array = list.filter(func(spec): return spec.kind == "health").map(func(spec): return spec.pos)
	for i in HEALTH_FILL_MAX:
		var found := Vector3.INF
		var score := 0.0
		for c in candidates:
			var gap: float = nearest.call(c.pos, health)
			if gap <= HEALTH_GAP or nearest.call(c.pos, taken) < 3.0:
				continue
			if gap > score:
				score = gap
				found = c.pos
		if found == Vector3.INF:
			break
		list.append({"pos": found, "kind": "health"})
		health.append(found)
		taken.append(found)
	var span := 0.0
	for c in candidates:
		for q in taken:
			span = maxf(span, Vector2(c.pos.x, c.pos.z).distance_to(Vector2(q.x, q.z)))
	var spawns: Array = arena_info.get("spawn_points", [])
	var power: Array = list.filter(func(spec): return spec.kind == "flak" or spec.kind == "fury").map(func(spec): return spec.pos)
	var wanted: Array = []
	if span >= 160.0:
		wanted.append("flak")
	if span >= 220.0:
		wanted.append("fury")
	if span >= 420.0:
		wanted.append("flak")
	for kind in wanted:
		var found := Vector3.INF
		var score := -100000.0
		for c in candidates:
			if nearest.call(c.pos, taken) < 6.0:
				continue
			var value: float = minf(nearest.call(c.pos, spawns), 80.0) + minf(nearest.call(c.pos, power), 260.0) * 0.5 \
				+ (10.0 if c.roofed else 0.0) + clampf(c.pos.y, 0.0, 16.0)
			if value > score:
				score = value
				found = c.pos
		if found == Vector3.INF:
			break
		list.append({"pos": found, "kind": kind, "fixed": true})
		power.append(found)
		taken.append(found)
	# A dead end nobody has a reason to walk to: a health pack at the end of it, a few per map.
	var degree := {}
	for e in arena_info.get("nav_edges", []):
		degree[e[0]] = int(degree.get(e[0], 0)) + 1
		degree[e[1]] = int(degree.get(e[1], 0)) + 1
	var nodes: Dictionary = arena_info.get("nav_nodes", {})
	var stashes := 0
	for key in nodes:
		if stashes >= 5 or int(degree.get(key, 0)) != 1:
			continue
		var at: Vector3 = nodes[key]
		if at.y < void_y + 1.0 or nearest.call(at, taken) <= 25.0:
			continue
		for c in candidates:
			if c.pos.distance_to(at) < 2.5 and nearest.call(c.pos, health) > 35.0:
				list.append({"pos": c.pos, "kind": "health"})
				health.append(c.pos)
				taken.append(c.pos)
				stashes += 1
				break

# The Thumper is guaranteed one home in the big arenas (pickups spread over
# BONUS_SPAN metres or more), beside the pickup nearest the middle of the map.
const BONUS_SPAN := 110.0
func _add_bonus_thumper(list: Array) -> void:
	if arena_choice >= SKY or list.size() < 2:
		return
	if list.any(func(spec): return spec.kind == "thump"):
		return
	var span := 0.0
	var middle := Vector3.ZERO
	var spread: Array = list.map(func(spec): return spec.pos) + arena_info.get("weapon_spots", [])
	for spec in list:
		middle += spec.pos
	for p in spread:
		for q in spread:
			span = maxf(span, Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)))
	if span < BONUS_SPAN:
		return
	middle /= list.size()
	var order := list.duplicate()
	order.sort_custom(func(a, b): return a.pos.distance_to(middle) < b.pos.distance_to(middle))
	for spec in order:
		var spot: Array = _spare_spots([spec], list.map(func(s): return s.pos), 1)
		if not spot.is_empty():
			list.append({"pos": spot[0], "kind": "thump"})
			return

# Floor next to an existing pickup, clear of walls, pads, lava and other pickups.
func _spare_spots(specs: Array, taken: Array, count: int) -> Array:
	var found: Array = []
	var used: Array = specs.map(func(spec): return spec.pos)
	used.append_array(taken)
	var space := get_world_3d().direct_space_state
	for reach in [3.5, 6.0, 2.4, 9.0]:
		for side in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			for spec in specs:
				if found.size() >= count:
					return found
				var from: Vector3 = spec.pos
				var at: Vector3 = from + side * reach
				var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 1.6))
				if floor_hit.is_empty() or not (floor_hit.collider is StaticBody3D) or floor_hit.normal.y < 0.9:
					continue
				at.y = floor_hit.position.y + 0.7
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at)).is_empty():
					continue
				if used.any(func(p): return p.distance_to(at) < 2.3) or jump_pads.any(func(pad): return pad.pos.distance_to(at) < 2.8) \
						or Lava.contains(arena_choice, floor_hit.position) or not Ut99Arena.hazard_at(arena_info, floor_hit.position).is_empty():
					continue
				used.append(at)
				found.append(at)
	return found

func _spawn_pickups(pickup_specs: Array) -> void:
	for given in pickup_specs:
		var spec: Dictionary = given
		# In an arena every gun has unlimited rounds, so an ammo box would do nothing: leave it out.
		if spec.kind == "ammo" and arena_choice < SKY and not zombie.active:
			continue
		# A share of the usual guns are the classic ones instead, the same at a place every time.
		# A reward put there on purpose stays what it is.
		var swapped: String = spec.kind if spec.get("fixed", false) else extras.swap(spec.kind, spec.pos)
		if swapped != spec.kind:
			spec = {"pos": spec.pos, "kind": swapped}
		var item := Node3D.new()
		item.name = "HealthPickup" if spec.kind == "health" else ("MayhemPickup" if spec.kind == "flak" else ("AmmoPickup" if spec.kind == "ammo" else "EnergyPickup"))
		if WEAPON_KINDS.has(spec.kind):
			item.name = "WeaponPickup"
		elif spec.kind == "portal":
			item.name = "PortalPickup"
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

		# A bolted collar round the plate. It is part of the plate, so it stays still.
		for i in 3:
			var a := TAU * i / 3.0
			ArenaBuilder.add_detail(base, "Claw", Vector3(sin(a) * 0.62, 0.05, cos(a) * 0.62), Vector3(0.18, 0.26, 0.24), ArenaBuilder.dress_material("metal"), Vector3(0, a, 0))

		if WEAPON_KINDS.has(spec.kind):
			halo.material_override = _weapon_glow(WEAPON_KINDS[spec.kind])
			_weapon_art(item, WEAPON_KINDS[spec.kind])
		elif spec.kind == "portal":
			halo.material_override = Portals._paint(0, true)
			_portal_art(item)
		elif spec.kind == "health":
			for y in [-0.34, 0.38]:
				_pickup_part(item, Vector3(0, y, 0), Vector3(0.46, 0.07, 0.46), ArenaBuilder.dress_material("olive"))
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
		elif spec.kind == "fury" or spec.kind == "leap":
			var art := Node3D.new()
			item.add_child(art)
			var paint := ArenaBuilder.palette_material("amber" if spec.kind == "fury" else "light_steel")
			if spec.kind == "fury":
				# A cross of blades.
				for turn in [0.0, PI * 0.25, PI * 0.5, PI * 0.75]:
					var blade := Node3D.new()
					blade.rotation.z = turn
					art.add_child(blade)
					_pickup_part(blade, Vector3.ZERO, Vector3(0.09, 0.8, 0.09), paint)
			else:
				# Arrows going up.
				for y in [-0.22, 0.05, 0.32]:
					for side in [-1.0, 1.0]:
						var wing := Node3D.new()
						wing.position = Vector3(side * 0.14, y, 0)
						wing.rotation.z = -side * 0.7
						art.add_child(wing)
						_pickup_part(wing, Vector3.ZERO, Vector3(0.38, 0.08, 0.12), paint)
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
			for side in [-0.27, 0.27]:
				_pickup_part(item, Vector3(side, 0, 0), Vector3(0.06, 0.74, 0.1), ArenaBuilder.dress_material("metal"))
			_pickup_part(item, Vector3(0, 0.42, 0), Vector3(0.6, 0.08, 0.14), ArenaBuilder.dress_material("metal"))

		if spec.kind != "health" and spec.kind != "portal" and not WEAPON_KINDS.has(spec.kind):
			var tag := Label3D.new()
			tag.text = {"flak": "MAYHEM", "fury": "FURY", "leap": "LEAP", "ammo": "AMMO", "sigil": "SHARPEN", "hook": "HOOK"}.get(spec.kind, "ENERGY")
			tag.modulate = Hud.MAYHEM if spec.kind == "flak" else Hud.ENERGY
			tag.position = Vector3(0, 0.85, 0)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.font_size = 40
			tag.pixel_size = 0.006
			item.add_child(tag)
		if arena_choice >= SKY:
			_beacon(item, base, spec.kind)
		elif arena_info.get("large", false):
			# On a big map the pickups' small parts are not drawn from far off and cast no shadow:
			# 25 of them across 500 m were ~650 draw calls.
			for part in item.find_children("*", "GeometryInstance3D", true, false):
				part.visibility_range_end = 90.0
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pickup_nodes.append(item)
		pickups.append({"node": item, "kind": spec.kind, "timer": 0.0, "origin": spec.pos})
		if given.has("ride"): pickups[-1].ride = given.ride      # something that moves carries it (dream/orbit.gd)

const BEACON_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 tint : source_color;
uniform float tall = 12.0;
varying float near;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - origin;
	near = length(to);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001, 0.0, 0.0));
	// Never thinner than a few pixels, however far.
	float wide = max(0.3, near * 0.006);
	vec3 spot = origin + side * VERTEX.x * wide + vec3(0.0, (VERTEX.y + 0.5) * tall, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot, 1.0);
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = tint;
	// Fades upwards, and close to, so it never hides what you are aiming at.
	ALPHA = edge * UV.y * smoothstep(2.0, 12.0, near) * 0.85;
}
"""
var beacon_materials: Dictionary = {}
var beacon_mesh: QuadMesh

# A steady column of light over anything worth walking to, in the open worlds.
func _beacon(item: Node3D, base: Node3D, kind: String) -> void:
	# The small parts are not drawn from far off: only the light is.
	for part in item.find_children("*", "GeometryInstance3D", true, false):
		part.visibility_range_end = 70.0
	var gun := WEAPON_KINDS.has(kind) or kind == "portal"
	var look := "gun" if gun else ("health" if kind == "health" else "power")
	if not beacon_materials.has(look):
		if not beacon_materials.has("shader"):
			beacon_materials.shader = Shader.new()
			beacon_materials.shader.code = BEACON_CODE
		var made := ShaderMaterial.new()
		made.shader = beacon_materials.shader
		made.set_shader_parameter("tint", {"gun": Color(1.0, 0.76, 0.36), "health": Color(0.45, 0.9, 0.5), "power": Color(0.72, 0.78, 0.7)}[look])
		made.set_shader_parameter("tall", 16.0 if gun else 6.0)
		beacon_materials[look] = made
	if not beacon_mesh:
		beacon_mesh = QuadMesh.new()
	var light := MeshInstance3D.new()
	light.mesh = beacon_mesh
	light.material_override = beacon_materials[look]
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 18, 4))
	light.visibility_range_end = 380.0 if gun else 110.0
	base.add_child(light)

func _portal_art(item: Node3D) -> void:
	var art := Node3D.new()
	item.add_child(art)
	_pickup_part(art, Vector3.ZERO, Vector3(0.22, 0.22, 0.5), ArenaBuilder.palette_material("carbon"))
	for slot in 2:
		_pickup_part(art, Vector3(0, 0, -0.27 if slot == 0 else 0.27), Vector3(0.3, 0.3, 0.07), Portals._paint(slot, true))
	var tag := Label3D.new()
	tag.text = "PORTAL MODULE"
	tag.modulate = Portals.COLORS[0]
	tag.position = Vector3(0, 0.85, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.006
	item.add_child(tag)

# Where a first-person gun's barrel ends, in the world.
func _viewmodel_muzzle(model: Node3D, kind: int) -> Vector3:
	return model.to_global(Guns.MUZZLES[kind]) if is_instance_valid(model) else camera.global_position

func _energy_muzzle(model: Node3D, at: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = "EnergyMuzzle"
	marker.position = at
	model.add_child(marker)

func _weapon_glow(kind: int) -> StandardMaterial3D:
	if kind == Energy.CANNON:
		return arms.material(Energy.CANNON)
	if kind >= Extras.FIRST:
		return extras.glow(kind)
	if kind == 3:
		return sniper_glow_mat
	if kind == 4:
		return laser_glow_mat
	return ArenaBuilder.palette_material("amber" if kind == 1 else "flak")

# A gun floating over its plate, in a handful of boxes so many cost little.
func _weapon_art(item: Node3D, kind: int) -> void:
	if kind >= Extras.FIRST and kind != Energy.CANNON:
		extras.art(item, kind)
		return
	# The floating gun is the same model the holder carries.
	var art := Node3D.new()
	item.add_child(art)
	Guns.build_world(art, kind)
	art.scale = Vector3.ONE * (1.35 if kind == Energy.CANNON else 1.6)
	_weapon_name_tag(item, kind)

func _weapon_name_tag(item: Node3D, kind: int) -> void:
	var tag := Label3D.new()
	tag.text = WEAPON_NAMES[kind]
	tag.modulate = Color(0.85, 0.35, 1.0) if kind == 3 else (LASER_COLOR if kind == 4 else (Energy.CRIMSON if kind == Energy.CANNON else Color(0.95, 0.72, 0.3)))
	tag.position = Vector3(0, 0.85, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.006
	item.add_child(tag)

func _pickup_part(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = material
	parent.add_child(mesh)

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
	# Nothing here is a moving floor, and a body teleported underfoot would fling you.
	player.platform_floor_layers = 0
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
	# A larger near plane keeps depth steps small far away (thin offsets stop flickering).
	camera.near = 0.08
	player.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.light_color = Color(1.0, 0.96, 0.88)
	flashlight.light_energy = 6.0
	flashlight.spot_range = 45.0
	flashlight.spot_angle = 30.0
	flashlight.shadow_enabled = false
	flashlight.visible = false
	# The torch skips the layer your own gun is drawn on.
	flashlight.light_cull_mask = 0xFFFFF & ~VIEWMODEL_LAYER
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
	sniper_glow_mat = _mat(Color(0.75, 0.12, 1.0), 2.4)
	laser_glow_mat = _mat(LASER_COLOR, 1.3)
	viewmodel_container = Node3D.new()
	viewmodel_container.name = "ViewModelRig"
	viewmodel_container.position = VM_REST_POS
	camera.add_child(viewmodel_container)

	# 1. 3D Hitscan Ion Rifle
	viewmodel_rifle = Node3D.new()
	viewmodel_rifle.name = "ViewmodelRifle"
	viewmodel_container.add_child(viewmodel_rifle)
	
	# The guns themselves are modelled in gun_kit.gd; the barrels here can glow hot.
	var kit := GunKit.new()
	rifle_barrel_heat_mat = GunKit.heat()
	var muzzle_at := Vector3(0, 0.02, -0.52)
	var flash_at := Vector3(0, 0.02, -0.53)
	if STARTER_PISTOL:
		# The short sidearm, brought in from the rifle's rest corner and toed in at the crosshair.
		kit.pistol(viewmodel_rifle, rifle_barrel_heat_mat)
		viewmodel_rifle.position = Vector3(-0.045, 0.085, -0.055)
		viewmodel_rifle.rotation = Vector3(0.045, 0.085, 0.0)
		muzzle_at = Vector3(0, 0.032, -0.345)
		flash_at = Vector3(0, 0.032, -0.355)
	else:
		# The original starter: the ion rifle, built at the rest pose with its muzzle at z -0.52.
		kit.rifle(viewmodel_rifle, rifle_barrel_heat_mat)
	kit.build(viewmodel_rifle)

	var rifle_muzzle_marker := Marker3D.new()
	rifle_muzzle_marker.name = "RifleMuzzleMarker"
	rifle_muzzle_marker.position = muzzle_at
	viewmodel_rifle.add_child(rifle_muzzle_marker)

	# Multi-axis 3D muzzle flash geometry for rifle
	rifle_muzzle_flash_geo = Node3D.new()
	rifle_muzzle_flash_geo.name = "RifleMuzzleFlashGeo"
	rifle_muzzle_flash_geo.position = flash_at
	rifle_muzzle_flash_geo.visible = false
	viewmodel_rifle.add_child(rifle_muzzle_flash_geo)
	_sprite_quad(rifle_muzzle_flash_geo, "cyan_flash", Vector2.ONE * 0.36)

	# The portal gun: its own weapon, built round the old rifle module.
	viewmodel_portal = Node3D.new()
	viewmodel_portal.name = "ViewmodelPortal"
	viewmodel_portal.visible = false
	viewmodel_container.add_child(viewmodel_portal)
	_build_portal_gun(viewmodel_portal)

	# 2. 3D Projectile Ion Launcher
	viewmodel_launcher = Node3D.new()
	viewmodel_launcher.name = "ViewmodelLauncher"
	viewmodel_launcher.visible = false
	viewmodel_container.add_child(viewmodel_launcher)

	launcher_bore_heat_mat = GunKit.heat()
	kit.launcher(viewmodel_launcher, launcher_bore_heat_mat)
	kit.build(viewmodel_launcher)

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
	flak_bore_heat_mat = GunKit.heat()
	kit.flak(viewmodel_flak, flak_bore_heat_mat)
	kit.build(viewmodel_flak)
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

	viewmodel_sniper = Node3D.new()
	viewmodel_sniper.name = "ViewmodelSniper"
	viewmodel_sniper.visible = false
	viewmodel_container.add_child(viewmodel_sniper)
	kit.sniper(viewmodel_sniper)
	kit.build(viewmodel_sniper)
	sniper_muzzle_flash_geo = Node3D.new()
	sniper_muzzle_flash_geo.position = Vector3(0, 0.015, -0.82)
	sniper_muzzle_flash_geo.visible = false
	viewmodel_sniper.add_child(sniper_muzzle_flash_geo)
	_sprite_quad(sniper_muzzle_flash_geo, "amber_flash", Vector2.ONE * 0.7)

	viewmodel_laser = Node3D.new()
	viewmodel_laser.name = "ViewmodelLaser"
	viewmodel_laser.visible = false
	viewmodel_container.add_child(viewmodel_laser)
	kit.laser(viewmodel_laser, arms.material(Energy.PULSE))
	kit.build(viewmodel_laser)
	_energy_muzzle(viewmodel_laser, Guns.MUZZLES[Energy.PULSE] + Vector3(0, 0, -0.06))
	viewmodel_cannon = Node3D.new()
	viewmodel_cannon.name = "ViewmodelCannon"
	viewmodel_cannon.visible = false
	viewmodel_container.add_child(viewmodel_cannon)
	kit.cannon(viewmodel_cannon, arms.material(Energy.CANNON))
	kit.build(viewmodel_cannon)
	viewmodel_cannon.position = Vector3(0.035, -0.035, -0.02)
	_energy_muzzle(viewmodel_cannon, Guns.MUZZLES[Energy.CANNON])
	extras.setup(self)

	for spec in [[rifle_muzzle_flash_geo, "cyan_flash", 0.34], [launcher_muzzle_flash_geo, "amber_flash", 0.5], [flak_muzzle_flash_geo, "fireball", 0.56]]:
		for turn in [0.0, PI * 0.5]:
			var jet := _sprite_quad(spec[0], spec[1], Vector2(spec[2] * 1.5, spec[2] * 0.45), true, false)
			jet.basis = Basis(Vector3.BACK, turn) * Basis(Vector3.UP, PI * 0.5)
			jet.position.z = -spec[2] * 0.45

	# Viewmodel localized muzzle flash light
	viewmodel_flash_light = OmniLight3D.new()
	viewmodel_flash_light.position = Vector3(0, 0.02, -0.55)
	viewmodel_flash_light.light_energy = 0.0
	viewmodel_flash_light.omni_range = 4.0
	viewmodel_container.add_child(viewmodel_flash_light)
	for part in viewmodel_container.find_children("*", "GeometryInstance3D", true, false):
		part.layers = VIEWMODEL_LAYER
	# Fill lights for the gun alone, so it keeps its shape in deep shade.
	for spec in [[Vector3(-0.5, 0.35, -0.1), Color(1.0, 0.9, 0.78), 0.4], [Vector3(0.7, 0.1, -0.9), Color(0.75, 0.8, 0.9), 0.28]]:
		var fill := OmniLight3D.new()
		fill.position = spec[0]
		fill.light_color = spec[1]
		fill.light_energy = spec[2]
		fill.omni_range = 2.2
		fill.light_cull_mask = VIEWMODEL_LAYER
		camera.add_child(fill)

# Joins a model's loose boxes and rods into one mesh per material, so detail costs no draws.
# The heat glows still work, as each mesh keeps the very material it had.
func _merge_parts(model: Node3D) -> void:
	var tools: Dictionary = {}
	for child in model.get_children():
		if not child is MeshInstance3D or child.get_child_count() > 0:
			continue
		var mat: Material = child.material_override
		if not tools.has(mat):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = tool
		tools[mat].append_from(child.mesh, 0, child.transform)
		model.remove_child(child)
		child.free()
	for mat in tools:
		var node := MeshInstance3D.new()
		node.mesh = tools[mat].commit()
		node.material_override = mat
		model.add_child(node)

# A chunky white emitter with a ring of each portal colour and a lamp that shows which
# portal the next left/right click is not: the lamp is the colour of the one placed next.
func _build_portal_gun(root: Node3D) -> void:
	# Built with the gun kit like the others (front is -z). A pale ceramic housing round a dark
	# core, a steel collar and three emitter prongs closing round a glowing core that shows the
	# colour of the portal the next left click places. Two lamps on top show both colours.
	var kit := GunKit.new()
	var metal := GunKit.surface("metal")
	var steel := GunKit.surface("steel")
	var rubber := GunKit.surface("grip")
	var ceramic := Color(0.9, 0.89, 0.86)
	# The housing: a long rounded shell, fat at the back and tapering to the collar.
	kit.lathe(metal, Vector3(0, 0.0, 0.25), [Vector2(0.0, 0.05), Vector2(0.02, 0.066), Vector2(0.1, 0.074), Vector2(0.22, 0.07), Vector2(0.3, 0.058), Vector2(0.34, 0.05)], ceramic, GunKit.ALONG, 20)
	# A dark band through its middle, and a darker cap at the back.
	kit.lathe(rubber, Vector3(0, 0.0, 0.1), [Vector2(0.0, 0.077), Vector2(0.05, 0.077)], GunKit.SOOT, GunKit.ALONG, 20)
	kit.lathe(rubber, Vector3(0, 0.0, 0.27), [Vector2(0.0, 0.03), Vector2(0.02, 0.05)], GunKit.SOOT, GunKit.ALONG, 16)
	# The steel collar the prongs stand in.
	kit.lathe(steel, Vector3(0, 0.0, -0.08), [Vector2(0.0, 0.056), Vector2(0.006, 0.062), Vector2(0.05, 0.062), Vector2(0.056, 0.054), Vector2(0.056, 0.03)], GunKit.BLUED, GunKit.ALONG, 20)
	# Three prongs reaching forward and curling in round the core.
	for k in 3:
		var a := TAU * k / 3.0 + PI * 0.5
		var out := Vector3(cos(a), sin(a), 0.0)
		var base := out * 0.05 + Vector3(0, 0, -0.12)
		var knee := out * 0.08 + Vector3(0, 0, -0.22)
		var tip := out * 0.045 + Vector3(0, 0, -0.31)
		kit.rod(steel, base, knee, 0.011, GunKit.BLUED, 8)
		kit.rod(steel, knee, tip, 0.01, GunKit.BLUED, 8)
		kit.rod(steel, tip, tip - out * 0.012 + Vector3(0, 0, -0.012), 0.008, GunKit.BARE, 8)
	# A heat sink of fins on top, and the two portal lamps behind it.
	for n in 4:
		kit.block(metal, Vector3(0, 0.072, 0.03 - n * 0.022), Vector3(0.036, 0.008, 0.006), GunKit.SOOT, 0.0015)
	# Side panels and screws so the shell does not read as one smooth blob.
	for x in [-1.0, 1.0]:
		kit.block(metal, Vector3(x * 0.07, -0.005, 0.15), Vector3(0.006, 0.05, 0.14), GunKit.PARKER, 0.002)
		kit.screw(Vector3(x * 0.074, 0.012, 0.1), 0.006)
		kit.screw(Vector3(x * 0.074, 0.012, 0.2), 0.006)
	kit.grip(-0.06, 0.16, rubber, GunKit.RUBBER)
	kit.build(root)
	for child in root.get_children():
		if child is MeshInstance3D:
			child.layers = VIEWMODEL_LAYER
	# A glowing strip down each side in that side's portal colour: left click, right click.
	for slot in 2:
		var strip := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.006, 0.014, 0.2)
		strip.mesh = bar
		strip.position = Vector3((slot * 2 - 1) * 0.073, 0.03, 0.13)
		strip.material_override = Portals._paint(slot, true)
		strip.layers = VIEWMODEL_LAYER
		root.add_child(strip)
	# The core between the prongs. Kept as portal_tip: firing repaints it the next portal's colour.
	var core := SphereMesh.new()
	core.radius = 0.04
	core.height = 0.08
	core.radial_segments = 16
	core.rings = 8
	portal_tip = MeshInstance3D.new()
	portal_tip.name = "PortalCore"
	portal_tip.mesh = core
	portal_tip.position = Vector3(0, 0, -0.24)
	portal_tip.material_override = Portals._paint(0, true)
	portal_tip.layers = VIEWMODEL_LAYER
	root.add_child(portal_tip)
	portal_module = root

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
	if is_instance_valid(viewmodel_sniper):
		viewmodel_sniper.visible = (kind == 3)
	if is_instance_valid(viewmodel_laser):
		viewmodel_laser.visible = (kind == 4)
	if is_instance_valid(viewmodel_cannon):
		viewmodel_cannon.visible = (kind == Energy.CANNON)
	if is_instance_valid(viewmodel_portal):
		viewmodel_portal.visible = (kind == PORTAL_GUN)
	if extras:
		extras.show(kind)

# Overhauled Articulated Cybernetic Rival Model & Hierarchical Rig
func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var cyan := ArenaBuilder.CYAN
	var amber := ArenaBuilder.AMBER
	hud_ui = Hud.new()
	hud_ui.game = self
	root.add_child(hud_ui)

	# Dark under-stroke keeps the bracket cross legible over bright surfaces.
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.add_child(cross)
	crosshair = cross
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for layer in range(2):
			var tick := Line2D.new()
			tick.points = PackedVector2Array([dir * 5.0, dir * 13.0])
			tick.width = 5.0 if layer == 0 else 2.5
			tick.default_color = Color(0.023, 0.022, 0.021) if layer == 0 else Color(0.85, 1.0, 0.6)
			cross.add_child(tick)
	_rule(cross, Vector2(-2, -2), Vector2(4, 4), Color(0.023, 0.022, 0.021))
	_rule(cross, Vector2(-1, -1), Vector2(2, 2), Color.WHITE)

	# Looking down the sniper's sight.
	scope_overlay = Control.new()
	scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope_overlay.visible = false
	scope_overlay.draw.connect(_draw_scope)
	scope_overlay.resized.connect(scope_overlay.queue_redraw)
	root.add_child(scope_overlay)
	root.move_child(scope_overlay, 0)

	notice_plate = _combat_panel(root, Control.PRESET_CENTER_TOP, Vector2(-170, 78), Vector2(340, 28), Color(0.72, 1.0, 0.25))
	notice_plate.visible = false
	notice_label = _label(notice_plate, Vector2(6, 3), 328, 22, "", Color(0.95, 0.95, 1.0))
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_size_override("font_size", 14)
	notice_label.add_theme_constant_override("outline_size", 2)
	notice_label.add_theme_color_override("font_outline_color", Color(0.01, 0.009, 0.007))

	screen = Menu.new()
	screen.game = self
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

func _show_title() -> void:
	_show_menu("play" if mp.connected() else "main")

func _show_menu(page: String, note: String = "", title: String = "") -> void:
	if is_instance_valid(viewmodel_container):
		viewmodel_container.visible = false
	screen.open(page, note, title)

func _go_to_menu() -> void:
	_leave_city_vehicle()
	announcer.reset()
	shrinking.reset()
	burning.reset()
	race.stop()
	shot_art.reset()
	arms.reset()
	if riding.gore: riding.gore.clear()
	zombie.stop()
	if not mp.connected(): mp.zombie = false
	invasion.restore_bots()
	invasion.stop()
	hunting = false
	_clear_retro()
	if not offline_map.is_empty():
		offline_map.clear()
		_build_arena()
		mp.refresh()
	game_state = "title"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_impact_effects()
	for projectile in projectiles:
		if is_instance_valid(projectile.node):
			projectile.node.queue_free()
	projectiles.clear()
	_reset_movement()
	_set_portal_module(false)
	portals.drop_mine()
	_show_title()

# The room's arena, as chosen by its host.
func _set_arena(choice: int) -> void:
	var wanted := clampi(choice, 0, LAST_ARENA)
	if wanted == arena_choice:
		return
	screen.pending_map = -1
	arena_choice = (wanted + LAST_ARENA) % (LAST_ARENA + 1)
	_toggle_arena()
	if game_state == "playing" or game_state == "paused":
		var was_paused := game_state == "paused"
		_restore_player_spawn()
		# The host moving everyone leaves your pause menu open.
		if was_paused:
			game_state = "paused"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_show_overlay("PAUSED", "Click resume to carry on")

# Play again / restart: the host (or a player alone) starts everyone over. A client in a room cannot
# restart the host's match; it goes back to playing the one that is running.
func _play_again() -> void:
	if loading_match:
		return
	invasion.armed = invasion.active
	race.armed = race.active
	if not mp.can_control_match():
		if not mp.match_over:
			_start_match()
		return
	mp.restart_match()
	_start_match()

func _on_room_changed() -> void:
	if loading_match or not screen or not screen.visible or game_state != "title":
		return
	if screen.page == "multiplayer":
		if mp.connected():
			_show_menu("play")
		elif mp.socket == null:
			_show_menu("multiplayer")
	elif screen.page == "play":
		_show_menu("play")

func _choose_arena(choice: int) -> void:
	if loading_match or not mp.authority() or not MapCatalog.valid(choice):
		return
	if screen.pending_map == MapCatalog.JURASSIC and choice != MapCatalog.JURASSIC and MapCatalog.is_arena(choice) and not mp.connected() and mp.bot_count == 0:
		mp.configure(mp.teams_mode, 1, mp.skill)
	screen.pending_map = choice
	if mp.connected():
		mp.send({"t": "arena", "a": choice, "lobby": true, "cv": MapCatalog.VERSION, "iv": mp.room_mode(), "df": mp.difficulty})
	settings.save()
	_show_menu("play")

func _room_from_address() -> String:
	if OS.has_feature("web"):
		var found = JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''")
		if found is String:
			return found
	return ""

func _show_overlay(title: String, body: String) -> void:
	if title == "PAUSED":
		_show_menu("pause", body)
	else:
		_show_menu("finished", body, title)

func _arena_name() -> String:
	return MapCatalog.name_of(arena_choice)

func _toggle_arena() -> void:
	arena_choice = (arena_choice + 1) % (LAST_ARENA + 1)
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
	# The sky has no bots yet; arenas get theirs back.
	mp.refresh()

	if is_instance_valid(player):
		player.position = get_player_spawn()
		player.velocity = Vector3.ZERO
		_reset_player_jump()
		mp.respawn_bots.call_deferred()

# Builds the arena you are already in again (the vehicles setting changed, say).
func _reload_arena() -> void:
	var playing := game_state == "playing" or game_state == "paused"
	arena_choice = posmod(arena_choice - 1, LAST_ARENA + 1)
	_toggle_arena()
	if playing:
		_restore_player_spawn()

# The host moving a running match to another map (or the same one, built afresh): everyone
# follows, and the match starts over.
func switch_map(choice: int) -> void:
	if not mp.authority():
		return
	var same := choice == arena_choice
	if same:
		_reload_arena()
	else:
		_set_arena(choice)
	if mp.connected():
		mp.send({"t": "arena", "a": arena_choice, "r": same, "cv": MapCatalog.VERSION})
	settings.save()
	_play_again()

func _overlay_primary() -> void:
	if game_state == "paused":
		game_state = "playing"
		screen.visible = false
		if is_instance_valid(viewmodel_container):
			viewmodel_container.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_start_match()

func _set_volume(value: float) -> void:
	master_volume = value
	settings.apply_audio()
	if music:
		music.set_volume(master_volume, settings.music_volume)

var loading_match := false
var built_vehicles := false
var hunting := false        # a solo Invasion is being started or played

# HOGPOCALYPSE is fought on foot: no vehicles on the bayou while the swarm has it.
func _vehicles_wanted(index: int) -> bool:
	return mp.vehicles_on and not (index == MapCatalog.BAYOU and (hunting or (mp.connected() and mp.coop)))

# Arenas and both swarm setups share the host's grapple switch. Races keep map rules.
func _grapple_switched() -> bool:
	return MapCatalog.is_arena(arena_choice) and not mp.racing and not race.armed and not race.active

func _start_match() -> void:
	if warming or loading_match:
		return
	# A room where the two ends disagree about what a map index means never starts.
	if mp and mp.connected() and not mp.can_start():
		_feedback("MAP LIST MISMATCH — EVERYONE NEEDS THE SAME BUILD", 5.0, 3)
		return
	loading_match = true
	# The menu arms the Invasion for one start; any other start (or a restart from the pause menu of
	# another mode) leaves it off. In a co-op room every start is an Invasion: the room plays it
	# together, and the room's map is one of the four arenas the swarm knows.
	var racing: bool = race.armed or (mp.connected() and mp.racing)
	race.stop()
	var invading: bool = not racing and (invasion.armed or (mp.connected() and mp.coop))
	invasion.armed = false
	invasion.stop()
	zombie.stop()
	var setup: bool = game_state == "title" and screen.page == "play"
	var target: int = screen.selection() if setup else arena_choice
	if mp.zombie:
		target = zombie.Maps.provider_for(mp.zombie_id).catalog_index
	if invading and invasion.selection >= 0:
		target = invasion.selection
		invasion.selection = -1
		if target == built_choice: mp.refresh()
	if racing:
		target = Racing.Circuits.entry(int(race.config.track)).map
		mp.vehicles_on = true
		mp.park_survival = false
	hunting = invading
	var asked: bool = mp.vehicles_on
	var vehicles: bool = _vehicles_wanted(target)
	var room_id: int = mp.my_id
	if target != built_choice or built_ruined != _ruin_wanted(target) or (MapCatalog.has_vehicles(target) and vehicles != built_vehicles):
		screen.open("loading", "", MapCatalog.name_of(target))
		await get_tree().process_frame
		await get_tree().process_frame
		if screen.page != "loading" or (setup and not mp.zombie and screen.selection() != target) or asked != mp.vehicles_on or room_id != mp.my_id or not mp.can_start():
			if invading: invasion.restore_bots()
			loading_match = false
			if screen.page == "loading": screen.open("play")
			return
		if MapCatalog.VAULT.has(target):
			prepared_vault = Vault.prepare(target)
			if not prepared_vault:
				loading_match = false
				if invading: invasion.restore_bots()
				screen.open("invasion" if invading else "play", "Could not load " + MapCatalog.name_of(target))
				return
		arena_choice = target
		_build_arena()
		mp.refresh()
		mp.respawn_bots.call_deferred()
		await get_tree().physics_frame
		await get_tree().process_frame
		if is_instance_valid(sky_world) and sky_world.has_method("views") and DisplayServer.get_name() != "headless":
			warming = true
			await WarmUp.look(self)
			warming = false
	if mp.zombie: mp.refresh()
	# Reapply the room setting even on a replay that reuses the arena.
	if not racing and MapCatalog.is_arena(target):
		grapple_unlocked = mp.park_grapple and bool(arena_info.get("grapple", true))
		_release_grapple()
	if target == MapCatalog.JURASSIC:
		mp.refresh()
	if setup and mp.connected() and mp.authority():
		if target == MapCatalog.JURASSIC:
			mp.match_id += 1
			mp.reset_scores()
			mp.begin_match()
		mp.send({"t": "arena", "a": target, "cv": MapCatalog.VERSION, "iv": mp.room_mode(), "df": mp.difficulty})
	screen.pending_map = -1
	flyover.set_active(false)
	for crowd in get_tree().get_nodes_in_group("civilians"):
		crowd.reset()
	_clear_retro()
	settings.apply_graphics()
	_refresh_retro()
	if WarmUp.needed(self):
		warming = true
		AudioServer.set_bus_mute(0, true)
		game_state = "playing"
		screen.visible = false
		var warm_start := Time.get_ticks_msec()
		await WarmUp.map(self)
		if BuildClock.on: print("WARM ", Time.get_ticks_msec() - warm_start)
		warming = false
		AudioServer.set_bus_mute(0, false)
		mp.refresh()
		mp.respawn_bots.call_deferred()
	_clear_impact_effects()
	notice_time = 0.0
	notice_label.text = ""
	if not mp.connected():
		mp.reset_scores()
		mp.begin_match()
	elif mp.authority() and mp.match_over:
		# A host starting from the menu after a finished match starts everyone's next one.
		mp.restart_match()
	hud_ui.reset_round()
	_reset_vehicles()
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
	var warm_light_start := Time.get_ticks_msec()
	await _warm_flashlight()
	if BuildClock.on: print("FLASH WARM ", Time.get_ticks_msec() - warm_light_start)

	fire_wait = 0.0
	rocket_wait = 0.0
	flak_wait = 0.0
	sniper_wait = 0.0
	laser_wait = 0.0
	player_jump_cooldown = 0.0

	refresh_pickups()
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
	loading_match = false
	mp.after_start()
	if racing:
		race.begin()
	elif invading:
		invasion.difficulty = mp.difficulty if mp.connected() else 0
		invasion.begin()
	elif mp.zombie:
		zombie.begin()
	_update_hud()

func _fire() -> void:
	if switch_state != SwitchState.NONE:
		return
	if fire_wait > 0.0:
		return
	fire_wait = 0.22 * _fire_rate()
	_share_shot(0)
	_rifle_shot()

func _rifle_shot() -> void:
	_play_cue("rifle")
	_trigger_weapon_recoil(0)
	rifle_heat = minf(1.0, rifle_heat + 0.30)
	# A small punch of the view, which the stance code eases back. Aim does not move.
	if not warming:
		camera.fov += 1.4

	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + -camera.global_transform.basis.z * 120.0)
	query.exclude = own_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var muzzle_pos := _get_rifle_muzzle_pos()
	
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.position
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP)
		_spawn_tracer_beam(muzzle_pos, hit_pos, STARTER_PISTOL)
		if not STARTER_PISTOL:
			arms.flash(hit_pos, (muzzle_pos - hit_pos).normalized(), Guns.ION * 0.8)
		# A creature bleeds (sky/critters.gd); sparks and bullet holes are for hard things.
		if arena_choice >= SKY and hit.collider is CharacterBody3D and hit.collider.collision_layer == 8 and is_instance_valid(sky_world):
			sky_world.splash(hit_pos, 1.0)
			_update_hud()
			return
		_impact_effect(hit_pos, false, hit_normal)
		if _is_enemy(hit.collider):
			_damage_enemy(hit.collider, RIFLE_DAMAGE, hit_pos, true)
			_trigger_hitmarker()
			_arena_notice("HIT", 1.35, 1)
		elif mp.id_of(hit.collider) == 0:
			_place_impact_mark(hit, false)
			_play_cue_3d("impact", hit_pos)
	else:
		var end_pos := from + -camera.global_transform.basis.z * 120.0
		_spawn_tracer_beam(muzzle_pos, end_pos, STARTER_PISTOL)
		
	_update_hud()

func _fire_sniper() -> void:
	if switch_state != SwitchState.NONE or sniper_wait > 0.0 or not (owned[3] or warming):
		return
	sniper_wait = SNIPER_WAIT * _fire_rate()
	_share_shot(4)  # 3 on the wire is a bot's bolt
	_play_cue("sniper")
	get_tree().create_timer(sniper_wait * 0.55).timeout.connect(func():
		if game_state == "playing" and selected_weapon == 3:
			_play_cue("sniper_bolt"))
	_trigger_weapon_recoil(3)
	var from := camera.global_position
	var basis := camera.global_transform.basis
	var forward := -basis.z
	# From the hip it wanders.
	if aim_blend < 0.9:
		forward = (forward + basis.x * randf_range(-0.035, 0.035) + basis.y * randf_range(-0.035, 0.035)).normalized()
	var muzzle := from + basis * Vector3(0.2 * (1.0 - aim_blend), -0.18, -0.9)
	_spend(3)
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * SNIPER_RANGE)
	query.exclude = own_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * SNIPER_RANGE if hit.is_empty() else hit.position
	_spawn_sniper_trail(muzzle, end)
	if not hit.is_empty():
		_impact_effect(end, false, hit.normal)
		if _is_enemy(hit.collider):
			_damage_enemy(hit.collider, SNIPER_DAMAGE, end, true)
			_trigger_hitmarker()
			_arena_notice("SNIPED", 1.35, 1)
		elif mp.id_of(hit.collider) == 0:
			_place_impact_mark(hit, true)
			_play_cue_3d("impact", end)
	_update_hud()

# ---------------------------------------------------------------- the laser

# A violet line that hangs in the air, so others can see where you are.
func _spawn_sniper_trail(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.15:
		return
	if not sniper_beam_mat:
		sniper_beam_mat = StandardMaterial3D.new()
		sniper_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sniper_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sniper_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sniper_beam_mat.albedo_color = Color(0.8, 0.25, 1.0, 0.9)
	var beam := MeshInstance3D.new()
	beam.name = "IonTracerBeam"
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.07, length)
	beam.mesh = box
	var material: StandardMaterial3D = sniper_beam_mat.duplicate()
	beam.material_override = material
	add_child(beam)
	beam.global_position = (from + to) * 0.5
	beam.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	var tween := create_tween().bind_node(beam)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.tween_callback(beam.queue_free)

func _update_scope() -> void:
	scoped = game_state == "playing" and selected_weapon == 3 and switch_state == SwitchState.NONE and aim_blend > 0.7
	if is_instance_valid(scope_overlay):
		scope_overlay.visible = scoped
	if scoped and is_instance_valid(viewmodel_container):
		viewmodel_container.visible = false

func _draw_scope() -> void:
	var middle := scope_overlay.size * 0.5
	var radius := scope_overlay.size.y * 0.42
	var outer := scope_overlay.size.length() * 0.5 + 2.0
	scope_overlay.draw_arc(middle, (radius + outer) * 0.5, 0.0, TAU, 96, Color(0, 0, 0, 0.96), outer - radius)
	scope_overlay.draw_arc(middle, radius, 0.0, TAU, 96, Color(0.75, 0.2, 1.0, 0.8), 3.0)
	for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		scope_overlay.draw_line(middle + side * 22.0, middle + side * radius, Color(0, 0, 0, 0.9), 2.0)

# ---------------------------------------------------------------- where you will land

func _build_landing_marker() -> void:
	var width := 128
	var image := Image.create(width, width, false, Image.FORMAT_RGBA8)
	for x in width:
		for y in width:
			var r := Vector2(x + 0.5 - width * 0.5, y + 0.5 - width * 0.5).length() / (width * 0.5)
			var color := Color(0, 0, 0, 0)
			if r < 0.1:
				color = Color(0.72, 1.0, 0.25, 0.95)
			elif r < 0.66:
				color = Color(0.0, 0.0, 0.0, 0.62)
			elif r < 0.84:
				color = Color(0.72, 1.0, 0.25, 1.0)   # acid ring
			elif r < 0.98:
				color = Color(0.0, 0.0, 0.0, 0.85)    # dark edge, for pale floors
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.disable_fog = true
	material.render_priority = 2
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = material
	landing_marker = MeshInstance3D.new()
	landing_marker.name = "LandingMarker"
	landing_marker.mesh = plane
	landing_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	landing_marker.visible = false
	add_child(landing_marker)

func _update_landing_marker() -> void:
	# Left alone while warming up, which shows it once to build its shader.
	if warming or not is_instance_valid(landing_marker):
		return
	landing_marker.visible = false
	if game_state != "playing" or player.is_on_floor():
		return
	var feet := player.global_position
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.2, feet + Vector3.DOWN * 400.0)
	query.exclude = mp.bodies().map(func(body): return body.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var height: float = feet.y - hit.position.y
	var strength := clampf((height - 0.3) / 1.2, 0.0, 1.0)
	if strength <= 0.0:
		return
	var up: Vector3 = hit.normal
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var wide := clampf(1.1 + height * 0.035, 1.1, 4.0)
	landing_marker.global_transform = Transform3D(Basis(side * wide, up, side.cross(up) * wide), hit.position + up * 0.04)
	(landing_marker.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = strength
	landing_marker.visible = true

func _share_shot(weapon: int) -> void:
	zombie.report_noise(player.position,90.)
	if arena_info.has("traffic"): arena_info.traffic.panic(player.position)
	if arena_info.has("wildlife"): arena_info.wildlife.noise(player.position)
	if mp.connected():
		var from := camera.global_position - Vector3.UP * 0.25
		var forward := -camera.global_transform.basis.z
		mp.send({"t": "fx", "w": weapon, "o": [from.x, from.y, from.z], "d": [forward.x, forward.y, forward.z]})

# Only the look and sound: the player who fired decides what was hit.
func _remote_shot(weapon: int, from: Vector3, direction: Vector3, sender: int = 0) -> void:
	zombie.report_noise(from,90.)
	if arena_info.has("traffic"): arena_info.traffic.panic(from)
	if arena_info.has("wildlife"): arena_info.wildlife.noise(from)
	if game_state != "playing" or direction.length_squared() < 0.01:
		return
	var forward := direction.normalized()
	if weapon >= Extras.ALT_REMOTE:
		_remote_alt_shot(weapon - Extras.ALT_REMOTE, from, forward, sender)
		return
	if weapon == 27:   # a bot's flame
		shot_art.flame("bot%d" % sender, from, forward)
		return
	if weapon >= Extras.REMOTE:
		extras.remote(weapon, from, forward)
		return
	if weapon == Energy.WIRE_PULSE:
		arms.remote_pulse(from, forward)
		return
	if weapon == Energy.WIRE_BEAM or weapon == Energy.WIRE_OVERLOAD:
		arms.remote_beam(sender, from, forward, weapon == Energy.WIRE_OVERLOAD)
		return
	if weapon == 3:
		_remote_bolt(from, forward)
		return
	if weapon == 4:
		var shot := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * SNIPER_RANGE)
		var struck := get_world_3d().direct_space_state.intersect_ray(shot)
		var far: Vector3 = from + forward * SNIPER_RANGE if struck.is_empty() else struck.position
		_play_cue_3d("sniper", from)
		_spawn_sniper_trail(from + forward * 0.8, far)
		if not struck.is_empty():
			_spawn_impact_sparks(far, struck.normal, false)
		return
	var reach := 14.0 if weapon == 2 else 120.0
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * reach)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * reach if hit.is_empty() else hit.position
	_play_cue_3d(["rifle", "rocket", "flak"][clampi(weapon, 0, 2)], from)
	if weapon == 1:
		var rocket: Node3D = shot_art.rocket(false)
		add_child(rocket)
		rocket.position = from + forward * 0.9
		rocket.look_at(rocket.position + forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)
		var flight := create_tween().bind_node(rocket)
		remote_rockets.append({"node": rocket, "tween": flight, "owner": sender})
		flight.tween_property(rocket, "position", end, from.distance_to(end) / 24.0)
		flight.tween_callback(func():
			_impact_effect(end, true, Vector3.UP, false)
			_play_cue_3d("blast", end)
			rocket.queue_free())
		return
	_spawn_tracer_beam(from + forward * 0.8, end)
	if not hit.is_empty():
		_spawn_impact_sparks(end, hit.get("normal", Vector3.UP), false)

# Someone else's alternate fire: look and sound only, as with primary fire.
func _remote_alt_shot(ak: int, from: Vector3, forward: Vector3, sender: int) -> void:
	if ak >= Extras.FIRST:
		extras.remote_alt(ak, from, forward, sender)
		return
	if ak == 1:
		# Airburst detonation: blow the oldest of their tracked rockets where it hangs.
		for i in range(remote_rockets.size() - 1, -1, -1):
			var rr: Dictionary = remote_rockets[i]
			if is_instance_valid(rr.get("node")) and int(rr.get("owner", -1)) == sender:
				if rr.get("tween") != null and rr.tween is Tween and rr.tween.is_valid():
					rr.tween.kill()
				var at: Vector3 = rr.node.global_position
				rr.node.queue_free()
				remote_rockets.remove_at(i)
				_impact_effect(at, true, Vector3.UP, false)
				_play_cue_3d("blast", at)
				return
		_play_cue_3d("rocket", from)
		_spawn_tracer_beam(from + forward * 0.8, from + forward * 14.0)
		return
	if ak == 4:
		var shot := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * LASER_RANGE * 1.35)
		var struck := get_world_3d().direct_space_state.intersect_ray(shot)
		var far: Vector3 = from + forward * LASER_RANGE * 1.35 if struck.is_empty() else struck.position
		_play_cue_3d("laser", from)
		_spawn_tracer_beam(from + forward * 0.8, far, false, Energy.AMBER)
		if not struck.is_empty():
			arms.flash(far, struck.get("normal", Vector3.UP), Energy.AMBER)
		return
	# Rifle burst and flak slug: a tracer picture.
	var reach := 120.0
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * reach)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * reach if hit.is_empty() else hit.position
	_play_cue_3d("flak" if ak == 2 else "rifle", from)
	_spawn_tracer_beam(from + forward * 0.8, end)
	if not hit.is_empty():
		_spawn_impact_sparks(end, hit.get("normal", Vector3.UP), false)

func _fire_rocket(alt: bool = false) -> void:
	if switch_state != SwitchState.NONE and not queued_rocket_fire:
		return
	if rocket_wait > 0.0 or not (owned[1] or warming):
		return
	rocket_wait = (1.25 if alt else 0.85) * _fire_rate()
	_share_shot(Extras.ALT_REMOTE + 1 if alt else 1)
	_play_cue("rocket")
	launcher_heat = minf(1.0, launcher_heat + 0.65)
	selected_weapon = 1
	_switch_weapon_model(1)
	_trigger_weapon_recoil(1)
	_spend(1, 2 if alt else 1)

	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var spawn_pos := origin + forward * 0.85
	var spawn_query := PhysicsRayQueryParameters3D.create(origin, spawn_pos)
	spawn_query.exclude = own_rids()
	var spawn_hit := get_world_3d().direct_space_state.intersect_ray(spawn_query)
	if not spawn_hit.is_empty():
		_resolve_rocket_impact(spawn_hit.position, spawn_hit, null, 6.0 if alt else ROCKET_RADIUS, 95 if alt else ROCKET_DAMAGE)
		_update_hud()
		return

	var body: Node3D = shot_art.rocket(alt)
	body.position = spawn_pos
	add_child(body)
	body.look_at(spawn_pos + forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)

	projectiles.append({
		"node": body,
		"velocity": forward * (36.0 if alt else 24.0),
		"life": 1.4 if alt else 2.5,
		"alt": alt,
		"radius": 6.0 if alt else ROCKET_RADIUS,
		"damage": 95 if alt else ROCKET_DAMAGE,
		"last_exhaust": spawn_pos
	})
	_arena_notice("LAUNCHER FIRED", 2.0, 2)
	_update_hud()

func _build_flak_pool() -> void:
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
		var shard: Node3D = shot_art.shard()
		shard.name = "PooledFlakShard"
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
	if switch_state != SwitchState.NONE or flak_wait > 0.0 or not (owned[2] or warming):
		return
	flak_wait = 0.8 * _fire_rate()
	flak_heat = minf(1.0, flak_heat + 0.8)
	_play_cue("flak")
	_share_shot(2)
	_trigger_weapon_recoil(2)
	_spend(2)
	var origin := camera.global_position
	var basis := camera.global_transform.basis
	shot_art.blast(_viewmodel_muzzle(viewmodel_flak, 2), -basis.z, true)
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
		pellet.global_position = origin + direction * 0.8
		pellet.scale = Vector3.ONE * randf_range(0.8, 1.35)
		pellet.look_at(origin + direction * 2.0, Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT)
		pellet.visible = true
		flak_pellets.append({"node": pellet, "velocity": direction * 34.0, "life": 1.8, "bounces": 0, "origin": origin, "distance": 0.0, "burst": burst})
	_update_hud()

func _update_flak_pellets(delta: float) -> void:
	if flak_pellets.is_empty():
		return
	# Share exclusions across this frame's shards. Only fresh shots skip the shooter.
	var allies := []
	for id in mp.fighters():
		if id != mp.me() and not mp.hostile(mp.me(), id):
			allies.append(mp.body_of(id).get_rid())
	var fresh := own_rids()
	fresh.append_array(allies)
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
		query.exclude = fresh if data.bounces == 0 else allies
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
			if hit.collider == player:
				_player_damage(5, pos, false, mp.me())
				remove = true
			elif _is_enemy(hit.collider):
				var damage := maxi(24, roundi(82.0 - 0.18 * float(data.distance))) if data.get("slug", false) else maxi(2, roundi(9.0 - 0.35 * float(data.distance)))
				_damage_enemy(hit.collider, damage, pos, false, not bot_feedback)
				bot_feedback = true
				var burst: Dictionary = data.burst
				if not burst.hitmarker:
					burst.hitmarker = true
					_trigger_hitmarker()
				remove = true
			elif data.bounces < 3:
				data.bounces += 1
				data.velocity = velocity.bounce(normal) * 0.78
				pellet.global_position = pos + normal * 0.04
			else:
				remove = true
		else:
			pellet.global_position = finish
		var heading: Vector3 = data.velocity.normalized()
		if heading != Vector3.ZERO and not remove:
			pellet.look_at(pellet.global_position + heading, Vector3.UP if absf(heading.y) < 0.98 else Vector3.RIGHT)
			pellet.get_node("Chip").rotate_z(delta * 23.0)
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
		viewmodel_recoil_pos = Vector3(randf_range(-0.012, 0.016), 0.024, 0.1)
		viewmodel_recoil_rot = 0.14
		Guns.cycle(viewmodel_rifle, false)
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_color = ArenaBuilder.CYAN
			viewmodel_flash_light.light_energy = 2.8
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = true
			rifle_muzzle_flash_geo.rotation.z = randf() * TAU
			rifle_muzzle_flash_geo.scale = Vector3.ONE * randf_range(0.9, 1.25)
		if is_instance_valid(launcher_muzzle_flash_geo):
			launcher_muzzle_flash_geo.visible = false
	elif kind == 4:
		viewmodel_recoil_pos = Vector3(randf_range(-0.008, 0.008), 0.012, 0.07)
		viewmodel_recoil_rot = 0.08
		Guns.cycle(viewmodel_laser, false)
		if is_instance_valid(viewmodel_flash_light):
			viewmodel_flash_light.light_color = Energy.AMBER
			viewmodel_flash_light.light_energy = 2.4
		if is_instance_valid(rifle_muzzle_flash_geo):
			rifle_muzzle_flash_geo.visible = false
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
	elif kind == 3:
		viewmodel_recoil_pos = Vector3(0.015, 0.05, 0.2)
		viewmodel_recoil_rot = 0.26
		viewmodel_flash_light.light_color = Color(0.8, 0.3, 1.0)
		viewmodel_flash_light.light_energy = 3.6
		rifle_muzzle_flash_geo.visible = false
		launcher_muzzle_flash_geo.visible = false
		sniper_muzzle_flash_geo.visible = true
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
		if is_instance_valid(sniper_muzzle_flash_geo):
			sniper_muzzle_flash_geo.visible = false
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
		query.exclude = own_rids()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		data.life -= delta

		if not hit.is_empty() or data.life <= 0:
			var impact: Vector3 = finish if hit.is_empty() else hit.position
			_resolve_rocket_impact(impact, hit, node, float(data.get("radius", ROCKET_RADIUS)), int(data.get("damage", ROCKET_DAMAGE)))
			node.queue_free()
			projectiles.remove_at(i)
			if game_state != "playing":
				break
		else:
			node.global_position = finish
			projectiles[i] = data

func _resolve_rocket_impact(impact: Vector3, hit: Dictionary, projectile: Node3D, radius: float = ROCKET_RADIUS, damage: int = ROCKET_DAMAGE) -> void:
	if zombie.active: zombie.splash(impact,radius,damage)
	if arena_info.has("traffic"): arena_info.traffic.panic(impact)
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	_impact_effect(impact, true, normal)
	_place_impact_mark(hit, true)
	_play_cue_3d("blast", impact)
	var player_target := player.global_position + Vector3.UP * 0.8
	var direct_target: Object = hit.get("collider") if not hit.is_empty() else null

	# Full damage on a direct hit, falling to 30% at the edge of the blast, like the grenadier.
	riding.splash(impact, radius, damage, mp.me())
	for crowd in get_tree().get_nodes_in_group("civilians"):
		crowd.splash(impact, radius, damage)
	invasion.splash(impact, radius, damage)
	if arena_info.has("wildlife"):
		arena_info.wildlife.splash(impact, radius, damage, direct_target)
	for enemy in _enemies():
		var target: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var d := impact.distance_to(target)
		if direct_target == enemy:
			_damage_enemy(enemy, damage, impact, true)
			_trigger_hitmarker()
		elif d < radius:
			if _blast_exposed(impact, target, enemy, normal):
				_damage_enemy(enemy, int(damage * (1.0 - 0.7 * d / radius)), impact, true)
				_trigger_hitmarker()
			else:
				_trigger_shield_hit(impact, target)

	if game_state != "playing":
		if is_instance_valid(projectile):
			projectile.queue_free()
		return

	# Your own blast costs you 35% of it, less the further you are, as with the other explosives.
	var near := 0.0 if direct_target == player else impact.distance_to(player_target)
	if near < radius:
		if direct_target == player or _blast_exposed(impact, player_target, player, normal):
			_player_damage(int(damage * 0.35 * (1.0 - near / radius)), impact, true)
		else:
			_trigger_shield_hit(impact, player_target)
	_arena_notice("BLAST IMPACT", 2.0, 2)

# Complete Bot Tier Traversal, Combat, and Fallback Behaviors
# Procedural Animation Blending Rig Driver
# Dodgeable Rival Projectile Spawning (28 m/s, 2.5s life)
# Frame-by-Frame Raycast Sweep for Rival Projectiles
func _update_bot_projectiles(delta: float) -> void:
	for i in range(bot_projectiles.size() - 1, -1, -1):
		if game_state == "finished":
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
		var shooter := int(data.get("owner", 0))
		var skip := []
		for id in mp.fighters():
			if shooter == 0 or id == shooter or not mp.hostile(shooter, id):
				skip.append(mp.body_of(id).get_rid())
		# A bot shooting from a vehicle does not hit the vehicle it sits in.
		if shooter != 0 and riding.active():
			var seat: Array = riding.manager.seat_of(shooter)
			if not seat.is_empty() and riding.manager.by_id(seat[0]):
				skip.append(riding.manager.by_id(seat[0]).get_rid())
		query.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		data.life -= delta

		if not hit.is_empty() or data.life <= 0.0:
			if not hit.is_empty():
				var impact: Vector3 = hit.position
				var normal: Vector3 = hit.get("normal", Vector3.UP)
				_spawn_impact_sparks(impact, normal, false)
				if data.get("shrink", false) and not data.get("visual", false):
					shrinking.hit(shooter, hit.collider)
				if not data.get("visual", false) and (mp.id_of(hit.collider) != 0 or Riding.is_vehicle(hit.collider) or hit.collider.has_method("civilian_hurt")):
					mp.hurt(shooter, hit.collider, int(data.get("damage", 14)), impact, true, true, _is_headshot(hit.collider, impact))
				else:
					_play_cue_3d("impact", impact)
			bolt.queue_free()
			bot_projectiles.remove_at(i)
		else:
			bolt.global_position = finish
			bot_projectiles[i] = data


# A bot shot seen from another player's machine: it looks the same but cannot hurt.
func _remote_bolt(from: Vector3, forward: Vector3) -> void:
	var bolt := Node3D.new()
	bolt.name = "BotPlasmaBolt"
	if not shot_art.dress_bot_shot(bolt, remote_bolt_gun):
		ArenaBuilder.add_detail(bolt, "Bolt", Vector3.ZERO, Vector3(0.1, 0.1, 0.42), ArenaBuilder.palette_material("amber"))
	add_child(bolt)
	bolt.global_position = from
	bolt.look_at(from + forward, Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT)
	bot_projectiles.append({"node": bolt, "velocity": forward * 30.0, "life": 2.0, "origin": from, "owner": 0, "visual": true})
	_play_cue_3d("bot_plasma", from)

# The computer rival when playing alone, otherwise the other players.
# Everyone you are allowed to hurt.
func _enemies() -> Array:
	return mp.enemies_of(mp.me())

# The same and everything else that bites: the dead, the swarm (aliens and hogs), hellhogs and the
# island's animals. For weapons that look for bodies near them; blasts reach the swarms through their
# own splash instead.
func _foes() -> Array:
	var list := _enemies()
	if zombie.active:
		for z in zombie.actors.values():
			if is_instance_valid(z) and z.alive: list.append(z)
	if invasion.active:
		for alien in invasion.aliens:
			if is_instance_valid(alien) and alien.alive: list.append(alien)
	for hog in hellhogs.hogs:
		if is_instance_valid(hog.body): list.append(hog.body)
	if arena_info.has("wildlife"):
		for animal in arena_info.wildlife.animals:
			if animal.alive: list.append(animal)
	return list

func _is_enemy(body) -> bool:
	if body != null and body is Node3D and body.get_meta("hellhog", false):
		return true
	if body != null and body.has_method("civilian_hurt"):
		return body.alive
	if Riding.is_vehicle(body):
		return body.alive and riding.hostile_to(body, mp.me())
	var id: int = mp.id_of(body)
	return id != 0 and mp.hostile(mp.me(), id)

# The head zone of a fighter body: the top of its capsule minus one head's
# worth. Reads the real collision shape, so a crouched player's zone rides
# down with the capsule.
func head_line(body: Node3D) -> float:
	var top := 1.8
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			var capsule: CapsuleShape3D = child.shape
			top = child.position.y + capsule.height * 0.5
			break
	return top - minf(0.38, (top) * 0.25)

# A shot that struck a fighter's head zone. `point` is where the shot landed.
func _is_headshot(body, point: Vector3) -> bool:
	if body == null or not (body is Node3D) or body.has_meta("prop") or (mp.id_of(body) == 0 and not body.has_method("civilian_hurt")):
		return false
	return point.y - body.global_position.y > head_line(body)

# The match has ended or the game has left the arena entirely.
func match_state_over() -> bool:
	return mp.match_over or not (game_state == "playing" or game_state == "paused")

# Solid ground under a point for the hellhogs to come out of the dirt on.
func walkable_floor(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 6.0, point + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.position.y < void_y:
		return false
	return hit.position.distance_to(point) < 90.0

# Three headshot kills in a row: the fighter is granted THE SKULL.
func grant_skull(id: int) -> void:
	mp.skull_holder = id
	skull.holder = id
	skull.drop_at = Vector3.INF
	if id == mp.me():
		skull_taken(id)

# A held skull reaches the ground with its owner.
func drop_skull(pos: Vector3) -> void:
	skull.holder = 0
	skull.drop_at = pos
	skull.drop_cooldown = 1.5
	announcer.play_slug("skull_dropped")
	_play_cue_3d("skull_drop", pos)

func skull_taken(id: int) -> void:
	skull.holder = id
	skull.drop_at = Vector3.INF
	skull.drop_cooldown = 0.0
	announcer.play_slug("skull_taken")
	_play_cue("skull_take")
	if id == mp.me():
		_feedback("THE SKULL — YOUR HEADSHOTS BITE HARDER", 4.0, 3)

# A fighter walks over the fallen skull and claims it.
func claim_skull(id: int, share: bool) -> void:
	mp.skull_holder = id
	if share:
		mp.send({"t": "skull", "id": id})
	skull_taken(id)

func reset_skull() -> void:
	skull.holder = 0
	skull.drop_at = Vector3.INF
	skull.drop_cooldown = 0.0

# Down and out of the fight for now, in an invasion or an outbreak: no shooting, no driving, no picking up.
func laid_low() -> bool:
	return (invasion.active and invasion.down) or (zombie.active and zombie.down)

func _damage_enemy(body, amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, visual_feedback: bool = true) -> void:
	mp.hurt(mp.me(), body, amount, origin, directional, visual_feedback, _is_headshot(body, origin))

func _player_damage(amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, attacker: int = 0, head: bool = false) -> void:
	if amount > 0 and console and console.god_on():
		return
	if race.active:
		return   # only the car takes damage
	if laid_low():
		return
	# Spawn protection is the player's own, wherever the bite came from (aliens hit as attacker 0).
	if invasion.active and invasion.grace > 0.0 and attacker == 0:
		return
	if zombie.active and zombie.grace > 0.0 and attacker == 0:
		return
	if amount > 0 and shrinking.is_small(mp.me()):
		amount = ceili(amount * 1.5)
	health -= amount
	if amount > 0:
		settings.rumble(0.3, clampf(amount / 40.0, 0.2, 1.0), 0.25)
	if sky_world and amount > 0:
		sky_world.depths.unharmed = false
	# Keep the local damage sting, layered with a directional hull-impact cue from the source.
	_play_cue("damage")
	if directional:
		_play_cue_3d("impact", origin)
	if amount > 0 and is_instance_valid(hud_ui):
		# Hitscan and bot bolts report the wound, not the muzzle. Freeze the
		# bearing now so a moving attacker cannot be tracked through cover.
		var source := origin
		if attacker != 0 and attacker != mp.me():
			var shooter = mp.body_of(attacker)
			if is_instance_valid(shooter):
				source = shooter.global_position
		hud_ui.took_damage(amount, source - player.global_position if directional else Vector3.ZERO)

	if health <= 0:
		var was_paused := game_state == "paused"
		var fell_at := player.global_position
		_spawn_elimination_burst(player.global_position, false)
		_play_cue("elimination")
		if invasion.active:
			# No instant respawn here: the Invasion keeps you down for its count.
			invasion.player_fell(fell_at)
			_update_hud()
			return
		if zombie.active and zombie.fall():
			_update_hud()
			return
		_restore_player_spawn()
		_feedback("ELIMINATED — RESPAWNED", 1.2, 3)
		mp.died(mp.me(), attacker, head, fell_at)
		# Dying with the menu open leaves it open.
		if was_paused and game_state == "playing":
			game_state = "paused"
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud()

func _restore_player_spawn() -> void:
	_leave_city_vehicle()
	riding.leave_now()
	shrinking.clear(mp.me())
	burning.clear(mp.me())
	player.position = mp.spawn_point(mp.me())
	if invasion.active:
		player.position = invasion.safer_spawn(player.position)
	_refill()
	player.velocity = Vector3.ZERO
	_reset_player_jump()
	# Godot's forward direction is -Z; point horizontally at the arena center.
	var toward_center := -player.position
	if arena_choice >= SKY and is_instance_valid(sky_world):
		sky_world.stop_ride()
		# The fall rule measures from the highest point since you last stood: a start far below the
		# last world you were in (the city behind the menu) is not a fall.
		sky_world.peak = player.position.y
		sky_world.dropping = false
		toward_center = sky_world.look_point() - player.position
	player.rotation = Vector3(0, atan2(-toward_center.x, -toward_center.z), 0)
	camera.rotation = Vector3.ZERO
	camera.make_current()
	game_state = "playing"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# The Compatibility renderer builds the lit shader variants the first time a spot light is in
# view: a ~150 ms hitch on the cold press of F, and every press after it cheap. A spot at the
# spawn only sees its courtyard, so instead show one small box per way the scene's materials
# are drawn, out in empty sky with the torch on, while the loading page covers the screen.
# Targeted on purpose: the browser's WarmUp rebuilds the whole arena and is not wanted here.
func _warm_flashlight() -> void:
	if flashlight == null or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	warming = true
	var kept := camera.transform
	flashlight.visible = false
	# Cover the real draw variants at spawn, including imported multi-surface meshes.
	if MapCatalog.VAULT.has(arena_choice) or arena_choice in [MapCatalog.VICE_DISTRICT, MapCatalog.METRO]:
		flashlight.visible = true
		for i in 3: await get_tree().process_frame
		var live := arena_root.get_node_or_null("Vault/Live")
		if live and live.has_method("light_probe"):
			camera.global_transform = live.light_probe()
			for i in 2: await RenderingServer.frame_post_draw
			camera.transform = kept
		flashlight.visible = false
		await get_tree().process_frame
		warming = false
		return
	# Only the camera moves (the torch is its child); the player never leaves the spawn.
	camera.global_position = Vector3(0, 3000, 0)
	camera.global_rotation = Vector3.ZERO
	var materials: Array = []
	_warm_materials(self, {}, materials)
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.22, 0.22)
	var table := Node3D.new()
	add_child(table)
	var eye := camera.global_transform
	for i in materials.size():
		var piece := MeshInstance3D.new()
		piece.mesh = box
		piece.material_override = materials[i]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var col := i % 16
		var row := (i / 16) % 12
		piece.position = eye.origin - eye.basis.z * 4.0 + eye.basis.x * (col - 7.5) * 0.27 + eye.basis.y * (row - 5.5) * 0.27
		table.add_child(piece)
	flashlight.visible = true
	for i in 3:
		await get_tree().process_frame
	flashlight.visible = false
	await get_tree().process_frame
	table.queue_free()
	await get_tree().process_frame
	camera.transform = kept
	warming = false

# One material per distinct way of drawing (shader code, or a BaseMaterial3D's switches and
# texture slots; colours and amounts share a variant), from every visible mesh in the scene.
func _warm_materials(node: Node, seen: Dictionary, out: Array) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var mats: Array = []
		if node.material_override != null:
			mats.append(node.material_override)
		else:
			for i in node.mesh.get_surface_count():
				var own: Material = node.get_surface_override_material(i)
				mats.append(own if own != null else node.mesh.surface_get_material(i))
		for material in mats:
			if material == null:
				continue
			var key = null
			if material is ShaderMaterial and material.shader != null:
				key = material.shader.code.hash()
			elif material is BaseMaterial3D:
				key = str(WarmUp._way(material))
			else:
				continue
			if not seen.has(key):
				seen[key] = true
				out.append(material)
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		var mesh: Mesh = node.multimesh.mesh
		for i in mesh.get_surface_count():
			var material: Material = node.material_override if node.material_override != null else mesh.surface_get_material(i)
			if material == null:
				continue
			var key = null
			if material is ShaderMaterial and material.shader != null:
				key = material.shader.code.hash()
			elif material is BaseMaterial3D:
				key = str(WarmUp._way(material))
			if key != null and not seen.has(key):
				seen[key] = true
				out.append(material)
	for child in node.get_children():
		if child.name == "WarmFlashlightTable":
			continue
		_warm_materials(child, seen, out)

func _refill() -> void:
	health = 100
	energy = 100.0
	exhausted = false
	boost_time = 0.0
	mayhem_time = 0.0
	fury_time = 0.0
	leap_time = 0.0
	_reset_weapons()

# You come back with the rifle and nothing else.
func _reset_weapons() -> void:
	arms.reset()
	shot_art.reset()
	_set_portal_module(false)
	if mp:
		portals.drop_mine()
	if is_instance_valid(portal_tip):
		portal_tip.material_override = Portals._paint(0, true)
	# Sized from the names, so a new gun cannot be left out.
	owned.resize(WEAPON_NAMES.size())
	owned.fill(false)
	owned[0] = true
	ammo.resize(WEAPON_NAMES.size())
	ammo.fill(0)
	ammo[0] = -1
	ammo[PORTAL_GUN] = -1
	if invasion.active:
		# The Invasion arms you for the swarm: the glaive and the laser beside the rifle,
		# both on the arena's unlimited supply.
		for kind in ["glaive", "laser"]:
			var index: int = WEAPON_KINDS[kind]
			owned[index] = true
			ammo[index] = -1
	extras.reset()
	selected_weapon = 0
	target_weapon = 0
	switch_state = SwitchState.NONE
	switch_timer = 0.0
	_cancel_weapon_actions()
	for rr in remote_rockets:
		if is_instance_valid(rr.get("node")):
			rr.node.queue_free()
	remote_rockets.clear()
	vm_switch_offset_y = 0.0
	vm_switch_rot_x = 0.0
	_switch_weapon_model(0)

func _cancel_weapon_actions() -> void:
	queued_rocket_fire = false
	laser_charge = 0.0
	aim_toggled = false
	aiming = false
	rifle_burst_left = 0
	rifle_burst_t = 0.0
	if is_instance_valid(charge_orb):
		charge_orb.visible = false

func _cycle_weapon(from: int, step: int) -> void:
	var count := WEAPON_NAMES.size()
	for i in range(1, count):
		var next := posmod(from + step * i, count)
		if owned[next]:
			_request_weapon_switch(next)
			return

# False when there was nothing to take.
func give_weapon(kind: int) -> bool:
	# Every gun is unlimited in the arenas and in the city, like the arenas (owner: the city plays as an arena does).
	# In an outbreak they are not: a gun is what is left in it.
	var limited: bool = zombie.active
	var fresh := not owned[kind]
	if not fresh and (not limited or ammo[kind] >= WEAPON_AMMO_MAX[kind]):
		return false
	ammo[kind] = mini(WEAPON_AMMO_MAX[kind], maxi(ammo[kind], 0) + WEAPON_AMMO[kind]) if limited else -1
	owned[kind] = true
	_feedback(WEAPON_NAMES[kind] if fresh else WEAPON_NAMES[kind] + " AMMO", 2.0, 2)
	if fresh and selected_weapon == 0 and switch_state == SwitchState.NONE:
		_request_weapon_switch(kind)
	return true

# An ammo box: half a pickup's worth for every limited gun you hold, up to each one's cap. Left
# where it is when none of them can take any (the rifle, and every gun in an arena, never runs dry).
func give_ammo() -> bool:
	var topped := 0
	for kind in WEAPON_NAMES.size():
		if owned[kind] and ammo[kind] >= 0 and ammo[kind] < WEAPON_AMMO_MAX[kind]:
			ammo[kind] = mini(WEAPON_AMMO_MAX[kind], ammo[kind] + maxi(1, ceili(WEAPON_AMMO[kind] * 0.5)))
			topped += 1
	if topped == 0:
		return false
	_feedback("AMMO +" + str(topped) + (" GUN" if topped == 1 else " GUNS"), 2.0, 2)
	return true

# Takes one round. An empty gun is thrown away.
func _spend(kind: int, rounds: int = 1) -> void:
	if warming or ammo[kind] < 0:
		return
	ammo[kind] = maxi(0, ammo[kind] - rounds)
	if ammo[kind] == 0:
		owned[kind] = false
		_feedback(WEAPON_NAMES[kind] + " EMPTY", 2.0, 2)
		for next in range(WEAPON_NAMES.size() - 1, -1, -1):
			if owned[next]:
				_request_weapon_switch(next)
				return

func _reset_player_jump() -> void:
	if is_instance_valid(hud_ui):
		hud_ui.clear_damage()
	jumps_used = 0
	coyote_left = 0.0
	jump_buffer_left = 0.0
	player_jump_cooldown = 0.0
	_reset_movement()

# Ends the match when a limit is reached. `forced` ends it now (the time limit ran out, or the host
# chose END MATCH). Only the host or a player alone decides; everyone else follows the host's "end".
# With no frag limit, kills never end a match.
func _check_end(forced: bool = false) -> void:
	if arena_choice >= SKY or invasion.active or race.active or not mp.authority() or mp.match_over:
		return
	if zombie.active:
		if not forced and not zombie.lost(): return
	elif mp.surviving():
		if not forced and mp.park_losses < mp.ParkRules.LIVES and mp.match_clock < mp.ParkRules.DURATION:
			return
	elif not forced:
		var limit: int = mp.frag_limit()
		if limit <= 0:
			return
		if mp.teams_mode:
			if mp.team_scores[0] < limit and mp.team_scores[1] < limit:
				return
		elif int(mp.scores.get(_leader(), 0)) < limit:
			return
	if zombie.active: zombie.overrun = zombie.lost()
	mp.end_match()
	_show_result()

# The host (or a player alone) ends the match now, whatever the limits.
func end_match_now() -> void:
	if mp.can_control_match() and (game_state == "playing" or game_state == "paused"):
		_check_end(true)

func _leader() -> int:
	var top := 0
	for id in mp.fighters():
		if top == 0 or int(mp.scores.get(id, 0)) > int(mp.scores.get(top, 0)):
			top = id
	return top

# The result screen, from the scores as they stand (the host's, on a client).
func _show_result() -> void:
	if riding.gore: riding.gore.clear()
	if arena_choice >= SKY:
		return
	_leave_vehicle_now()
	var won := false
	var draw := false
	var summary := ""
	if zombie.active:
		draw = not zombie.overrun
		won = false
		summary = ("OVERRUN ON WAVE %d" % zombie.wave) if zombie.overrun else "OUTBREAK ENDED BY HOST"
		if zombie.county and zombie.overrun: summary = "LOST IN THE COUNTY"
		summary += "    /    %d KILLS    /    %s SURVIVED" % [int(zombie.kills.get(mp.me(), 0)), _clock_text(zombie.elapsed)]
	elif mp.surviving():
		won = mp.park_losses < mp.ParkRules.LIVES and mp.match_clock >= mp.ParkRules.DURATION
		summary = "RESCUE ARRIVED" if won else ("ALL LIVES LOST" if mp.park_losses >= mp.ParkRules.LIVES else "RESCUE CANCELLED")
		summary += "    /    %d / %d DEATHS" % [mp.park_losses, mp.ParkRules.LIVES]
	elif mp.teams_mode:
		draw = mp.team_scores[0] == mp.team_scores[1]
		won = not draw and mp.team_scores[mp.my_team] > mp.team_scores[1 - mp.my_team]
		summary = "NEON GREEN  %d   —   %d  NEON PURPLE" % [mp.team_scores[0], mp.team_scores[1]]
	else:
		var top := _leader()
		var best := int(mp.scores.get(top, 0))
		var tied := 0
		for id in mp.fighters():
			if int(mp.scores.get(id, 0)) == best:
				tied += 1
		draw = tied > 1
		won = not draw and top == mp.me()
		summary = ("DRAW AT %d" % best if draw else "%s WON WITH %d" % [mp.name_of(top), best]) + "   •   YOU GOT %d" % int(mp.scores.get(mp.me(), 0))
	summary += "\n" + _clock_text(mp.match_clock) + " PLAYED"
	game_state = "finished"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_cue("victory" if won else "defeat")
	var heading := "DRAW" if draw else ("VICTORY" if won else "DEFEAT")
	_show_overlay(heading, summary + ("" if mp.can_control_match() else "\nWaiting for the host to start again"))

static func _clock_text(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	return "%d:%02d" % [s / 60, s % 60]

func _update_pickups(delta: float) -> void:
	if race.active:
		# The island's guns and health packs are not part of a race, and the list may be
		# laid out again at any moment as the field fills.
		for node in pickup_nodes:
			node.visible = false
		return
	var phase := Time.get_ticks_msec() * 0.002
	var eye := player.global_position
	for i in range(pickups.size()):
		var data: Dictionary = pickups[i]
		if data.timer > 0.0:
			data.timer -= delta
			if data.timer <= 0.0:
				pickup_nodes[i].visible = true
			pickups[i] = data
			continue

		var item := pickup_nodes[i]
		if not item.visible:
			continue
		var distance_sq := eye.distance_squared_to(item.global_position)
		if distance_sq > 110.0 * 110.0:
			continue
		# The first two children are fixed. Keep labels still so the hunt
		# can restore their original positions. Only the artwork moves.
		var bob := sin(phase + float(i)) * 0.09
		for j in range(2, item.get_child_count()):
			var child := item.get_child(j)
			if child is Label3D or not (child is Node3D):
				continue
			if not child.has_meta("art_origin"):
				child.set_meta("art_origin", child.position)
			var art_origin: Vector3 = child.get_meta("art_origin")
			child.rotation.y += delta * 0.7
			child.position.y = art_origin.y + bob

		if distance_sq < 1.6 * 1.6 and not laid_low():
			if WEAPON_KINDS.has(data.kind):
				if not give_weapon(WEAPON_KINDS[data.kind]):
					continue
			elif data.kind == "portal":
				if has_portal:
					continue
				_set_portal_module(true)
				_request_weapon_switch(PORTAL_GUN)
				_feedback("PORTAL GUN [V]: LEFT CLICK ONE PORTAL, RIGHT CLICK THE OTHER", 4.0, 3)
			elif data.kind == "sigil":
				weapon_power += 0.25
				give_ammo()
				_feedback("AN EYE OPENS ON YOUR WEAPON: DAMAGE +%d%%" % roundi((weapon_power - 1.0) * 100.0), 3.0, 3)
			elif data.kind == "hook":
				grapple_unlocked = true
				_feedback("THE GRAPPLING HOOK", 4.0, 3)
			elif data.kind == "health":
				health = mini(100, health + 40)
				_feedback("HEALTH +40", 2.0, 2)
			elif data.kind == "flak":
				mayhem_time = 10.0
				_feedback("MAYHEM — FIRE EVERYTHING", 2.5, 3)
			elif data.kind == "fury":
				fury_time = 15.0
				_feedback("FURY: DOUBLE DAMAGE", 2.5, 3)
			elif data.kind == "leap":
				leap_time = 20.0
				_feedback("LEAP: HIGHER JUMPS", 2.5, 3)
			elif data.kind == "ammo":
				if not give_ammo():
					continue
			elif data.kind == "energy":
				boost_time = 12.0
				_feedback("UNLIMITED ENERGY", 2.5, 3)
			else:
				push_warning("pickup kind with no effect: " + str(data.kind))
				continue
			
			_take_pickup(i)

func _take_pickup(i: int) -> void:
	var data: Dictionary = pickups[i]
	data.timer = WEAPON_RESPAWN if WEAPON_KINDS.has(data.kind) else (PORTAL_RESPAWN if data.kind == "portal" else (INF if data.kind in ["sigil", "hook"] else 8.0))
	if zombie.active and not zombie.county: data.timer = zombie.GUN_WAIT if WEAPON_KINDS.has(data.kind) else INF    # the rest comes back between waves
	pickup_nodes[i].visible = false
	pickups[i] = data
	_play_cue_3d("pickup", pickup_nodes[i].global_position)

# A bot standing on a gun takes it. 0 when there is none.
func bot_take_weapon(at: Vector3, owned: Array = []) -> int:
	if arena_info.has("wrecks"):
		var gun: int = arena_info.wrecks.bot_loot(at,owned,true)
		if gun: return gun
	for i in range(pickups.size()):
		if pickups[i].timer <= 0.0 and WEAPON_KINDS.has(pickups[i].kind) and not owned.has(WEAPON_KINDS[pickups[i].kind]) and at.distance_to(pickups[i].origin - Vector3.UP * 0.7) < 1.7:
			var kind: int = WEAPON_KINDS[pickups[i].kind]
			_take_pickup(i)
			return kind
	return 0

# The nearest gun a bot can walk straight to, or Vector3.INF.
func weapon_in_sight(from: Vector3, owned: Array = []) -> Vector3:
	if arena_info.has("wrecks"):
		var wreck: Vector3 = arena_info.wrecks.bot_loot(from,owned,false)
		if wreck.is_finite(): return wreck
	var best := Vector3.INF
	var nearest := 70.0
	var space := get_world_3d().direct_space_state
	for data in pickups:
		var at: Vector3 = data.origin
		if data.timer > 0.0 or not WEAPON_KINDS.has(data.kind) or owned.has(WEAPON_KINDS[data.kind]) or absf(at.y - 0.7 - from.y) > 2.2 or from.distance_to(at) > nearest:
			continue
		var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, at)
		query.exclude = mp.bodies().map(func(body): return body.get_rid())
		if space.intersect_ray(query).is_empty():
			best = at
			nearest = from.distance_to(at)
	return best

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
	if is_instance_valid(hud_ui):
		hud_ui.queue_redraw()
