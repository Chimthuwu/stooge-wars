extends RefCounted

const NOT_CIVILIANS := 0xFFFFFFFF & ~(1 << 11)   # civilians.gd LAYER: they never block a bot
# One computer fighter: its body, how it gets around the arena, and how it shoots.
# "bot" is its body and "player" is whoever it is currently going after.

const ArenaBuilder = preload("res://arena_builder.gd")
const Navigation = preload("res://arena_navigation.gd")
const Fighter = preload("res://fighter.gd")
const Ut99Arena = preload("res://ut99_arena.gd")

# The shrink and freeze rays (extras.gd). Shrunk: body and capsule are SHRINK_SCALE and it takes
# SHRINK_TAKEN times the damage. Frozen: it moves at FREEZE_SPEED.
const GunKit := preload("res://gun_kit.gd")
const SHRINK_SCALE := 0.4
const SHRINK_TAKEN := 1.5
const FREEZE_SPEED := 0.35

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
var bot_parts := {}
var bot_jiggle := {}
var bot_flinch_pitch := 0.0
var bot_flinch_yaw := 0.0
var bot_flinch_offset := Vector3.ZERO
var bot_strafe_timer := 1.6
var bot_strafe_dir := 1.0
var bot_evasion_cooldown := 0.0
var bot_fire_wait := 0.0
var bot_glaive_out := 0    # alt-fire discipline: blades of the current volley not yet recalled
var start_hold := 0.0         # seconds until the route start is chosen again
var stuck_clock := 0.0
var stuck_anchor := Vector3.ZERO
var stuck_time := 0.0          # seconds the bot has been going nowhere while it has a route
var route_hold := 0.0          # seconds until the cached route is searched again
var route_cache: Array = []
var route_key_cache := ""
var start_hold_id := ""
var goal_hold := 0.0
var goal_hold_id := ""
var shrink_left := 0.0      # seconds left shrunk by a shrink ray
var freeze_left := 0.0      # seconds left frozen by a freeze ray
var frost: MeshInstance3D   # the icy veil shown while frozen
var gun := 0  # the gun in hand: an index into game.WEAPON_NAMES; 0 rifle
var arsenal: Array = [0]   # every gun picked up since the last death
var hook_time := 0.0       # seconds left on a grapple swing
var hook_anchor := Vector3.ZERO
var hook_cooldown := 3.0
var hook_line: Node3D
var detour := PackedVector3Array()
var detour_wait := 0.
var errand := Vector3.INF   # a vehicle it is walking to (arena_riding.gd sets and clears it)
var seat_aim := 0.0          # seconds until a seated bot looks for a shot again

# Which guns suit which range, best first. A bot swaps to the best one it owns.
const FAR_GUNS := [3, 5, 4, 9]
const NEAR_GUNS := [2, 10, 7, 6, 12]
const MID_GUNS := [21, 1, 5, 8, 6, 7, 9, 11, 12, 13, 4]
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
	# Out of any seat before it stands up somewhere else.
	if game.riding and game.riding.active() and not game.riding.manager.seat_of(id).is_empty():
		game.riding.manager.vacate(id)
		game.riding._occupancy_changed()
	errand = Vector3.INF
	bot.rotation = Vector3(0, bot.rotation.y, 0)
	bot.collision_layer = 1
	bot.position = at
	bot.velocity = Vector3.ZERO
	bot.set_meta("health", 100)
	game.shrinking.clear(id)
	game.burning.clear(id)
	freeze_left = 0.0
	_hold(0)
	if frost:
		frost.visible = false
	bot_fire_wait = randf_range(0.6, 1.4)
	seen_for = 0.0
	arsenal = [0]
	bot_glaive_out = 0
	_end_hook()
	hook_cooldown = randf_range(2.0, 5.0)
	_hold(0)
	_reset_bot_navigation()

func _hold(kind: int) -> void:
	gun = kind
	GunKit.hold(bot_parts.get("gun"), kind)

# The shrink ray. shrinking.gd keeps the clock; set_small only resizes what this machine draws and hits.
func shrink(seconds: float) -> void:
	game.shrinking.apply(id, seconds)

func set_small(small: bool) -> void:
	shrink_left = 1.0 if small else 0.0
	var size := SHRINK_SCALE if small else 1.0
	if bot_rig:
		bot_rig.scale = Vector3.ONE * size
	for child in bot.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			child.shape.radius = 0.45 * size
			child.shape.height = 1.8 * size
			child.position.y = 0.9 * size

