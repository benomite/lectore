class_name PondDucks
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/animaux/canard.glb")
const HEIGHT: float = 0.8
const LEGS_UNDER_WATER: float = 0.32
const COUNT: int = 4
const SWIM_SPEED: float = 0.35
const LARGEST_ROUND: Vector2 = Vector2(5.4, 2.0)
const SMALLEST_ROUND: float = 0.45
const BOB: float = 0.03
const BOB_RATE: float = 2.0
const HURRIES_AT: float = 1.1
const TURNS_IN: float = 3.0
const BARELY_MOVES: float = 0.02
const GATHERS_AT: float = 0.85
const HAS_COME_WITHIN: float = 1.2

signal came_to_see

@export var auto_advance: bool = true

var path: Callable = _round_the_pond
var keeps_clear: Callable = func(spot: Vector3, _seconds: float) -> Vector3: return spot
var lure: Callable = func(_duck: Vector3) -> Vector3: return Vector3.INF
var time: float = 0.0
var ducks: Array[Critter] = []

var _is_beside_the_lure: Array[bool] = []


func _ready() -> void:
	for i: int in COUNT:
		var duck: Critter = Critter.winged(MODEL, HEIGHT, BirdWings.DUCK)
		duck.name = "Duck%d" % i
		add_child(duck)
		duck.set_process(false)
		ducks.append(duck)
		_is_beside_the_lure.append(false)
		duck.position = path.call(float(i) / COUNT, time)
	_swim(0.0)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	for duck: Critter in ducks:
		duck.advance(seconds)
	_swim(seconds)


func _swim(seconds: float) -> void:
	for i: int in ducks.size():
		var before: Vector3 = ducks[i].position * Vector3(1.0, 0.0, 1.0)
		var wanted: Vector3 = _wanted_by(i, before)
		var here: Vector3 = keeps_clear.call(before.move_toward(wanted, HURRIES_AT * seconds), seconds)
		var way: Vector3 = here - before
		if way.length() > BARELY_MOVES * seconds:
			ducks[i].rotation.y = lerp_angle(ducks[i].rotation.y, atan2(way.x, way.z), minf(1.0, TURNS_IN * seconds))
		ducks[i].position = here + Vector3.UP * (sin(time * BOB_RATE + float(i)) * BOB - LEGS_UNDER_WATER)


func _wanted_by(index: int, duck: Vector3) -> Vector3:
	var bait: Vector3 = lure.call(duck) * Vector3(1.0, 0.0, 1.0)
	if not bait.is_finite():
		_is_beside_the_lure[index] = false
		return path.call(float(index) / COUNT, time)
	if duck.distance_to(bait) < HAS_COME_WITHIN and not _is_beside_the_lure[index]:
		_is_beside_the_lure[index] = true
		came_to_see.emit()
	return bait + Vector3.RIGHT.rotated(Vector3.UP, TAU * index / COUNT) * GATHERS_AT


static func _round_the_pond(share: float, when: float) -> Vector3:
	var round_size: Vector2 = LARGEST_ROUND * lerpf(1.0, SMALLEST_ROUND, share)
	var turn: float = share * TAU * 1.6 + when * SWIM_SPEED / round_size.x
	return Vector3(cos(turn) * round_size.x, 0.0, sin(turn) * round_size.y)
