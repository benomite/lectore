class_name GuideBird
extends Node3D

const HEIGHT: float = 0.34
const BLUE: Color = Color("#3A93F2")
const BLUE_WASH: float = 0.5
const AHEAD: float = 3.2
const FLIGHT_HEIGHT: float = 2.2
const HOVER: float = 0.14
const HOVER_RATE: float = 3.0
const CATCH_UP: float = 3.2
const SETTLED: float = 0.12
const HOP_EVERY: float = 2.6
const HOP_SECONDS: float = 0.35
const HOP_HEIGHT: float = 0.16
const TALK_RATE: float = 13.0
const TALK_NOD: float = 0.32
const CALLING_SECONDS: float = 2.4
const CALLING_RADIUS: float = 1.1
const CALLING_HEIGHT: float = 1.5
const CALLING_TURN: float = 4.2

var perched: bool = false
var talking: bool = false

var _goal: Vector3
var _watched: Vector3
var _clock: float = 0.0
var _calling_left: float = 0.0
var _called: Vector3
var _model: PaintedModel
var _wings: BirdWings


func _ready() -> void:
	_model = PaintedModel.of(Bird.SPARROW, HEIGHT)
	add_child(_model)
	KitPainter.dye(_model, BLUE, BLUE_WASH)
	_wings = BirdWings.on(_model, BirdWings.BLUE_BIRD)
	visible = false


func _process(delta: float) -> void:
	if visible:
		advance(delta)


func lead(postman: Vector3, way: Vector3) -> void:
	_come_from(postman)
	perched = false
	_watched = postman + way * AHEAD * 2.0
	_goal = VillageRelief.on_walkway(postman + way * AHEAD) + Vector3.UP * FLIGHT_HEIGHT


func perch(spot: Vector3, postman: Vector3) -> void:
	_come_from(postman)
	perched = true
	_watched = postman
	_goal = spot


func call_back(postman: Vector3) -> void:
	_calling_left = CALLING_SECONDS
	_called = postman


func is_calling() -> bool:
	return _calling_left > 0.0


func is_settled() -> bool:
	return perched and global_position.distance_to(_goal) < SETTLED


func advance(seconds: float) -> void:
	_clock += seconds
	_calling_left = maxf(0.0, _calling_left - seconds)
	if is_calling():
		_goal = _called + Vector3(CALLING_RADIUS, CALLING_HEIGHT, 0.0).rotated(Vector3.UP, _clock * CALLING_TURN)
	global_position = global_position.lerp(_goal, 1.0 - exp(-CATCH_UP * seconds))
	var way: Vector3 = _watched - global_position
	rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(1.0, CATCH_UP * seconds))
	_wings.move(seconds, BirdWings.Flight.FOLDED if is_settled() else BirdWings.Flight.BEATING)
	_model.rotation.x = _wings.openness * Bird.LEANING_FORWARD + (sin(_clock * TALK_RATE) * TALK_NOD if talking else 0.0)
	if is_settled():
		var hop: float = minf(fmod(_clock, HOP_EVERY) / HOP_SECONDS, 1.0)
		_model.position.y = sin(PI * hop) * HOP_HEIGHT
	else:
		_model.position.y = sin(_clock * HOVER_RATE) * HOVER


func _come_from(postman: Vector3) -> void:
	if not visible:
		visible = true
		global_position = postman + Vector3.UP * FLIGHT_HEIGHT * 2.0
