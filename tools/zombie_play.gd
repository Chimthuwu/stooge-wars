extends SceneTree
# A computer survivor plays the Zombie Apocalypse with the real controls, guns and pickups, and reports
# what each wave was like. It is a measuring stick, not a pass/fail test: an average player who backs
# away, shoots what is nearest and in sight, and goes for health when hurt and guns when it has none.
#   godot --headless --fixed-fps 60 --path . --script res://tools/zombie_play.gd
#   ID=lowline  SECS=420  POLICY=move|hold  AIM=0.05 (radians of aim error)  LEVEL=0..2  SHOW=1  FROM=6 (first wave)

const Nav := preload("res://arena_navigation.gd")
var g
var z
var rng := RandomNumberGenerator.new()
var policy := "move"
var aim_error := 0.05
var t := 0.0
var row := {}
var rows := []
var last_hp := 100
var last_ids := {}
var kinds_seen := {}
var popped := 0
var idle_far := 0.0
var samples := 0
var route_goal := Vector3.INF
var goal_wait := 0.0
var shoot_wait := 0.0
var lead := Vector2.ZERO
var stuck := 0.0
var was := Vector3.ZERO

func _initialize() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func opt(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.get_environment(key) != "" else fallback

func fresh() -> Dictionary:
	return {"wave": z.wave, "start": t, "most": 0, "near_most": 0, "hurt": 0, "deaths": 0, "shots": 0, "hunt": 0.0, "quiet": 0.0, "kills0": int(z.kills.get(g.mp.me(), 0))}

func run() -> void:
	await process_frame
	await process_frame
	rng.seed = int(opt("SEED", "5"))
	policy = opt("POLICY", "move")
	aim_error = float(opt("AIM", "0.05"))
	g.mp.difficulty = int(opt("LEVEL", "0"))
	z = g.zombie
	await z.start(opt("ID", "vice_district"))
	while g.loading_match: await process_frame
	for i in 5: await physics_frame
	if not z.active:
		print("RESULT zombie_play did not start")
		quit(1)
		return
	z.lives_total = 99
	# FROM=6 starts at the sixth wave, with the guns a player has found by then.
	var first := int(opt("FROM", "1"))
	if first > 1:
		z.wave = first - 1
		z.phase = "prep"
		z.phase_left = 1.0
		for gun in [1, 2, 3]: g.give_weapon(gun)
	last_hp = g.health
	row = fresh()
	was = g.player.global_position
	for id in z.actors: last_ids[id] = true
	var limit := float(opt("SECS", "420"))
	while t < limit and z.active and not g.mp.match_over:
		await physics_frame
		t += 1.0 / 60.0
		if g.game_state != "playing": g.game_state = "playing"
		think(1.0 / 60.0)
		measure(1.0 / 60.0)
	finish_row()
	if z.hunting:
		for a in z.actors.values():
			if a.alive and a.origin == "wave":
				print("HOLDING ", a.kind_name, " ", a.state, " at ", a.position.snappedf(0.1), " gap %.0f" % a.position.distance_to(g.player.global_position), " speed %.2f" % a.seen_speed, " floor ", a.is_on_floor(), " next ", a.next.snappedf(0.1), " player ", g.player.global_position.snappedf(0.1), " progress %.0f" % a.progress)
	if opt("SHOW", "") != "":
		for a in z.actors.values():
			if a.alive and a.origin == "wave": print("WHERE ", a.kind_name, " ", a.state, " ", a.position.snappedf(0.1), " gap %.0f speed %.1f/%.1f blocked %.1f" % [a.position.distance_to(g.player.global_position), a.seen_speed, a.cruise, a.blocked], " goal ", a.goal.snappedf(1.0), " next ", a.next.snappedf(1.0))
	print("KINDS ", kinds_seen, "  POPPED_IN_VIEW ", popped, "  LIVES_USED ", z._fallen_now() - z._fallen_base)
	print("RESULT zombie_play %s %s waves=%d kills=%d time=%.0f" % [opt("ID", "vice_district"), policy, z.wave, int(z.kills.get(g.mp.me(), 0)), t])
	quit()

func finish_row() -> void:
	row.time = t - row.start
	row.kills = int(z.kills.get(g.mp.me(), 0)) - row.kills0
	rows.append(row)
	print("WAVE %d  %.0fs  size %d  most alive %d  most within 12 m %d  hurt %d  deaths %d  kills %d  last-few hunt %.0fs  nobody within 25 m %.0fs" % [
		row.wave, row.time, row.get("size", 0), row.most, row.near_most, row.hurt, row.deaths, row.kills, row.hunt, row.quiet])

func measure(dt: float) -> void:
	if z.wave != row.wave:
		finish_row()
		row = fresh()
	row.size = maxi(int(row.get("size", 0)), z.wave_total)
	var alive := 0
	var near := 0
	var close := false
	var me: Vector3 = g.player.global_position
	for id in z.actors:
		var a = z.actors[id]
		if not a.alive: continue
		alive += 1
		var gap: float = a.position.distance_to(me)
		if gap < 12.0: near += 1
		if gap < 25.0: close = true
		if not last_ids.has(id):
			last_ids[id] = true
			kinds_seen[a.kind_name] = int(kinds_seen.get(a.kind_name, 0)) + 1
			if a.origin == "wave" and gap < 45.0 and g.camera.is_position_in_frustum(a.position + Vector3.UP) and z.line(me, a.position): popped += 1
	row.most = maxi(row.most, alive)
	row.near_most = maxi(row.near_most, near)
	if z.phase == "wave":
		if z.hunting: row.hunt += dt
		if not close: row.quiet += dt
	if g.health < last_hp: row.hurt += last_hp - g.health
	elif g.health >= 100 and last_hp < 40 and g.player.global_position.distance_to(was) > 8.0:
		row.deaths += 1
		row.hurt += last_hp
	last_hp = g.health
	was = g.player.global_position

func target():
	var me: Vector3 = g.player.global_position
	var best = null
	var cost := 60.0
	for a in z.actors.values():
		if not a.alive: continue
		var gap: float = a.position.distance_to(me)
		if gap < cost and z.line(me, a.position):
			cost = gap
			best = a
	return best

func think(dt: float) -> void:
	goal_wait -= dt
	shoot_wait -= dt
	var me: Vector3 = g.player.global_position
	var foe = target()
	if goal_wait <= 0.0:
		goal_wait = 1.5
		lead = Vector2(rng.randfn(0.0, aim_error), rng.randfn(0.0, aim_error * 0.6))
		pick_goal(me, foe)
	# Where to walk: the goal by the walking graph, or straight back from anything close.
	var way := Vector3.ZERO
	if route_goal.is_finite():
		way = z.hop(me, route_goal) - me
	var push := Vector3.ZERO
	for a in z.actors.values():
		if a.alive:
			var d: Vector3 = me - a.position
			d.y = 0.0
			if d.length() < 7.0: push += d.normalized() * (7.0 - d.length()) / 7.0
	way.y = 0.0
	way = way.normalized() if way.length() > 0.8 else Vector3.ZERO
	if policy != "hold": way += push * 2.2
	var look: Vector3 = way if way.length() > 0.1 else -g.player.global_basis.z
	var pitch := 0.0
	if foe != null:
		var aim: Vector3 = foe.position + Vector3.UP * (0.35 if foe.kind.get("low", false) else 1.25) - g.camera.global_position
		look = aim
		pitch = atan2(aim.y, Vector2(aim.x, aim.z).length()) + lead.y
	g.player.rotation.y = atan2(-look.x, -look.z) + (lead.x if foe != null else 0.0)
	g.camera.rotation.x = pitch
	var local: Vector3 = g.player.global_basis.inverse() * way
	press("move_right", local.x > 0.3)
	press("move_left", local.x < -0.3)
	press("move_forward", local.z < -0.3)
	press("move_back", local.z > 0.3)
	press("sprint", foe == null and way.length() > 0.1)
	if way.length() > 0.1 and Vector2(g.player.velocity.x, g.player.velocity.z).length() < 0.6: stuck += dt
	else: stuck = 0.0
	press("jump", stuck > 0.7 and fmod(stuck, 0.8) < 0.1)
	if stuck > 4.0:
		stuck = 0.0
		route_goal = Vector3.INF
		goal_wait = 0.0
	if foe != null and shoot_wait <= 0.0 and g.switch_state == g.SwitchState.NONE:
		if g.selected_weapon == g.PORTAL_GUN: g._cycle_weapon(g.selected_weapon, 1)
		else:
			g._fire_selected()
			row.shots += 1
	if policy == "best" or true: choose_gun(foe)

func choose_gun(foe) -> void:
	if foe == null or g.switch_state != g.SwitchState.NONE or rng.randf() > 0.02: return
	var gap: float = foe.position.distance_to(g.player.global_position)
	var order: Array = [2, 16, 17, 4, 0, 1] if gap < 9.0 else [4, 15, 6, 0, 3]
	for k in order:
		if g.owned[k] and g.ammo[k] != 0:
			if g.selected_weapon != k: g._request_weapon_switch(k)
			return

func press(action: String, on: bool) -> void:
	if on: Input.action_press(action)
	elif Input.is_action_pressed(action): Input.action_release(action)

func pick_goal(me: Vector3, foe) -> void:
	var guns := 0
	for k in g.owned.size():
		if g.owned[k] and k != 0 and k != g.PORTAL_GUN and g.ammo[k] != 0: guns += 1
	var want := ""
	if g.health < 60: want = "health"
	elif guns < 3 and policy != "hold": want = "gun"
	elif g.ammo.any(func(n): return n == 0 or (n > 0 and n < 6)): want = "ammo"
	var best := Vector3.INF
	var cost := 90.0
	if want != "":
		for data in g.pickups:
			if data.timer > 0.0: continue
			var gun: bool = g.WEAPON_KINDS.has(data.kind)
			if want == "gun" and (not gun or g.owned[g.WEAPON_KINDS[data.kind]]): continue
			if want != "gun" and data.kind != want: continue
			var gap: float = me.distance_to(data.origin)
			if gap < cost and z.reachable(data.origin):
				cost = gap
				best = data.origin
	if best.is_finite():
		route_goal = best
	elif policy == "hold":
		route_goal = z.rally
	elif not route_goal.is_finite() or me.distance_to(route_goal) < 3.0:
		var nodes: Array = z.nav.nodes.values()
		var picks := nodes.filter(func(n): return n.distance_to(me) > 12.0 and n.distance_to(me) < 45.0 and z.reachable(n))
		route_goal = picks[rng.randi() % picks.size()] if not picks.is_empty() else Vector3.INF
