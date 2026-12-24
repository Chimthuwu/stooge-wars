extends RefCounted
# Deck 16's pickups as the owner wants them: a pickup of kind "from" at "pos" becomes "to".
# Positions are the imported level's own (sniper at (29.1, 24.2, 20.7) is kept: the high one, over the ramps).
const DECK16_KIND_FIXES := [{"from": "sniper", "to": "thump", "pos": Vector3(-36.687, 16.109, 53.0)},
	# Fred's launcher left the game; this ledge held blades in the original.
	{"from": "fred", "to": "glaive", "pos": Vector3(-32.8, 21.5, 21.1)}]
# Classic UT99 arena loader & runtime controller (Deck 16 prototype).
# Loads locally converted UT99 scenes from gitignored `res://ut99_imported/`,
# wires twin StandOpenTimed elevator movers, teleporter visuals, slime hazard
# volumes, pickups, spawns, and verified UT99 ReachSpec bot navigation.

const Builder := preload("res://arena_builder.gd")
const Navigation := preload("res://arena_navigation.gd")

const DECK16_SCENE := "res://ut99_imported/dm_deck16/deck16.scn"
const DECK16_META := "res://ut99_imported/dm_deck16/deck16_arena.json"

# Walking points of the level clear of every item, the one farthest from any gun first. The data
# decides, so every machine picks the same ones.
static func _free_spots(data: Dictionary, pickups: Array) -> Array:
	var open: Array = []
	var classes: Dictionary = data.get("nav_classes", {})
	var ids: Array = data.get("nav_nodes", {}).keys()
	ids.sort()
	for id in ids:
		if str(classes.get(id, "")) != "PathNode":
			continue
		var p: Array = data.nav_nodes[id]
		var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
		var slimed := false
		for zone in data.get("zones", []):
			for b in zone.boxes:
				if at.x > b.min[0] and at.x < b.max[0] and at.z > b.min[2] and at.z < b.max[2] and at.y > b.min[1] - 1.0 and at.y < b.max[1] + 1.5:
					slimed = true
		if not slimed and pickups.all(func(item): return at.distance_to(item.pos) > 5.0):
			open.append(at)
	var guns: Array = pickups.filter(func(item): return not item.kind in ["health", "flak", "leap"]).map(func(item): return item.pos)
	var found: Array = []
	while found.size() < 16 and not open.is_empty():
		var best := Vector3.ZERO
		var gap := -1.0
		for at in open:
			var near := INF
			for gun in guns:
				near = minf(near, at.distance_to(gun))
			if near > gap:
				gap = near
				best = at
		found.append(best)
		guns.append(best)
		open.erase(best)
	return found

class LiftController extends Node:
	var movers: Array = []  # {"node": Node3D, "base": Vector3, "top": Vector3, "half_xz": Vector2, "top_local_y": float, "move_time": float, "stay_time": float, "t": float, "state": String, "wait": float}
	var game

	func _ready() -> void:
		game = get_parent().get_parent()

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(game):
			return
		var riders: Array = []
		if is_instance_valid(game.player):
			riders.append(game.player)
		if game.mp:
			for b in game.mp.bodies():
				if b != game.player and is_instance_valid(b) and b.is_inside_tree():
					riders.append(b)

		for mv in movers:
			var body: Node3D = mv.node
			if not is_instance_valid(body):
				continue
			var top_y: float = body.position.y + mv.top_local_y
			var half_xz: Vector2 = mv.half_xz
			var rider_on := false
			var bot_waiting_top := false

			for r in riders:
				var rp: Vector3 = r.global_position
				if absf(rp.x - body.position.x) <= half_xz.x + 0.35 and absf(rp.z - body.position.z) <= half_xz.y + 0.35:
					if absf(rp.y - top_y) <= 1.25:
						rider_on = true
				# If a bot is waiting at the top doorway for this lift, summon it up.
				if r != game.player:
					var top_world_y: float = mv.base.y + mv.top.y + mv.top_local_y
					if absf(rp.y - top_world_y) < 1.5 and Vector2(rp.x - body.position.x, rp.z - body.position.z).length() < half_xz.x + 4.5:
						bot_waiting_top = true

			match mv.state:
				"idle":
					if rider_on or bot_waiting_top:
						mv.state = "rising"
				"rising":
					mv.t = minf(1.0, mv.t + delta / maxf(0.1, mv.move_time))
					if mv.t >= 1.0:
						mv.state = "open"
						mv.wait = mv.stay_time
				"open":
					mv.wait -= delta
					if mv.wait <= 0.0:
						mv.state = "lowering"
				"lowering":
					mv.t = maxf(0.0, mv.t - delta / maxf(0.1, mv.move_time))
					if mv.t <= 0.0:
						mv.state = "idle"

			var new_pos: Vector3 = mv.base.lerp(mv.base + mv.top, mv.t)
			body.position = new_pos
			# Riders are carried by the AnimatableBody3D's own platform motion. Carrying them
			# again here by hand moved them twice per frame and launched them off the lift.


