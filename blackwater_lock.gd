extends RefCounted
# BLACKWATER LOCK: a night-time flood-control complex, 480 m by 380 m of play. Banks at 0 m, a drained
# chamber at -10 m, a maintenance gantry and pump-house roofs at 6 m. Original layout for the car,
# the bike and people on foot.
#
#   x west (-) to east (+), z north (-) to south (+).
#
#   upper crossing  a 16 m crest bridge on z = -65 from bank to bank, parapets both sides
#   lower crossing  a 14 m road on z = 65 on the chamber floor, reached by a 44 m ramp (12.8 deg)
#                   down from each bank
#   bank roads      x = +-190 joining the two crossings: a complete loop in both directions
#   pump houses     (-85, 0) and (85, 0): two doors each onto the chamber floor, a recovery inside,
#                   a roof at 6 m that the gantry joins
#   gantry          5 m wide at 6 m along z = 0, stairs down to each bank
#   motor pools     (-195, 105) and (195, -105): walled yards, a car and two bikes each, a service
#                   lane to the bank road and a separate foot door toward the chamber

const Site := preload("res://arena_site.gd")
const Art := preload("res://arena_art.gd")
const EDGE := Vector2(236.0, 186.0)
const FLOOR := -10.0
const GANTRY := 6.0

static func grade() -> Dictionary:
	return {
		"sky_energy": 1.0, "ambient": Color(0.58, 0.7, 0.78), "fog": Color(0.11, 0.19, 0.22), "fog_density": 0.0022,
		"exposure": 1.2, "glow": 0.55, "light_a": Color(0.78, 0.9, 1.0), "light_energy": 1.6,
		"light_rotation": Vector3(-40.0, 140.0, 0.0),
	}

static func sky() -> Texture2D:
	return Art.sky("blackwater")

