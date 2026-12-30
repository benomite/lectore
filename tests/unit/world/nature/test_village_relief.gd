extends GutTest

const STEEPEST_STREET: float = 0.45
const STEP: float = 0.5
const HIGH_ENOUGH_TO_SEE: float = 4.0


func _height(spot: Vector2) -> float:
	return VillageRelief.height_at(spot)


func test_the_village_has_hills_and_hollows() -> void:
	var lowest: float = INF
	var highest: float = -INF
	for house: String in VillagePlan.HOUSES:
		var stand: Vector3 = VillagePlan.HOUSES[house]
		lowest = minf(lowest, _height(Vector2(stand.x, stand.y)))
		highest = maxf(highest, _height(Vector2(stand.x, stand.y)))
	assert_gt(highest - lowest, HIGH_ENOUGH_TO_SEE, "on monte et on descend d'une maison à l'autre")


func test_every_street_can_be_climbed() -> void:
	for street: String in VillagePlan.STREETS:
		var points: Array = VillagePlan.STREETS[street]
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
	var pond: Vector2 = VillagePlan.POND.get_center()
	assert_gt(VillageRelief.water_depth_at(pond), Postman.SWIMS_FROM_DEPTH, "on nage au milieu de l'étang")
	assert_eq(VillageRelief.water_depth_at(Vector2.ZERO), 0.0, "la place est au sec")


func test_the_bridge_carries_the_postman_over_the_water() -> void:
	for x: float in [37.0, 38.0, 39.0]:
		assert_gt(VillageRelief.walk_height_at(Vector2(x, 0.0)), VillageRelief.RIVER_LEVEL + 0.5)
