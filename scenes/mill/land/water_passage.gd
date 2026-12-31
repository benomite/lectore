class_name WaterPassage
extends RefCounted

const RACE_SPEED: float = 0.9
const CULVERT_SPEED: float = 1.5
const LEAST_WATER: float = 0.05
const WAITS_BEFORE_THE_WHEEL: float = -5.2
const HEAPS_UP_OVER: float = 0.8
const MEETS_THE_WHEEL_AT: float = 0.18
const LEAVES_THE_WHEEL_AT: float = 1.75
const ON_THE_PADDLES: float = WaterWheel.RADIUS + 0.04

var is_over: bool = false

var _works: MillWorks
var _road: Array[Vector3] = []
var _reached: int = 0
var _meets_the_wheel: bool = false
var _turned: float = MEETS_THE_WHEEL_AT
var _aside: float = randf_range(-0.28, 0.28)


static func under_the_small_gate(works: MillWorks) -> WaterPassage:
	var passage: WaterPassage = WaterPassage.new()
	passage._works = works
	var x: float = MillPlan.spot("small_gate").x + passage._aside
	passage._road = [Vector3(x, minf(works.pond_level, 0.55), -6.6), Vector3(x, 0.62, -5.2), Vector3(x, 0.45, -4.85), Vector3(x, 0.1, -4.55)]
	return passage


static func over_the_wheel(works: MillWorks) -> WaterPassage:
	var passage: WaterPassage = WaterPassage.new()
	passage._works = works
	passage._meets_the_wheel = true
	var x: float = MillPlan.spot("wheel").x + passage._aside
	passage._road = [Vector3(x, MillWaters.HEADRACE_WATER, MillPlan.headrace[0].y), Vector3(x, MillWaters.HEADRACE_WATER, WAITS_BEFORE_THE_WHEEL - randf() * HEAPS_UP_OVER)]
	return passage


func carry(from: Vector3, seconds: float) -> Vector3:
	if _reached < _road.size():
		return _follow_the_road(from, seconds)
	if _meets_the_wheel:
		return _go_round_with_the_wheel(from, seconds)
	is_over = true
	return from


func way_out() -> Vector3:
	return Vector3(0.0, 0.0, RACE_SPEED)


func _follow_the_road(from: Vector3, seconds: float) -> Vector3:
	var speed: float = RACE_SPEED * _works.water_on_the_wheel() if _meets_the_wheel else CULVERT_SPEED
	var next: Vector3 = from.move_toward(_road[_reached], speed * seconds)
	if next.is_equal_approx(_road[_reached]):
		_reached += 1
	return next


func _go_round_with_the_wheel(from: Vector3, seconds: float) -> Vector3:
	if _works.wheel_speed < LEAST_WATER:
		return from
	_turned += _works.wheel_speed * seconds
	is_over = _turned > LEAVES_THE_WHEEL_AT
	var axle: Vector3 = Vector3(from.x, WaterWheel.AXLE_HEIGHT, MillPlan.spot("wheel").y)
	var on_the_paddle: Vector3 = axle + Vector3(0.0, -sin(_turned), -cos(_turned)) * ON_THE_PADDLES
	return from.move_toward(on_the_paddle, (_works.wheel_speed * ON_THE_PADDLES + RACE_SPEED) * seconds)
