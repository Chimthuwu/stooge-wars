extends Node3D
# The ground, walls and floors of an arena, made of real materials (see docs/surface/README.md).
#
# Attached by sky/air.gd one frame after an arena is built, like the horizon. It walks the map's own
# meshes and gives each plain-coloured or plainly textured material a texture set from art/surface/
# (Poly Haven, CC0) for its floors and another for its walls, chosen by the map's profile
# (surface/profiles.gd) and projected in world space at the set's real size, with the place's own
# weathering on top. It only swaps materials on the mesh instances (surface overrides), so nothing
# shared is changed, no collision or navigation is touched, and the next build starts clean.
# Decals (surface/decals.gd) are added once the materials are in. While a Zombie Apocalypse or an
# Invasion runs, every surface material takes that mode's variant (decay / alien), faded in and out.

const TextureFactory := preload("res://texture_factory.gd")
const Sets := preload("res://surface/sets.gd")
const Profiles := preload("res://surface/profiles.gd")
const Decals := preload("res://surface/decals.gd")
const SHADER := preload("res://surface/surface.gdshader")
const ExtraLevels := preload("res://extra_levels.gd")

# Nodes the pass never goes into: the far world, its own decals, the modes' dressings.
const SKIP_NAMES := ["Horizon", "Surfaces", "ZombieDressing", "Dressing", "Watchers"]
const MIN_SIZE := 1.2
# The city kit's own shaders take photographed sets too (vault/city_ground, city_wall, midnight_land):
# slot -> set, by default, and a map's profile may name others under "binds".
const BINDS := {
	"res://vault/city_ground.gdshader": {"asph": "asphalt_02", "pave": "concrete_pavement", "cast": "concrete_floor_worn_001"},
	"res://vault/city_wall.gdshader": {"render": "concrete_slab_wall", "brick": "factory_brick", "sheet": "corrugated_iron_02"},
	"res://vault/midnight_land.gdshader": {"litter": "forest_leaves_02", "rock": "rock_face"},
}       # a piece smaller than this each way is a prop and keeps its look

static var _textures := {}
static var _means := {}

var game
var map := -1
var profile: Dictionary
var made := {}              # source material -> converted material, or null when it is left alone
var mats: Array = []        # every material made here, for the modes' variants
var by_key := {}
var shared: Array = []      # the map's own shaders that know the modes too (the city shader), reset on leaving
var _knows := {}            # shader -> whether it has the decay / alien uniforms
var decay := 0.0
var alien := 0.0
var passes := 0
var clock := 0.0
var stats := {"meshes": 0, "dressed": 0, "materials": 0, "skipped": {}}
var decals: Node3D
var forced := Vector2(-1, -1)   # tools/surface_check.gd: the modes' variants without running a mode

static func has_profile(choice: int) -> bool:
	return Profiles.MAPS.has(choice)

# Called once the map's root is built. Safe to call twice: the second does nothing.
static func attach(owner_game, root: Node3D, choice: int):
	if not is_instance_valid(root) or not Profiles.MAPS.has(choice) or root.get_node_or_null("Surfaces"):
		return null
	if OS.get_environment("SURFACE_OFF") == "1":
		return null   # diagnostics: the maps as their builders left them
	var made_node = new()
	made_node.name = "Surfaces"
	made_node.game = owner_game
	made_node.map = choice
	made_node.profile = Profiles.of(choice)
	root.add_child(made_node)
	return made_node

func _ready() -> void:
	match OS.get_environment("SURFACE_MODE"):   # diagnostics: tools/surface_shot.gd pictures of the variants
		"zombie": forced = Vector2(1, 0)
		"invasion": forced = Vector2(0, 1)
	var started := Time.get_ticks_usec()
	dress_now()
	decals = Decals.build(self, get_parent(), map, profile)
	print("SURFACES map=%d meshes=%d dressed=%d materials=%d decals=%d in %.0f ms" % [map, stats.meshes, stats.dressed, mats.size(),
		decals.get_meta("count", 0) if decals else 0, (Time.get_ticks_usec() - started) / 1000.0])

