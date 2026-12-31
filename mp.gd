extends Node
# Who is in the match: you, other people and bots, their teams and scores.
# Online, a room relays small messages between up to six people. Each player
# simulates themselves and the longest-standing player also runs the bots. A shooter
# says "I hit you" and the victim applies it. Fine among friends; it does not stop cheats.

const Bot := preload("res://bot.gd")
const Fighter := preload("res://fighter.gd")
const SERVER := "wss://stooge-wars-rooms.chimske.workers.dev/ws"
# Set when someone in the room is running a different map list. Nothing compares map indices across
# the two: a client that reads index 3 as Salvage Yard and a host that reads it as something else
# would fight on two different maps without either noticing.
var catalog_mismatch := false
var room_map := -1
# Invasion co-op: the room plays the survival mode together (host-run aliens, see invasion.gd).
var zombie := false
var zombie_id := "vice_district"
var coop := false
# The host's difficulty for co-op (0 STANDARD, 1 HARD, 2 BRUTAL). Part of the room's rules.
var difficulty := 0

const SEND_EVERY := 0.05
# Other people are drawn this far in the past, so there is usually a newer position to move
# towards. It stretches on a jittery connection.
const MIN_DELAY := 0.08
const MAX_DELAY := 0.3
const COAST := 0.15  # how long to keep someone moving when an update is late
const GONE := Vector3(0, -100000, 0)  # far below the deepest open world
const FIRST_BOT := 101
const MAX_BOTS := 10
const BOT_NAMES := ["SKEALZ", "XC", "MIZMIX", "BREAKER", "VIBEKILLA", "DEREKTILE", "CHIMI", "UNKNOWN", "NEB", "RAGNAROK"]
const TEAM_NAMES := ["NEON GREEN", "NEON PURPLE"]
const TEAM_COLORS := [Color(0.22, 1.0, 0.12), Color(0.68, 0.16, 1.0)]
const FFA_COLORS := [Color(0.75, 0.16, 0.08), Color(0.85, 0.42, 0.08), Color(0.78, 0.68, 0.2), Color(0.6, 0.58, 0.52), Color(0.75, 0.2, 0.45), Color(0.2, 0.62, 0.45)]

signal changed

var game
var socket: WebSocketPeer
var room := ""
var problem := ""
var my_id := 0
var my_slot := 0
var host_id := 0
var send_wait := 0.0
var connect_wait := 0.0
var ping_ms := -1
var ping_wait := 0.0
var room_password := ""
var wanted_arena := -1  # what to play if the room we join turns out to be ours to set up

var teams_mode := false
var my_team := 0
const ParkRules = preload("res://jurassic/rules.gd")
var park_grapple := true    # GRAPPLE on the arena page, every arena
var park_survival := false
var park_losses := 0

func surviving() -> bool:
	return park_survival and game.arena_choice == MapCatalog.JURASSIC

func set_park_rules(survival: bool, grapple: bool) -> void:
	if not authority() or _in_match(): return
	park_survival = survival
	park_grapple = grapple
	if connected():
		send({"t":"rules", "fl":frag_cap, "tl":time_cap, "vh":vehicles_on, "et":env_time, "ew":env_weather})
	changed.emit()

func _take_park_rules(m: Dictionary) -> void:
	if m.has("zm"):
		zombie = preload("zombie_maps.gd").supports(str(m.zm))
		if zombie: zombie_id = str(m.zm)
	if m.has("js") and m.has("jg"):
		park_survival = bool(m.js)
		park_grapple = bool(m.jg)

var bot_count := 1
var skill := 1
var bot_teams: Array = [1, 0, 1, 0, 1, 0, 1, 0, 1, 0]
var peers: Dictionary = {}   # id -> {body, rig, tag, team, playing, position, yaw, crouch, bot}
var bots: Dictionary = {}    # id -> Bot, only on the machine that runs them
var scores: Dictionary = {}  # id -> frags
var team_scores := [0, 0]

# Match rules. 0 means no limit: an unlimited match only ends when the host ends it.
const FRAG_LIMITS := [0, 10, 20, 30, 50, 100]
const TIME_LIMITS := [0, 5, 10, 15, 20, 30]   # minutes
const SCORE_EVERY := 2.0    # how often the host restates scores and the clock
var frag_cap := 0
var time_cap := 0           # minutes
var vehicles_on := true
var env_time := 0           # DYNAMIC, MORNING, MIDDAY, SUNSET, NIGHT (weather/forecast.gd)
var env_weather := 0        # DYNAMIC, CLEAR, OVERCAST, RAIN, THUNDERSTORM, FOG, SHADOW FOG
var admins: Array = []      # people the host has let change the map, the bots and the rules
var cheats_on := false      # whether the console's cheats work for everyone in the room
var match_clock := 0.0      # seconds played in this match; the host's is the truth
var civ_dead: Array = []   # civilians others have killed, not yet applied here
var civ_headless: Dictionary = {}  # which of those lost their head
var match_id := 0           # the host counts restarts, so a late result from an old match is ignored
var match_over := false
var score_wait := 0.0
# Each fighter's deaths, numbered by whoever owns them, so a repeated or late message never
# scores the same death twice.
var deaths: Dictionary = {}       # id -> deaths this machine has sent for it (its own and its bots)
var deaths_seen: Dictionary = {}  # id -> the highest death number received
var fallen: Dictionary = {}       # id -> times they have died this match, for the scoreboard
# The skull (three headshot kills in a row) and who holds it, with the running
# headshot-kill counts behind it. The same death messages reach every machine,
# so the whole room agrees on the holder without extra talk.
var skull_holder := 0
var headstreaks: Dictionary = {}  # id -> headshot kills in a row
var materials: Dictionary = {}
var monkeys: Dictionary = {} # key -> [damage, when]: shared hits on the open worlds' monkeys

func connected() -> bool:
	return my_id > 0

func me() -> int:
	return my_id if connected() else 1

# This machine runs the bots.
func authority() -> bool:
	return not connected() or host_id == my_id

func player_count() -> int:
	var count := 1
	for id in peers:
		if not peers[id].bot:
			count += 1
	return count

# 0 when there is no frag limit.
func frag_limit() -> int:
	return frag_cap

# Seconds left, or -1 when there is no time limit.
func time_left() -> float:
	if time_cap <= 0 or MapCatalog.is_open_world(game.arena_choice):
		return -1.0
	return maxf(0.0, time_cap * 60.0 - match_clock)

func rules_text() -> String:
	if surviving(): return "SURVIVAL   /   3 MIN   /   3 SHARED LIVES"
	var frags := "NO FRAG LIMIT" if frag_cap <= 0 else "FIRST TO %d" % frag_cap
	var time := "NO TIME LIMIT" if time_cap <= 0 else "%d MIN" % time_cap
	return frags + "  •  " + time

# Only the host (or a player alone) decides when a match ends or starts again.
func can_control_match() -> bool:
	return authority()

# ---------------------------------------------------------------- match controls

func can_admin() -> bool:
	return authority() or my_id in admins

func humans() -> Array:
	var out := []
	for id in peers:
		if not peers[id].bot:
			out.append(id)
	out.sort()
	return out

# A change to the running match. The host makes it; anyone with controls asks the host to.
func admin(op: String, value = null) -> void:
	if game.race.active and op != "air":
		return   # a race is set up from its own page; only its weather changes under way
	if authority():
		_do_admin(op, value)
	elif my_id in admins:
		send({"t": "adm", "to": host_id, "op": op, "v": value})

