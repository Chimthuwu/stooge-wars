class_name Seams
extends RefCounted
# Two surfaces in exactly the same plane flicker against each other (z-fighting). Maps are laid out of thousands of
# pieces and paint lies on floors, so there are always some. Instead of moving pieces by hand, each material that
# shares a plane with another has a rank (seams.json, per map), and stands that many STEPs proud: the smaller of two,
# a line or a trim, over the larger. Nothing solid moves and nobody can see 2 mm.
#
# After changing a map: tools/seams.sh <map>. It lists every triangle, finds what overlaps and writes the ranks.

const STEP := 0.001                # as in tools/zfight_find.py; six at most, and coats lie at 7 mm
const TABLE := "res://seams.json"
static var table := {}
static var raised: Array = []      # materials changed for the last map: shared ones go back before the next

# The same material every time the map is built: its own file, or what it looks like. No plain numbers (the lamps and
# the decay of a surface change while you play). Line ends are left out: a checkout may have either, and the release another.
static func key(look: Material) -> String:
	if look == null: return "none"
	if look.has_meta("seam_key"): return look.get_meta("seam_key")
	if look.resource_path != "" and not look.resource_path.contains("::"): return look.resource_path
	if look is BaseMaterial3D:
		return "b %s %s %s %s" % [look.albedo_color.to_html(), _file(look.albedo_texture), look.emission.to_html(false) if look.emission_enabled else "", str(look.uv1_scale.snapped(Vector3.ONE * 0.01))]
	if look is ShaderMaterial and look.shader:
		var out: String = "s " + (look.shader.resource_path if look.shader.resource_path != "" else str(look.shader.code.replace("\r", "").hash()))
		for u in look.shader.get_shader_uniform_list():
			var v = look.get_shader_parameter(u.name)
			if v is Texture2D: out += " " + _file(v)
			elif v is Color: out += " " + v.to_html()
			elif v is Vector3: out += " " + str(v.snapped(Vector3.ONE * 0.001))
			elif v is int or v is bool: out += " " + str(int(v))
		return "s%x" % out.hash()
	return look.get_class()

static func _file(tex: Texture2D) -> String: return tex.resource_path.get_file() if tex else ""

static func look_of(node: GeometryInstance3D, mesh: Mesh, s: int) -> Material:
	if node.material_override: return node.material_override
	if node is MeshInstance3D and s < node.get_surface_override_material_count() and node.get_surface_override_material(s): return node.get_surface_override_material(s)
	return mesh.surface_get_material(s)

static func apply(holder: Node, map: int) -> void:
	for look in raised: _raise(look, 0)
	raised.clear()
	if OS.has_environment("SEAMS_OFF"): return
	if table.is_empty() and FileAccess.file_exists(TABLE): table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var ranks: Dictionary = table.get(str(map), {})
	if ranks.is_empty(): return
	var seen := {}
	for k: String in ranks:            # those with a file of their own may not be in the scene yet: the city is streamed
		if k.begins_with("res://") and ResourceLoader.exists(k): _meet(load(k), ranks, seen)
	_walk(holder, ranks, seen)

static func _walk(node: Node, ranks: Dictionary, seen: Dictionary) -> void:
	if node is GeometryInstance3D:
		var mesh: Mesh = null
		if node is MeshInstance3D: mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh: mesh = node.multimesh.mesh
		if node.material_override: _meet(node.material_override, ranks, seen)
		elif mesh:
			for s in mesh.get_surface_count(): _meet(look_of(node, mesh, s), ranks, seen)
	for child in node.get_children(): _walk(child, ranks, seen)

static func _meet(look: Material, ranks: Dictionary, seen: Dictionary) -> void:
	if look == null or seen.has(look): return
	seen[look] = true
	var rank := int(ranks.get(key(look), 0))
	if rank > 0:
		_raise(look, rank)
		raised.append(look)

static func _raise(look: Material, rank: int) -> void:
	if look is BaseMaterial3D:
		look.grow = rank > 0
		look.grow_amount = rank * STEP
	elif look is ShaderMaterial:
		if rank > 0 and not look.shader.code.contains("seam_lift"):
			look.set_meta("seam_key", key(look))
			look.shader = _told(look.shader)
		look.set_shader_parameter("seam_lift", rank * STEP)

# Pieces baked before their shader knew of this carry a copy of their own that does not.
static var told := {}              # code -> Shader
static func _told(shader: Shader) -> Shader:
	var code := shader.code
	if told.has(code): return told[code]
	var lift := "\n\tVERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));\n"
	var out := code
	var at := code.find("void vertex(")
	if at < 0: out += "\nuniform float seam_lift = 0.0;\nvoid vertex() {" + lift + "}\n"
	else:
		var from := code.find("{", at)
		var deep := 0
		for i in range(from, code.length()):
			if code[i] == "{": deep += 1
			elif code[i] == "}":
				deep -= 1
				if deep == 0:
					out = code.substr(0, i) + lift + code.substr(i)
					break
		out = out.substr(0, at) + "uniform float seam_lift = 0.0;\n" + out.substr(at)
	var made := Shader.new()
	made.code = out
	told[code] = made
	return made

# Whether it can be raised at all.
static func can(look: Material) -> bool:
	return (look is BaseMaterial3D and not look.grow) or (look is ShaderMaterial and look.shader and not look.shader.code.contains("world_vertex_coords") and not look.shader.code.contains("POSITION") and not look.shader.code.contains("uniform sampler2D loose"))
