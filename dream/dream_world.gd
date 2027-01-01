extends "res://sky/base.gd"
# The open world: every place in the game cut into islands and hung between Hell and the moon.
# dream/plan.gd says where everything is; this builds it and makes it behave.
#   - you wake on a random stone, at the start and after every death;
#   - every way up ends over SPACE_LINE, where the moon takes you in from wherever you are;
#   - miss the ground (platform 0) far enough and you fall back in from space, with nothing to catch
#     hold of until you are low again, so falling is never a way up;
#   - landing on a biome stone changes the surfaces, the air, the traffic, the people and you.

const Plan := preload("res://dream/plan.gd")
const SkinWave := preload("res://dream/skin.gd")
const Line := preload("res://dream/line.gd")
const Beast := preload("res://dream/beast.gd")
const Visions := preload("res://dream/visions.gd")
const Dress := preload("res://dream/dress.gd")
const Moves := preload("res://dream/moves.gd")
const Gates := preload("res://dream/gates.gd")
const Parts := preload("res://dream/parts.gd")
const Play := preload("res://dream/play.gd")
const Weave := preload("res://dream/weave.gd")
const Ruins := preload("res://dream/ruins.gd")
const Bloom := preload("res://dream/bloom.gd")
const Folds := preload("res://dream/folds.gd")
const Down := preload("res://dream/down.gd")
const Orbit := preload("res://dream/orbit.gd")
const Foes := preload("res://dream/foes.gd")
const Haul := preload("res://dream/haul.gd")
const More := preload("res://dream/more.gd")
const Outward := preload("res://dream/far.gd")
const Skies := preload("res://dream/skies.gd")
const Lotus := preload("res://dream/lotus.gd")
const Highways := preload("res://sky/highways.gd")
const Landmarks := preload("res://sky/landmarks.gd")
const Civilians := preload("res://civilians.gd")
const Fighter := preload("res://fighter.gd")
const Builder := preload("res://arena_builder.gd")

const TRACK_Z := 99999.0          # for highways.gd: no straight railway here
const TRACK_REACH := 0.0
const LOW := 260.0                # a fall from space gives your hands back under this
const DROP_FROM := 1385.0
const FASTEST_UP := 31.0          # no pad, portal or swing throws you faster than this high up
const LIFT_SPEED := 13.0
const NEAR := 130.0               # moving pieces further than this from you stand still
const PHASE := Vector2(3.4, 1.7)  # seconds there, seconds gone
const PULL_TIME := 7.0

var plan := Plan.new()
var skin := SkinWave.new()
var vehicles = null                # hud.gd asks: there are none to drive here
var line
var roads
var gates                         # portals that belong to the place (dream/gates.gd)
var play                          # floors that open, loops and belts (dream/play.gd)
var kit                          # dream/dress.gd's pieces, for what is built here
var parts                         # what they are made of, and the portals in the streets (dream/parts.gd)
var folk
var visions
var folds                         # places put together by portals and biomes (dream/folds.gd)
var orbit                         # belts of islands, great wheels, small moons (dream/orbit.gd)
var foes                          # who is in the way (dream/foes.gd)
var haul                          # the long belts, their trains and portals (dream/haul.gd)
var more                          # what fills the sky between the cities (dream/more.gd)
var outer                         # the way out from the moon (dream/far.gd)
var moves
var concrete: StandardMaterial3D
var solids: Node3D                # everything built here, drawn as it is
var movers: Array = []            # {body, at, side, kind, phase, look}
var near_movers: Array = []
var crumbling: Array = []         # {body, look, t}
var lifts: Array = []             # {foot, top}
var fates: Array = []             # {at, biome}
var steps_at: Array = []          # every step top, in route order: [at, route, index]
var nests: Array = []             # {at, kinds, spots, wait}
var beasts: Array = []
var weave
var bloom
var ruins
var falling_in := false
var shaft := Vector2.ZERO
var had_portal := false
var had_hook := true
var pull: Array = []              # the curve in to the moon, while it has you
var pull_t := 0.0
var left_moon := false
var last_stone := -1
var woken := false
var grind := -1                   # the rail you are on
var grind_s := 0.0
var grind_way := 1.0
var grind_wait := 0.0
var grind_lengths: Array = []
var changed_from := Vector3.ZERO
var self_biome := 0
var ambush := 8.0
var tick := 0

# ---------------------------------------------------------------- what this world uses

func hostile() -> bool: return true
func uses_space() -> bool: return false
func uses_paths() -> bool: return false
func direct_climb() -> bool: return true
func floating_roads() -> bool: return true
# Each ring road is dressed by the city it runs round.
func road_theme(index: int) -> Dictionary:
	var look: Dictionary = Lotus.LOOKS[[0, 5][index % 2]]
	return {"base": Color(look.walls[2]), "second": Color(look.walls[4]), "trim": Color(look.trim), "light": Color(look.light), "leaf": look.leaf.map(func(c): return Color(c)),
		"signs": [["YESTERDAY\nNEXT EXIT", "THE MOON\nSTRAIGHT UP", "KEEP LEFT\nOF YOURSELF", "LAST SERVICES\nBEFORE THE FLOOR"],
			["TOMORROW\nEXPECT DELAYS", "HEAVEN\nNO THROUGH ROAD", "YOU HAVE PASSED\nTHIS SIGN BEFORE", "DOWN\nMIND THE GAP"]][index % 2],
		"sign": [Color(0.02, 0.11, 0.09), Color(0.015, 0.03, 0.12)][index % 2]}
func climb_start() -> Vector3: return Vector3(0, 5000, 0)   # there is no one climb: see _build_moon
func zero_spots() -> Array: return plan.zeros

# Platform 0 is far under the low town, in the dark. The numbers below it still come out at the same fire.
func _init() -> void:
	zero_y = Plan.ZERO_Y
	deep_height = (3000.0 + Plan.ZERO_Y) / 1000.0

func new_depths(): return Down.new()

func build_home() -> void:
	plan.load_or_make()
	home = Vector3(0, 600, 0)
	moon = Plan.MOON
	look_index = 0

func blocked(at: Vector3, half: float) -> bool:
	return plan._taken(at, half)

func _gravity_at(at: Vector3) -> float:
	if on_moon: return 1.0
	var layer = layer_at(at)
	return Plan.thin(at.y) if layer == null else layer.gravity_scale(at)

func _aim_pad(entry: Dictionary, gravity: float) -> void:
	super._aim_pad(entry, gravity)
	if layer_at(entry.pos) == null: entry.impulse = sqrt(2.0 * gravity * Plan.thin(entry.pos.y) * Climb.PAD_HEIGHT)

# Trampolines all the way up, not only under the old city's roofline.
func _open_sky(at: Vector3) -> bool:
	return at.y > SURFACE_FROM

func build_landmark() -> void:
	climb.steps.clear()
	climb.cells.clear()
	concrete = matte(Color(0.42, 0.4, 0.42))
	solids = Node3D.new()
	solids.set_meta("whole", true)
	add_child(solids)
	kit = Dress.new()
	kit.set_meta("whole", true)
	add_child(kit)
	kit.ready_for(self)
	for island in plan.islands: _island(island)
	_routes()
	for stone in plan.stones: _stone(stone)
	kit._close()
	for i in plan.grinds.size(): _grind_rail(plan.grinds[i])
	var dress := Dress.new()
	dress.set_meta("whole", true)
	add_child(dress)
	dress.setup(self)
	moves = Moves.new()
	add_child(moves)
	moves.setup(self)
	skin.add(solids)
	gates = Gates.new()
	gates.set_meta("whole", true)
	add_child(gates)
	gates.setup(self)
	parts = Parts.new()
	parts.set_meta("whole", true)
	add_child(parts)
	parts.setup(self, gates)
	play = Play.new()
	play.set_meta("whole", true)
	add_child(play)
	play.setup(self, gates, parts)
	weave = Weave.new()
	weave.set_meta("whole", true)
	add_child(weave)
	weave.setup(self, gates, parts)
	wear(play)
	ruins = Ruins.new()
	ruins.set_meta("whole", true)
	add_child(ruins)
	ruins.setup(self, parts)
	thin(play)
	thin(ruins)
	thin(weave, 260.0)
	bloom = Bloom.new()
	bloom.set_meta("whole", true)
	add_child(bloom)
	bloom.setup(self)
	folds = Folds.new()
	folds.set_meta("whole", true)
	add_child(folds)
	folds.setup(self)
	orbit = Orbit.new()
	orbit.set_meta("whole", true)
	add_child(orbit)
	orbit.setup(self)
	foes = Foes.new()
	foes.set_meta("whole", true)
	add_child(foes)
	foes.setup(self, orbit)
	if not OS.has_environment("DREAM_BARE"): _more()      # tools/dream_more.gd looks for room without them
	thin(orbit, 520.0)
	thin(foes, 520.0)
	kit._leafy().set_shader_parameter("turned", LEAVES[0])
	line = Line.new()
	line.set_meta("whole", true)
	add_child(line)
	line.setup(self, plan)
	thin(line, 520.0)
	roads = Highways.new()
	roads.build(self)
	_people()
	visions = Visions.new()
	visions.set_meta("whole", true)
	add_child(visions)
	visions.setup(self)

# The moon by itself: no old spiral under it.
func _build_moon() -> void:
	add_child(climb)
	stone = matte(Color(0.3, 0.28, 0.32))
	Moon.build(self, moon)
	# Somebody made the bed.
	var top := Moon.on(moon, 0, 0)
	_bed(self, top, 0.6)
	var flag := Label3D.new()
	flag.text = "YOU ARE HERE"
	flag.font_size = 96
	flag.pixel_size = 0.014
	flag.position = top + Vector3(0, 4.4, 0)
	flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(flag)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "dream boulders"])
	for i in 30:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(20.0, 80.0)
		var size := Vector3(rng.randf_range(1.5, 5.0), rng.randf_range(1.2, 3.6), rng.randf_range(1.5, 4.5))
		block(self, Moon.on(moon, sin(angle) * out, cos(angle) * out, size.y * 0.3), size, stone, -1, rng.randf() * TAU, true)

# The cloud floors take the biome's colour too: [the body of it, where the light catches it].
const CLOUDS := [[], [Color(0.055, 0.075, 0.04), Color(0.14, 0.18, 0.06)], [Color(0.035, 0.008, 0.05), Color(0.19, 0.02, 0.16)], [Color(0.018, 0.035, 0.045), Color(0.02, 0.15, 0.17)], [Color(0.035, 0.042, 0.05), Color(0.05, 0.065, 0.08)], [Color(0.20, 0.24, 0.29), Color(0.16, 0.20, 0.26)], [Color(0.07, 0.025, 0.08), Color(0.22, 0.12, 0.04)], [Color(0.015, 0.02, 0.06), Color(0.03, 0.10, 0.22)], [Color(0.040, 0.006, 0.004), Color(0.20, 0.022, 0.010)]]
var clouds_now: Array = []
var mists: Array = []            # [the mist round a city, its own colour] (dream/lotus.gd)
var misted := 0.0                # how much of it is the biome's
func _tint_clouds(delta: float) -> void:
	var kind: int = 0 if on_moon else skin.kind
	var look: Dictionary = Air.LOOKS[look_index]
	var want: Array = CLOUDS[kind] if kind > 0 else [look.haze, look.band]
	if clouds_now.is_empty(): clouds_now = [look.haze, look.band]
	for i in 2:
		clouds_now[i] = (clouds_now[i] as Color).lerp(want[i], minf(1.0, delta * 3.0))
		Air.cloud_material(look_index).set_shader_parameter(["haze", "band"][i], Vector3(clouds_now[i].r, clouds_now[i].g, clouds_now[i].b))
	misted = move_toward(misted, 1.0 if kind > 0 else 0.0, delta * 1.5)
	var to: Color = (clouds_now[1] as Color).lerp(clouds_now[0], 0.35)
	for m in mists: m[0].set_shader_parameter("tint", (m[1] as Color).lerp(to.lerp(m[1] * to.get_luminance(), 0.15).linear_to_srgb(), misted))

func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)
	for height in [985.0, 905.0, 62.0]:   # the cloud floor of heaven, the wall's own, and the one over platform 0
		sea.append(decoration(self, Vector3(0, height, 0), plane, Air.cloud_material(look_index)))
		sea[-1].set_meta("cloud", true)      # no biome turns it to ground: you fall through it

func setup(owner_game) -> Dictionary:
	var info: Dictionary = super.setup(owner_game)
	_build_deep()
	critters.authored = true          # nothing wanders in by itself: see _wildlife
	foes.ready_()
	_still(self)
	for i in critters.whales.size():  # they swim round the outside of everything
		if critters.whales[i][1] > 0.0: critters.whales[i][1] = [640.0, 560.0][i % 2]
	info.pickups = info.pickups.filter(func(p): return (p.pos as Vector3).distance_to(home) > 25.0 and absf((p.pos as Vector3).y - 5000.0) > 1500.0)
	info.pickups.append_array(_loot())
	info["player_spawn"] = plan.stones[0].at + Vector3.UP * 1.2
	info["bot_spawn"] = plan.stones[1].at + Vector3.UP * 1.2
	game.add_portal_pickup(_spot_on("helix", 1) + Vector3(0, 0.8, 0))
	return info

# ---------------------------------------------------------------- islands

# The insects down here ask for Journey's effect on your face. It is off, on the owner's word.
func on_your_face() -> void: pass

func _spot_on(piece: String, which: int) -> Vector3:
	for island in plan.places():
		if island.piece == piece and not island.spots.is_empty(): return island.spots[which % island.spots.size()]
	return plan.stones[0].at

func _island(island: Dictionary) -> void:
	var holder := Node3D.new()
	holder.position = island.at
	holder.rotation.y = island.turn
	solids.add_child(holder)
	match island.piece:
		"#lotus": _city(holder, island)
		"#cloud": _cloud(holder, island)
		"#planet": _planet(island)
		_:
			var piece: Node3D = load("res://dream/chunks/%s.scn" % island.piece).instantiate()
			holder.add_child(piece)
			var hard: bool = island.band in ["over", "heaven", "space"]
			if island.flip:
				# Hung by its feet: the back of it is the ground up here.
				piece.rotation.x = PI
				piece.position.y = -2.6
				var back := matte(Color(0.3, 0.29, 0.33))
				var slab := block(holder, Vector3(0, -1.3, 0), Vector3(island.half * 2.0, 2.6, island.half * 2.0), back, 1, 0.0, true)
				slab.set_meta("slick", true)
				for i in 7: decoration(holder, Vector3((i - 3) * island.half * 0.28, 0.02, 0), box_mesh(Vector3(0.3, 0.04, island.half * 1.7)), glow(Color(0.5, 0.45, 0.2)))
			else: _root(holder, island)
			var solid := piece.find_child("Solid", true, false)
			if hard and solid: solid.set_meta("slick", true)
			var look := piece.find_child("Look", true, false) as MeshInstance3D
			if look:
				look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_far_look(piece, look, island.piece)
				if island.piece.begins_with("jungle"): _grow(piece, look)

# A lotus city: its blocks are pieces of the real levels, the rest is dream/lotus.gd.
func weave_keeps(fold: int) -> Array: return Weave.keeps(fold)
func weave_plaza(fold: int) -> Dictionary: return Weave.plaza(fold)
func weave_cell(p: Vector2) -> Vector2i: return Weave.cell_at(p)

# The paving of a plaza that stays where it is, as triangles.
func weave_ground(fold: int, loose := {}) -> PackedVector3Array:
	var held := Weave.keeps(fold)
	var out := PackedVector3Array()
	for q in range(-17, 18):
		for r in range(-20, 21):
			var p: Vector2 = Weave.place(Vector2i(q, r))
			if p.length() > 38.0 or loose.has(Vector2i(q, r)) or Weave.moves(p, held): continue
			for k in 6:
				out.append(Vector3(p.x, -0.05, p.y))
				for a in [k * PI / 3.0, (k + 1) * PI / 3.0]: out.append(Vector3(p.x + cos(a) * Weave.SIDE, -0.05, p.y + sin(a) * Weave.SIDE))
	return out

