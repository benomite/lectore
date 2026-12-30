class_name VillageRelief
extends RefCounted

const MOUNDS: Array[Vector4] = [
	Vector4(-33.0, -7.0, 19.0, 5.2), Vector4(26.0, -12.0, 13.0, 3.6), Vector4(-16.0, 14.5, 12.0, 2.3), Vector4(16.0, 14.5, 12.0, 2.5),
	Vector4(-36.0, 25.0, 19.0, 5.0), Vector4(-9.0, -27.0, 14.0, 3.6), Vector4(14.0, -27.0, 14.0, 2.4), Vector4(24.0, 31.0, 15.0, 3.2),
]
const NORTH_SLOPE_FROM: float = -12.0
const NORTH_SLOPE_TO: float = -46.0
const NORTH_SLOPE_HEIGHT: float = 5.5
const COUNTRYSIDE_RISE: float = 0.11
const COUNTRYSIDE_HIGHEST: float = 8.0
const ROLLING: float = 0.45
const FLAT_SQUARE_RADIUS: float = 9.0
const SQUARE_FADES_OVER: float = 11.0
const VALLEY_FADES_OVER: float = 12.0

const BANK_WIDTH: float = 1.5
const SHORE_LIP: float = 0.05
const BED_DEPTH: float = 1.35
const BED_SLOPE_WIDTH: float = 1.3
const RIVER_LEVEL: float = -0.5
const POND_GROUND: float = -1.3
const POND_LEVEL: float = POND_GROUND - 0.4
const POND_VALLEY: float = 9.0

const PAD_RADIUS: float = 3.1
const PAD_FADES_OVER: float = 3.4
const PAD_BEHIND_THE_DOOR: float = 1.8

const BRIDGE_HALF: Vector2 = Vector2(3.3, 1.75)
const DECK_TOP: float = 0.36
const DECK_FALL: float = 0.3

static var _sculpted: ReliefMesh = null


static func height_at(spot: Vector2) -> float:
	return sculpted().height_at(spot)


static func sculpted() -> ReliefMesh:
	if _sculpted == null:
		var pond: Rect2 = VillagePlan.POND.grow(BANK_WIDTH)
		var river: Rect2 = VillagePlan.river_bounds().grow(BANK_WIDTH)
		_sculpted = ReliefMesh.new(sculpt, VillagePlan.VILLAGE, [Vector2(pond.position.x, pond.end.x), Vector2(river.position.x, river.end.x)], [Vector2(pond.position.y, pond.end.y)])
	return _sculpted


static func walk_height_at(spot: Vector2) -> float:
	return maxf(height_at(spot), _deck_height_at(spot))


static func on_ground(spot: Vector3) -> Vector3:
	return Vector3(spot.x, spot.y + height_at(Vector2(spot.x, spot.z)), spot.z)


static func on_walkway(spot: Vector3) -> Vector3:
	return Vector3(spot.x, walk_height_at(Vector2(spot.x, spot.z)), spot.z)


static func all_on_ground(spots: Array[Vector3]) -> Array[Vector3]:
	var seated: Array[Vector3] = []
	for spot: Vector3 in spots:
		seated.append(on_ground(spot))
	return seated


static func water_level_at(spot: Vector2) -> float:
	return POND_LEVEL if VillagePlan.distance_to_pond(spot) < VillagePlan.distance_to_river(spot) else RIVER_LEVEL


static func water_depth_at(spot: Vector2) -> float:
	return maxf(water_level_at(spot) - walk_height_at(spot), 0.0) if VillagePlan.distance_to_water(spot) < 0.0 else 0.0


static func sculpt(spot: Vector2) -> float:
	return _carved_by_the_water(spot, _levelled_for_the_houses(spot))


static func _hills_at(spot: Vector2) -> float:
	var height: float = NORTH_SLOPE_HEIGHT * smoothstep(NORTH_SLOPE_FROM, NORTH_SLOPE_TO, spot.y)
	for mound: Vector4 in MOUNDS:
		var away: float = spot.distance_squared_to(Vector2(mound.x, mound.y)) / (mound.z * mound.z)
		if away < 1.0:
			height += mound.w * (1.0 - away) * (1.0 - away)
	height += ROLLING * (sin(spot.x * 0.21 + 1.3) * cos(spot.y * 0.17) + 0.6 * sin(spot.x * 0.09 - spot.y * 0.13))
	height += minf(_outside_the_village(spot) * COUNTRYSIDE_RISE, COUNTRYSIDE_HIGHEST) * (0.75 + 0.25 * sin(spot.x * 0.07 + spot.y * 0.05))
	height *= smoothstep(FLAT_SQUARE_RADIUS, FLAT_SQUARE_RADIUS + SQUARE_FADES_OVER, spot.length())
	height *= smoothstep(0.0, VALLEY_FADES_OVER, VillagePlan.distance_to_river(spot))
	return lerpf(POND_GROUND, height, smoothstep(0.0, POND_VALLEY, VillagePlan.distance_to_pond(spot)))


static func _outside_the_village(spot: Vector2) -> float:
	var village: Rect2 = VillagePlan.VILLAGE
	return spot.distance_to(spot.clamp(village.position, village.end))


static func _levelled_for_the_houses(spot: Vector2) -> float:
	var total: float = 0.0
	var level: float = 0.0
	var strongest: float = 0.0
	for pad: Vector3 in _pads():
		var weight: float = 1.0 - smoothstep(PAD_RADIUS, PAD_RADIUS + PAD_FADES_OVER, spot.distance_to(Vector2(pad.x, pad.z)))
		total += weight
		level += weight * pad.y
		strongest = maxf(strongest, weight)
	var natural: float = _hills_at(spot)
	return natural if total <= 0.0 else lerpf(natural, level / total, strongest)


static var _levelled: Array[Vector3] = []


static func _pads() -> Array[Vector3]:
	if _levelled.is_empty():
		for house: Vector3 in VillagePlan.HOUSES.values() + SquareScenery.house_stands():
			var middle: Vector2 = Vector2(house.x, house.y) - Vector2(sin(house.z), cos(house.z)) * PAD_BEHIND_THE_DOOR
			_levelled.append(Vector3(middle.x, _hills_at(middle), middle.y))
	return _levelled


static func _carved_by_the_water(spot: Vector2, ground: float) -> float:
	var shore: float = VillagePlan.distance_to_water(spot)
	if shore > BANK_WIDTH:
		return ground
	var lip: float = water_level_at(spot) + SHORE_LIP
	if shore > 0.0:
		return lerpf(lip, ground, smoothstep(0.0, BANK_WIDTH, shore))
	return lip - BED_DEPTH * sin(minf(-shore / BED_SLOPE_WIDTH, 1.0) * PI * 0.5)


static func _deck_height_at(spot: Vector2) -> float:
	var from_the_middle: Vector2 = Vector2(spot.x - VillagePlan.RIVER_X, spot.y).abs()
	if from_the_middle.x > BRIDGE_HALF.x or from_the_middle.y > BRIDGE_HALF.y:
		return -INF
	var along: float = from_the_middle.x / BRIDGE_HALF.x
	return DECK_TOP - DECK_FALL * along * along
