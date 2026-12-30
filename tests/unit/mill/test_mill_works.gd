extends GutTest

const STEP: float = 0.1

var works: MillWorks


func before_each() -> void:
	works = MillWorks.new()
	works.gear_is_whole = true
	works.basket_is_laden = false


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds / STEP):
		works.advance(STEP)


func _start_the_wheel() -> void:
	works.small_gate_open = false
	_wait(MillWorks.SECONDS_TO_FILL + 5.0)
	works.big_gate_open = true
	_wait(5.0)
	works.brake_on = false
	_wait(8.0)


func test_the_mill_is_found_as_the_miller_left_it() -> void:
	_wait(60.0)
	assert_almost_eq(works.pond_level, MillWorks.POND_EMPTY, 0.01)
	assert_false(works.is_meadow_dry())
	assert_false(works.is_turning())
	assert_eq(works.basket, MillWorks.BASKET_STUCK_AT)


func test_closing_the_small_gate_dries_the_meadow_then_fills_the_pond() -> void:
	works.small_gate_open = false
	_wait(12.0)
	assert_true(works.is_meadow_dry())
	assert_false(works.is_pond_full())
	_wait(40.0)
	assert_true(works.is_pond_full())


func test_the_wheel_turns_when_water_reaches_it_and_the_brake_is_off() -> void:
	_start_the_wheel()
	assert_true(works.is_turning())


func test_the_wheel_stays_still_if_any_one_thing_is_missing() -> void:
	for missing: String in ["small_gate_open", "big_gate_open", "brake_on"]:
		before_each()
		works.small_gate_open = false
		works.big_gate_open = true
		works.brake_on = false
		works.set(missing, not works.get(missing))
		_wait(80.0)
		assert_false(works.is_turning(), missing)


func test_gates_and_brake_can_be_worked_in_any_order() -> void:
	works.brake_on = false
	works.big_gate_open = true
	works.small_gate_open = false
	_wait(70.0)
	assert_true(works.is_turning())


func test_the_laden_basket_waits_upstairs_until_somebody_empties_it() -> void:
	works.basket_is_laden = true
	works.small_gate_open = false
	works.big_gate_open = true
	works.brake_on = false
	_wait(200.0)
	assert_true(works.basket_is_upstairs())
	works.basket_is_laden = false
	_wait(12.0)
	assert_false(works.basket_is_upstairs())


func test_the_stuck_basket_goes_up_first_once_the_wheel_turns() -> void:
	watch_signals(works)
	_start_the_wheel()
	_wait(MillWorks.BASKET_TRIP * 0.5 + 1.0)
	assert_signal_emitted(works, "basket_arrived")
	assert_true(works.basket_is_upstairs())
	_wait(MillWorks.BASKET_WAIT + MillWorks.BASKET_TRIP)
	assert_true(works.basket_is_downstairs())


func test_opening_the_small_gate_again_stops_the_wheel() -> void:
	_start_the_wheel()
	works.small_gate_open = true
	_wait(20.0)
	assert_false(works.is_turning())


func test_the_mill_is_found_again_as_it_was_left() -> void:
	_start_the_wheel()
	var again: MillWorks = MillWorks.new()
	again.from_dict(JSON.parse_string(JSON.stringify(works.to_dict())))
	assert_true(again.is_turning())
	assert_true(again.is_meadow_dry())
	assert_almost_eq(again.pond_level, works.pond_level, 0.001)