func freeze(seconds: float) -> void:
	if not frost:
		frost = MeshInstance3D.new()
		var veil := SphereMesh.new()
		veil.radius = 0.7
		veil.height = 1.8
		frost.mesh = veil
		frost.position = Vector3(0, 0.9, 0)
		frost.scale = Vector3(0.6, 1.0, 0.6)
		frost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pale := StandardMaterial3D.new()
		pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pale.albedo_color = Color(0.7, 0.92, 1.0, 0.28)
		frost.material_override = pale
		bot.add_child(frost)
	frost.visible = true
	freeze_left = maxf(freeze_left, seconds)

# Speed multiplier from the freeze ray: 1 when not frozen.
func speed_factor() -> float:
	return FREEZE_SPEED if freeze_left > 0.0 else 1.0

# Runs the shrink and freeze timers down and puts the body back when they end.
func effects_tick(delta: float) -> void:
	if freeze_left > 0.0:
		freeze_left -= delta
		if freeze_left <= 0.0 and frost:
			frost.visible = false

func tick(delta: float) -> void:
	effects_tick(delta)
	bot_fire_wait = maxf(0.0, bot_fire_wait - delta)
	retarget_in -= delta
	if retarget_in <= 0.0 or not is_instance_valid(player) or not game.mp.hostile(id, game.mp.id_of(player)):
		_pick_target()
	if game.riding and game.riding.bot_tick(self, delta):
		_seated_combat(delta)
		return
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

func damage(amount: int, origin: Vector3 = Vector3.ZERO, directional: bool = false, visual_feedback: bool = true, attacker: int = 0, head: bool = false) -> void:
	if shrink_left > 0.0:
		amount = ceili(amount * SHRINK_TAKEN)
	Fighter.react(bot_parts, bot_jiggle, "elimination" if amount > 0 and int(bot.get_meta("health", 100)) - amount <= 0 else "damage")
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
		var fell_at: Vector3 = bot.global_position
		game._spawn_elimination_burst(bot.global_position, true)
		var where: Vector3 = game.mp.spawn_point(id)
		respawn(where)
		game.mp.died(id, attacker, head, fell_at)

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

	bot_base_material = Fighter.suit_material()
	var parts := Fighter.build(bot_rig, Fighter.bot_look(id - game.mp.FIRST_BOT), paint_material)
	bot_parts = parts
	bot_mesh = parts.torso_mesh
	bot_torso_pivot = parts.torso
	bot_head_pivot = parts.head
	bot_left_shoulder_pivot = parts.l_shoulder
	bot_right_shoulder_pivot = parts.r_shoulder
	bot_left_hip_pivot = parts.l_hip
	bot_left_knee_pivot = parts.l_knee
	bot_left_foot_pivot = parts.l_foot
	bot_right_hip_pivot = parts.r_hip
	bot_right_knee_pivot = parts.r_knee
	bot_right_foot_pivot = parts.r_foot
	bot_carbine_muzzle = parts.muzzle
	_hold(gun)

func _reset_bot_navigation() -> void:
	detour_wait=0.
	detour.clear()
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

# The node a bot starts its route from: the nearest one it can see in a straight line. A bot that
# stands behind a container block has the nearest node on the far side of it; the route would walk
# straight into the block and stop, so the nearest clear node is taken instead.
func _start_node(nodes: Dictionary, from: Vector3) -> String:
	var ranked: Array = []
	for id in nodes:
		var point: Vector3 = nodes[id]
		var delta := point - from
		ranked.append([Vector3(delta.x, delta.y * 2.0, delta.z).length(), str(id)])
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	# Nodes at the bot's own level first: a node on a ramp or catwalk above it is near in plan, and
	# the bot cannot step up to it from the floor.
	var level: Array = []
	var other: Array = []
	for entry in ranked:
		if absf(nodes[entry[1]].y - from.y) <= 1.0:
			level.append(entry)
		else:
			other.append(entry)
	ranked = level + other
	for index in mini(ranked.size(), 8):
		var id: String = ranked[index][1]
		var target: Vector3 = nodes[id] + Vector3(0, 0.5, 0)
		# Solid world only: grapple-only trusses and pickups are not in the way of a walk.
		var query := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.5, 0), target, 1)
		query.exclude = [bot.get_rid()]
		if space.intersect_ray(query).is_empty():
			return id
	return ranked[0][1] if not ranked.is_empty() else ""

