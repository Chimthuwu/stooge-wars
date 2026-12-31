extends Node3D
# Hover vehicles for the large arena maps (the contract is docs/vehicles/CONTRACT.md).
#
# The manager reads `vehicle_spawns` from the arena info and makes one HoverVehicle per entry; the
# entry's index is the vehicle id on every machine. It owns the seat table, the wrecks and the
# respawn clock.
#
# The hover spring acts only over ground. Powered flight consumes a separate
# reserve. Unpowered jumps remain ballistic, including the bots' ramp routes.
#
# Only the machine that simulates a vehicle (local_control) moves it, on the fixed physics step:
# drive() from the driver's code, coast() (or the vehicle itself) when nobody drives. A copy with
# local_control off never simulates: it plays back buffered net_state() snapshots 100 ms behind.
#
# Two original designs: the INTERCEPTOR, a stainless 1980s wedge with gull-wing door lines, a
# louvred rear window and a raised gunner's seat on the rear deck (three seats), and the WRAITH, a
# narrow long-nosed hover bike for one exposed rider. Each is one cached mesh with five surfaces
# (painted metal, matte trim, glass, lamps and hover pads).

const ArenaBuilder := preload("res://arena_builder.gd")
const Blast := preload("res://vehicle_blast.gd")
const Livery := preload("res://livery/livery.gd")
const Sounds := preload("res://destruction/sounds.gd")

const CAR := "car"
const BIKE := "bike"
const EMPTY := 0                # an empty seat (fighter ids start at 1)

const GRAVITY := 18.0
const PROBE_UP := 0.6           # probes start this far above the hull floor
const PROBE_LEN := 2.5          # and reach this far below it: beyond that the vehicle is in the air
const LOOKAHEAD := 0.06         # seconds of travel the probes look ahead (they meet a ramp early)
const SLOPE_GRAVITY := 0.5      # share of the along-slope pull felt while hovering (arcade climbing)
const MAX_RISE := 5.0           # upward speed off the ground plane the spring may give, extended
const MAX_PUSH_RISE := 12.0     # ...and while compressed below ride height (a ramp's foot)
const MAX_VY := 16.0            # world vertical speed cap: no ramp lip throws it into the sky
const MIN_CLEAR := 0.3          # the hull floor is never let closer to the ground than this
const AIR_ALIGN := 1.2
const AIR_TURN := 0.3
const OVERTURNED := 0.3
const FLIP_WAIT := 2.0
const STUCK_WAIT := 3.0
const BOOST_MAX := 5.0
const BOOST_DELAY := 1.0
const BOOST_REFILL := 1.0
const BOOST_KICK := 2.8
const BOOST_SHOVE := 14.0        # m/s gained the instant the boost lights
# A full reserve is measured in seconds of lift. Both hulls recharge only on the cushion.
const FLY_MAX := 6.6
const FLY_REFILL := 0.9
const FLY_CLIMB := 8.0
const GLIDE_FALL := 4.0
const AIR_STEER := 0.8
const DRIFT_MIN := 4.0
const STICK_RATE := 8.0            # how fast the wheel follows the stick while sliding (full lock per second x)
const DIRT_GRIP := 0.75            # loose ground: what is left of the sideways bite
const SPIN_PULL := 0.2            # swinging right round, the path barely follows: that is what makes it a 180
const DONUT_BELOW := 14.0          # handbrake, throttle and full lock under this speed spins it on the spot
const DONUT_SPEED := 7.0
const SLIDE_TOP := 0.7             # share of top speed the engine can reach with the rear out
const SURGE_RATE := 30.0           # m/s^2: how a good drift's reward comes in, rather than all at once
const ROLL_DECEL := 2.2          # nobody at the wheel: it keeps rolling rather than braking itself
const WALL_Y := 0.6
# Taken at speed, ground that falls away steeper than this is a cliff: the vehicle leaves it and
# flies, instead of pitching its nose down the face and hugging the rock to the bottom.
const LAUNCH_SPEED := 14.0
const LAUNCH_DROP := 0.57        # sine of the fall-away angle, about 35 degrees
const LAUNCH_MIN_AIR := 0.25     # seconds before the probes may catch it again
const BUMP_HARM := 14.0
const WRECK_SHOW := 4.0
const WRECK_RIDE := 0.3
const INTERP_DELAY := 0.1
const MAX_EXTRAP := 0.25
const TELEPORT := 20.0
const SNAP_KEEP := 32
const SLEEP_AFTER := 1.0

# Every handling number is here, per hull, so a new vehicle is a new entry and not a new controller.
#   steer_response  how quickly the hull takes up the steering
#   turn, top_loss  turning rate, and the share of it given up by top speed
#   grip / drift_grip / air_grip / air_drift   sideways grip: driving, handbrake, in flight, in an air drift
#   drift_assist    extra steering for countersteer on the ground
#   roll_follow     share of a sideways ground tilt the hull takes (a narrow hull must not follow kerbs)
#   flight_level    how fast it rights itself in flight
#   slip_max        widest drift angle full stick asks for in the air (radians)
#   slip_yaw        fastest the nose may swing to get there (rad/s)
#   slip_curve      how fast the flight path bends round after the nose in a drift (rad/s)
#   slip_scrub      share of speed an air drift bleeds per second at a full angle
#   landing_slide   sideways speed at touchdown that lands fully loose (it then grips up gradually)
#   crash_glance / crash_head / bump_toss   speed into a wall or another hull that throws it over
# The ground slide (Space, or power held through a slide already going). See _drift_traction().
#   drift_angle     angle the nose is held at, off the path, on the handbrake at full lock (radians)
#   power_angle     ...and on the throttle alone, once it is sliding
#   power_loose     how loose the rear stays on the throttle alone (1 = as loose as the handbrake)
#   drift_hold      how hard the nose is brought to the asked-for angle (per second)
#   drift_rate      fastest the nose moves against the path while doing it (rad/s)
#   yaw_response    how quickly it takes up a new turn rate mid-slide: lower feels heavier
#   drift_pull      sideways m/s^2 the sliding tyres bend the path with
#   drift_scrub     m/s^2 lost to the tyres at a full 90 degrees
#   loose_in        how quickly the rear lets go when the handbrake comes on (per second)
#   spin_after      full lock and no throttle for this long (s) lets it swing right round
#   spin_rate       how fast it swings round then (rad/s)
const SPECS := {
	"car": {
		"name": "INTERCEPTOR", "health": 450.0, "mass": 1.0, "ride": 0.7,
		"top": 44.0, "boost_top": 80.0, "reverse": 12.0, "accel": 23.0, "brake": 30.0, "handbrake": 3.5,
		"coast": 3.0, "drag": 0.012, "turn": 1.9, "turn_full": 9.0, "top_loss": 0.25,
		"grip": 7.5, "drift_grip": 0.34, "air_grip": 2.6, "air_drift": 0.18,
		"steer_response": 10.0, "drift_assist": 0.72, "roll_follow": 0.8, "flight_level": 3.2,
		"slip_max": 0.95, "slip_yaw": 2.4, "slip_curve": 1.15, "slip_scrub": 0.10, "landing_slide": 12.0,
		"crash_glance": 34.0, "crash_head": 55.0, "bump_toss": 33.0,
		"drift_angle": 1.2, "power_angle": 0.8, "power_loose": 0.7, "drift_hold": 5.0, "drift_rate": 2.7, "yaw_response": 10.0,
		"drift_pull": 30.0, "drift_scrub": 9.0, "loose_in": 6.0, "spin_after": 0.35, "spin_rate": 3.2,
		"recovery": 1.65, "air_recovery": 1.25, "air_bank": 0.22, "lift_accel": 21.0, "k": 36.0, "c": 6.6, "align": 8.0, "lean": 0.07,
		"probes": [Vector3(-0.82, 0, -1.6), Vector3(0.82, 0, -1.6), Vector3(-0.82, 0, 1.6), Vector3(0.82, 0, 1.6)],
		"box": Vector3(2.0, 1.12, 4.5), "box_at": Vector3(0, 0.80, 0),
		"seats": [Vector3(-0.40, -0.24, 0.26), Vector3(0.40, -0.24, 0.26), Vector3(0.0, 0.28, 1.66)],
		"eye": Vector3(0, 1.45, -0.04), "chase": Vector2(7.5, 2.9), "half": Vector3(1.05, 0.0, 2.3),
		"pad": Color(0.35, 0.9, 1.0),
	},
	"bike": {
		"name": "WRAITH", "health": 200.0, "mass": 0.45, "ride": 0.55,
		"top": 50.0, "boost_top": 90.0, "reverse": 8.0, "accel": 28.0, "brake": 32.0, "handbrake": 4.0,
		"coast": 3.0, "drag": 0.01, "turn": 3.0, "turn_full": 6.0, "top_loss": 0.48,
		"grip": 12.0, "drift_grip": 0.52, "air_grip": 3.8, "air_drift": 0.27,
		"steer_response": 8.0, "drift_assist": 0.55, "roll_follow": 0.2, "flight_level": 4.5,
		"slip_max": 0.80, "slip_yaw": 2.8, "slip_curve": 1.5, "slip_scrub": 0.12, "landing_slide": 9.0,
		"crash_glance": 38.0, "crash_head": 58.0, "bump_toss": 37.0,
		"drift_angle": 1.0, "power_angle": 0.65, "power_loose": 0.6, "drift_hold": 5.5, "drift_rate": 3.0, "yaw_response": 11.0,
		"drift_pull": 33.0, "drift_scrub": 8.0, "loose_in": 7.0, "spin_after": 0.35, "spin_rate": 3.4,
		"recovery": 2.6, "air_recovery": 1.95, "air_bank": 0.68, "lift_accel": 30.0, "k": 49.0, "c": 8.4, "align": 10.0, "lean": 0.8,
		"probes": [Vector3(0, 0, -1.05), Vector3(-0.26, 0, 0.9), Vector3(0.26, 0, 0.9)],
		"box": Vector3(0.64, 0.66, 2.9), "box_at": Vector3(0, 0.55, -0.15),
		"seats": [Vector3(0.0, 0.12, 0.30)],
		"eye": Vector3(0, 1.36, -0.22), "chase": Vector2(5.2, 2.1), "half": Vector3(0.36, 0.0, 1.6),
		"pad": Color(0.75, 0.4, 1.0),
	},
}

signal destroyed(vid: int, by: int, occupants: Array)
signal respawned(vid: int)

var game = null
var breaker = null              # destruction/destruction.gd when there is no game (tests)
var vehicles: Array = []
var flight_seconds := FLY_MAX
var fence: ArenaBuilder.Fence
var respawn_time := 20.0
var void_y := -50.0
var no_flight := false          # racing: nothing lifts off, whatever is held
var hold := false               # racing: on the grid until the lights go out
var auto_respawn := true        # a client following the host's `vr` messages turns this off
var loose_ground := false       # dirt and gravel (arena_info): wider slides, dust instead of rubber
var _timers := {}               # vid -> seconds until it comes back

# ---------------------------------------------------------------- manager

const MARKS := 2400
var _skidmarks: MultiMeshInstance3D
var _next_mark := 0
var marks_laid := 0

func mark(from: Vector3, to: Vector3, normal: Vector3, width: float, strength := 1.0) -> void:
	if _skidmarks == null:
		var rubber := StandardMaterial3D.new()
		rubber.albedo_color = Color.WHITE
		rubber.vertex_color_use_as_albedo = true
		rubber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rubber.roughness = 0.9
		rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
		var quad := QuadMesh.new()
		quad.material = rubber
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = quad
		multi.instance_count = MARKS
		for i in MARKS:
			multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_skidmarks = MultiMeshInstance3D.new()
		_skidmarks.name = "SkidMarks"
		_skidmarks.multimesh = multi
		_skidmarks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skidmarks.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
		add_child(_skidmarks)
	var along := to - from
	var n := normal.normalized()
	var side := n.cross(along).normalized()
	var basis := Basis(side * width, along * 1.08, side.cross(along).normalized())
	_skidmarks.multimesh.set_instance_transform(_next_mark, Transform3D(basis, (from + to) * 0.5 + n * 0.02))
	# Black rubber on a road; on dirt, only a turned-up rut.
	var colour := Color(0.17, 0.11, 0.07, 0.5) if loose_ground else Color(0.02, 0.018, 0.018, 0.78)
	colour.a *= clampf(strength, 0.25, 1.0)
	_skidmarks.multimesh.set_instance_color(_next_mark, colour)
	_next_mark = (_next_mark + 1) % MARKS
	marks_laid += 1

func setup(game_ref, info: Dictionary) -> void:
	for v in vehicles:
		if is_instance_valid(v):
			remove_child(v)
			v.free()
	vehicles.clear()
	_timers.clear()
	game = game_ref
	# Vehicle maps already supply the same envelope for players and bots.
	fence = get_parent().get_node_or_null("Fence") as ArenaBuilder.Fence if get_parent() else null
	flight_seconds = clampf(float(info.get("vehicle_flight_seconds", FLY_MAX)), 0.0, 60.0)
	respawn_time = float(info.get("vehicle_respawn", 20.0))
	void_y = float(info.get("void_y", -50.0))
	loose_ground = bool(info.get("loose_ground", false))
	var list: Array = info.get("vehicle_spawns", [])
	for i in list.size():
		var entry: Dictionary = list[i]
		var kind := String(entry.get("kind", CAR))
		if not SPECS.has(kind):
			kind = CAR
		var ride: float = SPECS[kind]["ride"]
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		var at := Transform3D(Basis(Vector3.UP, float(entry.get("yaw", 0.0))), pos + Vector3.UP * ride)
		var v := HoverVehicle.new()
		v.configure(self, i, kind, at, void_y)
		# Paint is cosmetic and never touches handling. A race hands each car its own look; anywhere else a
		# vehicle's livery follows the map and its place in the list, so every machine paints the same.
		v.set_look(entry["look"] if entry.has("look") else Livery.for_arena(kind, int(game_ref.get("arena_choice")) if game_ref != null else 0, i))
		add_child(v)
		v.global_transform = at
		vehicles.append(v)

# The weather's wetness for the paint (0 where a map has none). Looked up once and kept.
var _weather = null
func wetness() -> float:
	if _weather == null or not is_instance_valid(_weather):
		_weather = get_parent().get_node_or_null("DistrictWeather") if get_parent() else null
	return float(_weather.get("wet")) if _weather != null else 0.0

func set_flight_seconds(seconds: float) -> void:
	flight_seconds = clampf(seconds, 0.0, 60.0)
	for v in vehicles:
		var remaining: float = float(v.fly_meter) / v.fly_max if v.fly_max > 0.0 else 1.0
		v.fly_max = flight_seconds
		v.fly_meter = flight_seconds * remaining

func all() -> Array:
	return vehicles.duplicate()

func by_id(vid: int):
	if vid < 0 or vid >= vehicles.size():
		return null
	return vehicles[vid]

func nearest_seat(at: Vector3, reach := 4.0) -> Dictionary:
	var best := {}
	var best_d := reach
	for v in vehicles:
		if not v.alive or not v.visible or v.global_position.distance_to(at) > reach + 5.0:
			continue
		for i in v.seats.size():
			if int(v.seats[i]["occupant"]) != EMPTY:
				continue
			var d: float = v.seat_point(i).distance_to(at)
			if d <= best_d:
				best_d = d
				best = {"vehicle": v, "seat": i}
	return best