static func grade() -> Dictionary:
	return {
		"sky_energy": 0.3,
		"ambient": Color(0.52, 0.52, 0.66),
		"fog": Color(0.045, 0.040, 0.065),
		"fog_density": 0.0035,
		"light_a": Color(0.84, 0.84, 0.95),
		"light_energy": 0.85,
		"exposure": 1.3,
		"glow": 0.35,
	}


static func hazard_at(arena_info: Dictionary, pos: Vector3) -> Dictionary:
	for box in arena_info.get("hazard_boxes", []):
		var bmin: Vector3 = box["min"]
		var bmax: Vector3 = box["max"]
		if pos.x >= bmin.x and pos.x <= bmax.x and pos.y >= bmin.y and pos.y <= bmax.y and pos.z >= bmin.z and pos.z <= bmax.z:
			return box
	return {}


static func build_deck16(root: Node3D) -> Dictionary:
	if not ResourceLoader.exists(DECK16_SCENE) or not FileAccess.file_exists(DECK16_META):
		push_warning("UT99 Deck 16 local assets not found in res://ut99_imported/dm_deck16/. Run tools/ut99_convert.py and tools/ut99_import.gd locally.")
		return _build_missing_stub(root)

	var packed: PackedScene = ResourceLoader.load(DECK16_SCENE)
	var scene_inst := packed.instantiate()
	root.add_child(scene_inst)
	_refinish(scene_inst)

	var meta_text := FileAccess.get_file_as_string(DECK16_META)
	var data = JSON.parse_string(meta_text)
	if not (data is Dictionary):
		return _build_missing_stub(root)

	# Wire Twin Elevators (StandOpenTimed movers)
	var lift_ctrl := LiftController.new()
	lift_ctrl.name = "Deck16Lifts"
	var movers_node := scene_inst.get_node_or_null("SpecialFeatures/Movers")
	var lift_infos: Array = []
	for mv in data.get("movers", []):
		var mnode: Node3D = movers_node.get_node_or_null(str(mv["name"])) if movers_node else null
		if not mnode:
			continue
		var keys: Array = mv.get("keys", [])
		var top_off := Vector3.ZERO
		if keys.size() >= 2:
			var k1: Array = keys[1]
			top_off = Vector3(float(k1[0]), float(k1[1]), float(k1[2]))
		var base := Vector3(float(mv["pos"][0]), float(mv["pos"][1]), float(mv["pos"][2]))
		var hxz: Array = mv.get("half_xz", [3.3, 3.3])
		var half_xz := Vector2(float(hxz[0]), float(hxz[1]))
		var top_local_y := float(mv.get("top_local_y", 0.1))
		var entry := {
			"name": str(mv["name"]),
			"node": mnode,
			"base": base,
			"top": top_off,
			"half_xz": half_xz,
			"top_local_y": top_local_y,
			"move_time": float(mnode.get_meta("move_time", 1.75)),
			"stay_time": float(mnode.get_meta("stay_open_time", 4.0)),
			"t": 0.0,
			"state": "idle",
			"wait": 0.0,
		}
		lift_ctrl.movers.append(entry)
		lift_infos.append(entry)
	root.add_child(lift_ctrl)

	# Teleporters & glowing pad visuals
	var teleports: Array = []
	var tp_mat := Builder.neon_material(Color(0.25, 0.95, 0.45), 2.4)
	for tp in data.get("teleporters", []):
		var p_arr: Array = tp["pos"]
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		_add_teleporter_visual(root, pos, tp_mat)
		if tp.has("target"):
			var t_arr: Array = tp["target"]
			var target := Vector3(float(t_arr[0]), float(t_arr[1]), float(t_arr[2]))
			teleports.append({"pos": pos, "target": target, "radius": 1.9})

	# Spawns
	var spawns: Array = []
	for s_arr in data.get("spawns", []):
		spawns.append(Vector3(float(s_arr[0]), float(s_arr[1]), float(s_arr[2])))

	# Pickups & extra weapon spots
	var pickups: Array = []
	var weapon_spots: Array = []
	for pk in data.get("pickups", []):
		var p_arr: Array = pk["pos"]
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		var kind := str(pk["kind"])
		# One sniper is kept, on the high spot over the ramps; the other becomes a thumper.
		for fix in DECK16_KIND_FIXES:
			if kind == fix["from"] and pos.distance_to(fix["pos"]) < 1.0:
				kind = fix["to"]
		pickups.append({"pos": pos, "kind": kind, "fixed": bool(pk.get("fixed", true))})
		if pk["kind"] in ["launcher", "shotgun", "sniper", "laser", "plasma", "nailer", "rail", "arc", "grenade", "saw", "sticky", "glaive", "thump"]:
			weapon_spots.append(pos)

	# The game tops an arena up to a set number of guns. Give it standing room of its own: handed the item
	# spots themselves it put a second gun on each of them.
	weapon_spots = _free_spots(data, pickups)

	# Slime hazard boxes (inset slightly from ceiling/walls, top just below Goop3 surface)
	var hazard_boxes: Array = []
	for z in data.get("zones", []):
		var dps := float(z.get("damage_per_sec", 35.0))
		for box in z.get("boxes", []):
			var bmin := Vector3(float(box["min"][0]), float(box["min"][1]), float(box["min"][2]))
			var bmax := Vector3(float(box["max"][0]), float(box["max"][1]), float(box["max"][2]))
			# Trim top slightly below surface rim and keep non-zero thickness
			if bmax.y - bmin.y > 0.35:
				bmax.y -= 0.15
			hazard_boxes.append({"min": bmin, "max": bmax, "damage": maxi(8, roundi(dps * 0.4))})

	# Navigation graph (both undirected edges for connectivity check & directed edges for routing)
	var nav_nodes := {}
	var raw_nav: Dictionary = data.get("nav_nodes", {})
	for nid in raw_nav:
		var a: Array = raw_nav[nid]
		nav_nodes[str(nid)] = Vector3(float(a[0]), float(a[1]), float(a[2]))

	var nav_classes: Dictionary = data.get("nav_classes", {})
	var directed_edges: Array = []
	var undirected_edges: Array = []
	var seen_undir := {}
	for e in data.get("directed_edges", []):
		var f_id := str(e["from"])
		var t_id := str(e["to"])
		if not nav_nodes.has(f_id) or not nav_nodes.has(t_id):
			continue
		directed_edges.append({
			"from": f_id,
			"to": t_id,
			"flags": int(e.get("flags", 1)),
			"special": bool(e.get("special", false)),
		})
		var key := "%s|%s" % [f_id, t_id] if f_id < t_id else "%s|%s" % [t_id, f_id]
		if not seen_undir.has(key):
			seen_undir[key] = true
			undirected_edges.append([f_id, t_id])

	# Map LiftCenter nodes to their physical Mover node
	var nav_lifts := {}
	for nid in nav_nodes:
		if str(nav_classes.get(nid, "")) == "LiftCenter":
			var np: Vector3 = nav_nodes[nid]
			var best_mv = null
			var best_d := 8.0
			for mv in lift_infos:
				var d := Vector2(np.x - mv.base.x, np.z - mv.base.z).length()
				if d < best_d:
					best_d = d
					best_mv = mv
			if best_mv != null:
				nav_lifts[nid] = best_mv

	var m_info: Dictionary = data.get("meta", {})
	return {
		"player_spawn": spawns[0] if not spawns.is_empty() else Vector3(0, 1, 0),
		"bot_spawn": spawns[1] if spawns.size() > 1 else Vector3(4, 1, 0),
		"spawn_points": spawns,
		"gravity": 15.0,
		"jump": 7.6,
		"air_jump": 7.6,
		"dodge_speed": 10.0,
		"dodge_time": 0.20,
		"dodge_cooldown": 0.8,
		"jump_pads": [],
		"ramps": [],
		"pickups": pickups,
		"portal_spot": Vector3.INF,  # Deck16 uses UT99 teleporters; omit floating portal module
		"weapon_spots": weapon_spots,
		"teleports": teleports,
		"hazard_boxes": hazard_boxes,
		"nav_reach": 1.6,
		"nav_replan": 0.4,
		"nav_nodes": nav_nodes,
		"nav_edges": undirected_edges,
		"nav_directed_edges": directed_edges,
		"nav_classes": nav_classes,
		"nav_lifts": nav_lifts,
		"strict_nav_graph": true,
		"void_y": float(m_info.get("void_y", -14.0)),
		"bot_speed": Navigation.BOT_SPEED,
		"bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
	}