func _city(holder: Node3D, island: Dictionary) -> void:
	var made := Node3D.new()
	holder.add_child(made)
	if island.flip: made.rotation.x = PI       # hung by its streets; you walk on the back of it
	var pieces: Array = plan.blocks.filter(func(b): return b.city == island.id)
	for k in pieces.size():
		var block_: Dictionary = pieces[k]
		var lot := Node3D.new()
		lot.basis = Basis(Vector3.UP, k * TAU / pieces.size())
		lot.position = lot.basis * Vector3(0, 0, Lotus.RING)
		made.add_child(lot)
		var piece: Node3D = load("res://dream/chunks/%s.scn" % block_.piece).instantiate()
		lot.add_child(piece)
		if block_.piece in Plan.ABOUT: piece.rotation.y = PI
		_root(lot, {"id": 200 + block_.id, "piece": block_.piece, "band": block_.band, "half": block_.half, "at": block_.at})
		var solid := piece.find_child("Solid", true, false)
		if island.flip and solid: solid.set_meta("slick", true)
		var look := piece.find_child("Look", true, false) as MeshInstance3D
		if look:
			look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_far_look(piece, look, block_.piece)
			if block_.piece.begins_with("jungle"): _grow(piece, look)
			if block_.piece.begins_with("hog_") and not island.flip: _steep(piece)
	var city := Lotus.new()
	made.add_child(city)
	city.build(self, island, pieces)

# The jungle level's trees are big flat plates. Here they are cut into leaves, their trunks get bark, and
# sprays of the same leaves grow out all over them.
const PLATES := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	vec3 a = abs(n);
	vec2 uv = a.y > a.x && a.y > a.z ? p.xz : (a.x > a.z ? p.zy : p.xy);
	vec3 own = COLOR.rgb;
	if (own.g > own.r * 1.04 && own.g > own.b * 1.15) {
		vec4 t = texture(leaves, uv * 0.42);
		if (t.a < 0.4) discard;
		ALBEDO = own * t.rgb * 1.5;
	} else ALBEDO = own * texture(bark, vec2(uv.x * 0.9, uv.y * 0.25)).rgb * 2.0;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""
func _grow(piece: Node3D, look: MeshInstance3D) -> void:
	for i in look.mesh.get_surface_count():
		var was := look.mesh.surface_get_material(i) as BaseMaterial3D
		if was == null or was.albedo_texture or was.cull_mode != BaseMaterial3D.CULL_DISABLED or was.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
		look.set_surface_override_material(i, _shared(["plates"], func():
			var made := ShaderMaterial.new()
			made.shader = Shader.new()
			made.shader.code = PLATES
			made.set_shader_parameter("leaves", load("res://art/tex/leaf_tile.png"))
			made.set_shader_parameter("bark", load("res://art/surface/weathered_planks_a.jpg"))
			return made))
		var arrays := look.mesh.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var spots: Array = []
		var due := 0.0
		for k in range(0, ids.size() - 2, 3):
			var own := c[ids[k]]
			if own.g <= own.r * 1.04 or own.g <= own.b * 1.15: continue
			var x := v[ids[k]]
			var y := v[ids[k + 1]]
			var z := v[ids[k + 2]]
			due += (y - x).cross(z - x).length() * 0.5
			# One for every so much leaf.
			if due < 5.5: continue
			due = 0.0
			spots.append([(x + y + z) / 3.0, own])
		if spots.is_empty(): continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = kit.meshes.leaf
		many.instance_count = spots.size()
		for k in spots.size():
			var size := 1.7 + 0.9 * absf(sin(k * 2.7))
			many.set_instance_transform(k, Transform3D(Basis(Vector3.UP, k * 1.9) * Basis.from_scale(Vector3(size, size * 0.72, size)), spots[k][0]))
			many.set_instance_color(k, (spots[k][1] as Color) * (1.15 + 0.3 * sin(k * 1.3)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = kit._leafy()
		node.set_meta("leaves", true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = FAR_LOOK
		piece.add_child(node)

# Where the world is looked at once before you are let in: warm_up.gd.
func views() -> Array:
	var from: Vector3 = game.player.global_position
	var out: Array = []
	for k in 4: out.append([from, PI * 0.5 * k])
	for door in parts.doors:
		var n: Vector3 = door.frame.basis.z
		for turn in [0.0, PI]: out.append([door.frame.origin + n * 12.0 - Vector3(0, door.half.y - 0.2, 0), atan2(n.x, n.z) + turn])
	return out

# The county's mud and rust, steeped in the colours of the city it has washed up in.
func _steep(piece: Node3D) -> void:
	for shown: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		for i in shown.mesh.get_surface_count():
			var laid := shown.mesh.surface_get_material(i) as ShaderMaterial
			if laid and laid.shader and laid.shader.resource_path.ends_with("city_ground.gdshader"):
				shown.set_surface_override_material(i, _shared(["steep", laid.get_instance_id()], func():
					var soaked := laid.duplicate() as ShaderMaterial
					soaked.set_shader_parameter("steep", Vector3(0.50, 0.82, 1.35))
					return soaked))
				continue
			var was := shown.mesh.surface_get_material(i) as BaseMaterial3D
			if was == null or was.emission_enabled or was.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
			var steeped: BaseMaterial3D = _shared(["steep", was.get_instance_id()], func():
				var made := was.duplicate() as BaseMaterial3D
				made.albedo_color = was.albedo_color * Color(0.62, 0.90, 1.35)
				return made)
			shown.set_surface_override_material(i, steeped)

# Past here a piece is one plain mesh (tools/dream_far.gd) in place of its forty surfaces.
const FAR_LOOK := 135.0
func _far_look(piece: Node3D, look: MeshInstance3D, name_: String) -> void:
	var path := "res://dream/chunks/far/%s.res" % name_
	if not ResourceLoader.exists(path): return
	look.visibility_range_end = FAR_LOOK
	look.visibility_range_end_margin = 6.0
	var far := MeshInstance3D.new()
	far.mesh = load(path)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = FAR_LOOK
	far.visibility_range_begin_margin = 6.0
	piece.add_child(far)

# The torn ground a piece hangs in the air by.
func _root(holder: Node3D, island: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "root", island.id])
	var noise := FastNoiseLite.new()
	noise.seed = island.id * 7 + 3
	noise.frequency = 0.045
	var half: float = island.half
	var deep: float = half * rng.randf_range(0.7, 0.95)
	var tint: Color = {"low": Color(0.25, 0.2, 0.17), "wild": Color(0.3, 0.2, 0.13), "neon": Color(0.19, 0.17, 0.23)}.get(island.band, Color(0.3, 0.3, 0.36))
	var under := 3.0
	for cut in Plan.Cuts.LIST:
		if cut.name == island.piece: under = float(cut.get("under", 4.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var points: Array = []
	for r in rows + 1:
		var t := float(r) / rows
		var row: Array = []
		for k in 28:
			var a := TAU * k / 28.0
			var c := Vector2(cos(a), sin(a))
			var square := 1.0 / maxf(absf(c.x), absf(c.y))
			var shape := lerpf(square, 1.0, smoothstep(0.0, 0.5, t))
			var wide := half * shape * lerpf(1.0, 0.04, pow(t, 1.25))
			var p := Vector3(c.x * wide, -0.4 - lerpf(0.0, deep + under, pow(t, 1.1)), c.y * wide)
			if r > 0 and r < rows:
				var n := noise.get_noise_3dv(p + island.at)
				p += Vector3(c.x, 0, c.y) * n * half * 0.25 + Vector3(0, n * 4.0, 0)
			row.append(p)
		points.append(row)
	for r in rows:
		for k in 28:
			var j := (k + 1) % 28
			var quad := [points[r][k], points[r][j], points[r + 1][j], points[r + 1][k]]
			var shade: Color = tint.darkened(0.45 * r / rows).lightened(maxf(0.0, noise.get_noise_2d(k * 9.0, r * 13.0)) * 0.3)
			for i in [0, 2, 1, 0, 3, 2]:
				tool.set_color(shade)
				tool.add_vertex(quad[i])
	tool.generate_normals()
	var mesh := tool.commit()
	var visual := decoration(holder, Vector3.ZERO, mesh, _rock())
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	faces.set_faces(mesh.get_faces())
	shape.shape = faces
	body.add_child(shape)
	holder.add_child(body)

func _rock() -> StandardMaterial3D:
	return _shared(["dream rock"], func():
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.roughness = 1.0
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.albedo_color = Color(2.3, 2.25, 2.2)
		made.albedo_texture = load("res://art/surface/rock_face_a.jpg")
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/rock_face_n.jpg")
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.12
		return made)

# Heaven: a round floor of white stone in a bank of cloud, with whatever was thought to belong there.
# Stone or metal with its own grain, laid from the outside, wherever it stands.
func _veined(colour: Color, scale_: float, tex := "marble_tiles") -> StandardMaterial3D:
	return _shared(["veined", colour, scale_, tex], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(colour.r * 1.7, colour.g * 1.7, colour.b * 1.7)
		made.albedo_texture = load("res://art/surface/%s_a.jpg" % tex)
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/%s_n.jpg" % tex)
		made.normal_scale = 0.5
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3.ONE * scale_
		made.roughness = 0.35
		return made)

func _cloud(holder: Node3D, island: Dictionary) -> void:
	var marble := _veined(Color(0.40, 0.37, 0.36), 0.35, "painted_plaster_wall")
	var gold := _veined(Color(0.44, 0.29, 0.11), 0.6, "painted_plaster_wall")
	gold.metallic = 0.25
	gold.roughness = 0.32
	var deck := disc(holder, Vector3(0, -0.6, 0), island.half, 1.2, _veined(Color(0.42, 0.39, 0.39), 0.2, "hexagonal_concrete_paving"))
	for k in 3: decoration(holder, Vector3(0, 0.01, 0), _shared(["heaven hoop", k, island.half], func():
		var made := TorusMesh.new()
		made.inner_radius = island.half * [0.985, 0.62, 0.30][k] - 0.09
		made.outer_radius = island.half * [0.985, 0.62, 0.30][k] + 0.09
		made.rings = 72
		made.ring_segments = 6
		return made), gold)
	deck.set_meta("slick", true)
	var puff: Mesh = Skies.cloud()
	var soft: ShaderMaterial = Skies.cloud_look()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "cloud", island.id])
	for i in 26:
		var a := i * 2.4
		var out: float = island.half * rng.randf_range(0.35, 0.98)
		var ball := decoration(holder, Vector3(cos(a) * out, rng.randf_range(-5.5, -3.0) - (1.0 - out / island.half) * 4.0, sin(a) * out), puff, soft)
		ball.scale = Vector3(rng.randf_range(5, 9), rng.randf_range(2.6, 3.8), rng.randf_range(5, 9))
		ball.rotation.y = a * 3.0
	# Fluted, on a base, with a head to it.
	var pillar: ArrayMesh = _shared(["fluted pillar"], func():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := [[-4.5, 0.98, 0.0], [-4.2, 0.98, 0.0], [-4.15, 0.84, 0.0], [-3.95, 0.90, 0.0], [-3.8, 0.70, 0.0], [-3.7, 0.68, 1.0], [0.0, 0.65, 1.0], [3.5, 0.57, 1.0], [3.6, 0.58, 0.0], [3.75, 0.70, 0.0], [3.85, 0.64, 0.0], [4.2, 0.95, 0.0], [4.5, 1.0, 0.0]]
		for r in rows:
			for k in 49: tool.add_vertex(Vector3(sin(TAU * k / 48.0), 0, cos(TAU * k / 48.0)) * (r[1] - r[2] * 0.055 * (k % 2)) + Vector3(0, r[0], 0))
		for r in rows.size() - 1:
			for k in 48:
				var v := r * 49 + k
				for n in [v, v + 49, v + 1, v + 1, v + 49, v + 50]: tool.add_index(n)
		tool.generate_normals()
		return tool.commit())
	var fourth: int = island.id % 3
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var at: Vector3 = Vector3(cos(a), 0, sin(a)) * island.half * 0.8
		var tall := 9.0 if fourth != 1 or i % 3 else 4.0
		var post := block(holder, at + Vector3(0, tall * 0.5, 0), Vector3(1.2, tall, 1.2), marble, -1, a, true)
		post.set_meta("slick", true)
		(post.get_child(1) as MeshInstance3D).mesh = pillar
		(post.get_child(1) as MeshInstance3D).scale.y = tall / 9.0
		decoration(holder, at + Vector3(0, tall + 0.2, 0), box_mesh(Vector3(1.9, 0.4, 1.9)), gold, a)
	match fourth:
		0:   # the way in, and nobody on the gate
			for i in 5:
				var x := (i - 2) * 3.0
				block(holder, Vector3(x - 1.2, 0.6, 0), Vector3(0.5, 1.2, 1.8), gold, -1, 0.0, true)
				decoration(holder, Vector3(x, 1.0, 0), box_mesh(Vector3(1.8, 0.08, 0.08)), gold)
			_sign(holder, Vector3(0, 6.0, 0), "THE PEARLY TURNSTILES\nEXACT CHANGE ONLY", Color(1.0, 0.85, 0.5))
		1:   # a dinner for everyone, laid
			block(holder, Vector3(0, 0.95, 0), Vector3(15, 0.16, 2.2), marble, -1, 0.0, true)
			for i in 9:
				for side in [-1.0, 1.0]:
					# A chair, pushed back a little or a lot, and a place laid.
					var out: float = side * (1.65 + 0.35 * absf(sin(i * 2.7 + side)))
					var seat := Vector3((i - 4) * 1.6, 0.0, out)
					block(holder, seat + Vector3(0, 0.5, 0), Vector3(0.56, 0.08, 0.52), gold, -1, 0.0, true)
					decoration(holder, seat + Vector3(0, 0.56, 0), box_mesh(Vector3(0.48, 0.07, 0.44)), _veined(Color(0.30, 0.05, 0.07), 0.9, "dirty_carpet"))
					for leg in 4: decoration(holder, seat + Vector3(0.24 * (1 if leg % 2 else -1), 0.25, 0.22 * (1 if leg / 2 else -1)), box_mesh(Vector3(0.05, 0.5, 0.05)), gold)
					for bar in 3: decoration(holder, seat + Vector3((bar - 1) * 0.24, 0.95, side * 0.24), box_mesh(Vector3(0.05, 0.9, 0.05)), gold)
					decoration(holder, seat + Vector3(0, 1.42, side * 0.24), box_mesh(Vector3(0.62, 0.12, 0.06)), gold)
					decoration(holder, Vector3((i - 4) * 1.6, 1.045, side * 0.7), _shared(["plate"], func():
						var made := CylinderMesh.new()
						made.top_radius = 0.2
						made.bottom_radius = 0.13
						made.height = 0.03
						return made), marble)
					decoration(holder, Vector3((i - 4) * 1.6 + 0.34, 1.13, side * 0.62), _shared(["glass"], func():
						var made := CylinderMesh.new()
						made.top_radius = 0.06
						made.bottom_radius = 0.025
						made.height = 0.2
						return made), gold)
				if i % 2 == 0: _candle(holder, Vector3((i - 4) * 1.6 + 0.8, 1.03, 0), 0.35)
			_sign(holder, Vector3(0, 5.0, 0), "THEY WAITED FOR YOU", Color(1.0, 0.85, 0.5))
		2:   # a door, by itself
			block(holder, Vector3(-1.4, 2.2, 0), Vector3(0.4, 4.4, 0.5), gold, -1, 0.0, true)
			block(holder, Vector3(1.4, 2.2, 0), Vector3(0.4, 4.4, 0.5), gold, -1, 0.0, true)
			block(holder, Vector3(0, 4.6, 0), Vector3(3.2, 0.4, 0.5), gold, -1, 0.0, true)
			decoration(holder, Vector3(-0.9, 2.1, 1.0), box_mesh(Vector3(2.4, 4.2, 0.12)), matte(Color(0.5, 0.75, 0.85)), 1.1)
			_sign(holder, Vector3(0, 6.2, 0), "STAFF", Color(1.0, 0.85, 0.5))

func _sign(holder: Node3D, at: Vector3, text: String, colour: Color, size := 80) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.012
	label.modulate = colour
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 130.0
	holder.add_child(label)

func planet_look(id: int, r: float) -> ShaderMaterial: return Skies.planet_look(id, r, Vector3.ZERO)

func _planet(island: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "planet", island.id])
	var hue := rng.randf()
	var a := Color.from_hsv(hue, 0.6, 0.75)
	var b := Color.from_hsv(fposmod(hue + 0.4, 1.0), 0.7, 0.4)
	var noise := FastNoiseLite.new()
	noise.seed = island.id
	noise.frequency = 0.05
	var band := rng.randf() < 0.5
	var ground := func(x: float, z: float) -> float: return -6.94 * (x * x + z * z) / (24.0 * 24.0)
	Moon.globe(solids, island.at, 24.0, 21.0, ground,
		func(x: float, z: float) -> Color: return a.lerp(b, smoothstep(-0.2, 0.3, noise.get_noise_2d(x, z)) if not band else 0.5 + 0.5 * sin(z * 0.7 + noise.get_noise_2d(x, z) * 5.0)),
		func(n: Vector3, _angle: float) -> Color: return a.lerp(b, 0.5 + 0.5 * sin(n.y * 14.0 + noise.get_noise_2d(n.x * 40.0, n.z * 40.0) * 4.0)).darkened(0.25 + 0.3 * -n.y))
	var globe: Node3D = solids.get_child(solids.get_child_count() - 1)
	Skies.planet(self, globe, island.at, island.id)
	for i in island.spots.size():
		island.spots[i].y = island.at.y - 1.4

# ---------------------------------------------------------------- the ways up

func _style(y: float) -> Dictionary:
	var name: String = Plan.band_at(y).name
	return {"low": {"deck": Color(0.44, 0.4, 0.38), "rim": Color(0.85, 0.52, 0.18)}, "wild": {"deck": Color(0.4, 0.28, 0.17), "rim": Color(0.52, 0.72, 0.2)},
		"neon": {"deck": Color(0.17, 0.15, 0.23), "rim": Color(1.0, 0.2, 0.62)}, "wall": {"deck": Color(0.46, 0.42, 0.54), "rim": Color(0.95, 0.9, 1.0)},
		"heaven": {"deck": Color(0.93, 0.9, 0.87), "rim": Color(1.0, 0.8, 0.4)}, "space": {"deck": Color(0.13, 0.11, 0.2), "rim": Color(0.35, 0.95, 1.0)}}[name]

const KIND_RIM := {"mover": Color(0.2, 0.8, 1.0), "phase": Color(0.95, 0.35, 1.0), "crumble": Color(1.0, 0.45, 0.1), "spin": Color(1.0, 0.9, 0.2)}

# Every other step is a piece of some other place, and looks it: the photograph it is laid in, its colour, how
# much it shines, what is let into it, and the light along its edge.
const OWN := {
	0: ["marble_tiles", Color(0.86, 0.80, 0.70), 0.45, "b98a44", Color(1.0, 0.80, 0.45), 1.2],
	1: ["forest_leaves_02", Color(0.24, 0.34, 0.13), 0.12, "5f9a2c", Color(0.34, 0.54, 0.16), 1.6],
	2: ["metal_plate", Color(0.10, 0.06, 0.13), 0.80, "e0187c", Color(1.0, 0.10, 0.60), 2.0],
	3: ["concrete_slab_wall", Color(0.11, 0.18, 0.21), 0.45, "12a89c", Color(0.10, 0.92, 0.84), 1.9],
	4: ["worn_asphalt", Color(0.20, 0.28, 0.37), 0.85, "3c6ea8", Color(0.22, 0.50, 1.0), 2.0],
	5: ["coast_sand_01", Color(0.56, 0.68, 0.82), 0.30, "5f9fd0", Color(0.62, 0.86, 1.0), 1.1],
	6: ["brown_mud_02", Color(0.21, 0.10, 0.20), 0.80, "c08a50", Color(1.0, 0.52, 0.30), 1.8],
	7: ["dirty_carpet", Color(0.07, 0.08, 0.16), 0.55, "e8a81c", Color(1.0, 0.76, 0.10), 3.4],
	8: ["burned_ground_01", Color(0.36, 0.09, 0.07), 0.45, "7c0c0a", Color(0.95, 0.09, 0.04), 2.1],
}
func _own_deck(kind: int) -> ShaderMaterial:
	return _shared(["own deck", kind], func():
		var o: Array = OWN[kind]
		var made: ShaderMaterial = _deck_material("low").duplicate()
		made.set_shader_parameter("stone", load("res://art/surface/%s_a.jpg" % o[0]))
		made.set_shader_parameter("stone_n", load("res://art/surface/%s_n.jpg" % o[0]))
		made.set_shader_parameter("lift", Vector3.ONE * float(o[5]))
		made.set_shader_parameter("inlay", Color(o[3]))
		made.set_shader_parameter("shine", o[4])
		made.set_shader_parameter("gloss", o[2])
		return made)

# A shuffled pack of the nine, dealt out: the next few are never alike, and never one that has just been.
var pack: Array = []
var dealt: Array = []
func _deal(roll: RandomNumberGenerator) -> int:
	for k in pack.size() + 1:
		if pack.is_empty():
			pack = range(9)
			for i in range(8, 0, -1):
				var j := roll.randi_range(0, i)
				var keep = pack[i]
				pack[i] = pack[j]
				pack[j] = keep
		if not pack[k % pack.size()] in dealt:
			var kind: int = pack.pop_at(k % pack.size())
			dealt.append(kind)
			if dealt.size() > 3: dealt.pop_front()
			return kind
	dealt.clear()
	return pack.pop_front()

func _own_step(cells: Dictionary, body: StaticBody3D, at: Vector3, turn: float, size: Vector3, kind: int) -> void:
	body.set_meta("fate", kind)
	fates.append({"at": at, "biome": kind, "thick": size.y})
	var cell := [Vector3i((at / 320.0).floor()), kind]
	if not cells.has(cell): cells[cell] = [[], []]
	var basis := Basis(Vector3.UP, turn)
	var tone := 0.85 + 0.3 * float(posmod(hash(at.round() * 3.0), 100)) / 100.0
	cells[cell][0].append([Transform3D(basis * Basis.from_scale(size), body.position), OWN[kind][1] * tone])
	cells[cell][1].append([Transform3D(basis * Basis.from_scale(Vector3(size.x + 0.07, 0.07, size.z + 0.07)), at - Vector3(0, 0.13, 0)), OWN[kind][4]])

# Everything laid over the first plan. It comes last, so nothing measured without it has to move for it.
# What is built never looks for anything to bump into: whoever moves looks for it. Left at the default, the engine
# pairs every moving platform, car and paving stone with all the scenery it lies across, every tick: 5000 pairs, and
# 20 ms of a city street.
func _still(node: Node) -> void:
	if node is StaticBody3D: node.collision_mask = 0         # (an AnimatableBody3D is one too)
	for child in node.get_children(): _still(child)

func _more() -> void:
	more = More.new()
	more.set_meta("whole", true)
	add_child(more)
	more.read()
	if not more.saved.shafts.is_empty(): plan.shafts = more.saved.shafts     # the rest have something in them now
	var first: int = plan.routes.size()
	plan.routes.append_array(more.saved.routes)
	_routes(first)
	more.setup(self)
	haul = Haul.new()
	haul.set_meta("whole", true)
	add_child(haul)
	haul.setup(self, more.saved.hauls)
	outer = Outward.new()
	outer.set_meta("whole", true)
	add_child(outer)
	outer.setup(self)
	foes.crowd(first)
	thin(more, 420.0)
	thin(outer, 900.0)

func _routes(first := 0) -> void:
	var cells: Dictionary = {}     # what stands still, by 160 m cell and band: [decks, rims]
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([SEED, "fates"] if first == 0 else [SEED, "fates", first])
	for r in range(first, plan.routes.size()):
		var route: Dictionary = plan.routes[r]
		var last: Vector3 = route.start
		var last_half: float = maxf(route.start_half, 1.5)
		for i in route.steps.size():
			var step: Dictionary = route.steps[i]
			var at: Vector3 = step.at
			var half: float = step.half
			var style := _style(at.y)
			var turn := atan2(step.dir.x, step.dir.z)
			steps_at.append([at, r, i])
			var slick: bool = route.hard or at.y > Plan.WALL_FROM
			var thick: float = 0.7 + 0.9 * float(posmod(hash(at.round()), 100)) / 100.0
			if step.kind in ["mover", "spin", "phase", "crumble"]: _moving(step, turn, slick, style)
			else:
				var body := StaticBody3D.new()
				body.position = at - Vector3(0, thick * 0.5, 0)
				body.rotation.y = turn
				if slick: body.set_meta("slick", true)
				var shape := CollisionShape3D.new()
				var size := Vector3(half * 2.0, thick, half * 2.0)
				shape.shape = _shared(["step", size.snapped(Vector3.ONE * 0.05)], func():
					var box := BoxShape3D.new()
					box.size = size
					return box)
				body.add_child(shape)
				solids.add_child(body)
				if step.kind == "biome" or (i % 3 != 2 and half >= 1.5 and step.kind in ["hop", "ledge", "rest"]):
					step.fate = _deal(roll)
					_own_step(cells, body, at, turn, size, step.fate)
					if step.kind == "biome": _biome_step(step, step.fate)
				var cell := [Vector3i((at / 160.0).floor()), Plan.band_at(at.y).name]
				if not cells.has(cell): cells[cell] = [[], []]
				var basis := Basis(Vector3.UP, turn)
				var tone := 0.85 + 0.3 * float(posmod(hash(at.round() * 3.0), 100)) / 100.0
				if not step.has("fate"):
					cells[cell][0].append([Transform3D(basis * Basis.from_scale(size), body.position), style.deck * tone])
					cells[cell][1].append([Transform3D(basis * Basis.from_scale(Vector3(size.x + 0.14, 0.12, size.z + 0.14)), at - Vector3(0, 0.14, 0)), style.rim])
				if step.kind == "rest":
					var post := at + Vector3(step.dir.z, 0, -step.dir.x) * (half - 0.4)
					cells[cell][0].append([Transform3D(Basis.from_scale(Vector3(0.16, 3.4, 0.16)), post + Vector3(0, 1.7, 0)), Color(0.2, 0.18, 0.2)])
					cells[cell][1].append([Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 0.5)), post + Vector3(0, 3.6, 0)), Color(1.0, 0.86, 0.55)])
			if step.kind == "pad":
				var out := Vector3(at.x - last.x, 0, at.z - last.z).normalized()
				plate(solids, last + out * maxf(last_half - 1.3, 0.0), i % 4, null, 1.4)
			elif step.kind == "lift": _lift(last, at)
			elif step.has("anchor"): climb._knot(self, step.anchor)
			last = at
			last_half = half
	for cell in cells:
		for which in 2:
			var list: Array = cells[cell][which]
			if list.is_empty(): continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_colors = true
			many.mesh = _slab_mesh() if which == 0 else box_mesh(Vector3.ONE)
			many.instance_count = list.size()
			for i in list.size():
				many.set_instance_transform(i, list[i][0])
				many.set_instance_color(i, list[i][1])
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			node.material_override = (_own_deck(cell[1]) if cell[1] is int else _deck_material(cell[1])) if which == 0 else _rim_material()
			if cell[1] is int: node.set_meta("own_biome", true)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			solids.add_child(node)