func seat_of(fighter: int) -> Array:
	if fighter == EMPTY:
		return []
	for v in vehicles:
		for i in v.seats.size():
			if int(v.seats[i]["occupant"]) == fighter:
				return [v.vid, i]
	return []

func occupy(vid: int, seat: int, fighter: int) -> bool:
	var v = by_id(vid)
	if v == null or not v.alive or seat < 0 or seat >= v.seats.size() or fighter == EMPTY:
		return false
	var held := int(v.seats[seat]["occupant"])
	if held == fighter:
		return true
	if held != EMPTY:
		return false
	vacate(fighter)
	v.set_occupant(seat, fighter)
	return true

func vacate(fighter: int) -> void:
	if fighter == EMPTY:
		return
	for v in vehicles:
		for i in v.seats.size():
			if int(v.seats[i]["occupant"]) == fighter:
				v.set_occupant(i, EMPTY)

func occupancy() -> Array:
	var out: Array = []
	for v in vehicles:
		for i in v.seats.size():
			var who := int(v.seats[i]["occupant"])
			if who != EMPTY:
				out.append([v.vid, i, who])
	return out

func set_occupancy(list: Array) -> void:
	var want := {}
	for entry in list:
		if entry is Array and entry.size() >= 3:
			want[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])
	for v in vehicles:
		for i in v.seats.size():
			v.set_occupant(i, int(want.get(Vector2i(v.vid, i), EMPTY)))

func clear() -> void:
	for v in vehicles:
		for i in v.seats.size():
			v.set_occupant(i, EMPTY)

# Match restart: every seat empty, no respawn pending, every vehicle whole at its own spawn. Emits
# neither `destroyed` nor `respawned`.
func reset_all() -> void:
	clear()
	_timers.clear()
	for v in vehicles:
		v.revive(v.spawn)

# Brings one back now, at its spawn (a client applying the host's `vr`, or the timer below).
func respawn(vid: int) -> void:
	var v = by_id(vid)
	if v == null:
		return
	_timers.erase(vid)
	v.revive(v.spawn)
	respawned.emit(vid)

# Pose helper for callers that only hold the manager script.
static func pose_seated(parts: Dictionary, bike: bool) -> void:
	HoverVehicle.pose_seated(parts, bike)

func _wrecked(v, by: int) -> void:
	var held: Array = []
	for i in v.seats.size():
		var who := int(v.seats[i]["occupant"])
		if who != EMPTY:
			held.append(who)
		v.set_occupant(i, EMPTY)
	if auto_respawn:
		_timers[v.vid] = respawn_time
	destroyed.emit(v.vid, by, held)

func _physics_process(delta: float) -> void:
	if _timers.is_empty():
		return
	for vid in _timers.keys():
		_timers[vid] -= delta
		if _timers[vid] > 0.0:
			continue
		var v = by_id(vid)
		if v == null:
			_timers.erase(vid)
		elif v.spawn_clear():
			respawn(vid)
		else:
			_timers[vid] = 1.0   # something is parked on the spawn: try again shortly

# ---------------------------------------------------------------- the vehicle