static func _add_teleporter_visual(root: Node3D, pos: Vector3, mat: StandardMaterial3D) -> void:
	var pad := MeshInstance3D.new()
	pad.name = "TeleporterPad"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.05
	cyl.bottom_radius = 1.25
	cyl.height = 0.14
	pad.mesh = cyl
	pad.position = pos + Vector3(0, 0.07, 0)
	pad.material_override = mat
	root.add_child(pad)

	var light := OmniLight3D.new()
	light.name = "TeleporterGlow"
	light.position = pos + Vector3(0, 1.0, 0)
	light.light_color = Color(0.3, 1.0, 0.5)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.shadow_enabled = false
	root.add_child(light)


static func _build_missing_stub(root: Node3D) -> Dictionary:
	var floor_mat := Builder.palette_material("carbon")
	Builder.add_box(root, "StubFloor", Vector3(0, -0.5, 0), Vector3(44, 1, 44), floor_mat)
	var spawns := [
		Vector3(-14, 0.5, -14), Vector3(14, 0.5, 14), Vector3(-14, 0.5, 14),
		Vector3(14, 0.5, -14), Vector3(0, 0.5, -16), Vector3(0, 0.5, 16),
	]
	var nav := {
		"c": Vector3(0, 0.2, 0), "n": Vector3(0, 0.2, -14), "s": Vector3(0, 0.2, 14),
		"w": Vector3(-14, 0.2, 0), "e": Vector3(14, 0.2, 0),
		"nw": Vector3(-14, 0.2, -14), "ne": Vector3(14, 0.2, -14),
		"sw": Vector3(-14, 0.2, 14), "se": Vector3(14, 0.2, 14),
	}
	var edges := [
		["c", "n"], ["c", "s"], ["c", "w"], ["c", "e"],
		["n", "nw"], ["n", "ne"], ["s", "sw"], ["s", "se"],
		["w", "nw"], ["w", "sw"], ["e", "ne"], ["e", "se"],
	]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"pickups": [{"pos": Vector3(0, 0.7, 0), "kind": "health"}],
		"weapon_spots": [Vector3(-6, 0.7, 0), Vector3(6, 0.7, 0), Vector3(0, 0.7, -6), Vector3(0, 0.7, 6)],
		"nav_nodes": nav, "nav_edges": edges, "void_y": -6.0,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
	}