# Each height is laid in its own ground.
const GROUND := {"low": "rectangular_paving", "wild": "forest_leaves_02", "neon": "metal_plate", "wall": "old_stone_wall", "heaven": "marble_tiles", "space": "moon_dusted_02"}
const DECK := """
shader_type spatial;
render_mode shadows_disabled;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 lift = vec3(1.5);
uniform vec3 inlay : source_color;
uniform vec3 shine : source_color;
uniform float gloss = 0.2;
varying vec3 at;
varying vec3 own;       // -0.5..0.5 across the step
varying vec3 wide;
varying vec3 wn;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = VERTEX;
	wide = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	wn = normalize((MODEL_MATRIX * vec4(NORMAL / (wide * wide), 0.0)).xyz);
}
float line(float d, float w) { float f = fwidth(d) + 0.0005; return 1.0 - smoothstep(w, w + f * 1.5, abs(d)); }
void fragment() {
	vec3 k = pow(abs(wn), vec3(6.0)); k /= k.x + k.y + k.z;
	vec3 q = at * 0.36;
	vec3 c = texture(stone, q.zy).rgb * k.x + texture(stone, q.xz).rgb * k.y + texture(stone, q.xy).rgb * k.z;
	float g = 0.3 + 1.2 * dot(c, vec3(0.33));
	vec3 col = COLOR.rgb * lift * mix(vec3(g), c * 1.6, 0.35);
	float glow = 0.0;
	float metal = 0.0;
	float smooth_ = gloss;
	if (own.y > 0.44) {
		// A flower let into the top, and a brass line round it: eight petals, as big as the step allows.
		vec2 p = own.xz * wide.xz / min(wide.x, wide.z) * 2.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		float petal = 0.36 + 0.30 * abs(cos(a * 4.0)) - r;
		float in_ = smoothstep(0.0, 0.02, petal);
		col = mix(col, inlay * (0.45 + 0.8 * g), in_ * 0.85);
		float brass = max(line(petal, 0.012), line(r - 0.74, 0.012));
		brass = max(brass, line(r - 0.16, 0.012));
		vec3 gold = vec3(0.72, 0.50, 0.20);
		col = mix(col, gold, brass);
		metal = brass * 0.6;
		smooth_ = mix(gloss + 0.15, 0.7, max(brass, in_ * 0.6));
		glow = smoothstep(0.16, 0.0, r) * 0.55 + line(r - 0.16, 0.012) * 0.5;
	} else if (own.y < -0.05) {
		// Rough underneath, darker the lower.
		col *= mix(0.75, 0.32, clamp(-own.y * 0.8, 0.0, 1.0));
	}
	vec3 nt = texture(stone_n, q.xz).rgb * 2.0 - 1.0;
	float near = 1.0 - smoothstep(15.0, 60.0, length(VERTEX));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nt.x, 0.0, -nt.y, 0.0)).xyz * 0.5 * near * k.y);
	ALBEDO = col;
	EMISSION = shine * glow;
	METALLIC = metal;
	ROUGHNESS = 1.0 - smooth_;
}
"""
# What each height lets into its stone, and the light in the middle of it.
const INLAY := {"low": ["3f7a72", "ffc266"], "wild": ["4f8f3c", "d8ff8a"], "neon": ["b0307c", "50e8f0"], "wall": ["6a86a8", "cfe4ff"], "heaven": ["f0c8c4", "fff0b0"], "space": ["6a4ac0", "80f0ff"]}
func _deck_material(band := "low") -> ShaderMaterial:
	return _shared(["dream deck", band], func():
		var made := ShaderMaterial.new()
		made.shader = _shared(["dream deck code"], func():
			var code := Shader.new()
			code.code = DECK
			return code)
		made.set_shader_parameter("stone", load("res://art/surface/%s_a.jpg" % GROUND[band]))
		made.set_shader_parameter("stone_n", load("res://art/surface/%s_n.jpg" % GROUND[band]))
		var up: Color = {"low": Color(1.35, 1.5, 1.7), "wild": Color(1.2, 1.45, 1.3), "heaven": Color(1.25, 1.25, 1.25)}.get(band, Color(2.1, 2.1, 2.1))
		made.set_shader_parameter("lift", Vector3(up.r, up.g, up.b))
		made.set_shader_parameter("inlay", Color(INLAY[band][0]))
		made.set_shader_parameter("shine", Color(INLAY[band][1]))
		made.set_shader_parameter("gloss", 0.55 if band in ["neon", "heaven"] else 0.2)
		return made)

