class_name WaterWheel
extends Node3D

const RADIUS: float = 1.95
const WIDTH: float = 0.95
const AXLE_HEIGHT: float = 0.95
const SPOKES: int = 8
const PADDLES: int = 24
const SHUDDER: float = 0.028
const SHUDDER_PULSE: float = 11.0
const AXLE: Vector2 = Vector2(-1.5, 1.05)

var works: MillWorks

var _turning: Node3D


func _init(mill_works: MillWorks) -> void:
	works = mill_works


func _ready() -> void:
	_turning = Node3D.new()
	_turning.position.y = AXLE_HEIGHT
	add_child(_turning)
	_turning.add_child(_rims_and_spokes())
	_turning.add_child(_paddles())
	add_child(WheelSpray.new(works))
	add_child(Joinery.of(Joinery.STONE, Joinery.CREAM).board(Vector3(0.6, 2.2, 1.0), Vector3(1.15, -0.25, 0.0)).built("Pier"))


func _process(_delta: float) -> void:
	var seconds: float = Time.get_ticks_msec() * 0.001
	var pull: float = works.strain() * SHUDDER * (0.6 + 0.4 * sin(seconds * 1.7)) * absf(sin(seconds * SHUDDER_PULSE))
	_turning.rotation.x = -works.wheel_angle - pull


static func _rims_and_spokes() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.DARK_OAK)
	wood.pole(Vector3(AXLE.x, 0.0, 0.0), Vector3(AXLE.y, 0.0, 0.0), 0.15)
	wood.pole(Vector3(-WIDTH * 0.62, 0.0, 0.0), Vector3(WIDTH * 0.62, 0.0, 0.0), 0.3)
	for side: float in [-0.5, 0.5]:
		var across: Vector3 = Vector3(side * WIDTH, 0.0, 0.0)
		for i: int in SPOKES:
			wood.beam(across, across + _around(i, SPOKES, RADIUS - 0.2), 0.11)
		for i: int in PADDLES:
			for ring: float in [RADIUS - 0.18, RADIUS * 0.62]:
				wood.board(Vector3(0.09, TAU * ring / PADDLES * 1.08, 0.24 if ring > 1.5 else 0.12), across + _around(i, PADDLES, ring), Vector3(TAU * i / PADDLES, 0.0, 0.0))
	return wood.built("Wheel")


static func _paddles() -> MeshInstance3D:
	var wood: Joinery = Joinery.of(Joinery.WOOD, Joinery.OAK)
	for i: int in PADDLES:
		wood.board(Vector3(WIDTH - 0.04, 0.05, 0.46), _around(i, PADDLES, RADIUS - 0.2), Vector3(TAU * i / PADDLES + 0.35, 0.0, 0.0))
	return wood.built("Paddles")


static func _around(index: int, count: int, reach: float) -> Vector3:
	return Vector3(0.0, 0.0, reach).rotated(Vector3.RIGHT, TAU * index / count)
