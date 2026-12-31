class_name Solids
extends RefCounted

const WALLS: int = 1
const POSTMAN: int = 2
const FURNITURE: int = 4
const PASSERS_BY: int = 8
const FOLIAGE: int = 16

const FURNITURE_HEIGHT: float = 1.5


static func box(size: Vector3) -> CollisionShape3D:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	return _standing(shape, size.y)


static func post(radius: float) -> CollisionShape3D:
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = FURNITURE_HEIGHT
	return _standing(shape, FURNITURE_HEIGHT)


static func crown(radius: float, from: float, to: float) -> CollisionShape3D:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = radius
	shape.height = to - from
	return _standing(shape, from + to)


static func foliage(owner: Node3D, shapes: Array[CollisionShape3D]) -> StaticBody3D:
	return _body(owner, shapes, FOLIAGE)


static func furniture(owner: Node3D, shapes: Array[CollisionShape3D]) -> StaticBody3D:
	return _body(owner, shapes, FURNITURE)


static func walls(owner: Node3D, shapes: Array[CollisionShape3D]) -> StaticBody3D:
	return _body(owner, shapes, WALLS)


static func passer_by(owner: Node3D, radius: float) -> StaticBody3D:
	return _body(owner, [post(radius)], PASSERS_BY)


static func _body(owner: Node3D, shapes: Array[CollisionShape3D], layer: int) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = layer
	body.collision_mask = 0
	for shape: CollisionShape3D in shapes:
		body.add_child(shape)
	owner.add_child(body)
	return body


static func _standing(shape: Shape3D, tall: float) -> CollisionShape3D:
	var placed: CollisionShape3D = CollisionShape3D.new()
	placed.name = "Shape"
	placed.shape = shape
	placed.position.y = tall * 0.5
	return placed
