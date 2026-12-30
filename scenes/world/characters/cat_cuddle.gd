class_name CatCuddle
extends SkeletonModifier3D

const EASE_RATE: float = 3.5
const PULSE_RATE: float = 2.4
const ARCH: float = 0.1
const CHEST_LIFT: float = 0.035
const TAIL_UP: float = 0.5
const TAIL_QUIVER: float = 0.09
const TAIL_QUIVER_RATE: float = 17.0
const NUZZLE: float = 0.5
const NUZZLE_ROLL: float = 0.45
const NUZZLE_RATE: float = 2.9
const TAIL: Array[String] = ["tail1", "tail2", "tail4"]
const PAWS_ON_THE_GROUND: Array[String] = ["frontUpr.L", "frontUpr.R", "rearLeg.R_01", "rearUpr.L"]

var cuddling: bool = false

var _share: float = 0.0
var _time: float = 0.0


static func of(skeleton: Skeleton3D) -> CatCuddle:
	var cuddle: CatCuddle = CatCuddle.new()
	cuddle.name = "Cuddle"
	skeleton.add_child(cuddle)
	return cuddle


func share() -> float:
	return _share


func _process(delta: float) -> void:
	_time += delta
	_share = lerpf(_share, 1.0 if cuddling else 0.0, minf(1.0, EASE_RATE * delta))


func _process_modification() -> void:
	if _share < 0.01:
		return
	var skeleton: Skeleton3D = get_skeleton()
	var standing: Dictionary = {}
	for paw: String in PAWS_ON_THE_GROUND:
		standing[paw] = skeleton.get_bone_global_pose(skeleton.find_bone(paw))
	var chest: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("chest"))
	var pulse: float = 0.75 + 0.25 * sin(_time * PULSE_RATE)
	_lift(skeleton, "spine2", ARCH * pulse * _share)
	chest.origin.y += CHEST_LIFT * _share
	skeleton.set_bone_global_pose(skeleton.find_bone("chest"), chest)
	for paw: String in standing:
		skeleton.set_bone_global_pose(skeleton.find_bone(paw), standing[paw])
	_nuzzle(skeleton)
	_raise_the_tail(skeleton)


func _lift(skeleton: Skeleton3D, bone_name: String, by: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.origin.y += by
	skeleton.set_bone_global_pose(bone, pose)


func _nuzzle(skeleton: Skeleton3D) -> void:
	var rub: float = sin(_time * NUZZLE_RATE)
	_turn(skeleton, "neck1", Basis(Vector3.UP, rub * NUZZLE * 0.5 * _share))
	_turn(skeleton, "head", Basis(Vector3.UP, rub * NUZZLE * 0.5 * _share) * Basis(Vector3.BACK, cos(_time * NUZZLE_RATE) * NUZZLE_ROLL * _share))


func _raise_the_tail(skeleton: Skeleton3D) -> void:
	for piece: String in TAIL:
		_turn(skeleton, piece, Basis(Vector3.RIGHT, TAIL_UP * _share) * Basis(Vector3.BACK, sin(_time * TAIL_QUIVER_RATE) * TAIL_QUIVER * _share))


func _turn(skeleton: Skeleton3D, bone_name: String, by: Basis) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
