extends SceneTree

# The ramps, pads, crates and barrels on the four big vehicle maps: they get placed, the same way
# every build, clear of spawns, and a car ploughing through them sets them off.
const MapCatalog := preload("res://map_catalog.gd")

var game
var frame := 0
var passed := 0
var failed := 0
var maps := [MapCatalog.DUSTBOWL, MapCatalog.LOWLINE, MapCatalog.BLACKWATER_LOCK, MapCatalog.VICE_DISTRICT]
var index := 0
var at := 0
var first := {}
var round := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _check(label: String, ok: bool) -> void:
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", label])
	if ok:
		passed += 1
	else:
		failed += 1

func _build() -> void:
	game.arena_choice = maps[index]
	game.mp.vehicles_on = true
	game.mp.configure(false, 0, 0, false)
	game._build_arena()
	game._start_match()
	at = 0

func _physics_process(_delta: float) -> bool:
	if game == null or game.warming:
		return false
	frame += 1
	if frame == 1:
		_build()
		return false
	at += 1
	var name_: String = MapCatalog.NAMES[maps[index]]
	var ground = game.arena_root.get_node_or_null("Playground")
	if at == 10:
		var layout: Array = [ground.ramps, ground.pads.size(), ground.props.size()]
		if round == 0:
			first = {"layout": layout, "spot": ground.props[0].pos if not ground.props.is_empty() else Vector3.ZERO}
			_check("%s has ramps, pads and things to smash (%d ramps, %d pads, %d props)" % [name_, layout[0], layout[1], layout[2]], layout[0] >= 3 and layout[1] >= 3 and layout[2] >= 8)
			round = 1
			_build()
		else:
			_check("%s builds the same layout again" % name_, layout == first.layout and ground.props[0].pos.is_equal_approx(first.spot))
			var car = game.riding.manager.all()[0]
			var prop: Dictionary = ground.props[0]
			car.global_position = prop.pos + Vector3.UP * 0.7
			car.velocity = -car.global_transform.basis.z * 30.0
	if at == 14:
		_check("%s: a car sets off what it drives into" % name_, ground.smashed >= 1)
		index += 1
		round = 0
		if index >= maps.size():
			print("RESULT playground_check passed=%d failed=%d" % [passed, failed])
			quit(1 if failed > 0 else 0)
			return true
		_build()
	return false
