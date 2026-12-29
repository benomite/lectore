class_name Doorstep
extends Node3D

const SHOT_FROM: Vector3 = Vector3(1.9, 2.3, 9.0)
const SHOT_TOWARD: Vector3 = Vector3(1.9, 1.75, 0.0)
const FOV: float = 40.0
const EXERCISE_FRAME: Rect2 = Rect2(0.34, 0.12, 0.62, 0.76)


static func of(building: Building) -> Doorstep:
	var doorstep: Doorstep = Doorstep.new()
	doorstep.name = "Doorstep%s" % building.name
	doorstep.transform = Transform3D(building.global_basis.orthonormalized(), building.door().global_position)
	return doorstep


func shot() -> Transform3D:
	return transform * Transform3D(Basis.looking_at(SHOT_TOWARD - SHOT_FROM), SHOT_FROM)
