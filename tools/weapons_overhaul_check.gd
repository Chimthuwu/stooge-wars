extends SceneTree
# Weapon and combat overhaul: Fred's launcher is gone from every roster, table and map;
# alternate fire works for every gun that has one; the Glaive flies three blades and
# recalls them all; every arena puts out a generous, varied spread of guns; both open
# worlds carry the full roster along their routes.
#   godot --headless --path . --script res://tools/weapons_overhaul_check.gd

var game: Node
var frame := 0
var target
var passed := 0
var failed := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT weapons_overhaul_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.arena_choice = 0

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame == 2:
		game.arena_choice = 0
		game.mp.bot_count = 1
		game.mp.skill = 0
		game._build_arena()
		game.mp.refresh()
	elif frame == 4:
		game._start_match()
	elif frame >= 60 and target == null:
		if game.mp.bots.is_empty():
			return false
		game.game_state = "playing"
		target = game.mp.bots.values()[0]
		_roster_checks()
		_aim_checks()
		_alt_checks()
		_glaive_checks()
		_arena_pickups()
		_world_pickups()
		_finish()
		return true
	if frame > 20000:
		_check("finished within 20000 frames", false)
		_finish()
		return true
	return false

func _own(kind: int) -> void:
	game.owned[kind] = true
	game.ammo[kind] = -1
	game.selected_weapon = kind
	game.target_weapon = kind
	game.switch_state = game.SwitchState.NONE
	game.extras.waits.fill(0.0)
	game.fire_wait = 0.0
	game.rocket_wait = 0.0
	game.flak_wait = 0.0
	game.sniper_wait = 0.0
	game.laser_wait = 0.0

func _roster_checks() -> void:
	_check("22 weapons, Fred removed", game.WEAPON_NAMES.size() == 22 and not game.WEAPON_NAMES.has("FRED'S GRENADE LAUNCHER"))
	_check("no fred kind anywhere", not game.WEAPON_KINDS.has("fred"))
	var extras_names: Array = game.extras.NAMES
	_check("extras roster has no Fred", extras_names.size() == 16 and not extras_names.has("FRED'S GRENADE LAUNCHER"))
	var aim_ok := false
	var alt_ok := false
	var fred_binding := false
	for entry in game.settings.ACTIONS:
		if entry[0] == "aim":
			aim_ok = entry[3] == MOUSE_BUTTON_MIDDLE
		if entry[0] == "alt_fire":
			alt_ok = entry[3] == MOUSE_BUTTON_RIGHT
		if entry[0] == "weapon_16" or "FRED" in str(entry[1]):
			fred_binding = true
	_check("aim defaults to middle mouse", aim_ok)
	_check("alt fire defaults to right mouse", alt_ok)
	_check("no Fred binding remains", not fred_binding)
	_check("alt hints cover the roster", game.ALT_HINTS.size() == game.WEAPON_NAMES.size())

func _aim_checks() -> void:
	_own(0)
	game.aim_toggled = false
	game._update_stance(0.016)
	_check("aim is off until toggled", not game.aiming)
	game.aim_toggled = true
	game._update_stance(0.016)
	_check("aim toggle turns aim on and it stays", game.aiming)
	game._request_weapon_switch(0)
	_check("switching weapons drops toggled aim", not game.aim_toggled)
	# The sniper aims while its alt-fire button (right mouse by default) is held.
	_own(3)
	game.aim_toggled = false
	Input.action_press("alt_fire")
	game._update_stance(0.016)
	_check("sniper aims while right mouse is held", game.aiming)
	Input.action_release("alt_fire")
	game._update_stance(0.016)
	_check("sniper un-aims when right mouse is released", not game.aiming)
	_check("sniper alt hint is aim/scope", game.ALT_HINTS[3] != "")

