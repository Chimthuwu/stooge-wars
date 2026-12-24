extends Node3D
# What has happened on the ground and walls (surface/surface.gd builds it after the materials): oil
# under where cars stand, skids, cracks and repairs in the asphalt, covers and grates, gum and scuffs on
# pavements, stains under drips, posters and stickers on city walls, warning labels and rust runs on
# works. Placed in clusters round the places people actually go (the map's nav nodes and spawns), each
# one fitted to the real surface under all four of its corners, so nothing hangs in the air or over an
# edge. One mesh for all of them (one draw), plus one each for the Zombie Apocalypse (blood, soot) and
# the Invasion (residue), which only show while that mode runs. No collision; nothing else is touched.
# The atlas is drawn by tools/make_surface_decals.py.

const ATLAS := preload("res://art/surface/decals.png")
const SHADER := preload("res://surface/decal.gdshader")

enum { OIL, SKID, MANHOLE, GRATE, CRACK, PATCH, WATER, GUM, POSTER, STICKERS, WARNING, RUST, SOOT, BLOOD, ALIEN, SCUFFS }

# [width, length] in metres, and how glossy it is (oil and blood shine).
const SIZE := {OIL: [1.6, 1.3, 0.8], SKID: [1.1, 5.5, 0.1], MANHOLE: [0.95, 0.95, 0.3], GRATE: [0.55, 0.8, 0.3],
	CRACK: [2.4, 2.4, 0.0], PATCH: [2.2, 1.6, 0.15], WATER: [2.2, 1.8, 0.2], GUM: [1.6, 1.6, 0.1],
	POSTER: [1.7, 1.7, 0.1], STICKERS: [1.1, 1.1, 0.2], WARNING: [0.6, 0.6, 0.3], RUST: [0.9, 2.6, 0.1],
	SOOT: [2.6, 2.6, 0.0], BLOOD: [1.9, 1.6, 0.7], ALIEN: [2.6, 2.6, 0.6], SCUFFS: [1.6, 1.6, 0.0]}

# What lies on each kind of floor, and how often.
const FLOOR := {
	"road": {OIL: 3, CRACK: 3, PATCH: 2, SKID: 2, MANHOLE: 1, WATER: 1},
	"street": {OIL: 2, CRACK: 2, PATCH: 1, MANHOLE: 1, GUM: 2, WATER: 1, GRATE: 1},
	"pave": {GUM: 3, CRACK: 2, WATER: 2, SCUFFS: 2, GRATE: 1},
	"concrete": {OIL: 2, CRACK: 3, WATER: 2, PATCH: 1, SCUFFS: 2},
	"metal": {OIL: 3, SCUFFS: 2, WATER: 1},
	"interior": {SCUFFS: 3, WATER: 1},
	"dirt": {OIL: 1, SCUFFS: 1},
}
# What is on the walls, by the kind of place.
const WALL := {
	"urban": {POSTER: 3, STICKERS: 3, WARNING: 1, RUST: 1},
	"industrial": {WARNING: 2, RUST: 3, SOOT: 1},
	"tech": {WARNING: 2, RUST: 1},
	"old": {SOOT: 2, RUST: 1},
	"park": {WARNING: 2, RUST: 2},
}
const STYLE := {
	MapCatalog.BRIDGEWORKS: ["industrial", 70], MapCatalog.FOUNDRY: ["industrial", 70], MapCatalog.HELIX: ["tech", 50],
	MapCatalog.YARD: ["industrial", 80], MapCatalog.PSYCHOSIS_BASIN: ["old", 50], MapCatalog.QUARRY: ["industrial", 70],
	MapCatalog.DUSTBOWL: ["industrial", 70], MapCatalog.LOWLINE: ["urban", 130], MapCatalog.BLACKWATER_LOCK: ["industrial", 100],
	MapCatalog.VICE_DISTRICT: ["urban", 160], MapCatalog.ORBITAL_SIEGE: ["tech", 50], MapCatalog.KICKFLIP_DISTRICT: ["urban", 130],
	MapCatalog.NEON_SHORES: ["urban", 120], MapCatalog.FOGBOUND: ["urban", 90], MapCatalog.JURASSIC: ["park", 50],
	MapCatalog.REDLINE_CITY: ["urban", 150], MapCatalog.MIDNIGHT: ["urban", 120],
}
const RACING := [MapCatalog.REDLINE_CITY, MapCatalog.MIDNIGHT]

var rng := RandomNumberGenerator.new()
var space: PhysicsDirectSpaceState3D
var map := -1
var count := 0
var tools := {}            # layer name -> SurfaceTool
var mode_meshes := {}      # "zombie" / "invasion" -> MeshInstance3D
var owner_pass             # surface/surface.gd, to read what a floor is made of

