class_name HoldingArms
extends SkeletonModifier3D

const SIDES: Dictionary = {"Left": 1.0, "Right": -1.0}
const ELBOWS_OUT: Vector3 = Vector3(0.8, -0.7, -0.3)
const EASE_RATE: float = 9.0

var character: Node3D
var half_width: float = 0.3
var height: float = 0.9
var ahead: float = 0.4
var is_holding: bool = false

var _share: float = 0.0


static func of(postman: Postman) -> HoldingArms:
	var arms: HoldingArms = HoldingArms.new()
	arms.name = "HoldingArms"
	arms.character = postman.character()
	postman.character().skeleton().add_child(arms)
	return arms


func _process(delta: float) -> void:
	_share = lerpf(_share, 1.0 if is_holding else 0.0, minf(1.0, EASE_RATE * delta))


func _process_modification() -> void:
	if _share < 0.01:
		return
	var skeleton: Skeleton3D = get_skeleton()
	for side: String in SIDES:
		var grip: Vector3 = character.to_global(Vector3(SIDES[side] * half_width, height, ahead))
		Limb.reach(skeleton, ["mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side], skeleton.to_local(grip), ELBOWS_OUT * Vector3(SIDES[side], 1.0, 1.0), _share)
