class_name CarryingArms
extends SkeletonModifier3D

const EASE_RATE: float = 9.0
const NECK: Array[String] = ["mixamorig_Neck", "mixamorig_Head"]
const CHEST: String = "mixamorig_Spine2"
const SIDES: Dictionary = {"Left": 1.0, "Right": -1.0}
const ELBOWS_OUT: Vector3 = Vector3(0.75, -0.6, -0.25)
const FINGERS: Vector3 = Vector3(-0.35, -0.15, 1.0)

var carrying: bool = false

var _share: float = 0.0
var _load: ParcelLoad


static func around(parcels: ParcelLoad, skeleton: Skeleton3D) -> CarryingArms:
	var arms: CarryingArms = CarryingArms.new()
	arms.name = "CarryingArms"
	arms._load = parcels
	skeleton.add_child(arms)
	return arms


func _process(delta: float) -> void:
	_share = lerpf(_share, 1.0 if carrying else 0.0, minf(1.0, EASE_RATE * delta))


func _process_modification() -> void:
	if _share < 0.01:
		return
	_load.lean_on_the_chest(_chest_sway() * _share)
	for bone_name: String in NECK:
		Limb.hold(get_skeleton(), bone_name, Basis.IDENTITY, _share)
	if _load.is_empty():
		return
	for side: String in SIDES:
		_put_the_hand_on(_load.grip(SIDES[side]), side)


func _chest_sway() -> Vector3:
	var skeleton: Skeleton3D = get_skeleton()
	var chest: int = skeleton.find_bone(CHEST)
	var to_the_body: Transform3D = _load.get_parent_node_3d().global_transform.affine_inverse() * skeleton.global_transform
	return to_the_body * skeleton.get_bone_global_pose(chest).origin - to_the_body * skeleton.get_bone_global_rest(chest).origin


func _put_the_hand_on(grip: Vector3, side: String) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var outward: Vector3 = Vector3(SIDES[side], 1.0, 1.0)
	Limb.reach(skeleton, ["mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side], skeleton.to_local(grip), ELBOWS_OUT * outward, _share)
	Limb.point(skeleton, "mixamorig_%sHand" % side, "mixamorig_%sHandMiddle4" % side, FINGERS * outward, _share)