static func build(pass_node: Node3D, root: Node3D, choice: int, _profile: Dictionary) -> Node3D:
	if not STYLE.has(choice) or not root.is_inside_tree():
		return null
	var d := new()
	d.name = "SurfaceDecals"
	d.map = choice
	d.owner_pass = pass_node
	pass_node.add_child(d)
	d.place(root)
	return d

func place(root: Node3D) -> void:
	space = root.get_world_3d().direct_space_state
	rng.seed = hash("decals%d" % map)
	var info: Dictionary = owner_pass.game.arena_info if owner_pass.game else {}
	var points: Array = []
	var nav = info.get("nav_nodes", {})
	for p in (nav.values() if nav is Dictionary else nav):
		if p is Vector3:
			points.append(p)
	for p in info.get("spawn_points", []):
		if p is Vector3:
			points.append(p)
	for spot in info.get("weapon_spots", []):
		var p = spot.get("pos") if spot is Dictionary else spot
		if p is Vector3:
			points.append(p)
	if points.is_empty():
		return
	var style: String = STYLE[map][0]
	var budget: int = STYLE[map][1]
	var clusters := 0
	var tries := 0
	while clusters < budget and tries < budget * 4:
		tries += 1
		var centre: Vector3 = points[rng.randi() % points.size()] + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
		var hit := _down(centre + Vector3.UP * 2.5, 7.0)
		if hit.is_empty() or hit.normal.y < 0.95:
			continue
		clusters += 1
		var cat := _category(hit.collider)
		var kinds: Dictionary = FLOOR.get(cat, {})
		if map in RACING and cat in ["road", "street"]:
			kinds = kinds.duplicate()
			kinds[SKID] = 6
		for k in rng.randi_range(1, 3):
			if kinds.is_empty():
				break
			var at: Vector3 = hit.position + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			_floor_decal(_pick(kinds), at, "base")
		if rng.randf() < 0.55:
			_wall_cluster(hit.position, WALL[style], "base")
		# The modes' own marks, in the same places, hidden until the mode runs.
		if rng.randf() < 0.6:
			_floor_decal(BLOOD if rng.randf() < 0.7 else SOOT, hit.position + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), "zombie")
		if rng.randf() < 0.3:
			_wall_cluster(hit.position, {BLOOD: 1, SOOT: 2}, "zombie")
		if rng.randf() < 0.5:
			_floor_decal(ALIEN, hit.position + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), "invasion")
		if rng.randf() < 0.25:
			_wall_cluster(hit.position, {ALIEN: 1}, "invasion")
	for layer in tools:
		var st: SurfaceTool = tools[layer]
		var mi := MeshInstance3D.new()
		mi.name = "Decals_" + layer
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("atlas", ATLAS)
		m.set_shader_parameter("strength", 1.0 if layer == "base" else 0.0)
		mi.material_override = m
		mi.visible = layer == "base"
		add_child(mi)
		if layer != "base":
			mode_meshes[layer] = mi
	set_meta("count", count)

func set_mode(decay: float, alien: float) -> void:
	for layer in mode_meshes:
		var mi: MeshInstance3D = mode_meshes[layer]
		var s := decay if layer == "zombie" else alien
		mi.visible = s > 0.01
		(mi.material_override as ShaderMaterial).set_shader_parameter("strength", s * (0.7 if layer == "invasion" else 1.0))

func _pick(weights: Dictionary) -> int:
	var total := 0
	for k in weights:
		total += weights[k]
	var r := rng.randi_range(1, total)
	for k in weights:
		r -= weights[k]
		if r <= 0:
			return k
	return weights.keys()[0]

func _down(from: Vector3, reach: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, 1)
	return space.intersect_ray(q)

# What the floor under a point is made of, from the material the pass gave it (or the map's own shader).
func _category(collider: Object) -> String:
	var mats: Array = []
	if collider is Node:
		for n in (collider as Node).find_children("*", "MeshInstance3D", true, false):
			mats.append(_material_of(n))
		if mats.is_empty() and (collider as Node).get_parent() is MeshInstance3D:
			mats.append(_material_of((collider as Node).get_parent()))
	for m in mats:
		if m is ShaderMaterial:
			var sm: ShaderMaterial = m
			if sm.has_meta("floor_set"):
				var f: String = sm.get_meta("floor_set")
				if "asphalt" in f or "road" in f:
					return "road"
				if "paving" in f or "pavement" in f:
					return "pave"
				if "metal" in f or "grate" in f:
					return "metal"
				if "tiles" in f or "terrazzo" in f or "plank" in f or "deck" in f or "carpet" in f:
					return "interior"
				if "concrete" in f:
					return "concrete"
				return "dirt"
			var path := sm.shader.resource_path if sm.shader else ""
			if path.ends_with("city_ground.gdshader"):
				return "street"
			if sm.get_shader_parameter("mode") != null:
				match int(sm.get_shader_parameter("mode")):
					0: return "street"
					3: return "metal"
					_: return "concrete"
	return "concrete"

