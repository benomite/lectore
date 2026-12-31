class_name Limb
extends RefCounted

const MOST_STRETCHED: float = 0.995
const MOST_FOLDED: float = 1.05


static func reach(skeleton: Skeleton3D, bones: Array[String], tip: Vector3, bends_toward: Vector3, share: float) -> void:
	var root: Vector3 = origin_of(skeleton, bones[0])
	var upper: float = root.distance_to(origin_of(skeleton, bones[1]))
	var lower: float = origin_of(skeleton, bones[1]).distance_to(origin_of(skeleton, bones[2]))
	var wanted: Vector3 = tip - root
	var span: float = clampf(wanted.length(), absf(upper - lower) * MOST_FOLDED, (upper + lower) * MOST_STRETCHED)
	var along: float = (upper * upper - lower * lower + span * span) / (2.0 * span)
	var way: Vector3 = wanted.normalized()
	var bent: Vector3 = bends_toward.slide(way).normalized()
	var joint: Vector3 = root + way * along + bent * sqrt(maxf(upper * upper - along * along, 0.0))
	point(skeleton, bones[0], bones[1], joint - root, share)
	point(skeleton, bones[1], bones[2], root + way * span - joint, share)


static func point(skeleton: Skeleton3D, bone_name: String, tip_name: String, wanted: Vector3, share: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var turn: Quaternion = Quaternion((origin_of(skeleton, tip_name) - pose.origin).normalized(), wanted.normalized())
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, share)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


static func hold(skeleton: Skeleton3D, bone_name: String, turned: Basis, share: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = pose.basis.orthonormalized().slerp(turned * skeleton.get_bone_global_rest(bone).basis.orthonormalized(), share)
	skeleton.set_bone_global_pose(bone, pose)


static func origin_of(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
