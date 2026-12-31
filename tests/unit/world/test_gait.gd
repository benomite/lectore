extends GutTest

const STEP: float = 1.0 / 60.0
const FASTEST: float = 3.6

var _gait: Gait


func before_each() -> void:
	_gait = Gait.new()


func _push(push: float, seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_gait.advance(push, FASTEST, 0.0, STEP)


func test_a_step_starts_as_a_walk_then_becomes_a_run_when_one_insists() -> void:
	_push(1.0, 0.4)
	assert_eq(_gait.clip(), &"walk")
	assert_almost_eq(_gait.pace, Gait.WALK, 0.1)
	_push(1.0, 1.2)
	assert_eq(_gait.clip(), &"run")
	assert_almost_eq(_gait.pace, FASTEST, 0.01)


func test_a_stick_barely_pushed_keeps_walking() -> void:
	_push(0.5, 3.0)
	assert_almost_eq(_gait.pace, Gait.WALK, 0.01)


func test_nobody_starts_or_stops_at_once() -> void:
	_push(1.0, STEP)
	assert_lt(_gait.pace, 0.5)
	_push(1.0, 2.0)
	_push(0.0, STEP)
	assert_gt(_gait.pace, FASTEST * 0.5)


func test_the_feet_move_as_fast_as_the_ground() -> void:
	_push(0.5, 1.0)
	assert_almost_eq(_gait.clip_pace() * Gait.WALK_CLIP, _gait.pace, 0.001)


func test_legs_calm_down_against_a_wall() -> void:
	_push(1.0, 2.0)
	_gait.is_held_back_to(0.0)
	assert_eq(_gait.pace, Gait.BLOCKED)