static func build(root: Node3D) -> Dictionary:
	var s := Site.new()
	s.root = root
	var root_node := root
	var conc := s.m(Color(0.24, 0.25, 0.26))
	var wet := s.m(Color(0.13, 0.14, 0.16), 0.2, 0.55)
	var rust := s.m(Color(0.30, 0.17, 0.11), 0.5, 0.6)
	var red := s.m(Color(1.0, 0.12, 0.08), 0.0, 0.4, 2.0)
	var white := s.m(Color(0.9, 0.92, 0.95), 0.0, 0.4, 1.4)
	# Banks and the chamber: the banks are thick, the chamber floor is its own slab.
	s.box(160, 240, -190, 190, -12, 0, wet)
	s.box(-240, -160, -190, 190, -12, 0, wet)
	s.box(-160, 160, -190, -150, -12, 0, conc)
	s.box(-160, 160, 150, 190, -12, 0, conc)
	s.box(-160, 160, -150, 150, -14, FLOOR, wet)
	# Perimeter wall.
	s.box(-236, 236, -190, -186, 0, 12, conc)
	s.box(-236, 236, 186, 190, 0, 12, conc)
	s.box(-240, -236, -186, 186, 0, 12, conc)
	s.box(236, 240, -186, 186, 0, 12, conc)
	# Upper crossing: a crest bridge with parapets, and its red level markers.
	s.box(-160, 160, -73, -57, -1.0, 0, wet)
	s.box(-160, 160, -73, -72, 0, 1.2, conc)
	s.box(-160, 160, -58, -57, 0, 1.2, conc)
	for x in range(-140, 141, 40):
		s.trim(x - 0.3, x + 0.3, -72.6, -72.4, 1.2, 4.0, red)
	# Lower crossing and its two ramps (44 m of run for 10 m).
	s.ramp_x("LowerRampW", Vector3(-116, FLOOR, 65), Vector3(-160, 0, 65), 14.0, wet)
	s.ramp_x("LowerRampE", Vector3(116, FLOOR, 65), Vector3(160, 0, 65), 14.0, wet)
	for x in range(-100, 101, 25):
		s.trim(x - 0.3, x + 0.3, 56.0, 74.0, FLOOR, FLOOR + 0.03, white)
	# Pump houses on the chamber floor: a door in the north wall and one in the south, roof flush with the gantry.
	for sx in [-1.0, 1.0]:
		var cx: float = 85.0 * sx
		var door := [{"lo": cx - 2.5, "hi": cx + 2.5, "top": FLOOR + 3.4}]
		Site.Builder.add_wall(root_node, "PumpN", "z", -15.0, -14.4, cx - 18, cx + 18, FLOOR, GANTRY - 0.4, door, conc)
		Site.Builder.add_wall(root_node, "PumpS", "z", 14.4, 15.0, cx - 18, cx + 18, FLOOR, GANTRY - 0.4, door, conc)
		s.box(cx - 18, cx - 17.4, -15, 15, FLOOR, GANTRY - 0.4, conc)
		s.box(cx + 17.4, cx + 18, -15, 15, FLOOR, GANTRY - 0.4, conc)
		s.box(cx - 18, cx + 18, -15, 15, GANTRY - 0.4, GANTRY, rust)
		s.trim(cx - 18, cx + 18, -15.05, -14.95, 2.0, 2.3, red)
		s.trim(cx - 6, cx + 6, -1, 1, FLOOR, FLOOR + 3.0, s.m(Color(0.2, 0.3, 0.35), 0.4, 0.5))
	# Maintenance gantry, 5 m wide, with stairs down to each bank and structural screens.
	s.box(-160, 160, -2.5, 2.5, GANTRY - 0.4, GANTRY, rust)
	s.flight("GantryStairsW", Vector3(-176, 0, 0), Vector3(-160, GANTRY, 0), 3.5, rust)
	s.flight("GantryStairsE", Vector3(176, 0, 0), Vector3(160, GANTRY, 0), 3.5, rust)
	for x in [-130.0, -40.0, 40.0, 130.0]:
		s.box(x - 0.4, x + 0.4, -2.5, 0.0, GANTRY, GANTRY + 2.4, rust)
		s.box(x - 0.4, x + 0.4, 0.0, 2.5, GANTRY, GANTRY + 0.9, rust)
	for x in range(-150, 151, 30):
		s.trim(x - 0.4, x + 0.4, -2.5, 2.5, GANTRY + 0.0, GANTRY + 0.04, white)
	# The inspection alcove at the chamber's north end.
	s.box(-9, -8, -150, -140, FLOOR, FLOOR + 4.0, conc)
	s.box(8, 9, -150, -140, FLOOR, FLOOR + 4.0, conc)
	# Bank cover on the verges, off every lane.
	for p in [Vector2(215, -30), Vector2(215, 30), Vector2(-215, -30), Vector2(-215, 30), Vector2(172, -100), Vector2(-172, 100), Vector2(172, 100), Vector2(-172, -100)]:
		s.box(p.x - 2.5, p.x + 2.5, p.y - 1.0, p.y + 1.0, 0, 1.3, conc)
	for p in [Vector2(-60, 30), Vector2(60, -30), Vector2(0, 40), Vector2(-120, 30), Vector2(120, -30)]:
		s.box(p.x - 2.0, p.x + 2.0, p.y - 1.0, p.y + 1.0, FLOOR, FLOOR + 1.3, conc)
	# Gates: two monumental slabs at the chamber's ends, for the skyline.
	s.trim(-30, 30, -149.5, -146, FLOOR, 8.0, rust)
	s.trim(-30, 30, 146, 149.5, FLOOR, 8.0, rust)
	# Lamp posts on the crest parapets and the outer verges: height for the eye, nothing to snag on.
	var pole := s.m(Color(0.12, 0.13, 0.15), 0.5, 0.5)
	var posts: Array = []
	for x in range(-140, 141, 40):
		posts.append_array([Vector3(x + 20, 1.2, -72.5), Vector3(x + 20, 1.2, -57.5)])
	for z in range(-150, 151, 50):
		posts.append_array([Vector3(-231, 0, z), Vector3(231, 0, z)])
	for x in range(-140, 141, 56):
		posts.append_array([Vector3(x, FLOOR, -149), Vector3(x, FLOOR, 149)])
	for p: Vector3 in posts:
		var tall := 16.0 if p.y < 0.0 else 8.0
		s.trim(p.x - 0.15, p.x + 0.15, p.z - 0.15, p.z + 0.15, p.y, p.y + tall, pole)
		s.trim(p.x - 0.7, p.x + 0.7, p.z - 0.4, p.z + 0.4, p.y + tall, p.y + tall + 0.35, white)
	_pools(s, conc)
	_graphs(s)
	_loot(s)
	for p in [Vector3(0, 4, -65), Vector3(0, -5, 65), Vector3(-85, -3, 0), Vector3(85, -3, 0), Vector3(-195, 5, 105), Vector3(195, 5, -105), Vector3(0, 9, 0), Vector3(-190, 6, 0), Vector3(190, 6, 0)]:
		Builder_fill(s, p)
	var fence := Site.Builder.Fence.new()
	fence.name = "Fence"
	fence.half = EDGE
	fence.top = 60.0
	root.add_child(fence)
	Art.dress(root, "blackwater")
	return s.info(-24.0)

static func Builder_fill(s, p: Vector3) -> void:
	Site.Builder.add_arena_fill(s.root, p, Color(1.0, 0.45, 0.35) if p.y < 2.0 else Color(0.8, 0.9, 1.0), 28.0)

