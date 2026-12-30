class_name TreeSwing
extends Node3D

const HANGS_FROM: float = 2.75
const SEAT_HEIGHT: float = 0.52
const PENDULUM: float = 2.1
const FRICTION: float = 0.12
const HARDEST_PUSH: float = 0.85

var angle: float = 0.0
var rider: Postman

var _speed: float = 0.0
var _ropes: Node3D


func _ready() -> void:
	_ropes = Node3D.new()
	_ropes.position.y = HANGS_FROM
	add_child(_ropes)
	var drop: float = HANGS_FROM - SEAT_HEIGHT
	_ropes.add_child(Joinery.of(Joinery.PLASTER, Color(0.75, 0.62, 0.45)).pole(Vector3(-0.27, -drop, 0.0), Vector3(-0.27, 0.0, 0.0), 0.017) \
			.pole(Vector3(0.27, -drop, 0.0), Vector3(0.27, 0.0, 0.0), 0.017).built("Ropes"))
	_ropes.add_child(Joinery.of(Joinery.WOOD, Color(0.95, 0.55, 0.45)).board(Vector3(0.7, 0.05, 0.26), Vector3(0.0, -drop, 0.0)).built("Seat"))
	add_child(Joinery.of(Joinery.WOOD, Joinery.DARK_OAK).pole(Vector3(-1.5, HANGS_FROM + 0.06, 0.0), Vector3(0.75, HANGS_FROM + 0.02, 0.0), 0.1, 0.07).built("Branch"))


func _physics_process(delta: float) -> void:
	_speed += (-angle * PENDULUM * PENDULUM - _speed * FRICTION) * delta
	if rider != null:
		_speed += Postman.input_vector().length() * signf(_speed if absf(_speed) > 0.01 else 1.0) * 0.8 * delta
	angle = clampf(angle + _speed * delta, -HARDEST_PUSH, HARDEST_PUSH)
	_ropes.rotation.x = -angle
	if rider != null:
		var seat: Transform3D = _seat()
		rider.global_position = seat.origin
		rider.character().rotation.x = -angle


func push() -> void:
	_speed += 1.3


func carry(postman: Postman) -> void:
	rider = postman
	rider.controlled = false
	rider.walk_direction = Vector3.ZERO
	rider.sit_on(_seat())
	push()


func let_go() -> void:
	rider.character().rotation.x = 0.0
	rider.stand_up()
	rider.controlled = true
	rider.global_position = MillRelief.on_ground(Vector2(global_position.x, global_position.z) + Vector2(global_basis.z.x, global_basis.z.z) * 1.1)
	rider = null


func _seat() -> Transform3D:
	return _ropes.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, SEAT_HEIGHT - HANGS_FROM - 0.4, 0.0))