static func _material_of(mi: MeshInstance3D) -> Material:
	if mi.material_override:
		return mi.material_override
	if mi.mesh and mi.mesh.get_surface_count() > 0:
		var m := mi.get_surface_override_material(0)
		return m if m else mi.mesh.surface_get_material(0)
	return null

func _tool(layer: String) -> SurfaceTool:
	if not tools.has(layer):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[layer] = st
	return tools[layer]

func _floor_decal(kind: int, at: Vector3, layer: String) -> void:
	var hit := _down(at + Vector3.UP * 1.2, 3.0)
	if hit.is_empty() or hit.normal.y < 0.96:
		return
	var s: Array = SIZE[kind]
	var scale := rng.randf_range(0.8, 1.25)
	var half := Vector2(s[0], s[1]) * 0.5 * scale
	var turn: float = rng.randf_range(0, TAU) if kind != SKID else (floor(rng.randf_range(0, 4)) * PI * 0.5 + rng.randf_range(-0.15, 0.15))
	var u := Vector3(cos(turn), 0, sin(turn))
	var v := Vector3(-sin(turn), 0, cos(turn))
	var centre: Vector3 = hit.position
	# All four corners on the same floor: nothing over an edge, under a wall or across a step.
	for corner in [u * half.x + v * half.y, u * half.x - v * half.y, -u * half.x + v * half.y, -u * half.x - v * half.y]:
		var c := _down(centre + corner + Vector3.UP * 0.6, 1.2)
		if c.is_empty() or absf(c.position.y - centre.y) > 0.04:
			return
	_quad(layer, kind, centre + hit.normal * 0.018, u * half.x, v * half.y, hit.normal)

func _wall_cluster(from: Vector3, kinds: Dictionary, layer: String) -> void:
	var a := rng.randf_range(0, TAU)
	var dir := Vector3(cos(a), 0, sin(a))
	var eye := from + Vector3.UP * 1.4
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 9.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or absf(hit.normal.y) > 0.1:
		return
	var n: Vector3 = hit.normal
	var along := Vector3.UP.cross(n).normalized()
	for k in rng.randi_range(1, 3):
		var kind := _pick(kinds)
		var s: Array = SIZE[kind]
		var scale := rng.randf_range(0.85, 1.15)
		var half := Vector2(s[0], s[1]) * 0.5 * scale
		var height: float
		match kind:
			RUST: height = rng.randf_range(1.8, 2.8)
			SOOT, BLOOD: height = half.y - 0.1
			WARNING: height = rng.randf_range(1.4, 1.8)
			_: height = rng.randf_range(1.1, 1.6) + half.y * 0.2
		var centre: Vector3 = hit.position + along * rng.randf_range(-2.5, 2.5)
		centre.y = from.y + height
		# The wall has to be there, flat and the same distance away, at all four corners.
		var ok := true
		for corner in [along * half.x + Vector3.UP * half.y, along * half.x - Vector3.UP * half.y, -along * half.x + Vector3.UP * half.y, -along * half.x - Vector3.UP * half.y, Vector3.ZERO]:
			var p: Vector3 = centre + corner + n * 0.5
			var c := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - n * 1.0, 1))
			if c.is_empty() or c.normal.dot(n) < 0.97 or absf((c.position - centre).dot(n)) > 0.04:
				ok = false
				break
		if ok:
			_quad(layer, kind, centre + n * 0.015, along * half.x, Vector3.DOWN * half.y, n)

func _quad(layer: String, kind: int, centre: Vector3, u: Vector3, v: Vector3, n: Vector3) -> void:
	var st := _tool(layer)
	var cell := Vector2(kind % 4, kind / 4) * 0.25
	var tint := Color.from_hsv(rng.randf(), 0.05, rng.randf_range(0.85, 1.05))
	tint.a = SIZE[kind][2]
	var corners := [centre - u - v, centre + u - v, centre + u + v, centre - u + v]
	var uvs := [cell, cell + Vector2(0.25, 0), cell + Vector2(0.25, 0.25), cell + Vector2(0, 0.25)]
	# Mirrored or not, so two of a kind side by side are not twins.
	if rng.randf() < 0.5:
		uvs = [uvs[1], uvs[0], uvs[3], uvs[2]]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(tint)
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(corners[i])
	count += 1