func _update_bot(delta: float) -> void:
	if not is_instance_valid(bot):
		return
	if bot.global_position.y < game.void_y:
		damage(1000)
		return
	var bot_hazard := Ut99Arena.hazard_at(game.arena_info, bot.global_position)
	if game.Lava.contains(game.arena_choice, bot.global_position) or not bot_hazard.is_empty() or bot.global_position.y < float(game.arena_info.get("toxic_y", -INF)):
		lava_timer -= delta
		if lava_timer <= 0.0:
			damage(int(bot_hazard.get("damage", game.Lava.DAMAGE)))
			lava_timer = game.Lava.TICK
		if not bot_hazard.is_empty() and bot.is_on_floor():
			bot.velocity.y = game.arena_jump
	else:
		lava_timer = game.Lava.FIRST_DELAY
	for pad in game.teleports:
		if pad.has("target") and bot.global_position.distance_to(pad.pos + Vector3.UP * 1.0) < float(pad.get("radius", 1.7)):
			bot.global_position = pad.target + Vector3.UP * 0.2
			bot.velocity = Vector3.ZERO
			break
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

	# Airborne / falling watchdog. In the light air near the top of a tall arena a hop lasts much
	# longer than it does on the floor, so the limit is measured in the gravity the bot is in rather
	# than as a flat 1.5 s (which aborted every route on Moon Ascent above the orbit).
	var air_limit: float = 1.5 * clampf(1.0 / sqrt(maxf(0.2, game.gravity_scale(bot.global_position))), 1.0, 2.4)
	if not bot.is_on_floor():
		bot_airborne_timer += delta
		if bot_airborne_timer > air_limit:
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
	var strict_graph := bool(game.arena_info.get("strict_nav_graph", false))

	# Drop-Down Re-engagement: When player drops back to ground floor (y < 2.2)
	if not strict_graph and py < 2.2 and by >= 2.2:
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
	var lift_wait := false
	var nav_route_ok := false
	# Any map that publishes a navigation graph is navigated. No map index is involved: a map that
	# has no graph (or no graph to reach the player) falls back to walking straight at them.
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var edges: Array = game.arena_info.get("nav_edges", [])
	var directed_edges: Array = game.arena_info.get("nav_directed_edges", [])
	if not nodes.is_empty() and (not edges.is_empty() or not directed_edges.is_empty()):
		# The start node is worth a few ray casts, not one every frame: it is kept for 0.4 s.
		# Stuck (no speed while it has somewhere to go for over a second): start from the nearest
		# node it can see instead, so it climbs out of a corner a route walked it into.
		# Progress, not speed: a bot pushing against a wall has speed and goes nowhere.
		stuck_clock += delta
		if stuck_clock >= 1.0:
			if bot.global_position.distance_to(stuck_anchor) < 0.6:
				stuck_time += stuck_clock
			else:
				stuck_time = 0.0
			stuck_anchor = bot.global_position
			stuck_clock = 0.0
		# A city's graph has thousands of nodes: looked over less often.
		var big := nodes.size() > 600
		start_hold -= delta
		if start_hold <= 0.0 or not nodes.has(start_hold_id):
			start_hold_id = _start_node(nodes, bot.global_position) if stuck_time > 1.0 else Navigation.nearest_node(nodes, bot.global_position)
			start_hold = 1.2 if big else 0.4
		var start_id := start_hold_id
		goal_hold -= delta
		if not big or goal_hold <= 0.0 or not nodes.has(goal_hold_id):
			goal_hold = 0.5
			goal_hold_id = Navigation.nearest_node(nodes, player.global_position)
		var goal_id := goal_hold_id
		# A route is a search over the whole graph (Deck 16 has 251 nodes). It is redone when the
		# bot's start node changes or after half a second, not on every frame.
		var route_key := start_id + ">" + goal_id
		route_hold -= delta
		var route_ids: Array = []
		var passed_waypoint := route_cache.size() > 1 and bot.global_position.distance_to(nodes.get(str(route_cache[1]), bot.global_position)) < float(game.arena_info.get("nav_reach", 1.0)) * 1.5
		if big and passed_waypoint and route_hold > 0.0 and route_key == route_key_cache:
			# One corner further along the way it already knows.
			route_cache = route_cache.slice(1)
			start_id = str(route_cache[0])
			start_hold_id = start_id
			start_hold = 1.2
			route_key = start_id + ">" + goal_id
			route_key_cache = route_key
			passed_waypoint = false
		if route_hold > 0.0 and route_key == route_key_cache and not passed_waypoint:
			route_ids = route_cache
		else:
			route_ids = Navigation.route_directed(nodes, directed_edges, start_id, goal_id) if (strict_graph and not directed_edges.is_empty()) else Navigation.route(nodes, edges, start_id, goal_id)
			if route_ids.is_empty() and strict_graph:
				# The nearest node can be a directed dead end (a one-way drop landed the bot beside a
				# ledge node it cannot climb back to). Fall back to the undirected graph rather than
				# giving up and standing under the ledge.
				route_ids = Navigation.route(nodes, edges, start_id, goal_id)
			route_cache = route_ids
			route_key_cache = route_key
			route_hold = 1.2 if big else 0.25
		if route_ids.size() > 1:
			nav_route_ok = true
			var next_id: String = str(route_ids[1])
			var waypoint: Vector3 = nodes[next_id]
			if bot.global_position.distance_to(waypoint) < float(game.arena_info.get("nav_reach", 1.0)) and route_ids.size() > 2:
				# Only skip ahead to a waypoint roughly in front of the bot: skipping to one
				# behind/sideways cuts corners across edges and voids the route stays clear of.
				var beyond: Vector3 = nodes[str(route_ids[2])]
				var heading := bot.global_position.direction_to(waypoint)
				if heading.dot(bot.global_position.direction_to(beyond)) > 0.3:
					next_id = str(route_ids[2])
					waypoint = beyond
			pursuit_target = waypoint
			if strict_graph:
				var nav_lifts: Dictionary = game.arena_info.get("nav_lifts", {})
				if nav_lifts.has(next_id):
					var mv: Dictionary = nav_lifts[next_id]
					var mnode: Node3D = mv.node
					var deck_y: float = mnode.position.y + float(mv.top_local_y)
					var on_lift := Vector2(bot.global_position.x - mnode.position.x, bot.global_position.z - mnode.position.z).length() < float(mv.half_xz.x) + 0.25 and absf(bot.global_position.y - deck_y) < 1.3
					if on_lift and route_ids.size() > 2:
						var exit_pos: Vector3 = nodes[str(route_ids[2])]
						if absf(deck_y - exit_pos.y) < 1.8:
							pursuit_target = exit_pos
						else:
							pursuit_target = Vector3(mnode.position.x, deck_y, mnode.position.z)
							lift_wait = true
					elif absf(by - deck_y) > 2.2:
						# Lift is not at our floor yet; wait safely at current exit node.
						pursuit_target = nodes[str(route_ids[0])]
						if bot.global_position.distance_to(pursuit_target) < 1.5:
							lift_wait = true
				elif nav_lifts.has(start_id) and route_ids.size() > 1:
					var mv_cur: Dictionary = nav_lifts[start_id]
					var mnode_cur: Node3D = mv_cur.node
					var deck_cur_y: float = mnode_cur.position.y + float(mv_cur.top_local_y)
					if absf(deck_cur_y - waypoint.y) > 1.8:
						pursuit_target = Vector3(mnode_cur.position.x, deck_cur_y, mnode_cur.position.z)
						lift_wait = true

	# Tier traversal state machine (legacy ramp/pad arenas only):
	if strict_graph:
		pass
	elif not nav_route_ok and py >= 6.5 and by < 2.4: # Player is on elevated bridge deck or reactor platform.
		# With a nav route to the player the flights themselves are the way up: diverting to a
		# jump pad instead loops the bot pad->flight->pad and it never mounts the deck.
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

	elif not nav_route_ok and py > 2.2 and by < 2.4: # Player is on mid-catwalks or cooling ring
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

	elif not nav_route_ok and py - by > 2.2 and not bot_route_active: # Both of us are up, and they are higher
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
			if h_dist_pad < 1.8 and absf(bot.global_position.y - bot_route_target.y) < 1.2:
				# Trigger vertical boost
				bot.velocity.y = bot_route_pad_impulse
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
	elif arsenal.size() < 9 and not bot_route_active and distance > 4.0:
		var prize: Vector3 = game.weapon_in_sight(bot.global_position, arsenal)
		# A gun does not outrank a climb: on the Yard flights the visible guns sit on container
		# roofs beside the lane, and chasing one mid-climb strands the bot on the roof under
		# the deck it was climbing to. On level routes the detour stays (it breadcrumbs the map).
		if prize != Vector3.INF and bot.global_position.distance_to(prize) < 30.0 and not (nav_route_ok and (pursuit_target.y - bot.global_position.y > 2.0 or py > 6.5 or (game.arena_info.has("walk_surface") and py-by>3.))):
			pursuit_target = prize
			seeking = true

	# A vehicle to get to comes before everything but a climb under way.
	if errand != Vector3.INF:
		if bot.global_position.distance_to(errand) > 45.0:
			errand = Vector3.INF
		elif not bot_route_active:
			pursuit_target = errand
			seeking = true

	var following := false
	if game.arena_info.has("walk_surface") and not seeking and distance>5.:
		detour_wait-=delta
		if detour_wait<=0:
			detour_wait=.85
			var surface = game.arena_info.walk_surface
			detour=surface.route(bot.position,player.position)
			if detour.is_empty():
				for i in range(mini(5,route_cache.size()-1),0,-1):
					var point: Vector3=nodes[route_cache[i]]
					detour=surface.route(bot.position,point)
					if not detour.is_empty(): break
		while not detour.is_empty() and Vector2(bot.position.x-detour[0].x,bot.position.z-detour[0].z).length()<.52:
			detour.remove_at(0)
		if not detour.is_empty():
			pursuit_target=detour[0]
			following=true
	# Someone small is something to tread on; being small is a reason to run.
	var them: int = game.mp.id_of(player)
	var am_small: bool = game.shrinking.is_small(id)
	var gap := Vector2(player.global_position.x - bot.global_position.x, player.global_position.z - bot.global_position.z)
	var treading: bool = not am_small and game.shrinking.is_small(them) and gap.length() < 18.0 and absf(player.global_position.y - bot.global_position.y) < 2.5
	if treading:
		pursuit_target = player.global_position
		seeking = true
	elif am_small and not game.shrinking.is_small(them) and gap.length() < 10.0:
		pursuit_target = bot.global_position - Vector3(gap.x, 0, gap.y).normalized() * 6.0
		seeking = true
		following = true
	# Steering towards pursuit target
	to_player = pursuit_target - bot.global_position
	var eye := bot.global_position + Vector3.UP * 0.9
	var sight_probe := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 0.9, NOT_CIVILIANS)
	sight_probe.exclude = [bot.get_rid(), player.get_rid()]
	var sight_blocked = not game.get_world_3d().direct_space_state.intersect_ray(sight_probe).is_empty()
	# Directly above a hidden target, search along the deck for a firing angle.
	if sight_blocked and by-py>1.8 and Vector2(to_player.x,to_player.z).length()<1.5 and game.arena_info.has("walk_surface"):
		for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var edge=eye+side*2.5
			var floor_ray=PhysicsRayQueryParameters3D.create(edge,edge-Vector3.UP*1.6,1)
			if not game.get_world_3d().direct_space_state.intersect_ray(floor_ray).is_empty():
				pursuit_target=bot.position+side*2.5
				to_player=side*2.5
				break

	if distance > 6.0 or sight_blocked or bot_route_active or seeking:
		var to_target := pursuit_target - bot.global_position
		var direction := to_target.normalized()
		var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(to_target.length(), 4.0), NOT_CIVILIANS)
		probe.exclude = [bot.get_rid(), player.get_rid()]
		var obstruction = game.get_world_3d().direct_space_state.intersect_ray(probe)

		if not following and not obstruction.is_empty():
			var normal: Vector3 = obstruction.normal
			normal.y = 0.0
			if normal.length_squared() > 0.01:
				normal = normal.normalized()
				var tangent := Vector3(-normal.z, 0, normal.x)
				var side := tangent * bot_route_side
				if bot_route_repath <= 0.0:
					var left_probe := PhysicsRayQueryParameters3D.create(eye, eye + tangent * 3.2, NOT_CIVILIANS)
					var right_probe := PhysicsRayQueryParameters3D.create(eye, eye - tangent * 3.2, NOT_CIVILIANS)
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

		bot.velocity.x = direction.x * 5.6 * skill.speed * speed_factor()
		bot.velocity.z = direction.z * 5.6 * skill.speed * speed_factor()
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
		if lift_wait:
			var wait_delta := pursuit_target - bot.global_position
			wait_delta.y = 0.0
			if wait_delta.length() > 0.4:
				var wd := wait_delta.normalized()
				bot.velocity.x = wd.x * 4.0 * skill.speed * speed_factor()
				bot.velocity.z = wd.z * 4.0 * skill.speed * speed_factor()
			else:
				bot.velocity.x = 0.0
				bot.velocity.z = 0.0
		elif distance > 6.0 or sight_blocked or bot_route_active or seeking:
			var direction := to_player.normalized()
			var probe := PhysicsRayQueryParameters3D.create(eye, eye + direction * minf(distance, 4.0), NOT_CIVILIANS)
			probe.exclude = [bot.get_rid(), player.get_rid()]
			var obstruction = game.get_world_3d().direct_space_state.intersect_ray(probe)

			if not following and not obstruction.is_empty():
				var normal: Vector3 = obstruction.normal
				normal.y = 0.0
				if normal.length_squared() > 0.01:
					normal = normal.normalized()
					var tangent := Vector3(-normal.z, 0, normal.x)
					var side := tangent * bot_route_side
					if bot_route_repath <= 0.0:
						var left_probe := PhysicsRayQueryParameters3D.create(eye, eye + tangent * 3.2, NOT_CIVILIANS)
						var right_probe := PhysicsRayQueryParameters3D.create(eye, eye - tangent * 3.2, NOT_CIVILIANS)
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

			bot.velocity.x = direction.x * 5.6 * skill.speed * speed_factor()
			bot.velocity.z = direction.z * 5.6 * skill.speed * speed_factor()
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
			var wall_probe := PhysicsRayQueryParameters3D.create(eye, eye + strafe_vec * 2.0, NOT_CIVILIANS)
			wall_probe.exclude = [bot.get_rid(), player.get_rid()]
			if not game.get_world_3d().direct_space_state.intersect_ray(wall_probe).is_empty():
				bot_strafe_dir = -bot_strafe_dir
				strafe_vec = Vector3(-los_dir.z, 0, los_dir.x) * bot_strafe_dir

			bot.velocity.x = strafe_vec.x * 6.4 * skill.speed * speed_factor()
			bot.velocity.z = strafe_vec.z * 6.4 * skill.speed * speed_factor()

	if not bot.is_on_floor():
		bot.velocity.y -= game.arena_gravity * game.gravity_scale(bot.global_position) * delta
	else:
		bot.velocity.y = 0.0
		if following and (stuck_time>0.5 or (pursuit_target.y-by>1.0 and pursuit_target.distance_to(bot.position)<2.4)):
			bot.velocity.y=game.arena_jump
		elif not following and (strict_graph or nav_route_ok) and not lift_wait and pursuit_target.y - by > 0.35 and pursuit_target.y - by < 2.3 and bot.global_position.distance_to(pursuit_target) < 4.5:
			bot.velocity.y = game.arena_jump
		elif not following and distance > 4.0 and (randf() < 0.008 or (bot.get_slide_collision_count() > 0 and randf() < 0.025)):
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

	# Bust, glutes, hair and tail follow the body rather than being dragged rigidly with it.
	var detail := 1.0
	if is_instance_valid(player):
		var away: float = bot.global_position.distance_to(player.global_position)
		detail = 1.0 if away < 60.0 else (0.35 if away < 120.0 else 0.0)
	bot_jiggle.low_health = int(bot.get_meta("health", 100)) <= 25
	bot_jiggle.aiming = absf(raw_yaw_offset) < 0.15 and h_dist < 24.0
	if not on_floor or bot_jiggle.get("air", 0.0) > 0 or bot_jiggle.get("impact", 1.0) < 0.32:
		Fighter.animate(bot_parts, bot_jiggle, bot.velocity, delta, detail)
		bot_torso_pivot.rotation.x += aim_pitch + bot_flinch_pitch
		bot_torso_pivot.rotation.y += aim_yaw + bot_flinch_yaw
		bot_torso_pivot.position += bot_flinch_offset
		if bot_parts.anatomy:
			Fighter.Figure.sync(bot_parts)
	else:
		Fighter.secondary(bot_parts, bot_jiggle, bot.velocity, delta, detail)