# A step: its top edge rounded off, and hanging under it a keel of rough stone. One metre each way, for scaling;
# what you stand on is still the plain box from -0.5 to 0.5.
func _slab_mesh() -> ArrayMesh:
	return _shared(["dream slab"], func():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings := [[0.468, 0.5], [0.5, 0.40], [0.5, -0.30], [0.44, -0.55], [0.30, -1.05], [0.12, -1.75], [0.0, -2.1]]
		var round_ := func(half: float, y: float) -> Array:
			var out: Array = []
			for c in 4:
				var corner := Vector2([1, -1, -1, 1][c], [1, 1, -1, -1][c]) * half * 0.86
				for e in 3:
					var a := PI * 0.5 * c + PI * 0.25 * e
					var p := corner + Vector2(cos(a), sin(a)) * half * 0.14
					out.append(Vector3(p.x, y, p.y))
			return out
		var last: Array = round_.call(rings[0][0], rings[0][1])
		var n := last.size()
		tool.set_smooth_group(-1)
		for k in n:
			for p in [Vector3(0, 0.5, 0), last[k], last[(k + 1) % n]]: tool.add_vertex(p)
		for r in range(1, rings.size()):
			var next: Array = round_.call(rings[r][0], rings[r][1])
			if r > 3: next = next.map(func(p): return p + Vector3(sin(p.x * 31.0 + r) * 0.04, sin(p.z * 23.0) * 0.12, cos(p.z * 27.0) * 0.04))
			for k in n:
				var q := [last[k], last[(k + 1) % n], next[(k + 1) % n], next[k]]
				for i in [0, 3, 1, 1, 3, 2]: tool.add_vertex(q[i])
			last = next
		tool.generate_normals()
		return tool.commit())

func _rim_material() -> StandardMaterial3D:
	return _shared(["dream rim"], func():
		var made := glow(Color.WHITE)
		made.vertex_color_use_as_albedo = true
		return made)

func _moving(step: Dictionary, turn: float, slick: bool, style: Dictionary) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	body.sync_to_physics = false
	body.position = step.at - Vector3(0, 0.4, 0)
	body.rotation.y = turn
	if slick: body.set_meta("slick", true)
	var size := Vector3(step.half * 2.0, 0.8, step.half * 2.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var look := Node3D.new()
	body.add_child(look)
	for part in [[size, matte_of(style.deck), Vector3.ZERO], [Vector3(size.x + 0.14, 0.14, size.z + 0.14), glow_of(KIND_RIM[step.kind]), Vector3(0, 0.28, 0)]]:
		var piece := decoration(look, part[2], box_mesh((part[0] as Vector3).snapped(Vector3.ONE * 0.02)), part[1])
		piece.visibility_range_end = 210.0
	solids.add_child(body)
	movers.append({"body": body, "at": body.position, "side": Vector3(step.dir.z, 0, -step.dir.x), "kind": step.kind, "phase": float(step.phase), "look": look, "shape": shape, "turn": turn, "gone": 0.0, "stood": 0.0})

# Old worked iron, for anything that would otherwise be painted gold.
func parts_iron() -> StandardMaterial3D:
	return _shared(["old iron"], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.92, 0.82, 0.70)
		made.albedo_texture = load("res://art/surface/metal_plate_a.jpg")
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/metal_plate_n.jpg")
		made.metallic = 0.08
		made.roughness = 0.5
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.5
		return made)

# Any plain colour, on something that has been rained on: nothing in this world is flat paint.
func matte_of(colour: Color) -> StandardMaterial3D: return _shared(["matte", colour], func(): return weathered(matte(colour)))
func glow_of(colour: Color) -> StandardMaterial3D: return _shared(["glow", colour], func(): return glow(colour))

# A stone that changes the world, with its colour standing over it.
func _biome_step(step: Dictionary, kind: int) -> void:
	var colour: Color = OWN[kind][4]
	var at: Vector3 = step.at
	var ring := TorusMesh.new()
	ring.inner_radius = 2.3
	ring.outer_radius = 2.8
	ring.rings = 24
	ring.ring_segments = 4
	var shown := decoration(solids, at + Vector3(0, 0.05, 0), ring, glow_of(colour))
	shown.scale.y = 0.3
	shown.visibility_range_end = 380.0
	var beam: ShaderMaterial = _shared(["beam", kind], func():
		var shader := Shader.new()
		shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;\nuniform vec3 tint;\nvoid fragment() { float soft = smoothstep(0.05, 0.75, abs(dot(normalize(NORMAL), normalize(VIEW)))) * smoothstep(1.5, 9.0, length(VERTEX)); ALBEDO = tint; ALPHA = 0.13 * soft * pow(clamp(1.0 - abs(UV.y - 0.25) * 4.0, 0.0, 1.0), 0.7); }"
		var made := ShaderMaterial.new()
		made.shader = shader
		made.set_shader_parameter("tint", Vector3(colour.r, colour.g, colour.b))
		return made)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.9
	tube.bottom_radius = 2.0
	tube.height = 34.0
	tube.radial_segments = 12
	tube.cap_top = false
	tube.cap_bottom = false
	var column := decoration(solids, at + Vector3(0, 17.0, 0), tube, beam)
	column.visibility_range_end = 150.0

# Soft at its sides and gone close up: you stand inside it, and a flat wall across the eye was all you saw.
# Warm air: stand in it and it takes you up to the step it was put there for.
func _lift(foot: Vector3, top: Vector3) -> void:
	var tall := top.y - foot.y + 3.0
	lifts.append({"foot": foot, "top": foot.y + tall})
	var shader: ShaderMaterial = _shared(["lift"], func():
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;\nvoid fragment() { float s = step(0.86, fract(UV.y * 10.0 + TIME * 0.9 + sin(UV.x * 25.13) * 0.12)); float soft = smoothstep(0.05, 0.75, abs(dot(normalize(NORMAL), normalize(VIEW)))) * smoothstep(1.5, 9.0, length(VERTEX)); float ends = smoothstep(0.0, 0.03, UV.y) * smoothstep(0.5, 0.44, UV.y); ALBEDO = vec3(0.45, 0.95, 1.0); ALPHA = (0.05 + 0.24 * s) * soft * ends; }"
		return made)
	var tube: CylinderMesh = _shared(["lift tube", snappedf(tall, 1.0)], func():
		var made := CylinderMesh.new()
		made.top_radius = 2.4
		made.bottom_radius = 2.4
		made.height = tall
		made.radial_segments = 16
		made.cap_top = false
		made.cap_bottom = false
		return made)
	var column := decoration(solids, foot + Vector3(0, tall * 0.5, 0), tube, shader)
	column.visibility_range_end = 420.0

