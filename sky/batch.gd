extends RefCounted
# Draws still pieces that look alike as one batch each: the same picture for far fewer
# draw calls. Only looks are touched; bodies and shapes stay. Left alone: anything that
# moves on its own, is hidden, has children, a script or a listener, and anything in `keep`.
# Flat colours share one material and carry their colour per piece.

static var unit: BoxMesh
static var flat: Array = []   # [unshaded, lit], coloured per instance

static func merge(root: Node3D, keep: Array = []) -> void:
	var groups: Dictionary = {}
	_gather(root, Transform3D.IDENTITY, keep, groups)
	for key in groups:
		_make(root, key, groups[key])

static func _make(root: Node3D, key: Array, list: Array) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = key[1] in flat
	many.mesh = key[0]
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		if many.use_colors:
			many.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = key[1]
	if key[1] in grown:
		node.add_to_group("tree_grow")
		node.visible = trees_on
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return many

static func _gather(node: Node3D, to_root: Transform3D, keep: Array, groups: Dictionary) -> void:
	for child in node.get_children():
		if not child is Node3D or child in keep or not child.visible or child.has_meta("whole"):
			continue
		if child is AnimatableBody3D or child is CharacterBody3D or child.has_meta("path") or child.get_script():
			# The climb has a script of its own, but its still pieces are as still as any.
			if not child.has_method("lowest_over"):
				continue
		var here: Transform3D = to_root * child.transform
		if child.get_child_count() > 0:
			_gather(child, here, keep, groups)
			continue
		if _add(child, here, groups):
			node.remove_child(child)
			child.queue_free()

# Puts one mesh into its group; false if it has to stay as it is.
static func _add(piece: Node3D, here: Transform3D, groups: Dictionary) -> bool:
	if piece.get_class() != "MeshInstance3D" or not piece.mesh or not piece.material_override:
		return false
	if piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not piece.tree_exiting.get_connections().is_empty():
		return false
	var mesh: Mesh = piece.mesh
	var material: Material = piece.material_override
	var colour := Color.WHITE
	var stretch := false
	if material is StandardMaterial3D:
		stretch = true
		var kind := _flat_kind(material)
		if kind >= 0:
			colour = material.albedo_color
			material = flat[kind]
	elif material is ShaderMaterial and material.shader.code.contains("uniform float sway"):
		# A trip material that neither sways nor jitters does not care about the shape.
		stretch = material.get_shader_parameter("sway") == 0.0 and material.get_shader_parameter("jitter") == 0.0
	elif material is ShaderMaterial and grow_shader and material.shader == grow_shader:
		stretch = true  # the tree parts are plain boxes that scale from their own middle
	var places: Array = [here]
	if stretch and (mesh is BoxMesh or mesh.has_meta("boxes")):
		if mesh is BoxMesh:
			places = [here * Transform3D(Basis.from_scale(mesh.size), Vector3.ZERO)]
		else:
			places = mesh.get_meta("boxes").map(func(box: Transform3D): return here * box)
		if not unit:
			unit = BoxMesh.new()
		mesh = unit
	var key := [mesh, material]
	if not groups.has(key):
		groups[key] = []
	for place in places:
		groups[key].append([place, colour])
	return true

static var weathered: ImageTexture

