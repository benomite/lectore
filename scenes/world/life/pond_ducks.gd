class_name PondDucks
extends Node3D

const MODEL: PackedScene = preload("res://assets/models/meshy/animaux/canard.glb")
const HEIGHT: float = 0.8
const LEGS_UNDER_WATER: float = 0.26
const COUNT: int = 4
const SWIM_SPEED: float = 0.35
const LARGEST_ROUND: Vector2 = Vector2(5.4, 2.0)
const SMALLEST_ROUND: float = 0.45
const BOB: float = 0.03
const BOB_RATE: float = 2.0

@export var auto_advance: bool = true

var path: Callable = _round_the_pond
var time: float = 0.0
var ducks: Array[Critter] = []


func _ready() -> void:
	for i: int in COUNT:
		var duck: Critter = Critter.winged(MODEL, HEIGHT, BirdWings.DUCK)
		duck.name = "Duck%d" % i
		add_child(duck)
		duck.set_process(false)
		ducks.append(duck)
	_place()


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)


func advance(seconds: float) -> void:
	time += seconds
	for duck: Critter in ducks:
		duck.advance(seconds)
	_place()


func _place() -> void:
	for i: int in ducks.size():
		var here: Vector3 = path.call(float(i) / COUNT, time)
		var ahead: Vector3 = path.call(float(i) / COUNT, time + 0.1)
		ducks[i].position = here + Vector3.UP * (sin(time * BOB_RATE + float(i)) * BOB - LEGS_UNDER_WATER)
		ducks[i].rotation.y = atan2(ahead.x - here.x, ahead.z - here.z)


static func _round_the_pond(share: float, when: float) -> Vector3:
	var round_size: Vector2 = LARGEST_ROUND * lerpf(1.0, SMALLEST_ROUND, share)
	var turn: float = share * TAU * 1.6 + when * SWIM_SPEED / round_size.x
	return Vector3(cos(turn) * round_size.x, 0.0, sin(turn) * round_size.y)
