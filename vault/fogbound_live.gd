extends "res://vault/live.gd"
const B = preload("res://arena_builder.gd")
var screens := []
var silhouettes := []
var phase := -1
var rain: CPUParticles3D
var lamps := []
var warning: Label3D
var halo: GradientTexture2D
var ferry := Node3D.new()
var crossing := -1
var receivers := []
var fog_banks := []
var headlight: Sprite3D
var passenger: MeshInstance3D

func setup():
	load("res://vault/fogbound_works.gd").build(self)
	preload("res://vault/fogbound_people.gd").new().fill(self)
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
	for j in 6:
		var x := -96+j*15
		light_pool(Vector3(x+7.5,4.7,48.5),Color("ff9641") if j%2 else Color("65b4bc"),9,2.8)
		light_pool(Vector3(x+10.5,2.6,45.45),Color("73c4ed") if j!=2 else Color("c82828"),5,1.7)
		var tv := MeshInstance3D.new()
		var screen_mesh := QuadMesh.new()
		screen_mesh.size = Vector2(2.13,1.42)
		tv.mesh = screen_mesh
		tv.position = Vector3(x+10.565,2.26,44.97)
		var receiver_mat := ShaderMaterial.new()
		receiver_mat.shader = preload("res://vault/carrier.gdshader")
		receiver_mat.set_shader_parameter("station",j)
		tv.material_override = receiver_mat
		add_child(tv)
		receivers.append(receiver_mat)
	light_pool(Vector3(13,9,53),Color("e97735"),10,4)
	light_pool(Vector3(13,5,48),Color("41af99"),10,3)
	light_pool(Vector3(26,5,88),Color("e59645"),12,3)
	_last_ferry()
	eye(Vector3(-83,26.55,-37.75),7,Color("ff6432"))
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
	_sailing(t)
	var next := int(t/30.0)%2
	if phase != next:
		phase = next
		for item in silhouettes: item.visible = phase==1
		warning.text = "BOARDING CLOSED" if phase==0 else "LAST CALL"
		for item in lamps:
			# Keep the ferry schedule, but never flash every shop lamp
			# during a swarm. Shadow Fog owns its own atmosphere.
			if game.invasion.active or game.zombie.active: break
			item[0].light_color = item[1] if phase==0 else Color("89bbd4") if item[1].r>0.8 else Color("ff8447")
			item[2].modulate = Color(item[0].light_color,0.74)
			item[3].set_shader_parameter("light_tint",item[0].light_color)
		if not game.invasion.active and not game.zombie.active and game.mp.env_weather != preload("res://weather/forecast.gd").SHADOW:
			game.world_environment.environment.fog_light_color = Color("354954") if phase==0 else Color("53413b")
	for i in screens.size():
		var prev := maxi(0,int((t-i*3-2)/30))%2
		screens[i].text = "LIVE  /  32 C\nCLEAR SKIES" if prev==0 else "BELOW ZERO\nHEAVY SNOW"

func light_probe() -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(-9,1.65,0))

static func grade() -> Dictionary:
	return {"panorama":"res://vault/fogbound_sky.png","sky":Color("0e202f"),"horizon":Color("778999"),"identity":1.0,"ambient":Color("8994ac"),"fog":Color("354954"),"fog_density":0.021,"sky_mul":0.58,"exposure":0.87,"ambient_mul":0.38,"light_a":Color("b2bdcc"),"light_energy":0.42}

func lamp(p: Vector3, tint: Color, radius: float, power: float):
	var light := OmniLight3D.new()
	light.set_meta("own_halo", true)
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
	glow.pixel_size = 0.086
	glow.visibility_range_begin = 2.25
	glow.visibility_range_end = 60.0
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