# Some maps keep building for a moment after they are attached (runtime districts, movers), so the pass
# looks again a few times; a piece already looked at is skipped.
func _process(delta: float) -> void:
	clock += delta
	if passes < 3 and clock > [0.0, 1.5, 5.0][passes]:
		passes += 1
		dress_now()
	var want_decay := 1.0 if game != null and game.get("zombie") != null and game.zombie.active else 0.0
	var want_alien := 1.0 if game != null and game.get("invasion") != null and game.invasion.active else 0.0
	if forced.x >= 0.0:
		want_decay = forced.x
		want_alien = forced.y
	if not is_equal_approx(decay, want_decay) or not is_equal_approx(alien, want_alien):
		decay = move_toward(decay, want_decay, delta * 0.5)
		alien = move_toward(alien, want_alien, delta * 0.5)
		for m: ShaderMaterial in mats + shared:
			m.set_shader_parameter("decay", decay)
			m.set_shader_parameter("alien", alien)
		if decals:
			decals.call("set_mode", decay, alien)

func dress_now() -> int:
	var root := get_parent()
	var count := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.has_meta("surface_seen"):
			continue
		mi.set_meta("surface_seen", true)
		stats.meshes += 1
		_note_shared(mi)
		if _eligible(mi, root):
			var n := _dress(mi)
			if n > 0:
				stats.dressed += 1
				count += n
	return count

# The city shader is shared between builds (arena_art.gd caches it), so whatever the modes set on it is
# put back when this map goes.
func _exit_tree() -> void:
	for m: ShaderMaterial in shared:
		m.set_shader_parameter("decay", 0.0)
		m.set_shader_parameter("alien", 0.0)

func _note_shared(mi: MeshInstance3D) -> void:
	var list: Array = [mi.material_override]
	if mi.mesh:
		for k in mi.mesh.get_surface_count():
			list.append(mi.get_surface_override_material(k))
			list.append(mi.mesh.surface_get_material(k))
	for m in list:
		var sm := m as ShaderMaterial
		if sm == null or sm.shader == null or sm.shader == SHADER or sm in shared:
			continue
		var path := sm.shader.resource_path
		if BINDS.has(path) and sm.get_meta("surface_bound", -1) != map:
			sm.set_meta("surface_bound", map)
			var slots: Dictionary = BINDS[path].duplicate()
			slots.merge(profile.get("binds", {}).get(path.get_file(), {}), true)
			for slot in slots:
				_bind(sm, slot, slots[slot])
			sm.set_shader_parameter("sets_bound", true)
			stats.bound = stats.get("bound", 0) + 1
		if not _knows.has(sm.shader):
			var has := false
			for u in sm.shader.get_shader_uniform_list():
				if u.name == "decay":
					has = true
			_knows[sm.shader] = has
		if _knows[sm.shader]:
			shared.append(sm)

func _eligible(mi: MeshInstance3D, root: Node) -> bool:
	if mi.mesh == null or not mi.is_visible_in_tree():
		return false
	var size := mi.get_aabb().size * mi.global_basis.get_scale().abs()
	if maxf(size.x, maxf(size.y, size.z)) < MIN_SIZE:
		return false
	var at: Node = mi.get_parent()
	while at != null and at != root:
		if at.name in SKIP_NAMES:
			return false
		if at is CollisionObject3D and not (at is StaticBody3D or at is AnimatableBody3D):
			return false   # fighters, vehicles, pickups, creatures
		if at is VehicleBody3D or at is Skeleton3D:
			return false
		at = at.get_parent()
	return true

func _dress(mi: MeshInstance3D) -> int:
	var count := 0
	var bottom := mi.get_aabb().position.y * mi.global_basis.get_scale().y + mi.global_position.y
	if mi.material_override != null:
		var m := _convert(mi.material_override)
		if m:
			mi.material_override = m
			count += 1
	else:
		for s in mi.mesh.get_surface_count():
			var src := mi.get_surface_override_material(s)
			if src == null:
				src = mi.mesh.surface_get_material(s)
			var m := _convert(src)
			if m:
				mi.set_surface_override_material(s, m)
				count += 1
	if count > 0:
		mi.set_instance_shader_parameter("foot_y", bottom)
	return count

func _skip(why: String) -> ShaderMaterial:
	stats.skipped[why] = stats.skipped.get(why, 0) + 1
	return null

func _convert(src: Material) -> ShaderMaterial:
	if src == null:
		return null
	var id := src.get_instance_id()
	if made.has(id):
		return made[id]
	var result := _make_for(src)
	made[id] = result
	return result