class HoverVehicle extends CharacterBody3D:
	var vid := -1
	var kind := "car"
	var seats: Array = []
	var health := 1.0
	var max_health := 1.0
	var alive := true
	var local_control := true
	var spawn := Transform3D()
	var manager = null
	var spec: Dictionary = {}
	var void_y := -50.0

	var visual: Node3D
	var skin: MeshInstance3D
	var surfaces: Dictionary = {}
	var pad_mat: StandardMaterial3D
	var glow_light: OmniLight3D
	var shape_node: CollisionShape3D
	# Cosmetics only (see livery/livery.gd): none of these is read by the handling.
	var look: Array = []
	var paint_mat: ShaderMaterial
	var trim_mat: ShaderMaterial        # the black trim, so a sticker runs across the door seams
	var pad_colour := Color.WHITE
	var pad_tinted := false
	var _wet_wait := 0.0

	# Simulation state, readable for tests and the HUD.
	var grounded := false
	var ground_distance := 0.0
	var _min_distance := 9.0
	var ground_normal := Vector3.UP
	var _launched := false
	var _launch_time := 0.0
	var boost_meter := BOOST_MAX
	var boosting := false
	var boost_max := BOOST_MAX       # for the HUD: boost / boost_max
	var boost: float:
		get:
			return boost_meter
	var fly_max := FLY_MAX
	var fly_meter := FLY_MAX
	var limit := Vector3.INF
	var drifting := false
	var _landing := 0.0
	var _was_airborne := false
	var _last_vy := 0.0
	var _skid_gain := 0.0
	var flying := false
	var gliding := false
	var _was_boosting := false
	var yaw_rate := 0.0
	var recoveries := 0
	var last_hit: Dictionary = {}
	var last_by := -1
	var scrapes := 0

	var _step_frame := -1
	var _flip_time := 0.0
	var _stuck_time := 0.0
	var _boost_rest := 0.0
	var _slide := 0.0              # 1 on the handbrake, easing back to 0 as the tyres catch again
	var sliding := false            # in a ground slide, held by angle until the tyres have it again
	var slip_angle := 0.0           # from the way it is going round to the way it points (rad)
	var slip_amount := 0.0          # 0..1 how hard the tyres are sliding: smoke, marks and squeal follow it
	var _wheel := 0.0
	var _spin_held := 0.0
	var _swung_round := 0.0        # how far the nose has come round since the slide began (rad)
	var _surge := 0.0              # speed still to come from the last good drift (m/s)
	var _squeal: AudioStreamPlayer3D
	var _skid_smoke: CPUParticles3D
	var _flames: Array = []
	var tumbling := false            # off its cushion and rolling: the pilot gets it back on landing
	var spin := Vector3.ZERO         # how fast it is turning over, world axes (rad/s)
	var drift_charge := 0.0          # seconds of good drifting, spent as a kick on letting go
	var braking := false
	var flips_landed := 0
	var _righting := false
	var _tumble_time := 0.0
	var _air_time := 0.0             # seconds clear of the ground
	var _trick_ready := false        # the trick key has been let go since it was last used on the ground
	var _was_air := false
	var _roof_time := 0.0
	var _turned := 0.0
	var _trick := false
	var _tricking := false
	var _kick := 0.0
	var _lamps: Array = []
	var _lamp_paint: StandardMaterial3D
	var _wheel_fx: Array = []
	var _marks: Array = [null, null]
	var _flame_light: OmniLight3D
	var _throttle := 0.0
	var _prev_forward := 0.0
	var _accel := 0.0
	var _sleep := 0.0
	var _asleep := false
	var _bump_wait := 0.0
	var _time := 0.0
	var _ray: PhysicsRayQueryParameters3D
	var _exclude: Array[RID] = []
	var _bodies := {}
	var _hit_ok: Array = []
	var _hit_at: Array = []
	var _shape_q: PhysicsShapeQueryParameters3D
	var _capsule_q: PhysicsShapeQueryParameters3D
	var _lean := 0.0
	var _pitch := 0.0
	var _fx_shown := -1
	# Remote playback.
	var _snaps: Array = []
	var _clock := 0.0
	var _offset := 0.0
	var _has_offset := false
	# Damage and the wreck.
	var _smoke: CPUParticles3D
	var _fire: CPUParticles3D
	var _sparks: CPUParticles3D
	var _debris: CPUParticles3D
	var _flash: OmniLight3D
	var _ball: MeshInstance3D
	var _wreck_time := -1.0

	func configure(owner_manager, id: int, kind_name: String, at: Transform3D, fall_y: float) -> void:
		manager = owner_manager
		vid = id
		kind = kind_name
		spec = SPECS[kind]
		fly_max = manager.flight_seconds
		fly_meter = fly_max
		if manager.fence:
			var half: Vector2 = manager.fence.half
			var margin: float = spec.half.z
			limit = Vector3(half.x - margin, manager.fence.top - 2.0, half.y - margin)
		spawn = at
		void_y = fall_y
		name = "%s%d" % [String(spec["name"]).capitalize(), id]
		add_to_group("arena_vehicle")
		collision_layer = 1
		collision_mask = 1
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		floor_snap_length = 0.0
		safe_margin = 0.04
		process_physics_priority = 50   # after the game's own step, which calls drive()
		max_health = spec["health"]
		health = max_health
		seats = []
		for p in spec["seats"]:
			seats.append({"local": p, "driver": seats.is_empty(), "occupant": EMPTY})
		shape_node = CollisionShape3D.new()
		shape_node.name = "Hull"
		var box := BoxShape3D.new()
		box.size = spec["box"]
		shape_node.shape = box
		shape_node.position = spec["box_at"]
		add_child(shape_node)
		visual = Node3D.new()
		visual.name = "Visual"
		add_child(visual)
		var made: Array = Looks.mesh_of(kind)
		skin = MeshInstance3D.new()
		skin.name = "Body"
		skin.mesh = made[0]
		surfaces = made[1]
		visual.add_child(skin)
		pad_mat = (Looks.material("pad") as StandardMaterial3D).duplicate()
		skin.set_surface_override_material(surfaces["pad"], pad_mat)
		pad_colour = spec["pad"]
		glow_light = OmniLight3D.new()
		glow_light.name = "PadGlow"
		glow_light.light_color = pad_colour
		glow_light.omni_range = 3.2 if kind == CAR else 2.4
		glow_light.light_energy = 0.9
		glow_light.shadow_enabled = false
		glow_light.position = Vector3(0, -0.2, 0)
		visual.add_child(glow_light)
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = 1
		_hit_ok.resize(spec["probes"].size())
		_hit_at.resize(spec["probes"].size())
		_refresh_exclude()

	# Paint, graphics and underglow. Each vehicle gets a material of its own, so nothing leaks between them.
	func set_look(wanted) -> void:
		look = Livery.clean(kind, wanted)
		paint_mat = Livery.material(kind, look)
		trim_mat = Livery.material(kind, look, true)
		pad_colour = Livery.under_colour(kind, look, spec["pad"])
		pad_tinted = not pad_colour.is_equal_approx(spec["pad"])
		if glow_light != null:
			glow_light.light_color = pad_colour
		if skin != null and alive:
			skin.set_surface_override_material(surfaces["body"], paint_mat)
			skin.set_surface_override_material(surfaces["trim"], trim_mat)

	# -------------------------------------------------------------- driving

	func speed() -> float:
		return velocity.dot(-global_transform.basis.z)

	func drive(delta: float, input: Vector2, burst: bool, brake: bool, lift: bool = false, altitude := 1.0, trick := false) -> void:
		_trick = trick
		if not local_control or not alive or _step_frame == Engine.get_physics_frames():
			return
		if manager != null and manager.no_flight:
			lift = false
		if manager != null and manager.hold:
			input = Vector2.ZERO
			burst = false
			brake = true
		wake()
		_step(delta, clampf(-input.y, -1.0, 1.0), clampf(input.x, -1.0, 1.0), burst, brake, true, lift, clampf(altitude, -1.0, 1.0))

	func coast(delta: float) -> void:
		if not local_control or not alive or _step_frame == Engine.get_physics_frames():
			return
		if _asleep:
			# Parked and settled: look again now and then, in case something moved under it.
			_step_frame = Engine.get_physics_frames()
			if (Engine.get_physics_frames() + vid) % 30 != 0:
				return
		_step(delta, 0.0, 0.0, false, false, false)
		var settled: bool = grounded and velocity.length() < 0.05 and absf(yaw_rate) < 0.01 \
			and absf(ground_distance - float(spec["ride"])) < 0.05
		_sleep = _sleep + delta if settled else 0.0
		_asleep = _sleep > SLEEP_AFTER

	func wake() -> void:
		_asleep = false
		_sleep = 0.0

	var _owed := 0.0
	var _watched := true

	func _physics_process(delta: float) -> void:
		_time += delta
		if _asleep and alive and local_control and not _watched:
			var beat := Engine.get_physics_frames() + vid
			if beat % 16 != 0 and beat % 30 != 0:
				_owed += delta
				return
		_bump_wait = maxf(0.0, _bump_wait - delta)
		if not alive:
			_wreck_tick(delta)
		elif not local_control:
			_follow(delta)
		elif _step_frame != Engine.get_physics_frames():
			coast(delta)
		# Parked and still: its idle sway is worth a look now and then, not sixty times a second.
		_owed += delta
		if _asleep and alive and local_control and (Engine.get_physics_frames() + vid) % (4 if _watched else 16) != 0:
			return
		if _asleep:
			var eye := get_viewport().get_camera_3d()
			_watched = eye != null and eye.global_position.distance_squared_to(global_position) < 1600.0
		_damage_fx()
		_contact_fx(_owed)
		_look(_owed)
		_owed = 0.0

	func _step(dt: float, throttle: float, steer: float, burst: bool, brake: bool, driven: bool, lift: bool = false, altitude := 1.0) -> void:
		_step_frame = Engine.get_physics_frames()
		_throttle = throttle
		_sweep(dt)
		var b := global_transform.basis.orthonormalized()
		var up := b.y
		var upright := up.dot(Vector3.UP)
		_probe(b, upright)
		# A flip trick: well off the ground, a fresh press of the trick key with a direction throws it
		# over. The same key is the ground handbrake, so holding it across a bump must not.
		_air_time = 0.0 if grounded else _air_time + dt
		if not driven or not _trick:
			_trick_ready = true
		elif grounded:
			_trick_ready = false
		if driven and _trick and _trick_ready and not tumbling and _air_time > 0.2 and (absf(throttle) > 0.3 or absf(steer) > 0.3):
			toss(Vector3.ZERO, velocity.y)
			_tricking = true
			_trick_ready = false
		if tumbling:
			_tumble(dt, throttle, steer, brake and driven, driven)
			return
		var can_lift := driven and lift and upright > OVERTURNED and fly_max > 0.0
		var on_cushion := grounded and _min_distance < float(spec.ride) + 0.25
		flying = can_lift and fly_meter > 0.0 and (not on_cushion or altitude > 0.0)
		gliding = can_lift and not flying and not grounded
		_launch(dt, upright)
		# The hull leans to the ground under it (or levels slowly in the air), then turns.
		var new_up := up
		if upright > OVERTURNED:
			var target := ground_normal if grounded and not flying else Vector3.UP
			if grounded and not flying:
				# Keep the slope fore and aft, take only part of a sideways tilt.
				var side := b.x - Vector3.UP * b.x.y
				if side.length_squared() > 0.01:
					side = side.normalized()
					target = (target - side * target.dot(side) * (1.0 - float(spec.roll_follow))).normalized()
			# Faster at speed: at 34 m/s the foot of a 20 degree ramp is behind you in a tenth of a second.
			var rate: float = float(spec["align"]) + 0.6 * absf(velocity.dot(-b.z)) if grounded else (float(spec.flight_level) if flying or gliding else AIR_ALIGN)
			new_up = up.lerp(target, 1.0 - exp(-rate * dt)).normalized()
		var along := velocity.dot(-b.z)
		var air := flying or not grounded
		var sideways := velocity.dot(b.x)
		var planar := Vector2(along, sideways).length()
		# In the air the handbrake works at any speed; on the ground it needs some to break loose.
		var was_drifting := drifting
		drifting = driven and brake and (air or planar > (3.0 if drifting else DRIFT_MIN))
		braking = driven and (brake or (throttle < -0.05 and along > 0.5))
		var recovery: float = spec.air_recovery if air else spec.recovery
		slip_angle = _slip_of(velocity, -b.z)
		_wheel = move_toward(_wheel, steer, dt * STICK_RATE)
		var handbrake := driven and brake
		_ground_slide_state(air, handbrake, along, planar)
		var powered_slide := false
		if sliding:
			# Power keeps a slide going: throttle and lock, once the rear is already out.
			powered_slide = driven and not handbrake and throttle > 0.4 and absf(steer) > 0.3 \
				and _slide > 0.3 and absf(slip_angle) < 2.2
			var loose_to := 1.0 if handbrake else (float(spec.power_loose) if powered_slide else 0.0)
			_slide = move_toward(_slide, loose_to, dt * (float(spec.loose_in) if loose_to > _slide else recovery))
		else:
			_slide = move_toward(_slide, float(drifting), dt * (7.5 if drifting else recovery))
		var mag := lerpf(absf(along), planar, _slide)
		var top: float = spec.top
		var reach := clampf(mag / float(spec.turn_full), 0.0, 1.0)
		reach *= 1.0 - float(spec.top_loss) * clampf((mag - top * 0.5) / (top * 0.5), 0.0, 1.0)
		# Maintain steering through broadside. A corrective input turns the
		# nose back towards the velocity vector faster than adding more slip.
		var reverse := along < -0.1 and _slide < 0.05
		var counter := steer * sideways > 0.0 and absf(sideways) > 1.0
		reach *= 1.0 + float(spec.drift_assist) * (1.3 if counter else 1.0) * _slide
		if air:
			reach = minf(reach, 1.0) * (AIR_STEER if flying or gliding else AIR_TURN)
		var turn_to := -steer * float(spec.turn) * reach * (-1.0 if reverse else 1.0)
		if drifting and air:
			turn_to = _air_drift_turn(b, steer)
		elif sliding:
			turn_to = _drift_turn(dt, handbrake, powered_slide, steer, throttle, planar)
		# Donuts: handbrake and throttle from a near standstill swing the tail round.
		if driven and brake and grounded and throttle > 0.4 and absf(steer) > 0.4 and planar < 9.0:
			turn_to = -steer * float(spec.turn) * 2.1
		# A held slide builds a charge, in the air or on the ground; straightening out
		# afterwards spends it as a push along the way it is already going.
		var sideways_air := drifting and air and absf(sideways) > 5.0
		var sideways_road := sliding and absf(slip_angle) > 0.35 and absf(slip_angle) < 2.2
		if (sideways_air or sideways_road) and planar > 10.0:
			drift_charge = minf(2.4, drift_charge + dt)
		elif not drifting and not powered_slide and grounded and absf(slip_angle) < 0.2 and drift_charge > 0.0:
			if drift_charge > 0.6:
				_surge = 3.0 + drift_charge * 4.0
				_kick = 0.25 + drift_charge * 0.2
				boost_meter = minf(BOOST_MAX, boost_meter + drift_charge * 0.5)
			drift_charge = 0.0
		_kick = maxf(0.0, _kick - dt)
		if upright <= OVERTURNED:
			turn_to = 0.0
		var response: float = float(spec.yaw_response) if sliding else float(spec.steer_response) + (6.0 * _slide if counter else 0.0)
		yaw_rate = lerpf(yaw_rate, turn_to, 1.0 - exp(-response * dt))
		var fwd := -b.z
		fwd -= new_up * fwd.dot(new_up)
		if fwd.length_squared() < 1e-4:
			fwd = new_up.cross(b.x)
		fwd = fwd.normalized().rotated(new_up, yaw_rate * dt)
		var right := fwd.cross(new_up).normalized()
		global_transform.basis = Basis(right, new_up, -fwd).orthonormalized()

		var v := velocity
		var g := Vector3.DOWN * GRAVITY
		if grounded and not flying:
			# Coming down sideways lands loose and grips up over a moment, keeping the speed,
			# instead of the tyres biting at once.
			if _was_air:
				var side_speed := absf(v.dot(right))
				if side_speed > 3.0:
					_slide = maxf(_slide, minf(1.0, side_speed / float(spec.landing_slide)))
				yaw_rate = clampf(yaw_rate, -1.5, 1.5)
			_was_air = false
			if on_cushion and not lift:
				fly_meter = minf(fly_max, fly_meter + FLY_REFILL * dt)
			# In the hull's frame: forward, sideways and along its up. The velocity turns with the
			# hull, so it follows the ground's slope; the spring works along up only.
			var gn := g.dot(new_up)
			var f := v.dot(fwd)
			var l := v.dot(right)
			var n := v.dot(new_up)
			var pull := (g - new_up * gn) * SLOPE_GRAVITY * dt
			f += pull.dot(fwd)
			l += pull.dot(right)
			var push: float = -gn + float(spec["k"]) * (float(spec["ride"]) - ground_distance) - float(spec["c"]) * n
			n += (gn + maxf(push, 0.0)) * dt
			if _min_distance < MIN_CLEAR:
				# The bump stop: never let the hull reach the ground. Lifted by position, not
				# speed, so it cannot become a launch.
				move_and_collide(new_up * (MIN_CLEAR - _min_distance))
				n = maxf(n, 0.0)
			n = minf(n, MAX_PUSH_RISE if ground_distance < float(spec["ride"]) else MAX_RISE)
			if sliding:
				var motion := _drift_traction(f, l, throttle, burst, handbrake, dt, driven)
				f = motion.x
				l = motion.y
			else:
				var motion := _traction(f, l, false, dt)
				f = _drive_speed(motion.x, throttle, burst, brake, dt, driven)
				l = motion.y
			if (sliding or drifting) and not boosting and absf(l) > 5.0:
				boost_meter = minf(BOOST_MAX, boost_meter + dt * 0.9)
			v = fwd * f + right * l + new_up * n
			if _surge > 0.0:
				var flat := Vector3(v.x, 0.0, v.z)
				var add := minf(_surge, SURGE_RATE * dt)
				_surge -= add
				if flat.length() > 3.0 and flat.length() < float(spec.boost_top):
					v += flat.normalized() * add
		else:
			var level := Vector3(fwd.x, 0, fwd.z).normalized()
			var cross_axis := level.cross(Vector3.UP)
			var powered := flying or gliding
			_was_air = true
			# A launch keeps its ballistic path unless the pilot commands
			# thrust or drift. Boost uses the same tank and kick in either medium.
			if drifting:
				v = _air_drift_velocity(v, level, throttle, burst, dt, driven)
			elif powered or _slide > 0.0 or burst:
				var motion := _traction(v.dot(level), v.dot(cross_axis), true, dt)
				var f := _drive_speed(motion.x, throttle, burst, false, dt, driven)
				v = level * f + cross_axis * motion.y + Vector3.UP * v.y
			else:
				_was_boosting = false
				boosting = false
			if flying:
				fly_meter = maxf(0.0, fly_meter - dt)
				if fly_meter < 0.0001:
					fly_meter = 0.0
				var climb := altitude * FLY_CLIMB
				# Brake before reaching the top, including on low-ceiling maps.
				climb = minf(climb, maxf(0.0, limit.y - global_position.y) * 1.8)
				v.y = move_toward(v.y, climb, float(spec.lift_accel) * dt)
			elif gliding:
				v.y = move_toward(v.y, -GLIDE_FALL, GRAVITY * dt)
			else:
				v += g * dt
		if _slide > 0.0:
			# Repeated yaw and thrust must never pump unlimited sideways speed.
			var horizontal := Vector2(v.x, v.z).limit_length(float(spec.boost_top))
			v.x = horizontal.x
			v.z = horizontal.y
		if not boosting:
			_boost_rest -= dt
			if _boost_rest <= 0.0:
				boost_meter = minf(BOOST_MAX, boost_meter + BOOST_REFILL * dt)
		v.y = minf(v.y, MAX_VY)
		velocity = v
		var before := v
		move_and_slide()
		_collide(before, fwd)
		var nf := velocity.dot(fwd)
		_accel = clampf((nf - _prev_forward) / dt, -40.0, 40.0)
		_prev_forward = nf
		_watch(dt, throttle)
		_contain()

	# A ground slide starts on the handbrake with some speed forward, and lasts until the rear
	# has its grip back and the nose is back on the path, or it has come right round.
	func _ground_slide_state(air: bool, handbrake: bool, along: float, planar: float) -> void:
		if not sliding:
			if drifting and not air and along > 1.0:
				sliding = true
				_spin_held = 0.0
				_swung_round = 0.0
			return
		var caught := not handbrake and _slide < 0.06 and absf(slip_angle) < 0.14
		var backwards := not handbrake and absf(slip_angle) > 2.6
		if air or planar < 3.0 or caught or backwards:
			sliding = false

	# The turn rate while sliding: the path's own, plus whatever brings the nose to the angle asked
	# for. Lock asks for an angle into the corner, the other lock for the other way (an S bend),
	# a centred wheel for none. Full lock with no throttle, held, lets it swing right round.
	func _drift_turn(dt: float, handbrake: bool, powered_slide: bool, steer: float, throttle: float, planar: float) -> float:
		var spinning := handbrake and absf(steer) > 0.7 and absf(throttle) < 0.1
		_spin_held = _spin_held + dt if spinning else 0.0
		var swung := _spin_held > float(spec.spin_after)
		var path := _path_rate(slip_angle, planar) * (SPIN_PULL if swung else 1.0)
		var want := 0.0
		if handbrake:
			want = -_wheel * float(spec.drift_angle)
		elif powered_slide:
			want = -_wheel * float(spec.power_angle)
		_swung_round += yaw_rate * dt
		if swung:
			# Stop once it faces back the way it came: that is the 180.
			if absf(slip_angle) > 3.0 or absf(_swung_round) > 2.9:
				return path
			return -signf(steer) * float(spec.spin_rate)
		var most: float = spec.drift_rate
		return path + clampf((want - slip_angle) * float(spec.drift_hold), -most, most)

	# How fast the sliding tyres bend the path after the nose (rad/s). Most by about 30 degrees.
	func _path_rate(slip: float, speed_now: float) -> float:
		var pull: float = float(spec.drift_pull) * (DIRT_GRIP if manager != null and manager.loose_ground else 1.0)
		return signf(slip) * minf(absf(sin(slip)) / 0.48, 1.0) * pull / maxf(speed_now, 8.0)

	# Speed and direction while sliding, in the hull's forward/sideways frame after it has turned.
	# The path bends after the nose and the speed is mostly kept: the tyres scrub some off with the
	# angle, the handbrake takes a little, and the throttle still drives.
	func _drift_traction(f: float, l: float, throttle: float, burst: bool, handbrake: bool, dt: float, driven: bool) -> Vector2:
		var now := Vector2(f, l).length()
		if now < 0.5:
			return Vector2(f, l)
		# Angles here run the same way as slip_angle: positive is the nose to the left of the path.
		var slip := atan2(l, f)
		slip -= _path_rate(slip, now) * (SPIN_PULL if _spin_held > float(spec.spin_after) else 1.0) * dt
		if absf(slip) < PI * 0.5:
			# As the rear comes back it pulls the path onto the nose, gently at first.
			var grip: float = float(spec.grip) * (DIRT_GRIP if manager != null and manager.loose_ground else 1.0)
			slip *= exp(-grip * pow(1.0 - _slide, 2.0) * dt)
		var next := now
		if absf(slip) > 1.75 and throttle > 0.05:
			# Going backwards with the throttle down: the wheels are fighting the slide.
			next = move_toward(now, 0.0, float(spec.brake) * 0.6 * dt)
		else:
			next = _drive_speed(now, throttle, burst, false, dt, driven)
			if next > now:
				next = now + (next - now) * (1.0 - 0.35 * absf(sin(slip)))
				if not boosting:
					next = minf(next, maxf(now, float(spec.top) * SLIDE_TOP))
			if handbrake and throttle > 0.4 and absf(_wheel) > 0.7 and now < DONUT_BELOW:
				# A donut: the power goes into spinning, not into getting anywhere.
				next = minf(next, maxf(DONUT_SPEED, now - 12.0 * dt))
		var scrub := float(spec.drift_scrub) * absf(sin(slip)) + (float(spec.handbrake) if handbrake else 0.0)
		next = move_toward(next, 0.0, scrub * _slide * dt)
		return Vector2(cos(slip), sin(slip)) * next

	# The angle from the way it is going round to the way it points, about the world's up.
	func _slip_of(v: Vector3, nose: Vector3) -> float:
		var way := Vector3(v.x, 0.0, v.z)
		var flat := Vector3(nose.x, 0.0, nose.z)
		if way.length() < 4.0 or flat.length_squared() < 0.01:
			return 0.0
		return way.signed_angle_to(flat, Vector3.UP)

	# An air drift is flown by its angle: the stick asks for one, the nose swings there at a limited
	# rate and then turns with the flight path. Stick centred holds what you have.
	func _air_drift_turn(b: Basis, steer: float) -> float:
		var most: float = spec.slip_max
		var limit_rate: float = spec.slip_yaw
		if Vector2(velocity.x, velocity.z).length() < 6.0:
			return -steer * limit_rate
		var slip := _slip_of(velocity, -b.z)
		var want := clampf(slip, -most, most)
		if absf(steer) > 0.1:
			want = -steer * most
		var path := float(spec.slip_curve) * clampf(slip / most, -1.0, 1.0)
		return path + clampf((want - slip) * 4.0, -limit_rate, limit_rate)

	# The flight path bends after the nose and the speed stays, bar a little scrub. The handbrake
	# itself takes nothing off up here; throttle, boost and reverse still work along the path.
	func _air_drift_velocity(v: Vector3, nose: Vector3, throttle: float, burst: bool, dt: float, driven: bool) -> Vector3:
		var way := Vector3(v.x, 0.0, v.z)
		var speed_now := way.length()
		if speed_now < 2.0:
			way = nose
		var slip := _slip_of(v, nose)
		way = way.normalized().rotated(Vector3.UP, clampf(slip / float(spec.slip_max), -1.0, 1.0) * float(spec.slip_curve) * dt)
		var next := maxf(0.0, _drive_speed(speed_now, throttle, burst, false, dt, driven))
		next *= exp(-float(spec.slip_scrub) * absf(sin(slip)) * dt)
		return way * next + Vector3.UP * v.y

	# Apply grip to the lateral component only. While the grip comes back
	# transfer part of the lost lateral energy into roll in the new heading.
	func _traction(f: float, l: float, air: bool, dt: float) -> Vector2:
		var grip: float = spec.air_grip if air else spec.grip
		var loose: float = spec.air_drift if air else spec.drift_grip
		var lateral := l * exp(-lerpf(grip, loose, _slide) * dt)
		if _slide > 0.0 and not drifting and absf(f) > 0.5:
			f = signf(f) * sqrt(f*f + 0.78 * (l*l - lateral*lateral))
		return Vector2(f, lateral)

	func _contain() -> void:
		var at := global_position
		var inside := Vector3(clampf(at.x, -limit.x, limit.x), minf(at.y, limit.y), clampf(at.z, -limit.z, limit.z))
		if inside == at:
			return
		for axis in 3:
			if inside[axis] != at[axis] and velocity[axis] * (at[axis] - inside[axis]) > 0.0:
				velocity[axis] = 0.0
		global_position = inside

	# Use the same touchdown and slide cues for a local hull or a buffered copy.
	func _contact_fx(dt: float) -> void:
		var airborne := flying or not grounded
		_landing = move_toward(_landing, 0.0, dt * 3.8)
		if alive and _was_airborne and not airborne and _last_vy < -3.0:
			_landing = clampf(-_last_vy / 14.0, 0.0, 1.0)
			if manager.game:
				manager.game._play_cue_3d("impact", global_position)
		_last_vy = velocity.y
		_was_airborne = alive and airborne
		# How hard the tyres are really working: sideways speed and angle together, so an ordinary
		# fast corner stays clean and a slide does not.
		var lateral := absf(velocity.dot(global_transform.basis.x))
		var flat := Vector2(velocity.x, velocity.z).length()
		var angle := absf(_slip_of(velocity, -global_transform.basis.z))
		var on_road := alive and not airborne and not tumbling
		var want := 0.0
		if on_road:
			want = smoothstep(3.0, 14.0, lateral) * smoothstep(0.12, 0.45, angle)
			if braking and absf(speed()) > 9.0:
				want = maxf(want, 0.3)
			if drifting and _throttle > 0.4 and flat < 12.0:
				want = maxf(want, 0.7)     # donuts and launches: the wheels spinning
			if _landing > 0.58:
				want = maxf(want, 0.6)
		slip_amount = move_toward(slip_amount, want, dt * (6.0 if want > slip_amount else 3.5))
		var dust: bool = manager.loose_ground and on_road and flat > 14.0
		_skid(maxf(slip_amount, 0.22 if dust else 0.0))
		_tyres(on_road and slip_amount > 0.22)
		if not manager.game:
			return
		var gain := slip_amount if alive and not airborne else 0.0
		_skid_gain = move_toward(_skid_gain, gain if gain > 0.12 else 0.0, dt * 5.0)
		if _skid_gain > 0.0:
			if not _squeal:
				_squeal = AudioStreamPlayer3D.new()
				_squeal.stream = Sounds.of("squeal")
				_squeal.bus = "SFX"
				_squeal.max_distance = 70.0
				_squeal.unit_size = 8.0
				add_child(_squeal)
			# Rubber squeals on a road and only hisses through dirt.
			var base_pitch := (0.55 if manager.loose_ground else 0.8) + (0.0 if kind == CAR else 0.2)
			_squeal.pitch_scale = base_pitch + clampf(flat / 60.0, 0.0, 0.5) + _skid_gain * 0.12
			_squeal.volume_db = linear_to_db(_skid_gain * (0.12 if manager.loose_ground else 0.28))
			if not _squeal.playing:
				_squeal.play()
		elif _squeal and _squeal.playing:
			_squeal.stop()

	# Smoke off the back while the vehicle is going sideways.
	func _skid(amount: float) -> void:
		var on := amount > 0.04
		if _skid_smoke == null:
			if not on:
				return
			_skid_smoke = CPUParticles3D.new()
			var puff := QuadMesh.new()
			puff.size = Vector2(0.9, 0.9)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mat.vertex_color_use_as_albedo = true
			var fade := GradientTexture2D.new()
			fade.fill = GradientTexture2D.FILL_RADIAL
			fade.fill_from = Vector2(0.5, 0.5)
			fade.fill_to = Vector2(1.0, 0.5)
			var ramp := Gradient.new()
			ramp.set_color(0, Color.WHITE)
			ramp.set_color(1, Color(1, 1, 1, 0))
			fade.gradient = ramp
			mat.albedo_texture = fade
			puff.material = mat
			_skid_smoke.mesh = puff
			var density: float = manager.game.settings.effects_scale() if manager.game else 1.0
			_skid_smoke.amount = roundi(110 * density)
			_skid_smoke.lifetime = 1.2
			_skid_smoke.local_coords = false
			_skid_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			_skid_smoke.emission_box_extents = Vector3(float((spec["half"] as Vector3).x), 0.05, 0.2)
			_skid_smoke.position = Vector3(0, 0.1 - float(spec.ride), float((spec["half"] as Vector3).z) * 0.85)
			_skid_smoke.direction = Vector3.UP
			_skid_smoke.initial_velocity_min = 0.6
			_skid_smoke.initial_velocity_max = 2.0
			_skid_smoke.gravity = Vector3(0, 0.8, 0)
			_skid_smoke.scale_amount_min = 0.8
			_skid_smoke.scale_amount_max = 3.4
			var colours := Gradient.new()
			var dirt: bool = manager.loose_ground
			colours.set_color(0, Color(0.86, 0.72, 0.52, 0.8) if dirt else Color(0.85, 0.83, 0.8, 0.65))
			colours.set_color(1, Color(0.6, 0.47, 0.32, 0.0) if dirt else Color(0.62, 0.6, 0.68, 0.0))
			_skid_smoke.color_ramp = colours
			add_child(_skid_smoke)
		_skid_smoke.emitting = on
		if on:
			# Thin wisps at the edge of grip, a thick cloud fully sideways.
			_skid_smoke.color = Color(1, 1, 1, 0.3 + 0.7 * clampf(amount, 0.0, 1.0))
			_skid_smoke.scale_amount_max = 1.5 + 2.2 * clampf(amount, 0.0, 1.0)

	func _launch(dt: float, upright: float) -> void:
		if _launched:
			_launch_time += dt
			var landed: bool = grounded and _launch_time > LAUNCH_MIN_AIR and _min_distance < float(spec["ride"]) + 0.2
			if landed or flying or upright <= OVERTURNED or (grounded and _min_distance < MIN_CLEAR + 0.1):
				_launched = false
			else:
				grounded = false
			return
		if not grounded or flying:
			return
		var flat := Vector3(velocity.x, 0.0, velocity.z)
		if flat.length() < LAUNCH_SPEED:
			return
		var ahead := flat.normalized()
		var space := get_world_3d().direct_space_state
		var from := global_position + ahead * (float((spec["half"] as Vector3).z) + 1.2) + Vector3.UP * PROBE_UP
		_ray.from = from
		_ray.to = from + Vector3.DOWN * (PROBE_UP + PROBE_LEN + 2.0)
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or (hit.normal as Vector3).dot(ahead) > LAUNCH_DROP:
			_launched = true
			_launch_time = 0.0
			grounded = false

	func _drive_speed(f: float, throttle: float, burst: bool, brake: bool, dt: float, driven: bool) -> float:
		boosting = false
		var top: float = spec["top"]
		if driven and burst and throttle > 0.1 and boost_meter > 0.0:
			boosting = true
			top = spec["boost_top"]
			boost_meter = maxf(0.0, boost_meter - dt)
			_boost_rest = BOOST_DELAY
			if not _was_boosting and f > 2.0:
				f = minf(f + BOOST_SHOVE, top)
		_was_boosting = boosting
		if throttle > 0.05:
			if f < -0.5:
				f = move_toward(f, 0.0, float(spec["brake"]) * dt)
			else:
				var target := throttle * top
				if f < target:
					var a: float = float(spec["accel"]) * (1.0 - 0.65 * clampf(f / top, 0.0, 1.0)) * (BOOST_KICK if boosting else 1.0)
					f = minf(f + a * dt, target)
				else:
					f = move_toward(f, target, (float(spec["coast"]) + float(spec["drag"]) * f) * dt * 2.0)
		elif throttle < -0.05:
			if f > 0.5:
				f = move_toward(f, 0.0, float(spec["brake"]) * dt)
			else:
				f = move_toward(f, throttle * float(spec["reverse"]), float(spec["accel"]) * 0.8 * dt)
		else:
			var decel: float = float(spec["coast"]) + float(spec["drag"]) * absf(f)
			if not driven and absf(f) > 1.5:
				decel = ROLL_DECEL
			if absf(f) < 1.5:
				decel += 4.0   # holds it still when parked, on a slope too
			f = move_toward(f, 0.0, decel * dt)
		if brake:
			# On the ground the handbrake only scrubs a little (the slide is the point);
			# in the air there are no tyres to hold you back, so it brakes the hull properly.
			var rate := 8.0
			if drifting:
				rate = 12.0 if not grounded else float(spec.handbrake)
			f = move_toward(f, 0.0, rate * dt)
		return f

	# Casts the probes down from the hull. Sets grounded, ground_distance (from the hull floor, the
	# mean of the hits) and ground_normal (the plane through the hits, or their mean normal).
	func _probe(b: Basis, upright: float) -> void:
		grounded = false
		_min_distance = 9.0
		if upright <= OVERTURNED or not is_inside_tree():
			return
		var space := get_world_3d().direct_space_state
		var up := b.y
		var ahead := Vector3(velocity.x, 0.0, velocity.z) * LOOKAHEAD
		if ahead.length() > 2.0:
			ahead = ahead.normalized() * 2.0
		var probes: Array = spec["probes"]
		var hits := 0
		var dsum := 0.0
		var nsum := Vector3.ZERO
		for i in probes.size():
			var origin: Vector3 = global_position + b * (probes[i] as Vector3) + ahead
			var from := origin + up * PROBE_UP
			_ray.from = from
			_ray.to = origin - up * PROBE_LEN
			var hit := space.intersect_ray(_ray)
			_hit_ok[i] = not hit.is_empty()
			if hit.is_empty():
				continue
			_hit_at[i] = hit.position
			var d := from.distance_to(hit.position) - PROBE_UP
			dsum += d
			_min_distance = minf(_min_distance, d)
			nsum += hit.normal
			hits += 1
		if hits == 0:
			return
		grounded = true
		ground_distance = dsum / hits
		var n := nsum.normalized()
		if hits == probes.size():
			var plane := Vector3.ZERO
			if probes.size() == 4:
				plane = (_hit_at[0] - _hit_at[3]).cross(_hit_at[1] - _hit_at[2])
			else:
				plane = (_hit_at[1] - _hit_at[0]).cross(_hit_at[2] - _hit_at[0])
			if plane.length_squared() > 1e-6:
				plane = plane.normalized()
				if plane.dot(up) < 0.0:
					plane = -plane
				if plane.dot(Vector3.UP) > 0.5:
					n = (plane * 0.7 + n * 0.3).normalized()
		ground_normal = n

	# A wall takes speed off by how squarely it is hit: head-on is a stop, a glancing scrape keeps
	# most of it (move_and_slide has already slid it along) and turns the nose along the wall.
	# Another vehicle is a collision between two bodies: both are pushed and both can be hurt.
	func _collide(before: Vector3, fwd: Vector3) -> void:
		for i in get_slide_collision_count():
			var hit := get_slide_collision(i)
			var other = hit.get_collider()
			var nrm := hit.get_normal()
			if other is HoverVehicle:
				_bump(other, nrm, before)
				continue
			# Floating move_and_slide() moves along the surface but leaves velocity alone: take the
			# part going into the surface off here.
			var into_now := velocity.dot(nrm)
			if into_now < 0.0:
				velocity -= nrm * into_now
			if absf(nrm.y) > WALL_Y:
				scrapes += 1   # the hull itself touched a floor: the cushion should have prevented it
				continue
			var flat_n := Vector3(nrm.x, 0.0, nrm.z).normalized()
			var flat_f := Vector3(fwd.x, 0.0, fwd.z).normalized()
			var square := absf(flat_f.dot(flat_n))
			var was := Vector2(before.x, before.z).length()
			velocity *= 1.0 - 0.45 * square
			var into := -before.dot(flat_n)
			if square > 0.7 and into > 3.0:
				velocity += flat_n * into * 0.12
			last_hit = {"square": square, "before": was, "after": Vector2(velocity.x, velocity.z).length(),
				"frame": Engine.get_physics_frames()}
			# A real crash throws the hull, but it takes real speed now: these used to
			# trip at half of top speed, which made every wall a roll.
			if (into > float(spec.crash_glance) and square < 0.6) or into > float(spec.crash_head):
				velocity += flat_n * into * 0.35
				toss(flat_n.cross(Vector3.UP) * clampf(into * 0.28, 5.0, 9.5), clampf(into * 0.26, 4.0, 8.5))
				break
			var flat_v := Vector3(velocity.x, 0.0, velocity.z)
			if square < 0.8 and before.dot(fwd) > 2.0 and flat_v.length() > 1.0:
				var angle := flat_f.signed_angle_to(flat_v.normalized(), Vector3.UP)
				global_transform.basis = global_transform.basis.rotated(Vector3.UP, angle * 0.3).orthonormalized()
			wake()
			break

	func _bump(other, nrm: Vector3, before: Vector3) -> void:
		if _bump_wait > 0.0 or other._bump_wait > 0.0:
			return
		var closing: float = (before - other.velocity).dot(-nrm)
		if closing <= 0.5:
			return
		var m1: float = spec["mass"]
		var m2: float = other.spec["mass"]
		var j := closing * 1.25 / (1.0 / m1 + 1.0 / m2)
		velocity += nrm * (before.dot(nrm) - velocity.dot(nrm) + j / m1)
		if other.local_control and other.alive:
			other.velocity -= nrm * (j / m2)
			other.wake()
		_bump_wait = 0.25
		other._bump_wait = 0.25
		wake()
		if closing > maxf(float(spec.bump_toss), float(other.spec.bump_toss)):
			# The lighter one goes over (both, between equals) — but only a real hit.
			if m1 <= m2:
				toss(Vector3.UP.cross(nrm) * closing * 0.24, 5.5)
			if m2 <= m1:
				other.toss(Vector3.UP.cross(-nrm) * closing * 0.3, 7.0)
		if closing > BUMP_HARM:
			var harm := (closing - BUMP_HARM) * 5.0
			var mine := int(seats[0]["occupant"])
			var theirs := int(other.seats[0]["occupant"])
			damage(harm * m2 / (m1 + m2), theirs, global_position)
			if other.local_control:
				other.damage(harm * m1 / (m1 + m2), mine, other.global_position)

	func _watch(dt: float, throttle: float) -> void:
		if global_position.y < void_y:
			wreck(-1)
			return
		var upright := global_transform.basis.y.dot(Vector3.UP)
		_flip_time = _flip_time + dt if upright < OVERTURNED and not tumbling else 0.0
		_stuck_time = _stuck_time + dt if grounded and not flying and absf(throttle) > 0.3 and velocity.length() < 1.0 else 0.0
		if _flip_time > FLIP_WAIT or _stuck_time > STUCK_WAIT:
			recover()

	static func fwd_of(b: Basis) -> Vector3:
		var f := Vector3(-b.z.x, 0.0, -b.z.z)
		return f.normalized() if f.length_squared() > 0.001 else Vector3.FORWARD

	# Throw it: it rolls and bounces until it comes down, then rights itself.
	func toss(turning: Vector3, hop: float) -> void:
		if not alive or not local_control or not is_inside_tree():
			return
		tumbling = true
		_righting = false
		_tricking = false
		spin = turning
		velocity.y = maxf(velocity.y, hop)
		grounded = false
		flying = false
		gliding = false
		drifting = false
		sliding = false
		_surge = 0.0
		boosting = false
		drift_charge = 0.0
		_tumble_time = 0.0
		_roof_time = 0.0
		_turned = 0.0
		wake()

	# Whatever this hull has the momentum to break is broken before it moves into it.
	func _sweep(dt: float) -> void:
		if manager == null:
			return
		var breaker = manager.game.destruction if manager.game else manager.breaker
		if is_instance_valid(breaker):
			breaker.sweep(self, dt)

	func _tumble(dt: float, throttle: float, steer: float, hop_now: bool, driven: bool) -> void:
		_tumble_time += dt
		_sweep(dt)
		var middle: float = (spec["box_at"] as Vector3).y
		var b := global_transform.basis.orthonormalized()
		var pivot := global_position + b.y * middle
		if _righting:
			var f := fwd_of(b)
			b = b.slerp(Basis(Vector3.UP, atan2(-f.x, -f.z)), 1.0 - exp(-8.0 * dt))
		else:
			if _tricking:
				if _trick and driven:
					# W pitches the nose down, S pulls it back, A and D barrel roll.
					var want := b.x * -throttle * 7.5 + b.z * -steer * 8.5
					spin = spin.lerp(want, 1.0 - exp(-7.0 * dt))
				else:
					# Let go and it swings back towards its wheels, so a flip can be landed.
					spin *= exp(-5.0 * dt)
					var lean := b.y.cross(Vector3.UP)
					if lean.length_squared() < 0.001 and b.y.y < 0.0:
						lean = b.z
					if lean.length_squared() > 0.001:
						b = Basis(lean.normalized(), minf(b.y.angle_to(Vector3.UP), 4.5 * dt)) * b
			if spin.length() > 0.01:
				b = (Basis(spin.normalized(), spin.length() * dt) * b).orthonormalized()
				_turned += spin.length() * dt
		global_transform = Transform3D(b, pivot - b.y * middle)
		velocity.y = minf(velocity.y - GRAVITY * dt, MAX_VY)
		var hit := move_and_collide(velocity * dt)
		if hit:
			var n := hit.get_normal()
			var into := -velocity.dot(n)
			if into > 0.0:
				velocity += n * into * 1.3
				var slide := velocity - n * velocity.dot(n)
				velocity -= slide * minf(1.0, 2.2 * dt)
				if into > 3.0:
					spin = spin * 0.75 + n.cross(slide) * 0.07
					_tricking = false
				if into > 13.0:
					if manager.game:
						manager.game._play_cue_3d("impact", global_position)
					damage((into - 13.0) * 2.5, last_by, hit.get_position())
					if not alive:
						return
			if n.y > 0.6:
				if b.y.y > 0.72 and spin.length() < 6.0:
					_land_tumble()
					return
				if into < 5.0:
					spin *= exp(-5.0 * dt)
					velocity.x *= exp(-1.5 * dt)
					velocity.z *= exp(-1.5 * dt)
					_roof_time += dt
					if _roof_time > 0.8 or (hop_now and _roof_time > 0.15):
						_righting = true
						velocity.y = 8.0
		if _righting and b.y.y > 0.97:
			_land_tumble()
		_accel = 0.0
		_watch(dt, 0.0)
		_contain()
		if _tumble_time > 7.0:
			tumbling = false
			recover()

	func _land_tumble() -> void:
		tumbling = false
		# A full turn brought down on its wheels is paid in boost.
		if _turned > 5.4 and not _righting:
			flips_landed += 1
			boost_meter = BOOST_MAX
			_kick = 0.5
			velocity += fwd_of(global_transform.basis) * 7.0
		spin = Vector3.ZERO
		_righting = false
		_tricking = false

	# Upright, nose where it was pointing, lifted clear, still.
	func recover() -> void:
		tumbling = false
		spin = Vector3.ZERO
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.01:
			fwd = global_transform.basis.y
			fwd.y = 0.0
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		var basis_up := Basis(Vector3.UP, atan2(-fwd.x, -fwd.z))
		var at := global_position + Vector3.UP * 1.5
		for lift in [1.5, 3.0, 4.5, 6.0]:
			at = global_position + Vector3.UP * lift
			if _clear_at(Transform3D(basis_up, at)):
				break
		global_transform = Transform3D(basis_up, at)
		velocity = Vector3.ZERO
		yaw_rate = 0.0
		_flip_time = 0.0
		_stuck_time = 0.0
		_prev_forward = 0.0
		recoveries += 1
		wake()

	func _clear_at(at: Transform3D) -> bool:
		if not is_inside_tree():
			return true
		if _shape_q == null:
			_shape_q = PhysicsShapeQueryParameters3D.new()
			_shape_q.shape = shape_node.shape
			_shape_q.collision_mask = 1
		_shape_q.exclude = _exclude
		_shape_q.transform = at * Transform3D(Basis(), shape_node.position)
		return get_world_3d().direct_space_state.intersect_shape(_shape_q, 1).is_empty()

	func spawn_clear() -> bool:
		return _clear_at(spawn)

	# -------------------------------------------------------------- seats

	func set_occupant(seat: int, fighter: int) -> void:
		if seat < 0 or seat >= seats.size():
			return
		if int(seats[seat]["occupant"]) == fighter:
			return
		seats[seat]["occupant"] = fighter
		if fighter == EMPTY:
			detach_body(seat)
		wake()

	# The occupant's own physics body: the vehicle and it stop colliding with each other and the
	# probes look through it. The lead calls this after occupy() (a bike rider would otherwise sit in
	# the bike's collider); vacate() and a wreck undo it.
	func attach_body(seat: int, body: PhysicsBody3D) -> void:
		if body == null or seat < 0 or seat >= seats.size():
			return
		detach_body(seat)
		_bodies[seat] = body
		add_collision_exception_with(body)
		body.add_collision_exception_with(self)
		_refresh_exclude()

	func detach_body(seat: int) -> void:
		if not _bodies.has(seat):
			return
		var body = _bodies[seat]
		_bodies.erase(seat)
		if is_instance_valid(body):
			remove_collision_exception_with(body)
			body.remove_collision_exception_with(self)
		_refresh_exclude()

	func _refresh_exclude() -> void:
		_exclude = [get_rid()]
		for seat in _bodies:
			if is_instance_valid(_bodies[seat]):
				_exclude.append(_bodies[seat].get_rid())
		_ray.exclude = _exclude

	func seat_transform(seat: int) -> Transform3D:
		var local: Vector3 = seats[clampi(seat, 0, seats.size() - 1)]["local"]
		return visual.global_transform * Transform3D(Basis(), local)

	# Roughly where the seated hips are: what nearest_seat measures to.
	func seat_point(seat: int) -> Vector3:
		return seat_transform(seat) * Vector3(0, 0.72, 0)

	func eye(seat: int) -> Vector3:
		return seat_transform(seat) * (spec["eye"] as Vector3)

	func chase_point(seat: int) -> Vector3:
		var back := global_transform.basis.z
		back.y = 0.0
		if back.length_squared() < 0.01:
			back = Vector3.BACK
		var far: Vector2 = spec["chase"]
		var lift := far.y + (0.5 if seat == 2 else 0.0)
		return global_position + back.normalized() * far.x + Vector3.UP * lift

	# Somewhere a standing player fits: beside their own door first, then the other side, behind,
	# in front. Clear of everything, on ground, and reachable from the seat without a wall between.
	func safe_exit(seat: int) -> Vector3:
		if not is_inside_tree():
			return Vector3.INF
		var space := get_world_3d().direct_space_state
		var b := global_transform.basis
		var side := Vector3(b.x.x, 0.0, b.x.z).normalized()
		var ahead := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
		var half: Vector3 = spec["half"]
		var out_side := half.x + 0.8
		var out_end := half.z + 0.9
		var local: Vector3 = seats[clampi(seat, 0, seats.size() - 1)]["local"]
		var first := -1.0 if local.x < -0.1 else 1.0
		var along := ahead * -local.z
		var spots: Array = [side * first * out_side + along, -side * first * out_side + along, -ahead * out_end, ahead * out_end]
		if kind == CAR and seat == 2:
			spots = [-ahead * out_end, side * out_side - ahead * 1.4, -side * out_side - ahead * 1.4, ahead * out_end]
		if _capsule_q == null:
			var capsule := CapsuleShape3D.new()
			capsule.radius = 0.45
			capsule.height = 1.8
			_capsule_q = PhysicsShapeQueryParameters3D.new()
			_capsule_q.shape = capsule
			_capsule_q.collision_mask = 1
		_capsule_q.exclude = _exclude
		var from := seat_point(seat)
		for off in spots:
			var base: Vector3 = global_position + off
			_ray.from = base + Vector3.UP * 1.5
			_ray.to = base + Vector3.DOWN * 3.5
			var ground := space.intersect_ray(_ray)
			if ground.is_empty() or (ground.normal as Vector3).y < 0.7:
				continue
			var feet: Vector3 = ground.position
			var middle := feet + Vector3.UP * 0.96
			_capsule_q.transform = Transform3D(Basis(), middle)
			if not space.intersect_shape(_capsule_q, 1).is_empty():
				continue
			_ray.from = from
			_ray.to = middle
			if not space.intersect_ray(_ray).is_empty():
				continue
			return feet + Vector3.UP * 0.05
		return Vector3.INF

	# Bends a Fighter rig (fighter.gd parts) into a seat. Every value is set absolutely, and only the
	# joints and axes Fighter.animate also sets, so it can run every frame and a later animate()
	# takes the body straight back. The hip joint is kept at its nominal height whatever the
	# fighter's height, so the hips land on the seat.
	static func pose_seated(parts: Dictionary, bike: bool) -> void:
		var rig = parts.hips.get_parent()
		var tall: float = rig.scale.y if rig is Node3D and rig.scale.y > 0.3 else 1.0
		var drop := 0.72 * (1.0 - 1.0 / tall)
		parts.torso.position.y = 0.88 - drop
		parts.hips.position.y = -drop
		if parts.get("tail") != null:
			parts.tail.position.y = 0.7 - drop
		parts.torso.rotation.y = 0.0
		parts.head.rotation.x = 0.52 if bike else 0.0
		if bike:
			parts.torso.rotation.x = -0.72
		else:
			parts.torso.rotation.x = 0.1
		for key in ["l", "r"]:
			var out := -1.0 if key == "l" else 1.0
			var hip: Node3D = parts[key + "_hip"]
			hip.position.y = 0.72 - drop
			if bike:
				# Splay at the hip so the boots land outside the narrow saddle.
				var bend := 1.63 + (tall - 1.0) * 1.4
				hip.rotation.x = 1.09
				hip.rotation.z = out * 0.61
				parts[key + "_knee"].rotation.x = -bend
				parts[key + "_foot"].rotation.x = bend - 1.09
				parts[key + "_shoulder"].rotation.x = 1.8
				parts[key + "_elbow"].rotation.x = 0.15
			else:
				hip.rotation.x = 1.62
				hip.rotation.z = out * 0.06
				parts[key + "_knee"].rotation.x = -1.15
				parts[key + "_foot"].rotation.x = -0.47
		if not bike:
			# Hands forward: the left on the yoke, the gun arm as it carries.
			parts.l_shoulder.rotation.x = 0.75
			parts.l_elbow.rotation.x = 0.55
			parts.r_shoulder.rotation.x = 0.35
			parts.r_elbow.rotation.x = 1.25

	# -------------------------------------------------------------- damage and the wreck

	func damage(amount: float, by: int, at: Vector3) -> void:
		if not alive or amount <= 0.0:
			return
		health = maxf(0.0, health - amount)
		last_by = by
		wake()
		if _sparks != null and at.is_finite():
			_sparks.global_position = at
		if health <= 0.0:
			wreck(by)

	func wreck(by: int) -> void:
		if not alive:
			return
		alive = false
		health = 0.0
		last_by = by
		boosting = false
		_wreck_time = 0.0
		_snaps.clear()
		wake()
		_char(true)
		_explode()
		if local_control:
			velocity = velocity * 0.4 + Vector3.UP * 4.0
		if manager != null:
			manager._wrecked(self, by)

	func revive(at: Transform3D) -> void:
		alive = true
		health = max_health
		tumbling = false
		spin = Vector3.ZERO
		drift_charge = 0.0
		_marks = [null, null]
		last_by = -1
		_wreck_time = -1.0
		visible = true
		shape_node.set_deferred("disabled", false)
		global_transform = at
		velocity = Vector3.ZERO
		yaw_rate = 0.0
		boost_meter = BOOST_MAX
		boosting = false
		fly_meter = fly_max
		_was_boosting = false
		_boost_rest = 0.0
		_throttle = 0.0
		_slide = 0.0
		drifting = false
		sliding = false
		slip_angle = 0.0
		slip_amount = 0.0
		_wheel = 0.0
		_spin_held = 0.0
		_surge = 0.0
		_landing = 0.0
		_was_airborne = false
		_launched = false
		grounded = false
		flying = false
		gliding = false
		_flip_time = 0.0
		_stuck_time = 0.0
		_prev_forward = 0.0
		_accel = 0.0
		_lean = 0.0
		_pitch = 0.0
		_snaps.clear()
		_has_offset = false
		last_hit = {}
		_char(false)
		if _flash != null:
			_flash.visible = false
			_ball.visible = false
		if _debris != null:
			_debris.emitting = false
		_fx_shown = -1
		_damage_fx()
		wake()

	func _char(burnt: bool) -> void:
		skin.set_surface_override_material(surfaces["body"], Looks.material("char") if burnt else paint_mat)
		skin.set_surface_override_material(surfaces["trim"], Looks.material("char") if burnt else trim_mat)
		skin.set_surface_override_material(surfaces["light"], Looks.material("dead") if burnt else null)
		skin.set_surface_override_material(surfaces["pad"], Looks.material("dead") if burnt else pad_mat)
		glow_light.visible = not burnt

	func _explode() -> void:
		if _flash == null:
			_flash = OmniLight3D.new()
			_flash.name = "Flash"
			_flash.light_color = Color(1.0, 0.6, 0.25)
			_flash.omni_range = 14.0
			_flash.position = Vector3(0, 1.0, 0)
			add_child(_flash)
			_ball = MeshInstance3D.new()
			_ball.name = "Fireball"
			_ball.mesh = Looks.ball_mesh()
			_ball.position = Vector3(0, 0.8, 0)
			add_child(_ball)
			_debris = Looks.debris()
			_debris.position = Vector3(0, 0.8, 0)
			add_child(_debris)
		_flash.visible = true
		_ball.visible = true
		_debris.restart()
		_debris.emitting = true
		Blast.burst(self, kind == BIKE)

	func _wreck_tick(dt: float) -> void:
		_wreck_time += dt
		if _flash != null and _flash.visible:
			var k := _wreck_time / 0.7
			_flash.light_energy = maxf(0.0, 10.0 * (1.0 - k))
			_ball.scale = Vector3.ONE * lerpf(0.6, 3.4, minf(k * 1.6, 1.0)) * maxf(0.0, 1.0 - k * k)
			if k >= 1.0:
				_flash.visible = false
				_ball.visible = false
		if not visible:
			return
		if _wreck_time > WRECK_SHOW:
			visible = false
			shape_node.set_deferred("disabled", true)
			velocity = Vector3.ZERO
			return
		if local_control:
			# Dead hull: no drive, a weak cushion, friction, and gravity.
			var b := global_transform.basis.orthonormalized()
			_probe(b, b.y.dot(Vector3.UP))
			var v := velocity + Vector3.DOWN * GRAVITY * dt
			if grounded and ground_distance < WRECK_RIDE + 0.3:
				var lift := (WRECK_RIDE - ground_distance) * 40.0 - v.y * 6.0 + GRAVITY
				v.y += maxf(lift, 0.0) * dt
			var flat := Vector2(v.x, v.z)
			flat = flat.move_toward(Vector2.ZERO, 8.0 * dt)
			v.x = flat.x
			v.z = flat.y
			velocity = v
			move_and_slide()
			if global_position.y < void_y - 30.0:
				velocity = Vector3.ZERO

	# Smoke and sparks under half health, fire under a quarter, all of it on a wreck. Reads the
	# current health every tick, so a client whose health is set by the host shows the same.
	func _damage_fx() -> void:
		var frac := health / maxf(max_health, 1.0)
		var level := 0
		if not alive:
			level = 3 if visible and _wreck_time < WRECK_SHOW else 0
		elif frac < 0.25:
			level = 2
		elif frac < 0.5:
			level = 1
		if level == _fx_shown:
			return
		_fx_shown = level
		if level >= 1 and _smoke == null:
			_smoke = Looks.smoke()
			_smoke.position = Vector3(0, 0.9, -1.4 if kind == CAR else -0.6)
			visual.add_child(_smoke)
			_sparks = Looks.sparks()
			_sparks.position = Vector3(0, 0.6, 0)
			visual.add_child(_sparks)
		if level >= 2 and _fire == null:
			_fire = Looks.fire()
			_fire.position = Vector3(0, 0.85, -1.3 if kind == CAR else -0.5)
			visual.add_child(_fire)
		if _smoke != null:
			_smoke.emitting = level >= 1
			_sparks.emitting = level == 1 or level == 2
		if _fire != null:
			_fire.emitting = level >= 2

	# -------------------------------------------------------------- the network

	func net_state() -> Array:
		var p := global_position
		var q := global_transform.basis.orthonormalized().get_rotation_quaternion()
		var vv := velocity
		return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001),
			snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001),
			snappedf(vv.x, 0.01), snappedf(vv.y, 0.01), snappedf(vv.z, 0.01), snappedf(health, 0.1)]

	func apply_net_state(state: Array, stamp_s: float) -> void:
		if state.size() < 11:
			return
		if alive:
			health = clampf(float(state[10]), 0.0, max_health)
		if local_control or not alive:
			return
		var snap := {"t": stamp_s, "p": Vector3(state[0], state[1], state[2]),
			"q": Quaternion(state[3], state[4], state[5], state[6]).normalized(),
			"v": Vector3(state[7], state[8], state[9])}
		var est := _clock - stamp_s
		if not _has_offset or est < _offset:
			_offset = est
			_has_offset = true
		if not _snaps.is_empty():
			var last: Dictionary = _snaps[-1]
			if stamp_s <= float(last["t"]):
				# Late or repeated: slot it in where it belongs, or drop a duplicate.
				for i in _snaps.size():
					var t: float = _snaps[i]["t"]
					if is_equal_approx(t, stamp_s):
						return
					if t > stamp_s:
						_snaps.insert(i, snap)
						return
				return
			if (snap["p"] as Vector3).distance_to(last["p"]) > TELEPORT:
				_snaps.clear()
		_snaps.append(snap)
		while _snaps.size() > SNAP_KEEP:
			_snaps.pop_front()
		if _snaps.size() == 1:
			global_transform = Transform3D(Basis(snap["q"]), snap["p"])
			velocity = snap["v"]

	# Plays back the buffer INTERP_DELAY behind the newest stamp time we can expect, so there are
	# nearly always two snapshots either side; past the last one it carries on along its velocity
	# for a moment, then holds.
	func _follow(dt: float) -> void:
		_clock += dt
		if _snaps.is_empty():
			return
		_offset += dt * 0.01   # lets the latency estimate creep back up; a fresh packet pulls it down
		var rt := _clock - _offset - INTERP_DELAY
		while _snaps.size() > 2 and float(_snaps[1]["t"]) <= rt:
			_snaps.pop_front()
		var a: Dictionary = _snaps[0]
		var p: Vector3 = a["p"]
		var q: Quaternion = a["q"]
		var vv: Vector3 = a["v"]
		if rt > float(a["t"]):
			var last := a
			if _snaps.size() > 1:
				var b: Dictionary = _snaps[1]
				if rt <= float(b["t"]):
					var w := (rt - float(a["t"])) / maxf(float(b["t"]) - float(a["t"]), 0.0001)
					p = (a["p"] as Vector3).lerp(b["p"], w)
					q = (a["q"] as Quaternion).slerp(b["q"], w)
					vv = (a["v"] as Vector3).lerp(b["v"], w)
					last = {}
				else:
					last = b
			if not last.is_empty():
				var ahead := minf(rt - float(last["t"]), MAX_EXTRAP)
				p = (last["p"] as Vector3) + (last["v"] as Vector3) * ahead
				q = last["q"]
				vv = last["v"]
		var old_fwd := -global_transform.basis.z
		global_transform = Transform3D(Basis(q), p)
		velocity = vv
		var new_fwd := -global_transform.basis.z
		yaw_rate = lerpf(yaw_rate, old_fwd.signed_angle_to(new_fwd, Vector3.UP) / dt, 0.3)
		var nf := vv.dot(new_fwd)
		_accel = lerpf(_accel, clampf((nf - _prev_forward) / dt, -40.0, 40.0), 0.3)
		_prev_forward = nf
		_throttle = clampf(_accel / 10.0, 0.0, 1.0)
		grounded = true

	# -------------------------------------------------------------- the look

	# Bank, pitch and bob go on the visual child, never on the body: the bike leans into a turn as
	# far as the turn asks (the angle a real one would take), the car rolls a little outwards, the
	# nose dips under braking and lifts under power, and an idle hull breathes on its cushion.
	# Fire out of the exhausts while the boost is lit, with a flickering glow behind.
	func _rear(side: float, height: float) -> Vector3:
		var half: Vector3 = spec["half"]
		return Vector3(side * half.x * (0.82 if kind == CAR else 0.3), height, half.z * 0.86)

	# Black rubber on the ground behind the back wheels, and sparks that change colour as a drift charges.
	func _tyres(on: bool) -> void:
		var space := get_world_3d().direct_space_state
		for i in (2 if kind == CAR else 1):
			var side := 0.0 if kind == BIKE else (-1.0 if i == 0 else 1.0)
			if not on:
				_marks[i] = null
				continue
			var from := global_transform * _rear(side, 0.3)
			var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1, _exclude)
			var found := space.intersect_ray(query)
			if found.is_empty():
				_marks[i] = null
				continue
			var at: Vector3 = found.position
			var last = _marks[i]
			if last == null or at.distance_to(last) > 4.0:
				_marks[i] = at
			elif at.distance_to(last) > 0.5:
				manager.mark(last, at, found.normal, 0.34 if kind == CAR else 0.2, slip_amount)
				_marks[i] = at
		var hot := on and (drifting or sliding) and drift_charge > 0.25
		if _wheel_fx.is_empty():
			if not hot:
				return
			for i in (2 if kind == CAR else 1):
				var chip := BoxMesh.new()
				chip.size = Vector3(0.035, 0.035, 0.22)
				var paint := StandardMaterial3D.new()
				paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				paint.vertex_color_use_as_albedo = true
				chip.material = paint
				var sparks := CPUParticles3D.new()
				sparks.mesh = chip
				sparks.amount = 30
				sparks.lifetime = 0.35
				sparks.local_coords = false
				sparks.particle_flag_align_y = false
				sparks.position = _rear(0.0 if kind == BIKE else (-1.0 if i == 0 else 1.0), 0.15 - float(spec.ride) * 0.7)
				sparks.direction = Vector3(0, 0.6, 1)
				sparks.spread = 38.0
				sparks.gravity = Vector3(0, -18, 0)
				sparks.initial_velocity_min = 4.0
				sparks.initial_velocity_max = 10.0
				add_child(sparks)
				_wheel_fx.append(sparks)
		var colour := Color(1.0, 0.9, 0.6) if drift_charge < 0.6 else (Color(0.3, 0.75, 1.0) if drift_charge < 1.3 else (Color(1.0, 0.5, 0.05) if drift_charge < 2.1 else Color(0.85, 0.2, 1.0)))
		for sparks: CPUParticles3D in _wheel_fx:
			sparks.color = colour
			sparks.emitting = hot

	func _brake_lights() -> void:
		if _lamps.is_empty():
			_lamp_paint = StandardMaterial3D.new()
			_lamp_paint.albedo_color = Color(0.5, 0.0, 0.0)
			_lamp_paint.emission_enabled = true
			_lamp_paint.emission = Color(1.0, 0.04, 0.02)
			for side in ([-1.0, 1.0] if kind == CAR else [0.0]):
				var lamp := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.46, 0.13, 0.06) if kind == CAR else Vector3(0.22, 0.1, 0.06)
				box.material = _lamp_paint
				lamp.mesh = box
				lamp.position = Vector3(side * float((spec["half"] as Vector3).x) * 0.66, 0.78 if kind == CAR else 0.66, float((spec["half"] as Vector3).z) * 1.0)
				visual.add_child(lamp)
				_lamps.append(lamp)
		_lamp_paint.emission_energy_multiplier = 0.0 if not alive else (6.0 if braking else 0.6)
		for lamp: MeshInstance3D in _lamps:
			lamp.scale = Vector3.ONE * (1.25 if braking and alive else 1.0)

	func _flame() -> void:
		var on := alive and (boosting or _kick > 0.0)
		if _flames.is_empty():
			if not on:
				return
			var back := float((spec["half"] as Vector3).z) * 0.98
			var sides: Array = [-0.55, 0.55] if kind == CAR else [0.0]
			for x: float in sides:
				var fire := CPUParticles3D.new()
				var puff := SphereMesh.new()
				puff.radius = 0.2
				puff.height = 0.4
				puff.radial_segments = 8
				puff.rings = 4
				var paint := StandardMaterial3D.new()
				paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				paint.vertex_color_use_as_albedo = true
				puff.material = paint
				fire.mesh = puff
				fire.amount = 40
				fire.lifetime = 0.28
				fire.local_coords = true
				fire.position = Vector3(x, 0.62 if kind == CAR else 0.5, back)
				fire.direction = Vector3(0, 0, 1)
				fire.spread = 7.0
				fire.gravity = Vector3.ZERO
				fire.initial_velocity_min = 9.0
				fire.initial_velocity_max = 15.0
				fire.scale_amount_min = 0.7
				fire.scale_amount_max = 1.3
				var shrink := Curve.new()
				shrink.add_point(Vector2(0, 1))
				shrink.add_point(Vector2(1, 0.15))
				fire.scale_amount_curve = shrink
				var heat := Gradient.new()
				heat.offsets = PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
				heat.colors = PackedColorArray([Color(0.6, 0.8, 1.0), Color(1.0, 0.85, 0.35), Color(1.0, 0.3, 0.05, 0.8), Color(0.4, 0.05, 0.0, 0.0)])
				fire.color_ramp = heat
				visual.add_child(fire)
				_flames.append(fire)
			_flame_light = OmniLight3D.new()
			_flame_light.position = Vector3(0, 0.7, back + 1.0)
			_flame_light.light_color = Color(1.0, 0.5, 0.15)
			_flame_light.omni_range = 9.0
			_flame_light.shadow_enabled = false
			visual.add_child(_flame_light)
		for fire: CPUParticles3D in _flames:
			fire.emitting = on
		_flame_light.visible = on
		_flame_light.light_energy = 2.4 + 0.8 * sin(_time * 53.0) * sin(_time * 31.0)

	func _look(dt: float) -> void:
		# Another machine's copy is not told about the boost: its speed gives it away.
		if not local_control:
			boosting = alive and speed() > float(spec["top"]) + 3.0
			braking = alive and _accel < -9.0
		_flame()
		_brake_lights()
		var f := speed()
		var lat := yaw_rate * f
		var lean_to := 0.0
		var most: float = spec["lean"]
		if kind == BIKE:
			lean_to = clampf(atan2(lat, 9.8), -most, most)
		else:
			lean_to = clampf(-lat * 0.004, -most, most)
		if flying or not grounded:
			var bank: float = spec.air_bank
			lean_to = clampf(atan2(lat, 20.0), -bank, bank)
		if not tumbling:
			lean_to += clampf(velocity.dot(global_transform.basis.x) * 0.006, -0.14, 0.14) * _slide
		else:
			lean_to = 0.0
		_lean = lerpf(_lean, lean_to, 1.0 - exp(-6.0 * dt))
		var pitch_to := clampf(_accel * (0.009 if kind == CAR else 0.006), -0.2, 0.11) if alive and not tumbling else 0.0
		_pitch = lerpf(_pitch, pitch_to, 1.0 - exp(-5.0 * dt))
		var idle := clampf(1.0 - absf(f) / 8.0, 0.0, 1.0) if alive else 0.0
		var suspension := sin(_time * 2.4 + float(vid)) * 0.03 * idle - sin(PI * _landing) * 0.085
		visual.position = Vector3(0, suspension, 0)
		visual.rotation = Vector3(_pitch, 0.0, _lean + (0.1 if not alive else 0.0))
		if alive:
			var pulse := 0.78 + 0.06 * sin(_time * 5.0 + float(vid)) + 0.42 * maxf(_throttle, 0.0) + (0.55 if boosting else 0.0)
			var base: Color = pad_colour
			_wet_wait -= dt
			if _wet_wait <= 0.0:
				_wet_wait = 0.5
				Livery.set_wet(paint_mat, manager.wetness())
				Livery.set_wet(trim_mat, manager.wetness())
			if pad_tinted:
				# The pad's faces are already coloured (cyan, violet): divide that out so the underglow is the colour asked for.
				var face: Color = Looks.CYAN if kind == CAR else Looks.VIOLET
				pad_mat.albedo_color = Color(base.r / face.r * pulse * 1.4, base.g / face.g * pulse * 1.4, base.b / face.b * pulse * 1.4)
			else:
				pad_mat.albedo_color = Color(base.r * pulse * 1.4, base.g * pulse * 1.4, base.b * pulse * 1.4)
			glow_light.light_energy = 0.8 * pulse