func _do_admin(op: String, value) -> void:
	# Weather and the hour are only looks: any match but an outbreak, which dresses its own, takes them live.
	if op == "air":
		if not zombie and value is Array and value.size() == 2:
			set_air(int(value[0]), int(value[1]))
		return
	if (zombie or surviving()) and op not in ["restart", "end"]: return
	var number := int(value) if (value is int or value is float or value is bool) else 0
	# An invasion runs as it runs: no map, bot or rule change under it, only restart and end.
	var invading: bool = coop or (game.invasion != null and game.invasion.active)
	match op:
		"map":
			if not invading and MapCatalog.is_arena(number):
				game.switch_map(number)
		"bots":
			if not invading:
				configure(teams_mode, number, skill)
		"skill":
			if not invading:
				configure(teams_mode, bot_count, number)
		"teams":
			if not invading:
				configure(number != 0, bot_count, skill)
		"frags":
			if not invading:
				set_rules(number, time_cap, vehicles_on)
		"time":
			if not invading:
				set_rules(frag_cap, number, vehicles_on)
		"vehicles":
			if not invading and (number != 0) != vehicles_on:
				set_rules(frag_cap, time_cap, number != 0)
				game.switch_map(game.arena_choice)
		"cheats":
			cheats_on = number != 0
			_share_admins()
			game._feedback("CHEATS ARE " + ("ON" if cheats_on else "OFF"), 3.0, 3)
			changed.emit()
		"restart":
			game._play_again()
		"end":
			game.end_match_now()

# The host's co-op rules travel with the room, so a late joiner is told once.
func set_difficulty(level: int, share: bool = true) -> void:
	difficulty = clampi(level, 0, 2)
	if share and connected() and authority():
		send({"t": "cfg", "tm": teams_mode, "n": bot_count, "k": skill, "bt": bot_teams, "fl": frag_cap, "tl": time_cap, "vh": vehicles_on, "df": difficulty, "et": env_time, "ew": env_weather})
	changed.emit()

# The hour and weather of the districts that have them. The host chooses for the room.
func set_air(time_choice: int, weather_choice: int, share: bool = true) -> void:
	env_time = clampi(time_choice, 0, 4)
	env_weather = clampi(weather_choice, 0, 6)
	if share and connected() and authority():
		send({"t": "rules", "fl": frag_cap, "tl": time_cap, "vh": vehicles_on, "et": env_time, "ew": env_weather})
	changed.emit()

func set_admin(id: int, allowed: bool) -> void:
	if not authority():
		return
	admins.erase(id)
	if allowed and peers.has(id) and not peers[id].bot:
		admins.append(id)
	_share_admins()
	changed.emit()

func _share_admins(to: int = 0) -> void:
	if not connected() or not authority():
		return
	var message := {"t": "admins", "l": admins, "ch": cheats_on}
	if to > 0:
		message.to = to
	send(message)

func set_rules(frags: int, minutes: int, vehicles: bool, share: bool = true) -> void:
	frag_cap = frags if frags in FRAG_LIMITS else 0
	time_cap = minutes if minutes in TIME_LIMITS else 0
	vehicles_on = vehicles
	if share and connected() and authority():
		send({"t": "rules", "fl": frag_cap, "tl": time_cap, "vh": vehicles_on, "et": env_time, "ew": env_weather})
	changed.emit()

func _take_rules(m: Dictionary) -> void:
	_take_park_rules(m)
	if m.has("et"):
		set_air(int(m.et), int(m.get("ew", 0)), false)
	set_rules(int(m.get("fl", 0)), int(m.get("tl", 0)), bool(m.get("vh", true)), false)

# The host's account of the match, for anyone who missed a message or joined late.
func _score_message() -> Dictionary:
	var list := []
	for id in scores:
		list.append([id, scores[id]])
	return {"t": "sc", "jl": park_losses, "scores": list, "ts": team_scores, "clk": snappedf(match_clock, 0.1), "mid": match_id, "over": match_over}

func _take_scores(m: Dictionary) -> void:
	park_losses = clampi(int(m.get("jl", park_losses)), 0, ParkRules.LIVES)
	var list = m.get("scores", [])
	if list is Array:
		scores.clear()
		for entry in list:
			if entry is Array and entry.size() == 2:
				scores[int(entry[0])] = maxi(0, int(entry[1]))
	var ts = m.get("ts")
	if ts is Array and ts.size() == 2:
		team_scores = [maxi(0, int(ts[0])), maxi(0, int(ts[1]))]
	match_clock = maxf(0.0, float(m.get("clk", match_clock)))

# Runs the match clock. Only the host's clock can end the match; everyone else's is corrected
# by the host's score messages.
func tick_match(delta: float) -> void:
	if match_over:
		return
	match_clock += delta
	if not authority():
		return
	if connected():
		score_wait -= delta
		if score_wait <= 0.0:
			score_wait = SCORE_EVERY
			send(_score_message())
	if surviving():
		if match_clock >= ParkRules.DURATION: game._check_end()
		return
	if zombie or MapCatalog.is_open_world(game.arena_choice): return      # nobody calls time on a walk round the city
	if time_cap > 0 and match_clock >= time_cap * 60.0:
		game._check_end(true)

# A new match: the clock and the death numbers start again.
func begin_match() -> void:
	if zombie and game.zombie: game.zombie.stop()
	park_losses = 0
	match_clock = 0.0
	match_over = false
	score_wait = 0.0
	deaths_seen.clear()
	fallen.clear()
	skull_holder = 0
	headstreaks.clear()
	game.announcer.reset()
	game.hellhogs.clear()
	game.reset_skull()

# The host ends the match for everyone, with its own scores.
func end_match() -> void:
	if not authority() or match_over:
		return
	match_over = true
	if connected():
		var message := _score_message()
		if zombie:
			message.overrun = game.zombie.overrun
		message.t = "end"
		send(message)

# The host starts the match again for everyone.
func restart_match() -> void:
	if not authority():
		return
	match_id += 1
	reset_scores()
	begin_match()
	if connected():
		send({"t": "restart", "mid": match_id, "cv": MapCatalog.VERSION, "a": game.arena_choice})

func team_of(id: int) -> int:
	if id == me():
		return my_team
	if bots.has(id):
		return bots[id].team
	return int(peers[id].team) if peers.has(id) else -1

func hostile(a: int, b: int) -> bool:
	if surviving() and a > 0 and b > 0: return false
	return a != b and (not teams_mode or team_of(a) != team_of(b))

func name_of(id: int) -> String:
	if id == me():
		return game.settings.player_name if game.settings.player_name != "" else "YOU"
	if id >= FIRST_BOT and id < FIRST_BOT + MAX_BOTS:
		return BOT_NAMES[id - FIRST_BOT]
	if not peers.has(id):
		return "SOMEONE"
	var given := str(peers[id].get("name", ""))
	return given if given != "" else "P%d" % (int(peers[id].slot) + 1)

func color_of(id: int) -> Color:
	if teams_mode:
		return TEAM_COLORS[clampi(team_of(id), 0, 1)]
	# In a free for all a person wears the glow they picked; a bot keeps its own place's colour.
	if id == me():
		return Fighter.glow_of(game.settings.match_look())
	if peers.has(id) and not peers[id].bot:
		return Fighter.glow_of(peers[id].look)
	var index := id - FIRST_BOT if id >= FIRST_BOT else 0
	return FFA_COLORS[posmod(index, FFA_COLORS.size())]