func _grind_rail(points: PackedVector3Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		length += a.distance_to(b)
		var z := (b - a).cross(Vector3.UP).normalized() * 0.16
		var y := Vector3(0, 0.16, 0)
		for side in [[y, z], [z, -y], [-y, -z], [-z, y]]:
			for p in [a + side[0], b + side[0], b + side[1], a + side[0], b + side[1], a + side[1]]: tool.add_vertex(p)
	tool.generate_normals()
	var steel := matte_of(Color(0.95, 0.8, 0.35))
	decoration(solids, Vector3.ZERO, tool.commit(), steel).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grind_lengths.append(length)
	_sign(solids, points[0] + Vector3(0, 2.6, 0), "RIDE IT", Color(1.0, 0.85, 0.4), 48)

# ---------------------------------------------------------------- the places you wake

# A photographed surface, leaning to a colour.
func stuff(tex: String, tint: Color, scale_ := 0.5, gloss := 0.15, both := false) -> StandardMaterial3D:
	return _shared(["stuff", tex, tint, scale_, gloss, both], func():
		var made := StandardMaterial3D.new()
		# The carpet and the blue plate are photographed much darker than the rest.
		var lift: float = {"dirty_carpet": 4.2, "blue_metal_plate": 3.2}.get(tex, 1.9)
		made.albedo_color = Color(tint.r * lift, tint.g * lift, tint.b * lift)
		made.albedo_texture = load("res://art/surface/%s_a.jpg" % tex)
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/%s_n.jpg" % tex)
		made.roughness = 1.0 - gloss
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3.ONE * scale_
		if both: made.cull_mode = BaseMaterial3D.CULL_DISABLED
		return made)

func _glass(tint: Color) -> StandardMaterial3D:
	return _shared(["pane", tint], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = tint
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.roughness = 0.08
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		return made)

# A box with nothing sharp about it: mattresses, cushions, a bath. `hard` 1 is a ball, small is boxy.
func _soft(size: Vector3, hard := 0.32) -> ArrayMesh:
	return _shared(["soft", size, hard], func():
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 40
		ball.rings = 20
		var arrays := ball.get_mesh_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in v:
			tool.set_smooth_group(0)
			var q := Vector3(signf(p.x) * pow(absf(p.x), hard), signf(p.y) * pow(absf(p.y), hard), signf(p.z) * pow(absf(p.z), hard))
			# The way out of it, for a shape made like this.
			var e := 2.0 / hard - 1.0
			var n := Vector3(signf(q.x) * pow(absf(q.x), e) / size.x, signf(q.y) * pow(absf(q.y), e) / size.y, signf(q.z) * pow(absf(q.z), e) / size.z)
			tool.set_normal(n.normalized() if n.length() > 0.000001 else p)
			tool.add_vertex(q * size * 0.5)
		for i in arrays[Mesh.ARRAY_INDEX]: tool.add_index(i)
		return tool.commit())

func _pipe(parent: Node3D, from: Vector3, to: Vector3, thick: float, material: Material) -> void:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	var made := decoration(parent, Vector3.ZERO, _shared(["pipe"], func():
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.5
		mesh.bottom_radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 14
		mesh.rings = 0
		return mesh), material)
	made.transform = Transform3D(Basis(x * thick, to - from, x.cross(y) * thick), (from + to) * 0.5)

# Something to bump into where the thing you see is not a box.
func _firm(parent: Node3D, at: Vector3, size: Vector3, turn := 0.0) -> void:
	var body := block(parent, at, size, matte(Color.GRAY), -1, turn, true)
	for child in body.get_children():
		if child is MeshInstance3D: child.visible = false

# Words painted on a plate, facing the middle of the stone.
func _plate(parent: Node3D, at: Vector3, size: Vector2, words: String, high: float, ink: Color, back: Material) -> void:
	decoration(parent, at, box_mesh(Vector3(size.x, size.y, 0.05)), back)
	var label := Label3D.new()
	label.text = words
	label.font_size = 64
	label.pixel_size = high / 64.0
	label.outline_size = 0
	label.modulate = ink
	label.shaded = true
	label.double_sided = false
	label.position = at + Vector3(0, 0, -0.03)
	label.rotation.y = PI
	label.visibility_range_end = 60.0
	parent.add_child(label)

func _candle(parent: Node3D, at: Vector3, tall: float) -> void:
	_pipe(parent, at, at + Vector3(0, tall, 0), 0.11, stuff("painted_plaster_wall", Color(0.82, 0.76, 0.62), 2.0))
	var flame := decoration(parent, at + Vector3(0, tall + 0.07, 0), _soft(Vector3(0.05, 0.13, 0.05), 1.0), glow_of(Color(1.0, 0.72, 0.32)))
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A lump of ground torn out of somewhere: paving on top, bare rock under it.
func _clod(holder: Node3D, id: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 400 + id
	noise.frequency = 0.16
	var rim := 48
	var rows := 12
	var points: Array = []
	for r in rows + 1:
		var t := float(r) / rows
		var row := PackedVector3Array()
		for k in rim:
			var c := Vector3(cos(TAU * k / rim), 0, sin(TAU * k / rim))
			var wide := 5.05 * lerpf(1.0, 0.05, pow(t, 1.5))
			var p := c * wide + Vector3(0, -7.4 * pow(t, 1.15), 0)
			if r < rows: p += c * noise.get_noise_3dv(p + Vector3(id * 31, 0, 0)) * (0.9 if r == 0 else 2.6)
			if r > 0 and r < rows: p.y += noise.get_noise_3dv(p * 1.9) * 1.1
			row.append(p)
		points.append(row)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.set_smooth_group(-1)
	for r in rows:
		for k in rim:
			var j := (k + 1) % rim
			for p in [points[r][k], points[r][j], points[r + 1][j], points[r][k], points[r + 1][j], points[r + 1][k]]: side.add_vertex(p)
	side.generate_normals()
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rim:
		for p in [Vector3.ZERO, points[0][k], points[0][(k + 1) % rim]]:
			top.set_normal(Vector3.UP)
			top.add_vertex(p + Vector3(0, 0.004, 0))
	skin.add(decoration(holder, Vector3.ZERO, side.commit(), stuff("rock_face", Color(0.44, 0.40, 0.37), 0.22, 0.1, true)))
	skin.add(decoration(holder, Vector3.ZERO, top.commit(), stuff(["concrete_moss", "old_stone_wall", "herringbone_pavement", "concrete_moss"][id % 4], Color(0.56, 0.54, 0.50), 0.28, 0.1, true)))

func _bed(parent: Node3D, at: Vector3, turn: float, rug := Color(0.36, 0.13, 0.12)) -> void:
	var wood := stuff("weathered_planks", Color(0.42, 0.33, 0.25), 0.8)
	var dark := stuff("metal_plate", Color(0.10, 0.10, 0.11), 0.8, 0.4)
	var cloth := stuff("dirty_carpet", Color(0.42, 0.40, 0.38), 1.6, 0.0)
	var bed := Node3D.new()
	bed.position = at
	bed.rotation.y = turn
	parent.add_child(bed)
	_firm(bed, Vector3(0, 0.35, 0), Vector3(1.6, 0.7, 2.3))
	for z in [-1.12, 1.12]:
		var tall := 1.35 if z > 0.0 else 0.85
		for x in [-0.78, 0.78]: _pipe(bed, Vector3(x, 0, z), Vector3(x, tall, z), 0.06, dark)
		_pipe(bed, Vector3(-0.78, tall - 0.05, z), Vector3(0.78, tall - 0.05, z), 0.05, dark)
		for k in 7: _pipe(bed, Vector3(-0.6 + k * 0.2, 0.32, z), Vector3(-0.6 + k * 0.2, tall - 0.05, z), 0.025, dark)
	decoration(bed, Vector3(0, 0.45, 0), _soft(Vector3(1.52, 0.3, 2.2), 0.22), cloth)
	decoration(bed, Vector3(0.03, 0.55, -0.35), _soft(Vector3(1.66, 0.26, 1.5), 0.3), stuff("dirty_carpet", rug * 1.1, 1.8, 0.0))
	for x in [-0.36, 0.36]: decoration(bed, Vector3(x, 0.68, 0.82), _soft(Vector3(0.68, 0.2, 0.42), 0.55), stuff("dirty_carpet", Color(0.66, 0.63, 0.57), 1.8, 0.0))
	block(bed, Vector3(1.3, 0.35, 0.9), Vector3(0.55, 0.7, 0.5), wood, -1, 0.0, true)
	_candle(bed, Vector3(1.3, 0.7, 0.9), 0.2)

func _stone(entry: Dictionary) -> void:
	var holder := Node3D.new()
	holder.position = entry.at
	holder.rotation.y = entry.turn
	solids.add_child(holder)
	var ground := disc(holder, Vector3(0, -0.6, 0), 5.0, 1.2, matte_of(Color(0.4, 0.36, 0.4)), 0)
	ground.set_meta("waking", true)
	for child in ground.get_children():
		if child is MeshInstance3D: child.visible = false
	var id: int = plan.stones.find(entry)
	_clod(holder, id)
	var steel := stuff("metal_plate", Color(0.42, 0.42, 0.42), 0.8, 0.45)
	var rust := stuff("rusty_metal_02", Color(0.55, 0.46, 0.40), 0.7, 0.25)
	var wood := stuff("weathered_planks", Color(0.42, 0.33, 0.25), 0.8)
	var enamel := stuff("painted_plaster_wall", Color(0.62, 0.61, 0.57), 0.5, 0.65)
	var dark := stuff("metal_plate", Color(0.10, 0.10, 0.11), 0.8, 0.4)
	var paint := stuff("blue_metal_plate", Color(0.52, 0.10, 0.08), 0.6, 0.4)
	# A rug somebody loved, a long time ago.
	var rug: Color = [Color(0.36, 0.13, 0.12), Color(0.16, 0.21, 0.28), Color(0.34, 0.27, 0.15), Color(0.20, 0.25, 0.17)][id % 4]
	decoration(holder, Vector3(0.5, 0.012, -0.5), box_mesh(Vector3(2.7, 0.03, 1.8)), stuff("dirty_carpet", rug * 0.55, 1.2, 0.0), 0.15)
	decoration(holder, Vector3(0.5, 0.017, -0.5), box_mesh(Vector3(2.35, 0.03, 1.45)), stuff("dirty_carpet", rug * 1.25, 1.2, 0.0), 0.15)
	match entry.theme:
		"bed":
			_bed(holder, Vector3(-2.2, 0, 1.4), 0.5, rug)
		"bus":
			for x in [-4.3, -0.9]:
				for z in [2.2, 3.4]: _pipe(holder, Vector3(x, 0, z), Vector3(x, 2.65, z), 0.08, steel)
			_firm(holder, Vector3(-2.6, 1.3, 3.4), Vector3(3.4, 2.6, 0.08))
			for k in 3: decoration(holder, Vector3(-3.73 + k * 1.13, 1.35, 3.4), box_mesh(Vector3(1.05, 2.2, 0.02)), _glass(Color(0.55, 0.66, 0.68, 0.28)))
			for y in [0.22, 2.48]: _pipe(holder, Vector3(-4.3, y, 3.4), Vector3(-0.9, y, 3.4), 0.05, steel)
			block(holder, Vector3(-2.6, 2.72, 2.8), Vector3(3.8, 0.09, 1.7), stuff("corrugated_iron_02", Color(0.40, 0.42, 0.42), 0.7, 0.2), -1, 0.0, true)
			_firm(holder, Vector3(-2.6, 0.3, 2.95), Vector3(2.8, 0.55, 0.5))
			for k in 4: decoration(holder, Vector3(-2.6, 0.52, 2.77 + k * 0.12), box_mesh(Vector3(2.8, 0.05, 0.1)), wood)
			for x in [-3.7, -1.5]: _pipe(holder, Vector3(x, 0, 2.95), Vector3(x, 0.5, 2.95), 0.06, dark)
			_pipe(holder, Vector3(0.3, 0, 3.2), Vector3(0.3, 2.9, 3.2), 0.07, steel)
			_plate(holder, Vector3(0.3, 2.6, 3.14), Vector2(0.8, 0.6), "BUS\nEVERY SO OFTEN", 0.08, Color(0.9, 0.88, 0.8), dark)
		"lift":
			var wall := stuff("concrete_slab_wall", Color(0.42, 0.41, 0.40), 0.4)
			for x in [-1.32, 1.32]: block(holder, Vector3(x, 1.6, 2.9), Vector3(0.5, 3.2, 0.8), wall, -1, 0.0, true)
			block(holder, Vector3(0, 3.0, 2.9), Vector3(2.2, 0.6, 0.8), wall, -1, 0.0, true)
			for x in [-0.54, 0.54]: block(holder, Vector3(x, 1.35, 2.9), Vector3(1.05, 2.7, 0.08), steel, -1, 0.0, true)
			decoration(holder, Vector3(0, 1.35, 2.85), box_mesh(Vector3(0.025, 2.7, 0.02)), dark)
			for x in [-1.05, 1.05]: decoration(holder, Vector3(x, 1.35, 2.5), box_mesh(Vector3(0.07, 2.76, 0.06)), dark)
			_plate(holder, Vector3(0, 2.98, 2.48), Vector2(0.62, 0.34), "13", 0.26, Color(0.95, 0.22, 0.10), dark)
			decoration(holder, Vector3(1.32, 1.25, 2.49), box_mesh(Vector3(0.16, 0.34, 0.03)), steel)
			for y in [1.18, 1.32]: decoration(holder, Vector3(1.32, y, 2.465), _soft(Vector3(0.06, 0.06, 0.03), 0.8), glow_of(Color(0.9, 0.66, 0.35)))
		"booth":
			var leather := stuff("dirty_carpet", Color(0.30, 0.07, 0.06), 0.25, 0.55)
			for s in [-1.0, 1.0]:
				_firm(holder, Vector3(-2.2 + s * 1.2, 0.55, 2.0), Vector3(0.75, 1.1, 1.8))
				decoration(holder, Vector3(-2.2 + s * 1.1, 0.2, 2.0), box_mesh(Vector3(0.6, 0.4, 1.7)), wood)
				decoration(holder, Vector3(-2.2 + s * 1.08, 0.48, 2.0), _soft(Vector3(0.7, 0.22, 1.8), 0.28), leather)
				for k in 4: decoration(holder, Vector3(-2.2 + s * 1.45, 0.86, 1.34 + k * 0.44), _soft(Vector3(0.24, 0.78, 0.46), 0.4), leather)
			block(holder, Vector3(-2.2, 0.76, 2.0), Vector3(0.9, 0.05, 1.6), enamel, -1, 0.0, true)
			decoration(holder, Vector3(-2.2, 0.76, 2.0), box_mesh(Vector3(0.93, 0.035, 1.63)), steel)
			_pipe(holder, Vector3(-2.2, 0, 2.0), Vector3(-2.2, 0.74, 2.0), 0.09, steel)
			for z in [1.55, 2.4]:
				_pipe(holder, Vector3(-2.2, 0.785, z), Vector3(-2.2, 0.80, z), 0.34, enamel)
				_pipe(holder, Vector3(-1.95, 0.785, z + 0.2), Vector3(-1.95, 0.9, z + 0.2), 0.09, enamel)
			_plate(holder, Vector3(-2.2, 2.2, 3.1), Vector2(1.1, 0.5), "EAT", 0.34, Color(0.95, 0.80, 0.62), rust)
			for x in [-2.65, -1.75]: _pipe(holder, Vector3(x, 0, 3.1), Vector3(x, 2.4, 3.1), 0.06, rust)
		"phone":
			var red := paint
			_firm(holder, Vector3(-2.2, 1.3, 3.0), Vector3(1.1, 2.6, 0.1))
			for x in [-2.72, -1.68]: _firm(holder, Vector3(x, 1.3, 2.5), Vector3(0.1, 2.6, 1.0))
			for x in [-2.7, -1.7]:
				for z in [2.0, 3.0]: decoration(holder, Vector3(x, 1.25, z), box_mesh(Vector3(0.12, 2.5, 0.12)), red)
			for y in [0.16, 2.42]:
				decoration(holder, Vector3(-2.2, y, 3.0), box_mesh(Vector3(1.0, 0.3, 0.09)), red)
				for x in [-2.7, -1.7]: decoration(holder, Vector3(x, y, 2.5), box_mesh(Vector3(0.09, 0.3, 1.0)), red)
			for k in 6:
				var y := 0.6 + k * 0.32
				decoration(holder, Vector3(-2.2, y, 3.0), box_mesh(Vector3(1.0, 0.03, 0.05)), red)
				for x in [-2.7, -1.7]: decoration(holder, Vector3(x, y, 2.5), box_mesh(Vector3(0.05, 0.03, 1.0)), red)
			decoration(holder, Vector3(-2.2, 1.3, 3.0), box_mesh(Vector3(0.95, 2.0, 0.015)), _glass(Color(0.60, 0.68, 0.66, 0.25)))
			for x in [-2.7, -1.7]: decoration(holder, Vector3(x, 1.3, 2.5), box_mesh(Vector3(0.015, 2.0, 0.95)), _glass(Color(0.60, 0.68, 0.66, 0.25)))
			block(holder, Vector3(-2.2, 2.62, 2.5), Vector3(1.24, 0.2, 1.24), red, -1, 0.0, true)
			decoration(holder, Vector3(-2.2, 2.72, 2.5), _soft(Vector3(1.16, 0.3, 1.16), 0.5), red)
			_plate(holder, Vector3(-2.2, 2.45, 1.95), Vector2(0.86, 0.2), "IT IS FOR YOU", 0.09, Color(0.12, 0.11, 0.10), enamel)
			decoration(holder, Vector3(-2.2, 1.35, 2.88), box_mesh(Vector3(0.36, 0.6, 0.16)), dark)
			decoration(holder, Vector3(-2.38, 1.42, 2.76), _soft(Vector3(0.09, 0.34, 0.1), 0.45), dark)
		"swing":
			for x in [-3.6, -0.4]:
				for z in [1.7, 3.5]: _pipe(holder, Vector3(x, 0, z), Vector3(x, 3.1, 2.6), 0.1, rust)
				_firm(holder, Vector3(x, 1.5, 2.6), Vector3(0.14, 3.0, 0.5))
			_pipe(holder, Vector3(-3.75, 3.1, 2.6), Vector3(-0.25, 3.1, 2.6), 0.11, rust)
			for x in [-2.35, -1.65]: _pipe(holder, Vector3(x, 0.62, 2.45), Vector3(x, 3.1, 2.6), 0.025, dark)
			decoration(holder, Vector3(-2.0, 0.6, 2.45), box_mesh(Vector3(0.85, 0.05, 0.26)), wood)
			_pipe(holder, Vector3(-1.2, 0.05, 2.0), Vector3(-1.2, 3.1, 2.6), 0.025, dark)
		"bath":
			_firm(holder, Vector3(-2.2, 0.42, 2.2), Vector3(1.1, 0.84, 2.1), 0.3)
			var tub := Node3D.new()
			tub.position = Vector3(-2.2, 0, 2.2)
			tub.rotation.y = 0.3
			holder.add_child(tub)
			decoration(tub, Vector3(0, 0.44, 0), _soft(Vector3(1.1, 0.72, 2.1), 0.42), enamel)
			decoration(tub, Vector3(0, 0.76, 0), _soft(Vector3(1.24, 0.09, 2.24), 0.42), enamel)
			decoration(tub, Vector3(0, 0.795, 0), _soft(Vector3(1.0, 0.03, 2.0), 0.42), stuff("concrete_floor_worn_001", Color(0.05, 0.09, 0.09), 0.3, 0.95))
			for x in [-0.36, 0.36]:
				for z in [-0.75, 0.75]: decoration(tub, Vector3(x, 0.08, z), _soft(Vector3(0.13, 0.2, 0.16), 0.7), dark)
			_pipe(tub, Vector3(0, 0, 1.2), Vector3(0, 1.15, 1.2), 0.05, steel)
			_pipe(tub, Vector3(0, 1.12, 1.22), Vector3(0, 1.05, 0.82), 0.05, steel)
			_pipe(tub, Vector3(-0.14, 1.0, 1.2), Vector3(0.14, 1.0, 1.2), 0.05, steel)
		"altar":
			var slab := stuff("old_stone_wall", Color(0.46, 0.44, 0.41), 0.6)
			block(holder, Vector3(-2.0, 0.42, 2.4), Vector3(1.8, 0.84, 0.8), slab, -1, 0.0, true)
			block(holder, Vector3(-2.0, 0.93, 2.4), Vector3(2.2, 0.18, 1.1), stuff("concrete_moss", Color(0.52, 0.50, 0.46), 0.6), -1, 0.0, true)
			for k in 7: _candle(holder, Vector3(-2.85 + k * 0.28, 1.02, 2.3 + 0.22 * sin(k * 2.3)), 0.12 + 0.26 * absf(sin(k * 1.7)))
		"television":
			block(holder, Vector3(-2.2, 0.28, 2.8), Vector3(1.3, 0.56, 0.55), wood, -1, 0.0, true)
			_firm(holder, Vector3(-2.2, 1.0, 2.85), Vector3(1.05, 0.86, 0.6))
			decoration(holder, Vector3(-2.2, 1.0, 2.8), _soft(Vector3(1.08, 0.86, 0.5), 0.14), dark)
			decoration(holder, Vector3(-2.2, 1.0, 3.1), _soft(Vector3(0.7, 0.6, 0.6), 0.4), dark)
			decoration(holder, Vector3(-2.31, 1.02, 2.56), _soft(Vector3(0.74, 0.62, 0.07), 0.35), glow_of(Color(0.36, 0.47, 0.50)))
			for y in [1.2, 1.02]: _pipe(holder, Vector3(-1.78, y, 2.56), Vector3(-1.78, y, 2.51), 0.09, steel)
			for s in [-1.0, 1.0]: _pipe(holder, Vector3(-2.2, 1.42, 2.8), Vector3(-2.2 + s * 0.42, 2.05, 2.85), 0.015, steel)
			var chair := stuff("dirty_carpet", Color(0.24, 0.27, 0.18), 1.2, 0.0)
			_firm(holder, Vector3(-2.2, 0.4, 0.5), Vector3(1.2, 0.8, 1.0))
			decoration(holder, Vector3(-2.2, 0.36, 0.55), _soft(Vector3(0.86, 0.36, 0.95), 0.3), chair)
			decoration(holder, Vector3(-2.2, 0.72, 0.05), _soft(Vector3(1.05, 1.05, 0.3), 0.38), chair)
			for s in [-1.0, 1.0]: decoration(holder, Vector3(-2.2 + s * 0.54, 0.42, 0.5), _soft(Vector3(0.24, 0.62, 1.0), 0.38), chair)
		"piano":
			var lacquer := stuff("wood_floor_deck", Color(0.09, 0.06, 0.045), 0.6, 0.7)
			block(holder, Vector3(-2.2, 0.7, 2.75), Vector3(1.6, 1.4, 0.45), lacquer, -1, 0.0, true)
			decoration(holder, Vector3(-2.2, 1.42, 2.73), box_mesh(Vector3(1.7, 0.05, 0.55)), lacquer)
			block(holder, Vector3(-2.2, 0.66, 2.4), Vector3(1.6, 0.12, 0.42), lacquer, -1, 0.0, true)
			for x in [-2.94, -1.46]:
				decoration(holder, Vector3(x, 0.72, 2.38), box_mesh(Vector3(0.1, 0.22, 0.44)), lacquer)
				_pipe(holder, Vector3(x, 0, 2.24), Vector3(x, 0.62, 2.24), 0.09, lacquer)
			for k in 36:
				decoration(holder, Vector3(-2.88 + k * 0.0389, 0.735, 2.32), box_mesh(Vector3(0.034, 0.03, 0.24)), enamel)
				if k % 7 in [0, 1, 3, 4, 5]: decoration(holder, Vector3(-2.86 + k * 0.0389, 0.755, 2.38), box_mesh(Vector3(0.02, 0.035, 0.14)), dark)
			decoration(holder, Vector3(-2.2, 1.05, 2.5), box_mesh(Vector3(0.62, 0.34, 0.02)), stuff("painted_plaster_wall", Color(0.66, 0.62, 0.52), 1.0))
			_firm(holder, Vector3(-2.2, 0.27, 1.6), Vector3(0.85, 0.54, 0.4))
			decoration(holder, Vector3(-2.2, 0.5, 1.6), _soft(Vector3(0.86, 0.12, 0.4), 0.25), stuff("dirty_carpet", Color(0.25, 0.06, 0.06), 0.4, 0.4))
			for x in [-2.54, -1.86]:
				for z in [1.46, 1.74]: _pipe(holder, Vector3(x, 0, z), Vector3(x, 0.46, z), 0.05, lacquer)
	# A lamp to find it by.
	_pipe(holder, Vector3(3.4, 0, 2.4), Vector3(3.4, 3.1, 2.4), 0.09, dark)
	_pipe(holder, Vector3(3.4, 0, 2.4), Vector3(3.4, 0.5, 2.4), 0.17, dark)
	kit.lantern(holder.transform * Vector3(3.4, 3.45, 2.4), 0.62, Color(1.0, 0.80, 0.50))

# Where someone wakes: a stone at random, never the same one twice running and never near where they
# fell. Under platform 0 it is a step of the way down in the same layer, or dying would be the way out.
func waking(id: int) -> Vector3:
	var me: bool = id == game.mp.me()
	var died := Vector3.INF
	if me and woken and is_instance_valid(game.player): died = game.player.global_position
	if me: woken = true
	if died != Vector3.INF and died.y < zero_y - 6.0 and depths and depths.opened:
		var zone: Dictionary = depths._zone(died)
		var there: Array = depths.route.filter(func(s): return int(s.batch) < depths.unlocked and s.kind in ['slab', 'disc', 'station'] and depths._zone(s.at + depths.shift) == zone)
		if not there.is_empty():
			var step: Dictionary = there[randi() % there.size()]
			return step.at + depths.shift + Vector3.UP * 1.3
	# Out among the planets, you wake at the last one you reached.
	if outer and died != Vector3.INF and outer.out_there(died): return outer.safe + Vector3.UP * 1.2
	var pick := -1
	if not me or (game.mp.connected() and died == Vector3.INF):
		# A room starts together: the same stone for everyone, side by side.
		pick = posmod(hash([game.mp.room, game.mp.host_id]), plan.stones.size())
	else:
		var open: Array = range(plan.stones.size()).filter(func(i): return i != last_stone and (died == Vector3.INF or plan.stones[i].at.distance_to(died) > 120.0))
		pick = open[randi() % open.size()]
	if me: last_stone = pick
	var entry: Dictionary = plan.stones[pick]
	var spread := Vector3(cos(id * 2.4), 0, sin(id * 2.4)) * (1.4 if game.mp.connected() else 0.0)
	return entry.at + spread + Vector3.UP * 1.1

func look_point() -> Vector3:
	if last_stone >= 0 and is_instance_valid(game.player) and game.player.position.distance_to(plan.stones[last_stone].at) < 8.0: return plan.stones[last_stone].look
	return moon

func way_up() -> Vector3:
	last_stone = randi() % plan.stones.size()
	return plan.stones[last_stone].at + Vector3.UP * 1.2

func stop_ride() -> void:
	super.stop_ride()
	falling_in = false
	pull = []
	left_moon = false
	grind = -1
	_hands_back()

# ---------------------------------------------------------------- the people, the beasts and the rest

func _people() -> void:
	folk = Civilians.new()
	folk.set_meta("whole", true)
	add_child(folk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "people"])
	# A new face takes 60 ms to make and one already made takes 2: a cast of twenty, and four angels.
	var cast: Array = range(20).map(func(_i): return Fighter.random_look(rng))
	var angels: Array = cast.slice(0, 4).map(func(l): return l.duplicate())
	for look in angels:
		for key in [["custom_suit", Color(0.95, 0.94, 0.9)], ["custom_trim", Color(1.0, 0.8, 0.4)], ["custom_hair", Color(0.96, 0.93, 0.82)]]: look[Fighter.KEYS.find(key[0])] = Fighter.pack_colour(key[1])
		look[Fighter.KEYS.find("headwear")] = 4
		look[Fighter.KEYS.find("back")] = 3
	var roles := ["idle", "talk", "phone", "dance", "smoke", "idle"]
	for island in plan.places():
		var beastly: Array = {"jungle_a": ["raptor", "trex", "raptor"], "jungle_b": ["trex", "raptor"], "dust_gulch": ["raptor", "trex"], "dust_base": ["raptor"],
			"bayou_swamp": ["hog", "hog", "raptor"], "bayou_house": ["hog", "hog"], "bayou_poopies": ["hog"], "basin": ["raptor"], "quarry_crusher": ["raptor", "raptor"]}.get(island.piece, [])
		var spots: Array = island.spots
		if spots.is_empty(): continue
		# One to a block: a city has six of them, and each beast costs most of a millisecond.
		if island.has("city"): beastly = beastly.slice(island.id % maxi(1, beastly.size()), island.id % maxi(1, beastly.size()) + 1)
		for i in beastly.size(): _beast(beastly[i], spots[(i * 3 + 1) % spots.size()], spots, island.half)
		var many: int = {"heaven": 5, "space": 1, "over": 6}.get(island.band, 14 if island.piece == "#lotus" else (1 if beastly.size() > 0 else 2))
		# Two to a spot stand inside each other: everybody gets their own, or stays at home.
		var taken: Array = []
		for i in many:
			var at := Vector3.INF
			for k in spots.size():
				var spot: Vector3 = spots[(i * 2 + k) % spots.size()]
				if taken.all(func(t): return t.distance_to(spot) > 1.7):
					at = spot
					break
			if at == Vector3.INF: break
			taken.append(at)
			var look: Array = angels[(island.id + i) % 4] if island.band == "heaven" else cast[(island.id * 7 + i * 3) % cast.size()]
			var person = folk.add("idle" if island.band == "heaven" else roles[rng.randi() % roles.size()], look, at, rng.randf() * TAU)
			person.set_meta("look", Fighter.clean(look))
			person.set_meta("biome", 0)
			person.set_meta("costume", cast[(island.id * 7 + i * 3) % 6])   # six to a biome: each is made once
		var kinds: Array = {"over": ["harvestman", "deathmoth"], "neon": ["deathmoth"], "space": ["deathmoth", "harvestman"]}.get(island.band, [])
		if not kinds.is_empty() and island.id % 2 == 0: nests.append({"at": island.at + Vector3.UP * 8.0, "kinds": kinds, "wait": 0.0, "half": island.half})

func _beast(kind: String, at: Vector3, spots: Array, half: float) -> void:
	var beast := Beast.new()
	beast.set_meta("whole", true)
	add_child(beast)
	beast.setup(game, kind, at, spots, half)
	beasts.append(beast)

# The stampede: what the cars on the roads become in the jungle. One still mesh each, caught mid-stride.
func herd_meshes() -> Array:
	var out: Array = []
	for pick in [["raptor", 1.7, 0.9], ["trex", 0.62, 2.1], ["raptor", 1.5, 3.9]]:
		var model := Beast.Dino.new()
		add_child(model)
		model.setup(pick[0])
		model.last = model.global_position
		model.moving = 1.0
		model.gait = pick[2]
		model._process(0.0)
		var made := ArrayMesh.new()
		for part: MeshInstance3D in model.find_children("*LOD2*", "MeshInstance3D", true, false):
			model.bones.force_update_all_bone_transforms()
			var still: Mesh = part.bake_mesh_from_current_skeleton_pose()
			if still == null: still = part.mesh   # headless has nothing to bake with
			for s in still.get_surface_count():
				var tool := SurfaceTool.new()
				tool.append_from(still, s, Transform3D(Basis.from_scale(Vector3.ONE * float(pick[1])), Vector3.ZERO))
				tool.set_material(Beast.Dino.skin(pick[0], "head" if s == 1 else "body"))
				tool.commit(made)
		out.append(made)
		model.queue_free()
	return out

func _loot() -> Array:
	var out: Array = []
	var guns := ["shotgun", "launcher", "sniper", "flak", "laser", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma", "pump", "flame", "lightning", "freeze", "beam", "supernail"]
	var gifts := ["health", "gun", "fury", "health", "gun", "leap", "ammo", "gun", "energy", "health"]
	for island in plan.places():
		var spots: Array = island.spots
		if spots.size() < 4: continue
		out.append({"pos": spots[3] + Vector3.UP * 0.7, "kind": guns[(island.id * 5) % guns.size()]})
		out.append({"pos": spots[spots.size() - 1] + Vector3.UP * 0.7, "kind": "health" if island.id % 3 else "ammo"})
	for i in plan.stones.size():
		out.append({"pos": plan.stones[i].at + Vector3(0, 0.7, -3.4), "kind": ["shotgun", "launcher", "flak", "nailer"][i % 4]})
	# Worth going down for, and worth going in for.
	for crypt in weave.crypts:
		out.append({"pos": crypt.at + Vector3(2.9, 1.0, 0), "kind": guns[(crypt.city * 3 + 1) % guns.size()]})
		out.append({"pos": crypt.at + Vector3(-2.9, 1.0, 0), "kind": "health"})
		out.append({"pos": crypt.at + Vector3(0, Weave.HALL - Weave.CRYPT + 0.7, 0), "kind": guns[(crypt.city * 5 + 4) % guns.size()]})
		out.append({"pos": crypt.spots[3] + Vector3.UP * 0.7, "kind": "ammo"})
	for i in weave.crofts.size():
		out.append({"pos": weave.crofts[i] + Vector3.UP * 0.7, "kind": ["health", guns[(i * 7 + 2) % guns.size()], "ammo", guns[(i * 11 + 5) % guns.size()]][i % 4]})
	for place in ruins.places:
		out.append({"pos": place.prize, "kind": guns[(ruins.places.find(place) * 4 + 3) % guns.size()]})
		out.append({"pos": place.spots[1] + Vector3.UP * 0.7, "kind": "health"})
	for route in plan.routes:
		var n := 0
		for step in route.steps:
			if step.kind != "rest": continue
			n += 1
			# Something on every resting step: this is what you climb for.
			var gift: String = gifts[(n + plan.routes.find(route) * 3) % gifts.size()]
			out.append({"pos": step.at + Vector3(1.6, 0.7, 0), "kind": gift if gift != "gun" else guns[(n * 7 + plan.routes.find(route) * 3) % guns.size()], "fixed": true})
	out.append_array(orbit.loot(guns))
	out.append_array(foes.loot())
	for place in [haul, more, outer]:
		if place: out.append_array(place.loot(guns))
	return out

# Places that wake when you come near, and the depths, which send something every so often.
func _wildlife(delta: float) -> void:
	var at: Vector3 = game.player.global_position
	for nest in nests:
		nest.wait = maxf(0.0, nest.wait - delta)
		if nest.wait <= 0.0 and at.distance_to(nest.at) < nest.half + 25.0:
			nest.wait = 100.0
			for i in 2: request_creature(nest.kinds[i % nest.kinds.size()], nest.at + Vector3(randf_range(-9, 9), randf_range(0, 6), randf_range(-9, 9)))
	if at.y > zero_y - 12.0 or not depths.opened: return
	# Somebody already lives in each of the places down here.
	for place in deep_sets:
		var here: Vector3 = place.at + depths.shift
		if place.node.visible and at.distance_to(here) < place.half + 12.0 and Time.get_ticks_msec() * 0.001 - place.woken > 120.0:
			place.woken = Time.get_ticks_msec() * 0.001
			for i in 4:
				# Never on top of you.
				var free: Array = place.spots.filter(func(s): return (s + depths.shift).distance_to(at) > 9.0)
				if free.is_empty(): break
				var spot: Vector3 = free[randi() % free.size()] + depths.shift
				if place.zone.has("beasts") and i < 2:
					_beast("hog", spot, place.spots.map(func(s): return s + depths.shift), place.half)
					beasts[-1].set_meta("deep", true)
				else: request_creature(place.zone.pool[i % place.zone.pool.size()], spot + Vector3(0, 1.5, 0))
	ambush -= delta
	if ambush > 0.0 or not game.player.is_on_floor(): return
	ambush = randf_range(11.0, 19.0)
	var zone: Dictionary = depths._zone(at)
	if critters.alive.size() > 6: return
	if zone.has("beasts") and beasts.filter(func(b): return is_instance_valid(b) and b.has_meta("deep") and b.alive).size() < 3:
		# Hogs come up the steps after you.
		for step in depths.route:
			var spot: Vector3 = step.at + depths.shift
			if int(step.batch) < depths.unlocked and step.half > 2.6 and spot.distance_to(at) > 9.0 and spot.distance_to(at) < 34.0:
				_beast("hog", spot, [spot], 14.0)
				beasts[-1].set_meta("deep", true)
				break
	var kinds: Array = zone.pool
	for i in 2:
		var angle := randf() * TAU
		request_creature(kinds[randi() % kinds.size()], at + Vector3(cos(angle) * 17.0, randf_range(2.0, 7.0), sin(angle) * 17.0))
	if zone.has("boss") and critters.boss.is_empty():
		request_creature(zone.boss, at + Vector3(0, 24, 40).rotated(Vector3.UP, randf() * TAU))

# The way down: the drain, then the purple hell, then far under it the fire.
const DEEP := [
	{"below": -60, "name": "THE DEPTHS", "biome": 0, "gravity": 1.0, "rock": Color(0.13, 0.11, 0.1), "rim": Color(0.36, 0.34, 0.2),
		"fog": Color(0.035, 0.034, 0.03), "ambient": Color(0.5, 0.48, 0.44), "trip": [Color(0.12, 0.12, 0.05), Color(0.1, 0.06, 0.06)], "pool": ["skitter", "deathmoth", "harvestman"]},
	{"below": -200, "name": "WHERE IT STARTS TO GO WRONG", "biome": 4, "gravity": 0.85, "rock": Color(0.12, 0.09, 0.15), "rim": Color(0.4, 0.28, 0.55),
		"fog": Color(0.03, 0.02, 0.045), "ambient": Color(0.5, 0.44, 0.6), "trip": [Color(0.16, 0.05, 0.25), Color(0.08, 0.12, 0.14)], "pool": ["skitter", "skitter", "deathmoth", "harvestman"]},
	{"below": -600, "name": "THE PURPLE HELL", "biome": 6, "gravity": 0.9, "rock": Color(0.15, 0.06, 0.22), "rim": Color(0.62, 0.2, 1.0),
		"fog": Color(0.06, 0.012, 0.1), "ambient": Color(0.62, 0.42, 0.8), "trip": [Color(0.42, 0.04, 0.65), Color(0.1, 0.5, 0.42)], "pool": ["cultist", "mantis", "skitter", "centipede", "harvestman"]},
	{"below": -700, "name": "THE CONGREGATION", "biome": 8, "gravity": 1.0, "rock": Color(0.1, 0.03, 0.1), "rim": Color(0.8, 0.1, 0.5),
		"fog": Color(0.05, 0.005, 0.04), "ambient": Color(0.66, 0.4, 0.56), "trip": [Color(0.5, 0.0, 0.3), Color(0.3, 0.02, 0.1)], "pool": ["cultist", "cultist", "deathmoth"], "boss": "archfiend"},
	{"below": -800, "name": "THE SLAUGHTER FLOOR", "biome": 8, "gravity": 1.0, "rock": Color(0.17, 0.06, 0.05), "rim": Color(0.85, 0.16, 0.06),
		"fog": Color(0.08, 0.012, 0.008), "ambient": Color(0.72, 0.44, 0.38), "trip": [Color(0.5, 0.03, 0.0), Color(0.3, 0.12, 0.02)], "pool": ["cultist", "centipede", "mantis"], "beasts": true},
	{"below": -1000, "name": "THE FIRE", "biome": 0, "gravity": 1.0, "rock": Color(0.12, 0.045, 0.03), "rim": Color(1.0, 0.32, 0.03),
		"fog": Color(0.15, 0.03, 0.006), "ambient": Color(0.85, 0.42, 0.26), "trip": [Color(0.7, 0.08, 0.0), Color(0.6, 0.3, 0.0)], "pool": ["cultist", "centipede", "skitter", "mantis"], "beasts": true},
]
func depth_zones() -> Array: return DEEP

# Places off the way down: [piece, platform number, which biome has it, lean in radians, upside down].
# A few steps lead out to each. They wear their biome for good: nothing up there reaches them.
const DEEP_SETS := [
	["fog_motel", -28, 0, 0.0, false], ["kick_shops", -88, 4, 0.05, false], ["hog_holdouts", -150, 4, -0.07, false],
	["basin", -235, 6, 0.0, false], ["jungle_b", -310, 6, 0.06, false], ["neon_hotel", -380, 6, -0.08, false],
	["vice_corner", -455, 6, 0.0, true], ["hog_tannery", -540, 6, 0.05, false], ["midnight_shrine", -645, 8, 0.0, false],
	["bayou_poopies", -715, 8, 0.0, false], ["hog_sidings", -770, 8, 0.05, false], ["hog_furnace", -860, 0, 0.0, false], ["hog_shrine", -940, 8, 0.0, false],
]
var deep: Node3D                 # moves with the descent (depths.gd shifts it under the platform 0 you left)
var deep_sets: Array = []        # {node, at, half, batch, zone, spots}

func _build_deep() -> void:
	deep = Node3D.new()
	add_child(deep)
	var overlays := {}
	var dress := Dress.new()
	dress.ready_for(self)
	for i in DEEP_SETS.size():
		var set_: Array = DEEP_SETS[i]
		var step: Dictionary = {}
		for other in depths.route:
			if other.get("set", -1) == i: step = other
		if step.is_empty():
			push_warning("no way out to %s" % set_[0])
			continue
		var zone: Dictionary = depths._zone_of(set_[1])
		var data: Dictionary = Plan.Spots.OF[set_[0]]
		var door: Array = data.doors[i % data.doors.size()]
		var half := 32.0
		for cut in Plan.Cuts.LIST:
			if cut.name == set_[0]: half = cut.half
		var out: Vector3 = step.side
		var holder := Node3D.new()
		deep.add_child(holder)
		# Turned so that a way in faces the steps.
		var facing := Vector3(door[3], 0, door[4])
		if set_[4]: facing = Vector3(0, 0, 1)
		var turn := facing.signed_angle_to(-out, Vector3.UP)
		var lean := Basis(out, set_[3])
		holder.basis = lean * Basis(Vector3.UP, turn)
		var gap := 26.0
		var edge := Vector3(door[0], door[1], door[2]) if not set_[4] else Vector3(0, 0.0, half - 1.5)
		var landing: Vector3 = step.at + out * (float(step.half) + gap) + Vector3(0, -3.0, 0)
		holder.position = landing - holder.basis * edge
		var piece: Node3D = load("res://dream/chunks/%s.scn" % set_[0]).instantiate()
		holder.add_child(piece)
		var stone_dark := matte(Color(zone.rock) * 1.9)
		if set_[4]:
			piece.rotation.x = PI
			piece.position.y = -2.6
			block(holder, Vector3(0, -1.3, 0), Vector3(half * 2.0, 2.6, half * 2.0), stone_dark, 1, 0.0, true)
		else: _root(holder, {"id": 900 + i, "piece": set_[0], "band": "deep", "half": half, "at": holder.position})
		if set_[2] > 0:
			if not overlays.has(set_[2]):
				var coat := ShaderMaterial.new()
				coat.shader = skin.material.shader
				for pair in [["photo", SkinWave.photo(set_[2])], ["photo_was", SkinWave.photo(set_[2])], ["kind", set_[2]], ["was", set_[2]], ["reach", 1000000.0], ["origin", Vector3.ZERO]]: coat.set_shader_parameter(pair[0], pair[1])
				if set_[2] == 6: coat.set_shader_parameter("wash", Vector4(0.62, 0.12, 1.0, 0.72))   # hell is purple before it is red
				overlays[set_[2]] = coat
			for look: GeometryInstance3D in holder.find_children("*", "GeometryInstance3D", true, false): look.material_overlay = overlays[set_[2]]
		if not set_[4]: dress.below(i, holder, half, data.spots)
		# The steps out to it, lit along their lips so they read in the dark.
		for k in 4:
			var t := (k + 0.5) / 4.0
			var at: Vector3 = (step.at + out * step.half).lerp(landing, t) + out.cross(Vector3.UP) * sin(k * 2.1 + i) * 1.4
			var wide := 3.6 - 0.4 * (k % 2)
			block(deep, at + Vector3(0, -0.4, 0), Vector3(wide, 0.8, wide), stone_dark, -1, atan2(out.x, out.z), true).set_meta("deep_set", i)
			var lip := decoration(deep, at + Vector3(0, 0.03, 0), box_mesh(Vector3(wide, 0.06, 0.16)), glow_of(zone.rim), atan2(out.x, out.z))
			lip.set_meta("deep_set", i)
		for k in 2:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(zone.rim).lightened(0.45)
			lamp.light_energy = 2.6
			lamp.omni_range = half * 1.7
			lamp.position = Vector3((k - 0.5) * half, 15.0, (0.5 - k) * half)
			holder.add_child(lamp)
		var spots: Array = data.spots.map(func(s): return holder.transform * Vector3(s[0], s[1], s[2])) if not set_[4] else [holder.position + Vector3(0, 0.3, 0)]
		deep_sets.append({"node": holder, "at": holder.position, "half": half, "batch": step.batch, "zone": zone, "spots": spots, "woken": -1000.0})
	dress.free()
	_show_deep()

func deep_blocked(at: Vector3) -> bool:
	return deep_sets.any(func(s): return absf(at.y - s.at.y) < 62.0 and Vector2(at.x - s.at.x, at.z - s.at.z).length() < s.half * 1.42 + 34.0)

func _show_deep() -> void:
	if deep.position != depths.shift: deep.position = depths.shift
	var eye: float = game.camera.global_position.y if is_instance_valid(game.camera) else 0.0
	var shown: Array = deep_sets.map(func(s): return s.batch < depths.unlocked and depths.opened and absf(eye - s.at.y) < 330.0)
	for i in deep_sets.size():
		if deep_sets[i].node.visible != shown[i]: _show_node(deep_sets[i].node, shown[i])
	for child in deep.get_children():
		if child.has_meta("deep_set") and child.visible != shown[child.get_meta("deep_set")]: _show_node(child, shown[child.get_meta("deep_set")])

# What cannot be seen cannot be stood on either, or a fall would end on nothing.
func _show_node(node: Node3D, on: bool) -> void:
	node.visible = on
	node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# ---------------------------------------------------------------- the air

# fog, ambient, zenith, band, cloud, ribbon, sun, sun strength, light, by height. Between two it is both.
const AIR := [
	[60.0, "262048", "9088a8", "0e0f2c", "5a2f58", "2f2a52", "6a3a6a", "ffc48c", 0.75, 1.4],
	[150.0, "7a5a80", "bba6b4", "2b2a66", "e8875e", "8a5a86", "e86a5a", "ffc08c", 1.15, 1.5],
	[340.0, "6fa39a", "b4beae", "1d5570", "f0c070", "a8c4b0", "8ad05a", "ffe4a8", 1.4, 1.5],
	[620.0, "3a2468", "a08cc8", "140c3a", "d0389a", "5a3488", "28d8d8", "ff9ad8", 1.0, 1.45],
	[880.0, "7c86b0", "b4b4cc", "36407a", "b0a8dc", "98a0c8", "c4bcf0", "e4e2ff", 1.0, 1.5],
	[1060.0, "f0c4b4", "ece0da", "5aa4e0", "ffd8a4", "fff0e4", "ffb8d8", "fff0cc", 1.4, 1.7],
	[1230.0, "3a2c68", "a89cd0", "0e0a30", "7a48b8", "3c2c70", "4ce0ff", "e4d8ff", 1.0, 1.4],
	[1400.0, "0c0820", "9a94c4", "030208", "3a1a70", "140c30", "ff58c8", "e0e4ff", 1.0, 1.4],
]
var _palette: Array = []

func _air_here(y: float) -> Array:
	if _palette.is_empty():
		for row in AIR: _palette.append(row.map(func(v): return Lotus.real(v, 0.22) if v is String else v))
	var i := 0
	while i < _palette.size() - 2 and y > _palette[i + 1][0]: i += 1
	var a: Array = _palette[i]
	var b: Array = _palette[i + 1]
	var f := smoothstep(float(a[0]), float(b[0]), y)
	var out: Array = []
	for k in a.size(): out.append((a[k] as Color).lerp(b[k], f) if a[k] is Color else lerpf(a[k], b[k], f))
	return out

func air_data(shown: int) -> Dictionary:
	if shown != Biomes.PLAIN or on_moon:
		if not airs.has(shown): airs[shown] = Biomes.DATA[shown].merged(LIGHT.get(shown, {}), true)
		return airs[shown]
	var here := _air_here(game.camera.global_position.y)
	# A slow day, seven minutes long: it never gets properly dark, because it was never properly light.
	var day := 0.5 + 0.5 * sin(fposmod(Time.get_unix_time_from_system(), 420.0) / 420.0 * TAU)
	var dim := lerpf(0.7, 1.0, day)
	var fog: Color = here[1] * dim
	return {"name": "", "fog": Color(fog.r, fog.g, fog.b), "ambient": here[2] * lerpf(0.95, 1.15, day), "sun": here[7], "sun_energy": here[8] * lerpf(0.6, 1.15, day), "energy": here[9],
		"sky": {"zenith": here[3] * dim, "band": here[4] * dim, "cloud": here[5] * dim, "haze": here[1] * dim, "ribbon": here[6] * 0.4},
		"trip": [here[6] * 0.55, here[4] * 0.6], "grade": [0.88, 1.08, 1.02]}

func vivid_at(eye: Vector3, earned: bool) -> float:
	return 1.0 if earned else clampf(0.45 + eye.y / 2400.0, 0.4, 1.0)

func region_name() -> String:
	if on_moon: return "THE MOON"
	var at: Vector3 = game.player.position if is_instance_valid(game.player) else home
	var layer = layer_at(at)
	if layer: return layer.region_name(at)
	for island in plan.islands:
		if island.piece == "#lotus" and absf(at.y - island.at.y - 12.0) < 45.0 and Vector2(at.x - island.at.x, at.z - island.at.z).length() < Plan.WIDE: return Lotus.title(island.look)
	return String(Plan.band_at(at.y).title)

# ---------------------------------------------------------------- change

# You change worlds every other jump, so no world may leave you short of the next step.
func _apply_rules() -> void:
	super._apply_rules()
	if on_moon or not applied.is_empty(): return
	var enough := sqrt(float(Biomes.DATA[biome].gravity))
	game.arena_jump = maxf(game.arena_jump, base_info.jump * enough)
	game.arena_air_jump = maxf(game.arena_air_jump, base_info.air_jump * enough)

func enter(next: int) -> void:
	if next == biome: return
	super.enter(next)
	if skin.kind != next:
		changed_from = game.player.global_position if is_instance_valid(game.player) else home
		skin.change(next, changed_from)
		bloom.change(next, changed_from)
		weave.turn(next)
		kit.turned(LEAVES[next])

# The light of each, where this world's is its own: every one has a warm side and a cold side, so that what
# stands in it has a shape.
var airs := {}
const LIGHT := {
	1: {"fog": Color(0.205, 0.225, 0.185), "ambient": Color(0.46, 0.54, 0.50), "sun": Color(1.0, 0.86, 0.55), "sun_energy": 1.7, "tint": Color(1.0, 1.02, 0.94),
		"sky": {"zenith": Color(0.06, 0.12, 0.14), "band": Color(0.55, 0.50, 0.28), "cloud": Color(0.24, 0.28, 0.23), "haze": Color(0.24, 0.26, 0.20), "ribbon": Color(0.20, 0.26, 0.10)}},
	2: {"fog": Color(0.045, 0.040, 0.085), "ambient": Color(0.40, 0.38, 0.62), "sun": Color(1.0, 0.50, 0.68), "sun_energy": 1.2, "tint": Color(1.0, 0.95, 1.04),
		"sky": {"zenith": Color(0.010, 0.010, 0.030), "band": Color(0.16, 0.055, 0.20), "cloud": Color(0.045, 0.035, 0.085), "haze": Color(0.055, 0.040, 0.095), "ribbon": Color(0.10, 0.32, 0.55)}},
	3: {"fog": Color(0.13, 0.155, 0.17), "ambient": Color(0.50, 0.56, 0.60), "sun": Color(1.0, 0.90, 0.78), "sun_energy": 1.25, "tint": Color(0.98, 1.0, 1.0),
		"sky": {"zenith": Color(0.030, 0.045, 0.060), "band": Color(0.36, 0.40, 0.40), "cloud": Color(0.10, 0.125, 0.14), "haze": Color(0.17, 0.20, 0.21), "ribbon": Color(0.05, 0.42, 0.40)}},
	4: {"ambient": Color(0.36, 0.44, 0.54), "sun": Color(1.0, 0.74, 0.46), "sun_energy": 0.95, "grade": [0.92, 1.10, 1.0]},
	6: {"fog": Color(0.105, 0.085, 0.110), "ambient": Color(0.44, 0.42, 0.56), "sun": Color(1.0, 0.76, 0.52), "sun_energy": 1.45, "tint": Color(1.0, 0.98, 1.0), "grade": [1.05, 1.10, 1.02],
		"sky": {"zenith": Color(0.030, 0.030, 0.070), "band": Color(0.62, 0.34, 0.26), "cloud": Color(0.17, 0.10, 0.16), "haze": Color(0.20, 0.12, 0.14), "ribbon": Color(0.16, 0.44, 0.40)}},
	7: {"trip": [Color(0.05, 0.20, 0.32), Color(0.30, 0.16, 0.06)], "fog": Color(0.040, 0.050, 0.085), "ambient": Color(0.42, 0.46, 0.60), "sun": Color(1.0, 0.70, 0.42), "sun_energy": 1.15, "tint": Color(1.0, 1.0, 1.05), "grade": [1.05, 1.12, 1.0],
		"sky": {"zenith": Color(0.010, 0.014, 0.040), "band": Color(0.30, 0.16, 0.11), "cloud": Color(0.050, 0.050, 0.080), "haze": Color(0.075, 0.065, 0.085), "ribbon": Color(0.05, 0.22, 0.36)}},
	8: {"fog": Color(0.110, 0.095, 0.090), "trip": [Color(0.30, 0.10, 0.04), Color(0.10, 0.10, 0.11)], "ambient": Color(0.38, 0.41, 0.47), "sun": Color(1.0, 0.56, 0.30), "sun_energy": 1.5, "tint": Color(1.0, 0.96, 0.94), "grade": [0.95, 1.14, 1.0],
		"sky": {"zenith": Color(0.035, 0.028, 0.030), "band": Color(0.44, 0.17, 0.08), "cloud": Color(0.080, 0.078, 0.082), "haze": Color(0.16, 0.095, 0.075), "ribbon": Color(0.42, 0.10, 0.04)}},
}

# What people turn into. Slots by name; colours are packed.
const FOLK := {
	1: {"skin": "5c7a3a", "hair": "2f5a1c", "hair2": "8fae2f", "suit": "3c3a1c", "trim": "9ab03a", "eye": "ffd23c", "ears": 4, "tail": 3, "horns": 4, "markings": 11},
	2: {"skin": "e070d0", "hair": "28f0e0", "hair2": "ff40c0", "suit": "1c1030", "trim": "40ff90", "eye": "ffff50", "ears": 1, "tail": 4, "horns": 0, "markings": 14},
	3: {"skin": "8fa8a4", "hair": "f0f8f4", "hair2": "ff1048", "suit": "303c3a", "trim": "30ffd8", "eye": "ff1048", "ears": 0, "tail": 0, "horns": 5, "markings": 10},
	4: {"skin": "7c98b4", "hair": "24405c", "hair2": "4c80a8", "suit": "202c38", "trim": "e8c030", "eye": "b0e0ff", "ears": 5, "tail": 0, "horns": 0, "markings": 5},
	5: {"skin": "d8e8f8", "hair": "ffffff", "hair2": "a8d8ff", "suit": "8ca8c4", "trim": "ffffff", "eye": "50c0ff", "ears": 6, "tail": 5, "horns": 0, "markings": 6},
	6: {"skin": "b050e0", "hair": "50ff90", "hair2": "ff9030", "suit": "60208c", "trim": "ffd030", "eye": "ffffff", "ears": 4, "tail": 4, "horns": 1, "markings": 3},
	7: {"skin": "ffd840", "hair": "2060ff", "hair2": "ff3040", "suit": "d02030", "trim": "20c060", "eye": "101020", "ears": 0, "tail": 0, "horns": 0, "markings": 9},
	8: {"skin": "80706c", "hair": "180c0c", "hair2": "700c10", "suit": "241414", "trim": "8c1010", "eye": "ff2010", "ears": 2, "tail": 4, "horns": 3, "markings": 3},
}

func dressed(look: Array, kind: int) -> Array:
	var out := Fighter.clean(look)
	if not FOLK.has(kind): return out
	var wear: Dictionary = FOLK[kind]
	for pair in [["skin", "custom_skin"], ["hair", "custom_hair"], ["hair2", "custom_hair2"], ["suit", "custom_suit"], ["trim", "custom_trim"], ["eye", "custom_eye"], ["suit", "custom_top"], ["trim", "custom_bottom"]]:
		out[Fighter.KEYS.find(pair[1])] = Fighter.pack_colour(Color(wear[pair[0]]))
	for key in ["ears", "tail", "horns", "markings"]: out[Fighter.KEYS.find(key)] = wear[key]
	return out

# Nothing is drawn from further off than you could make it out: a chair from forty metres, a wall from six hundred.
func thin(node: Node, most := 700.0) -> void:
	if node is MeshInstance3D and node.mesh and node.visibility_range_end == 0.0:
		var size: Vector3 = node.mesh.get_aabb().size * node.scale
		node.visibility_range_end = clampf(maxf(size.x, maxf(size.y, size.z)) * 42.0, 38.0, most)
	for child in node.get_children(): thin(child, most)

# Everything solid under a node takes the coat; flames, glass and glowing things do not.
func wear(node: Node) -> void:
	if node is MeshInstance3D and node.material_override is BaseMaterial3D and node.material_override.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED: skin.nodes.append(node)
	for child in node.get_children(): wear(child)

# The leaves that were here already turn with it.
const LEAVES := [Vector4(1, 1, 1, 0), Vector4(0.10, 0.17, 0.05, 0.5), Vector4(0.05, 0.05, 0.11, 0.80), Vector4(0.20, 0.24, 0.24, 0.85), Vector4(0.06, 0.09, 0.07, 0.6), Vector4(0.62, 0.68, 0.74, 0.88), Vector4(0.33, 0.15, 0.075, 0.88), Vector4(0.045, 0.10, 0.12, 0.85), Vector4(0.075, 0.055, 0.050, 0.95)]

# Which biome a creature standing there wears: the new one once the wave has been past it.
func coat_at(at: Vector3) -> int:
	return skin.kind if skin.reached(at, changed_from) else skin.was

# The biome's own coat, for something that moves and cannot wait for the wave.
func coat_of(kind: int) -> Material:
	if kind <= 0: return null
	return _shared(["coat", kind], func():
		var made := ShaderMaterial.new()
		made.shader = skin.material.shader
		for pair in [["photo", SkinWave.photo(kind)], ["photo_was", SkinWave.photo(kind)], ["kind", kind], ["was", kind], ["reach", 1000000.0], ["origin", Vector3.ZERO]]: made.set_shader_parameter(pair[0], pair[1])
		return made)

# One person at a time, nearest the wave first; and you, in the mirror of the third person camera.
func _change_people() -> void:
	var kind: int = skin.kind
	var eye: Vector3 = game.player.global_position
	# It starts where you stand, so with you.
	if self_biome != kind and is_instance_valid(game.tp_body):
		self_biome = kind
		for child in game.tp_body.get_children(): child.queue_free()
		var figure := Node3D.new()
		figure.name = "Figure"
		game.tp_body.add_child(figure)
		var look := dressed(game.settings.match_look(), kind)
		game.tp_parts = Fighter.build(figure, look, game.mp.material(game.mp.color_of(game.mp.me()), Fighter.emission_of(look)), game.settings.adult_detail)
		return
	# The beasts first: what you are looking at is what will bite you.
	for beast in beasts:
		if not is_instance_valid(beast) or not beast.alive or beast.biome == kind or beast.global_position.distance_to(eye) > 120.0 or not skin.reached(beast.global_position, changed_from): continue
		beast.turn(kind, coat_of(kind))
		return
	for person in folk.people:
		if person.has_meta("beast") and int(person.get_meta("biome")) != kind and skin.reached(person.global_position, changed_from):
			# Whoever it was is themselves again.
			var was = person.get_meta("beast")
			person.remove_meta("beast")
			if is_instance_valid(was):
				beasts.erase(was)
				was.queue_free()
			folk.converted.erase(person.number)
			person.alive = true
			person.visible = true
			person.collision_layer = Civilians.LAYER
		if int(person.get_meta("biome")) == kind or not person.alive or person.global_position.distance_to(eye) > 85.0 or not skin.reached(person.global_position, changed_from): continue
		person.set_meta("biome", kind)
		var forms: Dictionary = Beast.FORMS.get(kind, {})
		if forms.has("folk") and person.number % int(forms["one in"]) == 0:
			# Not dressed as one: one.
			var near: Array = folk.people.filter(func(p): return p.global_position.distance_to(person.global_position) < 40.0).map(func(p): return p.global_position)
			_beast(forms.folk, person.global_position, near, 34.0)
			beasts[-1].biome = kind
			beasts[-1].turn(kind, coat_of(kind))
			person.set_meta("beast", beasts[-1])
			folk.infect(person)
			return
		var look := dressed(person.get_meta("costume" if kind > 0 else "look"), kind)
		var old: Node3D = person.parts.gun
		while old.get_parent() != person: old = old.get_parent()
		var rig := Node3D.new()
		person.add_child(rig)
		person.remove_child(old)
		old.queue_free()
		person.pocket_prop = null
		# Cloth, not neon: what trims a costume is lit by the day like the rest of it.
		var shine := Fighter.glow_of(look).lerp(Color(FOLK[kind].trim) if FOLK.has(kind) else Fighter.glow_of(look), 0.7)
		shine = Color.from_hsv(shine.h, shine.s * 0.7, shine.v * 0.62)
		person.parts = Fighter.build(rig, look, Builder.create_material(shine, 0.1, 0.75, shine, 0.04))
		person.parts.gun.visible = false
		person.state = {"hold_expression": true}
		for mesh: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false): mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return

# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	super._process(delta)
	if game == null or not is_instance_valid(game.player): return
	skin.update(delta)
	bloom.update()
	_tint_clouds(delta)
	roads.update(delta, game)
	visions.update(delta)
	if game.player.global_position.y < 300.0 and Engine.get_process_frames() % 10 == 0: _show_deep()
	if game.game_state == "playing": _wildlife(delta)

func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.player): return
	tick += 1
	var player: CharacterBody3D = game.player
	if tick % 15 == 0:
		var now_near: Array = movers.filter(func(m): return m.at.distance_squared_to(player.global_position) < NEAR * NEAR)
		for m in near_movers:
			if (m.gone > 0.0 or m.stood > 0.0) and not now_near.has(m):
				# You left while it was falling: it is back before you are.
				m.gone = 0.0
				m.stood = 0.0
				m.shape.disabled = false
				m.look.visible = true
				m.look.position = Vector3.ZERO
		near_movers = now_near
	if tick % 6 == 0: _change_people()
	_move(delta, player)
	if game.game_state != "playing": return
	if more: more.update(player)
	if haul: haul.update(delta, player)           # moves the portals that move: before anyone goes through one
	if outer: outer.update(delta, player)
	gates.update(delta, player)
	play.update(delta, player)
	weave.update(delta, player)
	folds.update(delta, player)
	orbit.update(delta, player)
	foes.update(delta, player)
	if tick % 20 == 0:
		weave.wake()
		ruins.wake(player.global_position)
	if not pull.is_empty():
		_pulled(delta, player)
		return
	if falling_in: _fall_in(player)
	else:
		_lifted(delta, player)
		_ride(delta, player)
		moves.update(delta, player)
		if player.global_position.y > Plan.WALL_FROM - 100.0 and not on_moon: player.velocity.y = minf(player.velocity.y, FASTEST_UP)
	if on_moon: left_moon = true
	elif player.global_position.y < Plan.SPACE_FROM + 100.0 or (player.is_on_floor() and player.global_position.y < Plan.SPACE_LINE): left_moon = false
	if player.global_position.y > Plan.SPACE_LINE and not on_moon and not falling_in and not left_moon and not (outer and outer.out_there(player.global_position)): _take(player)

