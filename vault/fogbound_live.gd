extends "res://vault/live.gd"
const B = preload("res://arena_builder.gd")
var screens := []
var silhouettes := []
var phase := -1
var rain: CPUParticles3D
var lamps := []
var warning: Label3D
var halo: GradientTexture2D

func setup():
	halo = GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1,0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0,0.17,0.5,1])
	halo.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.4),Color(1,1,1,0.11),Color(1,1,1,0)])
	for x in range(-90,91,30):
		for d in [-1,1]:
			lamp(Vector3(x,7.35,d*14.3),Color("ffae57"),12,2.7)
	for x in [-88,-73,-58,-43,-28,-13]:
		lamp(Vector3(x,5.1,64),Color("f35236"),10,2.3)
	for x in [-32,-9,13]:
		lamp(Vector3(x,5,-18),Color("fc4731"),11,2.4)
		lamp(Vector3(x,5,-42),Color("66dbc8"),15,2.8)
	for x in [49,67,85]: lamp(Vector3(x,4.4,55),Color("51c9c9"),12,2.2)
	lamp(Vector3(-25,4,75),Color("ff301f"),8,2.6)
	warning = Label3D.new()
	warning.position = Vector3(67,7,58)
	warning.font_size = 96
	warning.pixel_size = 0.024
	warning.modulate = Color("ff7150")
	add_child(warning)
	if game.settings.effects > 0: _rain()
	eye(Vector3(-83,25,-38),7,Color("ff6432"))
	sound(Vector3(67,4,40),[65,0,62,0,0,0],1.2)
	for p in [Vector3(-27,4,-15),Vector3(-62,3,64),Vector3(76,3,56)]:
		B.add_detail(self,"TV",p,Vector3(9,5,1),B.create_material(Color.BLACK,0,1))
		var screen := Label3D.new()
		screen.position = p+Vector3.BACK*0.6
		screen.pixel_size = 0.025
		screen.font_size = 38
		screen.modulate = Color("c2ffce")
		add_child(screen)
		screens.append(screen)
	for i in 6:
		var shadow = B.create_material(Color("0b1920"),0,1)
		silhouettes.append(B.add_detail(self,"Shadow",Vector3(44+i*9,6.6,53.35),Vector3(0.86,2,0.12),shadow))
		silhouettes.append(B.add_detail_cylinder(self,"Head",Vector3(44+i*9,7.86,53.35),0.29,0.32,0.64,shadow,Vector3.ZERO))
		silhouettes.append(B.add_detail(self,"Reflection",Vector3(44+i*9,-0.92,95),Vector3(2,0.1,12),B.create_material(Color("628585"),0,1)))
func _physics_process(_delta):
	if game.game_state!="playing": return
	var t: float = game.mp.match_clock
	var next := int(t/30.0)%2
	if phase != next:
		phase = next
		for item in silhouettes: item.visible = phase==1
		warning.text = "BOARDING CLOSED" if phase==0 else "LAST CALL"
		for item in lamps:
			item[0].light_color = item[1] if phase==0 else Color("89bbd4") if item[1].r>0.8 else Color("ff8447")
			item[2].modulate = Color(item[0].light_color,0.74)
			item[3].set_shader_parameter("light_tint",item[0].light_color)
		game.world_environment.environment.fog_light_color = Color("354954") if phase==0 else Color("53413b")
	for i in screens.size():
		var prev := maxi(0,int((t-i*3-2)/30))%2
		screens[i].text = "LIVE  /  32 C\nCLEAR SKIES" if prev==0 else "BELOW ZERO\nHEAVY SNOW"

func light_probe() -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(-9,1.65,0))

static func grade() -> Dictionary:
	return {"sky":Color("0e202f"),"horizon":Color("778999"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("354954"),"fog_density":0.021,"sky_mul":0.58,"exposure":0.87,"ambient_mul":0.38,"light_a":Color("b2bdcc"),"light_energy":0.42}

func lamp(p: Vector3, tint: Color, radius: float, power: float):
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = radius
	light.light_energy = power*1.6
	light.omni_attenuation = 0.48
	light.position = p
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28
	light.distance_fade_length = 18
	add_child(light)
	var glow := Sprite3D.new()
	glow.texture = halo
	glow.position = p
	glow.pixel_size = 0.134
	glow.modulate = Color(tint,0.54)
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(glow)
	var patch := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(26,26)
	var ripple := ShaderMaterial.new()
	ripple.shader = preload("res://vault/rain_glints.gdshader")
	ripple.set_shader_parameter("light_tint",tint)
	ripple.set_shader_parameter("height",p.y)
	ripple.set_shader_parameter("grit",preload("res://vault/sources/Concrete_Floor_Texture.png"))
	ground.material = ripple
	patch.mesh = ground
	patch.position = Vector3(p.x,0.04,p.z)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = 54
	add_child(patch)
	lamps.append([light,tint,glow,ripple])

func _rain():
	rain = CPUParticles3D.new()
	rain.amount = 500*game.settings.effects
	rain.lifetime = 1.25
	rain.preprocess = 1.25
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(17,1,17)
	rain.direction = Vector3(0.12,-1,0)
	rain.spread = 2
	rain.initial_velocity_min = 14
	rain.initial_velocity_max = 17
	rain.gravity = Vector3(1,-4,0)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012,0.33,0.012)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62,0.8,0.87,0.23)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = mat
	rain.mesh = drop
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func _process(delta):
	super(delta)
	var camera := get_viewport().get_camera_3d()
	if not camera or not rain: return
	var pos := camera.global_position
	rain.global_position = pos+Vector3(-1,13,0)
	rain.visible = not (pos.z < -16 and pos.z > -61 and pos.x > -45 and pos.x < 32 or pos.z > 19 and pos.z < 58 and pos.x > 40 and pos.x < 94 or pos.z > 33 and pos.z < 63 and pos.x > -96 and pos.x < -6)
