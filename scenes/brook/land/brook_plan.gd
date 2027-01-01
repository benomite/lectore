class_name BrookPlan
extends RefCounted

const PATH: String = "res://data/brook/place.json"
const BANK: float = 0.55
const OUTSIDE_SINKS: float = 4.0
const SEAM: float = 0.45

static var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
static var brook: PackedVector2Array = VillagePlan.curved(VillagePlan.points(map["brook"]["line"]), VillagePlan.CURVE_STEPS)
static var old_bed: PackedVector2Array = VillagePlan.curved(VillagePlan.points(map["old_bed"]["line"]), VillagePlan.CURVE_STEPS)
static var pond: Vector2 = spot("pond", "at")
static var cell: float = map["cell"]
static var columns: int = map["columns"]
static var rows: int = map["rows"]


static func spot(named: String, inside: String = "") -> Vector2:
	var written: Array = map[named] if inside == "" else map[named][inside]
	return Vector2(written[0], written[1])


static func ground() -> Rect2:
	return Rect2(spot("corner"), Vector2(columns, rows) * cell)


static func middle_of(column: int, row: int) -> Vector2:
	return spot("corner") + Vector2(column + 0.5, row + 0.5) * cell


static func height_at(where: Vector2) -> float:
	var pond_gap: float = distance_to_pond(where)
	var shelf: float = map["pond"]["raised"] * (1.0 - smoothstep(0.5, 1.7, pond_gap))
	var land: float = -where.y * map["slope"] + shelf + _roll(where) - map["pond"]["deep"] * (1.0 - smoothstep(-1.0, 0.15, pond_gap))
	var dug: float = maxf(_dug(where, brook, map["brook"]), _dug(where, old_bed, map["old_bed"]) - _plug(where))
	return land - dug


static func outside_height_at(where: Vector2) -> float:
	var far: float = maxf(0.0, where.length() - 24.0)
	var land: float = height_at(where) + far * 0.07 * (1.0 + 0.5 * sin(where.angle() * 3.0 + 1.0))
	return land - (OUTSIDE_SINKS if ground().grow(-SEAM).has_point(where) else 0.0)


static func distance_to_brook(where: Vector2) -> float:
	return distance_to(brook, where) - map["brook"]["half_width"]


static func distance_to_old_bed(where: Vector2) -> float:
	return distance_to(old_bed, where) - map["old_bed"]["half_width"]


static func distance_to_pond(where: Vector2) -> float:
	return where.distance_to(pond) - map["pond"]["reach"]


static func distance_to_water(where: Vector2) -> float:
	return minf(distance_to_brook(where), distance_to_pond(where))


static func pond_level() -> float:
	return -pond.y * map["slope"] + map["pond"]["raised"] - map["pond"]["brim"]


static func distance_to(line: PackedVector2Array, where: Vector2) -> float:
	var nearest: float = INF
	for i: int in line.size() - 1:
		nearest = minf(nearest, where.distance_to(Geometry2D.get_closest_point_to_segment(where, line[i], line[i + 1])))
	return nearest


static func _dug(where: Vector2, line: PackedVector2Array, bed: Dictionary) -> float:
	return bed["deep"] * (1.0 - smoothstep(-0.1, BANK, distance_to(line, where) - bed["half_width"]))


static func _plug(where: Vector2) -> float:
	var plug: Array = map["plug"]
	return plug[3] * (1.0 - smoothstep(plug[2] * 0.6, plug[2], where.distance_to(Vector2(plug[0], plug[1]))))


static func _roll(where: Vector2) -> float:
	return 0.05 * sin(where.x * 0.9 + 1.0) * sin(where.y * 0.7) if distance_to_pond(where) > 1.0 else 0.0