# What each gun does in a bot's hands, scaled by its skill.
# In a seat: no walking, but a bot still turns to its target and fires (the driver too, as the
# vehicle's cannon would). Line of sight from the seat, at the skill's usual rate.
func _seated_combat(delta: float) -> void:
	if game.race.active:
		return
	_choose_gun(80.0)
	if player == bot or not is_instance_valid(player):
		return
	var to_target: Vector3 = player.global_position - bot.global_position
	var distance := to_target.length()
	if distance > 90.0:
		seen_for = 0.0
		return
	var eye := bot.global_position + Vector3.UP * 1.0
	var sight := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 0.9, NOT_CIVILIANS)
	sight.exclude = [bot.get_rid(), player.get_rid()] + game.riding.seat_rids(id)
	if not game.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		seen_for = 0.0
		return
	seen_for += delta
	if seen_for >= float(skill.react) and bot_fire_wait <= 0.0:
		bot_fire_wait = float(skill.rate) * 0.8
		_bot_fire(distance)

func _bot_fire(distance: float) -> void:
	Fighter.react(bot_parts, bot_jiggle, "fire")
	var hit: int = skill.damage
	var fast: float = skill.bolt
	if gun == 21:
		_bot_beam(distance, hit)
		return
	if gun == 17 and distance < 9.0:
		_bot_flame(hit)
		return
	# Alt fire, used on purpose: pattern of bolts and pauses changes, never at random range.
	match gun:
		19:
			_bot_fire_plasma_bolt(2, fast * 1.1, skill.spread * 0.6, 1.2)
			game.bot_projectiles.back().shrink = true
		1:
			_bot_fire_plasma_bolt(mini(45, hit * 2), fast * 0.85, skill.spread, 2.4)
		16:
			game.shot_art.blast(bot_carbine_muzzle.global_position, -bot.global_transform.basis.z)
			for i in 6:
				_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.4)), fast * 2.0, skill.spread + distance * 0.06, 0.8)
		2:
			if distance > 20.0:
				_bot_fire_plasma_bolt(hit, fast, skill.spread, 1.0)
			elif distance < 14.0 and randf() < 0.45:
				# Alt slug: one concentrated shard instead of the wide burst.
				_bot_fire_plasma_bolt(mini(70, hit * 4), 150.0, skill.spread * 0.5, 1.4)
			else:
				for i in 5:
					_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.45)), fast, skill.spread + distance * 0.07, 0.6)
		4:
			if distance > 18.0 and randf() < 0.45:
				# Alt charged discharge: slower to come, much heavier.
				_bot_fire_plasma_bolt(mini(65, hit * 3), fast * 1.4, skill.spread * 0.7, 1.3)
			else:
				_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.5)), fast * 1.8, skill.spread, 0.7)
		3:
			_bot_fire_plasma_bolt(mini(75, hit * 3), 160.0, skill.spread * 0.6, 1.0)
			game._play_cue_3d("sniper", bot.global_position + Vector3.UP)
		5:
			_bot_fire_plasma_bolt(mini(80, hit * 4), 190.0, skill.spread * 0.5, 1.0)
		6:
			_bot_fire_plasma_bolt(maxi(3, roundi(hit * 0.4)), fast * 1.6, skill.spread * 1.3, 0.6)
		7:
			_bot_fire_plasma_bolt(roundi(hit * 1.3), fast * 1.2, skill.spread, 0.9)
		8:
			_bot_fire_plasma_bolt(mini(60, hit * 3), fast * 0.55, skill.spread, 2.2)
		11:
			# Alt: lay the mines, then detonate them together — one heavy lobbed hit.
			if randf() < 0.45:
				_bot_fire_plasma_bolt(mini(55, roundi(hit * 2.5)), fast * 0.55, skill.spread, 2.0)
			else:
				_bot_fire_plasma_bolt(mini(60, hit * 3), fast * 0.55, skill.spread, 2.2)
		13:
			# Alt radial pulse at point blank: three bolts fanned all round the target line.
			if distance < 8.0:
				for i in 3:
					_bot_fire_plasma_bolt(roundi(hit * 1.2), fast * 0.9, skill.spread + 1.2, 1.2)
			else:
				_bot_fire_plasma_bolt(mini(60, hit * 3), fast * 0.55, skill.spread, 2.2)
		9:
			_bot_fire_plasma_bolt(mini(55, roundi(hit * 2.5)), fast * 0.75, skill.spread, 2.0)
		10:
			# Sawblade ricochets can come home: inside 3.5 m the bot throws a weak single instead.
			if distance < 3.5:
				_bot_fire_plasma_bolt(roundi(hit * 0.6), fast * 1.1, skill.spread, 1.0)
			else:
				for i in 2:
					_bot_fire_plasma_bolt(roundi(hit * 1.1), fast * 1.1, skill.spread + distance * 0.04, 1.3)
		12:
			# Glaive alt discipline: throw a volley of two, then recall (a pause) before the next.
			if bot_glaive_out >= 2:
				bot_glaive_out = 0
				bot_fire_wait = maxf(bot_fire_wait, 0.9)
				_bot_fire_plasma_bolt(roundi(hit * 1.1), fast * 1.1, skill.spread + distance * 0.04, 1.3)
			else:
				bot_glaive_out += 1
				for i in 2:
					_bot_fire_plasma_bolt(roundi(hit * 1.1), fast * 1.1, skill.spread + distance * 0.04, 1.3)
		_:
			if gun == 0 and distance > 22.0 and randf() < 0.5:
				# Rifle alt burst at range: three aimed bolts in one pull.
				for i in 3:
					_bot_fire_plasma_bolt(hit, fast, skill.spread * 0.7, 0.9)
			else:
				_bot_fire_plasma_bolt(hit, fast, skill.spread, 1.0)

