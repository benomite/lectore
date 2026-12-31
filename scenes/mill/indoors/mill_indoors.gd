class_name MillIndoors
extends Node3D

const FAR_EAST: float = 300.0
const KITCHEN_AT: Vector3 = Vector3(FAR_EAST, 0.0, 0.0)
const LOFT_AT: Vector3 = KITCHEN_AT + Vector3.UP * MillStairs.RISE

var kitchen: MillKitchen
var loft: MillLoft
var guest: Node3D


func _init(works: MillWorks, story: MillStory) -> void:
	kitchen = MillKitchen.new(works, story)
	kitchen.name = "Kitchen"
	kitchen.position = KITCHEN_AT
	add_child(kitchen)
	loft = MillLoft.new(works, story)
	loft.name = "Loft"
	loft.position = LOFT_AT
	add_child(loft)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var climbed: float = guest.global_position.y / MillStairs.RISE
	loft.visible = climbed > 0.95 or climbed > 0.35 and camera.global_position.y > MillStairs.RISE


static func is_indoors(spot: Vector2) -> bool:
	return spot.x > FAR_EAST * 0.5


static func floor_at(spot: Vector2, height: float) -> float:
	return MillStairs.floor_at(spot - Vector2(KITCHEN_AT.x, KITCHEN_AT.z), height)


static func is_on_the_stairs(at: Vector3) -> bool:
	return is_indoors(Vector2(at.x, at.z)) and MillStairs.is_climbing(Vector2(at.x - KITCHEN_AT.x, at.z - KITCHEN_AT.z), at.y)
