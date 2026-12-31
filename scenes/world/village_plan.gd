class_name VillagePlan
extends RefCounted

const MAP_PATH: String = "res://data/village_map.json"
const STREET_WIDTH: float = 3.0
const CURVE_STEPS: int = 3
const SQUARE_CENTRE: Vector2 = Vector2.ZERO
const ROUNDED_CORNERS: float = 1.8

static var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
static var bounds: Rect2 = _area(map["bounds"])
static var edges: Rect2 = _area(map["edges"])
static var enclosure: Array[PackedVector2Array] = walls(map["enclosure"])
static var square: Array[Vector3] = spots(map["square"])
static var pond: Rect2 = _area(map["pond"])
static var river: RiverCourse = RiverCourse.new(map["river"], crossings_of_kind(RiverCrossing.BRIDGE))
static var houses: Dictionary = _stands_of(map["places"])
static var house_footprints: Dictionary = _footprints_of(map["places"])
static var church: Vector3 = _stand_of(map["church"])
static var church_footprint: Rect2 = _area(map["church"]["footprint"])
static var streets: Dictionary = _bends_of(map["streets"])


static func street(street_name: String) -> PackedVector2Array:
	return curved(streets[street_name], CURVE_STEPS)


static func curved(bends: PackedVector2Array, steps: int) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in bends.size() - 1:
		var before: Vector2 = bends[maxi(i - 1, 0)]
		var after: Vector2 = bends[mini(i + 2, bends.size() - 1)]
		for step: int in steps:
			line.append(bends[i].cubic_interpolate(bends[i + 1], before, after, float(step) / steps))
	line.append(bends[-1])
	return line


static func crossing(crossing_name: String) -> RiverCrossing:
	return RiverCrossing.new(map["crossings"][crossing_name])


static func crossings_of_kind(kind: String) -> Array[RiverCrossing]:
	var found: Array[RiverCrossing] = []
	for spec: Dictionary in (map["crossings"] as Dictionary).values():
		if spec["kind"] == kind:
			found.append(RiverCrossing.new(spec))
	return found


static func field(field_name: String) -> Rect2:
	return _area(map["fields"][field_name]["area"])


static func points(written: Array) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	for spot: Array in written:
		line.append(Vector2(spot[0], spot[1]))
	return line


static func walls(written: Array) -> Array[PackedVector2Array]:
	var read: Array[PackedVector2Array] = []
	for wall: Array in written:
		read.append(points(wall))
	return read


static func spots(written: Array) -> Array[Vector3]:
	var read: Array[Vector3] = []
	for spot: Array in written:
		read.append(Vector3(spot[0], spot[1], spot[2]))
	return read


static func rows(written: Array) -> Array[Vector4]:
	var read: Array[Vector4] = []
	for row: Array in written:
		read.append(Vector4(row[0], row[1], row[2], row[3]))
	return read


static func distance_to_water(spot: Vector2) -> float:
	return minf(river.distance_to(spot), distance_to_pond(spot))


static func distance_to_pond(spot: Vector2) -> float:
	var half: Vector2 = pond.size * 0.5
	return (((spot - pond.get_center()) / half).length() - 1.0) * minf(half.x, half.y)


static func smooth_union(nearest: float, other: float) -> float:
	var blend: float = maxf(ROUNDED_CORNERS - absf(nearest - other), 0.0) / ROUNDED_CORNERS
	return minf(nearest, other) - blend * blend * ROUNDED_CORNERS * 0.25


static func _area(written: Array) -> Rect2:
	return Rect2(written[0], written[1], written[2], written[3])


static func _stand_of(building: Dictionary) -> Vector3:
	return Vector3(building["at"][0], building["at"][1], building["yaw"])


static func _stands_of(places: Dictionary) -> Dictionary:
	var stands: Dictionary = {}
	for place: String in places:
		stands[place] = _stand_of(places[place])
	return stands


static func _footprints_of(places: Dictionary) -> Dictionary:
	var footprints: Dictionary = {}
	for place: String in places:
		footprints[place] = _area(places[place]["footprint"])
	return footprints


static func _bends_of(written: Dictionary) -> Dictionary:
	var bends: Dictionary = {}
	for street_name: String in written:
		bends[street_name] = points(written[street_name]["line"])
	return bends