# Grey weathering that multiplies a surface's own colour: panel seams, blotches,
# pitting and rain streaks.
static func grain() -> ImageTexture:
	if weathered:
		return weathered
	const SIZE := 256  # half size: 4 times fewer pixels to build; the shader scales the tile anyway
	const CELL := SIZE / 4
	var noise := FastNoiseLite.new()
	noise.seed = 71
	noise.frequency = 0.024
	noise.fractal_octaves = 5
	var blotch := noise.get_seamless_image(SIZE, SIZE)
	noise.seed = 19
	noise.frequency = 0.22
	var pit := noise.get_seamless_image(SIZE, SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var streak := PackedFloat32Array()
	streak.resize(SIZE)
	for x in SIZE:
		streak[x] = rng.randf()
	var panel: Array = []
	for i in 16:
		panel.append(rng.randf_range(-0.09, 0.07))
	# Read the noise as raw bytes and write raw bytes: far cheaper than get/set_pixel.
	blotch.convert(Image.FORMAT_L8)
	pit.convert(Image.FORMAT_L8)
	var blotch_bytes := blotch.get_data()
	var pit_bytes := pit.get_data()
	var out := PackedByteArray()
	out.resize(SIZE * SIZE * 3)
	var at := 0
	for y in SIZE:
		for x in SIZE:
			var row := y / CELL
			var along := (x + (CELL / 2 if row % 2 else 0)) % SIZE
			var value: float = 0.9 + panel[(row * 4 + along / CELL) % 16]
			var i := y * SIZE + x
			value += (blotch_bytes[i] / 255.0 - 0.5) * 0.55 + (pit_bytes[i] / 255.0 - 0.5) * 0.28
			value -= maxf(0.0, streak[x] - 0.72) * (1.0 - float(y % CELL) / float(CELL)) * 0.9
			if y % CELL < 2 or along % CELL < 2:
				value *= 0.55
			elif y % CELL < 4:
				value *= 1.18  # the lip under a seam catches the light
			value = clampf(value, 0.25, 1.0)
			out[at] = int(value * 255.0 + 0.5)
			out[at + 1] = int(value * 0.985 * 255.0 + 0.5)
			out[at + 2] = int(value * 0.96 * 255.0 + 0.5)
			at += 3
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, out)
	image.generate_mipmaps()
	weathered = ImageTexture.create_from_image(image)
	return weathered

# 0 plain unshaded colour, 1 plain matte colour, -1 anything more than that.
static func _flat_kind(material: StandardMaterial3D) -> int:
	if material.albedo_texture or material.vertex_color_use_as_albedo or material.emission_enabled \
			or material.disable_fog or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or material.cull_mode != BaseMaterial3D.CULL_BACK or material.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return -1
	var unshaded := material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	if not unshaded and (material.roughness != 1.0 or material.metallic != 0.0):
		return -1
	if flat.is_empty():
		for i in 2:
			var made := StandardMaterial3D.new()
			made.vertex_color_use_as_albedo = true
			made.vertex_color_is_srgb = true
			made.roughness = 1.0
			if i == 0:
				made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				made.albedo_color = Color(0.62, 0.62, 0.62)  # lights, not highlighter pen
			else:
				made.albedo_texture = grain()
				made.uv1_triplanar = true
				made.uv1_world_triplanar = true
				made.uv1_scale = Vector3.ONE * 0.125  # one tile is eight metres
			flat.append(made)
		flat[1] = city_material()
	return 0 if unshaded else 1

# ---------------------------------------------------------------- the biome's skin