func _make_for(src: Material) -> ShaderMaterial:
	var s := src as StandardMaterial3D
	if s == null:
		return _skip("not standard")
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or s.albedo_color.a < 0.99:
		return _skip("transparent")
	if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return _skip("unshaded")
	if s.emission_enabled and s.emission_energy_multiplier * s.emission.get_luminance() > 0.12:
		return _skip("lit")
	if s.next_pass != null or s.detail_enabled:
		return _skip("layered")
	var families: Dictionary = profile.get("families", {})
	var rule: Dictionary
	var keep: Texture2D = null
	var tint := s.albedo_color
	var tex := s.albedo_texture
	if tex != null:
		var file := tex.resource_path.get_file()
		var kind := _generated_kind(tex, s)
		if kind != "":
			if kind in ["hazard", "q_lava", "q_crate"]:
				return _skip("hazard")   # the stripes are there to be read
			var fam := _family(s, kind)
			if not families.has(fam):
				return _skip("family " + fam)
			rule = families[fam]
			tint = _times(tint, _mean_of(tex))
		elif file != "" and profile.get("files", {}).has(file):
			rule = profile.files[file]
			if rule.get("keep", false):
				keep = tex
			else:
				tint = _times(tint, _mean_of(tex))
		elif file == "" and profile.get("any_generated", false):
			# A map's own generated pattern (the quarry's ground): its colour stays, the set replaces the pattern.
			var fam := "vcol" if s.vertex_color_use_as_albedo and families.has("vcol") else _family(s, "")
			if not families.has(fam):
				return _skip("family " + fam)
			rule = families[fam]
			tint = _times(tint, _mean_of(tex))
		elif file != "" and profile.get("keep_textured", false) and families.has("keep") and _surface_like(s):
			rule = families["keep"]
			keep = tex
		else:
			return _skip("texture " + (file if file != "" else "generated"))
	else:
		var fam := "vcol" if s.vertex_color_use_as_albedo and families.has("vcol") else _family(s, "")
		if not families.has(fam):
			return _skip("family " + fam)
		rule = families[fam]
	if OS.get_environment("SURFACE_DEBUG") != "":
		print("SURF %s kind=%s tex=%s src=%s tint=%s metal=%.2f rough=%.2f -> %s/%s" % [_family(s, _generated_kind(tex, s) if tex else ""),
			_generated_kind(tex, s) if tex else "-", tex.resource_path.get_file() if tex else "-", s.albedo_color, tint, s.metallic, s.roughness, rule.get("floor"), rule.get("wall")])
	return _material(rule, tint, s, keep)

# Photographed surfaces kept as they are only when they are opaque, plainly lit sheets.
func _surface_like(s: StandardMaterial3D) -> bool:
	return not s.emission_enabled and s.albedo_color.a >= 0.99

func _generated_kind(tex: Texture2D, s: StandardMaterial3D) -> String:
	for kind in TextureFactory.surfaces:
		if TextureFactory.surfaces[kind].albedo == tex:
			return kind
	for kind in TextureFactory.quake_surfaces:
		if TextureFactory.quake_surfaces[kind] == tex:
			return "q_" + kind
	for key in ExtraLevels._yard_materials:
		if ExtraLevels._yard_materials[key] == s:
			return "y_" + String(key).get_slice(" ", 0)
	if tex == TextureFactory.grime_texture:
		return "grime"
	return ""

# Sorts a material by what its builder said about it.
static func _family(s: StandardMaterial3D, kind: String) -> String:
	if kind == "tread":
		return "plate"
	match kind:
		"q_brick": return "brick"
		"q_floor", "q_stone", "y_wall": return "concrete"
		"q_rust", "q_tech", "q_trim": return "metal"
		"y_asphalt": return "dark"
		"y_container": return "container"
	if kind in ["panel", "bronze", "brushed", "clean"] or s.metallic >= 0.35:
		return "metal"
	var c := s.albedo_color
	var lum := c.get_luminance()
	if lum < 0.085:
		return "dark"
	if c.s > 0.5 and c.v > 0.3:
		if c.h < 0.05 or c.h > 0.95:
			return "brick" if c.v < 0.6 else "painted"
		return "painted"
	if c.s > 0.18:
		if (c.h < 0.05 or c.h > 0.95) and c.s > 0.3:
			return "brick"
		if c.h < 0.16:
			return "earth"
		if c.h > 0.2 and c.h < 0.45:
			return "green"
		if c.s > 0.3:
			return "painted"
	return "light" if lum > 0.5 else "concrete"

