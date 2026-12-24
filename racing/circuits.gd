extends RefCounted
# Every track a race can be run on. A new one is a map index, a few words and a way to make its line.

const MapCatalog := preload("res://map_catalog.gd")
const Park := preload("res://racing/jurassic_circuit.gd")
const Track := preload("res://racing/track.gd")
const Plan := preload("res://vault/redline_plan.gd")
const Midnight := preload("res://vault/midnight_plan.gd")
const Routes := preload("res://jurassic/routes.gd")

const LIST := [
	{"id": "metro", "name": "METROPOLITAN", "map": MapCatalog.REDLINE_CITY, "about": "Redline City: the south boulevard, the avenue, the centre and the north streets. A bit of everything."},
	{"id": "expressway", "name": "EXPRESSWAY", "map": MapCatalog.REDLINE_CITY, "about": "Redline City: up on the elevated road, round three sides and down through the tunnel. Flat out."},
	{"id": "technical", "name": "TECHNICAL", "map": MapCatalog.REDLINE_CITY, "about": "Redline City: hairpins, a chicane and the overpass. Drift it."},
	{"id": "park", "name": "PARK LOOP", "map": MapCatalog.JURASSIC, "about": "Jurassic Island: main straight, rock gallery, tidal bridge, East Dock, power station, Main Gate."},
	{"id": "wangan", "name": "WANGAN", "map": MapCatalog.MIDNIGHT, "about": "Midnight Interchange: the night expressway. Two long straights, the eastern S and the Kaze tunnel."},
	{"id": "touge", "name": "TOUGE", "map": MapCatalog.MIDNIGHT, "about": "Midnight Interchange: up the pass by hairpins, through the summit tunnel and down. Drift it."},
	{"id": "grand", "name": "MIDNIGHT GRAND", "map": MapCatalog.MIDNIGHT, "about": "Midnight Interchange: the whole thing. Mountain, depot, ramp, expressway and tunnel."},
]

static func entry(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]

# The racing line of track `i`, over the map that is built now.
static func make(i: int, info: Dictionary) -> Track:
	var chosen := entry(i)
	if chosen.id == "park":
		return Park.make(info.terrain)
	var plan = Midnight if chosen.map == MapCatalog.MIDNIGHT else Plan
	var layout: Dictionary = plan.CIRCUITS[chosen.id]
	var track := Track.new()
	track.build_path(plan.line(layout.corners), layout.start)
	if chosen.map == MapCatalog.MIDNIGHT:
		for k in track.points.size():
			track.banks.append(Midnight.bank(track.points, k, true))
	return track

# The map's other roads, as lists of points: a race closes their mouths.
static func branches(i: int) -> Array:
	if entry(i).id == "park":
		return Routes.ROADS
	var list: Array = []
	for road in (Midnight if entry(i).map == MapCatalog.MIDNIGHT else Plan).roads():
		if road.cut or road.name == entry(i).id:
			continue
		var points: Array = Array(road.points)
		if road.closed:
			points.append(points[0])
		list.append(points)
	return list