# The local scene predates this finish. Override its surfaces per instance so that
# a locally converted copy needs no reimport and retains its UVs and movers.
const MELT := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 ground;
void vertex() { ground = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz; }
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
	vec2 i = floor(p), u = fract(p);
	u = u*u*(3.0-2.0*u);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),
		mix(hash(i+vec2(0,1)),hash(i+1.0),u.x),u.y);
}
void fragment() {
	vec2 drift = vec2(.024,-.095)*TIME;
	vec2 p = ground * vec2(.63,.38) + drift;
	vec2 warp = vec2(field(p*1.4-drift),field(p.yx*.91+drift));
	p += .72*warp + .16*field(p*5.0);
	float vein = abs(field(p) + .22*field(p*3.5) - .61);
	float grit = field(p*14.0);
	float crust = smoothstep(.016,.145,vein+.055*(grit-.5));
	float flow = 1.0-smoothstep(.0,.046,vein);
	vec3 rock = mix(vec3(.055,.023,.027),vec3(.24,.05,.012),grit);
	ALBEDO = mix(vec3(1.0,.21,.018),rock,crust);
	EMISSION = vec3(1.0,.32,.018)*(1.0-crust)*.52 + vec3(1.0,.62,.13)*flow;
}
"""

static func _refinish(scene: Node3D) -> void:
	var molten := ShaderMaterial.new()
	molten.shader = Shader.new()
	molten.shader.code = MELT
	var finishes := {}
	var pool := false
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface in part.mesh.get_surface_count():
			var old := part.get_active_material(surface) as StandardMaterial3D
			if not old:
				continue
			if old.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and old.emission_enabled and old.emission.g > old.emission.b:
				part.set_surface_override_material(surface, molten)
				pool = true
			elif old.albedo_texture and old.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				if not finishes.has(old):
					var plate := old.duplicate() as StandardMaterial3D
					plate.roughness = 0.47 if old.metallic > 0.4 else 0.74
					plate.metallic_specular = 0.48
					plate.albedo_color = Color(1.12, 1.15, 1.18)
					if plate.emission_enabled and old.emission_energy_multiplier < 1.1:
						plate.emission_energy_multiplier *= 0.62
					finishes[old] = plate
				part.set_surface_override_material(surface, finishes[old])
	if pool:
		for at in [Vector3(29, 8, -15), Vector3(44, 8, -15), Vector3(36, 8, -29)]:
			var bounce := OmniLight3D.new()
			bounce.name = "FurnaceBounce"
			bounce.position = at
			bounce.light_color = Color(1.0, 0.33, 0.08)
			bounce.light_energy = 2.6
			bounce.omni_range = 11
			bounce.omni_attenuation = 0.65
			bounce.distance_fade_enabled = true
			bounce.distance_fade_begin = 34.0
			bounce.distance_fade_length = 12.0
			scene.add_child(bounce)