func material(color: Color, energy: float = -1.0) -> StandardMaterial3D:
	var key := str([color, energy])
	if not materials.has(key):
		materials[key] = game.ArenaBuilder.create_material(color, 0.3, 0.5, color, energy if energy >= 0.0 else (1.1 if teams_mode else 0.75))
	return materials[key]

func body_of(id: int):
	if id == me():
		return game.player
	if bots.has(id):
		return bots[id].bot
	return peers[id].body if peers.has(id) else null

# 0 when the thing is scenery.
func id_of(body) -> int:
	if body == null:
		return 0
	if body == game.player:
		return me()
	for id in bots:
		if bots[id].bot == body:
			return id
	for id in peers:
		if peers[id].body == body:
			return id
	return 0

# Everybody who is in the match right now.
func fighters() -> Array:
	var list := [me()]
	list.append_array(bots.keys())
	for id in peers:
		if peers[id].playing:
			list.append(id)
	return list

func bodies() -> Array:
	return fighters().map(func(id): return body_of(id))

func enemies_of(id: int) -> Array:
	var list := []
	for other in fighters():
		if hostile(id, other):
			list.append(body_of(other))
	return list

# ---------------------------------------------------------------- match setup

func configure(teams: bool, count: int, level: int, share: bool = true) -> void:
	teams_mode = teams
	bot_count = clampi(count, 0, MAX_BOTS)
	skill = clampi(level, 0, Bot.SKILLS.size() - 1)
	if share and connected() and authority():
		send({"t": "cfg", "tm": teams_mode, "n": bot_count, "k": skill, "bt": bot_teams, "fl": frag_cap, "tl": time_cap, "vh": vehicles_on, "et": env_time, "ew": env_weather})
	refresh()

func set_bot_team(index: int, team: int) -> void:
	bot_teams[index] = clampi(team, 0, 1)
	configure(teams_mode, bot_count, skill)

# A shorter list, from before there were ten bots, fills the first places.
func _take_bot_teams(list) -> void:
	if list is Array:
		for i in mini(list.size(), MAX_BOTS):
			bot_teams[i] = clampi(int(list[i]), 0, 1)

func set_team(team: int) -> void:
	my_team = clampi(team, 0, 1)
	refresh()

# Brings the bots and everyone's colours in line with the settings.
func refresh() -> void:
	materials.clear()
	# Invasion co-op plays people only: the mode has no bots, wherever it is armed.
	var invading: bool = coop or (game.invasion != null and (game.invasion.armed or game.invasion.active))
	if authority() and not zombie and not invading and not surviving():
		for id in peers.keys():
			if peers[id].bot:
				_remove_peer(id)
		for i in range(MAX_BOTS):
			var id := FIRST_BOT + i
			# Bots cannot find their way round the open sky yet.
			if i >= bot_count or MapCatalog.is_open_world(game.arena_choice):
				if bots.has(id):
					bots[id].free_body()
					bots.erase(id)
				continue
			var team: int = bot_teams[i]
			if bots.has(id):
				bots[id].team = team
				bots[id].skill = Bot.SKILLS[skill]
				bots[id].paint(material(color_of_bot(i, team), Fighter.emission_of(Fighter.bot_look(i))))
			else:
				var bot = Bot.new()
				bots[id] = bot
				bot.setup(game, id, team, skill, BOT_NAMES[i], material(color_of_bot(i, team), Fighter.emission_of(Fighter.bot_look(i))))
				scores[id] = int(scores.get(id, 0))
	else:
		for id in bots:
			bots[id].free_body()
		bots.clear()
	for id in peers:
		_paint_peer(id)
	game.refresh_pickups()
	changed.emit()

func color_of_bot(index: int, team: int) -> Color:
	return TEAM_COLORS[team] if teams_mode else FFA_COLORS[posmod(index + 1, FFA_COLORS.size())]

func reset_scores() -> void:
	scores.clear()
	fallen.clear()
	team_scores = [0, 0]
	skull_holder = 0
	headstreaks.clear()

# Puts every bot back on a spawn point.
func respawn_bots() -> void:
	for id in bots:
		bots[id].respawn(spawn_point(id))

func after_start() -> void:
	respawn_bots()

# The spot farthest from enemies, leaning towards your team's end.
func spawn_point(id: int) -> Vector3:
	if is_instance_valid(game.sky_world) and game.sky_world.has_method("waking"):
		return game.sky_world.waking(id)   # a different place every time
	if surviving(): return ParkRules.spawn(my_slot if id == me() else int(peers.get(id, {}).get("slot", 0)))
	if game.arena_info.has("arrival") and not connected() and id == me() and bot_count == 0:
		return game.arena_info.arrival
	if game.arena_info.has("hell_start") and not connected() and id == me():
		return game.arena_info.hell_start
	if zombie and game.zombie and game.zombie.active:
		var away = game.zombie.safe_spawn(id)
		if away != null: return away + Vector3.UP * 0.3
	var home: Vector3 = game.get_player_spawn() if team_of(id) == my_team or not teams_mode else game.get_bot_spawn()
	var points: Array = [game.get_player_spawn(), game.get_bot_spawn()]
	for point in game.arena_info.get("spawn_points", []):
		points.append(point + Vector3.UP * 0.3)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for base in [game.get_player_spawn(), game.get_bot_spawn()]:
		for offset in [Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
			var point: Vector3 = base + offset
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 3.0)
			var wall := PhysicsRayQueryParameters3D.create(base + Vector3.UP, point + Vector3.UP)
			if not space.intersect_ray(query).is_empty() and space.intersect_ray(wall).is_empty():
				points.append(point)
	# Not in the foundry's channels, and not on a jump pad that throws you at once.
	var safe := points.filter(func(p: Vector3):
		return not game.Lava.contains(game.arena_choice, Vector3(p.x, -0.3 if game.arena_choice == game.FOUNDRY else p.y, p.z)) 			and not game.jump_pads.any(func(pad): return p.distance_to(pad.pos) < 2.5))
	if not safe.is_empty():
		points = safe
	var best: Vector3 = home
	var best_value := -INF
	for point in points:
		var nearest := 60.0
		for other in fighters():
			var body = body_of(other)
			if other != id and body and body.position.y > GONE.y * 0.5:
				var gap: float = point.distance_to(body.position)
				if hostile(id, other) or gap < 2.0:
					nearest = minf(nearest, gap)
		var value := nearest + randf() * 4.0
		if teams_mode:
			value -= point.distance_to(home) * 0.4
		if value > best_value:
			best = point
			best_value = value
	return best

# ---------------------------------------------------------------- damage and score

