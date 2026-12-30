class_name Doorstep
extends Node3D

const SHOT_FROM: Vector3 = Vector3(1.9, 2.3, 9.0)
const SHOT_TOWARD: Vector3 = Vector3(1.9, 1.75, 0.0)
const FOV: float = 40.0
const EXERCISE_FRAME: Rect2 = Rect2(0.34, 0.12, 0.62, 0.76)
const RESIDENT_SPOT: Vector3 = Vector3(-2.3, 0.0, 1.5)
const POSTMAN_SPOT: Vector3 = Vector3(-0.7, 0.0, 1.8)
const RESIDENT_BESIDE_THE_EASEL: Vector3 = Vector3(1.5, 0.0, 1.6)
const POSTMAN_BESIDE_THE_EASEL: Vector3 = Vector3(3.1, 0.0, 1.8)
const CLOSE_ENOUGH_TO_HIDE_US: float = 11.0
const TOWARD_US: float = 0.55
const RECEIVED: Vector3 = Vector3(0.0, 0.5, 0.42)
const TOP_OF_THE_EASEL: Vector3 = Vector3(-0.65, 3.5, 2.0)

var resident: PaintedCharacter
var is_a_stage: bool = false

var _visitor: Postman
var _came_from: Vector3


static func of(building: Building) -> Doorstep:
	var doorstep: Doorstep = Doorstep.new()
	doorstep.name = "Doorstep%s" % building.name
	doorstep.transform = Transform3D(building.global_basis.orthonormalized(), building.door().global_position)
	return doorstep


func shot() -> Transform3D:
	return transform * Transform3D(Basis.looking_at(SHOT_TOWARD - SHOT_FROM), SHOT_FROM)


func welcome(host: PaintedCharacter, visitor: Postman) -> void:
	resident = host
	add_child(resident)
	_visitor = visitor
	_came_from = visitor.global_position
	_stand_face_to_face(RESIDENT_SPOT, POSTMAN_SPOT)


func become_a_stage(empty: bool) -> void:
	is_a_stage = empty
	for actor: Node3D in [resident, _visitor]:
		if actor != null:
			actor.visible = not empty


func gather_beside_the_easel() -> void:
	become_a_stage(false)
	_stand_face_to_face(RESIDENT_BESIDE_THE_EASEL, POSTMAN_BESIDE_THE_EASEL)


func is_hidden_by(crossing: Node3D) -> bool:
	return crossing.global_position.distance_to(global_position) < CLOSE_ENOUGH_TO_HIDE_US


func say_goodbye() -> void:
	become_a_stage(false)
	if _visitor != null:
		_visitor.global_position = _came_from


func _stand_face_to_face(host_spot: Vector3, visitor_spot: Vector3) -> void:
	resident.global_position = _on_the_ground(host_spot)
	_visitor.global_position = _on_the_ground(visitor_spot)
	resident.face_at_once(_between_us_and(visitor_spot - host_spot))
	_visitor.character().face_at_once(_between_us_and(host_spot - visitor_spot))


func _on_the_ground(spot: Vector3) -> Vector3:
	return VillageRelief.on_ground(to_global(spot) * Vector3(1.0, 0.0, 1.0))


func _between_us_and(way: Vector3) -> Vector3:
	return global_basis * way.normalized().lerp(Vector3.BACK, TOWARD_US)