static func _pools(s, mat: StandardMaterial3D) -> void:
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var cx := 195.0 * sx
		var cz := 105.0 if k == 0 else -105.0
		var dz := -1.0 if k == 0 else 1.0   # toward the bank road
		# Yard x cx-24..cx+24 (clamped inside the perimeter), z cz-16..cz+16; vehicle gap on the road side.
		var x0 := cx - 24.0
		var x1 := minf(cx + 24.0, 232.0) if sx > 0 else cx + 24.0
		x0 = maxf(x0, -232.0)
		var near_z := cz + dz * 16.0
		var far_z := cz - dz * 16.0
		Site.Builder.add_wall(s.root, "PoolRoad", "z", minf(near_z, near_z + dz), maxf(near_z, near_z + dz), x0, x1, 0.0, 5.0, [{"lo": cx - 7.0, "hi": cx + 7.0, "top": 5.0}], mat)
		s.box(x0, x1, minf(far_z, far_z - dz), maxf(far_z, far_z - dz), 0, 5, mat)
		var inner_x := cx - 24.0 * sx   # the side toward the chamber
		var foot_c := cz
		Site.Builder.add_wall(s.root, "PoolFoot", "x", minf(inner_x, inner_x + sx * 0.0 - 0.5), maxf(inner_x, inner_x + 0.5), cz - 16.0, cz + 16.0, 0.0, 5.0, [{"lo": foot_c - 2.0, "hi": foot_c + 2.0, "top": 3.2}], mat)
		var outer_x := cx + 24.0 * sx
		s.box(minf(outer_x, outer_x + 0.5), maxf(outer_x, outer_x + 0.5), cz - 16, cz + 16, 0, 5, mat)
		var yaw := 0.0 if k == 0 else PI
		s.vspawns.append({"kind": "car", "pos": Vector3(cx, 0, cz), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx - 9.0, 0, cz), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx + 9.0, 0, cz), "yaw": yaw})
		for p in [Vector2(-14, 10), Vector2(14, 10), Vector2(-14, -10), Vector2(14, -10)]:
			s.spawns.append(Vector3(cx + p.x * sx * 0.0 + p.x, 0.2, cz + p.y * (1.0 if k == 0 else -1.0)))

static func _loot(s) -> void:
	# Chamber and bank spawns: four dispersed.
	var hubs := [Vector3(-40, FLOOR + 0.2, 25), Vector3(40, FLOOR + 0.2, -25), Vector3(-178, 0.2, -20), Vector3(178, 0.2, 20)]
	var west: Array = s.spawns.slice(0, 4)
	var east: Array = s.spawns.slice(4, 8)
	s.spawns = [west[0], east[0], west[1], east[1], west[2], east[2], west[3], east[3]] + hubs
	for p in [Vector3(0, FLOOR + 0.8, -146), Vector3(0, GANTRY + 0.8, 0), Vector3(-85, FLOOR + 0.8, -8), Vector3(85, FLOOR + 0.8, 8),
			Vector3(-60, FLOOR + 0.8, 30), Vector3(60, FLOOR + 0.8, -30), Vector3(0, FLOOR + 0.8, 42), Vector3(215, 0.8, -10),
			Vector3(-215, 0.8, 10), Vector3(172, 0.8, -90), Vector3(-172, 0.8, 90), Vector3(-212, 0.8, -100), Vector3(212, 0.8, 100),
			Vector3(-130, GANTRY + 0.8, 0), Vector3(130, GANTRY + 0.8, 0), Vector3(0, FLOOR + 0.8, -120)]:
		s.spots.append(p)
	s.pickups.append({"pos": Vector3(0, FLOOR + 0.8, -146), "kind": "launcher"})
	s.pickups.append({"pos": Vector3(0, GANTRY + 0.8, 0), "kind": "sniper"})
	s.pickups.append({"pos": Vector3(-85, FLOOR + 0.8, -8), "kind": "health"})
	s.pickups.append({"pos": Vector3(85, FLOOR + 0.8, 8), "kind": "health"})
	s.pickups.append({"pos": Vector3(-60, FLOOR + 0.8, 30), "kind": "shotgun"})
	s.pickups.append({"pos": Vector3(60, FLOOR + 0.8, -30), "kind": "ammo"})
	s.pickups.append({"pos": Vector3(215, 0.8, -10), "kind": "shotgun"})
	s.pickups.append({"pos": Vector3(-215, 0.8, 10), "kind": "ammo"})