# One fighter hurt another. Whoever owns the victim applies it. `head` marks a
# shot that struck the fighter's head zone.
func hurt(attacker: int, body, amount: int, origin: Vector3, directional: bool = false, feedback: bool = true, head: bool = false) -> void:
	# A vehicle's health is the host's; arena_riding.gd sends the hit there.
	if game.riding and game.riding.is_vehicle(body):
		game.riding.hit(body, amount, attacker, origin)
		return
	# The people who live in the map (and the furniture, which answers the same way): hurt like anyone,
	# but no score, no frag, no team. In a race too: run someone over and they go down.
	if body != null and body.has_method("civilian_hurt"):
		if attacker != 0 and "credit" in body: body.credit = attacker   # a zombie's killer, for the score
		body.civilian_hurt(amount, origin, head)
		return
	# Otherwise a race damages only the cars: no racer is hurt on foot.
	if game.race.active:
		return
	if body != null and body is Node3D and body.get_meta("hellhog", false):
		game.hellhogs.hurt(body, amount, attacker)
		return
	var victim := id_of(body)
	if victim == 0:
		return
	if zombie and attacker > 0 and not hostile(attacker, victim): return
	if surviving() and attacker > 0 and attacker != victim: return
	# The skull sharpens the holder's aim: headshots bite half again as hard.
	if head and skull_holder == attacker and hostile(attacker, victim):
		amount = ceili(amount * 1.5)
	if victim == me():
		game._player_damage(amount, origin, directional, attacker, head)
	elif bots.has(victim):
		bots[victim].damage(amount, origin, directional, feedback, attacker, head)
	else:
		if directional:
			game._play_cue_3d("impact", origin)
		_react_peer(victim, "damage")
		var owner_id := host_id if peers[victim].bot else victim
		send({"t": "hit", "to": owner_id, "v": victim, "by": attacker, "d": amount, "o": [origin.x, origin.y, origin.z], "h": head})

# Called by the machine that owns the victim. `at` is where the body fell,
# taken before its respawn moves it.
func died(victim: int, by: int, head: bool = false, at: Vector3 = Vector3.INF) -> void:
	deaths[victim] = int(deaths.get(victim, 0)) + 1
	if connected():
		var message := {"t": "dead", "v": victim, "by": by, "n": deaths[victim], "mid": match_id, "hs": head}
		if at != Vector3.INF:
			message.x = [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]
		send(message)
	_record(victim, by, head, at)

# A killing shot to the head: the body stays behind without it. Your own you never see.
func _leave_body(victim: int, by: int, at: Vector3, head: bool) -> void:
	if game.riding == null or game.riding.gore == null or not game.riding.gore.is_inside_tree():
		return
	var look: Array
	if victim == me():
		look = game.settings.match_look()
	elif bots.has(victim) or (victim >= FIRST_BOT and victim < FIRST_BOT + MAX_BOTS):
		look = Fighter.bot_look(victim - FIRST_BOT)
	elif peers.has(victim) and not peers[victim].look.is_empty():
		look = peers[victim].look
	else:
		return
	var away := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var killer = body_of(by) if by > 0 and by != victim else null
	if killer != null:
		var line: Vector3 = at - killer.global_position
		line.y = 0.0
		if line.length() > 0.2:
			away = line.normalized()
	game.riding.gore.fallen(at, look, material(color_of(victim), Fighter.emission_of(look)), away, head)

func _react_peer(id: int, event: String) -> void:
	if peers.has(id) and peers[id].has("parts") and peers[id].has("walk"):
		Fighter.react(peers[id].parts, peers[id].walk, event)

# The gun someone is seen holding follows what they shoot.
func _hold_peer(id: int, wire: int) -> void:
	var held: int = {0: 0, 1: 1, 2: 2, 4: 3, 5: 4, 8: 21, 9: 21}.get(wire, wire - 5 if wire >= 10 and wire <= 25 else -1)
	if held >= 0 and not peers[id].bot and not peers[id].parts.is_empty():
		game.Guns.hold(peers[id].parts.get("gun"), held)

func _record(victim: int, by: int, head: bool = false, at: Vector3 = Vector3.INF) -> void:
	game.shrinking.clear(victim)
	game.burning.clear(victim)
	_react_peer(victim, "defeat")
	if at != Vector3.INF:
		_leave_body(victim, by, at, head)
	fallen[victim] = int(fallen.get(victim, 0)) + 1
	if surviving() and authority() and not match_over and victim < FIRST_BOT:
		park_losses += 1
		score_wait = 0.0
	var scored := not zombie and by > 0 and hostile(by, victim) and fighters().has(by) and not match_over
	if scored:
		_react_peer(by, "elimination")
		scores[by] = int(scores.get(by, 0)) + 1
		if teams_mode:
			team_scores[clampi(team_of(by), 0, 1)] += 1
		if by == me():
			game.hud_ui.confirm_kill(head)
			game._feedback("%s ELIMINATED" % name_of(victim), 2.0, 3)
			game._play_cue("elimination")
	game.hud_ui.add_kill(name_of(by) if scored else "", color_of(by) if scored else Color.WHITE, name_of(victim), color_of(victim), head)
	# The skull: headshot kills in a row. A plain kill breaks the run; a death
	# ends it and drops the skull where its holder fell.
	if scored:
		if head:
			headstreaks[by] = int(headstreaks.get(by, 0)) + 1
		else:
			headstreaks[by] = 0
		if skull_holder != by and int(headstreaks.get(by, 0)) >= 3:
			game.grant_skull(by)
	if victim == skull_holder:
		var body = body_of(victim)
		var fell: Vector3 = at if at != Vector3.INF else (body.global_position if body else Vector3.ZERO)
		game.drop_skull(fell)
		skull_holder = 0
		headstreaks[victim] = 0
	elif victim in headstreaks:
		headstreaks[victim] = 0
	game.announcer.on_kill(by if scored else 0, victim, head and scored)
	# A fifth kill without dying (and every fifth after) sends the hellhogs in.
	if scored and int(game.announcer.sprees.get(by, 0)) % 5 == 0 and not MapCatalog.is_open_world(game.arena_choice):
		game.hellhogs.on_streak(by)
	if game.hellhogs.streaker == victim:
		game.hellhogs.clear()
	# Only the host's scores can end a match; a client's copy may be a message behind.
	if authority() and (game.game_state == "playing" or game.game_state == "paused"):
		game._check_end()

# ---------------------------------------------------------------- open world monkeys

# Killed ones come back after a while.
func monkey_damage(key: String) -> float:
	var entry: Array = monkeys.get(key, [0.0, 0])
	return entry[0] if Time.get_ticks_msec() - int(entry[1]) < 180000 else 0.0

func hit_monkey(key: String, damage: float) -> void:
	_count_monkey(key, damage)
	send({"t": "mh", "k": key, "d": damage})

func _count_monkey(key: String, damage: float) -> void:
	monkeys[key] = [monkey_damage(key) + damage, Time.get_ticks_msec()]

func _monkey(key: String):
	for monkey in get_tree().get_nodes_in_group("sky_creatures"):
		if monkey.key == key and not monkey.is_queued_for_deletion():
			return monkey
	return null

# ---------------------------------------------------------------- connection

func join(room_name: String, password: String = "", arena: int = -1) -> void:
	leave()
	wanted_arena = arena
	room_password = password.left(64)
	room = ""
	for letter in room_name.strip_edges().to_lower():
		if letter in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			room += letter
	room = room.left(24)
	if room.is_empty():
		room = "lobby"
	var base := OS.get_environment("STOOGE_SERVER")
	if base.is_empty():
		base = SERVER
	socket = WebSocketPeer.new()
	problem = ""
	connect_wait = 10.0
	if socket.connect_to_url("%s?room=%s%s" % [base, room, "" if room_password.is_empty() else "&pw=" + room_password.uri_encode()]) != OK:
		_drop("Could not start the connection.")
	changed.emit()