# The beam: short held bursts that wander with the bot's aim and then let the cannon cool.
var bot_beam_ticks := 0

func _bot_beam(distance: float, hit: int) -> void:
	var from: Vector3 = bot_carbine_muzzle.global_position if is_instance_valid(bot_carbine_muzzle) else bot.global_position + Vector3.UP * 1.2
	var wild: float = float(skill.spread) * 0.45 + distance * 0.012
	var target: Vector3 = player.global_position + Vector3.UP * 0.9 * (0.4 if game.shrinking.is_small(game.mp.id_of(player)) else 1.0) \
		+ Vector3(randf_range(-wild, wild), randf_range(-wild, wild), randf_range(-wild, wild))
	var dir := from.direction_to(target)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 48.0)
	query.exclude = [bot.get_rid()]
	var struck: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if not struck.is_empty() and game.mp.hostile(id, game.mp.id_of(struck.collider)):
		game.mp.hurt(id, struck.collider, maxi(2, roundi(hit * 0.4)), struck.position, true, true)
	game.arms.remote_beam(id, from - dir * 0.8, dir, false)
	if game.mp.connected():
		game.mp.send({"t": "fx", "w": 8, "o": [from.x, from.y, from.z], "d": [dir.x, dir.y, dir.z]})
	bot_beam_ticks += 1
	bot_fire_wait = 0.1
	if bot_beam_ticks >= 14:
		bot_beam_ticks = 0
		bot_fire_wait = float(skill.rate) * 1.6

