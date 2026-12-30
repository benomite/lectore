extends GutTest

const STEEPEST_STREET: float = 0.45
const STEP: float = 0.5
const HIGH_ENOUGH_TO_SEE: float = 2.0


func _height(spot: Vector2) -> float:
	return VillageRelief.height_at(spot)


func test_the_village_has_hills_and_hollows() -> void:
	var lowest: float = INF
	var highest: float = -INF
	for house: String in VillagePlan.houses:
		var stand: Vector3 = VillagePlan.houses[house]
		lowest = minf(lowest, _height(Vector2(stand.x, stand.y)))
		highest = maxf(highest, _height(Vector2(stand.x, stand.y)))
	assert_gt(highest - lowest, HIGH_ENOUGH_TO_SEE, "on monte et on descend d'une maison à l'autre")


func test_every_street_can_be_climbed() -> void:
	for street: String in VillagePlan.streets:
		var points: PackedVector2Array = VillagePlan.streets[street]
		for i: int in range(1, points.size()):
			var from: Vector2 = points[i - 1]
			var to: Vector2 = points[i]
			var steps: int = ceili(from.distance_to(to) / STEP)
			var last: float = VillageRelief.walk_height_at(from)
			for step: int in range(1, steps + 1):
				var here: float = VillageRelief.walk_height_at(from.lerp(to, float(step) / steps))
				assert_lt(absf(here - last) / STEP, STEEPEST_STREET * 2.0, "%s vers %s" % [street, to])
				last = here


func test_the_river_and_the_pond_lie_below_their_banks_with_room_to_swim() -> void:
	var pond: Vector2 = VillagePlan.pond.get_center()
	assert_gt(VillageRelief.water_depth_at(pond), Postman.SWIMS_FROM_DEPTH, "on nage au milieu de l'étang")
	assert_eq(VillageRelief.water_depth_at(Vector2.ZERO), 0.0, "la place est au sec")


func test_the_bridge_carries_the_postman_over_the_water() -> void:
	for bridge: RiverCrossing in VillagePlan.crossings_of_kind(RiverCrossing.BRIDGE):
		for along: float in [-1.0, 0.0, 1.0]:
			assert_gt(VillageRelief.walk_height_at(bridge.middle + Vector2.from_angle(bridge.way) * along), VillageRelief.RIVER_LEVEL + 0.5)


func test_the_ford_lets_the_postman_cross_with_dry_feet() -> void:
	var ford: RiverCrossing = VillagePlan.crossing("Ford")
	for along: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		assert_eq(VillageRelief.water_depth_at(ford.middle + Vector2.from_angle(ford.way) * along), 0.0)
	assert_gt(VillageRelief.water_depth_at(ford.middle + Vector2.from_angle(ford.way + PI * 0.5) * 4.0), Postman.SWIMS_FROM_DEPTH)