static func _graphs(s) -> void:
	# ---- vehicles: upper crossing, east bank, lower ramp, chamber, west ramp, west bank, and back
	for p in [["up_w", -160, 0.0, -65], ["up_m", 0, 0.0, -65], ["up_e", 160, 0.0, -65], ["eb_n", 190, 0.0, -65], ["eb_m", 190, 0.0, 0],
			["eb_s", 190, 0.0, 65], ["lr_e_top", 160, 0.0, 65], ["lr_e_bot", 116, FLOOR, 65], ["lc_m", 0, FLOOR, 65], ["lr_w_bot", -116, FLOOR, 65],
			["lr_w_top", -160, 0.0, 65], ["wb_s", -190, 0.0, 65], ["wb_m", -190, 0.0, 0], ["wb_n", -190, 0.0, -65],
			["pw_in", -195, 0.0, 105], ["pw_out", -190, 0.0, 85], ["pe_in", 195, 0.0, -105], ["pe_out", 190, 0.0, -85]]:
		s.vnode(p[0], Vector3(p[1], p[2] + 0.3, p[3]))
	s.vchain(["up_w", "up_m", "up_e", "eb_n", "eb_m", "eb_s", "lr_e_top", "lr_e_bot", "lc_m", "lr_w_bot", "lr_w_top", "wb_s", "wb_m", "wb_n", "up_w"])
	s.vchain(["pw_in", "pw_out", "wb_s"])
	s.vchain(["pe_in", "pe_out", "eb_n"])
	# ---- on foot
	var flat := {
		"pw_a": [-209, 95], "pw_b": [-181, 95], "pw_c": [-209, 115], "pw_d": [-181, 115], "pw_door": [-169, 105],
		"pe_a": [209, -95], "pe_b": [181, -95], "pe_c": [209, -115], "pe_d": [181, -115], "pe_door": [169, -105],
		"wbank": [-178, 0], "ebank": [178, 0], "wcover": [-215, -20], "ecover": [215, 20],
		"gw": [-176, 0], "ge": [176, 0]}
	for id in flat:
		s.node(id, Vector3(flat[id][0], 0.2, flat[id][1]))
	s.node("g_w", Vector3(-150, GANTRY + 0.2, 0))
	s.node("g_m", Vector3(0, GANTRY + 0.2, 0))
	s.node("g_e", Vector3(150, GANTRY + 0.2, 0))
	s.node("roof_w", Vector3(-85, GANTRY + 0.2, 0))
	s.node("roof_e", Vector3(85, GANTRY + 0.2, 0))
	s.node("c_w", Vector3(-116, FLOOR + 0.2, 65))
	s.node("c_e", Vector3(116, FLOOR + 0.2, 65))
	s.node("c_m", Vector3(0, FLOOR + 0.2, 65))
	s.node("c_alcove", Vector3(0, FLOOR + 0.2, -145))
	s.node("c_n", Vector3(0, FLOOR + 0.2, -100))
	s.node("c_nw", Vector3(-60, FLOOR + 0.2, -60))
	s.node("c_ne", Vector3(60, FLOOR + 0.2, -60))
	s.node("c_mid", Vector3(0, FLOOR + 0.2, 25))
	s.node("c_ph_w", Vector3(-85, FLOOR + 0.2, -22))
	s.node("c_ph_e", Vector3(85, FLOOR + 0.2, 22))
	s.node("ph_w_in", Vector3(-85, FLOOR + 0.2, -9))
	s.node("ph_e_in", Vector3(85, FLOOR + 0.2, 9))
	s.node("bw_s", Vector3(-176, 0.2, 65))
	s.node("be_s", Vector3(176, 0.2, 65))
	s.node("bw_n", Vector3(-176, 0.2, -65))
	s.node("be_n", Vector3(176, 0.2, -65))
	s.node("u_m", Vector3(0, 0.2, -65))
	s.chain(["pw_a", "pw_c", "pw_d", "pw_b", "pw_a"])
	s.chain(["pw_b", "pw_door", "wbank", "gw", "g_w", "roof_w", "g_m", "roof_e", "g_e", "ge", "ebank"])
	s.chain(["pe_a", "pe_c", "pe_d", "pe_b", "pe_a"])
	s.chain(["pe_b", "pe_door", "ebank"])
	s.chain(["wbank", "bw_s", "c_w", "c_m", "c_e", "be_s", "ebank"])
	s.chain(["wbank", "bw_n", "u_m", "be_n", "ebank"])
	s.chain(["c_m", "c_mid", "c_n", "c_alcove"])
	s.chain(["c_w", "c_ph_w", "c_mid", "c_ph_e", "c_e"])
	s.chain(["c_n", "c_nw", "c_ph_w"])
	s.chain(["c_n", "c_ne", "c_ph_e"])
	s.chain(["c_ph_w", "ph_w_in"])
	s.chain(["c_ph_e", "ph_e_in"])
	s.chain(["wbank", "wcover"])
	s.chain(["ebank", "ecover"])
