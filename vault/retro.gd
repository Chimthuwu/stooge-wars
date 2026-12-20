extends CanvasLayer
const PRESETS = ["Modern","Soft 64","CRT","Low-Res 3D"]
const OPTIONS = ["Render scale","Nearest filtering","Dithering","Reduced color depth","Scanlines","Distance fog","Vertex jitter","Affine scenery","Lo-fi sound"]
const MASKS = [0,45,284,495]
var original_fog: float
var surfaces := []
var audio := []

func apply(game, mask: int):
	layer = -1
	var profile: int = game.settings.retro_preset
	var online: bool = game.mp.connected()
	var env: Environment = game.world_environment.environment
	original_fog = env.fog_density
	var original_scale := get_viewport().scaling_3d_scale
	if mask & 1: get_viewport().scaling_3d_scale = minf(original_scale,0.85 if online else (0.55 if profile==3 else 0.60))
	if mask & 32 and not online: env.fog_density = maxf(original_fog,0.010 if profile==3 else 0.0075)
	if mask & 31:
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var material := ShaderMaterial.new()
		material.shader = preload("res://vault/retro.gdshader")
		material.set_shader_parameter("flags",mask)
		material.set_shader_parameter("profile",profile)
		material.set_shader_parameter("strength",0.35 if online else 1.0)
		rect.material = material
	var vault = game.arena_root.get_node_or_null("Vault")
	if not vault: return
	if mask & 256:
		for player in vault.find_children("*","AudioStreamPlayer3D",true,false):
			audio.append([player,player.pitch_scale])
			player.pitch_scale *= 0.88
	if online or not (mask & 192) or vault.get_child_count()<2: return
	# Only imported background surfaces. Live props, fighters and pickups stay precise.
	for mesh in vault.get_child(1).find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat = mesh.get_active_material(i)
			if not mat is StandardMaterial3D or mat.transparency or mat.emission_enabled: continue
			if not mat.albedo_texture and not (mask & 64): continue
			var effect := ShaderMaterial.new()
			effect.shader = preload("res://vault/scenery.gdshader")
			effect.set_shader_parameter("snap",bool(mask & 64))
			effect.set_shader_parameter("affine",bool(mask & 128))
			effect.set_shader_parameter("tint",mat.albedo_color)
			if mat.albedo_texture: effect.set_shader_parameter("tex",mat.albedo_texture)
			surfaces.append([mesh,i,mesh.get_surface_override_material(i)])
			mesh.set_surface_override_material(i,effect)

func restore(game):
	for entry in surfaces:
		if is_instance_valid(entry[0]): entry[0].set_surface_override_material(entry[1],entry[2])
	for entry in audio:
		if is_instance_valid(entry[0]): entry[0].pitch_scale = entry[1]
	game.world_environment.environment.fog_density = original_fog
	get_viewport().scaling_3d_scale = game.settings.render_scale
	visible = false
	queue_free()
