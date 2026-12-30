class_name MillIndoors
extends Node3D

const FAR_EAST: float = 300.0
const KITCHEN_AT: Vector3 = Vector3(FAR_EAST, 0.0, 0.0)
const LOFT_AT: Vector3 = Vector3(FAR_EAST, 0.0, 80.0)


static func is_indoors(spot: Vector2) -> bool:
	return spot.x > FAR_EAST * 0.5