func _move(delta: float, player: CharacterBody3D) -> void:
	var now := fmod(Time.get_unix_time_from_system(), 10000.0)
	var under: Object = null
	if player.is_on_floor():
		for i in player.get_slide_collision_count():
			if player.get_slide_collision(i).get_normal().y > 0.6: under = player.get_slide_collision(i).get_collider()
	for m in near_movers:
		var body: AnimatableBody3D = m.body
		match m.kind:
			"mover": body.position = m.at + m.side * sin(now * 0.9 + m.phase * TAU) * 1.9
			"spin": body.rotation.y = m.turn + now * 0.7 * (1.0 if m.phase > 0.5 else -1.0)
			"phase":
				var u := fposmod(now + m.phase * (PHASE.x + PHASE.y), PHASE.x + PHASE.y)
				var there := u < PHASE.x
				if m.shape.disabled == there: m.shape.disabled = not there
				# It thins before it goes, and shows where it will be.
				m.look.scale = Vector3.ONE * (1.0 if u < PHASE.x - 0.8 else (0.86 + 0.06 * sin(now * 30.0) if there else 0.3))
			"crumble":
				if m.gone > 0.0:
					m.gone -= delta
					if m.gone <= 0.0:
						m.shape.disabled = false
						m.look.visible = true
						m.look.position = Vector3.ZERO
						m.stood = 0.0
					elif m.gone > 3.2: m.look.position.y -= delta * (4.2 - m.gone) * 22.0
					else: m.look.visible = false
				elif under == body or m.stood > 0.0:
					m.stood += delta
					m.look.position = Vector3(sin(now * 60.0), 0, cos(now * 53.0)) * 0.05
					if m.stood > 0.75:
						m.gone = 4.2
						m.shape.disabled = true

