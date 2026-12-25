extends MultiMeshInstance3D
# Shafts of sunlight standing in the arena's air, along the line to the sun (horizon/shaft.gdshader).
# Placed from the map's seed over its measured footprint; turned to the key light and dimmed by night
# and heavy cloud on the horizon's own tick. Cosmetic: no collision, no shadow, one draw call.

const SHADER := preload("res://horizon/shaft.gdshader")

var spots: Array = []      # [foot, length, width]
var material := ShaderMaterial.new()
var strength := 0.0

func setup(ctx: Dictionary, spec: Dictionary, seed_value: int) -> void:
	name = "Shafts"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strength = float(spec.get("power", 0.5))
	material.shader = SHADER
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "shafts"])
	var half: Vector2 = ctx.half
	for i in int(spec.get("count", 10)):
		var foot: Vector3 = ctx.centre + Vector3(rng.randf_range(-0.85, 0.85) * half.x, rng.randf_range(-2.0, 8.0), rng.randf_range(-0.85, 0.85) * half.y)
		spots.append([foot, rng.randf_range(70.0, 150.0), rng.randf_range(16.0, 40.0)])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _blade()
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	multimesh = many
	material_override = material
	aim(Vector3(0.3, 0.8, 0.2))

# Three blades round the Y axis, from y 0 (the foot) to 1 (toward the sun), one metre wide.
func _blade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := PI * k / 3.0
		var side := Vector3(cos(a), 0, sin(a)) * 0.5
		var n := Vector3(-sin(a), 0, cos(a))
		var p := [-side, side, side + Vector3.UP, -side + Vector3.UP]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])
	return st.commit()

# Turn every shaft along the line to the sun.
func aim(toward: Vector3) -> void:
	if toward.y < 0.05:
		toward = Vector3(toward.x, 0.05, toward.z)
	var up := toward.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(up).normalized()
	for i in spots.size():
		var s: Array = spots[i]
		var b := Basis(x * s[2], up * s[1], z * s[2])
		multimesh.set_instance_transform(i, Transform3D(b, s[0]))

# From the horizon's tick: the sun's direction and colour, night and cloud.
func light(toward: Vector3, sun: Color, night: float, cloud: float) -> void:
	aim(toward)
	var day := (1.0 - smoothstep(0.2, 0.7, night)) * smoothstep(0.02, 0.2, toward.y)
	# Shafts want broken cloud: a clear sky has nothing to cut them, an overcast one no sun.
	var broken := 0.45 + 0.55 * smoothstep(0.15, 0.45, cloud) * (1.0 - smoothstep(0.75, 0.95, cloud))
	material.set_shader_parameter("power", strength * day * broken)
	material.set_shader_parameter("colour", Vector3(sun.r, sun.g, sun.b) * 2.2)
	material.set_shader_parameter("sun_dir", toward)
	visible = strength * day * broken > 0.01
	if OS.get_environment("HORIZON_LOG") != "" and randi() % 12 == 0:
		print("SHAFTS power=%.2f day=%.2f broken=%.2f cloud=%.2f toward=%s sun=%s" % [strength * day * broken, day, broken, cloud, toward, sun])