func _alt_checks() -> void:
	# Rifle burst: one press, three shots staggered by the alt timer.
	_own(0)
	game._fire_alt_selected()
	_check("rifle alt starts a burst", game.rifle_burst_left == 2)
	game._update_alt_fire(0.08)
	game._update_alt_fire(0.08)
	_check("rifle burst finishes", game.rifle_burst_left == 0)
	# Launcher airburst rocket, then mid-flight detonation on the next alt press.
	_own(1)
	game._fire_rocket_alt()
	_check("launcher alt launches an airburst rocket", game.projectiles.size() == 1 and game.projectiles[0].get("alt", false))
	game._fire_rocket_alt()
	_check("launcher alt detonates its rocket", game.projectiles.is_empty())
	# Flak slug.
	_own(2)
	game._fire_alt_selected()
	_check("flak alt fires a slug", game.flak_pellets.any(func(p): return p.get("slug", false)))
	# Sniper alt is deliberately empty (scope is its alternate identity).
	_own(3)
	game._fire_alt_selected()
	_check("sniper alt does nothing", game.sniper_wait <= 0.0)
	# Laser charged discharge.
	_own(4)
	game.laser_charge = 0.8
	game._laser_alt_release()
	_check("laser alt releases a charged shot", game.laser_charge == 0.0 and game.laser_wait > 0.0)
	# Extras alt smoke: every slot fires or acts without a crash, with its own state.
	_own(5)
	game.extras.alt_fire(5)
	_check("nailgun has no alt fire (the super nailgun is its own gun)", game.extras.waits[0] == 0.0)
	game.owned[15] = true
	game.ammo[15] = 40
	game.extras.fire(15)
	_check("the super nailgun fires its three-nail burst", game.extras.waits[10] > 0.0)
	_own(6)
	game.extras.alt_fire(6)
	_check("nailer alt stream fires", game.extras.waits[1] > 0.0)
	_own(7)
	game.extras.alt_fire(7)
	_check("arc alt fires", game.extras.waits[2] > 0.0)
	_own(8)
	game.extras.alt_fire(8)
	_check("grenadier alt throws a short-fuse grenade", game.extras.bolts.any(func(b): return b.kind == "grenade" and b.life < 2.0))
	_own(9)
	game.extras.alt_fire(9)
	_check("plasma alt fires rapid bolts", game.extras.bolts.any(func(b): return b.kind == "plasma_bolt"))
	_own(10)
	game.extras.alt_fire(10)
	_check("saw alt launches a denial disc", game.extras.bolts.any(func(b): return b.kind == "saw_denial"))
	_own(13)
	game.extras.alt_fire(13)
	_check("thumper alt radial pulse fires", game.extras.waits[8] > 0.0)

# The blades that pass through bodies (glaive, lodged saw disc) must cut the people of the map too.
func _civilian_cuts() -> void:
	var stub := GDScript.new()
	stub.source_code = "extends Node3D\nvar alive := true\nvar hurt_total := 0\nfunc civilian_hurt(amount, _o, _h := false):\n\thurt_total += amount\n"
	stub.reload()
	var person: Node3D = stub.new()
	game.add_child(person)
	person.global_position = game.player.global_position + Vector3(0, 0, -6)
	# A real crowd is a node with a `people` list; stand one in.
	var crowd_stub := GDScript.new()
	crowd_stub.source_code = "extends Node\nvar people: Array = []\nfunc splash(_a, _b, _c): pass\nfunc reset(): pass\n"
	crowd_stub.reload()
	var fake: Node = crowd_stub.new()
	fake.people = [person]
	fake.add_to_group("civilians")
	game.add_child(fake)
	var node := Node3D.new()
	game.add_child(node)
	node.global_position = person.global_position
	var b := {"kind": "glaive", "mine": true, "back": false, "hits": {}, "start": node.global_position, "v": Vector3(0, 0, 1), "life": 3.0, "bounces": 0}
	game.extras._step_glaive(b, node, 0.016)
	_check("a glaive cuts a civilian", person.hurt_total > 0)
	person.hurt_total = 0
	var d := {"kind": "saw_denial", "mine": true, "stuck": true, "hits": {}, "v": Vector3.ZERO, "life": 3.0, "bounces": 0}
	game.extras._step_saw_denial(d, node, 0.016)
	_check("a lodged saw disc cuts a civilian", person.hurt_total > 0)
	for n in [node, fake, person]:
		n.queue_free()

