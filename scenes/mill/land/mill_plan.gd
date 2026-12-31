class_name MillPlan
extends RefCounted

const MAP_PATH: String = "res://data/mill/map.json"
const RIVER_BENDS: int = 5

static var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
static var bounds: Rect2 = _area(map["bounds"])
static var enclosure: Array[PackedVector2Array] = VillagePlan.walls(map["enclosure"])
static var bridge: RiverCrossing = RiverCrossing.new(map["bridge"])
static var river: RiverCourse = RiverCourse.new(map["river"], [bridge])
static var tailrace: PackedVector2Array = VillagePlan.curved(VillagePlan.points(map["tailrace"]), RIVER_BENDS)
static var spillway: PackedVector2Array = VillagePlan.curved(VillagePlan.points(map["spillway"]), RIVER_BENDS)
static var headrace: PackedVector2Array = VillagePlan.points(map["headrace"])
static var sluice_channel: PackedVector2Array = VillagePlan.points(map["sluice_channel"])
static var hollow: Vector3 = _circle(map["hollow"])
static var island: Vector3 = _circle(map["island"])
static var pond_circles: Array[Vector3] = VillagePlan.spots(map["pond"]["circles"])

const HEADRACE_HALF_WIDTH: float = 0.5
const TAILRACE_HALF_WIDTH: float = 0.95
const SPILLWAY_HALF_WIDTH: float = 0.9


static func spot(spot_name: String) -> Vector2:
	var written: Array = map["spots"][spot_name]
	return Vector2(written[0], written[1])


static func facing(spot_name: String) -> float:
	return map["spots"][spot_name][2]


static func house_plot() -> Rect2:
	var plot: Rect2 = _area(map["house"]["footprint"])
	plot.position += house_front()
	return plot


static func house_front() -> Vector2:
	return Vector2(map["house"]["at"][0], map["house"]["at"][1])


static func distance_to_river(at: Vector2) -> float:
	return minf(river.distance_to(at), distance_to_line(at, tailrace) - TAILRACE_HALF_WIDTH)


static func distance_to_pond(at: Vector2) -> float:
	var intake: Array = map["pond"]["intake"]
	var ends: PackedVector2Array = VillagePlan.points([intake[0], intake[1]])
	var nearest: float = distance_to_line(at, ends) - float(intake[2])
	for circle: Vector3 in pond_circles:
		nearest = VillagePlan.smooth_union(nearest, at.distance_to(Vector2(circle.x, circle.y)) - circle.z)
	return nearest


static func distance_to_island(at: Vector2) -> float:
	return at.distance_to(Vector2(island.x, island.y)) - island.z


static func is_in_the_meadow(at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, Enclosure.outline(enclosure))


static func distance_to_footbridge(at: Vector2) -> float:
	var nearest: float = INF
	for deck: Dictionary in map["footbridges"]:
		var away: Vector2 = (at - Vector2(deck["at"][0], deck["at"][1])).abs() - Vector2(deck["half_size"][0], deck["half_size"][1])
		nearest = minf(nearest, away.max(Vector2.ZERO).length() + minf(maxf(away.x, away.y), 0.0))
	return nearest


static func distance_to_spillway(at: Vector2) -> float:
	return minf(distance_to_line(at, spillway) - SPILLWAY_HALF_WIDTH, at.distance_to(Vector2(hollow.x, hollow.y)) - hollow.z)


static func distance_to_water(at: Vector2) -> float:
	return minf(minf(distance_to_river(at), distance_to_pond(at)), distance_to_spillway(at))


static func distance_to_shore(at: Vector2) -> float:
	return maxf(distance_to_water(at), -distance_to_island(at))


static func distance_to_line(at: Vector2, line: PackedVector2Array) -> float:
	var nearest: float = INF
	for i: int in line.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])))
	return nearest


static func heading_along(line: PackedVector2Array, at: Vector2) -> Vector2:
	var nearest: float = INF
	var heading: Vector2 = Vector2.ZERO
	for i: int in line.size() - 1:
		var away: float = at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]))
		if away < nearest:
			nearest = away
			heading = line[i].direction_to(line[i + 1])
	return heading


static func share_along(at: Vector2, line: PackedVector2Array) -> float:
	var length: float = 0.0
	var reached: float = 0.0
	var nearest: float = INF
	for i: int in line.size() - 1:
		var foot: Vector2 = Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
		if at.distance_to(foot) < nearest:
			nearest = at.distance_to(foot)
			reached = length + line[i].distance_to(foot)
		length += line[i].distance_to(line[i + 1])
	return reached / length


static func pond_bounds() -> Rect2:
	var around: Rect2 = Rect2(Vector2(pond_circles[0].x, pond_circles[0].y), Vector2.ZERO)
	for circle: Vector3 in pond_circles:
		around = around.merge(Rect2(circle.x - circle.z, circle.y - circle.z, circle.z * 2.0, circle.z * 2.0))
	var intake: Array = map["pond"]["intake"]
	return around.expand(Vector2(intake[1][0] - intake[2], intake[1][1] + intake[2]))


static func _area(written: Array) -> Rect2:
	return Rect2(written[0], written[1], written[2], written[3])


static func _circle(written: Array) -> Vector3:
	return Vector3(written[0], written[1], written[2])