# The flamethrower at arm's length: a short jet that bites several times while it lasts.
var bot_flame_ticks := 0

func _bot_flame(hit: int) -> void:
	var from: Vector3 = bot_carbine_muzzle.global_position
	var chest: Vector3 = player.global_position + Vector3.UP * 0.9
	var dir := from.direction_to(chest)
	game.shot_art.flame(id, from, dir)
	var query := PhysicsRayQueryParameters3D.create(from, chest)
	query.exclude = [bot.get_rid()]
	var struck: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if not struck.is_empty() and game.mp.hostile(id, game.mp.id_of(struck.collider)):
		game.mp.hurt(id, struck.collider, maxi(2, roundi(hit * 0.35)), struck.position, true, false)
		game.burning.ignite(struck.collider, id)
	if game.mp.connected():
		game.mp.send({"t": "fx", "w": 27, "o": [from.x, from.y, from.z], "d": [dir.x, dir.y, dir.z]})
	bot_flame_ticks += 1
	bot_fire_wait = 0.1
	if bot_flame_ticks >= 12:
		bot_flame_ticks = 0
		bot_fire_wait = float(skill.rate) * 1.4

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
	if game.arena_choice == MapCatalog.JURASSIC and not game.grapple_unlocked: return
	if hook_cooldown > 0.0 or not bot.is_on_floor() or not is_instance_valid(player) or player == bot:
		return
	var up: float = player.global_position.y - bot.global_position.y
	var flat := Vector2(player.global_position.x - bot.global_position.x, player.global_position.z - bot.global_position.z).length()
	if up < 5.0 or flat > 60.0 or randf() > 0.06:
		return
	var eye := bot.global_position + Vector3.UP * 1.4
	var aim: Vector3 = player.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(eye, eye + (aim - eye).normalized() * game.GRAPPLE_RANGE, NOT_CIVILIANS)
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
	hook_line = game.make_grapple_line("BotGrappleLine")
	_update_hook_line()

func _update_hook_line() -> void:
	if not is_instance_valid(hook_line):
		return
	var start: Vector3 = bot.global_position + Vector3.UP * 1.2
	game.stretch_grapple_line(hook_line, start, hook_anchor)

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

	if not game.shot_art.dress_bot_shot(bolt, gun):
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
		game.mp.send({"t": "fx", "w": 4 if gun == 3 else 3, "g": gun, "o": [muzzle_pos.x, muzzle_pos.y, muzzle_pos.z], "d": [dir.x, dir.y, dir.z]})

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
