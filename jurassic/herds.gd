extends RefCounted
# Indices are the stable animal IDs in the director. The two predator ranges,
# the meadow, and the satellite prey groups never share a destination.
const GROUPS = [[0], [1], [2,3,4,43], [5,6], [7,8,9,25,26,42], [10,11,12,27,28,44],
	[13,14,29], [15,16,30], [17,46], [18,19,31,32], [20,21,33], [22,23,41], [24],
	[34,35], [36], [37,38], [39,40], [45], [47,48,49], [50,51,52], [53,54,55], [56,57,58]]
const WARN := 2.5
const RUN := 5.5
const REST := 38.0
const OBSERVE := 420.0
const STAGGER := 6.0

var groups := []
var owner
var rng := RandomNumberGenerator.new()
var next_spawn := 0.0
var last_notice := {}
var reminder := 0.0

func reset(director):
	owner = director
	groups.clear()
	rng.seed = 93210
	next_spawn = 0
	last_notice.clear()
	for ids in GROUPS:
		_make_group(ids)
	# Roamers added after the packs carry an explicit herd tag on the director.
	# They get groups of their own, so GROUPS' historical indices and memberships
	# never shift and every appended animal still has a herd.
	var in_group := {}
	for h in groups:
		for id in h.members: in_group[id] = true
	var tagged := {}
	for a in owner.animals:
		if in_group.has(a.number): continue
		var tag = str(owner.herd_tags.get(a.number, "solo%d" % a.number))
		if not tagged.has(tag): tagged[tag] = []
		tagged[tag].append(a.number)
	for tag in tagged:
		_make_group(tagged[tag])

func _make_group(ids):
	var centre = Vector3.ZERO
	for id in ids: centre += owner.animals[id].home
	centre /= ids.size()
	var first = owner.animals[ids[0]]
	var radius = 165.0 if first.kind < 2 else 82.0
	# Tagged roamers on the open ranges graze wider than the penned herds.
	if first.kind >= 2 and not str(owner.herd_tags.get(ids[0], "")).is_empty(): radius = 150.0
	var h = {"id":groups.size(), "members":ids, "centre":centre, "radius":radius,
		"destination":centre, "change":0., "charge":-100., "ready":0.,
		"direction":Vector3.ZERO, "hits":{}, "return_at":0.}
	for id in ids: owner.animals[id].herd = h
	groups.append(h)

func active(h):
	return owner.time < h.charge + WARN + RUN

func trigger(h, source):
	if not owner.game.mp.authority() or h.members.size()<2 or owner.time<h.ready: return false
	var first = owner.animals[h.members[0]]
	if first.spec[10] != "graze": return false
	var middle = Vector3.ZERO
	var count = 0
	for id in h.members:
		var a = owner.animals[id]
		if a.alive:
			middle += a.position
			count += 1
	if count < 2: return false
	middle /= count
	var away = middle - source
	away.y = 0
	if away.length() > 58: return false
	if away.length() < .1: away = Vector3.RIGHT
	h.direction = away.normalized()
	if (middle+h.direction*40).distance_to(h.centre) > h.radius-5:
		h.direction = (h.centre-middle).normalized()
	h.charge = owner.time
	h.ready = owner.time+WARN+RUN+REST
	h.change = owner.time+WARN+RUN
	h.hits.clear()
	for id in h.members:
		var a = owner.animals[id]
		a.target = null
		a.swing = 0
		a.detour = 0
		a.velocity = Vector3.ZERO
	warn(h)
	return true

func warn(h):
	if last_notice.get(h.id,-1) == h.charge: return
	last_notice[h.id] = h.charge
	owner.sound("bellow",h.centre,170,.9)
	if owner.game.player.position.distance_to(h.centre) < 125:
		var local = owner.game.player.basis.inverse()*h.direction
		var side = ("RIGHT" if local.x>0 else "LEFT") if absf(local.x)>absf(local.z) else ("BACK" if local.z>0 else "FORWARD")
		owner.game._feedback("STAMPEDE  /  MOVING "+side+"  /  CLEAR THE PATH",WARN,3)