# The matte batch material as a shader: the same colour per piece and the same world
# triplanar grain as before, plus a blend per biome ("mixes": jungle, rave, glitch, rain,
# each 0 to 1, eased by the world) that turns the whole city into bark, neon seams, torn
# blocks or wet stone. Nothing here is a collision: it only changes how walls are drawn.
const CITY_CODE := """
shader_type spatial;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 mixes = vec4(0.0);
uniform vec4 mixes2 = vec4(0.0);   // snow, psychedelic, arcade, horror
uniform vec3 tint = vec3(1.0);

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (mixes.z > 0.001) {
		// Glitch: some pieces sit a hand's width out of true, as if the world were mis-indexed.
		vec2 cell = floor(origin.xz * 0.5) + floor(origin.y * 0.25);
		float odd = step(0.55, hash(cell));
		vec3 shove = vec3(hash(cell + 3.0) - 0.5, 0.0, hash(cell + 7.0) - 0.5) * 0.36 * odd * mixes.z;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * shove;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = pow(abs(wnorm), vec3(4.0));
	n /= n.x + n.y + n.z;
	float jungle = mixes.x;
	float rave = mixes.y;
	float glitch = mixes.z;
	float rain = mixes.w;
	// Along a wall, whichever way it faces.
	float along = wpos.x * abs(wnorm.z) + wpos.z * abs(wnorm.x);
	float side = 1.0 - abs(wnorm.y);
	// Thin lines and small cells shimmer once a pixel is wider than they are, so every fine
	// pattern fades toward its own average between 30 and 120 m.
	float dtl = 1.0 - smoothstep(30.0, 120.0, length(VERTEX));
	vec3 p = wpos * 0.125;
	if (glitch > 0.001) {
		// Slices of wall slide sideways against their neighbours.
		float slice = floor(wpos.y / 3.5);
		float slide = (hash(vec2(slice, 5.0)) - 0.5) * 4.0 * step(0.55, hash(vec2(slice, 9.0)));
		p.x += slide * glitch;
		p.z -= slide * 0.7 * glitch;
	}
	vec3 weather = texture(grain, p.zy).rgb * n.x + texture(grain, p.xz).rgb * n.y + texture(grain, p.xy).rgb * n.z;
	vec3 col = max(COLOR.rgb * weather * tint * 1.75, vec3(0.04));  // COLOR is linear already; the lift keeps shaded faces from going black
	// Concrete is not one flat tone: soiling at the scale of a whole face, grime gathering at the foot,
	// a warm deposit where it has run and a cold cast where it has dried. This is what a tower face
	// needs to read as weather-beaten stone instead of painted board.
	float soil = vnoise(wpos.xz * 0.05 + vec2(wpos.y * 0.06, 0.0)) * 0.72 + weather.r * 0.28;
	col *= mix(0.78, 1.13, soil) * mix(0.72, 1.0, smoothstep(0.0, 62.0, wpos.y));
	col = mix(col, col * vec3(1.08, 0.99, 0.87), smoothstep(0.62, 0.98, soil) * side * 0.55);
	col = mix(col, col * vec3(0.86, 0.92, 1.02), (1.0 - smoothstep(0.0, 0.35, soil)) * side * 0.5);
	vec3 glow = vec3(0.0);
	float rough = mix(0.8, 1.0, clamp(weather.r * 1.15, 0.0, 1.0));
	float spec = mix(0.4, 0.6, soil);
	if (jungle > 0.001) {
		// Bark: long fissures up the wall, moss gathering on ledges and in the wet.
		float cut = along * 1.6;
		float ridge = mix(0.55, smoothstep(0.0, 0.45, abs(fract(cut) - 0.5)), dtl);
		vec3 bark = mix(vec3(0.07, 0.045, 0.028), vec3(0.2, 0.13, 0.07), mix(0.5, hash(vec2(floor(cut), 1.0)), dtl)) * (0.5 + 0.5 * ridge);
		float blotch = vnoise(vec2(along * 0.3 + wpos.y * 0.02, wpos.y * 0.13) + wpos.xz * 0.04) + 0.3 * max(wnorm.y, 0.0);
		vec3 moss = vec3(0.08, 0.22, 0.045) * (0.5 + weather.r);
		vec3 wood = mix(bark * (0.6 + weather.r), moss, smoothstep(0.55, 0.72, blotch));
		col = mix(col, wood * tint, jungle * 0.9);
	}
	if (rave > 0.001) {
		// Dark glassy panels whose seams glow, floor by floor, slowly breathing.
		col *= mix(1.0, 0.5, rave);
		float row = floor(wpos.y / 3.5);
		float seam = mix(0.04, 1.0 - smoothstep(0.0, 0.07, fract(wpos.y / 3.5)), dtl);
		float pane = along / 3.5;
		float post = mix(0.05, 1.0 - smoothstep(0.0, 0.05, min(fract(pane), 1.0 - fract(pane))), dtl);
		vec3 neon = mix(vec3(0.95, 0.06, 0.55), vec3(0.06, 0.5, 0.95), step(0.5, hash(vec2(row, 2.0))));
		float breathe = 0.75 + 0.25 * sin(TIME * 0.7 + row * 0.9);
		glow = neon * (seam + 0.5 * post * step(0.5, hash(vec2(row, 6.0)))) * side * breathe * rave;
	}
	if (glitch > 0.001) {
		// Blocks of static: some darker, some pale teal, none of them moving.
		vec3 cell = floor(wpos * vec3(0.3, 0.45, 0.3));
		float h = hash(vec2(cell.x + cell.z * 7.0, cell.y));
		vec3 torn = col * vec3(0.7, 1.2, 1.1) + vec3(0.02, 0.05, 0.045) * step(0.8, h);
		col = mix(col, torn, glitch * step(0.65, h));
		col *= 1.0 - glitch * 0.25 * mix(0.08, step(0.92, fract(wpos.y * 0.7)), dtl);
	}
	if (rain > 0.001) {
		// Wet stone: darker, glossy, with water running down the faces.
		col *= mix(1.0, 0.62, rain);
		float lane = floor(along * 3.0);
		float flow = hash(vec2(lane, 4.0));
		float run = fract(wpos.y * 0.08 + TIME * 0.05 * (0.5 + flow) + flow * 9.0);
		col *= 1.0 - 0.3 * dtl * rain * side * smoothstep(0.7, 1.0, run) * step(0.6, flow);
		rough = mix(1.0, 0.32, rain);
		spec = mix(0.5, 0.7, rain);
	}
	if (mixes2.x > 0.001) {
		// Snow: frosted from the top down, with pale icicle streaks under every ledge.
		float rime = smoothstep(0.3, 0.75, vnoise(vec2(along * 0.25, wpos.y * 0.09)) + 0.55 * max(wnorm.y, 0.0));
		col = mix(col, vec3(0.78, 0.84, 0.92) * tint, mixes2.x * (0.3 + 0.55 * rime));
		float icicle = step(0.7, hash(vec2(floor(along * 2.0), 11.0))) * smoothstep(0.55, 1.0, fract(wpos.y * 0.07 + hash(vec2(floor(along * 2.0), 3.0))));
		col = mix(col, vec3(0.55, 0.72, 0.88), mixes2.x * icicle * side * 0.7 * dtl);
		rough = mix(rough, 0.55, mixes2.x);
	}
	if (mixes2.y > 0.001) {
		// Psychedelic: bands of slow colour sliding up the faces, a spiral breathing through them.
		float turn = along * 0.06 + wpos.y * 0.03 - TIME * 0.06;
		vec3 hue = 0.5 + 0.5 * cos(6.2832 * (turn + vec3(0.0, 0.33, 0.67)));
		float swirl = 0.5 + 0.5 * sin(along * 0.35 + wpos.y * 0.22 - TIME * 0.7);
		col = mix(col, hue * 0.5, mixes2.y * 0.85);
		glow += hue * (0.1 + 0.25 * swirl) * mixes2.y * (0.4 + 0.6 * side);
	}
	if (mixes2.z > 0.001) {
		// Arcade: a wall of big pixels on a lit grid, with scanlines.
		vec2 cell = floor(vec2(along, wpos.y) * 0.45);
		float pick = hash(cell);
		vec3 px = pick < 0.3 ? vec3(0.02, 0.05, 0.28) : (pick < 0.6 ? vec3(0.015, 0.015, 0.09) : (pick < 0.85 ? vec3(0.13, 0.02, 0.2) : vec3(0.02, 0.22, 0.16)));
		vec2 f = fract(vec2(along, wpos.y) * 0.45);
		float line = 1.0 - smoothstep(0.0, 0.05, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		col = mix(col, px, mixes2.z * 0.9);
		glow += (vec3(0.05, 0.6, 0.65) * line * dtl + px * 1.6 * step(0.92, pick)) * mixes2.z * side;
		col *= 1.0 - 0.1 * mixes2.z * mix(0.5, step(0.5, fract(wpos.y * 1.5)), dtl);
	}
	if (mixes2.w > 0.001) {
		// Horror: dark flesh and wet stone, veins pulsing slowly in the seams.
		col = mix(col, col * vec3(0.55, 0.32, 0.32), mixes2.w);
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(vnoise(vec2(along * 0.3, wpos.y * 0.14)) - 0.5));
		glow += vec3(0.4, 0.015, 0.03) * vein * dtl * (0.55 + 0.45 * sin(TIME * 1.1 + wpos.y * 0.07)) * mixes2.w * side;
		rough = mix(rough, 0.4, mixes2.w);
	}
	// Relief: the grain and the soiling read as a height field, so a big face catches the light
	// unevenly. Screen-space and only near enough to see, so it cannot crawl at a distance.
	float hgt = weather.r * 0.5 + soil * 0.5;
	NORMAL = normalize(NORMAL - vec3(dFdx(hgt), dFdy(hgt), 0.0) * (1.0 - smoothstep(45.0, 220.0, length(VERTEX))) * side * 11.0);
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""

const GROW_CODE := """
shader_type spatial;
render_mode cull_disabled;
// A tree part that is not there until the world turns to jungle: it scales up out of its own
// middle. Drawn only while grown at all, and never collides.
uniform float grow = 0.0;
uniform vec3 albedo : source_color = vec3(0.1, 0.2, 0.05);
uniform vec3 tint = vec3(1.0);
uniform float leafy = 1.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	VERTEX *= grow;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float speck = hash(floor(wpos.xz * 1.5) + floor(wpos.y * 1.5));
	vec3 col = albedo * tint * mix(0.85, mix(0.6, 1.25, speck), leafy);
	if (leafy < 0.5) {
		// Bark: vertical furrows, and a darker band every few metres up the trunk.
		float furrow = hash(vec2(floor((wpos.x + wpos.z) * 1.1), floor(wpos.y / 11.0)));
		col *= mix(0.6, 1.25, furrow) * mix(0.8, 1.0, step(0.5, fract(wpos.y / 6.0)));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// A little of the leaf shows through from behind.
	if (leafy > 0.5) {
		EMISSION = col * 0.12;
	}
}
"""

static var city_shader: Shader
static var grow_shader: Shader
static var grown: Array = []      # the three tree materials: leaf, dry leaf, bark
static var look_mixes := Vector4.ZERO
static var look_mixes2 := Vector4.ZERO
static var look_tint := Vector3.ONE
static var trees_on := false

static func city_material() -> ShaderMaterial:
	if not city_shader:
		city_shader = Shader.new()
		city_shader.code = CITY_CODE
	var made := ShaderMaterial.new()
	made.shader = city_shader
	made.set_shader_parameter("grain", grain())
	made.set_shader_parameter("mixes", look_mixes)
	made.set_shader_parameter("mixes2", look_mixes2)
	made.set_shader_parameter("tint", look_tint)
	return made

# kind 0 leaf, 1 dry leaf, 2 bark
static func tree_material(kind: int) -> ShaderMaterial:
	if grown.is_empty():
		grow_shader = Shader.new()
		grow_shader.code = GROW_CODE
		for i in 3:
			var made := ShaderMaterial.new()
			made.shader = grow_shader
			made.set_shader_parameter("albedo", [Vector3(0.12, 0.34, 0.07), Vector3(0.32, 0.27, 0.08), Vector3(0.34, 0.22, 0.13)][i])
			made.set_shader_parameter("leafy", 0.0 if i == 2 else 1.0)
			made.set_shader_parameter("grow", look_mixes.x)
			made.set_shader_parameter("tint", look_tint)
			grown.append(made)
	return grown[kind]

# The world's biome blend, called every frame: the walls, the trees and the tint follow it.
static func set_look(mixes: Vector4, tint: Vector3, tree: SceneTree, mixes2: Vector4 = Vector4.ZERO) -> void:
	if mixes == look_mixes and tint == look_tint and mixes2 == look_mixes2:
		return
	look_mixes = mixes
	look_mixes2 = mixes2
	look_tint = tint
	if not flat.is_empty():
		flat[1].set_shader_parameter("mixes", mixes)
		flat[1].set_shader_parameter("mixes2", mixes2)
		flat[1].set_shader_parameter("tint", tint)
	var rise := smoothstep(0.0, 1.0, mixes.x)
	for made in grown:
		made.set_shader_parameter("grow", rise)
		made.set_shader_parameter("tint", tint)
	# Nothing of a tree is drawn, or even held, while there is no jungle.
	var on := mixes.x > 0.002
	if on != trees_on:
		trees_on = on
		if tree:
			tree.call_group("tree_grow", "set_visible", on)

# The same for pieces carried by moving bodies: batched under `root` (at the origin) and
# moved along by follow() after the bodies have moved.
static func carry(root: Node3D, bodies: Array) -> Array:
	var groups: Dictionary = {}
	var owners: Dictionary = {}
	for body in bodies:
		for child in body.get_children():
			var before: Dictionary = {}
			for key in groups:
				before[key] = groups[key].size()
			if not _add(child, child.transform, groups):
				continue
			for key in groups:
				for i in range(before.get(key, 0), groups[key].size()):
					if not owners.has(key):
						owners[key] = []
					owners[key].append([body, groups[key][i][0]])
			body.remove_child(child)
			child.queue_free()
	var carried: Array = []
	for key in groups:
		var many := _make(root, key, groups[key])
		# They move, so the box that culls them is set wide once and left.
		var bounds := AABB(owners[key][0][0].position, Vector3.ZERO)
		for entry in owners[key]:
			bounds = bounds.expand(entry[0].position)
		many.custom_aabb = bounds.grow(24.0)
		carried.append([many, owners[key]])
	follow(carried)
	return carried

static func follow(carried: Array) -> void:
	for batch in carried:
		for i in batch[1].size():
			var entry: Array = batch[1][i]
			batch[0].set_instance_transform(i, entry[0].transform * entry[1])