func _glaive_checks() -> void:
	_own(12)
	game.extras.fire(12)
	game.extras.waits[7] = 0.0
	game.extras.fire(12)
	game.extras.waits[7] = 0.0
	game.extras.fire(12)
	print("INFO glaive bolts after 3 fires: ", game.extras.bolts.filter(func(b): return b.kind == "glaive").map(func(b): return [str(b.get("back", "?")), str(b.get("owner", "?"))]))
	var out_n: int = game.extras.bolts.filter(func(b): return b.kind == "glaive" and not b.back).size()
	_check("glaive throws three blades", out_n == 3)
	_check("glaive HUD shows three outbound", game.extras.glaive_slots().count("out") == 3)
	game.extras.waits[7] = 0.0
	game.extras.fire(12)
	var out4: int = game.extras.bolts.filter(func(b): return b.kind == "glaive" and not b.back).size()
	_check("a fourth blade is refused", out4 == 3)
	game.extras.waits[7] = 0.0
	game.extras.alt_fire(12)
	_check("alt recalls all blades", game.extras.bolts.filter(func(b): return b.kind == "glaive" and b.back).size() == 3)
	# Let them fly home: every slot must free itself, none may stick.
	for i in 240:
		game.extras.update(0.05)
		if game.extras.bolts.filter(func(b): return b.kind == "glaive").is_empty():
			break
	_check("all blades come home and free their slots", game.extras.bolts.filter(func(b): return b.kind == "glaive").is_empty())
	_check("glaive HUD back to three free", game.extras.glaive_slots() == ["free", "free", "free"])
	# Natural return: no recall, the player walks off while the blade is out. It must come back by itself.
	game.extras.waits[7] = 0.0
	game.extras.fire(12)
	var walked := 0.0
	var step_t := 0.0
	while step_t < 8.0 and not game.extras.bolts.filter(func(b): return b.kind == "glaive").is_empty():
		game.player.global_position += Vector3(6.0 * 0.016, 0, 0)
		game.extras.update(0.016)
		step_t += 0.016
	_check("a glaive left alone comes back to a moving player (%.1f s)" % step_t, game.extras.bolts.filter(func(b): return b.kind == "glaive").is_empty())
	_civilian_cuts()
	# Sticky mines: alt detonates everything laid.
	_own(11)
	game.extras.fire(11)
	game.extras.waits[6] = 0.0
	game.extras.fire(11)
	print("INFO sticky bolts after 2 fires: ", game.extras.bolts.filter(func(b): return b.kind == "sticky").size())
	var laid: int = game.extras.bolts.filter(func(b): return b.kind == "sticky").size()
	game.extras.waits[6] = 0.0
	game.extras.alt_fire(11)
	_check("sticky alt detonates deployed mines", laid == 2 and game.extras.bolts.filter(func(b): return b.kind == "sticky").size() == 0)

func _arena_pickups() -> void:
	for arena in MapCatalog.arenas():
		game.arena_choice = arena
		game._build_arena()
		game._place_pickups()
		var kinds: Array = game.pickups.map(func(p): return p.kind).filter(func(k): return game.WEAPON_KINDS.has(k))
		if arena == MapCatalog.VICE_DISTRICT:
			var guns: Array = game.pickups.filter(func(p): return game.WEAPON_KINDS.has(p.kind))
			var positions := {}
			for pickup in guns: positions[pickup.origin] = true
			_check("Vice has at least 27 separate gun locations", positions.size()==guns.size() and guns.size()>=27)
			_check("Vice has guns in both motor pools", guns.any(func(p): return p.origin.distance_to(Vector3(-150,0,115))<15) and guns.any(func(p): return p.origin.distance_to(Vector3(150,0,-115))<15))
		var distinct: Array = []
		for k in kinds:
			if not distinct.has(k):
				distinct.append(k)
		print("INFO arena %d (%s): %d gun pickups, %d distinct: %s" % [arena, MapCatalog.name_of(arena), kinds.size(), distinct.size(), ", ".join(distinct)])
		_check("arena %s is generously armed" % MapCatalog.name_of(arena), kinds.size() >= 10 and distinct.size() >= 8)
		_check("arena %s has no Fred" % MapCatalog.name_of(arena), not kinds.has("fred"))

func _world_pickups() -> void:
	for world_i in [MapCatalog.CITY_TO_MOON, MapCatalog.JOURNEY]:
		game.arena_choice = world_i
		game._build_arena()
		var kinds: Array = game.pickups.map(func(p): return p.kind).filter(func(k): return game.WEAPON_KINDS.has(k))
		var distinct: Array = []
		for k in kinds:
			if not distinct.has(k):
				distinct.append(k)
		print("INFO world %d (%s): %d gun pickups placed at build, %d distinct: %s" % [world_i, MapCatalog.name_of(world_i), kinds.size(), distinct.size(), ", ".join(distinct)])
		_check("world %s carries a varied arsenal" % MapCatalog.name_of(world_i), distinct.size() >= 6)
		_check("world %s has no Fred" % MapCatalog.name_of(world_i), not kinds.has("fred"))
		if world_i == MapCatalog.JOURNEY:
			_check("journey climb includes saw, thump and glaive", distinct.has("saw") and distinct.has("thump") and distinct.has("glaive"))