# ---------------------------------------------------------------- building meshes

# Faces go in by material ("body" painted metal with vertex colours, "glass", "light" unlit vertex
# colours, "pad" the hover glow) and come out as one ArrayMesh with a surface per material.
class Kit:
	const KEYS := ["body", "glass", "light", "pad", "trim"]
	var tools := {}
	var counts := {}

	func _init() -> void:
		for key in KEYS:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
			counts[key] = 0

	# a, b, c counter-clockwise seen from outside. Godot's front faces are clockwise.
	func tri(key: String, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			return
		n = n.normalized()
		var st: SurfaceTool = tools[key]
		for p in [a, c, b]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(p)
		counts[key] += 3

	# A convex polygon, turned to face `out`.
	func poly(key: String, pts: Array, col: Color, out: Vector3) -> void:
		if pts.size() < 3:
			return
		var n := Vector3.ZERO
		for i in pts.size():
			var p: Vector3 = pts[i]
			var q: Vector3 = pts[(i + 1) % pts.size()]
			n += Vector3((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y))
		var list := pts
		if n.dot(out) < 0.0:
			list = pts.duplicate()
			list.reverse()
		for i in range(1, list.size() - 1):
			tri(key, list[0], list[i], list[i + 1], col)

	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, centre: Vector3) -> void:
		poly(key, [a, b, c, d], col, (a + b + c + d) * 0.25 - centre)

	func quad_in(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, centre: Vector3) -> void:
		poly(key, [a, b, c, d], col, centre - (a + b + c + d) * 0.25)

	func box(key: String, centre: Vector3, size: Vector3, col: Color, basis := Basis()) -> void:
		var h := size * 0.5
		var c: Array = []
		for i in 8:
			c.append(centre + basis * Vector3(h.x * (1.0 if i & 1 else -1.0), h.y * (1.0 if i & 2 else -1.0), h.z * (1.0 if i & 4 else -1.0)))
		for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			quad(key, c[f[0]], c[f[1]], c[f[2]], c[f[3]], col, centre)

	# A square-section bar from a to b.
	func beam(key: String, a: Vector3, b: Vector3, w: float, h: float, col: Color, up_hint := Vector3.UP) -> void:
		var axis := b - a
		var length := axis.length()
		if length < 1e-4:
			return
		var z := axis / length
		var x := up_hint.cross(z)
		if x.length_squared() < 1e-6:
			x = Vector3.RIGHT.cross(z)
		x = x.normalized()
		var y := z.cross(x).normalized()
		box(key, (a + b) * 0.5, Vector3(w, h, length), col, Basis(x, y, z))

	func cyl(key: String, centre: Vector3, axis: Vector3, r: float, length: float, seg: int, col: Color, cap_col := Color(-1, 0, 0)) -> void:
		var z := axis.normalized()
		var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
		var y := z.cross(x)
		var a := centre - z * length * 0.5
		var b := centre + z * length * 0.5
		var ring: Array = []
		for i in seg:
			var t := TAU * float(i) / float(seg)
			ring.append(x * cos(t) * r + y * sin(t) * r)
		for i in seg:
			var p: Vector3 = ring[i]
			var q: Vector3 = ring[(i + 1) % seg]
			quad(key, a + p, a + q, b + q, b + p, col, centre)
		var cc := col if cap_col.r < 0.0 else cap_col
		var bottom: Array = []
		var top: Array = []
		for p in ring:
			bottom.append(a + p)
			top.append(b + p)
		poly(key, bottom, cc, -z)
		poly(key, top, cc, z)

	# Press a raised lip and an inset bed into an existing convex panel.
	# The perimeter sits on the hull, the dark bed just clears its skin.
	func intake(edge: Array, normal: Vector3, depth: float, lip: Color) -> void:
		var centre := Vector3.ZERO
		for p in edge:
			centre += p
		centre /= edge.size()
		var previous := edge
		for step in [Vector2(0.88, 1.0), Vector2(0.76, 0.18)]:
			var ring := []
			for p in edge:
				ring.append(centre.lerp(p, step.x) + normal * depth * step.y)
			for i in edge.size():
				var j := (i + 1) % edge.size()
				poly("body", [previous[i], previous[j], ring[j], ring[i]], lip if step.y == 1.0 else Looks.TRIM, normal)
			previous = ring
		poly("trim", previous, Looks.BLACK, normal)

	# Flared exhaust bell with a recessed throat on the existing throttle surface.
	func nozzle(at: Vector3, radius: float, length: float) -> void:
		var previous := []
		for section in [Vector2(0.85, 0), Vector2(1, 0.78), Vector2(0.94, 1), Vector2(0.72, 1), Vector2(0.56, 0.68)]:
			var ring := []
			for i in 12:
				var angle := TAU * i / 12.0
				ring.append(at + Vector3(cos(angle)*radius*section.x, sin(angle)*radius*section.x, length*section.y))
			if not previous.is_empty():
				for i in 12:
					var j := (i + 1) % 12
					var shade := Looks.STEEL_LOW if section.y == 1.0 else Looks.TRIM
					if section.y == 0.78 and i % 2 == 0:
						shade = Looks.GRAPHITE.lightened(0.24)
					var outward: Vector3 = (ring[i] - at).slide(Vector3.BACK)
					if section.y == 0.68:
						outward = -outward
					poly("body", [previous[i], previous[j], ring[j], ring[i]], shade, outward + Vector3.BACK*0.01)
			previous = ring
		poly("pad", previous, Looks.WHITE, Vector3.BACK)

	func commit() -> Array:
		var mesh := ArrayMesh.new()
		var map := {}
		for key in KEYS:
			if counts[key] == 0:
				continue
			map[key] = mesh.get_surface_count()
			(tools[key] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(map[key], Looks.material(key))
		return [mesh, map]

class Looks:
	static var meshes := {}
	static var mats := {}

	const STEEL := Color(0.68, 0.73, 0.79)
	const STEEL_LOW := Color(0.42, 0.47, 0.53)
	const BLACK := Color(0.06, 0.06, 0.07)
	const TRIM := Color(0.17, 0.17, 0.19)
	const INSIDE := Color(0.1, 0.1, 0.11)
	const SEAT := Color(0.32, 0.07, 0.07)
	const GRAPHITE := Color(0.15, 0.16, 0.19)
	const SPINE := Color(0.7, 0.71, 0.74)
	const HEAD := Color(0.92, 0.97, 1.0)
	const CYAN := Color(0.3, 0.95, 1.0)
	const AMBER := Color(1.0, 0.55, 0.1)
	const RED := Color(1.0, 0.1, 0.22)
	const VIOLET := Color(0.75, 0.35, 1.0)
	const WHITE := Color(1, 1, 1)

	static func mesh_of(kind: String) -> Array:
		if not meshes.has(kind):
			var kit := Kit.new()
			if kind == CAR:
				_car(kit)
			else:
				_bike(kit)
			meshes[kind] = kit.commit()
		return meshes[kind]

	static func material(key: String) -> Material:
		if mats.has(key):
			return mats[key]
		var m: StandardMaterial3D
		match key:
			"body":
				m = ArenaBuilder.create_material(Color(1, 1, 1), 0.56, 0.38)
				m.vertex_color_use_as_albedo = true
				m.normal_scale = 0.25          # a fine grain, not the arena's coarse plate relief
				m.uv1_scale = Vector3(2.5, 2.5, 2.5)
			"trim":
				m = StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.86
				m.metallic_specular = 0.28
			"glass":
				m = StandardMaterial3D.new()
				m.albedo_color = Color(0.1, 0.17, 0.22, 0.5)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.metallic = 0.4
				m.roughness = 0.06
			"light":
				m = StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.vertex_color_use_as_albedo = true
				m.albedo_color = Color(1.5, 1.5, 1.5)
			"pad":
				m = StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.vertex_color_use_as_albedo = true
				m.albedo_color = Color(1.2, 1.2, 1.2)
			"char":
				m = ArenaBuilder.create_material(Color(0.17, 0.15, 0.14), 0.15, 0.95)
				m.vertex_color_use_as_albedo = true
			"dead":
				m = StandardMaterial3D.new()
				m.albedo_color = Color(0.05, 0.04, 0.04)
				m.roughness = 1.0
			"smoke":
				m = _billboard(Color(0.22, 0.21, 0.21, 0.55), false)
			"fire":
				m = _billboard(Color(1.0, 0.5, 0.12, 0.9), true)
			"spark":
				m = _billboard(Color(1.0, 0.8, 0.35, 1.0), true)
			"ball":
				m = StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color(1.0, 0.55, 0.15, 0.85)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_:
				m = ArenaBuilder.create_material(Color(0.1, 0.1, 0.1), 0.2, 0.9)
		mats[key] = m
		return m

	static func _billboard(col: Color, add: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_color = col
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		return m

	static func _quad(size: float, key: String) -> QuadMesh:
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		q.material = material(key)
		return q

	static func _fade(a: Color, b: Color) -> Gradient:
		var g := Gradient.new()
		g.set_color(0, a)
		g.set_color(1, b)
		return g

	static func smoke() -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.name = "Smoke"
		p.amount = 24
		p.lifetime = 2.2
		p.local_coords = false
		p.mesh = _quad(0.9, "smoke")
		p.direction = Vector3.UP
		p.spread = 18.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 2.6
		p.gravity = Vector3(0, 0.8, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.8
		p.color_ramp = _fade(Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0))
		p.emitting = false
		return p

	static func fire() -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.name = "Fire"
		p.amount = 22
		p.lifetime = 0.6
		p.local_coords = false
		p.mesh = _quad(0.6, "fire")
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.4, 0.1, 0.4)
		p.direction = Vector3.UP
		p.spread = 12.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 2.4
		p.gravity = Vector3(0, 2.5, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.3
		p.color_ramp = _fade(Color(1, 0.9, 0.5, 1), Color(0.8, 0.15, 0.05, 0))
		p.emitting = false
		return p

	static func sparks() -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.name = "Sparks"
		p.amount = 10
		p.lifetime = 0.5
		p.explosiveness = 0.4
		p.local_coords = false
		p.mesh = _quad(0.08, "spark")
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		p.gravity = Vector3(0, -GRAVITY, 0)
		p.emitting = false
		return p

	static func debris() -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.name = "Debris"
		p.amount = 16
		p.lifetime = 1.6
		p.one_shot = true
		p.explosiveness = 1.0
		p.local_coords = false
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.08, 0.3)
		box.material = material("char")
		p.mesh = box
		p.direction = Vector3.UP
		p.spread = 75.0
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 13.0
		p.angular_velocity_min = -540.0
		p.angular_velocity_max = 540.0
		p.particle_flag_rotate_y = true
		p.gravity = Vector3(0, -GRAVITY, 0)
		p.emitting = false
		return p

	static func ball_mesh() -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 16
		s.rings = 8
		s.material = material("ball")
		return s

	# ------------------------------------------------------------ INTERCEPTOR
	# x across (2.1 m), y up from the hull floor, z along (4.6 m), the nose at -z.

	static func _ring(z: float, wb: float, yb: float, wc: float, yc: float, wt: float, yt: float) -> Array:
		return [Vector3(-wt, yt, z), Vector3(-wc, yc, z), Vector3(-(wc - 0.02), yc - 0.07, z), Vector3(-wb, yb, z),
			Vector3(wb, yb, z), Vector3(wc - 0.02, yc - 0.07, z), Vector3(wc, yc, z), Vector3(wt, yt, z)]

	static func _car(kit: Kit) -> void:
		var stations := [
			_ring(-2.30, 0.78, 0.22, 0.86, 0.40, 0.74, 0.46),
			_ring(-1.95, 0.90, 0.10, 1.00, 0.44, 0.90, 0.56),
			_ring(-0.85, 0.94, 0.08, 1.05, 0.47, 0.94, 0.74),
			_ring(1.15, 0.94, 0.08, 1.05, 0.49, 0.95, 0.84),
			_ring(2.05, 0.92, 0.12, 1.03, 0.50, 0.93, 0.86),
			_ring(2.30, 0.86, 0.22, 0.96, 0.50, 0.88, 0.84),
		]
		# The wedge: flat facets between stations, a black rubbing strip along the crease, black
		# bumpers at both ends, the underside dark, and the top left open over the cabin.
		for s in range(stations.size() - 1):
			var r0: Array = stations[s]
			var r1: Array = stations[s + 1]
			var centre := Vector3(0, 0.45, (r0[0].z + r1[0].z) * 0.5)
			for k in 8:
				if k == 7 and s == 2:
					continue
				var k2 := (k + 1) % 8
				var col := STEEL
				match k:
					1, 5:
						col = BLACK
					2, 4:
						col = BLACK if s == 0 or s == 4 else STEEL_LOW
					3:
						col = TRIM
				kit.quad("trim" if col == BLACK else "body", r0[k], r0[k2], r1[k2], r1[k], col, centre)
		kit.poly("body", stations[0], STEEL, Vector3.FORWARD)
		kit.poly("body", stations[5], TRIM, Vector3.BACK)

		# The greenhouse: a raked windscreen, flat door glass, a louvred rear window and a steel roof.
		var bfl := Vector3(-0.90, 0.745, -0.82)
		var brl := Vector3(-0.92, 0.835, 1.12)
		var rfl := Vector3(-0.64, 1.38, -0.04)
		var rrl := Vector3(-0.66, 1.40, 0.60)
		var bfr := _mx(bfl)
		var brr := _mx(brl)
		var rfr := _mx(rfl)
		var rrr := _mx(rrl)
		var cab := Vector3(0, 1.0, 0.2)
		kit.quad("glass", bfl, bfr, rfr, rfl, WHITE, cab)
		kit.quad("glass", bfl, rfl, rrl, brl, WHITE, cab)
		kit.quad("glass", bfr, rfr, rrr, brr, WHITE, cab)
		kit.quad("glass", rrl, rrr, brr, brl, WHITE, cab)
		kit.quad("body", rfl, rfr, rrr, rrl, STEEL, cab)
		for side in [-1.0, 1.0]:
			var m := func(p: Vector3) -> Vector3: return Vector3(p.x * -side, p.y, p.z)
			# Pillars and rails.
			kit.beam("body", m.call(bfl), m.call(rfl), 0.07, 0.05, STEEL, Vector3(side, 0.3, 0))
			kit.beam("body", m.call(rfl), m.call(rrl), 0.06, 0.05, STEEL, Vector3(side, 0.6, 0))
			kit.beam("body", m.call(rrl), m.call(brl), 0.10, 0.05, STEEL, Vector3(side, 0.3, 0))
			kit.beam("body", m.call(bfl) + Vector3(0, -0.01, 0), m.call(brl) + Vector3(0, -0.01, 0), 0.05, 0.04, BLACK)
			# The gull-wing door: its window frame's B-post, the seams down the body side, the sill,
			# and the hinge line along the roof beside the centre.
			var x: float = -side
			kit.beam("body", Vector3(x * 0.805, 1.115, 0.50), Vector3(x * 0.68, 1.39, 0.52), 0.05, 0.04, STEEL, Vector3(side, 0.3, 0))
			for z in [-0.55, 0.62]:
				kit.beam("body", Vector3(x * 0.955, 0.12, z), Vector3(x * 1.062, 0.44, z), 0.018, 0.018, BLACK, Vector3(0, 0, 1))
				kit.beam("body", Vector3(x * 1.062, 0.47, z), Vector3(x * 0.965, 0.78, z), 0.018, 0.018, BLACK, Vector3(0, 0, 1))
			kit.beam("body", Vector3(x * 0.965, 0.14, -0.55), Vector3(x * 0.965, 0.14, 0.62), 0.02, 0.02, BLACK)
			kit.beam("body", Vector3(x * 0.16, 1.41, -0.03), Vector3(x * 0.16, 1.42, 0.59), 0.025, 0.012, BLACK)
			kit.box("body", Vector3(x * 1.0, 0.64, 0.38), Vector3(0.03, 0.035, 0.2), BLACK)
			# Mirror on the door's front corner.
			kit.box("body", Vector3(x * 1.02, 0.86, -0.62), Vector3(0.18, 0.09, 0.12), STEEL)
			# Pressed louvres follow the rake of the hood between stations 1 and 2.
			var hood := Vector3(0, 1, -0.18 / 1.10).normalized()
			kit.intake([Vector3(x*0.23, 0.599, -1.72), Vector3(x*0.58, 0.599, -1.72),
				Vector3(x*0.76, 0.714, -1.02), Vector3(x*0.28, 0.714, -1.02)], hood, 0.054, STEEL_LOW)
			for i in 4:
				var z := -1.56 + i*0.128
				var y := 0.586 + (z+1.95)*0.18/1.10
				kit.beam("body", Vector3(x*(0.31+i*0.009), y, z), Vector3(x*(0.56+i*0.03), y, z), 0.054, 0.022, STEEL_LOW, hood)
			# Armoured ducts above the four lift units. Follow the hull's
			# angled lower panel instead of hanging a flat grille off the side.
			for z in [-1.52, 1.55]:
				kit.intake([Vector3(x*0.963, 0.165, z - 0.43), Vector3(x*0.963, 0.165, z + 0.43),
					Vector3(x*1.046, 0.41, z + 0.32), Vector3(x*1.046, 0.41, z - 0.32)],
					Vector3(x, -0.28, 0).normalized(), 0.074, STEEL)
				for i in 5:
					var vz: float = z - 0.24 + 0.12 * i
					kit.beam("body", Vector3(x*1.018, 0.20, vz), Vector3(x*1.078, 0.37, vz+0.045), 0.025, 0.045, STEEL_LOW, Vector3.BACK)
			kit.beam("trim", Vector3(x*0.983, 0.136, -1.05), Vector3(x*0.983, 0.136, 1.09), 0.064, 0.08, TRIM)
			# Running lights: cyan along the nose corners, amber side markers at both ends.
			kit.box("light", Vector3(x * 0.95, 0.42, -2.0), Vector3(0.04, 0.05, 0.22), AMBER)
			kit.box("light", Vector3(x * 0.99, 0.44, 2.12), Vector3(0.04, 0.05, 0.18), AMBER)
			kit.box("light", Vector3(x * 0.82, 0.40, -2.25), Vector3(0.12, 0.06, 0.06), AMBER)
			# Separate reflector wells and a cool running strip inside one fascia.
			kit.intake([Vector3(x*0.215, 0.276, -2.301), Vector3(x*0.754, 0.276, -2.301),
				Vector3(x*0.806, 0.435, -2.301), Vector3(x*0.20, 0.435, -2.301)], Vector3.FORWARD, 0.024, TRIM)
			for lens in [0.396, 0.604]:
				kit.box("light", Vector3(x*lens, 0.367, -2.312), Vector3(0.165, 0.054, 0.009), HEAD)
			kit.box("light", Vector3(x*0.505, 0.311, -2.313), Vector3(0.39, 0.014, 0.01), CYAN)
		kit.box("trim", Vector3(0, 0.36, -2.305), Vector3(0.40, 0.125, 0.014), BLACK)
		for i in 3:
			kit.box("body", Vector3(0, 0.315+i*0.043, -2.317), Vector3(0.37, 0.012, 0.012), STEEL_LOW)
		kit.box("trim", Vector3(0, 0.239, -2.263), Vector3(1.54, 0.045, 0.12), TRIM)
		# Louvres over the rear window.
		for i in 7:
			var t := (float(i) + 0.5) / 7.0
			var y := lerpf(1.40, 0.835, t) + 0.035
			var z := lerpf(0.60, 1.12, t) + 0.015
			var w := lerpf(0.64, 0.9, t)
			kit.beam("body", Vector3(-w, y, z), Vector3(w, y, z), 0.05, 0.02, BLACK, Vector3(0, 1, -0.9))

		# Inside: a dark tub (faces turned inwards), the dash, a yoke, two oxblood seats.
		var tub := Vector3(0, 0.45, 0.15)
		var lo := 0.12
		var hi := 0.8
		var zf := -0.84
		var zr := 1.14
		kit.quad_in("body", Vector3(-0.9, lo, zf), Vector3(0.9, lo, zf), Vector3(0.9, lo, zr), Vector3(-0.9, lo, zr), INSIDE, tub)
		for x in [-0.9, 0.9]:
			kit.quad_in("body", Vector3(x, lo, zf), Vector3(x, lo, zr), Vector3(x, hi, zr), Vector3(x, hi, zf), INSIDE, tub)
		kit.quad_in("body", Vector3(-0.9, lo, zf), Vector3(0.9, lo, zf), Vector3(0.9, 0.74, zf), Vector3(-0.9, 0.74, zf), INSIDE, tub)
		kit.quad_in("body", Vector3(-0.9, lo, zr), Vector3(0.9, lo, zr), Vector3(0.9, 0.84, zr), Vector3(-0.9, 0.84, zr), INSIDE, tub)
		kit.box("body", Vector3(0, 0.64, -0.67), Vector3(1.76, 0.18, 0.34), INSIDE)
		kit.box("light", Vector3(-0.4, 0.735, -0.56), Vector3(0.42, 0.02, 0.07), CYAN)
		kit.box("light", Vector3(0.32, 0.735, -0.56), Vector3(0.22, 0.02, 0.05), AMBER)
		kit.beam("body", Vector3(-0.4, 0.66, -0.6), Vector3(-0.4, 0.70, -0.42), 0.05, 0.05, TRIM)
		kit.box("body", Vector3(-0.4, 0.70, -0.40), Vector3(0.34, 0.06, 0.04), TRIM)
		kit.box("body", Vector3(0, 0.3, 0.12), Vector3(0.2, 0.3, 0.9), INSIDE)
		for x in [-0.4, 0.4]:
			kit.box("trim", Vector3(x, 0.24, 0.26), Vector3(0.5, 0.14, 0.52), SEAT)
			kit.box("body", Vector3(x, 0.62, 0.58), Vector3(0.5, 0.62, 0.12), SEAT, Basis(Vector3.RIGHT, 0.22))
			kit.box("body", Vector3(x, 1.0, 0.68), Vector3(0.28, 0.18, 0.1), SEAT, Basis(Vector3.RIGHT, 0.22))

		# The gunner's pit on the rear deck, its steel coaming, the seat back, and the rear wing.
		var pit_y := 0.875
		kit.quad("body", Vector3(-0.42, pit_y, 1.26), Vector3(0.42, pit_y, 1.26), Vector3(0.42, pit_y, 1.98), Vector3(-0.42, pit_y, 1.98), BLACK, Vector3(0, 0, 1.6))
		for pair in [[Vector3(-0.45, 0.9, 1.24), Vector3(0.45, 0.9, 1.24)], [Vector3(-0.45, 0.9, 2.0), Vector3(0.45, 0.9, 2.0)],
				[Vector3(-0.45, 0.9, 1.24), Vector3(-0.45, 0.9, 2.0)], [Vector3(0.45, 0.9, 1.24), Vector3(0.45, 0.9, 2.0)]]:
			kit.beam("body", pair[0], pair[1], 0.06, 0.06, STEEL)
		kit.box("body", Vector3(0, 0.93, 1.78), Vector3(0.48, 0.1, 0.42), SEAT)
		kit.box("body", Vector3(0, 1.2, 2.0), Vector3(0.5, 0.52, 0.1), SEAT, Basis(Vector3.RIGHT, 0.18))
		for x in [-0.72, 0.72]:
			kit.beam("body", Vector3(x, 0.86, 2.12), Vector3(x, 1.24, 2.2), 0.06, 0.12, BLACK, Vector3(0, 0, 1))
			kit.box("body", Vector3(x * 1.3, 1.2, 2.2), Vector3(0.04, 0.24, 0.4), BLACK)
		kit.box("body", Vector3(0, 1.27, 2.21), Vector3(1.9, 0.05, 0.34), STEEL, Basis(Vector3.RIGHT, -0.08))
		# Louvred deck beside the pit.
		for x in [-0.7, 0.7]:
			for i in 5:
				var z := 1.34 + 0.13 * i
				kit.beam("body", Vector3(x - 0.17, 0.875, z), Vector3(x + 0.17, 0.875, z), 0.05, 0.025, BLACK)
		# Tail: the thrust light bar, louvres above it, twin thrust nozzles below.
		for side in [-1, 1]:
			kit.box("trim", Vector3(side*0.486, 0.61, 2.31), Vector3(0.78, 0.18, 0.029), BLACK)
			for i in 5:
				kit.box("light", Vector3(side*(0.215 + 0.136*i), 0.61, 2.33), Vector3(0.111, 0.085, 0.02), RED)
			kit.nozzle(Vector3(side*0.49, 0.368, 2.295), 0.145, 0.105)
			for x in [0.12, 0.245, 0.74]:
				kit.box("body", Vector3(side*x, 0.336, 2.326), Vector3(0.035, 0.218, 0.088), STEEL_LOW, Basis(Vector3.RIGHT, -0.34))

		# Four hover pads under the corners: a dark housing and a glowing disc and rim.
		for x in [-0.8, 0.8]:
			for z in [-1.55, 1.55]:
				kit.cyl("body", Vector3(x, 0.122, z), Vector3.UP, 0.32, 0.05, 16, STEEL_LOW)
				kit.cyl("trim", Vector3(x, 0.07, z), Vector3.UP, 0.36, 0.12, 16, TRIM)
				kit.cyl("pad", Vector3(x, -0.01, z), Vector3.UP, 0.29, 0.05, 16, CYAN)
				kit.cyl("pad", Vector3(x, 0.035, z), Vector3.UP, 0.37, 0.025, 16, CYAN)

	static func _mx(p: Vector3) -> Vector3:
		return Vector3(-p.x, p.y, p.z)

	# ------------------------------------------------------------ WRAITH
	# A narrow hull, the nose 1.7 m ahead of the saddle, a pad under the nose and one under the tail.

	static func _bike(kit: Kit) -> void:
		var spec := [
			[-1.70, 0.05, 0.44, 0.48, 0.52],
			[-1.30, 0.17, 0.30, 0.48, 0.62],
			[-0.80, 0.25, 0.20, 0.50, 0.78],
			[-0.35, 0.27, 0.17, 0.50, 0.86],
			[0.05, 0.157, 0.19, 0.44, 0.66],
			[0.60, 0.175, 0.20, 0.46, 0.70],
			[1.05, 0.25, 0.26, 0.52, 0.88],
			[1.35, 0.15, 0.36, 0.56, 0.84],
		]
		var rings: Array = []
		for s in spec:
			var z: float = s[0]
			var w: float = s[1]
			rings.append([Vector3(-w * 0.55, s[4], z), Vector3(-w, s[3], z), Vector3(-w * 0.7, s[2], z),
				Vector3(w * 0.7, s[2], z), Vector3(w, s[3], z), Vector3(w * 0.55, s[4], z)])
		for s in range(rings.size() - 1):
			var r0: Array = rings[s]
			var r1: Array = rings[s + 1]
			var centre := Vector3(0, 0.48, (r0[0].z + r1[0].z) * 0.5)
			for k in 6:
				var k2 := (k + 1) % 6
				var col := GRAPHITE
				match k:
					5:
						col = SPINE
					2:
						col = TRIM
				kit.quad("body", r0[k], r0[k2], r1[k2], r1[k], col, centre)
		kit.poly("body", rings[0], SPINE, Vector3.FORWARD)
		kit.poly("body", rings[7], TRIM, Vector3.BACK)
		# Inset cheek intakes with short running lights. Leave a break for
		# the rider's boots and pick the line up again at the tail.
		for x in [-1.0, 1.0]:
			var flank := 4 if x > 0 else 1
			var crown := 5 if x > 0 else 0
			for station in [2, 5]:
				var a: Vector3 = rings[station][flank]
				var b: Vector3 = rings[station+1][flank]
				var c: Vector3 = rings[station+1][crown]
				var d: Vector3 = rings[station][crown]
				var normal := Vector3(x, 0.4, 0).normalized()
				kit.intake([a, b, c, d], normal, 0.075, STEEL_LOW)
				for i in 3:
					var t := 0.23 + i*0.22
					var low := a.lerp(b, t)
					var high := d.lerp(c, t+0.09)
					kit.beam("body", low.lerp(high, 0.16)+normal*0.038, low.lerp(high, 0.81)+normal*0.038, 0.024, 0.028, STEEL_LOW)
			for station in [1, 2, 5]:
				var start: Vector3 = rings[station][flank] + Vector3(x*0.01, 0, 0)
				var end: Vector3 = rings[station+1][flank] + Vector3(x*0.01, 0, 0)
				kit.beam("light", start, end, 0.022, 0.022, VIOLET)
			kit.beam("body", Vector3(x*0.196, 0.45, -0.76), Vector3(x*0.176, 0.18, -1.02), 0.078, 0.068, STEEL_LOW)
		kit.box("trim", Vector3(0, 0.648, -1.23), Vector3(0.241, 0.095, 0.148), BLACK, Basis(Vector3.RIGHT, -0.31))
		kit.box("light", Vector3(0, 0.635, -1.309), Vector3(0.181, 0.043, 0.012), HEAD, Basis(Vector3.RIGHT, -0.31))
		kit.box("light", Vector3(0, 0.74, 1.355), Vector3(0.18, 0.05, 0.02), RED)
		# Saddle and its tail cowl.
		kit.box("trim", Vector3(0, 0.71, 0.3), Vector3(0.34, 0.08, 0.7), SEAT)
		kit.box("body", Vector3(0, 0.82, 0.72), Vector3(0.3, 0.16, 0.12), SEAT, Basis(Vector3.RIGHT, 0.4))
		# Handlebars on a riser, grips, and a short screen ahead of them.
		kit.beam("body", Vector3(0, 0.84, -0.42), Vector3(0, 0.99, -0.42), 0.07, 0.07, TRIM)
		kit.beam("body", Vector3(-0.36, 1.0, -0.36), Vector3(0, 0.99, -0.42), 0.04, 0.04, TRIM)
		kit.beam("body", Vector3(0.36, 1.0, -0.36), Vector3(0, 0.99, -0.42), 0.04, 0.04, TRIM)
		for x in [-0.36, 0.36]:
			kit.beam("body", Vector3(x * 0.8, 1.0, -0.37), Vector3(x * 1.08, 1.0, -0.35), 0.06, 0.06, BLACK)
		var sl := Vector3(-0.2, 0.83, -0.74)
		var tl := Vector3(-0.15, 1.13, -0.58)
		kit.quad("glass", sl, _mx(sl), _mx(tl), tl, WHITE, Vector3(0, 0.9, -0.4))
		kit.beam("body", tl, _mx(tl), 0.025, 0.025, SPINE)
		# Foot pegs and the twin exhausts with their glow.
		for x in [-1.0, 1.0]:
			kit.beam("trim", Vector3(x*0.13, 0.334, 0.136), Vector3(x*0.36, 0.334, 0.136), 0.096, 0.05, TRIM)
			kit.nozzle(Vector3(x*0.114, 0.52, 1.344), 0.096, 0.16)
			# Rear fins.
			var fin := [Vector3(x * 0.24, 0.5, 0.75), Vector3(x * 0.34, 0.42, 1.25), Vector3(x * 0.34, 0.62, 1.32), Vector3(x * 0.25, 0.78, 1.0)]
			kit.poly("body", fin, SPINE, Vector3(x, 0, 0))
			kit.poly("body", fin, SPINE, Vector3(-x, 0, 0))
		# The pads: a round one under the nose, a wide one under the tail.
		kit.cyl("body", Vector3(0, 0.17, -1.05), Vector3.UP, 0.27, 0.12, 16, TRIM)
		kit.cyl("pad", Vector3(0, 0.095, -1.05), Vector3.UP, 0.21, 0.04, 16, VIOLET)
		kit.cyl("pad", Vector3(0, 0.13, -1.05), Vector3.UP, 0.28, 0.02, 16, VIOLET)
		kit.box("body", Vector3(0, 0.17, 0.88), Vector3(0.68, 0.12, 0.52), TRIM)
		kit.box("pad", Vector3(0, 0.095, 0.88), Vector3(0.58, 0.04, 0.42), VIOLET)
		kit.box("pad", Vector3(0, 0.13, 0.88), Vector3(0.7, 0.02, 0.54), VIOLET)