func _lifted(delta: float, player: CharacterBody3D) -> void:
	if not orbit.flight.is_empty(): return      # thrown: nothing takes you on the way
	var at := player.global_position
	for lift in lifts:
		if at.y < lift.foot.y - 1.0 or at.y > lift.top or Vector2(at.x - lift.foot.x, at.z - lift.foot.z).length_squared() > 5.8: continue
		player.velocity.y = move_toward(player.velocity.y, LIFT_SPEED, delta * 70.0)
		game.jumps_used = 1       # it gives your jump back
		return

# Riding a rail: step or fall onto it, jump to leave.
func _ride(delta: float, player: CharacterBody3D) -> void:
	grind_wait = maxf(0.0, grind_wait - delta)
	if grind < 0:
		if grind_wait > 0.0 or game.grapple_attached: return
		var feet := player.global_position
		for i in plan.grinds.size():
			var points: PackedVector3Array = plan.grinds[i]
			if not AABB(points[0], Vector3.ZERO).expand(points[-1]).expand(points[20]).expand(points[40]).grow(12.0).has_point(feet): continue
			for k in range(0, points.size() - 1):
				var near := Geometry3D.get_closest_point_to_segment(feet, points[k], points[k + 1])
				if near.distance_to(feet) < 1.15 and k < points.size() - 3:
					grind = i
					grind_s = k + points[k].distance_to(near) / points[k].distance_to(points[k + 1])
					grind_way = 1.0
					game._play_cue("grapple_attach")
					return
		return
	var points: PackedVector3Array = plan.grinds[grind]
	if Input.is_action_just_pressed("jump") or game.grapple_attached or grind_s >= points.size() - 1.05:
		var way := (points[mini(int(grind_s) + 1, points.size() - 1)] - points[int(grind_s)]).normalized()
		player.velocity = way * 20.0 + Vector3.UP * 9.0
		game.jumps_used = 1
		grind = -1
		grind_wait = 0.8
		return
	var k := int(grind_s)
	grind_s += grind_way * delta * 27.0 / points[k].distance_to(points[k + 1])
	k = mini(int(grind_s), points.size() - 2)
	var to := points[k].lerp(points[k + 1], clampf(grind_s - k, 0.0, 1.0)) + Vector3.UP * 0.2
	player.velocity = (to - player.global_position) / maxf(delta, 0.001) * 0.5
	player.global_position = to

