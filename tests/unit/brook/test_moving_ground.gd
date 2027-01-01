extends GutTest

const WHEEL: Vector2 = Vector2(-6.4, 1.0)
const JUST_BELOW_THE_FORK: Vector2 = Vector2(3.35, -5.4)

var _ground: MovingGround


func before_each() -> void:
	_ground = MovingGround.new()


func _run(seconds: float) -> void:
	for step: int in roundi(seconds / FlowingWater.STEP):
		_ground.live_once()


func _wall_of_stones(across: Vector2, high: int) -> void:
	for layer: int in high:
		for i: int in 5:
			_ground.lay(BrookStone.shaped(i + layer * 5), across + Vector2((i - 2) * 0.5, 0.0))


func after_each() -> void:
	for stone: BrookPiece in _ground.pieces:
		stone.free()


func _dig_the_old_bed_open() -> void:
	for x: float in [1.9, 1.5, 1.1, 0.7, 0.3]:
		_ground.dig(Vector2(x, -7.5))
		_ground.dig(Vector2(x, -7.5))


func test_untouched_the_brook_keeps_to_its_bed_and_the_wheel_stays_dry() -> void:
	_run(60.0)
	assert_gt(_ground.depth_at(Vector2(4.6, -1.0)), 0.08)
	assert_lt(_ground.depth_at(WHEEL), 0.01)
	assert_gt(_ground.depth_at(BrookPlan.pond), 0.3)


func test_digging_the_old_bed_open_and_damming_the_brook_brings_water_to_the_wheel() -> void:
	_dig_the_old_bed_open()
	_wall_of_stones(JUST_BELOW_THE_FORK, 2)
	_run(70.0)
	assert_gt(_ground.depth_at(WHEEL), 0.08)
	assert_gt(_ground.current_at(WHEEL).length(), 0.2)


func test_a_high_dam_alone_sends_the_water_over_the_plug() -> void:
	_wall_of_stones(JUST_BELOW_THE_FORK, 3)
	_run(120.0)
	assert_gt(_ground.depth_at(WHEEL), 0.03)


func test_opening_the_brim_empties_the_pond_into_the_brook() -> void:
	for x: float in [6.9, 6.5, 6.1, 5.7, 5.3, 7.3]:
		for spade: int in 3:
			_ground.dig(Vector2(x, 2.6))
	_run(90.0)
	assert_lt(_ground.depth_at(BrookPlan.spot("board")), 0.08)


func test_lifting_a_stone_gives_the_bed_back_exactly() -> void:
	var spot: Vector2 = Vector2(0.0, 0.0)
	var before: float = _ground.height_at(spot)
	var stone: BrookStone = BrookStone.shaped(1)
	_ground.lay(stone, spot)
	assert_gt(_ground.height_at(spot), before + 0.25)
	_ground.lift(stone)
	assert_almost_eq(_ground.height_at(spot), before, 0.0001)
	stone.free()


func test_stones_laid_side_by_side_all_rest_on_the_ground() -> void:
	for i: int in 4:
		_ground.lay(BrookStone.shaped(i), Vector2(i * 0.5, 0.0))
	for stone: BrookPiece in _ground.pieces:
		assert_lt(stone.base, 0.15)


func test_a_stone_laid_on_another_rests_on_top_of_it() -> void:
	for i: int in 2:
		_ground.lay(BrookStone.shaped(i), Vector2.ZERO)
	assert_almost_eq(_ground.pieces[1].base - _ground.pieces[0].base, _ground.pieces[0].tall, 0.02)


func _bed_across_the_brook() -> float:
	var highest: float = -INF
	for x: float in [3.9, 4.2, 4.5, 4.8]:
		highest = maxf(highest, _ground.height_at(Vector2(x, -2.0)))
	return highest


func test_the_current_carries_away_an_earth_dam_but_not_a_stone_one() -> void:
	var bare: float = _bed_across_the_brook()
	for x: float in [3.6, 4.0, 4.4, 4.8, 5.2]:
		for spade: int in 2:
			_ground.heap(Vector2(x, -2.0))
	assert_gt(_bed_across_the_brook(), bare + 0.25)
	_run(60.0)
	assert_lt(_bed_across_the_brook(), bare + 0.12)
	for i: int in 4:
		_ground.lay(BrookStone.shaped(i), Vector2(3.7 + i * 0.5, -2.0))
	_run(30.0)
	assert_gt(_bed_across_the_brook(), bare + 0.25)


func test_earth_holds_still_water_back() -> void:
	var rim: Vector2 = Vector2(6.3, 2.6)
	_ground.dig(rim)
	_ground.heap(rim)
	_run(20.0)
	assert_gt(_ground.depth_at(BrookPlan.pond), 0.3)


func test_a_plank_across_the_old_bed_stops_its_water_and_lets_it_go_once_lifted() -> void:
	_dig_the_old_bed_open()
	_wall_of_stones(JUST_BELOW_THE_FORK, 2)
	_run(60.0)
	var plank: Timber = Timber.sawn_plank()
	_ground.lay(plank, Vector2(-6.35, -0.8), 0.0)
	_run(20.0)
	var held_back: float = _ground.depth_at(Vector2(-6.35, -1.6))
	assert_gt(held_back, _ground.depth_at(WHEEL) + 0.15)
	_ground.lift(plank)
	plank.free()
	_run(20.0)
	assert_lt(_ground.depth_at(Vector2(-6.35, -1.6)), held_back - 0.1)
