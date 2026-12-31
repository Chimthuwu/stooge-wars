extends RefCounted
# One roster per match. A sleeping district stores small records instead of
# skeletons and physics bodies. Moving between districts never rolls new enemies.
const CELL := 96.0
const WAKE := 118.0
const SLEEP := 166.0
const ACTIVE_LIMIT := 60
const FIRST_ID := 10000
const TYPES := ["shambler","shambler","runner","shambler","brute","shambler","hog_feral","shambler","runner","shambler","kid","shambler","hog_feral","bloater"]
var residents := {}
var most := ACTIVE_LIMIT      # awake at once; the big city's walls cost more to walk along
var wake := WAKE
var cells := {}
var wait := 0.0
var retired := {}
var guard_wait := 0.0
var guards := []
var requests := []

func cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL),floori(at.z / CELL))

func setup(z) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([z.game.mp.match_id, 5661])
	var city: bool = z.game.arena_info.get("ruined", false)
	if city:
		most = 40
		wake = 92.0
	var space: PhysicsDirectSpaceState3D = z.game.get_world_3d().direct_space_state
	for e in z.entries:
		var at: Vector3 = e.position
		if at.distance_to(z.rally) < (52.0 if city else 25.0) or at.y > 9.0: continue
		# The big city's net is close: one in three, and none far under the ground.
		if city and (at.y < -20.0 or rng.randf() > (0.34 if str(e.node).begins_with("ruin") else 0.5)): continue
		if not city and at.y < 0.2 and absf(at.x)>146 and not str(e.zone) == "interior":
			# Keep most of the dead off the middle of the traffic lanes.
			var toward: Vector3 = e.route - at
			toward.y = 0
			at += toward.normalized().cross(Vector3.UP)*rng.randf_range(-10,10)
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.25,at-Vector3.UP*2.0,1))
		if ground.is_empty() or ground.normal.y < 0.78 or absf(ground.position.y-at.y)>0.65: continue
		at = ground.position + Vector3.UP*0.08
		var id := FIRST_ID + residents.size()
		var kind: String = TYPES[rng.randi_range(0,TYPES.size()-1)]
		if (id%5 == 0 if city else at.z < -440 and id%3 == 0): kind = "hog_feral"
		if at.distance_to(z.rally)<45: kind = "shambler"
		if id%71 == 0 and at.distance_to(z.rally)>110: kind = "giant"
		residents[id] = {"at":at,"home":at,"kind":kind,"hp":-1.0,"lost":0,"dead":false}
		_index(id,at)
	z.serial = FIRST_ID + residents.size()
	for c in z.civilians:
		if c.person.has_meta("watch"):
			guards.append({"person":c.person,"reload":0.0,"rounds":5})
	if z.game.mp.authority(): update(z,0.0,true)

func _index(id: int,at: Vector3) -> void:
	var key := cell(at)
	if not cells.has(key): cells[key] = []
	cells[key].append(id)

func _range_sq(at: Vector3,players: Array) -> float:
	var best := INF
	for body in players: best = minf(best,at.distance_squared_to(body.global_position))
	return best

func update(z,dt: float,first := false) -> void:
	if not z.game.mp.authority(): return
	guard_wait -= dt
	if guard_wait <= 0:
		guard_wait = 0.2
		_defend(z)
	wait -= dt
	if wait>0: return
	wait = 0.32
	var players: Array = z._players()
	if players.is_empty(): return
	for id in retired.keys():
		if z.elapsed > retired[id]: retired.erase(id)
	for id in z.actors.keys():
		if not residents.has(id): continue
		var a = z.actors[id]
		if not a.alive or a == z.charger or _range_sq(a.position,players) < SLEEP*SLEEP: continue
		var r: Dictionary = residents[id]
		var at: Vector3 = a.position if a.is_on_floor() else r.home
		if cell(at)!=cell(r.at):
			cells[cell(r.at)].erase(id)
			_index(id,at)
		r.at = at
		r.hp = a.health
		r.lost = a.body.lost
		retired[id] = z.elapsed+1.0
		z.actors.erase(id)
		a.queue_free()
	var budget := mini((18 if first else 5),most-z.actors.size())
	if budget <= 0: return
	var candidates := {}
	for body in players:
		var centre := cell(body.global_position)
		for dx in range(-2,3):
			for dz in range(-2,3):
				for id in cells.get(centre+Vector2i(dx,dz),[]):
					if z.actors.has(id) or residents[id].dead: continue
					var dist: float = body.global_position.distance_squared_to(residents[id].at)
					if dist < wake*wake: candidates[id] = minf(dist,candidates.get(id,INF))
	requests.clear()
	for id in candidates: requests.append([candidates[id],id])
	requests.sort()
	for i in mini(budget,requests.size()):
		var id: int = requests[i][1]
		var r: Dictionary = residents[id]
		var a = z.create(id,r.at,r.kind,"ambient")
		if r.hp > 0:
			a.health = r.hp
			a.mirror_body(r.lost)
		a.state = "DORMANT" if id%4 == 0 else "WANDER"
		a.rotation.y = fposmod(id*2.4,TAU)
		a.next = r.at
		a.think = 0.05*(id%5)
		retired.erase(id)

func patrol(z,a) -> Vector3:
	var r: Dictionary = residents[a.number]
	var dir := Vector3.RIGHT.rotated(Vector3.UP,(a.number+floori(z.elapsed/7.0))*2.39)
	var goal: Vector3 = r.home + dir*5.0
	return goal if z.clear_walk(a.position,goal) else r.home

func _defend(z) -> void:
	for guard in guards:
		var p = guard.person
		if not is_instance_valid(p) or not p.alive or not p.present or not p.visible: continue
		if guard.reload>z.elapsed or p.flee>0: continue
		var muzzle: Vector3 = p.global_position+Vector3.UP*1.33
		var nearest := 28.0
		var target
		var end := Vector3.ZERO
		for a in z.actors.values():
			if not a.alive: continue
			var aim: Vector3 = a.position + Vector3.UP*(0.4 if a.kind.get("low",false) else 1.0)
			var gap := aim.distance_to(muzzle)
			if gap>=nearest: continue
			var ray := PhysicsRayQueryParameters3D.create(muzzle,aim,1 | (1<<11),[p.get_rid()])
			var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider != a and hit.collider != a.hull: continue
			nearest = gap
			target = a
			end = aim
		if target == null: continue
		var direction := (end-muzzle).normalized()
		p.facing = atan2(-direction.x,-direction.z)
		p.rotation.y = p.facing
		z.game._spawn_tracer_beam(muzzle+direction*0.48,end,false,Color("ffc477"))
		z.game._play_cue_3d("rifle",muzzle)
		guard.rounds -= 1
		guard.reload = z.elapsed + (0.76 if guard.rounds>0 else 3.4)
		if guard.rounds == 0: guard.rounds = 5
		target.take(9.0,muzzle,"torso")
		if target.alive: target.hear(muzzle,32.0,true)