func tick():
	for h in groups:
		if active(h): continue
		if owner.time < h.change: continue
		var heading = Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var reach = rng.randf_range(10, h.radius*.47)
		h.destination = h.centre+heading*reach
		# Every other stop in the valley is beside the lake.
		if h.centre.z < -460 and rng.randf()<.45:
			var lake = Vector3(-80,30,-665)
			h.destination = h.centre.move_toward(lake+(h.centre-lake).normalized()*153,38)
		h.change = owner.time + rng.randf_range(12,23)
		for id in h.members:
			var a = owner.animals[id]
			if not a.alive or a.target or a.anger>0 or a.kind==7: continue
			a.goal = h.destination + (a.home-h.centre)*.75
			a.memory = h.change-owner.time

func drive(a,dt):
	var h = a.herd
	if not active(h): return false
	var elapsed = owner.time-h.charge
	a.rotation.y = rotate_toward(a.rotation.y,atan2(h.direction.x,h.direction.z),dt*maxf(1.5,a.spec[5]))
	if elapsed<WARN:
		a.play("Roar")
		return true
	var moved = a.advance_ground(a.spec[4],dt)
	if not moved:
		a.rotation.y += (.95 if a.number%2 else -.95)
		moved = a.advance_ground(a.spec[4],dt)
	a.play("Run" if moved else "Idle")
	if moved:
		for id in owner.game.mp.fighters():
			var body = owner.game.mp.body_of(id)
			if not body or h.hits.has(id): continue
			if body.position.distance_to(a.position) < a.spec[1]*a.spec[3]+1.6:
				h.hits[id] = true
				owner.game.mp.hurt(0,body,32,a.position,true,false)
	return true

func can_move(a, point):
	var h = a.herd
	var gap = point.distance_to(h.centre)
	if gap>h.radius and gap>=a.position.distance_to(h.centre) and not a.pursuing_fighter(): return false
	if a.kind == 0 and point.distance_squared_to(Vector3(-750,90,-280)) < 42.0*42.0: return false
	# Street packs can follow people inside. Large animals stay clear of interiors.
	for site in [Vector3(0,32,0), Vector3(-369,32,5), Vector3(521,47.3,528)]:
		if a.kind==1 and a.number>=47: break
		var p = point-site
		if absf(p.x)<(46 if site.x==0 else 14) and absf(p.z)<(25 if site.x==0 else 12): return false
	for id in h.members:
		var b = owner.animals[id]
		if a==b or not b.alive: continue
		var separation = maxf(2.0, (a.spec[3]*a.spec[1]+b.spec[3]*b.spec[1])*1.7)
		var d = b.position.distance_to(point)
		if d<separation and d<a.position.distance_to(b.position): return false
	return true

func safe(a):
	var h = a.herd
	if owner.time < maxf(next_spawn,h.return_at): return false
	for b in owner.animals:
		if b.alive and b.position.distance_to(a.home)<maxf(4.,a.spec[3]*5.): return false
	for id in owner.game.mp.fighters():
		var b = owner.game.mp.body_of(id)
		if not b: continue
		var eye = b.global_position+Vector3.UP*1.65
		if eye.distance_to(h.centre)<120 or eye.distance_to(a.home)<100: return false
		for member in h.members:
			var peer = owner.animals[member]
			if peer.alive and eye.distance_to(peer.position)<76: return false
		if eye.distance_to(a.home) <= OBSERVE+30: return false
	return true

func restore(a):
	if a.alive or a.respawn>0 or not owner.game.mp.authority() or not safe(a): return
	next_spawn = owner.time + 1.
	a.herd.return_at = owner.time + STAGGER
	a.reset()

func events():
	var out = []
	for h in groups:
		if owner.time<h.ready:
			out.append([h.id,snappedf(h.charge,.01),snappedf(h.direction.x,.01),snappedf(h.direction.z,.01)])
	return out

func mirror(rows):
	for row in rows:
		if not row is Array or row.size()!=4 or int(row[0])<0 or int(row[0])>=groups.size(): continue
		var h = groups[int(row[0])]
		h.charge = row[1]
		h.ready = h.charge+WARN+RUN+REST
		h.direction = Vector3(row[2],0,row[3])
		if owner.time < h.charge+WARN: warn(h)
