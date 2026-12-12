extends Node
# One visible apparition at a time. All attachments belong to the Hell world.
const Beasts = preload("res://sky/hell_beasts.gd")
const EDGE_SHADER := """
shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength;
void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.34,0.66,length(p));
	vec2 offset = p * edge * strength * 0.009;
	vec3 base = texture(scene,SCREEN_UV).rgb;
	base.r = texture(scene,SCREEN_UV+offset).r;
	base.b = texture(scene,SCREEN_UV-offset).b;
	COLOR = vec4(base*(1.0-0.22*edge*strength),1.0);
}
"""
var world
var seen := {}
var intensity := 0.2
var cooldown := 0.0
var remaining := 0.0
var duration := 0.0
var active := ""
var apparition: MeshInstance3D
var overlay := ColorRect.new()
var origin := Vector3.ZERO

func setup(owner_world) -> void:
	world = owner_world
	world.add_child(self)
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = EDGE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	overlay.material = mat
	overlay.hide()

func set_intensity(value: float) -> void:
	intensity = clampf(value,0,1)

func scare(id: String) -> void:
	if seen.has(id) or remaining > 0 or cooldown > 0:
		return
	var l = world.level
	var look := "stalker"
	var cue := "drag"
	var scale_factor := 1.2
	duration = 1.65
	match id:
		"watcher":
			origin = l.at(-3.7,1.6,-29)
		"ceiling":
			origin = l.at(-5,3.9,-44)
			look = "hell_crawler"
			cue = "crawler_hiss"
		"backflow":
			origin = l.at(-6.90,1,-56)
			cue = "blood"
		"bier":
			origin = l.at(4.8,0.6,-98)
			look = "flayed"
			cue = "flayed_moan"
		"witness":
			origin = l.at(20,2,-135)
			cue = "stalker_rattle"
		"colossus":
			origin = l.at(254,24,-129)
			scale_factor = 20
			duration = 0.7
			cue = "chain"
		"mourner":
			var landing: Dictionary = l.stages[world.campaign.reached-1]
			origin = landing.top + Vector3(22,3,-13)
			look = "mourner"
		_: return
	seen[id] = true
	active = id
	remaining = duration
	if id == "backflow":
		var blood = preload("res://sky/sculpt.gd").new(234)
		var gore = preload("res://sky/hell_gore.gd")
		gore.bleed(blood,Vector3.ZERO,Vector3.BACK,Vector3.RIGHT,6,1.6)
		apparition = gore.node_for(blood,"Reversed seep")
	else:
		apparition = Beasts.build(look,{})
	add_child(apparition)
	apparition.global_position = origin
	apparition.scale *= scale_factor
	var facing: Vector3 = world.game.player.global_position - origin
	if id != "backflow": apparition.rotation.y = atan2(-facing.x,-facing.z)
	world.weather.sound_at(cue,origin,-18)

func tick(delta: float) -> void:
	if world.game.game_state != "playing" or not is_instance_valid(world.game.player):
		return
	var rel: Vector3 = world.game.player.global_position - world.level.start
	var state = world.campaign.state
	if remaining > 0:
		remaining = maxf(0,remaining-delta)
		var elapsed := duration-remaining
		match active:
			"backflow": apparition.position = origin + Vector3.UP * elapsed * 1.5
			"ceiling": apparition.position = origin + Vector3(elapsed*4.2,-elapsed*elapsed,0)
			"bier": apparition.rotation.z = lerpf(1.45,0,smoothstep(0.35,1.25,elapsed))
			"watcher","witness":
				if apparition.global_position.distance_to(world.game.player.global_position)<5:
					remaining = 0
		var strength: float = sin(PI*elapsed/duration)*intensity*world.game.settings.hell_distortion
		overlay.visible = strength > 0.008 and remaining > 0
		overlay.material.set_shader_parameter("strength",strength)
		if remaining == 0:
			apparition.queue_free()
			apparition = null
			cooldown = 1.1 if active == "witness" else 2.2
			active = ""
		return
	cooldown = maxf(0,cooldown-delta)
	if state == world.campaign.State.UNDERCRYPT:
		if rel.z < -112:
			set_intensity(0.65)
			if rel.x > 5 and absf(rel.z+136)<7: scare("witness")
		elif rel.x < -8 and absf(rel.z+56)<7:
			scare("backflow")
		elif rel.z < -75:
			set_intensity(0.5)
			scare("bier")
		elif rel.z < -33:
			set_intensity(0.35)
			scare("ceiling")
		elif rel.z < -10: scare("watcher")
	elif state == world.campaign.State.REVEALED and world.weather.flash > 0.1:
		set_intensity(0.8)
		scare("colossus")
	elif state == world.campaign.State.ASCENT and world.campaign.reached >= 8:
		set_intensity(0.55)
		scare("mourner")
