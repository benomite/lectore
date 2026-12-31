class_name MillWorks
extends RefCounted

signal pond_filled
signal wheel_started
signal basket_arrived
signal wheel_held
signal water_missing

const POND_EMPTY: float = 0.3
const POND_FULL: float = 1.5
const REACHES_THE_WHEEL: float = 1.3
const SECONDS_TO_FILL: float = 40.0
const SECONDS_TO_DRAIN: float = 24.0
const SECONDS_TO_TURN_A_GATE: float = 2.6
const SECONDS_TO_FLOOD: float = 7.0
const SECONDS_TO_GET_GOING: float = 5.0
const FULL_SPEED: float = 0.75
const BASKET_STUCK_AT: float = 0.5
const BASKET_TRIP: float = 16.0
const BASKET_WAIT: float = 9.0
const ARRIVED: float = 0.001

var small_gate_open: bool = true
var big_gate_open: bool = false
var brake_on: bool = true
var gear_is_whole: bool = false
var basket_is_laden: bool = true
var crank_on: String = ""

var pond_level: float = POND_EMPTY
var small_gate: float = 1.0
var big_gate: float = 0.0
var flood: float = 1.0
var wheel_speed: float = 0.0
var wheel_angle: float = 0.0
var basket: float = BASKET_STUCK_AT

var _basket_goes_up: bool = true
var _basket_waits: float = 0.0


func advance(seconds: float) -> void:
	var was_big_gate_open: bool = big_gate >= 1.0
	small_gate = move_toward(small_gate, 1.0 if small_gate_open else 0.0, seconds / SECONDS_TO_TURN_A_GATE)
	big_gate = move_toward(big_gate, 1.0 if big_gate_open else 0.0, seconds / SECONDS_TO_TURN_A_GATE)
	if big_gate >= 1.0 and not was_big_gate_open:
		_tell_what_the_wheel_lacks()
	_let_the_water_go(seconds)
	_turn_the_wheel(seconds)
	_carry_the_basket(seconds)


func is_pond_full() -> bool:
	return pond_level >= POND_FULL - ARRIVED


func is_meadow_dry() -> bool:
	return flood <= ARRIVED


func water_on_the_wheel() -> float:
	return big_gate if pond_level >= REACHES_THE_WHEEL else 0.0


func strain() -> float:
	return water_on_the_wheel() if brake_on else 0.0


func is_turning() -> bool:
	return wheel_speed > FULL_SPEED * 0.5


func basket_is_upstairs() -> bool:
	return basket >= 1.0 - ARRIVED


func basket_is_downstairs() -> bool:
	return basket <= ARRIVED


func to_dict() -> Dictionary:
	return {
		"small_gate_open": small_gate_open, "big_gate_open": big_gate_open, "brake_on": brake_on, "gear_is_whole": gear_is_whole, "basket_is_laden": basket_is_laden, "crank_on": crank_on,
		"pond_level": pond_level, "flood": flood, "basket": basket,
	}


func from_dict(saved: Dictionary) -> void:
	small_gate_open = saved.get("small_gate_open", small_gate_open)
	big_gate_open = saved.get("big_gate_open", big_gate_open)
	brake_on = saved.get("brake_on", brake_on)
	gear_is_whole = saved.get("gear_is_whole", gear_is_whole)
	basket_is_laden = saved.get("basket_is_laden", basket_is_laden)
	crank_on = saved.get("crank_on", crank_on)
	pond_level = saved.get("pond_level", pond_level)
	flood = saved.get("flood", flood)
	basket = saved.get("basket", basket)
	small_gate = 1.0 if small_gate_open else 0.0
	big_gate = 1.0 if big_gate_open else 0.0
	wheel_speed = FULL_SPEED if water_on_the_wheel() > 0.0 and not brake_on else 0.0


func _tell_what_the_wheel_lacks() -> void:
	if pond_level < REACHES_THE_WHEEL:
		water_missing.emit()
	elif brake_on:
		wheel_held.emit()


func _let_the_water_go(seconds: float) -> void:
	var was_full: bool = is_pond_full()
	var depth: float = POND_FULL - POND_EMPTY
	if small_gate > 0.5:
		pond_level = move_toward(pond_level, POND_EMPTY, depth * seconds / SECONDS_TO_DRAIN)
	else:
		pond_level = move_toward(pond_level, POND_FULL, depth * seconds / SECONDS_TO_FILL)
	flood = move_toward(flood, 1.0 if small_gate > 0.3 else 0.0, seconds / SECONDS_TO_FLOOD)
	if is_pond_full() and not was_full:
		pond_filled.emit()


func _turn_the_wheel(seconds: float) -> void:
	var was_turning: bool = is_turning()
	var wanted: float = 0.0 if brake_on else FULL_SPEED * water_on_the_wheel()
	wheel_speed = move_toward(wheel_speed, wanted, FULL_SPEED * seconds / SECONDS_TO_GET_GOING)
	wheel_angle = fposmod(wheel_angle + wheel_speed * seconds, TAU)
	if is_turning() and not was_turning:
		wheel_started.emit()


func _carry_the_basket(seconds: float) -> void:
	if wheel_speed <= 0.0 or not gear_is_whole:
		return
	if basket_is_laden and basket_is_upstairs():
		return
	if _basket_waits > 0.0:
		_basket_waits -= seconds
		return
	basket = move_toward(basket, 1.0 if _basket_goes_up else 0.0, seconds / BASKET_TRIP * wheel_speed / FULL_SPEED)
	if basket_is_upstairs() if _basket_goes_up else basket_is_downstairs():
		_basket_goes_up = not _basket_goes_up
		_basket_waits = BASKET_WAIT
		basket_arrived.emit()
