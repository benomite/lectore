class_name CarryingArms
extends SkeletonModifier3D

const EASE_RATE: float = 9.0
const UPPER_ARM: Vector3 = Vector3(0.5, -0.88, 0.3)
const FOREARM: Vector3 = Vector3(0.0, -0.25, 1.0)
const NECK: Array[String] = ["mixamorig_Neck", "mixamorig_Head"]
const SIDES: Dictionary = {"Left": 1.0, "Right": -1.0}

var carrying: bool = false

var _share: float = 0.0


static func of(skeleton: Skeleton3D) -> CarryingArms:
	var arms: CarryingArms = CarryingArms.new()
	arms.name = "CarryingArms"
	skeleton.add_child(arms)
	return arms


func _process(delta: float) -> void:
	_share = lerpf(_share, 1.0 if carrying else 0.0, minf(1.0, EASE_RATE * delta))


func _process_modification() -> void:
	if _share < 0.01:
		return
	for side: String in SIDES:
		var outward: Vector3 = Vector3(SIDES[side], 1.0, 1.0)
		_point("mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, UPPER_ARM * outward)
		_point("mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side, FOREARM * outward)
	for bone_name: String in NECK:
		_hold_straight(bone_name)


func _hold_straight(bone_name: String) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = pose.basis.orthonormalized().slerp(skeleton.get_bone_global_rest(bone).basis.orthonormalized(), _share)
	skeleton.set_bone_global_pose(bone, pose)


func _point(bone_name: String, tip_name: String, wanted: Vector3) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var way: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(tip_name)).origin - pose.origin
	var turn: Quaternion = Quaternion(way.normalized(), wanted.normalized())
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, _share)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