var racing := false           # the room plays RACING (racing/director.gd)

func room_mode() -> int:
	return 2 if racing else int(coop)

func _take_mode(value) -> void:
	coop = int(value) == 1
	racing = int(value) == 2

func leave() -> void:
	zombie = false
	if connected():
		park_grapple = game.settings.park_grapple
		park_survival = game.settings.park_survival
	catalog_mismatch = false
	room_map = -1
	coop = false
	racing = false
	difficulty = 0
	if game.portals:
		game.portals.clear_all()
	if socket:
		socket.close()
	socket = null
	my_id = 0
	my_slot = 0
	host_id = 0
	ping_ms = -1
	for id in peers.keys():
		_remove_peer(id)
	reset_scores()
	monkeys.clear()
	admins.clear()
	cheats_on = false
	problem = ""
	refresh()

func _drop(reason: String) -> void:
	var was := connected()
	leave()
	problem = reason
	if was:
		game._feedback("DISCONNECTED FROM ROOM", 3.0, 3)
	changed.emit()

# The web address that lists the rooms in use.
func rooms_url() -> String:
	var base := OS.get_environment("STOOGE_SERVER")
	if base.is_empty():
		base = SERVER
	return base.replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/ws") + "/rooms"

func send(message: Dictionary) -> void:
	if authority() and message.get("t","") in ["arena", "sync", "cfg", "rules", "restart"]:
		message.zm = zombie_id if zombie else ""
		message.js = park_survival
		message.jg = park_grapple
		message.jl = park_losses
		if message.t == "arena" and int(message.get("a", -1)) == MapCatalog.JURASSIC:
			message.mid = match_id
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(message))

func _in_match() -> bool:
	return game.game_state == "playing" or game.game_state == "paused"

# Bots keep going while an online host is paused; alone, pause means pause.
func _physics_process(delta: float) -> void:
	if game.game_state != "playing" and not (connected() and game.game_state == "paused"):
		return
	for id in bots:
		bots[id].tick(delta)
	game._update_bot_projectiles(delta)

func _process(delta: float) -> void:
	_poll(delta)
	# The clock stops for a pause alone; online the match carries on, as the bots do. The big city needs it
	# too: its rain, its weather and its time of day all run on it.
	if (game.arena_choice == MapCatalog.METRO or not MapCatalog.is_open_world(game.arena_choice)) and (game.game_state == "playing" or (connected() and game.game_state == "paused")) and not game.warming:
		tick_match(delta)
	for id in peers:
		var p: Dictionary = peers[id]
		var body: CharacterBody3D = p.body
		body.visible = p.playing
		body.collision_layer = 1 if p.playing else 0
		# Someone in a vehicle seat is placed and posed by arena_riding.gd, not walked along their trail.
		if p.playing and game.riding and game.riding.is_seated(id):
			var vehicle = game.riding.manager.by_id(game.riding.manager.seat_of(id)[0])
			if vehicle and vehicle.kind != "bike":
				body.collision_layer = 0
			p.trail.clear()
			p.offset = INF
			p.was = body.position
			continue
		if p.playing:
			_place_peer(p)
			# Walk the legs by how far they have really moved.
			var moved: Vector3 = body.position - p.was
			if delta > 0.0 and moved.length() < 6.0:
				var detail := 1.0
				if is_instance_valid(game.player):
					var away: float = body.position.distance_to(game.player.position)
					detail = 1.0 if away < 60.0 else (0.25 if away < 120.0 else 0.0)
				Fighter.animate(p.parts, p.walk, moved / delta, delta, detail)
			p.was = body.position
			var stand: float = p.get("height", 1.0)
			var size: float = game.Shrinking.SCALE if game.shrinking.is_small(id) else 1.0
			p.rig.scale = Vector3(size, move_toward(p.rig.scale.y, stand * size * (0.64 if p.crouch else 1.0), delta * 4.0), size)
		else:
			body.position = GONE
	if not connected():
		return
	ping_wait -= delta
	if ping_wait <= 0.0:
		ping_wait = 2.0
		send({"t": "ping", "at": Time.get_ticks_msec()})
	send_wait -= delta
	if send_wait > 0.0:
		return
	# Carry the remainder, or at 60 frames a second this would only send 15 times.
	send_wait = maxf(send_wait + SEND_EVERY, 0.0)
	var stamp := Time.get_ticks_msec()
	var at: Vector3 = game.player.position
	var invasion = game.invasion
	var inv_state = null
	if invasion != null and invasion.active:
		inv_state = [int(invasion.down), snappedf(invasion.grace, 0.1)]
	elif zombie and game.zombie.active:
		inv_state = [int(game.zombie.down), snappedf(game.zombie.grace, 0.1)]
	var outfit: Array = game.settings.match_look()
	send({"t": "s", "p": _packed(at), "y": snappedf(game.player.rotation.y, 0.001),
		"c": game.crouching, "i": _in_match(), "tm": my_team, "ms": stamp, "a": game.arena_choice,
		"cv": MapCatalog.VERSION, "nm": game.settings.player_name,
		"iv": inv_state,
		"rd": int((invasion != null and invasion.active and invasion.readied) or (game.zombie.active and game.zombie.readied)),
		"fate": game.sky_world.biome if game.sky_world else 0, "depth": game.sky_world.depths.unlocked if game.sky_world else 0,
		"lk": outfit.slice(0, 6), "lf": outfit[6], "lx": outfit.slice(7)})
	if authority():
		var list := []
		if _in_match():
			for id in bots:
				var body: CharacterBody3D = bots[id].bot
				list.append([id, _packed(body.position), snappedf(body.rotation.y, 0.001), bots[id].team])
		send({"t": "bs", "l": list, "ms": stamp})

# A peer speaking a different map catalog cannot be played with, whatever index it sends.
func _check_catalog(message: Dictionary) -> void:
	if catalog_mismatch:
		return
	if int(message.get("cv", 1)) == MapCatalog.VERSION:
		return
	catalog_mismatch = true
	changed.emit()
	game._feedback("MAP LIST MISMATCH — EVERYONE NEEDS THE SAME BUILD", 8.0, 3)

# Rooms only start on a map list both ends agree on.
func can_start() -> bool:
	return not catalog_mismatch and (authority() or room_map == game.screen.selection())

func _accept_map(m: Dictionary) -> bool:
	_check_catalog(m)
	var id := int(m.get("a", -1))
	return not catalog_mismatch and (MapCatalog.is_arena(id) or id in MapCatalog.room_worlds())

func _room_selection(m: Dictionary) -> void:
	room_map = -1 if m.get("lobby", false) else int(m.a)
	if not _in_match():
		game.screen.pending_map = int(m.a)
		changed.emit()

func _packed(at: Vector3) -> Array:
	return [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]

func _poll(delta: float) -> void:
	if not socket:
		return
	socket.poll()
	var state := socket.get_ready_state()
	# Send each small update at once instead of waiting to bundle them.
	if state == WebSocketPeer.STATE_OPEN and not connected() and not OS.has_feature("web"):
		socket.set_no_delay(true)
	if state == WebSocketPeer.STATE_CONNECTING or (state == WebSocketPeer.STATE_OPEN and not connected()):
		connect_wait -= delta
		if connect_wait <= 0.0:
			_drop("The room server did not answer.")
			return
	while socket and socket.get_available_packet_count() > 0:
		var message = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if message is Dictionary and message.get("t") is String:
			_receive(message)
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		# A refusal can arrive as only the closing reason.
		match socket.get_close_reason():
			"denied": _receive({"t": "denied"})
			"full": _receive({"t": "full"})
		_drop(problem if not problem.is_empty() else "The connection closed.")

