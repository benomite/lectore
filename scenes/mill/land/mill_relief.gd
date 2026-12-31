class_name MillRelief
extends RefCounted

const YARD: float = 0.0
const DAM_TOP: float = 1.95
const DAM_CREST: float = 1.7
const DAM_FOOT: float = 5.2
const POND_BED: float = 0.05
const POND_BED_SLOPE: float = 2.2
const SLUICE_CHANNEL_HALF_WIDTH: float = 0.55
const SLUICE_CHANNEL_BANK: float = 0.7
const ISLAND_TOP: float = 1.95
const ISLAND_WALL: float = 0.5
const RIVER_LEVEL: float = -0.9
const RIVER_BED: float = 1.1
const BANK_WIDTH: float = 1.8
const BANKS_WIDEN: float = 0.45
const HEADRACE_BED: float = 0.95
const HEADRACE_BANK: float = 0.6
const HOLLOW_BED: float = -0.75
const SPILLWAY_TOP: float = 0.1
const SPILLWAY_BED: float = 0.4
const SPILLWAY_BANK: float = 1.2
const ROLLING: float = 0.3
const LEVEL_AROUND_THE_HOUSE: float = 3.0
const ROLLS_OVER: float = 7.0
const COUNTRYSIDE_RISE: float = 0.05

static var _hills: Array[Vector4] = VillagePlan.rows(MillPlan.map["hills"])
static var _sculpted: ReliefMesh = null


static func sculpted() -> ReliefMesh:
	if _sculpted == null:
		_sculpted = ReliefMesh.new(sculpt, MillPlan.distance_to_shore, MillPlan.bounds)
	return _sculpted


static func height_at(spot: Vector2) -> float:
	return sculpted().height_at(spot)


static func walk_height_at(spot: Vector2) -> float:
	var highest: float = maxf(height_at(spot), MillPlan.bridge.height_at(spot))
	for deck: Dictionary in MillPlan.map["footbridges"]:
		var away: Vector2 = (spot - Vector2(deck["at"][0], deck["at"][1])).rotated(-float(deck["way"])).abs()
		if away.x < float(deck["half_size"][0]) and away.y < float(deck["half_size"][1]):
			highest = maxf(highest, deck["top"])
	return highest


static func on_ground(spot: Vector2, above: float = 0.0) -> Vector3:
	return Vector3(spot.x, height_at(spot) + above, spot.y)


static func on_walkway(spot: Vector3) -> Vector3:
	return Vector3(spot.x, walk_height_at(Vector2(spot.x, spot.z)), spot.z)


static func spillway_level_at(spot: Vector2) -> float:
	var share: float = MillPlan.share_along(spot, MillPlan.spillway)
	return lerpf(SPILLWAY_TOP, SPILLWAY_TOP * 0.4, smoothstep(0.0, 0.7, share)) if share < 0.72 else lerpf(SPILLWAY_TOP * 0.4, RIVER_LEVEL, smoothstep(0.72, 1.0, share))


static func sculpt(spot: Vector2) -> float:
	return _carved(spot, _countryside(spot))


static func _countryside(spot: Vector2) -> float:
	var height: float = ROLLING * (sin(spot.x * 0.23 + 0.7) * cos(spot.y * 0.19) + 0.5 * sin(spot.x * 0.11 - spot.y * 0.16)) + 0.25
	for mound: Vector4 in _hills:
		var away: float = spot.distance_squared_to(Vector2(mound.x, mound.y)) / (mound.z * mound.z)
		if away < 1.0:
			height += mound.w * (1.0 - away) * (1.0 - away)
	height += _beyond_the_place(spot) * COUNTRYSIDE_RISE
	var from_the_house: float = spot.distance_to(spot.clamp(MillPlan.house_plot().position, MillPlan.house_plot().end))
	height = lerpf(YARD, height, smoothstep(LEVEL_AROUND_THE_HOUSE, LEVEL_AROUND_THE_HOUSE + ROLLS_OVER, from_the_house))
	var dam: float = DAM_TOP * (1.0 - smoothstep(DAM_CREST, DAM_FOOT, MillPlan.distance_to_pond(spot)))
	return maxf(height, dam) if dam > 0.0 else height


static func _beyond_the_place(spot: Vector2) -> float:
	return spot.distance_to(spot.clamp(MillPlan.bounds.position, MillPlan.bounds.end))


static func _carved(spot: Vector2, ground: float) -> float:
	var height: float = ground
	var pond: float = MillPlan.distance_to_pond(spot)
	if pond < 0.0:
		height = lerpf(DAM_TOP, POND_BED, smoothstep(0.0, POND_BED_SLOPE, -pond))
		height = maxf(height, lerpf(ISLAND_TOP, POND_BED, smoothstep(0.0, ISLAND_WALL, MillPlan.distance_to_island(spot))))
		var sluice: float = MillPlan.distance_to_line(spot, MillPlan.sluice_channel) - SLUICE_CHANNEL_HALF_WIDTH
		height = lerpf(minf(height, POND_BED), height, smoothstep(0.0, SLUICE_CHANNEL_BANK, sluice))
	var headrace: float = MillPlan.distance_to_line(spot, MillPlan.headrace) - MillPlan.HEADRACE_HALF_WIDTH
	if headrace < HEADRACE_BANK:
		height = minf(height, lerpf(HEADRACE_BED, height, smoothstep(0.0, HEADRACE_BANK, headrace)))
	var hollow: float = spot.distance_to(Vector2(MillPlan.hollow.x, MillPlan.hollow.y)) - MillPlan.hollow.z
	if hollow < SPILLWAY_BANK:
		height = minf(height, lerpf(HOLLOW_BED, height, smoothstep(-1.9, SPILLWAY_BANK, hollow)))
	var channel: float = MillPlan.distance_to_line(spot, MillPlan.spillway) - MillPlan.SPILLWAY_HALF_WIDTH
	if channel < SPILLWAY_BANK and pond > 0.6:
		height = minf(height, lerpf(spillway_level_at(spot) - SPILLWAY_BED, height, smoothstep(-0.5, SPILLWAY_BANK, channel)))
	var river: float = MillPlan.distance_to_river(spot)
	var bank: float = BANK_WIDTH + _beyond_the_place(spot) * BANKS_WIDEN
	if river < bank:
		height = minf(height, lerpf(RIVER_LEVEL + 0.05, height, smoothstep(0.0, bank, river)))
		height -= RIVER_BED * smoothstep(0.0, 1.0, -river)
	return height
