class_name VillageRelief
extends RefCounted

const MOUNDS: Array[Vector4] = [
	Vector4(-31.0, -9.0, 22.0, 4.6), Vector4(24.0, -13.0, 14.0, 3.0), Vector4(-15.0, 11.0, 11.0, 1.4), Vector4(13.0, 13.0, 13.0, 2.2),
	Vector4(-39.0, 27.0, 20.0, 4.6), Vector4(-6.0, -30.0, 18.0, 3.0), Vector4(14.0, -29.0, 16.0, 3.0), Vector4(24.0, 31.0, 15.0, 3.2),
]
const NORTH_SLOPE_FROM: float = -12.0
const NORTH_SLOPE_TO: float = -46.0
const NORTH_SLOPE_HEIGHT: float = 5.5
const COUNTRYSIDE_RISE: float = 0.11
const COUNTRYSIDE_HIGHEST: float = 8.0
const ROLLING: float = 0.45
const FLAT_SQUARE_RADIUS: float = 12.5
const SQUARE_FADES_OVER: float = 10.0
const VALLEY_FADES_OVER: float = 12.0

const BANK_WIDTH: float = 1.5
const SHORE_LIP: float = 0.05
const BED_DEPTH: float = 1.35
const BED_SLOPE_WIDTH: float = 1.3
const RIVER_LEVEL: float = -0.5
const POND_GROUND: float = -1.3
const POND_LEVEL: float = POND_GROUND - 0.4
const POND_VALLEY: float = 9.0

const PLOT_MARGIN: float = 1.45
const PLOT_FADES_OVER: float = 4.0
const UNDERFOOT: float = 0.05

const ROADBED_RADIUS: float = 2.3
const ROADBED_FADES_OVER: float = 4.2
const VERGE: float = 2.4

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
	return _carved_by_the_water(spot, _levelled_for_the_people(spot))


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


static func _levelled_for_the_people(spot: Vector2) -> float:
	var natural: float = _hills_at(spot)
	var total: float = 0.0
	var level: float = 0.0
	var strongest: float = 0.0
	for terrace: Vector3 in _roadbeds_at(spot) + _plots_at(spot):
		var weight: float = terrace.y / pow(terrace.z + UNDERFOOT, 2.0)
		total += weight
		level += terrace.x * weight
		strongest = maxf(strongest, terrace.y)
	return natural if total <= 0.0 else lerpf(natural, level / total, strongest)


static func _plots_at(spot: Vector2) -> Array[Vector3]:
	var terraces: Array[Vector3] = []
	var plots: Array[BuildingPlot] = _plots()
	for i: int in plots.size():
		var away: float = plots[i].distance_to(spot)
		var weight: float = 1.0 - smoothstep(PLOT_MARGIN, PLOT_MARGIN + PLOT_FADES_OVER, away)
		if weight > 0.0:
			terraces.append(Vector3(_plot_levels[i], weight, away))
	return terraces


static func _roadbeds_at(spot: Vector2) -> Array[Vector3]:
	var terraces: Array[Vector3] = []
	for roadbed: PackedVector3Array in _roadbeds():
		var nearest: Vector3 = _nearest_on(roadbed, spot)
		var away: float = spot.distance_to(Vector2(nearest.x, nearest.z))
		var weight: float = 1.0 - smoothstep(ROADBED_RADIUS, ROADBED_RADIUS + ROADBED_FADES_OVER, away)
		if weight > 0.0:
			terraces.append(Vector3(nearest.y, weight, maxf(away - VillagePlan.STREET_WIDTH * 0.5, 0.0)))
	return terraces


static func _nearest_on(roadbed: PackedVector3Array, spot: Vector2) -> Vector3:
	var nearest: Vector3 = roadbed[0]
	var shortest: float = INF
	for i: int in roadbed.size() - 1:
		var from: Vector2 = Vector2(roadbed[i].x, roadbed[i].z)
		var along: Vector2 = Vector2(roadbed[i + 1].x, roadbed[i + 1].z) - from
		var share: float = clampf((spot - from).dot(along) / along.length_squared(), 0.0, 1.0)
		var away: float = spot.distance_squared_to(from + along * share)
		if away < shortest:
			shortest = away
			nearest = roadbed[i].lerp(roadbed[i + 1], share)
	return nearest


static var _smoothed_streets: Array[PackedVector3Array] = []


static func _roadbeds() -> Array[PackedVector3Array]:
	if _smoothed_streets.is_empty():
		for street_name: String in VillagePlan.STREETS:
			_smoothed_streets.append(_roadbed_along(VillagePlan.street(street_name)))
	return _smoothed_streets


static func _roadbed_along(line: PackedVector2Array) -> PackedVector3Array:
	var rough: PackedFloat32Array = PackedFloat32Array()
	for bend: Vector2 in line:
		rough.append(_height_around(bend))
	var roadbed: PackedVector3Array = PackedVector3Array()
	for i: int in line.size():
		var smooth: float = (rough[maxi(i - 1, 0)] + 2.0 * rough[i] + rough[mini(i + 1, line.size() - 1)]) / 4.0
		roadbed.append(Vector3(line[i].x, smooth, line[i].y))
	return roadbed


static func _height_around(spot: Vector2) -> float:
	var sum: float = _hills_at(spot)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		sum += _hills_at(spot + way * VERGE)
	return sum / 5.0


static var _built_plots: Array[BuildingPlot] = []
static var _plot_levels: PackedFloat32Array = PackedFloat32Array()


static func _plots() -> Array[BuildingPlot]:
	if _built_plots.is_empty():
		for house: String in VillagePlan.HOUSES:
			_built_plots.append(BuildingPlot.of(VillagePlan.HOUSES[house], VillagePlan.HOUSE_FOOTPRINTS[house]))
		_built_plots.append_array(SquareScenery.plots())
		for plot: BuildingPlot in _built_plots:
			_plot_levels.append(_height_at_the_door(plot.doorstep()))
	return _built_plots


static func _height_at_the_door(door: Vector2) -> float:
	var level: float = _hills_at(door)
	var strongest: float = 0.0
	for terrace: Vector3 in _roadbeds_at(door):
		if terrace.y > strongest:
			strongest = terrace.y
			level = terrace.x
	return level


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