func _vector(value) -> Vector3:
	if value is Array and value.size() == 3:
		var v := Vector3(float(value[0]), float(value[1]), float(value[2]))
		if v.is_finite():
			return v.limit_length(20000.0)  # hell is near -3000, planets are further out
	return Vector3.ZERO

func _move_peer(id: int, at: Vector3, yaw: float, playing: bool, stamp: float) -> void:
	var p: Dictionary = peers[id]
	var now := Time.get_ticks_msec() / 1000.0
	var sent := stamp / 1000.0
	# Don't glide across the level after a respawn.
	if playing and (not p.playing or p.position.distance_to(at) > (25.0 if MapCatalog.is_open_world(game.arena_choice) else 8.0)):
		p.body.position = at
		p.body.rotation.y = yaw
		p.trail.clear()
		p.offset = INF
	# The two clocks differ by a fixed amount plus the trip. The quickest trip seen is
	# the best guess at that; anything slower is jitter.
	var gap := now - sent
	p.offset = gap if is_inf(p.offset) else minf(gap, p.offset + 0.001)
	p.jitter = maxf(gap - p.offset, p.jitter * 0.96)
	if p.trail.is_empty() or sent > p.trail[-1][0]:
		p.trail.append([sent, at, yaw])
		if p.trail.size() > 12:
			p.trail.pop_front()
	p.position = at
	p.yaw = yaw
	p.playing = playing

func _place_peer(p: Dictionary) -> void:
	var trail: Array = p.trail
	if trail.is_empty():
		return
	var wanted: float = Time.get_ticks_msec() / 1000.0 - p.offset - clampf(SEND_EVERY + p.jitter, MIN_DELAY, MAX_DELAY)
	var body: CharacterBody3D = p.body
	while trail.size() > 2 and trail[1][0] <= wanted:
		trail.pop_front()
	var first: Array = trail[0]
	if trail.size() == 1:
		body.position = first[1]
		body.rotation.y = first[2]
		return
	var second: Array = trail[1]
	var span: float = second[0] - first[0]
	var along := clampf((wanted - first[0]) / span, 0.0, 1.0 + COAST / span) if span > 0.0 else 1.0
	var target: Vector3 = first[1].lerp(second[1], along)
	# Ease out of small corrections after coasting past an update.
	body.position = target if body.position.distance_to(target) > 3.0 else body.position.lerp(target, 0.6)
	body.rotation.y = lerp_angle(first[2], second[2], clampf(along, 0.0, 1.0))