func _material(rule: Dictionary, tint: Color, s: StandardMaterial3D, keep: Texture2D) -> ShaderMaterial:
	var key := [rule.get("floor"), rule.get("wall"), tint, s.vertex_color_use_as_albedo, s.vertex_color_is_srgb, keep,
		snappedf(s.roughness, 0.05), snappedf(s.metallic, 0.05), s.uv1_scale, s.uv1_triplanar, rule]
	if by_key.has(key):
		return by_key[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_meta("key", key)
	_bind(m, "floor", rule.get("floor", "concrete_floor_worn_001"))
	_bind(m, "wall", rule.get("wall", "concrete_slab_wall"))
	m.set_shader_parameter("tint", _lin(tint))
	m.set_shader_parameter("tint_mix", rule.get("mix", 1.0))
	m.set_shader_parameter("contrast", rule.get("contrast", 1.0))
	m.set_shader_parameter("detail_sat", rule.get("sat", profile.get("sat", 0.45)))
	m.set_shader_parameter("floor_scale", rule.get("scale", 1.0))
	m.set_shader_parameter("use_vertex", s.vertex_color_use_as_albedo)
	m.set_shader_parameter("vertex_srgb", s.vertex_color_is_srgb)
	# The builder's roughness and metal stay the centre; the set adds its variation round them.
	var set_rough := float(Sets.SETS[rule.get("floor", "concrete_floor_worn_001")].rough)
	m.set_shader_parameter("rough_mul", clampf(s.roughness / maxf(set_rough, 0.05), 0.3, 1.6))
	m.set_shader_parameter("rough_add", rule.get("rough_add", 0.0))
	m.set_shader_parameter("metal", s.metallic)
	m.set_shader_parameter("depth", rule.get("depth", 1.0))
	m.set_shader_parameter("macro", profile.get("macro", 0.14))
	m.set_shader_parameter("grime", rule.get("grime", profile.get("grime", 0.45)))
	m.set_shader_parameter("streaks", profile.get("streaks", 0.35))
	m.set_shader_parameter("moss", profile.get("moss", 0.0))
	m.set_shader_parameter("moss_colour", _lin(profile.get("moss_colour", Color(0.23, 0.29, 0.14))))
	m.set_shader_parameter("dust", profile.get("dust", 0.0))
	m.set_shader_parameter("dust_colour", _lin(profile.get("dust_colour", Color(0.62, 0.54, 0.43))))
	m.set_shader_parameter("wet", profile.get("wet", 0.0))
	m.set_shader_parameter("panels", rule.get("panels", 0.0))
	m.set_shader_parameter("seed", profile.get("seed", 0.0))
	m.set_shader_parameter("decay", decay)
	m.set_shader_parameter("alien", alien)
	if keep != null:
		m.set_shader_parameter("keep_tex", true)
		m.set_shader_parameter("keep_albedo", keep)
		m.set_shader_parameter("keep_world", s.uv1_triplanar)
		m.set_shader_parameter("keep_scale", s.uv1_scale)
		m.set_shader_parameter("keep_offset", s.uv1_offset)
		m.set_shader_parameter("keep_detail", rule.get("detail", 0.5))
	m.set_meta("floor_set", rule.get("floor", ""))
	m.set_meta("wall_set", rule.get("wall", ""))
	mats.append(m)
	by_key[key] = m
	return m

static func _bind(m: ShaderMaterial, slot: String, set_name: String) -> void:
	var info: Dictionary = Sets.SETS[set_name]
	m.set_shader_parameter(slot + "_a", texture(set_name, "a"))
	m.set_shader_parameter(slot + "_n", texture(set_name, "n"))
	m.set_shader_parameter(slot + "_r", texture(set_name, "r"))
	m.set_shader_parameter(slot + "_mean", info.mean)
	m.set_shader_parameter(slot + "_ao", info.get("ao", 1.0))
	m.set_shader_parameter(slot + "_size", info.size)
	m.set_shader_parameter(slot + "_organic", not (set_name in Profiles.REGULAR))

static func texture(set_name: String, part: String) -> Texture2D:
	var key := set_name + part
	if not _textures.has(key):
		_textures[key] = load("res://art/surface/%s_%s.jpg" % [set_name, part])
	return _textures[key]

# A texture's mean colour, so a material that multiplied it keeps the brightness it had.
static func _mean_of(tex: Texture2D) -> Color:
	if _means.has(tex):
		return _means[tex]
	var mean := Color.WHITE
	var img := tex.get_image()
	if img != null:
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
		var sum := Vector3.ZERO
		for y in 16:
			for x in 16:
				var c := img.get_pixel(x, y)
				sum += Vector3(c.r, c.g, c.b)
		sum /= 256.0
		mean = Color(sum.x, sum.y, sum.z)
	_means[tex] = mean
	return mean

# The Compatibility renderer shades in the colours as written (a 0.5 grey material draws 0.5), so a
# builder's colour goes to the shader as it is.
static func _lin(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func _times(a: Color, b: Color) -> Color:
	return Color(a.r * b.r, a.g * b.g, a.b * b.b, a.a)