# ---------------------------------------------------------------- up and down

# Over the line, the moon has you: out from under it, round its edge and onto the part above you.
func _take(player: CharacterBody3D) -> void:
	var from := player.global_position
	var out := Vector3(from.x - moon.x, 0, from.z - moon.z)
	var far := out.length()
	out = out.normalized() if far > 1.0 else Vector3.RIGHT
	var land := Moon.on(moon, out.x * 95.0, out.z * 95.0, 2.0)
	pull = [from, Vector3(moon.x, moon.y - 120.0, moon.z) + out * maxf(far, 190.0), Vector3(moon.x, moon.y + 55.0, moon.z) + out * 190.0, land]
	pull_t = 0.0
	if game.grapple_attached: game._release_grapple(false)
	game._narrate("IT WAS ALWAYS GOING TO BE THE MOON", 3.5, 3)

func _pulled(delta: float, player: CharacterBody3D) -> void:
	pull_t = minf(1.0, pull_t + delta / PULL_TIME)
	var t := smoothstep(0.0, 1.0, pull_t) * 0.6 + pull_t * 0.4
	var to: Vector3 = pull[0].bezier_interpolate(pull[1], pull[2], pull[3], t)
	player.velocity = Vector3.ZERO
	player.global_position = to
	peak = to.y
	if pull_t >= 1.0:
		pull = []
		player.velocity = Vector3(0, -3, 0)

func drop_point(_usual: Vector3) -> Vector3:
	shaft = plan.shafts[randi() % plan.shafts.size()]
	falling_in = true
	grind = -1
	pull = []
	had_hook = game.grapple_unlocked
	had_portal = game.has_portal
	if game.grapple_attached: game._release_grapple(false)
	game.grapple_unlocked = false
	game.portals.clear_all()
	game.has_portal = false
	return Vector3(shaft.x, DROP_FROM, shaft.y)

func _hands_back() -> void:
	if game == null or not had_drop(): return
	game.grapple_unlocked = had_hook
	game.has_portal = had_portal
	shaft = Vector2.ZERO           # given back once: what you find later is yours

func had_drop() -> bool:
	return shaft != Vector2.ZERO

func _fall_in(player: CharacterBody3D) -> void:
	player.velocity.y = minf(player.velocity.y, -6.0)
	game.jumps_used = 3            # no second jump, and no glide
	# You can lean, but the way down is only so wide.
	var off := Vector2(player.global_position.x, player.global_position.z) - shaft
	if off.length() > 7.0:
		off = off.normalized() * 7.0
		player.global_position.x = shaft.x + off.x
		player.global_position.z = shaft.y + off.y
	if player.global_position.y < LOW:
		falling_in = false
		_hands_back()
		game.jumps_used = 1
		game._narrate("YOUR HANDS WORK AGAIN", 1.6, 1)

# A step a little further up whichever way you are on, for visions.gd.
func further_on(at: Vector3) -> Vector3:
	for i in steps_at.size():
		if steps_at[i][0].distance_squared_to(at) > 12.0: continue
		var j: int = i + 7
		if j >= steps_at.size() or steps_at[j][1] != steps_at[i][1]: return Vector3.INF
		var step: Dictionary = plan.routes[steps_at[j][1]].steps[steps_at[j][2]]
		return step.at if step.kind in ["hop", "ledge", "rest", "biome"] and step.at.distance_to(at) > 16.0 else Vector3.INF
	return Vector3.INF
