extends GutTest

const WIDE: int = 24
const LONG: int = 40


func _channel(sill: float = 0.0, side_way: float = 9.0) -> FlowingWater:
	var water: FlowingWater = FlowingWater.new(WIDE, LONG, 0.3, func(column: int, row: int) -> float:
		var slope: float = (LONG - row) * 0.018
		if absi(column - 8) <= 2:
			return slope + (sill if row == 25 or row == 26 else 0.0)
		if column > 8 and column < WIDE - 3 and absi(row - 20) <= 1:
			return slope + side_way
		return slope + 1.0)
	for column: int in range(7, 10):
		water.pour(water.columns * 2 + column, 0.08)
	return water


func test_still_water_finds_its_level_and_none_is_lost() -> void:
	var bowl: FlowingWater = FlowingWater.new(WIDE, WIDE, 0.3, func(column: int, row: int) -> float: return Vector2(column - 12, row - 12).length() * 0.1)
	bowl.depth[12 * WIDE + 8] = 4.0
	var poured: float = bowl.volume()
	bowl.advance(40.0)
	assert_almost_eq(bowl.volume(), poured, poured * 0.01)
	assert_almost_eq(bowl.level_at(12 * WIDE + 10), bowl.level_at(12 * WIDE + 14), 0.01)


func test_a_brook_runs_down_its_bed_and_settles() -> void:
	var water: FlowingWater = _channel()
	water.advance(40.0)
	var middle: int = 30 * WIDE + 8
	assert_gt(water.depth[middle], 0.05)
	assert_gt(water.current_at(middle).y, 0.1)
	var settled: float = water.volume()
	water.advance(5.0)
	assert_almost_eq(water.volume(), settled, settled * 0.05)


func test_a_dam_raises_the_water_behind_it_then_overflows() -> void:
	var free: FlowingWater = _channel()
	var dammed: FlowingWater = _channel(0.5)
	for water: FlowingWater in [free, dammed]:
		water.advance(90.0)
	assert_gt(dammed.depth[22 * WIDE + 8], free.depth[22 * WIDE + 8] + 0.25)
	assert_gt(dammed.depth[32 * WIDE + 8], 0.01, "it runs over the top")


func test_a_side_bed_higher_than_the_brook_only_fills_once_dammed() -> void:
	var beside: int = 20 * WIDE + 15
	var free: FlowingWater = _channel(0.0, 0.3)
	var dammed: FlowingWater = _channel(0.6, 0.3)
	for water: FlowingWater in [free, dammed]:
		water.advance(60.0)
	assert_lt(free.depth[beside], 0.01)
	assert_gt(dammed.depth[beside], 0.05)


func test_a_big_ground_flows_fast_enough_to_play() -> void:
	var water: FlowingWater = FlowingWater.new(90, 100, 0.3, func(_column: int, row: int) -> float: return row * -0.02)
	water.depth.fill(0.3)
	var began: int = Time.get_ticks_usec()
	for i: int in 10:
		water.flow_once()
	var each: float = (Time.get_ticks_usec() - began) / 10000.0
	gut.p("a step takes %.1f ms" % each)
	assert_lt(each, 1000.0 * FlowingWater.STEP)