func _last_ferry():
	water_plane(Vector3(0,-0.88,175),Vector2(340,178),Color("142733"),Color("ffac66"))
	var black = B.create_material(Color("0c151a"),0.35,0.6)
	var hull = B.create_material(Color("6a6460"),0.24,0.8)
	var red = B.create_material(Color("cd3824"),0,1,Color("fe3425"),0.96)
	var lit = B.create_material(Color("faca8c"),0,1,Color("ec8a43"),1.4)
	ferry.name = "LastFerry"
	add_child(ferry)
	B.add_detail(ferry,"Keel",Vector3(0,1,0),Vector3(39,5,12),black)
	B.add_detail(ferry,"Waterline",Vector3(0,0.2,0),Vector3(39.2,0.3,12.2),red)
	B.add_detail(ferry,"Deck",Vector3(0,3.4,0),Vector3(40,0.5,13.3),hull)
	for d in [-1,1]:
		B.add_detail(ferry,"Bow",Vector3(d*20,1.1,0),Vector3(4,5,11.85),black,Vector3(0,0,-0.46*d))
	for j in 2:
		var w := 32-8*j
		var y := 5.2+3.4*j
		B.add_detail(ferry,"Cabin",Vector3(0,y,0),Vector3(w,3.1,10),hull)
		B.add_detail(ferry,"Awning",Vector3(0,y+1.55,0),Vector3(w+2,0.32,12),black)
		for i in range(-w/2+2,w/2,2):
			B.add_detail(ferry,"Porthole",Vector3(i,y,-5.06),Vector3(1.55,1.42,0.14),lit if (i+j)%5 else black)
			if i%4==0:
				B.add_detail(ferry,"Sleeper",Vector3(i,y-0.31,-5.17),Vector3(0.42,0.82,0.09),black)
				B.add_detail_cylinder(ferry,"SleeperHead",Vector3(i,y+0.23,-5.2),0.18,0.18,0.36,black)
	for h in [11,12,13,14]: B.add_detail_cylinder(ferry,"Stack",Vector3(-6,h,0),1.75,1.75,1,red if h==13 else black)
	B.add_detail(ferry,"Mast",Vector3(6,13,0),Vector3(0.19,9,0.19),black)
	B.add_detail(ferry,"Beacon",Vector3(6,17.7,0),Vector3(0.55,0.6,0.55),red)
	B.add_detail(ferry,"Crossbar",Vector3(6,14.5,0),Vector3(7,0.17,0.32),black)
	preload("res://arena_site.gd").join_static(ferry)
	headlight = Sprite3D.new()
	headlight.texture = halo
	headlight.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	headlight.pixel_size = 0.25
	headlight.modulate = Color("ffad6a")
	headlight.position = Vector3(0,10.8,-5.7)
	ferry.add_child(headlight)
	passenger = Eyes.mounted(7,Color("ffd899"))
	passenger.rotation.y = PI
	passenger.position = Vector3(0,8.4,-5.4)
	ferry.add_child(passenger)
	for i in 9:
		var fog := Sprite3D.new()
		fog.texture = halo
		fog.pixel_size = 1.2
		fog.modulate = Color(0.47,0.58,0.61,0.24)
		fog.scale.y = 0.16
		fog.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		fog.position = Vector3(-128+i*32,1.8,102+(i%3)*6)
		add_child(fog)
		fog_banks.append(fog)

func _sailing(t: float):
	for receiver in receivers: receiver.set_shader_parameter("clock",t)
	var cycle := fposmod(t,60.0)
	var approach := smoothstep(10,33,cycle)*(1.0-smoothstep(45,59,cycle))
	ferry.position = Vector3(-106+cycle*4.0,0.12*sin(t),151-38*approach)
	ferry.rotation.z = sin(t*0.71)*0.018
	headlight.modulate.a = 0.52+approach*0.42
	passenger.visible = cycle>30 and cycle<50
	passenger.material_override.set_shader_parameter("open",smoothstep(30,33,cycle)*(1.0-smoothstep(48,50,cycle)))
	water_shader.set_shader_parameter("clock",t)
	water_shader.set_shader_parameter("beacon",ferry.position+headlight.position)
	water_shader.set_shader_parameter("strength",approach)
	for i in fog_banks.size(): fog_banks[i].position.x = -128+i*32+sin(t*0.12+i)*11
	var arrival := floori((t-27)/60)
	if arrival>crossing:
		crossing = arrival
		if cycle<31: sound(Vector3(28,5,98),[87,82,0,65],1.3,false)
