class_name HoldingArms
extends SkeletonModifier3D

const SIDES: Dictionary = {"Left": 1.0, "Right": -1.0}
const ELBOWS_OUT: Vector3 = Vector3(0.8, -0.7, -0.3)
const EASE_RATE: float = 9.0
const BEFORE_HIM: Vector3 = Vector3(0.3, 0.9, 0.4)

var character: Node3D
var grip_of: Callable = before_him
var is_holding: bool = false

var _share: float = 0.0


static func of(postman: Postman) -> HoldingArms:
	var arms: HoldingArms = HoldingArms.new()
	arms.name = "HoldingArms"
	arms.character = postman.character()
	postman.character().skeleton().add_child(arms)
	return arms


func hold(grips: Callable) -> void:
	grip_of = grips
	is_holding = true


func let_go() -> void:
	is_holding = false


func before_him(side: float) -> Vector3:
	return character.to_global(BEFORE_HIM * Vector3(side, 1.0, 1.0))


func _process(delta: float) -> void:
	_share = lerpf(_share, 1.0 if is_holding else 0.0, minf(1.0, EASE_RATE * delta))


func _process_modification() -> void:
	if _share < 0.01:
		return
	var skeleton: Skeleton3D = get_skeleton()
	for side: String in SIDES:
		Limb.reach(skeleton, ["mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side], skeleton.to_local(grip_of.call(SIDES[side])), ELBOWS_OUT * Vector3(SIDES[side], 1.0, 1.0), _share)