func _receive(m: Dictionary) -> void:
	var from := int(m.get("from", 0))
	match m.t:
		"hi":
			my_id = int(m.id)
			my_slot = int(m.slot)
			host_id = int(m.host)
			my_team = my_slot % 2
			reset_scores()
			game.portals.clear_all()
			for other in m.get("peers", []):
				_add_peer(int(other.id), int(other.slot), false)
			refresh()
			# A joining client waits for the versioned host sync.
			if authority():
				room_map = wanted_arena if wanted_arena >= 0 else game.arena_choice
				game.screen.pending_map = room_map
				send({"t": "arena", "a": room_map, "lobby": true, "cv": MapCatalog.VERSION, "iv": room_mode(), "df": difficulty, "et": env_time, "ew": env_weather})
			changed.emit()
		"full":
			problem = "That room is full."
		"denied":
			problem = "Wrong password." if not room_password.is_empty() else "That room needs a password."
		"pong":
			var trip := Time.get_ticks_msec() - int(m.get("at", 0))
			ping_ms = clampi(trip, 0, 9999) if ping_ms < 0 else clampi(roundi(lerpf(ping_ms, trip, 0.4)), 0, 9999)
		"join":
			_add_peer(int(m.id), int(m.slot), false)
			game._feedback("PLAYER %d JOINED" % (int(m.slot) + 1), 2.5, 3)
			refresh()
			if authority():
				var list := []
				for id in scores:
					list.append([id, scores[id]])
				var invasion = game.invasion
				var cooping: bool = coop or (invasion != null and invasion.active)
				var sync := {"t": "sync", "to": int(m.id), "scores": list, "fd": fallen.keys().map(func(id): return [id, fallen[id]]), "ts": team_scores, "a": game.screen.selection() if not _in_match() else game.arena_choice, "lobby": not _in_match(), "cv": MapCatalog.VERSION,
					"tm": teams_mode, "n": bot_count, "k": skill, "bt": bot_teams,
					"fl": frag_cap, "tl": time_cap, "vh": vehicles_on, "et": env_time, "ew": env_weather, "clk": snappedf(match_clock, 0.1), "mid": match_id, "over": match_over,
					"iv": 2 if racing else int(cooping), "df": difficulty}
				if cooping and invasion and invasion.active:
					sync.iw = invasion.wave
					sync.ik = invasion.kills
				send(sync)
				for crowd in game.get_tree().get_nodes_in_group("civilians"):
					send({"t": "civ", "to": int(m.id), "l": crowd.dead_numbers()})
				if game.has_method("share_vehicles"):
					game.share_vehicles(int(m.id))
			_share_admins(int(m.id))
			if authority():
				# Nor what has happened to the monkeys (the newest, to fit one message).
				var hurt_ones := []
				for key in monkeys.keys().slice(-90):
					if monkey_damage(key) > 0.0:
						hurt_ones.append([key, monkey_damage(key)])
				send({"t": "ml", "to": int(m.id), "l": hurt_ones})
			# The newcomer has not seen your portals.
			for slot in 2:
				game.portals.share(slot, int(m.id))
		"leave":
			var id := int(m.id)
			game.portals.drop(id)
			admins.erase(id)
			if authority() and game.riding:
				game.riding.peer_left(id)
			if peers.has(id):
				_remove_peer(id)
				scores.erase(id)
				game._feedback("A PLAYER LEFT", 2.5, 3)
				refresh()
		"host":
			host_id = int(m.id)
			if authority():
				# The bots' deaths are numbered by whoever runs them: carry on from the last number seen.
				for id in deaths_seen:
					deaths[id] = maxi(int(deaths.get(id, 0)), int(deaths_seen[id]))
			refresh()
			if authority() and _in_match():
				respawn_bots()
			if game.has_method("host_changed"):
				game.host_changed()
		"sync":
			if from != host_id or not _accept_map(m):
				return
			for entry in m.get("scores", []):
				if entry is Array and entry.size() == 2:
					scores[int(entry[0])] = int(entry[1])
			for dead in m.get("fd", []):
				fallen[int(dead[0])] = int(dead[1])
			var ts = m.get("ts")
			if ts is Array and ts.size() == 2:
				team_scores = [int(ts[0]), int(ts[1])]
			_take_bot_teams(m.get("bt"))
			_take_rules(m)
			_take_mode(m.get("iv", 0))
			difficulty = clampi(int(m.get("df", 0)), 0, 2)
			if coop and game.invasion and not _in_match():
				game.invasion.net_room(int(m.get("iw", 0)), int(m.get("ik", 0)))
			park_losses = clampi(int(m.get("jl", 0)), 0, ParkRules.LIVES)
			match_id = int(m.get("mid", match_id))
			match_clock = maxf(0.0, float(m.get("clk", 0.0)))
			match_over = bool(m.get("over", false))
			configure(bool(m.get("tm", false)), int(m.get("n", 0)), int(m.get("k", 1)), false)
			_room_selection(m)
		"cfg":
			if from == host_id:
				_take_bot_teams(m.get("bt"))
				if m.has("df"):
					difficulty = clampi(int(m.df), 0, 2)
				if m.has("fl"):
					_take_rules(m)
				configure(bool(m.get("tm", false)), int(m.get("n", 0)), int(m.get("k", 1)), false)
		"rules":
			if from == host_id:
				_take_rules(m)
		"sc":
			if from == host_id and int(m.get("mid", -1)) == match_id and not match_over:
				_take_scores(m)
		"end":
			# The host's result, with the host's scores. One from a match that has since restarted is stale.
			if from != host_id or int(m.get("mid", -1)) != match_id:
				return
			_take_scores(m)
			if zombie and game.zombie.active:
				game.zombie.overrun = bool(m.get("overrun",false))
			match_over = true
			if _in_match():
				game._show_result()
		"adm":
			if authority() and from in admins and peers.has(from):
				_do_admin(str(m.get("op", "")), m.get("v"))
		"admins":
			if from == host_id and m.get("l") is Array:
				var had := my_id in admins
				admins = m.l.map(func(x): return int(x))
				cheats_on = bool(m.get("ch", false))
				if (my_id in admins) != had:
					game._feedback("THE HOST GAVE YOU MATCH CONTROLS  •  ESC" if not had else "THE HOST TOOK BACK MATCH CONTROLS", 4.0, 3)
				changed.emit()
		"arena":
			if from == host_id and _accept_map(m):
				_take_park_rules(m)
				if m.has("et"):
					set_air(int(m.et), int(m.get("ew", 0)), false)
				if int(m.a) == MapCatalog.JURASSIC and not m.get("lobby", false) and int(m.get("mid", match_id)) > match_id:
					match_id = int(m.mid)
					reset_scores()
					begin_match()
				var was_coop := coop
				_take_mode(m.get("iv", 0))
				difficulty = clampi(int(m.get("df", 0)), 0, 2)
				if coop != was_coop:
					refresh()
				if not _in_match() or m.get("lobby", false):
					_room_selection(m)
					return
				room_map = int(m.a)
				var before: int = game.arena_choice
				if bool(m.get("r", false)) and int(m.get("a", -1)) == before:
					game._reload_arena()
				game._set_arena(int(m.get("a", 0)))
				if game.arena_choice != before and _in_match():
					game._feedback("HOST MOVED TO " + game.screen.map_label(game.arena_choice), 3.0, 3)
		"s":
			if peers.has(from):
				var p: Dictionary = peers[from]
				_check_catalog(m)
				if catalog_mismatch or int(m.get("a", -1)) != game.arena_choice:
					p.playing = false
					return
				_move_peer(from, _vector(m.get("p")), float(m.get("y", 0.0)), bool(m.get("i", false)), float(m.get("ms", Time.get_ticks_msec())))
				p.crouch = bool(m.get("c", false))
				var given: String = game.settings.clean_name(str(m.get("nm", "")))
				if not p.bot and given != str(p.get("name", "")):
					p.name = given
					_paint_peer(from)
				if m.has("lk") and not p.bot:
					# `lk` is still the six original values, `lf` the figure added after them, and `lx`
					# the optional extras. A client that predates the extras ignores `lx`; one that
					# receives no `lx` fills in the defaults, which draw the character it always did.
					_dress_peer(from, Fighter.from_wire(m.get("lk"), m.get("lf", 0), m.get("lx", null)))
				if game.sky_world and p.playing and int(m.get("a", -1)) == game.arena_choice:
					p.fate = clampi(int(m.get("fate", 0)), 0, 4)
					var depths = game.sky_world.depths
					if depths.unlocked < clampi(int(m.get("depth", 0)), 0, depths.batches.size()):
						depths._unlock()
				var team := clampi(int(m.get("tm", 0)), 0, 1)
				if team != p.team:
					p.team = team
					refresh()
				# Invasion: whether they are down, and how long their spawn protection runs.
				p.ready = bool(m.get("rd", 0))
				var inv_state = m.get("iv", null)
				if inv_state is Array and inv_state.size() == 2:
					p.down = bool(inv_state[0])
					p.grace = clampf(float(inv_state[1]), 0.0, 10.0)
		"bs":
			if from != host_id or authority():
				return
			var seen := {}
			for entry in m.get("l", []):
				if not (entry is Array and entry.size() == 4):
					continue
				var id := int(entry[0])
				if id < FIRST_BOT or id >= FIRST_BOT + MAX_BOTS:
					continue
				seen[id] = true
				var team := clampi(int(entry[3]), 0, 1)
				if not peers.has(id):
					_add_peer(id, id - FIRST_BOT, true)
					peers[id].team = team
					_paint_peer(id)
				elif team != peers[id].team:
					peers[id].team = team
					_paint_peer(id)
				_move_peer(id, _vector(entry[1]), float(entry[2]), true, float(m.get("ms", Time.get_ticks_msec())))
			for id in peers.keys():
				if peers[id].bot and not seen.has(id):
					_remove_peer(id)
		"ve", "vl", "vo", "vsync", "vt", "vh", "vd", "vx", "vr":
			if game.riding and (from == host_id or peers.has(from)):
				game.riding.receive(m, from)
		"cs", "ce", "cd", "cr":
			if game.arena_choice >= game.SKY and is_instance_valid(game.sky_world) and game.sky_world.critters:
				game.sky_world.critters.net.receive(m, from)
		"mh":
			var key := str(m.get("k", ""))
			var damage := clampf(float(m.get("d", 0.0)), 0.0, 8.0)
			_count_monkey(key, damage)
			var monkey = _monkey(key)
			if monkey:
				monkey.take(damage, false)
		"mm":
			var monkey = _monkey(str(m.get("k", "")))
			if monkey:
				monkey.net_at = Vector3(clampf(float(m.get("x", 0.0)), -monkey.half.x, monkey.half.x), monkey.floor_y, clampf(float(m.get("z", 0.0)), -monkey.half.y, monkey.half.y))
		"ml":
			for entry in m.get("l", []):
				if from == host_id and entry is Array and entry.size() == 2:
					var key := str(entry[0])
					monkeys[key] = [float(entry[1]), Time.get_ticks_msec()]
					var monkey = _monkey(key)
					if monkey:
						monkey.take(float(entry[1]), false)
		"portal":
			var slot := clampi(int(m.get("i", 0)), 0, 1)
			_check_catalog(m)
			if not peers.has(from) or int(m.get("a", -1)) != game.arena_choice:
				return
			if m.has("p"):
				game.portals.place(from, slot, _vector(m.get("p")), _vector(m.get("n")), _vector(m.get("u")))
			else:
				game.portals.remove(from, slot)
		"portal_clear":
			game.portals.drop(from)
		"fx":
			# Shrinking and stepping on travel with the shots (shrinking.gd).
			if m.has("small"):
				var shooter := int(m.get("by", 0))
				var who := int(m.get("small", 0))
				if _in_match() and (shooter == from or (from == host_id and shooter >= FIRST_BOT)) and hostile(shooter, who):
					game.shrinking.apply(who, game.shrinking.TIME)
				return
			if m.has("burn"):
				var lit_by := int(m.get("by", 0))
				if _in_match() and (lit_by == from or from == host_id):
					game.burning.shown(int(m.get("burn", 0)), lit_by, float(m.get("s", 0.0)))
				return
			if m.has("squash"):
				if _in_match():
					game.shrinking.squash(_vector(m.get("squash")))
				return
			_react_peer(from, "fire")
			game.remote_bolt_gun = clampi(int(m.get("g", 0)), 0, game.WEAPON_NAMES.size() - 1)
			if not bots.has(from) and peers.has(from):
				_hold_peer(from, int(m.get("w", 0)))
			game._remote_shot(int(m.get("w", 0)), _vector(m.get("o")), _vector(m.get("d")), from)
		"civ":
			if m.get("h", false) and _in_match():
				civ_headless[int(m.get("i", -1))] = true
			# Kept until the street is there to apply it (a late joiner is still building it).
			if m.has("l") and from == host_id:
				for number in m.l:
					civ_dead.append(int(number))
			elif _in_match():
				civ_dead.append(int(m.get("i", -1)))
		"hit":
			if not _in_match():
				return
			var victim := int(m.get("v", 0))
			var by := int(m.get("by", 0))
			if zombie and (from != host_id or (by > 0 and not hostile(by,victim))): return
			if surviving() and by > 0 and by != victim: return
			# Only the host may speak for a bot; the hogs speak with by 0 from the host.
			if by != from and not (from == host_id and (by >= FIRST_BOT or by == 0 or zombie)):
				return
			var amount := clampi(int(m.get("d", 0)), 0, 100)
			var head := bool(m.get("h", false))
			if victim == me():
				game._player_damage(amount, _vector(m.get("o")), true, by, head)
			elif bots.has(victim):
				bots[victim].damage(amount, _vector(m.get("o")), true, true, by, head)
		"skull":
			# Someone claimed the skull off the ground. Only the claim itself travels.
			var taker := int(m.get("id", 0))
			if taker == from or (taker >= FIRST_BOT and from == host_id):
				skull_holder = taker
				game.skull_taken(taker)
		"dead":
			var victim := int(m.get("v", 0))
			if victim == from or (from == host_id and victim >= FIRST_BOT):
				# The same death told twice, or one from before a restart, scores nothing.
				var number := int(m.get("n", 0))
				if m.has("mid") and int(m.mid) != match_id:
					return
				if m.has("n"):
					if number <= int(deaths_seen.get(victim, 0)):
						return
					deaths_seen[victim] = number
				var body = body_of(victim)
				if body:
					game._spawn_elimination_burst(body.position, true)
				var at := Vector3.INF
				if m.has("x"):
					at = _vector(m.get("x"))
				_record(victim, int(m.get("by", 0)), bool(m.get("hs", false)), at)
		"ia", "ih" when m.has("race"):
			if int(m.get("cv", MapCatalog.VERSION)) == MapCatalog.VERSION:
				game.race.receive(m, from)
		"ia", "ih" when m.has("scrap"):
			if game.arena_info.has("wrecks"): game.arena_info.wrecks.receive(m,from)
		"ia" when m.has("zt"):
			if game.arena_info.has("traffic"): game.arena_info.traffic.receive(m,from)
		"ia", "ih" when m.has("zd"):
			if game.arena_info.has("district"): game.arena_info.district.receive(m,from)
		"ia", "ih" when m.has("za"):
			if zombie: game.zombie.receive(m,from)
		"ia", "ih" when m.has("dx"):
			if is_instance_valid(game.destruction): game.destruction.receive(m, from)
		"ia", "ih" when m.has("park"):
			if game.arena_info.has("wildlife"):
				game.arena_info.wildlife.receive(m, from)
		"ia":
			# The host's alien swarm. Only while an invasion is running here too.
			if from == host_id and not authority() and game.invasion and game.invasion.active:
				game.invasion.net_apply(m, Time.get_ticks_msec())
		"ih":
			# A client's shot against an alien: the host owns the aliens' health.
			if authority() and game.invasion and game.invasion.active and from != my_id:
				game.invasion.net_shot(from, int(m.get("a", 0)), clampf(float(m.get("d", 0.0)), 0.0, 400.0), bool(m.get("h", false)), _vector(m.get("o")))
		"is":
			# A client's explosion: the host decides what it hurts.
			if authority() and game.invasion and game.invasion.active and from != my_id:
				game.invasion.splash(_vector(m.get("o")), clampf(float(m.get("r", 0.0)), 0.5, 30.0), clampf(float(m.get("d", 0.0)), 0.0, 400.0))
		"ie":
			if from == host_id and game.invasion and game.invasion.active:
				game.invasion.net_event(m)
		"restart":
			# Only the host decides when a match starts over.
			if from != host_id or not _accept_map(m) or (game.game_state != "title" and int(m.a) != game.arena_choice):
				return
			_take_park_rules(m)
			match_id = int(m.get("mid", match_id + 1))
			reset_scores()
			begin_match()
			if game.game_state != "title":
				game._start_match()

