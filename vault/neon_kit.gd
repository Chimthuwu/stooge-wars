extends "res://lowline_kit.gd"
# The Lowline kit with the nature models' colours put right: the pack's mint leaves and pink bark
# read as plastic under a warm sky.

const COLOURS := {"leafsGreen": "2c8f52", "leafsDark": "1f6b45", "leafs": "3da055", "woodBark": "8a5c3e", "woodBarkDark": "6b442f", "grass": "4f9e55", "dirt": "a98a78", "stone": "9c98a4",
	"palmBark": "8d7763", "palmDead": "8a6a44", "leafsPalm": "3f8a45"}

func _paint(source: BaseMaterial3D) -> StandardMaterial3D:
	if not COLOURS.has(source.resource_name):
		return super(source)
	var key := ["neon", source.resource_name]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(COLOURS[source.resource_name])
		m.roughness = 0.85
		if source.resource_name.begins_with("leafs"):
			m.set_meta("sway", true)
		_mats[key] = m
	return _mats[key]
