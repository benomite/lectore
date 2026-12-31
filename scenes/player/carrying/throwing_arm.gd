class_name ThrowingArm
extends SkeletonModifier3D

const ARM: Array[String] = ["mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand"]
const FINGERTIP: String = "mixamorig_LeftHandMiddle4"
const BACK: Dictionary = {"mixamorig_Spine": 0.3, "mixamorig_Spine1": 0.35, "mixamorig_Spine2": 0.35}
const ELBOW: Vector3 = Vector3(0.7, -0.7, -0.5)
const FINGERS_UP: Vector3 = Vector3(-0.15, 0.35, 1.0)
const HOLDS: Vector3 = Vector3(0.14, -0.62, 0.5)
const DRAWN_BACK: Vector3 = Vector3(0.28, -0.66, -0.58)
const LETS_GO: Vector3 = Vector3(0.05, 0.12, 0.94)
const FOLLOWS_THROUGH: Vector3 = Vector3(-0.18, 0.62, 0.68)
const EASE_RATE: float = 7.0
const PALM: float = 0.09

var is_holding: bool = false
var turned: float = 0.0
var hand_at: Vector3 = HOLDS
var reaches_for: Vector3 = Vector3.INF

var _share: float = 0.0
var _reach_share: float = 0.0


static func of(skeleton: Skeleton3D) -> ThrowingArm:
	var arm: ThrowingArm = ThrowingArm.new()
	arm.name = "ThrowingArm"
	skeleton.add_child(arm)
	return arm


func _process(delta: float) -> void:
	var is_reaching: bool = reaches_for != Vector3.INF
	var eased: float = minf(1.0, EASE_RATE * delta)
	_share = lerpf(_share, 1.0 if is_holding or is_reaching else 0.0, eased)
	_reach_share = lerpf(_reach_share, 1.0 if is_reaching else 0.0, eased)


func _process_modification() -> void:
	if _share < 0.01:
		return
	_turn_the_back()
	var skeleton: Skeleton3D = get_skeleton()
	var shoulder: Vector3 = Limb.origin_of(skeleton, ARM[0])
	var wrist: Vector3 = shoulder + hand_at * _arm_length()
	if reaches_for != Vector3.INF:
		wrist = wrist.lerp(skeleton.to_local(reaches_for + Vector3.UP * PALM), _reach_share)
	Limb.reach(skeleton, ARM, wrist, ELBOW, _share)
	Limb.point(skeleton, ARM[2], FINGERTIP, FINGERS_UP.lerp(wrist - Limb.origin_of(skeleton, ARM[1]), _reach_share), _share)


func _turn_the_back() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	for bone_name: String in BACK:
		var bone: int = skeleton.find_bone(bone_name)
		var pose: Transform3D = skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(Vector3.UP, turned * float(BACK[bone_name]) * _share) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


func _arm_length() -> float:
	var skeleton: Skeleton3D = get_skeleton()
	return Limb.origin_of(skeleton, ARM[0]).distance_to(Limb.origin_of(skeleton, ARM[1])) + Limb.origin_of(skeleton, ARM[1]).distance_to(Limb.origin_of(skeleton, ARM[2]))
