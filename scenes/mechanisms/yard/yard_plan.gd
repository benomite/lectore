class_name YardPlan
extends RefCounted

const PATH: String = "res://data/mechanisms/yard.json"
const BANK: float = 1.1
const POND_DEEP: float = 0.5
const POND_LEVEL: float = -0.14
const HILLS_RISE: float = 0.07

static var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))

static var _sculpted: ReliefMesh


static func spot(named: String) -> Vector2:
	return _point(map[named])


static func points(listed: Array) -> PackedVector2Array:
	return PackedVector2Array(listed.map(_point))


static func bounds() -> Rect2:
	var edges: Array = map["bounds"]
	return Rect2(edges[0], edges[1], edges[2], edges[3])


static func relief() -> ReliefMesh:
	if _sculpted == null:
		_sculpted = ReliefMesh.new(_sculpt, distance_to_water, Rect2(-15.0, -12.0, 27.0, 24.0))
	return _sculpted


static func height_at(where: Vector2) -> float:
	return relief().height_at(where)


static func on_ground(where: Vector2, above: float = 0.0) -> Vector3:
	return Vector3(where.x, height_at(where) + above, where.y)


static func depth_at(where: Vector2) -> float:
	return maxf(0.0, _level_at(where) - height_at(where)) if distance_to_water(where) < 0.3 else 0.0


static func distance_to_brook(where: Vector2) -> float:
	return absf(where.x - map["brook"]["middle"]) - map["brook"]["half_width"]


static func distance_to_pond(where: Vector2) -> float:
	return where.distance_to(Vector2(map["pond"][0], map["pond"][1])) - map["pond"][2]


static func distance_to_water(where: Vector2) -> float:
	return minf(distance_to_brook(where), distance_to_pond(where))


static func _point(written: Array) -> Vector2:
	return Vector2(written[0], written[1])


static func _level_at(where: Vector2) -> float:
	return map["brook"]["level"] if distance_to_brook(where) < distance_to_pond(where) else POND_LEVEL


static func _sculpt(where: Vector2) -> float:
	var beyond: float = maxf(0.0, where.length() - map["flat_within"])
	var hills: float = beyond * HILLS_RISE * (1.0 + 0.5 * sin(where.angle() * 3.0))
	var brook: float = lerpf(map["brook"]["bed"], hills, smoothstep(-BANK, 0.25, distance_to_brook(where)))
	return brook - POND_DEEP * (1.0 - smoothstep(-0.7, 0.3, distance_to_pond(where)))
