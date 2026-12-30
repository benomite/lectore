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
		_hold_straight(bone_name)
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
	var shoulder: Vector3 = _origin_of("mixamorig_%sArm" % side)
	var upper: float = shoulder.distance_to(_origin_of("mixamorig_%sForeArm" % side))
	var lower: float = _origin_of("mixamorig_%sForeArm" % side).distance_to(_origin_of("mixamorig_%sHand" % side))
	var reach: Vector3 = skeleton.to_local(grip) - shoulder
	var span: float = clampf(reach.length(), absf(upper - lower) * 1.05, (upper + lower) * 0.995)
	var along: float = (upper * upper - lower * lower + span * span) / (2.0 * span)
	var way: Vector3 = reach.normalized()
	var bent: Vector3 = (ELBOWS_OUT * outward).slide(way).normalized()
	var elbow: Vector3 = shoulder + way * along + bent * sqrt(maxf(upper * upper - along * along, 0.0))
	_point("mixamorig_%sArm" % side, "mixamorig_%sForeArm" % side, elbow - shoulder)
	_point("mixamorig_%sForeArm" % side, "mixamorig_%sHand" % side, shoulder + way * span - elbow)
	_point("mixamorig_%sHand" % side, "mixamorig_%sHandMiddle4" % side, FINGERS * outward)


func _origin_of(bone_name: String) -> Vector3:
	return get_skeleton().get_bone_global_pose(get_skeleton().find_bone(bone_name)).origin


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
	var turn: Quaternion = Quaternion((_origin_of(tip_name) - pose.origin).normalized(), wanted.normalized())
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, _share)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