# ---------------------------------------------------------------- other people

func _remove_peer(id: int) -> void:
	peers[id].body.queue_free()
	peers.erase(id)

# Puts a body of this look on someone, in place of whatever they wore.
func _dress_peer(id: int, look: Array) -> void:
	var p: Dictionary = peers[id]
	if p.look == look and p.get("adult_detail", false) == game.settings.adult_detail:
		return
	p.look = look
	for child in p.rig.get_children():
		p.rig.remove_child(child)
		child.queue_free()
	p.adult_detail = game.settings.adult_detail
	p.parts = Fighter.build(p.rig, look, material(color_of(id), Fighter.emission_of(look)), p.adult_detail)
	p.height = Fighter.height_of(look)
	p.walk = {}
	_paint_peer(id)

func _paint_peer(id: int) -> void:
	var p: Dictionary = peers[id]
	var paint := material(color_of(id))
	for part in p.rig.find_children("*", "MeshInstance3D", true, false):
		if part.has_meta("team_colour"):
			part.material_override = paint
	p.tag.text = name_of(id)
	p.tag.modulate = color_of(id)

func _add_peer(id: int, slot: int, is_bot: bool) -> void:
	if peers.has(id):
		return
	var body := CharacterBody3D.new()
	body.name = "Player%d" % id
	body.position = GONE
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	var rig := Node3D.new()
	body.add_child(rig)
	var tag := Label3D.new()
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.pixel_size = 0.006
	body.add_child(tag)
	game.add_child(body)
	# Shots still hit them, but you walk through: two people arriving on one spot would
	# otherwise climb each other into the sky.
	game.player.add_collision_exception_with(body)
	peers[id] = {"body": body, "rig": rig, "tag": tag, "slot": slot, "team": slot % 2, "playing": false, "position": GONE, "yaw": 0.0, "crouch": false, "bot": is_bot, "trail": [], "offset": INF, "jitter": 0.0, "look": [], "parts": {}, "walk": {}, "was": GONE, "height": 1.0, "down": false, "grace": 0.0}
	scores[id] = int(scores.get(id, 0))
	_dress_peer(id, Fighter.bot_look(id - FIRST_BOT) if is_bot else Fighter.default_look())
