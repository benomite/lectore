class_name MillIndoors
extends Node3D

const FAR_EAST: float = 300.0
const KITCHEN_AT: Vector3 = Vector3(FAR_EAST, 0.0, 0.0)
const LOFT_AT: Vector3 = Vector3(FAR_EAST, 0.0, 80.0)
const LOFT_BEGINS: float = 40.0

var kitchen: MillKitchen
var loft: MillLoft


func _init(works: MillWorks, story: MillStory) -> void:
	kitchen = MillKitchen.new(works, story)
	kitchen.name = "Kitchen"
	kitchen.position = KITCHEN_AT
	add_child(kitchen)
	loft = MillLoft.new(works, story)
	loft.name = "Loft"
	loft.position = LOFT_AT
	add_child(loft)


static func is_indoors(spot: Vector2) -> bool:
	return spot.x > FAR_EAST * 0.5


static func is_in_the_loft(spot: Vector2) -> bool:
	return is_indoors(spot) and spot.y > LOFT_BEGINS
