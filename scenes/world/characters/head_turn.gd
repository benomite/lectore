class_name HeadTurn
extends SkeletonModifier3D

const FARTHEST: float = 1.05
const BEHIND_THE_BACK: float = 2.2
const TURN_RATE: float = 5.0
const NECK_SHARE: float = 0.4

var nod: float = 0.0

var _head: int = -1
var _neck: int = -1
var _angle: float = 0.0
var _wanted: float = 0.0


static func of(skeleton: Skeleton3D) -> HeadTurn:
	var turn: HeadTurn = HeadTurn.new()
	turn.name = "HeadTurn"
	turn._head = skeleton.find_bone("mixamorig_Head")
	turn._neck = skeleton.find_bone("mixamorig_Neck")
	skeleton.add_child(turn)
	return turn


func toward(side: float) -> void:
	_wanted = clampf(side, -FARTHEST, FARTHEST) if absf(side) < BEHIND_THE_BACK else 0.0


func angle() -> float:
	return _angle


func _process(delta: float) -> void:
	_angle = lerpf(_angle, _wanted, minf(1.0, TURN_RATE * delta))


func _process_modification() -> void:
	_swivel(_neck, NECK_SHARE)
	_swivel(_head, 1.0 - NECK_SHARE)


func _swivel(bone: int, share: float) -> void:
	if bone < 0:
		return
	var skeleton: Skeleton3D = get_skeleton()
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, _angle * share) * Basis(Vector3.RIGHT, nod * share) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
